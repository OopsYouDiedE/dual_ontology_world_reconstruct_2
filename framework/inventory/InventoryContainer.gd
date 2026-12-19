class_name InventoryContainer
extends RefCounted
## Unified spatial/slot storage container with:
##   - 64-bit bitmask occupancy for O(1) collision checks (grids <= 63 cells)
##   - Two-stage zero-failure auto-sort (MaxRects-BSSF + bounded 64-bit bitmask DFS fallback)
##   - Pin (exempt from sort) and Lock (exempt from transfer/drop/swap) protections
##   - Single-overlap 1-for-1 hot-swap (Dredge pattern)
##   - Anti-nesting enforcement (max_container_depth = 1; blocks non-folded containers inside grids)
##   - Sparse JSON-safe serialization for persistent world containers & player inventories

const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")

enum StorageMode {
	MODE_GRID = 0,
	MODE_FIXED_SLOTS = 1,
}

const KIND_HAND: StringName = &"hand"
const KIND_POCKET: StringName = &"pocket"
const KIND_STRAP: StringName = &"strap"
const KIND_BAG: StringName = &"bag"
const KIND_CRATE: StringName = &"crate"
const KIND_DRAWER: StringName = &"drawer"

const HAND_MAX_ITEM_SIZE: Vector2i = Vector2i(2, 3)
const POCKET_GRID_SIZE: Vector2i = Vector2i(2, 1) # 1x2 spatial grid, unlimited item count
const STRAP_DEFAULT_SLOTS: int = 3
const STRAP_MAX_ITEM_SIZE: Vector2i = Vector2i(1, 3)
const MAX_BITMASK_CELLS: int = 62
const DFS_NODE_BUDGET: int = 1500

const MODEL_PRESETS: Dictionary = {
	# Backpacks / Bags
	"pouch_small": {"kind": KIND_BAG, "name": "小布袋", "grid_size": Vector2i(2, 2)},
	"satchel": {"kind": KIND_BAG, "name": "斜挎包", "grid_size": Vector2i(3, 2)},
	"detective_satchel": {"kind": KIND_BAG, "name": "侦探挎包", "grid_size": Vector2i(4, 2)},
	"detective_bag": {"kind": KIND_BAG, "name": "皮革公文包", "grid_size": Vector2i(3, 3)},
	"messenger_bag": {"kind": KIND_BAG, "name": "邮差包", "grid_size": Vector2i(4, 3)},
	"canvas_backpack": {"kind": KIND_BAG, "name": "帆布双肩包", "grid_size": Vector2i(4, 4)},
	"expedition_pack": {"kind": KIND_BAG, "name": "探险行囊", "grid_size": Vector2i(5, 4)},

	# Straps (挂带机制: 1x3以内物品共3件)
	"utility_strap": {
		"kind": KIND_STRAP,
		"name": "战术挂带",
		"slot_count": STRAP_DEFAULT_SLOTS,
		"max_item_size": STRAP_MAX_ITEM_SIZE,
	},
	"belt_pouch": {
		"kind": KIND_STRAP,
		"name": "侦探挂带",
		"slot_count": STRAP_DEFAULT_SLOTS,
		"max_item_size": STRAP_MAX_ITEM_SIZE,
	},

	# Crates / Chests (箱子)
	"safe_box": {"kind": KIND_CRATE, "name": "铁皮保险箱", "grid_size": Vector2i(3, 2)},
	"crate_small": {"kind": KIND_CRATE, "name": "小木箱", "grid_size": Vector2i(3, 3)},
	"crate_medium": {"kind": KIND_CRATE, "name": "储物箱", "grid_size": Vector2i(4, 4)},
	"crate_large": {"kind": KIND_CRATE, "name": "大行李箱", "grid_size": Vector2i(6, 4)},
	"trunk_steamer": {"kind": KIND_CRATE, "name": "船用大木箱", "grid_size": Vector2i(6, 5)},

	# Drawers (抽屉)
	"drawer_small": {"kind": KIND_DRAWER, "name": "床头小抽屉", "grid_size": Vector2i(2, 2)},
	"drawer_desk": {"kind": KIND_DRAWER, "name": "书桌抽屉", "grid_size": Vector2i(3, 2)},
	"drawer_wide": {"kind": KIND_DRAWER, "name": "宽衣柜抽屉", "grid_size": Vector2i(4, 2)},
	"drawer_deep": {"kind": KIND_DRAWER, "name": "深储物抽屉", "grid_size": Vector2i(4, 3)},
}

var container_id: StringName = &"container"
var container_kind: StringName = KIND_BAG
var model_id: String = ""
var display_name: String = ""
var mode: StorageMode = StorageMode.MODE_GRID
var grid_size: Vector2i = Vector2i(1, 1)
var max_items: int = -1
var max_item_size: Vector2i = Vector2i.ZERO
var source_item: Dictionary = {}

var _placements: Dictionary = {} # uid -> placement dict
var _placement_order: Array[String] = []
var _cell_map: Dictionary = {} # Vector2i -> uid (MODE_GRID)
var _occupancy_mask: int = 0 # 64-bit bitmask mirror when grid_size.x * grid_size.y <= 62
var _slot_uids: Array[String] = [] # slot_index -> uid or "" (MODE_FIXED_SLOTS)
var _uid_counter: int = 0


