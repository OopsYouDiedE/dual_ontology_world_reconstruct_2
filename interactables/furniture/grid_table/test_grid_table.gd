extends AcademyLevelBase

const GridTableScript := preload("res://interactables/furniture/grid_table/GridTable.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const CONTAINER_SCRIPT := preload("res://framework/inventory/InventoryContainer.gd")
const INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const HOTSPOT_SCRIPT := preload("res://framework/interaction/AcademyHotspot.gd")
const DESK_LAMP_PATH := "res://interactables/lighting/desk_lamp/DeskLamp.tscn"
const PLACING_MODAL_ID := &"grid_table_placing"
const FOCUS_PITCH_DEG := 52.0

const TABLE_PRESETS := [
	{"name": "Small (10x6)", "cols": 10, "rows": 6, "step": 0.10, "height": 0.78},
	{"name": "Medium (16x8)", "cols": 16, "rows": 8, "step": 0.10, "height": 0.78},
	{"name": "Large (22x12)", "cols": 22, "rows": 12, "step": 0.10, "height": 0.78},
]

@onready var _table: GridTableScript = $GridTable
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _drop_catcher: Control = null
var _status_label: Label = null
var _placing_mode: bool = false
var _rot_deg: int = 0
var _table_preset_idx: int = 1
var _hover_valid_surface: bool = false
var _hover_cell: Vector2i = Vector2i.ZERO
var _hover_raw_cell: Vector2i = Vector2i(-1, -1)
var _hover_can_place: bool = false
var _last_hover_screen_pos: Vector2 = Vector2.ZERO
var _has_hover_screen_pos: bool = false
var _spawn_counter: int = 0
var _desk_lamp_scene: PackedScene = null
var _last_feedback: String = "Walk up and press [E] to focus table, or press [I] for inventory."
var _connected_slot_views: Dictionary = {}


class _TableDropCatcher extends Control:
	var owner_level: Node = null

	func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
		if owner_level != null and owner_level.has_method("_handle_drag_hover"):
			return bool(owner_level.call("_handle_drag_hover", at_position, data))
		return false

	func _drop_data(at_position: Vector2, data: Variant) -> void:
		if owner_level != null and owner_level.has_method("_handle_drag_drop"):
			owner_level.call("_handle_drag_drop", at_position, data)

	func _gui_input(event: InputEvent) -> void:
		if owner_level != null and owner_level.has_method("_handle_catcher_gui_input"):
			if bool(owner_level.call("_handle_catcher_gui_input", event)):
				accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT:
			if owner_level != null and owner_level.has_method("_handle_drag_ended"):
				owner_level.call("_handle_drag_ended")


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


func _configure_level_options() -> void:
	set_meta("disable_whitebox_studio_lights", true)


func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return _player


func get_inventory() -> Node:
	return _inventory


func get_inventory_hud() -> CanvasLayer:
	return _inventory_hud


func get_table() -> GridTableScript:
	return _table


func _on_level_ready() -> void:
	if ResourceLoader.exists(DESK_LAMP_PATH):
		var res := load(DESK_LAMP_PATH)
		if res is PackedScene:
			_desk_lamp_scene = res as PackedScene
	_mount_inventory_hud()
	_populate_initial_inventory()
	_build_status_overlay()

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
	_table.table_resized.connect(_on_table_resized)
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-16.0)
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
		"Field Satchel",
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		Vector2i(2, 2),
		"bag",
		12,
		"4x3 leather field satchel",
		"messenger_bag",
		Vector2i(4, 3),
		true
	)
	_inventory.call("equip_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, satchel)

	var desk_lamp_item := _make_table_item(
		"brass_desk_lamp",
		"Brass Desk Lamp",
		Vector2i(2, 2),
		Vector2i(2, 2),
		"light",
		true,
		DESK_LAMP_PATH,
		Color(0.22, 0.52, 0.34),
		0.34,
		"Banker desk lamp (45-deg table placement)"
	)
	var ledger_item := _make_table_item(
		"archive_ledger",
		"Archive Ledger",
		Vector2i(2, 1),
		Vector2i(2, 1),
		"document",
		false,
		"",
		Color(0.32, 0.56, 0.72),
		0.055,
		"Bound academy ledger (2x1)"
	)
	var watch_key_item := _make_table_item(
		"pocket_watch_key",
		"Pocket Watch Key",
		Vector2i(1, 1),
		Vector2i(1, 1),
		"key",
		false,
		"",
		Color(0.86, 0.68, 0.28),
		0.045,
		"Brass pocket watch & key (1x1)"
	)
	var archive_box_item := _make_table_item(
		"case_archive_box",
		"Case Archive Box",
		Vector2i(2, 2),
		Vector2i(3, 2),
		"document",
		false,
		"",
		Color(0.56, 0.28, 0.24),
		0.12,
		"Heavy wooden archive case (3x2 on table)"
	)
	var oil_flask_item := _make_table_item(
		"brass_oil_flask",
		"Brass Oil Flask",
		Vector2i(1, 2),
		Vector2i(1, 2),
		"tool",
		false,
		"",
		Color(0.68, 0.52, 0.26),
		0.14,
		"Lamp oil flask (1x2)"
	)
	var specimen_kit_item := _make_table_item(
		"specimen_kit",
		"Specimen Kit",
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


func _mount_inventory_hud() -> void:
	_inventory = SLOT_INVENTORY_SCRIPT.new()
	_inventory.name = "SlotInventory"
	add_child(_inventory)
	_inventory_hud = INVENTORY_HUD_SCRIPT.new() as CanvasLayer
	_inventory_hud.name = "InventoryHud"
	_inventory_hud.visible = true
	add_child(_inventory_hud)
	if _inventory_hud.has_method("bind_inventory"):
		_inventory_hud.call("bind_inventory", _inventory)
	if _inventory_hud.has_signal("menu_toggled") and not _inventory_hud.is_connected("menu_toggled", Callable(self, "_on_inventory_menu_toggled")):
		_inventory_hud.connect("menu_toggled", Callable(self, "_on_inventory_menu_toggled"))
	if _inventory.has_signal("inventory_changed") and not _inventory.is_connected("inventory_changed", Callable(self, "_on_inventory_changed")):
		_inventory.connect("inventory_changed", Callable(self, "_on_inventory_changed"))

	_install_table_drop_catcher()
	_connect_inventory_view_hooks()


func _install_table_drop_catcher() -> void:
	if not is_instance_valid(_inventory_hud):
		return
	var hud_root := _inventory_hud.get_node_or_null("InventoryHudRoot") as Control
	var menu_center := _inventory_hud.get_node_or_null("InventoryHudRoot/InventoryMenuCenter") as Control
	if hud_root == null or menu_center == null:
		return
	_drop_catcher = _TableDropCatcher.new()
	_drop_catcher.name = "TableDropCatcher"
	_drop_catcher.owner_level = self
	_drop_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drop_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_drop_catcher.visible = false
	hud_root.add_child(_drop_catcher)
	hud_root.move_child(_drop_catcher, menu_center.get_index())


func _connect_inventory_view_hooks() -> void:
	if not is_instance_valid(_inventory_hud):
		return
	for gv_name in ["PocketGridView", "BagGridView"]:
		var gv := _inventory_hud.find_child(gv_name, true, false)
		if gv != null and gv.has_signal("item_clicked"):
			if not gv.is_connected("item_clicked", Callable(self, "_on_inventory_grid_item_clicked")):
				gv.connect("item_clicked", Callable(self, "_on_inventory_grid_item_clicked"))
	_bind_slot_view_right_click("RightMainHandSlot", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, 0)
	_bind_slot_view_right_click("LeftOffHandSlot", SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND, 0)
	_connect_strap_slot_views()


func _connect_strap_slot_views() -> void:
	if not is_instance_valid(_inventory_hud):
		return
	var strap_row := _inventory_hud.find_child("StrapSlotsRow", true, false)
	if strap_row == null:
		return
	for i in range(strap_row.get_child_count()):
		var sv := strap_row.get_child(i) as Control
		if sv == null:
			continue
		var key := sv.get_instance_id()
		if _connected_slot_views.has(key):
			continue
		_connected_slot_views[key] = true
		var slot_idx := i
		sv.gui_input.connect(func(event: InputEvent) -> void:
			if not _placing_mode or not is_inventory_menu_open():
				return
			if event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.pressed and (mb.button_index == MOUSE_BUTTON_RIGHT or (mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed)):
					var c = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.CONTAINER_STRAP)
					if c != null:
						var p: Dictionary = c.get_placement_in_slot(slot_idx)
						if not p.is_empty():
							quick_place_from_inventory(c, str(p["uid"]))
							sv.accept_event()
		)


func _bind_slot_view_right_click(node_name: String, container_id: StringName, slot_index: int) -> void:
	var sv := _inventory_hud.find_child(node_name, true, false) as Control
	if sv == null:
		return
	var key := sv.get_instance_id()
	if _connected_slot_views.has(key):
		return
	_connected_slot_views[key] = true
	sv.gui_input.connect(func(event: InputEvent) -> void:
		if not _placing_mode or not is_inventory_menu_open():
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and (mb.button_index == MOUSE_BUTTON_RIGHT or (mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed)):
				var c = _inventory.call("get_storage_container", container_id)
				if c != null:
					var p: Dictionary = c.get_placement_in_slot(slot_index)
					if not p.is_empty():
						quick_place_from_inventory(c, str(p["uid"]))
						sv.accept_event()
	)


func _on_inventory_grid_item_clicked(container: Variant, placement: Dictionary, button: int) -> void:
	if not _placing_mode or not is_inventory_menu_open():
		return
	if placement.is_empty():
		return
	var uid := str(placement.get("uid", ""))
	if uid.is_empty():
		return
	if button == MOUSE_BUTTON_RIGHT or (button == MOUSE_BUTTON_LEFT and Input.is_key_pressed(KEY_SHIFT)):
		quick_place_from_inventory(container, uid)


func _build_status_overlay() -> void:
	var panel := PanelContainer.new()
	panel.name = "WhiteboxStatusPanel"
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.84)
	style.border_color = Color(0.79, 0.64, 0.36, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	_status_label = Label.new()
	_status_label.add_theme_font_override("font", UiStyle.make_font())
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color("f2efe9"))
	panel.add_child(_status_label)
	ui_layer.add_child(panel)


