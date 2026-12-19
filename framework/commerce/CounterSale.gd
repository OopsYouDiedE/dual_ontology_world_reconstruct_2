extends RefCounted
## A finite-stock sale session. Player SlotInventory remains authoritative.
signal sale_committed(result: Dictionary)
const ItemData := preload("res://framework/inventory/InventoryItemData.gd")
var balance_fen: int:
	get: return _fen
var _fen: int
var _listings: Dictionary
var _inventory: SlotInventory
var _selling := false

func _init(inventory: SlotInventory, initial_fen: int, rows: Dictionary) -> void:
	_inventory = inventory
	_fen = maxi(initial_fen, 0)
	_listings = rows.duplicate(true)

func list_offers() -> Dictionary:
	return _listings.duplicate(true)

func sell(sku: StringName) -> Dictionary:
	if _selling:
		return {"ok": false, "reason": &"busy"}
	if not is_instance_valid(_inventory):
		return {"ok": false, "reason": &"no_inventory"}
	var row: Dictionary = _listings.get(sku, {})
	var item: Dictionary = row.get("item", {})
	if row.is_empty() or item.is_empty() or int(row.get("price_fen", 0)) <= 0:
		return {"ok": false, "reason": &"unknown"}
	if ItemData.is_container_equipment(item) or ItemData.is_two_handed(item):
		return {"ok": false, "reason": &"unsupported_item"}
	if int(row.get("stock", 0)) <= 0:
		return {"ok": false, "reason": &"sold_out"}
	var amount := int(row["price_fen"])
	if amount > _fen:
		return {"ok": false, "reason": &"insufficient_funds"}
	_selling = true
	# Ordinary SlotInventory.add_item mutates no storage on failure, but emits
	# synchronous signals. Defer exposure until wallet and stock agree with inventory.
	var already_muted := _inventory.is_blocking_signals()
	_inventory.set_block_signals(true)
	var slot := _inventory.add_item(item)
	_inventory.set_block_signals(already_muted)
	if slot.is_empty():
		_selling = false
		return {"ok": false, "reason": &"no_room"}
	_fen -= amount
	row["stock"] = int(row["stock"]) - 1
	var receipt := {"ok": true, "sku": sku, "price_fen": amount, "balance_fen": _fen, "stock": row["stock"], "slot": slot}
	if not already_muted:
		_inventory.item_added.emit(slot, ItemData.normalize_dict(item).duplicate(true))
		_inventory.inventory_changed.emit()
	sale_committed.emit(receipt.duplicate(true))
	_selling = false
	return receipt