func _init(
	p_container_id: StringName = &"container",
	p_kind: StringName = KIND_BAG,
	p_mode: StorageMode = StorageMode.MODE_GRID,
	p_grid_size: Vector2i = Vector2i(2, 2),
	p_max_items: int = -1,
	p_max_item_size: Vector2i = Vector2i.ZERO,
	p_display_name: String = "",
	p_model_id: String = ""
) -> void:
	container_id = p_container_id
	container_kind = p_kind
	mode = p_mode
	grid_size = Vector2i(maxi(p_grid_size.x, 1), maxi(p_grid_size.y, 1))
	max_items = p_max_items
	max_item_size = p_max_item_size
	display_name = p_display_name if not p_display_name.is_empty() else String(p_container_id)
	model_id = p_model_id
	_init_storage_structures()


func _init_storage_structures() -> void:
	_placements.clear()
	_placement_order.clear()
	_cell_map.clear()
	_occupancy_mask = 0
	_slot_uids.clear()
	if mode == StorageMode.MODE_FIXED_SLOTS:
		var count := maxi(max_items, 1)
		max_items = count
		for _i in range(count):
			_slot_uids.append("")


static func get_preset(p_model_id: String) -> Dictionary:
	if MODEL_PRESETS.has(p_model_id):
		return (MODEL_PRESETS[p_model_id] as Dictionary).duplicate(true)
	return {}


static func list_models_for_kind(p_kind: StringName) -> Array[String]:
	var result: Array[String] = []
	for key in MODEL_PRESETS.keys():
		var preset: Dictionary = MODEL_PRESETS[key]
		if preset.get("kind", &"") == p_kind:
			result.append(str(key))
	return result


static func make_rect_mask(x: int, y: int, w: int, h: int, grid_w: int) -> int:
	var row_bits: int = ((1 << w) - 1) << x
	var mask: int = 0
	for dy: int in range(h):
		mask |= row_bits << ((y + dy) * grid_w)
	return mask


static func create_hand(p_hand_id: StringName, p_label: String) -> InventoryContainer:
	return new(
		p_hand_id,
		KIND_HAND,
		StorageMode.MODE_FIXED_SLOTS,
		HAND_MAX_ITEM_SIZE,
		1,
		HAND_MAX_ITEM_SIZE,
		p_label,
		"hand_2x3"
	)


static func create_pocket() -> InventoryContainer:
	return new(
		&"pocket",
		KIND_POCKET,
		StorageMode.MODE_GRID,
		POCKET_GRID_SIZE,
		-1,
		Vector2i.ZERO,
		"裤兜",
		"pocket_1x2"
	)


static func create_strap(
	p_model_id: String = "utility_strap",
	p_display_name: String = "",
	p_slot_count: int = 0,
	p_max_item_size: Vector2i = Vector2i.ZERO
) -> InventoryContainer:
	var preset := get_preset(p_model_id)
	var slots := p_slot_count if p_slot_count > 0 else int(preset.get("slot_count", STRAP_DEFAULT_SLOTS))
	var max_sz := p_max_item_size if (p_max_item_size.x > 0 and p_max_item_size.y > 0) else (preset.get("max_item_size", STRAP_MAX_ITEM_SIZE) as Vector2i)
	var label := p_display_name if not p_display_name.is_empty() else str(preset.get("name", "挂带"))
	return new(
		&"strap",
		KIND_STRAP,
		StorageMode.MODE_FIXED_SLOTS,
		max_sz,
		slots,
		max_sz,
		label,
		p_model_id
	)


static func create_bag(
	p_model_id: String = "detective_bag",
	p_display_name: String = "",
	p_custom_grid_size: Vector2i = Vector2i.ZERO
) -> InventoryContainer:
	var preset := get_preset(p_model_id)
	var gsize := p_custom_grid_size
	if gsize.x <= 0 or gsize.y <= 0:
		gsize = preset.get("grid_size", Vector2i(3, 3)) as Vector2i
	var label := p_display_name if not p_display_name.is_empty() else str(preset.get("name", "背包"))
	return new(
		&"bag",
		KIND_BAG,
		StorageMode.MODE_GRID,
		gsize,
		-1,
		Vector2i.ZERO,
		label,
		p_model_id
	)


static func create_crate(
	p_container_id: StringName = &"crate",
	p_model_id: String = "crate_medium",
	p_display_name: String = "",
	p_custom_grid_size: Vector2i = Vector2i.ZERO
) -> InventoryContainer:
	var preset := get_preset(p_model_id)
	var gsize := p_custom_grid_size
	if gsize.x <= 0 or gsize.y <= 0:
		gsize = preset.get("grid_size", Vector2i(4, 4)) as Vector2i
	var label := p_display_name if not p_display_name.is_empty() else str(preset.get("name", "储物箱"))
	return new(
		p_container_id,
		KIND_CRATE,
		StorageMode.MODE_GRID,
		gsize,
		-1,
		Vector2i.ZERO,
		label,
		p_model_id
	)


