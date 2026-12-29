class_name AudioManager
extends Node

## AFTERLANE — Centralized Procedural Mobile Audio Manager (ES 3.0 Safe)
## Caps concurrent voices, applies smooth indoor/outdoor low-pass filtering,
## synthesizes V8 supercharger whine/rumble, surface-matched footsteps, daytime
## bird chirps, and abandoned-structure creaks using lightweight WAV/Generator buffers.

const MAX_ACTIVE_VOICES: int = 14
const MIX_RATE: float = 22050.0
const BUS_NAME: String = "WorldSFX"

var _pool: ObjectPool
var _rng := RandomNumberGenerator.new()
var _bus_idx: int = -1
var _lpf: AudioEffectLowPassFilter

# Continuous procedural supercharger whine + V8 sub-rumble bed
var _sc_player: AudioStreamPlayer
var _sc_gen: AudioStreamGenerator
var _sc_pb: AudioStreamGeneratorPlayback
var _sc_phase: float = 0.0
var _v8_phase: float = 0.0
var _sc_rpm_s: float = 0.14
var _sc_thr_s: float = 0.0

# Pre-synthesized one-shot PCM buffers (tiny RAM footprint, zero runtime stalls)
var _footstep_wavs: Dictionary = {} # capitalized surface -> AudioStreamWAV
var _bird_wav: AudioStreamWAV
var _creak_wav: AudioStreamWAV

var _step_timer: float = 0.35
var _bird_timer: float = 4.2
var _creak_timer: float = 7.5
var _current_cutoff: float = 18000.0
var _active_voices: int = 0

func setup(pool: ObjectPool) -> void:
	_pool = pool
	_rng.seed = 44109
	_ensure_audio_bus()
	_build_procedural_buffers()
	_setup_supercharger_player()

