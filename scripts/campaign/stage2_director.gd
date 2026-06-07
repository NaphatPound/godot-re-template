extends Node3D
## Stage 2 root: a contained boss arena in the fogged-out city centre. Builds the arena, drops the player
## at the entrance with a rifle, spawns the mini-boss, and shows the victory overlay when it dies. Losing is
## handled by the GameOver autoload (player HP 0).

const BOSS := "res://scenes/campaign/mini_boss.tscn"
const WIN := preload("res://scripts/campaign/win_screen.gd")
const HUD := preload("res://scripts/campaign/campaign_hud.gd")
const NEXT_ACT := "res://scenes/campaign/stage3_subway.tscn"   # descend into the Underground act

@onready var _player: Player = $Player
@onready var _rig: CameraRig = $CameraRig

const MAX_FIRES := 10

var _boss: MiniBoss
var _win: CanvasLayer
var _hud: CanvasLayer
var _arena_r := 16.0
var _fire_count := 0
var _scorch_tex: Texture2D


func _ready() -> void:
	_build_environment()
	_build_arena()
	_dress_arena()
	_hud = HUD.new()
	add_child(_hud)
	CampaignPrep.apply()
	# player at the south edge, looking north toward the boss
	_player.global_position = Vector3(0, 0.1, _arena_r - 3.0)
	_rig._yaw = 0.0                                  # look toward -Z (the boss)
	_player._equip(3)                               # rifle for the showdown
	# victory overlay
	_win = WIN.new()
	add_child(_win)
	# boss
	_boss = (load(BOSS) as PackedScene).instantiate()
	_boss.position = Vector3(0, 0, -_arena_r + 5.0)
	add_child(_boss)
	_boss.boss_defeated.connect(_on_boss_defeated)
	_boss.health_changed.connect(_on_boss_health)
	_set_objective("Kill the mini-boss")
	# a health + ammo cache near the entrance
	_spawn_pickup(Vector3(2.6, 0, 11), CampaignPickup.Kind.HEALTH, 45)
	_spawn_pickup(Vector3(-2.6, 0, 11), CampaignPickup.Kind.AMMO, 90)


func _spawn_pickup(pos: Vector3, kind: int, amt: int) -> void:
	var p := CampaignPickup.new()
	p.kind = kind
	p.amount = amt
	p.position = pos
	add_child(p)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.18, 0.20)
	sm.sky_horizon_color = Color(0.5, 0.42, 0.40)
	sm.ground_horizon_color = Color(0.4, 0.34, 0.33)
	var sky := Sky.new()
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.5, 0.4, 0.38)
	e.fog_density = 0.022
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.85, 0.7)
	CampaignFX.setup(e, sun)               # Forward+ shadows + SSAO + SSR + glow
	add_child(sun)


## Compact enclosed plaza: ground + a ring of tall buildings (sightline wall + fog hides beyond) + a few
## low rubble blocks for cover.
func _build_arena() -> void:
	var ground := _solid(Vector3(60, 1, 60), Vector3(0, -0.5, 0), _mat(Color(0.13, 0.12, 0.12), 0.2))
	var bld := [_mat(Color(0.30, 0.26, 0.26), 0.9), _mat(Color(0.24, 0.24, 0.28), 0.85),
		_mat(Color(0.34, 0.30, 0.27), 0.9)]
	var ring := _arena_r + 4.0
	var count := 12
	for i in count:
		var a := TAU * i / count
		var h := randf_range(14.0, 26.0)
		var pos := Vector3(cos(a) * ring, h * 0.5, sin(a) * ring)
		_solid(Vector3(randf_range(7, 10), h, randf_range(7, 10)), pos, bld[i % bld.size()])
	# low cover blocks
	var cover := _mat(Color(0.4, 0.38, 0.36), 0.9)
	for p in [Vector3(6, 0.6, 4), Vector3(-7, 0.6, 2), Vector3(3, 0.6, -6), Vector3(-5, 0.6, -7)]:
		_solid(Vector3(2.4, 1.2, 2.4), p, cover)
	# invisible bounds so the player can't fall off the arena
	var hh := 16.0
	var half := 29.5
	_wall(Vector3(60, hh, 1), Vector3(0, hh * 0.5, half))
	_wall(Vector3(60, hh, 1), Vector3(0, hh * 0.5, -half))
	_wall(Vector3(1, hh, 60), Vector3(half, hh * 0.5, 0))
	_wall(Vector3(1, hh, 60), Vector3(-half, hh * 0.5, 0))


