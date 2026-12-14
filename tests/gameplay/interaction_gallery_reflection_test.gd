extends "res://tests/gameplay/gallery_fixture.gd"


func _exercise() -> void:
	hall._travel(4)
	player.global_position = Vector3(6.55,0.02,-11.55)
	player.pitch = -0.32
	var relay := hall.get_node("LightRelay")
	await wait_frames(65)
	check(relay.charge.max() == 0.0,"ambient light cannot score")
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.52,1.4,0.52)
	block.add_child(shape)
	hall.add_child(block)
	block.global_position = Vector3(8.55,0.7,-10.94)
	_key(KEY_E)
	await wait_frames(80)
	check(relay.charge.max() == 0.0,"solid obstacle stops reflection")
	block.global_position = relay.LAUNCH + Vector3.UP*0.42
	await wait_frames(22)
	check(relay.charge[0] > 0.1 and relay.charge[0] < 1,"partial illumination")
	_act("DeskLamp")
	await wait_frames(45)
	check(relay.charge.max() == 0.0,"turning off lamp loses partial charge")
	_act("DeskLamp")
	await wait_frames(65)
	check(relay.charge == [1.0,0.0],"first ring locks")
	_key(KEY_E)
	await wait_frames(80)
	check(relay.charge.min() == 1 and relay.prize == null,"no spawn inside obstacle")
	block.queue_free()
	await wait_frames(25)
	var ball: BallProp = relay.prize
	check(is_instance_valid(ball) and ball.global_position.y > 1.0,"ball pops up when launch clears")
	if ball:
		await wait_frames(152)
		player.global_position = ball.global_position + Vector3(0,-0.16,1.15)
		player.yaw = 0
		player.pitch = -0.56
		await wait_frames(18)
		_key(KEY_E)
		await wait_frames(25)
		check(player.held_two_handed == ball,"pick up the light")
		_throw_button(true)
		await wait_frames(38)
		_throw_button(false)
		var flash := false
		for i in 115:
			await physics_frame
			flash = flash or relay._pulse.light_energy > 3
		check(not ball.is_carried() and flash, "real throw triggers a flash")
		check(hall.find_children("LightBall*","BallProp",false,false).size() == 1,"single reward")
	finished = true
