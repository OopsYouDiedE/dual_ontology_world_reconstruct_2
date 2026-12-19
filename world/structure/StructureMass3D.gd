@tool
class_name StructureMass3D
extends "res://world/structure/StructurePiece3D.gd"
## Parametric architectural massing & whitebox geometric piece for ArchBuilder scenes.
## Supports boxes, pitched roofs, cylinders, hollow cylinders/rings, pipes, polygon prisms,
## coffered domes, spires, barrel-vault arches, ladders, and non-solid Grace beacons.

enum Profile {
	BOX,
	PITCHED_ROOF,
	CYLINDER,
	HOLLOW_CYLINDER,
	HOLLOW_PIPE,
	POLYGON_PRISM,
	DOME_SHELL,
	SPIRE,
	ARCH_VAULT,
	LADDER,
	GRACE_BEACON,
	CUSTOM_MESH,
}

const WHITEBOX_PALETTE := {
	"floor": Color(0.76, 0.74, 0.70, 1.0),
	"wall": Color(0.48, 0.50, 0.53, 1.0),
	"roof_walk": Color(0.36, 0.45, 0.54, 1.0),
	"roof_deco": Color(0.24, 0.27, 0.31, 1.0),
	"stairs": Color(0.78, 0.64, 0.46, 1.0),
	"interactive": Color(0.88, 0.52, 0.16, 1.0),
	"cliff": Color(0.30, 0.28, 0.25, 1.0),
	"grace": Color(1.00, 0.82, 0.25, 1.0),
	"boss": Color(0.68, 0.64, 0.58, 1.0),
	"wood": Color(0.46, 0.33, 0.21, 1.0),
	"fog": Color(0.85, 0.90, 0.96, 0.42),
	"crypt": Color(0.26, 0.30, 0.28, 1.0),
	"frenzied": Color(1.00, 0.42, 0.08, 1.0),
}

static var _mat_cache: Dictionary = {}

@export var profile: Profile = Profile.BOX:
	set(v): profile = v; shape_changed()
## For BOX/PITCHED_ROOF/LADDER: (sx, sy, sz). For HOLLOW_PIPE: endpoint offset from origin.
## For ARCH_VAULT: x = tunnel length, y = total height, z = opening width.
@export var size: Vector3 = Vector3(2.0, 2.0, 2.0):
	set(v): size = v; shape_changed()
@export var ridge_axis: String = "Z":
	set(v): ridge_axis = v; mesh_changed()
@export var radius: float = 1.0:
	set(v): radius = maxf(0.05, v); shape_changed()
@export var inner_radius: float = 0.0:
	set(v): inner_radius = maxf(0.0, v); shape_changed()
@export var height: float = 2.0:
	set(v): height = maxf(0.05, v); mesh_changed()
@export_range(3, 64) var segments: int = 16:
	set(v): segments = maxi(3, v); mesh_changed()
@export var arc_start_deg: float = 0.0:
	set(v): arc_start_deg = v; shape_changed()
@export var arc_end_deg: float = 360.0:
	set(v): arc_end_deg = v; shape_changed()
@export var oculus_radius: float = 0.0:
	set(v): oculus_radius = maxf(0.0, v); mesh_changed()
@export var spring_height: float = 2.0:
	set(v): spring_height = maxf(0.0, v); mesh_changed()
@export var polygon: PackedVector2Array = PackedVector2Array():
	set(v): polygon = v; shape_changed()
## Triangle soup (3 vertices per triangle in local space, CW front faces) for Profile.CUSTOM_MESH.
@export var custom_faces: PackedVector3Array = PackedVector3Array():
	set(v): custom_faces = v; shape_changed()
@export var material_key: String = "wall":
	set(v): material_key = v; mesh_changed()
@export var material: Material:
	set(v): material = v; mesh_changed()
@export var collision: bool = true:
	set(v): collision = v; mesh_changed()


