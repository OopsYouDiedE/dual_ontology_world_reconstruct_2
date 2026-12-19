class_name SlotInventory
extends Node
## Spatial & slot hybrid inventory controller incorporating:
##   - Right / Left hands (1 item each, <= 2x3) + Tab belt cycle + two-handed grip lock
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
var world_drop_query: Callable
var pending_world_drop: Variant

signal items_dropped_to_world(items: Array[Dictionary])
signal world_container_opened(container: _Container)
signal world_container_closed(container: _Container)
signal world_container_modified(container: _Container)
signal hands_swapped(left_item: Dictionary, right_item: Dictionary)
signal hands_auto_stowed(records: Array[Dictionary])
signal hands_auto_restored(records: Array[Dictionary])
signal hand_transition_feedback(event: Dictionary)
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
var _stowed_before_carry: Array[Dictionary] = []
var _active_hand_activity: StringName = &""
var _belt_light_node_ref: WeakRef = null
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
			# Explicit hand placement may stow a small off-hand item. Physical
			# carryables opt into the stricter requirement via their item metadata.
			if bool(normalized.get("requires_both_hands_empty", false)):
				if not are_both_hands_empty():
					hands_busy.emit(normalized.duplicate(true))
					return ""
			elif not container.can_place_in_slot(maxi(0, target_pos.x), normalized) or not _prepare_two_handed_equip(cid):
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


## Pure read-only evaluation of whether both hands can be auto-stowed into personal containers
## without mutating any storage or emitting signals.
## Returns {"ok": bool, "stowable": Array[Dictionary], "overflow": Array[Dictionary]}.
func can_prepare_hands_for_two_handed() -> Dictionary:
	var stowable: Array[Dictionary] = []
	var overflow: Array[Dictionary] = []
	var sim_containers: Dictionary = {
		SLOT_POCKET: _clone_container_for_simulation(_pocket),
		CONTAINER_BAG: _clone_container_for_simulation(_bag),
		CONTAINER_STRAP: _clone_container_for_simulation(_strap),
	}

	for hand_id in [SLOT_RIGHT_HAND, SLOT_LEFT_HAND]:
		var hand_c := get_storage_container(hand_id)
		if hand_c == null:
			continue
		var p := hand_c.get_placement_in_slot(0)
		if p.is_empty():
			continue
		var uid := str(p["uid"])
		var item: Dictionary = p["item"]
		if hand_c.is_locked(uid):
			overflow.append({
				"hand": hand_id,
				"uid": uid,
				"item": item.duplicate(true),
				"reason": "locked",
			})
			continue
		if _ItemData.is_two_handed(item):
			overflow.append({
				"hand": hand_id,
				"uid": uid,
				"item": item.duplicate(true),
				"reason": "two_handed",
			})
			continue

		var placed := false
		for dst_id in _get_stow_destination_order(item):
			var sim_dst: _Container = sim_containers.get(dst_id, null)
			if sim_dst == null:
				continue
			var sim_uid := sim_dst.add_item(item, uid)
			if not sim_uid.is_empty():
				var sim_p := sim_dst.get_placement(sim_uid)
				stowable.append({
					"hand": hand_id,
					"target_container": dst_id,
					"uid": sim_uid,
					"slot_index": int(sim_p.get("slot_index", -1)),
					"pos": sim_p.get("pos", Vector2i(-1, -1)) as Vector2i,
					"item": item.duplicate(true),
				})
				placed = true
				break

		if not placed:
			overflow.append({
				"hand": hand_id,
				"uid": uid,
				"item": item.duplicate(true),
				"reason": "no_space",
			})

	return {
		"ok": overflow.is_empty(),
		"stowable": stowable,
		"overflow": overflow,
	}


