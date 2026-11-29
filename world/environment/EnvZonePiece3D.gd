@tool
class_name EnvZonePiece3D
extends "res://world/environment/EnvFieldPiece3D.gd"
## A field source covering a floor-plan polygon (local XZ, like SmartFloorZone3D): floor tide,
## metric zone, anchor zone. Vertices are plan handles (Ctrl+click an edge adds one, as on
## floors); `falloff` fades the effect in over that many metres inside the edge.

@export var polygon := PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)]):
	set(v): polygon = v; shape_changed(); _field_changed()
## Height of the zone box drawn in 3D (metres).
@export_range(0.1, 12.0, 0.05) var zone_height := 3.0:
	set(v): zone_height = v; mesh_changed()
@export_range(0.0, 6.0, 0.05) var falloff := 0.0:
	set(v): falloff = v; _field_changed()

func shape_key() -> Array:
	return [polygon]

func plan_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in polygon:
		out.append(to_plan(Vector3(p.x, 0, p.y)))
	return out

func plan_handles() -> Array:
	var out: Array = []
	for i in polygon.size():
		out.append({"id": StringName("v%d" % i), "position": to_plan(Vector3(polygon[i].x, 0, polygon[i].y))})
	return out

func set_plan_handle(id: StringName, plan_position: Vector2) -> void:
	var i := str(id).trim_prefix("v").to_int()
	if i < 0 or i >= polygon.size():
		return
	var local := from_plan(plan_position)
	var next := polygon.duplicate()
	next[i] = Vector2(local.x, local.z)
	polygon = next

func plan_insert_handle(plan_position: Vector2) -> bool:
	var outline := plan_outline()
	if outline.size() < 3:
		return false
	var best := -1
	var best_d := 0.4
	for i in outline.size():
		var q := Geometry2D.get_closest_point_to_segment(plan_position, outline[i], outline[(i + 1) % outline.size()])
		if q.distance_to(plan_position) < best_d:
			best_d = q.distance_to(plan_position)
			best = i
	if best < 0:
		return false
	var local := from_plan(plan_position)
	var next := polygon.duplicate()
	next.insert(best + 1, Vector2(local.x, local.z))
	polygon = next
	return true

func plan_remove_handle(id: StringName) -> bool:
	var i := str(id).trim_prefix("v").to_int()
	if polygon.size() <= 3 or i < 0 or i >= polygon.size():
		return false
	var next := polygon.duplicate()
	next.remove_at(i)
	polygon = next
	return true

## True when the world point lies over the polygon (any height within the zone box).
func contains_world(p: Vector3, below := 0.6) -> bool:
	if not is_inside_tree():
		return false
	var local := global_transform.affine_inverse() * p
	if local.y < -below or local.y > zone_height + 0.5:
		return false
	return Geometry2D.is_point_in_polygon(Vector2(local.x, local.z), polygon)

## 0 outside, 1 deeper than `falloff` inside, smooth in between.
func weight_world(p: Vector3) -> float:
	if not contains_world(p):
		return 0.0
	if falloff <= 0.0:
		return 1.0
	var local := global_transform.affine_inverse() * p
	var q := Vector2(local.x, local.z)
	var d := INF
	for i in polygon.size():
		var c := Geometry2D.get_closest_point_to_segment(q, polygon[i], polygon[(i + 1) % polygon.size()])
		d = minf(d, c.distance_to(q))
	return smoothstep(0.0, falloff, d)

func rebuild() -> void:
	clear_generated()
	if not show_markers() or polygon.size() < 3:
		return
	var tris := Geometry2D.triangulate_polygon(polygon)
	if tris.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tris:
		st.add_vertex(Vector3(polygon[i].x, 0.03, polygon[i].y))
	var mi := MeshInstance3D.new()
	mi.name = "EnvZoneFloor"
	mi.mesh = st.commit()
	mi.material_override = marker_material(0.16)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_generated(mi)
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, marker_material(0.7))
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		for y in [0.03, zone_height]:
			lines.surface_add_vertex(Vector3(a.x, y, a.y))
			lines.surface_add_vertex(Vector3(b.x, y, b.y))
		lines.surface_add_vertex(Vector3(a.x, 0.03, a.y))
		lines.surface_add_vertex(Vector3(a.x, zone_height, a.y))
	lines.surface_end()
	var edge := MeshInstance3D.new()
	edge.name = "EnvZoneEdges"
	edge.mesh = lines
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_generated(edge)
	var c := Vector2.ZERO
	for p in polygon:
		c += p
	c /= float(polygon.size())
	add_tag(plan_label(), zone_height + 0.2).position = Vector3(c.x, zone_height + 0.2, c.y)
