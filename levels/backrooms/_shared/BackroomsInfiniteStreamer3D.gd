@tool
class_name BackroomsInfiniteStreamer3D
extends Node3D
## Universal @tool + runtime infinite chunk streamer for Backrooms levels.
##
## Supports 2D orthogonal grid streaming (MODE_GRID_2D: Level 0 / 37 / 37.1 / 1.5 / 94)
## and 1D corridor-axis streaming (MODE_CORRIDOR_1D: Level 1.1).
## Tracks the Visitor / Player node every frame in both the Godot Editor and runtime,
## incrementally spawning newly entered chunks and recycling distant chunks only when
## the tracked player crosses into a new grid cell or when parameters change.
## Any grid cell whose center falls inside `exclude_core_aabb` is automatically skipped
## so handcrafted hero/core rooms are never overlapped.

enum StreamMode {
	MODE_GRID_2D = 0,
	MODE_CORRIDOR_1D = 1,
}

const CONTAINER_NAME := "_StreamedChunks"
const _SENTINEL_CELL := Vector2i(2147483647, 2147483647)

@export var enabled: bool = true:
	set(v):
		if enabled == v:
			return
		enabled = v
		_mark_dirty()

@export var preview_in_editor: bool = true:
	set(v):
		if preview_in_editor == v:
			return
		preview_in_editor = v
		_mark_dirty()

@export_enum("Grid 2D:0", "Corridor 1D:1") var stream_mode: int = StreamMode.MODE_GRID_2D:
	set(v):
		if stream_mode == v:
			return
		stream_mode = v
		_mark_dirty(true)

@export var cell_size: Vector2 = Vector2(14.0, 14.0):
	set(v):
		var clamped := Vector2(maxf(2.0, v.x), maxf(2.0, v.y))
		if cell_size.is_equal_approx(clamped):
			return
		cell_size = clamped
		_mark_dirty(true)

@export_range(0, 6, 1) var active_radius_cells: int = 1:
	set(v):
		var clamped := clampi(v, 0, 6)
		if active_radius_cells == clamped:
			return
		active_radius_cells = clamped
		_mark_dirty()

@export var seed_value: int = 1000:
	set(v):
		if seed_value == v:
			return
		seed_value = v
		_mark_dirty(true)

@export var target_player_path: NodePath = NodePath(""):
	set(v):
		if target_player_path == v:
			return
		target_player_path = v
		_cached_player = null
		_mark_dirty()

@export var exclude_core_aabb: AABB = AABB():
	set(v):
		if exclude_core_aabb.is_equal_approx(v):
			return
		exclude_core_aabb = v
		_mark_dirty(true)

@export var chunk_scene_paths: PackedStringArray = PackedStringArray():
	set(v):
		chunk_scene_paths = v
		_scene_cache.clear()
		_mark_dirty(true)

@export var allow_90_deg_rotation: bool = true:
	set(v):
		if allow_90_deg_rotation == v:
			return
		allow_90_deg_rotation = v
		_mark_dirty(true)

@export_tool_button("Force Refresh Around Player") var refresh_action := force_refresh

var _chunks_root: Node3D = null
var _active_chunks: Dictionary = {} # Vector2i -> Node3D
var _scene_cache: Dictionary = {}   # String -> PackedScene
var _cached_player: Node3D = null
var _last_player_cell: Vector2i = _SENTINEL_CELL
var _dirty: bool = true
var _needs_full_rebuild: bool = false


func _ready() -> void:
	set_process(true)
	_ensure_container()
	update_streaming(true)


func _exit_tree() -> void:
	_clear_all_chunks()


func _process(_delta: float) -> void:
	if not _should_stream():
		if not _active_chunks.is_empty():
			_clear_all_chunks()
			_last_player_cell = _SENTINEL_CELL
		return
	update_streaming(false)


## Forces a complete teardown and regeneration of all active chunks around the player.
func force_refresh() -> void:
	if not is_inside_tree():
		_needs_full_rebuild = true
		_dirty = true
		return
	_clear_all_chunks()
	_last_player_cell = _SENTINEL_CELL
	_needs_full_rebuild = false
	_dirty = true
	update_streaming(true)


