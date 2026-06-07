class_name BloodBurstNode
extends Node3D
## A bold blood splatter spawned by BloodFX at the impact point of a hostile hit, then frees itself.
## Built to be UNMISSABLE and view-angle independent:
##   - a camera-facing billboard "splat" using a PROCEDURAL blood texture (round core + scattered
##     droplets), drawn UNSHADED (the warm muzzle light can't tint it) and with no_depth_test so the
##     enemy mesh can't occlude it. Coloured deep crimson so it stands out from the dummy's bright-red
##     hit-flash,
##   - a one-shot CPUParticles3D droplet spray that arcs out and falls (CPU, not GPU, for GL/Web).
## The texture is generated once and shared across all bursts (static cache).

@export var lifetime := 1.0

static var _tex: ImageTexture

const START_SCALE := 0.4

var surface_normal := Vector3.ZERO     # orients the splat onto the body (set in setup)
var intensity := 1.0                    # scales the splat size + droplet count (bigger hit = more blood)

var _t := 0.0
var _splat: MeshInstance3D
var _mat: StandardMaterial3D
var _peak := 0.8


## Place + build the burst. Call AFTER add_child (the node must be in the tree to set global_position).
## `p_intensity` (~0.5..3) scales how much blood: a big hit (rifle / headshot) throws a wider, fuller
## splatter than a chip hit. We position FIRST, then build the splat and start the one-shot droplet spray,
## so the world-space particles emit from the impact point — not from the origin where the node first sits.
func setup(point: Vector3, normal: Vector3, p_intensity: float = 1.0) -> void:
	intensity = clampf(p_intensity, 0.4, 3.5)
	_peak = 0.8 * sqrt(intensity)
	surface_normal = normal if normal.length() > 0.01 else Vector3.UP
	global_position = point + surface_normal * 0.05
	_build_splat()
	_build_particles()


func _build_splat() -> void:
	# A pivot oriented to the surface normal holds the splat so it lies ON the body surface (facing
	# outward). The splat is scaled in _process — scaling the pivot's child keeps the orientation intact.
	var pivot := Node3D.new()
	if surface_normal.length() > 0.01:
		var up := Vector3.UP
		if absf(surface_normal.normalized().dot(up)) > 0.95:
			up = Vector3.RIGHT
		pivot.transform = Transform3D(Basis.looking_at(-surface_normal, up), Vector3.ZERO)
	add_child(pivot)

	_splat = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_splat.mesh = q
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.5, 0.0, 0.01, 0.96)        # deep crimson
	_mat.albedo_texture = _splat_texture()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if surface_normal.length() <= 0.01:
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED   # fallback: face the camera
		_mat.billboard_keep_scale = true
	_splat.material_override = _mat
	_splat.scale = Vector3.ONE * START_SCALE
	pivot.add_child(_splat)


func _build_particles() -> void:
	var p := CPUParticles3D.new()
	p.local_coords = false        # spray + gravity in WORLD space, anchored at the impact (set in setup)
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = true
	p.amount = clampi(int(round(40.0 * intensity)), 16, 170)   # more droplets for a bigger hit
	p.lifetime = 0.7
	p.direction = Vector3(0.0, 0.3, 0.0)
	p.spread = 95.0
	p.gravity = Vector3(0.0, -9.5, 0.0)
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 9.0 * clampf(sqrt(intensity), 0.85, 1.8)   # big hits spray faster/wider
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.18

	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 6
	sph.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.0, 0.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sph.material = mat
	p.mesh = sph
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / lifetime, 0.0, 1.0)
	if _splat:
		var sc: float = lerpf(START_SCALE, _peak, clampf(k * 8.0, 0.0, 1.0))   # already big, pop to full fast
		_splat.scale = Vector3(sc, sc, sc)
		_mat.albedo_color.a = 0.96 * (1.0 - smoothstep(0.45, 1.0, k))          # hold, then fade out late
	if _t >= lifetime:
		queue_free()


## Build (once) a blood-splatter alpha mask: a soft round core plus scattered droplets. White RGB so the
## material's albedo_color tints it; alpha carries the shape.
static func _splat_texture() -> ImageTexture:
	if _tex != null:
		return _tex
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var c := Vector2(s, s) * 0.5
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (s * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.55, 0.0, d)))
	for i in 20:
		var ang := randf() * TAU
		var rr := randf_range(0.30, 0.52) * s
		_stamp(img, c.x + cos(ang) * rr, c.y + sin(ang) * rr, randf_range(1.5, 4.5))
	_tex = ImageTexture.create_from_image(img)
	return _tex


static func _stamp(img: Image, cx: float, cy: float, rad: float) -> void:
	var s := img.get_width()
	var x0 := maxi(0, int(cx - rad))
	var x1 := mini(s - 1, int(cx + rad))
	var y0 := maxi(0, int(cy - rad))
	var y1 := mini(s - 1, int(cy + rad))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(cx, cy)) / rad
			if d < 1.0:
				var a := maxf(img.get_pixel(x, y).a, smoothstep(1.0, 0.2, d))
				img.set_pixel(x, y, Color(1, 1, 1, a))
