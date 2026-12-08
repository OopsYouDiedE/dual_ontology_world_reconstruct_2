@tool
extends Node3D
class_name VolumeProp3D
## P-03 movable discrete-volume object (`small=1`, `medium=2`, `large=3`).
## Can be picked up (`vol_pick:<prop_id>`), placed onto a VolumeSlot3D (`vol_place:<slot_id>`),
## or dropped at the player's feet (`vol_drop`).

const TAG := &"volume_prop"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_SMALL := Color("7fd18b")
const COLOR_MEDIUM := Color("f0b44c")
const COLOR_LARGE := Color("d95b43")

@export var prop_id := "brass_weight":
	set(v):
		prop_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_enum("small", "medium", "large") var volume_class := "small":
	set(v):
		volume_class = v
		_redraw()

@export var title_zh := "体积器物"
@export var title_en := "Volume Object"
@export var is_key_objective := false
@export var auto_interactable := true

var carried := false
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

func resolved_id() -> String:
	return Facts.sanitize_id(prop_id if prop_id.strip_edges() != "" else str(name))

func volume_units() -> int:
	match volume_class:
		"medium": return 2
		"large": return 3
		_: return 1

func resolved_action() -> String:
	return "vol_pick:" + resolved_id()

func present() -> bool:
	return is_inside_tree() and is_visible_in_tree() and not carried

func set_carried(on: bool, place_world_pos := Vector3.ZERO) -> void:
	carried = on
	var it := get_node_or_null("Interactable")
	if carried:
		visible = false
		if it != null and it.get("enabled") != null:
			it.set("enabled", false)
	else:
		if is_inside_tree() and place_world_pos != Vector3.ZERO:
			global_position = place_world_pos
		visible = true
		if it != null and it.get("enabled") != null:
			it.set("enabled", true)

func reset_home() -> void:
	carried = false
	if _home_recorded and is_inside_tree():
		global_transform = _home_transform
	visible = true
	var it := get_node_or_null("Interactable")
	if it != null and it.get("enabled") != null:
		it.set("enabled", true)

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "p03_prop_" + resolved_id()
	it.title_zh = "%s [%s=%d]" % [title_zh, volume_class, volume_units()]
	it.title_en = "%s [%s=%d]" % [title_en, volume_class, volume_units()]
	it.verb_zh = "拾取"
	it.verb_en = "Pick up"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.16, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if prop_id.strip_edges() == "":
		out.append("VolumeProp3D '%s': prop_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var u := volume_units()
	var col := COLOR_SMALL if u == 1 else (COLOR_MEDIUM if u == 2 else COLOR_LARGE)
	var sz := 0.18 + 0.08 * u
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(sz, sz, sz), Vector3(0.0, sz * 0.5, 0.0), col))
	var mark: String = PackedStringArray(["I", "II", "III"])[u - 1]
	var tag := Gizmo.label("P-03 %s [%s=%d]" % [resolved_id(), mark, u], col, 0.0024)
	tag.position = Vector3(0.0, sz + 0.24, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