## Checks the tracked player's current cell and incrementally updates chunks when needed.
## Returns true if any chunks were added or removed.
func update_streaming(force: bool = false) -> bool:
	if not is_inside_tree():
		return false
	if not _should_stream():
		if not _active_chunks.is_empty():
			_clear_all_chunks()
			_last_player_cell = _SENTINEL_CELL
			return true
		return false

	_ensure_container()

	if _needs_full_rebuild:
		_clear_all_chunks()
		_last_player_cell = _SENTINEL_CELL
		_needs_full_rebuild = false

	var player := resolve_target_player()
	var local_pos := Vector3.ZERO
	if player != null and is_instance_valid(player):
		local_pos = to_local(player.global_position)

	var current_cell := _local_pos_to_cell(local_pos)
	if not force and not _dirty and current_cell == _last_player_cell:
		return false

	_dirty = false
	_last_player_cell = current_cell
	return _sync_chunks_around(current_cell)


## Resolves the tracked Visitor / Player node (explicit path first, then sibling/scene auto-discovery).
func resolve_target_player() -> Node3D:
	if _cached_player != null and is_instance_valid(_cached_player) and _cached_player.is_inside_tree():
		return _cached_player

	_cached_player = null
	if not target_player_path.is_empty():
		var explicit := get_node_or_null(target_player_path)
		if explicit is Node3D:
			_cached_player = explicit
			return _cached_player

	var parent_node := get_parent()
	if parent_node != null:
		for candidate_name in ["Visitor", "Player"]:
			var named := parent_node.get_node_or_null(candidate_name)
			if named is Node3D:
				_cached_player = named
				return _cached_player
		for child in parent_node.get_children():
			if child is CharacterBody3D:
				_cached_player = child
				return _cached_player

	var root := get_tree().current_scene if get_tree() != null else null
	if root != null and root != parent_node:
		for candidate_name in ["Visitor", "Player"]:
			var found := root.find_child(candidate_name, true, false)
			if found is Node3D:
				_cached_player = found
				return _cached_player

	return null


func get_active_chunk_count() -> int:
	return _active_chunks.size()


func get_active_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for key in _active_chunks.keys():
		if key is Vector2i:
			cells.append(key)
	return cells


func get_current_player_cell() -> Vector2i:
	var player := resolve_target_player()
	var local_pos := to_local(player.global_position) if (player != null and is_instance_valid(player)) else Vector3.ZERO
	return _local_pos_to_cell(local_pos)


func _should_stream() -> bool:
	if not enabled:
		return false
	if Engine.is_editor_hint() and not preview_in_editor:
		return false
	return true


func _mark_dirty(full_rebuild: bool = false) -> void:
	_dirty = true
	if full_rebuild:
		_needs_full_rebuild = true
	if is_inside_tree():
		call_deferred(&"update_streaming", true)


func _ensure_container() -> void:
	if _chunks_root != null and is_instance_valid(_chunks_root):
		return
	var existing := get_node_or_null(CONTAINER_NAME)
	if existing is Node3D:
		_chunks_root = existing
		_chunks_root.set_meta(&"_structure_generated", true)
		return
	_chunks_root = Node3D.new()
	_chunks_root.name = CONTAINER_NAME
	_chunks_root.set_meta(&"_structure_generated", true)
	add_child(_chunks_root)


func _local_pos_to_cell(local_pos: Vector3) -> Vector2i:
	var sx := maxf(2.0, cell_size.x)
	var sz := maxf(2.0, cell_size.y)
	var gz := int(round(local_pos.z / sz))
	if stream_mode == StreamMode.MODE_CORRIDOR_1D:
		return Vector2i(0, gz)
	var gx := int(round(local_pos.x / sx))
	return Vector2i(gx, gz)


func _cell_to_local_position(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) * cell_size.x, 0.0, float(cell.y) * cell_size.y)


func _is_cell_excluded(cell: Vector2i) -> bool:
	if exclude_core_aabb.size.is_zero_approx():
		return false
	var center := _cell_to_local_position(cell)
	var probe := Vector3(center.x, exclude_core_aabb.position.y + exclude_core_aabb.size.y * 0.5, center.z)
	return exclude_core_aabb.has_point(probe)


