@tool
extends Node3D
class_name VolumeSlot3D
## P-03 brass equal-volume pedestal slot (1/2/3 discrete volume units, combinable).
## Displays 3 physical brass scale pillars showing current vs required volume units:
##   balanced = gold/green, open (deficit) = blinking amber, overloaded = red warning (no collapse),
##   collapsed = crimson alarm.

const TAG := &"volume_slot"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_VERMILION := Color("d95b43")
const COLOR_BALANCED := Color("4ee07a")
const COLOR_OPEN := Color("f0a836")
const COLOR_OVERLOAD := Color("ef3b3b")

@export var slot_id := "slot_a":
	set(v):
		slot_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Required volume units (1..6). 0 = auto-lock at attach from props initially inside `slot_radius`.
@export_range(0, 6, 1) var required_units := 0:
	set(v):
		required_units = maxi(0, v)
		_redraw()

@export_range(0.3, 3.0, 0.05) var slot_radius := 0.85:
	set(v):
		slot_radius = maxf(0.3, v)
		_redraw()

@export_range(1.0, 20.0, 0.5) var cavity_grace := 6.0
@export_range(0.0, 3.0, 0.1) var swap_grace := 0.8
@export_range(0, 6, 1) var debt_on_collapse := 2
@export var auto_reset_on_refill := true
@export var auto_interactable := true

var effective_required := 0
var current_units := 0
var slot_state := "balanced"
var cavity_timer := 0.0
var overload_timer := 0.0

var _pillars: Array[MeshInstance3D] = []
var _ring: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		if auto_interactable:
			_ensure_interactable()
		_ensure_visuals()
		sync_visuals()
	_sync_interactable()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(slot_id if slot_id.strip_edges() != "" else str(name))

func resolved_action() -> String:
	return "vol_place:" + fact_id()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"volume_req_" + id,
		"volume_cur_" + id,
		"volume_state_" + id,
		"volume_balanced_" + id,
		"volume_collapsed_" + id,
		"volume_cavity_open",
		"volume_any_collapsed",
		"debt_p03",
	])

func sync_visuals() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _pillars.is_empty():
		_ensure_visuals()
	var col := COLOR_BALANCED
	match slot_state:
		"open": col = COLOR_OPEN
		"overloaded": col = COLOR_OVERLOAD
		"collapsed": col = COLOR_OVERLOAD
	if _ring != null and is_instance_valid(_ring):
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = col
		rmat.emission_enabled = true
		rmat.emission = col
		rmat.emission_energy_multiplier = 2.8 if slot_state != "balanced" else 0.9
		_ring.material_override = rmat
	for i in _pillars.size():
		var p := _pillars[i]
		if not is_instance_valid(p):
			continue
		var lit := i < current_units
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = col if lit else Color("332d27")
		if lit:
			pmat.emission_enabled = true
			pmat.emission = col
			pmat.emission_energy_multiplier = 2.4
		p.material_override = pmat

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "p03_slot_" + fact_id()
	it.title_zh = "等体积黄铜底座"
	it.title_en = "Equal-Volume Pedestal"
	it.verb_zh = "放入手中物品补位"
	it.verb_en = "Place held item on slot"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.25, 0.0)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _ensure_visuals() -> void:
	if not _pillars.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "VolumeSlotRig"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = minf(0.45, slot_radius * 0.65)
	cyl.bottom_radius = cyl.top_radius + 0.04
	cyl.height = 0.06
	_ring.mesh = cyl
	_ring.position = Vector3(0.0, 0.03, 0.0)
	holder.add_child(_ring)

	# 3 brass scale pillars showing units 1, 2, 3
	for i in 3:
		var pm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.14 + 0.04 * i, 0.08)
		pm.mesh = bm
		pm.position = Vector3(-0.18 + 0.18 * i, bm.size.y * 0.5 + 0.05, 0.36)
		holder.add_child(pm)
		_pillars.append(pm)

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if slot_id.strip_edges() == "":
		out.append("VolumeSlot3D '%s': slot_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	var d := slot_radius * 2.0
	root.add_child(Gizmo.box(Vector3(d, 0.25, d), Vector3(0.0, 0.125, 0.0), COLOR_VERMILION))
	var req_s := "auto" if required_units == 0 else str(required_units)
	var tag := Gizmo.label("P-03 Slot · %s\n[req: %s · grace: %.1fs]" % [fact_id(), req_s, cavity_grace], COLOR_VERMILION, 0.0026)
	tag.position = Vector3(0.0, 0.55, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