## Dress the arena into an apocalyptic showdown: wrecked + burning cars, burning barrels for firelight,
## scattered debris/props, and scorch marks. Reuses the CityBuilder asset catalogs + FireVFX. Keeps the
## centre (boss) and the south entrance (player spawn) clear.
func _dress_arena() -> void:
	_scorch_tex = load("res://vfx/fire_soft.png")
	var car_keys := ["broken", "car", "suv", "pickup", "broken", "car", "suv", "broken"]
	var n := 8
	for i in n:
		var a := TAU * float(i) / n + 0.3
		var r := randf_range(10.5, 14.5)
		var pos := Vector3(cos(a) * r, 0.0, sin(a) * r)
		if pos.z > 9.0 and absf(pos.x) < 4.5:                  # keep the player entrance lane clear
			continue
		var key: String = car_keys[i % car_keys.size()]
		var burning := key == "broken" or randf() < 0.4
		_place_car_at(pos, a + PI * 0.5 + randf_range(-0.3, 0.3), key, burning)
	# burning barrels ringing the fight for firelight
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.9
		var r := randf_range(11.0, 15.0)
		_place_prop_at(Vector3(cos(a) * r, 0.0, sin(a) * r), randf() * TAU, "barrel", true)
	# scattered debris / cover props
	var props := ["debris", "barrier", "cone", "dumpster", "trashcan", "debris", "barrier", "cone"]
	for i in 14:
		var a := randf() * TAU
		var r := randf_range(5.5, 14.0)
		var pos := Vector3(cos(a) * r, 0.0, sin(a) * r)
		if pos.z > 9.0 and absf(pos.x) < 4.5:
			continue
		_place_prop_at(pos, randf() * TAU, props[i % props.size()], false)


func _place_car_at(pos: Vector3, yaw: float, key: String, burning: bool) -> void:
	var scn: PackedScene = CityBuilder.CAR_SCENES[key]
	var size: Vector3 = CityBuilder.CAR_SIZE[key]
	var basis := Basis(Vector3.UP, yaw)
	var inst := scn.instantiate()
	inst.transform = Transform3D(basis, pos + Vector3(0, 0.05, 0))
	add_child(inst)
	if burning and _fire_count < MAX_FIRES:
		_fire_count += 1
		var fire := FireVFX.new()
		fire.scale_factor = clampf(size.y / 1.3, 0.85, 1.4)
		fire.position = Vector3(0, size.y * 0.5, size.z * 0.12)
		inst.add_child(fire)
		_scorch(pos, size.x * 1.3)
	_box_collider(basis, pos + Vector3(0, size.y * 0.5, 0), size)


func _place_prop_at(pos: Vector3, yaw: float, key: String, burning: bool) -> void:
	var sc: float = CityBuilder.PROP_SCALE.get(key, 1.0)
	var basis := Basis(Vector3.UP, yaw)
	var inst := (CityBuilder.PROP_SCENES[key] as PackedScene).instantiate()
	inst.transform = Transform3D(basis.scaled(Vector3.ONE * sc), pos + Vector3(0, 0.02, 0))
	add_child(inst)
	if CityBuilder.PROP_COLLIDE.has(key):
		_box_collider(basis, pos + Vector3(0, CityBuilder.PROP_COLLIDE[key].y * 0.5, 0), CityBuilder.PROP_COLLIDE[key])
	if burning and _fire_count < MAX_FIRES:
		_fire_count += 1
		var fire := FireVFX.new()
		fire.scale_factor = 0.7
		fire.position = Vector3(0, 0.9 * sc, 0)
		inst.add_child(fire)
		_scorch(pos, 1.4)


func _box_collider(basis: Basis, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(basis, pos)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


## A soft dark scorch decal on the ground under a fire (the generated fire sprite, tinted black).
func _scorch(pos: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = _scorch_tex
	m.albedo_color = Color(0, 0, 0, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.position = pos + Vector3(0, 0.03, 0)
	add_child(mi)


## Invisible collision wall (no mesh) — keeps the player inside the arena.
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


func _on_boss_defeated() -> void:
	# the mini-boss falls -> descend into the Underground act (subway). Deferred: signal fires in physics.
	if ResourceLoader.exists(NEXT_ACT):
		get_tree().change_scene_to_file.call_deferred(NEXT_ACT)
	elif _win and _win.has_method("show_win"):
		_win.show_win()


func _on_boss_health(hp: float, max_hp: float) -> void:
	if _hud and _hud.has_method("set_boss_health"):
		_hud.set_boss_health(hp, max_hp)


func boss() -> MiniBoss:
	return _boss


func _set_objective(text: String) -> void:
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective(text)


# --- primitives ---
func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = 0.0
	return m


func _solid(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	return body
