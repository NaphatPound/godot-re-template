class_name Gun
extends Node3D
## A procedural gun built from a few boxes, plus a muzzle Marker3D and a muzzle-flash light. Designed to
## be parented to a BoneAttachment3D on the character's right hand. Local axes: the barrel points along
## +Z (the model's forward), the grip hangs down -Y.
##
## It can render several weapon bodies (pistol / SMG / shotgun / rifle) — call set_weapon(def) to swap.
## Whatever the body, it ALWAYS keeps a child Marker3D named "Muzzle" (with a muzzle-flash OmniLight3D)
## at the barrel tip, so the player can spawn flashes/tracers from a stable point regardless of weapon.

var muzzle: Marker3D            # set in _rebuild (created procedurally, so no @onready)

var _flash: OmniLight3D
var _flash_tween: Tween
var _body := "pistol"


func _ready() -> void:
	if get_child_count() == 0:
		_rebuild({})


## Swap the visible weapon. def keys used: "body" (pistol|smg|shotgun|rifle) and "mat_color".
func set_weapon(def: Dictionary) -> void:
	_rebuild(def)


func _rebuild(def: Dictionary) -> void:
	for c in get_children():
		c.free()
	muzzle = null
	_flash = null
	_body = String(def.get("body", "pistol"))

	var metal := StandardMaterial3D.new()
	metal.albedo_color = def.get("mat_color", Color(0.07, 0.07, 0.08))
	metal.metallic = 0.9
	metal.roughness = 0.35

	var muzzle_z := 0.24
	match _body:
		"smg":
			muzzle_z = _build_smg(metal)
		"shotgun":
			muzzle_z = _build_shotgun(metal)
		"rifle":
			muzzle_z = _build_rifle(metal)
		_:
			muzzle_z = _build_pistol(metal)

	_build_muzzle(muzzle_z)


# --- weapon bodies (return the muzzle Z so the flash sits at the barrel tip) ---
func _build_pistol(metal: Material) -> float:
	# slide / barrel body — long axis along +Z
	_box(Vector3(0.045, 0.075, 0.26), Vector3(0.0, 0.0, 0.10), metal)
	# lower frame
	_box(Vector3(0.04, 0.04, 0.16), Vector3(0.0, -0.055, 0.05), metal)
	# grip — angled down/back
	var grip := _box(Vector3(0.042, 0.13, 0.05), Vector3(0.0, -0.12, -0.04), metal)
	grip.rotation.x = deg_to_rad(-16.0)
	return 0.24


func _build_smg(metal: Material) -> float:
	_box(Vector3(0.05, 0.085, 0.34), Vector3(0.0, 0.0, 0.12), metal)      # receiver + barrel
	var grip := _box(Vector3(0.042, 0.12, 0.05), Vector3(0.0, -0.11, -0.02), metal)
	grip.rotation.x = deg_to_rad(-10.0)
	_box(Vector3(0.035, 0.16, 0.05), Vector3(0.0, -0.13, 0.06), metal)    # magazine
	_box(Vector3(0.03, 0.05, 0.10), Vector3(0.0, 0.0, -0.12), metal)      # stock stub
	return 0.32


func _build_shotgun(metal: Material) -> float:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.18, 0.08)
	wood.roughness = 0.7
	_box(Vector3(0.05, 0.06, 0.5), Vector3(0.0, 0.02, 0.20), metal)       # barrel
	_box(Vector3(0.05, 0.055, 0.46), Vector3(0.0, -0.03, 0.18), metal)    # magazine tube
	_box(Vector3(0.055, 0.07, 0.12), Vector3(0.0, -0.02, 0.0), wood)      # pump
	var stock := _box(Vector3(0.05, 0.14, 0.18), Vector3(0.0, -0.10, -0.14), wood)
	stock.rotation.x = deg_to_rad(-8.0)
	return 0.46


func _build_rifle(metal: Material) -> float:
	_box(Vector3(0.04, 0.05, 0.6), Vector3(0.0, 0.01, 0.26), metal)       # barrel
	_box(Vector3(0.05, 0.08, 0.3), Vector3(0.0, -0.01, 0.02), metal)      # receiver
	var mag := _box(Vector3(0.035, 0.14, 0.06), Vector3(0.0, -0.12, 0.04), metal)
	mag.rotation.x = deg_to_rad(8.0)                                      # curved magazine
	var grip := _box(Vector3(0.042, 0.11, 0.05), Vector3(0.0, -0.10, -0.06), metal)
	grip.rotation.x = deg_to_rad(-14.0)
	_box(Vector3(0.04, 0.06, 0.16), Vector3(0.0, -0.02, -0.16), metal)    # stock
	_box(Vector3(0.03, 0.035, 0.14), Vector3(0.0, 0.07, 0.04), metal)     # scope tube
	return 0.56


func _build_muzzle(z: float) -> void:
	# muzzle point at the front of the barrel
	var m := Marker3D.new()
	m.name = "Muzzle"
	m.position = Vector3(0.0, 0.012, z)
	add_child(m)
	muzzle = m

	# muzzle flash light (additive-looking warm pulse; energy starts at 0)
	_flash = OmniLight3D.new()
	_flash.name = "MuzzleFlash"
	_flash.light_color = Color(1.0, 0.85, 0.5)
	_flash.omni_range = 3.0
	_flash.light_energy = 0.0
	m.add_child(_flash)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## Kick the muzzle flash for a moment (one active tween at a time).
func flash() -> void:
	if _flash == null:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.light_energy = 4.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "light_energy", 0.0, 0.06)