## Auto-stows held left/right hand items to free both hands for a two-handed carry.
## Prefer the bag for every item that fits, then the usual fallback slots.
## Records _stowed_before_carry snapshot and emits hands_auto_stowed.
## When allow_ground_fallback is true and personal storage is full, removes overflow items
## from hands and emits items_dropped_to_world so the caller can set them down nearby.
func prepare_hands_for_two_handed(allow_ground_fallback: bool = false) -> Dictionary:
	var stowed_records: Array[Dictionary] = []
	var stowed_to_strap: Array[Dictionary] = []
	var dropped_items: Array[Dictionary] = []
	var overflow_records: Array[Dictionary] = []

	if are_both_hands_empty():
		return {
			"ok": true,
			"stowed": stowed_records,
			"stowed_to_strap": stowed_to_strap,
			"dropped": dropped_items,
			"overflow": overflow_records,
		}

	if not allow_ground_fallback:
		var preview := can_prepare_hands_for_two_handed()
		if not bool(preview.get("ok", false)):
			var prev_overflow: Array = preview.get("overflow", [])
			for entry_var in prev_overflow:
				if entry_var is Dictionary:
					var entry: Dictionary = entry_var
					overflow_records.append(entry.duplicate(true))
			for entry in overflow_records:
				if str(entry.get("reason", "")) == "no_space":
					inventory_full.emit((entry.get("item", {}) as Dictionary).duplicate(true))
					break
			return {
				"ok": false,
				"stowed": stowed_records,
				"stowed_to_strap": stowed_to_strap,
				"dropped": dropped_items,
				"overflow": overflow_records,
			}

	var rollback_entries: Array[Dictionary] = []
	for hand_id in [SLOT_RIGHT_HAND, SLOT_LEFT_HAND]:
		var hand_c := get_storage_container(hand_id)
		if hand_c == null:
			continue
		var p := hand_c.get_placement_in_slot(0)
		if p.is_empty():
			continue
		var uid := str(p["uid"])
		var item: Dictionary = p["item"]
		if hand_c.is_locked(uid):
			overflow_records.append({
				"hand": hand_id,
				"uid": uid,
				"item": item.duplicate(true),
				"reason": "locked",
			})
			continue
		if _ItemData.is_two_handed(item):
			overflow_records.append({
				"hand": hand_id,
				"uid": uid,
				"item": item.duplicate(true),
				"reason": "two_handed",
			})
			continue

		var stowed_ok := false
		for dst_id in _get_stow_destination_order(item):
			var dst := get_storage_container(dst_id)
			if dst == null:
				continue
			var new_uid := transfer_item(hand_c, uid, dst)
			if not new_uid.is_empty():
				var dst_p := dst.get_placement(new_uid)
				var rec := {
					"hand": hand_id,
					"target_container": dst_id,
					"uid": new_uid,
					"slot_index": int(dst_p.get("slot_index", -1)),
					"pos": dst_p.get("pos", Vector2i(-1, -1)) as Vector2i,
					"item": item.duplicate(true),
				}
				stowed_records.append(rec)
				rollback_entries.append({
					"hand": hand_id,
					"target_container": dst_id,
					"uid": new_uid,
				})
				if dst_id == CONTAINER_STRAP:
					stowed_to_strap.append(rec.duplicate(true))
				stowed_ok = true
				break

		if not stowed_ok:
			if allow_ground_fallback:
				var removed := hand_c.remove_item_by_uid(uid)
				if not removed.is_empty():
					dropped_items.append(removed.duplicate(true))
					item_removed.emit(hand_id, removed.duplicate(true))
			else:
				overflow_records.append({
					"hand": hand_id,
					"uid": uid,
					"item": item.duplicate(true),
					"reason": "no_space",
				})

	# Transactional rollback if allow_ground_fallback is false and any hand failed unexpectedly
	if not allow_ground_fallback and not overflow_records.is_empty():
		for rb in rollback_entries:
			var rb_hand := get_storage_container(StringName(str(rb.get("hand", ""))))
			var rb_dst := get_storage_container(StringName(str(rb.get("target_container", ""))))
			var rb_uid := str(rb.get("uid", ""))
			if rb_hand != null and rb_dst != null and not rb_uid.is_empty():
				transfer_item(rb_dst, rb_uid, rb_hand, Vector2i(0, 0), false)
		stowed_records.clear()
		stowed_to_strap.clear()
		_refresh_two_handed_state()
		for entry in overflow_records:
			if str(entry.get("reason", "")) == "no_space":
				inventory_full.emit((entry.get("item", {}) as Dictionary).duplicate(true))
				break
		return {
			"ok": false,
			"stowed": stowed_records,
			"stowed_to_strap": stowed_to_strap,
			"dropped": dropped_items,
			"overflow": overflow_records,
		}

	if not stowed_records.is_empty():
		_stowed_before_carry = _duplicate_dict_array(stowed_records)
	elif not dropped_items.is_empty():
		_stowed_before_carry.clear()

	var belt_light_records := _filter_light_records(stowed_to_strap)
	var feedback_cue := _resolve_stow_feedback_cue(stowed_records, belt_light_records, dropped_items)
	var changed := (not stowed_records.is_empty()) or (not dropped_items.is_empty())
	if changed:
		_refresh_two_handed_state()
	if not stowed_records.is_empty():
		hands_auto_stowed.emit(_duplicate_dict_array(stowed_records))
		hand_transition_feedback.emit({
			"action": &"belt_mount" if not belt_light_records.is_empty() else &"auto_stow",
			"cue": feedback_cue,
			"reason": "ok",
			"activity_id": _active_hand_activity,
			"count": stowed_records.size(),
			"belt_light_count": belt_light_records.size(),
		})
	if not dropped_items.is_empty():
		items_dropped_to_world.emit(_duplicate_dict_array(dropped_items))
		hand_transition_feedback.emit({
			"action": &"fallback_drop",
			"cue": &"drop_thud",
			"reason": "no_space",
			"activity_id": _active_hand_activity,
			"count": dropped_items.size(),
			"belt_light_count": 0,
		})
	if changed:
		inventory_changed.emit()

	return {
		"ok": are_both_hands_empty(),
		"stowed": stowed_records,
		"stowed_to_strap": stowed_to_strap,
		"belt_light_records": belt_light_records,
		"has_belt_light": (not belt_light_records.is_empty()) or (not get_active_belt_light_item().is_empty()),
		"dropped": dropped_items,
		"overflow": overflow_records,
		"feedback_cue": feedback_cue,
		"reason": "ok" if are_both_hands_empty() else "blocked",
	}


