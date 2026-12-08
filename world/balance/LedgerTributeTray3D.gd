@tool
extends Node3D
class_name LedgerTributeTray3D
## B-01 brass tribute tray: allows the player to deposit tangible tribute chips
## (`pay_tribute:<tray_id>`) to offset accumulated causal debt and lift Hubris Liquidation.

const TAG := &"balance_tray"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_BRONZE := Color("d4a24c")

@export var tray_id := "main_tray":
	set(v):
		tray_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var scale_id := "main":
	set(v):
		scale_id = v
		_redraw()

@export_range(1, 10, 1) var tribute_value := 2:
	set(v):
		tribute_value = maxi(1, v)
		_redraw()

@export_range(1, 20, 1) var max_deposits := 6
@export var auto_interactable := true

var deposits := 0

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint() and auto_interactable:
		_ensure_interactable()
	_sync_interactable()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(tray_id if tray_id.strip_edges() != "" else str(name))

func scale_key() -> String:
	return Facts.sanitize_id(scale_id if scale_id.strip_edges() != "" else "main")

func resolved_action() -> String:
	return "pay_tribute:" + fact_id()

func paid_total() -> int:
	return deposits * tribute_value

func max_payable() -> int:
	return max_deposits * tribute_value

func deposit_one() -> bool:
	if deposits >= max_deposits:
		return false
	deposits += 1
	return true

func reset_deposits() -> void:
	deposits = 0

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "b01_tray_" + fact_id()
	it.title_zh = "平账铜盘"
	it.title_en = "Brass Tribute Tray"
	it.verb_zh = "抵押筹码平账 (-%d 赤字)" % tribute_value
	it.verb_en = "Pay tribute (-%d debt)" % tribute_value
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.16, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if tray_id.strip_edges() == "":
		out.append("LedgerTributeTray3D '%s': tray_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.46, 0.12, 0.36), Vector3(0.0, 0.06, 0.0), COLOR_BRONZE))
	var tag := Gizmo.label("B-01 Tray · %s\n(-%d × %d)" % [fact_id(), tribute_value, max_deposits], COLOR_BRONZE, 0.0025)
	tag.position = Vector3(0.0, 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
