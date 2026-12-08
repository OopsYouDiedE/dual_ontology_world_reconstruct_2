@tool
extends Node3D
class_name AnnotatedMapBoard3D
## I-03 physical wall/desk old map board.
## Default printed ink shows an outdated/misleading route; inspecting with lantern backlight
## (`inspect_map:<id>`) reveals the immutable physical crease & pencil annotations, setting
## `map_truth_revealed_<id> = true`.

const TAG := &"annotated_map"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_OCHRE := Color("d96b52")
const COLOR_CREASE := Color("ffe38a")

@export var map_id := "east_wing_map":
	set(v):
		map_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var printed_label := "PRINTED INK: EAST DOOR (OUTDATED)"
@export var pencil_truth_label := "CREASE & PENCIL: WEST ARCHIVE (TRUE)"
@export var requires_lantern_backlight := true
@export var reveal_target_ids := PackedStringArray()
@export var auto_interactable := true

var truth_revealed := false
var _pencil_node: Label3D
var _crease_mesh: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		if auto_interactable:
			_ensure_interactable()
		_ensure_board_visuals()
		set_truth_revealed(false)
	_sync_interactable()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(map_id if map_id.strip_edges() != "" else str(name))

func resolved_action() -> String:
	return "inspect_map:" + fact_id()

func set_truth_revealed(on: bool) -> void:
	truth_revealed = on
	if _pencil_node != null and is_instance_valid(_pencil_node):
		_pencil_node.visible = truth_revealed
	if _crease_mesh != null and is_instance_valid(_crease_mesh):
		_crease_mesh.visible = truth_revealed

func published_facts() -> PackedStringArray:
	return PackedStringArray([
		"old_map_diverges",
		"map_truth_revealed_" + fact_id(),
	])

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "i03_map_" + fact_id()
	it.title_zh = "旧建筑平面图"
	it.title_en = "Annotated Old Map"
	it.verb_zh = "提灯透视折痕与铅笔批注"
	it.verb_en = "Backlight crease & pencil notes"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.15, 0.14)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _ensure_board_visuals() -> void:
	if _pencil_node != null and is_instance_valid(_pencil_node):
		return
	var holder := Node3D.new()
	holder.name = "MapOverlay"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var printed := Label3D.new()
	printed.text = printed_label
	printed.font_size = 32
	printed.pixel_size = 0.0022
	printed.modulate = Color("2b2620")
	printed.outline_size = 4
	printed.outline_modulate = Color("e8dfc8")
	printed.position = Vector3(0.0, 0.18, 0.06)
	holder.add_child(printed)

	_crease_mesh = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.35, 0.025, 0.015)
	_crease_mesh.mesh = cm
	_crease_mesh.position = Vector3(0.0, 0.0, 0.065)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = COLOR_CREASE
	cmat.emission_enabled = true
	cmat.emission = COLOR_CREASE
	cmat.emission_energy_multiplier = 2.6
	_crease_mesh.material_override = cmat
	holder.add_child(_crease_mesh)

	_pencil_node = Label3D.new()
	_pencil_node.text = pencil_truth_label
	_pencil_node.font_size = 34
	_pencil_node.pixel_size = 0.0023
	_pencil_node.modulate = COLOR_CREASE
	_pencil_node.outline_size = 8
	_pencil_node.outline_modulate = Color("2a1c0a")
	_pencil_node.position = Vector3(0.0, -0.16, 0.07)
	holder.add_child(_pencil_node)

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if map_id.strip_edges() == "":
		out.append("AnnotatedMapBoard3D '%s': map_id is empty." % name)
	if pencil_truth_label.strip_edges() == "":
		out.append("AnnotatedMapBoard3D '%s': pencil_truth_label is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.4, 0.9, 0.10), Vector3.ZERO, COLOR_OCHRE))
	var tag := Gizmo.label("I-03 Map · %s" % fact_id(), COLOR_OCHRE, 0.0028)
	tag.position = Vector3(0.0, 0.65, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
