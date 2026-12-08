@tool
extends Node3D
class_name TaggedProp3D
## U-02 semantically tagged prop (muddy boot, kitchen cleaver, ledger, etc.).
## Can be picked up, carried, dropped, and wrapped in oilcloth/leather via ContainmentWrap3D
## to smuggle across forbidden FunctionalZone3D volumes without triggering contamination.

const TAG := &"tagged_prop"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_PROP := Color("7fe096")
const COLOR_WRAPPED := Color("b59b72")

@export var prop_id := "muddy_boot":
	set(v):
		prop_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Semantic category tag (e.g. "entry", "kitchen", "dining", "study", "bedroom", "sanctuary").
@export var category_tag := "entry":
	set(v):
		category_tag = v
		_redraw()

## Home functional zone tag (defaults to category_tag if empty).
@export var home_zone_tag := "entry":
	set(v):
		home_zone_tag = v
		_redraw()

@export var wrappable := true
@export var starts_wrapped := false
## Optional gameplay capability when unwrapped (e.g. "cut_seal").
@export var tool_capability := ""
@export var title_zh := "跨界旧物"
@export var title_en := "Tagged Prop"
@export var auto_interactable := true

var carried := false
var wrapped := false
var _home_transform := Transform3D.IDENTITY
var _home_recorded := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	wrapped = starts_wrapped
	if not Engine.is_editor_hint():
		_home_transform = global_transform
		_home_recorded = true
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_sync_visuals()
	_redraw()

func resolved_id() -> String:
	return Facts.sanitize_id(prop_id if prop_id.strip_edges() != "" else str(name))

func resolved_tag() -> String:
	var raw := home_zone_tag.strip_edges() if home_zone_tag.strip_edges() != "" else category_tag.strip_edges()
	return Facts.sanitize_id(raw)

func resolved_action() -> String:
	return "cont_pick:" + resolved_id()

func set_carried(on: bool, drop_world_pos := Vector3.ZERO) -> void:
	carried = on
	var it := get_node_or_null("Interactable")
	if carried:
		visible = false
		if it != null and it.get("enabled") != null:
			it.set("enabled", false)
	else:
		if is_inside_tree() and drop_world_pos != Vector3.ZERO:
			global_position = drop_world_pos
		visible = true
		if it != null and it.get("enabled") != null:
			it.set("enabled", true)
	_sync_visuals()

func set_wrapped(on: bool) -> void:
	wrapped = on and wrappable
	_sync_visuals()

func reset_home() -> void:
	carried = false
	wrapped = starts_wrapped
	if _home_recorded and is_inside_tree():
		global_transform = _home_transform
	visible = true
	var it := get_node_or_null("Interactable")
	if it != null and it.get("enabled") != null:
		it.set("enabled", true)
	_sync_visuals()

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "cont_prop_" + resolved_id()
	it.title_zh = title_zh
	it.title_en = title_en
	it.verb_zh = "拾取"
	it.verb_en = "Pick up"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.16, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _sync_visuals() -> void:
	var exp_node := get_node_or_null("ExposedMesh") as Node3D
	var wrap_node := get_node_or_null("WrappedMesh") as Node3D
	if exp_node != null:
		exp_node.visible = not wrapped
	if wrap_node != null:
		wrap_node.visible = wrapped

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if prop_id.strip_edges() == "":
		out.append("TaggedProp3D '%s': prop_id is empty." % name)
	if resolved_tag() == "":
		out.append("TaggedProp3D '%s': category_tag / home_zone_tag is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var col := COLOR_WRAPPED if starts_wrapped else COLOR_PROP
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.32, 0.22, 0.32), Vector3(0.0, 0.11, 0.0), col))
	var cap := (" · " + tool_capability) if tool_capability != "" else ""
	var tag := Gizmo.label("Prop · %s [%s]%s" % [resolved_id(), resolved_tag().to_upper(), cap], col, 0.0025)
	tag.position = Vector3(0.0, 0.36, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
