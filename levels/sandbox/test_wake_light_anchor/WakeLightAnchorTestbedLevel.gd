extends AcademyLevelBase
class_name WakeLightAnchorTestbedLevel
## Whitebox Opening Testbed (`levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn`).
## Automated opening cutscene (no player control, no control prompts):
##   1. Character walks from hallway to room door, opens it, steps inside, and closes it.
##   2. Character walks to wall switch and turns OFF the cliff-attenuated main light,
##      exposing the razor-sharp bedside light pool vs. pitch-black door/window/NE furniture.
##   3. Character walks to the bed -> 1.4s live dark beat + 2.6s black transition with rustling audio.
##   4. Wakes in bedside light pool -> hands full control & prompts to the player (ShoulderPlayer3D):
##      flip switch to discover door/window/dark props vanished -> climb cabinet -> mantle vent ledge
##      -> crouch through sealed vent duct into adjacent exit room.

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
	WALK_TO_SWITCH,
	SWITCH_OFF,
	WALK_TO_BED,
}

const INTRO_WALK_SPEED := 1.55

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
var bedside_omni: OmniLight3D
var bedside_spot: SpotLight3D

var _door_open := false
var _door_yaw := 0.0
var _door_target_yaw := 0.0
var _main_light_on := true
var _phase: int = Phase.INTRO_AUTO
var _intro_step: int = IntroStep.WALK_TO_DOOR
var _step_t := 0.0
var _phase_t := 0.0

# Overlay for the sleep transition ("change" animation) + minimal keybind strip (hidden during intro)
var _fade_rect: ColorRect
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
	_setup.call_deferred()


