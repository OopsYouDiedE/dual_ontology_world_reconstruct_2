@tool
extends Node3D
class_name CheckoutZone3D
## C-01 transaction boundary (hotel / affiliated inn zone).
## Leaving this volume (or crossing an EMERGENCY_WINDOW) while CHECKED_IN triggers BREACHED,
## locking all STANDARD_AFFILIATED doors for `hotel_id` until keys are returned + bell rung
## or a TelegraphReset3D clears the debt.

const TAG := &"checkout_zone"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_AMBER := Color("e8a849")

@export var hotel_id := "inn":
	set(v):
		hotel_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var bounds_size := Vector3(10.0, 3.5, 10.0):
	set(v):
		bounds_size = v.max(Vector3(0.5, 0.5, 0.5))
		_redraw()

@export var bounds_offset := Vector3(0.0, 1.75, 0.0):
	set(v):
		bounds_offset = v
		_redraw()

## If true, the player starts CHECKED_IN upon entering the level (no key pickup needed first).
@export var start_checked_in := false:
	set(v):
		start_checked_in = v
		_redraw()

## Allows VIP_RESIDENT_ONLY internal doors to open while CHECKED_IN.
@export var allow_vip_exploit := true

## Grace time (seconds) outside bounds before BREACHED triggers (0 = immediate).
@export_range(0.0, 3.0, 0.05) var breach_grace_sec := 0.25
## Live causal debt chips reported in `debt_c01` while this hotel is BREACHED (0 = cleared on checkout).
@export_range(0, 10, 1) var breach_debt := 2

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	_redraw()

func resolved_id() -> String:
	return hotel_id.strip_edges() if hotel_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"checkout_state_" + id,
		"checkout_open_" + id,
		"affiliated_locked_" + id,
		"keys_returned_" + id,
		"telegraph_used_" + id,
		"checkout_pending",
		"debt_c01",
	])

func contains_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos) - bounds_offset
	var h := bounds_size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var id := resolved_id()
	if hotel_id.strip_edges() == "":
		out.append("CheckoutZone3D '%s': hotel_id is empty." % name)
	elif Facts.sanitize_id(hotel_id) != hotel_id:
		out.append("CheckoutZone3D '%s': hotel_id '%s' should be a lowercase identifier (e.g. '%s')." % [name, hotel_id, id])
	if bounds_size.x < 1.0 or bounds_size.z < 1.0:
		out.append("CheckoutZone3D '%s': bounds_size is very small (%s)." % [name, str(bounds_size)])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(bounds_size, bounds_offset, COLOR_AMBER))
	var state_hint := "start: CHECKED_IN" if start_checked_in else "start: IDLE"
	var tag := Gizmo.label("C-01 · %s\n[%s]" % [fact_id(), state_hint], COLOR_AMBER, 0.0032)
	tag.position = bounds_offset + Vector3(0.0, bounds_size.y * 0.5 + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
