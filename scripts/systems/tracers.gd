extends Node
## Tracers (autoload) — draws a glowing bullet streak from the gun muzzle to each pellet's impact point
## (or to where the bullet flew off on a miss). Lazily connects to the player's per-pellet `shot` signal
## and reads the muzzle position + the active weapon's tracer colour from the player. Additive / visual.

@export var max_tracers := 40

var _player: Node = null
var _tracers: Array = []


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var p := get_tree().get_first_node_in_group(&"player")
		if p and p.has_signal("shot") and not p.shot.is_connected(_on_shot):
			p.shot.connect(_on_shot)
			_player = p


func _on_shot(point: Vector3, _normal: Vector3, _hit: bool, _hostile: bool) -> void:
	if _player == null:
		return
	var parent := get_tree().current_scene
	if parent == null:
		parent = _player.get_parent()
	if parent == null:
		return

	var from := _muzzle()
	var color := Color(1.0, 0.9, 0.5)
	if _player.has_method("current_weapon"):
		color = _player.current_weapon().get("tracer", color)

	_tracers = _tracers.filter(func(t): return is_instance_valid(t))
	if _tracers.size() >= max_tracers:
		var oldest = _tracers.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var tr := TracerNode.new()
	parent.add_child(tr)
	tr.setup(from, point, color)
	_tracers.append(tr)


func _muzzle() -> Vector3:
	if _player and _player.has_method("get_muzzle_global_position"):
		return _player.get_muzzle_global_position()
	return Vector3.ZERO
