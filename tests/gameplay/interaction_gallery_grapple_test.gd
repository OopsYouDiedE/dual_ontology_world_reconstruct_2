extends "res://tests/gameplay/gallery_fixture.gd"
## Use the real floor, wall, travelling hook and controller. No scripted attachment.
const Sound := preload("res://framework/audio/GrappleSounds.gd")
var hook: Node
var pipe: StaticBody3D


func _exercise() -> void:
	hook = hall.get_node("GrappleRope")
	pipe = hall.get_node("OverheadPipe")
	await _start()
	_key(KEY_E)
	await wait_frames(18)
	check(player.field_tool == hook and hook.cuff.visible, "wear the grapple on the left wrist")
	if player.field_tool != hook:
		return
	await _swing()
	await _solid_surfaces()
	await _cargo()
	await _interruptions()
	_audio()
	finished = true


func _start() -> void:
	hall._travel(10)
	player.global_position = Vector3(-9.72, 0.02, 17.42)
	player.yaw = PI
	player.pitch = -0.42
	await wait_frames(18)


func _click() -> void:
	_left(true, root.size*0.5)
	_left(false, root.size*0.5)


func _swing() -> void:
	player.pitch = 0.44
	await wait_frames(24)
	check(hook.target().get("node") == pipe, "crosshair on pipe")
	var feet := player.global_position
	_click()
	check(hook.phase == hook.Phase.CASTING and not hook.attached, "throw on a single click")
	var start: Vector3 = hook.anchor
	var mid: Vector3
	var time := 0
	var fall_ticks := 0
	var previous_vertical := 0.0
	var top := 0.0
	var v_max := 0.0
	var drum: float = hook._rig.drum.rotation.x
	for tick in 88:
		await physics_frame
		if tick == 13:
			mid = hook.anchor
			check(hook._rig.line.visible and hook._rig.claw.top_level, "cord and claw in flight")
			check(not is_equal_approx(hook._rig.drum.rotation.x, drum), "drum pays out")
		if not hook.attached:
			check(player.global_position.distance_to(feet) < 0.03, "no pulling before contact")
			continue
		if time == 0:
			time = tick+1
			check(hook._endpoint == pipe, "latch the actual collider")
			check(mid.y > start.lerp(hook.anchor, 14.0/time).y+0.32, "visible parabolic arc")
		top = maxf(top, player.global_position.y)
		v_max = maxf(v_max, player.velocity.length())
		if tick < 82 and player.velocity.y < previous_vertical-0.12 and player.global_position.y>0.55:
			fall_ticks += 1
		previous_vertical = player.velocity.y
		if tick == 67:
			Input.action_press("move_up")
	check(time > 17 and time < 39, "finite travel time")
	check(top > 1.9 and hook.attached and hook.length_m < 2.0, "automatic reel and lift")
	check(fall_ticks >= 2 and v_max < 13.0, "gravity slows the ascent even with the motor running")
	var speed := player.velocity
	_click()
	check(not hook.attached and hook.phase == hook.Phase.RETURNING, "second press detaches immediately")
	check(player.velocity.is_equal_approx(speed), "let go without cancelling momentum")
	await wait_frames(23)
	Input.action_release("move_up")
	await wait_frames(41)
	check(player.is_on_floor() and player.global_position.y > 1.5 and player.global_position.z > 27.5, "release into far landing")
	check(not hook._rig.line.visible and not hook._rig.claw.top_level, "catch the returning claw")
	await _start()
	player.pitch = 0.44
	await wait_frames(16)
	_click()
	await wait_frames(144)
	check(hook.attached and hook._endpoint == pipe and player.global_position.y > 1.2, "swing past the underside without losing the pipe")
	_key(KEY_SPACE)
	check(not hook.attached and player.velocity.y >= 4.3, "jump off")
	await wait_frames(25)


