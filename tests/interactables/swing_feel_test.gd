extends SceneTree
## Wave 6B-3 dedicated game-feel verification suite for SwingProp (interactables/props/swing/Swing.gd).
## Run:
##   godot --headless --path . --script res://tests/interactables/swing_feel_test.gd

const SwingPropScript := preload("res://interactables/props/swing/Swing.gd")

var _passed: int = 0
var _failed: int = 0
var _ran: bool = false


class FeelMockPlayer extends CharacterBody3D:
	var coyote_grants: Array[float] = []
	var fov_kicks: Array[float] = []
	var traumas: Array[float] = []
	var punches: Array[Vector3] = []

	func grant_coyote_grace(duration: float = -1.0) -> void:
		coyote_grants.append(duration)

	func kick_fov(delta_deg: float) -> void:
		fov_kicks.append(delta_deg)

	func add_camera_trauma(amount: float) -> void:
		traumas.append(amount)

	func punch_camera(dir: Vector3, strength: float) -> void:
		punches.append(dir * strength)


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	print("=== SwingProp Wave 6B-3 Game-Feel Verification ===")
	var host := Node3D.new()
	host.name = "SwingFeelTestHost"
	root.add_child(host)

	_test_apex_coyote_window_and_coyote_grace(host)
	_test_high_arc_sweet_spot_and_ballistic_arc(host)
	_test_rhythm_combo_and_deliberate_braking(host)
	_test_anti_snag_exemption_and_mount_hop(host)
	_test_rope_visual_sync_and_camera_feedback(host)

	host.queue_free()
	print("=== Swing Feel Summary: %d passed, %d failed ===" % [_passed, _failed])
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
	swing.name = "FeelSwing"
	swing.auto_read_input = false
	host.add_child(swing)
	return swing


func _make_feel_player(host: Node3D) -> FeelMockPlayer:
	var player := FeelMockPlayer.new()
	player.name = "FeelMockPlayer"
	player.collision_layer = 2
	player.collision_mask = 5
	player.set_physics_process(true)
	host.add_child(player)
	return player