static func create_drawer(
	p_container_id: StringName = &"drawer",
	p_model_id: String = "drawer_desk",
	p_display_name: String = "",
	p_custom_grid_size: Vector2i = Vector2i.ZERO
) -> InventoryContainer:
	var preset := get_preset(p_model_id)
	var gsize := p_custom_grid_size
	if gsize.x <= 0 or gsize.y <= 0:
		gsize = preset.get("grid_size", Vector2i(3, 2)) as Vector2i
	var label := p_display_name if not p_display_name.is_empty() else str(preset.get("name", "抽屉"))
	return new(
		p_container_id,
		KIND_DRAWER,
		StorageMode.MODE_GRID,
		gsize,
		-1,
		Vector2i.ZERO,
		label,
		p_model_id
	)


func _uses_bitmask() -> bool:
	return mode == StorageMode.MODE_GRID and (grid_size.x * grid_size.y) <= MAX_BITMASK_CELLS


func get_occupancy_mask() -> int:
	return _occupancy_mask


func can_accept_item(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	if container_kind == KIND_HAND and item.get("left_wrist", false) and container_id != &"left_hand":
		return false
	if container_kind == KIND_STRAP and model_id == "tool_belt":
		return item.get("belt_attachable", false) and not _ItemData.is_two_handed(item)
	# Anti-nesting (max_container_depth = 1): unfolded containers cannot be placed inside grid containers.
	if mode == StorageMode.MODE_GRID and _ItemData.is_unfolded_container_item(item):
		return false
	var item_size := _ItemData.get_grid_size(item)
	var allow_rot := _ItemData.can_rotate_item(item)
	var bypass_hand_cap := container_kind == KIND_HAND and _ItemData.is_two_handed(item)
	if not bypass_hand_cap and max_item_size.x > 0 and max_item_size.y > 0:
		if not _ItemData.fits_within_bounds(item_size, max_item_size, allow_rot):
			return false
	if mode == StorageMode.MODE_GRID:
		return _ItemData.fits_within_bounds(item_size, grid_size, allow_rot)
	return true


func can_place_at(item: Dictionary, pos: Vector2i, rotated: bool = false, ignore_uid: String = "") -> bool:
	if mode != StorageMode.MODE_GRID:
		return false
	if not can_accept_item(item):
		return false
	if max_items > 0 and ignore_uid.is_empty() and _placements.size() >= max_items:
		return false
	if rotated and not _ItemData.can_rotate_item(item):
		return false

	var base_size := _ItemData.get_grid_size(item)
	var eff := _ItemData.effective_size(base_size, rotated)
	if pos.x < 0 or pos.y < 0:
		return false
	if pos.x + eff.x > grid_size.x or pos.y + eff.y > grid_size.y:
		return false

	if _uses_bitmask():
		var test_mask := make_rect_mask(pos.x, pos.y, eff.x, eff.y, grid_size.x)
		var occ := _occupancy_mask
		if not ignore_uid.is_empty() and _placements.has(ignore_uid):
			var ig: Dictionary = _placements[ignore_uid]
			var ig_pos: Vector2i = ig["pos"]
			var ig_sz: Vector2i = ig["size"]
			occ &= ~make_rect_mask(ig_pos.x, ig_pos.y, ig_sz.x, ig_sz.y, grid_size.x)
		return (occ & test_mask) == 0

	for dy: int in range(eff.y):
		for dx: int in range(eff.x):
			var cell := Vector2i(pos.x + dx, pos.y + dy)
			var occupant: String = str(_cell_map.get(cell, ""))
			if not occupant.is_empty() and occupant != ignore_uid:
				return false
	return true


## Returns unique UIDs overlapping the proposed footprint, or empty if clear.
## Returns ["__OOB__"] if the footprint is out of bounds or item is rejected.
func get_overlapping_uids(item: Dictionary, pos: Vector2i, rotated: bool = false, ignore_uid: String = "") -> Array[String]:
	var result: Array[String] = []
	if mode != StorageMode.MODE_GRID or not can_accept_item(item):
		result.append("__OOB__")
		return result
	if rotated and not _ItemData.can_rotate_item(item):
		result.append("__OOB__")
		return result

	var base_size := _ItemData.get_grid_size(item)
	var eff := _ItemData.effective_size(base_size, rotated)
	if pos.x < 0 or pos.y < 0 or pos.x + eff.x > grid_size.x or pos.y + eff.y > grid_size.y:
		result.append("__OOB__")
		return result

	var seen: Dictionary = {}
	for dy: int in range(eff.y):
		for dx: int in range(eff.x):
			var occupant: String = str(_cell_map.get(Vector2i(pos.x + dx, pos.y + dy), ""))
			if not occupant.is_empty() and occupant != ignore_uid and not seen.has(occupant):
				seen[occupant] = true
				result.append(occupant)
	return result


## Dredge-style 1-for-1 single-overlap hot-swap.
## Places item cleanly if empty; swaps if overlapping exactly 1 unlocked item; rejects otherwise.
func place_or_swap_at(item: Dictionary, pos: Vector2i, rotated: bool = false, forced_uid: String = "") -> Dictionary:
	var overlaps := get_overlapping_uids(item, pos, rotated)
	if overlaps.size() == 1 and overlaps[0] == "__OOB__":
		return {"ok": false, "reason": "out_of_bounds"}
	if overlaps.is_empty():
		var uid := place_at(item, pos, rotated, forced_uid)
		return {"ok": not uid.is_empty(), "uid": uid, "swapped_item": {}, "swapped_uid": ""}
	if overlaps.size() == 1:
		var target_uid := overlaps[0]
		if is_locked(target_uid):
			return {"ok": false, "reason": "target_locked"}
		var target_p := get_placement(target_uid)
		var displaced := remove_item_by_uid(target_uid)
		var new_uid := place_at(item, pos, rotated, forced_uid)
		if new_uid.is_empty():
			if not displaced.is_empty() and not target_p.is_empty():
				var restored := place_at(displaced, target_p["pos"] as Vector2i, bool(target_p.get("rotated", false)), target_uid)
				if not restored.is_empty():
					if bool(target_p.get("pinned", false)):
						set_pinned(restored, true)
					if bool(target_p.get("locked", false)):
						set_locked(restored, true)
			return {"ok": false, "reason": "place_failed"}
		return {"ok": true, "uid": new_uid, "swapped_item": displaced, "swapped_uid": target_uid, "swapped_placement": target_p}
	return {"ok": false, "reason": "multi_overlap"}


func can_place_in_slot(slot_index: int, item: Dictionary, ignore_uid: String = "") -> bool:
	if mode != StorageMode.MODE_FIXED_SLOTS:
		return false
	if slot_index < 0 or slot_index >= _slot_uids.size():
		return false
	if not can_accept_item(item):
		return false
	var current_uid := _slot_uids[slot_index]
	return current_uid.is_empty() or current_uid == ignore_uid


func find_first_fit(item: Dictionary) -> Dictionary:
	if not can_accept_item(item):
		return {"ok": false}

	if mode == StorageMode.MODE_FIXED_SLOTS:
		for i: int in range(_slot_uids.size()):
			if _slot_uids[i].is_empty():
				return {"ok": true, "slot_index": i, "pos": Vector2i(i, 0), "rotated": false}
		return {"ok": false}

	if max_items > 0 and _placements.size() >= max_items:
		return {"ok": false}

	var base_size := _ItemData.get_grid_size(item)
	var allow_rot := _ItemData.can_rotate_item(item) and base_size.x != base_size.y
	var orientations: Array[bool] = [false]
	if allow_rot:
		orientations.append(true)

	for y: int in range(grid_size.y):
		for x: int in range(grid_size.x):
			var pos := Vector2i(x, y)
			for rot in orientations:
				if can_place_at(item, pos, rot):
					return {"ok": true, "pos": pos, "rotated": rot, "slot_index": -1}
	return {"ok": false}


func add_item(item: Dictionary, forced_uid: String = "") -> String:
	if item.is_empty():
		return ""
	var normalized := _ItemData.normalize_dict(item)
	var fit := find_first_fit(normalized)
	if not bool(fit.get("ok", false)):
		return ""
	if mode == StorageMode.MODE_FIXED_SLOTS:
		return place_in_slot(int(fit["slot_index"]), normalized, forced_uid)
	return place_at(normalized, fit["pos"] as Vector2i, bool(fit["rotated"]), forced_uid)


func place_at(item: Dictionary, pos: Vector2i, rotated: bool = false, forced_uid: String = "") -> String:
	if mode != StorageMode.MODE_GRID:
		return ""
	var normalized := _ItemData.normalize_dict(item)
	if not can_place_at(normalized, pos, rotated):
		return ""

	if not forced_uid.is_empty() and _placements.has(forced_uid):
		return ""
	var uid := forced_uid if not forced_uid.is_empty() else _next_uid()
	var base_size := _ItemData.get_grid_size(normalized)
	var eff := _ItemData.effective_size(base_size, rotated)
	var placement := {
		"uid": uid,
		"item": normalized,
		"pos": pos,
		"size": eff,
		"base_size": base_size,
		"rotated": rotated,
		"slot_index": -1,
		"pinned": bool(normalized.get("pinned", false)),
		"locked": bool(normalized.get("locked", false)),
	}
	_placements[uid] = placement
	_placement_order.append(uid)
	for dy: int in range(eff.y):
		for dx: int in range(eff.x):
			_cell_map[Vector2i(pos.x + dx, pos.y + dy)] = uid
	if _uses_bitmask():
		_occupancy_mask |= make_rect_mask(pos.x, pos.y, eff.x, eff.y, grid_size.x)
	return uid


func place_in_slot(slot_index: int, item: Dictionary, forced_uid: String = "") -> String:
	if mode != StorageMode.MODE_FIXED_SLOTS:
		return ""
	var normalized := _ItemData.normalize_dict(item)
	if not can_place_in_slot(slot_index, normalized):
		return ""

	if not forced_uid.is_empty() and _placements.has(forced_uid):
		return ""
	var uid := forced_uid if not forced_uid.is_empty() else _next_uid()
	var base_size := _ItemData.get_grid_size(normalized)
	var placement := {
		"uid": uid,
		"item": normalized,
		"pos": Vector2i(slot_index, 0),
		"size": base_size,
		"base_size": base_size,
		"rotated": false,
		"slot_index": slot_index,
		"pinned": bool(normalized.get("pinned", false)),
		"locked": bool(normalized.get("locked", false)),
	}
	_placements[uid] = placement
	_placement_order.append(uid)
	_slot_uids[slot_index] = uid
	return uid


func move_item(uid: String, new_pos: Vector2i, rotated: bool = false) -> bool:
	if not _placements.has(uid):
		return false
	var entry: Dictionary = _placements[uid]
	var item: Dictionary = entry["item"]

	if mode == StorageMode.MODE_FIXED_SLOTS:
		var target_slot := new_pos.x
		if not can_place_in_slot(target_slot, item, uid):
			return false
		var old_slot := int(entry["slot_index"])
		if old_slot >= 0 and old_slot < _slot_uids.size() and _slot_uids[old_slot] == uid:
			_slot_uids[old_slot] = ""
		_slot_uids[target_slot] = uid
		entry["slot_index"] = target_slot
		entry["pos"] = Vector2i(target_slot, 0)
		return true

	if not can_place_at(item, new_pos, rotated, uid):
		return false

	_clear_cells_for_uid(uid)
	var base_size: Vector2i = entry["base_size"]
	var eff := _ItemData.effective_size(base_size, rotated)
	entry["pos"] = new_pos
	entry["size"] = eff
	entry["rotated"] = rotated
	for dy: int in range(eff.y):
		for dx: int in range(eff.x):
			_cell_map[Vector2i(new_pos.x + dx, new_pos.y + dy)] = uid
	if _uses_bitmask():
		_occupancy_mask |= make_rect_mask(new_pos.x, new_pos.y, eff.x, eff.y, grid_size.x)
	return true


func set_pinned(uid: String, value: bool) -> bool:
	if not _placements.has(uid):
		return false
	_placements[uid]["pinned"] = value
	return true


func toggle_pinned(uid: String) -> bool:
	if not _placements.has(uid):
		return false
	var next := not bool(_placements[uid].get("pinned", false))
	_placements[uid]["pinned"] = next
	return next


func is_pinned(uid: String) -> bool:
	return _placements.has(uid) and bool(_placements[uid].get("pinned", false))


func set_locked(uid: String, value: bool) -> bool:
	if not _placements.has(uid):
		return false
	_placements[uid]["locked"] = value
	return true


func toggle_locked(uid: String) -> bool:
	if not _placements.has(uid):
		return false
	var next := not bool(_placements[uid].get("locked", false))
	_placements[uid]["locked"] = next
	return next


func is_locked(uid: String) -> bool:
	return _placements.has(uid) and bool(_placements[uid].get("locked", false))


func is_slot_locked(index: int) -> bool:
	return index >= 0 and index < _slot_uids.size() and is_locked(_slot_uids[index])


## Two-stage zero-failure auto-sort:
##   Stage 1: MaxRects-BSSF around pinned items (prefers canonical orientation on ties)
##   Stage 2: Bounded 64-bit bitmask DFS fallback if greedy heuristic misses a tight fit
## Transactional: never drops or corrupts existing placements on failure.
func auto_sort(respect_pins: bool = true, group_by_category: bool = false) -> bool:
	if mode != StorageMode.MODE_GRID or _placements.size() <= 1:
		return true

	var pinned_list: Array[Dictionary] = []
	var sortable: Array[Dictionary] = []
	for uid in _placement_order:
		var p: Dictionary = _duplicate_placement(_placements[uid])
		if respect_pins and bool(p.get("pinned", false)):
			pinned_list.append(p)
		else:
			sortable.append(p)

	if sortable.is_empty():
		return true

	sortable.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: Vector2i = a["base_size"]
		var sb: Vector2i = b["base_size"]
		if group_by_category:
			var ca := str((a["item"] as Dictionary).get("category", "misc"))
			var cb := str((b["item"] as Dictionary).get("category", "misc"))
			if ca != cb:
				return ca < cb
		var area_a := sa.x * sa.y
		var area_b := sb.x * sb.y
		if area_a != area_b:
			return area_a > area_b
		var max_a := maxi(sa.x, sa.y)
		var max_b := maxi(sb.x, sb.y)
		if max_a != max_b:
			return max_a > max_b
		return _ItemData.get_item_id(a["item"]) < _ItemData.get_item_id(b["item"])
	)

	var solution := _solve_maxrects_bssf(pinned_list, sortable)
	if solution.is_empty() and group_by_category:
		# Retry without category grouping for denser packing
		sortable.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var sa: Vector2i = a["base_size"]
			var sb: Vector2i = b["base_size"]
			var area_a := sa.x * sa.y
			var area_b := sb.x * sb.y
			if area_a != area_b:
				return area_a > area_b
			return maxi(sa.x, sa.y) > maxi(sb.x, sb.y)
		)
		solution = _solve_maxrects_bssf(pinned_list, sortable)

	if solution.is_empty() and _uses_bitmask():
		solution = _solve_bitmask_dfs(pinned_list, sortable)

	if solution.is_empty():
		return false

	# Commit transactional solution
	_placements.clear()
	_placement_order.clear()
	_cell_map.clear()
	_occupancy_mask = 0
	for entry in solution:
		var uid: String = str(entry["uid"])
		var pos: Vector2i = entry["pos"]
		var eff: Vector2i = entry["size"]
		_placements[uid] = entry
		_placement_order.append(uid)
		for dy: int in range(eff.y):
			for dx: int in range(eff.x):
				_cell_map[Vector2i(pos.x + dx, pos.y + dy)] = uid
		if _uses_bitmask():
			_occupancy_mask |= make_rect_mask(pos.x, pos.y, eff.x, eff.y, grid_size.x)
	return true


