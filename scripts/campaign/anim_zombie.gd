class_name AnimZombie
extends TargetDummy
## An animated campaign zombie. Extends TargetDummy so the whole combat contract is free — on_hit / shove /
## HP / blood / group "dummy" / the player's hit-scan + melee all work unchanged. We replace the capsule
## with the imported Mixamo model (zombie-002 or zombie-001) driven by the Scary Zombie clips and give it a
## perception-based AI:
##   WANDER     — unaware: shamble around its post.
##   (sight)    — if it has line-of-sight to the player within vision_range, it HUNTS the player down to
##                kill (no leash/area limit). Sight always wins.
##   (area)     — if it can't SEE the player but the player gets within trigger_radius (sneaks up / behind
##                cover), it wakes too.
##   INVESTIGATE— heard a gunshot nearby (CombatDirector calls hear_sound): walk to the shot position.
##   CHASE      — pursue + attack; gives up after losing the player for forget_time, back to WANDER.
## zombie-001 uses `mixamorig5_` bones; pass that as bone_prefix and the clips are remapped on load.

@export var model_path := "res://model/zombie-002.fbx"
@export var bone_prefix := "mixamorig_"          # "mixamorig5_" for zombie-001
@export var run_speed := 2.8                       # chase speed
@export var run_distance := 4.0                    # run when farther than this while chasing, else walk
@export var vision_range := 14.0                   # sees the player within this IF line-of-sight is clear
@export var trigger_radius := 3.0                  # 360 proximity wake for when it can't SEE the player
@export var wander_radius := 5.0                   # how far it roams around its post when unaware
@export var wander_speed := 0.8                    # slow shamble while wandering
@export var forget_time := 4.0                     # give up the chase after losing the player this long
@export var scream_time := 1.0

const CLIPS := {
	"idle":   ["res://animation/Scary Zombie Pack/zombie idle.fbx", true],
	"walk":   ["res://animation/Scary Zombie Pack/zombie walk.fbx", true],
	"run":    ["res://animation/Scary Zombie Pack/zombie run.fbx", true],
	"attack": ["res://animation/Scary Zombie Pack/zombie attack.fbx", false],
	"scream": ["res://animation/Scary Zombie Pack/zombie scream.fbx", false],
	"death":  ["res://animation/Scary Zombie Pack/zombie death.fbx", false],
}

enum State { WANDER, INVESTIGATE, CHASE }

var _model: Node3D
var _skel: Skeleton3D
var _anim: AnimationPlayer
var _cur_anim := ""
var _director: Node
var _state: int = State.WANDER
var _home := Vector3.ZERO
var _wander_target := Vector3.ZERO
var _wander_wait := 0.0
var _heard := false
var _heard_pos := Vector3.ZERO
var _invest_t := 0.0
var _lost_t := 0.0
var _intro_t := -1.0                                # >=0 while playing the wake-up scream
var _did_scream := false


func _ready() -> void:
	super()
	if _mesh:
		_mesh.visible = false
	_build_model()
	_home = global_position
	_pick_wander_target()
	_director = get_tree().get_first_node_in_group(&"combat_director")
	_set_anim("idle", 0.0)


func _build_model() -> void:
	var ps := load(model_path) as PackedScene
	if ps == null:
		push_error("AnimZombie: cannot load " + model_path); return
	_model = ps.instantiate() as Node3D
	_model.name = "Model"
	add_child(_model)
	_skel = _first_of_type(_model, "Skeleton3D") as Skeleton3D
	_anim = _first_of_type(_model, "AnimationPlayer") as AnimationPlayer
	if _anim == null:
		push_error("AnimZombie: model has no AnimationPlayer"); return
	for n in CLIPS:
		var entry: Array = CLIPS[n]
		MixamoRetarget.merge_clip(_anim, entry[0], n, entry[1], bone_prefix, true)


## A gunshot was heard near this zombie (called by the CombatDirector off the player's `fired` signal):
## go investigate where it came from — unless already hunting.
func hear_sound(pos: Vector3) -> void:
	if _dead or _state == State.CHASE:
		return
	_heard = true
	_heard_pos = pos


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_stagger_t = maxf(0.0, _stagger_t - delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	# flinch / knockback from a hit or shove
	if _stagger_t > 0.0 or _knockback.length() > 0.05:
		velocity.x = _knockback.x
		velocity.z = _knockback.z
		_knockback = _knockback.move_toward(Vector3.ZERO, 12.0 * delta)
		move_and_slide()
		return

	var target := _get_player()
	if target == null:
		velocity.x = 0.0
		velocity.z = 0.0
		_set_anim("idle")
		move_and_slide()
		return

	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var sees := _can_see_player(target, dist)
	var noticed := sees or dist <= trigger_radius or _alerted

	# wake-up scream (rooted), plays once at the start of a hunt
	if _intro_t >= 0.0:
		_intro_t += delta
		velocity.x = 0.0
		velocity.z = 0.0
		_face(to, delta)
		if _intro_t >= scream_time:
			_intro_t = -2.0
		move_and_slide()
		return

	match _state:
		State.WANDER:
			if noticed:
				_begin_chase()
			elif _heard:
				_state = State.INVESTIGATE
				_invest_t = 0.0
			else:
				_do_wander(delta)
		State.INVESTIGATE:
			if noticed:
				_begin_chase()
			else:
				_do_investigate(delta)
		State.CHASE:
			if sees or dist <= trigger_radius:
				_lost_t = 0.0
			else:
				_lost_t += delta
			if _lost_t > forget_time:
				_end_chase()
			else:
				_do_chase(delta, to, dist)

	move_and_slide()


func _do_wander(delta: float) -> void:
	var to_t := _wander_target - global_position
	to_t.y = 0.0
	if to_t.length() < 0.6:
		velocity.x = 0.0
		velocity.z = 0.0
		_set_anim("idle")
		_wander_wait -= delta
		if _wander_wait <= 0.0:
			_pick_wander_target()
	else:
		var dir := _steer(to_t.normalized())
		velocity.x = dir.x * wander_speed
		velocity.z = dir.z * wander_speed
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)
		_set_anim("walk")


