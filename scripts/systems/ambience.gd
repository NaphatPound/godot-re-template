extends Node
## Ambience (autoload) — procedural footstep ticks while the player walks/runs, plus a low ambient drone
## bed in the World scene. Synthesized at runtime (no audio assets), like GunAudio/ZombieAudio. The drone
## loops seamlessly (sines at integer multiples of the loop rate; breath noise windowed to zero at the
## seam). Additive / key-free.

const SR := 22050
const WORLD := "res://scenes/world.tscn"

var _steps: Array = []
var _next := 0
var _step: AudioStreamWAV
var _drone: AudioStreamPlayer
var _step_t := 0.0
var _player: Node = null


func _ready() -> void:
	for i in 4:
		var pl := AudioStreamPlayer.new()
		pl.bus = &"Master"
		add_child(pl)
		_steps.append(pl)
	_step = _bake_step()
	_drone = AudioStreamPlayer.new()
	_drone.bus = &"Master"
	_drone.stream = _bake_drone()
	_drone.volume_db = -22.0
	add_child(_drone)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player")

	var scene := get_tree().current_scene
	var in_world := scene != null and scene.scene_file_path == WORLD
	if in_world and not _drone.playing:
		_drone.play()
	elif not in_world and _drone.playing:
		_drone.stop()

	if _player is CharacterBody3D:
		var cb := _player as CharacterBody3D
		var spd := Vector2(cb.velocity.x, cb.velocity.z).length()
		if spd > 0.6 and cb.is_on_floor():
			_step_t -= delta
			if _step_t <= 0.0:
				_step_t = 0.32 if spd > 3.0 else 0.48     # quicker steps when sprinting
				_play_step()
		else:
			_step_t = 0.0


func _play_step() -> void:
	var pl: AudioStreamPlayer = _steps[_next]
	_next = (_next + 1) % _steps.size()
	pl.stream = _step
	pl.pitch_scale = randf_range(0.9, 1.12)
	pl.volume_db = -13.0
	pl.play()


func _bake_step() -> AudioStreamWAV:
	var dur := 0.12
	var n := int(SR * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var prev := 0.0
	for i in n:
		var t := float(i) / SR
		var env := exp(-t / 0.04)
		var body := randf_range(-1.0, 1.0)
		prev = lerpf(prev, body, 0.25)                     # low-passed = a soft footfall
		var s := clampf((prev * 0.6 + sin(TAU * 55.0 * t) * 0.4) * env, -1.0, 1.0)
		s *= clampf(t / 0.002, 0.0, 1.0)
		var v := int(s * 0.7 * 32767.0)
		data[i * 2] = v & 0xFF; data[i * 2 + 1] = (v >> 8) & 0xFF
	return _wav(data, false)


func _bake_drone() -> AudioStreamWAV:
	var dur := 2.0                                          # 0.5 Hz loop rate
	var n := int(SR * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var t := float(i) / SR
		var tone := sin(TAU * 55.0 * t) * 0.4 + sin(TAU * 82.5 * t) * 0.25 + sin(TAU * 110.0 * t) * 0.15
		var breath := randf_range(-1.0, 1.0) * 0.05 * sin(PI * t / dur)   # windowed -> seamless seam
		var wob := 0.82 + 0.18 * sin(TAU * 0.5 * t)
		var s := clampf((tone + breath) * wob * 0.5, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF; data[i * 2 + 1] = (v >> 8) & 0xFF
	return _wav(data, true, n)


func _wav(data: PackedByteArray, loop: bool, n := 0) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w
