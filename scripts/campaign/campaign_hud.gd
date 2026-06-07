extends CanvasLayer
## Minimal campaign HUD: a crosshair, a health bar, an ammo readout, an objective line, and a boss health
## bar. Instanced by the stage directors (NOT an autoload), so it only exists in the campaign scenes and
## never clutters the tech-demo world. Reads SurvivalStats / Ammo through their public surface.

var _health: ProgressBar
var _ammo: Label
var _objective: Label
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_crosshair(root)

	_health = ProgressBar.new()
	_health.show_percentage = false
	_health.min_value = 0.0
	_health.max_value = 100.0
	_health.value = 100.0
	_health.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_health.offset_left = 20
	_health.offset_top = -46
	_health.offset_right = 270
	_health.offset_bottom = -24
	root.add_child(_health)
	var hp := Label.new()
	hp.text = "HEALTH"
	hp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hp.offset_left = 22
	hp.offset_top = -68
	hp.add_theme_font_size_override("font_size", 14)
	hp.add_theme_color_override("font_color", Color(0.85, 0.85, 0.88))
	root.add_child(hp)

	_ammo = Label.new()
	_ammo.text = "-- / --"
	_ammo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo.offset_left = -200
	_ammo.offset_top = -54
	_ammo.offset_right = -20
	_ammo.offset_bottom = -20
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo.add_theme_font_size_override("font_size", 28)
	_ammo.add_theme_color_override("font_color", Color(0.95, 0.92, 0.7))
	root.add_child(_ammo)

	_objective = Label.new()
	_objective.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_objective.offset_top = 16
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.add_theme_font_size_override("font_size", 22)
	_objective.add_theme_color_override("font_color", Color(0.95, 0.9, 0.6))
	root.add_child(_objective)

	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -240
	_boss_box.offset_right = 240
	_boss_box.offset_top = 48
	_boss_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_box.visible = false
	var blbl := Label.new()
	blbl.text = "MINI-BOSS"
	blbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blbl.add_theme_font_size_override("font_size", 18)
	blbl.add_theme_color_override("font_color", Color(0.95, 0.3, 0.3))
	_boss_box.add_child(blbl)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.min_value = 0.0
	_boss_bar.max_value = 100.0
	_boss_bar.value = 100.0
	_boss_bar.custom_minimum_size = Vector2(480, 16)
	_boss_box.add_child(_boss_bar)
	root.add_child(_boss_box)


func _build_crosshair(root: Control) -> void:
	var c := Control.new()
	c.anchor_left = 0.5
	c.anchor_top = 0.5
	c.anchor_right = 0.5
	c.anchor_bottom = 0.5
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	var col := Color(1, 1, 1, 0.8)
	var gap := 5.0
	var ln := 9.0
	var th := 2.0
	_tick(c, Vector2(-gap - ln, -th * 0.5), Vector2(ln, th), col)   # left
	_tick(c, Vector2(gap, -th * 0.5), Vector2(ln, th), col)          # right
	_tick(c, Vector2(-th * 0.5, -gap - ln), Vector2(th, ln), col)    # top
	_tick(c, Vector2(-th * 0.5, gap), Vector2(th, ln), col)          # bottom


func _tick(parent: Control, pos: Vector2, size: Vector2, col: Color) -> void:
	var r := ColorRect.new()
	r.color = col
	r.position = pos
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)


func _process(_delta: float) -> void:
	var ss := get_node_or_null("/root/SurvivalStats")
	if ss and "health" in ss and "max_health" in ss:
		_health.max_value = ss.max_health
		_health.value = clampf(ss.health, 0.0, ss.max_health)
	var am := get_node_or_null("/root/Ammo")
	if am and "magazine" in am and am.has_method("reserve"):
		_ammo.text = "%d / %d" % [am.magazine, am.reserve()]


func set_objective(text: String) -> void:
	if _objective:
		_objective.text = text


func set_boss_health(hp: float, max_hp: float) -> void:
	if _boss_box == null:
		return
	_boss_box.visible = true
	_boss_bar.max_value = maxf(max_hp, 1.0)
	_boss_bar.value = clampf(hp, 0.0, max_hp)
