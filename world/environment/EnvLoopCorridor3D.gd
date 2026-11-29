@tool
class_name EnvLoopCorridor3D
extends "res://world/environment/EnvFieldPiece3D.gd"
## A topological loop (axiom VII, rule 03): `segments` identical corridor segments along the
## node's local +Z. While active, anyone walking on past the last-but-one segment is carried
## back one segment without a seam, so the same corridor keeps coming. Turning round and
## walking back one segment leaves the loop at its entrance (local z = 0), which must sit on a
## numbered passage (anchored skeleton). The anomaly director switches it on; it is the only
## place where two consecutive corridors may be identical (audit F2).

signal looped(body: Node3D, count: int)

@export_range(2.0, 40.0, 0.1) var segment_length := 6.0:
	set(v): segment_length = v; shape_changed()
@export_range(2, 6) var segments := 3:
	set(v): segments = v; shape_changed()
@export_range(1.0, 10.0, 0.1) var width := 2.6:
	set(v): width = v; shape_changed()
@export var active := true:
	set(v): active = v; mesh_changed()

var loop_count := 0

func env_kind() -> String:
	return "loop"

func env_color() -> Color:
	return Color(0.95, 0.35, 0.8)

func plan_label() -> String:
	return "重复走廊 %d 段 × %.1f m%s" % [segments, segment_length, "" if active else "（未激活）"]

func length() -> float:
	return segment_length * segments

func local_of(p: Vector3) -> Vector3:
	return global_transform.affine_inverse() * p

func inside(p: Vector3) -> bool:
	var l := local_of(p)
	return absf(l.x) <= width * 0.5 and l.z >= 0.0 and l.z <= length() and l.y > -0.6 and l.y < 4.0

func env_tick(_sys, dt: float) -> void:
	if Engine.is_editor_hint() or not active or dt <= 0.0:
		return
	for body in get_tree().get_nodes_in_group(&"env_tracked_body"):
		if not (body is Node3D):
			continue
		var l := local_of(body.global_position)
		if absf(l.x) > width * 0.5 or l.y < -0.6 or l.y > 4.0:
			continue
		if l.z > segment_length * (segments - 1) and l.z <= length() + 0.5:
			body.global_position -= global_transform.basis.z.normalized() * segment_length
			loop_count += 1
			looped.emit(body, loop_count)

func shape_key() -> Array:
	return [segment_length, segments, width]

func plan_outline() -> PackedVector2Array:
	var h := width * 0.5
	return PackedVector2Array([to_plan(Vector3(-h, 0, 0)), to_plan(Vector3(h, 0, 0)), to_plan(Vector3(h, 0, length())), to_plan(Vector3(-h, 0, length()))])

func plan_handles() -> Array:
	return [{"id": &"end", "position": to_plan(Vector3(0, 0, length()))}]

func set_plan_handle(_id: StringName, plan_position: Vector2) -> void:
	var local := from_plan(plan_position)
	segment_length = clampf(local.z / float(segments), 2.0, 40.0)

func rebuild() -> void:
	clear_generated()
	if not show_markers():
		return
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, marker_material(0.8))
	var h := width * 0.5
	for i in segments + 1:
		var z := segment_length * i
		lines.surface_add_vertex(Vector3(-h, 0.05, z))
		lines.surface_add_vertex(Vector3(h, 0.05, z))
	for x in [-h, h]:
		lines.surface_add_vertex(Vector3(x, 0.05, 0))
		lines.surface_add_vertex(Vector3(x, 0.05, length()))
	lines.surface_end()
	var mi := MeshInstance3D.new()
	mi.name = "LoopSegments"
	mi.mesh = lines
	add_generated(mi)
	add_tag(plan_label(), 2.6).position = Vector3(0, 2.6, length() * 0.5)