func _setup() -> void:
	root = content_root() as Node3D
	if not is_instance_valid(root):
		return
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
	bedside_omni = root.get_node_or_null("Lighting/BedsideOmniLight") as OmniLight3D
	bedside_spot = root.get_node_or_null("Lighting/BedsideCliffSpot") as SpotLight3D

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
	_fade_rect.color = Color(0.01, 0.01, 0.015, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(_fade_rect)

	_hint_label = Label.new()
	_hint_label.name = "MinimalControlHint"
	_hint_label.text = "WASD 移动  ·  Space 攀爬  ·  C 蹲伏  ·  E 互动  ·  R 重置"
	_hint_label.position = Vector2(18, 18)
	_hint_label.visible = false
	UiStyle.style_label(_hint_label, UiStyle.make_font(), 13, Color(0.86, 0.88, 0.92, 0.78), 2)
	ui_layer.add_child(_hint_label)


func _set_player_control_and_prompts(enabled: bool) -> void:
	if is_instance_valid(player):
		player.controls = enabled
		player.set_physics_process(enabled)
		if not enabled:
			player.velocity = Vector3.ZERO
	if is_instance_valid(_hint_label):
		_hint_label.visible = enabled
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
	_door_open = false
	_door_yaw = 0.0
	_door_target_yaw = 0.0
	if is_instance_valid(door_hinge):
		door_hinge.rotation.y = 0.0
	_apply_world_state(false)
	_set_main_light(true)
	if is_instance_valid(bed_interactable):
		bed_interactable.set("enabled", false)
	if is_instance_valid(player):
		player.global_position = Vector3(5.80, 0.02, 0.0)
		player.velocity = Vector3.ZERO
		player.body_yaw = deg_to_rad(90.0) # facing -X toward door
		player.yaw = deg_to_rad(90.0)
	_set_player_control_and_prompts(false)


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


func _move_player_toward(target: Vector3, delta: float, speed := INTRO_WALK_SPEED) -> bool:
	if not is_instance_valid(player):
		return true
	var cur := player.global_position
	var diff := Vector3(target.x - cur.x, 0.0, target.z - cur.z)
	var dist := diff.length()
	if dist <= 0.08:
		player.velocity = Vector3.ZERO
		player._real_planar_speed = 0.0
		return true
	var dir := diff / dist
	var desired_yaw := atan2(-dir.x, -dir.z)
	player.body_yaw = lerp_angle(player.body_yaw, desired_yaw, minf(1.0, delta * 8.0))
	player.yaw = lerp_angle(player.yaw, desired_yaw, minf(1.0, delta * 3.2))
	var step_speed := minf(speed, dist / maxf(delta, 0.001))
	player.velocity = Vector3(dir.x * step_speed, -2.0, dir.z * step_speed)
	player.move_and_slide()
	player._real_planar_speed = Vector2(player.velocity.x, player.velocity.z).length()
	return false


func _face_player_toward(target_yaw: float, delta: float) -> void:
	if not is_instance_valid(player):
		return
	player.velocity = Vector3.ZERO
	player._real_planar_speed = 0.0
	player.body_yaw = lerp_angle(player.body_yaw, target_yaw, minf(1.0, delta * 8.0))
	player.yaw = lerp_angle(player.yaw, target_yaw, minf(1.0, delta * 3.5))


func _physics_process(delta: float) -> void:
	if _phase != Phase.INTRO_AUTO:
		return
	_step_t += delta
	match _intro_step:
		IntroStep.WALK_TO_DOOR:
			if _move_player_toward(Vector3(3.68, 0.02, 0.0), delta):
				_intro_step = IntroStep.OPEN_DOOR
				_step_t = 0.0
				_door_open = true
				_door_target_yaw = deg_to_rad(94.0)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
		IntroStep.OPEN_DOOR:
			_face_player_toward(deg_to_rad(90.0), delta)
			if _step_t >= 0.55:
				_intro_step = IntroStep.ENTER_ROOM
				_step_t = 0.0
		IntroStep.ENTER_ROOM:
			if _move_player_toward(Vector3(2.15, 0.02, 0.15), delta):
				_door_open = false
				_door_target_yaw = 0.0
				_intro_step = IntroStep.WALK_TO_SWITCH
				_step_t = 0.0
		IntroStep.WALK_TO_SWITCH:
			if _move_player_toward(Vector3(2.30, 0.02, 1.14), delta, 1.35):
				_intro_step = IntroStep.SWITCH_OFF
				_step_t = 0.0
		IntroStep.SWITCH_OFF:
			_face_player_toward(deg_to_rad(-90.0), delta) # face +X toward wall switch
			if _step_t >= 0.30 and _main_light_on:
				_set_main_light(false)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
			if _step_t >= 1.15:
				_intro_step = IntroStep.WALK_TO_BED
				_step_t = 0.0
		IntroStep.WALK_TO_BED:
			if _move_player_toward(Vector3(-1.30, 0.02, 1.28), delta, 1.45):
				_phase = Phase.PRE_SLEEP_DARK_BEAT
				_phase_t = 0.0
				_start_rustle()


func _process(delta: float) -> void:
	_pulse_t += delta

	# Smooth door swing
	if is_instance_valid(door_hinge) and absf(_door_yaw - _door_target_yaw) > 0.001:
		_door_yaw = move_toward(_door_yaw, _door_target_yaw, delta * 3.8)
		door_hinge.rotation.y = _door_yaw

	# Keep control prompts strictly hidden during automated intro & sleep sequence
	if _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION]:
		if is_instance_valid(runtime) and is_instance_valid(runtime.dual_ui):
			runtime.dual_ui.visible = false

	# Subtle switch indicator breathing when post-wake & main light still off
	if is_instance_valid(_switch_ind_mat):
		if _phase == Phase.POST_WAKE and not _main_light_on:
			var pulse := 0.8 + 0.9 * (0.5 + 0.5 * sin(_pulse_t * 3.4))
			_switch_ind_mat.emission = Color(1.0, 0.42, 0.18)
			_switch_ind_mat.emission_energy_multiplier = pulse
		elif _main_light_on:
			_switch_ind_mat.emission = Color(0.28, 0.92, 0.52)
			_switch_ind_mat.emission_energy_multiplier = 1.1
		else:
			_switch_ind_mat.emission = Color(0.95, 0.30, 0.16)
			_switch_ind_mat.emission_energy_multiplier = 0.75

	# Sleep sequence state machine
	match _phase:
		Phase.PRE_SLEEP_DARK_BEAT:
			_phase_t += delta
			_face_player_toward(deg_to_rad(180.0), delta) # face +Z toward bed
			_pump_rustle_audio(0.45)
			if _phase_t >= 1.4:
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
						player.global_position = Vector3(-1.35, 0.02, 1.25)
						player.velocity = Vector3.ZERO
						player.body_yaw = deg_to_rad(-90.0)
						player.yaw = deg_to_rad(-90.0)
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
	if is_instance_valid(_main_bulb_mat):
		_main_bulb_mat.emission_enabled = on
		_main_bulb_mat.albedo_color = Color(0.98, 0.96, 0.88) if on else Color(0.32, 0.34, 0.36)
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


func reset_testbed() -> void:
	_start_auto_intro()
