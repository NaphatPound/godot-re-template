extends Node
## HudGate (autoload) — the gameplay HUD/UI overlays are global CanvasLayer autoloads, so they would draw
## on top of the main menu and any non-gameplay scene. This shows them only while the World scene is
## current and hides them everywhere else (menu, etc.). Additive: it toggles nothing but each layer's
## .visible, and only when the scene actually changes. Loaded last so every HUD layer already exists.

const WORLD := "res://scenes/world.tscn"

var _last: Object = null


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == _last:
		return
	_last = scene
	var in_world := scene != null and scene.scene_file_path == WORLD
	# some HUD autoloads ARE a CanvasLayer; others are a plain Node that holds a CanvasLayer child — so
	# walk each autoload's subtree and toggle every CanvasLayer. Skip self and the active scene (its own
	# UI rides the scene, not the gate).
	for child in get_parent().get_children():       # siblings under /root = the autoloads + current scene
		if child != self and child != scene and not child.is_in_group(&"ui_persistent"):
			_set_layers(child, in_world)


func _set_layers(n: Node, vis: bool) -> void:
	if n is CanvasLayer:
		(n as CanvasLayer).visible = vis
	for c in n.get_children():
		_set_layers(c, vis)
