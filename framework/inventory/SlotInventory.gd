class_name SlotInventory
extends Node
## Slot-based inventory with fixed hand/pocket slots and expandable container equipment.
## Base slots:
##   - left_hand: 1 handheld slot (any item)
##   - right_hand: 1 handheld slot (any item)
##   - pocket: 1x1 slot (small items only: size_tag == "small" or grid_size == Vector2i(1, 1))
## Expandable containers:
##   - belt_attachment: equips waist pouch/attachment, adds +2 slots by default (belt_0, belt_1)
##   - bag: equips handbag/briefcase/backpack, adds +4 slots by default (bag_0..bag_3)

const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")

signal inventory_changed()
signal item_added(slot_id: StringName, item: Dictionary)
signal container_equipped(kind: StringName, container_item: Dictionary, extra_slots: int)
signal inventory_full(item: Dictionary)

const SLOT_LEFT_HAND: StringName = &"left_hand"
const SLOT_RIGHT_HAND: StringName = &"right_hand"
const SLOT_POCKET: StringName = &"pocket"

const CONTAINER_BELT: StringName = &"belt_attachment"
const CONTAINER_BAG: StringName = &"bag"

const DEFAULT_BELT_SLOTS: int = 2
const DEFAULT_BAG_SLOTS: int = 4

const BASE_SLOTS: Array[StringName] = [
	SLOT_LEFT_HAND,
	SLOT_RIGHT_HAND,
	SLOT_POCKET,
]

var _slots: Dictionary = {}
var _slot_order: Array[StringName] = []
var _containers: Dictionary = {}


func _init() -> void:
	_reset_storage()


func add_item(item: Dictionary) -> StringName:
	if item.is_empty():
		return &""

	var normalized: Dictionary = _ItemData.normalize_dict(item)
	var container_kind: StringName = _ItemData.get_container_kind(normalized)
	if container_kind == CONTAINER_BELT or container_kind == CONTAINER_BAG:
		var added := equip_container(container_kind, normalized)
		return container_kind if added > 0 else &""

	var target_slot := _find_best_empty_slot(normalized)
	if target_slot == &"":
		inventory_full.emit(normalized.duplicate(true))
		return &""

	_slots[target_slot] = normalized
	item_added.emit(target_slot, normalized.duplicate(true))
	inventory_changed.emit()
	return target_slot


func equip_container(kind: StringName, container_item: Dictionary) -> int:
	if kind != CONTAINER_BELT and kind != CONTAINER_BAG:
		push_warning("SlotInventory: unsupported container kind '%s'" % String(kind))
		return 0

	var normalized: Dictionary = _ItemData.normalize_dict(container_item)
	var extra_slots := _resolve_container_slots(kind, normalized)
	normalized["container_kind"] = String(kind)
	normalized["extra_slots"] = extra_slots

	var preserved_items: Array[Dictionary] = []
	if _containers.has(kind):
		var old_entry: Dictionary = _containers[kind]
		var old_slot_ids: Array = old_entry.get("slot_ids", [])
		for old_slot_id in old_slot_ids:
			var key := StringName(old_slot_id)
			var existing: Dictionary = _slots.get(key, {})
			if not existing.is_empty():
				preserved_items.append(existing)
			_slots.erase(key)

	var prefix := _container_slot_prefix(kind)
	var new_slot_ids: Array[StringName] = []
	for i in range(extra_slots):
		var slot_id := StringName("%s_%d" % [prefix, i])
		new_slot_ids.append(slot_id)
		_slots[slot_id] = {}

	_containers[kind] = {
		"item": normalized,
		"slot_ids": new_slot_ids,
		"extra_slots": extra_slots,
	}
	_rebuild_slot_order()

	# Re-seat previously stored items if a container was replaced/upgraded.
	for i in range(preserved_items.size()):
		if i < new_slot_ids.size():
			_slots[new_slot_ids[i]] = preserved_items[i]
		else:
			var fallback := _find_best_empty_slot(preserved_items[i])
			if fallback != &"":
				_slots[fallback] = preserved_items[i]

	container_equipped.emit(kind, normalized.duplicate(true), extra_slots)
	inventory_changed.emit()
	return extra_slots


func remove_item(slot_id: StringName) -> Dictionary:
	if not _slots.has(slot_id):
		return {}
	var current: Dictionary = _slots[slot_id]
	if current.is_empty():
		return {}
	var removed := current.duplicate(true)
	_slots[slot_id] = {}
	inventory_changed.emit()
	return removed


