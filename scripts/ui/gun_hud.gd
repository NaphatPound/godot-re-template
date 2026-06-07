extends CanvasLayer
## GunHUD (autoload) — a weapon selector bar near the bottom-centre showing every weapon; the equipped
## one is highlighted with its tracer colour. Reactive to the player's `weapon_changed` signal and built
## from the player's `weapon_names()`. Its own CanvasLayer; touches no existing HUD. Sits just above the
## Radio ticker. Switch weapons with [1]-[4] or the mouse wheel.

var _player: Node = null
var _hb: HBoxContainer
var _chips: Array = []     # Array[PanelContainer]
var _current := 0


func _ready() -> void:
	layer = 22
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hb = HBoxContainer.new()
	_hb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hb.offset_top = -104
	_hb.offset_bottom = -60
	_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_hb.add_theme_constant_override("separation", 6)
	_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hb)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var p := get_tree().get_first_node_in_group(&"player")
		if p and p.has_signal("weapon_changed"):
			_player = p
			if not p.weapon_changed.is_connected(_on_changed):
				p.weapon_changed.connect(_on_changed)
			_populate()


func _populate() -> void:
	if not _chips.is_empty() or _player == null or not _player.has_method("weapon_names"):
		return
	var names: Array = _player.weapon_names()
	for i in names.size():
		var chip := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.4)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		chip.add_theme_stylebox_override("panel", sb)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		chip.add_child(vb)

		var num := Label.new()
		num.text = str(i + 1)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.add_theme_font_size_override("font_size", 12)
		vb.add_child(num)

		var nm := Label.new()
		nm.text = String(names[i])
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 13)
		vb.add_child(nm)

		_hb.add_child(chip)
		_chips.append(chip)

	if _player.has_method("get_weapon_index"):
		_current = _player.get_weapon_index()
	_highlight()


func _on_changed(index: int, _weapon_name: String) -> void:
	_current = index
	_highlight()


func _highlight() -> void:
	for i in _chips.size():
		var chip: PanelContainer = _chips[i]
		var sb: StyleBoxFlat = chip.get_theme_stylebox("panel")
		var active := i == _current
		sb.bg_color = Color(0.12, 0.12, 0.14, 0.85) if active else Color(0, 0, 0, 0.4)
		sb.border_color = _tracer_color(i)
		sb.set_border_width_all(2 if active else 0)
		var vb := chip.get_child(0)
		for c in vb.get_children():
			(c as Label).modulate = Color(1, 1, 1, 1) if active else Color(1, 1, 1, 0.5)


func _tracer_color(i: int) -> Color:
	if _player and _player.has_method("weapon_color"):
		return _player.weapon_color(i)
	return Color(1, 1, 1)