## Prepares hands for mounting or operating a cross-prop activity (e.g., SwingProp,
## FoldingLadderProp, HandcartProp, SwivelChairProp). Reuses atomic hand-stowing so lit
## lanterns mount to the belt rather than dropping, and locks hand equips until dismount.
func prepare_hands_for_activity(activity_id: StringName, allow_ground_fallback: bool = false) -> Dictionary:
	if _active_hand_activity != &"" and activity_id != &"":
		if _active_hand_activity == activity_id:
			return {
				"ok": true,
				"stowed": [] as Array[Dictionary],
				"stowed_to_strap": [] as Array[Dictionary],
				"belt_light_records": [] as Array[Dictionary],
				"has_belt_light": not get_active_belt_light_item().is_empty(),
				"dropped": [] as Array[Dictionary],
				"overflow": [] as Array[Dictionary],
				"feedback_cue": &"",
				"reason": "already_active",
				"activity_id": _active_hand_activity,
			}
		hand_transition_feedback.emit({
			"action": &"blocked",
			"cue": &"hand_blocked",
			"reason": "activity_conflict",
			"activity_id": activity_id,
			"count": 0,
			"belt_light_count": 0,
		})
		return {
			"ok": false,
			"stowed": [] as Array[Dictionary],
			"stowed_to_strap": [] as Array[Dictionary],
			"belt_light_records": [] as Array[Dictionary],
			"has_belt_light": not get_active_belt_light_item().is_empty(),
			"dropped": [] as Array[Dictionary],
			"overflow": [] as Array[Dictionary],
			"feedback_cue": &"hand_blocked",
			"reason": "activity_conflict",
			"activity_id": activity_id,
			"active_activity": _active_hand_activity,
		}

	var prev_activity := _active_hand_activity
	var res := prepare_hands_for_two_handed(allow_ground_fallback)
	if bool(res.get("ok", false)) and activity_id != &"":
		_active_hand_activity = activity_id
	else:
		_active_hand_activity = prev_activity
		if not bool(res.get("ok", false)):
			var ov: Array = res.get("overflow", [])
			var block_reason := "no_space"
			if not ov.is_empty() and ov[0] is Dictionary:
				block_reason = str((ov[0] as Dictionary).get("reason", "no_space"))
			hand_transition_feedback.emit({
				"action": &"blocked",
				"cue": &"hand_blocked",
				"reason": block_reason,
				"activity_id": activity_id,
				"count": ov.size(),
				"belt_light_count": 0,
			})
	res["activity_id"] = _active_hand_activity if bool(res.get("ok", false)) else activity_id
	return res


func is_two_handed_active() -> bool:
	return _two_handed_owner != &""


func is_hand_activity_active() -> bool:
	return _active_hand_activity != &""


func get_active_hand_activity() -> StringName:
	return _active_hand_activity


func is_hands_locked_for_activity() -> bool:
	return _two_handed_owner != &"" or _active_hand_activity != &""


## Right is the dominant hand. Q, H, the preview and lock checks agree.
func active_hand_id() -> StringName:
	return SLOT_LEFT_HAND if _right_hand.is_empty() and not _left_hand.is_empty() else SLOT_RIGHT_HAND


## The right slot is the main hand. A lone ordinary off-hand item can still be placed.
## Special items opt into actions per hand. An unspecified role never falls back to dropping.
func hand_action(hand: StringName) -> StringName:
	var item := get_item(hand)
	if item.is_empty():
		return &""
	if not item.has("hand_actions"):
		return &"place"
	var actions: Dictionary = item.hand_actions
	var role := "main" if hand == SLOT_RIGHT_HAND or _ItemData.is_two_handed(item) else "off"
	return StringName(actions.get(role, "support"))


