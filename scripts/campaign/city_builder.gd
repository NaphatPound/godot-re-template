class_name CityBuilder
extends Node3D
## Procedurally greyboxes the Stage-1 zombie city in _ready from a tiny shared set of meshes/materials.
## A 4-way intersection with tall condo towers clustered at the centre and a stalled traffic jam down each
## road. Small footprint (~70 m across) but it FEELS big: the tall buildings block the sightline down every
## road and the fog (set on the scene's WorldEnvironment) hides the edges, so you can't tell how compact it
## is. Render-cheap for GL Compatibility / web: shared building resources, instanced free CC0 low-poly cars
## (Quaternius), no per-streetlight real lights, and only a handful of skinned zombies on screen.
##
## After _ready: `player_spawns` (4 Transform3D road ends), `zombie_anchors` (Array[Vector3] along the
## roads), and `center` (Vector3.ZERO) are available for the stage director.

const PLAZA_HALF := 7.0      # half-width of the central square
const ROAD_HALF_W := 4.0     # half-width of each road
const ROAD_LEN := 26.0       # road length from the plaza edge outward
const SIDEWALK_W := 1.6

## Free CC0 low-poly cars (Quaternius, via poly.pizza). Instanced for the traffic jam, one fitted collider
## each. CAR_SIZE ≈ each model's measured bounding box (for the collider).
const CAR_SCENES := {
	"car": preload("res://model/cars/car.glb"),
	"suv": preload("res://model/cars/suv.glb"),
	"pickup": preload("res://model/cars/pickup.glb"),
	"broken": preload("res://model/cars/broken.glb"),
	"police": preload("res://model/cars/police.glb"),
	"sports": preload("res://model/cars/sports.glb"),
}
const CAR_ORDER := ["car", "police", "suv", "sports", "car", "pickup", "suv", "broken"]
const CAR_SIZE := {
	"car": Vector3(1.7, 1.2, 3.4),
	"suv": Vector3(2.1, 1.5, 4.2),
	"pickup": Vector3(2.3, 1.85, 5.2),
	"broken": Vector3(2.6, 1.8, 5.5),
	"police": Vector3(2.0, 1.55, 4.4),
	"sports": Vector3(2.0, 1.15, 4.2),
}
const MAX_FIRES := 8         # cap burning cars (each fire = particles + a light)

## Free CC0 street props (Quaternius/Kenney via poly.pizza) scattered for detail. The bigger ones get a
## box collider (value = its size); the rest are walk-over decoration.
const PROP_SCENES := {
	"barrel": preload("res://model/props/barrel.glb"),
	"cone": preload("res://model/props/cone.glb"),
	"dumpster": preload("res://model/props/dumpster.glb"),
	"barrier": preload("res://model/props/barrier.glb"),
	"debris": preload("res://model/props/debris.glb"),
	"trashcan": preload("res://model/props/trashcan.glb"),
}
const PROP_SCALE := {        # a couple of models import oversized; normalise to street scale
	"barrel": 0.9, "cone": 1.0, "dumpster": 0.5, "barrier": 1.0, "debris": 1.0, "trashcan": 0.7,
}
const PROP_COLLIDE := {      # final world-space box sizes (after PROP_SCALE)
	"barrel": Vector3(0.95, 1.2, 0.95),
	"dumpster": Vector3(1.6, 1.65, 1.3),
	"barrier": Vector3(1.55, 0.8, 0.78),
}
const PROP_SCATTER := ["barrel", "cone", "trashcan", "debris", "barrel", "dumpster", "cone", "barrier"]

var center := Vector3.ZERO
var player_spawns: Array[Transform3D] = []
var zombie_anchors: Array[Vector3] = []

var _mat_road: StandardMaterial3D
var _mat_walk: StandardMaterial3D
var _mat_curb: StandardMaterial3D
var _mat_bld: Array[StandardMaterial3D] = []
var _mat_lamp: StandardMaterial3D
var _unit_box: BoxMesh
var _car_i := 0              # rotates through CAR_ORDER for variety
var _prop_i := 0            # rotates through PROP_SCATTER
var _fire_count := 0        # how many burning cars placed (capped at MAX_FIRES)


func _ready() -> void:
	_make_resources()
	_build_ground()
	for i in 4:
		_build_arm(Basis(Vector3.UP, deg_to_rad(90.0 * i)))
	_build_center()
	_build_bounds()


## Invisible collision walls around the whole ground so the player (and zombies) can never walk off the
## edge and fall. Collision-only (no mesh); the fog hides the world edge anyway.
func _build_bounds() -> void:
	var s := (PLAZA_HALF + ROAD_LEN) * 2.0 + 20.0     # = ground span
	var half := s * 0.5 - 0.5
	var h := 16.0
	_wall(Vector3(s, h, 1.0), Vector3(0, h * 0.5, half))
	_wall(Vector3(s, h, 1.0), Vector3(0, h * 0.5, -half))
	_wall(Vector3(1.0, h, s), Vector3(half, h * 0.5, 0))
	_wall(Vector3(1.0, h, s), Vector3(-half, h * 0.5, 0))


