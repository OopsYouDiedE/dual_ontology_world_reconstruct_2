extends SceneTree
## Standalone headless verification suite for SwingProp (interactables/props/swing/Swing.gd).
## Run directly without heavy rendering:
##   godot --headless --path . --script res://interactables/props/swing/test_swing.gd
##
## Covers:
##   1. Parametric construction, 1900s rope/chain rebuilds, whitebox_preserve & AcademyInteractable.
##   2. Mounting a CharacterBody3D player and rhythmic W/S phase pumping amplitude growth.
##   3. Tangential Space launch dismount at forward upswing with momentum transfer & state restore.
##   4. Empty swing external impacts (thrown 40x40 RigidBody3D ball/crate & walking player push) + damping decay.
##   5. Clean node lifecycle teardown while mounted.

const SwingPropScript := preload("res://interactables/props/swing/Swing.gd")

var _passed: int = 0
var _failed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	print("=== SwingProp Round 1 Headless Verification ===")
	var host := Node3D.new()
	host.name = "SwingTestHost"
	root.add_child(host)

	_test_construction_and_rebuild(host)
	_test_mount_and_rhythmic_pumping(host)
	_test_dismount_and_tangential_launch(host)
	_test_empty_swing_external_impacts(host)
	_test_oblique_impact_lateral_sway(host)
	_test_creak_audio_and_shackle_pulse(host)
	_test_round3_lifecycle_and_world_rotation(host)
	_test_round4_sweet_spot_recoil_and_mass_impacts(host)
	_test_round5_sleep_wake_lifecycle(host)
	_test_round6_cross_prop_and_telemetry(host)
	_test_round7_juice_sweet_spot_and_dip(host)
	_test_round8_input_ergonomics_and_debounce(host)
	_test_round9_adversarial_stress(host)
	_test_lifecycle_cleanup_while_mounted(host)

	host.queue_free()
	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
	return true


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _make_swing(host: Node3D) -> SwingPropScript:
	var swing: SwingPropScript = SwingPropScript.new()
	swing.name = "TestSwing"
	swing.auto_read_input = false
	host.add_child(swing)
	return swing


func _make_mock_player(host: Node3D) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.name = "MockPlayer"
	player.collision_layer = 2
	player.collision_mask = 5
	player.set_physics_process(true)
	host.add_child(player)
	return player


func _test_construction_and_rebuild(host: Node3D) -> void:
	var swing := _make_swing(host)

	_assert(is_equal_approx(swing.frame_height, 3.45), "Default frame_height == 3.45m")
	_assert(is_equal_approx(swing.rope_length, 2.25), "Default rope_length == 2.25m")
	_assert(is_equal_approx(swing.seat_width, 0.62), "Default seat_width == 0.62m")
	_assert(is_equal_approx(swing.get_swing_angle_deg(), 0.0), "Swing starts at rest")
	_assert(bool(swing.get_meta(&"whitebox_preserve", false)), "Root has whitebox_preserve meta")

	var inter: Node = swing.get_interactable()
	_assert(inter != null, "AcademyInteractable child created")
	if inter != null:
		_assert(str(inter.get("action_id")).begins_with("mount_swing::"), "Interactable action_id uses mount_swing:: prefix")
		_assert(bool(inter.get("enabled")), "Interactable enabled when swing is empty")

	# Verify parametric rebuild (rope -> chain -> rope) produces zero duplicate FrameRoot/PendulumPivot nodes.
	swing.suspension_style = "chain"
	swing.seat_width = 0.72
	swing.suspension_style = "rope"
	var frame_count := 0
	var pivot_count := 0
	for child in swing.get_children():
		if child.name == "FrameRoot":
			frame_count += 1
		elif child.name == "PendulumPivot":
			pivot_count += 1
	_assert(frame_count == 1 and pivot_count == 1, "Parametric rebuild keeps single FrameRoot & PendulumPivot")

	swing.queue_free()


