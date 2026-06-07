extends Node3D
## Stage 1 root: the zombie city. Sets up the foggy environment, drops the player at one of the four road
## ends facing the centre, wires the single-combat CombatDirector to trickle zombies down that road, and
## hands off to the boss arena when the player reaches the central intersection. Losing is handled for free
## by the GameOver autoload (player HP 0 -> SurvivalStats.died).

const STAGE2 := "res://scenes/campaign/stage2_boss.tscn"
const ZOMBIE := "res://scenes/campaign/anim_zombie.tscn"
const HUD := preload("res://scripts/campaign/campaign_hud.gd")

## Time-of-day moods for run-to-run variety (overcast day / golden dusk / moonlit night).
const MOODS := [
	{"name": "DAY", "sky_top": Color(0.30, 0.34, 0.42), "sky_hz": Color(0.62, 0.64, 0.66),
		"ground_hz": Color(0.5, 0.5, 0.52), "ambient": 0.5, "fog": Color(0.62, 0.64, 0.68),
		"fog_density": 0.024, "sun_rot": Vector3(-50, -55, 0), "sun_energy": 1.1, "sun_color": Color(1.0, 0.96, 0.9)},
	{"name": "DUSK", "sky_top": Color(0.24, 0.16, 0.22), "sky_hz": Color(0.72, 0.42, 0.30),
		"ground_hz": Color(0.4, 0.3, 0.28), "ambient": 0.45, "fog": Color(0.70, 0.45, 0.36),
		"fog_density": 0.03, "sun_rot": Vector3(-16, -62, 0), "sun_energy": 1.05, "sun_color": Color(1.0, 0.66, 0.42)},
	{"name": "NIGHT", "sky_top": Color(0.03, 0.04, 0.08), "sky_hz": Color(0.10, 0.12, 0.20),
		"ground_hz": Color(0.06, 0.07, 0.10), "ambient": 0.34, "fog": Color(0.10, 0.12, 0.20),
		"fog_density": 0.04, "sun_rot": Vector3(-58, -40, 0), "sun_energy": 0.45, "sun_color": Color(0.55, 0.62, 0.85)},
]

@onready var _city: CityBuilder = $City
@onready var _director: CombatDirector = $CombatDirector
@onready var _zombies: Node3D = $Zombies
@onready var _player: Player = $Player
@onready var _rig: CameraRig = $CameraRig

@export var spawn_index := -1            # -1 = random road; 0-3 to force one (used by verify)
@export var auto_transition := true      # set false in tests to observe `reached` without swapping scenes
@export var time_of_day := -1            # -1 = random mood; 0=DAY 1=DUSK 2=NIGHT
var reached := false                     # public so the verify can observe the transition
var mood := ""                           # the chosen mood name
var _hud: CanvasLayer


func _ready() -> void:
	_build_environment()
	_hud = HUD.new()
	add_child(_hud)
	CampaignPrep.apply()
	var spawns := _city.player_spawns
	if spawns.is_empty():
		push_error("Stage1: city produced no spawns"); return
	var idx := spawn_index if spawn_index >= 0 else randi() % spawns.size()
	var sp := spawns[idx]
	_player.global_position = sp.origin
	var road_axis := _city.center - sp.origin
	road_axis.y = 0.0
	road_axis = road_axis.normalized()
	_rig._yaw = atan2(-road_axis.x, -road_axis.z)      # look down the road toward the centre
	_director.setup_field(_player, _zombies, load(ZOMBIE), road_axis, _city.center)
	_scatter_pickups(road_axis)
	_make_center_trigger()
	_set_objective("Reach the city centre — clear the infected blocking the way")


## City environment: a random time-of-day mood (overcast DAY / golden DUSK / moonlit NIGHT) for run-to-run
## variety, with depth fog that both sells the scale and caps the draw distance. At night the burning cars
## carry the scene. `time_of_day` (-1 = random, 0/1/2 to force) is exported for tests.
func _build_environment() -> void:
	var m = MOODS[time_of_day] if time_of_day >= 0 and time_of_day < MOODS.size() else MOODS[randi() % MOODS.size()]
	mood = m["name"]
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = m["sky_top"]
	sm.sky_horizon_color = m["sky_hz"]
	sm.ground_horizon_color = m["ground_hz"]
	var sky := Sky.new()
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = m["ambient"]
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = m["fog"]
	e.fog_density = m["fog_density"]
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = m["sun_rot"]
	sun.light_energy = m["sun_energy"]
	sun.light_color = m["sun_color"]
	CampaignFX.setup(e, sun)               # Forward+ shadows + SSAO + SSR + glow
	add_child(sun)


func _make_center_trigger() -> void:
	var area := Area3D.new()
	area.collision_mask = 2                 # detect the player (layer 2)
	area.position = _city.center + Vector3(0, 1.2, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(7, 4, 7)
	cs.shape = bs
	area.add_child(cs)
	area.body_entered.connect(_on_body_entered)
	add_child(area)


func _on_body_entered(body: Node) -> void:
	if reached:
		return
	if body.is_in_group(&"player"):
		reached = true
		_go_to_stage2()


func _go_to_stage2() -> void:
	# deferred: body_entered fires during the physics step, and swapping scenes frees collision bodies,
	# which is illegal inside a physics callback.
	if auto_transition and ResourceLoader.exists(STAGE2):
		get_tree().change_scene_to_file.call_deferred(STAGE2)
	else:
		print("[stage1] reached centre -> stage 2")


## A few ammo/health pickups down the player's road for resource tension.
func _scatter_pickups(road_axis: Vector3) -> void:
	var dir_out := -road_axis
	var perp := road_axis.cross(Vector3.UP)
	perp = perp.normalized() if perp.length() > 0.01 else Vector3.RIGHT
	var specs := [
		[22.0, 1.6, CampaignPickup.Kind.AMMO, 60],
		[15.0, -1.7, CampaignPickup.Kind.HEALTH, 40],
		[9.0, 1.4, CampaignPickup.Kind.AMMO, 60],
	]
	for s in specs:
		var p := CampaignPickup.new()
		p.kind = s[2]
		p.amount = s[3]
		p.position = _city.center + dir_out * float(s[0]) + perp * float(s[1])
		add_child(p)


func _set_objective(text: String) -> void:
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective(text)
