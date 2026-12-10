class_name WakeJuiceAudioController
extends Node
## Level 1 3D spatial audio, dynamic bus mixer, VO ducking, and audiovisual Game Feel (Juice) controller.
## Designed for WakeLightAnchorTestbedLevel (`levels/sandbox/test_wake_light_anchor/`).
## Reuses all 27 existing `.ogg` assets under `levels/sandbox/test_wake_light_anchor/audio/`.

const DEFAULT_AUDIO_DIR := "res://levels/sandbox/test_wake_light_anchor/audio/"

# Bus topology names
const BUS_MASTER := &"Master"
const BUS_MUSIC := &"L1Music"
const BUS_BEDROOM_BGM := &"L1BedroomBgm"
const BUS_AMBIENCE := &"L1Ambience"
const BUS_SFX := &"L1Sfx"
const BUS_VOICE := &"L1Voice"

# Single-active-BGM gating constants (prevent any dual-BGM overlap)
const BGM_BEDROOM_INIT_DB := -11.0
const BGM_SILENT_TARGET_DB := -40.0
const BGM_PAUSE_CUTOFF_DB := -38.0
const BGM_SILENT_FLOOR_DB := -48.0

# Canonical 3D spatial anchor coordinates (match build_wake_light_anchor_testbed.gd)
const POS_VENT := Vector3(-5.48, 2.4, 0.0)
const POS_ABYSS := Vector3(-9.8, 0.2, 0.0)
const POS_MAIN_SWITCH := Vector3(2.97, 1.25, 1.15)
const POS_CORRIDOR_SWITCH := Vector3(-7.32, 1.25, -1.58)
const POS_CRATE := Vector3(-7.30, 0.55, -1.18)

# Phase integer constants mirroring WakeLightAnchorTestbedLevel.Phase
const PHASE_INTRO_AUTO := 0
const PHASE_PRE_SLEEP_DARK_BEAT := 1
const PHASE_SLEEP_TRANSITION := 2
const PHASE_POST_WAKE := 3
const PHASE_IN_CORRIDOR := 4
const PHASE_ESCAPED := 5

# VO ducking envelope parameters
const VO_DUCK_ATTACK_S := 0.18
const VO_DUCK_RELEASE_S := 0.65
const VO_DUCK_MUSIC_DB := -6.0
const VO_DUCK_AMBIENCE_DB := -3.5
const VO_DUCK_SFX_DB := -1.5

# Voice reverb presets (Bedroom vs Corridor)
const VOICE_REVERB_BEDROOM_ROOM := 0.35
const VOICE_REVERB_BEDROOM_WET := 0.14
const VOICE_REVERB_CORRIDOR_ROOM := 0.62
const VOICE_REVERB_CORRIDOR_WET := 0.22

# Complete list of 22 one-shot SFX assets (plus 4 looping stems + 1 looping rumble = 27 .ogg assets)
const SFX_KEYS: Array[String] = [
	"sfx_footstep_tile_1", "sfx_footstep_tile_2", "sfx_footstep_tile_3",
	"sfx_footstep_metal_1", "sfx_footstep_metal_2", "sfx_footstep_metal_3",
	"sfx_footstep_bridge_1", "sfx_footstep_bridge_2", "sfx_footstep_bridge_3",
	"sfx_door_open", "sfx_door_close",
	"sfx_switch_on", "sfx_switch_off",
	"sfx_bed_settle", "sfx_shift_complete",
	"sfx_climb", "sfx_vent_land", "sfx_vent_backseal",
	"sfx_crate_slide", "sfx_bridge_reveal", "sfx_exit_latch",
	"sfx_wake_reveal_sting",
]

var _level: Node
var _player: Node
var _audio_dir: String = DEFAULT_AUDIO_DIR
var _audio_ready := false
var _rng := RandomNumberGenerator.new()

# Preloaded streams (all 27 .ogg assets)
var _streams: Dictionary = {}

# Continuous adaptive stems
var _bgm_bedroom: AudioStreamPlayer
var _bgm_corridor: AudioStreamPlayer
var _amb_room: AudioStreamPlayer
var _amb_void: AudioStreamPlayer
var _rumble_player: AudioStreamPlayer
var _rumble_tween: Tween

# 2D SFX pool & 5 reusable 3D spatial emitters
var _sfx_2d_pool: Array[AudioStreamPlayer] = []
var _sfx_2d_idx := 0
var _sfx_3d_pool: Array[AudioStreamPlayer3D] = []
var _sfx_3d_idx := 0

# Bus effect handles
var _bgm_lpf: AudioEffectLowPassFilter
var _bgm_lpf_hz := 18000.0
var _voice_reverb: AudioEffectReverb

# Ducking state (VO + event ducks combined via max attenuation, never stacked)
var _vo_duck_active := false
var _vo_duck_env := 0.0
var _wake_duck_t := 0.0
var _bridge_duck_t := 0.0
var _wake_duck_env := 0.0
var _bridge_duck_env := 0.0

# Footstep non-repeat indices
var _last_step_tile := -1
var _last_step_metal := -1
var _last_step_bridge := -1

