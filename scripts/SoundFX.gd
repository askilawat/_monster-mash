class_name SoundFX
extends Node

const SAMPLE_RATE: int = 22050

var muted: bool = false:
	set(value):
		muted = value
		_update_bgm_state()

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _bgm_player: AudioStreamPlayer

var _snd_drop: AudioStreamWAV
var _snd_bounce: AudioStreamWAV
var _snd_click: AudioStreamWAV
var _snd_powerup: AudioStreamWAV
var _snd_warning: AudioStreamWAV
var _snd_game_over: AudioStreamWAV
var _snd_mega: AudioStreamWAV
var _snd_combo_sparkle: AudioStreamWAV
var _snd_new_best: AudioStreamWAV
var _snd_drag_tick: AudioStreamWAV
var _snd_pause_in: AudioStreamWAV
var _snd_pause_out: AudioStreamWAV
var _snd_bgm: AudioStreamWAV
var _merge_sounds: Array[AudioStreamWAV] = []

var _bounce_sound_cooldown: float = 0.0
var _drag_tick_cooldown: float = 0.0

func _process(delta: float) -> void:
	if _bounce_sound_cooldown > 0.0:
		_bounce_sound_cooldown -= delta
	if _drag_tick_cooldown > 0.0:
		_drag_tick_cooldown -= delta

func _ready() -> void:
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -6.0
	add_child(_bgm_player)

	_build_sounds()

func _build_sounds() -> void:
	_snd_drop = _synth_drop_pop()
	_snd_bounce = _synth_thud(155.0, 68.0, 0.075, 0.34)
	_snd_click = _synth_sweep(640.0, 960.0, 0.045, 0.32)
	_snd_warning = _synth_DoubleBeep(740.0, 880.0, 0.16, 0.28)
	_snd_powerup = _synth_arpeggio([440.0, 554.37, 659.25, 880.0], 0.055, 0.42)
	_snd_mega = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98], 0.065, 0.50)
	_snd_game_over = _synth_arpeggio([493.88, 440.0, 392.0, 329.63], 0.11, 0.42)
	_snd_combo_sparkle = _synth_arpeggio([880.0, 1174.66, 1318.51, 1760.0], 0.042, 0.32)
	_snd_new_best = _synth_arpeggio([587.33, 739.99, 880.0, 1174.66, 1479.98], 0.05, 0.40)
	_snd_drag_tick = _synth_sweep(980.0, 1220.0, 0.022, 0.14)
	_snd_pause_in = _synth_sweep(540.0, 360.0, 0.08, 0.28)
	_snd_pause_out = _synth_sweep(360.0, 620.0, 0.08, 0.28)
	_snd_bgm = _synth_bgm_loop()

	# Prebuild 11 musical scale merge chimes (pentatonic/major ascending)
	var base_freqs: Array[float] = [
		329.63, 369.99, 392.00, 440.00, 493.88,
		523.25, 587.33, 659.25, 739.99, 783.99, 880.00
	]
	for t in range(MonsterData.TIER_COUNT):
		var f: float = base_freqs[t]
		_merge_sounds.append(_synth_chime(f, f * 1.25, f * 1.5, 0.24, 0.54))

func start_bgm() -> void:
	# Disabled repetitive procedural BGM loop so musical SFX and chimes stay crisp
	if _bgm_player != null and _bgm_player.playing:
		_bgm_player.stop()

func set_bgm_ducked(_ducked: bool) -> void:
	pass

func _update_bgm_state() -> void:
	if _bgm_player != null and _bgm_player.playing:
		_bgm_player.stop()

func _play_stream(stream: AudioStreamWAV, pitch: float = 1.0, vol_db: float = -3.0) -> void:
	if muted or stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.5, 2.5)
	p.volume_db = vol_db
	p.play()

func play_drop(tier: int = 0) -> void:
	var p := clampf(1.14 - float(tier) * 0.06, 0.78, 1.18) * randf_range(0.97, 1.04)
	_play_stream(_snd_drop, p, -3.5)

func play_bounce(speed: float, tier: int = 0) -> void:
	if speed < 120.0 or _bounce_sound_cooldown > 0.0:
		return
	_bounce_sound_cooldown = 0.14
	var vol := clampf(remap(speed, 120.0, 550.0, -17.0, -5.0), -17.0, -5.0)
	var pitch := clampf(1.18 - float(tier) * 0.045, 0.70, 1.22) * randf_range(0.94, 1.06)
	_play_stream(_snd_bounce, pitch, vol)

func play_click() -> void:
	_play_stream(_snd_click, randf_range(0.97, 1.04), -5.0)

func play_drag_tick() -> void:
	if _drag_tick_cooldown > 0.0:
		return
	_drag_tick_cooldown = 0.065
	_play_stream(_snd_drag_tick, randf_range(0.95, 1.10), -16.0)

func play_pause(pausing: bool) -> void:
	_play_stream(_snd_pause_in if pausing else _snd_pause_out, 1.0, -5.0)

func play_powerup() -> void:
	_play_stream(_snd_powerup, 1.0, -2.0)

func play_new_best() -> void:
	_play_stream(_snd_new_best, 1.0, -2.0)

