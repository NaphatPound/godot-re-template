extends Node
## Gamepad (autoload) — makes the game playable on a controller by appending joypad events to the input
## actions registered elsewhere: left stick moves, LT aims, RT fires, [X] reloads, START opens settings.
## Right-stick look is read directly by the CameraRig. Additive — it only adds events / loosens deadzones
## on existing actions; it edits no other source. (Weapon switch + melee stay on mouse/keyboard.)

const MOVE := [&"move_left", &"move_right", &"move_forward", &"move_back"]


func _ready() -> void:
	_axis(&"move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis(&"move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis(&"move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis(&"move_back", JOY_AXIS_LEFT_Y, 1.0)
	_axis(&"aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(&"attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_button(&"reload", JOY_BUTTON_X)
	_button(&"settings", JOY_BUTTON_START)
	for a in MOVE:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, 0.2)


func _axis(action: StringName, axis: int, dir: float) -> void:
	if not InputMap.has_action(action):
		return
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = dir
	InputMap.action_add_event(action, e)


func _button(action: StringName, btn: int) -> void:
	if not InputMap.has_action(action):
		return
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	InputMap.action_add_event(action, e)
