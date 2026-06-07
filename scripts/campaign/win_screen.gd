extends CanvasLayer
## "CITY CLEARED" victory overlay, instanced by the Stage-2 director and shown on boss death. Mirrors the
## GameOver autoload: own CanvasLayer at PROCESS_MODE_ALWAYS so buttons work while the tree is paused.

const MENU := "res://scenes/main_menu.tscn"
const STAGE1 := "res://scenes/campaign/stage1_city.tscn"

var _root: Control
var _shown := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	_build()
	_root.visible = false


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.03, 0.0, 0.7)
	_root.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_root.add_child(box)
	var title := Label.new()
	title.text = "CITY CLEARED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.4, 0.85, 0.3))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "The mini-boss is down. You survived."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	box.add_child(sub)
	box.add_child(_spacer(12))
	box.add_child(_button("PLAY AGAIN", _on_again))
	box.add_child(_button("MAIN MENU", _on_menu))
	box.add_child(_button("QUIT", _on_quit))


func show_win() -> void:
	if _shown:
		return
	_shown = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func _spacer(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 44)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	return b


func _on_again() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(STAGE1)


func _on_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU)


func _on_quit() -> void:
	get_tree().quit()
