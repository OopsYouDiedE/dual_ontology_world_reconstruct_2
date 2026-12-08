@tool
extends Node3D
class_name LiquidationBeacon3D
## B-01 wall-mounted pressure gauge / Hubris Liquidation alarm beacon (`fact_reader`).
## Reads `balance_liquidation` & `balance_warning` (or custom `expression`) to warn the player
## across every room in the building.

const TAG := &"balance_beacon"
const READER := &"fact_reader"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_SAFE := Color("4ee07a")
const COLOR_WARN := Color("f09c36")
const COLOR_LIQUID := Color("ef2b2b")

@export var scale_id := "main":
	set(v):
		scale_id = v
		_redraw()

@export var expression := "balance_liquidation":
	set(v):
		expression = v
		_redraw()

@export var target_lights: Array[NodePath] = []

var is_warning := false
var is_liquidation := false
var _bulb: MeshInstance3D
var _light: OmniLight3D
var _expr: FactExpression

func _enter_tree() -> void:
	add_to_group(TAG)
	add_to_group(READER)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_ensure_visuals()
		_sync_visuals()
	_redraw()

func apply_facts(facts: Dictionary, _ctx: Dictionary) -> bool:
	var warn := bool(facts.get("balance_warning", false))
	var liq := bool(facts.get("balance_liquidation", false))
	var src := expression.strip_edges()
	if src != "" and src != "balance_liquidation":
		if _expr == null or _expr.source != src:
			_expr = Facts.new(src)
		var v = _expr.evaluate(facts, null)
		if v != null:
			liq = bool(v)
	if warn != is_warning or liq != is_liquidation:
		is_warning = warn
		is_liquidation = liq
		_sync_visuals()
	return false

func _ensure_visuals() -> void:
	if _bulb != null and is_instance_valid(_bulb):
		return
	var holder := Node3D.new()
	holder.name = "BeaconRig"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var frame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.32, 0.32, 0.10)
	frame.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("4f3c22")
	fmat.metallic = 0.7
	fmat.roughness = 0.35
	frame.material_override = fmat
	holder.add_child(frame)

	_bulb = MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.11
	bm.height = 0.22
	_bulb.mesh = bm
	_bulb.position = Vector3(0.0, 0.0, 0.08)
	holder.add_child(_bulb)

	_light = OmniLight3D.new()
	_light.omni_range = 3.6
	_light.light_energy = 0.8
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.0, 0.28)
	holder.add_child(_light)

func _sync_visuals() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _bulb == null:
		_ensure_visuals()
	var col := COLOR_LIQUID if is_liquidation else (COLOR_WARN if is_warning else COLOR_SAFE)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.6 if is_liquidation else (2.2 if is_warning else 0.9)
	_bulb.material_override = mat
	if _light != null:
		_light.light_color = col
		_light.light_energy = 2.0 if is_liquidation else (1.2 if is_warning else 0.5)
	for p in target_lights:
		var l := get_node_or_null(p) as Light3D
		if l != null:
			l.light_color = Color("ff6b6b") if is_liquidation else (Color("ffd082") if is_warning else Color("ffe8c8"))

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if expression.strip_edges() == "":
		out.append("LiquidationBeacon3D '%s': expression is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.34, 0.34, 0.16), Vector3.ZERO, COLOR_WARN))
	var tag := Gizmo.label("B-01 Beacon · %s\n(%s)" % [scale_id, expression], COLOR_WARN, 0.0024)
	tag.position = Vector3(0.0, 0.36, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
