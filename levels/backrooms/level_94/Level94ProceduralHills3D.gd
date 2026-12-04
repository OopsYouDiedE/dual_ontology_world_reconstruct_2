@tool
class_name Level94ProceduralHills3D
extends Node3D
## Editor-live & runtime deterministic procedural endless grass hills & town outskirts
## assembler for Backrooms Level 94 ("Motion").
## Performs a fixed-seed non-overlapping connected walk on a `grid_size` orthogonal grid,
## preferring `res://levels/backrooms/level_94/rooms/room_grass_hills.tscn` with a safe
## stop-motion grass hill fallback when the room scene is not yet present, and accenting
## patches with `vintage_water_tower.tscn` and `siren_pole.tscn`.

const GENERATED_PATCH_META: StringName = &"_level94_procedural_patch"

const ROOM_GRASS_HILLS := "res://levels/backrooms/level_94/rooms/room_grass_hills.tscn"
const PART_WATER_TOWER := "res://levels/backrooms/level_94/parts/vintage_water_tower.tscn"
const PART_SIREN_POLE := "res://levels/backrooms/level_94/parts/siren_pole.tscn"
const MATERIALS_SCRIPT_PATH := "res://levels/backrooms/level_94/parts/level94_materials.gd"

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(0, -1), # North (-Z)
	Vector2i(1, 0),  # East  (+X)
	Vector2i(0, 1),  # South (+Z)
	Vector2i(-1, 0), # West  (-X)
]

const STUCCO_TINTS: Array[Color] = [
	Color(0.945, 0.895, 0.785, 1.0), # Warm cream
	Color(0.84, 0.90, 0.86, 1.0),    # Pastel mint
	Color(0.93, 0.84, 0.80, 1.0),    # Dusty blush
	Color(0.86, 0.89, 0.94, 1.0),    # Powder blue
]

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export var seed := 941930:
	set(value):
		if seed == value:
			return
		seed = value
		_schedule_rebuild()

@export_range(2, 12) var patch_count := 5:
	set(value):
		var clamped := clampi(value, 2, 12)
		if patch_count == clamped:
			return
		patch_count = clamped
		_schedule_rebuild()

@export var grid_size := 24.0:
	set(value):
		var clamped := maxf(4.0, value)
		if is_equal_approx(grid_size, clamped):
			return
		grid_size = clamped
		_schedule_rebuild()

@export_tool_button("Rebuild Procedural Hills") var rebuild_action := rebuild

var _rebuild_queued := false
var _last_summary: Dictionary = {}
var _materials_script: GDScript = null
var _fallback_materials: Dictionary = {}


func _ready() -> void:
	if preview_in_editor or not Engine.is_editor_hint():
		rebuild()
	else:
		clear_patches()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_patches()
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
		clear_patches()
		return
	rebuild()


func clear_patches() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_PATCH_META):
			remove_child(child)
			if is_inside_tree() and not Engine.is_editor_hint():
				child.queue_free()
			else:
				child.free()
	_last_summary = {
		"seed": seed,
		"patch_count": clampi(patch_count, 2, 12),
		"grid_size": grid_size,
		"placed_patches": 0,
		"used_room_scene": false,
		"water_towers": 0,
		"siren_poles": 0,
		"cells": [],
		"patch_sources": [],
	}


func get_generated_patches() -> Array[Node3D]:
	var patches: Array[Node3D] = []
	for child in get_children():
		if child is Node3D and child.has_meta(GENERATED_PATCH_META):
			patches.append(child as Node3D)
	return patches


