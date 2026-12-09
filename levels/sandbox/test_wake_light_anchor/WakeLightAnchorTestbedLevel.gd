extends AcademyLevelBase
class_name WakeLightAnchorTestbedLevel
## Whitebox Opening Testbed (`levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn`).
## Automated opening cutscene driven strictly via ShoulderPlayer3D's AI input hook (`set_ai_input`):
## identical physics, locomotion, turning, IK, camera, and animations as human input, with player
## controls locked and all control/interaction prompts hidden until waking up.

const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")

enum Phase {
	INTRO_AUTO,
	PRE_SLEEP_DARK_BEAT,
	SLEEP_TRANSITION,
	POST_WAKE,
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

# Dynamic scene nodes
var door_group: Node3D
var door_hinge: Node3D
var door_sealed_wall: StaticBody3D
var window_group: Node3D
var window_sealed_wall: StaticBody3D
var dark_zone_props: Node3D
var bed_interactable: Node

var main_light: OmniLight3D
var main_bulb: MeshInstance3D
var switch_toggle: MeshInstance3D
var switch_indicator: MeshInstance3D
var switch_guide_light: OmniLight3D
var bedside_omni: OmniLight3D
var bedside_spot: SpotLight3D
var hallway_light: OmniLight3D
var night_well_light: OmniLight3D
var vent_light: OmniLight3D
var world_env: WorldEnvironment
var env_vol_room_dark: LocalEnvVol

var _door_open := false
var _door_yaw := 0.0
var _door_target_yaw := 0.0
var _main_light_on := true
var _phase: int = Phase.INTRO_AUTO
var _intro_step: int = IntroStep.WALK_TO_DOOR
var _step_t := 0.0
var _phase_t := 0.0
var _step_action_fired := false

# Overlay for the sleep transition ("change" animation) + minimal keybind strip (hidden during intro)
var _fade_rect: ColorRect
var _hint_panel: PanelContainer
var _hint_label: Label

# Procedural rustling audio (self-contained)
var _rustle_player: AudioStreamPlayer
var _rustle_pb: AudioStreamGeneratorPlayback
var _rustle_active := false
var _rustle_env := 0.0
var _rustle_rng := RandomNumberGenerator.new()
var _rustle_lp := 0.0
var _rustle_hp_prev := 0.0

var _switch_ind_mat: StandardMaterial3D
var _main_bulb_mat: StandardMaterial3D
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

	# Ensure no global studio DirectionalLights leak through walls into the pitch-dark room
	for lname in ["WhiteboxKeyLight", "WhiteboxFillLight", "CompatibilityFillLight"]:
		var dl := get_node_or_null(lname) as Light3D
		if is_instance_valid(dl):
			dl.visible = false
			dl.queue_free()

	# Keep crisp single-room shadows even in render-lite recording mode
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
	bed_interactable = root.get_node_or_null("Props/Bed/Bed_Frame/Interactable")

	main_light = root.get_node_or_null("Lighting/MainCeilingLight") as OmniLight3D
	main_bulb = root.get_node_or_null("Lighting/CeilingLampFixture/CeilingLamp_Bulb") as MeshInstance3D
	switch_toggle = root.get_node_or_null("Props/MainSwitch/SwitchToggle") as MeshInstance3D
	switch_indicator = root.get_node_or_null("Props/MainSwitch/SwitchIndicator") as MeshInstance3D
	switch_guide_light = root.get_node_or_null("Lighting/SwitchGuideLight") as OmniLight3D
	bedside_omni = root.get_node_or_null("Lighting/BedsideOmniLight") as OmniLight3D
	bedside_spot = root.get_node_or_null("Lighting/BedsideCliffSpot") as SpotLight3D
	hallway_light = root.get_node_or_null("Lighting/HallwayCliffLight") as OmniLight3D
	night_well_light = root.get_node_or_null("Lighting/NightWellMoonLight") as OmniLight3D
	vent_light = root.get_node_or_null("Lighting/VentDuctCliffLight") as OmniLight3D
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	env_vol_room_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_RoomDark") as LocalEnvVol

