@tool
class_name Level94HillLandmarkArray3D
extends Node3D
## Editor-live & runtime parametric arc/ring array composite for Backrooms Level 94 grass hills.
## Arranges atomic `vintage_water_tower.tscn` landmarks and handcrafted stop-motion clay trees
## along a configurable arc or full ring.

const GENERATED_META: StringName = &"_l94_hill_landmark_array_generated"
const DEFAULT_WATER_TOWER_PATH := "res://levels/backrooms/level_94/parts/vintage_water_tower.tscn"
const MATERIALS_SCRIPT_PATH := "res://levels/backrooms/level_94/parts/level94_materials.gd"

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export_range(1, 16, 1) var count := 6:
	set(value):
		var clamped := clampi(value, 1, 16)
		if count == clamped:
			return
		count = clamped
		_schedule_rebuild()

@export_range(4.0, 60.0, 0.5) var radius := 19.5:
	set(value):
		var clamped := clampf(value, 4.0, 60.0)
		if is_equal_approx(radius, clamped):
			return
		radius = clamped
		_schedule_rebuild()

@export_range(15.0, 360.0, 1.0) var arc_deg := 135.0:
	set(value):
		var clamped := clampf(value, 15.0, 360.0)
		if is_equal_approx(arc_deg, clamped):
			return
		arc_deg = clamped
		_schedule_rebuild()

@export var seed := 941932:
	set(value):
		if seed == value:
			return
		seed = value
		_schedule_rebuild()

@export var water_tower_scene: PackedScene = preload("res://levels/backrooms/level_94/parts/vintage_water_tower.tscn"):
	set(value):
		if water_tower_scene == value:
			return
		water_tower_scene = value
		_schedule_rebuild()

@export_range(1, 6, 1) var tower_interval := 3:
	set(value):
		var clamped := clampi(value, 1, 6)
		if tower_interval == clamped:
			return
		tower_interval = clamped
		_schedule_rebuild()

@export var base_y_offset := 0.0:
	set(value):
		if is_equal_approx(base_y_offset, value):
			return
		base_y_offset = value
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued := false
var _materials_script: GDScript = null
var _mat_cache: Dictionary = {}
var _last_summary: Dictionary = {}


func _ready() -> void:
	if preview_in_editor or not Engine.is_editor_hint():
		rebuild()
	else:
		clear_generated()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	rebuild()


func clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META):
			remove_child(child)
			if is_inside_tree() and not Engine.is_editor_hint():
				child.queue_free()
			else:
				child.free()
	_last_summary = {
		"count": 0,
		"water_towers": 0,
		"clay_trees": 0,
		"radius": radius,
		"arc_deg": arc_deg,
		"seed": seed,
	}


func get_layout_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func rebuild() -> void:
	clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var tower_packed := water_tower_scene
	if tower_packed == null and ResourceLoader.exists(DEFAULT_WATER_TOWER_PATH):
		var loaded := ResourceLoader.load(DEFAULT_WATER_TOWER_PATH)
		if loaded is PackedScene:
			tower_packed = loaded as PackedScene

	var trunk_mat := _get_shared_material("wood_miniature_studio", Color(0.46, 0.31, 0.19, 1.0), 0.88)
	var grass_mat := _get_shared_material("grass_hill_bright", Color(0.37, 0.66, 0.26, 1.0), 0.95)
	var foliage_a := _make_matte_mat("foliage_a", Color(0.32, 0.59, 0.24, 1.0), 0.94)
	var foliage_b := _make_matte_mat("foliage_b", Color(0.40, 0.67, 0.29, 1.0), 0.94)

	var total := clampi(count, 1, 16)
	var full_ring := arc_deg >= 359.0
	var arc_rad := deg_to_rad(arc_deg)
	var start_angle := -arc_rad * 0.5

	var placed_towers := 0
	var placed_trees := 0

	for i in total:
		var t := 0.5
		if total > 1:
			t = float(i) / float(total if full_ring else (total - 1))
		var angle := start_angle + t * arc_rad
		var r_jitter := rng.randf_range(-1.1, 1.1)
		var r_cur := maxf(3.0, radius + r_jitter)
		var px := sin(angle) * r_cur
		var pz := -cos(angle) * r_cur

		var is_tower := (i % tower_interval == 0) and tower_packed != null
		if is_tower:
			var tower_holder := Node3D.new()
			tower_holder.name = "ArcWaterTower_%02d" % i
			tower_holder.position = Vector3(px, base_y_offset, pz)
			tower_holder.rotation.y = -angle + rng.randf_range(-0.25, 0.25)
			tower_holder.set_meta(GENERATED_META, true)

			# Grounded turf mound plinth under each water tower so footings never hover
			var mound := MeshInstance3D.new()
			mound.name = "GroundedMoundPlinth"
			var mound_cyl := CylinderMesh.new()
			mound_cyl.top_radius = 3.2
			mound_cyl.bottom_radius = 4.5
			mound_cyl.height = 1.6
			mound_cyl.radial_segments = 14
			mound.mesh = mound_cyl
			mound.material_override = grass_mat
			mound.position = Vector3(0.0, -0.78, 0.0)
			tower_holder.add_child(mound)

			var tower_inst := tower_packed.instantiate() as Node3D
			if tower_inst != null:
				tower_inst.name = "VintageWaterTower"
				tower_holder.add_child(tower_inst)
				placed_towers += 1

			add_child(tower_holder)
		else:
			var tree_scale := rng.randf_range(0.88, 1.24)
			var crown_mat := foliage_a if (i % 2 == 0) else foliage_b
			var tree := _build_clay_tree(
				"ArcClayTree_%02d" % i,
				Vector3(px, base_y_offset, pz),
				tree_scale,
				rng.randf_range(0.0, TAU),
				trunk_mat,
				crown_mat,
				grass_mat
			)
			tree.set_meta(GENERATED_META, true)
			add_child(tree)
			placed_trees += 1

	_last_summary = {
		"count": total,
		"water_towers": placed_towers,
		"clay_trees": placed_trees,
		"radius": radius,
		"arc_deg": arc_deg,
		"seed": seed,
	}


