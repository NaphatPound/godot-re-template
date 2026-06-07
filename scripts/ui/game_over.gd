extends CanvasLayer
## GameOver (autoload) — shows a "YOU DIED" overlay when SurvivalStats reports death, pauses the game, and
## offers Retry / Main Menu / Quit. Own CanvasLayer at PROCESS_MODE_ALWAYS so its buttons work while the
## tree is paused. Reads SurvivalStats / Score through their public surface; touches no existing node.

const MENU := "res://scenes/main_menu.tscn"

var _root: Control
var _score_label: Label
var _shown := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 80
	_build()
	_root.visible = false
	var ss := get_node_or_null("/root/SurvivalStats")
	if ss and ss.has_signal("died"):
		ss.died.connect(_on_died)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.0, 0.0, 0.72)
	_root.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_root.add_child(box)

	var title := Label.new()
	title.text = "YOU DIED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.85, 0.12, 0.12))
	box.add_child(title)

	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 22)
	_score_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	box.add_child(_score_label)

	box.add_child(_spacer(12))
	box.add_child(_button("RETRY", _on_retry))
	box.add_child(_button("MAIN MENU", _on_menu))
	box.add_child(_button("QUIT", _on_quit))


func _spacer(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 44)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	return b


func _on_died() -> void:
	if _shown:
		return
	_shown = true
	var sc := 0
	var best := 0
	var s := get_node_or_null("/root/Score")
	if s:
		sc = int(s.current); best = int(s.high)
	_score_label.text = "Score  %d         Best  %d" % [sc, best]
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func _hide_and_resume() -> void:
	_root.visible = false
	_shown = false
	get_tree().paused = false


## Refill the survival meters so the run is playable again (otherwise health is still 0 -> instant death).
func _reset_survival() -> void:
	var ss := get_node_or_null("/root/SurvivalStats")
	if ss:
		ss.health = ss.max_health
		ss.hunger = ss.max_hunger
		ss._alive = true
		ss.stats_changed.emit(ss.hunger, ss.health)


func _on_retry() -> void:
	_hide_and_resume()
	_reset_survival()
	get_tree().reload_current_scene()


func _on_menu() -> void:
	_hide_and_resume()
	_reset_survival()
	get_tree().change_scene_to_file(MENU)


func _on_quit() -> void:
	get_tree().quit()
