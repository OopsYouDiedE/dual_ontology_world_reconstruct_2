extends "res://tests/gameplay/gallery_fixture.gd"
## Exercise the photo mode via the actual Godot event path. On Forward+ compare the
## live viewfinder with the captured frame away from the controls.
var cam: Node


func _exercise() -> void:
	cam = hall.get_node("PassageCamera")
	hall._travel(12)
	await wait_frames(18)
	var layers: int = player._geoms.front().layers
	_key(KEY_E)
	await wait_frames(12)
	check(player.field_tool == cam, "equip the camera")
	await _overhead()
	await _angle_and_zoom()
	await _boundaries()
	_key(KEY_Q)
	await wait_frames(15)
	check(not cam.held and player._geoms.front().layers == layers, "return visibility masks with the camera")
	check(not guard.has_modal() and not guard.can_capture_mouse(), "leave pointer free")
	finished = true


func _drag(distance: Vector2) -> void:
	_button(MOUSE_BUTTON_RIGHT, true)
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_RIGHT
	move.relative = distance
	root.push_input(move, true)
	_button(MOUSE_BUTTON_RIGHT, false)


func _hold(code: Key, enabled: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = enabled
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _frame() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _match_view(before: Image, label: String) -> void:
	if not before:
		return
	check(cam._image != null, label + " has a still")
	if not cam._image:
		return
	var image: Image = cam._image.get_image()
	check(absf(image.get_size().aspect() - before.get_size().aspect()) < 0.002, "preserve image ratio")
	var mono := true
	var contrast := Vector2(1.0, 0.0)
	var error := 0.0
	var samples := 0
	for y in range(24, 88):
		for x in range(6, 95):
			var uv := Vector2(x, y) / 100.0
			var screen := before.get_pixelv(Vector2i(uv * Vector2(before.get_size())))
			var pixel := image.get_pixelv(Vector2i(uv * Vector2(image.get_size())))
			mono = mono and pixel.r == pixel.g and pixel.r == pixel.b
			contrast.x = minf(contrast.x, pixel.r)
			contrast.y = maxf(contrast.y, pixel.r)
			error += absf(pixel.r - screen.get_luminance())
			samples += 1
	check(mono and contrast.y - contrast.x > 0.075, label + " has real grayscale detail")
	check(error / samples < 0.032, "%s matches the displayed framing, error %.4f" % [label, error/samples])


func _overhead() -> void:
	hall._travel(5)
	await wait_frames(22)
	var feet := player.global_position
	var facing := Vector2(player.pitch, player.yaw)
	_key(KEY_R)
	await wait_frames(8)
	var lens: Camera3D = cam._finder
	check(lens != null and lens == root.get_camera_3d() and guard.has_modal(), "R enters the finder")
	if not lens:
		return
	check(not hall.get_inventory_hud().get_radial_hud().visible, "no inventory over the finder")
	_key(KEY_TAB)
	_key(KEY_I)
	_key(KEY_M)
	_key(KEY_F4)
	_key(KEY_E)
	Input.action_press("move_up")
	Input.action_press("jump")
	await wait_frames(116)
	Input.action_release("jump")
	Input.action_release("move_up")
	await wait_frames(6)
	_drag(Vector2(0, 1600))
	await wait_frames(5)
	check(-lens.global_basis.z.dot(Vector3.DOWN) > 0.9999 and lens.global_position.y > 5.0, "true overhead view")
	check(feet.distance_to(player.global_position) < 0.03 and player.is_on_floor(), "move camera and leave the avatar still")
	check(player.field_tool == cam and player.view == player.VIEW_SHOULDER and not hall._directory.visible, "no gameplay actions while framing")
	var view := await _frame()
	_left(true, root.size*0.5)
	_left(false, root.size*0.5)
	await wait_frames(8)
	check(cam.negative != null and cam._finder == null and not guard.has_modal(), "take one frame and leave")
	check(root.get_camera_3d() == player.camera and facing.distance_to(Vector2(player.pitch,player.yaw)) < 0.001, "restore main camera")
	_match_view(view, "overhead")
	_cancel()


func _angle_and_zoom() -> void:
	hall._travel(3)
	await wait_frames(17)
	_key(KEY_R)
	await wait_frames(5)
	var lens: Camera3D = cam._finder
	if not lens:
		check(false, "re-enter finder")
		return
	_drag(Vector2(65, 18))
	var original_fov := lens.fov
	for i in 5:
		_button(MOUSE_BUTTON_WHEEL_UP, true)
		_button(MOUSE_BUTTON_WHEEL_UP, false)
	_hold(KEY_Q, true)
	await wait_frames(12)
	_hold(KEY_Q, false)
	await wait_frames(6)
	check(absf(lens.global_basis.x.y) > 0.1 and cam.held, "roll the lens without dropping the camera")
	check(lens.fov < original_fov - 16.0, "optical zoom")
	var expected := lens.global_transform
	var view := await _frame()
	_key(KEY_ENTER)
	await wait_frames(8)
	check(cam.negative != null and not cam.framed, "recognise a chair without centring the photo")
	check(not is_equal_approx(expected.basis.x.y, player.camera.global_basis.x.y), "roll belongs to finder only")
	_match_view(view, "off-centre zoom")
	_cancel()
	_key(KEY_R)
	await wait_frames(3)
	_drag(Vector2(-9000, -1700))
	await wait_frames(4)
	check(-cam._finder.global_basis.z.dot(Vector3.UP) > 0.9999, "look straight up after a full turn")
	view = await _frame()
	_key(KEY_ENTER)
	await wait_frames(8)
	_match_view(view, "straight up")
	_cancel()


func _boundaries() -> void:
	hall._travel(6)
	player.global_position = Vector3(11.2, 0.02, -21)
	await wait_frames(15)
	_key(KEY_R)
	await wait_frames(4)
	Input.action_press("move_up")
	await wait_frames(114)
	var edge: Vector3 = cam._finder.global_position
	Input.action_press("move_left")
	Input.action_press("jump")
	await wait_frames(21)
	Input.action_release("move_left")
	Input.action_release("jump")
	Input.action_release("move_up")
	var shifted: Vector3 = cam._finder.global_position - edge
	check(absf(shifted.x) < 0.03 and absf(shifted.z) > 0.35 and shifted.y > 0.35, "blocked direction must not pin the lens to the wall")
	_hold(KEY_CTRL, true)
	await wait_frames(64)
	_hold(KEY_CTRL, false)
	await wait_frames(6)
	check(cam._finder.global_position.x > 13.5 and cam._finder.global_position.x < 13.9, "cannot pass through outer wall")
	check(cam._finder.global_position.y > 0.1 and cam._finder.global_position.y < 0.25, "floor level camera")
	_cancel()
	check(cam.negative == null and cam._finder == null and not guard.has_modal(), "right click cancels")
	for key in [KEY_ESCAPE, KEY_R]:
		_key(KEY_R)
		await wait_frames(4)
		_key(key)
		await wait_frames(3)
		check(not guard.has_modal() and not cam._finder and root.get_camera_3d() == player.camera, "close without pause or extra shutter")
	check(hall.get_inventory_hud().get_radial_hud().visible, "restore the inventory")