func active_hand_action() -> StringName:
	return hand_action(active_hand_id())


func is_active_hand_item_locked() -> bool:
	return get_storage_container(active_hand_id()).is_slot_locked(0)


func register_belt_light_source(light_node: Node3D) -> void:
	if light_node != null and is_instance_valid(light_node) and not light_node.is_queued_for_deletion():
		_belt_light_node_ref = weakref(light_node)
	else:
		_belt_light_node_ref = null


func clear_belt_light_source(light_node: Node3D = null) -> void:
	if light_node == null:
		_belt_light_node_ref = null
		return
	if _belt_light_node_ref != null:
		var cur: Variant = _belt_light_node_ref.get_ref()
		if cur == null or not is_instance_valid(cur) or cur == light_node:
			_belt_light_node_ref = null


## Returns the currently active belt-mounted lit Node3D (e.g., Lantern) if registered and emitting,
## so cross-prop systems can detect belt-mounted light sources.
func get_active_belt_light_source() -> Node3D:
	if _belt_light_node_ref != null:
		var ref_obj: Variant = _belt_light_node_ref.get_ref()
		if ref_obj is Node3D and is_instance_valid(ref_obj) and not (ref_obj as Node).is_queued_for_deletion():
			var node := ref_obj as Node3D
			var mounted_ok := true
			if node.has_method(&"is_belt_mounted"):
				mounted_ok = bool(node.call(&"is_belt_mounted"))
			var emitting_ok := true
			if node.has_method(&"is_light_emitting"):
				emitting_ok = bool(node.call(&"is_light_emitting"))
			elif node.get("is_on") is bool:
				emitting_ok = bool(node.get("is_on"))
			if mounted_ok and emitting_ok:
				return node
		else:
			_belt_light_node_ref = null
	if _strap != null:
		for p in _strap.get_placements():
			var item: Dictionary = p.get("item", {}) as Dictionary
			if not _is_light_source_item(item):
				continue
			for key in ["world_node", "prop_node", "node"]:
				var cand: Variant = item.get(key, null)
				if cand is Node3D and is_instance_valid(cand) and not (cand as Node).is_queued_for_deletion():
					return cand as Node3D
	return null


func get_active_belt_light_item() -> Dictionary:
	if _strap == null:
		return {}
	for p in _strap.get_placements():
		var item: Dictionary = p.get("item", {}) as Dictionary
		if _is_light_source_item(item):
			return item.duplicate(true)
	return {}


func is_item_stowed_in_strap(item_id: String) -> bool:
	if item_id.is_empty() or _strap == null:
		return false
	return _strap.has_item(item_id)


func has_stowed_carry_snapshot() -> bool:
	return not _stowed_before_carry.is_empty()


func clear_stowed_carry_snapshot() -> void:
	_stowed_before_carry.clear()
	_active_hand_activity = &""


