extends Camera3D
## An independent, collision-tested camera. Aiming here never moves the character.
signal shutter
signal cancelled
const MODE := &"photo_viewfinder"
const EXCLUDE := 1 << 18 # player, tool and placement aids only
const Stage := preload("res://framework/rendering/AcademyStage.gd")
var _guard: Node
var _actor: ShoulderPlayer3D
var _drag_px := -1.0
var _angles := Vector3.ZERO
var _probe := PhysicsShapeQueryParameters3D.new()
var _layer := CanvasLayer.new()


func open(actor: ShoulderPlayer3D) -> void:
	_actor = actor
	_guard = get_node("/root/WindowFocusMouseGuard")
	_guard.push_modal(MODE, cancelled.emit, {"mouse_look": true, "owner": self})
	top_level = true
	global_transform = actor.camera.global_transform
	_angles = global_basis.get_euler()
	fov = actor.camera.fov
	near = 0.04
	far = actor.camera.far
	cull_mask = actor.camera.cull_mask & ~EXCLUDE
	var sphere := SphereShape3D.new()
	sphere.radius = 0.11
	_probe.shape = sphere
	_probe.collision_mask = 5
	_probe.exclude = [actor.get_rid()]
	make_current()
	_layer.layer = -1
	add_child(_layer)
	var screen := ColorRect.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mono := ShaderMaterial.new()
	mono.shader = preload("PhotoViewfinder.gdshader")
	screen.material = mono
	_layer.add_child(screen)


func close() -> void:
	if is_instance_valid(_actor):
		_actor.camera.make_current()
	_cleanup()
	process_mode = Node.PROCESS_MODE_DISABLED
	_layer.hide()
	queue_free()


func _exit_tree() -> void:
	_cleanup()


func _cleanup() -> void:
	if is_instance_valid(_guard):
		_guard.pop_modal(MODE)
		_guard = null


func _active() -> bool:
	return is_instance_valid(_guard) and _guard.is_top_modal(MODE) and _actor._is_window_focused()


func _turn(delta: Vector3) -> void:
	_angles += delta
	_angles.x = clampf(_angles.x, -PI / 2, PI / 2)
	_angles.y = wrapf(_angles.y, -PI, PI)
	_angles.z = wrapf(_angles.z, -PI, PI)
	global_basis = Basis.from_euler(_angles)


func _physics_process(dt: float) -> void:
	if not _active():
		_drag_px = -1.0
		return
	var tilt := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var roll := float(Input.is_key_pressed(KEY_Q)) - float(Input.is_key_pressed(KEY_E))
	if not tilt.is_zero_approx() or roll != 0.0:
		_turn(Vector3(-tilt.y, -tilt.x, roll) * dt * 1.25)
	var axes := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var lift := Input.get_action_strength("jump") - float(Input.is_key_pressed(KEY_CTRL))
	var wish := Vector3(axes.x, lift, axes.y).rotated(Vector3.UP, _angles.y)
	if wish.is_zero_approx():
		return
	var speed := 6.0 if Input.is_key_pressed(KEY_SHIFT) else 2.7
	var motion := wish.limit_length() * (speed * dt)
	var remainder := motion * (1.0 - _sweep(motion))
	# A blocked forward axis must not also swallow strafe and lift input.
	# Sweep each remaining component from the last safe position, including
	# at a corner where two directions are blocked at the same time.
	if not remainder.is_zero_approx():
		for axis in [Vector3.UP,Vector3.RIGHT,Vector3.BACK]:
			var part: Vector3 = axis * remainder.dot(axis)
			if not part.is_zero_approx():
				_sweep(part)


func _sweep(motion: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	_probe.transform = Transform3D(Basis.IDENTITY, global_position)
	_probe.motion = motion
	var hit := space.cast_motion(_probe)
	var fraction := maxf(0.0, hit[0]-0.01) if hit[0] < 1.0 else 1.0
	global_position += motion * fraction
	return fraction


func _input(event: InputEvent) -> void:
	if not _active():
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if _drag_px >= 0.0:
			_drag_px += event.relative.length()
		if captured or _drag_px >= 0.0:
			var gain := Stage.LOOK_SENSITIVITY * _actor.camera_feel.mouse_gain * fov / 65.0
			_turn(Vector3(-event.relative.y, -event.relative.x, 0) * gain)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if captured:
					cancelled.emit()
				else:
					_drag_px = 0.0
			else:
				if _drag_px >= 0.0 and _drag_px < 5.0:
					cancelled.emit()
				_drag_px = -1.0
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not captured and _guard.can_capture_mouse():
				_guard.set_mouse_look(true)
			else:
				shutter.emit()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			fov = clampf(fov + (-4.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 4.0), 16.0, 100.0)
	elif event is InputEventKey:
		if event.is_action_pressed("ui_cancel"):
			return # The shared guard closes exactly one layer.
		if event.pressed and not event.echo:
			match event.physical_keycode if event.physical_keycode else event.keycode:
				KEY_R:
					cancelled.emit()
				KEY_F1:
					_guard.set_mouse_look(not captured)
				KEY_ENTER, KEY_KP_ENTER:
					shutter.emit()
	get_viewport().set_input_as_handled()