func _solve_maxrects_bssf(pinned_list: Array[Dictionary], sortable: Array[Dictionary]) -> Array[Dictionary]:
	var free_rects: Array[Rect2i] = [Rect2i(Vector2i.ZERO, grid_size)]
	var placed: Array[Dictionary] = []

	for p in pinned_list:
		var rect := Rect2i(p["pos"] as Vector2i, p["size"] as Vector2i)
		free_rects = _split_free_rects(free_rects, rect)
		placed.append(p)

	for entry in sortable:
		var base_sz: Vector2i = entry["base_size"]
		var allow_rot := _ItemData.can_rotate_item(entry["item"]) and base_sz.x != base_sz.y
		var best_short := 1_000_000
		var best_long := 1_000_000
		var best_pos := Vector2i(-1, -1)
		var best_rot := false
		var best_size := base_sz

		for fr: Rect2i in free_rects:
			# Normal orientation (preferred on ties)
			if base_sz.x <= fr.size.x and base_sz.y <= fr.size.y:
				var rem_x := fr.size.x - base_sz.x
				var rem_y := fr.size.y - base_sz.y
				var s_fit := mini(rem_x, rem_y)
				var l_fit := maxi(rem_x, rem_y)
				if s_fit < best_short or (s_fit == best_short and l_fit < best_long) or (s_fit == best_short and l_fit == best_long and (fr.position.y < best_pos.y or (fr.position.y == best_pos.y and fr.position.x < best_pos.x))):
					best_short = s_fit
					best_long = l_fit
					best_pos = fr.position
					best_rot = false
					best_size = base_sz
			# Rotated orientation (only beats normal on strictly better score)
			if allow_rot and base_sz.y <= fr.size.x and base_sz.x <= fr.size.y:
				var rem_x := fr.size.x - base_sz.y
				var rem_y := fr.size.y - base_sz.x
				var s_fit := mini(rem_x, rem_y)
				var l_fit := maxi(rem_x, rem_y)
				if s_fit < best_short or (s_fit == best_short and l_fit < best_long):
					best_short = s_fit
					best_long = l_fit
					best_pos = fr.position
					best_rot = true
					best_size = Vector2i(base_sz.y, base_sz.x)

		if best_pos.x < 0:
			return []

		var new_entry := entry.duplicate(false)
		new_entry["pos"] = best_pos
		new_entry["size"] = best_size
		new_entry["rotated"] = best_rot
		placed.append(new_entry)
		free_rects = _split_free_rects(free_rects, Rect2i(best_pos, best_size))

	return placed


