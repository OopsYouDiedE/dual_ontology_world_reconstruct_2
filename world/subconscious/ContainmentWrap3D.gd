@tool
extends Node3D
class_name ContainmentWrap3D
## U-02 oilcloth / sealed leather satchel: once picked up (or used as a packing station),
## lets the player one-press wrap/unwrap the currently carried TaggedProp3D to suppress
## cross-zone contamination while smuggling tools through forbidden rooms.

const TAG := &"containment_wrap"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_WRAP := Color("c9ab78")

enum WrapMode { PORTABLE_OILCLOTH = 0, DESK_PACKING_STATION = 1 }

@export var wrap_id := "oilcloth":
	set(v):
		wrap_id = v
		_sync_interactable()
		_redraw()

@export var wrap_mode: WrapMode = WrapMode.PORTABLE_OILCLOTH:
	set(v):
		wrap_mode = v
		_sync_interactable()
		_redraw()

@export_range(1, 4, 1) var capacity := 1
@export var auto_interactable := true

var acquired := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint() and auto_interactable:
		_ensure_interactable()
	_sync_interactable()
	_redraw()

func resolved_id() -> String:
	return Facts.sanitize_id(wrap_id if wrap_id.strip_edges() != "" else str(name))

func resolved_action() -> String:
	if wrap_mode == WrapMode.DESK_PACKING_STATION:
		return "cont_wrap"
	return "cont_acquire_wrap:" + resolved_id()

func set_acquired(on: bool) -> void:
	acquired = on
	if wrap_mode == WrapMode.PORTABLE_OILCLOTH:
		visible = not acquired
		var it := get_node_or_null("Interactable")
		if it != null and it.get("enabled") != null:
			it.set("enabled", not acquired)

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "cont_wrap_" + resolved_id()
	it.title_zh = "油布皮包" if wrap_mode == WrapMode.PORTABLE_OILCLOTH else "油布封包台"
	it.title_en = "Oilcloth Satchel" if wrap_mode == WrapMode.PORTABLE_OILCLOTH else "Oilcloth Packing Desk"
	it.verb_zh = "拾取油布" if wrap_mode == WrapMode.PORTABLE_OILCLOTH else "包裹 / 拆包"
	it.verb_en = "Take oilcloth" if wrap_mode == WrapMode.PORTABLE_OILCLOTH else "Wrap / unwrap"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.16, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if wrap_id.strip_edges() == "":
		out.append("ContainmentWrap3D '%s': wrap_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.40, 0.16, 0.30), Vector3(0.0, 0.08, 0.0), COLOR_WRAP))
	var mode_str: String = "OILCLOTH" if wrap_mode == WrapMode.PORTABLE_OILCLOTH else "STATION"
	var tag := Gizmo.label("U-02 Wrap · %s [%s cap:%d]" % [resolved_id(), mode_str, capacity], COLOR_WRAP, 0.0025)
	tag.position = Vector3(0.0, 0.34, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