func _exit_tree() -> void:
	if is_instance_valid(_inventory) and _inventory.has_method("clear_quick_place_handler"):
		_inventory.call("clear_quick_place_handler")
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", PLACING_MODAL_ID)
	super._exit_tree()


func _runtime_view() -> Dictionary:
	var v := super._runtime_view()
	if _placing_mode:
		v["can_show"] = false
	return v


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


func is_inventory_menu_open() -> bool:
	return is_instance_valid(_inventory_hud) and _inventory_hud.has_method("is_menu_open") and bool(_inventory_hud.call("is_menu_open"))


func _on_quick_place_hand_to_table(container: Variant, uid: String) -> bool:
	var res := quick_place_from_inventory(container, uid)
	return bool(res.get("ok", false))


func _enter_placing_mode() -> void:
	if _placing_mode:
		return
	_placing_mode = true
	if is_instance_valid(_inventory) and _inventory.has_method("set_quick_place_handler"):
		_inventory.call("set_quick_place_handler", Callable(self, "_on_quick_place_hand_to_table"))
	_snap_rotation_for_active_hand()
	_apply_inventory_docking(true)
	var inv_open := is_inventory_menu_open()
	var cam_xf := compute_focus_camera_transform(inv_open)
	var stand_z := _table.get_table_size().y * 0.5 + 0.65
	var stand_pos := _table.to_global(Vector3(0.0, 0.02, stand_z))
	_player.enter_table_focus(cam_xf, stand_pos, _table.global_rotation.y, false)
	var guard := _modal_guard()
	if guard != null:
		guard.call("push_modal", PLACING_MODAL_ID, Callable(self, "_exit_placing_mode"), {
			"fullscreen": false,
			"keep_captions_visible": true,
			"restore_mouse_mode": Input.MOUSE_MODE_CAPTURED,
		})
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_sync_drop_catcher_state()
	_last_feedback = "Table focus active: LMB place held item, RMB pick up, [I] open bag to quick-place or drag."
	_update_hud()


