@tool
extends "res://world/structure/StructurePiece3D.gd"

## SmartStair3D: Godot 4.7 @tool parametric stair generator.
## Dual handle stretch (start_point -> end_point), auto step calculation based on
## standard 0.18m rise, chamfered treads, smooth ramp collision, and optional
## synchronized SmartRailing3D on left and/or right sides.

signal stair_rebuilt()

@export var start_point: Vector3 = Vector3.ZERO:
	set(v):
		start_point = v
		shape_changed()

@export var end_point: Vector3 = Vector3(3.0, 2.0, 0.0):
	set(v):
		end_point = v
		shape_changed()

@export_range(0.6, 5.0, 0.1) var stair_width: float = 1.2:
	set(v):
		stair_width = maxf(0.5, v)
		shape_changed()

@export_range(0.12, 0.25, 0.01) var standard_step_height: float = 0.18:
	set(v):
		standard_step_height = maxf(0.05, v)
		_queue_rebuild()

@export_range(0.02, 0.1, 0.01) var tread_thickness: float = 0.04:
	set(v):
		tread_thickness = maxf(0.005, v)
		_queue_rebuild()

@export_range(0.01, 0.05, 0.005) var tread_nosing: float = 0.03:
	set(v):
		tread_nosing = maxf(0.0, v)
		_queue_rebuild()

@export_group("Railings")
@export var has_left_railing: bool = false:
	set(v):
		has_left_railing = v
		_queue_rebuild()

@export var has_right_railing: bool = false:
	set(v):
		has_right_railing = v
		_queue_rebuild()

@export_group("Materials")
@export var stair_material: Material:
	set(v):
		stair_material = v
		_update_materials()

@export var railing_material: Material:
	set(v):
		railing_material = v
		_update_materials()

var _rebuild_pending: bool = false

func _queue_rebuild() -> void:
	mesh_changed()

# ── StructurePiece3D interface ────────────────────────────────────────────────

func plan_kind() -> String:
	return "stair"

func shape_key() -> Array:
	return [start_point, end_point, stair_width]

func plan_outline() -> PackedVector2Array:
	var a := to_plan(start_point)
	var b := to_plan(end_point)
	var dir := b - a
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	var side := dir.orthogonal().normalized() * stair_width * 0.5
	return PackedVector2Array([a + side, b + side, b - side, a - side])

func plan_handles() -> Array:
	return [{"id": &"start", "position": to_plan(start_point)}, {"id": &"end", "position": to_plan(end_point)}]

func set_plan_handle(id: StringName, plan_position: Vector2) -> void:
	if absf(to_scope().basis.determinant()) < 1e-6:
		return
	match id:
		&"start": start_point = from_plan(plan_position, start_point.y)
		&"end": end_point = from_plan(plan_position, end_point.y)

func handle_height(id: StringName) -> float:
	return (start_point if id == &"start" else end_point).y

func snap_targets() -> PackedVector2Array:
	return PackedVector2Array([to_plan(start_point), to_plan(end_point)])

# The controller slides over a wedge. Foot IK needs the top of each visible tread.
func tread_contact(world_hit: Vector3) -> Vector3:
	var foot := start_point if start_point.y <= end_point.y else end_point
	var head := end_point if start_point.y <= end_point.y else start_point
	var run := (head - foot).slide(Vector3.UP)
	var count := maxi(1, roundi((head.y - foot.y) / maxf(0.05, standard_step_height)))
	var point := to_local(world_hit)
	var along := (point - foot).dot(run.normalized()) + tread_nosing
	var index := clampi(floori(along * count / maxf(run.length(), 0.2)), 0, count - 1)
	point.y = lerpf(foot.y, head.y, float(index + 1) / count)
	return to_global(point)


