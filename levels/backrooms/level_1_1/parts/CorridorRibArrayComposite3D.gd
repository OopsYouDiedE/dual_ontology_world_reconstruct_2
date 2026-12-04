@tool
class_name Level1_1CorridorRibArray3D
extends Node3D
## Parametric @tool composite entity for Backrooms Level 1.1 ("Corrupted Corridor").
## Generates a configurable corridor bay array along -Z with outer structural rib frames,
## ceiling light troughs, and exposed pipe clusters (instancing corrupted_pipe_cluster.tscn).

const _Mats := preload("res://levels/backrooms/level_1_1/parts/level1_1_materials.gd")
const DEFAULT_PIPE_SCENE_PATH := "res://levels/backrooms/level_1_1/parts/corrupted_pipe_cluster.tscn"
const GENERATED_ROOT_NAME := "CorridorRibArrayGenerated"

@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild()

@export_range(1, 32, 1) var bay_count := 10:
	set(value):
		bay_count = clampi(value, 1, 32)
		if is_inside_tree():
			rebuild()

@export_range(2.0, 24.0, 0.25) var bay_length := 10.0:
	set(value):
		bay_length = clampf(value, 2.0, 24.0)
		if is_inside_tree():
			rebuild()

@export_range(2.0, 12.0, 0.1) var corridor_width := 3.6:
	set(value):
		corridor_width = clampf(value, 2.0, 12.0)
		if is_inside_tree():
			rebuild()

@export_range(2.2, 8.0, 0.1) var corridor_height := 3.0:
	set(value):
		corridor_height = clampf(value, 2.2, 8.0)
		if is_inside_tree():
			rebuild()

@export var pipe_scene: PackedScene = preload("res://levels/backrooms/level_1_1/parts/corrupted_pipe_cluster.tscn"):
	set(value):
		pipe_scene = value
		if is_inside_tree():
			rebuild()

@export_range(0.0, 1.0, 0.02) var glitch_jitter := 0.0:
	set(value):
		glitch_jitter = clampf(value, 0.0, 1.0)
		if is_inside_tree():
			rebuild()

@export_range(1, 8, 1) var pipe_interval := 3:
	set(value):
		pipe_interval = clampi(value, 1, 8)
		if is_inside_tree():
			rebuild()

@export var include_ceiling_trough := true:
	set(value):
		include_ceiling_trough = value
		if is_inside_tree():
			rebuild()

@export var include_pipe_clusters := true:
	set(value):
		include_pipe_clusters = value
		if is_inside_tree():
			rebuild()

@export var seed := 1101:
	set(value):
		seed = value
		if is_inside_tree():
			rebuild()

@export_tool_button("Rebuild") var rebuild_button := rebuild

