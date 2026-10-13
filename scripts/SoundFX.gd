class_name SoundFX
extends Node

const SAMPLE_RATE: int = 22050

var muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0

var _snd_drop: AudioStreamWAV
var _snd_bounce: AudioStreamWAV
var _snd_click: AudioStreamWAV
var _snd_powerup: AudioStreamWAV
var _snd_warning: AudioStreamWAV
var _snd_game_over: AudioStreamWAV
var _snd_mega: AudioStreamWAV
var _merge_sounds: Array[AudioStreamWAV] = []
var _bounce_sound_cooldown: float = 0.0

func _process(delta: float) -> void:
	if _bounce_sound_cooldown > 0.0:
		_bounce_sound_cooldown -= delta

func _ready() -> void:
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players.append(p)
	_build_sounds()

func _build_sounds() -> void:
	_snd_drop = _synth_sweep(390.0, 210.0, 0.11, 0.45)
	_snd_bounce = _synth_sweep(160.0, 95.0, 0.06, 0.25)
	_snd_click = _synth_sweep(620.0, 880.0, 0.05, 0.35)
	_snd_warning = _synth_DoubleBeep(740.0, 740.0, 0.16, 0.28)
	_snd_powerup = _synth_arpeggio([440.0, 554.37, 659.25, 880.0], 0.055, 0.42)
	_snd_mega = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98], 0.065, 0.5)
	_snd_game_over = _synth_arpeggio([493.88, 440.0, 392.0, 329.63], 0.11, 0.42)

	# Prebuild 11 musical scale merge chimes (pentatonic/major ascending)
	var base_freqs: Array[float] = [
		329.63, 369.99, 392.00, 440.00, 493.88,
		523.25, 587.33, 659.25, 739.99, 783.99, 880.00
	]
	for t in range(MonsterData.TIER_COUNT):
		var f: float = base_freqs[t]
		_merge_sounds.append(_synth_chime(f, f * 1.25, f * 1.5, 0.22, 0.52))

func _play_stream(stream: AudioStreamWAV, pitch: float = 1.0, vol_db: float = -3.0) -> void:
	if muted or stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.5, 2.5)
	p.volume_db = vol_db
	p.play()

func play_drop() -> void:
	_play_stream(_snd_drop, randf_range(0.95, 1.06), -4.0)

func play_bounce(speed: float) -> void:
	if speed < 120.0 or _bounce_sound_cooldown > 0.0:
		return
	_bounce_sound_cooldown = 0.16
	var vol := clampf(remap(speed, 120.0, 550.0, -18.0, -6.0), -18.0, -6.0)
	_play_stream(_snd_bounce, randf_range(0.9, 1.15), vol)

func play_click() -> void:
	_play_stream(_snd_click, 1.0, -5.0)

func play_powerup() -> void:
	_play_stream(_snd_powerup, 1.0, -2.0)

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
		# Quick pop pitch bend into warm triad chime
		var bend := 1.0 + 0.15 * exp(-t * 28.0)
		p1 += TAU * (f1 * bend) / float(SAMPLE_RATE)
		p2 += TAU * (f2 * bend) / float(SAMPLE_RATE)
		p3 += TAU * (f3 * bend) / float(SAMPLE_RATE)
		var env := minf(t * 25.0, 1.0) * pow(1.0 - t, 1.65)
		var sig := (sin(p1) * 0.55 + sin(p2) * 0.28 + sin(p3) * 0.17) * amp * env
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

