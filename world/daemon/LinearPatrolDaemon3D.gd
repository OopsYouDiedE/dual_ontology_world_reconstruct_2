@tool
extends Node3D
class_name LinearPatrolDaemon3D
## D-02 axis-aligned linear patrol daemon (deliberately NO A* NavMesh pathfinding!).
## Steps strictly along its cardinal corridor axis (`PATROL` / `CHARGE`). Encountering a deployed
## `ScreenObstacle3D` deterministically triggers `SNAGGED_CORNER`—vibrating in place until the
## screen collapses after its durability (10s / 18s), giving the player a clean escape window.

const TAG := &"linear_daemon"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

const COLOR_OCHRE := Color("b8653e")
const COLOR_CHARGE := Color("e84848")
const COLOR_SNAG := Color("f0c458")

@export var daemon_id := "patrol_01":
	set(v):
		daemon_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var patrol_axis := Vector3(1.0, 0.0, 0.0):
	set(v):
		patrol_axis = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1.0, 8.0, 0.2) var patrol_speed := 3.2
@export_range(2.0, 24.0, 0.5) var patrol_span := 8.0:
	set(v):
		patrol_span = v
		_redraw()
@export_range(3.0, 20.0, 0.5) var charge_range := 10.0
@export_range(0.5, 2.5, 0.1) var snag_radius := 1.25
@export_range(0.5, 2.5, 0.05) var min_player_distance := 1.15

var home_position := Vector3.ZERO
var _vis_root: Node3D
var _body_mesh: MeshInstance3D
var _lamp_mesh: MeshInstance3D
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

func cardinal_axis() -> Vector3:
	if absf(patrol_axis.x) >= absf(patrol_axis.z):
		return Vector3(1.0 if patrol_axis.x >= 0.0 else -1.0, 0.0, 0.0)
	return Vector3(0.0, 0.0, 1.0 if patrol_axis.z >= 0.0 else -1.0)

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
		"linear_daemon_snagged",
		"stalker_linear_chase",
		"linear_daemon_state_" + id,
		"linear_snag_left_" + id,
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if daemon_id.strip_edges() == "":
		out.append("LinearPatrolDaemon3D '%s': daemon_id is empty." % name)
	if Vector2(patrol_axis.x, patrol_axis.z).length() < 0.1:
		out.append("LinearPatrolDaemon3D '%s': patrol_axis XZ cannot be zero." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "LinearDaemonVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	_body_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.65, 1.95, 0.65)
	_body_mesh.mesh = bm
	_body_mesh.position = Vector3(0.0, 0.975, 0.0)
	_vis_root.add_child(_body_mesh)

	_lamp_mesh = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.14
	lm.height = 0.28
	_lamp_mesh.mesh = lm
	_lamp_mesh.position = Vector3(0.0, 1.65, 0.0)
	_vis_root.add_child(_lamp_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _body_mesh == null or not is_instance_valid(_body_mesh):
		return
	var bmat := StandardMaterial3D.new()
	var lmat := StandardMaterial3D.new()
	match _vis_state:
		"SNAGGED_CORNER":
			bmat.albedo_color = Color("4a3822")
			lmat.albedo_color = COLOR_SNAG
			lmat.emission_enabled = true
			lmat.emission = COLOR_SNAG
			lmat.emission_energy_multiplier = 2.2
		"CHARGE":
			bmat.albedo_color = Color("3a1e1e")
			lmat.albedo_color = COLOR_CHARGE
			lmat.emission_enabled = true
			lmat.emission = COLOR_CHARGE
			lmat.emission_energy_multiplier = 2.6
		_:
			bmat.albedo_color = Color("2e2824")
			lmat.albedo_color = COLOR_OCHRE
			lmat.emission_enabled = true
			lmat.emission = COLOR_OCHRE
			lmat.emission_energy_multiplier = 1.0
	_body_mesh.material_override = bmat
	if _lamp_mesh != null and is_instance_valid(_lamp_mesh):
		_lamp_mesh.material_override = lmat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.75, 2.0, 0.75), Vector3(0.0, 1.0, 0.0), COLOR_OCHRE))
	var ax := cardinal_axis() * (patrol_span * 0.5)
	root.add_child(Gizmo.lines(PackedVector3Array([-ax + Vector3(0, 0.2, 0), ax + Vector3(0, 0.2, 0)]), COLOR_OCHRE))
	var tag := Gizmo.label("D-02 直线巡检 · %s\n[span=%.0fm spd=%.1f]" % [fact_id(), patrol_span, patrol_speed], COLOR_OCHRE, 0.0032)
	tag.position = Vector3(0.0, 2.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
