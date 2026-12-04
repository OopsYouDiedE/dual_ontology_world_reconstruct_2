@tool
class_name Level37ProceduralPools3D
extends Node3D
## Editor-live & runtime deterministic multi-room procedural pool wing assembler for Backrooms Level 37 (Sublimity).
## Performs a fixed-seed non-overlapping random walk on a 14m orthogonal grid and instantiates
## modular poolroom scenes with doorway-aligned rotations.

const GENERATED_ROOM_META: StringName = &"_level37_procedural_room"

const ROOM_WATER_TUNNELS := "res://levels/backrooms/level_37/rooms/room_water_tunnels.tscn"
const ROOM_DEAD_END_STAIRS := "res://levels/backrooms/level_37/rooms/room_dead_end_stairs.tscn"
const ROOM_DARK_HALLS := "res://levels/backrooms/level_37/rooms/room_dark_halls.tscn"
const ROOM_SKYLIGHT_PLUNGE := "res://levels/backrooms/level_37/rooms/room_skylight_plunge.tscn"

const ROOM_SCENE_PATHS: Array[String] = [
	ROOM_WATER_TUNNELS,
	ROOM_DEAD_END_STAIRS,
	ROOM_DARK_HALLS,
	ROOM_SKYLIGHT_PLUNGE,
]

const FOUR_WAY_ROOM_PATHS: Array[String] = [
	ROOM_WATER_TUNNELS,
	ROOM_DARK_HALLS,
]

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(0, -1), # North (-Z)
	Vector2i(1, 0),  # East  (+X)
	Vector2i(0, 1),  # South (+Z)
	Vector2i(-1, 0), # West  (-X)
]

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export var seed := 37037:
	set(value):
		if seed == value:
			return
		seed = value
		_schedule_rebuild()

@export_range(2, 16) var room_count := 6:
	set(value):
		var clamped := clampi(value, 2, 16)
		if room_count == clamped:
			return
		room_count = clamped
		_schedule_rebuild()

@export var grid_size := 14.0:
	set(value):
		var clamped := maxf(1.0, value)
		if is_equal_approx(grid_size, clamped):
			return
		grid_size = clamped
		_schedule_rebuild()

@export_tool_button("Rebuild Procedural Pool Wing") var rebuild_action := rebuild

var _rebuild_queued := false
var _last_summary: Dictionary = {}


func _ready() -> void:
	if preview_in_editor or not Engine.is_editor_hint():
		rebuild()
	else:
		clear_rooms()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_rooms()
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
		clear_rooms()
		return
	rebuild()


func clear_rooms() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_ROOM_META):
			remove_child(child)
			if is_inside_tree() and not Engine.is_editor_hint():
				child.queue_free()
			else:
				child.free()
	_last_summary = {
		"seed": seed,
		"room_count": room_count,
		"grid_size": grid_size,
		"placed_rooms": 0,
		"cells": [],
		"room_scenes": [],
	}


func get_generated_rooms() -> Array[Node3D]:
	var rooms: Array[Node3D] = []
	for child in get_children():
		if child is Node3D and child.has_meta(GENERATED_ROOM_META):
			rooms.append(child as Node3D)
	return rooms


func get_layout_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func rebuild() -> void:
	clear_rooms()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var packed_by_path: Dictionary = {}
	var valid_paths: Array[String] = []
	var valid_four_way_paths: Array[String] = []

	for path in ROOM_SCENE_PATHS:
		var res := ResourceLoader.load(path)
		if res is PackedScene:
			packed_by_path[path] = res
			valid_paths.append(path)
			if FOUR_WAY_ROOM_PATHS.has(path):
				valid_four_way_paths.append(path)

	if valid_paths.is_empty():
		push_warning("Level37ProceduralPools3D: No valid modular room scenes could be loaded.")
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var target_count := clampi(room_count, 2, 16)
	var cells := _generate_connected_cells(rng, target_count)
	var occupied: Dictionary = {}
	for cell in cells:
		occupied[cell] = true

	var placed_scenes: Array[String] = []
	var placed_count := 0

	for idx in cells.size():
		var cell: Vector2i = cells[idx]
		var has_x_neighbor := occupied.has(cell + Vector2i(1, 0)) or occupied.has(cell + Vector2i(-1, 0))
		var has_z_neighbor := occupied.has(cell + Vector2i(0, 1)) or occupied.has(cell + Vector2i(0, -1))

		var chosen_path := _choose_room_path(
			rng,
			has_x_neighbor and has_z_neighbor,
			valid_paths,
			valid_four_way_paths
		)
		var packed: PackedScene = packed_by_path[chosen_path]
		var room_instance := packed.instantiate() as Node3D
		if room_instance == null:
			continue

		room_instance.name = "PoolRoom_%02d_%d_%d" % [idx, cell.x, cell.y]
		room_instance.position = Vector3(float(cell.x) * grid_size, 0.0, float(cell.y) * grid_size)
		room_instance.rotation.y = _choose_room_yaw(rng, chosen_path, has_x_neighbor, has_z_neighbor)
		room_instance.set_meta(GENERATED_ROOM_META, true)
		room_instance.set_meta(&"_grid_cell", cell)
		room_instance.set_meta(&"_room_scene_path", chosen_path)
		add_child(room_instance)

		placed_count += 1
		placed_scenes.append(chosen_path)

	_last_summary = {
		"seed": seed,
		"room_count": target_count,
		"grid_size": grid_size,
		"placed_rooms": placed_count,
		"cells": cells.duplicate(),
		"room_scenes": placed_scenes,
	}


func _generate_connected_cells(rng: RandomNumberGenerator, target_count: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var occupied: Dictionary = {Vector2i.ZERO: true}
	var frontier: Array[Vector2i] = [Vector2i.ZERO]

	var guard := 0
	var max_guard := target_count * 16 + 32
	while cells.size() < target_count and not frontier.is_empty() and guard < max_guard:
		guard += 1
		var pick_idx := frontier.size() - 1 if rng.randf() < 0.70 else rng.randi_range(0, frontier.size() - 1)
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


func _choose_room_path(
	rng: RandomNumberGenerator,
	needs_corner_or_junction: bool,
	valid_paths: Array[String],
	valid_four_way_paths: Array[String]
) -> String:
	if needs_corner_or_junction and not valid_four_way_paths.is_empty():
		return valid_four_way_paths[rng.randi_range(0, valid_four_way_paths.size() - 1)]
	return valid_paths[rng.randi_range(0, valid_paths.size() - 1)]


func _choose_room_yaw(
	rng: RandomNumberGenerator,
	room_path: String,
	has_x_neighbor: bool,
	has_z_neighbor: bool
) -> float:
	if FOUR_WAY_ROOM_PATHS.has(room_path):
		return float(rng.randi_range(0, 3)) * (PI * 0.5)
	# 2-way N/S rooms (dead_end_stairs, skylight_plunge) have openings on North (-Z) and South (+Z).
	if has_x_neighbor and not has_z_neighbor:
		return (PI * 0.5) if rng.randi_range(0, 1) == 0 else (-PI * 0.5)
	return 0.0 if rng.randi_range(0, 1) == 0 else PI
