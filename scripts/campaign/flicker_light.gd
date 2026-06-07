class_name FlickerLight
extends OmniLight3D
## A flickering point light for the underground (failing fluorescents / sparks). Erratic energy via a couple
## of sines plus occasional brown-out dips. No shadows (cheap; many can be placed).

@export var base_energy := 2.2
@export var range_m := 8.0
@export var flicker := 0.45
@export var seedp := 0.0          # phase offset so lights don't flicker in sync

var _t := 0.0


func _ready() -> void:
	shadow_enabled = false
	omni_range = range_m
	_t = seedp


func _process(delta: float) -> void:
	_t += delta
	var f := 0.65 + 0.25 * sin(_t * 24.0) + 0.18 * sin(_t * 6.3 + 1.7)
	if sin(_t * 2.1 + seedp) > 0.96:        # occasional brown-out
		f *= 0.25
	light_energy = base_energy * clampf(f, 0.05, 1.4)
