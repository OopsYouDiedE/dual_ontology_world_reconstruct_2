@tool
extends Node3D
class_name PlateTargetWall3D
## M-02 silver-halide photosensitive target wall (zero-CSG atomic variant swap).
## Exposing a matching loaded dry plate (`expose_plate:<id>`) opens the doorway for
## `exposure_duration` (15.0s). If the player remains inside `aperture_bounds` when the timer hits
## 0, `DryPlateExposureRule` marks `plate_truncated_<id>` and safely knocks the player to `eject_marker`.

const TAG := &"plate_target_wall"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_SILVER := Color("c9b896")
const COLOR_EXPOSED := Color("f0d890")
const COLOR_WARN := Color("e85c48")

@export var wall_id := "dead_end_wall":
	set(v):
		wall_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var accepts_kind := "door":
	set(v):
		accepts_kind = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(3.0, 45.0, 1.0) var exposure_duration := 15.0:
	set(v):
		exposure_duration = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var aperture_bounds := Vector3(1.6, 2.4, 1.2):
	set(v):
		aperture_bounds = v.max(Vector3(0.4, 0.5, 0.4))
		_redraw()

@export var aperture_offset := Vector3(0.0, 1.2, 0.0):
	set(v):
		aperture_offset = v
		_redraw()

@export var eject_marker := NodePath("")
@export var auto_interactable := true

var _vis_root: Node3D
var _solid_mesh: MeshInstance3D
var _frame_mesh: MeshInstance3D
var _vis_open := false
var _vis_warn := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_redraw()

func resolved_id() -> String:
	return wall_id.strip_edges() if wall_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func accepts_key() -> String:
	return Facts.sanitize_id(accepts_kind) if accepts_kind.strip_edges() != "" else ""

func expose_action() -> String:
	return "expose_plate:" + fact_id()

func contains_aperture_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos) - aperture_offset
	var h := aperture_bounds * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func resolve_eject_position(fallback: Vector3) -> Vector3:
	if not eject_marker.is_empty():
		var n := get_node_or_null(eject_marker)
		if n is Node3D:
			return (n as Node3D).global_position
	return fallback

func set_exposure_visual(is_open: bool, is_warn: bool) -> void:
	if is_open == _vis_open and is_warn == _vis_warn:
		return
	_vis_open = is_open
	_vis_warn = is_warn
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"plate_wall_open_" + id,
		"plate_decay_left_" + id,
		"plate_truncated_" + id,
		"debt_m02",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if wall_id.strip_edges() == "":
		out.append("PlateTargetWall3D '%s': wall_id is empty." % name)
	if accepts_kind.strip_edges() == "":
		out.append("PlateTargetWall3D '%s': accepts_kind is empty." % name)
	if exposure_duration < 3.0:
		out.append("PlateTargetWall3D '%s': exposure_duration (%.1fs) is too short (< 3.0s)." % [name, exposure_duration])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("ExposeInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "ExposeInteractable"
	it.interactable_id = "m02_wall_" + fact_id()
	it.title_zh = "银盐感光靶墙"
	it.title_en = "Photosensitive Target Wall"
	it.verb_zh = "二次曝光叠拍造门"
	it.verb_en = "Double-expose doorway"
	it.action_id = expose_action()
	it.position = Vector3(0.0, 1.30, 0.0)
	it.anchor_offset = Vector3.ZERO
	it.dist_selected = 2.4
	it.dist_activatable = 3.0
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("ExposeInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", expose_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "TargetWallVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	_solid_mesh = MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.34, 2.34, 1.68)
	_solid_mesh.mesh = sm
	_solid_mesh.position = Vector3(0.0, 1.17, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("6b6254")
	smat.roughness = 0.85
	_solid_mesh.material_override = smat
	_vis_root.add_child(_solid_mesh)

	_frame_mesh = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.38, 0.16, 1.72)
	_frame_mesh.mesh = fm
	_frame_mesh.position = Vector3(0.0, 2.34, 0.0)
	_vis_root.add_child(_frame_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _solid_mesh != null and is_instance_valid(_solid_mesh):
		_solid_mesh.visible = not _vis_open
	if _frame_mesh != null and is_instance_valid(_frame_mesh):
		var mat := StandardMaterial3D.new()
		if _vis_open and _vis_warn:
			mat.albedo_color = COLOR_WARN
			mat.emission_enabled = true
			mat.emission = COLOR_WARN
			mat.emission_energy_multiplier = 2.5
		elif _vis_open:
			mat.albedo_color = COLOR_EXPOSED
			mat.emission_enabled = true
			mat.emission = COLOR_EXPOSED
			mat.emission_energy_multiplier = 1.6
		else:
			mat.albedo_color = COLOR_SILVER
			mat.emission_enabled = true
			mat.emission = COLOR_SILVER
			mat.emission_energy_multiplier = 0.4
		_frame_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(aperture_bounds, aperture_offset, COLOR_SILVER))
	var tag := Gizmo.label("M-02 感光靶墙 · %s\n[accept=%s %.0fs]" % [fact_id(), accepts_key(), exposure_duration], COLOR_SILVER, 0.0032)
	tag.position = aperture_offset + Vector3(0.0, aperture_bounds.y * 0.5 + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
