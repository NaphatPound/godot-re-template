extends Node
## GunAudio (autoload) — plays a gunshot when the player fires. The template ships no audio assets, so
## each weapon's report is SYNTHESISED procedurally (a low-passed noise burst + a low sine "thump" shaped
## by a fast exponential decay) into an AudioStreamWAV, baked once per weapon and played through a small
## voice pool so rapid fire overlaps. Lazily connects to the player's `fired` signal and reads the active
## weapon's "sound" id. The first mouse click (pointer-lock capture) is the user gesture that unlocks Web
## audio, so by the time the player shoots, sound is allowed. Key-free / additive.

const SR := 22050         # sample rate (Hz) — modest, plenty for a short noisy report
const VOICES := 6

var _player: Node = null
var _streams := {}        # sound id (String) -> AudioStreamWAV
var _pool: Array = []     # Array[AudioStreamPlayer]
var _next := 0


func _ready() -> void:
	for i in VOICES:
		var pl := AudioStreamPlayer.new()
		pl.bus = &"Master"
		add_child(pl)
		_pool.append(pl)
	# pre-bake the four reports (dur s, thump Hz, decay factor, noise amount)
	_streams["pistol"] = _make_gunshot(0.22, 130.0, 0.5, 0.9)
	_streams["smg"] = _make_gunshot(0.15, 165.0, 0.6, 0.85)
	_streams["shotgun"] = _make_gunshot(0.42, 80.0, 0.35, 1.0)
	_streams["rifle"] = _make_gunshot(0.3, 95.0, 0.45, 1.0)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var p := get_tree().get_first_node_in_group(&"player")
		if p and p.has_signal("fired") and not p.fired.is_connected(_on_fired):
			p.fired.connect(_on_fired)
			_player = p


func _on_fired() -> void:
	var id := "pistol"
	if _player and _player.has_method("current_weapon"):
		id = String(_player.current_weapon().get("sound", "pistol"))
	var stream: AudioStream = _streams.get(id, _streams.get("pistol"))
	if stream == null or _pool.is_empty():
		return
	var pl: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	pl.stream = stream
	pl.pitch_scale = randf_range(0.96, 1.05)
	pl.play()


## Bake a short gunshot to a 16-bit mono AudioStreamWAV.
##   dur        — clip length in seconds
##   f0         — thump frequency (Hz); lower = boomier
##   decay      — body decay (fraction of dur for the exp time-constant); smaller = snappier
##   noise_amt  — white-noise level (0..1)
func _make_gunshot(dur: float, f0: float, decay: float, noise_amt: float) -> AudioStreamWAV:
	var n := int(SR * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev := 0.0
	for i in n:
		var t := float(i) / SR
		var env := exp(-t / maxf(0.001, decay * dur))
		var body := randf_range(-1.0, 1.0) * noise_amt
		prev = lerpf(prev, body, 0.5)                 # one-pole low-pass for a fuller "boom"
		var thump := sin(TAU * f0 * t) * exp(-t / 0.12)
		var s := (prev * 0.8 + thump * 0.5) * env
		s *= clampf(t / 0.002, 0.0, 1.0)              # 2 ms attack ramp removes the initial click
		s = clampf(s, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = false
	wav.data = data
	return wav
