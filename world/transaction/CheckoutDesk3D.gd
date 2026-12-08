@tool
extends Node3D
class_name CheckoutDesk3D
## C-01 front desk copper tray: accepts all held RoomKey3D items for `hotel_id` with one press.

const TAG := &"checkout_desk"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_COPPER := Color("e8a849")
const COLOR_READY := Color("4ee07a")

@export var hotel_id := "inn":
	set(v):
		hotel_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Key IDs required in tray before bell closes transaction. Empty = all RoomKey3D for this hotel_id.
@export var required_keys := PackedStringArray()
@export var tray_socket_offset := Vector3(0.0, 0.06, 0.0)
@export var interact_action := "":
	set(v):
		interact_action = v
		_sync_interactable()
@export var auto_interactable := true

var keys_in_tray := PackedStringArray()

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint() and auto_interactable:
		_ensure_interactable()
	_sync_interactable()
	_sync_visuals()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(hotel_id if hotel_id.strip_edges() != "" else str(name))

func resolved_action() -> String:
	return interact_action.strip_edges() if interact_action.strip_edges() != "" else ("chk_tray:" + fact_id())

func tray_world_position() -> Vector3:
	return to_global(tray_socket_offset)

func set_keys_in_tray(keys: PackedStringArray) -> void:
	keys_in_tray = keys.duplicate()
	_sync_visuals()

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "chk_tray_" + fact_id()
	it.title_zh = "前台铜盘"
	it.title_en = "Front Desk Copper Tray"
	it.verb_zh = "丢入房钥"
	it.verb_en = "Drop room key"
	it.action_id = resolved_action()
	it.anchor_offset = tray_socket_offset + Vector3(0.0, 0.16, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _sync_visuals() -> void:
	var indicator := get_node_or_null("TrayIndicator") as MeshInstance3D
	if indicator != null:
		var mat := StandardMaterial3D.new()
		var col := COLOR_READY if not keys_in_tray.is_empty() else COLOR_COPPER
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.2 if not keys_in_tray.is_empty() else 0.5
		indicator.material_override = mat

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if hotel_id.strip_edges() == "":
		out.append("CheckoutDesk3D '%s': hotel_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.45, 0.12, 0.35), tray_socket_offset, COLOR_COPPER))
	var tag := Gizmo.label("C-01 Desk · %s" % fact_id(), COLOR_COPPER, 0.0026)
	tag.position = tray_socket_offset + Vector3(0.0, 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
