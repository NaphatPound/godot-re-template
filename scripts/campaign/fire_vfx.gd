class_name FireVFX
extends Node3D
## A burning-car fire effect built entirely in code: additive flame particles + rising smoke + a flickering
## point light. Uses the procedurally-generated sprites in res://vfx/ (made by _gen_vfx, no downloaded art).
## CPUParticles3D so it runs on the GL Compatibility / web renderer.

@export var scale_factor := 1.0

var _light: OmniLight3D
var _t := 0.0
var _base_energy := 2.6


func _ready() -> void:
	_build_flames(load("res://vfx/fire_soft.png"))
	_build_smoke(load("res://vfx/smoke_soft.png"))
	_build_light()


func _build_flames(tex: Texture2D) -> void:
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 0.7
	p.lifetime_randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 * scale_factor
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0, 1.6, 0)              # fire rises
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.3
	p.scale_amount_min = 0.5 * scale_factor
	p.scale_amount_max = 1.0 * scale_factor
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.55))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1.0, 0.15))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 0.7, 1.0), Color(1.0, 0.55, 0.12, 1.0),
		Color(0.85, 0.16, 0.03, 0.8), Color(0.15, 0.0, 0.0, 0.0)])
	p.color_ramp = g
	p.mesh = _quad(0.7 * scale_factor, tex, BaseMaterial3D.BLEND_MODE_ADD)
	add_child(p)


func _build_smoke(tex: Texture2D) -> void:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 2.2
	p.lifetime_randomness = 0.5
	p.position = Vector3(0, 0.8 * scale_factor, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25 * scale_factor
	p.direction = Vector3.UP
	p.spread = 22.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.3
	p.scale_amount_min = 0.6 * scale_factor
	p.scale_amount_max = 1.1 * scale_factor
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.5))
	sc.add_point(Vector2(1.0, 2.2))            # smoke expands as it rises
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([
		Color(0.2, 0.2, 0.2, 0.0), Color(0.16, 0.16, 0.16, 0.5), Color(0.08, 0.08, 0.08, 0.0)])
	p.color_ramp = g
	p.mesh = _quad(1.0 * scale_factor, tex, BaseMaterial3D.BLEND_MODE_MIX)
	add_child(p)


func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.22)
	_light.omni_range = 7.0 * scale_factor
	_light.light_energy = _base_energy
	_light.shadow_enabled = false
	_light.position = Vector3(0, 0.6 * scale_factor, 0)
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	if _light:
		var f := 0.72 + 0.28 * sin(_t * 19.0) + 0.16 * sin(_t * 7.3 + 1.0)
		_light.light_energy = _base_energy * maxf(f, 0.2)


## A camera-facing textured quad for the particles; `blend` = ADD (fire glow) or MIX (smoke).
func _quad(size: float, tex: Texture2D, blend: int) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = blend
	m.vertex_color_use_as_albedo = true
	m.disable_ambient_light = true
	q.material = m
	return q
