@tool
extends Node3D
class_name PocketWatchSyncPoint3D
## T-01 pocket-watch calibration plinth:
##   - Sync watch (`sync_watch:<pendulum_id>`): aligns pocket watch to hall pendulum (offset = 0).
##   - Offset watch (`offset_watch:<pendulum_id>`): intentionally shifts watch +1 beat to force
##     double-tick resonance and warp through a TemporalGate3D into the hidden mis-warped wing.

const TAG := &"temporal_sync_point"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_AMBER := Color("f0b44c")

@export var pendulum_id := "hall":
	set(v):
		pendulum_id = v
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var allow_manual_offset := true:
	set(v):
		allow_manual_offset = v
		_redraw()

@export var auto_interactable := true

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint() and auto_interactable:
		_ensure_interactables()
	_sync_interactables()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(pendulum_id if pendulum_id.strip_edges() != "" else "hall")

func _ensure_interactables() -> void:
	if get_node_or_null("SyncInteractable") == null:
		var it := Interactable.new()
		it.name = "SyncInteractable"
		it.interactable_id = "t01_sync_" + fact_id()
		it.title_zh = "傅科摆校表台"
		it.title_en = "Pendulum Watch Plinth"
		it.verb_zh = "对摆校准怀表"
		it.verb_en = "Sync pocket watch"
		it.action_id = "sync_watch:" + fact_id()
		it.anchor_offset = Vector3(-0.22, 0.25, 0.0)
		add_child(it)
	if allow_manual_offset and get_node_or_null("OffsetInteractable") == null:
		var it2 := Interactable.new()
		it2.name = "OffsetInteractable"
		it2.interactable_id = "t01_offset_" + fact_id()
		it2.title_zh = "怀表拨偏发条"
		it2.title_en = "Watch Offset Lever"
		it2.verb_zh = "拨偏怀表 1 格（卡双跳）"
		it2.verb_en = "Offset watch +1 beat (force double-tick)"
		it2.action_id = "offset_watch:" + fact_id()
		it2.anchor_offset = Vector3(0.22, 0.25, 0.0)
		add_child(it2)

func _sync_interactables() -> void:
	var s := get_node_or_null("SyncInteractable")
	if s != null and s.get("action_id") != null:
		s.set("action_id", "sync_watch:" + fact_id())
	var o := get_node_or_null("OffsetInteractable")
	if o != null and o.get("action_id") != null:
		o.set("action_id", "offset_watch:" + fact_id())

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if pendulum_id.strip_edges() == "":
		out.append("PocketWatchSyncPoint3D '%s': pendulum_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.65, 0.45, 0.45), Vector3(0.0, 0.225, 0.0), COLOR_AMBER))
	var tag := Gizmo.label("T-01 Sync · %s%s" % [fact_id(), "\n(+manual offset)" if allow_manual_offset else ""], COLOR_AMBER, 0.0026)
	tag.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