func _do_investigate(delta: float) -> void:
	_invest_t += delta
	var to_s := _heard_pos - global_position
	to_s.y = 0.0
	if to_s.length() < 1.6 or _invest_t > 8.0:
		_heard = false
		_state = State.WANDER
		_pick_wander_target()
		velocity.x = 0.0
		velocity.z = 0.0
		_set_anim("idle")
		return
	var dir := _steer(to_s.normalized())
	velocity.x = dir.x * move_speed
	velocity.z = dir.z * move_speed
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)
	_set_anim("walk")


func _do_chase(delta: float, to: Vector3, dist: float) -> void:
	if dist <= attack_range:
		velocity.x = 0.0
		velocity.z = 0.0
		_face(to, delta)
		_attack()
	else:
		var dir := _steer(to / maxf(dist, 0.001))
		var spd := run_speed if dist > run_distance else move_speed
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)
		_set_anim("run" if spd >= run_speed else "walk")


## Clear line of sight to the player within vision_range (360°; cover/buildings block it). The player is on
## layer 2, so a world-layer-1 ray that reaches them unobstructed = visible.
func _can_see_player(target: Node3D, dist: float) -> bool:
	if dist > vision_range:
		return false
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.2
	var to := target.global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()


func _begin_chase() -> void:
	_state = State.CHASE
	_lost_t = 0.0
	_heard = false
	if not _did_scream:
		_did_scream = true
		_intro_t = 0.0
		if _anim and _anim.has_animation("scream"):
			_anim.play("scream", 0.1)
			_cur_anim = "scream"
		var za := get_node_or_null("/root/ZombieAudio")
		if za and za.has_method("attack"):
			za.attack()


func _end_chase() -> void:
	_state = State.WANDER
	_alerted = false
	_did_scream = false
	_heard = false
	_pick_wander_target()
	velocity.x = 0.0
	velocity.z = 0.0
	_set_anim("idle")


func _pick_wander_target() -> void:
	var a := randf() * TAU
	var r := randf_range(1.0, wander_radius)
	_wander_target = _home + Vector3(cos(a) * r, 0.0, sin(a) * r)
	_wander_wait = randf_range(1.2, 3.0)


## Claw the player: play the attack clip and deal damage partway through (a dodgeable telegraph).
func _attack() -> void:
	if _attack_cd > 0.0:
		return
	_attack_cd = maxf(attack_interval, 1.8)
	if _anim and _anim.has_animation("attack"):
		_anim.play("attack", 0.1)
		_cur_anim = "attack"
	var za := get_node_or_null("/root/ZombieAudio")
	if za and za.has_method("attack"):
		za.attack()
	get_tree().create_timer(0.5).timeout.connect(_deal_claw)


func _deal_claw() -> void:
	if _dead:
		return
	var pl := _get_player()
	if pl == null or global_position.distance_to(pl.global_position) > attack_range + 0.7:
		return
	var stats := get_node_or_null("/root/SurvivalStats")
	if stats and stats.has_method("add_health"):
		stats.add_health(-attack_damage)


## Killed: keep the group/collision teardown, tell the director, play the death clip, then sink and free.
func _die() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("dummy")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	if _director and _director.has_method("on_zombie_died"):
		_director.on_zombie_died(self)
	var dur := 2.0
	if _anim and _anim.has_animation("death"):
		_anim.play("death", 0.05)
		_cur_anim = "death"
		dur = _anim.get_animation("death").length
	set_physics_process(false)
	get_tree().create_timer(maxf(dur, 0.5)).timeout.connect(_sink_and_free)


func _sink_and_free() -> void:
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 1.0, 1.0)
	tw.tween_callback(queue_free)


# --- helpers ---
func _set_anim(name: String, blend := 0.15) -> void:
	if _anim == null or _cur_anim == name or not _anim.has_animation(name):
		return
	_cur_anim = name
	_anim.play(name, blend)


func _face(to: Vector3, delta: float) -> void:
	if to.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), turn_speed * delta)


func _first_of_type(n: Node, type_name: String) -> Node:
	if n.is_class(type_name):
		return n
	for c in n.get_children():
		var f := _first_of_type(c, type_name)
		if f != null:
			return f
	return null