	if is_instance_valid(main_bulb) and main_bulb.material_override is StandardMaterial3D:
		_main_bulb_mat = (main_bulb.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		main_bulb.material_override = _main_bulb_mat
	if is_instance_valid(switch_indicator) and switch_indicator.material_override is StandardMaterial3D:
		_switch_ind_mat = (switch_indicator.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		switch_indicator.material_override = _switch_ind_mat

	_build_overlay()
	_setup_rustle_audio()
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
		player.set_physics_process(true) # Always run native ShoulderPlayer3D physics & animation pipeline!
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
	_stop_rustle()
	_fade_rect.color.a = 0.0
	_phase = Phase.INTRO_AUTO
	_intro_step = IntroStep.WALK_TO_DOOR
	_step_t = 0.0
	_phase_t = 0.0
	_step_action_fired = false
	_door_open = false
	_door_yaw = 0.0
	_door_target_yaw = 0.0
	if is_instance_valid(door_hinge):
		door_hinge.rotation.y = 0.0
	if is_instance_valid(hallway_light):
		hallway_light.visible = true
	_apply_world_state(false)
	_set_main_light(true)
	if is_instance_valid(bed_interactable):
		bed_interactable.set("enabled", false)
	if is_instance_valid(player):
		player.rotation = Vector3.ZERO
		# In ShoulderPlayer3D, yaw = +90 deg faces -X (toward the guest room door from hallway)
		player.spawn_at(Vector3(5.80, 0.02, 0.0), deg_to_rad(90.0))
	_set_player_control_and_prompts(false)
	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)


func _setup_rustle_audio() -> void:
	_rustle_rng.seed = 190002
	_rustle_player = AudioStreamPlayer.new()
	_rustle_player.name = "RustleSynth"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.35
	_rustle_player.stream = gen
	_rustle_player.volume_db = -8.0
	add_child(_rustle_player)


func _start_rustle() -> void:
	_rustle_active = true
	if is_instance_valid(_rustle_player) and not _rustle_player.playing:
		_rustle_player.play()
		_rustle_pb = _rustle_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _stop_rustle() -> void:
	_rustle_active = false
	_rustle_env = 0.0
	if is_instance_valid(_rustle_player) and _rustle_player.playing:
		_rustle_player.stop()
		_rustle_pb = null


func _pump_rustle_audio(target_gain: float) -> void:
	if not is_instance_valid(_rustle_pb):
		return
	var frames := _rustle_pb.get_frames_available()
	if frames <= 0:
		return
	var t_now := Time.get_ticks_msec() * 0.001
	for i in range(frames):
		var burst := 0.35 + 0.65 * pow(maxf(0.0, sin(t_now * 4.7 + float(i) * 0.0004) * cos(t_now * 1.9)), 2.0)
		var raw := _rustle_rng.randf_range(-1.0, 1.0)
		_rustle_lp = lerpf(_rustle_lp, raw, 0.24)
		var hp := _rustle_lp - _rustle_hp_prev * 0.82
		_rustle_hp_prev = _rustle_lp
		_rustle_env = lerpf(_rustle_env, target_gain * burst, 0.0025)
		var s := clampf(hp * _rustle_env * 0.65, -0.9, 0.9)
		_rustle_pb.push_frame(Vector2(s, s))


func _unhandled_input(event: InputEvent) -> void:
	if _phase != Phase.POST_WAKE and _phase != Phase.ESCAPED:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			reset_testbed()


## Drives ShoulderPlayer3D strictly via virtual AI stick input (zero manual teleport/move_and_slide).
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
			if _step_t >= 0.60:
				_intro_step = IntroStep.ENTER_ROOM
				_step_t = 0.0
				_step_action_fired = false
		IntroStep.ENTER_ROOM:
			if _steer_ai_toward(Vector3(1.90, 0.02, 0.0)):
				_door_open = false
				_door_target_yaw = 0.0
				_intro_step = IntroStep.LOOK_AT_ROOM
				_step_t = 0.0
				_step_action_fired = false
		IntroStep.LOOK_AT_ROOM:
			# Brief glance toward North window and NE desk so player registers them before sleep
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
				player.set_ai_input(Vector3.ZERO, deg_to_rad(-90.0)) # face +X toward east-wall switch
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
					player.set_ai_input(Vector3.ZERO, deg_to_rad(180.0)) # face +Z toward bed
					player.set_physics_process(false) # Hold clean lying-on-bed pose during sleep beat
					player.set_process(false)
				_phase = Phase.PRE_SLEEP_DARK_BEAT
				_phase_t = 0.0
				_start_rustle()


func _process(delta: float) -> void:
	_pulse_t += delta
	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, delta)

	# Smooth door swing + extinguish hallway light once door is closed inside the room
	if is_instance_valid(door_hinge) and absf(_door_yaw - _door_target_yaw) > 0.001:
		_door_yaw = move_toward(_door_yaw, _door_target_yaw, delta * 3.8)
		door_hinge.rotation.y = _door_yaw
	if not _door_open and absf(_door_yaw) < 0.02 and is_instance_valid(player) and player.global_position.x < 2.9:
		if is_instance_valid(hallway_light) and hallway_light.visible:
			hallway_light.visible = false

