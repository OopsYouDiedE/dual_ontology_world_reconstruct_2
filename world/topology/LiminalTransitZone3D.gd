@tool
extends Node3D
class_name LiminalTransitZone3D
## S-05 liminal transitional space (Revolving Door or Elevator).
##   REVOLVING_DOOR: dwelling inside advances `transit_layer_<id>` across thresholds (0 -> 1 -> 2).
##   ELEVATOR: glancing back >= `lookback_angle_deg` for `lookback_hold_sec` advances layer (0 -> 1 -> 2).
## Renders an overhead 3-pip brass dial indicator showing current layer (0=green, 1=amber, 2=red).

const TAG := &"liminal_transit"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_COPPER := Color("cc8844")
const COLOR_L0 := Color("4ee07a")
const COLOR_L1 := Color("f0a836")
const COLOR_L2 := Color("ef2b2b")

enum TransitMode { REVOLVING_DOOR = 0, ELEVATOR = 1 }

@export var transit_id := "":
	set(v):
		transit_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var mode: TransitMode = TransitMode.REVOLVING_DOOR:
	set(v):
		mode = v
		_redraw()

@export_range(1.0, 5.0, 0.1) var zone_radius := 1.6:
	set(v):
		zone_radius = maxf(0.5, v)
		_redraw()

@export var zone_size := Vector3(2.4, 2.8, 2.4):
	set(v):
		zone_size = v.max(Vector3(1.0, 1.5, 1.0))
		_redraw()

@export_range(2, 4, 1) var layer_count := 3
@export var dwell_thresholds := PackedFloat32Array([2.5, 5.5]):
	set(v):
		dwell_thresholds = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(90.0, 175.0, 5.0) var lookback_angle_deg := 135.0
@export_range(0.2, 3.0, 0.1) var lookback_hold_sec := 0.6
@export_range(0.0, 20.0, 0.5) var cooldown_sec := 8.0
@export var forward_axis := Vector3(0.0, 0.0, -1.0)
@export_range(0, 6, 1) var debt_on_displaced := 1
@export var exit_switch_path := NodePath("")
@export var return_port_path := NodePath("")

var _pips: Array[MeshInstance3D] = []
var _dial_light: OmniLight3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_ensure_dial()
		set_dial_visual(0, false)
	_redraw()

func resolved_id() -> String:
	return transit_id.strip_edges() if transit_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func contains_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos)
	if mode == TransitMode.REVOLVING_DOOR:
		var r2 := Vector2(local.x, local.z).length()
		return r2 <= zone_radius and local.y >= -0.2 and local.y <= 3.0
	var h := zone_size * 0.5
	return absf(local.x) <= h.x and local.y >= -0.2 and local.y <= zone_size.y and absf(local.z) <= h.z

func world_forward() -> Vector3:
	var f := global_transform.basis * forward_axis
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"transit_layer_" + id,
		"transit_dwell_" + id,
		"transit_warning_" + id,
		"in_transitional_space",
		"transit_displaced",
		"pursuit_severed",
		"debt_s05",
	])

func set_dial_visual(layer: int, warning: bool) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _pips.is_empty():
		_ensure_dial()
	var active_col := COLOR_L0 if layer == 0 else (COLOR_L1 if layer == 1 else COLOR_L2)
	for i in _pips.size():
		var pip := _pips[i]
		if not is_instance_valid(pip):
			continue
		var lit := i <= layer
		var mat := StandardMaterial3D.new()
		var c: Color = COLOR_L0 if i == 0 else (COLOR_L1 if i == 1 else COLOR_L2)
		mat.albedo_color = c if lit else Color("332b24")
		if lit:
			mat.emission_enabled = true
			mat.emission = c
			mat.emission_energy_multiplier = 3.2 if (warning or layer >= 2) else 1.8
		pip.material_override = mat
	if _dial_light != null and is_instance_valid(_dial_light):
		_dial_light.light_color = active_col
		_dial_light.light_energy = 1.6 if (warning or layer >= 1) else 0.7

func _ensure_dial() -> void:
	if not _pips.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "BrassOverheadDial"
	holder.position = Vector3(0.0, 1.95, -1.25)
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.76, 0.20, 0.14)
	plate.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("5c4124")
	pmat.metallic = 0.75
	pmat.roughness = 0.32
	plate.material_override = pmat
	holder.add_child(plate)

	for i in 3:
		var pip := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.16, 0.11, 0.18)
		pip.mesh = bm
		pip.position = Vector3(-0.22 + 0.22 * i, 0.0, 0.0)
		holder.add_child(pip)
		_pips.append(pip)

	_dial_light = OmniLight3D.new()
	_dial_light.omni_range = 3.4
	_dial_light.light_energy = 0.8
	_dial_light.shadow_enabled = false
	_dial_light.position = Vector3(0.0, -0.18, 0.0)
	holder.add_child(_dial_light)

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if dwell_thresholds.is_empty():
		out.append("LiminalTransitZone3D '%s': dwell_thresholds is empty." % fact_id())
	else:
		if dwell_thresholds[0] < 1.5:
			out.append("LiminalTransitZone3D '%s': first dwell_threshold (%.2fs) must be >= 1.5s to prevent accidental trigger." % [fact_id(), dwell_thresholds[0]])
		for i in range(1, dwell_thresholds.size()):
			if dwell_thresholds[i] <= dwell_thresholds[i - 1]:
				out.append("LiminalTransitZone3D '%s': dwell_thresholds must be strictly increasing." % fact_id())
				break
	if mode == TransitMode.REVOLVING_DOOR and zone_radius < 1.5:
		out.append("LiminalTransitZone3D '%s': revolving door zone_radius (%.2fm) should be >= 1.5m." % [fact_id(), zone_radius])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	var sz := Vector3(zone_radius * 2.0, 2.6, zone_radius * 2.0) if mode == TransitMode.REVOLVING_DOOR else zone_size
	root.add_child(Gizmo.box(sz, Vector3(0.0, sz.y * 0.5, 0.0), COLOR_COPPER))
	var m_str: String = "REVOLVING" if mode == TransitMode.REVOLVING_DOOR else "ELEVATOR"
	var tag := Gizmo.label("S-05 %s · %s\n(%d layers)" % [m_str, fact_id(), layer_count], COLOR_COPPER, 0.0028)
	tag.position = Vector3(0.0, sz.y + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
