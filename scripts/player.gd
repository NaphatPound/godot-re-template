class_name Player
extends CharacterBody3D
## Third-person shooter avatar (RE4-Remake style).
##
## Builds everything on the imported Mixamo model at runtime: merges the Shooting clip, attaches a gun
## to the right-hand bone, and adds the spine AimModifier. RMB holds the aim pose + faces the body to the
## camera + tells the camera to zoom; LMB plays the recoil window, flashes the muzzle, and fires a hit-scan
## ray from the camera through screen-center. The upper body bends to the center crosshair via AimModifier.
##
## NOTE: only a *Shooting* clip was provided (no idle/walk locomotion), so the avatar stays in the gun-ready
## pose and slides while moving — wiring locomotion clips is the intended extension point.

# --- assets / calibration (see logs.md §T3) ---
const MODEL_FBX := "res://model/Ch35_nonPBR.fbx"
const ANIM_FBX := "res://animation/Shooting.fbx"
const SOURCE_CLIP := "mixamo_com"          # the real shooting motion inside the FBX
const SHOOT_ANIM := "shoot"                # name we store the merged clip under
const RIGHT_HAND_BONE := "mixamorig_RightHand"
const SPINE_BONES: PackedStringArray = ["mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2"]

# Shooting-clip timing (seconds): steady aim just before the recoil kick, fired through recovery.
const AIM_POSE_TIME := 0.21
const FIRE_START := 0.21
const FIRE_END := 1.0

@export var move_speed := 3.6
@export var aim_move_speed := 1.9          # strafe slower while aiming
@export var gravity := 20.0
@export var turn_speed := 12.0
@export var fire_cooldown := 0.16
@export var fire_speed_scale := 1.4        # play the recoil window a bit fast for snappy fire
@export var aim_pitch_gain := 1.0          # how strongly the spine follows the camera pitch
@export var fire_recoil := 0.045           # camera kick per shot (rad)
@export var shoot_mask := 5                # world(1) | dummy(4)
@export var melee_range := 2.4             # reach of the middle-mouse shove
@export var melee_damage := 35.0           # damage of a shove hit
@export var melee_knockback := 6.0         # how hard the shove throws zombies back
@export var melee_cooldown := 0.55         # seconds between shoves
@export var headshot_mult := 2.0           # bullet damage × this for hits above head height
@export var headshot_height := 1.45        # world Y at/above which a hit counts as a headshot
@export var damage_falloff_min := 0.55     # bullet damage scale at max range (1.0 = no falloff)
## Gun placement in the right-hand bone's local frame (calibrated visually in T7).
@export var gun_offset := Transform3D(
	Basis.from_euler(Vector3(deg_to_rad(-90.0), deg_to_rad(0.0), deg_to_rad(90.0))),
	Vector3(0.0, 0.04, 0.03))

@export var camera_rig_path: NodePath

# --- campaign locomotion (additive; defaults preserve the original Ch35/Shooting "static hold" behavior,
#     so world.tscn + the 17 headless tests are unchanged). player_campaign.tscn flips these on. ---
@export var model_fbx: String = MODEL_FBX  # which character model to build (campaign uses player.fbx)
@export var enable_locomotion := false     # build the walk/run/strafe AnimationTree instead of the hold pose
@export var loco_blend_smooth := 10.0      # how quickly the move blend follows velocity
@export var loco_speed_ref := 3.6          # velocity that maps to the "run" edge of the blend space

