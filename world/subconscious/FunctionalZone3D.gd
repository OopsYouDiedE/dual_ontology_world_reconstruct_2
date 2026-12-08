@tool
extends Node3D
class_name FunctionalZone3D
## U-02 functional room volume: defines what semantic category this room belongs to
## (`entry`, `dining`, `kitchen`, `study`, `bedroom`, `sanctuary`) and which foreign item tags
## are taboo inside it. Unwrapped taboo items build `zone_grace_<id>` from 0.0 to 1.0 over
## `grace_duration` seconds, then set `zone_tainted_<id> = true` to lock room doors.

const TAG := &"functional_zone"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_CONTAM := Color("6ec47e")

enum ZoneTag { ENTRY = 0, DINING = 1, KITCHEN = 2, STUDY = 3, BEDROOM = 4, SANCTUARY = 5 }

const TAG_NAMES := ["entry", "dining", "kitchen", "study", "bedroom", "sanctuary"]

@export var zone_id := "dining":
	set(v):
		zone_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var zone_tag: ZoneTag = ZoneTag.DINING:
	set(v):
		zone_tag = v
		_redraw()

## Explicit forbidden tags (e.g. ["entry", "kitchen"]). Empty = use default 1900 taboo matrix.
@export var forbidden_tags := PackedStringArray():
	set(v):
		forbidden_tags = v
		_redraw()

@export var bounds_size := Vector3(6.0, 3.2, 6.0):
	set(v):
		bounds_size = v.max(Vector3(0.5, 0.5, 0.5))
		_redraw()

@export var bounds_offset := Vector3(0.0, 1.6, 0.0):
	set(v):
		bounds_offset = v
		_redraw()

@export_range(1.0, 60.0, 0.5) var grace_duration := 15.0:
	set(v):
		grace_duration = maxf(0.5, v)
		_redraw()

@export_range(0.5, 10.0, 0.5) var recovery_rate := 2.0

## If true, starts already tainted (meter = 1.0) for zero-text return-to-home tutorials.
@export var start_tainted := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	_redraw()

static func tag_to_string(t: int) -> String:
	return TAG_NAMES[clampi(t, 0, TAG_NAMES.size() - 1)]

static func default_forbidden_for(t: int) -> PackedStringArray:
	match t:
		ZoneTag.DINING:
			return PackedStringArray(["entry", "kitchen", "bedroom"])
		ZoneTag.STUDY:
			return PackedStringArray(["kitchen", "entry", "bedroom"])
		ZoneTag.KITCHEN:
			return PackedStringArray(["bedroom", "sanctuary"])
		ZoneTag.BEDROOM:
			return PackedStringArray(["kitchen", "entry"])
		ZoneTag.SANCTUARY:
			return PackedStringArray(["kitchen", "entry", "bedroom"])
		_:
			return PackedStringArray()

func resolved_id() -> String:
	return zone_id.strip_edges() if zone_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func zone_tag_name() -> String:
	return tag_to_string(int(zone_tag))

func effective_forbidden_tags() -> PackedStringArray:
	if not forbidden_tags.is_empty():
		var out := PackedStringArray()
		for t in forbidden_tags:
			var s := Facts.sanitize_id(str(t))
			if s != "":
				out.append(s)
		return out
	return default_forbidden_for(int(zone_tag))

func is_tag_forbidden(item_tag: String) -> bool:
	var norm := Facts.sanitize_id(item_tag)
	if norm == "" or norm == zone_tag_name():
		return false
	return effective_forbidden_tags().has(norm)

func contains_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos) - bounds_offset
	var h := bounds_size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func published_facts() -> PackedStringArray:
	var id := fact_id()
	var out := PackedStringArray([
		"zone_exposed_" + id,
		"zone_grace_" + id,
		"zone_tainted_" + id,
		"item_out_of_place",
	])
	for tn in TAG_NAMES:
		out.append("carrying_exposed_" + tn)
		out.append("carrying_wrapped_" + tn)
	return out

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if zone_id.strip_edges() == "":
		out.append("FunctionalZone3D '%s': zone_id is empty." % name)
	elif Facts.sanitize_id(zone_id) != zone_id:
		out.append("FunctionalZone3D '%s': zone_id '%s' should be lowercase identifier." % [name, zone_id])
	if bounds_size.x < 1.0 or bounds_size.z < 1.0:
		out.append("FunctionalZone3D '%s': bounds_size is very small (%s)." % [name, str(bounds_size)])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(bounds_size, bounds_offset, COLOR_CONTAM))
	var forb := ", ".join(effective_forbidden_tags())
	var text := "U-02 · %s\n[%s] ✕ %s (%.0fs)" % [fact_id(), zone_tag_name().to_upper(), forb if forb != "" else "-", grace_duration]
	var tag := Gizmo.label(text, COLOR_CONTAM, 0.0030)
	tag.position = bounds_offset + Vector3(0.0, bounds_size.y * 0.5 + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
