extends "res://tests/gameplay/gallery_fixture.gd"

var cam: Node


func _click(button := MOUSE_BUTTON_LEFT) -> void:
	_button(button, true)
	_button(button, false)


func _exercise() -> void:
	cam = hall.get_node("PassageCamera")
	hall._travel(12)
	await wait_frames(18)
	_key(KEY_E)
	await wait_frames(12)
	check(not hall.get_node("PassageCameraStand").visible and hall.get_node("UmbrellaStand").visible, "only the collected tool's stand retracts immediately")
	player.global_position = Vector3(-0.65,0.02,17.0)
	Input.action_press("move_up")
	await wait_frames(72)
	Input.action_release("move_up")
	check(player.global_position.z > 18.72 and player.is_on_floor(), "walk through the vacated camera stand")
	hall._travel(0)
	await wait_frames(12)
	_key(KEY_R)
	await wait_frames(6)
	Input.action_press("move_up")
	await wait_frames(32)
	Input.action_release("move_up")
	await wait_frames(2)
	var eye: Vector3 = cam._finder.global_position
	_key(KEY_ENTER)
	await wait_frames(10)
	check(cam._door and cam._landing != null, "free shot becomes a doorway")
	hall._travel(6)
	player.global_position = Vector3(11, 0.02, -21)
	player.pitch = -0.06
	await wait_frames(16)
	for i in 9:
		_click(MOUSE_BUTTON_WHEEL_DOWN)
		check(cam._bridge != null and not cam._bridge.visible, "bridge blocked by wall")
		_click()
		check(cam.negative != null and get_nodes_in_group(&"photo_bridges").is_empty(), "cannot build through wall")
		_click(MOUSE_BUTTON_WHEEL_UP)
		check(cam._door and cam._frame.visible, "wall preview restored")
	_click()
	await wait_frames(6)
	var door = get_first_node_in_group(&"photo_prints")
	check(door != null and cam.negative == null, "hang an enlarged image")
	if door:
		await _round_trip(door,eye)
	await _cross_bridge()
	_key(KEY_Q)
	await wait_frames(8)
	finished = true


func _round_trip(door: Node, eye: Vector3) -> void:
	var goal: Vector3 = door.destination
	check(Vector2(eye.x,eye.z).distance_to(Vector2(goal.x,goal.z)) < 0.08, "travel to lens, not avatar")
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(3,2,3)
	block.add_child(shape)
	hall.add_child(block)
	block.global_position = goal + Vector3.UP
	Input.action_press("move_up")
	await wait_frames(86)
	Input.action_release("move_up")
	check(player.global_position.x > 13 and player.global_position.x < 14, "blocked exit preserves wall")
	block.queue_free()
	Input.action_press("move_down")
	await wait_frames(36)
	Input.action_release("move_down")
	Input.action_press("move_up")
	for i in 80:
		await physics_frame
		if player.global_position.distance_to(goal) < 0.3:
			break
	Input.action_release("move_up")
	await wait_frames(58)
	check(player.global_position.distance_to(goal) < 0.5 and door._pad.visible, "no automatic ping pong")
	Input.action_press("move_up")
	await wait_frames(43)
	Input.action_release("move_up")
	Input.action_press("move_down")
	await wait_frames(56)
	Input.action_release("move_down")
	check(not door._pad.visible and player.global_position.x > 10, "walk out and back to return")


func _cross_bridge() -> void:
	hall._travel(9)
	player.global_position = Vector3(2.1,0.02,-43.5)
	player.yaw = -PI/2
	await wait_frames(15)
	_click()
	await wait_frames(8)
	_click(MOUSE_BUTTON_WHEEL_DOWN)
	check(cam._bridge and cam._bridge.visible, "bridge preview")
	_click()
	await wait_frames(5)
	var bridge = get_first_node_in_group(&"photo_bridges")
	check(bridge != null and cam.negative == null, "single physical print")
	if not bridge:
		return
	var image = bridge.print_face.material_override.albedo_texture
	Input.action_press("move_up")
	await wait_frames(48)
	Input.action_release("move_up")
	await wait_frames(4)
	check(player.is_on_floor() and player.global_position.y > 0.075, "walk on printed surface")
	_click()
	await wait_frames(8)
	check(bridge.print_face.material_override.albedo_texture == image, "another snapshot cannot overwrite the deck")
	_cancel()
	Input.action_press("move_up")
	await wait_frames(72)
	Input.action_release("move_up")
	await wait_frames(10)
	check(player.is_on_floor() and player.global_position.x > 5.4 and player.global_position.y >= -0.02, "cross the actual ladder channel")
