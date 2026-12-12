class_name SlotInventory
extends Node
## Spatial & slot hybrid inventory controller incorporating:
##   - Left / Right hands (1 item each, <= 2x3) + F quick-swap + two-handed grip lock
##   - Pocket (1x2 spatial grid, unlimited item count)
##   - Strap / 挂带 (3 slots, each <= 1x3) + 1/2/3 real-time quick-draw with size-weighted timing
##   - Model-based Backpacks (2D grid, anti-nesting, strict-superset in-place upgrade, overflow staging)
##   - World Containers (Crates/Drawers) with Ctrl+LMB quick-transfer, Alt+LMB quick-equip,
##     1-for-1 hot-swap, MaxRects+DFS auto-sort, proximity hysteresis auto-close, and JSON serialization.

const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")

signal inventory_changed()
signal item_added(slot_id: StringName, item: Dictionary)
signal item_removed(container_id: StringName, item: Dictionary)
signal container_equipped(kind: StringName, container_item: Dictionary, extra_slots: int)
signal inventory_full(item: Dictionary)
signal items_overflowed(items: Array[Dictionary])
signal items_dropped_to_world(items: Array[Dictionary])
signal world_container_opened(container: _Container)
signal world_container_closed(container: _Container)
signal world_container_modified(container: _Container)
signal hands_swapped(left_item: Dictionary, right_item: Dictionary)
signal strap_draw_started(slot_index: int, item: Dictionary, draw_time: float, is_stow: bool)
signal hands_busy(item: Dictionary)
signal quick_place_triggered(container_id: StringName, item: Dictionary)

const SLOT_RIGHT_HAND: StringName = &"right_hand"
const SLOT_LEFT_HAND: StringName = &"left_hand"
const SLOT_POCKET: StringName = &"pocket"

const CONTAINER_STRAP: StringName = &"strap"
const CONTAINER_BELT: StringName = &"belt_attachment" # Legacy alias for CONTAINER_STRAP
const CONTAINER_BAG: StringName = &"bag"

const DEFAULT_STRAP_SLOTS: int = _Container.STRAP_DEFAULT_SLOTS
const DEFAULT_BELT_SLOTS: int = _Container.STRAP_DEFAULT_SLOTS
const DEFAULT_BAG_GRID: Vector2i = Vector2i(3, 3)

const BASE_SLOTS: Array[StringName] = [
	SLOT_LEFT_HAND,
	SLOT_RIGHT_HAND,
	SLOT_POCKET,
]

var _right_hand: _Container = null
var _left_hand: _Container = null
var _pocket: _Container = null
var _strap: _Container = null
var _bag: _Container = null
var _active_world_container: _Container = null
var _overflow_tray: Array[Dictionary] = []
var _two_handed_owner: StringName = &"" # &"" | &"left_hand" | &"right_hand"
var _last_drawn_strap_slot: int = -1
var _quick_place_handler: Callable = Callable()


func _init() -> void:
	_reset_storage()


## Auto-adds an item to the best fitting player storage.
## Equipment containers (unfolded strap / bag) are equipped directly.
## Normal items prefer: pocket (1x2) -> strap (<=1x3 x3) -> bag (WxH) -> right_hand -> left_hand.
func add_item(item: Dictionary) -> StringName:
	if item.is_empty():
		return &""

	var normalized: Dictionary = _ItemData.normalize_dict(item)
	if _ItemData.is_container_equipment(normalized):
		var container_kind: StringName = _ItemData.get_container_kind(normalized)
		var capacity := equip_container(container_kind, normalized)
		return container_kind if capacity > 0 else &""

	if _ItemData.is_two_handed(normalized) and bool(normalized.get("requires_both_hands_empty", true)):
		if not are_both_hands_empty():
			hands_busy.emit(normalized.duplicate(true))
			return &""

	for cid in _get_auto_add_order():
		var container := get_storage_container(cid)
		if container == null:
			continue
		if _is_hand_blocked_by_two_handed(cid):
			continue
		if (cid == SLOT_RIGHT_HAND or cid == SLOT_LEFT_HAND) and _ItemData.is_two_handed(normalized):
			if bool(normalized.get("requires_both_hands_empty", true)):
				if not are_both_hands_empty():
					continue
			elif not _can_claim_two_handed(cid):
				continue
		var uid := container.add_item(normalized)
		if not uid.is_empty():
			_refresh_two_handed_state()
			var slot_id := _resolve_public_slot_id(cid, container, uid)
			item_added.emit(slot_id, normalized.duplicate(true))
			inventory_changed.emit()
			return slot_id

	inventory_full.emit(normalized.duplicate(true))
	return &""


