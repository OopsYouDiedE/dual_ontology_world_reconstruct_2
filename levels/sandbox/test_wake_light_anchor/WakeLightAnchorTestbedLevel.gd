extends AcademyLevelBase
class_name WakeLightAnchorTestbedLevel
## Whitebox Opening Testbed (`levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn`).
## Part 1 (Bedroom): Automated intro -> light-anchor wake -> realistic vent escape.
## Part 2 (Suspended Blue-Green Cluttered Corridor): Vent seals behind player -> physically
## clear front crates to reach corridor switch -> switch OFF corridor light to trigger darkness
## uncertainty (erasing floor-to-ceiling debris wall & condensing a bridge across the black abyss).

const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")

enum Phase {
	INTRO_AUTO,
	PRE_SLEEP_DARK_BEAT,
	SLEEP_TRANSITION,
	POST_WAKE,
	IN_CORRIDOR,
	ESCAPED,
}

enum IntroStep {
	WALK_TO_DOOR,
	OPEN_DOOR,
	ENTER_ROOM,
	LOOK_AT_ROOM,
	WALK_TO_SWITCH,
	SWITCH_OFF,
	WALK_TO_BED,
}

var root: Node3D
var player: ShoulderPlayer3D

# Bedroom dynamic nodes
var door_group: Node3D
var door_hinge: Node3D
var door_sealed_wall: StaticBody3D
var window_group: Node3D
var window_sealed_wall: StaticBody3D
var dark_zone_props: Node3D
var vent_pre_sleep_grille: Node3D
var bed_interactable: Node

# Corridor dynamic nodes
var corridor_vent_sealed_wall: StaticBody3D
var movable_clutter: Node3D
var movable_clutter_interactable: Node
var heavy_debris_wall: Node3D
var uncertain_bridge: Node3D
var corridor_switch_interactable: Node
var corridor_switch_toggle: MeshInstance3D
var corridor_switch_indicator: MeshInstance3D

# Lights & environment
var main_light: OmniLight3D
var main_bulb: MeshInstance3D
var switch_toggle: MeshInstance3D
var switch_indicator: MeshInstance3D
var switch_guide_light: OmniLight3D
var bedside_omni: OmniLight3D
var bedside_spot: SpotLight3D
var hallway_light: OmniLight3D
var night_well_light: OmniLight3D
var corridor_teal_light: OmniLight3D
var corridor_teal_bulb: MeshInstance3D
var corridor_switch_guide: OmniLight3D
var corridor_exit_light: OmniLight3D
var corridor_abyss_rim: OmniLight3D
var corridor_vent_spill: SpotLight3D
var world_env: WorldEnvironment
var env_vol_room_dark: LocalEnvVol
var env_vol_corr_dark: LocalEnvVol

var _door_open := false
var _door_yaw := 0.0
var _door_target_yaw := 0.0
var _main_light_on := true
var _corridor_light_on := true
var _corridor_vent_sealed := false
var _clutter_cleared := false
var _clutter_slide_t := 0.0
var _corridor_shifted := false
var _corr_dark_t := 0.0

var _phase: int = Phase.INTRO_AUTO
var _intro_step: int = IntroStep.WALK_TO_DOOR
var _step_t := 0.0
var _phase_t := 0.0
var _step_action_fired := false

# Overlay for the sleep transition + minimal keybind strip (hidden during intro)
var _fade_rect: ColorRect
var _hint_panel: PanelContainer
var _hint_label: Label

# Level 1 adaptive music, ambience & diegetic SFX system
const AUDIO_DIR := "res://levels/sandbox/test_wake_light_anchor/audio/"
var _audio_streams: Dictionary = {}
var _bgm_bedroom: AudioStreamPlayer
var _bgm_corridor: AudioStreamPlayer
var _amb_room: AudioStreamPlayer
var _amb_void: AudioStreamPlayer
var _rumble_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx := 0
var _audio_rng := RandomNumberGenerator.new()
var _last_step_tile := -1
var _last_step_metal := -1
var _last_step_bridge := -1
var _prev_player_pos := Vector3.ZERO
var _prev_on_floor := true
var _step_dist := 0.0
var _climb_sfx_cd := 0.0
var _bridge_reveal_played := false
var _wake_reveal_played := false
var _wake_sting_timer := -1.0
var _wake_duck_t := 0.0
var _bridge_duck_t := 0.0
var _corridor_land_t := 0.0
var _bgm_lpf: AudioEffectLowPassFilter
var _bgm_lpf_hz := 18000.0
var _audio_ready := false

var _switch_ind_mat: StandardMaterial3D
var _corr_sw_ind_mat: StandardMaterial3D
var _main_bulb_mat: StandardMaterial3D
var _corr_bulb_mat: StandardMaterial3D
var _pulse_t := 0.0


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_wake_light_anchor",
		"title": "Opening Light Anchor Whitebox Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return player


func _on_level_ready() -> void:
	set_meta("disable_whitebox_studio_lights", true)
	_setup.call_deferred()