func _sync_chunks_around(center_cell: Vector2i) -> bool:
	var valid_paths := _get_valid_scene_paths()
	if valid_paths.is_empty():
		if not _active_chunks.is_empty():
			_clear_all_chunks()
			return true
		return false

	var desired: Dictionary = {}
	var r := clampi(active_radius_cells, 0, 6)
	if stream_mode == StreamMode.MODE_CORRIDOR_1D:
		for dz in range(-r, r + 1):
			var cell := Vector2i(0, center_cell.y + dz)
			if not _is_cell_excluded(cell):
				desired[cell] = true
	else:
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var cell := Vector2i(center_cell.x + dx, center_cell.y + dz)
				if not _is_cell_excluded(cell):
					desired[cell] = true

	var changed := false

	# Recycle / free chunks that left the active radius
	var to_remove: Array[Vector2i] = []
	for cell_key in _active_chunks.keys():
		if not desired.has(cell_key):
			to_remove.append(cell_key)
	for cell_key in to_remove:
		var chunk: Node = _active_chunks[cell_key]
		_active_chunks.erase(cell_key)
		if chunk != null and is_instance_valid(chunk):
			if chunk.get_parent() != null:
				chunk.get_parent().remove_child(chunk)
			chunk.queue_free()
		changed = true

	# Incrementally spawn newly entered chunks
	for cell_key in desired.keys():
		if _active_chunks.has(cell_key):
			continue
		var spawned := _spawn_chunk(cell_key, valid_paths)
		if spawned != null:
			_active_chunks[cell_key] = spawned
			changed = true

	return changed


func _spawn_chunk(cell: Vector2i, valid_paths: PackedStringArray) -> Node3D:
	var h := _spatial_hash(seed_value, cell.x, cell.y)
	var scene_path := valid_paths[h % valid_paths.size()]
	var packed := _load_packed_scene(scene_path)
	if packed == null:
		return null

	var inst := packed.instantiate()
	var chunk_node: Node3D
	if inst is Node3D:
		chunk_node = inst
	else:
		chunk_node = Node3D.new()
		chunk_node.add_child(inst)

	chunk_node.name = "Chunk_%d_%d" % [cell.x, cell.y]
	chunk_node.position = _cell_to_local_position(cell)
	if allow_90_deg_rotation and stream_mode == StreamMode.MODE_GRID_2D:
		var rot_steps := (h >> 8) & 3
		chunk_node.rotation.y = float(rot_steps) * (PI * 0.5)
	chunk_node.set_meta(&"_streamed_cell", cell)
	chunk_node.set_meta(&"_structure_generated", true)
	_chunks_root.add_child(chunk_node)
	return chunk_node


func _get_valid_scene_paths() -> PackedStringArray:
	var out := PackedStringArray()
	for p in chunk_scene_paths:
		var trimmed := p.strip_edges()
		if not trimmed.is_empty():
			out.append(trimmed)
	return out


func _load_packed_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	if not ResourceLoader.exists(path):
		push_warning("BackroomsInfiniteStreamer3D: chunk scene not found: %s" % path)
		return null
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		_scene_cache[path] = res
		return res
	return null


func _clear_all_chunks() -> void:
	for cell_key in _active_chunks.keys():
		var chunk: Node = _active_chunks[cell_key]
		if chunk != null and is_instance_valid(chunk):
			if chunk.get_parent() != null:
				chunk.get_parent().remove_child(chunk)
			chunk.queue_free()
	_active_chunks.clear()
	if _chunks_root != null and is_instance_valid(_chunks_root):
		for child in _chunks_root.get_children():
			_chunks_root.remove_child(child)
			child.queue_free()


static func _spatial_hash(seed_val: int, gx: int, gz: int) -> int:
	var h: int = (seed_val * 2654435761) ^ (gx * 2246822519) ^ (gz * 3266489917)
	h = (h ^ (h >> 15)) * 2246822519
	h = (h ^ (h >> 13)) * 3266489917
	h = h ^ (h >> 16)
	return h & 0x7FFFFFFF