func get_layout_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func rebuild() -> void:
	clear_patches()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var room_packed := _load_packed_scene_safe(ROOM_GRASS_HILLS)
	var tower_packed := _load_packed_scene_safe(PART_WATER_TOWER)
	var siren_packed := _load_packed_scene_safe(PART_SIREN_POLE)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var target_count := clampi(patch_count, 2, 12)
	var cells := _generate_connected_cells(rng, target_count)
	var occupied: Dictionary = {}
	for cell in cells:
		occupied[cell] = true

	var placed_count := 0
	var water_tower_count := 0
	var siren_pole_count := 0
	var patch_sources: Array[String] = []

	for idx in cells.size():
		var cell: Vector2i = cells[idx]
		var patch_root := Node3D.new()
		patch_root.name = "HillPatch_%02d_%d_%d" % [idx, cell.x, cell.y]
		patch_root.position = Vector3(float(cell.x) * grid_size, 0.0, float(cell.y) * grid_size)
		patch_root.set_meta(GENERATED_PATCH_META, true)
		patch_root.set_meta(&"_grid_cell", cell)

		var source_label := "fallback_grass_hill"
		if room_packed != null:
			var room_inst := room_packed.instantiate() as Node3D
			if room_inst != null:
				room_inst.name = "GrassHillsRoom"
				room_inst.rotation.y = float(rng.randi_range(0, 3)) * (PI * 0.5)
				patch_root.add_child(room_inst)
				source_label = ROOM_GRASS_HILLS
			else:
				_populate_fallback_hill_patch(patch_root, rng, cell, idx, occupied)
		else:
			_populate_fallback_hill_patch(patch_root, rng, cell, idx, occupied)

		patch_root.set_meta(&"_patch_source", source_label)

		var landmark_path := _attach_landmark_part(
			patch_root,
			rng,
			idx,
			cells.size(),
			tower_packed,
			siren_packed
		)
		if landmark_path == PART_WATER_TOWER:
			water_tower_count += 1
		elif landmark_path == PART_SIREN_POLE:
			siren_pole_count += 1
		if not landmark_path.is_empty():
			patch_root.set_meta(&"_landmark_part", landmark_path)

		add_child(patch_root)
		placed_count += 1
		patch_sources.append(source_label)

	_last_summary = {
		"seed": seed,
		"patch_count": target_count,
		"grid_size": grid_size,
		"placed_patches": placed_count,
		"used_room_scene": room_packed != null,
		"water_towers": water_tower_count,
		"siren_poles": siren_pole_count,
		"cells": cells.duplicate(),
		"patch_sources": patch_sources,
	}


func _load_packed_scene_safe(path: String) -> PackedScene:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		return res as PackedScene
	return null


func _get_material_safe(method_name: String, fallback_color: Color, roughness: float, arg = null) -> Material:
	if _materials_script == null and ResourceLoader.exists(MATERIALS_SCRIPT_PATH):
		var loaded := ResourceLoader.load(MATERIALS_SCRIPT_PATH)
		if loaded is GDScript:
			_materials_script = loaded as GDScript

	if _materials_script != null:
		var mat_res = _materials_script.call(method_name, arg) if arg != null else _materials_script.call(method_name)
		if mat_res is Material:
			return mat_res as Material

	var cache_key := "%s_%s" % [method_name, fallback_color.to_html(false)]
	if _fallback_materials.has(cache_key):
		return _fallback_materials[cache_key]

	var std := StandardMaterial3D.new()
	std.albedo_color = fallback_color
	std.roughness = roughness
	std.metallic = 0.0
	_fallback_materials[cache_key] = std
	return std