	# Keep control prompts strictly hidden during automated intro & sleep sequence
	if _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION]:
		if is_instance_valid(runtime) and is_instance_valid(runtime.dual_ui):
			runtime.dual_ui.visible = false

	# Subtle switch indicator + tiny guide halo when post-wake & main light still off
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
			switch_guide_light.light_energy = 0.22 + 0.18 * (0.5 + 0.5 * sin(_pulse_t * 3.4))

	# Sleep sequence state machine
	match _phase:
		Phase.PRE_SLEEP_DARK_BEAT:
			_phase_t += delta
			_pump_rustle_audio(0.45)
			# Visually lie down onto the bed + frame the bed & bedside lamp so "going to sleep" reads unmistakably
			if is_instance_valid(player) and is_instance_valid(player.facing):
				var lie_t := clampf(_phase_t / 0.85, 0.0, 1.0)
				var ease_t := lie_t * lie_t * (3.0 - 2.0 * lie_t)
				player.global_position = Vector3(-1.35, 0.02, 1.35).lerp(Vector3(-1.00, 0.58, 2.28), ease_t)
				player.facing.rotation = Vector3(lerpf(0.0, deg_to_rad(-88.0), ease_t), deg_to_rad(90.0), 0.0)
				if is_instance_valid(player.camera):
					var cam_pos := Vector3(-0.75, 1.65, 0.95).lerp(Vector3(-1.05, 1.25, 1.20), ease_t)
					player.camera.global_position = cam_pos
					player.camera.look_at(Vector3(-1.55, 0.72, 2.30), Vector3.UP)
			if _phase_t >= 1.5:
				_phase = Phase.SLEEP_TRANSITION
				_phase_t = 0.0
		Phase.SLEEP_TRANSITION:
			_phase_t += delta
			var dur := 2.6
			if _phase_t < 0.7:
				_fade_rect.color.a = clampf(_phase_t / 0.7, 0.0, 1.0)
				_pump_rustle_audio(0.75)
			elif _phase_t < 1.9:
				_fade_rect.color.a = 1.0
				_pump_rustle_audio(1.0)
				# Swap geometry strictly while screen is completely black
				if is_instance_valid(door_group) and door_group.visible:
					_apply_world_state(true)
					if is_instance_valid(player):
						player.set_physics_process(true)
						player.set_process(true)
						if is_instance_valid(player.facing):
							player.facing.rotation = Vector3.ZERO
						# Wake beside the bed facing +X toward the room center and east-wall light switch
						player.spawn_at(Vector3(-1.35, 0.02, 1.25), deg_to_rad(-90.0))
						player.set_ai_input(Vector3.ZERO, deg_to_rad(-90.0))
						if is_instance_valid(world_env):
							LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)
			else:
				var out_t := clampf((_phase_t - 1.9) / (dur - 1.9), 0.0, 1.0)
				_fade_rect.color.a = 1.0 - out_t
				_pump_rustle_audio(1.0 - out_t)
			if _phase_t >= dur:
				_fade_rect.color.a = 0.0
				_stop_rustle()
				_phase = Phase.POST_WAKE
				_set_player_control_and_prompts(true)
		Phase.POST_WAKE:
			if is_instance_valid(player) and player.global_position.x < -5.8:
				_phase = Phase.ESCAPED


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if _phase != Phase.POST_WAKE and _phase != Phase.ESCAPED:
		return
	match action_id:
		"toggle_main_light":
			_set_main_light(not _main_light_on)
			if is_instance_valid(player):
				player.trigger_controller_action(&"interact")


func _set_main_light(on: bool) -> void:
	_main_light_on = on
	if is_instance_valid(main_light):
		main_light.visible = on
	if is_instance_valid(env_vol_room_dark):
		env_vol_room_dark.active = not on
	if is_instance_valid(vent_light):
		# Keep vent dark when room main light is OFF so dark room stays pitch black; illuminate vent when lit after waking
		vent_light.visible = on
		vent_light.light_energy = 0.80 if (_phase == Phase.POST_WAKE or _phase == Phase.ESCAPED) else 0.14
	if is_instance_valid(_main_bulb_mat):
		_main_bulb_mat.emission_enabled = on
		_main_bulb_mat.albedo_color = Color(0.98, 0.96, 0.88) if on else Color(0.28, 0.30, 0.32)
	if is_instance_valid(switch_toggle):
		switch_toggle.rotation_degrees.z = -18.0 if on else 18.0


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
	if is_instance_valid(night_well_light):
		night_well_light.visible = not post_wake
	if is_instance_valid(hallway_light) and post_wake:
		hallway_light.visible = false
	if is_instance_valid(vent_light):
		vent_light.visible = _main_light_on
		vent_light.light_energy = 0.80 if post_wake else 0.14


func reset_testbed() -> void:
	_start_auto_intro()
