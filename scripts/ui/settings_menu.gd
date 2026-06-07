extends CanvasLayer
## GameSettings (autoload) — an options overlay: mouse sensitivity, master volume, fullscreen. Toggled
## with [F4] and reachable from the main menu's SETTINGS button. Persists to user://settings.json and
## re-applies on launch. Own CanvasLayer at PROCESS_MODE_ALWAYS; in group "ui_persistent" so HudGate keeps
## it available on every scene (including the menu). Pauses the tree while open; restores the mouse mode.

const SAVE_PATH := "user://settings.json"

var mouse_sensitivity := 0.0032
var master_volume := 1.0
var fullscreen := false

var _root: Control
var _sens_label: Label
var _vol_label: Label
var _prev_mouse := Input.MOUSE_MODE_VISIBLE
var _prev_paused := false
var _open := false


func _enter_tree() -> void:
	if not InputMap.has_action(&"settings"):
		InputMap.add_action(&"settings")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_F4
		InputMap.action_add_event(&"settings", e)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	add_to_group(&"ui_persistent")
	_build()
	_root.visible = false
	_load()
	_apply_all()


func _process(_delta: float) -> void:
	# keep the (per-scene, freshly built) camera rig in sync with the saved sensitivity
	var rig := get_tree().get_first_node_in_group(&"camera_rig")
	if rig and "sensitivity" in rig and not is_equal_approx(rig.sensitivity, mouse_sensitivity):
		rig.sensitivity = mouse_sensitivity


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"settings"):
		toggle()


func toggle() -> void:
	if _open: close()
	else: open()


func open() -> void:
	if _open:
		return
	_open = true
	_prev_mouse = Input.mouse_mode
	_prev_paused = get_tree().paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	_root.visible = true
	get_tree().paused = true


func close() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	get_tree().paused = _prev_paused
	Input.mouse_mode = _prev_mouse


# --- UI ---
func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.62)
	_root.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 14)
	_root.add_child(box)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	box.add_child(title)
	box.add_child(_spacer(8))

	_sens_label = Label.new()
	box.add_child(_sens_label)
	var sens := HSlider.new()
	sens.min_value = 0.001; sens.max_value = 0.01; sens.step = 0.0001
	sens.value = mouse_sensitivity
	sens.custom_minimum_size = Vector2(380, 18)
	sens.value_changed.connect(_on_sens)
	box.add_child(sens)

	_vol_label = Label.new()
	box.add_child(_vol_label)
	var vol := HSlider.new()
	vol.min_value = 0.0; vol.max_value = 1.0; vol.step = 0.01
	vol.value = master_volume
	vol.custom_minimum_size = Vector2(380, 18)
	vol.value_changed.connect(_on_vol)
	box.add_child(vol)

	box.add_child(_spacer(4))
	var fs := CheckButton.new()
	fs.text = "Fullscreen"
	fs.button_pressed = fullscreen
	fs.toggled.connect(_on_fullscreen)
	box.add_child(fs)

	box.add_child(_spacer(12))
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(180, 42)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(close)
	box.add_child(back)


func _spacer(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c


func _refresh() -> void:
	_sens_label.text = "Mouse sensitivity:  %.4f" % mouse_sensitivity
	_vol_label.text = "Master volume:  %d%%" % int(round(master_volume * 100.0))


func _on_sens(v: float) -> void:
	mouse_sensitivity = v
	_apply_sensitivity(); _refresh(); _save()


func _on_vol(v: float) -> void:
	master_volume = v
	_apply_volume(); _refresh(); _save()


func _on_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_fullscreen(); _save()


# --- apply ---
func _apply_all() -> void:
	_apply_sensitivity(); _apply_volume(); _apply_fullscreen()


func _apply_sensitivity() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig")
	if rig and "sensitivity" in rig:
		rig.sensitivity = mouse_sensitivity


func _apply_volume() -> void:
	var db := -80.0 if master_volume <= 0.001 else linear_to_db(master_volume)
	AudioServer.set_bus_volume_db(0, db)


func _apply_fullscreen() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


# --- persistence ---
func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"sensitivity": mouse_sensitivity, "volume": master_volume, "fullscreen": fullscreen}, "\t"))
	f.close()


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) == TYPE_DICTIONARY:
		mouse_sensitivity = clampf(float(d.get("sensitivity", mouse_sensitivity)), 0.001, 0.01)
		master_volume = clampf(float(d.get("volume", master_volume)), 0.0, 1.0)
		fullscreen = bool(d.get("fullscreen", fullscreen))
