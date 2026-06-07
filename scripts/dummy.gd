class_name TargetDummy
extends CharacterBody3D
## A hostile zombie. Lives on the "dummy" physics layer (4) and the "dummy" group; flashes red when the
## player's hit-scan ray calls on_hit(). It slowly shambles toward the player and claws at them when it
## gets close, draining the player's health (SurvivalStats). Collides with the world (layer 1) only, so
## it walks on the ground and is stopped by walls/barricades, but never shoves the player around.

@onready var _mesh: MeshInstance3D = $Mesh

@export var max_health := 70.0         ## bullets chip this down; at 0 the zombie dies (~3 pistol shots)
@export var move_speed := 1.2          ## metres/sec — a slow shamble toward the player
@export var attack_range := 1.5        ## stop and attack once within this distance
@export var attack_damage := 6.0       ## player health drained per claw
@export var attack_interval := 1.2     ## seconds between claws
@export var gravity := 20.0
@export var turn_speed := 6.0          ## how fast it rotates to face the player
@export var aggro_radius := 22.0       ## idle until the player comes within this — or until you're loud

var health := 70.0
var _mat: StandardMaterial3D
var _flash := 0.0
var _attack_cd := 0.0
var _dead := false
var _alerted := false                  # once it notices you it keeps coming
var _stagger_t := 0.0                  # brief flinch after being hit/shoved (no advance)
var _knockback := Vector3.ZERO         # decaying push-back velocity from a hit/shove
var _player: Node3D = null
const BASE := Color(0.80, 0.76, 0.62)
const HIT := Color(1.0, 0.22, 0.22)


func _ready() -> void:
	add_to_group("dummy")
	health = max_health
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = BASE
	if _mesh:
		_mesh.material_override = _mat


## Take a hit. `damage` > 0 (bullets) chips health and dies at 0, popping a damage number at `at` and
## playing impact/death audio. `damage` == 0 (traps / grenades / fire / ally, which free the body
## themselves) just flashes red. Backwards-compatible: existing callers invoke on_hit() with no args.
func on_hit(damage: float = 0.0, at: Vector3 = Vector3.ZERO, normal: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	_flash = 1.0
	if damage <= 0.0:
		return
	_alerted = true                                    # being shot always wakes it up
	health -= damage
	_spawn_blood(damage, at, normal)
	var za := get_node_or_null("/root/ZombieAudio")
	if health <= 0.0:
		if za and za.has_method("death"):
			za.death()
		_die()
		return
	if za and za.has_method("hit"):
		za.hit()
	# flinch + a small shove away from the shooter
	_stagger_t = maxf(_stagger_t, 0.18)
	var pl := _get_player()
	if pl:
		var d: Vector3 = global_position - pl.global_position
		d.y = 0.0
		if d.length() > 0.01:
			_knockback = d.normalized() * 2.5


## Knock this zombie back (player melee / shove): a stronger flinch + push along `dir`.
func shove(dir: Vector3, strength: float) -> void:
	if _dead:
		return
	dir.y = 0.0
	if dir.length() > 0.01:
		_knockback = dir.normalized() * strength
	_stagger_t = maxf(_stagger_t, 0.3)
	_alerted = true


func _physics_process(delta: float) -> void:
	# hit flash fade
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - 2.5 * delta)
		_mat.albedo_color = BASE.lerp(HIT, _flash)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_stagger_t = maxf(0.0, _stagger_t - delta)

	# gravity keeps the shambler planted on the ground
	velocity.y = velocity.y - gravity * delta if not is_on_floor() else 0.0

	# flinching from a hit/shove — slide back, don't advance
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
		move_and_slide()
		return

	var to_player: Vector3 = target.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if dist <= attack_range:
		# close enough — stop and claw on a cooldown
		velocity.x = 0.0
		velocity.z = 0.0
		_try_attack()
	elif _is_aggroed(dist):
		# shamble toward the player (steering around walls) and turn to face the heading
		var dir := _steer(to_player / maxf(dist, 0.001))
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), turn_speed * delta)
	else:
		# hasn't noticed the player yet — stand idle
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()


## Aggro once the player is near OR the player is loud (NoiseMeter); stays alerted after that.
func _is_aggroed(dist: float) -> bool:
	if _alerted:
		return true
	if dist <= aggro_radius:
		_alerted = true
		return true
	var nm := get_node_or_null("/root/NoiseMeter")
	if nm and nm.has_method("is_loud") and nm.is_loud():
		_alerted = true
		return true
	return false


## Cheap obstacle avoidance: if a wall is right ahead, veer around it. (Full NavMesh would be the upgrade
## for a complex map; on this open arena a forward whisker is enough to keep them off the few walls.)
func _steer(dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var eye := global_position + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 1.3, 1)   # world layer only
	q.exclude = [get_rid()]
	if space.intersect_ray(q).is_empty():
		return dir
	for ang in [55.0, -55.0, 90.0, -90.0]:
		var alt := dir.rotated(Vector3.UP, deg_to_rad(ang))
		var q2 := PhysicsRayQueryParameters3D.create(eye, eye + alt * 1.3, 1)
		q2.exclude = [get_rid()]
		if space.intersect_ray(q2).is_empty():
			return alt
	return dir


func _try_attack() -> void:
	if _attack_cd > 0.0:
		return
	_attack_cd = attack_interval
	_flash = 1.0   # brief red lunge cue
	# quick lunge: snap the body forward (local +Z faces the player) then settle — a visible strike
	if _mesh:
		var t := create_tween()
		t.tween_property(_mesh, "position:z", 0.4, 0.08)
		t.tween_property(_mesh, "position:z", 0.0, 0.18)
	var stats := get_node_or_null("/root/SurvivalStats")
	if stats and stats.has_method("add_health"):
		stats.add_health(-attack_damage)
	var za := get_node_or_null("/root/ZombieAudio")
	if za and za.has_method("attack"):
		za.attack()


## Killed by gunfire: leave the "dummy" group (Bloodstains' group-diff drops a stain here, combat systems
## stop tracking it), switch off collision + AI, then topple over, sink and fade before freeing.
func _die() -> void:
	_dead = true
	remove_from_group("dummy")
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	if _mat:
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(self, "rotation:x", deg_to_rad(88.0), 0.6)      # topple over
	t.tween_property(self, "position:y", position.y - 0.5, 1.2)      # sink into the ground
	if _mat:
		t.tween_property(_mat, "albedo_color:a", 0.0, 1.2)           # fade out
	t.set_parallel(false)
	t.tween_callback(queue_free)


## Spawn a blood splatter scaled by the hit's damage (bigger hit -> more blood), routed through the
## BloodFX pool so rapid / shotgun fire stays capped. Covers bullets and melee alike.
func _spawn_blood(damage: float, at: Vector3, normal: Vector3) -> void:
	if at == Vector3.ZERO:
		at = global_position + Vector3.UP * 1.2
	var bfx := get_node_or_null("/root/BloodFX")
	if bfx and bfx.has_method("spawn"):
		bfx.spawn(at, normal, clampf(damage / 30.0, 0.5, 3.0))


func _get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	return _player
