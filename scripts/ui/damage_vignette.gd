extends CanvasLayer
## DamageVignette (autoload) — flashes a red screen-edge vignette when the player loses health, scaled by
## how much was lost, then fades. Listens to SurvivalStats.stats_changed. Own CanvasLayer; HudGate keeps it
## to the World scene. Procedurally generated texture (no assets). Additive / key-free.

var _tex: TextureRect
var _flash := 0.0
var _prev_health := -1.0


func _ready() -> void:
	layer = 60
	_build()
	var ss := get_node_or_null("/root/SurvivalStats")
	if ss and ss.has_signal("stats_changed"):
		ss.stats_changed.connect(_on_stats)


func _build() -> void:
	_tex = TextureRect.new()
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex.texture = _make_vignette()
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.modulate = Color(1, 1, 1, 0)
	add_child(_tex)


func _on_stats(_hunger: float, health: float) -> void:
	if _prev_health < 0.0:
		_prev_health = health
		return
	if health < _prev_health - 0.01:
		_flash = clampf(_flash + (_prev_health - health) / 18.0, 0.0, 1.0)
	_prev_health = health


func _process(delta: float) -> void:
	if _flash <= 0.0:
		return
	_flash = maxf(0.0, _flash - delta * 1.6)
	_tex.modulate.a = _flash * 0.6


## A red ring: transparent center, opaque-red edges.
func _make_vignette() -> ImageTexture:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := Vector2(s, s) * 0.5
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (s * 0.5)
			img.set_pixel(x, y, Color(0.8, 0.0, 0.0, smoothstep(0.5, 1.05, d)))
	return ImageTexture.create_from_image(img)
