class_name MonolithicStairBuilder
extends RefCounted
## Builds unified monolithic stair flights (single ArrayMesh + single smooth ramp collider).
## Never spawns individual per-step BoxMesh/MeshInstance3D child nodes.


static func build_flight(
	parent: Node3D,
	owner_root: Node,
	flight_name: String,
	p_start: Vector3,
	p_end: Vector3,
	width: float,
	step_count: int,
	body_mat: Material,
	nose_mat: Material = null,
	with_ramp_collider: bool = true,
	collider_width: float = -1.0
) -> Node3D:
	var grp := Node3D.new()
	grp.name = flight_name
	grp.set_meta("whitebox_preserve", true)
	parent.add_child(grp)
	grp.owner = owner_root

	var foot := p_start if p_start.y <= p_end.y else p_end
	var head := p_end if p_start.y <= p_end.y else p_start
	var total_rise := head.y - foot.y
	var horiz := Vector3(head.x - foot.x, 0.0, head.z - foot.z)
	var run_len := horiz.length()
	if run_len < 0.1 or absf(total_rise) < 0.05 or step_count < 1:
		return grp

	var dir := horiz.normalized()
	var right := Vector3(-dir.z, 0.0, dir.x).normalized()
	var half_w := width * 0.5
	var step_rise := total_rise / float(step_count)
	var step_run := run_len / float(step_count)
	var slab_thick := 0.18

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	for i in range(step_count):
		var x0 := float(i) * step_run
		var x1 := float(i + 1) * step_run
		var y0 := float(i) * step_rise
		var y1 := float(i + 1) * step_rise
		var u0 := y0 - slab_thick
		var u1 := y1 - slab_thick

		var bl0 := foot + dir * x0 - right * half_w + Vector3.UP * u0
		var br0 := foot + dir * x0 + right * half_w + Vector3.UP * u0
		var bl1 := foot + dir * x1 - right * half_w + Vector3.UP * u1
		var br1 := foot + dir * x1 + right * half_w + Vector3.UP * u1

		var rl0 := foot + dir * x0 - right * half_w + Vector3.UP * y0
		var rr0 := foot + dir * x0 + right * half_w + Vector3.UP * y0
		var tl0 := foot + dir * x0 - right * half_w + Vector3.UP * y1
		var tr0 := foot + dir * x0 + right * half_w + Vector3.UP * y1
		var tl1 := foot + dir * x1 - right * half_w + Vector3.UP * y1
		var tr1 := foot + dir * x1 + right * half_w + Vector3.UP * y1

		# Front riser (facing -dir); only step 0 extends to underside to avoid internal overlapping faces
		if i == 0:
			_add_quad(st, bl0, tl0, tr0, br0)
		else:
			_add_quad(st, rl0, tl0, tr0, rr0)
		# Top tread (facing +UP)
		_add_quad(st, tl0, tl1, tr1, tr0)
		# Underside slope (facing down-forward)
		_add_quad(st, bl0, br0, br1, bl1)
		# Left flank (facing -right)
		_add_quad(st, bl1, tl1, tl0, bl0)
		# Right flank (facing +right)
		_add_quad(st, br0, tr0, tr1, br1)
		if i == step_count - 1:
			# Back closure at top
			_add_quad(st, br1, tr1, tl1, bl1)

	st.generate_normals()
	st.index()
	var mesh: ArrayMesh = st.commit()

	if nose_mat != null:
		var st_nose := SurfaceTool.new()
		st_nose.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_nose.set_smooth_group(-1)
		var nw := maxf(0.1, half_w - 0.08)
		for i in range(step_count):
			var x0 := float(i) * step_run + 0.015
			var x1 := x0 + 0.04
			var y0 := float(i + 1) * step_rise + 0.005
			var y1 := y0 + 0.025
			_add_box_to_st(st_nose, foot, dir, right, x0, x1, y0, y1, -nw, nw)
		st_nose.generate_normals()
		st_nose.index()
		mesh = st_nose.commit(mesh)

	var mi := MeshInstance3D.new()
	mi.name = "%s_Mesh" % flight_name
	mi.mesh = mesh
	if body_mat != null:
		mesh.surface_set_material(0, body_mat)
	if nose_mat != null and mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, nose_mat)
	mi.set_meta("whitebox_preserve", true)
	grp.add_child(mi)
	mi.owner = owner_root

	if with_ramp_collider:
		var col_w := width if collider_width <= 0.0 else collider_width
		_add_ramp_collider(grp, owner_root, "%s_RampCol" % flight_name, foot, head, col_w, step_rise)

	return grp


