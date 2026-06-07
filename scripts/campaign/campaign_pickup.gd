class_name CampaignPickup
extends Area3D
## A walk-over campaign pickup: ammo (adds 9mm to the bag) or health. Spins + bobs + glows, grants on
## touch, then pops and frees. Detects the player (collision layer 2). Instanced by the stage directors.

enum Kind { AMMO, HEALTH }

@export var kind: Kind = Kind.AMMO
@export var amount := 60

var _t := 0.0
var _taken := false
var _vis: Node3D


func _ready() -> void:
	add_to_group(&"campaign_pickup")
	collision_layer = 0
	collision_mask = 2                       # detect the player (layer 2)
	monitoring = true
	_build()
	body_entered.connect(_on_body)


func _build() -> void:
	var col := Color(0.95, 0.82, 0.25) if kind == Kind.AMMO else Color(0.3, 0.95, 0.45)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	_vis = Node3D.new()
	_vis.position = Vector3(0, 0.7, 0)
	add_child(_vis)
	if kind == Kind.AMMO:
		_vis.add_child(_box(Vector3(0.38, 0.34, 0.5), mat))     # ammo crate
	else:
		_vis.add_child(_box(Vector3(0.52, 0.16, 0.16), mat))    # red-cross "+"
		_vis.add_child(_box(Vector3(0.16, 0.52, 0.16), mat))
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.0
	cs.shape = sp
	cs.position = Vector3(0, 0.7, 0)
	add_child(cs)
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = 3.5
	l.light_energy = 1.4
	l.shadow_enabled = false
	l.position = Vector3(0, 0.7, 0)
	add_child(l)


func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi


func _process(delta: float) -> void:
	_t += delta
	if _vis:
		_vis.rotation.y = _t * 2.0
		_vis.position.y = 0.7 + sin(_t * 3.0) * 0.09


func _on_body(body: Node) -> void:
	if _taken or not body.is_in_group(&"player"):
		return
	_taken = true
	if kind == Kind.AMMO:
		var inv := get_node_or_null("/root/Inventory")
		if inv and inv.has_method("add"):
			inv.add(&"ammo_9mm", amount)
	else:
		var ss := get_node_or_null("/root/SurvivalStats")
		if ss and ss.has_method("add_health"):
			ss.add_health(amount)
	set_deferred("monitoring", false)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 1.5, 0.10)
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.12)   # not exactly 0 (avoids a singular-basis warning)
	tw.tween_callback(queue_free)