func has_item(item_id: String) -> bool:
	if item_id.is_empty():
		return false
	for slot_id in _slot_order:
		var slot_item: Dictionary = _slots.get(slot_id, {})
		if not slot_item.is_empty() and _ItemData.get_item_id(slot_item) == item_id:
			return true
	for kind in _containers.keys():
		var container_entry: Dictionary = _containers[kind]
		var container_item: Dictionary = container_entry.get("item", {})
		if not container_item.is_empty() and _ItemData.get_item_id(container_item) == item_id:
			return true
	return false


func get_slot_snapshot() -> Dictionary:
	var slots_copy: Dictionary = {}
	var used_count := 0
	for slot_id in _slot_order:
		var slot_item: Dictionary = _slots.get(slot_id, {})
		if not slot_item.is_empty():
			used_count += 1
		slots_copy[slot_id] = slot_item.duplicate(true)

	var containers_copy: Dictionary = {}
	for kind in _containers.keys():
		var entry: Dictionary = _containers[kind]
		var slot_ids_copy: Array[StringName] = []
		for sid in entry.get("slot_ids", []):
			slot_ids_copy.append(StringName(sid))
		containers_copy[kind] = {
			"item": (entry.get("item", {}) as Dictionary).duplicate(true),
			"slot_ids": slot_ids_copy,
			"extra_slots": int(entry.get("extra_slots", 0)),
		}

	return {
		"slots": slots_copy,
		"slot_order": _slot_order.duplicate(),
		"containers": containers_copy,
		"used_count": used_count,
		"capacity": _slot_order.size(),
	}


func clear_all() -> void:
	_reset_storage()
	inventory_changed.emit()


func get_item(slot_id: StringName) -> Dictionary:
	if not _slots.has(slot_id):
		return {}
	return (_slots[slot_id] as Dictionary).duplicate(true)


func has_container(kind: StringName) -> bool:
	return _containers.has(kind)


func get_container(kind: StringName) -> Dictionary:
	if not _containers.has(kind):
		return {}
	return (_containers[kind].get("item", {}) as Dictionary).duplicate(true)


func get_container_slot_ids(kind: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if not _containers.has(kind):
		return result
	for sid in _containers[kind].get("slot_ids", []):
		result.append(StringName(sid))
	return result


func can_place_in_slot(slot_id: StringName, item: Dictionary) -> bool:
	if not _slots.has(slot_id):
		return false
	if slot_id == SLOT_POCKET:
		return _ItemData.is_small_item(item)
	return true


func find_item_slot(item_id: String) -> StringName:
	if item_id.is_empty():
		return &""
	for slot_id in _slot_order:
		var slot_item: Dictionary = _slots.get(slot_id, {})
		if not slot_item.is_empty() and _ItemData.get_item_id(slot_item) == item_id:
			return slot_id
	return &""


func _reset_storage() -> void:
	_slots.clear()
	_containers.clear()
	for slot_id in BASE_SLOTS:
		_slots[slot_id] = {}
	_rebuild_slot_order()


func _rebuild_slot_order() -> void:
	_slot_order.clear()
	for slot_id in BASE_SLOTS:
		_slot_order.append(slot_id)
	for kind in [CONTAINER_BELT, CONTAINER_BAG]:
		if _containers.has(kind):
			for sid in _containers[kind].get("slot_ids", []):
				_slot_order.append(StringName(sid))


func _find_best_empty_slot(item: Dictionary) -> StringName:
	for slot_id in _slot_order:
		var current: Dictionary = _slots.get(slot_id, {})
		if not current.is_empty():
			continue
		if can_place_in_slot(slot_id, item):
			return slot_id
	return &""


func _resolve_container_slots(kind: StringName, container_item: Dictionary) -> int:
	var requested := int(container_item.get("extra_slots", container_item.get("capacity", 0)))
	if requested > 0:
		return requested
	if kind == CONTAINER_BELT:
		return DEFAULT_BELT_SLOTS
	if kind == CONTAINER_BAG:
		return DEFAULT_BAG_SLOTS
	return 0


func _container_slot_prefix(kind: StringName) -> String:
	if kind == CONTAINER_BELT:
		return "belt"
	if kind == CONTAINER_BAG:
		return "bag"
	return String(kind)
