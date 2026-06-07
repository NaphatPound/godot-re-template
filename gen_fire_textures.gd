extends Node
## CLI texture generator — procedurally creates the fire + smoke particle sprites for the burning-car VFX,
## so no image is downloaded; the textures are made in code. Re-run any time with:
##   godot --headless --path . gen_fire_textures.tscn --quit-after 30
## Writes PNGs to res://vfx/ (consumed by scripts/campaign/fire_vfx.gd).

const SIZE := 128


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://vfx")
	_save(_radial(0.0, 1.0, 1.0, 1.0), "res://vfx/fire_soft.png")     # soft hot blob (the ramp tints it)
	_save(_smoke(), "res://vfx/smoke_soft.png")                        # wispy grey puff
	print("VFX textures written to res://vfx/")
	get_tree().quit()


## A soft round blob: white RGB, alpha = smooth falloff from the centre.
func _radial(noise_amt: float, r: float, g: float, b: float) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var c := SIZE * 0.5
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x - c + 0.5, y - c + 0.5).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)              # smoothstep
			a = pow(a, 1.4)
			if noise_amt > 0.0:
				a *= 1.0 - noise_amt * randf()
			img.set_pixel(x, y, Color(r, g, b, clampf(a, 0.0, 1.0)))
	return img


## A wispy smoke puff: soft grey blob broken up by FastNoiseLite so it isn't a perfect circle.
func _smoke() -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 0.045
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var c := SIZE * 0.5
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x - c + 0.5, y - c + 0.5).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			var nv := 0.5 + 0.5 * n.get_noise_2d(x, y)
			a *= clampf(nv * 1.3, 0.0, 1.0)
			var g := 0.7 + 0.3 * nv
			img.set_pixel(x, y, Color(g, g, g, clampf(a * 0.8, 0.0, 1.0)))
	return img


func _save(img: Image, path: String) -> void:
	print("  ", path, " err=", img.save_png(path))
