class_name MiniBoss
extends TargetDummy
## The Stage-2 boss: the mini-boss model driven by the Creature NPC clips, with a telegraphed attack
## pattern. Extends TargetDummy so bullets/blood/HP/the "dummy" group all work; also joins group "boss".
## Pattern: INTRO roar -> APPROACH (walk) -> WINDUP (telegraph, no damage) -> SWIPE (damage at the contact
## frame, whiffs if dodged) -> RECOVER; periodically a CHARGE (telegraph -> dash -> heavy hit). Dies on 0 HP
## by playing the death clip and emitting `boss_defeated` for the stage director.

signal boss_defeated
signal health_changed(hp: float, max_hp: float)

@export var model_path := "res://model/mini-boss.fbx"
@export var bone_prefix := "mixamorig_"
@export var model_scale := 1.25
@export var run_speed := 5.2                  # charge dash speed
@export var charge_damage := 34.0
@export var charge_cooldown := 7.0

const CLIPS := {
	"idle":   ["res://animation/Creature NPC Pack/mutant idle.fbx", true],
	"walk":   ["res://animation/Creature NPC Pack/mutant walking.fbx", true],
	"run":    ["res://animation/Creature NPC Pack/mutant run.fbx", true],
	"swipe":  ["res://animation/Creature NPC Pack/mutant swiping.fbx", false],
	"roar":   ["res://animation/Creature NPC Pack/mutant flexing muscles.fbx", false],
	"death":  ["res://animation/Creature NPC Pack/mutant dying.fbx", false],
}

enum BState { INTRO, APPROACH, WINDUP, SWIPE, CHARGE, RECOVER, DEAD }

var _model: Node3D
var _skel: Skeleton3D
var _anim: AnimationPlayer
var _cur_anim := ""
var _shell: MeshInstance3D
var _state: int = BState.INTRO
var _t := 0.0                                  # time in the current state
var _charge_cd := 5.0
var _swipe_struck := false
var _charge_struck := false
var _charge_dir := Vector3.ZERO


func _ready() -> void:
	super()
	max_health = 1200.0
	health = max_health
	move_speed = 1.5
	attack_range = 2.8
	attack_damage = 22.0
	aggro_radius = 400.0
	add_to_group(&"boss")
	if _mesh:
		_mesh.visible = false
	_build_model()
	_add_aura()
	_state = BState.INTRO
	_t = 0.0
	_play("roar", 0.1)


func _build_model() -> void:
	var ps := load(model_path) as PackedScene
	if ps == null:
		push_error("MiniBoss: cannot load " + model_path); return
	_model = ps.instantiate() as Node3D
	_model.name = "Model"
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)
	_skel = _first_of_type(_model, "Skeleton3D") as Skeleton3D
	_anim = _first_of_type(_model, "AnimationPlayer") as AnimationPlayer
	if _anim == null:
		push_error("MiniBoss: model has no AnimationPlayer"); return
	for n in CLIPS:
		var e: Array = CLIPS[n]
		MixamoRetarget.merge_clip(_anim, e[0], n, e[1], bone_prefix, true)


## Bullets still chip HP via the inherited on_hit; we just broadcast the new total for the boss HUD bar.
func on_hit(damage: float = 0.0, at: Vector3 = Vector3.ZERO, normal: Vector3 = Vector3.ZERO) -> void:
	super(damage, at, normal)
	health_changed.emit(maxf(health, 0.0), max_health)


