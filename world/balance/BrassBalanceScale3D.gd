@tool
extends Node3D
class_name BrassBalanceScale3D
## B-01 physical 3D brass balance scale (Meta-Balance hub).
## Visualizes net causal debt (`balance_debt / debt_limit`) via a tilting brass beam,
## left debt pan, right tribute pan, and redline lamp.

const TAG := &"balance_scale"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_BRONZE := Color("d4a24c")
const COLOR_BALANCED := Color("4ee07a")
const COLOR_WARN := Color("f09c36")
const COLOR_LIQUID := Color("ef2b2b")

@export var scale_id := "main":
	set(v):
		scale_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1, 20, 1) var debt_limit := 6:
	set(v):
		debt_limit = maxi(1, v)
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1, 5, 1) var warning_margin := 1
@export_range(0, 20, 1) var initial_debt := 0

var _beam: Node3D
var _lamp_mesh: MeshInstance3D
var _lamp_light: OmniLight3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_ensure_visuals()
		set_balance_visual(initial_debt, debt_limit, "balanced")
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(scale_id if scale_id.strip_edges() != "" else "main")

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"balance_debt",
		"balance_limit",
		"balance_paid",
		"balance_state",
		"balance_warning",
		"balance_liquidation",
		"causal_deficit_high",
		"balance_debt_" + id,
		"balance_liquidation_" + id,
	])

func set_balance_visual(net_debt: int, limit: int, state: String) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _beam == null:
		_ensure_visuals()
	var ratio := clampf(float(net_debt) / float(maxi(1, limit)), 0.0, 1.25)
	if _beam != null:
		_beam.rotation.z = ratio * 0.42 # Left pan dips down as debt rises
	var col := COLOR_BALANCED
	if state == "liquidation":
		col = COLOR_LIQUID
	elif state == "critical" or state == "tilted":
		col = COLOR_WARN if state == "critical" else COLOR_BRONZE
	if _lamp_mesh != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.5 if state == "liquidation" else (2.0 if state == "critical" else 1.0)
		_lamp_mesh.material_override = mat
	if _lamp_light != null:
		_lamp_light.light_color = col
		_lamp_light.light_energy = 1.8 if state == "liquidation" else 0.8

func _ensure_visuals() -> void:
	if _beam != null and is_instance_valid(_beam):
		return
	var holder := Node3D.new()
	holder.name = "BrassScaleRig"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = COLOR_BRONZE
	brass_mat.metallic = 0.75
	brass_mat.roughness = 0.3

	# Base & pillar
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.08, 0.30)
	base.mesh = bm
	base.position = Vector3(0.0, 0.04, 0.0)
	base.material_override = brass_mat
	holder.add_child(base)

	var pillar := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.035
	pm.bottom_radius = 0.05
	pm.height = 0.65
	pillar.mesh = pm
	pillar.position = Vector3(0.0, 0.38, 0.0)
	pillar.material_override = brass_mat
	holder.add_child(pillar)

	# Tilting crossbeam + left/right pans
	_beam = Node3D.new()
	_beam.position = Vector3(0.0, 0.70, 0.0)
	holder.add_child(_beam)

	var bar := MeshInstance3D.new()
	var barm := BoxMesh.new()
	barm.size = Vector3(0.92, 0.04, 0.04)
	bar.mesh = barm
	bar.material_override = brass_mat
	_beam.add_child(bar)

	var left_pan := MeshInstance3D.new()
	var panm := CylinderMesh.new()
	panm.top_radius = 0.16
	panm.bottom_radius = 0.14
	panm.height = 0.04
	left_pan.mesh = panm
	left_pan.position = Vector3(-0.42, -0.22, 0.0)
	var debt_mat := StandardMaterial3D.new()
	debt_mat.albedo_color = Color("3a2222")
	debt_mat.metallic = 0.6
	left_pan.material_override = debt_mat
	_beam.add_child(left_pan)

	var right_pan := MeshInstance3D.new()
	right_pan.mesh = panm
	right_pan.position = Vector3(0.42, -0.22, 0.0)
	right_pan.material_override = brass_mat
	_beam.add_child(right_pan)

	# Crown redline indicator lamp
	_lamp_mesh = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.075
	lm.height = 0.15
	_lamp_mesh.mesh = lm
	_lamp_mesh.position = Vector3(0.0, 0.82, 0.0)
	holder.add_child(_lamp_mesh)

	_lamp_light = OmniLight3D.new()
	_lamp_light.omni_range = 3.5
	_lamp_light.light_energy = 0.8
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0.0, 0.90, 0.25)
	holder.add_child(_lamp_light)

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if scale_id.strip_edges() == "":
		out.append("BrassBalanceScale3D '%s': scale_id is empty." % name)
	if debt_limit <= 0:
		out.append("BrassBalanceScale3D '%s': debt_limit must be > 0." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.0, 0.9, 0.45), Vector3(0.0, 0.45, 0.0), COLOR_BRONZE))
	var tag := Gizmo.label("B-01 Scale · %s\n(limit: %d · init: %d)" % [fact_id(), debt_limit, initial_debt], COLOR_BRONZE, 0.0028)
	tag.position = Vector3(0.0, 1.15, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
