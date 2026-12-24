class_name SoundSynth
extends Node
## Procedural WebAssembly-compatible sound effect synthesizer (zero external audio files).
## Generates crisp AudioStreamWAV chimes, clicks, startup tones, and SCRAM alarm pulses in memory.

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var muted: bool = false


func _ready() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
		add_child(p)
		_players.append(p)
	_streams["pickup"] = _make_tone_wav(520.0, 740.0, 0.11, 0.28)
	_streams["place"] = _make_tone_wav(440.0, 320.0, 0.14, 0.30)
	_streams["analyze"] = _make_tone_wav(600.0, 900.0, 0.18, 0.24)
	_streams["startup"] = _make_tone_wav(330.0, 660.0, 0.35, 0.28)
	_streams["warning"] = _make_tone_wav(780.0, 620.0, 0.22, 0.30)
	_streams["scram"] = _make_tone_wav(880.0, 260.0, 0.42, 0.36)


func play_sfx(sfx_name: String) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	if not _streams.has(sfx_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sfx_name]
			p.play()
			return
	_players[0].stream = _streams[sfx_name]
	_players[0].play()


func _make_tone_wav(freq_start: float, freq_end: float, duration_sec: float, gain: float) -> AudioStreamWAV:
	var mix_rate := 22050
	var sample_count := int(float(mix_rate) * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var phase: float = 0.0

	for i in range(sample_count):
		var t := float(i) / float(maxi(1, sample_count - 1))
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(mix_rate)
		var env := sin(t * PI)
		var s := sin(phase) * gain * env
		var pcm := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