var _generated_root: Node3D = null
var _mat_cache: Dictionary = {}


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	_ensure_materials()

	_generated_root = Node3D.new()
	_generated_root.name = GENERATED_ROOT_NAME
	_generated_root.set_meta(&"_structure_generated", true)
	add_child(_generated_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed)

	var resolved_pipe_scene := pipe_scene
	if resolved_pipe_scene == null and ResourceLoader.exists(DEFAULT_PIPE_SCENE_PATH):
		resolved_pipe_scene = load(DEFAULT_PIPE_SCENE_PATH) as PackedScene

	var rib_mat: StandardMaterial3D = _mat_cache["glitched_rib"] if glitch_jitter >= 0.2 else _mat_cache["rib_frame"]
	var half_w := corridor_width * 0.5
	var rib_thick := 0.28
	var rib_depth := 0.34
	var top_beam_h := 0.30
	var base_beam_h := 0.32
	var total_h := corridor_height + top_beam_h + base_beam_h

	for i in bay_count:
		var bay_z := -float(i) * bay_length
		var bay_mid_z := bay_z - bay_length * 0.5
		var bay_node := Node3D.new()
		bay_node.name = "CorridorBay_%02d" % i
		_generated_root.add_child(bay_node)

		var jitter_x := rng.randf_range(-0.10, 0.10) * glitch_jitter
		var jitter_y := rng.randf_range(-0.08, 0.10) * glitch_jitter
		var jitter_roll := rng.randf_range(-0.045, 0.045) * glitch_jitter

		# 1. Outer structural rib portal frame (left/right columns + overhead lintel + underside tie beam)
		var rib_frame := Node3D.new()
		rib_frame.name = "OuterRibFrame"
		rib_frame.position = Vector3(jitter_x, jitter_y, bay_z)
		rib_frame.rotation = Vector3(0.0, 0.0, jitter_roll)
		bay_node.add_child(rib_frame)

		var col_x := half_w + rib_thick * 0.5
		var col_y := (corridor_height + top_beam_h - base_beam_h) * 0.5
		_add_box(rib_frame, "RibColLeft", Vector3(rib_thick, total_h, rib_depth), Vector3(-col_x, col_y, 0.0), rib_mat)
		_add_box(rib_frame, "RibColRight", Vector3(rib_thick, total_h, rib_depth), Vector3(col_x, col_y, 0.0), rib_mat)
		_add_box(
			rib_frame,
			"RibTopBeam",
			Vector3(corridor_width + rib_thick * 2.0, top_beam_h, rib_depth),
			Vector3(0.0, corridor_height + top_beam_h * 0.5, 0.0),
			rib_mat
		)
		_add_box(
			rib_frame,
			"RibBaseBeam",
			Vector3(corridor_width + rib_thick * 2.0, base_beam_h, rib_depth),
			Vector3(0.0, -base_beam_h * 0.5 - 0.18, 0.0),
			_mat_cache["base_concrete"]
		)

		# Longitudinal outer stringer rails tying adjacent ribs together
		var rail_y := corridor_height + top_beam_h * 0.45
		_add_box(bay_node, "OuterStringerLeft", Vector3(0.18, 0.18, bay_length), Vector3(-col_x, rail_y, bay_mid_z), _mat_cache["duct_metal"])
		_add_box(bay_node, "OuterStringerRight", Vector3(0.18, 0.18, bay_length), Vector3(col_x, rail_y, bay_mid_z), _mat_cache["duct_metal"])

		# 2. Ceiling light trough along the bay midpoint
		if include_ceiling_trough:
			var trough := Node3D.new()
			trough.name = "CeilingLightTrough"
			var t_yaw := rng.randf_range(-0.18, 0.18) * glitch_jitter
			var t_x := rng.randf_range(-0.18, 0.18) * glitch_jitter
			trough.position = Vector3(t_x, corridor_height - 0.04, bay_mid_z)
			trough.rotation = Vector3(0.0, t_yaw, jitter_roll * 0.5)
			bay_node.add_child(trough)

			var trough_len := minf(bay_length * 0.44, 2.2)
			_add_box(trough, "TroughHousing", Vector3(0.48, 0.06, trough_len), Vector3.ZERO, _mat_cache["pipe_steel"])
			var tube_mat: StandardMaterial3D = _mat_cache["fluor_tube"]
			if glitch_jitter > 0.25 and (i % 3 == 2):
				tube_mat = _mat_cache["duct_metal"]
			_add_box(trough, "TroughLens", Vector3(0.34, 0.026, trough_len - 0.14), Vector3(0.0, -0.035, 0.0), tube_mat)

		# 3. Exposed pipe cluster instance (corrupted_pipe_cluster.tscn)
		if include_pipe_clusters and resolved_pipe_scene != null and (i % pipe_interval == 0):
			var pipe_inst := resolved_pipe_scene.instantiate() as Node3D
			if pipe_inst != null:
				pipe_inst.name = "PipeCluster_%02d" % i
				var pipe_y := maxf(2.38, corridor_height - 0.34 + rng.randf_range(-0.14, 0.06) * glitch_jitter)
				var pipe_z := bay_mid_z + bay_length * 0.24
				pipe_inst.position = Vector3(0.0, pipe_y, pipe_z)
				pipe_inst.rotation = Vector3(
					0.0,
					rng.randf_range(-0.08, 0.08) * glitch_jitter,
					rng.randf_range(-0.11, 0.11) * glitch_jitter
				)
				var width_scale := clampf(corridor_width / 3.6, 0.65, 2.5)
				pipe_inst.scale = Vector3(width_scale, 1.0, 1.0)
				bay_node.add_child(pipe_inst)


func get_bay_count_generated() -> int:
	return _generated_root.get_child_count() if is_instance_valid(_generated_root) else 0


func _clear_generated() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		remove_child(_generated_root)
		_generated_root.free()
		_generated_root = null
	for child in get_children():
		if child.has_meta(&"_structure_generated") or child.name == GENERATED_ROOT_NAME:
			remove_child(child)
			child.free()


func _ensure_materials() -> void:
	if not _mat_cache.is_empty():
		return
	_mat_cache["rib_frame"] = _Mats.skirting_institutional()
	_mat_cache["glitched_rib"] = _Mats.glitched_wall_tinted()
	_mat_cache["base_concrete"] = _Mats.dark_corridor_concrete()
	_mat_cache["duct_metal"] = _Mats.duct_metal_exposed()
	_mat_cache["pipe_steel"] = _Mats.pipe_dark_steel()
	_mat_cache["fluor_tube"] = _Mats.fluor_tube_emissive()


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
