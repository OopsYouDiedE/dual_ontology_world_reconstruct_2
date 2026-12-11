class_name TarAudioDirector
extends Node
## Unified adaptive weather & black-tar audio controller.
## Drives seamless Dry -> Rain -> Tar Flow transitions via Godot 4.3+ AudioStreamSynchronized
## on the RainAmbience bus (with AudioEffectLowPassFilter for outdoor/indoor shelter occlusion)
## and a 4-voice round-robin wet footstep pool on the Sfx bus.

const RAIN_BUS_NAME := &"RainAmbience"
const SFX_BUS_NAME := &"Sfx"
const WEATHER_DIRECTOR_PATH := "/root/TarWeatherDirector"

const CUTOFF_OUTDOOR_HZ := 20500.0
const CUTOFF_SHELTER_HZ := 720.0
const MUTE_DB := -60.0
const RAIN_MAX_DB := -6.5
const TAR_MAX_DB := -7.5
const WET_FOOTSTEP_THRESHOLD := 0.05
const WET_POOL_SIZE := 4

var _player_ref: WeakRef = null
var _sync_player: AudioStreamPlayer = null
var _sync_stream: AudioStreamSynchronized = null
var _wet_pool: Array[AudioStreamPlayer3D] = []
var _wet_pool_idx: int = 0
var _wet_rain_wav: AudioStreamWAV = null
var _wet_tar_wav: AudioStreamWAV = null

var _rain_bus_idx: int = -1
var _rain_lpf: AudioEffectLowPassFilter = null

var _current_rain: float = 0.0
var _current_flow: float = 0.0
var _current_cutoff_hz: float = CUTOFF_OUTDOOR_HZ

var _manual_override: bool = false
var _manual_rain: float = 0.0
var _manual_flow: float = 0.0
var _manual_sheltered: bool = false

static var _cached_rain_loop: AudioStreamWAV = null
static var _cached_tar_loop: AudioStreamWAV = null
static var _cached_wet_rain_step: AudioStreamWAV = null
static var _cached_wet_tar_step: AudioStreamWAV = null


func _ready() -> void:
	_resolve_rain_bus_and_lpf()
	_ensure_procedural_streams()
	_setup_synchronized_ambience()
	_setup_wet_footstep_pool()
	set_process(true)


func _exit_tree() -> void:
	if _rain_lpf != null:
		_rain_lpf.cutoff_hz = CUTOFF_OUTDOOR_HZ
	if is_instance_valid(_sync_player):
		_sync_player.stop()


func set_player(player_node: Node3D) -> void:
	_player_ref = weakref(player_node) if is_instance_valid(player_node) else null


func set_weather_override(rain_intensity: float, flow_progress: float, sheltered: bool = false) -> void:
	_manual_override = true
	_manual_rain = clampf(rain_intensity, 0.0, 1.0)
	_manual_flow = clampf(flow_progress, 0.0, 1.0)
	_manual_sheltered = sheltered


func clear_weather_override() -> void:
	_manual_override = false