func _exit_placing_mode() -> void:
	if not _placing_mode:
		return
	if is_instance_valid(_inventory) and _inventory.has_method("clear_quick_place_handler"):
		_inventory.call("clear_quick_place_handler")
	if is_inventory_menu_open():
		_inventory_hud.call("set_menu_open", false)
	_placing_mode = false
	_apply_inventory_docking(false)
	_sync_drop_catcher_state()
	_hover_valid_surface = false
	_hover_can_place = false
	_hover_raw_cell = Vector2i(-1, -1)
	_has_hover_screen_pos = false
	_table.hide_preview()
	_player.leave_focus()
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", PLACING_MODAL_ID)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_last_feedback = "Exited table focus."
	_update_hud()


func _sync_drop_catcher_state() -> void:
	if is_instance_valid(_drop_catcher):
		_drop_catcher.visible = _placing_mode and is_inventory_menu_open()
	if is_instance_valid(_inventory_hud):
		var scrim := _inventory_hud.get_node_or_null("InventoryHudRoot/MenuBackdropScrim") as ColorRect
		if scrim != null:
			if _placing_mode:
				scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
				scrim.color = Color(0.03, 0.035, 0.045, 0.0)
			else:
				scrim.mouse_filter = Control.MOUSE_FILTER_STOP
				scrim.color = Color(0.03, 0.035, 0.045, 0.38)


func set_table_size_preset(idx: int) -> void:
	if idx < 0 or idx >= TABLE_PRESETS.size() or not is_instance_valid(_table):
		return
	_table_preset_idx = idx
	var p: Dictionary = TABLE_PRESETS[idx]
	_table.resize_table(int(p["cols"]), int(p["rows"]), float(p["step"]), float(p["height"]))
	_update_hud()


func _on_table_resized(_cols: int, _rows: int, _step: float, _height: float) -> void:
	if _placing_mode:
		if is_instance_valid(_player):
			var local_p := _table.to_local(_player.global_position)
			var min_z := _table.get_table_size().y * 0.5 + 0.65
			if local_p.z < min_z:
				_player.global_position = _table.to_global(Vector3(local_p.x, local_p.y, min_z))
		_refresh_focus_camera(0.24)
		if not is_inventory_menu_open():
			_refresh_hover()
	_update_hud()


func _on_table_object_evicted(obj: Node3D, _reason: String) -> void:
	if _inventory == null or not is_instance_valid(obj):
		return
	var item_data: Dictionary = _table.get_object_item_data(obj)
	if item_data.is_empty():
		return
	var returned_slot := _store_item_in_player_inventory(item_data)
	if returned_slot != &"":
		_last_feedback = "Table resized: returned %s to %s." % [ITEM_DATA_SCRIPT.get_display_name(item_data), String(returned_slot)]
	else:
		if _inventory.has_method("recover_carried_item"):
			_inventory.call("recover_carried_item", item_data)
		_last_feedback = "Table resized: %s moved to overflow drop (inventory full)." % ITEM_DATA_SCRIPT.get_display_name(item_data)
	_update_hud()


func _on_inventory_menu_toggled(is_open: bool) -> void:
	if not _placing_mode:
		_sync_drop_catcher_state()
		_update_hud()
		return
	_apply_inventory_docking(true)
	_sync_drop_catcher_state()
	if is_open:
		_table.hide_preview()
		_last_feedback = "Bag open: RMB item to auto-place on table, or drag onto table; click table item to pick up."
	else:
		_last_feedback = "Bag closed: LMB place held item, RMB pick up, [F] swap hands, [R] rotate."
	_refresh_focus_camera(0.26)
	call_deferred(&"_sync_focus_camera_after_layout")
	_update_hud()


func _on_inventory_changed() -> void:
	_connect_strap_slot_views()
	_snap_rotation_for_active_hand()
	if _placing_mode:
		if is_inventory_menu_open():
			call_deferred(&"_sync_focus_camera_after_layout")
		else:
			_refresh_hover()
	_update_hud()


func _on_viewport_resized() -> void:
	if _placing_mode:
		_apply_inventory_docking(true)
		call_deferred(&"_sync_focus_camera_after_layout")


func _sync_focus_camera_after_layout() -> void:
	if not _placing_mode or not is_inside_tree():
		return
	_apply_inventory_docking(true)
	_sync_drop_catcher_state()
	_refresh_focus_camera(0.20)
	if not is_inventory_menu_open():
		_refresh_hover()


