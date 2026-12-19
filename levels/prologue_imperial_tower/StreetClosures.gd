@tool
extends RefCounted
## Short closures between independently authored street kits. All spans use
## deck-top endpoints in level metres. The collision follows the same slope.
const Kit := preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd")
var frame_xf := Transform3D.IDENTITY
var root := MeshInstance3D.new()
var surface := SurfaceTool.new()
var cube := BoxMesh.new().get_mesh_arrays()
var body := StaticBody3D.new()
var iron := Kit._make_granite_mat("#364257", 0.38)
var stone := Kit._make_granite_mat("#B1A597")
var brass := Kit._make_granite_mat("#C68B43", 0.32)
var porcelain := Kit._make_granite_mat("#ECE7DC", 0.25)

func _box(center: Vector3, size: Vector3, material: StandardMaterial3D, basis := Basis.IDENTITY) -> void:
	center = frame_xf * center
	basis = frame_xf.basis * basis
	var lin_col := material.albedo_color.srgb_to_linear()
	var uv2_val := Vector2(material.metallic, material.roughness)
	var norms: PackedVector3Array = cube[Mesh.ARRAY_NORMAL]
	var verts: PackedVector3Array = cube[Mesh.ARRAY_VERTEX]
	# One draw for all rails and landings. Store alloy/roughness in UV2.
	for index: int in cube[Mesh.ARRAY_INDEX]:
		surface.set_normal(basis * norms[index])
		surface.set_color(lin_col)
		surface.set_uv2(uv2_val)
		surface.add_vertex(center + basis * (size * verts[index]))


