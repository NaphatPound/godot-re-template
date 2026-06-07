extends Control
## Main menu / title screen — the game's entry scene (run/main_scene). New Game starts a fresh world;
## Continue restores the last save first; Quit exits. Builds its UI in code to match the project style.

const WORLD := "res://scenes/world.tscn"
const CAMPAIGN := "res://scenes/campaign/stage1_city.tscn"


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.04, 0.05)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	add_child(box)

	var title := Label.new()
	title.text = "ZOMBIE SURVIVAL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 60)
	title.add_theme_color_override("font_color", Color(0.85, 0.14, 0.14))
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Third-Person Shooter"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.7, 0.7, 0.72))
	box.add_child(sub)

	box.add_child(_spacer(26))
	box.add_child(_button("CITY CAMPAIGN", _on_campaign))
	box.add_child(_button("TECH DEMO", _on_new))
	var save := get_node_or_null("/root/SaveSystem")
	if save and save.has_method("has_save") and save.has_save():
		box.add_child(_button("CONTINUE", _on_continue))
	box.add_child(_button("SETTINGS", _on_settings))
	box.add_child(_button("QUIT", _on_quit))

	box.add_child(_spacer(30))
	var hint := Label.new()
	hint.text = "in-game:  click to capture mouse  ·  WASD move  ·  RMB aim  ·  LMB shoot  ·  F1 help"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.5, 0.5, 0.52))
	box.add_child(hint)


func _spacer(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 46)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	return b


## Refill the survival meters so a fresh run doesn't start damaged (autoloads persist across scenes).
func _reset_survival() -> void:
	var ss := get_node_or_null("/root/SurvivalStats")
	if ss:
		ss.health = ss.max_health
		ss.hunger = ss.max_hunger
		ss._alive = true
		ss.stats_changed.emit(ss.hunger, ss.health)


## The 2-stage zombie City Campaign (the primary game).
func _on_campaign() -> void:
	_reset_survival()
	get_tree().change_scene_to_file(CAMPAIGN)


## The original open-sandbox tech-demo world (all the survival systems).
func _on_new() -> void:
	_reset_survival()
	get_tree().change_scene_to_file(WORLD)


func _on_continue() -> void:
	# autoloads persist, so restoring the save here (before the world loads) is enough
	var save := get_node_or_null("/root/SaveSystem")
	if save and save.has_method("load_game"):
		save.load_game()
	get_tree().change_scene_to_file(WORLD)


func _on_settings() -> void:
	var s := get_node_or_null("/root/GameSettings")
	if s and s.has_method("open"):
		s.open()


func _on_quit() -> void:
	get_tree().quit()
