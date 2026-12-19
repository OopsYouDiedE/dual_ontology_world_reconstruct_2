class_name WorldContainer
extends Node
## Attachable world storage container node for crates (箱子) and drawers (抽屉).
## Features:
##   - Shared 2D grid core (InventoryContainer) with model presets & custom grid sizes
##   - Progressive search state (unsearched -> searching -> searched) + fast-search noise hook
##   - Non-blocking 3D lid/drawer open/close tween sync (leaves looted drawers slightly ajar)
##   - Proximity hysteresis auto-close (open <= 2.0m, auto-close > 2.6m)
##   - Dirty-state persistence with InventoryPersistence across zones & days

const _InventoryContainer := preload("res://framework/inventory/InventoryContainer.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")
const _Persistence := preload("res://framework/inventory/InventoryPersistence.gd")

enum SearchState {
	UNSEARCHED = 0,
	SEARCHING = 1,
	SEARCHED = 2,
}

signal contents_changed()
signal container_opened(container: _InventoryContainer)
signal container_closed(container: _InventoryContainer)
signal search_progress_changed(progress: float, state: SearchState)
signal noise_emitted(loudness: float, world_pos: Vector3)

@export var zone_id: String = "zone_default"
@export var container_id: StringName = &"world_container"
@export_enum("crate", "drawer") var container_kind_name: String = "crate"
@export var model_id: String = "crate_medium"
@export var display_name: String = ""
@export var custom_grid_size: Vector2i = Vector2i.ZERO
@export var require_search: bool = false
@export var search_duration: float = 1.2
@export var open_radius: float = 2.0
@export var close_radius: float = 2.6

# Optional 3D moving lid/drawer target for non-blocking animation sync
@export var animated_part_path: NodePath
@export var open_position_offset: Vector3 = Vector3.ZERO
@export var open_rotation_degrees_offset: Vector3 = Vector3(-68.0, 0.0, 0.0)
@export var ajar_ratio: float = 0.22
@export var open_anim_duration: float = 0.30

var _storage: _InventoryContainer = null
var _bound_inventory: _SlotInventory = null
var _is_open: bool = false
var _is_dirty: bool = false
var _search_state: SearchState = SearchState.SEARCHED
var _search_progress: float = 1.0
var _persistence: _Persistence = null
var _anim_target: Node3D = null
var _closed_pos: Vector3 = Vector3.ZERO
var _closed_rot: Vector3 = Vector3.ZERO
var _anim_tween: Tween = null


func _ready() -> void:
	_ensure_storage()
	if require_search and _search_state == SearchState.SEARCHED and not _is_dirty:
		_search_state = SearchState.UNSEARCHED
		_search_progress = 0.0
	if not animated_part_path.is_empty():
		var node := get_node_or_null(animated_part_path)
		if node is Node3D:
			bind_animated_part(node as Node3D)


func bind_animated_part(part: Node3D) -> void:
	_anim_target = part
	if _anim_target != null:
		_closed_pos = _anim_target.position
		_closed_rot = _anim_target.rotation_degrees


func bind_persistence(store: _Persistence) -> void:
	_persistence = store
	_ensure_storage()
	if _persistence != null and _persistence.has_container_state(zone_id, String(container_id)):
		apply_saved_state(_persistence.get_container_state(zone_id, String(container_id)))


func get_container() -> _InventoryContainer:
	_ensure_storage()
	return _storage


func configure(
	p_container_id: StringName,
	p_kind: StringName = _InventoryContainer.KIND_CRATE,
	p_model_id: String = "crate_medium",
	p_display_name: String = "",
	p_custom_grid_size: Vector2i = Vector2i.ZERO
) -> _InventoryContainer:
	container_id = p_container_id
	container_kind_name = "drawer" if p_kind == _InventoryContainer.KIND_DRAWER else "crate"
	model_id = p_model_id
	display_name = p_display_name
	custom_grid_size = p_custom_grid_size
	_storage = null
	_ensure_storage()
	return _storage


func add_item(item: Dictionary) -> String:
	_ensure_storage()
	var uid := _storage.add_item(item)
	if not uid.is_empty():
		_mark_dirty()
		contents_changed.emit()
	return uid


