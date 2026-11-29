@tool
class_name ActorBeat3D
extends "res://world/structure/StructurePiece3D.gd"
## One beat of an actor's authored route (under an ActorRoute3D): where he goes, what he does
## there, and — for a rule-blind mistake — the four-beat staging (notice → wind-up with
## self-talk ≥ 3.0 s → window to intervene → consequence). Drag it in 3D or on the 2D plan;
## the level manifest, the F2 blueprint and the audit's telegraph floor read it from here.

@export var action := "":
	set(v): action = v; mesh_changed()
## Rule this beat is about ("Rule-04", "H6", …) or a plain tag ("Gate").
@export var rule_tag := "":
	set(v): rule_tag = v; mesh_changed()
@export var is_rule_mistake := false:
	set(v): is_rule_mistake = v; mesh_changed()
## Visible wind-up before anything risky (audit floor: 3.0 s for rule mistakes).
@export_range(0.0, 15.0, 0.1) var foreshadow_sec := 0.0:
	set(v): foreshadow_sec = v; mesh_changed()
@export var dialogue_id := ""
## Self-talk during the wind-up (shown as caption).
@export var line_zh := ""
@export var line_en := ""
## Seconds he waits here before walking on (0 = straight on).
@export_range(0.0, 60.0, 0.1) var hold_sec := 0.0
## Clip he acts while he holds here (a hero clip name).
@export_enum("examine", "listen", "watch_plate", "peek", "ward", "signal", "interact", "repair") var pose := "examine"

func plan_kind() -> String:
	return "beat"

func plan_outline() -> PackedVector2Array:
	var r := 0.28 if is_rule_mistake else 0.2
	return PackedVector2Array([to_plan(Vector3(0, 0, -r)), to_plan(Vector3(r, 0, 0)), to_plan(Vector3(0, 0, r)), to_plan(Vector3(-r, 0, 0))])

func plan_label() -> String:
	return ("⚠ " if is_rule_mistake else "") + action

func manifest_entry() -> Dictionary:
	return {"pos": global_position if is_inside_tree() else position, "action": action, "rule_tag": rule_tag,
		"foreshadow_sec": foreshadow_sec, "dialogue_id": dialogue_id, "is_rule_mistake": is_rule_mistake}

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()
	if not Engine.is_editor_hint():
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("f08a4b") if is_rule_mistake else Color("5ec8e8")
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "BeatMarker"
	mi.mesh = sm
	mi.position.y = 0.25
	mi.set_meta(GENERATED_META, true)
	add_child(mi)
	var tag := Label3D.new()
	tag.name = "BeatTag"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.pixel_size = 0.003
	tag.modulate = mat.albedo_color.lightened(0.3)
	tag.text = "%s%s%s" % [plan_label(), (" · " + rule_tag) if rule_tag != "" else "", (" · 前摇 %.1f s" % foreshadow_sec) if foreshadow_sec > 0.0 else ""]
	tag.position.y = 0.7
	tag.set_meta(GENERATED_META, true)
	add_child(tag)

## Moving a beat redraws its route's line.
func shape_changed() -> void:
	super.shape_changed()
	var route := get_parent()
	if route != null and route.has_method("route_manifest") and route.is_inside_tree():
		route.mesh_changed()
