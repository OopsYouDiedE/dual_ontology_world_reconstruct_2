extends Node3D
## Standalone preview for a structure scene run on its own (F6 on public_nave.tscn, clinic.tscn …).
## Structure scenes are data: walls, floors, pieces and anchors, with no camera, light or
## environment, so running one alone used to show an empty grey screen. LevelStructure3D adds
## this rig only when it is the running scene and nothing else supplied a camera.
## Render stage comes from AcademyLevelPipeline.bootstrap_viewport(), like every level.
##
## Controls: right mouse drag = look, WASD = move, Q/E = down/up, Shift = fast,
## wheel = speed, F = frame the whole structure, 1 = back to the spawn view.

const Pipeline := preload("res://framework/level/AcademyLevelPipeline.gd")

const EYE_HEIGHT := 1.65
const LOOK_SENSITIVITY := 0.0025

var camera: Camera3D
var _speed := 4.0
var _yaw := 0.0
var _pitch := 0.0
var _looking := false
var _hint: Label
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D

func _ready() -> void:
	_world_env = WorldEnvironment.new()
	_world_env.name = "PreviewEnvironment"
	add_child(_world_env)
	_sun = DirectionalLight3D.new()
	_sun.name = "PreviewSun"
	_sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	_sun.light_energy = 0.6
	_sun.shadow_enabled = true
	add_child(_sun)
	Pipeline.bootstrap_viewport(get_viewport(), _world_env, {"attach_ink": true}, self)
	camera = Camera3D.new()
	camera.name = "PreviewCamera"
	camera.fov = 70.0
	camera.far = 400.0
	add_child(camera)
	camera.make_current()
	_add_hint()
	# Generated pieces finish building during the first frames; frame afterwards.
	await get_tree().process_frame
	await get_tree().process_frame
	_tune_for_scale(bounds())
	view_spawn()

func structure() -> Node3D:
	return get_parent() as Node3D

## Eye-height view from the structure's spawn anchor, or an overview if it has none.
func view_spawn() -> void:
	var s := structure()
	if s != null and s.has_method("has_anchor") and s.has_anchor("spawn"):
		var box := bounds()
		var eye: Vector3 = s.global_transform * s.anchor("spawn")
		eye.y += EYE_HEIGHT
		var target := box.get_center() if box.size != Vector3.ZERO else eye + Vector3.FORWARD
		target.y = eye.y
		if target.distance_to(eye) < 0.5:
			target = eye + Vector3.FORWARD
		_place(eye, target)
	else:
		view_overview()

## Diagonal view that fits the structure's visible bounds.
func view_overview() -> void:
	var box := bounds()
	if box.size == Vector3.ZERO:
		_place(Vector3(0, 6, 12), Vector3.ZERO)
		return
	var c := box.get_center()
	var radius := box.size.length() * 0.5
	var fit := 1.02 if box.size.length() > 60.0 else 0.85
	var half_fov := clampf(camera.fov, 1.0, 178.0) * 0.5
	var dist := radius / maxf(tan(deg_to_rad(half_fov)), 1e-4) * fit
	_place(c + Vector3(0.55, 0.6, 0.75).normalized() * dist, c)

func _tune_for_scale(box: AABB) -> void:
	var span := box.size.length()
	if span <= 60.0:
		return
	# Keep the standard AcademyStage rendering/atmosphere, only extending clip/shadow/speed for large spans.
	camera.near = 0.25
	camera.far = maxf(450.0, span * 4.5)
	_speed = 12.0
	if is_instance_valid(_sun):
		_sun.directional_shadow_max_distance = 260.0
	var env := _world_env.environment if is_instance_valid(_world_env) else null
	if env != null:
		env.fog_density = 0.0006
		if env.sdfgi_enabled:
			env.sdfgi_cascades = 4
			env.sdfgi_min_cell_size = 0.6

func bounds() -> AABB:
	var box := AABB()
	var first := true
	var s := structure()
	if s == null:
		return box
	for vi: GeometryInstance3D in s.find_children("*", "GeometryInstance3D", true, false):
		if vi.is_ancestor_of(camera) or vi.get_parent() == self or not vi.is_visible_in_tree():
			continue
		var a := vi.get_aabb()
		if a.size == Vector3.ZERO or a.size.length() > 1000.0:
			continue
		var world := vi.global_transform * a
		box = world if first else box.merge(world)
		first = false
	return box

func _place(eye: Vector3, target: Vector3) -> void:
	camera.global_position = eye
	var dir := target - eye
	if dir.length_squared() > 1e-8:
		var up := Vector3.FORWARD if absf(dir.normalized().dot(Vector3.UP)) > 0.999 else Vector3.UP
		camera.look_at(target, up)
	_yaw = camera.rotation.y
	_pitch = camera.rotation.x

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_looking = mb.pressed
			var guard := get_node_or_null("/root/WindowFocusMouseGuard")
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _looking and guard != null and guard.can_capture_mouse() else Input.MOUSE_MODE_VISIBLE
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_speed = minf(_speed * 1.25, 60.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_speed = maxf(_speed / 1.25, 0.5)
	elif event is InputEventMouseMotion and _looking:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * LOOK_SENSITIVITY
		_pitch = clampf(_pitch - mm.relative.y * LOOK_SENSITIVITY, -1.5, 1.5)
		camera.rotation = Vector3(_pitch, _yaw, 0.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_F: view_overview()
			KEY_1: view_spawn()

func _process(delta: float) -> void:
	if camera == null:
		return
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): dir -= camera.global_basis.z
	if Input.is_physical_key_pressed(KEY_S): dir += camera.global_basis.z
	if Input.is_physical_key_pressed(KEY_A): dir -= camera.global_basis.x
	if Input.is_physical_key_pressed(KEY_D): dir += camera.global_basis.x
	if Input.is_physical_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q): dir -= Vector3.UP
	if dir != Vector3.ZERO:
		var fast := 3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
		camera.global_position += dir.normalized() * _speed * fast * delta

func _add_hint() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hint = Label.new()
	_hint.text = "Structure preview — RMB look · WASD move · Q/E down/up · Shift fast · wheel speed · F overview · 1 spawn view"
	_hint.position = Vector2(12, 10)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hint.add_theme_constant_override("outline_size", 4)
	layer.add_child(_hint)
