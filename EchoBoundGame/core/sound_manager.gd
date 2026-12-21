extends Node
## ECHOBOUND Phase G Procedural Audio Engine:
## Synthesizes lossless PCM AudioStreamWAV parkour/comic SFX on startup, pools voices
## on the SFX/UI buses, and drives dynamic velocity-scaled wind + cyber synth ambience.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _ui_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _wind_db_target: float = -48.0
var _step_cd: float = 0.0
var _headless: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	if _headless:
		return
	_build_streams()
	_build_players()


func _process(delta: float) -> void:
	if _headless:
		return
	_step_cd = maxf(0.0, _step_cd - delta)
	var players := get_tree().get_nodes_in_group(&"player")
	var target_db: float = -52.0
	var target_pitch: float = 0.85
	if not players.is_empty():
		var p := players[0] as CharacterBody3D
		if p and is_instance_valid(p):
			var spd: float = p.velocity.length()
			var wind_t: float = clampf((spd - 5.5) / 14.0, 0.0, 1.0)
			target_db = lerpf(-50.0, -11.0, wind_t)
			target_pitch = lerpf(0.82, 1.48, wind_t)
	_wind_db_target = lerpf(_wind_db_target, target_db, 1.0 - exp(-7.0 * delta))
	if _wind_player:
		_wind_player.volume_db = _wind_db_target
		_wind_player.pitch_scale = lerpf(_wind_player.pitch_scale, target_pitch, 1.0 - exp(-5.0 * delta))


func play_sfx(clip_name: String, vol_db: float = -4.0, pitch_var: float = 0.08) -> void:
	if _headless or _pool.is_empty() or not _streams.has(clip_name):
		return
	var player := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	player.stream = _streams[clip_name] as AudioStreamWAV
	player.volume_db = vol_db
	player.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	player.play()


func play_step(sprinting: bool = false) -> void:
	if _headless or _step_cd > 0.0:
		return
	_step_cd = 0.24 if sprinting else 0.36
	play_sfx("step", -11.0 if not sprinting else -7.0, 0.14)


func play_ui(clip_name: String = "ui", vol_db: float = -6.0) -> void:
	if _headless or not _ui_player or not _streams.has(clip_name):
		return
	_ui_player.stream = _streams[clip_name] as AudioStreamWAV
	_ui_player.volume_db = vol_db
	_ui_player.pitch_scale = 1.0 + randf_range(-0.04, 0.04)
	_ui_player.play()


func _build_players() -> void:
	for _i in POOL_SIZE:
		var ap := AudioStreamPlayer.new()
		ap.bus = &"SFX"
		add_child(ap)
		_pool.append(ap)

	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = &"UI"
	add_child(_ui_player)

	if _streams.has("wind_loop"):
		_wind_player = AudioStreamPlayer.new()
		_wind_player.bus = &"Ambience"
		_wind_player.stream = _streams["wind_loop"]
		_wind_player.volume_db = -50.0
		add_child(_wind_player)
		_wind_player.play()

	if _streams.has("music_loop"):
		_music_player = AudioStreamPlayer.new()
		_music_player.bus = &"Music"
		_music_player.stream = _streams["music_loop"]
		_music_player.volume_db = -14.0
		add_child(_music_player)
		_music_player.play()


