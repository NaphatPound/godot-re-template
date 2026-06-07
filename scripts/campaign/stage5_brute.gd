extends CampaignStage
## Underground screen 3 — the maintenance cavern: a dark, fire-lit room where the Mutant Brute waits.
## Burning barrels light the fight; defeat the Brute to win the act.

const WIN := preload("res://scripts/campaign/win_screen.gd")
const BRUTE := preload("res://scenes/campaign/mutant_brute.tscn")
const FIRE := preload("res://scripts/campaign/fire_vfx.gd")
const BARREL := preload("res://model/props/barrel.glb")
const R := 16.0

var _boss: MutantBrute
var _win: CanvasLayer


func _build_env() -> void:
	env_mood(Color(0.05, 0.03, 0.03), Color(0.18, 0.08, 0.05), 0.3, Color(0.20, 0.09, 0.06), 0.045,
		Vector3(-50, 30, 0), 0.45, Color(1.0, 0.6, 0.4))


func _setup() -> void:
	var floor_m := GBox.mat(Color(0.10, 0.09, 0.09), 0.3, 0.1)   # wet rock (SSR catches the fire)
	var wall_m := GBox.mat(Color(0.14, 0.12, 0.12), 0.9)
	GBox.solid(self, Vector3(R * 2 + 8, 1, R * 2 + 8), Vector3(0, -0.5, 0), floor_m)
	GBox.solid(self, Vector3(R * 2 + 8, 9, 1), Vector3(0, 4.5, R + 3), wall_m)
	GBox.solid(self, Vector3(R * 2 + 8, 9, 1), Vector3(0, 4.5, -R - 3), wall_m)
	GBox.solid(self, Vector3(1, 9, R * 2 + 8), Vector3(R + 3, 4.5, 0), wall_m)
	GBox.solid(self, Vector3(1, 9, R * 2 + 8), Vector3(-R - 3, 4.5, 0), wall_m)
	GBox.visual(self, Vector3(R * 2 + 8, 0.4, R * 2 + 8), Vector3(0, 9.0, 0), wall_m)   # ceiling
	# cover blocks
	var cov := GBox.mat(Color(0.18, 0.16, 0.16), 0.9)
	for p: Vector3 in [Vector3(6, 0.7, 4), Vector3(-7, 0.7, 2), Vector3(4, 0.7, -6), Vector3(-5, 0.7, -7)]:
		GBox.solid(self, Vector3(2.4, 1.4, 2.4), p, cov)
	# burning barrels for firelight
	for p: Vector3 in [Vector3(11, 0, 9), Vector3(-12, 0, 8), Vector3(10, 0, -10), Vector3(-11, 0, -9), Vector3(13, 0, 2)]:
		var b := BARREL.instantiate()
		b.scale = Vector3.ONE * 0.9
		b.position = p
		add_child(b)
		var f := FIRE.new()
		f.scale_factor = 0.85
		f.position = p + Vector3(0, 1.0, 0)
		add_child(f)

	place_player(Vector3(0, 0.1, 12), 0.0)          # face the boss (-Z)
	_boss = BRUTE.instantiate()
	_boss.position = Vector3(0, 0, -8)
	add_child(_boss)
	_boss.boss_defeated.connect(_on_boss_dead)
	_boss.health_changed.connect(_on_boss_hp)
	_win = WIN.new()
	add_child(_win)
	spawn_pickup(Vector3(2.6, 0, 10), CampaignPickup.Kind.HEALTH, 50)
	spawn_pickup(Vector3(-2.6, 0, 10), CampaignPickup.Kind.AMMO, 90)
	set_objective("Kill the Mutant Brute")


func _on_boss_dead() -> void:
	if _win and _win.has_method("show_win"):
		_win.show_win()


func _on_boss_hp(hp: float, mx: float) -> void:
	if _hud and _hud.has_method("set_boss_health"):
		_hud.set_boss_health(hp, mx)
