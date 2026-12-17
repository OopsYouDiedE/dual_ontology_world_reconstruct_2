extends SceneTree
## Headless verification test for Seesaw & SpringMattress Wave 6B-5 game-feel overhaul.

var _checks := 0
var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)
	else:
		print("PASS: %s" % label)


func _wait_frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _run() -> void:
	await _test_seesaw()
	await _test_spring_mattress()
	print("SeesawSpringFeelTest: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_seesaw() -> void:
	print("--- Testing Seesaw ---")
	var scene: Node = load("res://interactables/props/seesaw/test_seesaw.tscn").instantiate()
	root.add_child(scene)
	await _wait_frames(5)

	var seesaw: Seesaw = scene.get_node("Seesaw")
	var ball: RigidBody3D = scene.get_node("Ball")
	var box: RigidBody3D = scene.get_node("Weight")
	var player: ShoulderPlayer3D = scene.get_node("Player")

	_check(seesaw.launch_cue == &"impact_wood", "Seesaw uses wood launch cue")
	_check(seesaw.last_launch_speed == 0.0, "Seesaw starts with zero launch speed")

	# 1. Static load tilt without micro-jitter: ball rests at +1.54m -> negative z tilt
	await _wait_frames(30)
	var static_tilt: float = seesaw._board.rotation.z
	_check(static_tilt < -0.005 and absf(static_tilt) <= deg_to_rad(seesaw.static_max_tilt_deg) + 0.005,
		"Seesaw static load tilts cleanly toward weighted end (rot_z=%.4f)" % static_tilt)

	# 2. Fulcrum deadzone: player standing near x=0.05 produces negligible torque
	ball.global_position = Vector3(5.0, 0.5, 5.0)
	ball.linear_velocity = Vector3.ZERO
	player.global_position = Vector3(0.05, 0.33, 0.0)
	player.velocity = Vector3.ZERO
	await _wait_frames(60)
	_check(absf(seesaw._board.rotation.z) < 0.012,
		"Seesaw fulcrum deadzone eliminates center micro-jitter (rot_z=%.4f)" % seesaw._board.rotation.z)

	# 3. Weight-drop catapult transfer & damped whip tilt
	player.global_position = Vector3(0.0, 0.02, 3.5)
	ball.global_position = Vector3(1.54, 0.53, 0.0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	await _wait_frames(15)
	box.global_position = Vector3(-1.54, 1.75, 0.0)
	box.apply_throw_impulse(Vector3.DOWN * 2.0, Vector3.ZERO, player.get_rid())
	var peak := 0.0
	var max_abs_tilt := 0.0
	for _i in 80:
		await physics_frame
		peak = maxf(peak, ball.global_position.y)
		max_abs_tilt = maxf(max_abs_tilt, absf(seesaw._board.rotation.z))
	_check(peak > 1.15 and peak < 1.80 and seesaw.last_launch_speed <= seesaw.launch_limit,
		"Seesaw catapult transfer preserves CI height contract (peak=%.3f, launch=%.3f)" % [peak, seesaw.last_launch_speed])
	_check(max_abs_tilt > 0.05 and max_abs_tilt <= deg_to_rad(seesaw.whip_max_tilt_deg) + 0.005,
		"Seesaw whip tilt stays within ground-stop limit (max_tilt=%.3f rad)" % max_abs_tilt)

	scene.queue_free()
	await _wait_frames(2)


func _test_spring_mattress() -> void:
	print("--- Testing SpringMattress ---")
	var scene: Node = load("res://interactables/props/spring_mattress/test_spring_mattress.tscn").instantiate()
	root.add_child(scene)
	await _wait_frames(5)

	var bed: SpringMattress = scene.get_node("SpringMattress")
	var player: ShoulderPlayer3D = scene.get_node("Player")
	var ball: RigidBody3D = scene.get_node("Ball")

	_check(bed.launch_cue == &"spring_boing", "SpringMattress uses spring_boing launch cue")
	_check(bed.jump_boost_enabled and bed.late_boost_window > 0.0, "SpringMattress enables forgiving jump-boost window")

	# 1. Passive bounce + visual squash-and-stretch + coil compression (no collision mutation)
	player.global_position = Vector3(0.0, 1.2, -0.4)
	player.velocity = Vector3.ZERO
	var min_scale_y := 1.0
	var min_coil_scale_y := 1.0
	var high := 0.0
	for _i in 90:
		await physics_frame
		min_scale_y = minf(min_scale_y, bed._pad.scale.y)
		min_coil_scale_y = minf(min_coil_scale_y, bed._coils_root.scale.y)
		high = maxf(high, player.global_position.y)
	_check(min_scale_y < 0.94, "SpringMattress cushion squashes on bounce (min_scale_y=%.3f)" % min_scale_y)
	_check(min_coil_scale_y < 0.95, "SpringMattress 48 coils compress in sync (min_coil_y=%.3f)" % min_coil_scale_y)
	_check(bed.chain >= 1 and high > 2.5, "SpringMattress passive bounce launches cleanly (chain=%d, high=%.3f)" % [bed.chain, high])

	# 2. Early jump-buffer boost triggers boosted launch
	player.global_position = Vector3(0.0, 1.4, -0.4)
	player.velocity = Vector3.DOWN * 3.0
	bed.chain = 0
	bed._window = 0.0
	await _wait_frames(8)
	player._input_buf.buffer_action(&"jump", 0.15)
	var boosted_vy := 0.0
	var saw_boosted := false
	for _i in 35:
		await physics_frame
		if bed.last_launch_was_boosted:
			saw_boosted = true
			boosted_vy = maxf(boosted_vy, player.velocity.y)
	_check(saw_boosted and boosted_vy > bed.first_bounce + 0.5,
		"SpringMattress forgiving jump-boost increases launch speed (boosted=%s, vy=%.2f)" % [str(saw_boosted), boosted_vy])

	# 3. Crouched soft absorption: cushion squashes slightly without launching
	player.global_position = Vector3(0.0, 1.2, -0.4)
	player.velocity = Vector3.DOWN * 2.0
	player.set_crouching(true)
	await _wait_frames(46)
	_check(player.is_on_floor() and bed.chain == 0, "SpringMattress crouched soft landing absorbs without bounce")
	player.set_crouching(false)

	# 4. Ball rebound physics check
	player.global_position = Vector3(3.0, 0.02, 3.0)
	player.velocity = Vector3.ZERO
	ball.global_position = Vector3(-0.9, 2.0, -0.4)
	ball.linear_velocity = Vector3.ZERO
	ball.apply_throw_impulse(Vector3.DOWN * 3.5)
	await _wait_frames(38)
	_check(ball.linear_velocity.y > 0.0 and ball.global_position.y > 1.2,
		"SpringMattress rebounds thrown ball cleanly (y=%.2f, vy=%.2f)" % [ball.global_position.y, ball.linear_velocity.y])

	scene.queue_free()
	await _wait_frames(2)