func _test_mount_and_rhythmic_pumping(host: Node3D) -> void:
	_test_giant_swing(host)
	var swing := _make_swing(host)
	var player := _make_mock_player(host)

	var mounted_events: Array = []
	swing.player_mounted.connect(func(p: Node3D) -> void: mounted_events.append(p))

	var ok := swing.mount_player(player)
	_assert(ok and swing.is_mounted(), "mount_player succeeds and marks swing mounted")
	_assert(mounted_events.size() == 1 and mounted_events[0] == player, "player_mounted signal emitted with player")
	_assert(player.collision_layer == 0 and player.collision_mask == 0, "Mounted player collision cleared to prevent seat jitter")
	_assert(not player.is_physics_processing(), "Mounted CharacterBody3D physics paused cleanly")
	_assert(not bool(swing.get_interactable().get("enabled")), "Interactable disabled while player is seated")

	# Simulate 6.5 seconds of rhythmic in-phase W/S pumping at 60 Hz.
	var dt := 1.0 / 60.0
	var peak_early_deg := 0.0
	var peak_late_deg := 0.0
	var any_nan := false
	var passed_horizontal := false

	for step in range(390):
		var omega := swing.get_angular_velocity()
		var angle := swing.get_swing_angle_rad()
		var pump_u := 1.0
		if absf(omega) >= 0.05:
			pump_u = 1.0 if omega > 0.0 else -1.0
		elif absf(angle) >= 0.05:
			pump_u = -signf(angle)

		swing.step_pendulum(dt, pump_u)

		var deg := absf(swing.get_swing_angle_deg())
		if is_nan(deg) or is_inf(deg) or is_nan(swing.get_angular_velocity()):
			any_nan = true
		if deg > 90.0:
			passed_horizontal = true
		if step < 90:
			peak_early_deg = maxf(peak_early_deg, deg)
		elif step >= 240:
			peak_late_deg = maxf(peak_late_deg, deg)

	_assert(not any_nan, "Pendulum solver stays finite (zero NaN/Inf)")
	_assert(passed_horizontal, "Rhythmic drive can pass horizontal")
	_assert(
		peak_late_deg > peak_early_deg + 15.0 and peak_late_deg >= 38.0,
		"Rhythmic W/S pumping builds strong amplitude",
		"early=%.1f deg -> late=%.1f deg" % [peak_early_deg, peak_late_deg]
	)

	var seat_pos := swing.get_seat_world_position()
	var dist_to_seat := player.global_position.distance_to(seat_pos)
	_assert(dist_to_seat < 0.12, "Mounted player position tracks seat accurately", "offset=%.3fm" % dist_to_seat)

	swing.dismount_and_launch()
	player.queue_free()
	swing.queue_free()