## Locomotion clip sets (friendly name -> animation FBX, each containing the single "mixamo_com" clip).
## Stance follows the equipped weapon: pistol (weapon 0) uses PISTOL_LOCO, the rest use RIFLE_LOCO.
const PISTOL_LOCO := {
	"p_idle":      "res://animation/Pistol_Handgun Locomotion Pack/pistol idle.fbx",
	"p_walk_fwd":  "res://animation/Pistol_Handgun Locomotion Pack/pistol walk.fbx",
	"p_run_fwd":   "res://animation/Pistol_Handgun Locomotion Pack/pistol run.fbx",
	"p_walk_back": "res://animation/Pistol_Handgun Locomotion Pack/pistol walk backward.fbx",
	"p_run_back":  "res://animation/Pistol_Handgun Locomotion Pack/pistol run backward.fbx",
	"p_strafe_xp": "res://animation/Pistol_Handgun Locomotion Pack/pistol strafe.fbx",        # dX+
	"p_strafe_xn": "res://animation/Pistol_Handgun Locomotion Pack/pistol strafe (2).fbx",    # dX-
}
const RIFLE_LOCO := {
	"r_idle":      "res://animation/Slim Shooter Pack/rifle aiming idle.fbx",
	"r_walk_fwd":  "res://animation/Slim Shooter Pack/walking.fbx",
	"r_run_fwd":   "res://animation/Slim Shooter Pack/rifle run.fbx",
	"r_strafe_xp": "res://animation/Slim Shooter Pack/strafe (2).fbx",                        # dX+
	"r_strafe_xn": "res://animation/Slim Shooter Pack/strafe.fbx",                            # dX-
}
const RIFLE_FIRE := "res://animation/Slim Shooter Pack/firing rifle.fbx"
const RIFLE_RELOAD := "res://animation/Slim Shooter Pack/reloading.fbx"

signal fired                               # for the HUD crosshair kick
signal hit_confirmed(point: Vector3, hostile: bool)
signal weapon_changed(index: int, weapon_name: String)
signal shot(to: Vector3, normal: Vector3, hit: bool, hostile: bool)   # per pellet, for tracers / blood FX

## Selectable weapons. Switch with [1]-[4] or the mouse wheel. Weapon 0 (the pistol) keeps the original
## single-centre-shot behaviour so the headless tests stay valid. Per weapon:
##   cooldown s · pellets · spread° (half-cone) · auto (hold to fire) · damage · range m · recoil rad
##   tracer (streak colour) · mat_color (gun body colour) · body (mesh kind) · sound (GunAudio id)
var WEAPONS: Array[Dictionary] = [
	{
		"id": &"pistol", "name": "SLS-60 Pistol", "body": "pistol",
		"cooldown": 0.16, "pellets": 1, "spread": 0.0, "auto": false,
		"damage": 25.0, "range": 200.0, "recoil": 0.045,
		"tracer": Color(1.0, 0.92, 0.55), "mat_color": Color(0.07, 0.07, 0.08),
		"sound": "pistol",
	},
	{
		"id": &"smg", "name": "TMP Machine Pistol", "body": "smg",
		"cooldown": 0.07, "pellets": 1, "spread": 2.2, "auto": true,
		"damage": 14.0, "range": 160.0, "recoil": 0.03,
		"tracer": Color(1.0, 0.8, 0.35), "mat_color": Color(0.10, 0.10, 0.12),
		"sound": "smg",
	},
	{
		"id": &"shotgun", "name": "W-870 Shotgun", "body": "shotgun",
		"cooldown": 0.7, "pellets": 8, "spread": 6.5, "auto": false,
		"damage": 12.0, "range": 60.0, "recoil": 0.09,
		"tracer": Color(1.0, 0.6, 0.25), "mat_color": Color(0.12, 0.10, 0.10),
		"sound": "shotgun",
	},
	{
		"id": &"rifle", "name": "SR-09 Rifle", "body": "rifle",
		"cooldown": 0.45, "pellets": 1, "spread": 0.3, "auto": false,
		"damage": 60.0, "range": 400.0, "recoil": 0.07,
		"tracer": Color(0.6, 0.95, 1.0), "mat_color": Color(0.10, 0.13, 0.10),
		"sound": "rifle",
	},
]
var weapon_index := 0

var _model: Node3D
var _skel: Skeleton3D
var _anim: AnimationPlayer
var _aim_mod: AimModifier
var _gun: Gun
var _cam_rig: CameraRig
var _aiming := false
var _firing := false
var _fire_cd := 0.0
var _melee_cd := 0.0
var _sway_phase := 0.0        # drives the subtle weapon sway
var _reload_pose := 0.0       # 0..1 blend into the reload tilt (read from the Ammo autoload)
var _last_hit := "—"
var demo_aim := false        # set by the --demo hook in world.gd to force the aim state
var demo_move := Vector2.ZERO   # set by demo/verify hooks to drive movement without real input
var _loco_tree: AnimationTree   # campaign locomotion mixer (null in the original static-hold path)
var _blend_pos := Vector2.ZERO  # smoothed move blend coordinate (x = strafe, y = forward)


