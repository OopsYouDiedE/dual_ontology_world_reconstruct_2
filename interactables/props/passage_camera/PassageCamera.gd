@tool
extends "res://interactables/FieldTool.gd"
const Passage := preload("res://interactables/PhotoPassage.gd")
@export_range(3, 35, 1, "suffix:m") var focus_range := 20.0
@export_range(1.5, 10.0, 0.1, "suffix:m") var paste_range := 6.5
const Negative := preload("PhotoNegative.gd")
const Frame := preload("PhotoFrame.gd")
var negative: Negative
var room: Node3D
var preview := Node3D.new()
var framed := false
var _frame: Frame
var _aspect := 1.0
var _paper := StandardMaterial3D.new()
var _image: ImageTexture
var _snapshot_id := 0
var _focus: Node3D
var _focus_delay := 0.0
var _exposing := false

func _build_visuals() -> void:
	pocket_sized = true
	var brass := Finish.hardware()
	var dark := _make_mat(Finish.iron)
	_aim.pixel_size = 0.0021
	_add_box(model, "Bellows", Vector3(0.34, 0.23, 0.17), Vector3.UP*0.119, Finish.wood(Finish.hide_color))
	_add_box(model, "Grip", Vector3(0.048, 0.18, 0.066), Vector3(0.154, 0.119, 0.06), dark)
	for y in [0.012, 0.24]:
		_add_box(model, "Trim", Vector3(0.35, 0.024, 0.18), Vector3.UP*y, brass)
	for i in 4:
		_add_cyl(model, "Lens", 0.084, 0.084, 0.033, Vector3(0, 0.12, -0.09-i*0.032), brass if i%2 else dark, 24, Vector3(90, 0, 0))
	_add_cyl(model, "Glass", 0.068, 0.068, 0.012, Vector3(0, 0.12, -0.206), _make_mat(Finish.valid), 24, Vector3(90, 0, 0))
	_add_box(model, "Finder", Vector3(0.12, 0.062, 0.072), Vector3(0, 0.277, 0), dark)
	_paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paper.albedo_color = Color.GRAY
	add_child(preview)
	preview.top_level = true
	preview.hide()
	var trim := _make_mat(Color.WHITE, 0.5)
	trim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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

func hand_target() -> Vector3:
	return model.to_global(Vector3(0.16, 0.12, 0.08))


func photo_preview() -> Texture2D:
	return _image if negative else null


func photo_caption() -> String:
	if framed:
		return "黑白照片"
	return "可进入 · %d 件物品" % negative.objects.size()


func subject() -> Passage:
	var cam := actor.camera
	var best := 0.925
	var found: Passage
	for gate: Passage in get_tree().get_nodes_in_group(&"photo_passage"):
		if gate.to_local(actor.global_position).z < 0.25:
			continue
		var entry := gate.entrance()
		var score := -cam.global_basis.z.dot(cam.global_position.direction_to(entry))
		if score > best and actor.global_position.distance_to(entry) <= focus_range and ray(cam.global_position, entry, 1).is_empty() and ray(_eye(), entry, 1).is_empty():
			best = score
			found = gate
	return found


func _eye() -> Vector3:
	return actor.global_position + Vector3.UP * (1.56 - actor._crouch_t * 0.38)


func _focus_target() -> Node3D:
	var gate := subject()
	if gate:
		return gate
	var cam := actor.camera
	var best := 0.964
	var target: Node3D
	var eye := _eye()
	for node in level.get_children():
		if not Negative.can_copy(node):
			continue
		var point := Negative.focus_point(node)
		var distance := eye.distance_to(point)
		if distance > focus_range or (point - eye).dot(-cam.global_basis.z) <= 0.15:
			continue
		var score := -cam.global_basis.z.dot(cam.global_position.direction_to(point))
		if score <= best:
			continue
		if not _visible_from(eye, point, node) or not _visible_from(cam.global_position, point, node):
			continue
		best = score
		target = node
	return target


