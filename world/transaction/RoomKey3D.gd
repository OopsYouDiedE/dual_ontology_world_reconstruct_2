@tool
extends Node3D
class_name RoomKey3D
## C-01 physical room key: picking it up enters CHECKED_IN for `hotel_id`.
## Dropping it into the matching CheckoutDesk3D tray and ringing CheckoutBell3D closes the transaction.

const TAG := &"checkout_key"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_KEY := Color("f7d154")
const COLOR_HOT := Color("f04b3a")

enum HolderState { WORLD = 0, HELD = 1, IN_TRAY = 2 }

@export var hotel_id := "inn":
	set(v):
		hotel_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var key_id := "room_304":
	set(v):
		key_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var starts_held := false
@export var glow_when_breached := true
@export var interact_action := "":
	set(v):
		interact_action = v
		_sync_interactable()
@export var auto_interactable := true

var holder_state: int = HolderState.WORLD
var _home_transform := Transform3D.IDENTITY
var _home_recorded := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_home_transform = global_transform
		_home_recorded = true
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_redraw()

func hotel_key() -> String:
	return Facts.sanitize_id(hotel_id if hotel_id.strip_edges() != "" else "inn")

func resolved_key_id() -> String:
	return Facts.sanitize_id(key_id if key_id.strip_edges() != "" else str(name))

func resolved_action() -> String:
	return interact_action.strip_edges() if interact_action.strip_edges() != "" else ("chk_key:" + resolved_key_id())

func set_holder_state(state: int, tray_world_pos := Vector3.ZERO) -> void:
	holder_state = state
	var it := get_node_or_null("Interactable")
	match state:
		HolderState.WORLD:
			if _home_recorded and is_inside_tree():
				global_transform = _home_transform
			visible = true
			if it != null and it.get("enabled") != null:
				it.set("enabled", true)
		HolderState.HELD:
			visible = false
			if it != null and it.get("enabled") != null:
				it.set("enabled", false)
		HolderState.IN_TRAY:
			if is_inside_tree() and tray_world_pos != Vector3.ZERO:
				global_position = tray_world_pos
			visible = true
			if it != null and it.get("enabled") != null:
				it.set("enabled", false)

func set_breached_glow(on: bool) -> void:
	if not glow_when_breached:
		return
	var mesh := get_node_or_null("KeyMesh") as MeshInstance3D
	if mesh != null and mesh.material_override is StandardMaterial3D:
		var mat := (mesh.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = COLOR_HOT if on else COLOR_KEY
		mat.emission_energy_multiplier = 2.4 if on else 0.6
		mesh.material_override = mat

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "chk_key_" + resolved_key_id()
	it.title_zh = "房钥 · " + resolved_key_id()
	it.title_en = "Room Key · " + resolved_key_id()
	it.verb_zh = "拾取房钥"
	it.verb_en = "Pick up room key"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.14, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if hotel_id.strip_edges() == "":
		out.append("RoomKey3D '%s': hotel_id is empty." % name)
	if key_id.strip_edges() == "":
		out.append("RoomKey3D '%s': key_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.22, 0.08, 0.14), Vector3(0.0, 0.04, 0.0), COLOR_KEY))
	var tag := Gizmo.label("Key · %s (%s)" % [resolved_key_id(), hotel_key()], COLOR_KEY, 0.0024)
	tag.position = Vector3(0.0, 0.30, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
