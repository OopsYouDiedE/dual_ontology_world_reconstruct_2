extends "res://interactables/InteractableTest.gd"

const DresserDrawerScript := preload("res://interactables/furniture/dresser_drawer/DresserDrawer.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")

@onready var _drawer: DresserDrawerScript = $DresserDrawer
var _placement: Node


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_dresser_drawer",
		"title": "Dresser Drawer Test",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func _on_level_ready() -> void:
	_placement = _interface.bind_drawer(_drawer)
	_seed_initial_inventory_items()

	_drawer.configure_interactable("toggle_drawer", _drawer.title_key, _drawer.verb_key, "dresser_drawer", true, Vector3(0.0, 0.62, 0.25))
	_drawer.drawer_state_changed.connect(_on_drawer_state_changed)
	_drawer.contents_changed.connect(_on_contents_changed)
	_drawer.set_open(false, true)
	_seed_initial_drawer_items()

	if is_instance_valid(_player):
		_player.allow_gaze_lower = false
		_player.pitch = deg_to_rad(-18.0)
	_update_hud()


func _seed_initial_inventory_items() -> void:
	if not is_instance_valid(_inventory):
		return
	var bag_item := _ItemData.make_item(
		"leather_satchel",
		"皮质挎包",
		_ItemData.SIZE_LARGE,
		Vector2i(2, 2),
		"bag",
		9,
		"容量 3 × 3 格",
		"detective_bag",
		Vector2i(3, 3)
	)
	_inventory.call("equip_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, bag_item)

	var key_item := _ItemData.make_item("brass_key", "黄铜钥匙", _ItemData.SIZE_SMALL, Vector2i(1, 1), "", 0, "柜门钥匙")
	key_item["category"] = "key"
	var watch_item := _ItemData.make_item("pocket_watch", "怀表", _ItemData.SIZE_SMALL, Vector2i(1, 1), "", 0, "停在 11:45")
	watch_item["category"] = "tool"
	var ledger_item := _ItemData.make_item("field_ledger", "调查笔记", _ItemData.SIZE_MEDIUM, Vector2i(2, 1), "", 0, "带横线的笔记本")
	ledger_item["category"] = "document"
	var vial_item := _ItemData.make_item("ether_vial", "乙醚瓶", _ItemData.SIZE_MEDIUM, Vector2i(1, 2), "", 0, "琥珀色玻璃瓶")
	vial_item["category"] = "consumable"

	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, key_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, watch_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, ledger_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_POCKET, vial_item)


func _seed_initial_drawer_items() -> void:
	if not is_instance_valid(_drawer):
		return
	var seal_item := _ItemData.make_item("wax_seal", "火漆印章", _ItemData.SIZE_SMALL, Vector2i(1, 1), "", 0, "学院黄铜印章")
	seal_item["category"] = "key"
	var tube_item := _ItemData.make_item("blueprint_tube", "图纸筒", _ItemData.SIZE_MEDIUM, Vector2i(2, 1), "", 0, "卷起的平面图")
	tube_item["category"] = "document"
	_drawer.place_inventory_item(seal_item, 0, 0, false, 0.075)
	_drawer.place_inventory_item(tube_item, 2, 1, false, 0.070)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "toggle_drawer":
		if not _drawer.is_open:
			_drawer.set_open(true, false)
			_placement._enter_gaze_mode()
		else:
			_drawer.set_open(false, false)
			_exit_gaze_mode()


func get_status_panel_rect() -> Rect2:
	if is_instance_valid(_status_panel) and _status_panel.visible:
		return _status_panel.get_global_rect()
	return Rect2()


func _exit_gaze_mode() -> void:
	_placement._exit_gaze_mode()


func get_inventory_panel_rect() -> Rect2:
	return _placement.get_inventory_panel_rect()


func get_inventory_left_edge_px() -> float:
	return _placement.get_inventory_left_edge_px()


func get_reserved_right_fraction() -> float:
	return _placement.get_reserved_right_fraction()


func get_inventory_total_item_count() -> int:
	return _placement.get_inventory_total_item_count()


func is_dragging_item() -> bool:
	return _placement.is_dragging_item()