func _generate_connected_cells(rng: RandomNumberGenerator, target_count: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var occupied: Dictionary = {Vector2i.ZERO: true}
	var frontier: Array[Vector2i] = [Vector2i.ZERO]

	var guard := 0
	var max_guard := target_count * 16 + 32
	while cells.size() < target_count and not frontier.is_empty() and guard < max_guard:
		guard += 1
		var pick_idx := frontier.size() - 1 if rng.randf() < 0.65 else rng.randi_range(0, frontier.size() - 1)
		var base: Vector2i = frontier[pick_idx]

		var candidates: Array[Vector2i] = []
		for dir in CARDINAL_DIRS:
			var next_cell := base + dir
			if not occupied.has(next_cell):
				candidates.append(next_cell)

		if candidates.is_empty():
			frontier.remove_at(pick_idx)
			continue

		var chosen: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
		occupied[chosen] = true
		cells.append(chosen)
		frontier.append(chosen)

	return cells


func _attach_landmark_part(
	patch_root: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	total: int,
	tower_packed: PackedScene,
	siren_packed: PackedScene
) -> String:
	var half := grid_size * 0.5
	var margin := clampf(grid_size * 0.28, 3.2, 7.0)
	var offset_x := rng.randf_range(-half + margin, half - margin)
	var offset_z := rng.randf_range(-half + margin, half - margin)
	var yaw := float(rng.randi_range(0, 3)) * (PI * 0.5)

	# Place vintage water towers on focal outer hills and siren poles on alternating outskirts patches.
	var want_tower := idx == 1 or (idx > 2 and idx == total - 1 and total >= 5)
	if want_tower and tower_packed != null:
		var tower_inst := tower_packed.instantiate() as Node3D
		if tower_inst != null:
			tower_inst.name = "VintageWaterTower"
			tower_inst.position = Vector3(offset_x, 0.0, offset_z)
			tower_inst.rotation.y = yaw
			patch_root.add_child(tower_inst)
			return PART_WATER_TOWER

	if siren_packed != null and (idx % 2 == 0 or rng.randf() < 0.45):
		var siren_inst := siren_packed.instantiate() as Node3D
		if siren_inst != null:
			siren_inst.name = "SirenPole"
			siren_inst.position = Vector3(offset_x, 0.0, offset_z)
			siren_inst.rotation.y = yaw
			patch_root.add_child(siren_inst)
			return PART_SIREN_POLE

	return ""


func _populate_fallback_hill_patch(
	patch_root: Node3D,
	rng: RandomNumberGenerator,
	cell: Vector2i,
	idx: int,
	occupied: Dictionary
) -> void:
	var fallback_root := Node3D.new()
	fallback_root.name = "FallbackGrassHillPatch"
	patch_root.add_child(fallback_root)

	var grass_mat: Material = _get_material_safe("grass_hill_bright", Color(0.42, 0.71, 0.29, 1.0), 0.92)
	var road_mat: Material = _get_material_safe("asphalt_vintage", Color(0.30, 0.30, 0.32, 1.0), 0.84)
	var wood_mat: Material = _get_material_safe("wood_miniature_studio", Color(0.52, 0.37, 0.24, 1.0), 0.78)

	# Full-footprint walkable turf base so adjacent grid patches stitch seamlessly without gaps.
	var turf_body := StaticBody3D.new()
	turf_body.name = "TurfGround"
	turf_body.position = Vector3(0.0, -0.25, 0.0)
	turf_body.collision_layer = 1
	turf_body.collision_mask = 0
	var turf_mesh_inst := MeshInstance3D.new()
	turf_mesh_inst.name = "Mesh"
	var turf_box := BoxMesh.new()
	turf_box.size = Vector3(grid_size, 0.5, grid_size)
	turf_mesh_inst.mesh = turf_box
	turf_mesh_inst.material_override = grass_mat
	turf_body.add_child(turf_mesh_inst)
	var turf_col := CollisionShape3D.new()
	turf_col.name = "Shape"
	var turf_shape := BoxShape3D.new()
	turf_shape.size = Vector3(grid_size, 0.5, grid_size)
	turf_col.shape = turf_shape
	turf_body.add_child(turf_col)
	fallback_root.add_child(turf_body)

	# 4-sided terrain skirt base & bottom cap so fallback hill patches have no open edges
	var skirt_root := Node3D.new()
	skirt_root.name = "TerrainSkirtBase"
	var skirt_mat := _get_material_safe("grass_hill_bright", Color(0.32, 0.48, 0.23, 1.0), 0.96)
	var skirt_h := 1.84
	var skirt_y := -0.94
	for s_def in [
		["SkirtNorth", Vector3(grid_size + 0.08, skirt_h, 0.36), Vector3(0.0, skirt_y, -grid_size * 0.5 - 0.02)],
		["SkirtSouth", Vector3(grid_size + 0.08, skirt_h, 0.36), Vector3(0.0, skirt_y, grid_size * 0.5 + 0.02)],
		["SkirtWest", Vector3(0.36, skirt_h, grid_size + 0.08), Vector3(-grid_size * 0.5 - 0.02, skirt_y, 0.0)],
		["SkirtEast", Vector3(0.36, skirt_h, grid_size + 0.08), Vector3(grid_size * 0.5 + 0.02, skirt_y, 0.0)],
		["SkirtBottomCap", Vector3(grid_size + 0.08, 0.30, grid_size + 0.08), Vector3(0.0, -1.86, 0.0)],
	]:
		var smi := MeshInstance3D.new()
		smi.name = s_def[0]
		var sbm := BoxMesh.new()
		sbm.size = s_def[1]
		smi.mesh = sbm
		smi.material_override = skirt_mat
		smi.position = s_def[2]
		skirt_root.add_child(smi)
	fallback_root.add_child(skirt_root)

	# Rolling stop-motion clay-like grass mounds constrained inside the patch footprint.
	var half := grid_size * 0.5
	var mound_count := rng.randi_range(2, 4)
	for m_idx in mound_count:
		var radius := rng.randf_range(grid_size * 0.14, grid_size * 0.24)
		var height := rng.randf_range(1.1, 2.8)
		var limit := maxf(0.5, half - radius - 0.6)
		var mx := rng.randf_range(-limit, limit)
		var mz := rng.randf_range(-limit, limit)

		var mound := MeshInstance3D.new()
		mound.name = "GrassMound_%d" % m_idx
		var sphere := SphereMesh.new()
		sphere.radius = radius
		sphere.height = radius * 2.0
		sphere.radial_segments = 20
		sphere.rings = 10
		mound.mesh = sphere
		mound.material_override = grass_mat
		mound.scale = Vector3(1.0, height / maxf(0.1, radius), rng.randf_range(0.85, 1.15))
		mound.position = Vector3(mx, -height * 0.32, mz)
		fallback_root.add_child(mound)

	# Town-outskirts vintage asphalt lane segments toward connected neighbor cells.
	var road_w := clampf(grid_size * 0.16, 2.8, 4.4)
	for dir in CARDINAL_DIRS:
		if not occupied.has(cell + dir):
			continue
		var seg := MeshInstance3D.new()
		seg.name = "OutskirtsLane_%d_%d" % [dir.x, dir.y]
		var bm := BoxMesh.new()
		if dir.x != 0:
			bm.size = Vector3(half, 0.06, road_w)
		else:
			bm.size = Vector3(road_w, 0.06, half)
		seg.mesh = bm
		seg.material_override = road_mat
		seg.position = Vector3(float(dir.x) * (half * 0.5), 0.02, float(dir.y) * (half * 0.5))
		fallback_root.add_child(seg)

	# Occasional 1930s miniature pastel stucco cottage on outskirts patches.
	if idx > 0 and idx % 2 == 1:
		var cottage := Node3D.new()
		cottage.name = "OutskirtsCottage"
		var corner_sign_x := -1.0 if (idx % 4 == 1) else 1.0
		var corner_sign_z := -1.0 if (rng.randi_range(0, 1) == 0) else 1.0
		var offset := half * 0.46
		cottage.position = Vector3(corner_sign_x * offset, 0.0, corner_sign_z * offset)
		cottage.rotation.y = float(rng.randi_range(0, 3)) * (PI * 0.5)

		var tint: Color = STUCCO_TINTS[idx % STUCCO_TINTS.size()]
		var stucco_mat: Material = _get_material_safe("stucco_1930s_pastel", tint, 0.88, tint)

		var wall_body := StaticBody3D.new()
		wall_body.name = "CottageHull"
		wall_body.position = Vector3(0.0, 1.65, 0.0)
		wall_body.collision_layer = 1
		wall_body.collision_mask = 0
		var wall_mi := MeshInstance3D.new()
		var wall_bm := BoxMesh.new()
		wall_bm.size = Vector3(4.2, 3.3, 3.6)
		wall_mi.mesh = wall_bm
		wall_mi.material_override = stucco_mat
		wall_body.add_child(wall_mi)
		var wall_cs := CollisionShape3D.new()
		var wall_bs := BoxShape3D.new()
		wall_bs.size = Vector3(4.2, 3.3, 3.6)
		wall_cs.shape = wall_bs
		wall_body.add_child(wall_cs)
		cottage.add_child(wall_body)

		var roof := MeshInstance3D.new()
		roof.name = "GableRoof"
		var prism := PrismMesh.new()
		prism.size = Vector3(4.6, 1.5, 4.0)
		roof.mesh = prism
		roof.material_override = wood_mat
		roof.position = Vector3(0.0, 4.05, 0.0)
		cottage.add_child(roof)

		fallback_root.add_child(cottage)