func _visible_from(origin: Vector3, point: Vector3, target: Node3D) -> bool:
	var hit := ray(origin, point)
	return hit.is_empty() or hit.collider == target or target.is_ancestor_of(hit.collider)


func _focus_name() -> String:
	if _focus is Passage:
		return "通道"
	if _focus is Crate:
		return "木箱"
	if _focus is BallProp:
		return "球"
	if _focus is SwivelChairProp:
		return "转椅"
	if _focus is RollingBarrelProp:
		return "木桶"
	return "台灯"


func wall() -> Dictionary:
	if not negative:
		return {}
	var eye := actor.camera.global_position
	var hit := ray(eye, eye-actor.camera.global_basis.z*(paste_range+5.0))
	if hit.is_empty() or not hit.collider is StaticBody3D or absf(hit.normal.y)>0.02:
		return {}
	var target := hit.collider.get_parent() as SmartWall3D
	if not target or target.wall_height < (1.55 if framed else 2.65):
		return {}
	var n: Vector3 = hit.normal
	var pos: Vector3 = hit.position
	if actor.global_position.distance_to(pos)>paste_range or (actor.global_position-pos).dot(n)<0.18:
		return {}
	var start := target.to_global(target.start_point)
	var span := target.to_global(target.end_point) - start
	var margin := _frame.half_width + 0.035 if framed else Negative.WIDTH * 0.5
	if span.length() < margin * 2.0 or absf(span.y) > 0.01 or absf(span.normalized().dot(n)) > 0.02:
		return {}
	# Centre short panels automatically, allow sliding along longer walls.
	var along := (pos-start).dot(span.normalized())
	along = clampf(along, margin, span.length()-margin)
	pos = start + span.normalized()*along + n*target.wall_thickness*0.5
	for op in target.openings + target.detect_child_openings():
		if op.from < along+margin and op.to > along-margin:
			return {}
	for picture: Frame in get_tree().get_nodes_in_group(&"photo_prints"):
		if picture.overlaps(target, along, margin):
			return {}
	if framed:
		var height := clampf(hit.position.y-start.y, 0.85, target.wall_height - 0.7)
		var print_pose := Transform3D(Basis.looking_at(-n), pos+n*0.018+Vector3.UP*height)
		return {"pose": print_pose, "wall": target, "along": along}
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