func _apply_inventory_docking(dock_right: bool) -> void:
	if not is_instance_valid(_inventory_hud):
		return
	var menu_center := _inventory_hud.get_node_or_null("InventoryHudRoot/InventoryMenuCenter") as Control
	if menu_center == null:
		return
	if dock_right:
		var vp_size := _get_viewport_size()
		var panel_w := 300.0
		if menu_center.get_child_count() > 0:
			var content := menu_center.get_child(0) as Control
			if content != null:
				panel_w = maxf(panel_w, content.get_combined_minimum_size().x)
		panel_w = minf(panel_w, vp_size.x * 0.44)
		menu_center.anchor_left = 1.0
		menu_center.anchor_right = 1.0
		menu_center.anchor_top = 0.0
		menu_center.anchor_bottom = 1.0
		menu_center.offset_left = -(panel_w + 24.0)
		menu_center.offset_right = -16.0
		menu_center.offset_top = 0.0
		menu_center.offset_bottom = -48.0
	else:
		menu_center.anchor_left = 0.0
		menu_center.anchor_right = 1.0
		menu_center.anchor_top = 0.0
		menu_center.anchor_bottom = 1.0
		menu_center.offset_left = 0.0
		menu_center.offset_right = 0.0
		menu_center.offset_top = 0.0
		menu_center.offset_bottom = -110.0


func get_inventory_ui_left_x() -> float:
	var vp_size := _get_viewport_size()
	if not is_instance_valid(_inventory_hud):
		return vp_size.x
	var menu_center := _inventory_hud.get_node_or_null("InventoryHudRoot/InventoryMenuCenter") as Control
	if menu_center == null:
		return vp_size.x
	var best_left := vp_size.x
	var found := false
	for node_name in [
		"PlayerLoadoutPanel",
		"WorldContainerPanel",
		"CloseInventoryButton",
	]:
		var ctrl := menu_center.find_child(node_name, true, false) as Control
		if ctrl != null and ctrl.is_visible_in_tree():
			var r := ctrl.get_global_rect()
			if r.size.x > 4.0:
				best_left = minf(best_left, r.position.x)
				found = true
	if found:
		return best_left
	var center_rect := menu_center.get_global_rect()
	if center_rect.size.x > 4.0 and center_rect.position.x > 1.0:
		return center_rect.position.x
	var est_w := 324.0
	if menu_center.get_child_count() > 0:
		var content := menu_center.get_child(0) as Control
		if content != null:
			est_w = maxf(est_w, content.get_combined_minimum_size().x + 24.0)
	return maxf(vp_size.x * 0.52, vp_size.x - est_w - 16.0)


func _get_viewport_size() -> Vector2:
	if get_viewport() != null:
		var s := get_viewport().get_visible_rect().size
		if s.x > 10.0 and s.y > 10.0:
			return s
	return Vector2(1280.0, 720.0)


func compute_focus_camera_transform(inventory_open: bool) -> Transform3D:
	var vp_size := _get_viewport_size()
	var aspect := vp_size.x / maxf(vp_size.y, 1.0)
	var vfov := deg_to_rad(ShoulderPlayer3D.TABLE_FOV)
	var tan_v := tan(vfov * 0.5)
	var tan_h := tan_v * aspect

	var tsize := _table.get_table_size()
	var width := tsize.x
	var depth := tsize.y
	var pitch := deg_to_rad(FOCUS_PITCH_DEG)
	var sin_p := sin(pitch)
	var cos_p := cos(pitch)

	var u_min := 0.08
	var u_max := 0.92
	var v_min := 0.16
	var v_max := 0.90
	if inventory_open:
		var inv_left := get_inventory_ui_left_x()
		var left_margin := maxf(24.0, vp_size.x * 0.03)
		var right_gap := maxf(28.0, vp_size.x * 0.025)
		u_min = clampf(left_margin / vp_size.x, 0.02, 0.25)
		u_max = clampf((inv_left - right_gap) / vp_size.x, u_min + 0.18, 0.88)

	var avail_u := maxf(0.15, u_max - u_min)
	var avail_v := maxf(0.20, v_max - v_min)
	var u_center := 0.5 * (u_min + u_max)
	var v_center := 0.5 * (v_min + v_max)

	var dist_h := width / (2.0 * avail_u * tan_h) + (depth * 0.5) * cos_p
	var dist_v := (depth * sin_p) / (2.0 * avail_v * tan_v) + (depth * 0.5) * cos_p
	var dist := maxf(maxf(dist_h, dist_v) * 1.06, 1.15)
	var shift_x := -(u_center - 0.5) * 2.0 * dist * tan_h
	var shift_z := 0.0

	var back_dir := Vector3(0.0, sin_p, cos_p)
	var cam_up := Vector3(0.0, cos_p, -sin_p)
	var cam_fwd := -back_dir

	var half_w := width * 0.5
	var half_d := depth * 0.5
	var local_corners := [
		Vector3(-half_w, 0.0, -half_d),
		Vector3(half_w, 0.0, -half_d),
		Vector3(-half_w, 0.0, half_d),
		Vector3(half_w, 0.0, half_d),
	]

	for _iter in range(5):
		var c_pos := Vector3(shift_x, 0.0, shift_z) + back_dir * dist
		var min_u := INF
		var max_u := -INF
		var min_v := INF
		var max_v := -INF
		var mean_z := 0.0
		for p in local_corners:
			var rel: Vector3 = p - c_pos
			var xc := rel.x
			var yc := rel.dot(cam_up)
			var zc := maxf(0.1, rel.dot(cam_fwd))
			var u := 0.5 + xc / (2.0 * zc * tan_h)
			var v := 0.5 - yc / (2.0 * zc * tan_v)
			min_u = minf(min_u, u)
			max_u = maxf(max_u, u)
			min_v = minf(min_v, v)
			max_v = maxf(max_v, v)
			mean_z += zc * 0.25

		var span_u := max_u - min_u
		var span_v := max_v - min_v
		var scale_need := maxf(span_u / (avail_u * 0.96), span_v / (avail_v * 0.96))
		if scale_need > 1.0:
			dist *= scale_need
		var cur_u_mid := 0.5 * (min_u + max_u)
		var cur_v_mid := 0.5 * (min_v + max_v)
		shift_x += (cur_u_mid - u_center) * 2.0 * mean_z * tan_h
		shift_z += ((cur_v_mid - v_center) * 2.0 * mean_z * tan_v) / maxf(sin_p, 0.2)

	var look_local := Vector3(shift_x, _table.table_height, shift_z)
	var cam_local := look_local + back_dir * dist
	var cam_pos := _table.to_global(cam_local)
	var look_world := _table.to_global(look_local)
	var cam_xf := Transform3D.IDENTITY.looking_at(look_world - cam_pos, Vector3.UP)
	cam_xf.origin = cam_pos
	return cam_xf