## Restores items recorded in _stowed_before_carry back into their original hands once a
## two-handed carry or mounted activity ends. Uses two-pass priority: Pass 1 restores each
## untouched item to its original hand; Pass 2 falls back to the alternate empty hand if the
## player occupied the original hand during carry. Safely skips manually moved/locked items
## and never clears the snapshot if a two-handed item is still actively held.
func restore_stowed_hands() -> Array[Dictionary]:
	var restored: Array[Dictionary] = []
	if _two_handed_owner != &"":
		return restored

	var finished_activity := _active_hand_activity
	_active_hand_activity = &""

	if _stowed_before_carry.is_empty():
		return restored

	var pending := _duplicate_dict_array(_stowed_before_carry)
	_stowed_before_carry.clear()

	var valid_candidates: Array[Dictionary] = []
	for rec in pending:
		var hand_id := StringName(str(rec.get("hand", "")))
		var container_id := _normalize_container_id(StringName(str(rec.get("target_container", ""))))
		var uid := str(rec.get("uid", ""))
		if (hand_id != SLOT_LEFT_HAND and hand_id != SLOT_RIGHT_HAND) or uid.is_empty():
			continue

		var src_c := get_storage_container(container_id)
		if src_c == null:
			continue

		var placement := src_c.get_placement(uid)
		if placement.is_empty() or src_c.is_locked(uid):
			continue

		var current_item: Dictionary = placement["item"]
		var expected_item: Dictionary = rec.get("item", {}) as Dictionary
		var expected_item_id := _ItemData.get_item_id(expected_item)
		if not expected_item_id.is_empty() and _ItemData.get_item_id(current_item) != expected_item_id:
			continue

		if src_c.mode == _Container.StorageMode.MODE_FIXED_SLOTS:
			var expected_slot := int(rec.get("slot_index", -1))
			if expected_slot >= 0 and int(placement.get("slot_index", -1)) != expected_slot:
				continue
		else:
			var expected_pos_var: Variant = rec.get("pos", Vector2i(-1, -1))
			if expected_pos_var is Vector2i:
				var expected_pos: Vector2i = expected_pos_var
				if expected_pos.x >= 0 and expected_pos.y >= 0 and (placement.get("pos", Vector2i(-1, -1)) as Vector2i) != expected_pos:
					continue

		valid_candidates.append({
			"orig_hand": hand_id,
			"container_id": container_id,
			"uid": uid,
			"item": current_item.duplicate(true),
		})

	# Pass 1: restore to original hand first so items never steal each other's primary hand
	var deferred: Array[Dictionary] = []
	for cand in valid_candidates:
		var orig_hand := cand["orig_hand"] as StringName
		var hand_c := get_storage_container(orig_hand)
		if hand_c == null or not hand_c.is_empty() or _is_hand_blocked_by_two_handed(orig_hand):
			deferred.append(cand)
			continue
		var src_c := get_storage_container(cand["container_id"] as StringName)
		var uid := str(cand["uid"])
		if src_c == null:
			continue
		var restored_uid := transfer_item(src_c, uid, hand_c, Vector2i(0, 0), false)
		if not restored_uid.is_empty():
			restored.append({
				"hand": orig_hand,
				"original_hand": orig_hand,
				"used_fallback_hand": false,
				"from_container": cand["container_id"] as StringName,
				"uid": restored_uid,
				"item": (cand["item"] as Dictionary).duplicate(true),
			})

	# Pass 2: if original hand was occupied during carry, fall back to the alternate free hand
	for cand in deferred:
		var orig_hand := cand["orig_hand"] as StringName
		var alt_hand := SLOT_RIGHT_HAND if orig_hand == SLOT_LEFT_HAND else SLOT_LEFT_HAND
		var alt_c := get_storage_container(alt_hand)
		if alt_c == null or not alt_c.is_empty() or _is_hand_blocked_by_two_handed(alt_hand):
			continue
		var src_c := get_storage_container(cand["container_id"] as StringName)
		var uid := str(cand["uid"])
		if src_c == null or src_c.get_placement(uid).is_empty():
			continue
		var restored_uid := transfer_item(src_c, uid, alt_c, Vector2i(0, 0), false)
		if not restored_uid.is_empty():
			restored.append({
				"hand": alt_hand,
				"original_hand": orig_hand,
				"used_fallback_hand": true,
				"from_container": cand["container_id"] as StringName,
				"uid": restored_uid,
				"item": (cand["item"] as Dictionary).duplicate(true),
			})

	if not restored.is_empty():
		_refresh_two_handed_state()
		var used_fallback := false
		var restored_brass_light := false
		for r in restored:
			if bool(r.get("used_fallback_hand", false)):
				used_fallback = true
			if r.get("from_container", &"") == CONTAINER_STRAP and _is_light_source_item(r.get("item", {}) as Dictionary):
				restored_brass_light = true
		hands_auto_restored.emit(_duplicate_dict_array(restored))
		hand_transition_feedback.emit({
			"action": &"restore",
			"cue": &"brass_hook" if restored_brass_light else &"leather_strap",
			"reason": "fallback_hand" if used_fallback else "ok",
			"activity_id": finished_activity,
			"count": restored.size(),
			"belt_light_count": 1 if restored_brass_light else 0,
		})
		inventory_changed.emit()
	return restored


func set_quick_place_handler(handler: Callable) -> void:
	_quick_place_handler = handler


func clear_quick_place_handler() -> void:
	_quick_place_handler = Callable()


func has_quick_place_handler() -> bool:
	return _quick_place_handler.is_valid()


func try_quick_place_item(container: Variant, uid: String) -> bool:
	return has_quick_place_handler() and bool(_quick_place_handler.call(container, uid))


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


