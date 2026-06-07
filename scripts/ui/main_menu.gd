extends Control
## Main menu / title screen (run/main_scene). CITY CAMPAIGN starts the full run; STAGE SELECT jumps to any
## individual stage; TECH DEMO opens the old sandbox; Continue restores the last save. Built in code.

const WORLD := "res://scenes/world.tscn"
const CAMPAIGN := "res://scenes/campaign/stage1_city.tscn"

## Stage-select list: [label, scene]. Each stage is self-contained (preps ammo/health on load).
const STAGES := [
	["1  ·  City", "res://scenes/campaign/stage1_city.tscn"],
	["2  ·  Mini-Boss Arena", "res://scenes/campaign/stage2_boss.tscn"],
	["3  ·  Subway", "res://scenes/campaign/stage3_subway.tscn"],
	["4  ·  Flooded Sewers", "res://scenes/campaign/stage4_sewer.tscn"],
	["5  ·  Mutant Brute", "res://scenes/campaign/stage5_brute.tscn"],
]

var _box: VBoxContainer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.04, 0.05)
	add_child(bg)
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_CENTER)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)
	_show_main()


func _show_main() -> void:
	_clear()
	_title("ZOMBIE SURVIVAL", "Third-Person Shooter")
	_box.add_child(_spacer(20))
	_box.add_child(_button("CITY CAMPAIGN", _on_campaign))
	_box.add_child(_button("STAGE SELECT", _show_stages))
	_box.add_child(_button("TECH DEMO", _on_new))
	var save := get_node_or_null("/root/SaveSystem")
	if save and save.has_method("has_save") and save.has_save():
		_box.add_child(_button("CONTINUE", _on_continue))
	_box.add_child(_button("SETTINGS", _on_settings))
	_box.add_child(_button("QUIT", _on_quit))
	_box.add_child(_spacer(26))
	_hint("in-game:  click to capture mouse  ·  WASD move  ·  RMB aim  ·  LMB shoot  ·  F1 help")


func _show_stages() -> void:
	_clear()
	_title("STAGE SELECT", "Jump to any stage")
	_box.add_child(_spacer(16))
	for s in STAGES:
		_box.add_child(_button(s[0], _on_stage.bind(s[1])))
	_box.add_child(_spacer(14))
	_box.add_child(_button("◄ BACK", _show_main))


func _on_stage(scene: String) -> void:
	_reset_survival()
	get_tree().change_scene_to_file(scene)


# --- UI helpers ---
func _clear() -> void:
	for c in _box.get_children():
		c.queue_free()


func _title(t: String, s: String) -> void:
	var title := Label.new()
	title.text = t
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.85, 0.14, 0.14))
	_box.add_child(title)
	var sub := Label.new()
	sub.text = s
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.7, 0.7, 0.72))
	_box.add_child(sub)


func _hint(text: String) -> void:
	var h := Label.new()
	h.text = text
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_color_override("font_color", Color(0.5, 0.5, 0.52))
	_box.add_child(h)


func _spacer(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280, 44)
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


func _on_campaign() -> void:
	_reset_survival()
	get_tree().change_scene_to_file(CAMPAIGN)


func _on_new() -> void:
	_reset_survival()
	get_tree().change_scene_to_file(WORLD)


func _on_continue() -> void:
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