func _setup() -> void:
	root = content_root() as Node3D
	if not is_instance_valid(root):
		return

	# Ensure no global studio DirectionalLights leak through walls into dark interiors
	for lname in ["WhiteboxKeyLight", "WhiteboxFillLight", "CompatibilityFillLight"]:
		var dl := get_node_or_null(lname) as Light3D
		if is_instance_valid(dl):
			dl.visible = false
			dl.queue_free()

	# Crisp shadows even in render-lite recording mode
	var vp := get_viewport()
	if vp != null:
		vp.positional_shadow_atlas_size = maxi(vp.positional_shadow_atlas_size, 2048)
		vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
		vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4

	player = root.get_node_or_null("Player") as ShoulderPlayer3D
	door_group = root.get_node_or_null("DynamicState/DoorOpenableGroup") as Node3D
	door_hinge = root.get_node_or_null("DynamicState/DoorOpenableGroup/DoorHinge") as Node3D
	door_sealed_wall = root.get_node_or_null("DynamicState/DoorSealedWall") as StaticBody3D
	window_group = root.get_node_or_null("DynamicState/WindowOpenableGroup") as Node3D
	window_sealed_wall = root.get_node_or_null("DynamicState/WindowSealedWall") as StaticBody3D
	dark_zone_props = root.get_node_or_null("DynamicState/DarkZoneProps") as Node3D
	vent_pre_sleep_grille = root.get_node_or_null("DynamicState/VentPreSleepGrille") as Node3D
	bed_interactable = root.get_node_or_null("Props/Bed/Bed_Frame/Interactable")

	corridor_vent_sealed_wall = root.get_node_or_null("DynamicState/CorridorVentSealedWall") as StaticBody3D
	movable_clutter = root.get_node_or_null("DynamicState/MovableClutter") as Node3D
	movable_clutter_interactable = root.get_node_or_null("DynamicState/MovableClutter/MovCrate_Bottom/Interactable")
	heavy_debris_wall = root.get_node_or_null("DynamicState/HeavyDebrisWall") as Node3D
	uncertain_bridge = root.get_node_or_null("DynamicState/UncertainAbyssBridge") as Node3D
	corridor_switch_interactable = root.get_node_or_null("SuspendedCorridor/CorridorSwitch/CorrSwitchPlate/Interactable")
	corridor_switch_toggle = root.get_node_or_null("SuspendedCorridor/CorridorSwitch/CorrSwitchToggle") as MeshInstance3D
	corridor_switch_indicator = root.get_node_or_null("SuspendedCorridor/CorridorSwitch/CorrSwitchIndicator") as MeshInstance3D

	main_light = root.get_node_or_null("Lighting/MainCeilingLight") as OmniLight3D
	main_bulb = root.get_node_or_null("Lighting/CeilingLampFixture/CeilingLamp_Bulb") as MeshInstance3D
	switch_toggle = root.get_node_or_null("Props/MainSwitch/SwitchToggle") as MeshInstance3D
	switch_indicator = root.get_node_or_null("Props/MainSwitch/SwitchIndicator") as MeshInstance3D
	switch_guide_light = root.get_node_or_null("Lighting/SwitchGuideLight") as OmniLight3D
	bedside_omni = root.get_node_or_null("Lighting/BedsideOmniLight") as OmniLight3D
	bedside_spot = root.get_node_or_null("Lighting/BedsideCliffSpot") as SpotLight3D
	hallway_light = root.get_node_or_null("Lighting/HallwayCliffLight") as OmniLight3D
	night_well_light = root.get_node_or_null("Lighting/NightWellMoonLight") as OmniLight3D
	corridor_teal_light = root.get_node_or_null("Lighting/CorridorTealLight") as OmniLight3D
	corridor_teal_bulb = root.get_node_or_null("Lighting/CorridorTealFixture/CorrLamp_Bulb") as MeshInstance3D
	corridor_switch_guide = root.get_node_or_null("Lighting/CorridorSwitchGuideLight") as OmniLight3D
	corridor_exit_light = root.get_node_or_null("Lighting/CorridorExitLight") as OmniLight3D
	corridor_abyss_rim = root.get_node_or_null("Lighting/CorridorAbyssRimLight") as OmniLight3D
	corridor_vent_spill = root.get_node_or_null("Lighting/CorridorVentSpillSpot") as SpotLight3D
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	env_vol_room_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_RoomDark") as LocalEnvVol
	env_vol_corr_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_CorridorDark") as LocalEnvVol

	if is_instance_valid(main_bulb) and main_bulb.material_override is StandardMaterial3D:
		_main_bulb_mat = (main_bulb.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		main_bulb.material_override = _main_bulb_mat
	if is_instance_valid(switch_indicator) and switch_indicator.material_override is StandardMaterial3D:
		_switch_ind_mat = (switch_indicator.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		switch_indicator.material_override = _switch_ind_mat
	if is_instance_valid(corridor_switch_indicator) and corridor_switch_indicator.material_override is StandardMaterial3D:
		_corr_sw_ind_mat = (corridor_switch_indicator.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		corridor_switch_indicator.material_override = _corr_sw_ind_mat
	if is_instance_valid(corridor_teal_bulb) and corridor_teal_bulb.material_override is StandardMaterial3D:
		_corr_bulb_mat = (corridor_teal_bulb.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		corridor_teal_bulb.material_override = _corr_bulb_mat

	_build_overlay()
	_setup_level_audio()
	WhiteboxRender.apply_to_scene(root)

	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(root)

	_start_auto_intro()


func _build_overlay() -> void:
	_fade_rect = ColorRect.new()
	_fade_rect.name = "SleepFadeRect"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(_fade_rect)

	_hint_panel = PanelContainer.new()
	_hint_panel.name = "MinimalControlHintPanel"
	_hint_panel.position = Vector2(16, 16)
	_hint_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.72)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	_hint_panel.add_theme_stylebox_override("panel", sb)

	_hint_label = Label.new()
	_hint_label.name = "MinimalControlHint"
	_hint_label.text = "WASD 移动  ·  Space 攀爬  ·  C 蹲伏  ·  E 互动  ·  R 重置"
	UiStyle.style_label(_hint_label, UiStyle.make_font(), 13, Color(0.92, 0.94, 0.98, 0.94), 1)
	_hint_panel.add_child(_hint_label)
	ui_layer.add_child(_hint_panel)


func _set_player_control_and_prompts(enabled: bool) -> void:
	if is_instance_valid(player):
		player.controls = enabled
		player.set_physics_process(true)
		player.set_process(true)
		if enabled:
			player.clear_ai_input()
		else:
			player.set_ai_input(Vector3.ZERO)
	if is_instance_valid(_hint_panel):
		_hint_panel.visible = enabled
	if is_instance_valid(runtime):
		if is_instance_valid(runtime.dual_ui):
			runtime.dual_ui.active_enabled = enabled
			runtime.dual_ui.visible = enabled
		if enabled:
			runtime.refresh_interactions()


func _start_auto_intro() -> void:
	_stop_dark_rumble()
	_bridge_reveal_played = false
	_wake_reveal_played = false
	_wake_sting_timer = -1.0
	_wake_duck_t = 0.0
	_bridge_duck_t = 0.0
	_corridor_land_t = 0.0
	_bgm_lpf_hz = 18000.0
	_step_dist = 0.0
	_climb_sfx_cd = 0.0
	_prev_on_floor = true
	_fade_rect.color.a = 0.0
	_phase = Phase.INTRO_AUTO
	_intro_step = IntroStep.WALK_TO_DOOR
	_step_t = 0.0
	_phase_t = 0.0
	_step_action_fired = false
	_door_open = false
	_door_yaw = 0.0
	_door_target_yaw = 0.0
	_corridor_vent_sealed = false
	_clutter_cleared = false
	_clutter_slide_t = 0.0
	_corridor_shifted = false
	_corr_dark_t = 0.0

	if is_instance_valid(door_hinge):
		door_hinge.rotation.y = 0.0
	if is_instance_valid(hallway_light):
		hallway_light.visible = true
	if is_instance_valid(movable_clutter):
		movable_clutter.position = Vector3.ZERO
	if is_instance_valid(movable_clutter_interactable):
		movable_clutter_interactable.set("enabled", false)
	if is_instance_valid(corridor_switch_interactable):
		corridor_switch_interactable.set("enabled", false) # Unblocked once front crates are cleared

	_apply_world_state(false)
	_set_subtree_enabled(corridor_vent_sealed_wall, false)
	_set_subtree_enabled(heavy_debris_wall, true)
	_set_subtree_enabled(uncertain_bridge, false)
	_set_main_light(true, false)
	_set_corridor_light(true, false)

	if is_instance_valid(bed_interactable):
		bed_interactable.set("enabled", false)
	if is_instance_valid(player):
		player.rotation = Vector3.ZERO
		player.spawn_at(Vector3(5.80, 0.02, 0.0), deg_to_rad(90.0))
		_prev_player_pos = player.global_position
	_set_player_control_and_prompts(false)
	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)


func _load_ogg_stream(key: String, loop_enabled: bool = false) -> AudioStream:
	var abs_path := ProjectSettings.globalize_path(AUDIO_DIR + key + ".ogg")
	if not FileAccess.file_exists(abs_path):
		return null
	var stream := AudioStreamOggVorbis.load_from_file(abs_path)
	if stream != null:
		stream.loop = loop_enabled
	return stream


func _make_stem_player(node_name: String, key: String, init_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.volume_db = init_db
	var s := _load_ogg_stream(key, true)
	if s != null:
		_audio_streams[key] = s
		p.stream = s
	add_child(p)
	if s != null:
		p.play()
	return p


func _setup_level_audio() -> void:
	_audio_rng.seed = 190002
	# Duck global AcademyMusic autoload so Level 1 adaptive stems own the soundtrack cleanly
	var am := get_node_or_null("/root/AcademyMusic")
	if am != null and am.has_method("stop"):
		am.call("stop", 0.5)

	# Ensure Master bus has a clean True-Peak-style Limiter (-1.5 dB ceiling)
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var has_lim := false
		for ei in range(AudioServer.get_bus_effect_count(master_idx)):
			if AudioServer.get_bus_effect(master_idx, ei) is AudioEffectLimiter:
				has_lim = true
				break
		if not has_lim:
			var lim := AudioEffectLimiter.new()
			lim.ceiling_db = -1.8
			lim.threshold_db = -3.8
			AudioServer.add_bus_effect(master_idx, lim)

	# Dedicated bus for Bedroom Piano so lights-off smoothly sweeps low-pass filter (18kHz -> 1.5kHz)
	var bed_bus_idx := AudioServer.get_bus_index("L1BedroomBgm")
	if bed_bus_idx < 0:
		AudioServer.add_bus()
		bed_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bed_bus_idx, "L1BedroomBgm")
		AudioServer.set_bus_send(bed_bus_idx, "Master")
		_bgm_lpf = AudioEffectLowPassFilter.new()
		_bgm_lpf.cutoff_hz = 18000.0
		_bgm_lpf.resonance = 0.55
		AudioServer.add_bus_effect(bed_bus_idx, _bgm_lpf)
	else:
		for ei in range(AudioServer.get_bus_effect_count(bed_bus_idx)):
			var eff := AudioServer.get_bus_effect(bed_bus_idx, ei)
			if eff is AudioEffectLowPassFilter:
				_bgm_lpf = eff as AudioEffectLowPassFilter
				break

	_bgm_bedroom = _make_stem_player("BgmBedroomWarm", "bgm_bedroom_warm", -6.5)
	_bgm_bedroom.bus = "L1BedroomBgm"
	_bgm_corridor = _make_stem_player("BgmCorridorLiminal", "bgm_corridor_liminal", -48.0)
	_amb_room = _make_stem_player("AmbRoomNight", "amb_room_night", -10.5)
	_amb_void = _make_stem_player("AmbDarkVoid", "amb_dark_void", -48.0)

	_rumble_player = AudioStreamPlayer.new()
	_rumble_player.name = "DarkShiftRumble"
	_rumble_player.volume_db = -2.0
	var rumble_s := _load_ogg_stream("sfx_dark_shift_rumble", false)
	if rumble_s != null:
		_audio_streams["sfx_dark_shift_rumble"] = rumble_s
		_rumble_player.stream = rumble_s
	add_child(_rumble_player)

	var sfx_keys := [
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
	for k in sfx_keys:
		var st := _load_ogg_stream(k, false)
		if st != null:
			_audio_streams[k] = st

	_sfx_pool.clear()
	for i in range(6):
		var sp := AudioStreamPlayer.new()
		sp.name = "SfxVoice_%d" % i
		add_child(sp)
		_sfx_pool.append(sp)
	_audio_ready = true


func _play_sfx(key: String, volume_db: float = -7.0, pitch_scale: float = 1.0) -> void:
	if not _audio_ready or _sfx_pool.is_empty():
		return
	var st: AudioStream = _audio_streams.get(key, null)
	if st == null:
		return
	var sp := _sfx_pool[_sfx_pool_idx]
	_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()
	sp.stop()
	sp.stream = st
	sp.volume_db = volume_db
	sp.pitch_scale = pitch_scale
	sp.play()


func _start_dark_rumble(volume_db: float = -7.0) -> void:
	if not is_instance_valid(_rumble_player) or _rumble_player.stream == null:
		return
	_rumble_player.volume_db = volume_db
	if not _rumble_player.playing:
		_rumble_player.play()


func _stop_dark_rumble() -> void:
	if is_instance_valid(_rumble_player) and _rumble_player.playing:
		_rumble_player.stop()


func _update_adaptive_audio(delta: float) -> void:
	if not _audio_ready:
		return
	var t_bed := -48.0
	var t_corr := -48.0
	var t_room := -48.0
	var t_void := -48.0

	var in_vent := false
	if is_instance_valid(player):
		var pp := player.global_position
		in_vent = (pp.x <= -2.95 and pp.x >= -5.60 and pp.y > 1.45)

	if _wake_sting_timer >= 0.0:
		_wake_sting_timer -= delta
		if _wake_sting_timer <= 0.0:
			_wake_sting_timer = -1.0
			_play_sfx("sfx_wake_reveal_sting", -2.5, 1.0)
	if _wake_duck_t > 0.0:
		_wake_duck_t = maxf(0.0, _wake_duck_t - delta)
	if _bridge_duck_t > 0.0:
		_bridge_duck_t = maxf(0.0, _bridge_duck_t - delta)

	var target_lpf := 18000.0
	match _phase:
		Phase.INTRO_AUTO:
			t_bed = -6.0 if _main_light_on else -12.5
			target_lpf = 18000.0 if _main_light_on else 1500.0
			t_room = -10.5
			t_void = -48.0 if _main_light_on else -16.5
		Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION:
			t_bed = -24.0
			target_lpf = 950.0
			t_room = -16.0
			t_void = -9.5
		Phase.POST_WAKE:
			if in_vent:
				t_bed = -16.5
				target_lpf = 2400.0
				t_corr = -12.5
				t_room = -18.0
				t_void = -13.0
			elif _main_light_on:
				t_bed = -14.5 if _wake_duck_t > 0.0 else -7.0
				target_lpf = 2600.0 if _wake_duck_t > 0.0 else 15000.0
				t_room = -11.5
				t_void = -26.0
			else:
				t_bed = -15.5
				target_lpf = 1350.0
				t_room = -13.0
				t_void = -10.0
		Phase.IN_CORRIDOR:
			if _corridor_light_on:
				var base_corr := -7.2 if _corridor_shifted else -8.2
				t_corr = base_corr - (4.5 if _bridge_duck_t > 0.0 else 0.0)
				t_room = -34.0
				t_void = -15.5 - (5.0 if _bridge_duck_t > 0.0 else 0.0)
			else:
				t_corr = -24.0
				t_void = -8.0
		Phase.ESCAPED:
			t_bed = -7.0
			target_lpf = 18000.0
			t_corr = -12.0
			t_room = -16.0
			t_void = -26.0

	var k := clampf(delta * 3.2, 0.0, 1.0)
	if is_instance_valid(_bgm_bedroom):
		_bgm_bedroom.volume_db = lerpf(_bgm_bedroom.volume_db, t_bed, k)
	if _bgm_lpf != null:
		_bgm_lpf_hz = lerpf(_bgm_lpf_hz, target_lpf, clampf(delta * 4.5, 0.0, 1.0))
		_bgm_lpf.cutoff_hz = _bgm_lpf_hz
	if is_instance_valid(_bgm_corridor):
		_bgm_corridor.volume_db = lerpf(_bgm_corridor.volume_db, t_corr, k)
	if is_instance_valid(_amb_room):
		_amb_room.volume_db = lerpf(_amb_room.volume_db, t_room, k)
	if is_instance_valid(_amb_void):
		_amb_void.volume_db = lerpf(_amb_void.volume_db, t_void, k)


func _update_footsteps_and_motion(delta: float) -> void:
	if not _audio_ready or not is_instance_valid(player):
		return
	if _climb_sfx_cd > 0.0:
		_climb_sfx_cd = maxf(0.0, _climb_sfx_cd - delta)
	var cur_pos := player.global_position
	if _phase in [Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION]:
		_prev_player_pos = cur_pos
		_prev_on_floor = true
		_step_dist = 0.0
		return

	var dx := cur_pos.x - _prev_player_pos.x
	var dz := cur_pos.z - _prev_player_pos.z
	var dy := cur_pos.y - _prev_player_pos.y
	var horiz := sqrt(dx * dx + dz * dz)
	var on_floor := player.is_on_floor()

	# Detect climb/jump/mantle onset
	if _climb_sfx_cd <= 0.0 and _phase in [Phase.POST_WAKE, Phase.IN_CORRIDOR]:
		if (_prev_on_floor and not on_floor and player.velocity.y > 1.8) or (dy > 0.22 and horiz < 0.45):
			_play_sfx("sfx_climb", -3.5, _audio_rng.randf_range(0.95, 1.06))
			_climb_sfx_cd = 0.48

	# Speed-driven footsteps on tile vs. metal (vent duct / condensed abyss bridge)
	if on_floor and horiz > 0.002 and horiz < 1.5:
		_step_dist += horiz
		var stride := 0.92 if _phase == Phase.INTRO_AUTO else 1.05
		if _step_dist >= stride:
			_step_dist = fmod(_step_dist, stride)
			var in_vent_duct := (cur_pos.x <= -2.95 and cur_pos.x >= -5.50 and cur_pos.y > 1.45)
			var on_bridge := (_corridor_shifted and cur_pos.x <= -8.15 and cur_pos.x >= -11.45 and cur_pos.y > -0.5)
			var db_jit := _audio_rng.randf_range(-1.4, 1.1)
			if on_bridge:
				var idx := _audio_rng.randi_range(0, 2)
				if idx == _last_step_bridge:
					idx = (idx + 1) % 3
				_last_step_bridge = idx
				_play_sfx("sfx_footstep_bridge_%d" % (idx + 1), -4.8 + _audio_rng.randf_range(-1.6, 1.4), _audio_rng.randf_range(0.94, 1.06))
			elif in_vent_duct:
				var idx := _audio_rng.randi_range(0, 2)
				if idx == _last_step_metal:
					idx = (idx + 1) % 3
				_last_step_metal = idx
				_play_sfx("sfx_footstep_metal_%d" % (idx + 1), -4.5 + db_jit, _audio_rng.randf_range(0.94, 1.06))
			else:
				var idx := _audio_rng.randi_range(0, 2)
				if idx == _last_step_tile:
					idx = (idx + 1) % 3
				_last_step_tile = idx
				_play_sfx("sfx_footstep_tile_%d" % (idx + 1), -6.2 + db_jit, _audio_rng.randf_range(0.94, 1.06))
	elif not on_floor:
		_step_dist = 0.0

	_prev_player_pos = cur_pos
	_prev_on_floor = on_floor


func _unhandled_input(event: InputEvent) -> void:
	if _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION]:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			reset_testbed()


func _steer_ai_toward(target: Vector3, formal_walk := false) -> bool:
	if not is_instance_valid(player):
		return true
	var cur := player.global_position
	var diff := Vector3(target.x - cur.x, 0.0, target.z - cur.z)
	var dist := diff.length()
	if dist <= 0.14:
		player.set_ai_input(Vector3.ZERO)
		return true
	var dir := diff / dist
	var desired_yaw := atan2(-dir.x, -dir.z)
	player.set_ai_input(dir, desired_yaw, false, formal_walk)
	return false


func _physics_process(delta: float) -> void:
	if _phase != Phase.INTRO_AUTO:
		return
	_step_t += delta
	match _intro_step:
		IntroStep.WALK_TO_DOOR:
			if _steer_ai_toward(Vector3(3.72, 0.02, 0.0)):
				_intro_step = IntroStep.OPEN_DOOR
				_step_t = 0.0
				_step_action_fired = false
				if is_instance_valid(player):
					player.set_ai_input(Vector3.ZERO, deg_to_rad(90.0))
					player.trigger_controller_action(&"interact")
		IntroStep.OPEN_DOOR:
			if is_instance_valid(player):
				player.set_ai_input(Vector3.ZERO, deg_to_rad(90.0))
			if not _step_action_fired and _step_t >= 0.20:
				_step_action_fired = true
				_door_open = true
				_door_target_yaw = deg_to_rad(-94.0)
				_play_sfx("sfx_door_open", -4.5, 1.0)
			if _step_t >= 0.60:
				_intro_step = IntroStep.ENTER_ROOM
				_step_t = 0.0
				_step_action_fired = false
		IntroStep.ENTER_ROOM:
			if _steer_ai_toward(Vector3(1.90, 0.02, 0.0)):
				_door_open = false
				_door_target_yaw = 0.0
				_play_sfx("sfx_door_close", -4.2, 1.0)
				_intro_step = IntroStep.LOOK_AT_ROOM
				_step_t = 0.0
				_step_action_fired = false
		IntroStep.LOOK_AT_ROOM:
			if not _step_action_fired:
				if _steer_ai_toward(Vector3(1.55, 0.02, -0.15)):
					_step_action_fired = true
					_step_t = 0.0
			else:
				if is_instance_valid(player):
					player.set_ai_input(Vector3.ZERO, deg_to_rad(18.0))
				if _step_t >= 0.85:
					_intro_step = IntroStep.WALK_TO_SWITCH
					_step_t = 0.0
					_step_action_fired = false
		IntroStep.WALK_TO_SWITCH:
			if _steer_ai_toward(Vector3(2.46, 0.02, 1.14), false):
				_intro_step = IntroStep.SWITCH_OFF
				_step_t = 0.0
				_step_action_fired = false
		IntroStep.SWITCH_OFF:
			if is_instance_valid(player):
				var sw_yaw := deg_to_rad(-90.0) if _step_t < 0.56 else deg_to_rad(-165.0)
				player.set_ai_input(Vector3.ZERO, sw_yaw)
			if not _step_action_fired and _step_t >= 0.28:
				_step_action_fired = true
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
			if _step_t >= 0.54 and _main_light_on:
				_set_main_light(false)
			if _step_t >= 1.10:
				_intro_step = IntroStep.WALK_TO_BED
				_step_t = 0.0
				_step_action_fired = false
		IntroStep.WALK_TO_BED:
			if _steer_ai_toward(Vector3(-1.35, 0.02, 1.35)):
				if is_instance_valid(player):
					player.set_ai_input(Vector3.ZERO, deg_to_rad(180.0))
					player.set_physics_process(false)
					player.set_process(false)
				_phase = Phase.PRE_SLEEP_DARK_BEAT
				_phase_t = 0.0
				_play_sfx("sfx_bed_settle", -3.0, 1.0)


func _process(delta: float) -> void:
	_pulse_t += delta
	_update_adaptive_audio(delta)
	_update_footsteps_and_motion(delta)
	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, delta)

	# Smooth bedroom door swing + extinguish hallway light once door is closed inside the room
	if is_instance_valid(door_hinge) and absf(_door_yaw - _door_target_yaw) > 0.001:
		_door_yaw = move_toward(_door_yaw, _door_target_yaw, delta * 3.8)
		door_hinge.rotation.y = _door_yaw
	if not _door_open and absf(_door_yaw) < 0.02 and is_instance_valid(player) and player.global_position.x < 2.9:
		if is_instance_valid(hallway_light) and hallway_light.visible:
			hallway_light.visible = false

	# Smooth physical slide of MovableClutter when cleared by player
	if _clutter_cleared and _clutter_slide_t < 1.0 and is_instance_valid(movable_clutter):
		_clutter_slide_t = minf(1.0, _clutter_slide_t + delta * 1.15)
		var ease_c := _clutter_slide_t * _clutter_slide_t * (3.0 - 2.0 * _clutter_slide_t)
		movable_clutter.position = Vector3(1.28 * ease_c, 0.0, 0.0)

	# Keep control prompts strictly hidden during automated intro & sleep sequence
	if _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION]:
		if is_instance_valid(runtime) and is_instance_valid(runtime.dual_ui):
			runtime.dual_ui.visible = false

	# Bedroom switch indicator + guide halo when post-wake & main light off
	var show_dark_guide := (_phase == Phase.POST_WAKE and not _main_light_on)
	if is_instance_valid(_switch_ind_mat):
		if show_dark_guide:
			var pulse := 1.0 + 1.1 * (0.5 + 0.5 * sin(_pulse_t * 3.4))
			_switch_ind_mat.emission = Color(1.0, 0.42, 0.18)
			_switch_ind_mat.emission_energy_multiplier = pulse
		elif _main_light_on:
			_switch_ind_mat.emission = Color(0.28, 0.92, 0.52)
			_switch_ind_mat.emission_energy_multiplier = 1.1
		else:
			_switch_ind_mat.emission = Color(0.95, 0.30, 0.16)
			_switch_ind_mat.emission_energy_multiplier = 0.75
	if is_instance_valid(switch_guide_light):
		switch_guide_light.visible = show_dark_guide
		if show_dark_guide:
			switch_guide_light.light_energy = 0.03 + 0.03 * (0.5 + 0.5 * sin(_pulse_t * 3.4))

	# Corridor switch indicator & dark-mode guide halo
	var show_corr_guide := (_phase == Phase.IN_CORRIDOR and not _corridor_light_on)
	if is_instance_valid(_corr_sw_ind_mat):
		if show_corr_guide:
			if _corridor_shifted:
				_corr_sw_ind_mat.emission = Color(0.20, 1.0, 0.68)
				_corr_sw_ind_mat.emission_energy_multiplier = 2.6
			else:
				var cp := 1.1 + 1.1 * (0.5 + 0.5 * sin(_pulse_t * 6.5))
				_corr_sw_ind_mat.emission = Color(1.0, 0.45, 0.14)
				_corr_sw_ind_mat.emission_energy_multiplier = cp
		elif _corridor_light_on:
			_corr_sw_ind_mat.emission = Color(0.28, 0.92, 0.52)
			_corr_sw_ind_mat.emission_energy_multiplier = 1.1
	if is_instance_valid(corridor_switch_guide):
		corridor_switch_guide.visible = false

	# Phase state machine
	match _phase:
		Phase.PRE_SLEEP_DARK_BEAT:
			_phase_t += delta
			# Smooth bedside settle-to-sleep camera: gently lowers toward pillow & warm bedside lamp
			if is_instance_valid(player) and is_instance_valid(player.camera):
				var t := clampf(_phase_t / 1.25, 0.0, 1.0)
				var ease_t := t * t * (3.0 - 2.0 * t)
				var cam_from := Vector3(-0.32, 1.62, 0.70)
				var cam_to := Vector3(-0.58, 1.12, 1.52)
				player.camera.global_position = cam_from.lerp(cam_to, ease_t)
				var look_target := Vector3(-1.85, 0.78, 2.25).lerp(Vector3(-2.25, 0.64, 2.32), ease_t)
				player.camera.look_at(look_target, Vector3.UP)
			if _phase_t >= 1.45:
				_phase = Phase.SLEEP_TRANSITION
				_phase_t = 0.0
				_start_dark_rumble(-6.0)
		Phase.SLEEP_TRANSITION:
			_phase_t += delta
			var dur := 2.6
			if _phase_t < 0.7:
				_fade_rect.color.a = clampf(_phase_t / 0.7, 0.0, 1.0)
			elif _phase_t < 1.9:
				_fade_rect.color.a = 1.0
				if is_instance_valid(door_group) and door_group.visible:
					_apply_world_state(true)
					if is_instance_valid(player):
						player.set_physics_process(true)
						player.set_process(true)
						player.spawn_at(Vector3(-1.35, 0.02, 1.25), deg_to_rad(-90.0))
						player.set_ai_input(Vector3.ZERO, deg_to_rad(-90.0))
						if is_instance_valid(world_env):
							LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)
			else:
				var out_t := clampf((_phase_t - 1.9) / (dur - 1.9), 0.0, 1.0)
				_fade_rect.color.a = 1.0 - out_t
			if _phase_t >= dur:
				_fade_rect.color.a = 0.0
				_stop_dark_rumble()
				_phase = Phase.POST_WAKE
				_set_player_control_and_prompts(true)
		Phase.POST_WAKE:
			# Detect drop from vent into the suspended blue-green corridor
			if is_instance_valid(player) and player.global_position.x < -5.85 and player.global_position.y < 0.75:
				_phase = Phase.IN_CORRIDOR
				_play_sfx("sfx_vent_land", -3.8, 1.0)
				_corridor_land_t = 0.0
				_phase_t = 0.0
				if is_instance_valid(movable_clutter_interactable) and not _clutter_cleared:
					movable_clutter_interactable.set("enabled", true)
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		Phase.IN_CORRIDOR:
			if is_instance_valid(player):
				# Silently seal vent behind player once they move forward into corridor (looking away from +X)
				_corridor_land_t += delta
				if not _corridor_vent_sealed and player.global_position.x < -6.35 and _corridor_land_t >= 0.45:
					_corridor_vent_sealed = true
					_play_sfx("sfx_vent_backseal", -3.2, 1.0)
					_set_subtree_enabled(corridor_vent_sealed_wall, true)
					if is_instance_valid(corridor_vent_spill):
						corridor_vent_spill.visible = false
				# Darkness-uncertainty shift when corridor light is OFF
				if not _corridor_light_on and not _corridor_shifted:
					_corr_dark_t += delta
					if _corr_dark_t >= 1.15:
						_corridor_shifted = true
						_set_subtree_enabled(heavy_debris_wall, false)
						_set_subtree_enabled(uncertain_bridge, true)
						_stop_dark_rumble()
						_play_sfx("sfx_shift_complete", -4.5, 1.0)
				# Abyss safety respawn if player jumps into open chasm before shifting
				if player.global_position.y < -3.5:
					player.spawn_at(Vector3(-6.35, 0.02, 0.0), deg_to_rad(90.0))
				# Reach far side exit door across the abyss
				if player.global_position.x < -13.20:
					_phase = Phase.ESCAPED
					_play_sfx("sfx_exit_latch", -4.5, 1.0)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION]:
		return
	match action_id:
		"toggle_main_light":
			_set_main_light(not _main_light_on)
			if is_instance_valid(player):
				player.trigger_controller_action(&"interact")
		"clear_clutter":
			if not _clutter_cleared:
				_clutter_cleared = true
				_clutter_slide_t = 0.0
				_play_sfx("sfx_crate_slide", -3.5, 1.0)
				if is_instance_valid(movable_clutter_interactable):
					movable_clutter_interactable.set("enabled", false)
				if is_instance_valid(corridor_switch_interactable):
					corridor_switch_interactable.set("enabled", true)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"toggle_corridor_light":
			_set_corridor_light(not _corridor_light_on)
			if _corridor_shifted and _corridor_light_on and is_instance_valid(corridor_switch_interactable):
				corridor_switch_interactable.set("enabled", false)
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
			if is_instance_valid(player):
				player.trigger_controller_action(&"interact")


