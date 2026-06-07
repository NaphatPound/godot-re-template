class_name CombatDirector
extends Node
## Stage-1 zombie FIELD (a per-scene node, not an autoload). Places a fixed set of dormant zombies along
## the player's route ONCE — there is NO respawning. Each zombie holds its post and only wakes + attacks
## when the player walks into its area (see AnimZombie's trigger_radius / leash_radius): the player goes to
## the zombies, not the other way around. The director just spawns the field and tracks the survivors.

@export var field_count := 5
@export var trigger_radius := 3.0     # 360 proximity wake (only used when the zombie can't SEE the player)
@export var vision_range := 14.0       # zombies hunt the player on sight within this (line-of-sight)
@export var attack_damage := 9.0       # a bit more lethal than the default shamble
@export var hear_radius := 22.0        # zombies this close to a gunshot go investigate it
@export var near_dist := 5.0           # nearest a zombie is placed to the centre (clear of the boss trigger)
@export var spread := 2.4              # lateral scatter across the road

var _player: Node3D
var _container: Node
var _zombie_ps: PackedScene
var _center := Vector3.ZERO
var _active: Array = []
var _spawned := 0


func _enter_tree() -> void:
	add_to_group(&"combat_director")


## Place the fixed field along the player's road, from near the centre out toward the spawn end.
func setup_field(player: Node3D, container: Node, zombie_ps: PackedScene,
		road_axis: Vector3, center: Vector3) -> void:
	_player = player
	_container = container
	_zombie_ps = zombie_ps
	_center = center
	if _zombie_ps == null or _player == null:
		return
	# zombies near a gunshot go investigate it
	if _player.has_signal("fired") and not _player.fired.is_connected(_on_player_fired):
		_player.fired.connect(_on_player_fired)
	var dir_out := -road_axis.normalized()                 # centre -> player spawn
	var perp := road_axis.cross(Vector3.UP)
	perp = perp.normalized() if perp.length() > 0.01 else Vector3.RIGHT
	# keep the nearest zombie well outside the player's trigger area so nothing wakes at spawn
	var far_dist: float = maxf(player.global_position.distance_to(center) - 5.0, near_dist + 4.0)
	for i in field_count:
		var d := lerpf(near_dist, far_dist, float(i) / maxf(field_count - 1, 1))
		var lateral := (spread if i % 2 == 0 else -spread) * randf_range(0.55, 1.0)
		var pos := center + dir_out * d + perp * lateral
		_spawn_at(pos, i)


## Place a fixed field at explicit world positions (for the underground corridors / arenas).
func setup_at(player: Node3D, container: Node, zombie_ps: PackedScene, positions: Array) -> void:
	_player = player
	_container = container
	_zombie_ps = zombie_ps
	if _zombie_ps == null or _player == null:
		return
	if _player.has_signal("fired") and not _player.fired.is_connected(_on_player_fired):
		_player.fired.connect(_on_player_fired)
	for i in positions.size():
		_spawn_at(positions[i], i)


func _spawn_at(pos: Vector3, i: int) -> void:
	var z = _zombie_ps.instantiate()
	if i % 2 == 1:                                          # alternate the two zombie models for variety
		z.model_path = "res://model/zombie-001.fbx"
		z.bone_prefix = "mixamorig5_"
	z.trigger_radius = trigger_radius
	z.vision_range = vision_range
	z.attack_damage = attack_damage
	z.position = pos
	_container.add_child(z)
	_active.append(z)
	_spawned += 1


## A gunshot: zombies within hear_radius of the player go investigate the shot's position.
func _on_player_fired() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var pp: Vector3 = _player.global_position
	for z in _active:
		if is_instance_valid(z) and not z._dead and z.has_method("hear_sound"):
			if z.global_position.distance_to(pp) <= hear_radius:
				z.hear_sound(pp)


## Survivors still in the field.
func active_count() -> int:
	_active = _active.filter(func(z): return is_instance_valid(z) and not z._dead)
	return _active.size()


func on_zombie_died(z: Node) -> void:
	_active.erase(z)