func _refresh_focus_camera(blend_duration: float = 0.26) -> void:
	if not _placing_mode or not is_instance_valid(_player) or not is_instance_valid(_table):
		return
	var cam_xf := compute_focus_camera_transform(is_inventory_menu_open())
	_player.set_table_focus_target(cam_xf, blend_duration)


func _on_table_changed(_obj: Node3D, _cell: Vector2i, _fp: Vector2i) -> void:
	_update_hud()


func _on_table_removed(_obj: Node3D) -> void:
	_update_hud()


# ── Real Inventory <-> GridTable Bridge ──

func get_active_hand_placement() -> Dictionary:
	if _inventory == null:
		return {}
	for cid in [SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND]:
		var c = _inventory.call("get_storage_container", cid)
		if c != null:
			var p: Dictionary = c.get_placement_in_slot(0)
			if not p.is_empty():
				return {
					"container_id": cid,
					"container": c,
					"placement": p,
					"uid": str(p["uid"]),
					"item": p["item"] as Dictionary,
				}
	return {}


func _item_base_footprint(item_data: Dictionary) -> Vector2i:
	if item_data.has("table_footprint"):
		var parsed := ITEM_DATA_SCRIPT.parse_grid_size(item_data["table_footprint"])
		if parsed.x > 0 and parsed.y > 0:
			return parsed
	return ITEM_DATA_SCRIPT.get_grid_size(item_data)


func _item_rotation_step_deg(item_data: Dictionary) -> int:
	if bool(item_data.get("allow_45_deg", false)):
		return int(item_data.get("rotation_step_deg", 45))
	return int(item_data.get("rotation_step_deg", 90))


func _snap_rotation_for_active_hand() -> void:
	var active := get_active_hand_placement()
	var step := 90 if active.is_empty() else _item_rotation_step_deg(active["item"] as Dictionary)
	if step <= 0:
		step = 90
	_rot_deg = posmod(roundi(float(_rot_deg) / float(step)) * step, 360)


func rotate_held_item() -> int:
	var active := get_active_hand_placement()
	if active.is_empty():
		return _rot_deg
	var step := _item_rotation_step_deg(active["item"] as Dictionary)
	_rot_deg = posmod(_rot_deg + step, 360)
	if _placing_mode and not is_inventory_menu_open():
		_refresh_hover()
	else:
		_update_hud()
	return _rot_deg


func _resolve_drag_angle_deg(data: Dictionary, item_data: Dictionary) -> float:
	if data.has("table_angle_deg"):
		return fposmod(float(data["table_angle_deg"]), 360.0)
	return 90.0 if bool(data.get("rotated", false)) else 0.0


func _raycast_table_plane(screen_pos: Vector2) -> Dictionary:
	var cam := get_level_camera()
	if not is_instance_valid(cam) or _table == null:
		return {"hit": false}
	var ray_origin := cam.project_ray_origin(screen_pos)
	var ray_dir := cam.project_ray_normal(screen_pos)
	var table_up := _table.global_transform.basis.y.normalized()
	var plane_pt := _table.to_global(Vector3(0.0, _table.table_height, 0.0))
	var table_plane := Plane(table_up, table_up.dot(plane_pt))
	var hit: Variant = table_plane.intersects_ray(ray_origin, ray_dir)
	if hit == null:
		return {"hit": false}
	var hit_pos: Vector3 = hit
	if not _table.is_world_point_over_table(hit_pos, 0.05):
		return {"hit": false}
	return {"hit": true, "world_pos": hit_pos}


func _handle_drag_hover(screen_pos: Vector2, data: Variant) -> bool:
	if not _placing_mode or _table == null or not (data is Dictionary):
		if _table != null:
			_table.hide_preview()
		return false
	var d: Dictionary = data
	if not d.has("item"):
		_table.hide_preview()
		return false
	var ray := _raycast_table_plane(screen_pos)
	if not bool(ray.get("hit", false)):
		_table.hide_preview()
		return false
	var item_data: Dictionary = d["item"]
	var angle_deg := _resolve_drag_angle_deg(d, item_data)
	var base_fp := _item_base_footprint(item_data)
	var eff_fp := _table.get_rotated_footprint_for_angle(base_fp, angle_deg)
	var cell := _table.world_to_cell(ray["world_pos"] as Vector3, eff_fp)
	var valid := _table.can_place(cell, eff_fp)
	_table.update_preview(cell, eff_fp, valid, angle_deg)
	return valid


