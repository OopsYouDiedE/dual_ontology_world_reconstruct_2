@tool
extends "res://interactables/FieldTool.gd"
const Passage := preload("res://interactables/PhotoPassage.gd")
@export_range(3, 35, 1, "suffix:m") var focus_range := 20.0
@export_range(1.5, 10.0, 0.1, "suffix:m") var paste_range := 6.5
var negative: Passage
var route: Passage
var poster := Node3D.new()
var preview := Node3D.new()
var _paper := StandardMaterial3D.new()
var _image: ImageTexture
var _snapshot_id := 0
var _armed := false
var _traveler: ShoulderPlayer3D

func _build_visuals() -> void:
	var brass := Finish.hardware()
	var dark := _make_mat(Finish.iron)
	_add_box(model, "Bellows", Vector3(0.34, 0.23, 0.17), Vector3.UP*0.119, Finish.wood(Finish.hide_color))
	for y in [0.012, 0.24]:
		_add_box(model, "Trim", Vector3(0.35, 0.024, 0.18), Vector3.UP*y, brass)
	for i in 4:
		_add_cyl(model, "Lens", 0.084, 0.084, 0.033, Vector3(0, 0.12, -0.09-i*0.032), brass if i%2 else dark, 24, Vector3(90, 0, 0))
	_add_cyl(model, "Glass", 0.068, 0.068, 0.012, Vector3(0, 0.12, -0.206), _make_mat(Finish.valid), 24, Vector3(90, 0, 0))
	_add_box(model, "Finder", Vector3(0.12, 0.062, 0.072), Vector3(0, 0.277, 0), dark)
	_paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paper.albedo_color = Finish.valid
	for frame in [preview, poster]:
		add_child(frame)
		frame.top_level = true
		frame.hide()
		var trim := _make_mat(Finish.valid, 0.5) if frame == preview else _make_mat(Finish.porcelain)
		for side in [-1, 1]:
			_add_box(frame, "Edge", Vector3(0.055, 2.25, 0.025), Vector3(side*0.74, 1.125, 0), trim)
			_add_box(frame, "Edge", Vector3(1.53, 0.055, 0.025), Vector3(0, 1.125+side*1.10, 0), trim)
	var print_mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.45, 2.16)
	print_mesh.mesh = quad
	print_mesh.material_override = _paper
	print_mesh.position = Vector3.UP * 1.125
	print_mesh.set_meta(&"whitebox_preserve", true)
	poster.add_child(print_mesh)

func subject() -> Passage:
	var cam := actor.camera
	var best := 0.925
	var found: Passage
	for gate: Passage in get_tree().get_nodes_in_group(&"photo_passage"):
		if gate.to_local(actor.global_position).z < 0.25:
			continue
		var entry := gate.entrance()
		var score := -cam.global_basis.z.dot(cam.global_position.direction_to(entry))
		if score > best and actor.global_position.distance_to(entry) <= focus_range and ray(cam.global_position, entry, 1).is_empty():
			best = score
			found = gate
	return found

func _clear(feet: Vector3, player: ShoulderPlayer3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = CapsuleShape3D.new()
	q.shape.radius = 0.38
	q.shape.height = 1.9
	q.transform.origin = feet + Vector3.UP
	q.collision_mask = 5
	q.exclude = [player.get_rid()]
	var space := get_world_3d().direct_space_state
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP*0.15, feet-Vector3.UP*0.26, 1))
	return not ground.is_empty() and ground.normal.y > 0.95 and space.intersect_shape(q, 1).is_empty()

func wall() -> Variant:
	var eye := actor.camera.global_position
	var hit := ray(eye, eye-actor.camera.global_basis.z*(paste_range+5.0))
	if hit.is_empty() or not hit.collider is StaticBody3D or absf(hit.normal.y)>0.02:
		return null
	var n: Vector3 = hit.normal
	var pos: Vector3 = hit.position
	if actor.global_position.distance_to(pos)>paste_range or (actor.global_position-pos).dot(n)<0.18:
		return null
	var base := ray(pos+n*0.38+Vector3.UP*0.12, pos+n*0.38-Vector3.UP*3.3, 1)
	if base.is_empty() or base.normal.y < 0.99:
		return null
	pos.y = base.position.y + 0.02
	var pose := Transform3D(Basis.looking_at(-n), pos+n*0.035)
	for x in [-0.75, 0.0, 0.75]:
		for y in [0.14, 1.1, 2.22]:
			var p: Vector3 = pos + pose.basis.x*x + Vector3.UP*y
			var sample := ray(p+n*0.3, p-n*0.08, 1)
			if sample.is_empty() or sample.position.distance_to(p)>0.045 or sample.normal.dot(n)<0.99:
				return null
	if not _clear(pos+n*0.56, actor):
		return null
	return pose