func _ensure_audio_bus() -> void:
	_bus_idx = AudioServer.get_bus_index(BUS_NAME)
	if _bus_idx < 0:
		AudioServer.add_bus()
		_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_idx, BUS_NAME)
		AudioServer.set_bus_send(_bus_idx, "Master")
	var has_lpf: bool = false
	for i in range(AudioServer.get_bus_effect_count(_bus_idx)):
		var fx: AudioEffect = AudioServer.get_bus_effect(_bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_lpf = fx as AudioEffectLowPassFilter
			has_lpf = true
			break
	if not has_lpf:
		_lpf = AudioEffectLowPassFilter.new()
		_lpf.cutoff_hz = 18000.0
		_lpf.resonance = 0.45
		AudioServer.add_bus_effect(_bus_idx, _lpf)

func _make_wav_from_samples(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(MIX_RATE)
	wav.stereo = false
	wav.data = data
	return wav

func _make_footstep_wav(brightness: float, grit: float, dur_s: float) -> AudioStreamWAV:
	var count: int = maxi(256, int(dur_s * MIX_RATE))
	var out := PackedFloat32Array()
	out.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var env: float = exp(-t * 14.0) * sin(minf(1.0, t * 18.0) * PI * 0.5)
		var noise: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, brightness)
		var thud: float = sin(float(i) * TAU * (82.0 + brightness * 38.0) / MIX_RATE) * exp(-t * 24.0)
		out[i] = clampf((lp * grit + thud * 0.65) * env * 0.85, -0.95, 0.95)
	return _make_wav_from_samples(out)

func _build_procedural_buffers() -> void:
	_footstep_wavs["Asphalt"] = _make_footstep_wav(0.32, 0.45, 0.11)
	_footstep_wavs["Concrete"] = _make_footstep_wav(0.40, 0.52, 0.11)
	_footstep_wavs["Gravel"] = _make_footstep_wav(0.72, 0.88, 0.14)
	_footstep_wavs["Dirt"] = _make_footstep_wav(0.24, 0.58, 0.13)
	_footstep_wavs["Grass"] = _make_footstep_wav(0.18, 0.36, 0.13)
	_footstep_wavs["Water"] = _make_footstep_wav(0.55, 0.72, 0.18)

	# Short natural two-syllable bird chirp
	var bn: int = int(0.22 * MIX_RATE)
	var b_arr := PackedFloat32Array()
	b_arr.resize(bn)
	var ph: float = 0.0
	for i in range(bn):
		var t: float = float(i) / float(bn)
		var env: float = sin(t * PI) * (0.9 if (t < 0.45 or t > 0.55) else 0.15)
		var freq: float = lerpf(2400.0, 3650.0, sin(t * PI))
		ph += freq / MIX_RATE
		b_arr[i] = sin(ph * TAU) * env * 0.24
	_bird_wav = _make_wav_from_samples(b_arr)

	# Low rusty metal / timber structure creak
	var cn: int = int(0.65 * MIX_RATE)
	var c_arr := PackedFloat32Array()
	c_arr.resize(cn)
	var cph: float = 0.0
	for i in range(cn):
		var t: float = float(i) / float(cn)
		var env: float = sin(t * PI) * 0.35
		var freq: float = 112.0 + sin(t * TAU * 2.5) * 16.0 - t * 22.0
		cph += freq / MIX_RATE
		var mod: float = sin(cph * TAU) + 0.35 * sin(cph * TAU * 2.02)
		c_arr[i] = clampf(mod * env * 0.55, -0.9, 0.9)
	_creak_wav = _make_wav_from_samples(c_arr)

func _setup_supercharger_player() -> void:
	_sc_gen = AudioStreamGenerator.new()
	_sc_gen.mix_rate = MIX_RATE
	_sc_gen.buffer_length = 0.12
	_sc_player = AudioStreamPlayer.new()
	_sc_player.name = "SuperchargerBed"
	_sc_player.stream = _sc_gen
	_sc_player.volume_db = -18.0
	_sc_player.bus = BUS_NAME if _bus_idx >= 0 else "Master"
	add_child(_sc_player)

func _fill_supercharger_buffer() -> void:
	if _sc_player == null or not _sc_player.playing:
		return
	if _sc_pb == null:
		_sc_pb = _sc_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _sc_pb == null:
		return
	var frames: int = _sc_pb.get_frames_available()
	if frames <= 0:
		return
	var whine_freq: float = lerpf(420.0, 2150.0, _sc_rpm_s)
	var v8_freq: float = lerpf(44.0, 128.0, _sc_rpm_s)
	var whine_amp: float = lerpf(0.02, 0.22, _sc_rpm_s) * lerpf(0.35, 1.0, _sc_thr_s)
	var v8_amp: float = lerpf(0.14, 0.32, _sc_thr_s)
	var inc_w: float = whine_freq / MIX_RATE
	var inc_v: float = v8_freq / MIX_RATE
	for _i in range(frames):
		_sc_phase = fposmod(_sc_phase + inc_w, 1.0)
		_v8_phase = fposmod(_v8_phase + inc_v, 1.0)
		var whine: float = (sin(_sc_phase * TAU) + 0.28 * sin(_sc_phase * TAU * 2.0)) * whine_amp
		var rumble: float = (sin(_v8_phase * TAU) + 0.45 * sin(_v8_phase * TAU * 2.0) + 0.18 * sin(_v8_phase * TAU * 4.0)) * v8_amp
		var sample: float = clampf((whine + rumble) * 0.45, -0.92, 0.92)
		_sc_pb.push_frame(Vector2(sample, sample))

func update_state(
	delta: float,
	focus_pos: Vector3,
	horiz_speed: float,
	grounded: bool,
	is_indoor: bool,
	in_vehicle: bool,
	car_rpm: float,
	car_throttle: float,
	surface_name: String,
	zone: String,
	day_factor: float,
	wetness: float,
	rain_intensity: float
) -> void:
	var dt: float = minf(delta, 0.1)
	# Smooth indoor/outdoor acoustic low-pass filtering
	var target_cutoff: float = 2400.0 if is_indoor else lerpf(18000.0, 9200.0, clampf(rain_intensity, 0.0, 1.0))
	_current_cutoff = lerpf(_current_cutoff, target_cutoff, minf(1.0, dt * 6.0))
	if _lpf != null:
		_lpf.cutoff_hz = _current_cutoff

	# Supercharger whine & V8 sub-rumble bed while driving
	var voices_used: int = 0
	if in_vehicle:
		_sc_rpm_s = lerpf(_sc_rpm_s, clampf(car_rpm, 0.12, 1.0), minf(1.0, dt * 8.0))
		_sc_thr_s = lerpf(_sc_thr_s, clampf(car_throttle, 0.0, 1.0), minf(1.0, dt * 10.0))
		if _sc_player != null:
			if not _sc_player.playing:
				_sc_player.play()
				_sc_pb = _sc_player.get_stream_playback() as AudioStreamGeneratorPlayback
			_sc_player.volume_db = lerpf(-22.0, -10.5, maxf(_sc_rpm_s * 0.75, _sc_thr_s))
			_fill_supercharger_buffer()
			voices_used += 1
	else:
		if _sc_player != null and _sc_player.playing:
			_sc_player.stop()
			_sc_pb = null

	var pool_voices: int = _pool.get_active_audio_count() if _pool != null else 0
	var bus_name: String = BUS_NAME if _bus_idx >= 0 else "Master"

	# Pooled surface-matched footsteps when walking/sprinting on foot
	if not in_vehicle and grounded and horiz_speed > 0.65 and _pool != null:
		var cadence: float = clampf(0.56 - horiz_speed * 0.045, 0.25, 0.56)
		_step_timer -= dt
		if _step_timer <= 0.0 and (voices_used + pool_voices) < MAX_ACTIVE_VOICES:
			_step_timer = cadence
			var key: String = surface_name if _footstep_wavs.has(surface_name) else "Dirt"
			var wav: AudioStreamWAV = _footstep_wavs[key] as AudioStreamWAV
			var pitch: float = _rng.randf_range(0.90, 1.12)
			var vol: float = lerpf(-16.0, -10.0, clampf(horiz_speed / 6.5, 0.0, 1.0)) + wetness * 1.2
			if _pool.play_one_shot_3d(focus_pos + Vector3(0.0, 0.12, 0.0), wav, vol, pitch, 18.0, bus_name):
				pool_voices += 1

	# Ambient daytime woodland birds (suppressed indoors / heavy rain / night)
	if not is_indoor and day_factor > 0.35 and rain_intensity < 0.35 and _bird_wav != null and _pool != null:
		_bird_timer -= dt
		if _bird_timer <= 0.0 and (voices_used + pool_voices) < MAX_ACTIVE_VOICES:
			_bird_timer = _rng.randf_range(5.0, 11.5)
			var ang: float = _rng.randf_range(0.0, TAU)
			var dist: float = _rng.randf_range(10.0, 22.0)
			var bpos := focus_pos + Vector3(cos(ang) * dist, _rng.randf_range(4.0, 8.0), sin(ang) * dist)
			if _pool.play_one_shot_3d(bpos, _bird_wav, -19.0, _rng.randf_range(0.86, 1.18), 32.0, bus_name):
				pool_voices += 1

	# Abandoned industrial / indoor metallic creaks
	if (is_indoor or zone == "industrial" or zone == "town") and _creak_wav != null and _pool != null:
		_creak_timer -= dt
		if _creak_timer <= 0.0 and (voices_used + pool_voices) < MAX_ACTIVE_VOICES:
			_creak_timer = _rng.randf_range(8.5, 16.0)
			var c_ang: float = _rng.randf_range(0.0, TAU)
			var cpos := focus_pos + Vector3(cos(c_ang) * 7.5, 2.2, sin(c_ang) * 7.5)
			if _pool.play_one_shot_3d(cpos, _creak_wav, -20.0, _rng.randf_range(0.78, 1.14), 28.0, bus_name):
				pool_voices += 1

	_active_voices = mini(MAX_ACTIVE_VOICES, voices_used + pool_voices)

func get_active_voices() -> int:
	return _active_voices
