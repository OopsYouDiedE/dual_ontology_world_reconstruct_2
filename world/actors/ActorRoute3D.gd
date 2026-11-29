@tool
class_name ActorRoute3D
extends "res://world/structure/StructurePiece3D.gd"
## An actor's authored AI route: its ActorBeat3D children in order. Replaces hand-written
## `ai_routes` dictionaries — AcademyLevelBase merges `route_manifest()` into the level
## manifest (audit incl. the ≥ 3.0 s rule-mistake telegraph floor, F2 blueprint, 3D gizmos).
## On the 2D plan the route is the line through its beats; drag the beats themselves.

@export var actor_id := "hale":
	set(v): actor_id = v; mesh_changed()
@export var actor_name := "霍铎 (Hale)"
@export_enum("partner", "resident", "outsider") var role := "partner"

func plan_kind() -> String:
	return "route"

func beats() -> Array:
	return get_children().filter(func(c): return c is ActorBeat3D)

## Drawn as an open line on the plan (a path, not an area).
func plan_open_path() -> bool:
	return true

func plan_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	for b in beats():
		out.append(b.to_plan(Vector3.ZERO))
	return out

func plan_label() -> String:
	return "%s 路线 · %d 拍" % [actor_name, beats().size()]

func shape_key() -> Array:
	return [beats().map(func(b): return b.position)]

func route_manifest() -> Dictionary:
	return {"actor_id": actor_id, "actor_name": actor_name, "role": role,
		"waypoints": beats().map(func(b): return b.manifest_entry())}

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()
	if not Engine.is_editor_hint() or beats().size() < 2:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("5ec8e8")
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, mat)
	for b in beats():
		im.surface_add_vertex(b.position + Vector3(0, 0.25, 0))
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.name = "RouteLine"
	mi.mesh = im
	mi.set_meta(GENERATED_META, true)
	add_child(mi)

func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_CHILD_ORDER_CHANGED and is_inside_tree():
		mesh_changed()