func _split_free_rects(free_rects: Array[Rect2i], used: Rect2i) -> Array[Rect2i]:
	var next_rects: Array[Rect2i] = []
	for fr: Rect2i in free_rects:
		if not fr.intersects(used):
			next_rects.append(fr)
			continue
		# Left slice
		if used.position.x > fr.position.x:
			next_rects.append(Rect2i(fr.position, Vector2i(used.position.x - fr.position.x, fr.size.y)))
		# Right slice
		if used.end.x < fr.end.x:
			next_rects.append(Rect2i(Vector2i(used.end.x, fr.position.y), Vector2i(fr.end.x - used.end.x, fr.size.y)))
		# Top slice
		if used.position.y > fr.position.y:
			next_rects.append(Rect2i(fr.position, Vector2i(fr.size.x, used.position.y - fr.position.y)))
		# Bottom slice
		if used.end.y < fr.end.y:
			next_rects.append(Rect2i(Vector2i(fr.position.x, used.end.y), Vector2i(fr.size.x, fr.end.y - used.end.y)))

	# Prune rectangles enclosed by another free rectangle
	var pruned: Array[Rect2i] = []
	for i: int in range(next_rects.size()):
		var a: Rect2i = next_rects[i]
		if a.size.x <= 0 or a.size.y <= 0:
			continue
		var enclosed := false
		for j: int in range(next_rects.size()):
			if i == j:
				continue
			var b: Rect2i = next_rects[j]
			if b.encloses(a):
				if a != b or j < i:
					enclosed = true
					break
		if not enclosed:
			pruned.append(a)
	return pruned


