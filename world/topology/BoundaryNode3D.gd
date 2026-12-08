@tool
extends Node3D
class_name BoundaryNode3D
## S-07 industrial room boundary actuator (skirting copper breaker, window track pull,
## floor drain valve, threshold shunt). Large interact radius (>= 1.4m) prevents pixel-hunting.

signal state_changed(node: BoundaryNode3D, flux: int)

const TAG := &"boundary_node"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_VERDIGRIS := Color("5fa89a")
const COLOR_ACTIVE := Color("f0a836")
const COLOR_NEG := Color("5ec8e5")
const COLOR_ZERO := Color("4a6e66")

enum BoundaryKind { SKIRTING_COPPER = 0, WINDOW_TRACK = 1, FLOOR_DRAIN = 2, THRESHOLD_SHUNT = 3 }

@export var room_id := "hall":
	set(v):
		room_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var node_id := "skirting_n":
	set(v):
		node_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var kind: BoundaryKind = BoundaryKind.SKIRTING_COPPER:
	set(v):
		kind = v
		_redraw()

## Discrete flux states cycled on each interaction (e.g. [1, 0] for circuit cut, [1, 0, -1] for flux balance).
@export var states := PackedInt32Array([1, 0]):
	set(v):
		states = v
		_redraw()

@export var state_index := 0:
	set(v):
		state_index = clampi(v, 0, maxi(0, states.size() - 1))
		_sync_visuals()
		_redraw()

@export_range(0.5, 4.0, 0.1) var interact_radius := 1.6:
	set(v):
		interact_radius = v
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var busbar_path := NodePath("")
@export var auto_interactable := true

var _initial_state_index := 0
var _lamp_mesh: MeshInstance3D
var _lamp_light: OmniLight3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	_initial_state_index = state_index
	if not Engine.is_editor_hint():
		if auto_interactable:
			_ensure_interactable()
		_ensure_visuals()
		_sync_visuals()
	_sync_interactable()
	_redraw()

func room_key() -> String:
	return Facts.sanitize_id(room_id if room_id.strip_edges() != "" else "hall")

func node_key() -> String:
	return Facts.sanitize_id(node_id if node_id.strip_edges() != "" else str(name))

func fact_key() -> String:
	return "boundary_%s_%s" % [room_key(), node_key()]

func resolved_action() -> String:
	return "bnd_toggle:%s:%s" % [room_key(), node_key()]

func current_flux() -> int:
	if states.is_empty():
		return 0
	return int(states[clampi(state_index, 0, states.size() - 1)])

func is_active() -> bool:
	return current_flux() != 0

func cycle_state() -> int:
	if states.is_empty():
		return 0
	state_index = (state_index + 1) % states.size()
	state_changed.emit(self, current_flux())
	return current_flux()

func reset_state() -> void:
	state_index = _initial_state_index

func published_facts() -> PackedStringArray:
	return PackedStringArray([fact_key()])

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "s07_" + room_key() + "_" + node_key()
	var k_zh: String = PackedStringArray(["踢脚线铜闸", "窗框滑槽拉环", "地漏黄铜旋阀", "门槛分流器"])[clampi(int(kind), 0, 3)]
	var k_en: String = PackedStringArray(["Skirting Breaker", "Window Track Pull", "Floor Drain Valve", "Threshold Shunt"])[clampi(int(kind), 0, 3)]
	it.title_zh = k_zh
	it.title_en = k_en
	it.verb_zh = "切换边界状态"
	it.verb_en = "Toggle boundary state"
	it.action_id = resolved_action()
	it.anchor_offset = Vector3(0.0, 0.25, 0.0)
	it.dist_activatable = maxf(2.0, interact_radius)
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _ensure_visuals() -> void:
	if _lamp_mesh != null and is_instance_valid(_lamp_mesh):
		return
	var holder := Node3D.new()
	holder.name = "BoundaryLampRig"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.36, 0.20)
	box.mesh = bm
	box.position = Vector3(0.0, 0.18, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("5c4424")
	bmat.metallic = 0.72
	bmat.roughness = 0.35
	box.material_override = bmat
	holder.add_child(box)

	_lamp_mesh = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.085
	lm.height = 0.17
	_lamp_mesh.mesh = lm
	_lamp_mesh.position = Vector3(0.0, 0.44, 0.0)
	holder.add_child(_lamp_mesh)

	_lamp_light = OmniLight3D.new()
	_lamp_light.omni_range = 2.6
	_lamp_light.light_energy = 0.9
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0.0, 0.48, 0.18)
	holder.add_child(_lamp_light)

func _sync_visuals() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _lamp_mesh == null:
		_ensure_visuals()
	var f := current_flux()
	var col := COLOR_ACTIVE if f > 0 else (COLOR_NEG if f < 0 else COLOR_ZERO)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = f != 0
	mat.emission = col
	mat.emission_energy_multiplier = 2.6 if f != 0 else 0.0
	_lamp_mesh.material_override = mat
	if _lamp_light != null:
		_lamp_light.light_color = col
		_lamp_light.light_energy = 1.1 if f != 0 else 0.15

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if room_id.strip_edges() == "":
		out.append("BoundaryNode3D '%s': room_id is empty." % name)
	if states.is_empty():
		out.append("BoundaryNode3D '%s': states array is empty." % name)
	if interact_radius < 1.2:
		out.append("BoundaryNode3D '%s': interact_radius (%.2fm) < 1.2m (anti-pixel-hunting violation)." % [node_key(), interact_radius])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.45, 0.55, 0.35), Vector3(0.0, 0.275, 0.0), COLOR_VERDIGRIS))
	var tag := Gizmo.label("S-07 %s.%s\n[flux=%d]" % [room_key(), node_key(), current_flux()], COLOR_VERDIGRIS, 0.0025)
	tag.position = Vector3(0.0, 0.78, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
