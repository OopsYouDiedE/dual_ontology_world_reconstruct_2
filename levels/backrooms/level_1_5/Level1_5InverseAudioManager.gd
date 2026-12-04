extends Node3D
class_name Level1_5InverseAudioManager
## Backrooms Level 1.5 ("Inverted" / 反转地) — Custom Inverse Attenuation Curve
## & Hard-Capped Voice Pool Spatial Audio Manager.
##
## Features:
##   1. Strict concurrent voice cap (`max_concurrent_voices`, default 3) backed by a
##      fixed-size pool of `AudioStreamPlayer3D` nodes. Never exceeds the cap.
##   2. Gentle dedicated audio bus ceiling (`<= -10 dB`, default `-12 dB`) with a soft
##      limiter so overlapping voices never become harsh or loud.
##   3. Custom inverse distance attenuation curve (`ATTENUATION_DISABLED` on engine side):
##      - Distant zone (`6m .. 24m`): whispers / RF interference clearly audible (`> -20 dB`).
##      - Near zone (`d < 3.5m`): volume plummets abruptly to `-80 dB` (dead silence),
##        faithfully recreating the Wikidot Level 1.5 inverse-attenuation whisper paradox.
##   4. Procedural `AudioStreamGenerator` synthesis (soft low-pass noise + whisper pulse +
##      faint RF hum) requiring zero external audio assets and 100% compatible with both
##      real audio backends and `--audio-driver Dummy`.

const AUDIO_BUS_NAME := &"Level1_5Inverse"
const SILENT_DB := -80.0
const SAMPLE_RATE := 22050.0
const BUFFER_LENGTH_SEC := 0.25

@export_range(1, 6) var max_concurrent_voices: int = 3
@export_range(-30.0, -10.0, 0.5) var master_gain_ceiling_db: float = -12.0
@export var near_silence_radius: float = 3.5
@export var far_peak_start_distance: float = 6.0
@export var far_peak_end_distance: float = 24.0
@export var max_audible_distance: float = 28.0
@export var attenuation_curve: Curve

var _sources: Array[Dictionary] = []
var _voice_pool: Array[Dictionary] = []
var _active_assignments: Array[Dictionary] = []
var _bus_ready: bool = false
var _bus_index: int = 0
var _forced_observer_active: bool = false
var _forced_observer_pos: Vector3 = Vector3(0.0, 1.6, 4.2)
var _nearest_source_distance: float = 999.0
var _nearest_source_volume_db: float = SILENT_DB
var _elapsed: float = 0.0


