@tool
extends Node3D
class_name TelegraphReset3D
## C-01 street-corner bankruptcy telegraph booth: anti-softlock safety valve.
## Clears BREACHED affiliated door locks (returning state to IDLE) at the cost of `debt_c01`.

const TAG := &"checkout_telegraph"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_BRONZE := Color("62b6cb")

## Empty = resets all affiliated hotels; non-empty = resets that specific hotel_id.
@export var hotel_id := "":
	set(v):
		hotel_id = v
		_sync_interactable()
		_redraw()

@export var cost_label_zh := "发送破产销号急电"
@export var cost_label_en := "Wire bankruptcy checkout reset"
@export_range(0, 10, 1) var debt_cost := 1
@export_range(0.0, 10.0, 0.25) var reset_delay_sec := 2.0
@export var interact_action := "":
	set(v):
		interact_action = v
		_sync_interactable()
@export var auto_interactable := true

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint() and auto_interactable:
		_ensure_interactable()
	_sync_interactable()
	_redraw()

func hotel_key() -> String:
	return Facts.sanitize_id(hotel_id) if hotel_id.strip_edges() != "" else ""

func resolved_action() -> String:
	if interact_action.strip_edges() != "":
		return interact_action.strip_edges()
	var h := hotel_key()
	return "chk_telegraph:" + (h if h != "" else "all")

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	var suffix := hotel_key() if hotel_key() != "" else "all"
	it.interactable_id = "chk_telegraph_" + suffix
	it.title_zh = "街角销号电报亭"
	it.title_en = "Street Telegraph Booth"
	it.verb_zh = cost_label_zh
	it.verb_en = cost_label_en
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 1.25, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func rule_warnings() -> PackedStringArray:
	return PackedStringArray()

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.9, 1.9, 0.9), Vector3(0.0, 0.95, 0.0), COLOR_BRONZE))
	var scope_txt := hotel_key() if hotel_key() != "" else "ALL"
	var tag := Gizmo.label("C-01 Telegraph · %s\n(%.1fs)" % [scope_txt, reset_delay_sec], COLOR_BRONZE, 0.0028)
	tag.position = Vector3(0.0, 2.25, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
