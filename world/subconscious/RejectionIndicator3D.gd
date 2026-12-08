@tool
extends Node3D
class_name RejectionIndicator3D
## U-02 visual rejection & countdown indicator (`fact_reader`).
## Reads `zone_grace_<zone_id>`, `zone_exposed_<zone_id>`, and `zone_tainted_<zone_id>` from
## WorldRuleHost.facts to drive a 0..1 progress bar, alarm bulb, and optional sickly room lights.

const READER := &"fact_reader"
const IND_TAG := &"rejection_indicator"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_CLEAN := Color("5cd68d")
const COLOR_WARN := Color("d4e84a")
const COLOR_TAINTED := Color("38f052")
const COLOR_ALARM := Color("f03e3e")

enum Style { LIGHT_SICKLY_TINT = 0, ALARM_LAMP = 1, COMBINED = 2 }

@export var zone_id := "dining":
	set(v):
		zone_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var style: Style = Style.COMBINED:
	set(v):
		style = v
		_redraw()

@export var target_lights: Array[NodePath] = []

var last_grace := 0.0
var last_tainted := false
var last_exposed := false

var _bulb_mesh: MeshInstance3D
var _bar_fill: MeshInstance3D
var _lamp_light: OmniLight3D
var _base_light_colors: Dictionary = {}

func _enter_tree() -> void:
	add_to_group(READER)
	add_to_group(IND_TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_ensure_visuals()
		_cache_target_lights()
		_sync_visuals()
	_redraw()

func resolved_zone_id() -> String:
	return Facts.sanitize_id(zone_id if zone_id.strip_edges() != "" else str(name))

func apply_facts(facts: Dictionary, _ctx: Dictionary) -> bool:
	var zid := resolved_zone_id()
	var g := clampf(float(facts.get("zone_grace_" + zid, 0.0)), 0.0, 1.0)
	var t := bool(facts.get("zone_tainted_" + zid, false))
	var e := bool(facts.get("zone_exposed_" + zid, false))
	if is_equal_approx(g, last_grace) and t == last_tainted and e == last_exposed:
		return false
	last_grace = g
	last_tainted = t
	last_exposed = e
	_sync_visuals()
	return false

func _cache_target_lights() -> void:
	_base_light_colors.clear()
	for p in target_lights:
		var l := get_node_or_null(p) as Light3D
		if l != null:
			_base_light_colors[p] = l.light_color

func _ensure_visuals() -> void:
	if _bulb_mesh != null and is_instance_valid(_bulb_mesh):
		return
	var holder := Node3D.new()
	holder.name = "RejectionGauge"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var frame := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.68, 0.20, 0.10)
	frame.mesh = fbox
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("2a332d")
	fmat.roughness = 0.6
	frame.material_override = fmat
	holder.add_child(frame)

	_bulb_mesh = MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(0.14, 0.14, 0.14)
	_bulb_mesh.mesh = bbox
	_bulb_mesh.position = Vector3(-0.24, 0.0, 0.02)
	holder.add_child(_bulb_mesh)

	_bar_fill = MeshInstance3D.new()
	var barbox := BoxMesh.new()
	barbox.size = Vector3(0.42, 0.08, 0.12)
	_bar_fill.mesh = barbox
	_bar_fill.position = Vector3(0.08, 0.0, 0.02)
	holder.add_child(_bar_fill)

	_lamp_light = OmniLight3D.new()
	_lamp_light.omni_range = 3.2
	_lamp_light.omni_attenuation = 1.4
	_lamp_light.light_energy = 0.7
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0.0, 0.0, 0.25)
	holder.add_child(_lamp_light)

func _sync_visuals() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _bulb_mesh == null or not is_instance_valid(_bulb_mesh):
		_ensure_visuals()
	var col := COLOR_CLEAN
	if last_tainted:
		col = COLOR_ALARM
	elif last_exposed or last_grace > 0.01:
		col = COLOR_WARN.lerp(COLOR_ALARM, last_grace)
	if _bulb_mesh != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.2 if (last_tainted or last_exposed) else 0.9
		_bulb_mesh.material_override = mat
	if _bar_fill != null:
		_bar_fill.scale.x = maxf(0.04, last_grace)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = col
		bmat.emission_enabled = true
		bmat.emission = col
		bmat.emission_energy_multiplier = 2.4 if last_grace > 0.01 else 0.4
		_bar_fill.material_override = bmat
	if _lamp_light != null and is_instance_valid(_lamp_light):
		_lamp_light.light_color = col
		_lamp_light.light_energy = 1.5 if (last_tainted or last_exposed) else 0.5
	if style != Style.ALARM_LAMP:
		for p in target_lights:
			var l := get_node_or_null(p) as Light3D
			if l != null:
				var base_col: Color = _base_light_colors.get(p, Color("ffe6b8"))
				var taint_tint := COLOR_TAINTED if not last_tainted else Color("54d948")
				l.light_color = base_col.lerp(taint_tint, clampf(last_grace * 0.85, 0.0, 0.85))

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if zone_id.strip_edges() == "":
		out.append("RejectionIndicator3D '%s': zone_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.68, 0.22, 0.16), Vector3.ZERO, COLOR_CLEAN))
	var tag := Gizmo.label("U-02 Indicator · %s" % resolved_zone_id(), COLOR_CLEAN, 0.0025)
	tag.position = Vector3(0.0, 0.32, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
