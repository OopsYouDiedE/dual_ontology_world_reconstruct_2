extends "res://interactables/InteractableTest.gd"

const GridTableScript := preload("res://interactables/furniture/grid_table/GridTable.gd")
const CrateScript := preload("res://interactables/furniture/crate/Crate.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
@onready var _table: GridTableScript = $GridTable
var _surface: Node
var _last_feedback := ""


func _on_level_ready() -> void:
	_surface = _interface.bind_surface(_table)
	_table.configure_table_interactable("enter_grid_table", "[ID:grid_table_title]", "[ID:grid_table_verb]",
		"grid_table", true, Vector3(0, _table.table_height + 0.07, 0))
	_update_hud()


func get_table() -> GridTableScript:
	return _table


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "enter_grid_table":
		if is_instance_valid(_cargo) and not _cargo.is_table_placeable():
			runtime.toast("大箱只能放在地面，按 Q 放下")
			return
		_enter_placing_mode()
	elif action_id.begins_with("pickup_table_item::"):
		var obj := instance_from_id(int(action_id.get_slice("::", 1))) as Node3D
		if is_instance_valid(obj) and _table.is_ancestor_of(obj):
			pickup_object_from_table(obj)
	else:
		_carry_cargo(action_id)


func _build_prop_node(item: Dictionary) -> Node3D:
	if not is_instance_valid(_cargo) or _cargo != _player.held_two_handed or item.get("prop_instance_id") != _cargo.get_instance_id():
		return null
	_cargo = null
	return _player.release_two_handed()


func _rollback_surface_prop(prop: Node3D) -> void:
	_cargo = prop as CrateScript
	_cargo.set_carried_state(true)
	_player.hold_two_handed(_cargo)


func _pickup_large_prop(obj: Node3D, item: Dictionary) -> Dictionary:
	if _player.is_carrying_two_handed() or not obj is CrateScript or not _table.is_ancestor_of(obj):
		return {"ok": false, "reason": "hands_busy"}
	_prepare_hands_for_two_handed()
	var hand := SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND
	var uid: String = _inventory.add_item_to_container(hand, item)
	if uid.is_empty() or not _table.remove_object(obj, false):
		if not uid.is_empty():
			_inventory.remove_item_by_uid(hand, uid)
		_restore_stowed_hands()
		return {"ok": false, "reason": "pickup_failed"}
	_rollback_surface_prop(obj)
	return {"ok": true, "slot_id": hand, "item_id": ITEM_DATA_SCRIPT.get_item_id(item)}


func _attach_table_item_interactable(prop: Node3D, _item: Dictionary) -> void:
	var inter: Node = prop.get_interactable()
	inter.action_id = "pickup_table_item::%s" % prop.get_instance_id()
	inter.verb_zh = "拾取"
	inter.verb_en = "Pick up"
	inter.enabled = true


func surface_hint() -> String:
	return _surface.hint()


func _enter_placing_mode() -> void:
	_surface._enter_placing_mode()


func _exit_placing_mode() -> void:
	_surface._exit_placing_mode()


func compute_focus_camera_transform(inventory_open := false) -> Transform3D:
	return _surface.compute_focus_camera_transform(inventory_open)


func is_inventory_menu_open() -> bool:
	return _surface.is_inventory_menu_open()


func get_inventory_ui_left_x() -> float:
	return _surface.get_inventory_ui_left_x()


func get_active_hand_placement() -> Dictionary:
	return _surface.get_active_hand_placement()


func rotate_held_item() -> int:
	return _surface.rotate_held_item()


func place_held_item_at_cell(cell: Vector2i, angle_deg: float = -1.0) -> Dictionary:
	return _surface.place_held_item_at_cell(cell, angle_deg)


func quick_place_from_inventory(container_or_id: Variant, uid: String) -> Dictionary:
	return _surface.quick_place_from_inventory(container_or_id, uid)


func place_inventory_item_at_cell(container_or_id: Variant, uid: String, cell: Vector2i, angle_deg: float = 0.0) -> Dictionary:
	return _surface.place_inventory_item_at_cell(container_or_id, uid, cell, angle_deg)


func pickup_object_from_table(obj: Node3D) -> Dictionary:
	return _surface.pickup_object_from_table(obj)


func _update_hud() -> void:
	if not is_instance_valid(_surface) or not is_instance_valid(_status_label):
		return
	var hand := get_active_hand_placement()
	var held := "空手" if hand.is_empty() else ITEM_DATA_SCRIPT.get_display_name(hand.item)
	_status_label.text = "桌面    %d × %d 格    ·    已放置 %d 件\n手持    %s    ·    %d°\n%s" % [
		_table.grid_cols, _table.grid_rows, _table.get_placed_count(), held, _surface._rot_deg,
		_surface._last_feedback if _surface._placing_mode else _last_feedback,
	]