# Continuous feedback timers
var _abyss_vertigo_cd := 0.0
var _dark_shift_rumble_cd := 0.0
var _dark_shift_elapsed := 0.0
var _dark_shift_crate_fired := false
var _dark_shift_door_fired := false
var _dark_shift_late_crate_fired := false

# Per-light active flicker tweens (keyed by Light3D instance_id)
var _light_tweens: Dictionary = {}


func setup(level: Node, player: Node, audio_dir: String) -> void:
	_level = level
	_player = player
	_audio_dir = audio_dir if not audio_dir.is_empty() else DEFAULT_AUDIO_DIR
	if not _audio_dir.ends_with("/"):
		_audio_dir += "/"
	_rng.seed = 190002

	# Immediately cut global AcademyMusic autoload and defer a second stop to prevent late-frame overlap
	_silence_academy_music()
	call_deferred("_silence_academy_music")

	_setup_audio_buses()
	_setup_stems_and_pools()
	_audio_ready = true


func reset() -> void:
	_silence_academy_music()
	stop_dark_rumble(0.0)
	_vo_duck_active = false
	_vo_duck_env = 0.0
	_wake_duck_t = 0.0
	_bridge_duck_t = 0.0
	_wake_duck_env = 0.0
	_bridge_duck_env = 0.0
	_bgm_lpf_hz = 18000.0
	if _bgm_lpf != null:
		_bgm_lpf.cutoff_hz = _bgm_lpf_hz
	if _voice_reverb != null:
		_voice_reverb.room_size = VOICE_REVERB_BEDROOM_ROOM
		_voice_reverb.wet = VOICE_REVERB_BEDROOM_WET
	if is_instance_valid(_bgm_corridor):
		_bgm_corridor.volume_db = BGM_SILENT_FLOOR_DB
		_bgm_corridor.stream_paused = true
	if is_instance_valid(_bgm_bedroom):
		_bgm_bedroom.volume_db = BGM_BEDROOM_INIT_DB
		_bgm_bedroom.stream_paused = false
		if _bgm_bedroom.stream != null and _bgm_bedroom.is_inside_tree() and not _bgm_bedroom.playing:
			_bgm_bedroom.play()
	_abyss_vertigo_cd = 0.0
	_dark_shift_rumble_cd = 0.0
	_reset_dark_shift_friction()
	_apply_bus_ducking()
	for id_key in _light_tweens.keys():
		var tw: Variant = _light_tweens[id_key]
		if tw is Tween and is_instance_valid(tw):
			(tw as Tween).kill()
	_light_tweens.clear()


func set_music_muted(muted: bool) -> void:
	var music_idx := AudioServer.get_bus_index(BUS_MUSIC)
	if music_idx >= 0:
		AudioServer.set_bus_mute(music_idx, muted)


func toggle_music_mute() -> bool:
	var next_muted := not is_music_muted()
	set_music_muted(next_muted)
	return next_muted


func is_music_muted() -> bool:
	var music_idx := AudioServer.get_bus_index(BUS_MUSIC)
	if music_idx >= 0:
		return AudioServer.is_bus_mute(music_idx)
	return false


