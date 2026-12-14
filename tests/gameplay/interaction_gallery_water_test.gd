extends "res://tests/gameplay/gallery_fixture.gd"
## Check the jump, contact, rebound and release as one continuous input sequence.
var water: Node
var hud: Control
var entry_forces: Array[float] = []
var surfaces := 0
var launches := 0
var palm_error := 0.0


func _exercise() -> void:
	water = hall.get_node("WaterSeesaw").water
	hud = hall._test_hud
	water.splash.connect(func(_point: Vector3, force: float): entry_forces.append(force))
	water.surfaced.connect(func(_point: Vector3): surfaces += 1)
	water.jet.connect(func(_point: Vector3, _speed: float): launches += 1)
	await _empty_hands()
	await _with_ball()
	await _with_crate()
	finished = true


func _empty_hands() -> void:
	hall._travel(11)
	player.yaw = 0.0
	await wait_frames(14)
	_key(KEY_SPACE)
	await wait_frames(19)
	check(not player.is_diving() and player.global_position.z < 18.35, "no forced dive while looking away")
	hall._travel(11)
	await wait_frames(14)
	await _to_surface()
	check(not player.water_release_ready(), "empty-handed dive does not prime a jet")
	check(entry_forces.size() == 1 and entry_forces[0] > 0.95, "single strong entry")
	var depth := player.global_position.y
	for i in 19:
		await physics_frame
		depth = minf(player.global_position.y, depth)
	check(depth < -1.14 and depth > -1.50, "plunge without bottoming out")
	await wait_frames(13)
	check(player.global_position.y > depth + 0.15 and surfaces == 1, "buoyant rebound")
	await wait_frames(36)
	check(absf(player.camera.fov - player.camera_feel.ots_fov) < 0.5 and not hud._jet_panel.visible, "camera settles without a prompt")
	Input.action_press("move_right")
	await wait_frames(150)
	Input.action_release("move_right")
	await wait_frames(15)
	check(player.is_on_floor() and not water._immersed and player.global_position.x < 5, "step onto bank without jumping")


func _to_surface() -> void:
	var start := player.global_position
	var fov := player.camera.fov
	_key(KEY_SPACE)
	await wait_frames(18)
	check(player.is_diving() and player.global_position.z > start.z + 1.2, "tap Space to push off toward water")
	check(player.facing.rotation.x < -0.16 and player.camera.fov > fov + 1.0, "visible lean and pullback")
	check(not hud._jet_panel.visible and not hall._interface.placement.visible, "no misleading air placement")
	await wait_frames(35)
	check(not player.water_release_ready(), "no early jet before contact")
	for i in 24:
		await physics_frame
		if water._immersed:
			break
	check(water._immersed and not player.is_diving(), "cross the water surface")
	check(player._feedback.trauma > 0.1, "impact feedback")


func _measure_palms() -> void:
	var grip = player._carry_hands
	var skel: Skeleton3D = grip.get_skeleton()
	if not player.is_carrying_two_handed():
		return
	var ball := player.held_two_handed
	for g in grip._grips:
		var palm: Vector3 = skel.global_transform * skel.get_bone_global_pose(g.wrist) * g.contact
		palm_error = maxf(palm_error, absf(palm.distance_to(ball.global_position) - ball.get_radius()))


func _with_ball() -> void:
	hall._travel(11)
	var ball: RigidBody3D = hall.get_node("LiftBall1")
	await wait_frames(15)
	_key(KEY_E)
	await wait_frames(24)
	check(player.held_two_handed == ball, "pick ball on the platform")
	var skel: Skeleton3D = player._carry_hands.get_skeleton()
	skel.skeleton_updated.connect(_measure_palms)
	await _to_surface()
	await wait_frames(12)
	skel.skeleton_updated.disconnect(_measure_palms)
	check(player._carry_hands.active and palm_error < 0.11, "both hands stay on the ball through takeoff and entry")
	check(player.water_release_ready() and hud._jet_panel.visible and hud._jet_bar.value > 0.8, "visible release interval")
	var remaining: float = water.remaining_fraction()
	_key(KEY_M)
	await wait_frames(96)
	check(hall._directory.visible and not hud._jet_panel.visible, "no countdown over menu")
	check(is_equal_approx(remaining, water.remaining_fraction()), "keep usable release time while in menu")
	_cancel()
	_place_item()
	await wait_frames(5)
	check(not player.water_release_ready() and player.held_two_handed == ball and not hud._jet_panel.visible, "left click retains ball")
	Input.action_press("move_right")
	await wait_frames(172)
	Input.action_release("move_right")
	await wait_frames(12)
	check(player.is_on_floor() and player.global_position.x < 5 and player.held_two_handed == ball, "carry ball out")
	hall._travel(11)
	await wait_frames(18)
	_key(KEY_SPACE)
	await wait_frames(28)
	_throw_button(true)
	await wait_frames(48)
	player.yaw = -PI / 2
	player.pitch = -0.67
	await wait_frames(4)
	check(player.water_release_ready(), "return to platform and dive again")
	_throw_button(false)
	await wait_frames(12)
	check(launches == 1 and water._flight == ball and ball.global_position.y > 5, "release right button on water")
	check(not hud._jet_panel.visible and not player.is_carrying_two_handed(), "release clears timer and hands")
	await wait_frames(111)
	check(ball.global_position.y > 28.0, "open sky for a full shot")
	await wait_frames(300)
	check(water.margin(ball.global_position) > 0 and absf(ball.global_position.y) < 0.16, "out-of-bounds shot returns to pool")


func _with_crate() -> void:
	hall._travel(11)
	var box: RigidBody3D = hall.get_node("LiftCrate1")
	player.global_position = Vector3(9.6, 2.95, 17.39)
	player.pitch = -0.6
	await wait_frames(15)
	_key(KEY_E)
	await wait_frames(20)
	check(player.held_two_handed == box, "select the crate instead")
	await _to_surface()
	await wait_frames(23)
	check(player.water_release_ready(), "crate primes jet")
	_key(KEY_Q)
	await wait_frames(45)
	check(launches == 2 and water._flight == box and box.global_position.y > 8, "Q releases crate")
	hall._travel(1)
	await wait_frames(20)
	check(not player.is_diving() and player.water_volume == null and not hud._jet_panel.visible, "no stale water state after travel")
