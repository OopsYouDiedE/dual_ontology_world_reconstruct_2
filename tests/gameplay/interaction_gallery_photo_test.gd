extends "res://tests/gameplay/gallery_fixture.gd"
## Run on Forward+ as well to sample the actual negative and mounted print.
const Silver := preload("res://interactables/props/passage_camera/PhotoSilver.gd")
const Negative := preload("res://interactables/props/passage_camera/PhotoNegative.gd")
var cam: Node


func _exercise() -> void:
	cam = hall.get_node("PassageCamera")
	hall._travel(12)
	await wait_frames(17)
	_key(KEY_E)
	await wait_frames(12)
	check(player.field_tool == cam, "pick up the camera")
	await _all_bays()
	await _free_composition()
	await _chair_studio()
	await _framed_print()
	await _original_passage()
	check(not guard.has_modal(), "no stranded modal or input")
	finished = true


func _click() -> void:
	var at := root.get_visible_rect().get_center()
	_left(true, at)
	_left(false, at)


func _check_print(shot: Texture2D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	check(shot != null, "real photograph")
	if not shot:
		return
	var still := shot.get_image()
	var dark := 1.0
	var bright := 0.0
	var monochrome := true
	for y in range(0, still.get_height(), 7):
		for x in range(0, still.get_width(), 7):
			var color := still.get_pixel(x, y)
			monochrome = monochrome and color.r == color.g and color.g == color.b
			dark = minf(dark, color.r)
			bright = maxf(bright, color.r)
	check(monochrome and bright - dark > 0.06, "black-and-white image with visible detail")


func _all_bays() -> void:
	for i in range(1, 13):
		hall._travel(i)
		await wait_frames(14)
		_click()
		await wait_frames(5)
		check(cam.negative != null, "shutter works at bay %d" % i)
		_check_print(cam._image)
		if DisplayServer.get_name() != "headless":
			check(hall._test_hud._photo_panel.visible, "carry a visible proof")
		_cancel()
		check(cam.negative == null and not cam.preview.visible, "discard film")


func _free_composition() -> void:
	for entry in [[2, "CrateLarge"], [4, "DeskLamp"], [5, "Freight2"], [6, "Ball80"], [6, "RollingBarrel"], [7, "SwingCrate"], [8, "Load1"], [11, "LiftCrate1"]]:
		hall._travel(entry[0])
		await wait_frames(14)
		var object := hall.get_node(entry[1])
		player.camera.look_at(Negative.focus_point(object))
		_click()
		await wait_frames(5)
		check(cam.negative != null and not cam.framed and cam._focus == object, "physical subject " + str(entry[1]))
		if entry[1] == "Freight2" and cam.negative:
			check(cam.negative.objects.size() == 3, "preserve a cluster of nearby cargo")
		_cancel()
	hall._travel(3)
	player.global_position = Vector3(-11, 0.02, -12)
	player.yaw = PI / 2
	await wait_frames(12)
	var chair: Node3D = hall._chair
	var old_pose := chair.global_transform
	chair.global_position = Vector3(-15.2, 0.02, -12)
	await wait_frames(3)
	player.camera.look_at(Negative.focus_point(chair))
	_click()
	await wait_frames(5)
	check(cam.framed and cam.negative.objects.is_empty(), "cannot take a physical subject through a wall")
	_cancel()
	chair.global_transform = old_pose
	chair.linear_velocity = Vector3.ZERO
	await wait_frames(18)


func _walk_into(room: Node3D) -> void:
	player.global_position = room.to_global(Vector3(0, 0.03, 1.2))
	player.yaw = PI / 2
	player.pitch = -0.38
	await wait_frames(16)
	Input.action_press("move_up")
	await wait_frames(68)
	Input.action_release("move_up")
	await wait_frames(8)
	check(room.to_local(player.global_position).z < -0.65 and player.is_on_floor(), "walk through an actual opening")


func _chair_studio() -> void:
	hall._travel(3)
	await wait_frames(18)
	player.camera.look_at(Negative.focus_point(hall._chair))
	_click()
	await wait_frames(6)
	check(cam.negative != null and cam.negative.studio and not cam.framed, "chair is independent of passage")
	var exposure = cam.negative
	_button(MOUSE_BUTTON_RIGHT, true)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	drag.relative = Vector2(75, 4)
	root.push_input(drag, true)
	drag.relative *= -1.0
	root.push_input(drag, true)
	_button(MOUSE_BUTTON_RIGHT, false)
	check(cam.negative == exposure, "drag look and return to the start without discarding the picture")
	_key(KEY_M)
	_cancel()
	check(not guard.has_modal() and cam.negative == exposure, "closing directory cannot discard a picture")
	_key(KEY_R)
	check(cam.framed, "choose a print instead")
	_key(KEY_R)
	_key(KEY_M)
	_key(KEY_3)
	player.global_position = Vector3(-11, 0.02, -12)
	player.yaw = PI / 2
	player.pitch = -0.12
	await wait_frames(20)
	check(cam.preview.visible and not cam.framed, "carry the exposure to a second wall")
	_click()
	await wait_frames(18)
	var room: Node3D = cam.room
	check(room != null and room.has_node("SwivelChair"), "develop a chair studio")
	if not room or not room.has_node("SwivelChair"):
		return
	var copy = room.get_node("SwivelChair")
	await _walk_into(room)
	_key(KEY_E)
	await wait_frames(12)
	check(player.mounted_prop == copy, "sit on the copy")
	var before: float = hall._chair.get_seat_height()
	_key(KEY_R)
	check(copy.get_seat_height() > before and hall._chair.get_seat_height() == before, "adjust only the occupied chair")
	_key(KEY_E)
	await wait_frames(22)
	check(player.field_tool == cam, "camera restored after sitting")


func _framed_print() -> void:
	hall._travel(1)
	await wait_frames(18)
	_click()
	await wait_frames(6)
	check(cam.framed, "ordinary scenery makes a print")
	var still: Texture2D = cam._image
	hall._travel(6)
	player.global_position = Vector3(11, 0.02, -21)
	player.pitch = -0.06
	await wait_frames(16)
	if not cam.framed:
		return
	check(cam._frame.visible and not cam.preview.visible, "flat print preview")
	_click()
	await wait_frames(6)
	var prints := get_nodes_in_group(&"photo_prints")
	check(prints.size() == 1 and cam.negative == null, "hang a single print")
	_click()
	await wait_frames(6)
	check(cam.wall().is_empty(), "do not paste over a print")
	_click()
	check(cam.negative != null, "failed placement keeps the image")
	_cancel()
	if not prints.is_empty():
		var surface: MeshInstance3D = prints[0].get_child(2)
		check(surface.material_override.albedo_texture == still, "new snapshots cannot repaint a hanging print")
		_check_print(surface.material_override.albedo_texture)


func _original_passage() -> void:
	hall._travel(12)
	await wait_frames(20)
	_click()
	await wait_frames(8)
	check(cam.negative != null and cam.negative.objects.size() == 3, "original corridor and three objects")
	player.yaw = PI / 2
	player.pitch = -0.12
	await wait_frames(22)
	_click()
	await wait_frames(17)
	var room: Node3D = cam.room
	check(room != null and room.has_node("PhotoBall"), "develop another exposure without erasing the studio")
	if not room or not room.has_node("PhotoBall"):
		return
	_check_silver(room)
	var lamp: DeskLamp = room.get_node("PhotoLamp")
	var ball: BallProp = room.get_node("PhotoBall")
	var source: BallProp = hall.get_node("PhotoBall")
	check(not Negative.can_copy(ball) and Negative.can_copy(source), "no recursive spatial copies")
	await _walk_into(room)
	_key(KEY_E)
	await wait_frames(21)
	check(player.held_two_handed == ball, "pick up the duplicate ball")
	hall._travel(6)
	await wait_frames(14)
	_place_item()
	await wait_frames(28)
	_check_silver(ball)
	check(ball.get_parent() == hall and source._sphere_mesh_inst.material_override is StandardMaterial3D, "copy stays silver outside the room and original stays coloured")
	player.global_position = room.to_global(Vector3(0.47, 0.03, -2.43))
	player.yaw = PI / 2
	player.pitch = -0.54
	await wait_frames(21)
	_key(KEY_E)
	await wait_frames(6)
	check(not lamp.is_on and hall.get_node("PhotoLamp").is_on, "switch only the copy")
	var old_yaw := lamp.head_yaw_deg
	_key(KEY_K)
	_key(KEY_E)
	check(not lamp.is_on, "second press within switch cooldown does not double toggle")
	await wait_frames(14)
	_key(KEY_E)
	await wait_frames(12)
	check(not is_equal_approx(old_yaw, lamp.head_yaw_deg), "rotate the copy locally")
	check(lamp.is_on and lamp._beam_spot.light_color == Color.WHITE, "monochrome after lamp switch")
	_check_silver(lamp)


func _check_silver(node: Node) -> void:
	var count := 0
	var valid := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh and mesh.mesh.get_surface_count():
			count += 1
			var material := mesh.material_override as ShaderMaterial
			valid = valid and material != null and material.shader == Silver.SILVER
	check(count > 0 and valid, "all developed surfaces stay monochrome on " + node.name)