func _handle_drag_drop(screen_pos: Vector2, data: Variant) -> bool:
	if _table != null:
		_table.hide_preview()
	if not _placing_mode or _table == null or not (data is Dictionary):
		return false
	var d: Dictionary = data
	var src = d.get("source_container", null)
	var uid := str(d.get("uid", ""))
	if src == null or uid.is_empty() or not d.has("item"):
		return false
	var ray := _raycast_table_plane(screen_pos)
	if not bool(ray.get("hit", false)):
		return false
	var item_data: Dictionary = d["item"]
	var angle_deg := _resolve_drag_angle_deg(d, item_data)
	var base_fp := _item_base_footprint(item_data)
	var eff_fp := _table.get_rotated_footprint_for_angle(base_fp, angle_deg)
	var cell := _table.world_to_cell(ray["world_pos"] as Vector3, eff_fp)
	var res := place_inventory_item_at_cell(src, uid, cell, angle_deg)
	return bool(res.get("ok", false))


func _handle_drag_ended() -> void:
	if _table != null and is_inventory_menu_open():
		_table.hide_preview()


func _handle_catcher_gui_input(event: InputEvent) -> bool:
	if not _placing_mode or not is_inventory_menu_open():
		return false
	if get_viewport() != null and get_viewport().gui_is_dragging():
		return false
	if event is InputEventMouseMotion:
		_update_hover_from_screen((event as InputEventMouseMotion).position)
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_update_hover_from_screen(mb.position)
			if not _hover_valid_surface:
				return false
			if not get_active_hand_placement().is_empty():
				_try_place_held()
				return true
			var obj := _table.get_object_at_cell(_hover_raw_cell)
			if is_instance_valid(obj):
				pickup_object_from_table(obj)
				return true
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_update_hover_from_screen(mb.position)
			if _hover_valid_surface:
				var obj := _table.get_object_at_cell(_hover_raw_cell)
				if is_instance_valid(obj):
					pickup_object_from_table(obj)
					return true
	return false


func place_held_item_at_cell(cell: Vector2i, angle_deg: float = -1.0) -> Dictionary:
	var active := get_active_hand_placement()
	if active.is_empty():
		_last_feedback = "Hands empty: open [I] inventory or pick up an item."
		_update_hud()
		return {"ok": false, "reason": "no_held_item"}
	var use_angle := float(_rot_deg) if angle_deg < 0.0 else angle_deg
	return place_inventory_item_at_cell(active["container"], str(active["uid"]), cell, use_angle)


func quick_place_from_inventory(container_or_id: Variant, uid: String) -> Dictionary:
	var src = container_or_id
	if src is StringName or src is String:
		src = _inventory.call("get_storage_container", StringName(src))
	if src == null or uid.is_empty() or _table == null:
		return {"ok": false, "reason": "invalid_source"}
	var p: Dictionary = src.get_placement(uid)
	if p.is_empty():
		return {"ok": false, "reason": "item_not_found"}
	var item_data: Dictionary = p["item"]
	var base_fp := _item_base_footprint(item_data)
	var cell := _table.find_first_free_cell(base_fp)
	var angle_deg := 0.0
	if cell.x < 0 and ITEM_DATA_SCRIPT.can_rotate_item(item_data) and base_fp.x != base_fp.y:
		var rot_fp := Vector2i(base_fp.y, base_fp.x)
		cell = _table.find_first_free_cell(rot_fp)
		if cell.x >= 0:
			angle_deg = 90.0
	if cell.x < 0:
		_notify_failure("Table full: no free cells for %s." % ITEM_DATA_SCRIPT.get_display_name(item_data))
		return {"ok": false, "reason": "table_full"}
	return place_inventory_item_at_cell(src, uid, cell, angle_deg)


func place_inventory_item_at_cell(container_or_id: Variant, uid: String, cell: Vector2i, angle_deg: float = 0.0) -> Dictionary:
	var src = container_or_id
	if src is StringName or src is String:
		src = _inventory.call("get_storage_container", StringName(src))
	if src == null or uid.is_empty() or _table == null:
		return {"ok": false, "reason": "invalid_source"}
	var p: Dictionary = src.get_placement(uid)
	if p.is_empty():
		return {"ok": false, "reason": "item_not_found"}
	if bool(p.get("locked", false)):
		_notify_failure("Item is locked in inventory.")
		return {"ok": false, "reason": "item_locked"}

	var item_data: Dictionary = (p["item"] as Dictionary).duplicate(true)
	var base_fp := _item_base_footprint(item_data)
	var eff_fp := _table.get_rotated_footprint_for_angle(base_fp, angle_deg)
	if not _table.can_place(cell, eff_fp):
		_notify_failure("Blocked: cannot place %s at (%d, %d)." % [ITEM_DATA_SCRIPT.get_display_name(item_data), cell.x, cell.y])
		return {"ok": false, "reason": "cell_blocked"}

	var removed: Dictionary = _inventory.call("remove_item_by_uid", src.container_id, uid)
	if removed.is_empty():
		return {"ok": false, "reason": "remove_failed"}

	var prop := _build_prop_node(removed)
	var ok := _table.place_item_with_angle(prop, removed, cell, eff_fp, angle_deg, base_fp)
	if not ok:
		prop.queue_free()
		_restore_to_source_or_inventory(src, p, removed)
		return {"ok": false, "reason": "place_failed"}

	_attach_table_item_interactable(prop, removed)
	_last_feedback = "Placed %s at (%d, %d) [%d deg]." % [
		ITEM_DATA_SCRIPT.get_display_name(removed),
		cell.x,
		cell.y,
		roundi(fposmod(angle_deg, 360.0)),
	]
	if _placing_mode and not is_inventory_menu_open():
		_refresh_hover()
	_update_hud()
	return {"ok": true, "node": prop, "cell": cell, "footprint": eff_fp, "item_id": ITEM_DATA_SCRIPT.get_item_id(removed)}