func _solve_bitmask_dfs(pinned_list: Array[Dictionary], sortable: Array[Dictionary]) -> Array[Dictionary]:
	var base_occ: int = 0
	for p in pinned_list:
		var pos: Vector2i = p["pos"]
		var sz: Vector2i = p["size"]
		base_occ |= make_rect_mask(pos.x, pos.y, sz.x, sz.y, grid_size.x)

	# Precompute candidate masks per item
	var candidates_per_item: Array = []
	for entry in sortable:
		var base_sz: Vector2i = entry["base_size"]
		var allow_rot := _ItemData.can_rotate_item(entry["item"]) and base_sz.x != base_sz.y
		var cands: Array[Dictionary] = []
		var orients: Array[bool] = [false]
		if allow_rot:
			orients.append(true)
		for y: int in range(grid_size.y):
			for x: int in range(grid_size.x):
				for rot in orients:
					var eff := _ItemData.effective_size(base_sz, rot)
					if x + eff.x <= grid_size.x and y + eff.y <= grid_size.y:
						var m := make_rect_mask(x, y, eff.x, eff.y, grid_size.x)
						if (base_occ & m) == 0:
							cands.append({"pos": Vector2i(x, y), "size": eff, "rotated": rot, "mask": m})
		if cands.is_empty():
			return []
		candidates_per_item.append(cands)

	var budget: Array[int] = [DFS_NODE_BUDGET]
	var chosen: Array[Dictionary] = []
	chosen.resize(sortable.size())
	if not _dfs_pack_step(0, base_occ, sortable, candidates_per_item, chosen, budget):
		return []

	var result: Array[Dictionary] = []
	for p in pinned_list:
		result.append(p)
	for i: int in range(sortable.size()):
		var entry := (sortable[i] as Dictionary).duplicate(false)
		var pick: Dictionary = chosen[i]
		entry["pos"] = pick["pos"]
		entry["size"] = pick["size"]
		entry["rotated"] = pick["rotated"]
		result.append(entry)
	return result


