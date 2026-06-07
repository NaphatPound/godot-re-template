extends CampaignStage
## Underground screen 2 — a flooded sewer tunnel: knee-deep glossy water, big pipes along the walls, caged
## work-lights. Wade to the maintenance door at the end, which opens into the Brute's cavern.

const NEXT := "res://scenes/campaign/stage5_brute.tscn"
const PIPE := preload("res://model/props/pipes.glb")
const PANEL := preload("res://model/props/pipes_panel.glb")
const BARREL := preload("res://model/props/barrel.glb")
const DEBRIS := preload("res://model/props/debris.glb")
const L := 40.0
const W := 8.0


func _build_env() -> void:
	env_mood(Color(0.03, 0.05, 0.04), Color(0.06, 0.10, 0.08), 0.26, Color(0.06, 0.12, 0.09), 0.06,
		Vector3(-65, 20, 0), 0.3, Color(0.55, 0.75, 0.6))


func _setup() -> void:
	var floor_m := GBox.mat(Color(0.08, 0.09, 0.08), 0.5)
	var wall_m := GBox.mat(Color(0.16, 0.18, 0.16), 0.85)
	var ceil_m := GBox.mat(Color(0.10, 0.11, 0.10), 0.9)
	var midz := L * 0.5
	GBox.solid(self, Vector3(W, 1, L), Vector3(0, -0.5, midz), floor_m)
	GBox.visual(self, Vector3(W + 0.4, 0.4, L), Vector3(0, 4.0, midz), ceil_m)
	GBox.solid(self, Vector3(0.6, 4.5, L), Vector3(W * 0.5, 2.0, midz), wall_m)
	GBox.solid(self, Vector3(0.6, 4.5, L), Vector3(-W * 0.5, 2.0, midz), wall_m)
	GBox.solid(self, Vector3(W, 4.5, 0.6), Vector3(0, 2.0, 0), wall_m)
	GBox.solid(self, Vector3(W, 4.5, 0.6), Vector3(0, 2.0, L), wall_m)
	GBox.water(self, Vector3(0, 0.22, midz), Vector2(W - 0.6, L - 0.8))
	# pipes + wall panels + caged work-lights down the tunnel
	var z := 6.0
	while z < L - 3.0:
		add_child(_at(PIPE.instantiate(), Vector3(W * 0.5 - 0.5, 3.2, z), 0.0))
		add_child(_at(PIPE.instantiate(), Vector3(-W * 0.5 + 0.5, 3.0, z), 0.0))
		add_child(_at(PANEL.instantiate(), Vector3(-W * 0.5 + 0.35, 1.6, z + 2.0), PI * 0.5))
		var fl := FlickerLight.new()
		fl.position = Vector3(0, 3.6, z + 1.0)
		fl.base_energy = 1.8
		fl.range_m = 8.0
		fl.light_color = Color(0.7, 0.85, 0.7)
		fl.seedp = z
		add_child(fl)
		z += 8.0
	add_child(_at(DEBRIS.instantiate(), Vector3(2.0, 0.1, 18), 0.0))
	var b := BARREL.instantiate()
	b.scale = Vector3.ONE * 0.9
	add_child(_at(b, Vector3(-2.6, 0.1, 24), 0.0))

	place_player(Vector3(0, 0.1, 4), PI)
	spawn_field([Vector3(1.5, 0, 14), Vector3(-2.0, 0, 20), Vector3(2.0, 0, 26),
		Vector3(-1.0, 0, 32), Vector3(0.5, 0, 37)])
	spawn_pickup(Vector3(2.5, 0, 16), CampaignPickup.Kind.HEALTH, 40)
	spawn_pickup(Vector3(-2.5, 0, 30), CampaignPickup.Kind.AMMO, 60)
	make_exit(Vector3(0, 1.2, L - 2.5), Vector3(7, 4, 3), NEXT)
	set_objective("Sewers — wade to the maintenance door")


func _at(n: Node3D, pos: Vector3, yaw: float) -> Node3D:
	n.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	return n