func stow_hand_item(hand_id: StringName = SLOT_RIGHT_HAND, fallback_other_hand: bool = true) -> String:
	if is_hands_locked_for_activity():
		return ""
	var cid := _normalize_container_id(hand_id)
	if cid != SLOT_RIGHT_HAND and cid != SLOT_LEFT_HAND:
		return ""
	var candidates: Array[StringName] = [cid]
	if fallback_other_hand:
		candidates.append(SLOT_LEFT_HAND if cid == SLOT_RIGHT_HAND else SLOT_RIGHT_HAND)

	var hand_c: _Container = null
	var p: Dictionary = {}
	for cand_id in candidates:
		var cand_c := get_storage_container(cand_id)
		if cand_c == null:
			continue
		var cand_p := cand_c.get_placement_in_slot(0)
		if not cand_p.is_empty():
			hand_c = cand_c
			p = cand_p
			break
	if hand_c == null or p.is_empty():
		return ""

	var uid := str(p["uid"])
	if hand_c.is_locked(uid):
		return ""
	var item: Dictionary = p["item"]
	if _ItemData.is_two_handed(item):
		return ""
	for dst_id: StringName in [CONTAINER_BAG, SLOT_POCKET, CONTAINER_STRAP]:
		var dst := get_storage_container(dst_id)
		if dst == null:
			continue
		var new_uid := transfer_item(hand_c, uid, dst)
		if not new_uid.is_empty():
			_prune_stowed_snapshot_uid(uid)
			_refresh_two_handed_state()
			var is_belt_light := (dst_id == CONTAINER_STRAP and _is_light_source_item(item))
			hand_transition_feedback.emit({
				"action": &"belt_mount" if is_belt_light else &"auto_stow",
				"cue": &"brass_hook" if is_belt_light else (&"leather_strap" if dst_id == CONTAINER_STRAP else &"cloth_pocket"),
				"reason": "ok",
				"activity_id": &"",
				"count": 1,
				"belt_light_count": 1 if is_belt_light else 0,
			})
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
		if world_drop_query.is_valid():
			pending_world_drop = world_drop_query.call(p.item)
			if pending_world_drop == null:
				return {}
		var removed := remove_item_by_uid(cand_id, uid)
		if not removed.is_empty():
			var dropped: Array[Dictionary] = [removed.duplicate(true)]
			items_dropped_to_world.emit(dropped)
		pending_world_drop = null
		return removed
	return {}


## Atomic O(1) Left <-> Right hand swap.
func swap_hands() -> bool:
	if is_hands_locked_for_activity():
		return false
	var left_p := _left_hand.get_placement_in_slot(0)
	var right_p := _right_hand.get_placement_in_slot(0)
	if left_p.is_empty() and right_p.is_empty():
		return false
	if left_p.get("locked", false) or right_p.get("locked", false):
		return false
	if not left_p.is_empty() and not _right_hand.can_accept_item(left_p.item):
		return false
	if not right_p.is_empty() and not _left_hand.can_accept_item(right_p.item):
		return false

	_left_hand.clear()
	_right_hand.clear()
	_restore_placement(_left_hand, right_p)
	_restore_placement(_right_hand, left_p)
	_refresh_two_handed_state()
	hands_swapped.emit(_left_hand.get_item_in_slot(0), _right_hand.get_item_in_slot(0))
	inventory_changed.emit()
	return true


## Cycle occupied waist slots. With a single tool, Tab holsters or draws it.
func cycle_main_hand() -> bool:
	if is_hands_locked_for_activity():
		return false
	var current := _right_hand.get_item_in_slot(0)
	if _strap == null or _strap.max_items <= 0 or (_strap.is_empty() and not _strap.can_accept_item(current)):
		return swap_hands()
	var vacant := -1
	for offset in range(1, _strap.max_items + 1):
		var index := (_last_drawn_strap_slot + offset) % _strap.max_items
		var entry := _strap.get_placement_in_slot(index)
		if entry.is_empty():
			if vacant < 0:
				vacant = index
		elif not entry.get("locked", false) and _right_hand.can_accept_item(entry.item):
			return quick_draw_strap_slot(index).ok
	if _strap.can_accept_item(current) and vacant >= 0:
		return quick_draw_strap_slot(vacant).ok
	return false


