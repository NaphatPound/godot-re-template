class_name CampaignFX
extends RefCounted
## Forward+ quality setup for the campaign scenes: real-time sun shadows + SSAO (contact occlusion) +
## SSR (screen-space reflections, the wet-street "ray-traced look") + glow for the fires. Tuned to stay
## well above 120 fps on a modern GPU. Applied to the scene's Environment + sun by the stage directors.
## Uses guarded set() so it degrades gracefully if a property name differs across Godot point releases.

static func setup(env: Environment, sun: DirectionalLight3D) -> void:
	if sun:
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 80.0
		sun.shadow_blur = 1.0
	if env == null:
		return
	var high := _effects_high()             # respect the settings-menu "High effects" toggle
	# contact ambient occlusion
	_apply(env,"ssao_enabled", high)
	_apply(env,"ssao_radius", 1.2)
	_apply(env,"ssao_intensity", 2.5)
	# screen-space reflections (glossy/wet surfaces reflect the world)
	_apply(env,"ssr_enabled", high)
	_apply(env,"ssr_max_steps", 32)        # modest = fast; plenty for a street
	_apply(env,"ssr_fade_out", 4.0)
	# let the fires / emissive bloom
	_apply(env,"glow_enabled", true)
	_apply(env,"glow_intensity", 0.6)
	_apply(env,"glow_bloom", 0.15)
	_apply(env,"glow_hdr_threshold", 1.0)


static func _apply(obj: Object, prop: String, value: Variant) -> void:
	if prop in obj:
		obj.set(prop, value)
	else:
		push_warning("CampaignFX: no property '%s' on %s" % [prop, obj.get_class()])


## Read the GameSettings autoload's "High effects" toggle (default true if it's not present).
static func _effects_high() -> bool:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var gs := (ml as SceneTree).root.get_node_or_null("GameSettings")
		if gs and "effects_high" in gs:
			return gs.effects_high
	return true
