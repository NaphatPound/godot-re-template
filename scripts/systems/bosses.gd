extends Node
## Bosses (autoload) — every so often unleashes a hulking boss zombie: it reuses dummy.tscn scaled up,
## with a big HP pool, slower shamble, harder claw, plus a dark-red aura + floating BOSS label. World
## scene only, capped. Additive — the boss is an ordinary "dummy" (so all combat / quests / blood work)
## and is also tagged group "boss".

const WORLD_SCENE := "res://scenes/world.tscn"
const DUMMY := "res://scenes/dummy.tscn"

@export var interval := 55.0       ## seconds between boss attempts
@export var max_alive := 1
@export var boss_hp := 420.0
@export var boss_scale := 2.1
@export var spawn_radius := 8.0

var _ps: PackedScene
var _timer := 35.0
var _alive: Array = []


func _ready() -> void:
	_ps = load(DUMMY) as PackedScene


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != WORLD_SCENE:
		return
	_alive = _alive.filter(func(b): return is_instance_valid(b))
	_timer -= delta
	if _timer <= 0.0:
		_timer = interval
		if _alive.size() < max_alive:
			_spawn(scene)


func alive() -> int:
	_alive = _alive.filter(func(b): return is_instance_valid(b))
	return _alive.size()


func _spawn(scene: Node) -> void:
	if _ps == null:
		return
	var z := _ps.instantiate() as Node3D
	var ang := randf() * TAU
	z.position = Vector3(cos(ang) * spawn_radius, 0.0, sin(ang) * spawn_radius)
	scene.add_child(z)
	z.scale = Vector3.ONE * boss_scale
	# beef it up through the dummy's public knobs (set after _ready so they stick)
	if "max_health" in z: z.max_health = boss_hp
	if "health" in z: z.health = boss_hp
	if "move_speed" in z: z.move_speed = 0.9
	if "attack_damage" in z: z.attack_damage = 16.0
	if "aggro_radius" in z: z.aggro_radius = 200.0      # a boss always knows where you are
	z.add_to_group("boss")
	_add_aura(z)
	_alive.append(z)


func _add_aura(z: Node3D) -> void:
	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.9
	shell.mesh = sm
	shell.position = Vector3(0.0, 0.9, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.0, 0.0, 0.22)
	m.emission_enabled = true
	m.emission = Color(0.85, 0.0, 0.0)
	m.emission_energy_multiplier = 1.3
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shell.material_override = m
	z.add_child(shell)

	var lbl := Label3D.new()
	lbl.text = "BOSS"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 48          # world-scaled (parent is ~2x) -> ~0.5 m tall, not screen-filling
	lbl.modulate = Color(1.0, 0.2, 0.2)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0, 0, 0, 0.85)
	lbl.position = Vector3(0.0, 1.35, 0.0)
	z.add_child(lbl)