func _build_clay_tree(
	node_name: String,
	pos: Vector3,
	sc: float,
	yaw: float,
	trunk_mat: Material,
	foliage_mat: Material,
	grass_mat: Material
) -> Node3D:
	var tree := Node3D.new()
	tree.name = node_name
	tree.position = pos
	tree.rotation.y = yaw

	# Small turf root plinth to seal base against any slope
	var root_mound := MeshInstance3D.new()
	root_mound.name = "RootPlinth"
	var root_cyl := CylinderMesh.new()
	root_cyl.top_radius = 0.72 * sc
	root_cyl.bottom_radius = 1.25 * sc
	root_cyl.height = 0.90
	root_cyl.radial_segments = 10
	root_mound.mesh = root_cyl
	root_mound.material_override = grass_mat
	root_mound.position = Vector3(0.0, -0.38, 0.0)
	tree.add_child(root_mound)

	var trunk := MeshInstance3D.new()
	trunk.name = "Trunk"
	var trunk_cyl := CylinderMesh.new()
	trunk_cyl.top_radius = 0.16 * sc
	trunk_cyl.bottom_radius = 0.25 * sc
	trunk_cyl.height = 2.25 * sc
	trunk_cyl.radial_segments = 10
	trunk.mesh = trunk_cyl
	trunk.material_override = trunk_mat
	trunk.position = Vector3(0.0, 1.05 * sc, 0.0)
	tree.add_child(trunk)

	var crown_main := MeshInstance3D.new()
	crown_main.name = "CrownMain"
	var sp1 := SphereMesh.new()
	sp1.radius = 1.18 * sc
	sp1.height = 2.15 * sc
	sp1.radial_segments = 14
	sp1.rings = 8
	crown_main.mesh = sp1
	crown_main.material_override = foliage_mat
	crown_main.position = Vector3(0.0, 2.78 * sc, 0.0)
	tree.add_child(crown_main)

	var crown_top := MeshInstance3D.new()
	crown_top.name = "CrownTop"
	var sp2 := SphereMesh.new()
	sp2.radius = 0.78 * sc
	sp2.height = 1.48 * sc
	sp2.radial_segments = 12
	sp2.rings = 7
	crown_top.mesh = sp2
	crown_top.material_override = foliage_mat
	crown_top.position = Vector3(0.28 * sc, 3.62 * sc, -0.18 * sc)
	tree.add_child(crown_top)

	var col_body := StaticBody3D.new()
	col_body.name = "TreeCollision"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.30 * sc
	shape.height = 2.4 * sc
	cs.shape = shape
	cs.position = Vector3(0.0, 1.2 * sc, 0.0)
	col_body.add_child(cs)
	tree.add_child(col_body)

	return tree


func _get_shared_material(method_name: String, fallback_color: Color, roughness: float, arg = null) -> Material:
	if _materials_script == null and ResourceLoader.exists(MATERIALS_SCRIPT_PATH):
		var loaded := ResourceLoader.load(MATERIALS_SCRIPT_PATH)
		if loaded is GDScript:
			_materials_script = loaded as GDScript
	if _materials_script != null:
		var mat_res = _materials_script.call(method_name, arg) if arg != null else _materials_script.call(method_name)
		if mat_res is Material:
			return mat_res as Material
	return _make_matte_mat("%s_%s" % [method_name, fallback_color.to_html(false)], fallback_color, roughness)


func _make_matte_mat(key: String, col: Color, roughness: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = 0.0
	mat.metallic_specular = 0.10
	_mat_cache[key] = mat
	return mat