static func build_local_split_flight(
	parent: Node3D,
	flight_name: String,
	start_z: float,
	step_run: float,
	step_rise: float,
	step_count: int,
	half_w: float,
	riser_mat: Material,
	tread_mat: Material
) -> MeshInstance3D:
	## Builds a single 2-surface ArrayMesh (Surface 0 = risers, Surface 1 = treads) in local +Z space.
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_r.set_smooth_group(-1)
	var st_t := SurfaceTool.new()
	st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_t.set_smooth_group(-1)

	for i in range(step_count):
		var z0 := start_z + float(i) * step_run + 0.004
		var z1 := start_z + float(i + 1) * step_run - 0.004
		var y_top := float(i + 1) * step_rise
		var y_bot := maxf(0.004, float(i) * step_rise - 0.04)
		# Use right = Vector3.LEFT so (dir=BACK, UP, right=LEFT) is right-handed and normals face outward.
		_add_box_to_st(st_r, Vector3.ZERO, Vector3.BACK, Vector3.LEFT, z0, z1, y_bot, y_top - 0.036, -half_w, half_w)
		_add_box_to_st(st_t, Vector3.ZERO, Vector3.BACK, Vector3.LEFT, z0 - 0.012, z1, y_top - 0.034, y_top, -half_w - 0.01, half_w + 0.01)

	st_r.generate_normals()
	st_r.index()
	var mesh: ArrayMesh = st_r.commit()
	st_t.generate_normals()
	st_t.index()
	mesh = st_t.commit(mesh)

	if riser_mat != null:
		mesh.surface_set_material(0, riser_mat)
	if tread_mat != null and mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, tread_mat)

	var mi := MeshInstance3D.new()
	mi.name = flight_name
	mi.mesh = mesh
	parent.add_child(mi)
	if parent.owner != null:
		mi.owner = parent.owner
	elif parent.is_inside_tree() and parent.get_tree() != null and parent.get_tree().edited_scene_root != null:
		mi.owner = parent.get_tree().edited_scene_root
	return mi


static func _add_box_to_st(st: SurfaceTool, origin: Vector3, dir: Vector3, right: Vector3, d0: float, d1: float, y0: float, y1: float, r0: float, r1: float) -> void:
	var p000 := origin + dir * d0 + right * r0 + Vector3.UP * y0
	var p001 := origin + dir * d0 + right * r1 + Vector3.UP * y0
	var p010 := origin + dir * d0 + right * r0 + Vector3.UP * y1
	var p011 := origin + dir * d0 + right * r1 + Vector3.UP * y1
	var p100 := origin + dir * d1 + right * r0 + Vector3.UP * y0
	var p101 := origin + dir * d1 + right * r1 + Vector3.UP * y0
	var p110 := origin + dir * d1 + right * r0 + Vector3.UP * y1
	var p111 := origin + dir * d1 + right * r1 + Vector3.UP * y1
	_add_quad(st, p000, p010, p011, p001) # front (-dir)
	_add_quad(st, p101, p111, p110, p100) # back (+dir)
	_add_quad(st, p010, p110, p111, p011) # top (+UP)
	_add_quad(st, p000, p001, p101, p100) # bottom (-UP)
	_add_quad(st, p100, p110, p010, p000) # left (-right)
	_add_quad(st, p001, p011, p111, p101) # right (+right)


static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u_len := (d - a).length()
	var v_len := (b - a).length()
	var uv_a := Vector2(0.0, 0.0)
	var uv_b := Vector2(0.0, v_len)
	var uv_c := Vector2(u_len, v_len)
	var uv_d := Vector2(u_len, 0.0)
	st.set_uv(uv_a); st.add_vertex(a)
	st.set_uv(uv_b); st.add_vertex(b)
	st.set_uv(uv_c); st.add_vertex(c)
	st.set_uv(uv_a); st.add_vertex(a)
	st.set_uv(uv_c); st.add_vertex(c)
	st.set_uv(uv_d); st.add_vertex(d)


static func _add_ramp_collider(parent: Node, owner_root: Node, nm: String, p_start: Vector3, p_end: Vector3, width: float, step_rise: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = nm
	var diff := p_end - p_start
	var length := diff.length()
	var mid := (p_start + p_end) * 0.5
	var forward := diff.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	if right.length() < 0.01:
		right = Vector3.RIGHT
	var up := right.cross(forward).normalized()
	var basis := Basis(right, up, -forward)
	# Align ramp top surface with mid-tread elevation (step nosing sits +step_rise above chord)
	var tread_lift := Vector3.UP * (step_rise * 0.5)
	body.transform = Transform3D(basis, mid + tread_lift - up * 0.08)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.16, length + 0.18)
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	cs.owner = owner_root
	body.owner = owner_root