func _dfs_pack_step(idx: int, occ: int, sortable: Array[Dictionary], cands_all: Array, chosen: Array[Dictionary], budget: Array[int]) -> bool:
	if idx >= sortable.size():
		return true
	if budget[0] <= 0:
		return false
	budget[0] -= 1
	var cands: Array = cands_all[idx]
	for cand_var in cands:
		var cand: Dictionary = cand_var
		var m: int = int(cand["mask"])
		if (occ & m) == 0:
			chosen[idx] = cand
			if _dfs_pack_step(idx + 1, occ | m, sortable, cands_all, chosen, budget):
				return true
	return false


func remove_item_by_uid(uid: String) -> Dictionary:
	if not _placements.has(uid):
		return {}
	var entry: Dictionary = _placements[uid]
	var removed_item: Dictionary = (entry["item"] as Dictionary).duplicate(true)
	if mode == StorageMode.MODE_GRID:
		_clear_cells_for_uid(uid)
	else:
		var slot_idx := int(entry["slot_index"])
		if slot_idx >= 0 and slot_idx < _slot_uids.size() and _slot_uids[slot_idx] == uid:
			_slot_uids[slot_idx] = ""
	_placements.erase(uid)
	_placement_order.erase(uid)
	return removed_item


func remove_from_slot(slot_index: int) -> Dictionary:
	if mode != StorageMode.MODE_FIXED_SLOTS:
		return {}
	if slot_index < 0 or slot_index >= _slot_uids.size():
		return {}
	var uid := _slot_uids[slot_index]
	if uid.is_empty():
		return {}
	return remove_item_by_uid(uid)


func remove_item_by_id(item_id: String) -> Dictionary:
	var uid := find_uid_by_item_id(item_id)
	if uid.is_empty():
		return {}
	return remove_item_by_uid(uid)


func has_item(item_id: String) -> bool:
	return not find_uid_by_item_id(item_id).is_empty()