func _build_streams() -> void:
	_streams["step"] = _synth_sweep(0.08, 180.0, 65.0, 0.35, 0.35, false)
	_streams["jump"] = _synth_sweep(0.18, 180.0, 520.0, 0.32, 0.18, false)
	_streams["vault"] = _synth_sweep(0.16, 260.0, 120.0, 0.42, 0.25, false)
	_streams["slide"] = _synth_sweep(0.32, 340.0, 110.0, 0.28, 0.65, false)
	_streams["grapple"] = _synth_sweep(0.19, 320.0, 1240.0, 0.45, 0.42, false)
	_streams["echo"] = _synth_chord(0.68, [440.0, 659.25, 880.0, 1318.5], 0.34, false)
	_streams["hit"] = _synth_sweep(0.24, 150.0, 38.0, 0.58, 0.45, false)
	_streams["beacon"] = _synth_chord(0.45, [523.25, 659.25, 783.99, 1046.5], 0.36, false)
	_streams["alert"] = _synth_chord(0.28, [680.0, 910.0], 0.34, false)
	_streams["ui"] = _synth_sweep(0.06, 720.0, 960.0, 0.26, 0.04, false)
	_streams["dialogue"] = _synth_sweep(0.05, 520.0, 640.0, 0.20, 0.03, false)
	_streams["delivery_complete"] = _synth_chord(
		0.65, [523.25, 659.25, 783.99, 1046.5, 1318.5], 0.38, false
	)
	_streams["contract_open"] = _synth_chord(0.22, [392.0, 587.33, 783.99], 0.28, false)
	_streams["wall_kick"] = _synth_sweep(0.14, 240.0, 540.0, 0.35, 0.28, false)
	_streams["ledge_grab"] = _synth_sweep(0.10, 140.0, 260.0, 0.32, 0.45, false)
	_streams["shock_alert"] = _synth_chord(0.32, [310.0, 440.0, 622.25], 0.34, false)
	_streams["wind_loop"] = _synth_wind_loop(2.0)
	_streams["music_loop"] = _synth_music_loop(8.0)


func _make_wav(pcm: PackedByteArray, looped: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		@warning_ignore("integer_division")
		wav.loop_end = pcm.size() / 2
	return wav


func _synth_sweep(
	dur: float, f0: float, f1: float, amp: float, noise_mix: float, looped: bool
) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 13.0)
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, t * 24.0) * pow(maxf(1.0 - t, 0.0), 1.6)
		var sig: float = lerpf(sin(phase), rng.randf_range(-1.0, 1.0), noise_mix)
		var s16: int = clampi(int(sig * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _make_wav(data, looped)


func _synth_chord(
	dur: float, freqs: Array[float], amp: float, looped: bool
) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var env: float = minf(1.0, t * 22.0) * pow(maxf(1.0 - t, 0.0), 1.8)
		var acc: float = 0.0
		var sec: float = float(i) / float(SAMPLE_RATE)
		for f: float in freqs:
			acc += sin(TAU * f * sec)
		acc /= float(maxi(freqs.size(), 1))
		var s16: int = clampi(int(acc * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _make_wav(data, looped)


func _synth_wind_loop(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp: float = 0.0
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.08 + 0.04 * sin(TAU * t / dur))
		var swell: float = 0.72 + 0.28 * sin(TAU * t / dur)
		var s16: int = clampi(int(lp * swell * 0.42 * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _make_wav(data, true)


func _synth_music_loop(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	# Warm C minor / Ab / F / G skyline progression with subtle arpeggio & filtered pad
	var roots: Array[float] = [65.41, 51.91, 43.65, 49.00]
	var fifths: Array[float] = [196.0, 155.56, 130.81, 146.83]
	for i in count:
		var sec: float = float(i) / float(SAMPLE_RATE)
		var bar_f: float = sec / maxf(dur * 0.25, 0.001)
		var step_i: int = int(floor(bar_f)) % roots.size()
		var beat_f: float = fposmod(sec * 2.0, 1.0)
		var bass_f: float = roots[step_i]
		var arp_mult: float = 4.0 if int(floor(sec * 4.0)) % 2 == 0 else 6.0
		var bass: float = sin(TAU * bass_f * sec) * (0.42 + 0.42 * (1.0 - beat_f))
		var pad: float = (
			sin(TAU * (bass_f * 2.0) * sec) * 0.14 + sin(TAU * fifths[step_i] * sec) * 0.10
		)
		var arp: float = sin(TAU * (bass_f * arp_mult) * sec) * 0.16 * exp(-beat_f * 5.0)
		var s16: int = clampi(int((bass + pad + arp) * 0.24 * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _make_wav(data, true)
