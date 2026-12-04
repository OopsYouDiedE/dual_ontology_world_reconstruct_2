extends CharacterBody3D
## Walk the demo gallery (F6 on StructureGallery.tscn): WASD / arrows to walk, mouse to look
## (click the window to capture it, Esc to release), Shift to hurry.
## Everything else is the project's unified level UI, run by GalleryLevel: E interacts with
## the demo in front of you (dual-mode HUD), V switches the HUD style, Q calls the
## nearest teammate into the same HUD, F2 the blueprint view. Gallery-only keys: [ / ] previous / next exhibit,
## PageUp / PageDown previous / next hall. Walking into a new exhibit shows its title as a toast.
## In the "player" group, so the gallery's triggers and area-gated demos react to it.

const Stage := preload("res://framework/rendering/AcademyStage.gd")
const SPEED := 3.2
const FLOOR_SNAP_DEFAULT := 0.25

@export var jump_velocity: float = 4.8
@export var gravity: float = 11.5
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12

var camera: Camera3D
var _pitch := -0.08
var crouching := false
var crouching_toggle := false
var sprinting := false
var gaze_slow := false
var horizontal_speed := 0.0
var _spots: Array = []  # exhibit plaques in number order (1.1 … 4.6)
var _halls: Array = []  # hall entrance plaques "1" … "4"
var _plaques: Array = []
var _current: Node = null
var _spot_index := -1
var _hall_index := -1
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _jump_key_was_down := false

func _ready() -> void:
	add_to_group(&"player")
	floor_snap_length = FLOOR_SNAP_DEFAULT
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(50.0)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	camera = Camera3D.new()
	camera.position.y = Stage.EYE_HEIGHT
	camera.fov = Stage.BASE_FOV
	camera.current = true
	add_child(camera)
	_plaques = get_tree().get_nodes_in_group(&"gallery_plaque")
	_spots = _plaques.filter(func(p): return str(p.number).contains("."))
	_spots.sort_custom(func(a, b): return number_key(a.number) < number_key(b.number))
	_halls = _plaques.filter(func(p): return str(p.number).is_valid_int() and int(p.number) > 0)
	_halls.sort_custom(func(a, b): return int(a.number) < int(b.number))

## "2.10" sorts after "2.9": compare as [part, exhibit].
static func number_key(n: String) -> Array:
	var parts := n.split(".")
	return [int(parts[0]), int(parts[1]) if parts.size() > 1 else 0]

func level() -> Node:
	return get_parent().get_node_or_null("Level")

func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * Stage.LOOK_SENSITIVITY
		_pitch = clampf(_pitch - event.relative.y * Stage.LOOK_SENSITIVITY, -Stage.PITCH_LIMIT, Stage.PITCH_LIMIT)
	elif event.is_action_pressed("ui_accept", false) or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_SPACE):
		request_jump()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_C:
				crouching_toggle = not crouching_toggle
			KEY_BRACKETRIGHT:
				go_to(_spot_index + 1)
			KEY_BRACKETLEFT:
				go_to(_spot_index - 1 if _spot_index >= 0 else 0)
			KEY_PAGEDOWN:
				go_to_hall(_hall_index + 1)
			KEY_PAGEUP:
				go_to_hall(_hall_index - 1 if _hall_index >= 0 else _halls.size() - 1)

func _hall_of_spot() -> int:
	return number_key(_spots[_spot_index].number)[0] - 1 if _spot_index >= 0 else -1

## Stand in front of exhibit i (0-based, wraps), facing the exhibit behind its plaque.
func go_to(i: int) -> void:
	if _spots.is_empty():
		return
	_spot_index = posmod(i, _spots.size())
	_hall_index = number_key(_spots[_spot_index].number)[0] - 1
	var plaque: Node3D = _spots[_spot_index]
	look_from(plaque.get_meta(&"view_from", plaque.global_position + plaque.global_transform.basis.z * 2.5), plaque.get_meta(&"view_to", plaque.global_position))

## First exhibit of hall h (0-based, wraps).
func go_to_hall(h: int) -> void:
	if _halls.is_empty():
		return
	h = posmod(h, _halls.size())
	_hall_index = h
	for i in _spots.size():
		if number_key(_spots[i].number)[0] == h + 1:
			_spot_index = i - 1  # "]" from the hall entrance lands on its first exhibit
			break
	var plaque: Node3D = _halls[h]
	look_from(plaque.get_meta(&"view_from"), plaque.get_meta(&"view_to"))

## Stand at `from` (floor point) looking at `target`.
func request_jump() -> void:
	_jump_buffer_timer = jump_buffer_time

func look_from(from: Vector3, target: Vector3) -> void:
	global_position = from
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_key_was_down = false
	floor_snap_length = FLOOR_SNAP_DEFAULT
	var eye := from + Vector3(0, Stage.EYE_HEIGHT, 0)
	var d := target - eye
	rotation.y = atan2(-d.x, -d.z)
	_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	if camera:
		camera.rotation.x = _pitch

func _physics_process(delta: float) -> void:
	camera.rotation.x = _pitch
	var hold_crouch := crouching_toggle or Input.is_physical_key_pressed(KEY_CTRL)
	crouching = hold_crouch
	var target_eye := 1.0 if hold_crouch else Stage.EYE_HEIGHT
	camera.position.y = lerpf(camera.position.y, target_eye, clampf(delta * 10.0, 0.0, 1.0))
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	sprinting = Input.is_physical_key_pressed(KEY_SHIFT) and not hold_crouch and not gaze_slow and dir.length() > 0.1
	var speed := SPEED * (2.0 if sprinting else (0.55 if hold_crouch else (0.65 if gaze_slow else 1.0)))
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	var on_floor_pre := is_on_floor()
	if on_floor_pre:
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	var jump_key_now := Input.is_action_pressed("ui_accept") or Input.is_physical_key_pressed(KEY_SPACE)
	if Input.is_action_just_pressed("ui_accept") or (jump_key_now and not _jump_key_was_down):
		request_jump()
	_jump_key_was_down = jump_key_now
	_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	if on_floor_pre and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	if _jump_buffer_timer > 0.0 and (on_floor_pre or _coyote_timer > 0.0):
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		floor_snap_length = 0.0
	if velocity.y > 0.05:
		floor_snap_length = 0.0
	move_and_slide()
	if is_on_floor() and velocity.y <= 0.05:
		floor_snap_length = FLOOR_SNAP_DEFAULT
	horizontal_speed = Vector2(velocity.x, velocity.z).length()
	var plaque := nearest_plaque()
	if plaque != _current:
		_current = plaque
		if plaque != null:
			var i := _spots.find(plaque)
			if i >= 0:
				_spot_index = i
				_hall_index = number_key(plaque.number)[0] - 1
			var lv := level()
			if lv and lv.has_method("toast"):
				lv.toast("%s  %s" % [plaque.number, plaque.title], 2.6)

## The plaque of the exhibit being looked at: near, and in front of the camera.
func nearest_plaque() -> Node3D:
	var best: Node3D = null
	var best_d := 9.5
	var forward := -global_transform.basis.z
	for p: Node3D in _plaques:
		var anchor: Vector3 = p.get_meta(&"view_to", p.global_position)
		var to := anchor - global_position
		to.y = 0.0
		if to.length() > 0.1 and forward.dot(to.normalized()) < 0.1:
			continue
		var d := to.length() - 2.0 * forward.dot(to.normalized())
		if d < best_d:
			best_d = d
			best = p
	return best
