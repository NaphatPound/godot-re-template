class_name MutantBrute
extends TargetDummy
## The Underground-act boss: a hulking animated CC0 monster (Quaternius "Blue Demon") that drives its OWN
## baked animations (clips named like "CharacterArmature|Idle/Walk/Run/Punch/Death") — no Mixamo retarget.
## Extends TargetDummy so bullets/blood/HP/the "dummy" group work; also joins "boss". Telegraphed pattern:
## INTRO -> APPROACH (walk) -> WINDUP -> SWIPE (punch) -> RECOVER, plus a periodic CHARGE (run) and a
## GROUND-POUND AoE. Dies playing its Death clip and emits boss_defeated.

signal boss_defeated
signal health_changed(hp: float, max_hp: float)

@export var model_path := "res://model/monsters/demon.glb"
@export var model_scale := 0.62
@export var run_speed := 6.0
@export var charge_damage := 40.0
@export var pound_damage := 34.0
@export var pound_radius := 5.5
@export var charge_cooldown := 7.0
@export var pound_cooldown := 9.0

enum BState { INTRO, APPROACH, WINDUP, SWIPE, CHARGE, POUND, RECOVER, DEAD }

var _model: Node3D
var _skel: Skeleton3D
var _anim: AnimationPlayer
var _cur := ""
var _clips := {}                         # suffix -> full clip name
var _shell: MeshInstance3D
var _state: int = BState.INTRO
var _t := 0.0
var _charge_cd := 6.0
var _pound_cd := 5.0
var _hit_done := false
var _charge_dir := Vector3.ZERO


func _ready() -> void:
	super()
	max_health = 2000.0
	health = max_health
	move_speed = 1.7
	attack_range = 3.2
	attack_damage = 26.0
	aggro_radius = 500.0
	turn_speed = 4.0
	add_to_group(&"boss")
	if _mesh:
		_mesh.visible = false
	_build_model()
	_add_aura()
	_state = BState.INTRO
	_t = 0.0


func _build_model() -> void:
	var ps := load(model_path) as PackedScene
	if ps == null:
		push_error("MutantBrute: cannot load " + model_path); return
	_model = ps.instantiate() as Node3D
	_model.name = "Model"
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)
	_skel = _first_of_type(_model, "Skeleton3D") as Skeleton3D
	_anim = _first_of_type(_model, "AnimationPlayer") as AnimationPlayer
	if _anim == null:
		push_error("MutantBrute: model has no AnimationPlayer"); return
	for suffix in ["Idle", "Walk", "Run", "Punch", "Death", "HitReact"]:
		_clips[suffix] = _find_clip(suffix)
	for loop_name in ["Idle", "Walk", "Run"]:           # locomotion clips should loop
		var c: String = _clips.get(loop_name, "")
		if c != "" and _anim.has_animation(c):
			_anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	_play("Idle")


func on_hit(damage: float = 0.0, at: Vector3 = Vector3.ZERO, normal: Vector3 = Vector3.ZERO) -> void:
	super(damage, at, normal)
	health_changed.emit(maxf(health, 0.0), max_health)