func quick_draw_strap_slot(slot_index: int) -> Dictionary:
	if _two_handed_owner != &"":
		return {"ok": false, "reason": "two_handed_active"}
	if _active_hand_activity != &"":
		hand_transition_feedback.emit({
			"action": &"blocked",
			"cue": &"hand_blocked",
			"reason": "activity_busy",
			"activity_id": _active_hand_activity,
			"count": 0,
			"belt_light_count": 0,
		})
		return {"ok": false, "reason": "activity_active"}
	if _strap == null or slot_index < 0 or slot_index >= _strap.max_items:
		return {"ok": false, "reason": "no_strap_slot"}

	var strap_p := _strap.get_placement_in_slot(slot_index)
	var hand_p := _right_hand.get_placement_in_slot(0)
	if strap_p.get("locked", false) or hand_p.get("locked", false):
		return {"ok": false, "reason": "item_locked"}
	if strap_p.is_empty() and hand_p.is_empty():
		return {"ok": false, "reason": "both_empty"}
	if not strap_p.is_empty() and not _right_hand.can_accept_item(strap_p.item):
		return {"ok": false, "reason": "wrong_hand"}
	var pass_left := not hand_p.is_empty() and not _strap.can_accept_item(hand_p.item)
	if pass_left and (strap_p.is_empty() or not _left_hand.is_empty() or not _left_hand.can_accept_item(hand_p.item)):
		return {"ok": false, "reason": "hand_occupied_no_space"}

	# Validate both destinations before changing either slot. Preserve UID and pin.
	var stow := strap_p.is_empty()
	var item: Dictionary = hand_p.item if stow else strap_p.item
	var action := "stow" if stow else ("draw" if hand_p.is_empty() else "swap")
	var duration := _ItemData.draw_time_for_size(_ItemData.get_grid_size(item))
	duration *= 0.85 if stow else (1.25 if action == "swap" else 1.0)
	if not hand_p.is_empty():
		_right_hand.remove_from_slot(0)
		hand_p.slot_index = 0 if pass_left else slot_index
	if not strap_p.is_empty():
		_strap.remove_from_slot(slot_index)
		strap_p.slot_index = 0
	_restore_placement(_right_hand, strap_p)
	_restore_placement(_left_hand if pass_left else _strap, hand_p)
	_last_drawn_strap_slot = -1 if stow else slot_index
	_refresh_two_handed_state()
	strap_draw_started.emit(slot_index, item.duplicate(true), duration, stow)
	inventory_changed.emit()
	return {"ok": true, "action": action, "draw_time": duration, "item": item}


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
		if dst == null or dst == from_container or _is_hand_blocked_by_two_handed(cid):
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
	if not _stowed_before_carry.is_empty():
		var stowed_ser: Array[Dictionary] = []
		for rec in _stowed_before_carry:
			var pos_v: Vector2i = rec.get("pos", Vector2i(-1, -1)) as Vector2i
			stowed_ser.append({
				"hand": String(rec.get("hand", &"")),
				"target_container": String(rec.get("target_container", &"")),
				"uid": str(rec.get("uid", "")),
				"slot_index": int(rec.get("slot_index", -1)),
				"pos": [pos_v.x, pos_v.y],
				"item": _ItemData.to_json_safe_dict(rec.get("item", {}) as Dictionary),
			})
		out["stowed_before_carry"] = stowed_ser
	if _active_hand_activity != &"":
		out["active_hand_activity"] = String(_active_hand_activity)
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
		var s_src: Variant = sdata.get("source_item", {})
		equip_container(CONTAINER_STRAP, s_src as Dictionary if s_src is Dictionary else {})
		if _strap != null and sdata.has("storage") and sdata["storage"] is Dictionary:
			_strap.deserialize_sparse(sdata["storage"] as Dictionary)
	if data.has("bag") and data["bag"] is Dictionary:
		var bdata: Dictionary = data["bag"]
		var b_src: Variant = bdata.get("source_item", {})
		equip_container(CONTAINER_BAG, b_src as Dictionary if b_src is Dictionary else {})
		if _bag != null and bdata.has("storage") and bdata["storage"] is Dictionary:
			_bag.deserialize_sparse(bdata["storage"] as Dictionary)
	if data.has("stowed_before_carry") and data["stowed_before_carry"] is Array:
		var seen_uids: Dictionary = {}
		var seen_hands: Dictionary = {}
		for raw_rec in (data["stowed_before_carry"] as Array):
			if not (raw_rec is Dictionary):
				continue
			var rec_d: Dictionary = raw_rec
			var hand_raw: Variant = rec_d.get("hand", "")
			var dst_raw: Variant = rec_d.get("target_container", "")
			var uid_raw: Variant = rec_d.get("uid", "")
			if not (hand_raw is String or hand_raw is StringName):
				continue
			if not (dst_raw is String or dst_raw is StringName):
				continue
			if not (uid_raw is String or uid_raw is StringName):
				continue
			var hand_id := StringName(str(hand_raw).strip_edges())
			var dst_id := _normalize_container_id(StringName(str(dst_raw).strip_edges()))
			var uid_s := str(uid_raw).strip_edges()
			if (hand_id != SLOT_LEFT_HAND and hand_id != SLOT_RIGHT_HAND) or uid_s.is_empty():
				continue
			if dst_id != SLOT_POCKET and dst_id != CONTAINER_BAG and dst_id != CONTAINER_STRAP:
				continue
			if seen_uids.has(uid_s) or seen_hands.has(hand_id):
				continue
			var dst_c := get_storage_container(dst_id)
			if dst_c == null or dst_c.get_placement(uid_s).is_empty():
				continue
			var pos_v := Vector2i(-1, -1)
			var raw_pos: Variant = rec_d.get("pos", null)
			if raw_pos is Array and (raw_pos as Array).size() >= 2:
				var pa: Array = raw_pos
				if (pa[0] is int or pa[0] is float) and (pa[1] is int or pa[1] is float):
					pos_v = Vector2i(int(pa[0]), int(pa[1]))
			elif raw_pos is Vector2i:
				pos_v = raw_pos
			var raw_item: Variant = rec_d.get("item", {})
			var item_d: Dictionary = _ItemData.normalize_dict(raw_item as Dictionary) if raw_item is Dictionary else {}
			seen_uids[uid_s] = true
			seen_hands[hand_id] = true
			_stowed_before_carry.append({
				"hand": hand_id,
				"target_container": dst_id,
				"uid": uid_s,
				"slot_index": int(rec_d.get("slot_index", -1)),
				"pos": pos_v,
				"item": item_d,
			})
	if data.has("active_hand_activity"):
		var raw_act: Variant = data.get("active_hand_activity", "")
		if raw_act is String or raw_act is StringName:
			var act_s := str(raw_act).strip_edges()
			if not act_s.is_empty():
				_active_hand_activity = StringName(act_s)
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
	_stowed_before_carry.clear()
	_active_hand_activity = &""
	_belt_light_node_ref = null
	_two_handed_owner = &""
	_last_drawn_strap_slot = -1