func _solid_surfaces() -> void:
	await _start()
	player.yaw = PI/2
	player.pitch = 0.36
	await wait_frames(22)
	var aim: Dictionary = hook.target()
	check(aim.get("node") is StaticBody3D and aim.get("node") != pipe, "ordinary structural wall")
	_click()
	await wait_frames(46)
	check(hook.attached and player.global_position.x < -11.4, "pulled toward the wall")
	_cancel()
	await wait_frames(20)
	check(hook.phase == hook.Phase.READY, "secondary release")
	player.global_position = Vector3(-13.54, 0.02, 18.42)
	player.pitch = 0.0
	await wait_frames(20)
	check(hook._muzzle().x > -13.9 and hook.target().has("node"), "wrist stays in front of a point-blank wall")
	_click()
	await wait_frames(8)
	check(hook.attached and hook.anchor.x > -13.9, "cannot fire through the wall")
	_click()
	await _start()
	player.pitch = 0.94
	await wait_frames(17)
	_click()
	await wait_frames(40)
	check(hook.attached and hook.anchor.y > 7.75, "overhead beams and slabs are solid")
	_click()
	hall._travel(11)
	player.global_position = Vector3(9.4, 3.02, 18.2)
	player.yaw = PI
	player.pitch = 0.94
	await wait_frames(17)
	_click()
	await wait_frames(105)
	check(not hook.attached and hook.phase == hook.Phase.READY and player.is_on_floor(), "empty air returns automatically")


func _cargo() -> void:
	hall._travel(8)
	var ball: BallProp = hall.get_node("Load2")
	player.global_position = Vector3(2.6, 0.02, -31.8)
	player.pitch = -0.26
	await wait_frames(24)
	player.camera.look_at(ball.global_position)
	check(hook.target().get("node") == ball, "aimed at cargo")
	_click()
	await wait_frames(78)
	check(hook.attached and hook.cargo == ball and ball.global_position.x < 4.25, "a ball comes back to the player")
	_click()
	await wait_frames(16)
	check(not hook.cargo and hook.phase == hook.Phase.READY, "manual release of close cargo")
	player.global_position = Vector3(2.6, 0.02, -33.6)
	var second: BallProp = hall.get_node("Load1")
	await wait_frames(23)
	player.camera.look_at(second.global_position)
	_click()
	second.global_position += Vector3.BACK * 1.1
	await wait_frames(27)
	check(not hook.cargo, "moving the target cannot drag the airborne hook sideways")
	_cancel()
	await wait_frames(24)
	player.camera.look_at(second.global_position)
	_click()
	await wait_frames(23)
	check(hook.cargo == second, "a second target")
	second.queue_free()
	await wait_frames(32)
	check(not hook.attached and not hook._rig.line.visible, "a disappearing target never strands the cable")


func _interruptions() -> void:
	await _start()
	player.pitch = 0.44
	await wait_frames(15)
	_click()
	await wait_frames(8)
	_click()
	_click()
	await wait_frames(40)
	check(not hook.attached and hook.phase == hook.Phase.READY, "cancel in flight, ignore chatter during recall")
	_click()
	await wait_frames(36)
	_key(KEY_M)
	_key(KEY_5)
	await wait_frames(14)
	check(player.field_tool == hook and hook.phase == hook.Phase.READY and not hook._rig.line.visible, "travel clears tension")
	_click()
	await wait_frames(4)
	_key(KEY_Q)
	await wait_frames(22)
	check(not hook.held and not hook.attached and not hook._rig.line.visible and not hook._rig.path.visible, "no orphan cord on drop")


func _audio() -> void:
	for cue in Sound.LENGTH.size():
		var clip := Sound._make(cue)
		check(clip.get_length() > 0.13 and clip.data.size() > 5000, "cue " + str(cue))
		check((clip.loop_mode == AudioStreamWAV.LOOP_FORWARD) == (cue == Sound.Cue.REEL), "only winding loops")
