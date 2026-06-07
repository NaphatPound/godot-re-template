extends Node
## ZombieAudio (autoload) — procedural zombie sounds, synthesised at runtime (no audio assets, same trick
## as GunAudio). Plays ambient groans while any zombie is alive, plus hit / death / attack one-shots that
## the zombies trigger when shot or clawing. A small voice pool lets sounds overlap. Key-free / additive.

const SR := 22050
const VOICES := 6

var _pool: Array = []
var _next := 0
var _groan: AudioStreamWAV
var _groan2: AudioStreamWAV
var _hit: AudioStreamWAV
var _death: AudioStreamWAV
var _attack: AudioStreamWAV
var _ambient_cd := 3.0


func _ready() -> void:
	for i in VOICES:
		var pl := AudioStreamPlayer.new()
		pl.bus = &"Master"
		add_child(pl)
		_pool.append(pl)
	_groan = _bake_groan(0.7, 116.0, 96.0, 0.18)
	_groan2 = _bake_groan(0.85, 92.0, 78.0, 0.22)
	_hit = _bake_hit()
	_death = _bake_groan(1.0, 132.0, 54.0, 0.28)     # longer + slides further down = a dying moan
	_attack = _bake_attack()


func _process(delta: float) -> void:
	# ambient groans on a random cadence whenever zombies are around
	_ambient_cd -= delta
	if _ambient_cd <= 0.0:
		_ambient_cd = randf_range(2.5, 6.5)
		if not get_tree().get_nodes_in_group(&"dummy").is_empty():
			_play(_groan if randf() < 0.5 else _groan2, randf_range(0.85, 1.1), -7.0)


# --- public one-shots the zombies call ---
func hit() -> void:    _play(_hit, randf_range(0.95, 1.1), -3.0)
func death() -> void:  _play(_death, randf_range(0.9, 1.05), 0.0)
func attack() -> void: _play(_attack, randf_range(0.95, 1.08), -2.0)


func _play(stream: AudioStreamWAV, pitch: float, vol_db: float) -> void:
	if stream == null or _pool.is_empty():
		return
	var pl: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	pl.stream = stream
	pl.pitch_scale = pitch
	pl.volume_db = vol_db
	pl.play()


## A wet, guttural groan: a sawtooth-ish tone gliding f0->f1 with slow vibrato + breath noise, enveloped.
func _bake_groan(dur: float, f0: float, f1: float, noise_amt: float) -> AudioStreamWAV:
	var n := int(SR * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / SR
		var k := t / dur
		var f := lerpf(f0, f1, k) * (1.0 + 0.06 * sin(TAU * 5.0 * t))    # vibrato
		phase += TAU * f / SR
		var saw: float = 2.0 * (phase / TAU - floor(phase / TAU + 0.5))   # band-ish sawtooth
		var growl: float = saw * 0.7 + sin(phase) * 0.3
		var breath := randf_range(-1.0, 1.0) * noise_amt
		var env := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.6, 1.0, k))
		var s := clampf((growl + breath) * env * 0.7, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF; data[i * 2 + 1] = (v >> 8) & 0xFF
	return _wav(data)


## Short wet impact thud for a bullet landing on flesh.
func _bake_hit() -> AudioStreamWAV:
	var dur := 0.14
	var n := int(SR * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var prev := 0.0
	for i in n:
		var t := float(i) / SR
		var env := exp(-t / 0.03)
		var body := randf_range(-1.0, 1.0)
		prev = lerpf(prev, body, 0.35)                   # low-passed -> "thud", not "tick"
		var thump := sin(TAU * 70.0 * t) * exp(-t / 0.05)
		var s := clampf((prev * 0.7 + thump * 0.6) * env, -1.0, 1.0)
		s *= clampf(t / 0.002, 0.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF; data[i * 2 + 1] = (v >> 8) & 0xFF
	return _wav(data)


## A rasping snarl for the claw attack.
func _bake_attack() -> AudioStreamWAV:
	var dur := 0.34
	var n := int(SR * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / SR
		var k := t / dur
		var f := lerpf(180.0, 110.0, k)
		phase += TAU * f / SR
		var growl: float = (2.0 * (phase / TAU - floor(phase / TAU + 0.5))) * 0.6
		var rasp := randf_range(-1.0, 1.0) * 0.5
		var env := smoothstep(0.0, 0.04, k) * (1.0 - smoothstep(0.5, 1.0, k))
		var s := clampf((growl + rasp) * env * 0.8, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF; data[i * 2 + 1] = (v >> 8) & 0xFF
	return _wav(data)


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	return w