func handle_event(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and negative and negative.depth > 0.0:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_R:
			framed = not framed
			update_tool(0.0)
			return true
	return super.handle_event(event)


func primary() -> void:
	if negative == null:
		_focus = _focus_target()
		var gate := _focus as Passage
		var heading := -actor.camera.global_basis.z.slide(Vector3.UP).normalized()
		if heading.is_zero_approx():
			heading = Vector3.FORWARD.rotated(Vector3.UP, actor.yaw)
		negative = Negative.new(gate, level, _focus, heading, _eye())
		framed = not gate and negative.objects.is_empty()
		if framed:
			negative.depth = 0.0
		_aspect = 16.0/9.0 if framed else 2.36/2.58
		_snapshot_id += 1
		_image = null
		_paper.albedo_texture = null
		_paper.albedo_color = Color.GRAY
		_frame = Frame.new(_paper, _aspect)
		add_child(_frame)
		_frame.top_level = true
		_frame.hide()
		_capture(_focus, _snapshot_id)
		level.runtime.toast("已拍下风景，对准空墙挂照片" if framed else "已拍下%s，共 %d 件物品。对准空墙展开空间" % [_focus_name(), negative.objects.size()])
		return
	if _exposing:
		return
	var site := wall()
	if site.is_empty():
		level.runtime.toast("靠近没有门窗和相框的空墙" if framed else "需要平整的实墙，墙后留出 %.1f 米空地。按 R 可改挂照片" % negative.depth)
		return
	if framed:
		# Each print retains its own material even after taking another shot.
		var picture := Frame.new(_paper.duplicate(), _aspect)
		picture.hang(level, site)
		cancel()
		level.runtime.toast("照片已挂好")
		return
	var pose: Transform3D = site.pose
	var target: SmartWall3D = site.wall
	target.register_opening(site.along-1.18, site.along+1.18, 0.0, 2.58)
	var end := pose * Vector3(0, 0, -negative.depth-0.55)
	var outside := ray(end+Vector3.UP*0.22, end-Vector3.UP*0.24, 1)
	room = negative.develop(level, pose, outside.is_empty() or outside.normal.y < 0.9)
	cancel()
	level.runtime.toast("空间已展开，走进去按 E 操作副本")

func _capture(target: Node3D, serial: int) -> void:
	# A single still, independent of mirror/portal recursion and the HUD.
	if DisplayServer.get_name() == "headless":
		return
	_exposing = true
	var view := SubViewport.new()
	view.size = Vector2i(960, 540) if framed else Vector2i(640, 700)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var lens := Camera3D.new()
	view.add_child(lens)
	lens.cull_mask &= ~(1 << 19)
	var eye := _eye()
	var aim := eye - actor.camera.global_basis.z * 5.0
	if target is Passage:
		aim = target.entrance()
	elif target:
		aim = Negative.focus_point(target)
	var toward := eye.direction_to(aim)
	var offset := minf(0.62, eye.distance_to(aim)*0.25)
	var near_wall := ray(eye, eye + toward * (offset + 0.18), 1)
	if near_wall:
		offset = maxf(0.0, eye.distance_to(near_wall.position) - 0.19)
	lens.global_position = eye + toward * offset
	lens.look_at(aim)
	lens.fov = actor.camera.fov if framed else clampf(rad_to_deg(2.0*atan2(1.65, lens.global_position.distance_to(aim))), 14.0, 95.0)
	lens.near = 0.15
	lens.current = true
	await RenderingServer.frame_post_draw
	if serial == _snapshot_id:
		_exposing = false
		var still := view.get_texture().get_image()
		still.convert(Image.FORMAT_L8)
		still.convert(Image.FORMAT_RGB8)
		_image = ImageTexture.create_from_image(still)
		_paper.albedo_texture = _image
		_paper.albedo_color = Color.WHITE
	view.queue_free()

func update_tool(dt: float) -> void:
	preview.hide()
	if _frame:
		_frame.hide()
	if negative != null:
		var site := wall()
		if not site.is_empty():
			var guide: Node3D = _frame if framed else preview
			guide.global_transform = site.pose
			guide.visible = _aim.visible
		_aim.modulate = Finish.valid if not site.is_empty() else Finish.blocked
	else:
		_focus_delay -= dt
		if _focus_delay <= 0.0:
			_focus_delay = 0.065
			_focus = _focus_target()
		_aim.modulate = Finish.focus
		if is_instance_valid(_focus):
			_aim.global_position = _focus.entrance() if _focus is Passage else Negative.focus_point(_focus)
			_aim.modulate = Finish.valid

func on_fast_travel() -> void:
	# A captured passage can be pasted elsewhere in the gallery.
	preview.hide()
	if _frame:
		_frame.hide()
	_focus_delay = 0.0

func cancel() -> void:
	negative = null
	framed = false
	_exposing = false
	_focus_delay = 0.0
	_focus = null
	if _frame:
		_frame.hide()
		_frame.queue_free()
		_frame = null
	_paper.albedo_texture = null
	_image = null
	_snapshot_id += 1
	preview.hide()

func hint() -> String:
	if negative:
		var use := "左键  挂到墙上" if framed else "左键  在空墙展开空间"
		if negative.depth > 0:
			use += "     R  展开空间" if framed else "     R  改挂照片"
		if not preview.visible and not _frame.visible and level.has_method("photo_wall_hint"):
			var direction: String = level.photo_wall_hint()
			if not direction.is_empty():
				use += "     " + direction
		return use + "     右键  放弃照片"
	if is_instance_valid(_focus):
		return "左键  拍下%s和周围物品     青色取景点可复制" % _focus_name()
	return "左键  拍风景照     试着瞄准球、木箱、台灯、转椅或木桶"