func _ready() -> void:
	add_to_group("player")
	_cam_rig = get_node_or_null(camera_rig_path) as CameraRig
	_build_model()
	if _skel == null or _anim == null:
		push_error("Player: model missing Skeleton3D/AnimationPlayer"); return
	_merge_shoot_clip()        # kept even in campaign mode (the 17 tests assert the "shoot" clip exists)
	if enable_locomotion:
		_merge_loco_clips()
		_build_locomotion()
	else:
		_hold_aim_pose()
	_build_gun()
	_apply_weapon()
	_build_aim_modifier()
	if _cam_rig:
		_cam_rig.set_target(self)
	if enable_locomotion:
		var ammo := get_node_or_null("/root/Ammo")
		if ammo and ammo.has_signal("reload_started") and not ammo.reload_started.is_connected(_on_reload):
			ammo.reload_started.connect(_on_reload)


## Play the rifle reload animation (one-shot over locomotion) when the Ammo system starts a reload.
func _on_reload() -> void:
	if _loco_tree and weapon_index != 0:
		_loco_tree.set("parameters/ReloadShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _build_model() -> void:
	var ps := load(model_fbx) as PackedScene
	if ps == null:
		push_error("Player: could not load " + model_fbx); return
	_model = ps.instantiate() as Node3D
	_model.name = "Model"
	add_child(_model)
	_skel = _first_of_type(_model, "Skeleton3D") as Skeleton3D
	_anim = _first_of_type(_model, "AnimationPlayer") as AnimationPlayer


func _merge_shoot_clip() -> void:
	var ps := load(ANIM_FBX) as PackedScene
	if ps == null:
		push_error("Player: could not load " + ANIM_FBX); return
	var inst := ps.instantiate()
	var src := _first_of_type(inst, "AnimationPlayer") as AnimationPlayer
	if src != null and src.has_animation(SOURCE_CLIP):
		var clip: Animation = src.get_animation(SOURCE_CLIP).duplicate(true)
		clip.loop_mode = Animation.LOOP_NONE
		var lib := _anim.get_animation_library("")
		if lib == null:
			lib = AnimationLibrary.new()
			_anim.add_animation_library("", lib)
		if lib.has_animation(SHOOT_ANIM):
			lib.remove_animation(SHOOT_ANIM)
		lib.add_animation(SHOOT_ANIM, clip)
	else:
		push_error("Player: shooting clip '%s' not found in FBX" % SOURCE_CLIP)
	inst.free()


# Hold the steady aim pose (paused). The gun stays raised/ready; the spine modifier (off until aiming)
# leaves this raw pose alone when hip-firing.
func _hold_aim_pose() -> void:
	if not _anim.has_animation(SHOOT_ANIM):
		return
	_anim.play(SHOOT_ANIM)
	_anim.seek(AIM_POSE_TIME, true)
	_anim.pause()
	_anim.animation_finished.connect(_on_anim_finished)


func _build_gun() -> void:
	var socket := BoneAttachment3D.new()
	socket.name = "GunSocket"
	_skel.add_child(socket)
	socket.bone_name = RIGHT_HAND_BONE
	_gun = Gun.new()
	_gun.name = "Gun"
	socket.add_child(_gun)
	_gun.transform = gun_offset


func _build_aim_modifier() -> void:
	_aim_mod = AimModifier.new()
	_aim_mod.name = "AimModifier"
	_aim_mod.bone_names = SPINE_BONES
	_skel.add_child(_aim_mod)               # added last -> runs after the AnimationTree wrote the pose
	_aim_mod.influence = 0.0


# --- campaign locomotion (only built when enable_locomotion) ------------------------------------------
## Merge both stance clip sets (+ the rifle fire one-shot) into the model's AnimationPlayer, each stripped
## to in-place (every campaign clip carries root motion) and looped, so the AnimationTree can blend them.
func _merge_loco_clips() -> void:
	for n in PISTOL_LOCO:
		MixamoRetarget.merge_clip(_anim, PISTOL_LOCO[n], n, true, "mixamorig_", true)
	for n in RIFLE_LOCO:
		MixamoRetarget.merge_clip(_anim, RIFLE_LOCO[n], n, true, "mixamorig_", true)
	MixamoRetarget.merge_clip(_anim, RIFLE_FIRE, "r_fire", false, "mixamorig_", true)
	MixamoRetarget.merge_clip(_anim, RIFLE_RELOAD, "r_reload", false, "mixamorig_", true)


## Build the locomotion AnimationTree: two BlendSpace2D stance fields (pistol/rifle) crossfaded by a
## Blend2 (stance follows the weapon), with a OneShot layering the rifle fire clip on top. The spine
## AimModifier still post-processes whatever pose this writes (it's a SkeletonModifier3D added last).
func _build_locomotion() -> void:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("PistolLoco", _make_blendspace([
		["p_idle", Vector2(0, 0)],
		["p_walk_fwd", Vector2(0, 0.5)], ["p_run_fwd", Vector2(0, 1)],
		["p_walk_back", Vector2(0, -0.5)], ["p_run_back", Vector2(0, -1)],
		["p_strafe_xp", Vector2(0.5, 0)], ["p_strafe_xn", Vector2(-0.5, 0)],
	]))
	bt.add_node("RifleLoco", _make_blendspace([
		["r_idle", Vector2(0, 0)],
		["r_walk_fwd", Vector2(0, 0.5)], ["r_run_fwd", Vector2(0, 1)],
		["r_strafe_xp", Vector2(0.5, 0)], ["r_strafe_xn", Vector2(-0.5, 0)],
	]))
	var stance := AnimationNodeBlend2.new()
	bt.add_node("StanceBlend", stance)
	bt.connect_node("StanceBlend", 0, "PistolLoco")   # blend_amount 0 -> pistol stance
	bt.connect_node("StanceBlend", 1, "RifleLoco")    # blend_amount 1 -> rifle stance
	var fire := AnimationNodeAnimation.new()
	fire.animation = "r_fire"
	bt.add_node("Fire", fire)
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.03
	shot.fadeout_time = 0.08
	bt.add_node("Shot", shot)
	bt.connect_node("Shot", 0, "StanceBlend")         # OneShot "in"
	bt.connect_node("Shot", 1, "Fire")                # OneShot "shot"
	var reload := AnimationNodeAnimation.new()
	reload.animation = "r_reload"
	bt.add_node("Reload", reload)
	var reload_shot := AnimationNodeOneShot.new()
	reload_shot.fadein_time = 0.2
	reload_shot.fadeout_time = 0.3
	bt.add_node("ReloadShot", reload_shot)
	bt.connect_node("ReloadShot", 0, "Shot")          # reload layers over the fire + locomotion stack
	bt.connect_node("ReloadShot", 1, "Reload")
	bt.connect_node("output", 0, "ReloadShot")

	_loco_tree = AnimationTree.new()
	_loco_tree.name = "LocoTree"
	_loco_tree.tree_root = bt
	_loco_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	add_child(_loco_tree)
	_loco_tree.anim_player = _loco_tree.get_path_to(_anim)
	_loco_tree.active = true


func _make_blendspace(points: Array) -> AnimationNodeBlendSpace2D:
	var bs := AnimationNodeBlendSpace2D.new()
	bs.min_space = Vector2(-1, -1)
	bs.max_space = Vector2(1, 1)
	bs.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	for p in points:
		var a := AnimationNodeAnimation.new()
		a.animation = p[0]
		bs.add_blend_point(a, p[1])
	return bs


## Map planar velocity (in the model's own frame) to the blend coordinate. The clip motion and the
## velocity are both in model-local space, so each clip placed by its measured dX/dZ sign makes the legs
## match the travel direction with no sign guessing (model forward = +Z local, confirmed analytically).
func _drive_locomotion(delta: float) -> void:
	if _loco_tree == null:
		return
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var local_v := _model.global_transform.basis.inverse() * v
	var ref := maxf(loco_speed_ref, 0.1)
	var target := Vector2(local_v.x / ref, local_v.z / ref)
	if v.length() < 0.05:
		target = Vector2.ZERO
	target.x = clampf(target.x, -1.0, 1.0)
	target.y = clampf(target.y, -1.0, 1.0)
	_blend_pos = _blend_pos.lerp(target, clampf(delta * loco_blend_smooth, 0.0, 1.0))
	_loco_tree.set("parameters/PistolLoco/blend_position", _blend_pos)
	_loco_tree.set("parameters/RifleLoco/blend_position", _blend_pos)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	# first click captures the mouse (required for Web pointer-lock); afterwards LMB fires
	if event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	# weapon switching (in-game only): mouse wheel cycles, number keys 1-4 select directly
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_cycle_weapon(-1); return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_weapon(1); return
			if event.button_index == MOUSE_BUTTON_MIDDLE:
				_melee(); return
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_1: _equip(0); return
				KEY_2: _equip(1); return
				KEY_3: _equip(2); return
				KEY_4: _equip(3); return
	if event.is_action_pressed("attack"):
		_try_fire()


func _physics_process(delta: float) -> void:
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_melee_cd = maxf(0.0, _melee_cd - delta)
	_aiming = demo_aim or Input.is_action_pressed("aim")
	if _cam_rig:
		_cam_rig.set_aiming(_aiming)

	# gravity
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	# camera-relative movement
	var move := demo_move if demo_move != Vector2.ZERO else \
		Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3.ZERO
	var cam := _cam_rig.get_camera() if _cam_rig else get_viewport().get_camera_3d()
	if cam != null and move != Vector2.ZERO:
		var b := cam.global_transform.basis
		var fwd := -b.z; fwd.y = 0.0; fwd = fwd.normalized()
		var right := b.x; right.y = 0.0; right = right.normalized()
		dir = (right * move.x - fwd * move.y).normalized()

	var spd := aim_move_speed if _aiming else move_speed
	if dir != Vector3.ZERO:
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
	else:
		velocity.x = move_toward(velocity.x, 0.0, spd)
		velocity.z = move_toward(velocity.z, 0.0, spd)

	# facing: always turn the body toward the camera's forward, so moving the mouse left/right turns the
	# character in hip mode exactly like it does while aiming (RMB only adds the zoom, not the turning).
	# Movement direction is just a fallback for when there is no camera rig.
	var target_yaw := _model.rotation.y
	if _cam_rig:
		var f := _cam_rig.get_forward_flat()
		target_yaw = atan2(f.x, f.z)
	elif dir != Vector3.ZERO:
		target_yaw = atan2(dir.x, dir.z)
	_model.rotation.y = lerp_angle(_model.rotation.y, target_yaw, turn_speed * delta)

	move_and_slide()
	_weapon_pose(delta)
	_drive_locomotion(delta)   # campaign only (_loco_tree is null in the original path)

	# drive the spine aim modifier from the camera pitch — fully on in hip mode too, so moving the mouse
	# up/down bends the upper body / gun even when not zoomed (RMB only adds the camera zoom, not the bend).
	if _aim_mod and _cam_rig:
		_aim_mod.aim_pitch = _cam_rig.get_look_pitch() * aim_pitch_gain
		_aim_mod.influence = 1.0

	# end the fire window -> snap back to the held aim pose (original path only)
	if not enable_locomotion and _firing and _anim.current_animation_position >= FIRE_END:
		_end_fire()

	# full-auto weapons keep firing while the trigger is held (in-game only); cooldown sets the rate.
	# Respect the Ammo autoload when present so an empty magazine won't keep auto-firing.
	if WEAPONS[weapon_index]["auto"] and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and Input.is_action_pressed("attack"):
		var ammo := get_node_or_null("/root/Ammo")
		if ammo == null or not ammo.has_method("can_fire") or ammo.can_fire():
			_try_fire()


func _try_fire() -> void:
	if _fire_cd > 0.0:
		return
	var def: Dictionary = WEAPONS[weapon_index]
	_fire_cd = fire_cooldown
	if enable_locomotion:
		# rifle stance has a fire clip; pistol stance fires with just muzzle flash + camera kick
		if _loco_tree and weapon_index != 0:
			_loco_tree.set("parameters/Shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	else:
		# play the recoil window (original Ch35/Shooting behavior)
		_firing = true
		_anim.play(SHOOT_ANIM, -1.0, fire_speed_scale)
		_anim.seek(FIRE_START, true)
	if _gun:
		_gun.flash()
	if _cam_rig:
		_cam_rig.add_recoil(def["recoil"])
	fired.emit()
	_shoot(def)


func _end_fire() -> void:
	_firing = false
	_anim.play(SHOOT_ANIM)
	_anim.seek(AIM_POSE_TIME, true)
	_anim.pause()


## Middle-mouse shove: knock back + damage every zombie in a short arc in front of the player.
func _melee() -> void:
	if _melee_cd > 0.0:
		return
	_melee_cd = melee_cooldown
	if _cam_rig:
		_cam_rig.add_recoil(0.02)                       # little punch on the camera
	var fwd := _cam_rig.get_forward_flat() if _cam_rig else -_model.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return
	fwd = fwd.normalized()
	for z in get_tree().get_nodes_in_group(&"dummy"):
		if not (z is Node3D):
			continue
		var to: Vector3 = (z as Node3D).global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > melee_range or d < 0.01 or fwd.dot(to / d) < 0.25:   # only the front arc, within reach
			continue
		if z.has_method("shove"):
			z.shove(to, melee_knockback)
		if z.has_method("on_hit"):
			z.on_hit(melee_damage, (z as Node3D).global_position + Vector3.UP * 1.2)


## Weapon feel (no clips shipped): a subtle idle sway plus a reload tilt driven by the Ammo autoload,
## applied as rotation about the gun's grip so it stays seated in the hand (origin/position untouched, so
## the aim pipeline that rides the hand bone is unaffected).
func _weapon_pose(delta: float) -> void:
	if _gun == null:
		return
	var ammo := get_node_or_null("/root/Ammo")
	var reloading: bool = ammo != null and ammo.has_method("is_reloading") and ammo.is_reloading()
	_reload_pose = move_toward(_reload_pose, 1.0 if reloading else 0.0, delta * 4.0)
	_sway_phase += delta * 1.6
	var sway := Vector3(sin(_sway_phase) * 0.012, cos(_sway_phase * 0.7) * 0.014, 0.0)
	var tilt := Vector3(deg_to_rad(38.0) * _reload_pose, 0.0, deg_to_rad(10.0) * _reload_pose)
	var pose := gun_offset
	pose.basis = pose.basis * Basis.from_euler(tilt + sway)
	_gun.transform = pose


## Fire all of the current weapon's pellets (1 for most guns, several for the shotgun) as hit-scan rays
## from the camera through screen-centre. Emits `shot` per pellet (for tracers / blood) and a single
## `hit_confirmed` for the best pellet, so headshot / quest counters stay one-per-trigger as before.
func _shoot(def: Dictionary) -> void:
	var cam := _cam_rig.get_camera() if _cam_rig else get_viewport().get_camera_3d()
	if cam == null:
		return
	var pellets := int(def["pellets"])
	var spread: float = def["spread"]
	var rng: float = def["range"]
	var dmg: float = def["damage"]
	var best_point := Vector3.ZERO
	var best_hostile := false
	var any_hit := false
	for i in pellets:
		var r := _fire_ray(cam, spread, rng, dmg)
		shot.emit(r["point"], r["normal"], r["hit"], r["hostile"])
		if r["hostile"] and not best_hostile:
			best_hostile = true
			best_point = r["point"]
			any_hit = true
		elif r["hit"] and not any_hit:
			best_point = r["point"]
			any_hit = true
		if i == 0:
			if r["hit"]:
				_last_hit = "%s @ %.1fm" % [
					"dummy" if r["hostile"] else "world", cam.global_position.distance_to(r["point"])]
			else:
				_last_hit = "miss"
	if any_hit:
		hit_confirmed.emit(best_point, best_hostile)


## One pellet: a hit-scan ray from the camera, optionally jittered by `spread_deg`. Flashes a dummy it
## hits and returns { hit, hostile, point } — point is the impact, or the far ray end on a miss.
func _fire_ray(cam: Camera3D, spread_deg: float, rng: float, damage: float = 0.0) -> Dictionary:
	var from := cam.global_position
	var fdir := -cam.global_transform.basis.z
	if spread_deg > 0.0:
		var ax := cam.global_transform.basis.x.normalized()
		var ay := cam.global_transform.basis.y.normalized()
		fdir = fdir.rotated(ax, deg_to_rad(randf_range(-spread_deg, spread_deg)))
		fdir = fdir.rotated(ay, deg_to_rad(randf_range(-spread_deg, spread_deg)))
	fdir = fdir.normalized()
	var to := from + fdir * rng
	var q := PhysicsRayQueryParameters3D.create(from, to, shoot_mask)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {"hit": false, "hostile": false, "point": to, "normal": Vector3.ZERO}
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	var collider: Object = hit["collider"]
	var hostile := collider is Node and (collider as Node).is_in_group("dummy")
	if hostile and collider.has_method("on_hit"):
		# full damage out to half range, taper toward damage_falloff_min at max range; headshots multiply
		var fall := lerpf(1.0, damage_falloff_min, clampf((from.distance_to(point) / maxf(rng, 1.0) - 0.5) / 0.5, 0.0, 1.0))
		var dmg := damage * fall
		if point.y >= headshot_height:
			dmg *= headshot_mult
		collider.on_hit(dmg, point, normal)
	return {"hit": true, "hostile": hostile, "point": point, "normal": normal}


func _on_anim_finished(anim_name: StringName) -> void:
	# if the recoil window runs to the very end before _physics_process catches FIRE_END, re-settle
	if anim_name == SHOOT_ANIM and _firing:
		_end_fire()


# --- helpers / debug ---
func _first_of_type(n: Node, type_name: String) -> Node:
	if n.is_class(type_name):
		return n
	for c in n.get_children():
		var f := _first_of_type(c, type_name)
		if f != null:
			return f
	return null


func is_aiming() -> bool: return _aiming
func is_firing() -> bool: return _firing
func fire() -> void: _try_fire()   # public entry for the --demo hook
func get_last_hit() -> String: return _last_hit
func get_skeleton() -> Skeleton3D: return _skel
func get_anim_player() -> AnimationPlayer: return _anim
func get_aim_modifier() -> AimModifier: return _aim_mod

# --- weapons ---
func current_weapon() -> Dictionary: return WEAPONS[weapon_index]
func get_weapon_index() -> int: return weapon_index
func weapon_color(i: int) -> Color: return WEAPONS[clampi(i, 0, WEAPONS.size() - 1)]["tracer"]


func weapon_names() -> Array:
	var names := []
	for w in WEAPONS:
		names.append(w["name"])
	return names


func get_muzzle_global_position() -> Vector3:
	if _gun and _gun.muzzle and is_instance_valid(_gun.muzzle):
		return _gun.muzzle.global_position
	return global_position + Vector3.UP * 1.3


## Apply the current weapon: set the player's fire cadence, swap the gun mesh, announce the change.
func _apply_weapon() -> void:
	var def: Dictionary = WEAPONS[weapon_index]
	fire_cooldown = def["cooldown"]
	if _gun:
		_gun.set_weapon(def)
	if _loco_tree:
		# stance follows the weapon: pistol (0) = pistol pack, SMG/shotgun/rifle (1-3) = rifle pack
		_loco_tree.set("parameters/StanceBlend/blend_amount", 0.0 if weapon_index == 0 else 1.0)
	weapon_changed.emit(weapon_index, def["name"])


func _equip(i: int) -> void:
	i = clampi(i, 0, WEAPONS.size() - 1)
	if i == weapon_index:
		return
	weapon_index = i
	_apply_weapon()


func _cycle_weapon(step: int) -> void:
	_equip(wrapi(weapon_index + step, 0, WEAPONS.size()))


func get_debug_text() -> String:
	var pitch_deg := 0.0
	if _cam_rig:
		pitch_deg = rad_to_deg(_cam_rig.get_look_pitch())
	var aim_t := _cam_rig.get_aim_t() if _cam_rig else 0.0
	return "state: %s\naim_t: %.2f\nanim t: %.2f\nspine pitch: %.0f°\nlast hit: %s" % [
		"AIM" if _aiming else "HIP", aim_t, _anim.current_animation_position, pitch_deg, _last_hit]