func _wall(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


func _make_resources() -> void:
	_unit_box = BoxMesh.new()
	_unit_box.size = Vector3.ONE
	_mat_road = _mat(Color(0.09, 0.09, 0.10), 0.14)   # glossy wet asphalt so SSR reflects the city/fires
	_mat_walk = _mat(Color(0.34, 0.34, 0.36), 0.9)
	_mat_curb = _mat(Color(0.5, 0.5, 0.52), 0.9)
	_mat_bld = [
		_mat(Color(0.46, 0.44, 0.40), 0.9),
		_mat(Color(0.30, 0.32, 0.36), 0.85),
		_mat(Color(0.38, 0.36, 0.34), 0.9),
		_mat(Color(0.22, 0.26, 0.30), 0.8),
	]
	_mat_lamp = _mat(Color(0.05, 0.05, 0.05), 0.6)
	_mat_lamp.emission_enabled = true
	_mat_lamp.emission = Color(1.0, 0.85, 0.55)
	_mat_lamp.emission_energy_multiplier = 3.0


func _build_ground() -> void:
	var span := (PLAZA_HALF + ROAD_LEN) * 2.0 + 20.0
	_solid(Vector3(span, 1.0, span), Vector3(0, -0.5, 0), _mat(Color(0.16, 0.17, 0.16), 0.97))


## Build one road arm pointing down local +Z, transformed into world by `rot` (0/90/180/270°).
func _build_arm(rot: Basis) -> void:
	var road_mid := PLAZA_HALF + ROAD_LEN * 0.5
	var road_end := PLAZA_HALF + ROAD_LEN
	# road surface
	_visual(Vector3(ROAD_HALF_W * 2.0, 0.04, ROAD_LEN), rot * Vector3(0, 0.02, road_mid), _mat_road, rot)
	# sidewalks + curbs both sides
	for s: float in [-1.0, 1.0]:
		var sx := s * (ROAD_HALF_W + SIDEWALK_W * 0.5)
		_visual(Vector3(SIDEWALK_W, 0.2, ROAD_LEN), rot * Vector3(sx, 0.1, road_mid), _mat_walk, rot)
		# a low curb edge (collidable) so movement is gently channelled onto the road
		_solid_r(Vector3(0.2, 0.35, ROAD_LEN), rot * Vector3(s * ROAD_HALF_W, 0.17, road_mid), _mat_curb, rot)
	# buildings lining each side (tall -> block the sightline down the road)
	var bx := ROAD_HALF_W + SIDEWALK_W + 3.2
	var z := PLAZA_HALF + 3.0
	var idx := 0
	while z < road_end + 2.0:
		var depth := randf_range(5.0, 7.0)
		for s: float in [-1.0, 1.0]:
			var h := randf_range(9.0, 22.0)
			var w := randf_range(5.0, 7.5)
			var m := _mat_bld[idx % _mat_bld.size()]
			_solid_r(Vector3(w, h, depth), rot * Vector3(s * bx, h * 0.5, z), m, rot)
			idx += 1
		z += depth + randf_range(0.6, 1.8)
	# stalled cars: two jammed columns (facing opposite ways), leaving the centre lane walkable
	var cz := PLAZA_HALF + 4.0
	while cz < road_end - 1.0:
		for s: float in [-1.0, 1.0]:
			var jitter := randf_range(-0.3, 0.3)
			var yaw := randf_range(-0.12, 0.12) + (PI if s < 0.0 else 0.0)
			_place_car(rot, Vector3(s * 2.5 + jitter, 0.0, cz), yaw, "", randf() < 0.14)
		cz += randf_range(5.0, 6.5)
	# scatter street props on/near the sidewalks for detail
	var pz := PLAZA_HALF + 5.0
	while pz < road_end - 2.0:
		for s: float in [-1.0, 1.0]:
			if randf() < 0.6:
				var key: String = PROP_SCATTER[_prop_i % PROP_SCATTER.size()]
				_prop_i += 1
				var lx := s * (ROAD_HALF_W + randf_range(0.2, 1.2))
				_place_prop(rot, Vector3(lx, 0.0, pz + randf_range(-1.0, 1.0)), key, randf() * TAU)
		pz += randf_range(3.5, 5.5)
	# streetlights (visual only)
	for lz: float in [PLAZA_HALF + 6.0, PLAZA_HALF + 16.0, road_end - 2.0]:
		_streetlight(rot * Vector3(ROAD_HALF_W + SIDEWALK_W - 0.3, 0, lz))
	# zombie spawn anchors down the road (between the cars)
	var az := PLAZA_HALF + 5.0
	while az < road_end:
		zombie_anchors.append(rot * Vector3(randf_range(-2.0, 2.0), 0.0, az))
		az += 3.5
	# player spawn at the far end, looking toward the centre
	var sp := rot * Vector3(0, 0, road_end - 2.5)
	player_spawns.append(Transform3D(Basis(), sp))


## Central plaza floor + four tall condo towers at the corners (the "condos in the centre of the city").
func _build_center() -> void:
	_visual(Vector3(PLAZA_HALF * 2.0, 0.04, PLAZA_HALF * 2.0), Vector3(0, 0.02, 0), _mat_road, Basis())
	var c := PLAZA_HALF + 4.5
	var heights := [26.0, 30.0, 22.0, 34.0]
	var i := 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var h: float = heights[i]
			_solid(Vector3(8.5, h, 8.5), Vector3(sx * c, h * 0.5, sz * c), _mat_bld[i % _mat_bld.size()])
			i += 1
	# a couple of central wrecks (on fire) to make the plaza read as the climax / chokepoint
	_place_car(Basis(), Vector3(2.8, 0.0, -1.5), 0.6, "broken", true)
	_place_car(Basis(Vector3.UP, 0.5), Vector3(-3.2, 0.0, 2.2), -0.4, "broken", true)
	# plaza debris / props
	_place_prop(Basis(), Vector3(-2.2, 0.0, -3.6), "debris", 1.0)
	_place_prop(Basis(), Vector3(3.6, 0.0, 3.2), "barrel", 0.0)
	_place_prop(Basis(), Vector3(0.6, 0.0, 4.6), "barrier", 0.3)


## Instance a car model (rotating through CAR_ORDER unless key_override is given) + a fitted box collider.
## `rot` is the road-arm basis; `local_pos`/`yaw` are in that arm's local space.
func _place_car(rot: Basis, local_pos: Vector3, yaw: float, key_override := "", burning := false) -> void:
	var key := key_override
	if key == "":
		key = CAR_ORDER[_car_i % CAR_ORDER.size()]
		_car_i += 1
	var scn: PackedScene = CAR_SCENES[key]
	var size: Vector3 = CAR_SIZE[key]
	var car_basis := rot * Basis(Vector3.UP, yaw)
	var inst := scn.instantiate()
	inst.transform = Transform3D(car_basis, rot * (local_pos + Vector3(0, 0.05, 0)))
	add_child(inst)
	if burning and _fire_count < MAX_FIRES:
		_fire_count += 1
		var fire := FireVFX.new()
		fire.scale_factor = clampf(size.y / 1.3, 0.85, 1.4)
		fire.position = Vector3(0, size.y * 0.5, size.z * 0.12)
		inst.add_child(fire)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(car_basis, rot * (local_pos + Vector3(0, size.y * 0.5, 0)))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


## Instance a street prop (decoration). Bigger props (in PROP_COLLIDE) also get a box collider.
func _place_prop(rot: Basis, local_pos: Vector3, key: String, yaw: float) -> void:
	var sc: float = PROP_SCALE.get(key, 1.0)
	var yaw_basis := rot * Basis(Vector3.UP, yaw)
	var inst := (PROP_SCENES[key] as PackedScene).instantiate()
	inst.transform = Transform3D(yaw_basis.scaled(Vector3.ONE * sc), rot * (local_pos + Vector3(0, 0.02, 0)))
	add_child(inst)
	if PROP_COLLIDE.has(key):
		var size: Vector3 = PROP_COLLIDE[key]
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.transform = Transform3D(yaw_basis, rot * (local_pos + Vector3(0, size.y * 0.5, 0)))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		add_child(body)


# --- primitives -----------------------------------------------------------------------------------------
func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = 0.0
	return m


## Visual-only box (no collision) — scaled unit cube, optional rotation basis.
func _visual(size: Vector3, pos: Vector3, mat: Material, rot := Basis()) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_box
	mi.material_override = mat
	mi.transform = Transform3D(rot.scaled(size), pos)
	add_child(mi)


## Solid box (StaticBody on world layer 1) — axis-aligned.
func _solid(size: Vector3, pos: Vector3, mat: Material) -> void:
	_solid_r(size, pos, mat, Basis())


## Solid box with a rotation basis (for road-aligned buildings/curbs).
func _solid_r(size: Vector3, pos: Vector3, mat: Material, rot: Basis) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(rot, pos)
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_box
	mi.material_override = mat
	mi.scale = size
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


func _streetlight(base: Vector3) -> void:
	_visual(Vector3(0.25, 5.0, 0.25), base + Vector3(0, 2.5, 0), _mat_curb)
	_visual(Vector3(1.4, 0.2, 0.4), base + Vector3(0, 5.0, 0), _mat_curb)
	_visual(Vector3(0.6, 0.18, 0.3), base + Vector3(0.5, 4.9, 0), _mat_lamp)
