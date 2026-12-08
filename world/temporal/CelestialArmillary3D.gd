@tool
extends Node3D
class_name CelestialArmillary3D
## T-03 brass celestial armillary sphere & tidal crypt timer.
## Tracks the star-alignment window (`alignment_window = 180.0s`), supports manual calibration
## (`armillary_align:<id>`) to avoid idle waiting, emits seepage/rumble warning in the final 45s,
## and safely evacuates trapped players via `escape_shaft_marker` when the crypt submerges.

const TAG := &"celestial_armillary"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_STAR := Color("7d8ce0")
const COLOR_ALIGNED := Color("f0d478")
const COLOR_WARN := Color("e86b4a")
const COLOR_SUBMERGED := Color("3b445e")

@export var armillary_id := "crypt_sky":
	set(v):
		armillary_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(10.0, 360.0, 5.0) var alignment_window := 180.0:
	set(v):
		alignment_window = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(5.0, 180.0, 5.0) var closed_cycle := 60.0
@export_range(5.0, 90.0, 5.0) var warning_threshold := 45.0
@export var start_aligned := false

## Underground crypt volume checked when stars unalign; player inside is evacuated via escape_shaft_marker.
@export var crypt_bounds := Vector3(8.0, 3.2, 8.0):
	set(v):
		crypt_bounds = v
		_redraw()
@export var crypt_offset := Vector3(6.0, 1.6, 0.0):
	set(v):
		crypt_offset = v
		_redraw()
@export var escape_shaft_marker := NodePath("")
@export var auto_interactable := true

var _vis_root: Node3D
var _orb_mesh: MeshInstance3D
var _vis_mode := "idle"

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
	return armillary_id.strip_edges() if armillary_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func align_action() -> String:
	return "armillary_align:" + fact_id()

func contains_crypt_point(world_pos: Vector3) -> bool:
	if crypt_bounds.x <= 0.1 or crypt_bounds.z <= 0.1:
		return false
	var local := to_local(world_pos) - crypt_offset
	var h := crypt_bounds * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func resolve_escape_position(fallback: Vector3) -> Vector3:
	if not escape_shaft_marker.is_empty():
		var n := get_node_or_null(escape_shaft_marker)
		if n is Node3D:
			return (n as Node3D).global_position
	return fallback

func set_visual_state(is_aligned: bool, is_warn: bool, is_submerged: bool) -> void:
	var mode := "idle"
	if is_aligned and is_warn:
		mode = "warn"
	elif is_aligned:
		mode = "aligned"
	elif is_submerged:
		mode = "submerged"
	if mode == _vis_mode:
		return
	_vis_mode = mode
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"stars_aligned",
		"stars_aligned_" + id,
		"celestial_window_left_" + id,
		"celestial_warning_" + id,
		"celestial_submerged_" + id,
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if armillary_id.strip_edges() == "":
		out.append("CelestialArmillary3D '%s': armillary_id is empty." % name)
	if alignment_window < 30.0:
		out.append("CelestialArmillary3D '%s': alignment_window (%.1fs) must be >= 30.0s." % [name, alignment_window])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("AlignInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "AlignInteractable"
	it.interactable_id = "t03_align_" + fact_id()
	it.title_zh = "黄铜浑天仪"
	it.title_en = "Brass Armillary Sphere"
	it.verb_zh = "校准群星齐列"
	it.verb_en = "Align stars"
	it.action_id = align_action()
	it.position = Vector3(0.0, 1.1, 0.0)
	it.dist_activatable = 2.4
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("AlignInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", align_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "ArmillaryVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.24
	pm.bottom_radius = 0.34
	pm.height = 0.9
	ped.mesh = pm
	ped.position = Vector3(0.0, 0.45, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("4a3d2b")
	pmat.metallic = 0.7
	pmat.roughness = 0.38
	ped.material_override = pmat
	_vis_root.add_child(ped)

	_orb_mesh = MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.24
	om.height = 0.48
	_orb_mesh.mesh = om
	_orb_mesh.position = Vector3(0.0, 1.18, 0.0)
	_vis_root.add_child(_orb_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _orb_mesh == null or not is_instance_valid(_orb_mesh):
		return
	var mat := StandardMaterial3D.new()
	match _vis_mode:
		"aligned":
			mat.albedo_color = COLOR_ALIGNED
			mat.emission_enabled = true
			mat.emission = COLOR_ALIGNED
			mat.emission_energy_multiplier = 2.0
		"warn":
			mat.albedo_color = COLOR_WARN
			mat.emission_enabled = true
			mat.emission = COLOR_WARN
			mat.emission_energy_multiplier = 2.4
		"submerged":
			mat.albedo_color = COLOR_SUBMERGED
			mat.roughness = 0.8
		_:
			mat.albedo_color = COLOR_STAR
			mat.emission_enabled = true
			mat.emission = COLOR_STAR
			mat.emission_energy_multiplier = 0.8
	_orb_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.8, 1.5, 0.8), Vector3(0.0, 0.75, 0.0), COLOR_STAR))
	if crypt_bounds.x >= 0.5 and crypt_bounds.z >= 0.5:
		root.add_child(Gizmo.box(crypt_bounds, crypt_offset, COLOR_SUBMERGED))
	var tag := Gizmo.label("T-03 浑天仪 · %s\n[win=%.0fs warn=%.0fs]" % [fact_id(), alignment_window, warning_threshold], COLOR_STAR, 0.0032)
	tag.position = Vector3(0.0, 1.85, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