func _is_light_source_item(item: Dictionary) -> bool:
	return _has_any_tag(item, PackedStringArray(["lantern", "light_source"]))


func _filter_light_records(records: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in records:
		if _is_light_source_item(rec.get("item", {}) as Dictionary):
			out.append(rec.duplicate(true))
	return out


func _resolve_stow_feedback_cue(
	stowed_records: Array[Dictionary],
	belt_light_records: Array[Dictionary],
	dropped_items: Array[Dictionary]
) -> StringName:
	if not belt_light_records.is_empty():
		return &"brass_hook"
	for rec in stowed_records:
		if rec.get("target_container", &"") == CONTAINER_STRAP:
			return &"leather_strap"
	if not stowed_records.is_empty():
		return &"cloth_pocket"
	if not dropped_items.is_empty():
		return &"drop_thud"
	return &""


func _prune_stowed_snapshot_uid(uid: String) -> void:
	if uid.is_empty() or _stowed_before_carry.is_empty():
		return
	for i in range(_stowed_before_carry.size() - 1, -1, -1):
		if str(_stowed_before_carry[i].get("uid", "")) == uid:
			_stowed_before_carry.remove_at(i)


func _has_any_tag(item: Dictionary, wanted_tags: PackedStringArray) -> bool:
	var raw_tags: Variant = item.get("tags", null)
	if raw_tags is PackedStringArray:
		for tag in (raw_tags as PackedStringArray):
			if wanted_tags.has(tag.strip_edges().to_lower()):
				return true
	elif raw_tags is Array:
		for entry in (raw_tags as Array):
			if wanted_tags.has(str(entry).strip_edges().to_lower()):
				return true
	return false


func _get_stow_destination_order(item: Dictionary) -> Array[StringName]:
	if _is_light_source_item(item):
		return [CONTAINER_BAG, CONTAINER_STRAP, SLOT_POCKET]
	return [CONTAINER_BAG, SLOT_POCKET, CONTAINER_STRAP]


func _clone_container_for_simulation(src: _Container) -> _Container:
	if src == null:
		return null
	var clone := _Container.new(
		src.container_id,
		src.container_kind,
		src.mode,
		src.grid_size,
		src.max_items,
		src.max_item_size,
		src.display_name,
		src.model_id
	)
	clone.deserialize_sparse(src.serialize_sparse())
	return clone


func _duplicate_dict_array(src: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in src:
		out.append(entry.duplicate(true))
	return out


func _is_hand_blocked_by_two_handed(cid: StringName) -> bool:
	var is_hand := (cid == SLOT_LEFT_HAND or cid == SLOT_RIGHT_HAND)
	if not is_hand:
		return false
	if _active_hand_activity != &"":
		return true
	if _two_handed_owner == &"":
		return false
	return cid != _two_handed_owner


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
	if p.get("locked", false):
		return false
	for dst_id in _get_stow_destination_order(p["item"]):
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
