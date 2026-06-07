class_name CampaignStage
extends Node3D
## Shared base for the Underground stages. The authored .tscn provides a Player (player_campaign) + a
## CameraRig + Camera. Subclasses override _build_env() (mood) and _setup() (geometry, player placement,
## zombie field, pickups, exit/boss). Reuses CombatDirector, CampaignFX, CampaignPrep, campaign_hud,
## CampaignPickup and AnimZombie so the underground plays exactly like the city act.

const HUD := preload("res://scripts/campaign/campaign_hud.gd")
const ZOMBIE := preload("res://scenes/campaign/anim_zombie.tscn")

@onready var _player: Player = $Player
@onready var _rig: CameraRig = $CameraRig

@export var auto_transition := true       # set false in tests to observe `reached`
var reached := false
var _hud: CanvasLayer
var _director: CombatDirector


func _ready() -> void:
	_build_env()
	_hud = HUD.new()
	add_child(_hud)
	CampaignPrep.apply()
	_director = CombatDirector.new()
	add_child(_director)
	_setup()


# --- subclass hooks ---
func _build_env() -> void:
	pass


func _setup() -> void:
	pass


# --- helpers ---
func place_player(pos: Vector3, look_yaw: float) -> void:
	if _player:
		_player.global_position = pos
	if _rig:
		_rig._yaw = look_yaw


func spawn_field(positions: Array) -> void:
	if _director:
		_director.setup_at(_player, self, ZOMBIE, positions)


func spawn_pickup(pos: Vector3, kind: int, amt: int) -> void:
	var p := CampaignPickup.new()
	p.kind = kind
	p.amount = amt
	p.position = pos
	add_child(p)


func make_exit(pos: Vector3, size: Vector3, next_scene: String) -> void:
	var area := Area3D.new()
	area.collision_mask = 2                # detect the player (layer 2)
	area.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	area.add_child(cs)
	area.body_entered.connect(_on_exit_body.bind(next_scene))
	add_child(area)


func _on_exit_body(body: Node, next_scene: String) -> void:
	if reached or not body.is_in_group(&"player"):
		return
	reached = true
	if auto_transition and ResourceLoader.exists(next_scene):
		get_tree().change_scene_to_file.call_deferred(next_scene)   # deferred: body_entered is in physics
	else:
		print("[stage] exit reached -> ", next_scene)


func set_objective(text: String) -> void:
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective(text)


## Build a WorldEnvironment (sky/fog) + sun, with Forward+ FX (shadows/SSAO/SSR/glow).
func env_mood(sky_top: Color, sky_hz: Color, ambient: float, fog_col: Color, fog_d: float,
		sun_rot: Vector3, sun_energy: float, sun_color: Color) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = sky_top
	sm.sky_horizon_color = sky_hz
	sm.ground_horizon_color = sky_hz.darkened(0.3)
	var sky := Sky.new()
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = ambient
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = fog_col
	e.fog_density = fog_d
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_rot
	sun.light_energy = sun_energy
	sun.light_color = sun_color
	CampaignFX.setup(e, sun)
	add_child(sun)
