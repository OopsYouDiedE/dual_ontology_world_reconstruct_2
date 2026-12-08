@tool
extends Node3D
class_name BoundaryBusbar3D
## S-07 visible brass busbar conduit connecting a central BulkLock3D to a wall BoundaryNode3D
## (`fact_reader`). Glows warm amber while the boundary segment is sealed/active, dims to
## matte oxidized copper when cut, and pulses brightly when the player knocks on the locked bulk.

const TAG := &"boundary_busbar"
const READER := &"fact_reader"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const COLOR_ACTIVE := Color("f0a836")
const COLOR_OFF := Color("4e6e66")
const COLOR_PULSE := Color("ffe894")

@export var room_id := "hall"
@export var expression := "":
	set(v):
		expression = v
		_redraw()
@export var start_point := Vector3.ZERO:
	set(v):
		start_point = v
		_rebuild_bar()
		_redraw()
@export var end_point := Vector3(0.0, 0.0, -3.0):
	set(v):
		end_point = v
		_rebuild_bar()
		_redraw()

var active := true
var _bar_mesh: MeshInstance3D
var _expr: FactExpression
var _pulse_left := 0.0

func _enter_tree() -> void:
	add_to_group(TAG)
	add_to_group(READER)

func _ready() -> void:
	_rebuild_bar()
	_sync_material()
	_redraw()

func apply_facts(facts: Dictionary, _ctx: Dictionary) -> bool:
	var src := expression.strip_edges()
	if src == "":
		return false
	if _expr == null or _expr.source != src:
		_expr = Facts.new(src)
	var v = _expr.evaluate(facts, null)
	if v == null:
		return false
	var want := bool(v)
	if want != active:
		active = want
		_sync_material()
	return false

func pulse_guide() -> void:
	_pulse_left = 1.5
	_sync_material()

func _process(delta: float) -> void:
	if _pulse_left > 0.0:
		_pulse_left = maxf(0.0, _pulse_left - delta)
		if _pulse_left == 0.0:
			_sync_material()

func _rebuild_bar() -> void:
	if not is_inside_tree():
		return
	if _bar_mesh != null and is_instance_valid(_bar_mesh):
		_bar_mesh.queue_free()
	var diff := end_point - start_point
	var length := diff.length()
	if length < 0.05:
		return
	_bar_mesh = MeshInstance3D.new()
	_bar_mesh.name = "BrassBusbarMesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.05, length)
	_bar_mesh.mesh = bm
	add_child(_bar_mesh, false, Node.INTERNAL_MODE_BACK)
	_bar_mesh.position = (start_point + end_point) * 0.5 + Vector3(0.0, 0.03, 0.0)
	if absf(diff.normalized().dot(Vector3.UP)) < 0.99:
		_bar_mesh.look_at(to_global(end_point + Vector3(0.0, 0.03, 0.0)), Vector3.UP)
	_sync_material()

func _sync_material() -> void:
	if _bar_mesh == null or not is_instance_valid(_bar_mesh):
		return
	var mat := StandardMaterial3D.new()
	if _pulse_left > 0.0 and active:
		mat.albedo_color = COLOR_PULSE
		mat.emission_enabled = true
		mat.emission = COLOR_PULSE
		mat.emission_energy_multiplier = 2.8
	elif active:
		mat.albedo_color = COLOR_ACTIVE
		mat.emission_enabled = true
		mat.emission = COLOR_ACTIVE
		mat.emission_energy_multiplier = 0.75
	else:
		mat.albedo_color = COLOR_OFF
		mat.roughness = 0.7
	_bar_mesh.material_override = mat

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if expression.strip_edges() == "":
		out.append("BoundaryBusbar3D '%s': expression is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var pts := PackedVector3Array([start_point + Vector3(0, 0.1, 0), end_point + Vector3(0, 0.1, 0)])
	Gizmo.attach(self, Gizmo.lines(pts, COLOR_ACTIVE))
