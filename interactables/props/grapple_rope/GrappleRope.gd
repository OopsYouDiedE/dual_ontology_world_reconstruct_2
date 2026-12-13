@tool
extends "res://interactables/FieldTool.gd"
## One unilateral length constraint. Slack leaves the actor ballistic.
@export_range(5, 30, 0.5, "suffix:m") var reach := 16.0
@export_range(1, 8, 0.1, "suffix:m/s") var reel_speed := 4.5
var attached := false
var anchor := Vector3.ZERO
var length_m := 0.0
var cargo: RigidBody3D
var _links: Array[MeshInstance3D] = []
var _tip: MeshInstance3D
var _line := Node3D.new()
var _endpoint: Node3D
var _auto_length := 0.0

func _build_visuals() -> void:
	wrist_mounted = true
	var rope := _make_mat(Finish.cord)
	var brass := Finish.hardware()
	for i in 6:
		_add_torus(model, "Coil", 0.116, 0.154, Vector3.UP * (0.023 + 0.037*i), rope)
	_add_box(model, "Strap", Vector3(0.32, 0.24, 0.04), Vector3.UP * 0.12, Finish.wood(Finish.hide_color))
	_add_torus(model, "Clip", 0.051, 0.079, Vector3(0, 0.27, 0), brass, Vector3(90, 0, 0))
	add_child(_line)
	for i in 16:
		_links.append(_add_box(_line, "Cord", Vector3(0.028, 0.028, 1), Vector3.ZERO, rope))
	_tip = _add_torus(_line, "Catch", 0.07, 0.11, Vector3.ZERO, brass, Vector3(90, 0, 0))
	_line.hide()

func target() -> Dictionary:
	var eye := actor.camera.global_position
	var dir := -actor.camera.global_basis.z
	var start := actor.global_position + Vector3.UP
	var best := 0.87
	var result := {}
	# Large, visible brass rings get a forgiving cone, never through a wall.
	for ring: Node3D in get_tree().get_nodes_in_group(&"rope_ring"):
		var p := ring.global_position
		var score := dir.dot(eye.direction_to(p))
		if score > best and p.distance_to(start) <= reach and ray(start, p, 1).is_empty() and ray(eye, p, 1).is_empty():
			best = score
			result = {"point": p, "node": ring}
	var hit := ray(eye, eye + dir * (reach + 5.0))
	if not hit.is_empty() and start.distance_to(hit.position) <= reach:
		if hit.collider is RigidBody3D and not hit.collider.freeze and (hit.collider.has_method("get_radius") or hit.collider.has_method("get_crate_dimension")):
			if ray(start, hit.position, 1).is_empty():
				return {"point": hit.position, "node": hit.collider}
		elif result.is_empty() and hit.collider is StaticBody3D and hit.position.y > start.y + 0.8:
			var point: Vector3 = hit.position + hit.normal * 0.06
			if ray(start, point, 1).is_empty():
				return {"point": point, "node": hit.collider}
	return result

func primary() -> void:
	if attached:
		cancel()
		return
	var aim := target()
	if aim.is_empty():
		level.runtime.toast("瞄准高处的铜环、墙面或地上的木箱")
		return
	_endpoint = aim.node
	cargo = _endpoint as RigidBody3D
	anchor = aim.point
	var delta_anchor := anchor - actor.global_position - Vector3.UP
	length_m = maxf(1.0, delta_anchor.length() - 0.5)
	if not cargo:
		# Pull toward a swing radius that clears the takeoff floor.
		_auto_length = clampf(delta_anchor.y - 0.9, 1.25, length_m)
		actor.velocity = delta_anchor.normalized() * 6.2 + Vector3.UP * 5.6
	attached = true
	_line.show()

func handle_event(event: InputEvent) -> bool:
	if attached and event is InputEventKey and event.keycode == KEY_CTRL:
		return true
	if attached and event.is_action_pressed("jump"):
		if not cargo:
			actor.velocity.y = maxf(actor.velocity.y, 4.3)
		cancel()
		return true
	return super.handle_event(event)

func cancel() -> void:
	attached = false
	cargo = null
	_endpoint = null
	_line.hide()

func assist_motion(wish: Vector3, dt: float) -> void:
	if not attached:
		return
	if not is_instance_valid(_endpoint) or (cargo != null and cargo.freeze):
		cancel()
		return
	var chest := actor.global_position + Vector3.UP
	if cargo:
		anchor = cargo.to_global(cargo.center_of_mass)
	var diff := anchor - chest
	var dist := diff.length()
	if dist > reach + 1.5 or not ray(chest, anchor, 1).is_empty():
		cancel()
		return
	var dir := diff.normalized()
	if cargo:
		if dist < 1.6:
			cargo.linear_velocity *= 0.12
			cancel()
			return
		cargo.sleeping = false
		cargo.linear_velocity = cargo.linear_velocity.move_toward(-dir * minf(8.0, dist * 2.0), 30.0 * dt)
		length_m = dist
		return
	var reel := float(Input.is_key_pressed(KEY_SHIFT)) - float(Input.is_key_pressed(KEY_CTRL))
	if reel != 0.0:
		_auto_length = 0.0
	elif _auto_length > 0.0:
		length_m = move_toward(length_m, _auto_length, 10.0 * dt)
	length_m = clampf(length_m - reel * reel_speed * dt, 1.0, reach)
	actor.velocity += wish.slide(dir) * 22.0 * dt
	var tension := (dist - length_m) / maxf(dt, 0.001)
	actor.velocity += dir * maxf(0.0, minf(tension, 10.0) - actor.velocity.dot(dir))
	actor.velocity = actor.velocity.limit_length(14.0)

func update_tool(_dt: float) -> void:
	if not attached:
		var aim := target()
		if not aim.is_empty():
			_aim.global_position = aim.point
		_aim.modulate = Finish.valid if not aim.is_empty() else Finish.focus
		return
	_aim.hide()
	var a := model.global_position + Vector3.UP * 0.25
	var last := a
	var sag := minf(2.0, maxf(0.0, length_m - a.distance_to(anchor)) * 0.48)
	for i in _links.size():
		var t := float(i + 1) / _links.size()
		var point := a.lerp(anchor, t) + Vector3.DOWN * (4.0 * t * (1.0 - t) * sag)
		var link := _links[i]
		link.global_position = last.lerp(point, 0.5)
		var dir := last.direction_to(point)
		if dir.length_squared() > 0.1:
			link.look_at(point, Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP)
			link.scale.z = maxf(0.001, last.distance_to(point))
		last = point
	_tip.global_position = anchor

func hint() -> String:
	return "WASD  荡绳     Shift / Ctrl  收放     空格  跳离     右键  松开" if attached else "左键  钩住铜环 / 拉回箱球     右键  松开"