func get_inventory_item_screen_center(container_id: StringName, uid: String) -> Vector2:
	return _placement.get_inventory_item_screen_center(container_id, uid)


func get_drawer_item_screen_center(item_id: int) -> Vector2:
	return _placement.get_drawer_item_screen_center(item_id)


func get_drawer_cell_screen_center(col: int, row: int) -> Vector2:
	return _placement.get_drawer_cell_screen_center(col, row)


func quick_deposit_from_inventory(source_container: _Container, uid: String) -> bool:
	return _placement.quick_deposit_from_inventory(source_container, uid)


func quick_take_to_inventory(drawer_item_id: int) -> bool:
	return _placement.quick_take_to_inventory(drawer_item_id)


func _unhandled_input(event: InputEvent) -> void:
	if not _placement._gazing_drawer or _placement._press_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		match key_code:
			KEY_1:
				var ok := _drawer.place_proxy_block(Vector2i(1, 1), Color(0.76, 0.58, 0.24), "1x1 Block", 0.080)
				_placement._last_action = "已放入 1x1 占用块" if ok else "空间不足：无法放入 1x1"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_2:
				var ok := _drawer.place_proxy_block(Vector2i(2, 1), Color(0.24, 0.52, 0.72), "2x1 Block", 0.075)
				_placement._last_action = "已放入 2x1 占用块" if ok else "空间不足：无法放入 2x1"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_3:
				var ok := _drawer.place_proxy_block(Vector2i(2, 2), Color(0.68, 0.28, 0.24), "2x2 Block", 0.090)
				_placement._last_action = "已放入 2x2 占用块" if ok else "空间不足：无法放入 2x2"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_X:
				var ok := _drawer.remove_last_item()
				_placement._last_action = "已取出最后一个物体" if ok else "抽屉已空"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_C:
				_drawer.clear_items()
				_placement._last_action = "已清空抽屉内部"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_7:
				_resize_preset(4, 3, 0.65, 0.14, "小床头柜 4x3 (H=0.65m)")
				get_viewport().set_input_as_handled()
			KEY_8:
				_resize_preset(5, 4, 0.78, 0.15, "标准单抽柜 5x4 (H=0.78m)")
				get_viewport().set_input_as_handled()
			KEY_9:
				_resize_preset(7, 5, 0.92, 0.18, "宽储物柜 7x5 (H=0.92m)")
				get_viewport().set_input_as_handled()


func _resize_preset(cols: int, rows: int, cab_h: float, drw_h: float, title_txt: String) -> void:
	_placement._cancel_press_and_drag()
	_drawer.resize_cabinet(cols, rows, cab_h, drw_h)
	_seed_initial_drawer_items()
	if _placement._gazing_drawer:
		_placement._refresh_gaze_camera()
	_placement._last_action = "已调整木柜尺寸: " + title_txt
	_update_hud()


func _on_drawer_state_changed(open: bool) -> void:
	_placement._last_action = "抽屉已拉开 (高俯角 %.0f°)" % _drawer.get_inspect_pitch_deg() if open else "抽屉已合上"
	_update_hud()


func _on_contents_changed(_item_count: int, _occupied: int, _total: int) -> void:
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var total: int = _drawer.grid_cols * _drawer.grid_rows
	var occ: int = _drawer.get_occupied_cell_count()
	var lines: PackedStringArray = []
	lines.append("抽屉交互测试 | [E] 抽拉 | 短按单击: 一键放取 | 长按拖拽: 精准落位 ([R] 旋转) | [右键/Esc] 退出")
	lines.append("尺寸: [7] 4x3  [8] 5x4  [9] 7x5 | 调试块: [1/2/3] [X] [C] | 俯角: %.0f°" % _drawer.get_inspect_pitch_deg())
	lines.append("状态: %s | 抽屉: %d件 (%d/%d格) | 背包: %d件 | %s" % [
		"聚焦" if _placement._gazing_drawer else "自由",
		_drawer.get_item_count(),
		occ,
		total,
		get_inventory_total_item_count(),
		_placement._last_action,
	])
	_status_label.text = "\n".join(lines)