func _solid(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := Kit._add_col_box(body, "Guard", size, frame_xf * center)
	shape.basis = frame_xf.basis * basis


func _deck(x0: float, x1: float, y: float, z0: float, z1: float) -> void:
	var size := Vector3(x1 - x0, 0.32, z1 - z0)
	var p := Vector3((x0+x1)*0.5, y-0.16, (z0+z1)*0.5)
	_box(p, size, stone)
	_solid(p, size)


func _rail(a: Vector3, b: Vector3, existing_guard := false) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		return
	var axis := a.direction_to(b)
	var side_raw := axis.cross(Vector3.UP)
	if side_raw.length_squared() < 0.0001:
		return
	var side := side_raw.normalized()
	var frame := Basis(axis, side.cross(axis), side)
	var mid := (a + b) * 0.5
	if not existing_guard:
		_solid(mid + Vector3.UP * 0.63, Vector3(length, 1.30, 0.18), frame)
	for y in [0.18, 0.91, 1.10]:
		_box(mid + Vector3.UP * y, Vector3(length, 0.065, 0.08), iron, frame)
	var spans := ceili(length / 1.9)
	for i in spans + 1:
		var p := a.lerp(b, (i * (length - 0.14) / spans + 0.07) / length)
		_box(p + Vector3.UP * 0.59, Vector3(0.12, 1.19, 0.12), iron)
		_box(p + Vector3.UP * 0.085, Vector3(0.21, 0.19, 0.21), stone)
		_box(p + Vector3.UP * 1.2, Vector3(0.15, 0.065, 0.15), brass)
		if i == spans:
			break
		var pitch := (length - 0.14) / spans
		var bars := ceili(pitch / 0.145)
		for k in range(1, bars):
			_box(p + axis * (pitch * k / bars) + Vector3.UP * 0.54, Vector3(0.022, 0.74, 0.022), iron)


func _add_catenary_span(
	a: Vector3,
	b: Vector3,
	sag: float = 0.52,
	segs: int = 10,
	thickness: float = 0.032,
	material: StandardMaterial3D = null
) -> void:
	var mat := material if material != null else iron
	# Porcelain insulator stubs at both crossarm tie points.
	_box(a + Vector3.UP * 0.055, Vector3(0.075, 0.11, 0.075), porcelain)
	_box(b + Vector3.UP * 0.055, Vector3(0.075, 0.11, 0.075), porcelain)
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var next := a.lerp(b, t)
		next.y -= 4.0 * sag * t * (1.0 - t)
		var seg_vec := next - prev
		var seg_len := seg_vec.length()
		if seg_len < 0.005:
			prev = next
			continue
		var axis := seg_vec / seg_len
		var up_ref := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
		var side := axis.cross(up_ref).normalized()
		var normal := side.cross(axis).normalized()
		var frame := Basis(axis, normal, side)
		_box((prev + next) * 0.5, Vector3(seg_len + 0.006, thickness, thickness), mat, frame)
		prev = next


func _add_telegraph_lines() -> void:
	# Exact pole bases from StreetFurniture.tscn lines 506-536.
	var s8_n0 := Vector3(92.85, 18.18, -41.95)
	var s8_s0 := Vector3(92.85, 18.18, -30.05)
	var s8_n1 := Vector3(110.0, 18.18, -41.95)
	var s8_s1 := Vector3(110.0, 18.18, -30.05)

	var s10_n0 := Vector3(185.0, 20.4875, -46.0)
	var s10_s0 := Vector3(185.0, 20.4875, -26.0)
	var s10_n1 := Vector3(201.0, 21.0875, -46.0)
	var s10_s1 := Vector3(201.0, 21.0875, -26.0)

	# 3 parallel wires per longitudinal side seated cleanly above the 5.80m pole crown (zero pole penetration).
	var offsets := [
		Vector3(0.0, 5.88, -0.22),
		Vector3(0.0, 5.94, 0.0),
		Vector3(0.0, 5.88, 0.22),
	]
	for off: Vector3 in offsets:
		_add_catenary_span(s8_n0 + off + Vector3(0.18, 0.0, 0.0), s8_n1 + off + Vector3(-0.18, 0.0, 0.0), 0.52, 10, 0.030, iron)
		_add_catenary_span(s8_s0 + off + Vector3(0.18, 0.0, 0.0), s8_s1 + off + Vector3(-0.18, 0.0, 0.0), 0.52, 10, 0.030, iron)
		_add_catenary_span(s10_n0 + off + Vector3(0.18, 0.0, 0.0), s10_n1 + off + Vector3(-0.18, 0.0, 0.0), 0.48, 10, 0.032, iron)
		_add_catenary_span(s10_s0 + off + Vector3(0.18, 0.0, 0.0), s10_s1 + off + Vector3(-0.18, 0.0, 0.0), 0.48, 10, 0.032, iron)

	# High cross-street tie wires at each pole pair (y+5.94, offset outside Z crossarm).
	_add_catenary_span(s8_n0 + Vector3(0.0, 5.94, 0.22), s8_s0 + Vector3(0.0, 5.94, -0.22), 0.36, 8, 0.026, iron)
	_add_catenary_span(s8_n1 + Vector3(0.0, 5.94, 0.22), s8_s1 + Vector3(0.0, 5.94, -0.22), 0.36, 8, 0.026, iron)
	_add_catenary_span(s10_n0 + Vector3(0.0, 5.94, 0.22), s10_s0 + Vector3(0.0, 5.94, -0.22), 0.62, 10, 0.028, iron)
	_add_catenary_span(s10_n1 + Vector3(0.0, 5.94, 0.22), s10_s1 + Vector3(0.0, 5.94, -0.22), 0.62, 10, 0.028, iron)


func _open_plaza(architecture: Node3D) -> void:
	# The original south parapet continued through the stairs. Preserve the
	# other three walls and end the eastern one at the north stair cheek.
	var plaza := architecture.get_node_or_null("KuixingPlaza") as Node3D
	if not plaza:
		return
	frame_xf = plaza.transform
	for shape: CollisionShape3D in plaza.find_children("*", "CollisionShape3D", true, false):
		if not String(shape.get_parent().name).begins_with("Col_Parapets"):
			continue
		shape.disabled = true
		_solid(Vector3(38, 12.575, -47.08), Vector3(12, 1.15, 0.44))
		_solid(Vector3(43.78, 12.575, -35.6), Vector3(0.44, 1.15, 23.4))
		_solid(Vector3(32.22, 12.575, -31.35), Vector3(0.44, 1.15, 18.7))
		_solid(Vector3(32.5, 12.575, -22.22), Vector3(1, 1.15, 0.44))
		break


func _gate_wings(architecture: Node3D) -> void:
	# Move only the NW shop wall in the imported compound collider. Preserve
	# the other shops and newsstand and never mutate the shared GLB resource.
	var avenue := architecture.get_node_or_null("ImperialAvenueKit") as Node3D
	if not avenue:
		return
	frame_xf = avenue.transform * Transform3D(Basis.IDENTITY, Vector3(-82, -18, 36))
	for node: CollisionShape3D in avenue.find_children("*", "CollisionShape3D", true, false):
		if not String(node.get_parent().name).begins_with("Col_FlankingFacades"):
			continue
		var source := node.shape as ConcavePolygonShape3D
		if source == null:
			continue
		var faces := source.get_faces()
		for i in faces.size():
			if is_equal_approx(faces[i].x, 3.2) and faces[i].z < -7.0:
				faces[i].x = 7.9
		node.shape = source.duplicate()
		node.shape.set_faces(faces)
		break
	_solid(Vector3(87.55,18.02,-45.8),Vector3(4.7,0.32,5.2))


func begin() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	root.name = "StreetClosures"
	body.name = "WalkAndGuard"
	root.add_child(body)
	iron.metallic = 0.72
	brass.metallic = 0.8
	stone.resource_name = "StonePaving"


func add_span(span: Node3D, xf: Transform3D) -> bool:
	frame_xf = xf
	if span.landing:
		var half: Vector2 = span.deck_size * 0.5
		_deck(-half.x, half.x, 0.0, -half.y, half.y)
	else:
		var offset: Vector3 = span.end_offset
		if Vector2(offset.x, offset.z).length() < 0.15:
			return false
		_rail(Vector3.ZERO, offset, span.existing_guard)
	return true


func _collect_spans(group: Node3D) -> void:
	for item in group.get_children():
		if not item is Node3D or not item.visible:
			continue
		if item.has_method("emit_span"):
			item.emit_span(self, root.global_transform.affine_inverse() * item.global_transform)
		else:
			_collect_spans(item)


func build(architecture: Node3D) -> void:
	var existing := architecture.get_node_or_null("StreetClosures")
	if existing != null:
		return
	begin()
	architecture.add_child(root)
	var junctions := architecture.get_node_or_null("Junctions") as Node3D
	if junctions != null and junctions.visible:
		_collect_spans(junctions)
	frame_xf = Transform3D.IDENTITY
	_open_plaza(architecture)
	frame_xf = Transform3D.IDENTITY
	_gate_wings(architecture)
	frame_xf = Transform3D.IDENTITY
	# Fixed tram buffers and supplementary collision at the tower approach.
	for sign_z in [-1,1]:
		var z: float = -36.0 + 0.7175 * sign_z
		_box(Vector3(80.26,18.016,z),Vector3(3.48,0.027,0.044),iron)
		_box(Vector3(78.61,18.36,z),Vector3(0.31,0.72,0.20),iron)
	_box(Vector3(78.69,18.69,-36),Vector3(0.23,0.25,2.08),brass)
	_solid(Vector3(78.64,18.4,-36),Vector3(0.36,0.82,2.08))
	frame_xf = Transform3D.IDENTITY
	# Width changes at both bridgeheads and the forecourt wings.
	for side in [-1,1]:
		_solid(Vector3(204,21.87,-36+side*12.15),Vector3(0.60,1.34,3.30))
	frame_xf = Transform3D.IDENTITY
	_add_telegraph_lines()
	# Static accessories share the street surface, not the guard collision.
	var inverse := root.global_transform.affine_inverse()
	for node in architecture.find_children("*", "Node3D", true, false):
		if is_instance_valid(node) and node.has_method("batch_hillside"):
			node.batch_hillside(surface, inverse)
	finish()


func finish() -> void:
	surface.index()
	root.mesh = surface.commit()
	if root.mesh == null or root.mesh.get_surface_count() == 0:
		return
	var material := StandardMaterial3D.new()
	material.resource_name = "StreetAlloys"
	material.vertex_color_use_as_albedo = true
	root.mesh.surface_set_material(0, material)
