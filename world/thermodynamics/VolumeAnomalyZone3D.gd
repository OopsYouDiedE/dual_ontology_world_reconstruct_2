@tool
extends Node3D
class_name VolumeAnomalyZone3D
## P-03 equal-volume anomaly zone boundary: extinguishes / red-tints zone lights
## whenever any VolumeSlot3D inside it enters cavitation collapse.

const TAG := &"volume_zone"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_VERMILION := Color("d95b43")

@export var zone_id := "vault":
	set(v):
		zone_id = v
		_redraw()

@export var bounds_size := Vector3(8.0, 3.2, 8.0):
	set(v):
		bounds_size = v.max(Vector3(0.5, 0.5, 0.5))
		_redraw()

@export var bounds_offset := Vector3(0.0, 1.6, 0.0):
	set(v):
		bounds_offset = v
		_redraw()

@export var collapse_extinguish_lamps := true
@export var target_lights: Array[NodePath] = []

var _base_energies: Dictionary = {}
var _base_colors: Dictionary = {}
var _is_collapsed := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		for p in target_lights:
			var l := get_node_or_null(p) as Light3D
			if l != null:
				_base_energies[p] = l.light_energy
				_base_colors[p] = l.light_color
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(zone_id if zone_id.strip_edges() != "" else str(name))

func contains_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos) - bounds_offset
	var h := bounds_size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func set_collapsed_visual(collapsed: bool) -> void:
	if _is_collapsed == collapsed or Engine.is_editor_hint() or not collapse_extinguish_lamps:
		return
	_is_collapsed = collapsed
	for p in target_lights:
		var l := get_node_or_null(p) as Light3D
		if l != null:
			if collapsed:
				l.light_energy = 0.25
				l.light_color = Color("d93b3b")
			else:
				l.light_energy = float(_base_energies.get(p, 1.5))
				l.light_color = _base_colors.get(p, Color("ffe6c4"))

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if zone_id.strip_edges() == "":
		out.append("VolumeAnomalyZone3D '%s': zone_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(bounds_size, bounds_offset, COLOR_VERMILION))
	var tag := Gizmo.label("P-03 Zone · %s" % fact_id(), COLOR_VERMILION, 0.0030)
	tag.position = bounds_offset + Vector3(0.0, bounds_size.y * 0.5 + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