func _physics_process(delta: float) -> void:
	if _state == BState.DEAD:
		return
	_t += delta
	_charge_cd = maxf(0.0, _charge_cd - delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var player := _get_player()
	var to := Vector3.ZERO
	var dist := 999.0
	if player:
		to = player.global_position - global_position
		to.y = 0.0
		dist = to.length()

	match _state:
		BState.INTRO:
			velocity.x = 0.0; velocity.z = 0.0
			_pulse_shell(0.4 + 0.6 * sin(_t * 6.0))
			if _t >= 2.2:
				_go(BState.APPROACH)
		BState.APPROACH:
			_pulse_shell(0.25)
			if player == null:
				velocity.x = 0.0; velocity.z = 0.0
			elif dist <= attack_range:
				_go(BState.WINDUP)
			elif _charge_cd <= 0.0 and dist > 6.0 and dist < 16.0:
				_charge_dir = to / maxf(dist, 0.001)
				_go(BState.CHARGE)
			else:
				var dir := _steer(to / maxf(dist, 0.001))
				velocity.x = dir.x * move_speed
				velocity.z = dir.z * move_speed
				_face(dir, delta)
				_play("walk")
		BState.WINDUP:
			velocity.x = 0.0; velocity.z = 0.0
			_face(to, delta)
			_pulse_shell(0.5 + 0.5 * sin(_t * 22.0))    # fast red flash = the tell
			_play("idle", 0.05)
			if _t >= 0.5:
				_swipe_struck = false
				_go(BState.SWIPE)
		BState.SWIPE:
			velocity.x = 0.0; velocity.z = 0.0
			_pulse_shell(0.3)
			if _cur_anim != "swipe":
				_play("swipe", 0.05)
			if not _swipe_struck and _t >= 0.55:
				_swipe_struck = true
				if dist <= attack_range + 0.6:
					_hurt_player(attack_damage)
			if _t >= 1.3:
				_go(BState.RECOVER)
		BState.CHARGE:
			_pulse_shell(0.7 + 0.3 * sin(_t * 26.0))
			_play("run", 0.1)
			velocity.x = _charge_dir.x * run_speed
			velocity.z = _charge_dir.z * run_speed
			_face(_charge_dir, delta * 0.5)
			if not _charge_struck and dist <= 2.2:
				_charge_struck = true
				_hurt_player(charge_damage)
			if _t >= 0.85:
				_charge_cd = charge_cooldown
				_go(BState.RECOVER)
		BState.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
			_pulse_shell(0.2)
			_play("idle")
			if _t >= 0.9:
				_charge_struck = false
				_go(BState.APPROACH)

	move_and_slide()


func _go(s: int) -> void:
	_state = s
	_t = 0.0


func _hurt_player(amount: float) -> void:
	var stats := get_node_or_null("/root/SurvivalStats")
	if stats and stats.has_method("add_health"):
		stats.add_health(-amount)


func _die() -> void:
	if _dead:
		return
	_dead = true
	_state = BState.DEAD
	remove_from_group(&"dummy")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	health_changed.emit(0.0, max_health)
	if _shell:
		_shell.visible = false
	var dur := 3.0
	if _anim and _anim.has_animation("death"):
		_anim.play("death", 0.1)
		_cur_anim = "death"
		dur = _anim.get_animation("death").length
	set_physics_process(false)
	boss_defeated.emit()
	get_tree().create_timer(maxf(dur, 1.0) + 1.0).timeout.connect(queue_free)


# --- helpers ---
func _play(name: String, blend := 0.2) -> void:
	if _anim == null or _cur_anim == name or not _anim.has_animation(name):
		return
	_cur_anim = name
	_anim.play(name, blend)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)


func _add_aura() -> void:
	_shell = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.7 * model_scale
	sm.height = 2.4 * model_scale
	_shell.mesh = sm
	_shell.position = Vector3(0.0, 1.1 * model_scale, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.0, 0.0, 0.18)
	m.emission_enabled = true
	m.emission = Color(0.9, 0.05, 0.05)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shell.material_override = m
	add_child(_shell)
	var lbl := Label3D.new()
	lbl.text = "MINI-BOSS"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 64
	lbl.modulate = Color(1.0, 0.25, 0.25)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0, 0, 0, 0.85)
	lbl.position = Vector3(0.0, 2.6 * model_scale, 0.0)
	add_child(lbl)


func _pulse_shell(energy: float) -> void:
	if _shell == null:
		return
	var m := _shell.material_override as StandardMaterial3D
	if m:
		m.emission_energy_multiplier = clampf(energy, 0.0, 1.5)


func _first_of_type(n: Node, type_name: String) -> Node:
	if n.is_class(type_name):
		return n
	for c in n.get_children():
		var f := _first_of_type(c, type_name)
		if f != null:
			return f
	return null