func _physics_process(delta: float) -> void:
	if _state == BState.DEAD:
		return
	_t += delta
	_charge_cd = maxf(0.0, _charge_cd - delta)
	_pound_cd = maxf(0.0, _pound_cd - delta)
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
			_play("Idle")
			_pulse(0.4 + 0.6 * sin(_t * 6.0))
			if _t >= 2.0:
				_go(BState.APPROACH)
		BState.APPROACH:
			_pulse(0.3)
			if player == null:
				velocity.x = 0.0; velocity.z = 0.0
			elif dist <= attack_range:
				_go(BState.WINDUP)
			elif _pound_cd <= 0.0 and dist <= pound_radius * 0.9:
				_go(BState.POUND)
			elif _charge_cd <= 0.0 and dist > 7.0 and dist < 18.0:
				_charge_dir = to / maxf(dist, 0.001)
				_go(BState.CHARGE)
			else:
				var dir := _steer(to / maxf(dist, 0.001))
				velocity.x = dir.x * move_speed
				velocity.z = dir.z * move_speed
				_face(dir, delta)
				_play("Walk")
		BState.WINDUP:
			velocity.x = 0.0; velocity.z = 0.0
			_face(to, delta)
			_play("Idle")
			_pulse(0.5 + 0.5 * sin(_t * 22.0))          # the tell
			if _t >= 0.45:
				_hit_done = false
				_go(BState.SWIPE)
		BState.SWIPE:
			velocity.x = 0.0; velocity.z = 0.0
			if _cur_isnt("Punch"):
				_play("Punch")
			_pulse(0.3)
			if not _hit_done and _t >= 0.45:
				_hit_done = true
				if dist <= attack_range + 0.8:
					_hurt(attack_damage)
			if _t >= 1.1:
				_go(BState.RECOVER)
		BState.CHARGE:
			_play("Run")
			_pulse(0.7 + 0.3 * sin(_t * 26.0))
			velocity.x = _charge_dir.x * run_speed
			velocity.z = _charge_dir.z * run_speed
			_face(_charge_dir, delta * 0.5)
			if not _hit_done and dist <= 2.6:
				_hit_done = true
				_hurt(charge_damage)
			if _t >= 0.9:
				_charge_cd = charge_cooldown
				_go(BState.RECOVER)
		BState.POUND:
			velocity.x = 0.0; velocity.z = 0.0
			_face(to, delta)
			_pulse(0.4 + 0.6 * abs(sin(_t * 14.0)))     # wind up the pound
			_play("Idle")
			if not _hit_done and _t >= 0.7:
				_hit_done = true
				_shockwave()
				if dist <= pound_radius:
					_hurt(pound_damage)
			if _t >= 1.2:
				_pound_cd = pound_cooldown
				_go(BState.RECOVER)
		BState.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
			_play("Idle")
			_pulse(0.2)
			if _t >= 0.8:
				_hit_done = false
				_go(BState.APPROACH)

	move_and_slide()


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
	var death: String = _clips.get("Death", "")
	if death != "" and _anim and _anim.has_animation(death):
		_anim.play(death, 0.1)
		_cur = death
		dur = _anim.get_animation(death).length
	set_physics_process(false)
	boss_defeated.emit()
	get_tree().create_timer(maxf(dur, 1.0) + 1.0).timeout.connect(queue_free)


# --- helpers ---
func _go(s: int) -> void:
	_state = s
	_t = 0.0


func _hurt(amount: float) -> void:
	var stats := get_node_or_null("/root/SurvivalStats")
	if stats and stats.has_method("add_health"):
		stats.add_health(-amount)


func _find_clip(suffix: String) -> String:
	if _anim == null:
		return ""
	for n in _anim.get_animation_list():
		if n == suffix or n.ends_with("|" + suffix):
			return n
	return ""


func _play(suffix: String, blend := 0.2) -> void:
	var c: String = _clips.get(suffix, "")
	if _anim == null or c == "" or _cur == c:
		return
	_cur = c
	_anim.play(c, blend)


func _cur_isnt(suffix: String) -> bool:
	return _cur != _clips.get(suffix, "")


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)


func _add_aura() -> void:
	_shell = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.1
	sm.height = 3.6
	_shell.mesh = sm
	_shell.position = Vector3(0, 1.7, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.05, 0.0, 0.16)
	m.emission_enabled = true
	m.emission = Color(0.9, 0.1, 0.05)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shell.material_override = m
	add_child(_shell)
	var lbl := Label3D.new()
	lbl.text = "MUTANT BRUTE"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 64
	lbl.modulate = Color(1.0, 0.3, 0.2)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0, 0, 0, 0.85)
	lbl.position = Vector3(0, 3.7, 0)
	add_child(lbl)


func _pulse(energy: float) -> void:
	if _shell:
		var m := _shell.material_override as StandardMaterial3D
		if m:
			m.emission_energy_multiplier = clampf(energy, 0.0, 1.5)


## A quick expanding shockwave ring on the ground for the ground-pound.
func _shockwave() -> void:
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = pound_radius
	cyl.bottom_radius = pound_radius
	cyl.height = 0.1
	ring.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.4, 0.1, 0.5)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	ring.scale = Vector3(0.1, 1.0, 0.1)
	ring.position = Vector3(0, 0.1, 0)
	add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector3(1.0, 1.0, 1.0), 0.35)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(ring.queue_free)


func _first_of_type(n: Node, type_name: String) -> Node:
	if n.is_class(type_name):
		return n
	for c in n.get_children():
		var f := _first_of_type(c, type_name)
		if f != null:
			return f
	return null