func pickup_object_from_table(obj: Node3D) -> Dictionary:
	if not is_instance_valid(obj) or _table == null or _inventory == null:
		return {"ok": false, "reason": "invalid_object"}
	var item_data: Dictionary = _table.get_object_item_data(obj)
	if item_data.is_empty():
		return {"ok": false, "reason": "missing_item_data"}

	var stored_slot := _store_item_in_player_inventory(item_data)
	if stored_slot == &"":
		_notify_failure("Inventory full: cannot pick up %s." % ITEM_DATA_SCRIPT.get_display_name(item_data))
		return {"ok": false, "reason": "inventory_full"}

	_table.remove_object(obj, true)
	_last_feedback = "Picked up %s -> %s." % [ITEM_DATA_SCRIPT.get_display_name(item_data), String(stored_slot)]
	if _placing_mode and not is_inventory_menu_open():
		_refresh_hover()
	_update_hud()
	return {
		"ok": true,
		"slot_id": stored_slot,
		"item_id": ITEM_DATA_SCRIPT.get_item_id(item_data),
	}


func _store_item_in_player_inventory(item_data: Dictionary) -> StringName:
	if _inventory == null or item_data.is_empty():
		return &""
	# Prefer empty main hand, then off hand, then automatic pocket/strap/bag placement.
	for hand_cid in [SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND]:
		var hand_c = _inventory.call("get_storage_container", hand_cid)
		if hand_c != null and hand_c.is_empty():
			var uid: String = str(_inventory.call("add_item_to_container", hand_cid, item_data))
			if not uid.is_empty():
				return hand_cid
	var auto_slot: StringName = _inventory.call("add_item", item_data)
	return auto_slot


func _restore_to_source_or_inventory(src: Variant, placement: Dictionary, item_data: Dictionary) -> void:
	if src != null:
		if src.mode == CONTAINER_SCRIPT.StorageMode.MODE_FIXED_SLOTS:
			var slot_idx := int(placement.get("slot_index", 0))
			if not str(_inventory.call("add_item_to_container", src.container_id, item_data, Vector2i(slot_idx, 0), false)).is_empty():
				return
		else:
			var pos: Vector2i = placement.get("pos", Vector2i(-1, -1))
			var rot := bool(placement.get("rotated", false))
			if not str(_inventory.call("add_item_to_container", src.container_id, item_data, pos, rot)).is_empty():
				return
	_inventory.call("add_item", item_data)


func _notify_failure(msg: String) -> void:
	_last_feedback = msg
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("_show_notice"):
		_inventory_hud.call("_show_notice", msg, Color(0.95, 0.34, 0.34, 1.0))
	_update_hud()