func _ready() -> void:
	max_concurrent_voices = clampi(max_concurrent_voices, 1, 6)
	master_gain_ceiling_db = minf(master_gain_ceiling_db, -10.0)
	if attenuation_curve == null:
		attenuation_curve = _build_default_inverse_attenuation_curve()
	_ensure_capped_audio_bus()
	_build_voice_pool()
	if _sources.is_empty():
		register_default_level_sources()
	update_for_observer_position(_resolve_observer_position(), 0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	var obs_pos := _forced_observer_pos if _forced_observer_active else _resolve_observer_position()
	update_for_observer_position(obs_pos, delta)


## Builds the default Wikidot Level 1.5 inverse-attenuation curve over normalized
## distance t = clamp(d / max_audible_distance, 0.0, 1.0):
##   - d < 3.5m  (t <= 0.125): 0.0 -> -80 dB dead silence
##   - 3.5m..6m  (t = 0.125..0.214): sharp inverse rise
##   - 6m..24m   (t = 0.214..0.857): peak eerie whisper / RF zone (0.72..1.0)
##   - 24m..28m  (t = 0.857..1.000): smooth far roll-off to 0.0
static func _build_default_inverse_attenuation_curve() -> Curve:
	var c := Curve.new()
	c.min_value = 0.0
	c.max_value = 1.0
	c.add_point(Vector2(0.0, 0.0), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	c.add_point(Vector2(0.125, 0.0), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	c.add_point(Vector2(0.214, 0.86), 0.0, 0.0, Curve.TANGENT_FREE, Curve.TANGENT_FREE)
	c.add_point(Vector2(0.464, 1.0), 0.0, 0.0, Curve.TANGENT_FREE, Curve.TANGENT_FREE)
	c.add_point(Vector2(0.714, 0.92), 0.0, 0.0, Curve.TANGENT_FREE, Curve.TANGENT_FREE)
	c.add_point(Vector2(0.857, 0.72), 0.0, 0.0, Curve.TANGENT_FREE, Curve.TANGENT_FREE)
	c.add_point(Vector2(1.0, 0.0), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	c.bake()
	return c


## Registers a spatial whisper / RF interference candidate point.
func register_source(
	source_id: String,
	world_pos: Vector3,
	profile: String = "whisper",
	weight_scale: float = 1.0
) -> void:
	for existing in _sources:
		if str(existing.get("id", "")) == source_id:
			existing["world_pos"] = world_pos
			existing["profile"] = profile
			existing["weight_scale"] = clampf(weight_scale, 0.1, 1.25)
			return
	_sources.append({
		"id": source_id,
		"world_pos": world_pos,
		"profile": profile,
		"weight_scale": clampf(weight_scale, 0.1, 1.25),
	})


func clear_sources() -> void:
	_sources.clear()


## Populates Level 1.5 candidate emitters (> max_concurrent_voices so Top-K capping is always active).
func register_default_level_sources() -> void:
	clear_sources()
	register_source("entry_false_window", Vector3(3.95, 1.85, -2.02), "false_window", 1.0)
	register_source("entry_log1_crt", Vector3(-4.95, 0.95, 0.0), "rf_static", 0.92)
	register_source("living_ceiling_whisper", Vector3(0.0, 3.1, -13.0), "whisper", 1.0)
	register_source("monochrome_hall_junction", Vector3(-2.5, 2.0, -26.0), "whisper", 0.94)
	register_source("mirror_wing_echo", Vector3(-16.0, 1.9, -26.0), "whisper", 0.96)
	register_source("radio_logs_crt", Vector3(0.0, 1.35, -38.0), "rf_static", 1.0)
	register_source("radio_false_window_west", Vector3(-5.78, 1.85, -38.0), "false_window", 0.95)
	register_source("radio_false_window_east", Vector3(5.78, 1.85, -38.0), "false_window", 0.95)
	register_source("sanctum_false_window_west", Vector3(-6.74, 2.15, -53.8), "false_window", 0.96)
	register_source("sanctum_core_door_seam", Vector3(0.0, 1.8, -56.8), "sanctum_lure", 1.0)


func set_observer_override(world_pos: Vector3) -> void:
	_forced_observer_active = true
	_forced_observer_pos = world_pos
	update_for_observer_position(world_pos, 0.0)


func clear_observer_override() -> void:
	_forced_observer_active = false
	update_for_observer_position(_resolve_observer_position(), 0.0)


## Evaluates the custom inverse attenuation curve weight in [0.0, 1.0] for distance `d`.
func evaluate_distance_weight(distance_m: float) -> float:
	if distance_m < near_silence_radius:
		return 0.0
	if distance_m >= max_audible_distance:
		return 0.0
	var t := clampf(distance_m / maxf(max_audible_distance, 0.001), 0.0, 1.0)
	if attenuation_curve != null:
		return clampf(attenuation_curve.sample_baked(t), 0.0, 1.0)
	# Analytical fallback mirroring the default curve
	if distance_m < far_peak_start_distance:
		return clampf((distance_m - near_silence_radius) / maxf(far_peak_start_distance - near_silence_radius, 0.01), 0.0, 1.0) * 0.86
	if distance_m <= far_peak_end_distance:
		return 0.88
	return clampf(1.0 - (distance_m - far_peak_end_distance) / maxf(max_audible_distance - far_peak_end_distance, 0.01), 0.0, 1.0) * 0.72


## Converts distance + optional polyphony count to a capped dB gain.
## Strictly returns -80 dB for d < near_silence_radius, and never exceeds master_gain_ceiling_db (<= -10 dB).
func evaluate_distance_db(distance_m: float, weight_scale: float = 1.0, active_polyphony: int = 1) -> float:
	var w := evaluate_distance_weight(distance_m) * clampf(weight_scale, 0.1, 1.25)
	w = clampf(w, 0.0, 1.0)
	if w <= 0.001:
		return SILENT_DB
	var ceiling_db := minf(master_gain_ceiling_db, -10.0)
	# Gentle polyphony trim (-1.2 dB per extra voice) keeps stacked voices calm and <= -10 dB
	var poly_trim_db := -1.2 * float(maxi(active_polyphony - 1, 0))
	var voice_db := ceiling_db + poly_trim_db + linear_to_db(w)
	return clampf(voice_db, SILENT_DB, ceiling_db)


func update_for_observer_position(obs_pos: Vector3, delta: float) -> void:
	if _voice_pool.is_empty():
		_build_voice_pool()

	var candidates: Array[Dictionary] = []
	_nearest_source_distance = 999.0
	_nearest_source_volume_db = SILENT_DB

	for src in _sources:
		var src_pos: Vector3 = src["world_pos"]
		var d := obs_pos.distance_to(src_pos)
		var scale := float(src.get("weight_scale", 1.0))
		var raw_w := evaluate_distance_weight(d)
		var eff_w := clampf(raw_w * scale, 0.0, 1.0)
		var single_db := evaluate_distance_db(d, scale, 1)

		if d < _nearest_source_distance:
			_nearest_source_distance = d
			_nearest_source_volume_db = single_db

		if eff_w > 0.001:
			candidates.append({
				"source_id": str(src["id"]),
				"world_pos": src_pos,
				"profile": str(src.get("profile", "whisper")),
				"distance_m": d,
				"weight_scale": scale,
				"curve_weight": eff_w,
			})

	# Sort descending by effective curve weight (tie-break by stable source_id)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var wa := float(a["curve_weight"])
		var wb := float(b["curve_weight"])
		if not is_equal_approx(wa, wb):
			return wa > wb
		return str(a["source_id"]) < str(b["source_id"])
	)

	var voice_cap := mini(_voice_pool.size(), clampi(max_concurrent_voices, 1, 6))
	var active_count := mini(candidates.size(), voice_cap)
	_active_assignments.clear()

	for i in _voice_pool.size():
		var slot: Dictionary = _voice_pool[i]
		var player: AudioStreamPlayer3D = slot["player"]
		if i < active_count:
			var cand: Dictionary = candidates[i]
			var vol_db := evaluate_distance_db(
				float(cand["distance_m"]),
				float(cand["weight_scale"]),
				active_count
			)
			player.global_position = cand["world_pos"]
			player.volume_db = vol_db
			slot["source_id"] = str(cand["source_id"])
			slot["profile"] = str(cand["profile"])
			slot["distance_m"] = float(cand["distance_m"])
			slot["curve_weight"] = float(cand["curve_weight"])
			slot["volume_db"] = vol_db
			slot["active"] = true
			if not player.playing:
				player.play()
			_pump_procedural_audio(slot, delta)
			_active_assignments.append({
				"slot": i,
				"source_id": slot["source_id"],
				"profile": slot["profile"],
				"distance_m": slot["distance_m"],
				"curve_weight": slot["curve_weight"],
				"volume_db": vol_db,
				"playing": player.playing,
			})
		else:
			slot["source_id"] = ""
			slot["distance_m"] = -1.0
			slot["curve_weight"] = 0.0
			slot["volume_db"] = SILENT_DB
			slot["active"] = false
			player.volume_db = SILENT_DB
			if player.playing:
				player.stop()


func get_active_voice_count() -> int:
	var count := 0
	for slot in _voice_pool:
		if bool(slot.get("active", false)):
			count += 1
	return count


func get_audio_telemetry() -> Dictionary:
	var bus_vol_db := master_gain_ceiling_db
	if _bus_ready and _bus_index >= 0 and _bus_index < AudioServer.bus_count:
		bus_vol_db = AudioServer.get_bus_volume_db(_bus_index)
	return {
		"max_concurrent_voices": max_concurrent_voices,
		"pool_size": _voice_pool.size(),
		"active_voice_count": get_active_voice_count(),
		"registered_source_count": _sources.size(),
		"bus_name": str(AUDIO_BUS_NAME),
		"bus_volume_db": bus_vol_db,
		"master_gain_ceiling_db": minf(master_gain_ceiling_db, -10.0),
		"near_silence_radius": near_silence_radius,
		"nearest_source_distance_m": _nearest_source_distance,
		"nearest_source_volume_db": _nearest_source_volume_db,
		"active_voices": _active_assignments.duplicate(true),
	}


func _ensure_capped_audio_bus() -> void:
	var idx := AudioServer.get_bus_index(AUDIO_BUS_NAME)
	if idx == -1:
		AudioServer.add_bus(AudioServer.bus_count)
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, AUDIO_BUS_NAME)
		AudioServer.set_bus_send(idx, &"Master")
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.5
		limiter.threshold_db = -6.0
		AudioServer.add_bus_effect(idx, limiter)
	# Keep bus itself at 0 dB headroom ceiling or capped <= -10 dB?
	# Voice levels are already capped <= master_gain_ceiling_db (<= -10 dB), and we also
	# keep the bus gently attenuated (-2.0 dB) with a hard limiter so total output stays calm.
	AudioServer.set_bus_volume_db(idx, -2.0)
	_bus_index = idx
	_bus_ready = true


func _build_voice_pool() -> void:
	for slot in _voice_pool:
		var old_p: AudioStreamPlayer3D = slot.get("player")
		if is_instance_valid(old_p):
			old_p.queue_free()
	_voice_pool.clear()

	var cap := clampi(max_concurrent_voices, 1, 6)
	for i in cap:
		var player := AudioStreamPlayer3D.new()
		player.name = "InverseVoice_%02d" % i
		# Disable Godot's built-in 3D distance attenuation so our custom inverse curve drives gain
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.max_distance = 0.0
		player.unit_size = 10.0
		player.panning_strength = 0.85
		player.volume_db = SILENT_DB
		player.bus = AUDIO_BUS_NAME if _bus_ready else &"Master"

		var gen := AudioStreamGenerator.new()
		gen.mix_rate = SAMPLE_RATE
		gen.buffer_length = BUFFER_LENGTH_SEC
		player.stream = gen
		add_child(player)

		_voice_pool.append({
			"player": player,
			"source_id": "",
			"profile": "whisper",
			"distance_m": -1.0,
			"curve_weight": 0.0,
			"volume_db": SILENT_DB,
			"active": false,
			"phase": float(i) * 1.73,
			"env_phase": float(i) * 2.11,
			"lp_state": 0.0,
			"rng_state": 1337 + i * 7919,
		})


## Lightweight procedural whisper / RF static synthesizer (no external WAV/OGG assets required).
func _pump_procedural_audio(slot: Dictionary, _delta: float) -> void:
	var player: AudioStreamPlayer3D = slot["player"]
	if not is_instance_valid(player) or not player.playing:
		return
	var playback := player.get_stream_playback()
	if not (playback is AudioStreamGeneratorPlayback):
		return
	var gen_pb := playback as AudioStreamGeneratorPlayback
	var frames := mini(gen_pb.get_frames_available(), 512)
	if frames <= 0:
		return

	var profile := str(slot.get("profile", "whisper"))
	var phase := float(slot["phase"])
	var env_phase := float(slot["env_phase"])
	var lp := float(slot["lp_state"])
	var rng_state := int(slot["rng_state"])

	var carrier_hz := 148.0
	var env_hz := 0.55
	var lp_alpha := 0.08
	match profile:
		"rf_static":
			carrier_hz = 60.0
			env_hz = 1.9
			lp_alpha = 0.22
		"false_window":
			carrier_hz = 196.0
			env_hz = 0.42
			lp_alpha = 0.11
		"sanctum_lure":
			carrier_hz = 110.0
			env_hz = 0.30
			lp_alpha = 0.06
		_:
			carrier_hz = 148.0
			env_hz = 0.55
			lp_alpha = 0.09

	var phase_inc := TAU * carrier_hz / SAMPLE_RATE
	var env_inc := TAU * env_hz / SAMPLE_RATE

	for _f in frames:
		# Fast deterministic LCG white noise in [-1, 1]
		rng_state = (rng_state * 1103515245 + 12345) & 0x7fffffff
		var white := (float(rng_state) / 1073741823.5) - 1.0
		lp = lp + lp_alpha * (white - lp)

		var breath_env := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(env_phase), 2.0)
		var hum := sin(phase) * 0.16
		var sample := clampf((lp * 0.68 + hum) * breath_env * 0.55, -0.85, 0.85)
		gen_pb.push_frame(Vector2(sample, sample))

		phase = fmod(phase + phase_inc, TAU)
		env_phase = fmod(env_phase + env_inc, TAU)

	slot["phase"] = phase
	slot["env_phase"] = env_phase
	slot["lp_state"] = lp
	slot["rng_state"] = rng_state


func _resolve_observer_position() -> Vector3:
	var parent_node := get_parent()
	if parent_node != null:
		if parent_node.has_method("get_level_camera"):
			var cam = parent_node.call("get_level_camera")
			if cam is Camera3D and is_instance_valid(cam):
				return (cam as Camera3D).global_position
		if parent_node.has_method("get_player_position"):
			var p = parent_node.call("get_player_position")
			if p is Vector3:
				return p as Vector3
	var vp := get_viewport()
	if vp != null:
		var active_cam := vp.get_camera_3d()
		if active_cam != null:
			return active_cam.global_position
	return Vector3(0.0, 1.6, 4.2)
