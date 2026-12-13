extends "res://interactables/InteractableTest.gd"

const GridTableScript := preload("res://interactables/furniture/grid_table/GridTable.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const CONTAINER_SCRIPT := preload("res://framework/inventory/InventoryContainer.gd")
const INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const HOTSPOT_SCRIPT := preload("res://framework/interaction/AcademyHotspot.gd")
const DESK_LAMP_PATH := "res://interactables/lighting/desk_lamp/DeskLamp.tscn"

const TABLE_PRESETS := [
	{"name": "Small (10x6)", "cols": 10, "rows": 6, "step": 0.10, "height": 0.78},
	{"name": "Medium (16x8)", "cols": 16, "rows": 8, "step": 0.10, "height": 0.78},
	{"name": "Large (22x12)", "cols": 22, "rows": 12, "step": 0.10, "height": 0.78},
]

@onready var _table: GridTableScript = $GridTable

var _surface: Node
var _spawn_counter := 0
var _last_feedback := ""
var _desk_lamp_scene: PackedScene
var _table_preset_idx := 1

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_grid_table",
		"title": "Grid Table Inventory Test",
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


func get_table() -> GridTableScript:
	return _table


func _on_level_ready() -> void:
	if ResourceLoader.exists(DESK_LAMP_PATH):
		var res := load(DESK_LAMP_PATH)
		if res is PackedScene:
			_desk_lamp_scene = res as PackedScene
	_surface = _interface.bind_surface(_table, false)
	_populate_initial_inventory()

	_table.configure_table_interactable(
		"enter_grid_table",
		"[ID:grid_table_title]",
		"[ID:grid_table_verb]",
		"grid_table",
		true,
		Vector3(0.0, _table.table_height + 0.07, 0.0)
	)
	_table.object_placed.connect(_on_table_changed)
	_table.object_removed.connect(_on_table_removed)
	_table.object_evicted.connect(_on_table_object_evicted)
	_update_hud()


func _make_table_item(
	item_id: String,
	display_name: String,
	inv_size: Vector2i,
	table_fp: Vector2i,
	category: String,
	allow_45_deg: bool = false,
	mesh_scene_path: String = "",
	prop_color: Color = Color(0.74, 0.54, 0.30),
	prop_height: float = 0.09,
	description: String = ""
) -> Dictionary:
	var d := ITEM_DATA_SCRIPT.make_item(
		item_id,
		display_name,
		ITEM_DATA_SCRIPT.SIZE_MEDIUM,
		inv_size,
		"",
		0,
		description,
		"",
		Vector2i.ZERO,
		true
	)
	d["category"] = category
	d["table_footprint"] = table_fp
	d["allow_45_deg"] = allow_45_deg
	d["rotation_step_deg"] = 45 if allow_45_deg else 90
	if not mesh_scene_path.is_empty():
		d["mesh_scene_path"] = mesh_scene_path
	d["prop_color"] = [prop_color.r, prop_color.g, prop_color.b]
	d["prop_height"] = prop_height
	return d


func _populate_initial_inventory() -> void:
	if _inventory == null:
		return
	var satchel := ITEM_DATA_SCRIPT.make_item(
		"field_satchel",
		"野外挎包",
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		Vector2i(2, 2),
		"bag",
		12,
		"皮质挎包，容量 4 × 3 格",
		"messenger_bag",
		Vector2i(4, 3),
		true
	)
	_inventory.call("equip_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, satchel)

	var desk_lamp_item := _make_table_item(
		"brass_desk_lamp",
		"黄铜台灯",
		Vector2i(2, 2),
		Vector2i(2, 2),
		"light",
		true,
		DESK_LAMP_PATH,
		Color(0.22, 0.52, 0.34),
		0.34,
		"可在桌面上每次旋转 45°"
	)
	var ledger_item := _make_table_item(
		"archive_ledger",
		"档案账本",
		Vector2i(2, 1),
		Vector2i(2, 1),
		"document",
		false,
		"",
		Color(0.32, 0.56, 0.72),
		0.055,
		"装订账本，占用 2 × 1 格"
	)
	var watch_key_item := _make_table_item(
		"pocket_watch_key",
		"怀表钥匙",
		Vector2i(1, 1),
		Vector2i(1, 1),
		"key",
		false,
		"",
		Color(0.86, 0.68, 0.28),
		0.045,
		"黄铜钥匙，占用 1 格"
	)
	var archive_box_item := _make_table_item(
		"case_archive_box",
		"卷宗箱",
		Vector2i(2, 2),
		Vector2i(3, 2),
		"document",
		false,
		"",
		Color(0.56, 0.28, 0.24),
		0.12,
		"木制卷宗箱，占用桌面 3 × 2 格"
	)
	var oil_flask_item := _make_table_item(
		"brass_oil_flask",
		"灯油壶",
		Vector2i(1, 2),
		Vector2i(1, 2),
		"tool",
		false,
		"",
		Color(0.68, 0.52, 0.26),
		0.14,
		"备用灯油，占用 1 × 2 格"
	)
	var specimen_kit_item := _make_table_item(
		"specimen_kit",
		"标本盒",
		Vector2i(1, 1),
		Vector2i(1, 1),
		"medical",
		false,
		"",
		Color(0.74, 0.36, 0.36),
		0.08,
		"Compact specimen case (1x1)"
	)

	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, desk_lamp_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND, ledger_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_POCKET, watch_key_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, archive_box_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, oil_flask_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, specimen_kit_item)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "enter_grid_table":
		_enter_placing_mode()
		return
	if action_id.begins_with("pickup_table_item::"):
		var id_str := action_id.trim_prefix("pickup_table_item::")
		if id_str.is_valid_int():
			var obj := instance_from_id(int(id_str)) as Node3D
			if is_instance_valid(obj):
				pickup_object_from_table(obj)
		return
	if action_id.begins_with("toggle_table_lamp::"):
		var id_str := action_id.trim_prefix("toggle_table_lamp::")
		if id_str.is_valid_int():
			var lamp := instance_from_id(int(id_str)) as Node3D
			if is_instance_valid(lamp) and lamp.has_method("toggle"):
				lamp.call("toggle")
				_last_feedback = "Toggled desk lamp (%s)." % ("ON" if bool(lamp.get("is_on")) else "OFF")
				_update_hud()


func set_table_size_preset(idx: int) -> void:
	if idx < 0 or idx >= TABLE_PRESETS.size() or not is_instance_valid(_table):
		return
	_table_preset_idx = idx
	var p: Dictionary = TABLE_PRESETS[idx]
	_table.resize_table(int(p["cols"]), int(p["rows"]), float(p["step"]), float(p["height"]))
	_update_hud()


func _on_table_object_evicted(obj: Node3D, _reason: String) -> void:
	if _inventory == null or not is_instance_valid(obj):
		return
	var item_data: Dictionary = _table.get_object_item_data(obj)
	if item_data.is_empty():
		return
	var returned_slot: StringName = _surface._store_item_in_player_inventory(item_data)
	if returned_slot != &"":
		_last_feedback = "Table resized: returned %s to %s." % [ITEM_DATA_SCRIPT.get_display_name(item_data), String(returned_slot)]
	else:
		if _inventory.has_method("recover_carried_item"):
			_inventory.call("recover_carried_item", item_data)
		_last_feedback = "Table resized: %s moved to overflow drop (inventory full)." % ITEM_DATA_SCRIPT.get_display_name(item_data)
	_update_hud()


func _build_prop_node(item_data: Dictionary) -> Node3D:
	_spawn_counter += 1
	var scene_path := str(item_data.get("mesh_scene_path", ""))
	if scene_path == DESK_LAMP_PATH and _desk_lamp_scene != null:
		var lamp := _desk_lamp_scene.instantiate() as Node3D
		if is_instance_valid(lamp):
			lamp.name = "PlacedDeskLamp_%d" % _spawn_counter
			lamp.set("is_on", true)
			lamp.set("visual_state", "on")
			return lamp

	var root := Node3D.new()
	var item_id := ITEM_DATA_SCRIPT.get_item_id(item_data)
	root.name = "TableProp_%s_%d" % [item_id, _spawn_counter]
	var fp: Vector2i = _surface._item_base_footprint(item_data)
	var h := float(item_data.get("prop_height", 0.09))
	var size := Vector3(
		float(fp.x) * _table.grid_step - 0.014,
		h,
		float(fp.y) * _table.grid_step - 0.014
	)
	var col_arr: Variant = item_data.get("prop_color", [0.74, 0.54, 0.30])
	var col := Color(0.74, 0.54, 0.30)
	if col_arr is Array and (col_arr as Array).size() >= 3:
		col = Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]))

	var body := StaticBody3D.new()
	body.name = "PropBody"
	body.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.set_meta(&"whitebox_preserve", true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.48
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	root.add_child(body)
	return root


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not _inspector_visible:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key in [KEY_7, KEY_8, KEY_9]:
			set_table_size_preset(key - KEY_7)
			get_viewport().set_input_as_handled()


func _attach_table_item_interactable(prop: Node3D, item_data: Dictionary) -> void:
	if not is_instance_valid(prop):
		return
	var display_name := ITEM_DATA_SCRIPT.get_display_name(item_data)
	var is_lamp := str(item_data.get("mesh_scene_path", "")) == DESK_LAMP_PATH
	var obj_id := str(prop.get_instance_id())
	var inter := prop.get_node_or_null("Interactable")
	if inter == null:
		inter = INTERACTABLE_SCRIPT.new()
		inter.name = "Interactable"
		prop.add_child(inter)
	for child in inter.get_children():
		child.queue_free()

	inter.set("interactable_id", "table_item_%s" % obj_id)
	inter.set("title_zh", display_name)
	inter.set("title_en", display_name)
	inter.set("verb_zh", "拾取")
	inter.set("verb_en", "Pick Up")
	inter.set("action_id", "pickup_table_item::%s" % obj_id)
	inter.set("anchor_offset", Vector3(0.0, 0.24 if is_lamp else 0.12, 0.0))
	inter.set("enabled", true)

	if is_lamp:
		var hs_pickup := HOTSPOT_SCRIPT.new()
		hs_pickup.name = "PickupHotspot"
		hs_pickup.hotspot_id = "pickup"
		hs_pickup.part_zh = display_name
		hs_pickup.part_en = display_name
		hs_pickup.verb_zh = "拾取"
		hs_pickup.verb_en = "Pick Up"
		hs_pickup.action_id = "pickup_table_item::%s" % obj_id
		hs_pickup.position = Vector3(0.0, 0.18, 0.0)
		inter.add_child(hs_pickup)

		var hs_toggle := HOTSPOT_SCRIPT.new()
		hs_toggle.name = "ToggleHotspot"
		hs_toggle.hotspot_id = "toggle"
		hs_toggle.part_zh = display_name
		hs_toggle.part_en = display_name
		hs_toggle.verb_zh = "开关台灯"
		hs_toggle.verb_en = "Toggle Lamp"
		hs_toggle.action_id = "toggle_table_lamp::%s" % obj_id
		hs_toggle.position = Vector3(0.0, 0.30, 0.0)
		inter.add_child(hs_toggle)


func _on_table_changed(_obj: Node3D, _cell: Vector2i, _fp: Vector2i) -> void:
	_update_hud()


func _on_table_removed(_obj: Node3D) -> void:
	_update_hud()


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