## Explicitly places an item into a named player container.
func add_item_to_container(
	container_id: StringName,
	item: Dictionary,
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> String:
	if item.is_empty():
		return ""
	var cid := _normalize_container_id(container_id)
	var container := get_storage_container(cid)
	if container == null:
		return ""

	var normalized: Dictionary = _ItemData.normalize_dict(item)
	if cid == SLOT_RIGHT_HAND or cid == SLOT_LEFT_HAND:
		if _is_hand_blocked_by_two_handed(cid):
			hands_busy.emit(normalized.duplicate(true))
			inventory_full.emit(normalized.duplicate(true))
			return ""
		if _ItemData.is_two_handed(normalized):
			if bool(normalized.get("requires_both_hands_empty", true)):
				if not are_both_hands_empty():
					hands_busy.emit(normalized.duplicate(true))
					return ""
			elif not _prepare_two_handed_equip(cid):
				inventory_full.emit(normalized.duplicate(true))
				return ""

	var uid := ""
	if container.mode == _Container.StorageMode.MODE_GRID and target_pos.x >= 0 and target_pos.y >= 0:
		uid = container.place_at(normalized, target_pos, rotated)
	elif container.mode == _Container.StorageMode.MODE_FIXED_SLOTS and target_pos.x >= 0:
		uid = container.place_in_slot(target_pos.x, normalized)
	else:
		uid = container.add_item(normalized)

	if uid.is_empty():
		inventory_full.emit(normalized.duplicate(true))
		return ""

	_refresh_two_handed_state()
	var slot_id := _resolve_public_slot_id(cid, container, uid)
	item_added.emit(slot_id, normalized.duplicate(true))
	inventory_changed.emit()
	return uid


## Equips a strap (挂带: 3 slots, <=1x3) or backpack (背包: WxH grid by model).
## On strict backpack upgrade (new_w >= old_w and new_h >= old_h), preserves exact (x, y) coords!
## On downgrade, auto-repacks and stages any remaining items in the overflow tray (never silently dropped).
func equip_container(kind: StringName, container_item: Dictionary) -> int:
	var canonical := _ItemData.canonical_container_kind(kind)
	if canonical != CONTAINER_STRAP and canonical != CONTAINER_BAG:
		push_warning("SlotInventory: unsupported container kind '%s'" % String(kind))
		return 0

	var normalized: Dictionary = _ItemData.normalize_dict(container_item)
	normalized["container_kind"] = String(canonical)
	normalized.erase("folded")

	var old_container := _strap if canonical == CONTAINER_STRAP else _bag
	var old_placements: Array[Dictionary] = []
	if old_container != null:
		old_placements = old_container.get_placements()
	var old_grid := old_container.grid_size if old_container != null else Vector2i.ZERO

	var new_container: _Container = null
	var capacity_value := 0

	if canonical == CONTAINER_STRAP:
		var model_id := _resolve_model_id(normalized, "utility_strap")
		var slot_count := int(normalized.get("max_items", normalized.get("slot_count", 0)))
		if slot_count <= 0:
			slot_count = DEFAULT_STRAP_SLOTS
		var max_sz := _ItemData.parse_grid_size(normalized.get("max_item_size", Vector2i.ZERO))
		if max_sz.x <= 0 or max_sz.y <= 0:
			max_sz = _Container.STRAP_MAX_ITEM_SIZE
		new_container = _Container.create_strap(
			model_id,
			_ItemData.get_display_name(normalized),
			slot_count,
			max_sz
		)
		new_container.source_item = normalized
		normalized["max_items"] = new_container.max_items
		normalized["max_item_size"] = new_container.max_item_size
		normalized["extra_slots"] = new_container.max_items
		_strap = new_container
		capacity_value = new_container.max_items
	else:
		var model_id := _resolve_model_id(normalized, "detective_bag")
		var gsize := _resolve_bag_grid_size(normalized, model_id)
		new_container = _Container.create_bag(
			model_id,
			_ItemData.get_display_name(normalized),
			gsize
		)
		new_container.source_item = normalized
		normalized["container_model"] = model_id
		normalized["container_grid_size"] = new_container.grid_size
		normalized["extra_slots"] = new_container.get_total_cells()
		_bag = new_container
		capacity_value = new_container.get_total_cells()

	var is_strict_bag_upgrade := (
		canonical == CONTAINER_BAG
		and old_container != null
		and new_container.grid_size.x >= old_grid.x
		and new_container.grid_size.y >= old_grid.y
	)

	var overflow: Array[Dictionary] = []
	for p in old_placements:
		var prev_item: Dictionary = p["item"]
		var prev_uid := str(p["uid"])
		var placed := ""
		if is_strict_bag_upgrade:
			placed = new_container.place_at(prev_item, p["pos"] as Vector2i, bool(p["rotated"]), prev_uid)
		if placed.is_empty():
			placed = new_container.add_item(prev_item, prev_uid)
		if not placed.is_empty():
			if bool(p.get("pinned", false)):
				new_container.set_pinned(placed, true)
			if bool(p.get("locked", false)):
				new_container.set_locked(placed, true)
			continue

		# Spill to other player containers before staging to overflow tray
		var fallback_placed := false
		for fallback_id in _get_auto_add_order():
			if fallback_id == canonical:
				continue
			var fallback_container := get_storage_container(fallback_id)
			if fallback_container != null and not fallback_container.add_item(prev_item).is_empty():
				fallback_placed = true
				break
		if not fallback_placed:
			overflow.append(prev_item)
			_overflow_tray.append(prev_item)

	if not overflow.is_empty():
		items_overflowed.emit(overflow)

	container_equipped.emit(canonical, normalized.duplicate(true), capacity_value)
	inventory_changed.emit()
	return capacity_value


func are_both_hands_empty() -> bool:
	return _right_hand.is_empty() and _left_hand.is_empty()


func can_pickup_two_handed(_item: Dictionary = {}) -> bool:
	return are_both_hands_empty()


func set_quick_place_handler(handler: Callable) -> void:
	_quick_place_handler = handler


func clear_quick_place_handler() -> void:
	_quick_place_handler = Callable()


func has_quick_place_handler() -> bool:
	return _quick_place_handler.is_valid()


func try_quick_place_hand(hand_id: StringName = SLOT_RIGHT_HAND) -> bool:
	if not _quick_place_handler.is_valid():
		return false
	var cid := _normalize_container_id(hand_id)
	if cid != SLOT_RIGHT_HAND and cid != SLOT_LEFT_HAND:
		cid = SLOT_RIGHT_HAND
	var other := SLOT_LEFT_HAND if cid == SLOT_RIGHT_HAND else SLOT_RIGHT_HAND
	for cand_id in [cid, other]:
		var hand_c := get_storage_container(cand_id)
		if hand_c == null:
			continue
		var p := hand_c.get_placement_in_slot(0)
		if p.is_empty():
			continue
		var uid := str(p["uid"])
		if hand_c.is_locked(uid):
			return false
		var item_copy: Dictionary = (p["item"] as Dictionary).duplicate(true)
		var ok := bool(_quick_place_handler.call(hand_c, uid))
		if ok:
			quick_place_triggered.emit(cand_id, item_copy)
		return ok
	return false


func stow_hand_item(hand_id: StringName = SLOT_RIGHT_HAND) -> String:
	var cid := _normalize_container_id(hand_id)
	if cid != SLOT_RIGHT_HAND and cid != SLOT_LEFT_HAND:
		return ""
	var hand_c := get_storage_container(cid)
	if hand_c == null:
		return ""
	var p := hand_c.get_placement_in_slot(0)
	if p.is_empty():
		return ""
	var uid := str(p["uid"])
	if hand_c.is_locked(uid):
		return ""
	var item: Dictionary = p["item"]
	if _ItemData.is_two_handed(item):
		return ""
	for dst_id in [SLOT_POCKET, CONTAINER_BAG, CONTAINER_STRAP]:
		var dst := get_storage_container(dst_id)
		if dst == null:
			continue
		var new_uid := transfer_item(hand_c, uid, dst)
		if not new_uid.is_empty():
			_refresh_two_handed_state()
			inventory_changed.emit()
			return new_uid
	inventory_full.emit(item.duplicate(true))
	return ""


func drop_hand_item(hand_id: StringName = SLOT_RIGHT_HAND, fallback_other_hand: bool = true) -> Dictionary:
	var cid := _normalize_container_id(hand_id)
	if cid != SLOT_RIGHT_HAND and cid != SLOT_LEFT_HAND:
		cid = SLOT_RIGHT_HAND
	var candidates: Array[StringName] = [cid]
	if fallback_other_hand:
		candidates.append(SLOT_LEFT_HAND if cid == SLOT_RIGHT_HAND else SLOT_RIGHT_HAND)
	for cand_id in candidates:
		var hand_c := get_storage_container(cand_id)
		if hand_c == null:
			continue
		var p := hand_c.get_placement_in_slot(0)
		if p.is_empty():
			continue
		var uid := str(p["uid"])
		if hand_c.is_locked(uid):
			return {}
		var removed := remove_item_by_uid(cand_id, uid)
		if not removed.is_empty():
			var dropped: Array[Dictionary] = [removed.duplicate(true)]
			items_dropped_to_world.emit(dropped)
		return removed
	return {}


## F-key atomic O(1) Left <-> Right hand swap.
func swap_hands() -> bool:
	if _two_handed_owner != &"":
		return false
	var left_p := _left_hand.get_placement_in_slot(0)
	var right_p := _right_hand.get_placement_in_slot(0)
	if left_p.is_empty() and right_p.is_empty():
		return false

	_left_hand.clear()
	_right_hand.clear()
	if not right_p.is_empty():
		_left_hand.place_in_slot(0, right_p["item"] as Dictionary, str(right_p["uid"]))
	if not left_p.is_empty():
		_right_hand.place_in_slot(0, left_p["item"] as Dictionary, str(left_p["uid"]))
	_refresh_two_handed_state()
	hands_swapped.emit(_left_hand.get_item_in_slot(0), _right_hand.get_item_in_slot(0))
	inventory_changed.emit()
	return true


## 1 / 2 / 3 real-time Strap quick-draw / stow into Right Hand (size-weighted timing).
func quick_draw_strap_slot(slot_index: int) -> Dictionary:
	if _two_handed_owner != &"":
		return {"ok": false, "reason": "two_handed_active"}
	if _strap == null or slot_index < 0 or slot_index >= _strap.max_items:
		return {"ok": false, "reason": "no_strap_slot"}

	var strap_p := _strap.get_placement_in_slot(slot_index)
	var hand_p := _right_hand.get_placement_in_slot(0)

	# Case 1: Strap slot is empty, right hand holds a <=1x3 item -> stow back to strap!
	if strap_p.is_empty():
		if hand_p.is_empty():
			return {"ok": false, "reason": "both_empty"}
		var h_item: Dictionary = hand_p["item"]
		if not _strap.can_accept_item(h_item):
			return {"ok": false, "reason": "too_large_for_strap"}
		var draw_t := _ItemData.draw_time_for_size(_ItemData.get_grid_size(h_item)) * 0.85
		_right_hand.remove_from_slot(0)
		_strap.place_in_slot(slot_index, h_item, str(hand_p["uid"]))
		_last_drawn_strap_slot = -1
		_refresh_two_handed_state()
		strap_draw_started.emit(slot_index, h_item.duplicate(true), draw_t, true)
		inventory_changed.emit()
		return {"ok": true, "action": "stow", "draw_time": draw_t, "item": h_item}

	# Case 2: Draw from strap into right hand (swapping existing right-hand item if compatible, or stowing to bag/left)
	var s_item: Dictionary = strap_p["item"]
	var draw_time := _ItemData.draw_time_for_size(_ItemData.get_grid_size(s_item))
	if hand_p.is_empty():
		_strap.remove_from_slot(slot_index)
		_right_hand.place_in_slot(0, s_item, str(strap_p["uid"]))
		_last_drawn_strap_slot = slot_index
		_refresh_two_handed_state()
		strap_draw_started.emit(slot_index, s_item.duplicate(true), draw_time, false)
		inventory_changed.emit()
		return {"ok": true, "action": "draw", "draw_time": draw_time, "item": s_item}

	var cur_item: Dictionary = hand_p["item"]
	if _strap.can_accept_item(cur_item):
		_strap.remove_from_slot(slot_index)
		_right_hand.remove_from_slot(0)
		_right_hand.place_in_slot(0, s_item, str(strap_p["uid"]))
		_strap.place_in_slot(slot_index, cur_item, str(hand_p["uid"]))
		_last_drawn_strap_slot = slot_index
		_refresh_two_handed_state()
		strap_draw_started.emit(slot_index, s_item.duplicate(true), draw_time * 1.25, false)
		inventory_changed.emit()
		return {"ok": true, "action": "swap", "draw_time": draw_time * 1.25, "item": s_item}

	# Current hand item is >1x3: try stowing it in bag or left hand first
	for alt_id in [CONTAINER_BAG, SLOT_LEFT_HAND]:
		var alt := get_storage_container(alt_id)
		if alt != null and not alt.add_item(cur_item, str(hand_p["uid"])).is_empty():
			_right_hand.remove_from_slot(0)
			_strap.remove_from_slot(slot_index)
			_right_hand.place_in_slot(0, s_item, str(strap_p["uid"]))
			_last_drawn_strap_slot = slot_index
			_refresh_two_handed_state()
			strap_draw_started.emit(slot_index, s_item.duplicate(true), draw_time * 1.25, false)
			inventory_changed.emit()
			return {"ok": true, "action": "draw_stowed_hand", "draw_time": draw_time * 1.25, "item": s_item}

	return {"ok": false, "reason": "hand_occupied_no_space"}


## Ctrl+LMB priority-routed quick-transfer between player inventory and open world container.
## Respects Lock protection: locked items are never quick-transferred out.
func quick_transfer(from_container: _Container, uid: String) -> String:
	if from_container == null or uid.is_empty():
		return ""
	if from_container.is_locked(uid):
		return ""
	var placement := from_container.get_placement(uid)
	if placement.is_empty():
		return ""

	var is_from_world := (from_container == _active_world_container)
	if is_from_world:
		return transfer_from_world_container(from_container, uid)

	# From player container -> open world container if one is open
	if _active_world_container != null:
		var new_uid := transfer_item(from_container, uid, _active_world_container)
		if not new_uid.is_empty():
			_refresh_two_handed_state()
			_notify_world_container_modified(_active_world_container)
			inventory_changed.emit()
		return new_uid

	# No world container open: route between hands <-> pocket/strap/bag
	var target_order: Array[StringName] = _get_auto_add_order()
	for cid in target_order:
		var dst := get_storage_container(cid)
		if dst == null or dst == from_container:
			continue
		var new_uid := transfer_item(from_container, uid, dst)
		if not new_uid.is_empty():
			_refresh_two_handed_state()
			inventory_changed.emit()
			return new_uid
	return ""


## Alt+LMB smart quick-equip into preferred hand (or strap if both hands full and <=1x3).
func quick_equip_hand(from_container: _Container, uid: String) -> String:
	if from_container == null or uid.is_empty() or from_container.is_locked(uid):
		return ""
	var placement := from_container.get_placement(uid)
	if placement.is_empty():
		return ""
	var item: Dictionary = placement["item"]
	var pref := _ItemData.get_preferred_hand(item)
	var candidates: Array[StringName] = []
	if pref == "left":
		candidates.append(SLOT_LEFT_HAND)
		candidates.append(SLOT_RIGHT_HAND)
	else:
		candidates.append(SLOT_RIGHT_HAND)
		candidates.append(SLOT_LEFT_HAND)
	if _strap != null:
		candidates.append(CONTAINER_STRAP)

	for cid in candidates:
		var dst := get_storage_container(cid)
		if dst == null or dst == from_container:
			continue
		if _is_hand_blocked_by_two_handed(cid):
			continue
		if (cid == SLOT_LEFT_HAND or cid == SLOT_RIGHT_HAND) and _ItemData.is_two_handed(item):
			if bool(item.get("requires_both_hands_empty", true)):
				if not are_both_hands_empty():
					hands_busy.emit(item.duplicate(true))
					return ""
			elif not _prepare_two_handed_equip(cid):
				continue
		var new_uid := transfer_item(from_container, uid, dst)
		if not new_uid.is_empty():
			_refresh_two_handed_state()
			_notify_world_container_modified(from_container, dst)
			inventory_changed.emit()
			return new_uid
	return ""


## Auto-sorts a grid container using MaxRects-BSSF + bounded 64-bit bitmask DFS fallback.
func auto_sort_container(container_id: StringName, group_by_category: bool = false) -> bool:
	var target: _Container = null
	if container_id == &"world" and _active_world_container != null:
		target = _active_world_container
	else:
		target = get_storage_container(container_id)
	if target == null:
		return false
	var ok := target.auto_sort(true, group_by_category)
	if ok:
		_notify_world_container_modified(target)
		inventory_changed.emit()
	return ok


func toggle_pin(container: _Container, uid: String) -> bool:
	if container == null or uid.is_empty():
		return false
	var res := container.toggle_pinned(uid)
	_notify_world_container_modified(container)
	inventory_changed.emit()
	return res


func toggle_lock(container: _Container, uid: String) -> bool:
	if container == null or uid.is_empty():
		return false
	var res := container.toggle_locked(uid)
	_notify_world_container_modified(container)
	inventory_changed.emit()
	return res


func _notify_world_container_modified(c1: _Container, c2: _Container = null) -> void:
	if _active_world_container == null:
		return
	if c1 == _active_world_container or c2 == _active_world_container:
		world_container_modified.emit(_active_world_container)


func _restore_placement(container: _Container, placement: Dictionary) -> String:
	if container == null or placement.is_empty():
		return ""
	var item: Dictionary = placement.get("item", {})
	var p_uid := str(placement.get("uid", ""))
	var restored_uid := ""
	if container.mode == _Container.StorageMode.MODE_FIXED_SLOTS:
		var slot_idx := int(placement.get("slot_index", -1))
		if slot_idx >= 0:
			restored_uid = container.place_in_slot(slot_idx, item, p_uid)
		if restored_uid.is_empty():
			restored_uid = container.add_item(item, p_uid)
	else:
		var pos: Vector2i = placement.get("pos", Vector2i(-1, -1))
		var rot := bool(placement.get("rotated", false))
		if pos.x >= 0 and pos.y >= 0:
			restored_uid = container.place_at(item, pos, rot, p_uid)
		if restored_uid.is_empty():
			restored_uid = container.add_item(item, p_uid)
	if not restored_uid.is_empty():
		if bool(placement.get("pinned", false)):
			container.set_pinned(restored_uid, true)
		if bool(placement.get("locked", false)):
			container.set_locked(restored_uid, true)
	return restored_uid


func _hand_id_for_container(container: _Container) -> StringName:
	if container == _right_hand:
		return SLOT_RIGHT_HAND
	if container == _left_hand:
		return SLOT_LEFT_HAND
	return &""


## Pure read-only drop validation for UI previews (zero side effects).
## Returns: 0 = invalid, 1 = valid empty placement, 2 = valid 1-for-1 hot-swap.
func can_drop_or_swap(
	from_container: _Container,
	uid: String,
	to_container: _Container,
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> int:
	if from_container == null or to_container == null or uid.is_empty():
		return 0
	var src_p := from_container.get_placement(uid)
	if src_p.is_empty():
		return 0
	if from_container != to_container and from_container.is_locked(uid):
		return 0
	var moving_item: Dictionary = src_p["item"]

	if from_container == to_container:
		if from_container.mode == _Container.StorageMode.MODE_FIXED_SLOTS:
			var target_slot := target_pos.x
			if target_slot < 0 or target_slot >= from_container.max_items:
				return 0
			var src_slot := int(src_p.get("slot_index", -1))
			if src_slot == target_slot:
				return 1
			var ex_p := from_container.get_placement_in_slot(target_slot)
			if ex_p.is_empty():
				return 1
			return 0 if from_container.is_locked(str(ex_p["uid"])) else 2
		if target_pos.x < 0 or target_pos.y < 0:
			return 0
		if from_container.can_place_at(moving_item, target_pos, rotated, uid):
			return 1
		var same_overlaps := from_container.get_overlapping_uids(moving_item, target_pos, rotated, uid)
		if same_overlaps.size() == 1 and same_overlaps[0] != "__OOB__" and not from_container.is_locked(same_overlaps[0]):
			return 2
		return 0

	var target_hand := _hand_id_for_container(to_container)
	if target_hand != &"":
		if _is_hand_blocked_by_two_handed(target_hand):
			return 0
		if _ItemData.is_two_handed(moving_item):
			if bool(moving_item.get("requires_both_hands_empty", true)):
				if not are_both_hands_empty():
					return 0
			elif not _can_claim_two_handed(target_hand):
				return 0

	if not to_container.can_accept_item(moving_item):
		return 0

	if to_container.mode == _Container.StorageMode.MODE_FIXED_SLOTS and target_pos.x >= 0:
		var slot_idx := target_pos.x
		if slot_idx >= to_container.max_items:
			return 0
		var ex_p := to_container.get_placement_in_slot(slot_idx)
		if ex_p.is_empty():
			return 1
		var ex_uid := str(ex_p["uid"])
		var ex_item: Dictionary = ex_p["item"]
		if to_container.is_locked(ex_uid) or not from_container.can_accept_item(ex_item):
			return 0
		return 2

	if to_container.mode == _Container.StorageMode.MODE_GRID and target_pos.x >= 0 and target_pos.y >= 0:
		if to_container.can_place_at(moving_item, target_pos, rotated, ""):
			return 1
		var overlaps := to_container.get_overlapping_uids(moving_item, target_pos, rotated, "")
		if overlaps.size() == 1 and overlaps[0] != "__OOB__" and not to_container.is_locked(overlaps[0]):
			var disp_p := to_container.get_placement(overlaps[0])
			if not disp_p.is_empty() and from_container.can_accept_item(disp_p["item"] as Dictionary):
				return 2
		return 0

	return 1


## Moves an item between any two containers, supporting Dredge-style 1-for-1 single-overlap hot-swap!
## Guarantees atomic rollback if the displaced item cannot be seated (zero item loss).
## Returns {"ok": bool, "uid": String, "swapped_item": Dictionary}.
func drop_or_swap_item(
	from_container: _Container,
	uid: String,
	to_container: _Container,
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> Dictionary:
	if from_container == null or to_container == null or uid.is_empty():
		return {"ok": false}
	var src_p := from_container.get_placement(uid)
	if src_p.is_empty():
		return {"ok": false}
	if from_container != to_container and from_container.is_locked(uid):
		return {"ok": false, "reason": "source_locked"}
	var moving_item: Dictionary = src_p["item"]

	# Same container move/rotate/swap
	if from_container == to_container:
		if from_container.mode == _Container.StorageMode.MODE_FIXED_SLOTS:
			var target_slot := target_pos.x
			if target_slot < 0 or target_slot >= from_container.max_items:
				return {"ok": false}
			var src_slot := int(src_p.get("slot_index", -1))
			if src_slot == target_slot:
				return {"ok": false}
			if from_container.move_item(uid, Vector2i(target_slot, 0), false):
				_notify_world_container_modified(from_container)
				inventory_changed.emit()
				return {"ok": true, "uid": uid, "swapped_item": {}}
			var ex_p := from_container.get_placement_in_slot(target_slot)
			if ex_p.is_empty():
				return {"ok": false}
			var ex_uid := str(ex_p["uid"])
			if from_container.is_locked(ex_uid):
				return {"ok": false, "reason": "target_locked"}
			from_container.remove_from_slot(src_slot)
			from_container.remove_from_slot(target_slot)
			var p1 := from_container.place_in_slot(target_slot, moving_item, uid)
			var p2 := from_container.place_in_slot(src_slot, ex_p["item"] as Dictionary, ex_uid)
			if p1.is_empty() or p2.is_empty():
				if not p1.is_empty():
					from_container.remove_item_by_uid(p1)
				if not p2.is_empty():
					from_container.remove_item_by_uid(p2)
				_restore_placement(from_container, src_p)
				_restore_placement(from_container, ex_p)
				return {"ok": false, "reason": "swap_rollback"}
			if bool(src_p.get("pinned", false)):
				from_container.set_pinned(p1, true)
			if bool(ex_p.get("pinned", false)):
				from_container.set_pinned(p2, true)
			_notify_world_container_modified(from_container)
			inventory_changed.emit()
			return {"ok": true, "uid": p1, "swapped_item": {}}

		if target_pos.x < 0 or target_pos.y < 0:
			return {"ok": false}
		if from_container.move_item(uid, target_pos, rotated):
			_notify_world_container_modified(from_container)
			inventory_changed.emit()
			return {"ok": true, "uid": uid, "swapped_item": {}}
		# Try 1-for-1 hot-swap within same grid container (strictly rollback if displaced item cannot be reseated)
		if from_container.mode == _Container.StorageMode.MODE_GRID:
			var overlaps := from_container.get_overlapping_uids(moving_item, target_pos, rotated, uid)
			if overlaps.size() == 1 and overlaps[0] != "__OOB__" and not from_container.is_locked(overlaps[0]):
				var other_uid := overlaps[0]
				var other_p := from_container.get_placement(other_uid)
				from_container.remove_item_by_uid(uid)
				from_container.remove_item_by_uid(other_uid)
				var placed_uid := from_container.place_at(moving_item, target_pos, rotated, uid)
				if not placed_uid.is_empty():
					var reseat := from_container.place_at(other_p["item"] as Dictionary, src_p["pos"] as Vector2i, bool(other_p["rotated"]), other_uid)
					if reseat.is_empty():
						reseat = from_container.add_item(other_p["item"] as Dictionary, other_uid)
					if not reseat.is_empty():
						if bool(src_p.get("pinned", false)):
							from_container.set_pinned(placed_uid, true)
						if bool(other_p.get("pinned", false)):
							from_container.set_pinned(reseat, true)
						_notify_world_container_modified(from_container)
						inventory_changed.emit()
						return {"ok": true, "uid": placed_uid, "swapped_item": {}}
					from_container.remove_item_by_uid(placed_uid)
				# Full rollback so neither item is lost
				_restore_placement(from_container, src_p)
				_restore_placement(from_container, other_p)
		return {"ok": false, "reason": "swap_rollback"}

	# Check two-handed hand lock on target hand
	var target_hand := _hand_id_for_container(to_container)
	if target_hand != &"":
		if _is_hand_blocked_by_two_handed(target_hand):
			hands_busy.emit(moving_item.duplicate(true))
			return {"ok": false, "reason": "two_handed_blocked"}
		if _ItemData.is_two_handed(moving_item):
			if bool(moving_item.get("requires_both_hands_empty", true)):
				if not are_both_hands_empty():
					hands_busy.emit(moving_item.duplicate(true))
					return {"ok": false, "reason": "hands_busy"}
			elif not _can_claim_two_handed(target_hand):
				return {"ok": false, "reason": "two_handed_requires_free_hand"}

	# Cross-container fixed-slot drop or 1-for-1 swap
	if to_container.mode == _Container.StorageMode.MODE_FIXED_SLOTS and target_pos.x >= 0:
		var slot_idx := target_pos.x
		if slot_idx >= to_container.max_items or not to_container.can_accept_item(moving_item):
			return {"ok": false, "reason": "slot_rejected"}
		var ex_p := to_container.get_placement_in_slot(slot_idx)
		if ex_p.is_empty():
			var placed_uid := transfer_item(from_container, uid, to_container, Vector2i(slot_idx, 0), false)
			if placed_uid.is_empty():
				return {"ok": false}
			_refresh_two_handed_state()
			_notify_world_container_modified(from_container, to_container)
			inventory_changed.emit()
			return {"ok": true, "uid": placed_uid, "swapped_item": {}}
		var ex_uid := str(ex_p["uid"])
		var ex_item: Dictionary = ex_p["item"]
		if to_container.is_locked(ex_uid) or not from_container.can_accept_item(ex_item):
			return {"ok": false, "reason": "swap_rejected"}
		from_container.remove_item_by_uid(uid)
		to_container.remove_from_slot(slot_idx)
		var new_to_uid := to_container.place_in_slot(slot_idx, moving_item, uid)
		var new_from_uid := ""
		if not new_to_uid.is_empty():
			if from_container.mode == _Container.StorageMode.MODE_FIXED_SLOTS:
				var src_slot := int(src_p.get("slot_index", -1))
				if src_slot >= 0:
					new_from_uid = from_container.place_in_slot(src_slot, ex_item, ex_uid)
			if new_from_uid.is_empty():
				new_from_uid = from_container.add_item(ex_item, ex_uid)
		if new_to_uid.is_empty() or new_from_uid.is_empty():
			if not new_to_uid.is_empty():
				to_container.remove_item_by_uid(new_to_uid)
			if not new_from_uid.is_empty():
				from_container.remove_item_by_uid(new_from_uid)
			_restore_placement(from_container, src_p)
			_restore_placement(to_container, ex_p)
			return {"ok": false, "reason": "swap_rollback"}
		if bool(src_p.get("pinned", false)):
			to_container.set_pinned(new_to_uid, true)
		if bool(ex_p.get("pinned", false)):
			from_container.set_pinned(new_from_uid, true)
		_refresh_two_handed_state()
		_notify_world_container_modified(from_container, to_container)
		inventory_changed.emit()
		return {"ok": true, "uid": new_to_uid, "swapped_item": {}}

	# Cross-container grid hot-swap with atomic rollback on failure
	if to_container.mode == _Container.StorageMode.MODE_GRID and target_pos.x >= 0 and target_pos.y >= 0:
		var swap_res := to_container.place_or_swap_at(moving_item, target_pos, rotated, uid)
		if bool(swap_res.get("ok", false)):
			var placed_uid := str(swap_res.get("uid", ""))
			from_container.remove_item_by_uid(uid)
			var displaced: Dictionary = swap_res.get("swapped_item", {})
			var disp_p: Dictionary = swap_res.get("swapped_placement", {})
			if not displaced.is_empty():
				var disp_uid := str(swap_res.get("swapped_uid", ""))
				var reseated_uid := ""
				if from_container.mode == _Container.StorageMode.MODE_FIXED_SLOTS:
					var src_slot := int(src_p.get("slot_index", -1))
					if src_slot >= 0:
						reseated_uid = from_container.place_in_slot(src_slot, displaced, disp_uid)
				if reseated_uid.is_empty():
					reseated_uid = from_container.add_item(displaced, disp_uid)
				if reseated_uid.is_empty():
					# Rollback completely so the displaced item is never silently deleted
					to_container.remove_item_by_uid(placed_uid)
					_restore_placement(to_container, disp_p)
					_restore_placement(from_container, src_p)
					return {"ok": false, "reason": "swap_rollback"}
				if bool(disp_p.get("pinned", false)):
					from_container.set_pinned(reseated_uid, true)
				swap_res["swapped_item"] = {}
			if bool(src_p.get("pinned", false)):
				to_container.set_pinned(placed_uid, true)
			_refresh_two_handed_state()
			_notify_world_container_modified(from_container, to_container)
			inventory_changed.emit()
		return swap_res

	var new_uid := transfer_item(from_container, uid, to_container, target_pos, rotated)
	if not new_uid.is_empty():
		_refresh_two_handed_state()
		_notify_world_container_modified(from_container, to_container)
		inventory_changed.emit()
		return {"ok": true, "uid": new_uid, "swapped_item": {}}
	return {"ok": false}


func move_item_between(
	from_container_id: StringName,
	uid: String,
	to_container_id: StringName,
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> String:
	var src := get_storage_container(_normalize_container_id(from_container_id))
	var dst := get_storage_container(_normalize_container_id(to_container_id))
	var res := drop_or_swap_item(src, uid, dst, target_pos, rotated)
	return str(res.get("uid", "")) if bool(res.get("ok", false)) else ""


func transfer_item(
	from_container: _Container,
	uid: String,
	to_container: _Container,
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> String:
	if from_container == null or to_container == null or uid.is_empty():
		return ""
	var placement := from_container.get_placement(uid)
	if placement.is_empty():
		return ""
	var item: Dictionary = placement["item"]

	var new_uid := ""
	if to_container.mode == _Container.StorageMode.MODE_GRID and target_pos.x >= 0 and target_pos.y >= 0:
		new_uid = to_container.place_at(item, target_pos, rotated, uid)
	elif to_container.mode == _Container.StorageMode.MODE_FIXED_SLOTS and target_pos.x >= 0:
		new_uid = to_container.place_in_slot(target_pos.x, item, uid)
	else:
		new_uid = to_container.add_item(item, uid)

	if new_uid.is_empty():
		return ""

	if bool(placement.get("pinned", false)):
		to_container.set_pinned(new_uid, true)
	if bool(placement.get("locked", false)):
		to_container.set_locked(new_uid, true)
	from_container.remove_item_by_uid(uid)
	return new_uid


func open_world_container(container: _Container) -> void:
	if container == null:
		return
	if _active_world_container != null and _active_world_container != container:
		world_container_closed.emit(_active_world_container)
	_active_world_container = container
	world_container_opened.emit(container)
	inventory_changed.emit()


func close_world_container() -> void:
	if _active_world_container == null:
		return
	var prev := _active_world_container
	_active_world_container = null
	world_container_closed.emit(prev)
	inventory_changed.emit()


func update_world_container_proximity(player_pos: Vector3, container_pos: Vector3, close_radius: float = 2.6) -> bool:
	if _active_world_container == null:
		return false
	if player_pos.distance_to(container_pos) > close_radius:
		close_world_container()
		return true
	return false


func get_active_world_container() -> _Container:
	return _active_world_container


func get_overflow_tray() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for item in _overflow_tray:
		copy.append(item.duplicate(true))
	return copy


func commit_overflow_to_world() -> Array[Dictionary]:
	if _overflow_tray.is_empty():
		return []
	var dropped := get_overflow_tray()
	_overflow_tray.clear()
	items_dropped_to_world.emit(dropped)
	inventory_changed.emit()
	return dropped


## Safe quick-exit recovery for any item still held on cursor when HUD closes.
func recover_carried_item(item: Dictionary, source_container: _Container = null, origin_pos: Vector2i = Vector2i(-1, -1), origin_rot: bool = false) -> StringName:
	if item.is_empty():
		return &""
	if source_container != null:
		if source_container.mode == _Container.StorageMode.MODE_GRID and origin_pos.x >= 0 and origin_pos.y >= 0:
			if not source_container.place_at(item, origin_pos, origin_rot).is_empty():
				inventory_changed.emit()
				return source_container.container_id
		if not source_container.add_item(item).is_empty():
			inventory_changed.emit()
			return source_container.container_id
	var placed := add_item(item)
	if placed != &"":
		return placed
	_overflow_tray.append(item.duplicate(true))
	commit_overflow_to_world()
	return &"dropped_world"


func transfer_to_world_container(
	from_container_id: StringName,
	uid: String,
	world_container: _Container,
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> String:
	var src := get_storage_container(_normalize_container_id(from_container_id))
	if src == null or world_container == null:
		return ""
	var new_uid := transfer_item(src, uid, world_container, target_pos, rotated)
	if not new_uid.is_empty():
		_refresh_two_handed_state()
		_notify_world_container_modified(world_container)
		inventory_changed.emit()
	return new_uid


func transfer_from_world_container(
	world_container: _Container,
	uid: String,
	to_container_id: StringName = &"",
	target_pos: Vector2i = Vector2i(-1, -1),
	rotated: bool = false
) -> String:
	if world_container == null or uid.is_empty():
		return ""
	var placement := world_container.get_placement(uid)
	if placement.is_empty():
		return ""
	var item: Dictionary = placement["item"]

	if to_container_id != &"":
		var dst := get_storage_container(_normalize_container_id(to_container_id))
		if dst == null:
			return ""
		var new_uid := transfer_item(world_container, uid, dst, target_pos, rotated)
		if not new_uid.is_empty():
			_refresh_two_handed_state()
			_notify_world_container_modified(world_container)
			inventory_changed.emit()
		return new_uid

	for cid in _get_auto_add_order():
		var dst := get_storage_container(cid)
		if dst == null:
			continue
		var new_uid := transfer_item(world_container, uid, dst)
		if not new_uid.is_empty():
			_refresh_two_handed_state()
			_notify_world_container_modified(world_container)
			var slot_id := _resolve_public_slot_id(cid, dst, new_uid)
			item_added.emit(slot_id, item.duplicate(true))
			inventory_changed.emit()
			return new_uid

	inventory_full.emit(item.duplicate(true))
	return ""


func remove_item_by_uid(container_id: StringName, uid: String) -> Dictionary:
	var cid := _normalize_container_id(container_id)
	var container := get_storage_container(cid)
	if container == null:
		return {}
	var removed := container.remove_item_by_uid(uid)
	if not removed.is_empty():
		_refresh_two_handed_state()
		item_removed.emit(cid, removed.duplicate(true))
		inventory_changed.emit()
	return removed


func remove_item_by_id(item_id: String) -> Dictionary:
	if item_id.is_empty():
		return {}
	for cid in get_all_container_ids():
		var container := get_storage_container(cid)
		if container == null:
			continue
		var removed := container.remove_item_by_id(item_id)
		if not removed.is_empty():
			_refresh_two_handed_state()
			item_removed.emit(cid, removed.duplicate(true))
			inventory_changed.emit()
			return removed
	return {}


func remove_item(slot_id: StringName) -> Dictionary:
	var key := String(slot_id)
	if slot_id == SLOT_LEFT_HAND:
		var removed := _left_hand.remove_from_slot(0)
		if not removed.is_empty():
			_refresh_two_handed_state()
			item_removed.emit(SLOT_LEFT_HAND, removed.duplicate(true))
			inventory_changed.emit()
		return removed
	if slot_id == SLOT_RIGHT_HAND:
		var removed := _right_hand.remove_from_slot(0)
		if not removed.is_empty():
			_refresh_two_handed_state()
			item_removed.emit(SLOT_RIGHT_HAND, removed.duplicate(true))
			inventory_changed.emit()
		return removed
	if slot_id == SLOT_POCKET:
		var placements := _pocket.get_placements()
		if placements.is_empty():
			return {}
		var removed := _pocket.remove_item_by_uid(str(placements[0]["uid"]))
		if not removed.is_empty():
			item_removed.emit(SLOT_POCKET, removed.duplicate(true))
			inventory_changed.emit()
		return removed
	if (key.begins_with("strap_") or key.begins_with("belt_")) and _strap != null:
		var idx := int(key.get_slice("_", 1))
		var removed := _strap.remove_from_slot(idx)
		if not removed.is_empty():
			item_removed.emit(CONTAINER_STRAP, removed.duplicate(true))
			inventory_changed.emit()
		return removed
	if key.begins_with("bag_") and _bag != null:
		var idx := int(key.get_slice("_", 1))
		var placements := _bag.get_placements()
		if idx >= 0 and idx < placements.size():
			var removed := _bag.remove_item_by_uid(str(placements[idx]["uid"]))
			if not removed.is_empty():
				item_removed.emit(CONTAINER_BAG, removed.duplicate(true))
				inventory_changed.emit()
			return removed
	return {}


func has_item(item_id: String) -> bool:
	if item_id.is_empty():
		return false
	for cid in get_all_container_ids():
		var container := get_storage_container(cid)
		if container != null and container.has_item(item_id):
			return true
	if _strap != null and _ItemData.get_item_id(_strap.source_item) == item_id:
		return true
	if _bag != null and _ItemData.get_item_id(_bag.source_item) == item_id:
		return true
	return false


func get_item(slot_id: StringName) -> Dictionary:
	var key := String(slot_id)
	if slot_id == SLOT_LEFT_HAND:
		return _left_hand.get_item_in_slot(0)
	if slot_id == SLOT_RIGHT_HAND:
		return _right_hand.get_item_in_slot(0)
	if slot_id == SLOT_POCKET:
		var items := _pocket.get_items()
		return items[0] if not items.is_empty() else {}
	if (key.begins_with("strap_") or key.begins_with("belt_")) and _strap != null:
		var idx := int(key.get_slice("_", 1))
		return _strap.get_item_in_slot(idx)
	if key.begins_with("bag_") and _bag != null:
		var idx := int(key.get_slice("_", 1))
		var items := _bag.get_items()
		return items[idx] if (idx >= 0 and idx < items.size()) else {}
	return {}


func get_storage_container(container_id: StringName) -> _Container:
	var cid := _normalize_container_id(container_id)
	match cid:
		SLOT_RIGHT_HAND:
			return _right_hand
		SLOT_LEFT_HAND:
			return _left_hand
		SLOT_POCKET:
			return _pocket
		CONTAINER_STRAP:
			return _strap
		CONTAINER_BAG:
			return _bag
		&"world":
			return _active_world_container
		_:
			return null


func get_all_container_ids() -> Array[StringName]:
	var ids: Array[StringName] = [SLOT_LEFT_HAND, SLOT_RIGHT_HAND, SLOT_POCKET]
	if _strap != null:
		ids.append(CONTAINER_STRAP)
	if _bag != null:
		ids.append(CONTAINER_BAG)
	return ids


func has_container(kind: StringName) -> bool:
	var canonical := _ItemData.canonical_container_kind(kind)
	if canonical == CONTAINER_STRAP:
		return _strap != null
	if canonical == CONTAINER_BAG:
		return _bag != null
	return false


func get_container(kind: StringName) -> Dictionary:
	var canonical := _ItemData.canonical_container_kind(kind)
	if canonical == CONTAINER_STRAP and _strap != null:
		return _strap.source_item.duplicate(true)
	if canonical == CONTAINER_BAG and _bag != null:
		return _bag.source_item.duplicate(true)
	return {}


func get_container_slot_ids(kind: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var canonical := _ItemData.canonical_container_kind(kind)
	if canonical == CONTAINER_STRAP and _strap != null:
		for i: int in range(_strap.max_items):
			result.append(StringName("strap_%d" % i))
	elif canonical == CONTAINER_BAG and _bag != null:
		for i: int in range(_bag.get_total_cells()):
			result.append(StringName("bag_%d" % i))
	return result


func can_place_in_slot(slot_id: StringName, item: Dictionary) -> bool:
	var key := String(slot_id)
	if slot_id == SLOT_LEFT_HAND:
		return not _is_hand_blocked_by_two_handed(SLOT_LEFT_HAND) and _left_hand.can_accept_item(item)
	if slot_id == SLOT_RIGHT_HAND:
		return not _is_hand_blocked_by_two_handed(SLOT_RIGHT_HAND) and _right_hand.can_accept_item(item)
	if slot_id == SLOT_POCKET:
		return _pocket.can_accept_item(item)
	if (key.begins_with("strap_") or key.begins_with("belt_") or slot_id == CONTAINER_STRAP) and _strap != null:
		return _strap.can_accept_item(item)
	if (key.begins_with("bag_") or slot_id == CONTAINER_BAG) and _bag != null:
		return _bag.can_accept_item(item)
	return false


func find_item_slot(item_id: String) -> StringName:
	if item_id.is_empty():
		return &""
	if _left_hand.has_item(item_id):
		return SLOT_LEFT_HAND
	if _right_hand.has_item(item_id):
		return SLOT_RIGHT_HAND
	if _pocket.has_item(item_id):
		return SLOT_POCKET
	if _strap != null:
		var uid := _strap.find_uid_by_item_id(item_id)
		if not uid.is_empty():
			var p := _strap.get_placement(uid)
			return StringName("strap_%d" % int(p.get("slot_index", 0)))
	if _bag != null and _bag.has_item(item_id):
		return CONTAINER_BAG
	return &""


func serialize_state() -> Dictionary:
	var out := {
		"left_hand": _left_hand.serialize_sparse(),
		"right_hand": _right_hand.serialize_sparse(),
		"pocket": _pocket.serialize_sparse(),
	}
	if _strap != null:
		out["strap"] = {
			"source_item": _ItemData.to_json_safe_dict(_strap.source_item),
			"storage": _strap.serialize_sparse(),
		}
	if _bag != null:
		out["bag"] = {
			"source_item": _ItemData.to_json_safe_dict(_bag.source_item),
			"storage": _bag.serialize_sparse(),
		}
	return out


func deserialize_state(data: Dictionary) -> void:
	_reset_storage()
	if data.has("left_hand") and data["left_hand"] is Dictionary:
		_left_hand.deserialize_sparse(data["left_hand"] as Dictionary)
	if data.has("right_hand") and data["right_hand"] is Dictionary:
		_right_hand.deserialize_sparse(data["right_hand"] as Dictionary)
	if data.has("pocket") and data["pocket"] is Dictionary:
		_pocket.deserialize_sparse(data["pocket"] as Dictionary)
	if data.has("strap") and data["strap"] is Dictionary:
		var sdata: Dictionary = data["strap"]
		equip_container(CONTAINER_STRAP, sdata.get("source_item", {}) as Dictionary)
		if _strap != null and sdata.has("storage"):
			_strap.deserialize_sparse(sdata["storage"] as Dictionary)
	if data.has("bag") and data["bag"] is Dictionary:
		var bdata: Dictionary = data["bag"]
		equip_container(CONTAINER_BAG, bdata.get("source_item", {}) as Dictionary)
		if _bag != null and bdata.has("storage"):
			_bag.deserialize_sparse(bdata["storage"] as Dictionary)
	_refresh_two_handed_state()
	inventory_changed.emit()


func get_slot_snapshot() -> Dictionary:
	var slots_copy: Dictionary = {
		SLOT_LEFT_HAND: _left_hand.get_item_in_slot(0),
		SLOT_RIGHT_HAND: _right_hand.get_item_in_slot(0),
		SLOT_POCKET: _pocket.get_items()[0] if not _pocket.is_empty() else {},
	}
	var slot_order: Array[StringName] = [SLOT_LEFT_HAND, SLOT_RIGHT_HAND, SLOT_POCKET]
	var containers_copy: Dictionary = {}

	if _strap != null:
		var strap_slot_ids := get_container_slot_ids(CONTAINER_STRAP)
		for i: int in range(strap_slot_ids.size()):
			var sid := strap_slot_ids[i]
			slots_copy[sid] = _strap.get_item_in_slot(i)
			slot_order.append(sid)
		var strap_entry := {
			"item": _strap.source_item.duplicate(true),
			"slot_ids": strap_slot_ids,
			"extra_slots": _strap.max_items,
			"storage": _strap.to_snapshot(),
		}
		containers_copy[CONTAINER_STRAP] = strap_entry
		containers_copy[CONTAINER_BELT] = strap_entry

	if _bag != null:
		var bag_slot_ids := get_container_slot_ids(CONTAINER_BAG)
		var bag_items := _bag.get_items()
		for i: int in range(bag_slot_ids.size()):
			var sid := bag_slot_ids[i]
			slots_copy[sid] = bag_items[i] if i < bag_items.size() else {}
			slot_order.append(sid)
		containers_copy[CONTAINER_BAG] = {
			"item": _bag.source_item.duplicate(true),
			"slot_ids": bag_slot_ids,
			"extra_slots": _bag.get_total_cells(),
			"grid_size": _bag.grid_size,
			"model_id": _bag.model_id,
			"storage": _bag.to_snapshot(),
		}

	var total_items := _left_hand.get_item_count() + _right_hand.get_item_count() + _pocket.get_item_count()
	if _strap != null:
		total_items += _strap.get_item_count()
	if _bag != null:
		total_items += _bag.get_item_count()

	var storage_map: Dictionary = {
		SLOT_LEFT_HAND: _left_hand.to_snapshot(),
		SLOT_RIGHT_HAND: _right_hand.to_snapshot(),
		SLOT_POCKET: _pocket.to_snapshot(),
	}
	if _strap != null:
		storage_map[CONTAINER_STRAP] = _strap.to_snapshot()
	if _bag != null:
		storage_map[CONTAINER_BAG] = _bag.to_snapshot()

	var world_snapshot: Dictionary = _active_world_container.to_snapshot() if _active_world_container != null else {}

	return {
		"slots": slots_copy,
		"slot_order": slot_order,
		"containers": containers_copy,
		"storages": storage_map,
		"world_container": world_snapshot,
		"overflow_count": _overflow_tray.size(),
		"two_handed_owner": String(_two_handed_owner),
		"used_count": total_items,
		"capacity": slot_order.size(),
		"left_hand": _left_hand.get_item_in_slot(0),
		"right_hand": _right_hand.get_item_in_slot(0),
		"pocket": _pocket.get_items(),
		"strap_slots": _strap.to_snapshot().get("slots", []) if _strap != null else [],
		"belt_slots": _strap.to_snapshot().get("slots", []) if _strap != null else [],
		"bag_slots": _bag.get_items() if _bag != null else [],
	}


func get_snapshot() -> Dictionary:
	return get_slot_snapshot()


func clear_all() -> void:
	_reset_storage()
	inventory_changed.emit()


func _reset_storage() -> void:
	_left_hand = _Container.create_hand(SLOT_LEFT_HAND, "左手")
	_right_hand = _Container.create_hand(SLOT_RIGHT_HAND, "右手")
	_pocket = _Container.create_pocket()
	_strap = null
	_bag = null
	_active_world_container = null
	_overflow_tray.clear()
	_two_handed_owner = &""
	_last_drawn_strap_slot = -1


func _is_hand_blocked_by_two_handed(cid: StringName) -> bool:
	if _two_handed_owner == &"":
		return false
	return (cid == SLOT_LEFT_HAND or cid == SLOT_RIGHT_HAND) and cid != _two_handed_owner


func _can_claim_two_handed(target_hand: StringName) -> bool:
	var other := SLOT_LEFT_HAND if target_hand == SLOT_RIGHT_HAND else SLOT_RIGHT_HAND
	var other_c := get_storage_container(other)
	return other_c == null or other_c.is_empty()


func _prepare_two_handed_equip(target_hand: StringName) -> bool:
	var other := SLOT_LEFT_HAND if target_hand == SLOT_RIGHT_HAND else SLOT_RIGHT_HAND
	var other_c := get_storage_container(other)
	if other_c == null or other_c.is_empty():
		return true
	var p := other_c.get_placement_in_slot(0)
	if p.is_empty():
		return true
	for dst_id in [SLOT_POCKET, CONTAINER_STRAP, CONTAINER_BAG]:
		var dst := get_storage_container(dst_id)
		if dst != null and not transfer_item(other_c, str(p["uid"]), dst).is_empty():
			return true
	return false


func _refresh_two_handed_state() -> void:
	var r_item := _right_hand.get_item_in_slot(0)
	var l_item := _left_hand.get_item_in_slot(0)
	if not r_item.is_empty() and _ItemData.is_two_handed(r_item):
		_two_handed_owner = SLOT_RIGHT_HAND
	elif not l_item.is_empty() and _ItemData.is_two_handed(l_item):
		_two_handed_owner = SLOT_LEFT_HAND
	else:
		_two_handed_owner = &""


func _get_auto_add_order() -> Array[StringName]:
	var order: Array[StringName] = [SLOT_POCKET]
	if _strap != null:
		order.append(CONTAINER_STRAP)
	if _bag != null:
		order.append(CONTAINER_BAG)
	order.append(SLOT_RIGHT_HAND)
	order.append(SLOT_LEFT_HAND)
	return order


func _normalize_container_id(cid: StringName) -> StringName:
	if cid == CONTAINER_BELT:
		return CONTAINER_STRAP
	return cid


func _resolve_public_slot_id(cid: StringName, container: _Container, uid: String) -> StringName:
	if cid == CONTAINER_STRAP:
		var placement := container.get_placement(uid)
		return StringName("strap_%d" % int(placement.get("slot_index", 0)))
	return cid


func _resolve_model_id(item: Dictionary, fallback_model: String) -> String:
	var explicit := str(item.get("container_model", item.get("model_id", ""))).strip_edges()
	if not explicit.is_empty():
		return explicit
	var item_id := _ItemData.get_item_id(item)
	if not item_id.is_empty() and not _Container.get_preset(item_id).is_empty():
		return item_id
	return fallback_model


func _resolve_bag_grid_size(item: Dictionary, model_id: String) -> Vector2i:
	var explicit := _ItemData.parse_grid_size(item.get("container_grid_size", Vector2i.ZERO))
	if explicit.x > 0 and explicit.y > 0:
		return explicit
	var preset := _Container.get_preset(model_id)
	if not preset.is_empty() and preset.has("grid_size"):
		return preset["grid_size"] as Vector2i
	var requested := int(item.get("extra_slots", item.get("capacity", 0)))
	if requested > 0:
		return _grid_size_from_cell_count(requested)
	return DEFAULT_BAG_GRID


func _grid_size_from_cell_count(count: int) -> Vector2i:
	match count:
		1:
			return Vector2i(1, 1)
		2:
			return Vector2i(2, 1)
		3:
			return Vector2i(3, 1)
		4:
			return Vector2i(2, 2)
		6:
			return Vector2i(3, 2)
		8:
			return Vector2i(4, 2)
		9:
			return Vector2i(3, 3)
		12:
			return Vector2i(4, 3)
		16:
			return Vector2i(4, 4)
		20:
			return Vector2i(5, 4)
		_:
			var cols := int(ceil(sqrt(float(count))))
			var rows := int(ceil(float(count) / float(maxi(cols, 1))))
			return Vector2i(maxi(cols, 1), maxi(rows, 1))