static func whitebox_material(key: String) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var col: Color = WHITEBOX_PALETTE.get(key, WHITEBOX_PALETTE["wall"])
	var mat := StandardMaterial3D.new()
	mat.resource_name = "WB_%s" % key
	mat.albedo_color = col
	mat.roughness = 0.85 if key != "grace" else 0.20
	if key == "grace" or key == "frenzied":
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.5 if key == "grace" else 4.0
	elif key == "fog":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = mat
	return mat


func plan_kind() -> String:
	match profile:
		Profile.GRACE_BEACON:
			return "anchor"
		Profile.LADDER:
			return "stair"
		Profile.CYLINDER, Profile.HOLLOW_CYLINDER, Profile.SPIRE:
			return "column"
		Profile.ARCH_VAULT:
			return "arch"
		_:
			return "piece"


func shape_key() -> Array:
	return [profile, size, radius, inner_radius, arc_start_deg, arc_end_deg, polygon]


func plan_outline() -> PackedVector2Array:
	match profile:
		Profile.POLYGON_PRISM, Profile.SPIRE:
			if polygon.size() >= 3:
				var out := PackedVector2Array()
				for p in polygon:
					out.append(to_plan(Vector3(p.x, 0.0, p.y)))
				return out
		Profile.CUSTOM_MESH:
			if not custom_faces.is_empty():
				var min_p := Vector2(INF, INF)
				var max_p := Vector2(-INF, -INF)
				for v in custom_faces:
					min_p.x = minf(min_p.x, v.x)
					min_p.y = minf(min_p.y, v.z)
					max_p.x = maxf(max_p.x, v.x)
					max_p.y = maxf(max_p.y, v.z)
				return PackedVector2Array([
					to_plan(Vector3(min_p.x, 0.0, min_p.y)),
					to_plan(Vector3(max_p.x, 0.0, min_p.y)),
					to_plan(Vector3(max_p.x, 0.0, max_p.y)),
					to_plan(Vector3(min_p.x, 0.0, max_p.y)),
				])
		Profile.CYLINDER, Profile.HOLLOW_CYLINDER, Profile.DOME_SHELL, Profile.GRACE_BEACON:
			var pts := PackedVector2Array()
			var r := 0.7 if profile == Profile.GRACE_BEACON else radius
			for i in 12:
				var a := TAU * float(i) / 12.0
				pts.append(to_plan(Vector3(cos(a) * r, 0.0, -sin(a) * r)))
			return pts
		Profile.HOLLOW_PIPE:
			var a := to_plan(Vector3.ZERO)
			var b := to_plan(size)
			var dir := (b - a)
			if dir.length() < 0.05:
				dir = Vector2.RIGHT
			var side := dir.orthogonal().normalized() * radius
			return PackedVector2Array([a + side, b + side, b - side, a - side])
	var hx := absf(size.x) * 0.5
	var hz := absf(size.z) * 0.5
	return PackedVector2Array([
		to_plan(Vector3(-hx, 0.0, -hz)),
		to_plan(Vector3(hx, 0.0, -hz)),
		to_plan(Vector3(hx, 0.0, hz)),
		to_plan(Vector3(-hx, 0.0, hz)),
	])


func plan_handles() -> Array:
	match profile:
		Profile.CYLINDER, Profile.HOLLOW_CYLINDER, Profile.DOME_SHELL:
			return [{"id": &"radius", "position": to_plan(Vector3(radius, 0.0, 0.0))}]
		Profile.HOLLOW_PIPE:
			return [{"id": &"end", "position": to_plan(size)}]
		Profile.BOX, Profile.PITCHED_ROOF, Profile.LADDER:
			return [{"id": &"corner", "position": to_plan(Vector3(absf(size.x) * 0.5, 0.0, absf(size.z) * 0.5))}]
	return []