func primary() -> void:
	if not is_instance_valid(negative):
		negative = subject()
		if not is_instance_valid(negative):
			level.runtime.toast("请从入口正面对准青色通道")
			return
		_snapshot_id += 1
		_image = null
		_capture(negative, _snapshot_id)
		level.runtime.toast("已拍下通道，找一面平整的墙贴上照片")
		return
	var pose = wall()
	if pose == null or not _clear(negative.destination(), actor):
		level.runtime.toast("需要能站人的完整墙面和畅通的出口")
		return
	route = negative
	negative = null
	_traveler = actor
	poster.global_transform = pose
	_paper.albedo_texture = _image
	_paper.albedo_color = Color.WHITE if _image else Finish.valid
	poster.show()
	preview.hide()
	_armed = true
	level.runtime.toast("走入照片，直接抵达通道另一端")

func _capture(gate: Passage, serial: int) -> void:
	# A single still, independent of mirror/portal recursion and the HUD.
	if DisplayServer.get_name() == "headless":
		return
	var view := SubViewport.new()
	view.size = Vector2i(512, 768)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var lens := Camera3D.new()
	view.add_child(lens)
	lens.cull_mask &= ~(1 << 19)
	var eye := actor.global_position + Vector3.UP * 1.56
	var toward := eye.direction_to(gate.entrance())
	lens.global_position = eye + toward * minf(0.62, eye.distance_to(gate.entrance())*0.25)
	lens.look_at(gate.entrance())
	lens.fov = clampf(rad_to_deg(2.0*atan2(2.35, lens.global_position.distance_to(gate.entrance()))), 14.0, 95.0)
	lens.near = 0.15
	lens.current = true
	await RenderingServer.frame_post_draw
	if serial == _snapshot_id:
		_image = ImageTexture.create_from_image(view.get_texture().get_image())
		if negative == null and route == gate:
			_paper.albedo_texture = _image
			_paper.albedo_color = Color.WHITE
	view.queue_free()

func update_tool(_dt: float) -> void:
	preview.hide()
	if is_instance_valid(negative):
		var frame = wall()
		if frame != null:
			preview.global_transform = frame
			preview.visible = _aim.visible
		_aim.modulate = Finish.valid if frame != null else Finish.blocked
	else:
		var gate := subject()
		_aim.modulate = Finish.focus
		if gate:
			_aim.global_position = gate.entrance()
			_aim.modulate = Finish.valid

func _physics_process(_dt: float) -> void:
	if Engine.is_editor_hint() or not poster.visible or not is_instance_valid(_traveler) or not is_instance_valid(route):
		return
	var p := _traveler
	var local := poster.to_local(p.global_position)
	if local.z > 0.78 or absf(local.x)>0.83:
		_armed = true
		return
	if not _armed or local.z<0 or local.z>0.59 or absf(local.x)>0.68 or absf(local.y)>0.55:
		return
	if p.state != ShoulderPlayer3D.EXPLORE or p.is_mounted_on_prop() or p.is_riding_ball() or level._has_active_modal():
		return
	if Vector3.FORWARD.rotated(Vector3.UP, p.yaw).dot(-poster.global_basis.z)<0.38:
		return
	_armed = false
	if not _clear(route.destination(), p):
		level.runtime.toast("出口被挡住了，清理后再走进照片")
		return
	if is_instance_valid(p.field_tool):
		p.field_tool.cancel()
	var turn := Basis(Vector3.UP, route.global_basis.get_euler().y - p.yaw)
	p.teleport_by(Transform3D(turn, route.destination()-turn*p.global_position))
	p.pitch = deg_to_rad(-6.0)

func on_fast_travel() -> void:
	# A captured passage can be pasted elsewhere in the gallery.
	preview.hide()

func cancel() -> void:
	negative = null
	_snapshot_id += 1
	preview.hide()

func hint() -> String:
	return "左键  贴在墙上     右键  放弃照片" if negative else "左键  拍摄青色通道     走进已贴的照片穿越"
