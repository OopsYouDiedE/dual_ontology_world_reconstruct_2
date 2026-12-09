@tool
extends Node3D
class_name CountingDaemon3D
## D-04 counting-loop daemon entity.
## Patrols and engages nearby players, but immediately breaks chase to crouch and count any
## thrown scatter pile (coins / poppy seeds) for `stall_duration` (12s). Can be lured onto a
## floor pressure plate (`pressure_plate_marker`) or into a P-07 SupercooledZone3D (`freeze_zone_id`)
## to be frozen solid as an ice statue.

const TAG := &"counting_daemon"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

const COLOR_DAEMON := Color("d9534f")
const COLOR_COUNTING := Color("f0c458")
const COLOR_FROZEN := Color("94e0ff")

@export var daemon_id := "counter_01":
	set(v):
		daemon_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1.0, 6.0, 0.2) var move_speed := 2.6
@export_range(0.5, 2.5, 0.05) var min_player_distance := 1.15
@export_range(3.0, 20.0, 0.5) var detect_radius := 8.0:
	set(v):
		detect_radius = v
		_redraw()
@export_range(3.0, 20.0, 0.5) var attract_radius := 9.0
@export_range(4.0, 24.0, 1.0) var stall_duration := 12.0:
	set(v):
		stall_duration = v
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Optional Marker3D/Node3D representing a floor pressure plate the daemon can hold down while counting.
@export var pressure_plate_marker := NodePath("")
@export_range(0.5, 3.0, 0.1) var plate_radius := 1.4

## Optional P-07 SupercooledZone3D zone_id: if flash-frozen while daemon is inside, daemon freezes solid.
@export var freeze_zone_id := ""

var home_position := Vector3.ZERO
var _vis_root: Node3D
var _body_mesh: MeshInstance3D
var _eye_mesh: MeshInstance3D
var _vis_state := "PATROL"

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	home_position = global_position
	if not Engine.is_editor_hint():
		_rebuild_visuals()
	_redraw()

func resolved_id() -> String:
	return daemon_id.strip_edges() if daemon_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func freeze_zone_key() -> String:
	return Facts.sanitize_id(freeze_zone_id) if freeze_zone_id.strip_edges() != "" else ""

func is_on_plate() -> bool:
	if pressure_plate_marker.is_empty():
		return false
	var n := get_node_or_null(pressure_plate_marker)
	if n is Node3D:
		var p := (n as Node3D).global_position
		return Vector2(global_position.x - p.x, global_position.z - p.z).length() <= plate_radius
	return false

func reset_state() -> void:
	global_position = home_position
	set_visual_state("PATROL")

func set_visual_state(st: String) -> void:
	if st == _vis_state:
		return
	_vis_state = st
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"counting_daemon_stalled",
		"daemon_counting_trap",
		"daemon_state_" + id,
		"daemon_stall_left_" + id,
		"daemon_on_plate_" + id,
		"daemon_frozen_" + id,
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if daemon_id.strip_edges() == "":
		out.append("CountingDaemon3D '%s': daemon_id is empty." % name)
	if stall_duration < 4.0:
		out.append("CountingDaemon3D '%s': stall_duration (%.1fs) is too short (< 4.0s)." % [name, stall_duration])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "DaemonVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	_body_mesh = MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.32
	bm.height = 1.85
	_body_mesh.mesh = bm
	_body_mesh.position = Vector3(0.0, 0.925, 0.0)
	_vis_root.add_child(_body_mesh)

	_eye_mesh = MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.12
	em.height = 0.24
	_eye_mesh.mesh = em
	_eye_mesh.position = Vector3(0.0, 1.55, 0.28)
	_vis_root.add_child(_eye_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _body_mesh == null or not is_instance_valid(_body_mesh):
		return
	var bmat := StandardMaterial3D.new()
	var emat := StandardMaterial3D.new()
	match _vis_state:
		"COUNTING":
			_body_mesh.scale = Vector3(1.0, 0.65, 1.0)
			_body_mesh.position.y = 0.6
			bmat.albedo_color = Color("3c3426")
			emat.albedo_color = COLOR_COUNTING
			emat.emission_enabled = true
			emat.emission = COLOR_COUNTING
			emat.emission_energy_multiplier = 1.8
		"FROZEN":
			_body_mesh.scale = Vector3(1.05, 0.85, 1.05)
			_body_mesh.position.y = 0.8
			bmat.albedo_color = COLOR_FROZEN
			bmat.emission_enabled = true
			bmat.emission = COLOR_FROZEN
			bmat.emission_energy_multiplier = 0.8
			emat.albedo_color = COLOR_FROZEN
			emat.emission_enabled = true
			emat.emission = COLOR_FROZEN
			emat.emission_energy_multiplier = 2.0
		"ENGAGE":
			_body_mesh.scale = Vector3.ONE
			_body_mesh.position.y = 0.925
			bmat.albedo_color = Color("2e1d22")
			emat.albedo_color = COLOR_DAEMON
			emat.emission_enabled = true
			emat.emission = COLOR_DAEMON
			emat.emission_energy_multiplier = 2.5
		_:
			_body_mesh.scale = Vector3.ONE
			_body_mesh.position.y = 0.925
			bmat.albedo_color = Color("282630")
			emat.albedo_color = COLOR_DAEMON
			emat.emission_enabled = true
			emat.emission = COLOR_DAEMON
			emat.emission_energy_multiplier = 0.8
	_body_mesh.material_override = bmat
	if _eye_mesh != null and is_instance_valid(_eye_mesh):
		_eye_mesh.material_override = emat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.7, 1.9, 0.7), Vector3(0.0, 0.95, 0.0), COLOR_DAEMON))
	var tag := Gizmo.label("D-04 计数进程 · %s\n[stall=%.0fs detect=%.0fm]" % [fact_id(), stall_duration, detect_radius], COLOR_DAEMON, 0.0032)
	tag.position = Vector3(0.0, 2.25, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