func place_at(item: Dictionary, pos: Vector2i, rotated: bool = false) -> String:
	_ensure_storage()
	var uid := _storage.place_at(item, pos, rotated)
	if not uid.is_empty():
		_mark_dirty()
		contents_changed.emit()
	return uid


func remove_item_by_uid(uid: String) -> Dictionary:
	_ensure_storage()
	var removed := _storage.remove_item_by_uid(uid)
	if not removed.is_empty():
		_mark_dirty()
		contents_changed.emit()
	return removed


func advance_search(delta: float, fast_search: bool = false) -> bool:
	if _search_state == SearchState.SEARCHED:
		return true
	_search_state = SearchState.SEARCHING
	var speed := 1.85 if fast_search else 1.0
	_search_progress = clampf(_search_progress + (delta * speed) / maxf(search_duration, 0.1), 0.0, 1.0)
	if fast_search:
		noise_emitted.emit(0.85, _get_world_position())
	if _search_progress >= 1.0:
		_search_state = SearchState.SEARCHED
		_mark_dirty()
	search_progress_changed.emit(_search_progress, _search_state)
	return _search_state == SearchState.SEARCHED


func get_search_state() -> SearchState:
	return _search_state


func get_prompt_status_tag() -> String:
	_ensure_storage()
	if _search_state == SearchState.UNSEARCHED:
		return "未搜查"
	if _storage.is_empty():
		return "空"
	return "已搜查 (%d件)" % _storage.get_item_count()


func _exit_tree() -> void:
	if _bound_inventory != null and is_instance_valid(_bound_inventory):
		if _bound_inventory.world_container_closed.is_connected(_on_inventory_world_container_closed):
			_bound_inventory.world_container_closed.disconnect(_on_inventory_world_container_closed)
		if _bound_inventory.has_signal(&"world_container_modified") and _bound_inventory.world_container_modified.is_connected(_on_inventory_world_container_modified):
			_bound_inventory.world_container_modified.disconnect(_on_inventory_world_container_modified)
	_bound_inventory = null
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = null
	_anim_target = null


func open_for_inventory(player_inventory: _SlotInventory) -> void:
	_ensure_storage()
	if _bound_inventory != null and is_instance_valid(_bound_inventory) and _bound_inventory != player_inventory:
		if _bound_inventory.world_container_closed.is_connected(_on_inventory_world_container_closed):
			_bound_inventory.world_container_closed.disconnect(_on_inventory_world_container_closed)
		if _bound_inventory.has_signal(&"world_container_modified") and _bound_inventory.world_container_modified.is_connected(_on_inventory_world_container_modified):
			_bound_inventory.world_container_modified.disconnect(_on_inventory_world_container_modified)
	_bound_inventory = player_inventory
	if _bound_inventory != null and is_instance_valid(_bound_inventory):
		if not _bound_inventory.world_container_closed.is_connected(_on_inventory_world_container_closed):
			_bound_inventory.world_container_closed.connect(_on_inventory_world_container_closed)
		if _bound_inventory.has_signal(&"world_container_modified") and not _bound_inventory.world_container_modified.is_connected(_on_inventory_world_container_modified):
			_bound_inventory.world_container_modified.connect(_on_inventory_world_container_modified)
	_is_open = true
	_animate_open_ratio(1.0)
	noise_emitted.emit(0.35, _get_world_position())
	if player_inventory != null and is_instance_valid(player_inventory):
		player_inventory.open_world_container(_storage)
	container_opened.emit(_storage)


func close_for_inventory(player_inventory: _SlotInventory) -> void:
	_ensure_storage()
	var was_open := _is_open
	_is_open = false
	var rest_ratio := ajar_ratio if (_is_dirty and _search_state == SearchState.SEARCHED) else 0.0
	_animate_open_ratio(rest_ratio)
	if player_inventory != null and is_instance_valid(player_inventory):
		if player_inventory.get_active_world_container() == _storage:
			player_inventory.close_world_container()
	if was_open:
		container_closed.emit(_storage)