func _test_dismount_and_tangential_launch(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_mock_player(host)

	var dismount_vels: Array[Vector3] = []
	swing.player_dismounted.connect(func(_p: Node3D, vel: Vector3) -> void: dismount_vels.append(vel))

	swing.mount_player(player)

	# Pump until strong forward upswing (theta > 25 deg and moving forward omega > 0.8 rad/s).
	var dt := 1.0 / 60.0
	var ready_to_launch := false
	for _step in range(420):
		var omega := swing.get_angular_velocity()
		var pump_u := 1.0 if omega >= 0.0 else -1.0
		swing.step_pendulum(dt, pump_u)
		if swing.get_swing_angle_deg() > 26.0 and swing.get_angular_velocity() > 0.8:
			ready_to_launch = true
			break

	_assert(ready_to_launch, "Reached forward upswing launch window", "angle=%.1f deg, omega=%.2f rad/s" % [swing.get_swing_angle_deg(), swing.get_angular_velocity()])

	var launch_vel := swing.dismount_and_launch()
	_assert(not swing.is_mounted(), "dismount_and_launch releases mounted player")
	_assert(dismount_vels.size() == 1 and dismount_vels[0].is_equal_approx(launch_vel), "player_dismounted signal emitted with exact launch_vel")
	_assert(launch_vel.z < -2.5 and launch_vel.y > 2.0, "Forward upswing launch has strong -Z forward & +Y upward velocity", "vel=%s" % str(launch_vel))
	_assert(player.velocity.is_equal_approx(launch_vel), "CharacterBody3D player receives launch velocity")
	_assert(player.collision_layer == 2 and player.collision_mask == 5, "Player collision layers restored on dismount")
	_assert(player.is_physics_processing(), "Player physics processing restored on dismount")
	_assert(bool(swing.get_interactable().get("enabled")), "Interactable re-enabled after dismount")

	player.queue_free()
	swing.queue_free()


func _test_empty_swing_external_impacts(host: Node3D) -> void:
	var swing := _make_swing(host)

	var impact_events: Array[float] = []
	swing.swing_impacted.connect(func(_col: Node, d_omega: float) -> void: impact_events.append(d_omega))

	# 4A. Direct impulse API (e.g., thrown 4kg 40x40 ball at 6 m/s forward -> -24 kg*m/s along Z).
	var d_omega := swing.apply_external_impulse(Vector3(0.0, 0.0, -24.0))
	_assert(d_omega > 0.8, "apply_external_impulse injects positive forward angular velocity", "d_omega=%.2f rad/s" % d_omega)

	var dt := 1.0 / 60.0
	var peak_after_hit := 0.0
	for _i in range(90):
		swing.step_pendulum(dt, 0.0)
		peak_after_hit = maxf(peak_after_hit, absf(swing.get_swing_angle_deg()))
	_assert(peak_after_hit > 12.0, "Empty swing arcs visibly after impulse", "peak=%.1f deg" % peak_after_hit)

	# Let it damp for 8 seconds and confirm amplitude decays smoothly.
	var late_peak := 0.0
	for _i in range(480):
		swing.step_pendulum(dt, 0.0)
	for _i in range(90):
		swing.step_pendulum(dt, 0.0)
		late_peak = maxf(late_peak, absf(swing.get_swing_angle_deg()))
	_assert(late_peak < peak_after_hit * 0.55, "Viscous damping decays free swing smoothly", "peak=%.1f -> late=%.1f deg" % [peak_after_hit, late_peak])

	# 4B. RigidBody3D 40x40 ball/crate impact via ImpactArea handler.
	swing.reset_swing()
	var ball_rb := RigidBody3D.new()
	ball_rb.name = "MockBall40"
	ball_rb.mass = 4.0
	ball_rb.linear_velocity = Vector3(0.0, 0.0, -5.5)
	host.add_child(ball_rb)

	swing._handle_body_impact(ball_rb)
	_assert(impact_events.size() == 1 and impact_events[0] > 0.5, "40x40 RigidBody3D impact triggers swing_impacted & injects omega", "d_omega=%.2f rad/s" % (impact_events[0] if impact_events.size() > 0 else 0.0))

	# 4C. Walking player brushing past empty swing (moving backward +Z).
	swing.reset_swing()
	var walker := _make_mock_player(host)
	walker.velocity = Vector3(0.0, 0.0, 2.8)
	swing._handle_body_impact(walker)
	_assert(swing.get_angular_velocity() < -0.5, "Walking player nudge pushes empty swing backward", "omega=%.2f rad/s" % swing.get_angular_velocity())

	ball_rb.queue_free()
	walker.queue_free()
	swing.queue_free()


func _test_lifecycle_cleanup_while_mounted(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_mock_player(host)

	swing.mount_player(player)
	_assert(player.collision_layer == 0 and not player.is_physics_processing(), "Precondition: mounted player state captured")

	# Removing swing from tree while mounted must restore player state safely in _exit_tree().
	host.remove_child(swing)
	_assert(player.collision_layer == 2 and player.collision_mask == 5, "_exit_tree restores player collision layers")
	_assert(player.is_physics_processing(), "_exit_tree restores player physics processing")

	swing.free()
	player.queue_free()


func _test_oblique_impact_lateral_sway(host: Node3D) -> void:
	var swing := _make_swing(host)

	# 6A. Oblique direct impulse injects both main (+theta) and lateral (+phi) angular velocities.
	var d_omega := swing.apply_external_impulse(Vector3(18.0, 0.0, -20.0))
	var lat_omega := swing.get_lateral_angular_velocity()
	_assert(d_omega > 0.7 and lat_omega > 0.4, "Oblique impulse injects main & lateral angular velocity", "main=%.2f, lat=%.2f rad/s" % [d_omega, lat_omega])

	var dt := 1.0 / 60.0
	var peak_lat_deg := 0.0
	for _i in range(60):
		swing.step_pendulum(dt, 0.0)
		peak_lat_deg = maxf(peak_lat_deg, absf(swing.get_lateral_angle_deg()))
	_assert(peak_lat_deg > 3.0 and peak_lat_deg <= swing.max_lateral_angle_deg + 0.01, "Lateral sway arcs visibly within clamp", "peak_lat=%.2f deg" % peak_lat_deg)

	# Strong lateral damping decays lateral sway rapidly (~2.5s).
	for _i in range(150):
		swing.step_pendulum(dt, 0.0)
	var decayed_lat_deg := absf(swing.get_lateral_angle_deg())
	_assert(decayed_lat_deg < peak_lat_deg * 0.25, "Strong lateral damping settles Z-axis sway quickly", "peak=%.2f -> decayed=%.2f deg" % [peak_lat_deg, decayed_lat_deg])

	# 6B. Oblique thrown 40x40 RigidBody3D (-X, -Z) triggers both main forward & negative lateral sway.
	swing.reset_swing()
	var oblique_ball := RigidBody3D.new()
	oblique_ball.name = "ObliqueBall40"
	oblique_ball.mass = 4.0
	oblique_ball.linear_velocity = Vector3(-4.5, 0.0, -4.5)
	host.add_child(oblique_ball)

	swing._handle_body_impact(oblique_ball)
	_assert(
		swing.get_angular_velocity() > 0.5 and swing.get_lateral_angular_velocity() < -0.3,
		"Oblique 40x40 RigidBody3D hit couples both main & lateral axes",
		"main=%.2f, lat=%.2f rad/s" % [swing.get_angular_velocity(), swing.get_lateral_angular_velocity()]
	)

	# 6C. Extreme lateral impulse stays strictly clamped within +-14 deg without corrupting main pendulum.
	swing.reset_swing()
	swing.apply_external_impulse(Vector3(240.0, 0.0, 0.0))
	var max_seen_lat := 0.0
	var finite_ok := true
	for _i in range(90):
		swing.step_pendulum(dt, 0.0)
		var ldeg := absf(swing.get_lateral_angle_deg())
		if is_nan(ldeg) or is_inf(ldeg) or is_nan(swing.get_swing_angle_deg()):
			finite_ok = false
		max_seen_lat = maxf(max_seen_lat, ldeg)
	_assert(finite_ok and max_seen_lat <= swing.max_lateral_angle_deg + 0.01, "Extreme lateral hit strictly clamped to +-14 deg", "max_lat=%.2f deg" % max_seen_lat)
	_assert(absf(swing.get_swing_angle_deg()) < 0.1, "Pure lateral hit leaves main pendulum undisturbed")

	oblique_ball.queue_free()
	swing.queue_free()


func _test_creak_audio_and_shackle_pulse(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_mock_player(host)

	# 7A. Empty at rest: silent creak, zero pump window, shackle emission off.
	var rest_audio: Dictionary = swing.get_creak_audio_params()
	var shackle_mat: StandardMaterial3D = swing.get_shackle_material()
	_assert(float(rest_audio["creak_volume_linear"]) < 0.01, "Rest creak volume is silent")
	_assert(is_equal_approx(float(rest_audio["pump_window_strength"]), 0.0), "Empty swing pump_window_strength == 0")
	_assert(shackle_mat != null and not shackle_mat.emission_enabled, "Brass shackle emission disabled at rest")

	# 7B. Mounted & pumping through bottom of arc: creak audio scales & subtle warm brass pulse activates.
	swing.mount_player(player)
	var dt := 1.0 / 60.0
	var peak_creak_linear := 0.0
	var peak_pitch := 0.0
	var peak_window := 0.0
	var peak_pulse := 0.0
	var saw_emission_on := false
	var max_emission_energy := 0.0

	for _step in range(180):
		var omega := swing.get_angular_velocity()
		var pump_u := 1.0 if omega >= 0.0 else -1.0
		swing.step_pendulum(dt, pump_u)
		var audio: Dictionary = swing.get_creak_audio_params()
		peak_creak_linear = maxf(peak_creak_linear, float(audio["creak_volume_linear"]))
		peak_pitch = maxf(peak_pitch, float(audio["creak_pitch_scale"]))
		peak_window = maxf(peak_window, float(audio["pump_window_strength"]))
		peak_pulse = maxf(peak_pulse, swing.get_shackle_pulse_level())
		if shackle_mat != null and shackle_mat.emission_enabled:
			saw_emission_on = true
			max_emission_energy = maxf(max_emission_energy, shackle_mat.emission_energy_multiplier)

	_assert(peak_creak_linear > 0.35 and peak_pitch > 0.95, "Active swinging scales creak volume & pitch", "vol=%.2f, pitch=%.2f" % [peak_creak_linear, peak_pitch])
	_assert(peak_window > 0.65 and peak_pulse > 0.50, "Optimal pump window drives rhythm strength & shackle pulse", "window=%.2f, pulse=%.2f" % [peak_window, peak_pulse])
	_assert(saw_emission_on and max_emission_energy <= 0.45, "Shackle warm-brass emission pulse stays subtle", "max_energy=%.3f" % max_emission_energy)

	# 7C. After dismount, shackle pulse smoothly decays back to 0 and disables emission.
	swing.dismount_and_launch()
	for _step in range(45):
		swing.step_pendulum(dt, 0.0)
	_assert(is_equal_approx(swing.get_shackle_pulse_level(), 0.0) and not shackle_mat.emission_enabled, "Shackle pulse decays to zero after dismount")

	player.queue_free()
	swing.queue_free()


func _test_round3_lifecycle_and_world_rotation(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_mock_player(host)

	# 8A. External player deletion while mounted cleanly resets swing state & interactable.
	swing.mount_player(player)
	_assert(swing.is_mounted(), "Round 3: player mounted before external deletion")
	player.free()
	swing._sanitize_mounted_player()
	_assert(not swing.is_mounted() and bool(swing.get_interactable().get("enabled")), "Round 3: external player free() safely clears mount & re-enables interactable")

	# 8B. Rapid @tool-style parametric edits leave zero leaked child nodes.
	for i in range(5):
		swing.frame_height = 3.0 + float(i) * 0.2
		swing.rope_length = 2.0 + float(i) * 0.1
		swing.seat_width = 0.56 + float(i) * 0.04
		swing.suspension_style = "chain" if (i % 2 == 0) else "rope"
	var gen_count := 0
	for child in swing.get_children():
		if child.has_meta(&"swing_generated"):
			gen_count += 1
	_assert(gen_count == 2, "Round 3: repeated parametric rebuilds keep exactly 2 generated subtrees", "count=%d" % gen_count)

	# 8C. World rotation (+90 deg Y) rotates forward launch velocity cleanly into world -X.
	swing.reset_swing()
	swing.rotation = Vector3(0.0, deg_to_rad(90.0), 0.0)
	var p2 := _make_mock_player(host)
	swing.mount_player(p2)
	swing.apply_angular_impulse(2.2)
	for _i in range(25):
		swing.step_pendulum(1.0 / 60.0, 1.0)
	var rot_launch := swing.compute_launch_velocity()
	_assert(rot_launch.x < -2.0 and absf(rot_launch.z) < 0.15 and rot_launch.y > 2.0, "Round 3: +90 deg rotated swing launches cleanly along world -X", "vel=%s" % str(rot_launch))

	# Rapid double dismount returns Vector3.ZERO atomically, and cooldown blocks immediate remount.
	var first_vel := swing.dismount_and_launch()
	var second_vel := swing.dismount_and_launch()
	var remount_blocked := not swing.mount_player(p2)
	_assert(first_vel.length() > 1.0 and second_vel == Vector3.ZERO and remount_blocked, "Round 3: dismount/remount state machine is atomic")

	p2.queue_free()
	swing.queue_free()


func _test_round4_sweet_spot_recoil_and_mass_impacts(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_mock_player(host)
	swing.mount_player(player)

	# 9A. Pump into pre-apex sweet-spot launch window & verify launch bonus + backward seat recoil.
	var dt := 1.0 / 60.0
	var entered_sweet_spot := false
	for _i in range(360):
		var omega := swing.get_angular_velocity()
		swing.step_pendulum(dt, 1.0 if omega >= 0.0 else -1.0)
		if swing.is_in_sweet_spot_launch_window() and swing.get_swing_angle_deg() > 42.0:
			entered_sweet_spot = true
			break
	_assert(entered_sweet_spot, "Round 4: reached pre-apex sweet-spot launch window", "angle=%.1f deg, omega=%.2f" % [swing.get_swing_angle_deg(), swing.get_angular_velocity()])

	var omega_before := swing.get_angular_velocity()
	var sweet_vel := swing.dismount_and_launch()
	var omega_after := swing.get_angular_velocity()
	_assert(sweet_vel.z < -3.5 and sweet_vel.y > 3.2, "Round 4: sweet-spot launch gives strong forward & upward arc", "vel=%s" % str(sweet_vel))
	_assert(omega_after < omega_before - 0.8, "Round 4: forward launch kicks empty seat backward via conservation recoil", "omega %.2f -> %.2f" % [omega_before, omega_after])

	# 9B. Mass-differentiated impact (4kg ball vs 8kg crate) & hyper-velocity tanh anti-blowup saturation.
	swing.reset_swing()
	var ball4 := RigidBody3D.new()
	ball4.mass = 4.0
	ball4.linear_velocity = Vector3(0.0, 0.0, -5.0)
	host.add_child(ball4)
	swing._handle_body_impact(ball4)
	var omega_ball := swing.get_angular_velocity()

	swing.reset_swing()
	var crate8 := RigidBody3D.new()
	crate8.mass = 8.0
	crate8.linear_velocity = Vector3(0.0, 0.0, -5.0)
	host.add_child(crate8)
	swing._handle_body_impact(crate8)
	var omega_crate := swing.get_angular_velocity()

	_assert(omega_ball > 0.9 and omega_crate > omega_ball, "Round 4: 4kg ball crisp kick & 8kg crate heavier push", "ball4=%.2f, crate8=%.2f rad/s" % [omega_ball, omega_crate])

	swing.reset_swing()
	var hyper_ball := RigidBody3D.new()
	hyper_ball.mass = 20.0
	hyper_ball.linear_velocity = Vector3(0.0, 0.0, -120.0)
	host.add_child(hyper_ball)
	swing._handle_body_impact(hyper_ball)
	_assert(swing.get_angular_velocity() <= 3.81 and swing.get_angular_velocity() > 3.0, "Round 4: hyper-velocity 120 m/s projectile saturates safely via tanh", "omega=%.2f rad/s" % swing.get_angular_velocity())

	ball4.queue_free()
	crate8.queue_free()
	hyper_ball.queue_free()
	player.queue_free()
	swing.queue_free()


func _test_round5_sleep_wake_lifecycle(host: Node3D) -> void:
	var swing := _make_swing(host)
	_assert(swing.is_swing_sleeping(), "Round 5: empty stationary swing enters low-overhead sleep state")

	swing.apply_external_impulse(Vector3(0.0, 0.0, -12.0))
	_assert(not swing.is_swing_sleeping(), "Round 5: external impulse wakes swing immediately")

	swing.reset_swing()
	_assert(swing.is_swing_sleeping(), "Round 5: settled swing returns to sleep state")

	var player := _make_mock_player(host)
	swing.mount_player(player)
	_assert(not swing.is_swing_sleeping(), "Round 5: mounting player wakes swing immediately")

	swing.dismount_and_launch()
	player.queue_free()
	swing.queue_free()


func _test_round6_cross_prop_and_telemetry(host: Node3D) -> void:
	var swing := _make_swing(host)

	# 10A. Prop kind protocol.
	_assert(swing.get_prop_kind() == &"swing", "Round 6: get_prop_kind() returns &'swing'")

	# 10B. Cross-prop on_thrown_prop_impact (8kg crate hit off-center on empty seat).
	var impact_events: Array[float] = []
	swing.swing_impacted.connect(func(_c: Node, dw: float) -> void: impact_events.append(dw))
	var thrower := _make_mock_player(host)
	var crate := RigidBody3D.new()
	crate.name = "ThrownCrate40"
	crate.mass = 8.0
	host.add_child(crate)

	var off_center_pt := swing.get_seat_world_position() + Vector3(0.24, 0.0, 0.0)
	swing.on_thrown_prop_impact(thrower, crate, Vector3(0.0, 0.0, -5.5), off_center_pt, 8.0)
	_assert(impact_events.size() == 1, "Round 6: on_thrown_prop_impact emits swing_impacted")
	_assert(
		swing.get_angular_velocity() > 1.0 and absf(swing.get_lateral_angular_velocity()) > 0.08,
		"Round 6: off-center thrown prop injects main swing omega & lateral lever sway",
		"omega=%.2f, lat=%.2f" % [swing.get_angular_velocity(), swing.get_lateral_angular_velocity()]
	)

	# 10C. Zero-alloc reused telemetry dictionary + expected keys.
	var t1: Dictionary = swing.get_interaction_telemetry()
	var t2: Dictionary = swing.get_interaction_telemetry()
	_assert(is_same(t1, t2), "Round 6: get_interaction_telemetry() reuses same Dictionary (zero-alloc)")
	_assert(
		t1["kind"] == &"swing" and bool(t1["active"]) and float(t1["speed"]) > 0.5
		and t1.has("intensity") and t1.has("audio") and t1.has("haptic_impulse") and t1.has("at_launch_sweet_spot"),
		"Round 6: telemetry contains all required unified protocol fields"
	)
	_assert(is_same(t1["audio"], swing.get_creak_audio_params()), "Round 6: telemetry audio reuses zero-alloc creak dict")

	# 10D. ShoulderPlayer3D duck-typed rider hooks (apply_rider_input & request_rider_dismount).
	swing.reset_swing()
	var rider := _make_mock_player(host)
	var stranger := _make_mock_player(host)
	swing.mount_player(rider)
	var dt := 1.0 / 60.0
	for _i in range(45):
		swing.apply_rider_input(Vector2(0.0, -1.0), false, true, dt)
		swing.step_pendulum(dt)
	_assert(swing.get_swing_angle_deg() > 8.0, "Round 6: apply_rider_input pumps swing forward with sprint boost", "angle=%.1f deg" % swing.get_swing_angle_deg())

	var wrong_vel := swing.request_rider_dismount(stranger)
	_assert(wrong_vel == Vector3.ZERO and swing.is_mounted(), "Round 6: request_rider_dismount ignores non-mounted player")
	var launch_vel := swing.request_rider_dismount(rider, false)
	_assert(not swing.is_mounted() and launch_vel.length() > 1.5, "Round 6: request_rider_dismount releases rider with launch velocity", "vel=%s" % str(launch_vel))

	crate.queue_free()
	thrower.queue_free()
	rider.queue_free()
	stranger.queue_free()
	swing.queue_free()


func _test_round7_juice_sweet_spot_and_dip(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_mock_player(host)
	var dt := 1.0 / 60.0

	# 11A. Seat-landing micro-dip visual damping on mount.
	swing.mount_player(player)
	var peak_dip := 0.0
	for _i in range(8):
		swing.step_pendulum(dt, 0.0)
		peak_dip = maxf(peak_dip, swing.get_seat_dip_offset())
	for _i in range(60):
		swing.step_pendulum(dt, 0.0)
	var settled_dip := absf(swing.get_seat_dip_offset())
	_assert(peak_dip > 0.008 and settled_dip < 0.005, "Round 7: mount triggers seat micro-dip that damps smoothly", "peak=%.4fm -> settled=%.4fm" % [peak_dip, settled_dip])

	# 11B. Apex sweet-spot diegetic flag, brass shackle tension glint & rope tautness stretch.
	var saw_sweet_telemetry := false
	var saw_sweet_audio := false
	var peak_tautness := 0.0
	var sweet_shackle_energy := 0.0
	var shackle_mat: StandardMaterial3D = swing.get_shackle_material()
	for _i in range(380):
		var omega := swing.get_angular_velocity()
		swing.step_pendulum(dt, 1.0 if omega >= 0.0 else -1.0)
		peak_tautness = maxf(peak_tautness, swing.get_rope_tautness_stretch())
		if swing.is_in_sweet_spot_launch_window():
			var telem: Dictionary = swing.get_interaction_telemetry()
			var aud: Dictionary = swing.get_creak_audio_params()
			if bool(telem["at_launch_sweet_spot"]):
				saw_sweet_telemetry = true
			if bool(aud["at_launch_sweet_spot"]):
				saw_sweet_audio = true
			if shackle_mat != null and shackle_mat.emission_enabled:
				sweet_shackle_energy = maxf(sweet_shackle_energy, shackle_mat.emission_energy_multiplier)

	_assert(saw_sweet_telemetry and saw_sweet_audio, "Round 7: apex sweet-spot flag surfaced in telemetry & audio")
	_assert(sweet_shackle_energy > 0.30, "Round 7: brass shackle emits sweet-spot tension glint", "energy=%.3f" % sweet_shackle_energy)
	_assert(peak_tautness > 0.001, "Round 7: high-speed bottom arc produces subtle rope tautness stretch", "stretch=%.4fm" % peak_tautness)

	swing.dismount_and_launch()
	player.queue_free()
	swing.queue_free()


func _test_round8_input_ergonomics_and_debounce(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_mock_player(host)
	var dt := 1.0 / 60.0

	# 12A. Mount-frame input debounce prevents accidental immediate jump/dismount.
	swing.mount_player(player)
	swing.apply_rider_input(Vector2.ZERO, true, false, dt)
	_assert(swing.is_mounted(), "Round 8: mount-frame debounce blocks immediate Space dismount")
	for _i in range(15):
		swing.apply_rider_input(Vector2(0.0, -1.0), false, false, dt)
	swing.apply_rider_input(Vector2.ZERO, true, false, dt)
	_assert(not swing.is_mounted(), "Round 8: Space dismount succeeds cleanly once debounce elapses")

	# 12B. Apex forgiveness coast window (holding W slightly past forward apex does not counter-brake).
	swing.reset_swing()
	var swing_coast := _make_swing(host)
	var player_coast := _make_mock_player(host)
	swing.mount_player(player)
	swing_coast.mount_player(player_coast)
	for _i in range(260):
		var omega := swing.get_angular_velocity()
		var u := 1.0 if omega >= 0.0 else -1.0
		swing.step_pendulum(dt, u)
		swing_coast.step_pendulum(dt, u)
		if swing.get_swing_angle_deg() > 30.0 and omega > 0.6:
			break
	# Let both swings cross forward apex into slight backward return (theta > 20 deg, -0.45 < omega < -0.05).
	var reached_post_apex := false
	for _i in range(60):
		swing.step_pendulum(dt, 0.0)
		swing_coast.step_pendulum(dt, 0.0)
		var om := swing.get_angular_velocity()
		if swing.get_swing_angle_rad() > 0.35 and om < -0.05 and om > -0.45:
			reached_post_apex = true
			break
	_assert(reached_post_apex, "Round 8: reached post-apex forgiveness test state")
	swing.step_pendulum(dt, 1.0)
	swing_coast.step_pendulum(dt, 0.0)
	_assert(
		absf(swing.get_angular_velocity() - swing_coast.get_angular_velocity()) < 0.001,
		"Round 8: holding W past apex coasts instead of counter-braking",
		"hold_omega=%.4f, coast_omega=%.4f" % [swing.get_angular_velocity(), swing_coast.get_angular_velocity()]
	)
	swing_coast.dismount_and_launch()
	player_coast.queue_free()
	swing_coast.queue_free()

	# 12C. Gentle [E] dismount vs. [Space] tangential launch distinction.
	for _i in range(180):
		var omega := swing.get_angular_velocity()
		swing.step_pendulum(dt, 1.0 if omega >= 0.0 else -1.0)
		if swing.get_swing_angle_deg() > 26.0 and swing.get_angular_velocity() > 0.8:
			break
	var space_preview := swing.compute_launch_velocity()
	var gentle_vel := swing.request_rider_dismount(player, true)
	_assert(
		not swing.is_mounted() and gentle_vel.length() < space_preview.length() * 0.5,
		"Round 8: gentle [E] dismount is much calmer than [Space] launch",
		"gentle=%.2f vs launch=%.2f m/s" % [gentle_vel.length(), space_preview.length()]
	)
	_assert(player.collision_layer == 2 and player.is_physics_processing(), "Round 8: gentle dismount restores player collision & physics")

	player.queue_free()
	swing.queue_free()


func _test_round9_adversarial_stress(host: Node3D) -> void:
	var swing := _make_swing(host)
	var thrower := _make_mock_player(host)
	var prop := RigidBody3D.new()
	prop.name = "AdversarialProp"
	host.add_child(prop)

	# 13A. Adversarial on_thrown_prop_impact inputs: NAN/INF velocity, negative/zero/NAN mass, NAN point, >100 m/s speed.
	var seat_pos := swing.get_seat_world_position()
	swing.on_thrown_prop_impact(thrower, prop, Vector3(NAN, 0.0, -5.0), seat_pos, 4.0)
	swing.on_thrown_prop_impact(thrower, prop, Vector3(0.0, 0.0, -INF), seat_pos, 4.0)
	swing.on_thrown_prop_impact(thrower, prop, Vector3(0.0, 0.0, -8.0), seat_pos, -4.0)
	swing.on_thrown_prop_impact(thrower, prop, Vector3(0.0, 0.0, -8.0), seat_pos, 0.0)
	swing.on_thrown_prop_impact(thrower, prop, Vector3(0.0, 0.0, -8.0), seat_pos, NAN)
	_assert(
		is_equal_approx(swing.get_angular_velocity(), 0.0) and is_equal_approx(swing.get_lateral_angular_velocity(), 0.0),
		"Round 9: NAN/INF velocity & non-positive/NAN mass impacts safely ignored"
	)

	# Valid velocity with NAN impact_point falls back to seat center (zero lever NaN).
	swing.on_thrown_prop_impact(thrower, prop, Vector3(0.0, 0.0, -5.0), Vector3(NAN, NAN, NAN), 4.0)
	_assert(
		not is_nan(swing.get_angular_velocity()) and not is_nan(swing.get_lateral_angular_velocity()) and swing.get_angular_velocity() > 0.5,
		"Round 9: NAN impact_point safely falls back to seat center"
	)

	# Extreme >100 m/s impact velocity caps & saturates cleanly without NaN/Inf.
	swing.reset_swing()
	swing.on_thrown_prop_impact(thrower, prop, Vector3(250.0, 0.0, -500.0), seat_pos + Vector3(0.25, 0.0, 0.0), 10.0)
	_assert(
		not is_nan(swing.get_angular_velocity()) and not is_inf(swing.get_angular_velocity())
		and absf(swing.get_angular_velocity()) <= 3.81 and absf(swing.get_lateral_angular_velocity()) <= 3.61,
		"Round 9: >100 m/s extreme thrown impact stays finite & bounded",
		"omega=%.2f, lat=%.2f" % [swing.get_angular_velocity(), swing.get_lateral_angular_velocity()]
	)

	# 13B. Hostile deltas (<= 0, NAN, INF, 1.0s lag spike) in step_pendulum & apply_rider_input.
	swing.reset_swing()
	var rider := _make_mock_player(host)
	swing.mount_player(rider)
	swing.step_pendulum(0.0, 1.0)
	swing.step_pendulum(-0.1, 1.0)
	swing.step_pendulum(NAN, 1.0)
	swing.step_pendulum(INF, 1.0)
	swing.apply_rider_input(Vector2(NAN, -INF), false, true, -0.5)
	swing.apply_rider_input(Vector2(0.0, -1.0), true, false, 1.0)
	_assert(swing.is_mounted(), "Round 9: 1.0s lag spike in apply_rider_input clamps dt and preserves mount debounce")
	swing.step_pendulum(1.0, 1.0)
	_assert(
		not is_nan(swing.get_swing_angle_rad()) and not is_inf(swing.get_swing_angle_rad())
		and absf(swing.get_swing_angle_deg()) <= 180.0,
		"Round 9: 1.0s lag spike in step_pendulum stays finite & clamped",
		"angle=%.2f deg" % swing.get_swing_angle_deg()
	)

	# 13C. Same-frame rapid mount/dismount spam stays atomic with zero duplicate signals.
	swing.reset_swing()
	var spam_rider := _make_mock_player(host)
	var mount_hits: Array[int] = []
	var dismount_hits: Array[int] = []
	swing.player_mounted.connect(func(_p: Node3D) -> void: mount_hits.append(1))
	swing.player_dismounted.connect(func(_p: Node3D, _v: Vector3) -> void: dismount_hits.append(1))
	swing.dismount_and_launch() # clear previous rider
	swing.reset_swing()
	mount_hits.clear()
	dismount_hits.clear()

	for _i in range(10):
		swing.mount_player(spam_rider)
		swing.dismount_and_launch()
		swing.dismount_gentle()
		swing.mount_player(spam_rider)
		swing.request_rider_dismount(spam_rider, false)
	_assert(
		mount_hits.size() == 1 and dismount_hits.size() == 1 and not swing.is_mounted(),
		"Round 9: same-frame mount/dismount spam fires exactly 1 mount & 1 dismount",
		"mounts=%d, dismounts=%d" % [mount_hits.size(), dismount_hits.size()]
	)
	_assert(spam_rider.collision_layer == 2 and spam_rider.is_physics_processing(), "Round 9: player state intact after mount/dismount spam")

	# 13D. Rider queue_free() mid-swing cleanly detaches & re-enables interactable on next step.
	swing.reset_swing()
	var dying_rider := _make_mock_player(host)
	swing.mount_player(dying_rider)
	var dt := 1.0 / 60.0
	for _i in range(40):
		swing.step_pendulum(dt, 1.0)
	dying_rider.queue_free()
	swing.step_pendulum(dt, 1.0)
	swing.apply_rider_input(Vector2(0.0, -1.0), true, false, dt)
	_assert(
		not swing.is_mounted() and swing.get_mounted_player() == null and bool(swing.get_interactable().get("enabled")),
		"Round 9: rider queue_free() mid-swing cleanly releases & re-enables interactable"
	)
	_assert(
		not is_nan(swing.get_swing_angle_rad()) and not is_nan(swing.get_angular_velocity()),
		"Round 9: pendulum continues finitely after rider queue_free()"
	)

	# 13E. Verify co-located Swing.tscn & playable F6 test_swing.tscn load and instantiate cleanly.
	var swing_packed := ResourceLoader.load("res://interactables/props/swing/Swing.tscn") as PackedScene
	var swing_inst := swing_packed.instantiate() if swing_packed != null else null
	_assert(swing_packed != null and swing_inst != null and swing_inst is SwingPropScript, "Scene check: Swing.tscn loads & instantiates as SwingProp")
	if swing_inst != null:
		swing_inst.free()

	var test_scene_packed := ResourceLoader.load("res://interactables/props/swing/test_swing.tscn") as PackedScene
	var test_scene_inst := test_scene_packed.instantiate() if test_scene_packed != null else null
	_assert(
		test_scene_packed != null and test_scene_inst != null and test_scene_inst.has_node("Swing") and test_scene_inst.has_node("Player"),
		"Scene check: test_swing.tscn loads & instantiates with Swing + Player"
	)
	if test_scene_inst != null:
		test_scene_inst.free()

	prop.queue_free()
	thrower.queue_free()
	rider.queue_free()
	spam_rider.queue_free()
	swing.queue_free()


func _test_giant_swing(host: Node3D) -> void:
	var swing := _make_swing(host)
	swing.frame_height = 21.2
	swing.rope_length = 20.0
	swing.pump_accel = 2.3
	var rider := _make_mock_player(host)
	swing.mount_player(rider)
	var dt := 1.0 / 60.0
	var loop_frame := -1
	var slow_peak := 0.0
	for step in 5400:
		var angle := swing.get_swing_angle_rad()
		var direction := signf(swing.get_angular_velocity())
		if absf(swing.get_angular_velocity()) < 0.03 and absf(angle) > 0.1:
			direction = -signf(angle)
		swing.apply_rider_input(Vector2(0, -direction if direction else -1.0), false, false, dt)
		swing.step_pendulum(dt)
		if step < 480:
			slow_peak = maxf(slow_peak, absf(angle))
		if absf(swing.get_swing_angle_rad() - angle) > PI:
			loop_frame = step
			break
	_assert(slow_peak < PI / 2 and slow_peak > 0.3, "20m swing builds gradually")
	_assert(loop_frame > 600 and swing.get_seat_world_position().y > 40, "timed pumping carries seat over the top")
	print("Giant swing top after ", loop_frame * dt, " s")
	swing.dismount_gentle()
	rider.queue_free()
	swing.queue_free()
