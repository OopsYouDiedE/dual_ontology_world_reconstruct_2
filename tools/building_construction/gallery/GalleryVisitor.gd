extends CharacterBody3D
## Walk the demo gallery (F6 on StructureGallery.tscn): WASD / arrows to walk, mouse to
## look (click the window to capture it, Esc to release), Shift to hurry, E to step the
## nearest exhibit's demo, 1–9 / 0 to jump to an exhibit's plaque.
## In the "player" group, so the gallery's trigger exhibit fires for it.

const SPEED := 3.2
const LOOK := 0.0025

var camera: Camera3D
var hud_near: Label
var _pitch := -0.08
var _spots: Array = []  # exhibit plaques sorted by number
var _plaques: Array = []

func _ready() -> void:
	add_to_group(&"player")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	camera = Camera3D.new()
	camera.position.y = 1.6
	camera.fov = 70.0
	camera.current = true
	add_child(camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	var help := Label.new()
	help.text = "WASD 走动 · 鼠标环视（单击窗口锁定，Esc 释放）· Shift 快走 · E 切换最近展台的演示 · 1–9 / 0 跳到展台"
	help.position = Vector2(16, 12)
	help.add_theme_font_size_override("font_size", 15)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 5)
	layer.add_child(help)
	hud_near = Label.new()
	hud_near.position = Vector2(16, 40)
	hud_near.add_theme_font_size_override("font_size", 19)
	hud_near.add_theme_color_override("font_color", Color(1.0, 0.82, 0.5))
	hud_near.add_theme_color_override("font_outline_color", Color.BLACK)
	hud_near.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud_near)
	# Exhibit plaques 1.1 … 2.5 (keys 1–9, 0); the entrance plaque "0" is not a stop.
	_plaques = get_tree().get_nodes_in_group(&"gallery_plaque")
	_spots = _plaques.filter(func(p): return str(p.number) != "0")
	_spots.sort_custom(func(a, b): return str(a.number) < str(b.number))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * LOOK
		_pitch = clampf(_pitch - event.relative.y * LOOK, -1.3, 1.3)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_E:
				var demo := nearest_demo()
				if demo:
					demo.step()
			_:
				var k: int = event.physical_keycode - KEY_0
				if k >= 0 and k <= 9:
					go_to((k + 9) % 10)

## Stand in front of exhibit plaque i (0-based), facing the exhibit behind it.
func go_to(i: int) -> void:
	if i >= _spots.size():
		return
	var plaque: Node3D = _spots[i]
	look_from(plaque.get_meta(&"view_from", plaque.global_position + plaque.global_transform.basis.z * 2.5), plaque.get_meta(&"view_to", plaque.global_position))

## Stand at `from` (floor point) looking at `target`.
func look_from(from: Vector3, target: Vector3) -> void:
	global_position = from
	var eye := from + Vector3(0, 1.6, 0)
	var d := target - eye
	rotation.y = atan2(-d.x, -d.z)
	_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	if camera:
		camera.rotation.x = _pitch

func nearest_demo() -> Node:
	var best: Node = null
	var best_d := 6.0
	var forward := -global_transform.basis.z
	for d: Node3D in get_tree().get_nodes_in_group(&"gallery_demo"):
		var to := d.global_position - global_position
		if forward.dot(to.normalized()) < 0.2:
			continue  # behind or beside: the other row's exhibit
		var dist := to.length() - 2.0 * forward.dot(to.normalized())
		if dist < best_d:
			best_d = dist
			best = d
	return best

func _physics_process(delta: float) -> void:
	camera.rotation.x = _pitch
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := SPEED * (2.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	var demo := nearest_demo()
	var plaque := _nearest_plaque()
	var text := ""
	if plaque:
		text = "%s  %s" % [plaque.number, plaque.title]
	if demo:
		text += ("\n" if text != "" else "") + "E：" + {0: "下一个参数值", 1: "暂停 / 继续扫动", 2: "拆开 / 合上"}[int(demo.mode)]
	hud_near.text = text

## The plaque of the exhibit being looked at: near, and in front of the camera.
func _nearest_plaque() -> Node3D:
	var best: Node3D = null
	var best_d := 7.0
	var forward := -global_transform.basis.z
	for p: Node3D in _plaques:
		var to := p.global_position - global_position
		var d := to.length() - 3.0 * forward.dot(to.normalized())
		if d < best_d:
			best_d = d
			best = p
	return best