func start_dark_rumble(volume_db: float = -6.0, fade_s: float = 0.15) -> void:
	if not is_instance_valid(_rumble_player) or _rumble_player.stream == null or not _rumble_player.is_inside_tree():
		return
	if is_instance_valid(_rumble_tween):
		_rumble_tween.kill()
		_rumble_tween = null
	if fade_s <= 0.0:
		_rumble_player.volume_db = volume_db
		if not _rumble_player.playing:
			_rumble_player.play()
		return
	if not _rumble_player.playing:
		_rumble_player.volume_db = -42.0
		_rumble_player.play()
	_rumble_tween = create_tween()
	_rumble_tween.tween_property(_rumble_player, "volume_db", volume_db, fade_s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func stop_dark_rumble(fade_s: float = 0.25) -> void:
	if not is_instance_valid(_rumble_player):
		return
	if is_instance_valid(_rumble_tween):
		_rumble_tween.kill()
		_rumble_tween = null
	if not _rumble_player.playing:
		return
	if fade_s <= 0.0 or not is_inside_tree():
		_rumble_player.stop()
		return
	_rumble_tween = create_tween()
	_rumble_tween.tween_property(_rumble_player, "volume_db", -48.0, fade_s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_rumble_tween.tween_callback(func() -> void:
		if is_instance_valid(_rumble_player):
			_rumble_player.stop()
	)


func play_2d_sfx(sfx_name: String, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if not _audio_ready or _sfx_2d_pool.is_empty():
		return
	var stream := _get_stream(sfx_name)
	if stream == null:
		return
	var sp := _acquire_2d_player()
	if not sp.is_inside_tree():
		return
	sp.stop()
	sp.stream = stream
	sp.volume_db = volume_db
	sp.pitch_scale = maxf(0.1, pitch)
	sp.play()


func play_3d_sfx(sfx_name: String, world_pos: Vector3, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if not _audio_ready or _sfx_3d_pool.is_empty():
		return
	var stream := _get_stream(sfx_name)
	if stream == null:
		return
	var sp := _acquire_3d_player()
	if not sp.is_inside_tree():
		return
	sp.stop()
	sp.global_position = world_pos
	sp.stream = stream
	sp.volume_db = volume_db
	sp.pitch_scale = maxf(0.1, pitch)
	sp.play()


func play_footstep(surface: StringName) -> void:
	if not _audio_ready:
		return
	var surf := String(surface).to_lower()
	var pitch := _rng.randf_range(0.94, 1.06)
	match surf:
		"bridge":
			var idx := _next_non_repeating_index(3, _last_step_bridge)
			_last_step_bridge = idx
			play_2d_sfx("sfx_footstep_bridge_%d" % (idx + 1), -4.8 + _rng.randf_range(-1.6, 1.4), pitch)
		"vent", "metal":
			var idx := _next_non_repeating_index(3, _last_step_metal)
			_last_step_metal = idx
			play_2d_sfx("sfx_footstep_metal_%d" % (idx + 1), -4.5 + _rng.randf_range(-1.4, 1.1), pitch)
		_:
			var idx := _next_non_repeating_index(3, _last_step_tile)
			_last_step_tile = idx
			play_2d_sfx("sfx_footstep_tile_%d" % (idx + 1), -6.2 + _rng.randf_range(-1.4, 1.1), pitch)


func set_vo_ducking(active: bool) -> void:
	_vo_duck_active = active


func flicker_light(light: Light3D, target_energy: float, is_turning_on: bool, is_fluorescent: bool = false) -> void:
	if not is_instance_valid(light):
		return
	var lid := light.get_instance_id()
	if _light_tweens.has(lid):
		var prev: Variant = _light_tweens[lid]
		if prev is Tween and is_instance_valid(prev):
			(prev as Tween).kill()
		_light_tweens.erase(lid)

	var tw := light.create_tween()
	_light_tweens[lid] = tw

	if not is_turning_on:
		# 0.08s incandescent filament afterglow decay
		light.visible = true
		tw.tween_property(light, "light_energy", 0.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(light):
				light.visible = false
				light.light_energy = 0.0
			_light_tweens.erase(lid)
		)
		return

	light.visible = true
	light.light_energy = 0.0
	if is_fluorescent:
		# 0.22s cold fluorescent strike flicker: 0 -> 1.25*target -> 0.28*target -> target
		tw.tween_property(light, "light_energy", target_energy * 1.25, 0.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(light, "light_energy", target_energy * 0.28, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(light, "light_energy", target_energy, 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		# 0.10s smooth warm rise
		tw.tween_property(light, "light_energy", target_energy, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tw.tween_callback(func() -> void:
		_light_tweens.erase(lid)
	)


func trigger_beat_feedback(beat: StringName) -> void:
	match beat:
		&"wake_reveal":
			_add_player_trauma(0.22)
			_kick_player_fov(-2.5)
			_wake_duck_t = maxf(_wake_duck_t, 2.0)
		&"vent_backseal":
			_add_player_trauma(0.28)
			play_3d_sfx("sfx_vent_backseal", POS_VENT, -3.2, 1.0)
		&"clutter_push":
			_add_player_trauma(0.18)
			play_3d_sfx("sfx_crate_slide", _resolve_crate_pos(), -3.5, 1.0)
		&"switch_flip":
			_add_player_trauma(0.06)
			_kick_player_fov(-0.8)
		&"dark_shift_done":
			_add_player_trauma(0.42)
			_trigger_player_hitstop(0.04)
		&"bridge_reveal":
			_kick_player_fov(3.0)
			_bridge_duck_t = maxf(_bridge_duck_t, 2.6)
			play_3d_sfx("sfx_bridge_reveal", POS_ABYSS, -4.0, 1.0)
		&"abyss_fall":
			_add_player_trauma(0.35)


func update_continuous(dt: float, state: Dictionary) -> void:
	if not _audio_ready or dt <= 0.0:
		return

	var phase := _parse_phase(state.get("phase", PHASE_INTRO_AUTO))
	var main_light_on := bool(state.get("main_light_on", true))
	var corridor_light_on := bool(state.get("corridor_light_on", true))
	var corridor_shifted := bool(state.get("corridor_shifted", false))
	var player_pos: Vector3 = state["player_pos"] if state.has("player_pos") else _get_player_pos()
	var in_vent: bool = bool(state["in_vent"]) if state.has("in_vent") else (
		player_pos.x <= -2.95 and player_pos.x >= -5.60 and player_pos.y > 1.45
	)
	var pitch_deg: float = float(state["pitch_deg"]) if state.has("pitch_deg") else _get_player_pitch_deg()
	var dark_shift_progress: float = clampf(float(state.get("dark_shift_progress", 0.0)), 0.0, 1.0)

	# 1. Update VO & event ducking envelopes (max attenuation, never additive)
	_update_ducking_envelopes(dt)
	_apply_bus_ducking()

	# 2. Compute BGM/Ambience target levels & bedroom LPF cutoff (strictly at most 1 main BGM active)
	var t_bed := BGM_SILENT_FLOOR_DB
	var t_corr := BGM_SILENT_FLOOR_DB
	var t_room := -48.0
	var t_void := -48.0
	var target_lpf := 18000.0

	match phase:
		PHASE_INTRO_AUTO:
			t_bed = BGM_BEDROOM_INIT_DB if main_light_on else -16.0
			target_lpf = 18000.0 if main_light_on else 1500.0
			t_room = -10.5
			t_void = -48.0 if main_light_on else -16.5
		PHASE_PRE_SLEEP_DARK_BEAT, PHASE_SLEEP_TRANSITION:
			t_bed = -24.0
			target_lpf = 950.0
			t_room = -16.0
			t_void = -9.5
		PHASE_POST_WAKE:
			if in_vent:
				# Clean handoff: bedroom silenced, only corridor theme enters (never both)
				t_bed = BGM_SILENT_FLOOR_DB
				target_lpf = 2400.0
				t_corr = -14.5
				t_room = -18.0
				t_void = -13.0
			elif main_light_on:
				t_bed = -11.5
				target_lpf = 2600.0 if _wake_duck_t > 0.0 else 15000.0
				t_room = -11.5
				t_void = -26.0
			else:
				t_bed = -18.0
				target_lpf = 1350.0
				t_room = -13.0
				t_void = -10.0
		PHASE_IN_CORRIDOR:
			if corridor_light_on:
				t_corr = -11.0 if corridor_shifted else -12.0
				t_room = -34.0
				t_void = -15.5
			else:
				t_corr = -24.0
				t_void = -8.0
		PHASE_ESCAPED:
			# Single deep atmospheric/suspense track only — completely fixes dual-BGM clash
			t_bed = BGM_SILENT_FLOOR_DB
			target_lpf = 1200.0
			t_corr = -11.5
			t_room = -36.0
			t_void = -18.0

	# Defensive mutual exclusion: never allow both BGM targets above silence threshold
	if t_bed > BGM_SILENT_TARGET_DB and t_corr > BGM_SILENT_TARGET_DB:
		if t_corr >= t_bed:
			t_bed = BGM_SILENT_FLOOR_DB
		else:
			t_corr = BGM_SILENT_FLOOR_DB

	# 3. Abyss edge dynamic void boost (+4.5 dB) & downward-gaze vertigo micro-shake
	var on_abyss_edge := (
		(player_pos.x >= -8.8 and player_pos.x <= -7.8)
		or (player_pos.x >= -11.8 and player_pos.x <= -10.8)
	)
	if on_abyss_edge:
		t_void = minf(t_void + 4.5, 0.0)
		_abyss_vertigo_cd = maxf(0.0, _abyss_vertigo_cd - dt)
		if pitch_deg < -25.0 and _abyss_vertigo_cd <= 0.0:
			_add_player_trauma(0.055)
			_abyss_vertigo_cd = 0.24
	else:
		_abyss_vertigo_cd = 0.0

	# 4. Smoothly interpolate continuous stem volumes & bedroom LPF (with strict single-BGM gating)
	var mix_k := clampf(dt * 3.2, 0.0, 1.0)
	_update_exclusive_bgm_mix(dt, t_bed, t_corr, mix_k)
	if is_instance_valid(_amb_room):
		_amb_room.volume_db = lerpf(_amb_room.volume_db, t_room, mix_k)
	if is_instance_valid(_amb_void):
		_amb_void.volume_db = lerpf(_amb_void.volume_db, t_void, mix_k)
	if _bgm_lpf != null:
		_bgm_lpf_hz = lerpf(_bgm_lpf_hz, target_lpf, clampf(dt * 4.5, 0.0, 1.0))
		_bgm_lpf.cutoff_hz = _bgm_lpf_hz

	# 5. Smoothly adapt L1Voice reverb (Bedroom vs Corridor)
	if _voice_reverb != null:
		var in_corridor_space := (phase == PHASE_IN_CORRIDOR or phase == PHASE_ESCAPED or player_pos.x < -5.55)
		var target_room := VOICE_REVERB_CORRIDOR_ROOM if in_corridor_space else VOICE_REVERB_BEDROOM_ROOM
		var target_wet := VOICE_REVERB_CORRIDOR_WET if in_corridor_space else VOICE_REVERB_BEDROOM_WET
		var rev_k := clampf(dt * 3.0, 0.0, 1.0)
		_voice_reverb.room_size = lerpf(_voice_reverb.room_size, target_room, rev_k)
		_voice_reverb.wet = lerpf(_voice_reverb.wet, target_wet, rev_k)

	# 6. Darkness-shift waiting period: escalating micro-trauma (0.06 -> 0.20) + pitched-down friction SFX (0.6s-1.9s)
	if dark_shift_progress > 0.0 and dark_shift_progress < 1.0:
		if state.has("dark_shift_elapsed"):
			_dark_shift_elapsed = float(state["dark_shift_elapsed"])
		else:
			_dark_shift_elapsed += dt

		_dark_shift_rumble_cd = maxf(0.0, _dark_shift_rumble_cd - dt)
		if _dark_shift_rumble_cd <= 0.0:
			var micro_trauma := lerpf(0.06, 0.20, dark_shift_progress)
			_add_player_trauma(micro_trauma)
			_dark_shift_rumble_cd = 0.18

		if _dark_shift_elapsed >= 0.60 and _dark_shift_elapsed <= 1.90:
			if not _dark_shift_crate_fired:
				_dark_shift_crate_fired = true
				play_3d_sfx("sfx_crate_slide", POS_ABYSS, -3.5, 0.52)
			if not _dark_shift_door_fired and _dark_shift_elapsed >= 1.05:
				_dark_shift_door_fired = true
				play_3d_sfx("sfx_door_open", POS_ABYSS, -3.8, 0.58)
			if not _dark_shift_late_crate_fired and _dark_shift_elapsed >= 1.65:
				_dark_shift_late_crate_fired = true
				play_3d_sfx("sfx_crate_slide", POS_ABYSS, -5.0, 0.48)
	else:
		_dark_shift_rumble_cd = 0.0
		_reset_dark_shift_friction()


func get_anchor_position(anchor: StringName) -> Vector3:
	match anchor:
		&"vent":
			return POS_VENT
		&"abyss":
			return POS_ABYSS
		&"main_switch":
			return POS_MAIN_SWITCH
		&"corridor_switch":
			return POS_CORRIDOR_SWITCH
		&"crate":
			return _resolve_crate_pos()
		_:
			return Vector3.ZERO


# ---------------------------------------------------------------------------
# Internal Setup & Exclusive BGM Helpers
# ---------------------------------------------------------------------------

func _silence_academy_music() -> void:
	var am: Node = null
	if is_inside_tree():
		am = get_node_or_null("/root/AcademyMusic")
	elif is_instance_valid(_level) and _level.is_inside_tree():
		am = _level.get_node_or_null("/root/AcademyMusic")
	if am == null:
		var ml := Engine.get_main_loop()
		if ml is SceneTree:
			am = (ml as SceneTree).root.get_node_or_null("AcademyMusic")
	if am != null:
		if am.has_method("force_stop_immediately"):
			am.call("force_stop_immediately")
		elif am.has_method("stop"):
			am.call("stop", 0.0)


func _update_exclusive_bgm_mix(dt: float, t_bed: float, t_corr: float, mix_k: float) -> void:
	var fade_out_k := clampf(dt * 8.0, 0.0, 1.0)

	# Step 1: Fade out and pause any BGM whose target is silent (<= -40.0 dB)
	if is_instance_valid(_bgm_bedroom) and t_bed <= BGM_SILENT_TARGET_DB:
		if not _bgm_bedroom.stream_paused:
			_bgm_bedroom.volume_db = lerpf(_bgm_bedroom.volume_db, t_bed, fade_out_k)
			if _bgm_bedroom.volume_db <= BGM_PAUSE_CUTOFF_DB:
				_bgm_bedroom.volume_db = BGM_SILENT_FLOOR_DB
				_bgm_bedroom.stream_paused = true
		else:
			_bgm_bedroom.volume_db = BGM_SILENT_FLOOR_DB

	if is_instance_valid(_bgm_corridor) and t_corr <= BGM_SILENT_TARGET_DB:
		if not _bgm_corridor.stream_paused:
			_bgm_corridor.volume_db = lerpf(_bgm_corridor.volume_db, t_corr, fade_out_k)
			if _bgm_corridor.volume_db <= BGM_PAUSE_CUTOFF_DB:
				_bgm_corridor.volume_db = BGM_SILENT_FLOOR_DB
				_bgm_corridor.stream_paused = true
		else:
			_bgm_corridor.volume_db = BGM_SILENT_FLOOR_DB

	# Step 2: Only unpause/fade-in the target BGM once the other BGM is paused (zero overlap)
	var bed_inactive := (not is_instance_valid(_bgm_bedroom)) or _bgm_bedroom.stream_paused or (not _bgm_bedroom.playing)
	var corr_inactive := (not is_instance_valid(_bgm_corridor)) or _bgm_corridor.stream_paused or (not _bgm_corridor.playing)

	if is_instance_valid(_bgm_bedroom) and t_bed > BGM_SILENT_TARGET_DB:
		if corr_inactive:
			if _bgm_bedroom.stream_paused:
				_bgm_bedroom.volume_db = BGM_SILENT_FLOOR_DB
				_bgm_bedroom.stream_paused = false
			if _bgm_bedroom.stream != null and _bgm_bedroom.is_inside_tree() and not _bgm_bedroom.playing:
				_bgm_bedroom.play()
			_bgm_bedroom.volume_db = lerpf(_bgm_bedroom.volume_db, t_bed, mix_k)
		else:
			_bgm_bedroom.stream_paused = true
			_bgm_bedroom.volume_db = BGM_SILENT_FLOOR_DB

	if is_instance_valid(_bgm_corridor) and t_corr > BGM_SILENT_TARGET_DB:
		if bed_inactive:
			if _bgm_corridor.stream_paused:
				_bgm_corridor.volume_db = BGM_SILENT_FLOOR_DB
				_bgm_corridor.stream_paused = false
			if _bgm_corridor.stream != null and _bgm_corridor.is_inside_tree() and not _bgm_corridor.playing:
				_bgm_corridor.play()
			_bgm_corridor.volume_db = lerpf(_bgm_corridor.volume_db, t_corr, mix_k)
		else:
			_bgm_corridor.stream_paused = true
			_bgm_corridor.volume_db = BGM_SILENT_FLOOR_DB


func _setup_audio_buses() -> void:
	# Master: preserve / ensure Limiter (-1.8 dB ceiling, -3.8 dB threshold)
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		var has_lim := false
		for ei in range(AudioServer.get_bus_effect_count(master_idx)):
			var eff := AudioServer.get_bus_effect(master_idx, ei)
			if eff is AudioEffectLimiter:
				(eff as AudioEffectLimiter).ceiling_db = -1.8
				(eff as AudioEffectLimiter).threshold_db = -3.8
				has_lim = true
				break
		if not has_lim:
			var lim := AudioEffectLimiter.new()
			lim.ceiling_db = -1.8
			lim.threshold_db = -3.8
			AudioServer.add_bus_effect(master_idx, lim)

	# 4 main trunk buses -> Master (never overwrite existing buses or mute state)
	_ensure_bus(BUS_MUSIC, BUS_MASTER)
	_ensure_bus(BUS_AMBIENCE, BUS_MASTER)
	_ensure_bus(BUS_SFX, BUS_MASTER)
	var voice_idx := _ensure_bus(BUS_VOICE, BUS_MASTER)

	# L1BedroomBgm -> L1Music (preserve / ensure independent LowPassFilter; inherits L1Music mute)
	var bed_idx := _ensure_bus(BUS_BEDROOM_BGM, BUS_MUSIC)
	_bgm_lpf = null
	for ei in range(AudioServer.get_bus_effect_count(bed_idx)):
		var eff := AudioServer.get_bus_effect(bed_idx, ei)
		if eff is AudioEffectLowPassFilter:
			_bgm_lpf = eff as AudioEffectLowPassFilter
			break
	if _bgm_lpf == null:
		_bgm_lpf = AudioEffectLowPassFilter.new()
		_bgm_lpf.cutoff_hz = 18000.0
		_bgm_lpf.resonance = 0.55
		AudioServer.add_bus_effect(bed_idx, _bgm_lpf)

	# L1Voice English TTS narration effect chain:
	# HPF(240Hz) -> LPF(4200Hz) -> EQ6 -> Compressor(-16dB, 3.0, +2dB) -> Reverb(0.35, 0.14)
	_voice_reverb = null
	if AudioServer.get_bus_effect_count(voice_idx) == 0:
		var hpf := AudioEffectHighPassFilter.new()
		hpf.cutoff_hz = 240.0
		AudioServer.add_bus_effect(voice_idx, hpf)

		var lpf := AudioEffectLowPassFilter.new()
		lpf.cutoff_hz = 4200.0
		AudioServer.add_bus_effect(voice_idx, lpf)

		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(0, -3.0)   # 32 Hz
		eq.set_band_gain_db(1, -3.0)   # 100 Hz
		eq.set_band_gain_db(2, -1.5)   # 320 Hz
		eq.set_band_gain_db(3, 1.5)    # 1 kHz
		eq.set_band_gain_db(4, 2.5)    # 3.2 kHz
		eq.set_band_gain_db(5, 0.0)    # 10 kHz
		AudioServer.add_bus_effect(voice_idx, eq)

		var comp := AudioEffectCompressor.new()
		comp.threshold = -16.0
		comp.ratio = 3.0
		comp.gain = 2.0
		AudioServer.add_bus_effect(voice_idx, comp)

		_voice_reverb = AudioEffectReverb.new()
		_voice_reverb.room_size = VOICE_REVERB_BEDROOM_ROOM
		_voice_reverb.wet = VOICE_REVERB_BEDROOM_WET
		AudioServer.add_bus_effect(voice_idx, _voice_reverb)
	else:
		for ei in range(AudioServer.get_bus_effect_count(voice_idx)):
			var eff := AudioServer.get_bus_effect(voice_idx, ei)
			if eff is AudioEffectReverb:
				_voice_reverb = eff as AudioEffectReverb
				break
		if _voice_reverb == null:
			_voice_reverb = AudioEffectReverb.new()
			_voice_reverb.room_size = VOICE_REVERB_BEDROOM_ROOM
			_voice_reverb.wet = VOICE_REVERB_BEDROOM_WET
			AudioServer.add_bus_effect(voice_idx, _voice_reverb)


func _ensure_bus(bus_name: StringName, send_to: StringName) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send_to)
	return idx


func _setup_stems_and_pools() -> void:
	_streams.clear()

	# 4 continuous looping stems (corridor BGM starts paused so strictly 1 BGM is active)
	_bgm_bedroom = _make_stem_player("BgmBedroomWarm", "bgm_bedroom_warm", BUS_BEDROOM_BGM, BGM_BEDROOM_INIT_DB, false)
	_bgm_corridor = _make_stem_player("BgmCorridorLiminal", "bgm_corridor_liminal", BUS_MUSIC, BGM_SILENT_FLOOR_DB, true)
	_amb_room = _make_stem_player("AmbRoomNight", "amb_room_night", BUS_AMBIENCE, -10.5, false)
	_amb_void = _make_stem_player("AmbDarkVoid", "amb_dark_void", BUS_AMBIENCE, -48.0, false)

	# Looping dark-shift rumble (fixed loop = true + smooth fade-out via stop_dark_rumble)
	_rumble_player = AudioStreamPlayer.new()
	_rumble_player.name = "DarkShiftRumble"
	_rumble_player.bus = BUS_AMBIENCE
	_rumble_player.volume_db = -6.0
	var rumble_s := _load_ogg_stream("sfx_dark_shift_rumble", true)
	if rumble_s != null:
		_streams["sfx_dark_shift_rumble"] = rumble_s
		_rumble_player.stream = rumble_s
	add_child(_rumble_player)

	# Preload all 22 one-shot SFX streams
	for k in SFX_KEYS:
		var st := _load_ogg_stream(k, false)
		if st != null:
			_streams[k] = st

	# 2D SFX pool (8 voices on L1Sfx)
	_sfx_2d_pool.clear()
	for i in range(8):
		var sp := AudioStreamPlayer.new()
		sp.name = "Sfx2DVoice_%d" % i
		sp.bus = BUS_SFX
		add_child(sp)
		_sfx_2d_pool.append(sp)

	# 5 reusable 3D spatial emitters on L1Sfx, anchored at key world positions
	_sfx_3d_pool.clear()
	var spatial_parent := _resolve_spatial_parent()
	var anchor_specs := [
		["Sfx3D_Vent", POS_VENT],
		["Sfx3D_Abyss", POS_ABYSS],
		["Sfx3D_MainSwitch", POS_MAIN_SWITCH],
		["Sfx3D_CorridorSwitch", POS_CORRIDOR_SWITCH],
		["Sfx3D_Crate", POS_CRATE],
	]
	for spec in anchor_specs:
		var sp3 := AudioStreamPlayer3D.new()
		sp3.name = spec[0]
		sp3.bus = BUS_SFX
		sp3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		sp3.unit_size = 3.2
		sp3.max_distance = 22.0
		sp3.max_db = 2.0
		spatial_parent.add_child(sp3)
		if sp3.is_inside_tree():
			sp3.global_position = spec[1]
		else:
			sp3.position = spec[1]
		_sfx_3d_pool.append(sp3)


func _load_ogg_stream(key: String, loop_enabled: bool = false) -> AudioStream:
	var clean_key := key.trim_suffix(".ogg")
	var abs_path := ProjectSettings.globalize_path(_audio_dir + clean_key + ".ogg")
	if not FileAccess.file_exists(abs_path):
		return null
	var stream := AudioStreamOggVorbis.load_from_file(abs_path)
	if stream != null:
		stream.loop = loop_enabled
	return stream


func _get_stream(sfx_name: String) -> AudioStream:
	var key := sfx_name.trim_suffix(".ogg")
	var st: AudioStream = _streams.get(key, null)
	if st == null:
		st = _load_ogg_stream(key, false)
		if st != null:
			_streams[key] = st
	return st


func _make_stem_player(node_name: String, key: String, bus_name: StringName, init_db: float, start_paused: bool = false) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus_name
	p.volume_db = init_db
	var s := _load_ogg_stream(key, true)
	if s != null:
		_streams[key] = s
		p.stream = s
	add_child(p)
	if s != null and p.is_inside_tree():
		p.play()
		if start_paused:
			p.stream_paused = true
	elif start_paused:
		p.stream_paused = true
	return p


func _acquire_2d_player() -> AudioStreamPlayer:
	for i in range(_sfx_2d_pool.size()):
		var candidate := _sfx_2d_pool[(_sfx_2d_idx + i) % _sfx_2d_pool.size()]
		if not candidate.playing:
			_sfx_2d_idx = (_sfx_2d_idx + i + 1) % _sfx_2d_pool.size()
			return candidate
	var sp := _sfx_2d_pool[_sfx_2d_idx]
	_sfx_2d_idx = (_sfx_2d_idx + 1) % _sfx_2d_pool.size()
	return sp


func _acquire_3d_player() -> AudioStreamPlayer3D:
	for i in range(_sfx_3d_pool.size()):
		var candidate := _sfx_3d_pool[(_sfx_3d_idx + i) % _sfx_3d_pool.size()]
		if not candidate.playing:
			_sfx_3d_idx = (_sfx_3d_idx + i + 1) % _sfx_3d_pool.size()
			return candidate
	var sp := _sfx_3d_pool[_sfx_3d_idx]
	_sfx_3d_idx = (_sfx_3d_idx + 1) % _sfx_3d_pool.size()
	return sp


func _resolve_spatial_parent() -> Node:
	if is_instance_valid(_level):
		if _level.has_method("content_root"):
			var cr: Variant = _level.call("content_root")
			if cr is Node3D and is_instance_valid(cr):
				return cr as Node3D
		if _level is Node3D:
			return _level
	return self


func _resolve_crate_pos() -> Vector3:
	if is_instance_valid(_level):
		var mc: Variant = _level.get("movable_clutter")
		if mc is Node3D and is_instance_valid(mc) and (mc as Node3D).is_inside_tree():
			return (mc as Node3D).global_position + POS_CRATE
	return POS_CRATE


# ---------------------------------------------------------------------------
# Internal Ducking & Player Feedback Helpers
# ---------------------------------------------------------------------------

func _update_ducking_envelopes(dt: float) -> void:
	if _vo_duck_active:
		_vo_duck_env = move_toward(_vo_duck_env, 1.0, dt / VO_DUCK_ATTACK_S)
	else:
		_vo_duck_env = move_toward(_vo_duck_env, 0.0, dt / VO_DUCK_RELEASE_S)

	if _wake_duck_t > 0.0:
		_wake_duck_t = maxf(0.0, _wake_duck_t - dt)
		_wake_duck_env = move_toward(_wake_duck_env, 1.0, dt / 0.14)
	else:
		_wake_duck_env = move_toward(_wake_duck_env, 0.0, dt / 0.55)

	if _bridge_duck_t > 0.0:
		_bridge_duck_t = maxf(0.0, _bridge_duck_t - dt)
		_bridge_duck_env = move_toward(_bridge_duck_env, 1.0, dt / 0.14)
	else:
		_bridge_duck_env = move_toward(_bridge_duck_env, 0.0, dt / 0.60)


func _apply_bus_ducking() -> void:
	# Compute VO ducking and event ducking separately, then take max attenuation (minf in negative dB)
	var vo_music_db := VO_DUCK_MUSIC_DB * _vo_duck_env
	var vo_amb_db := VO_DUCK_AMBIENCE_DB * _vo_duck_env
	var vo_sfx_db := VO_DUCK_SFX_DB * _vo_duck_env

	var wake_music_db := -7.5 * _wake_duck_env
	var wake_amb_db := -2.0 * _wake_duck_env
	var bridge_music_db := -4.5 * _bridge_duck_env
	var bridge_amb_db := -5.0 * _bridge_duck_env

	var music_db := minf(vo_music_db, minf(wake_music_db, bridge_music_db))
	var amb_db := minf(vo_amb_db, minf(wake_amb_db, bridge_amb_db))
	var sfx_db := vo_sfx_db

	var music_idx := AudioServer.get_bus_index(BUS_MUSIC)
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, music_db)
	var amb_idx := AudioServer.get_bus_index(BUS_AMBIENCE)
	if amb_idx >= 0:
		AudioServer.set_bus_volume_db(amb_idx, amb_db)
	var sfx_idx := AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, sfx_db)


func _reset_dark_shift_friction() -> void:
	_dark_shift_elapsed = 0.0
	_dark_shift_crate_fired = false
	_dark_shift_door_fired = false
	_dark_shift_late_crate_fired = false


func _add_player_trauma(amount: float) -> void:
	if is_instance_valid(_player) and _player.has_method("add_camera_trauma"):
		_player.call("add_camera_trauma", amount)


func _kick_player_fov(delta_deg: float) -> void:
	if is_instance_valid(_player) and _player.has_method("kick_fov"):
		_player.call("kick_fov", delta_deg)


func _trigger_player_hitstop(duration_s: float) -> void:
	if is_instance_valid(_player) and _player.has_method("trigger_hitstop"):
		_player.call("trigger_hitstop", duration_s)


func _get_player_pos() -> Vector3:
	if is_instance_valid(_player) and _player is Node3D:
		var p3 := _player as Node3D
		return p3.global_position if p3.is_inside_tree() else p3.position
	return Vector3.ZERO


func _get_player_pitch_deg() -> float:
	if is_instance_valid(_player):
		var cam: Variant = _player.get("camera")
		if cam is Camera3D and is_instance_valid(cam) and (cam as Camera3D).is_inside_tree():
			var fwd := -(cam as Camera3D).global_basis.z
			return rad_to_deg(asin(clampf(fwd.y, -1.0, 1.0)))
	return 0.0


func _parse_phase(raw: Variant) -> int:
	if raw is int:
		return raw
	var s := String(raw).to_upper()
	match s:
		"INTRO_AUTO":
			return PHASE_INTRO_AUTO
		"PRE_SLEEP_DARK_BEAT":
			return PHASE_PRE_SLEEP_DARK_BEAT
		"SLEEP_TRANSITION":
			return PHASE_SLEEP_TRANSITION
		"POST_WAKE":
			return PHASE_POST_WAKE
		"IN_CORRIDOR":
			return PHASE_IN_CORRIDOR
		"ESCAPED":
			return PHASE_ESCAPED
		_:
			return PHASE_INTRO_AUTO


func _next_non_repeating_index(count: int, last_idx: int) -> int:
	if count <= 1:
		return 0
	var idx := _rng.randi_range(0, count - 1)
	if idx == last_idx:
		idx = (idx + 1) % count
	return idx
