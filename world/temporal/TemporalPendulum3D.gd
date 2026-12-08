@tool
extends Node3D
class_name TemporalPendulum3D
## T-01 Foucault pendulum oscillator (12.24m master clock: 7.0s normal / 8.1s distorted).
## Can run standalone (with built-in swinging brass bob & emerald/copper-red base ring)
## or delegate period/drift readings to an existing FoucaultPendulum3D via `source_pendulum`.

const TAG := &"temporal_pendulum"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const NORMAL_PERIOD_S := 7.0
const DRIFT_PERIOD_S := 8.1
const COLOR_AMBER := Color("f0b44c")
const COLOR_SAFE_RING := Color("3de07a")
const COLOR_DOUBLE_RING := Color("f03e3e")

@export var pendulum_id := "hall":
	set(v):
		pendulum_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Optional NodePath to an existing FoucaultPendulum3D in the hall.
@export var source_pendulum := NodePath("")

## When standalone (source_pendulum empty): true = 8.1s distorted period, false = 7.0s normal.
@export var drifting := true:
	set(v):
		drifting = v
		_redraw()

## Every N half-cycles (meridian passes) triggers a double-tick window when drifting or offset.
@export_range(1, 6, 1) var double_tick_every_n_half_cycles := 2
@export_range(0.5, 5.0, 0.1) var double_tick_duration_s := 2.0
@export_range(0.1, 1.0, 0.05) var pre_cue_s := 0.35
@export_range(1.5, 14.0, 0.25) var visual_height := 3.0

var phase := 0.0
var half_cycle_count := 0
var _pivot: Node3D
var _ring_mesh: MeshInstance3D
var _ring_light: OmniLight3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint() and source_pendulum.is_empty():
		_ensure_visuals()
		set_double_tick_visual(false)
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(pendulum_id if pendulum_id.strip_edges() != "" else str(name))

func source_node() -> Node:
	if source_pendulum.is_empty() or not is_inside_tree():
		return null
	return get_node_or_null(source_pendulum)

func is_drifting() -> bool:
	var src := source_node()
	if src != null and src.get("drifting") != null:
		return bool(src.get("drifting"))
	return drifting

func current_period_s() -> float:
	var src := source_node()
	if src != null and src.has_method(&"get_pendulum_period_sec"):
		return float(src.call(&"get_pendulum_period_sec"))
	return DRIFT_PERIOD_S if is_drifting() else NORMAL_PERIOD_S

## Advances phase by delta; returns true on each meridian crossing (every PI radians).
func advance_phase(delta: float) -> bool:
	var period := maxf(1.0, current_period_s())
	var prev_half := int(floor(phase / PI))
	phase += TAU * delta / period
	var now_half := int(floor(phase / PI))
	if _pivot != null and is_instance_valid(_pivot):
		_pivot.rotation.z = sin(phase) * 0.32
	if now_half > prev_half:
		half_cycle_count += (now_half - prev_half)
		return true
	return false

func set_double_tick_visual(on: bool) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _ring_mesh == null and source_pendulum.is_empty():
		_ensure_visuals()
	var col := COLOR_DOUBLE_RING if on else COLOR_SAFE_RING
	if _ring_mesh != null and is_instance_valid(_ring_mesh):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.2 if on else 1.1
		_ring_mesh.material_override = mat
	if _ring_light != null and is_instance_valid(_ring_light):
		_ring_light.light_color = col
		_ring_light.light_energy = 1.6 if on else 0.7

func _ensure_visuals() -> void:
	if _pivot != null and is_instance_valid(_pivot):
		return
	var holder := Node3D.new()
	holder.name = "PendulumRig"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	# Base meridian bezel ring
	_ring_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.95
	cyl.bottom_radius = 1.05
	cyl.height = 0.08
	_ring_mesh.mesh = cyl
	_ring_mesh.position = Vector3(0.0, 0.04, 0.0)
	holder.add_child(_ring_mesh)

	_ring_light = OmniLight3D.new()
	_ring_light.omni_range = 4.2
	_ring_light.light_energy = 0.8
	_ring_light.shadow_enabled = false
	_ring_light.position = Vector3(0.0, 0.45, 0.0)
	holder.add_child(_ring_light)

	# Swinging rod + brass bob
	_pivot = Node3D.new()
	_pivot.position = Vector3(0.0, visual_height, 0.0)
	holder.add_child(_pivot)

	var rod := MeshInstance3D.new()
	var rmesh := CylinderMesh.new()
	rmesh.top_radius = 0.02
	rmesh.bottom_radius = 0.02
	rmesh.height = maxf(0.8, visual_height - 0.55)
	rod.mesh = rmesh
	rod.position = Vector3(0.0, -rmesh.height * 0.5, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("b89146")
	rmat.metallic = 0.7
	rmat.roughness = 0.35
	rod.material_override = rmat
	_pivot.add_child(rod)

	var bob := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 0.22
	smesh.height = 0.44
	bob.mesh = smesh
	bob.position = Vector3(0.0, -rmesh.height, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("f0b44c")
	bmat.metallic = 0.8
	bmat.roughness = 0.25
	bmat.emission_enabled = true
	bmat.emission = Color("f0b44c")
	bmat.emission_energy_multiplier = 0.6
	bob.material_override = bmat
	_pivot.add_child(bob)

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"pendulum_double_tick",
		"pendulum_double_tick_" + id,
		"pendulum_period_" + id,
		"pendulum_drifting_" + id,
		"watch_synced_" + id,
		"watch_offset_" + id,
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if pendulum_id.strip_edges() == "":
		out.append("TemporalPendulum3D '%s': pendulum_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.8, visual_height, 1.8), Vector3(0.0, visual_height * 0.5, 0.0), COLOR_AMBER))
	var p_str := "8.1s DRIFT" if drifting else "7.0s NORMAL"
	var tag := Gizmo.label("T-01 Pendulum · %s\n[%s · every %d]" % [fact_id(), p_str, double_tick_every_n_half_cycles], COLOR_AMBER, 0.0030)
	tag.position = Vector3(0.0, visual_height + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
