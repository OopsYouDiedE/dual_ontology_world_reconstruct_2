extends "res://tests/gameplay/gallery_fixture.gd"
## Hit the physical moving canopy with the practice ball and ordinary thrown props.
const Sound := preload("res://framework/audio/InteractionCues.gd")
var tool: Node
var lane: Node
var contacts: Array[bool] = []


func _exercise() -> void:
	hall._travel(10)
	tool = hall.get_node("Umbrella")
	lane = hall.get_node("ReturnLane")
	await wait_frames(15)
	_key(KEY_E)
	await wait_frames(16)
	check(tool.held and tool.cuff.visible, "wear on left wrist")
	if not tool.held:
		return
	tool.intercepted.connect(func(_body: RigidBody3D, returned: bool): contacts.append(returned))
	await _practice()
	await _outside_lane()
	await _wear()
	_audio()
	finished = true


func _open() -> void:
	_left(true, root.size*0.5)
	_left(false, root.size*0.5)


func _mark() -> void:
	player.global_position = lane.global_position + Vector3.UP*0.02
	player.yaw = PI
	player.pitch = -0.14
	await wait_frames(18)


func _phase(expected: int, after := 0.0) -> void:
	for i in 240:
		if lane.phase == expected and lane._elapsed >= after:
			return
		await physics_frame
	check(false, "timed out waiting for lane phase %d (actual %d)" % [expected, lane.phase])


func _practice() -> void:
	check(lane.phase == lane.Phase.IDLE and lane.ball.collision_layer == 0, "no stray ball")
	await _mark()
	await _phase(lane.Phase.INCOMING, 0.48)
	check(lane._beat == 4 and lane.ball.linear_velocity.z < -6.0, "cue before physical arrival")
	_open()
	await _phase(lane.Phase.RETURNING)
	check(contacts == [true] and tool.condition == 4, "fresh opening returns with no damage")
	check(lane.ball.linear_velocity.z > 9 and tool._spread < 1.0, "moving fabric rebounds")
	await _phase(lane.Phase.REST)
	check(lane.score == 1 and lane.streak == 1, "a real flight through the hoop")
	check(tool._rig.crown.global_basis.y.dot(Vector3.BACK) > 0.97, "brace out front")
	await _phase(lane.Phase.INCOMING)
	await _phase(lane.Phase.REST)
	check(contacts == [true, false] and tool.condition == 3, "open canopy blocks once")
	check(lane.ball.linear_velocity.length() < 2.5 and lane.ball.linear_velocity.z > 0, "deadens the ball")
	check(lane.score == 1 and lane.streak == 0, "shielding cannot score")
	await wait_frames(9)
	check(tool._rig.silk.get_shader_parameter("damage") == 1.0, "visible split")
	_cancel()
	await _phase(lane.Phase.INCOMING, 0.48)
	check(tool.condition == 4 and not tool.opened, "stitches while folded")
	player.yaw = PI + 0.16
	_open()
	await _phase(lane.Phase.RETURNING)
	await _phase(lane.Phase.REST)
	check(lane.score == 1, "a misdirected return must miss")
	_cancel()
	await _phase(lane.Phase.INCOMING, 0.18)
	_key(KEY_M)
	await wait_frames(4)
	check(lane.phase == lane.Phase.IDLE and lane.ball.freeze, "activity does not continue behind menu")
	_key(KEY_0)
	await wait_frames(18)
	check(not tool.opened and lane.ball.collision_layer == 0, "leave with no trailing ball")


func _toss(body: RigidBody3D, offset: Vector3, v: Vector3) -> void:
	body.global_transform = Transform3D(Basis.IDENTITY, player.global_position + offset)
	body.apply_throw_impulse(v)


func _outside_lane() -> void:
	contacts.clear()
	player.global_position = Vector3(0.0, 0.02, -15.4)
	player.yaw = 0.0
	player.pitch = -0.14
	await wait_frames(20)
	var ball: BallProp = hall.get_node("Load0")
	_open()
	await wait_frames(6)
	_toss(ball, Vector3(0.06, 1.35, -3.0), Vector3.BACK*31.0)
	await wait_frames(9)
	check(contacts == [true] and ball.linear_velocity.z < -8.5, "fast ordinary throw returned outside the lane")
	check(tool.condition == tool.PANELS, "no practice-only exception")
	_toss(ball, Vector3(1.48, 1.23, -2.95), Vector3.BACK*16.0)
	await wait_frames(18)
	check(contacts.size() == 1, "miss outside the left or right edge")
	_toss(ball, Vector3(0.10, 1.2, 2.55), Vector3.FORWARD*13.0)
	await wait_frames(21)
	check(contacts.size() == 1, "nothing from behind")
	_toss(ball, Vector3(0.0, 1.18, -1.5), Vector3.ZERO)
	await wait_frames(8)
	check(contacts.size() == 1, "stationary objects do not chip the silk")
	_toss(ball, Vector3(0.0, 1.2, -5.4), Vector3.ZERO)
	_cancel()
	await wait_frames(3)
	_open()
	var box: RigidBody3D = hall.get_node("CrateSmall")
	_toss(box, Vector3(-0.1, 0.98, -2.45), Vector3.BACK*13.0)
	await wait_frames(11)
	check(contacts == [true, false] and tool.condition == 3, "rapid refolding cannot renew the return window")
	check(box.linear_velocity.length() < 3.5, "box absorbed as well")
	box.global_position = Vector3(-2, 0.42, -16.2)
	await wait_frames(16)


func _wear() -> void:
	var ball: BallProp = hall.get_node("Load1")
	for i in 3:
		_toss(ball, Vector3(0.05,1.35,-2.6), Vector3.BACK*14.0)
		await wait_frames(24)
		check(tool.condition == 2-i and contacts.size() == 3+i, "one mark per impact %d" % i)
	check(not tool.opened and tool.condition == 0, "collapse at zero")
	_open()
	check(not tool.opened, "cannot open torn canopy")
	_key(KEY_Q)
	await wait_frames(16)
	check(not tool.held and tool.condition == 0, "damage lives on the object")
	_act("Umbrella")
	await wait_frames(22)
	check(tool.held and tool.condition == 0, "reequipping does not repair")
	await wait_frames(90)
	check(tool.condition == 1, "recover one segment")
	_open()
	await wait_frames(20)
	check(tool.opened and tool.condition == 1, "can play again")


func _audio() -> void:
	for cue in Sound.LENGTH.size():
		var sample := Sound.make_sample(cue)
		var expected_len: float = Sound.LENGTH[cue]
		var expected_bytes: int = roundi(Sound.RATE * expected_len) * 2
		check(sample.get_length() >= expected_len * 0.95 and sample.data.size() >= expected_bytes - 4, "spatial cue " + str(cue))