func set_plan_handle(id: StringName, plan_position: Vector2) -> void:
	if absf(to_scope().basis.determinant()) < 1e-6:
		return
	var local := from_plan(plan_position)
	match id:
		&"radius":
			radius = snappedf(maxf(0.1, Vector2(local.x, local.z).length()), 0.05)
		&"end":
			size = Vector3(local.x, size.y, local.z)
		&"corner":
			size = Vector3(maxf(0.1, absf(local.x) * 2.0), size.y, maxf(0.1, absf(local.z) * 2.0))


func _resolved_material() -> Material:
	return material if material != null else whitebox_material(material_key)


func _is_solid() -> bool:
	if not collision or (is_inside_tree() and absf(global_transform.basis.determinant()) < 1e-6):
		return false
	if profile == Profile.GRACE_BEACON or material_key == "fog" or name.begins_with("WB_fog") or name.begins_with("Grace_"):
		return false
	return true


func _add_generated(node: Node) -> void:
	node.set_meta(GENERATED_META, true)
	add_child(node)


func _clear_generated() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


func _add_tri_outward(st: SurfaceTool, col_faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, outward_hint: Vector3) -> void:
	## Godot 4 front faces use clockwise winding so (c - a) x (b - a) points outward.
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	var vb := b
	var vc := c
	if outward_hint.length_squared() > 1e-8 and n.dot(outward_hint) < 0.0:
		vb = c
		vc = b
		n = -n
	st.set_normal(n.normalized())
	st.add_vertex(a)
	st.add_vertex(vb)
	st.add_vertex(vc)
	col_faces.append(a)
	col_faces.append(vb)
	col_faces.append(vc)


func _add_quad_outward(st: SurfaceTool, col_faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward_hint: Vector3) -> void:
	_add_tri_outward(st, col_faces, a, b, c, outward_hint)
	_add_tri_outward(st, col_faces, a, c, d, outward_hint)


func rebuild() -> void:
	_clear_generated()
	var mat := _resolved_material()
	var solid := _is_solid()

	match profile:
		Profile.BOX, Profile.LADDER:
			_build_box(size, Vector3.ZERO, mat, solid)
		Profile.CYLINDER:
			_build_cylinder(radius, height, mat, solid)
		Profile.GRACE_BEACON:
			_build_grace_beacon(mat)
		_:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var col_faces := PackedVector3Array()
			match profile:
				Profile.PITCHED_ROOF:
					_build_pitched_roof(st, col_faces)
				Profile.HOLLOW_CYLINDER:
					_build_hollow_cylinder(st, col_faces)
				Profile.HOLLOW_PIPE:
					_build_hollow_pipe(st, col_faces)
				Profile.POLYGON_PRISM:
					_build_polygon_prism(st, col_faces)
				Profile.SPIRE:
					_build_spire(st, col_faces)
				Profile.DOME_SHELL:
					_build_dome_shell(st, col_faces)
				Profile.ARCH_VAULT:
					_build_arch_vault(st, col_faces)
				Profile.CUSTOM_MESH:
					_build_custom_mesh(st, col_faces)
			if col_faces.is_empty():
				return
			var mi := MeshInstance3D.new()
			mi.name = "MassMesh"
			mi.mesh = st.commit()
			mi.material_override = mat
			_add_generated(mi)
			if solid:
				var body := StaticBody3D.new()
				body.name = "Collision"
				body.collision_layer = 1
				body.collision_mask = 0
				var cs := CollisionShape3D.new()
				var shape := ConcavePolygonShape3D.new()
				shape.set_faces(col_faces)
				cs.shape = shape
				body.add_child(cs)
				_add_generated(body)


func _build_box(box_size: Vector3, offset: Vector3, mat: Material, solid: bool) -> void:
	var s := Vector3(maxf(0.02, absf(box_size.x)), maxf(0.02, absf(box_size.y)), maxf(0.02, absf(box_size.z)))
	var mi := MeshInstance3D.new()
	mi.name = "BoxMesh"
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = mat
	mi.position = offset
	_add_generated(mi)
	if solid:
		var body := StaticBody3D.new()
		body.name = "Collision"
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s
		cs.shape = bs
		cs.position = offset
		body.add_child(cs)
		_add_generated(body)


