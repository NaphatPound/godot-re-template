class_name GBox
extends RefCounted
## Tiny greybox primitive kit shared by the underground stage builders: materials, visual boxes, solid
## (collidable) boxes, invisible walls, and a glossy water/floor plane. Static helpers that add to a parent.

static func mat(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


## Visual-only box (no collision); scaled unit-ish box via BoxMesh.size.
static func visual(parent: Node, size: Vector3, pos: Vector3, m: Material, rot := Basis()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.transform = Transform3D(rot, pos)
	parent.add_child(mi)
	return mi


## Solid box: StaticBody3D on world layer 1 (mesh + matching box collider).
static func solid(parent: Node, size: Vector3, pos: Vector3, m: Material, rot := Basis()) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(rot, pos)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


## Invisible collision wall (no mesh) — keeps the player in bounds.
static func wall(parent: Node, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


## A glossy, slightly transparent water/wet-floor plane (no collision) — low roughness so SSR reflects.
static func water(parent: Node, center: Vector3, size: Vector2, color := Color(0.06, 0.10, 0.10, 0.85)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.05
	m.metallic = 0.3
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.position = center
	parent.add_child(mi)
	return mi