func _set_main_light(on: bool, play_sfx: bool = true) -> void:
	_main_light_on = on
	if play_sfx:
		_play_sfx("sfx_switch_on" if on else "sfx_switch_off", -4.2, 1.0)
	if play_sfx and on and _phase == Phase.POST_WAKE and not _wake_reveal_played:
		_wake_reveal_played = true
		_wake_sting_timer = 0.16
		_wake_duck_t = 2.0
	if is_instance_valid(main_light):
		main_light.visible = on
	if is_instance_valid(env_vol_room_dark):
		env_vol_room_dark.active = not on
	if is_instance_valid(_main_bulb_mat):
		_main_bulb_mat.emission_enabled = on
		_main_bulb_mat.albedo_color = Color(0.98, 0.96, 0.88) if on else Color(0.28, 0.30, 0.32)
	if is_instance_valid(switch_toggle):
		switch_toggle.rotation_degrees.z = -18.0 if on else 18.0


func _set_corridor_light(on: bool, play_sfx: bool = true) -> void:
	_corridor_light_on = on
	if play_sfx:
		_play_sfx("sfx_switch_on" if on else "sfx_switch_off", -4.2, 0.96)
	if is_instance_valid(corridor_teal_light):
		corridor_teal_light.visible = on
	if is_instance_valid(corridor_exit_light):
		corridor_exit_light.visible = on
	if is_instance_valid(corridor_abyss_rim):
		corridor_abyss_rim.visible = on
	if is_instance_valid(corridor_vent_spill):
		corridor_vent_spill.visible = on and not _corridor_vent_sealed
	if is_instance_valid(env_vol_corr_dark):
		env_vol_corr_dark.active = not on
	if is_instance_valid(_corr_bulb_mat):
		_corr_bulb_mat.emission_enabled = on
		_corr_bulb_mat.albedo_color = Color(0.28, 0.84, 0.86) if on else Color(0.18, 0.24, 0.25)
	if is_instance_valid(corridor_switch_toggle):
		corridor_switch_toggle.rotation_degrees.x = -18.0 if on else 18.0
	if not on and not _corridor_shifted:
		_corr_dark_t = 0.0
		_start_dark_rumble(-5.5)
	else:
		_stop_dark_rumble()
		if on and _corridor_shifted and not _bridge_reveal_played:
			_bridge_reveal_played = true
			_bridge_duck_t = 2.6
			_play_sfx("sfx_bridge_reveal", -4.5, 1.0)


func _set_subtree_enabled(node: Node, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node is Node3D:
		(node as Node3D).visible = enabled
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not enabled
	if node is Area3D:
		(node as Area3D).monitoring = enabled
		(node as Area3D).monitorable = enabled
	for c in node.get_children():
		_set_subtree_enabled(c, enabled)


func _apply_world_state(post_wake: bool) -> void:
	_set_subtree_enabled(door_group, not post_wake)
	_set_subtree_enabled(door_sealed_wall, post_wake)
	_set_subtree_enabled(window_group, not post_wake)
	_set_subtree_enabled(window_sealed_wall, post_wake)
	_set_subtree_enabled(dark_zone_props, not post_wake)
	_set_subtree_enabled(vent_pre_sleep_grille, not post_wake)
	if is_instance_valid(night_well_light):
		night_well_light.visible = not post_wake
	if is_instance_valid(hallway_light) and post_wake:
		hallway_light.visible = false


func reset_testbed() -> void:
	_start_auto_intro()