func _build_cylinder(r: float, h: float, mat: Material, solid: bool) -> void:
	var safe_r := maxf(0.02, absf(r))
	var safe_h := maxf(0.02, absf(h))
	var mi := MeshInstance3D.new()
	mi.name = "CylinderMesh"
	var cm := CylinderMesh.new()
	cm.top_radius = safe_r
	cm.bottom_radius = safe_r
	cm.height = safe_h
	cm.radial_segments = segments
	mi.mesh = cm
	mi.material_override = mat
	_add_generated(mi)
	if solid:
		var body := StaticBody3D.new()
		body.name = "Collision"
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = safe_r
		shape.height = safe_h
		cs.shape = shape
		body.add_child(cs)
		_add_generated(body)


func _build_grace_beacon(mat: Material) -> void:
	var base := MeshInstance3D.new()
	base.name = "GraceBase"
	var cm_base := CylinderMesh.new()
	cm_base.top_radius = 0.7
	cm_base.bottom_radius = 0.7
	cm_base.height = 0.5
	cm_base.radial_segments = 12
	base.mesh = cm_base
	base.material_override = mat
	base.position = Vector3(0.0, 0.25, 0.0)
	_add_generated(base)

	var beam := MeshInstance3D.new()
	beam.name = "GraceBeam"
	var cm_beam := CylinderMesh.new()
	cm_beam.top_radius = 0.15
	cm_beam.bottom_radius = 0.15
	cm_beam.height = 4.5
	cm_beam.radial_segments = 8
	beam.mesh = cm_beam
	beam.material_override = mat
	beam.position = Vector3(0.0, 2.5, 0.0)
	_add_generated(beam)


