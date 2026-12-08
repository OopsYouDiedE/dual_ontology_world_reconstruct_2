@tool
extends Node3D
class_name CheckoutBell3D
## C-01 front desk checkout bell: closes the transaction (CHECKED_IN / BREACHED -> CLOSED)
## when required keys have been placed in the copper tray.

const TAG := &"checkout_bell"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_BELL := Color("f5c542")

@export var hotel_id := "inn":
	set(v):
		hotel_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var require_all_keys_in_tray := true
@export_range(0.0, 5.0, 0.1) var ring_cooldown := 0.8
@export var interact_action := "":
	set(v):
		interact_action = v
		_sync_interactable()
@export var auto_interactable := true

var cooldown_left := 0.0

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint() and auto_interactable:
		_ensure_interactable()
	_sync_interactable()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(hotel_id if hotel_id.strip_edges() != "" else str(name))

func resolved_action() -> String:
	return interact_action.strip_edges() if interact_action.strip_edges() != "" else ("chk_bell:" + fact_id())

func tick_cooldown(delta: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left = maxf(0.0, cooldown_left - delta)

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "chk_bell_" + fact_id()
	it.title_zh = "退房铜铃"
	it.title_en = "Checkout Bell"
	it.verb_zh = "摇响退房铃"
	it.verb_en = "Ring checkout bell"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.18, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if hotel_id.strip_edges() == "":
		out.append("CheckoutBell3D '%s': hotel_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.24, 0.22, 0.24), Vector3(0.0, 0.11, 0.0), COLOR_BELL))
	var tag := Gizmo.label("C-01 Bell · %s" % fact_id(), COLOR_BELL, 0.0026)
	tag.position = Vector3(0.0, 0.42, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