func _resolve_rain_bus_and_lpf() -> void:
	_rain_bus_idx = AudioServer.get_bus_index(RAIN_BUS_NAME)
	_rain_lpf = null
	if _rain_bus_idx < 0:
		return
	var fx_count := AudioServer.get_bus_effect_count(_rain_bus_idx)
	for i in range(fx_count):
		var fx := AudioServer.get_bus_effect(_rain_bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_rain_lpf = fx as AudioEffectLowPassFilter
			break
	if _rain_lpf != null:
		_current_cutoff_hz = CUTOFF_OUTDOOR_HZ
		_rain_lpf.cutoff_hz = _current_cutoff_hz


func _resolve_bus_name(preferred: StringName) -> StringName:
	return preferred if AudioServer.get_bus_index(preferred) >= 0 else &"Master"


func _setup_synchronized_ambience() -> void:
	_sync_stream = AudioStreamSynchronized.new()
	_sync_stream.stream_count = 2
	_sync_stream.set_sync_stream(0, _cached_rain_loop)
	_sync_stream.set_sync_stream(1, _cached_tar_loop)
	_sync_stream.set_sync_stream_volume(0, MUTE_DB)
	_sync_stream.set_sync_stream_volume(1, MUTE_DB)

	_sync_player = AudioStreamPlayer.new()
	_sync_player.name = "TarWeatherSyncPlayer"
	_sync_player.bus = _resolve_bus_name(RAIN_BUS_NAME)
	_sync_player.stream = _sync_stream
	_sync_player.volume_db = 0.0
	add_child(_sync_player)


func _setup_wet_footstep_pool() -> void:
	_wet_pool.clear()
	var sfx_bus := _resolve_bus_name(SFX_BUS_NAME)
	for i in range(WET_POOL_SIZE):
		var p3d := AudioStreamPlayer3D.new()
		p3d.name = "WetFootstepVoice_%d" % i
		p3d.bus = sfx_bus
		p3d.unit_size = 4.5
		p3d.max_distance = 18.0
		p3d.attenuation_filter_cutoff_hz = 16000.0
		add_child(p3d)
		_wet_pool.append(p3d)


func _process(delta: float) -> void:
	var target_rain := 0.0
	var target_flow := 0.0
	var sheltered := false

	var wd := get_node_or_null(WEATHER_DIRECTOR_PATH)
	if is_instance_valid(wd):
		target_rain = clampf(_read_float_prop(wd, "rain_intensity", 0.0), 0.0, 1.0)
		target_flow = clampf(_read_float_prop(wd, "flow_progress", 0.0), 0.0, 1.0)
		if wd.has_method("is_point_sheltered"):
			sheltered = bool(wd.call("is_point_sheltered", _get_listener_position()))
	elif _manual_override:
		target_rain = _manual_rain
		target_flow = _manual_flow
		sheltered = _manual_sheltered

	var smooth_t := clampf(delta * 4.2, 0.0, 1.0)
	_current_rain = lerpf(_current_rain, target_rain, smooth_t)
	_current_flow = lerpf(_current_flow, target_flow, smooth_t)

	_update_sync_mix()
	_update_shelter_lpf(sheltered, delta)


func _update_sync_mix() -> void:
	if not is_instance_valid(_sync_player) or _sync_stream == null:
		return
	var active := (_current_rain > 0.004) or (_current_flow > 0.004)
	if active and not _sync_player.playing:
		_sync_player.play()
	elif not active and _sync_player.playing:
		_sync_player.stop()
		return

	if not active:
		return

	var rain_db := MUTE_DB if _current_rain <= 0.004 else lerpf(-34.0, RAIN_MAX_DB, sqrt(_current_rain))
	var tar_db := MUTE_DB if _current_flow <= 0.004 else lerpf(-36.0, TAR_MAX_DB, sqrt(_current_flow))
	_sync_stream.set_sync_stream_volume(0, rain_db)
	_sync_stream.set_sync_stream_volume(1, tar_db)


func _update_shelter_lpf(sheltered: bool, delta: float) -> void:
	if _rain_lpf == null:
		return
	var target_hz := CUTOFF_SHELTER_HZ if sheltered else CUTOFF_OUTDOOR_HZ
	# Interpolate in log-frequency space for perceptually linear shelter transitions.
	var cur_log := log(maxf(_current_cutoff_hz, 80.0))
	var tgt_log := log(target_hz)
	var next_log := lerpf(cur_log, tgt_log, clampf(delta * 5.5, 0.0, 1.0))
	_current_cutoff_hz = exp(next_log)
	_rain_lpf.cutoff_hz = _current_cutoff_hz


func play_wet_footstep(speed: float, world_pos: Vector3 = Vector3.ZERO) -> void:
	var wd := get_node_or_null(WEATHER_DIRECTOR_PATH)
	var rain_lvl := _current_rain
	var flow_lvl := _current_flow
	if is_instance_valid(wd):
		rain_lvl = maxf(rain_lvl, clampf(_read_float_prop(wd, "rain_intensity", 0.0), 0.0, 1.0))
		flow_lvl = maxf(flow_lvl, clampf(_read_float_prop(wd, "flow_progress", 0.0), 0.0, 1.0))

	if rain_lvl <= WET_FOOTSTEP_THRESHOLD and flow_lvl <= WET_FOOTSTEP_THRESHOLD:
		return
	if _wet_pool.is_empty():
		return

	var voice: AudioStreamPlayer3D = _wet_pool[_wet_pool_idx]
	_wet_pool_idx = (_wet_pool_idx + 1) % _wet_pool.size()
	if not is_instance_valid(voice):
		return

	var wetness := clampf(maxf(rain_lvl, flow_lvl), 0.0, 1.0)
	var speed_norm := clampf(speed / 3.8, 0.0, 1.0)
	var use_tar_squelch := flow_lvl > (rain_lvl + 0.12)

	voice.global_position = world_pos
	voice.stream = _wet_tar_wav if use_tar_squelch else _wet_rain_wav
	var base_pitch := lerpf(0.84, 1.12, speed_norm) if not use_tar_squelch else lerpf(0.74, 0.98, speed_norm)
	voice.pitch_scale = base_pitch * randf_range(0.94, 1.06)
	voice.volume_db = lerpf(-19.0, -7.5, wetness) + lerpf(-4.0, 2.0, speed_norm)
	voice.play()


func _get_listener_position() -> Vector3:
	if _player_ref != null:
		var obj: Object = _player_ref.get_ref()
		if obj is Node3D and is_instance_valid(obj):
			return (obj as Node3D).global_position
	var p := get_parent()
	if is_instance_valid(p):
		if p.has_method("get_player_position"):
			var pos: Variant = p.call("get_player_position")
			if pos is Vector3:
				return pos as Vector3
		if p.has_method("get_level_player"):
			var pl: Variant = p.call("get_level_player")
			if pl is Node3D and is_instance_valid(pl):
				return (pl as Node3D).global_position
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if is_instance_valid(cam):
		return cam.global_position
	return Vector3.ZERO


func _read_float_prop(obj: Object, prop_name: String, fallback: float) -> float:
	if obj == null:
		return fallback
	var val: Variant = obj.get(prop_name)
	if val is float or val is int:
		return float(val)
	return fallback


func _ensure_procedural_streams() -> void:
	if _cached_rain_loop == null:
		_cached_rain_loop = _build_rain_loop_wav(4.0, 22050)
	if _cached_tar_loop == null:
		_cached_tar_loop = _build_tar_flow_loop_wav(4.0, 22050)
	if _cached_wet_rain_step == null:
		_cached_wet_rain_step = _build_wet_footstep_wav(0.16, 22050, false)
	if _cached_wet_tar_step == null:
		_cached_wet_tar_step = _build_wet_footstep_wav(0.21, 22050, true)
	_wet_rain_wav = _cached_wet_rain_step
	_wet_tar_wav = _cached_wet_tar_step


static func _build_rain_loop_wav(duration_s: float, sr: int) -> AudioStreamWAV:
	var n := maxi(int(round(duration_s * float(sr))), 1024)
	var xfade := mini(int(sr * 0.25), n >> 2)
	var total := n + xfade
	var raw := PackedFloat32Array()
	raw.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 19000417
	var lp := 0.0
	var hp_prev := 0.0
	var drop_env := 0.0
	var drop_phase := 0.0
	var drop_freq := 1400.0

	for i in range(total):
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp + 0.24 * (white - lp)
		var hp := lp - hp_prev
		hp_prev = lp * 0.82
		# Subtle stochastic raindrop pings
		if rng.randf() < 0.0028:
			drop_env = rng.randf_range(0.18, 0.42)
			drop_freq = rng.randf_range(950.0, 2600.0)
		drop_env *= 0.988
		drop_phase += TAU * drop_freq / float(sr)
		if drop_phase > TAU:
			drop_phase -= TAU
		raw[i] = clampf(hp * 0.58 + sin(drop_phase) * drop_env * 0.26, -0.95, 0.95)

	return _pack_looping_wav(raw, n, xfade, sr)


static func _build_tar_flow_loop_wav(duration_s: float, sr: int) -> AudioStreamWAV:
	var n := maxi(int(round(duration_s * float(sr))), 1024)
	var xfade := mini(int(sr * 0.30), n >> 2)
	var total := n + xfade
	var raw := PackedFloat32Array()
	raw.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 19000904
	var lp1 := 0.0
	var lp2 := 0.0
	var sub_phase := 0.0
	var bubble_env := 0.0
	var bubble_phase := 0.0
	var bubble_freq := 160.0

	for i in range(total):
		var t := float(i) / float(sr)
		var white := rng.randf_range(-1.0, 1.0)
		lp1 = lp1 + 0.055 * (white - lp1)
		lp2 = lp2 + 0.045 * (lp1 - lp2)
		var rumble_freq := 46.0 + 7.5 * sin(TAU * 0.5 * t)
		sub_phase += TAU * rumble_freq / float(sr)
		if sub_phase > TAU:
			sub_phase -= TAU
		# Sluggish viscous tar bubble pops with upward pitch chirp
		if rng.randf() < 0.00085:
			bubble_env = rng.randf_range(0.28, 0.55)
			bubble_freq = rng.randf_range(115.0, 210.0)
		bubble_env *= 0.9945
		bubble_freq = minf(bubble_freq + 220.0 / float(sr), 420.0)
		bubble_phase += TAU * bubble_freq / float(sr)
		if bubble_phase > TAU:
			bubble_phase -= TAU
		var s := lp2 * 1.45 + sin(sub_phase) * 0.24 + sin(bubble_phase) * bubble_env * 0.34
		raw[i] = clampf(s, -0.95, 0.95)

	return _pack_looping_wav(raw, n, xfade, sr)


static func _build_wet_footstep_wav(duration_s: float, sr: int, is_tar: bool) -> AudioStreamWAV:
	var n := maxi(int(round(duration_s * float(sr))), 512)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 771122 if is_tar else 443311
	var lp := 0.0
	var prev := 0.0
	var body_phase := 0.0
	var squelch_phase := 0.0

	for i in range(n):
		var u := float(i) / float(n)
		var attack := clampf(u / 0.06, 0.0, 1.0)
		var decay := exp(-u * (4.8 if is_tar else 6.5))
		var env := attack * decay
		var white := rng.randf_range(-1.0, 1.0)
		var alpha := 0.14 if is_tar else 0.34
		lp = lp + alpha * (white - lp)
		var splash := lp - prev * (0.55 if is_tar else 0.78)
		prev = lp

		var body_f := lerpf(135.0, 62.0, u) if is_tar else lerpf(190.0, 90.0, u)
		body_phase += TAU * body_f / float(sr)
		var squelch_f := lerpf(260.0, 520.0, u) if is_tar else lerpf(620.0, 1180.0, u)
		squelch_phase += TAU * squelch_f / float(sr)

		var s := (splash * (0.72 if is_tar else 0.92) + sin(body_phase) * 0.28 + sin(squelch_phase) * (0.24 if is_tar else 0.14)) * env
		var v := clampi(int(round(clampf(s, -0.96, 0.96) * 32767.0)), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = pcm
	return wav


static func _pack_looping_wav(raw: PackedFloat32Array, n: int, xfade: int, sr: int) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var s := raw[i]
		if i < xfade:
			var w := float(i) / float(maxi(xfade, 1))
			# Equal-power crossfade between loop tail and head to eliminate seam clicks
			var head_g := sin(w * PI * 0.5)
			var tail_g := cos(w * PI * 0.5)
			s = raw[i] * head_g + raw[n + i] * tail_g
		var v := clampi(int(round(clampf(s, -0.96, 0.96) * 32767.0)), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav
