@tool
extends "res://interactables/FieldTool.gd"
const Passage := preload("res://interactables/PhotoPassage.gd")
@export_range(3, 35, 1, "suffix:m") var focus_range := 20.0
@export_range(1.5, 10.0, 0.1, "suffix:m") var paste_range := 6.5
const Negative := preload("PhotoNegative.gd")
var negative: Negative
var room: Node3D
var preview := Node3D.new()
var _paper := StandardMaterial3D.new()
var _image: ImageTexture
var _snapshot_id := 0

func _build_visuals() -> void:
	pocket_sized = true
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
	add_child(preview)
	preview.top_level = true
	preview.hide()
	var trim := _make_mat(Finish.valid, 0.5)
	for side in [-1, 1]:
		_add_box(preview, "Edge", Vector3(0.055, 2.58, 0.025), Vector3(side*1.18, 1.29, 0), trim)
		_add_box(preview, "Edge", Vector3(2.4, 0.055, 0.025), Vector3(0, 1.29+side*1.27, 0), trim)
	var print_mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.36, 2.58)
	print_mesh.mesh = quad
	print_mesh.material_override = _paper
	print_mesh.position = Vector3.UP * 1.29
	print_mesh.set_meta(&"whitebox_preserve", true)
	preview.add_child(print_mesh)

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

func wall() -> Dictionary:
	var eye := actor.camera.global_position
	var hit := ray(eye, eye-actor.camera.global_basis.z*(paste_range+5.0))
	if hit.is_empty() or not hit.collider is StaticBody3D or absf(hit.normal.y)>0.02:
		return {}
	var target := hit.collider.get_parent() as SmartWall3D
	if not target or target.wall_height < 2.65:
		return {}
	var n: Vector3 = hit.normal
	var pos: Vector3 = hit.position
	if actor.global_position.distance_to(pos)>paste_range or (actor.global_position-pos).dot(n)<0.18:
		return {}
	var start := target.to_global(target.start_point)
	var span := target.to_global(target.end_point) - start
	if span.length() < Negative.WIDTH or absf(span.y) > 0.01:
		return {}
	# Centre short panels automatically, allow sliding along longer walls.
	var along := (pos-start).dot(span.normalized())
	var margin := Negative.WIDTH * 0.5
	along = clampf(along, margin, span.length()-margin)
	pos = start + span.normalized()*along + n*target.wall_thickness*0.5
	for op in target.openings + target.detect_child_openings():
		if op.from < along+margin and op.to > along-margin:
			return {}
	var ground := ray(pos+n*0.48+Vector3.UP*0.3, pos+n*0.48-Vector3.UP*0.1, 1)
	if ground.is_empty() or ground.normal.y < 0.99 or absf(ground.position.y-pos.y)>0.08:
		return {}
	var pose := Transform3D(Basis.looking_at(-n), pos+n*0.025+Vector3.UP*0.018)
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Negative.WIDTH, Negative.HEIGHT, negative.depth+0.55)
	query.shape = box
	query.transform = pose.translated_local(Vector3(0, Negative.HEIGHT*0.5+0.02, (0.55-negative.depth)*0.5))
	query.exclude = [hit.collider.get_rid(), actor.get_rid()]
	query.collision_mask = 7
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return {}
	return {"pose": pose, "wall": target, "along": along}

func primary() -> void:
	if negative == null:
		var gate := subject()
		if not gate:
			level.runtime.toast("请从入口正面对准青色通道")
			return
		negative = Negative.new(gate, level)
		_snapshot_id += 1
		_image = null
		_paper.albedo_texture = null
		_paper.albedo_color = Finish.valid
		_capture(gate, _snapshot_id)
		level.runtime.toast("已拍下通道和 %d 件物品，瞄准空墙展开副本" % negative.objects.size())
		return
	var site := wall()
	if site.is_empty():
		level.runtime.toast("需要平整的实墙，墙后留出 %.1f 米空地" % negative.depth)
		return
	var pose: Transform3D = site.pose
	var target: SmartWall3D = site.wall
	target.register_opening(site.along-1.18, site.along+1.18, 0.0, 2.58)
	var end := pose * Vector3(0, 0, -negative.depth-0.55)
	var outside := ray(end+Vector3.UP*0.22, end-Vector3.UP*0.24, 1)
	room = negative.develop(level, pose, outside.is_empty() or outside.normal.y < 0.9)
	cancel()
	level.runtime.toast("副本已展开，走进去按 E 拿取物品或开关灯")

func _capture(gate: Passage, serial: int) -> void:
	# A single still, independent of mirror/portal recursion and the HUD.
	if DisplayServer.get_name() == "headless":
		return
	var view := SubViewport.new()
	view.size = Vector2i(640, 700)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var lens := Camera3D.new()
	view.add_child(lens)
	lens.cull_mask &= ~(1 << 19)
	var eye := actor.global_position + Vector3.UP * 1.56
	var toward := eye.direction_to(gate.entrance())
	lens.global_position = eye + toward * minf(0.62, eye.distance_to(gate.entrance())*0.25)
	lens.look_at(gate.entrance())
	lens.fov = clampf(rad_to_deg(2.0*atan2(1.55, lens.global_position.distance_to(gate.entrance()))), 14.0, 95.0)
	lens.near = 0.15
	lens.current = true
	await RenderingServer.frame_post_draw
	if serial == _snapshot_id:
		_image = ImageTexture.create_from_image(view.get_texture().get_image())
		_paper.albedo_texture = _image
		_paper.albedo_color = Color.WHITE
	view.queue_free()

func update_tool(_dt: float) -> void:
	preview.hide()
	if negative != null:
		var site := wall()
		if not site.is_empty():
			preview.global_transform = site.pose
			preview.visible = _aim.visible
		_aim.modulate = Finish.valid if not site.is_empty() else Finish.blocked
	else:
		var gate := subject()
		_aim.modulate = Finish.focus
		if gate:
			_aim.global_position = gate.entrance()
			_aim.modulate = Finish.valid

func on_fast_travel() -> void:
	# A captured passage can be pasted elsewhere in the gallery.
	preview.hide()

func cancel() -> void:
	negative = null
	_snapshot_id += 1
	preview.hide()

func hint() -> String:
	return "左键  贴在墙上     右键  放弃照片" if negative else "左键  拍摄青色通道     墙上展开独立副本"
