@tool
extends Node3D
class_name DryPlateSource3D
## M-02 silver-halide dry plate capture subject OR darkroom recoating station.
## When `is_darkroom_station == false`, interacting (`capture_plate:<id>`) captures `plate_kind`
## (e.g. "door" / "ladder") onto the player's blank dry plate.
## When `is_darkroom_station == true`, interacting (`recoat_plate:<id>`) supplies a fresh blank
## dry plate to prevent softlocks after a failed 15s double exposure.

const TAG := &"dry_plate_source"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_SILVER := Color("c9b896")
const COLOR_DARKROOM := Color("c95858")

@export var source_id := "arch_door_src":
	set(v):
		source_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var plate_kind := "door":
	set(v):
		plate_kind = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var is_darkroom_station := false:
	set(v):
		is_darkroom_station = v
		_rebuild_visuals()
		_sync_interactable()
		_redraw()

@export var auto_interactable := true

var _vis_root: Node3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_redraw()

func resolved_id() -> String:
	return source_id.strip_edges() if source_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func kind_key() -> String:
	return Facts.sanitize_id(plate_kind) if plate_kind.strip_edges() != "" else ""

func resolved_action() -> String:
	return ("recoat_plate:" if is_darkroom_station else "capture_plate:") + fact_id()

func published_facts() -> PackedStringArray:
	return PackedStringArray([
		"dry_plate_loaded",
		"dry_plate_kind",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if source_id.strip_edges() == "":
		out.append("DryPlateSource3D '%s': source_id is empty." % name)
	if not is_darkroom_station and plate_kind.strip_edges() == "":
		out.append("DryPlateSource3D '%s': plate_kind is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = ("m02_darkroom_" if is_darkroom_station else "m02_src_") + fact_id()
	it.title_zh = "暗房干版重涂台" if is_darkroom_station else ("母版摄影物：" + kind_key())
	it.title_en = "Darkroom Recoat Tray" if is_darkroom_station else ("Plate Source: " + kind_key())
	it.verb_zh = "补充空白银盐干版" if is_darkroom_station else "拍摄母版影像"
	it.verb_en = "Recoat blank dry plate" if is_darkroom_station else "Capture archetype"
	it.action_id = resolved_action()
	it.position = Vector3(0.0, 1.0, 0.0)
	it.dist_activatable = 2.6
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "PlateSourceVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 0.88, 0.6) if is_darkroom_station else Vector3(1.1, 2.0, 0.14)
	m.mesh = bm
	m.position = Vector3(0.0, 0.44 if is_darkroom_station else 1.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("422222") if is_darkroom_station else Color("5c5242")
	mat.emission_enabled = true
	mat.emission = COLOR_DARKROOM if is_darkroom_station else COLOR_SILVER
	mat.emission_energy_multiplier = 0.75 if is_darkroom_station else 0.45
	m.material_override = mat
	_vis_root.add_child(m)

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	var col := COLOR_DARKROOM if is_darkroom_station else COLOR_SILVER
	var sz := Vector3(1.0, 1.0, 0.65) if is_darkroom_station else Vector3(1.2, 2.1, 0.25)
	root.add_child(Gizmo.box(sz, Vector3(0.0, sz.y * 0.5, 0.0), col))
	var lbl := "M-02 暗房重涂台 · %s" % fact_id() if is_darkroom_station else "M-02 母版源 · %s [%s]" % [fact_id(), kind_key()]
	var tag := Gizmo.label(lbl, col, 0.0032)
	tag.position = Vector3(0.0, sz.y + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
