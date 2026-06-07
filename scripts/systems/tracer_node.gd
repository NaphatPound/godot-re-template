class_name TracerNode
extends Node3D
## A bright bullet tracer: a thin emissive streak from the gun muzzle to a pellet's impact point (or to
## where the bullet flew off on a miss) that fades out fast, then frees itself. Purely visual.

@export var life := 0.07

var _t := 0.0
var _mat: StandardMaterial3D


## Orient + size the streak between two world points. Call AFTER add_child (needs to be in the tree).
func setup(from: Vector3, to: Vector3, color: Color) -> void:
	var dir := to - from
	var dist := dir.length()
	if dist < 0.05:
		queue_free()
		return
	dir /= dist
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.99:
		up = Vector3.RIGHT
	# Basis.looking_at points local -Z toward `dir`, so the box (built along -Z) spans muzzle -> impact.
	global_transform = Transform3D(Basis.looking_at(dir, up), from)

	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, dist)
	mesh.mesh = bm
	mesh.position = Vector3(0.0, 0.0, -dist * 0.5)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color
	_mat.emission_enabled = true
	_mat.emission = color
	_mat.emission_energy_multiplier = 4.0
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = _mat
	add_child(mesh)


func _process(delta: float) -> void:
	_t += delta
	if _mat:
		_mat.albedo_color.a = lerpf(1.0, 0.0, clampf(_t / life, 0.0, 1.0))
	if _t >= life:
		queue_free()
