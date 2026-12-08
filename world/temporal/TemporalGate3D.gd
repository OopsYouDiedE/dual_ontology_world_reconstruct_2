@tool
extends Node3D
class_name TemporalGate3D
## T-01 resonant iron gate (`fact_reader` + `temporal_gate`).
## Pushing it while its pendulum is safe carries the player to `normal_target`.
## Pushing it during a double-tick window (red vibrating brass lintel lamp) warps the player
## to `wrong_warp_target` (mis-warped wing) and writes `temporal_gate_warped_<gate_id> = true`.

const TAG := &"temporal_gate"
const READER := &"fact_reader"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_AMBER := Color("f0b44c")
const COLOR_SAFE := Color("3ee07a")
const COLOR_DOUBLE := Color("f03a3a")

@export var gate_id := "main_iron_gate":
	set(v):
		gate_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var pendulum_id := "hall":
	set(v):
		pendulum_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var normal_target := NodePath(""):
	set(v):
		normal_target = v
		_redraw()

@export var wrong_warp_target := NodePath(""):
	set(v):
		wrong_warp_target = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var safe_first_warp := true
@export var gate_size := Vector2(1.4, 2.3):
	set(v):
		gate_size = v
		_redraw()

## Optional FactExpression that locks the gate safe against double-tick warp (e.g. "anchored_gate").
@export var anchor_lock_expression := ""
@export var auto_interactable := true

var in_double_tick := false
var _lamp_mesh: MeshInstance3D
var _lamp_light: OmniLight3D
var _eye_strips: Array[MeshInstance3D] = []
var _lock_expr: FactExpression

func _enter_tree() -> void:
	add_to_group(TAG)
	add_to_group(READER)

func _ready() -> void:
	if not Engine.is_editor_hint():
		if auto_interactable:
			_ensure_interactable()
		_ensure_lamp()
		_sync_lamp()
	_sync_interactable()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(gate_id if gate_id.strip_edges() != "" else str(name))

func pendulum_key() -> String:
	return Facts.sanitize_id(pendulum_id if pendulum_id.strip_edges() != "" else "hall")

func resolved_action() -> String:
	return "push_temporal_gate:" + fact_id()

func normal_target_node() -> Node3D:
	return get_node_or_null(normal_target) as Node3D if (not normal_target.is_empty() and is_inside_tree()) else null

func wrong_warp_target_node() -> Node3D:
	return get_node_or_null(wrong_warp_target) as Node3D if (not wrong_warp_target.is_empty() and is_inside_tree()) else null

func is_anchor_locked(facts: Dictionary) -> bool:
	var src := anchor_lock_expression.strip_edges()
	if src == "":
		return false
	if _lock_expr == null or _lock_expr.source != src:
		_lock_expr = Facts.new(src)
	var v = _lock_expr.evaluate(facts, false)
	return bool(v)

func apply_facts(facts: Dictionary, _ctx: Dictionary) -> bool:
	var dt := bool(facts.get("pendulum_double_tick_" + pendulum_key(), false))
	if dt and is_anchor_locked(facts):
		dt = false
	if dt != in_double_tick:
		in_double_tick = dt
		_sync_lamp()
	return false

func published_facts() -> PackedStringArray:
	return PackedStringArray(["temporal_gate_warped_" + fact_id()])

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "t01_gate_" + fact_id()
	it.title_zh = "共振铁门"
	it.title_en = "Resonant Iron Gate"
	it.verb_zh = "推开铁门"
	it.verb_en = "Push iron gate"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 1.2, 0.22)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _ensure_lamp() -> void:
	if _lamp_mesh != null and is_instance_valid(_lamp_mesh):
		return
	var holder := Node3D.new()
	holder.name = "TemporalBrassLamp"
	holder.position = Vector3(0.0, gate_size.y + 0.16, 0.0)
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var frame := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.42, 0.16, 0.34)
	frame.mesh = fbox
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("5c4422")
	fmat.metallic = 0.7
	fmat.roughness = 0.32
	frame.material_override = fmat
	holder.add_child(frame)

	_lamp_mesh = MeshInstance3D.new()
	var bulb := BoxMesh.new()
	bulb.size = Vector3(0.32, 0.10, 0.38)
	_lamp_mesh.mesh = bulb
	holder.add_child(_lamp_mesh)

	_lamp_light = OmniLight3D.new()
	_lamp_light.omni_range = 3.2
	_lamp_light.light_energy = 1.2
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0.0, -0.05, 0.32)
	holder.add_child(_lamp_light)

	# Eye/chest-height (y ~= 1.4m) glowing frame strips & door ring indicator
	_eye_strips.clear()
	var eye_holder := Node3D.new()
	eye_holder.name = "TemporalEyeIndicators"
	add_child(eye_holder, false, Node.INTERNAL_MODE_BACK)
	var half_w := gate_size.x * 0.5 + 0.06
	for sx in [-1.0, 1.0]:
		var strip := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.08, 0.52, 0.24)
		strip.mesh = sbox
		strip.position = Vector3(sx * half_w, 1.40, 0.02)
		eye_holder.add_child(strip)
		_eye_strips.append(strip)
	var ring := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(0.38, 0.08, 0.24)
	ring.mesh = rbox
	ring.position = Vector3(0.0, 1.42, 0.02)
	eye_holder.add_child(ring)
	_eye_strips.append(ring)

func _sync_lamp() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _lamp_mesh == null or not is_instance_valid(_lamp_mesh):
		_ensure_lamp()
	var col := COLOR_DOUBLE if in_double_tick else COLOR_SAFE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.6 if in_double_tick else 1.6
	if _lamp_mesh != null:
		_lamp_mesh.material_override = mat
	for strip in _eye_strips:
		if is_instance_valid(strip):
			strip.material_override = mat
	if _lamp_light != null and is_instance_valid(_lamp_light):
		_lamp_light.light_color = col
		_lamp_light.light_energy = 2.0 if in_double_tick else 0.9

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if gate_id.strip_edges() == "":
		out.append("TemporalGate3D '%s': gate_id is empty." % name)
	if pendulum_id.strip_edges() == "":
		out.append("TemporalGate3D '%s': pendulum_id is empty." % name)
	if wrong_warp_target.is_empty():
		out.append("TemporalGate3D '%s': wrong_warp_target is empty (must point to a mis-warped wing landing)." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Gizmo.sheet(gate_size, COLOR_AMBER, 0.75)
	var tag := Gizmo.label("T-01 Gate · %s\n(pendulum: %s)" % [fact_id(), pendulum_key()], COLOR_AMBER, 0.0028)
	tag.position = Vector3(0.0, gate_size.y + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