func _test_apex_coyote_window_and_coyote_grace(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_feel_player(host)
	var dt := 1.0 / 60.0
	swing.mount_player(player)

	# Pump up to a strong forward upswing (>45 deg), then release input and let it crest slightly backward.
	for _i in range(240):
		var om := swing.get_angular_velocity()
		swing.step_pendulum(dt, 1.0 if om >= 0.0 else -1.0)
		if swing.get_swing_angle_deg() > 48.0 and om > 0.6:
			break

	var reached_late_apex := false
	for _i in range(100):
		swing.step_pendulum(dt, 0.0)
		if swing.get_angular_velocity() < -0.05 and swing.is_in_apex_coyote_window():
			reached_late_apex = true
			break
	_assert(reached_late_apex, "Apex coyote window stays active just after cresting backward")

	var launch_vel := swing.dismount_and_launch()
	var fwd := swing.get_rider_forward()
	_assert(
		launch_vel.dot(fwd) > 3.5 and launch_vel.y > 2.5,
		"Late post-apex Space launch still propels forward-upward via coyote window",
		"fwd=%.2f, up=%.2f m/s" % [launch_vel.dot(fwd), launch_vel.y]
	)
	_assert(
		player.coyote_grants.size() >= 1 and player.coyote_grants[0] >= 0.14,
		"Dismount calls grant_coyote_grace() on rider",
		"grants=%s" % str(player.coyote_grants)
	)
	_assert(
		player.fov_kicks.size() >= 1 and player.traumas.size() >= 1,
		"Launch dismount emits GameFeelFeedback FOV kick & subtle trauma",
		"fov_kicks=%d, traumas=%d" % [player.fov_kicks.size(), player.traumas.size()]
	)

	player.queue_free()
	swing.queue_free()


func _test_high_arc_sweet_spot_and_ballistic_arc(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_feel_player(host)
	var dt := 1.0 / 60.0
	swing.mount_player(player)

	var saw_high_arc_sweet := false
	for _i in range(420):
		var om := swing.get_angular_velocity()
		swing.step_pendulum(dt, 1.0 if om >= 0.0 else -1.0)
		if swing.get_swing_angle_deg() > 82.0 and swing.get_swing_angle_deg() < 115.0 and om > 0.2:
			if swing.is_in_sweet_spot_launch_window():
				saw_high_arc_sweet = true
				break
	_assert(saw_high_arc_sweet, "High-arc upswing (82..115 deg) preserves sweet-spot bonus instead of collapsing at 68 deg")

	var vel := swing.compute_launch_velocity()
	var fwd_comp := vel.dot(swing.get_rider_forward())
	_assert(
		fwd_comp > 4.5 and vel.y > 3.5,
		"High-arc ballistic shaping gives strong forward carry + upward lift",
		"fwd=%.2f, up=%.2f m/s" % [fwd_comp, vel.y]
	)

	swing.dismount_gentle()
	player.queue_free()
	swing.queue_free()


func _test_rhythm_combo_and_deliberate_braking(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_feel_player(host)
	var dt := 1.0 / 60.0
	swing.mount_player(player)

	var max_combo := 0.0
	for _i in range(280):
		var ang := swing.get_swing_angle_rad()
		var om := swing.get_angular_velocity()
		var dir := signf(om)
		if absf(om) < 0.12 and absf(ang) > 0.14:
			dir = -signf(ang)
		if dir == 0.0:
			dir = 1.0
		swing.step_pendulum(dt, dir)
		max_combo = maxf(max_combo, swing.get_rhythm_combo())
	_assert(max_combo >= 0.30, "Rhythmic W<->S turnaround switching builds rhythm combo", "max_combo=%.2f" % max_combo)

	# Compare deliberate lower-arc braking vs passive coast from same speed near bottom.
	var swing_coast := _make_swing(host)
	var player_coast := _make_feel_player(host)
	swing.reset_swing()
	swing.mount_player(player)
	swing_coast.mount_player(player_coast)
	swing.apply_angular_impulse(2.2)
	swing_coast.apply_angular_impulse(2.2)
	for _i in range(24):
		swing.step_pendulum(dt, -1.0)
		swing_coast.step_pendulum(dt, 0.0)
	_assert(
		swing.get_angular_velocity() < swing_coast.get_angular_velocity() - 0.15,
		"Deliberate opposite key hold in lower arc smoothly brakes swing",
		"braked=%.2f vs coast=%.2f rad/s" % [swing.get_angular_velocity(), swing_coast.get_angular_velocity()]
	)

	swing.dismount_gentle()
	swing_coast.dismount_gentle()
	player.queue_free()
	player_coast.queue_free()
	swing.queue_free()
	swing_coast.queue_free()


func _test_anti_snag_exemption_and_mount_hop(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_feel_player(host)
	var dt := 1.0 / 60.0

	# Place player 1.6m in front of swing so parabolic mount hop-in triggers.
	player.global_position = swing.get_seat_world_position() + Vector3(0.0, 0.0, 1.6)
	var ok := swing.mount_player(player)
	_assert(ok, "Remote mount succeeds from 1.6m away")
	var dist_after_1_frame := player.global_position.distance_to(swing.get_seat_world_position())
	_assert(dist_after_1_frame > 0.5, "Remote mount smoothly interpolates instead of 1-frame teleport", "d0=%.2fm" % dist_after_1_frame)
	for _i in range(20):
		swing.step_pendulum(dt, 0.0)
	var dist_settled := player.global_position.distance_to(swing.get_seat_world_position())
	_assert(dist_settled < 0.15, "Parabolic mount hop-in settles cleanly onto seat", "d_end=%.3fm" % dist_settled)

	# Launch and verify anti-snag collision exemptions are granted then cleanly cleared.
	swing.apply_angular_impulse(1.8)
	swing.step_pendulum(dt, 1.0)
	swing.dismount_and_launch()
	var exempt_list := player.get_collision_exceptions()
	_assert(exempt_list.size() >= 2, "Launch dismount grants temporary seat & frame anti-snag collision exceptions", "count=%d" % exempt_list.size())

	for _i in range(25):
		swing.step_pendulum(dt, 0.0)
	var cleared_list := player.get_collision_exceptions()
	_assert(cleared_list.is_empty(), "Anti-snag collision exceptions expire cleanly after 0.28s", "remaining=%d" % cleared_list.size())

	player.queue_free()
	swing.queue_free()


func _test_rope_visual_sync_and_camera_feedback(host: Node3D) -> void:
	var swing := _make_swing(host)
	var player := _make_feel_player(host)
	var dt := 1.0 / 60.0
	swing.mount_player(player)

	# Step a few frames while seat micro-dip is active and verify bottom ferrule tracks seat.
	for _i in range(4):
		swing.step_pendulum(dt, 1.0)
	var pivot := swing.get_node("PendulumPivot") as Node3D
	var seat := pivot.get_node("SeatRoot") as Node3D
	var ferrule := pivot.get_node("Rope_L_BottomFerrule") as MeshInstance3D
	var expected_ferrule_y := seat.position.y + SwingPropScript.SEAT_THICKNESS * 0.5 + 0.048
	_assert(
		absf(ferrule.position.y - expected_ferrule_y) < 0.002,
		"Rope bottom ferrule stays anchored to seat during micro-dip & tautness stretch",
		"ferrule_y=%.4f vs expected=%.4f" % [ferrule.position.y, expected_ferrule_y]
	)

	# Pump into high-speed sweet spot and verify peak swing FOV pulse & trauma fire.
	var prev_kicks := player.fov_kicks.size()
	for _i in range(300):
		var om := swing.get_angular_velocity()
		swing.step_pendulum(dt, 1.0 if om >= 0.0 else -1.0)
	_assert(
		player.fov_kicks.size() > prev_kicks,
		"High-speed sweet-spot cresting emits dynamic FOV pulse via GameFeelFeedback",
		"kicks=%d" % player.fov_kicks.size()
	)

	swing.dismount_gentle()
	player.queue_free()
	swing.queue_free()