func find_uid_by_item_id(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	for uid in _placement_order:
		var entry: Dictionary = _placements.get(uid, {})
		if entry.is_empty():
			continue
		if _ItemData.get_item_id(entry["item"]) == item_id:
			return uid
	return ""


func get_placement(uid: String) -> Dictionary:
	if not _placements.has(uid):
		return {}
	return _duplicate_placement(_placements[uid])


func get_placement_at_cell(cell: Vector2i) -> Dictionary:
	if mode != StorageMode.MODE_GRID:
		return {}
	var uid: String = str(_cell_map.get(cell, ""))
	if uid.is_empty() or not _placements.has(uid):
		return {}
	return _duplicate_placement(_placements[uid])


func get_placement_in_slot(slot_index: int) -> Dictionary:
	if mode != StorageMode.MODE_FIXED_SLOTS:
		return {}
	if slot_index < 0 or slot_index >= _slot_uids.size():
		return {}
	var uid := _slot_uids[slot_index]
	if uid.is_empty() or not _placements.has(uid):
		return {}
	return _duplicate_placement(_placements[uid])


func get_item_in_slot(slot_index: int) -> Dictionary:
	var placement := get_placement_in_slot(slot_index)
	if placement.is_empty():
		return {}
	return placement["item"] as Dictionary


func get_placements() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for uid in _placement_order:
		if _placements.has(uid):
			out.append(_duplicate_placement(_placements[uid]))
	return out


func get_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for uid in _placement_order:
		if _placements.has(uid):
			out.append((_placements[uid]["item"] as Dictionary).duplicate(true))
	return out


func get_item_count() -> int:
	return _placements.size()


func get_used_cells() -> int:
	if mode == StorageMode.MODE_GRID:
		return _cell_map.size()
	return _placements.size()


func get_total_cells() -> int:
	if mode == StorageMode.MODE_GRID:
		return grid_size.x * grid_size.y
	return _slot_uids.size()


func is_empty() -> bool:
	return _placements.is_empty()


func clear() -> void:
	_init_storage_structures()


func serialize_sparse() -> Dictionary:
	var entries: Array[Dictionary] = []
	for uid in _placement_order:
		if not _placements.has(uid):
			continue
		var p: Dictionary = _placements[uid]
		var pos: Vector2i = p["pos"]
		var rec := {
			"uid": uid,
			"item": _ItemData.to_json_safe_dict(p["item"] as Dictionary),
			"pos": [pos.x, pos.y],
			"rotated": bool(p["rotated"]),
			"slot_index": int(p["slot_index"]),
		}
		if bool(p.get("pinned", false)):
			rec["pinned"] = true
		if bool(p.get("locked", false)):
			rec["locked"] = true
		entries.append(rec)
	return {
		"container_id": String(container_id),
		"container_kind": String(container_kind),
		"model_id": model_id,
		"display_name": display_name,
		"grid_size": [grid_size.x, grid_size.y],
		"uid_counter": _uid_counter,
		"entries": entries,
	}


func deserialize_sparse(data: Dictionary) -> void:
	clear()
	_uid_counter = int(data.get("uid_counter", 0))
	var entries: Variant = data.get("entries", [])
	if not (entries is Array):
		return
	for rec_var in entries:
		if not (rec_var is Dictionary):
			continue
		var rec: Dictionary = rec_var
		var raw_item: Variant = rec.get("item", {})
		if not (raw_item is Dictionary):
			continue
		var uid := str(rec.get("uid", ""))
		var placed_uid := ""
		if mode == StorageMode.MODE_FIXED_SLOTS:
			var slot_idx := int(rec.get("slot_index", 0))
			placed_uid = place_in_slot(slot_idx, raw_item as Dictionary, uid)
		else:
			var pos := _ItemData.parse_grid_size(rec.get("pos", [0, 0]))
			var rot := bool(rec.get("rotated", false))
			placed_uid = place_at(raw_item as Dictionary, pos, rot, uid)
		if not placed_uid.is_empty():
			if bool(rec.get("pinned", false)):
				set_pinned(placed_uid, true)
			if bool(rec.get("locked", false)):
				set_locked(placed_uid, true)


func to_snapshot() -> Dictionary:
	var placements_copy := get_placements()
	var slots_copy: Array[Dictionary] = []
	if mode == StorageMode.MODE_FIXED_SLOTS:
		var by_uid: Dictionary = {}
		for p in placements_copy:
			by_uid[str(p["uid"])] = p
		for i: int in range(_slot_uids.size()):
			var slot_uid: String = _slot_uids[i]
			slots_copy.append(by_uid[slot_uid] if (not slot_uid.is_empty() and by_uid.has(slot_uid)) else {})
	return {
		"container_id": container_id,
		"container_kind": container_kind,
		"model_id": model_id,
		"display_name": display_name,
		"mode": "grid" if mode == StorageMode.MODE_GRID else "fixed_slots",
		"grid_size": grid_size,
		"max_items": max_items,
		"max_item_size": max_item_size,
		"item_count": get_item_count(),
		"used_cells": get_used_cells(),
		"total_cells": get_total_cells(),
		"placements": placements_copy,
		"slots": slots_copy,
		"source_item": source_item.duplicate(true),
	}


func _clear_cells_for_uid(uid: String) -> void:
	if _placements.has(uid):
		var p: Dictionary = _placements[uid]
		var pos: Vector2i = p["pos"]
		var sz: Vector2i = p["size"]
		if _uses_bitmask():
			_occupancy_mask &= ~make_rect_mask(pos.x, pos.y, sz.x, sz.y, grid_size.x)
		for dy: int in range(sz.y):
			for dx: int in range(sz.x):
				var cell := Vector2i(pos.x + dx, pos.y + dy)
				if _cell_map.get(cell, "") == uid:
					_cell_map.erase(cell)
		return
	var to_erase: Array[Vector2i] = []
	for cell in _cell_map.keys():
		if _cell_map[cell] == uid:
			to_erase.append(cell)
	for cell in to_erase:
		_cell_map.erase(cell)


func _duplicate_placement(entry: Dictionary) -> Dictionary:
	return {
		"uid": str(entry["uid"]),
		"item": (entry["item"] as Dictionary).duplicate(true),
		"pos": entry["pos"] as Vector2i,
		"size": entry["size"] as Vector2i,
		"base_size": entry["base_size"] as Vector2i,
		"rotated": bool(entry["rotated"]),
		"slot_index": int(entry["slot_index"]),
		"pinned": bool(entry.get("pinned", false)),
		"locked": bool(entry.get("locked", false)),
	}


func _next_uid() -> String:
	_uid_counter += 1
	return "%s_%d" % [String(container_id), _uid_counter]