func play_warning() -> void:
	_play_stream(_snd_warning, 1.0, -6.0)

func play_game_over() -> void:
	_play_stream(_snd_game_over, 1.0, -2.0)

func play_mega_merge() -> void:
	_play_stream(_snd_mega, 1.0, 0.0)

func play_merge(tier: int, combo: int = 1) -> void:
	var idx := clampi(tier, 0, _merge_sounds.size() - 1)
	var combo_pitch := 1.0 + float(clampi(combo - 1, 0, 8)) * 0.06
	_play_stream(_merge_sounds[idx], combo_pitch, -1.5)
	if combo >= 2:
		var sp_pitch := 1.0 + float(clampi(combo - 2, 0, 6)) * 0.07
		_play_stream(_snd_combo_sparkle, sp_pitch, -5.5)

func _synth_drop_pop() -> AudioStreamWAV:
	var duration := 0.11
	var count := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		# Quick bubble-pop upward blip then soft downward whoosh
		var freq := lerpf(240.0, 520.0, minf(t * 4.0, 1.0)) if t < 0.25 else lerpf(520.0, 190.0, (t - 0.25) / 0.75)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(t * 24.0, 1.0) * pow(1.0 - t, 1.1)
		var sample := (sin(phase) * 0.8 + sin(phase * 2.0) * 0.2) * 0.45 * env
		var pcm := clampi(int(sample * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _synth_thud(f_start: float, f_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f_start, f_end, pow(t, 0.55))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(t * 30.0, 1.0) * pow(1.0 - t, 1.8)
		var sample := (sin(phase) * 0.85 + sin(phase * 0.5) * 0.15) * amp * env
		var pcm := clampi(int(sample * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _synth_sweep(f_start: float, f_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(t * PI) * (1.0 - t * 0.5)
		var sample := sin(phase) * amp * env
		var pcm := clampi(int(sample * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _synth_chime(f1: float, f2: float, f3: float, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var bend := 1.0 + 0.16 * exp(-t * 28.0)
		p1 += TAU * (f1 * bend) / float(SAMPLE_RATE)
		p2 += TAU * (f2 * bend) / float(SAMPLE_RATE)
		p3 += TAU * (f3 * bend) / float(SAMPLE_RATE)
		var env := minf(t * 28.0, 1.0) * pow(1.0 - t, 1.60)
		var sig := (sin(p1) * 0.52 + sin(p2) * 0.30 + sin(p3) * 0.18) * amp * env
		var pcm := clampi(int(sig * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _synth_DoubleBeep(f1: float, f2: float, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := f1 if t < 0.5 else f2
		phase += TAU * freq / float(SAMPLE_RATE)
		var gate := 1.0 if (t < 0.42 or (t > 0.52 and t < 0.94)) else 0.0
		var sample := sin(phase) * amp * gate * (1.0 - t * 0.3)
		var pcm := clampi(int(sample * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _synth_arpeggio(notes: Array, note_len: float, amp: float) -> AudioStreamWAV:
	var total_dur := note_len * float(notes.size())
	var count := int(SAMPLE_RATE * total_dur)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var sec := float(i) / float(SAMPLE_RATE)
		var idx := clampi(int(sec / note_len), 0, notes.size() - 1)
		var local_t := fmod(sec, note_len) / note_len
		var freq: float = notes[idx]
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(local_t * 16.0, 1.0) * pow(1.0 - local_t, 0.85)
		var sample := (sin(phase) * 0.75 + sin(phase * 2.0) * 0.25) * amp * env
		var pcm := clampi(int(sample * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _synth_bgm_loop() -> AudioStreamWAV:
	# Cozy 4-bar marimba/bass loop (8 steps @ 0.38s = 3.04s seamless loop)
	# Uses mid-range notes + 2nd harmonics so phone speakers play it clearly
	var step_dur := 0.38
	var melody: Array[float] = [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.00, 783.99]
	var bass: Array[float] =   [196.00, 196.00, 261.63, 261.63, 220.00, 220.00, 293.66, 293.66]
	var total_dur := step_dur * float(melody.size())
	var count := int(SAMPLE_RATE * total_dur)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var p_mel := 0.0
	var p_bas := 0.0
	for i in range(count):
		var sec := float(i) / float(SAMPLE_RATE)
		var step := clampi(int(sec / step_dur), 0, melody.size() - 1)
		var lt := fmod(sec, step_dur) / step_dur
		p_mel += TAU * melody[step] / float(SAMPLE_RATE)
		p_bas += TAU * bass[step] / float(SAMPLE_RATE)
		var env_m := minf(lt * 18.0, 1.0) * pow(1.0 - lt, 1.35)
		var env_b := minf(lt * 14.0, 1.0) * (1.0 - lt * 0.40)
		var mel_sig := (sin(p_mel) * 0.78 + sin(p_mel * 2.0) * 0.22) * 0.34 * env_m
		var bas_sig := (sin(p_bas) * 0.65 + sin(p_bas * 2.0) * 0.35) * 0.32 * env_b
		var sig := mel_sig + bas_sig
		var pcm := clampi(int(sig * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = bytes
	return wav
