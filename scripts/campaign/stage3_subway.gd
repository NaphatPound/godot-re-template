extends CampaignStage
## Underground screen 1 — a dark subway platform with a stopped train, pillars, turnstiles and flickering
## lights. Fight down the platform to the tunnel mouth, which drops into the sewers.

const NEXT := "res://scenes/campaign/stage4_sewer.tscn"
const L := 42.0
const W := 9.0


func _build_env() -> void:
	env_mood(Color(0.04, 0.05, 0.07), Color(0.10, 0.11, 0.14), 0.38, Color(0.10, 0.12, 0.16), 0.05,
		Vector3(-60, -30, 0), 0.5, Color(0.6, 0.7, 0.9))


func _setup() -> void:
	var floor_m := GBox.mat(Color(0.10, 0.10, 0.12), 0.14, 0.1)   # glossy wet platform (SSR)
	var wall_m := GBox.mat(Color(0.22, 0.22, 0.24), 0.9)
	var ceil_m := GBox.mat(Color(0.12, 0.12, 0.13), 0.9)
	var train_m := GBox.mat(Color(0.34, 0.31, 0.30), 0.5, 0.3)
	var pil_m := GBox.mat(Color(0.27, 0.26, 0.25), 0.85)
	var midz := L * 0.5

	GBox.solid(self, Vector3(W, 1, L), Vector3(0, -0.5, midz), floor_m)
	GBox.visual(self, Vector3(W + 0.6, 0.4, L), Vector3(0, 4.4, midz), ceil_m)
	GBox.solid(self, Vector3(0.6, 5, L), Vector3(W * 0.5, 2.4, midz), wall_m)     # right wall
	GBox.solid(self, Vector3(0.6, 5, L), Vector3(-W * 0.5, 2.4, midz), wall_m)    # left wall
	GBox.solid(self, Vector3(W, 5, 0.6), Vector3(0, 2.4, 0), wall_m)             # start cap
	GBox.solid(self, Vector3(W, 5, 0.6), Vector3(0, 2.4, L), wall_m)             # end cap
	# stopped train along the left wall (clear of the central walking lane)
	GBox.solid(self, Vector3(3.0, 3.0, 26.0), Vector3(-3.2, 1.5, midz), train_m)
	var win := GBox.mat(Color(0.10, 0.12, 0.15), 0.3)
	win.emission_enabled = true
	win.emission = Color(0.25, 0.3, 0.38)
	win.emission_energy_multiplier = 0.7
	GBox.visual(self, Vector3(0.1, 0.7, 24.0), Vector3(-1.65, 1.9, midz), win)
	# pillars (against the RIGHT wall, out of the walking lane) + flickering ceiling lights
	var z := 6.0
	while z < L - 3.0:
		GBox.solid(self, Vector3(0.7, 4.4, 0.7), Vector3(3.4, 2.2, z), pil_m)
		var fl := FlickerLight.new()
		fl.position = Vector3(0.5, 4.0, z)
		fl.base_energy = 2.4
		fl.range_m = 9.0
		fl.light_color = Color(0.85, 0.88, 0.98)
		fl.seedp = z
		add_child(fl)
		z += 8.0
	# turnstiles behind the spawn (against the right side, not blocking the lane)
	for tx: float in [2.6, 3.4]:
		GBox.solid(self, Vector3(0.5, 1.0, 0.5), Vector3(tx, 0.5, 3.0), pil_m)

	place_player(Vector3(0.0, 0.1, 5.5), PI)                  # centre lane, facing down the platform (+Z)
	spawn_field([Vector3(1.0, 0, 15), Vector3(-1.0, 0, 21), Vector3(1.2, 0, 27),
		Vector3(-0.8, 0, 33), Vector3(0.5, 0, 38)])
	spawn_pickup(Vector3(-1.2, 0, 17), CampaignPickup.Kind.AMMO, 60)
	spawn_pickup(Vector3(1.4, 0, 30), CampaignPickup.Kind.HEALTH, 40)
	make_exit(Vector3(0.0, 1.2, L - 2.5), Vector3(7, 4, 3), NEXT)
	set_objective("Subway — reach the tunnel at the far end")