func _build_pitched_roof(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	var hx := absf(size.x) * 0.5
	var hz := absf(size.z) * 0.5
	var rh := maxf(0.1, absf(size.y))
	var v0 := Vector3(-hx, 0.0, -hz)
	var v1 := Vector3(hx, 0.0, -hz)
	var v2 := Vector3(hx, 0.0, hz)
	var v3 := Vector3(-hx, 0.0, hz)
	_add_quad_outward(st, col_faces, v0, v1, v2, v3, Vector3.DOWN)
	if ridge_axis.to_upper() == "Z":
		var r0 := Vector3(0.0, rh, -hz)
		var r1 := Vector3(0.0, rh, hz)
		_add_quad_outward(st, col_faces, v0, v3, r1, r0, Vector3(-rh, hx, 0.0))
		_add_quad_outward(st, col_faces, v1, r0, r1, v2, Vector3(rh, hx, 0.0))
		_add_tri_outward(st, col_faces, v0, r0, v1, Vector3(0.0, 0.0, -1.0))
		_add_tri_outward(st, col_faces, v3, v2, r1, Vector3(0.0, 0.0, 1.0))
	else:
		var r0 := Vector3(-hx, rh, 0.0)
		var r1 := Vector3(hx, rh, 0.0)
		_add_quad_outward(st, col_faces, v0, r0, r1, v1, Vector3(0.0, hz, -rh))
		_add_quad_outward(st, col_faces, v2, r1, r0, v3, Vector3(0.0, hz, rh))
		_add_tri_outward(st, col_faces, v0, v3, r0, Vector3(-1.0, 0.0, 0.0))
		_add_tri_outward(st, col_faces, v1, r1, v2, Vector3(1.0, 0.0, 0.0))


func _build_hollow_cylinder(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	var r_out := maxf(0.1, radius)
	var r_in := clampf(inner_radius, 0.0, r_out - 0.05)
	var a0 := deg_to_rad(arc_start_deg)
	var a1 := deg_to_rad(arc_end_deg)
	var full := absf(arc_end_deg - arc_start_deg) >= 359.9
	var n := maxi(3, segments)
	var count := n if full else n + 1
	var yt := height
	var yb := 0.0

	if r_in <= 0.01:
		if full:
			var tb: Array[Vector3] = []
			var tt: Array[Vector3] = []
			for i in n:
				var a := a0 + (a1 - a0) * (float(i) / float(n))
				var px := r_out * cos(a)
				var pz := -r_out * sin(a)
				tb.append(Vector3(px, yb, pz))
				tt.append(Vector3(px, yt, pz))
			for i in range(1, n - 1):
				_add_tri_outward(st, col_faces, tt[0], tt[i], tt[i + 1], Vector3.UP)
				_add_tri_outward(st, col_faces, tb[0], tb[i + 1], tb[i], Vector3.DOWN)
			for i in n:
				var ni := (i + 1) % n
				var rad := Vector3(tb[i].x + tb[ni].x, 0.0, tb[i].z + tb[ni].z)
				_add_quad_outward(st, col_faces, tb[i], tb[ni], tt[ni], tt[i], rad)
		else:
			var cb := Vector3(0.0, yb, 0.0)
			var ct := Vector3(0.0, yt, 0.0)
			var tb: Array[Vector3] = []
			var tt: Array[Vector3] = []
			for i in count:
				var a := a0 + (a1 - a0) * (float(i) / float(n))
				var px := r_out * cos(a)
				var pz := -r_out * sin(a)
				tb.append(Vector3(px, yb, pz))
				tt.append(Vector3(px, yt, pz))
			for i in n:
				var rad := Vector3(tb[i].x + tb[i + 1].x, 0.0, tb[i].z + tb[i + 1].z)
				_add_tri_outward(st, col_faces, ct, tt[i], tt[i + 1], Vector3.UP)
				_add_tri_outward(st, col_faces, cb, tb[i + 1], tb[i], Vector3.DOWN)
				_add_quad_outward(st, col_faces, tb[i], tb[i + 1], tt[i + 1], tt[i], rad)
			var s_dir := (tb[0] - cb).normalized()
			var e_dir := (tb[n] - cb).normalized()
			_add_quad_outward(st, col_faces, cb, tb[0], tt[0], ct, Vector3.UP.cross(s_dir) * signf(a1 - a0))
			_add_quad_outward(st, col_faces, ct, tt[n], tb[n], cb, e_dir.cross(Vector3.UP) * signf(a1 - a0))
		return

	var ib: Array[Vector3] = []
	var it: Array[Vector3] = []
	var ob: Array[Vector3] = []
	var ot: Array[Vector3] = []
	for i in count:
		var a := a0 + (a1 - a0) * (float(i) / float(n))
		var ca := cos(a)
		var sa := sin(a)
		ib.append(Vector3(r_in * ca, yb, -r_in * sa))
		it.append(Vector3(r_in * ca, yt, -r_in * sa))
		ob.append(Vector3(r_out * ca, yb, -r_out * sa))
		ot.append(Vector3(r_out * ca, yt, -r_out * sa))

	for i in n:
		var ni := (i + 1) % n if full else i + 1
		var rad := Vector3(ob[i].x + ob[ni].x, 0.0, ob[i].z + ob[ni].z)
		_add_quad_outward(st, col_faces, ob[i], ob[ni], ot[ni], ot[i], rad)
		_add_quad_outward(st, col_faces, ib[i], it[i], it[ni], ib[ni], -rad)
		_add_quad_outward(st, col_faces, it[i], it[ni], ot[ni], ot[i], Vector3.UP)
		_add_quad_outward(st, col_faces, ib[i], ob[i], ob[ni], ib[ni], Vector3.DOWN)
	if not full:
		var s_dir := (ob[0] - ib[0]).normalized()
		var e_dir := (ob[n] - ib[n]).normalized()
		_add_quad_outward(st, col_faces, ib[0], ob[0], ot[0], it[0], Vector3.UP.cross(s_dir) * signf(a1 - a0))
		_add_quad_outward(st, col_faces, ib[n], it[n], ot[n], ob[n], e_dir.cross(Vector3.UP) * signf(a1 - a0))


func _build_hollow_pipe(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	var v1 := Vector3.ZERO
	var v2 := size
	var axis := v2 - v1
	if axis.length() < 0.05:
		return
	var dir := axis.normalized()
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var right := dir.cross(up_ref).normalized()
	var local_up := right.cross(dir).normalized()
	var r_out := maxf(0.1, radius)
	var r_in := clampf(inner_radius, 0.05, r_out - 0.05)
	var n := maxi(6, segments)

	var out0: Array[Vector3] = []
	var out1: Array[Vector3] = []
	var in0: Array[Vector3] = []
	var in1: Array[Vector3] = []
	var rads: Array[Vector3] = []
	for i in n:
		var th := TAU * float(i) / float(n)
		var rad := right * cos(th) + local_up * sin(th)
		rads.append(rad)
		out0.append(v1 + rad * r_out)
		out1.append(v2 + rad * r_out)
		in0.append(v1 + rad * r_in)
		in1.append(v2 + rad * r_in)

	for i in n:
		var j := (i + 1) % n
		var rad_mid := rads[i] + rads[j]
		_add_quad_outward(st, col_faces, out0[i], out0[j], out1[j], out1[i], rad_mid)
		_add_quad_outward(st, col_faces, in0[j], in0[i], in1[i], in1[j], -rad_mid)
		_add_quad_outward(st, col_faces, out0[j], out0[i], in0[i], in0[j], -dir)
		_add_quad_outward(st, col_faces, out1[i], out1[j], in1[j], in1[i], dir)


func _build_polygon_prism(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	if polygon.size() < 3:
		return
	var indices := Geometry2D.triangulate_polygon(polygon)
	if indices.size() < 3:
		return
	for i in range(0, indices.size(), 3):
		var a := polygon[indices[i]]
		var b := polygon[indices[i + 1]]
		var c := polygon[indices[i + 2]]
		_add_tri_outward(st, col_faces, Vector3(a.x, height, a.y), Vector3(b.x, height, b.y), Vector3(c.x, height, c.y), Vector3.UP)
		_add_tri_outward(st, col_faces, Vector3(a.x, 0.0, a.y), Vector3(c.x, 0.0, c.y), Vector3(b.x, 0.0, b.y), Vector3.DOWN)
	var is_cw := Geometry2D.is_polygon_clockwise(polygon)
	for i in polygon.size():
		var next := (i + 1) % polygon.size()
		var p0 := polygon[i] if is_cw else polygon[next]
		var p1 := polygon[next] if is_cw else polygon[i]
		var side_dir := Vector3(p1.x - p0.x, 0.0, p1.y - p0.y)
		var out_n := Vector3(side_dir.z, 0.0, -side_dir.x)
		_add_quad_outward(
			st, col_faces,
			Vector3(p0.x, 0.0, p0.y),
			Vector3(p1.x, 0.0, p1.y),
			Vector3(p1.x, height, p1.y),
			Vector3(p0.x, height, p0.y),
			out_n
		)


func _build_spire(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	var base_pts := PackedVector2Array()
	if polygon.size() >= 3:
		base_pts = polygon
	else:
		var n := maxi(3, segments)
		for i in n:
			var a := TAU * float(i) / float(n)
			base_pts.append(Vector2(radius * cos(a), -radius * sin(a)))
	var apex := Vector3(0.0, height, 0.0)
	var indices := Geometry2D.triangulate_polygon(base_pts)
	for i in range(0, indices.size(), 3):
		var a := base_pts[indices[i]]
		var b := base_pts[indices[i + 1]]
		var c := base_pts[indices[i + 2]]
		_add_tri_outward(st, col_faces, Vector3(a.x, 0.0, a.y), Vector3(c.x, 0.0, c.y), Vector3(b.x, 0.0, b.y), Vector3.DOWN)
	var is_cw := Geometry2D.is_polygon_clockwise(base_pts)
	for i in base_pts.size():
		var next := (i + 1) % base_pts.size()
		var p0 := base_pts[i] if is_cw else base_pts[next]
		var p1 := base_pts[next] if is_cw else base_pts[i]
		var side_dir := Vector3(p1.x - p0.x, 0.0, p1.y - p0.y)
		var out_n := Vector3(side_dir.z, 0.0, -side_dir.x) + Vector3.UP * 0.25
		_add_tri_outward(st, col_faces, Vector3(p0.x, 0.0, p0.y), Vector3(p1.x, 0.0, p1.y), apex, out_n)


func _build_dome_shell(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	var r_in := maxf(0.5, inner_radius if inner_radius > 0.1 else radius * 0.85)
	var r_out := maxf(r_in + 0.1, radius)
	var oc_r := clampf(oculus_radius, 0.05, r_in * 0.92)
	var ring_segs := 12
	var rad_segs := maxi(8, segments)
	var dome_h_out := height
	var shell_t := r_out - r_in
	var dome_h_in := maxf(0.5, dome_h_out - shell_t * 0.75)
	var phi_max := acos(minf(0.95, oc_r / r_in))

	var in_rings: Array = []
	var out_rings: Array = []
	for r_i in ring_segs + 1:
		var phi := phi_max * (float(r_i) / float(ring_segs))
		var cp := cos(phi)
		var sp := sin(phi)
		var ri := r_in * cp
		var yi := dome_h_in * sp
		var ro := oc_r + (r_out - oc_r) * ((ri - oc_r) / maxf(0.01, r_in - oc_r))
		var yo := dome_h_out * sp
		var in_row: Array[Vector3] = []
		var out_row: Array[Vector3] = []
		for s_i in rad_segs:
			var th := TAU * float(s_i) / float(rad_segs)
			var ct := cos(th)
			var st_a := -sin(th)
			in_row.append(Vector3(ri * ct, yi, ri * st_a))
			out_row.append(Vector3(ro * ct, yo, ro * st_a))
		in_rings.append(in_row)
		out_rings.append(out_row)

	for r_i in ring_segs:
		for s_i in rad_segs:
			var ns := (s_i + 1) % rad_segs
			var p_in_mid: Vector3 = 0.25 * (in_rings[r_i][s_i] + in_rings[r_i][ns] + in_rings[r_i + 1][ns] + in_rings[r_i + 1][s_i])
			var p_out_mid: Vector3 = 0.25 * (out_rings[r_i][s_i] + out_rings[r_i + 1][s_i] + out_rings[r_i + 1][ns] + out_rings[r_i][ns])
			_add_quad_outward(st, col_faces, in_rings[r_i][s_i], in_rings[r_i][ns], in_rings[r_i + 1][ns], in_rings[r_i + 1][s_i], -p_in_mid)
			_add_quad_outward(st, col_faces, out_rings[r_i][s_i], out_rings[r_i + 1][s_i], out_rings[r_i + 1][ns], out_rings[r_i][ns], p_out_mid)
	for s_i in rad_segs:
		var ns := (s_i + 1) % rad_segs
		var rim_in: Vector3 = in_rings[ring_segs][s_i] + in_rings[ring_segs][ns]
		var rim_out: Vector3 = out_rings[ring_segs][s_i] + out_rings[ring_segs][ns]
		_add_quad_outward(st, col_faces, in_rings[0][s_i], out_rings[0][s_i], out_rings[0][ns], in_rings[0][ns], Vector3.DOWN)
		_add_quad_outward(st, col_faces, in_rings[ring_segs][s_i], in_rings[ring_segs][ns], out_rings[ring_segs][ns], out_rings[ring_segs][s_i], -Vector3(rim_in.x + rim_out.x, 0.0, rim_in.z + rim_out.z) + Vector3.UP * 0.5)


func _build_arch_vault(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	## Barrel-vault tunnel oriented along local X (length size.x), opening along Z (width size.z).
	var hl := maxf(0.2, absf(size.x) * 0.5)
	var hw := maxf(0.4, absf(size.z) * 0.5)
	var wt := maxf(0.2, inner_radius if inner_radius > 0.05 else 1.2)
	var sh := maxf(0.2, spring_height)
	var ar := maxf(0.2, height)
	var segs := maxi(6, segments)

	var inner_pts: Array[Vector2] = [Vector2(-hw, 0.0), Vector2(-hw, sh)]
	var outer_pts: Array[Vector2] = [Vector2(-(hw + wt), 0.0), Vector2(-(hw + wt), sh)]
	for i in range(1, segs):
		var ang := PI * (1.0 - float(i) / float(segs))
		inner_pts.append(Vector2(-cos(ang) * hw, sh + sin(ang) * ar))
		outer_pts.append(Vector2(-cos(ang) * (hw + wt), sh + sin(ang) * (ar + wt)))
	inner_pts.append_array([Vector2(hw, sh), Vector2(hw, 0.0)])
	outer_pts.append_array([Vector2(hw + wt, sh), Vector2(hw + wt, 0.0)])

	var n := inner_pts.size()
	var n_in: Array[Vector3] = []
	var n_out: Array[Vector3] = []
	var p_in: Array[Vector3] = []
	var p_out: Array[Vector3] = []
	for i in n:
		n_in.append(Vector3(-hl, inner_pts[i].y, -inner_pts[i].x))
		n_out.append(Vector3(-hl, outer_pts[i].y, -outer_pts[i].x))
		p_in.append(Vector3(hl, inner_pts[i].y, -inner_pts[i].x))
		p_out.append(Vector3(hl, outer_pts[i].y, -outer_pts[i].x))

	var arch_axis := Vector3(0.0, sh * 0.5, 0.0)
	for i in n - 1:
		var mid_in := 0.5 * (n_in[i] + n_in[i + 1])
		var out_hint := Vector3(0.0, mid_in.y - arch_axis.y, mid_in.z)
		_add_quad_outward(st, col_faces, n_in[i], p_in[i], p_in[i + 1], n_in[i + 1], -out_hint)
		_add_quad_outward(st, col_faces, n_out[i], n_out[i + 1], p_out[i + 1], p_out[i], out_hint)
		_add_quad_outward(st, col_faces, n_out[i], n_in[i], n_in[i + 1], n_out[i + 1], Vector3(-1.0, 0.0, 0.0))
		_add_quad_outward(st, col_faces, p_in[i], p_out[i], p_out[i + 1], p_in[i + 1], Vector3(1.0, 0.0, 0.0))
	_add_quad_outward(st, col_faces, n_out[0], p_out[0], p_in[0], n_in[0], Vector3.DOWN)
	_add_quad_outward(st, col_faces, n_in[n - 1], p_in[n - 1], p_out[n - 1], n_out[n - 1], Vector3.DOWN)


func _build_custom_mesh(st: SurfaceTool, col_faces: PackedVector3Array) -> void:
	var tri_count := int(custom_faces.size() / 3)
	for t in tri_count:
		var a := custom_faces[t * 3]
		var b := custom_faces[t * 3 + 1]
		var c := custom_faces[t * 3 + 2]
		var n := (c - a).cross(b - a)
		if n.length_squared() < 1e-10:
			continue
		st.set_normal(n.normalized())
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
		col_faces.append(a)
		col_faces.append(b)
		col_faces.append(c)