func rebuild() -> void:
	_rebuild_pending = false
	var foot := start_point if start_point.y <= end_point.y else end_point
	var head := end_point if start_point.y <= end_point.y else start_point
	var total_rise := head.y - foot.y
	var horizontal_vec := Vector3(head.x - foot.x, 0, head.z - foot.z)
	var run_length := horizontal_vec.length()
	var visual_root := get_node_or_null("VisualRoot") as Node3D
	if visual_root == null:
		visual_root = Node3D.new()
		visual_root.name = "VisualRoot"
		add_child(visual_root)

	var collision_root := get_node_or_null("CollisionRoot") as StaticBody3D
	var can_collide := not is_inside_tree() or absf(global_transform.basis.determinant()) >= 1e-6
	if collision_root == null and can_collide:
		collision_root = StaticBody3D.new()
		collision_root.name = "CollisionRoot"
		collision_root.collision_layer = 1
		collision_root.collision_mask = 0
		add_child(collision_root)

	for c in visual_root.get_children():
		visual_root.remove_child(c)
		c.queue_free()
	if collision_root != null:
		for c in collision_root.get_children():
			collision_root.remove_child(c)
			c.queue_free()

	if run_length < 0.2 or absf(total_rise) < 0.1:
		return

	var step_count := maxi(1, int(round(absf(total_rise) / standard_step_height)))
	var actual_step_height := total_rise / float(step_count)
	var step_depth := run_length / float(step_count)

	var dir := horizontal_vec.normalized()
	var normal := Vector3(-dir.z, 0, dir.x).normalized()
	var half_width := stair_width * 0.5

	# 1. Build Treads & Risers Mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var dummy_col := PackedVector3Array()

	for i in range(step_count):
		# start_point already contains world elevation; add only the relative rise.
		var step_start_h := float(i) * actual_step_height
		var step_top_h := step_start_h + actual_step_height
		var x0 := float(i) * step_depth
		var x1 := float(i + 1) * step_depth

		# Riser (vertical face)
		var r_b0 := foot + dir * x0 - normal * half_width + Vector3.UP * step_start_h
		var r_b1 := foot + dir * x0 + normal * half_width + Vector3.UP * step_start_h
		var r_t1 := foot + dir * x0 + normal * half_width + Vector3.UP * step_top_h
		var r_t0 := foot + dir * x0 - normal * half_width + Vector3.UP * step_top_h
		_add_quad(st, dummy_col, r_b0, r_t0, r_t1, r_b1)

		# Tread (horizontal surface with nosing overhang)
		var t_f0 := foot + dir * (x0 - tread_nosing) - normal * half_width + Vector3.UP * step_top_h
		var t_f1 := foot + dir * (x0 - tread_nosing) + normal * half_width + Vector3.UP * step_top_h
		var t_b1 := foot + dir * x1 + normal * half_width + Vector3.UP * step_top_h
		var t_b0 := foot + dir * x1 - normal * half_width + Vector3.UP * step_top_h
		_add_quad(st, dummy_col, t_f0, t_b0, t_b1, t_f1)

		# Tread front lip
		var lip_b0 := t_f0 - Vector3.UP * tread_thickness
		var lip_b1 := t_f1 - Vector3.UP * tread_thickness
		_add_quad(st, dummy_col, lip_b0, t_f0, t_f1, lip_b1)

		# Close the flanks down to the base of the existing solid ramp collider.
		var l0 := foot + dir*x0 - normal*half_width
		var l1 := foot + dir*x1 - normal*half_width
		var r0 := foot + dir*x0 + normal*half_width
		var r1 := foot + dir*x1 + normal*half_width
		_add_quad(st,dummy_col,l0,l1,t_b0,r_t0)
		_add_quad(st,dummy_col,r1,r0,r_t1,t_b1)
		_add_quad(st,dummy_col,l0,r0,r1,l1)
		if i == step_count-1: _add_quad(st,dummy_col,l1,r1,t_b1,t_b0)

	st.generate_normals()
	var stair_mesh := st.commit()
	var stair_inst := MeshInstance3D.new()
	stair_inst.name = "StairMesh"
	stair_inst.mesh = stair_mesh
	if stair_material != null:
		stair_inst.material_override = stair_material
	visual_root.add_child(stair_inst)

	# 2. Ramp Collision Body (smooth wedge)
	var p_bot_l := foot - normal * half_width
	var p_bot_r := foot + normal * half_width
	var p_top_l := foot + dir * run_length - normal * half_width + Vector3.UP * total_rise
	var p_top_r := foot + dir * run_length + normal * half_width + Vector3.UP * total_rise
	var p_base_top_l := foot + dir * run_length - normal * half_width
	var p_base_top_r := foot + dir * run_length + normal * half_width

	var ramp_faces := PackedVector3Array([
		# Top slope
		p_bot_l, p_top_l, p_top_r,
		p_bot_l, p_top_r, p_bot_r,
		# Bottom base
		p_bot_l, p_bot_r, p_base_top_r,
		p_bot_l, p_base_top_r, p_base_top_l,
		# Back vertical face
		p_base_top_l, p_base_top_r, p_top_r,
		p_base_top_l, p_top_r, p_top_l,
		# Left side triangle
		p_bot_l, p_base_top_l, p_top_l,
		# Right side triangle
		p_bot_r, p_top_r, p_base_top_r
	])
	if collision_root != null:
		var ramp_shape := ConcavePolygonShape3D.new()
		ramp_shape.set_faces(ramp_faces)
		var col_shape := CollisionShape3D.new()
		col_shape.name = "RampCollision"
		col_shape.shape = ramp_shape
		collision_root.add_child(col_shape)

	# 3. Synchronized Railings
	_sync_railings(half_width, normal)

	_update_materials()
	stair_rebuilt.emit()

func _sync_railings(half_width: float, normal: Vector3) -> void:
	var left_railing := get_node_or_null("LeftRailing") as SmartRailing3D
	if has_left_railing:
		if left_railing == null:
			left_railing = SmartRailing3D.new()
			left_railing.name = "LeftRailing"
			add_child(left_railing)
		var pts := PackedVector3Array([
			start_point - normal * half_width,
			end_point - normal * half_width
		])
		left_railing.set_points(pts)
		if railing_material != null:
			left_railing.railing_material = railing_material
	elif left_railing != null:
		left_railing.queue_free()

	var right_railing := get_node_or_null("RightRailing") as SmartRailing3D
	if has_right_railing:
		if right_railing == null:
			right_railing = SmartRailing3D.new()
			right_railing.name = "RightRailing"
			add_child(right_railing)
		var pts := PackedVector3Array([
			start_point + normal * half_width,
			end_point + normal * half_width
		])
		right_railing.set_points(pts)
		if railing_material != null:
			right_railing.railing_material = railing_material
	elif right_railing != null:
		right_railing.queue_free()

func _add_quad(st: SurfaceTool, col: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	col.append(a); col.append(b); col.append(c)
	col.append(a); col.append(c); col.append(d)

func _update_materials() -> void:
	var visual := get_node_or_null("VisualRoot")
	if visual != null and stair_material != null:
		var stair_mesh := visual.get_node_or_null("StairMesh") as MeshInstance3D
		if stair_mesh != null:
			stair_mesh.material_override = stair_material
	var left_railing := get_node_or_null("LeftRailing") as SmartRailing3D
	if left_railing != null and railing_material != null:
		left_railing.railing_material = railing_material
	var right_railing := get_node_or_null("RightRailing") as SmartRailing3D
	if right_railing != null and railing_material != null:
		right_railing.railing_material = railing_material
