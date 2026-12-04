@tool
class_name Level1_1SupplyCrateBay3D
extends Node3D
## Parametric @tool composite entity for Backrooms Level 1.1 ("Corrupted Corridor").
## Instantiates M.E.G. supply crate stations (meg_supply_crate.tscn) flanked by
## protective steel guard bollards along a configurable corridor spacing pattern.

const _Mats := preload("res://levels/backrooms/level_1_1/parts/level1_1_materials.gd")
const DEFAULT_CRATE_SCENE_PATH := "res://levels/backrooms/level_1_1/parts/meg_supply_crate.tscn"
const GENERATED_ROOT_NAME := "SupplyCrateBayGenerated"

@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild()

@export_range(1, 24, 1) var bay_count := 4:
	set(value):
		bay_count = clampi(value, 1, 24)
		if is_inside_tree():
			rebuild()

@export_range(2.0, 64.0, 0.5) var spacing := 24.0:
	set(value):
		spacing = clampf(value, 2.0, 64.0)
		if is_inside_tree():
			rebuild()

@export_range(0.0, 6.0, 0.05) var side_offset := 1.24:
	set(value):
		side_offset = clampf(value, 0.0, 6.0)
		if is_inside_tree():
			rebuild()

@export var seed := 1102:
	set(value):
		seed = value
		if is_inside_tree():
			rebuild()

@export var crate_scene: PackedScene = preload("res://levels/backrooms/level_1_1/parts/meg_supply_crate.tscn"):
	set(value):
		crate_scene = value
		if is_inside_tree():
			rebuild()

@export var alternate_sides := false:
	set(value):
		alternate_sides = value
		if is_inside_tree():
			rebuild()

@export_enum("Left:-1", "Right:1") var start_side := -1:
	set(value):
		start_side = -1 if value < 0 else 1
		if is_inside_tree():
			rebuild()

@export_range(0.45, 1.25, 0.02) var crate_scale := 0.68:
	set(value):
		crate_scale = clampf(value, 0.45, 1.25)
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

	var resolved_crate_scene := crate_scene
	if resolved_crate_scene == null and ResourceLoader.exists(DEFAULT_CRATE_SCENE_PATH):
		resolved_crate_scene = load(DEFAULT_CRATE_SCENE_PATH) as PackedScene

	for i in bay_count:
		var side := float(start_side)
		if alternate_sides and (i % 2 == 1):
			side = -side

		var bay_z := -float(i) * spacing + rng.randf_range(-0.35, 0.35)
		var bay_x := side * side_offset
		var bay_node := Node3D.new()
		bay_node.name = "SupplyStation_%02d" % i
		bay_node.position = Vector3(bay_x, 0.0, bay_z)
		_generated_root.add_child(bay_node)

		# 1. Floor staging pad with hazard trim
		_add_box(bay_node, "StagingPad", Vector3(0.96, 0.028, 1.48), Vector3(0.0, 0.014, 0.0), _mat_cache["hazard_stripe"])

		# 2. Instantiated M.E.G. supply crate (facing inward toward corridor center)
		if resolved_crate_scene != null:
			var crate_inst := resolved_crate_scene.instantiate() as Node3D
			if crate_inst != null:
				crate_inst.name = "MegSupplyCrate_%02d" % i
				var base_yaw := PI * 0.5 if side < 0.0 else -PI * 0.5
				crate_inst.position = Vector3(0.0, 0.028, 0.0)
				crate_inst.rotation = Vector3(0.0, base_yaw + rng.randf_range(-0.08, 0.08), 0.0)
				crate_inst.scale = Vector3.ONE * crate_scale
				bay_node.add_child(crate_inst)

		# 3. Guard bollard pair flanking the supply bay
		var inward_x := -side * 0.36
		for end_sign: float in [-1.0, 1.0]:
			var post_name := "GuardBollard_North" if end_sign < 0.0 else "GuardBollard_South"
			_build_bollard(bay_node, post_name, Vector3(inward_x, 0.0, end_sign * 0.68))


func get_station_count_generated() -> int:
	return _generated_root.get_child_count() if is_instance_valid(_generated_root) else 0


func _build_bollard(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var post := Node3D.new()
	post.name = node_name
	post.position = pos
	parent.add_child(post)

	# Steel base plate
	_add_box(post, "BasePlate", Vector3(0.18, 0.03, 0.18), Vector3(0.0, 0.015, 0.0), _mat_cache["pipe_steel"])

	# Main cylindrical guard post
	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.052
	cyl.bottom_radius = 0.058
	cyl.height = 0.78
	cyl.radial_segments = 12
	shaft.mesh = cyl
	shaft.material_override = _mat_cache["pipe_steel"]
	shaft.position = Vector3(0.0, 0.42, 0.0)
	post.add_child(shaft)

	# High-visibility hazard collar
	var collar := MeshInstance3D.new()
	collar.name = "HazardCollar"
	var col_cyl := CylinderMesh.new()
	col_cyl.top_radius = 0.057
	col_cyl.bottom_radius = 0.057
	col_cyl.height = 0.16
	col_cyl.radial_segments = 12
	collar.mesh = col_cyl
	collar.material_override = _mat_cache["hazard_stripe"]
	collar.position = Vector3(0.0, 0.66, 0.0)
	post.add_child(collar)

	# Red reflective cap
	var cap := MeshInstance3D.new()
	cap.name = "Cap"
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.048
	cap_cyl.bottom_radius = 0.054
	cap_cyl.height = 0.04
	cap_cyl.radial_segments = 12
	cap.mesh = cap_cyl
	cap.material_override = _mat_cache["meg_red"]
	cap.position = Vector3(0.0, 0.83, 0.0)
	post.add_child(cap)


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
	_mat_cache["pipe_steel"] = _Mats.pipe_dark_steel()
	_mat_cache["hazard_stripe"] = _Mats.hazard_stripe()
	_mat_cache["meg_red"] = _Mats.meg_warning_red()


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
