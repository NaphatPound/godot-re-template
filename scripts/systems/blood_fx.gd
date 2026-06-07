extends Node
## BloodFX (autoload) — a small pooled spawner of blood splatters. Zombies call spawn() from their on_hit
## when damaged (bullets / melee), passing an intensity scaled by the hit's damage, so a big hit throws
## more blood. Capped + oldest-recycled so shotgun / rapid fire can't flood the scene. Additive / key-free.
## (Persistent ground decals on death are handled separately by Bloodstains.)

@export var max_bursts := 24

var _bursts: Array = []


## Spawn a blood splatter at a world point. `normal` orients the splat onto the body (Vector3.ZERO ->
## a camera-facing fallback). `intensity` (~0.5..3) scales the splat size + droplet count.
func spawn(point: Vector3, normal: Vector3, intensity: float = 1.0) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		var pl := get_tree().get_first_node_in_group(&"player")
		parent = pl.get_parent() if pl else null
	if parent == null:
		return
	_bursts = _bursts.filter(func(b): return is_instance_valid(b))
	if _bursts.size() >= max_bursts:
		var oldest = _bursts.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var burst := BloodBurstNode.new()
	parent.add_child(burst)
	burst.setup(point, normal, intensity)
	_bursts.append(burst)