func _input(event: InputEvent) -> void:
	if not _placing_mode or not is_inventory_menu_open():
		super._input(event)
		return
	if get_viewport() == null or not get_viewport().gui_is_dragging():
		super._input(event)
		return
	var want_rotate := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == KEY_R or ke.keycode == KEY_R):
			want_rotate = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			want_rotate = true
	if want_rotate:
		var drag_data: Variant = get_viewport().gui_get_drag_data()
		if drag_data is Dictionary and (drag_data as Dictionary).has("item"):
			var d: Dictionary = drag_data
			var item_data: Dictionary = d["item"]
			var mouse_pos := get_viewport().get_mouse_position()
			var over_table := bool(_raycast_table_plane(mouse_pos).get("hit", false))
			if bool(item_data.get("allow_45_deg", false)):
				var step := _item_rotation_step_deg(item_data)
				var cur := _resolve_drag_angle_deg(d, item_data)
				d["table_angle_deg"] = fposmod(cur + float(step), 360.0)
				if over_table:
					_handle_drag_hover(mouse_pos, d)
				get_viewport().set_input_as_handled()
				return
			elif over_table and ITEM_DATA_SCRIPT.can_rotate_item(item_data):
				var next_rot := not bool(d.get("rotated", false))
				d["rotated"] = next_rot
				d["table_angle_deg"] = 90.0 if next_rot else 0.0
				var pnode: Variant = d.get("preview_node", null)
				if pnode != null and is_instance_valid(pnode) and pnode.has_method("sync_rotation"):
					pnode.call("sync_rotation", next_rot, INVENTORY_HUD_SCRIPT.UNIFIED_CELL_PX, INVENTORY_HUD_SCRIPT.CELL_GAP_PX)
				_handle_drag_hover(mouse_pos, d)
				get_viewport().set_input_as_handled()
				return
	super._input(event)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke_any := event as InputEventKey
		if ke_any.pressed and not ke_any.echo:
			var code_any := ke_any.physical_keycode if ke_any.physical_keycode != KEY_NONE else ke_any.keycode
			if code_any == KEY_7 or code_any == KEY_8 or code_any == KEY_9:
				if not _inspector_visible:
					set_table_size_preset(code_any - KEY_7)
					get_viewport().set_input_as_handled()
					return

	if not _placing_mode:
		if not _has_active_modal() and event is InputEventKey:
			var ke0 := event as InputEventKey
			if ke0.pressed and not ke0.echo:
				var code0 := ke0.physical_keycode if ke0.physical_keycode != KEY_NONE else ke0.keycode
				if code0 == KEY_F4 and is_instance_valid(_player):
					_player.toggle_view()
					get_viewport().set_input_as_handled()
		return

	if _inspector_visible:
		return

	if is_inventory_menu_open():
		if event is InputEventKey:
			var ke_bag := event as InputEventKey
			if ke_bag.pressed and not ke_bag.echo:
				var code_bag := ke_bag.physical_keycode if ke_bag.physical_keycode != KEY_NONE else ke_bag.keycode
				if code_bag == KEY_R and (get_viewport() == null or not get_viewport().gui_is_dragging()):
					rotate_held_item()
					_refresh_hover()
					get_viewport().set_input_as_handled()
		return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			match code:
				KEY_ESCAPE:
					_exit_placing_mode()
					get_viewport().set_input_as_handled()
				KEY_R:
					rotate_held_item()
					get_viewport().set_input_as_handled()
				KEY_G:
					_table.show_grid_overlay = not _table.show_grid_overlay
					_update_hud()
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_update_hover_from_screen((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_update_hover_from_screen(mb.position)
				if get_active_hand_placement().is_empty():
					_try_pickup_hovered()
				else:
					_try_place_held()
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				_update_hover_from_screen(mb.position)
				_try_pickup_hovered()
				get_viewport().set_input_as_handled()


func _refresh_hover() -> void:
	if _has_hover_screen_pos:
		_update_hover_from_screen(_last_hover_screen_pos)
	elif get_viewport() != null:
		_update_hover_from_screen(get_viewport().get_mouse_position())
	else:
		_update_hud()


func _update_hover_from_screen(screen_pos: Vector2) -> void:
	_last_hover_screen_pos = screen_pos
	_has_hover_screen_pos = true
	var ray := _raycast_table_plane(screen_pos)
	if not bool(ray.get("hit", false)):
		_hover_valid_surface = false
		_hover_can_place = false
		_hover_raw_cell = Vector2i(-1, -1)
		_table.hide_preview()
		_update_hud()
		return

	var hit_pos: Vector3 = ray["world_pos"]
	_hover_raw_cell = _table.world_to_raw_cell(hit_pos)
	_hover_valid_surface = true

	var active := get_active_hand_placement()
	if active.is_empty():
		_hover_cell = _hover_raw_cell
		_hover_can_place = false
		_table.hide_preview()
		_update_hud()
		return

	var item_data: Dictionary = active["item"]
	var base_fp := _item_base_footprint(item_data)
	var eff_fp := _table.get_rotated_footprint_for_angle(base_fp, float(_rot_deg))
	_hover_cell = _table.world_to_cell(hit_pos, eff_fp)
	_hover_can_place = _table.can_place(_hover_cell, eff_fp)
	_table.update_preview(_hover_cell, eff_fp, _hover_can_place, float(_rot_deg))
	_update_hud()


func _try_place_held() -> void:
	if not _hover_valid_surface:
		return
	if not _hover_can_place:
		_notify_failure("Cannot place here: space blocked or out of table bounds.")
		return
	place_held_item_at_cell(_hover_cell, float(_rot_deg))


func _try_pickup_hovered() -> void:
	if not _hover_valid_surface or _table == null:
		return
	var obj := _table.get_object_at_cell(_hover_raw_cell)
	if not is_instance_valid(obj):
		obj = _table.get_object_at_cell(_hover_cell)
	if is_instance_valid(obj):
		pickup_object_from_table(obj)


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
	var fp := _item_base_footprint(item_data)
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
	inter.set("verb_zh", "Pick Up")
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
		hs_pickup.verb_zh = "Pick Up"
		hs_pickup.verb_en = "Pick Up"
		hs_pickup.action_id = "pickup_table_item::%s" % obj_id
		hs_pickup.position = Vector3(0.0, 0.18, 0.0)
		inter.add_child(hs_pickup)

		var hs_toggle := HOTSPOT_SCRIPT.new()
		hs_toggle.name = "ToggleHotspot"
		hs_toggle.hotspot_id = "toggle"
		hs_toggle.part_zh = display_name
		hs_toggle.part_en = display_name
		hs_toggle.verb_zh = "Toggle Lamp"
		hs_toggle.verb_en = "Toggle Lamp"
		hs_toggle.action_id = "toggle_table_lamp::%s" % obj_id
		hs_toggle.position = Vector3(0.0, 0.30, 0.0)
		inter.add_child(hs_toggle)


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or not is_instance_valid(_table):
		return
	var active := get_active_hand_placement()
	var held_desc := "Empty Hands (LMB/RMB to pick up)"
	if not active.is_empty():
		var item_data: Dictionary = active["item"]
		var base_fp := _item_base_footprint(item_data)
		var eff_fp := _table.get_rotated_footprint_for_angle(base_fp, float(_rot_deg))
		held_desc = "%s (%dx%d, %d deg, step %d deg)" % [
			ITEM_DATA_SCRIPT.get_display_name(item_data),
			eff_fp.x,
			eff_fp.y,
			_rot_deg,
			_item_rotation_step_deg(item_data),
		]
	var inv_snap: Dictionary = _inventory.call("get_slot_snapshot") if _inventory != null else {}
	var inv_used := int(inv_snap.get("used_count", 0))
	var preset_name: String = String(TABLE_PRESETS[_table_preset_idx]["name"]) if _table_preset_idx >= 0 and _table_preset_idx < TABLE_PRESETS.size() else "%dx%d" % [_table.grid_cols, _table.grid_rows]
	var lines: PackedStringArray = []
	lines.append("Grid Table Real Inventory Test (Hand/Bag <-> Table + DeskLamp 45 deg + SmartWall)")
	lines.append("Controls: [WASD] Move | [E] Focus/Pick Up | [I] Inventory | [F] Swap Hands | [R] Rotate | [7/8/9] Resize")
	lines.append("Focus: [LMB] Place Held (or Pick Up if empty) | [RMB] Pick Up | Bag Open: [RMB] Auto-Place or [Drag] to Table")
	lines.append("Mode: %s%s | Table: %s | Inventory Items: %d | On Table: %d" % [
		"Table Focus" if _placing_mode else "Exploration",
		" [Bag Open]" if is_inventory_menu_open() else "",
		preset_name,
		inv_used,
		_table.get_placed_count(),
	])
	lines.append("Active Hand: %s" % held_desc)
	lines.append("Status: %s" % _last_feedback)
	_status_label.text = "\n".join(lines)