func _on_inventory_world_container_closed(closed_container: _InventoryContainer) -> void:
	if closed_container != _storage or not _is_open:
		return
	_is_open = false
	var rest_ratio := ajar_ratio if (_is_dirty and _search_state == SearchState.SEARCHED) else 0.0
	_animate_open_ratio(rest_ratio)
	container_closed.emit(_storage)


func notify_storage_modified() -> void:
	_ensure_storage()
	_mark_dirty()
	contents_changed.emit()


func _on_inventory_world_container_modified(modified_container: _InventoryContainer) -> void:
	if modified_container != _storage:
		return
	notify_storage_modified()


func check_proximity(player_pos: Vector3, player_inventory: _SlotInventory) -> bool:
	if not _is_open:
		return false
	var dist := player_pos.distance_to(_get_world_position())
	if dist > close_radius:
		close_for_inventory(player_inventory)
		return true
	return false


func is_open() -> bool:
	return _is_open


func is_dirty() -> bool:
	return _is_dirty


func transfer_to_inventory(
	uid: String,
	player_inventory: _SlotInventory,
	target_container_id: StringName = &"",
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> String:
	_ensure_storage()
	if player_inventory == null or not is_instance_valid(player_inventory):
		return ""
	var new_uid := player_inventory.transfer_from_world_container(
		_storage,
		uid,
		target_container_id,
		target_pos,
		rotated
	)
	if not new_uid.is_empty():
		_mark_dirty()
		contents_changed.emit()
	return new_uid


func transfer_from_inventory(
	player_inventory: _SlotInventory,
	from_container_id: StringName,
	uid: String,
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> String:
	_ensure_storage()
	if player_inventory == null or not is_instance_valid(player_inventory):
		return ""
	var new_uid := player_inventory.transfer_to_world_container(
		from_container_id,
		uid,
		_storage,
		target_pos,
		rotated
	)
	if not new_uid.is_empty():
		_mark_dirty()
		contents_changed.emit()
	return new_uid


func serialize_dirty_state() -> Dictionary:
	_ensure_storage()
	return {
		"search_state": int(_search_state),
		"storage": _storage.serialize_sparse(),
	}


func apply_saved_state(saved: Dictionary) -> void:
	_ensure_storage()
	_is_dirty = true
	_search_state = clampi(int(saved.get("search_state", SearchState.SEARCHED)), SearchState.UNSEARCHED, SearchState.SEARCHED) as SearchState
	_search_progress = 1.0 if _search_state == SearchState.SEARCHED else 0.0
	if saved.has("storage") and saved["storage"] is Dictionary:
		_storage.deserialize_sparse(saved["storage"] as Dictionary)
	contents_changed.emit()


func get_snapshot() -> Dictionary:
	_ensure_storage()
	return _storage.to_snapshot()


func _mark_dirty() -> void:
	_is_dirty = true
	if _persistence != null:
		_persistence.mark_container_dirty(zone_id, String(container_id), serialize_dirty_state())


func _animate_open_ratio(target_ratio: float) -> void:
	if _anim_target == null or not is_instance_valid(_anim_target) or not is_inside_tree():
		return
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	var dest_pos := _closed_pos + open_position_offset * target_ratio
	var dest_rot := _closed_rot + open_rotation_degrees_offset * target_ratio
	_anim_tween = create_tween()
	_anim_tween.set_parallel(true)
	_anim_tween.set_trans(Tween.TRANS_CUBIC)
	_anim_tween.set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_anim_target, "position", dest_pos, open_anim_duration)
	_anim_tween.tween_property(_anim_target, "rotation_degrees", dest_rot, open_anim_duration)


func _get_world_position() -> Vector3:
	var parent := get_parent()
	if parent is Node3D:
		return (parent as Node3D).global_position
	return Vector3.ZERO


func _ensure_storage() -> void:
	if _storage != null:
		return
	var fallback_name: String = String(name) if not name.is_empty() else "world_container"
	var resolved_id: StringName = container_id if container_id != &"" else StringName(fallback_name)
	if container_kind_name == "drawer":
		_storage = _InventoryContainer.create_drawer(resolved_id, model_id, display_name, custom_grid_size)
	else:
		_storage = _InventoryContainer.create_crate(resolved_id, model_id, display_name, custom_grid_size)
