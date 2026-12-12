extends AcademyLevelBase

const DresserDrawerScript := preload("res://interactables/furniture/dresser_drawer/DresserDrawer.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")

const GAZE_MODAL_ID := &"dresser_drawer_gaze"
const INVENTORY_RIGHT_DOCK_FRACTION: float = 0.36
const INVENTORY_PANEL_MARGIN_PX: float = 20.0
const HOLD_DRAG_TIME_MSEC: int = 180
const HOLD_DRAG_DIST_PX: float = 8.0

@onready var _drawer: DresserDrawerScript = $DresserDrawer
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node
var _inventory_hud: CanvasLayer
var _status_panel: PanelContainer
var _status_label: Label
var _drag_ghost_panel: PanelContainer
var _drag_ghost_label: Label
var _gazing_drawer: bool = false
var _last_action: String = "靠近按 [E] 拉开抽屉；单击一键放取，长按拖拽精确定位"

# Unified Short-Click vs Hold-and-Drag state machine (zero conflict with InventoryHud)
var _press_active: bool = false
var _press_origin: String = "" # "inventory" | "drawer"
var _press_dragging: bool = false
var _press_start_msec: int = 0
var _press_start_pos: Vector2 = Vector2.ZERO
var _press_current_pos: Vector2 = Vector2.ZERO
var _press_source_container: _Container = null
var _press_source_uid: String = ""
var _press_drawer_item_id: int = -1
var _press_item_data: Dictionary = {}
var _press_rotated: bool = false
var _hover_drawer_cell: Vector2i = Vector2i(-1, -1)
var _hover_drawer_valid: bool = false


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


func _configure_level_options() -> void:
	R18n.set_locale("zh")
	set_meta("disable_whitebox_studio_lights", true)


func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return _player


func _on_level_ready() -> void:
	_mount_inventory_hud()
	_seed_initial_inventory_items()
	_build_status_overlay()
	_build_drag_ghost_overlay()

	_drawer.configure_interactable("toggle_drawer", _drawer.title_key, _drawer.verb_key, "dresser_drawer", true, Vector3(0.0, 0.62, 0.25))
	_drawer.drawer_state_changed.connect(_on_drawer_state_changed)
	_drawer.contents_changed.connect(_on_contents_changed)
	_drawer.set_open(false, true)
	_seed_initial_drawer_items()

	if is_instance_valid(_player):
		_player.allow_crouch = false
		_player.allow_gaze_lower = false
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-18.0)
	_update_hud()


func _seed_initial_inventory_items() -> void:
	if not is_instance_valid(_inventory):
		return
	var bag_item := _ItemData.make_item(
		"leather_satchel",
		"Leather Satchel",
		_ItemData.SIZE_LARGE,
		Vector2i(2, 2),
		"bag",
		9,
		"3x3 Field Bag",
		"detective_bag",
		Vector2i(3, 3)
	)
	_inventory.call("equip_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, bag_item)

	var key_item := _ItemData.make_item("brass_key", "Brass Key", _ItemData.SIZE_SMALL, Vector2i(1, 1), "", 0, "Cabinet brass key")
	key_item["category"] = "key"
	var watch_item := _ItemData.make_item("pocket_watch", "Pocket Watch", _ItemData.SIZE_SMALL, Vector2i(1, 1), "", 0, "Stopped at 11:45")
	watch_item["category"] = "tool"
	var ledger_item := _ItemData.make_item("field_ledger", "Field Ledger", _ItemData.SIZE_MEDIUM, Vector2i(2, 1), "", 0, "Ruled survey notebook")
	ledger_item["category"] = "document"
	var vial_item := _ItemData.make_item("ether_vial", "Ether Vial", _ItemData.SIZE_MEDIUM, Vector2i(1, 2), "", 0, "Amber glass phial")
	vial_item["category"] = "consumable"

	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, key_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, watch_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, ledger_item)
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_POCKET, vial_item)


func _seed_initial_drawer_items() -> void:
	if not is_instance_valid(_drawer):
		return
	var seal_item := _ItemData.make_item("wax_seal", "Wax Seal", _ItemData.SIZE_SMALL, Vector2i(1, 1), "", 0, "Academy brass stamp")
	seal_item["category"] = "key"
	var tube_item := _ItemData.make_item("blueprint_tube", "Blueprint Case", _ItemData.SIZE_MEDIUM, Vector2i(2, 1), "", 0, "Rolled floorplan")
	tube_item["category"] = "document"
	_drawer.place_inventory_item(seal_item, 0, 0, false, 0.075)
	_drawer.place_inventory_item(tube_item, 2, 1, false, 0.070)


func _exit_tree() -> void:
	_cancel_press_and_drag()
	if is_instance_valid(_inventory) and _inventory.has_method("clear_quick_place_handler"):
		_inventory.call("clear_quick_place_handler")
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", GAZE_MODAL_ID)
	super._exit_tree()


func _modal_guard() -> Node:
	return get_tree().root.get_node_or_null("WindowFocusMouseGuard") if is_inside_tree() else null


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
	if _inventory_hud.has_signal("menu_toggled") and not _inventory_hud.is_connected("menu_toggled", _on_inventory_menu_toggled):
		_inventory_hud.connect("menu_toggled", _on_inventory_menu_toggled)
	if _inventory.has_signal("inventory_changed") and not _inventory.is_connected("inventory_changed", _on_inventory_changed):
		_inventory.connect("inventory_changed", _on_inventory_changed)


func _is_inventory_open() -> bool:
	return is_instance_valid(_inventory_hud) and _inventory_hud.has_method("is_menu_open") and bool(_inventory_hud.call("is_menu_open"))


func _apply_inventory_hud_layout(dock_right: bool) -> void:
	if not is_instance_valid(_inventory_hud):
		return
	var menu_center := _inventory_hud.get_node_or_null("InventoryHudRoot/InventoryMenuCenter") as Control
	var menu_scrim := _inventory_hud.get_node_or_null("InventoryHudRoot/MenuBackdropScrim") as ColorRect
	if menu_center != null:
		if dock_right:
			menu_center.anchor_left = 1.0 - INVENTORY_RIGHT_DOCK_FRACTION
			menu_center.anchor_right = 1.0
			menu_center.anchor_top = 0.0
			menu_center.anchor_bottom = 1.0
			menu_center.offset_left = 0.0
			menu_center.offset_right = -INVENTORY_PANEL_MARGIN_PX
			menu_center.offset_top = 16.0
			menu_center.offset_bottom = -80.0
		else:
			menu_center.anchor_left = 0.0
			menu_center.anchor_right = 1.0
			menu_center.anchor_top = 0.0
			menu_center.anchor_bottom = 1.0
			menu_center.offset_left = 0.0
			menu_center.offset_right = 0.0
			menu_center.offset_top = 0.0
			menu_center.offset_bottom = -110.0
	if menu_scrim != null:
		if dock_right:
			menu_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			menu_scrim.color = Color(0.03, 0.035, 0.045, 0.0)
		else:
			menu_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
			menu_scrim.color = Color(0.03, 0.035, 0.045, 0.38)


func get_status_panel_rect() -> Rect2:
	if is_instance_valid(_status_panel) and _status_panel.visible:
		return _status_panel.get_global_rect()
	return Rect2()


func get_inventory_panel_rect() -> Rect2:
	if not _is_inventory_open():
		return Rect2()
	var menu_center := _inventory_hud.get_node_or_null("InventoryHudRoot/InventoryMenuCenter") as Control
	if menu_center != null and menu_center.visible and menu_center.get_child_count() > 0:
		var menu_vbox := menu_center.get_child(0) as Control
		if menu_vbox != null and menu_vbox.visible and menu_vbox.size.x > 1.0:
			return menu_vbox.get_global_rect()
	var player_panel := _inventory_hud.find_child("PlayerLoadoutPanel", true, false) as Control
	if player_panel != null and player_panel.visible and player_panel.size.x > 1.0:
		return player_panel.get_global_rect()
	if menu_center != null and menu_center.visible:
		return menu_center.get_global_rect()
	return Rect2()


func get_inventory_left_edge_px() -> float:
	var vp := get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1280.0
	if not _is_inventory_open():
		return vp_w
	var panel_rect := get_inventory_panel_rect()
	if panel_rect.size.x > 1.0:
		return panel_rect.position.x
	return vp_w * (1.0 - INVENTORY_RIGHT_DOCK_FRACTION)


func get_reserved_right_fraction() -> float:
	if not _is_inventory_open():
		return 0.0
	var vp := get_viewport()
	var vp_w: float = maxf(vp.get_visible_rect().size.x if vp != null else 1280.0, 1.0)
	var reserved: float = INVENTORY_RIGHT_DOCK_FRACTION
	var panel_rect := get_inventory_panel_rect()
	if panel_rect.size.x > 1.0:
		var live_frac: float = 1.0 - (panel_rect.position.x - INVENTORY_PANEL_MARGIN_PX) / vp_w
		reserved = maxf(reserved, live_frac)
	return clampf(reserved, 0.34, 0.50)


func _is_point_over_inventory_panel(screen_pos: Vector2) -> bool:
	if not _is_inventory_open():
		return false
	var rect := get_inventory_panel_rect()
	return rect.size.x > 1.0 and rect.has_point(screen_pos)


func get_inventory_total_item_count() -> int:
	if not is_instance_valid(_inventory):
		return 0
	var total: int = 0
	for cid in _inventory.call("get_all_container_ids"):
		var c: _Container = _inventory.call("get_storage_container", cid) as _Container
		if c != null:
			total += c.get_item_count()
	return total


func is_dragging_item() -> bool:
	return _press_active and _press_dragging


func _refresh_gaze_camera() -> void:
	if not _gazing_drawer or not is_instance_valid(_player) or not is_instance_valid(_drawer):
		return
	var vp := get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var aspect: float = vp_size.x / maxf(vp_size.y, 1.0)
	var reserve_right: float = get_reserved_right_fraction()
	var cam_xf: Transform3D = _drawer.get_inspect_camera_transform(reserve_right, ShoulderPlayer3D.TABLE_FOV, aspect)
	_player.enter_table_focus(cam_xf, _drawer.get_stand_position(), _drawer.get_stand_yaw(), false)


func _sync_gaze_modal_top() -> void:
	var guard := _modal_guard()
	if guard != null and _gazing_drawer:
		guard.call("push_modal", GAZE_MODAL_ID, Callable(self, "_exit_gaze_mode"), {
			"fullscreen": false,
			"keep_captions_visible": true,
		})


func _build_status_overlay() -> void:
	_status_panel = PanelContainer.new()
	_status_panel.name = "WhiteboxStatusPanel"
	_status_panel.position = Vector2(16.0, 14.0)
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.84)
	style.border_color = Color(0.79, 0.64, 0.36, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	_status_panel.add_theme_stylebox_override("panel", style)
	_status_label = Label.new()
	_status_label.add_theme_font_override("font", UiStyle.make_font())
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color("f2efe9"))
	_status_panel.add_child(_status_label)
	ui_layer.add_child(_status_panel)


func _build_drag_ghost_overlay() -> void:
	_drag_ghost_panel = PanelContainer.new()
	_drag_ghost_panel.name = "DrawerDragGhost"
	_drag_ghost_panel.visible = false
	_drag_ghost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost_panel.z_index = 200
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.14, 0.92)
	style.border_color = Color(0.88, 0.72, 0.34, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	_drag_ghost_panel.add_theme_stylebox_override("panel", style)
	_drag_ghost_label = Label.new()
	_drag_ghost_label.add_theme_font_override("font", UiStyle.make_font())
	_drag_ghost_label.add_theme_font_size_override("font_size", 12)
	_drag_ghost_label.add_theme_color_override("font_color", Color("f2efe9"))
	_drag_ghost_panel.add_child(_drag_ghost_label)
	ui_layer.add_child(_drag_ghost_panel)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "toggle_drawer":
		if not _drawer.is_open:
			_drawer.set_open(true, false)
			_enter_gaze_mode()
		else:
			_drawer.set_open(false, false)
			_exit_gaze_mode()


func _enter_gaze_mode() -> void:
	_gazing_drawer = true
	if is_instance_valid(_inventory) and _inventory.has_method("set_quick_place_handler"):
		_inventory.call("set_quick_place_handler", Callable(self, "quick_deposit_from_inventory"))
	_apply_inventory_hud_layout(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# Push drawer gaze modal BEFORE opening bag so ESC cleanly unwinds: top modal -> bag -> drawer.
	var guard := _modal_guard()
	if guard != null:
		guard.call("push_modal", GAZE_MODAL_ID, Callable(self, "_exit_gaze_mode"), {
			"fullscreen": false,
			"keep_captions_visible": true,
		})
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("set_menu_open"):
		_inventory_hud.call("set_menu_open", true)
	_refresh_gaze_camera()
	_last_action = "单击背包/抽屉物品一键放取 | 长按拖拽精准落位 ([R] 旋转) | [右键/Esc] 退出"
	_update_hud()


func _exit_gaze_mode() -> void:
	if not _gazing_drawer:
		return
	_cancel_press_and_drag()
	if is_instance_valid(_inventory) and _inventory.has_method("clear_quick_place_handler"):
		_inventory.call("clear_quick_place_handler")
	_gazing_drawer = false
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("set_menu_open") and _is_inventory_open():
		_inventory_hud.call("set_menu_open", false)
	_apply_inventory_hud_layout(false)
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", GAZE_MODAL_ID)
	_player.leave_focus()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_last_action = "已退出注视并关闭背包，恢复角色自由移动"
	_update_hud()


func _on_inventory_menu_toggled(is_open: bool) -> void:
	if not _gazing_drawer:
		_update_hud()
		return
	if is_open:
		_apply_inventory_hud_layout(true)
		_last_action = "已打开背包 — 单击一键放取，长按拖拽精准放置"
	else:
		_cancel_press_and_drag()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_last_action = "已收起背包 — 镜头居中注视抽屉"
	_refresh_gaze_camera()
	_update_hud()


func _on_inventory_changed() -> void:
	_update_hud()


# === InventoryHud Hit-Testing Helpers ===

func _get_inventory_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	if not is_instance_valid(_inventory_hud) or not is_instance_valid(_inventory) or not _is_inventory_open():
		return targets
	var bag_view := _inventory_hud.find_child("BagGridView", true, false) as Control
	var bag_c: _Container = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG) as _Container
	if bag_view != null and bag_view.visible and bag_c != null:
		targets.append({"kind": "grid", "view": bag_view, "container": bag_c})

	var pocket_view := _inventory_hud.find_child("PocketGridView", true, false) as Control
	var pocket_c: _Container = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.SLOT_POCKET) as _Container
	if pocket_view != null and pocket_view.visible and pocket_c != null:
		targets.append({"kind": "grid", "view": pocket_view, "container": pocket_c})

	var rh_view := _inventory_hud.find_child("RightMainHandSlot", true, false) as Control
	var rh_c: _Container = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND) as _Container
	if rh_view != null and rh_view.visible and rh_c != null:
		targets.append({"kind": "slot", "view": rh_view, "container": rh_c, "slot_index": 0})

	var lh_view := _inventory_hud.find_child("LeftOffHandSlot", true, false) as Control
	var lh_c: _Container = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND) as _Container
	if lh_view != null and lh_view.visible and lh_c != null:
		targets.append({"kind": "slot", "view": lh_view, "container": lh_c, "slot_index": 0})

	var strap_row := _inventory_hud.find_child("StrapSlotsRow", true, false) as Control
	var strap_c: _Container = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.CONTAINER_STRAP) as _Container
	if strap_row != null and strap_row.visible and strap_c != null:
		for i in range(strap_row.get_child_count()):
			var sv := strap_row.get_child(i) as Control
			if sv != null and sv.visible:
				targets.append({"kind": "slot", "view": sv, "container": strap_c, "slot_index": i})
	return targets


func _hit_test_inventory_at(screen_pos: Vector2) -> Dictionary:
	var stride: float = INVENTORY_HUD_SCRIPT.UNIFIED_CELL_PX + INVENTORY_HUD_SCRIPT.CELL_GAP_PX
	for t in _get_inventory_targets():
		var view: Control = t["view"]
		var rect: Rect2 = view.get_global_rect()
		if not rect.has_point(screen_pos):
			continue
		var c: _Container = t["container"]
		if t["kind"] == "grid":
			var local_pos: Vector2 = screen_pos - rect.position
			var cell := Vector2i(int(floor((local_pos.x - 2.0) / stride)), int(floor((local_pos.y - 2.0) / stride)))
			var placement := c.get_placement_at_cell(cell)
			return {"hit": true, "container": c, "cell": cell, "placement": placement, "slot_index": -1}
		else:
			var s_idx: int = int(t["slot_index"])
			var placement := c.get_placement_in_slot(s_idx)
			return {"hit": true, "container": c, "cell": Vector2i(s_idx, 0), "placement": placement, "slot_index": s_idx}
	return {"hit": false}


func get_inventory_item_screen_center(container_id: StringName, uid: String) -> Vector2:
	var stride: float = INVENTORY_HUD_SCRIPT.UNIFIED_CELL_PX + INVENTORY_HUD_SCRIPT.CELL_GAP_PX
	for t in _get_inventory_targets():
		var c: _Container = t["container"]
		if c.container_id != container_id:
			continue
		var p := c.get_placement(uid)
		if p.is_empty():
			continue
		var view: Control = t["view"]
		var rect: Rect2 = view.get_global_rect()
		if t["kind"] == "grid":
			var pos: Vector2i = p["pos"]
			var sz: Vector2i = p["size"]
			var cx: float = rect.position.x + 2.0 + (float(pos.x) + float(sz.x) * 0.5) * stride - INVENTORY_HUD_SCRIPT.CELL_GAP_PX * 0.5
			var cy: float = rect.position.y + 2.0 + (float(pos.y) + float(sz.y) * 0.5) * stride - INVENTORY_HUD_SCRIPT.CELL_GAP_PX * 0.5
			return Vector2(cx, cy)
		elif int(t["slot_index"]) == int(p.get("slot_index", 0)):
			return rect.get_center()
	return Vector2(-1.0, -1.0)


func get_drawer_item_screen_center(item_id: int) -> Vector2:
	var cam := get_level_camera()
	if not is_instance_valid(cam) or not is_instance_valid(_drawer):
		return Vector2(-1.0, -1.0)
	return cam.unproject_position(_drawer.get_item_world_center(item_id))


func get_drawer_cell_screen_center(col: int, row: int) -> Vector2:
	var cam := get_level_camera()
	if not is_instance_valid(cam) or not is_instance_valid(_drawer):
		return Vector2(-1.0, -1.0)
	return cam.unproject_position(_drawer.get_cell_world_center(col, row))


# === Core Bidirectional Transfer Operations ===

func quick_deposit_from_inventory(source_container: _Container, uid: String) -> bool:
	if source_container == null or uid.is_empty() or not is_instance_valid(_drawer) or not is_instance_valid(_inventory):
		return false
	if source_container.is_locked(uid):
		_last_action = "物品已锁定，无法一键放入抽屉"
		_update_hud()
		return false
	var p := source_container.get_placement(uid)
	if p.is_empty():
		return false
	var item_data: Dictionary = (p["item"] as Dictionary).duplicate(true)
	var fit: Dictionary = _drawer.find_first_fit_item(item_data)
	if not bool(fit.get("ok", false)):
		_last_action = "抽屉空间不足，无法放入 %s" % _ItemData.get_display_name(item_data)
		_update_hud()
		return false
	var removed: Dictionary = _inventory.call("remove_item_by_uid", source_container.container_id, uid)
	if removed.is_empty():
		return false
	var placed_id: int = _drawer.place_inventory_item(removed, int(fit["col"]), int(fit["row"]), bool(fit["rotated"]))
	if placed_id <= 0:
		# Safety rollback: restore item into inventory so nothing is ever lost
		_inventory.call("add_item", removed)
		return false
	_last_action = "一键放入抽屉: %s -> 格(%d,%d)" % [_ItemData.get_display_name(removed), int(fit["col"]), int(fit["row"])]
	_update_hud()
	return true


func quick_take_to_inventory(drawer_item_id: int) -> bool:
	if drawer_item_id <= 0 or not is_instance_valid(_drawer) or not is_instance_valid(_inventory):
		return false
	var entry := _drawer.get_item_by_id(drawer_item_id)
	if entry.is_empty():
		return false
	var item_data: Dictionary = (entry["item_data"] as Dictionary).duplicate(true)
	var slot_id: StringName = _inventory.call("add_item", item_data)
	if slot_id == &"":
		_last_action = "背包已满，无法收回 %s（物品保留在抽屉）" % _ItemData.get_display_name(item_data)
		_update_hud()
		return false
	_drawer.remove_item_by_id(drawer_item_id)
	_last_action = "一键收入背包: %s" % _ItemData.get_display_name(item_data)
	_update_hud()
	return true


# === Unified Press / Short-Click / Hold-and-Drag State Machine ===

func _process(_delta: float) -> void:
	if not _press_active or _press_dragging:
		return
	var elapsed: int = Time.get_ticks_msec() - _press_start_msec
	if elapsed >= HOLD_DRAG_TIME_MSEC:
		_begin_drag(_press_current_pos)


func _begin_drag(screen_pos: Vector2) -> void:
	_press_dragging = true
	if _press_origin == "drawer" and _press_drawer_item_id > 0:
		_drawer.set_item_drag_ghost(_press_drawer_item_id, true)
	_update_drag_feedback(screen_pos)


func _update_drag_feedback(screen_pos: Vector2) -> void:
	if not _press_active or not _press_dragging:
		return
	var eff: Vector2i = _ItemData.effective_size(_ItemData.get_grid_size(_press_item_data), _press_rotated)
	var item_name: String = _ItemData.get_display_name(_press_item_data)
	var over_inv: bool = _is_point_over_inventory_panel(screen_pos)

	_hover_drawer_cell = Vector2i(-1, -1)
	_hover_drawer_valid = false
	if not over_inv and is_instance_valid(_drawer):
		var cam := get_level_camera()
		if is_instance_valid(cam):
			var ray_o: Vector3 = cam.project_ray_origin(screen_pos)
			var ray_d: Vector3 = cam.project_ray_normal(screen_pos)
			var cell_hit := _drawer.raycast_grid_cell(ray_o, ray_d)
			if bool(cell_hit.get("hit", false)):
				var col: int = clampi(int(cell_hit["col"]), 0, maxi(0, _drawer.grid_cols - eff.x))
				var row: int = clampi(int(cell_hit["row"]), 0, maxi(0, _drawer.grid_rows - eff.y))
				var ignore_id: int = _press_drawer_item_id if _press_origin == "drawer" else -1
				_hover_drawer_cell = Vector2i(col, row)
				_hover_drawer_valid = _drawer.can_place_at(col, row, eff, ignore_id)
				_drawer.set_drag_preview(true, col, row, eff, _hover_drawer_valid)
			else:
				_drawer.set_drag_preview(false)
	else:
		if is_instance_valid(_drawer):
			_drawer.set_drag_preview(false)

	if is_instance_valid(_drag_ghost_panel) and is_instance_valid(_drag_ghost_label):
		var status_hint: String = ""
		if over_inv:
			status_hint = " -> 松手收入背包" if _press_origin == "drawer" else " -> 背包内调整"
		elif _hover_drawer_cell.x >= 0:
			status_hint = " -> 抽屉(%d,%d) 可放" % [_hover_drawer_cell.x, _hover_drawer_cell.y] if _hover_drawer_valid else " -> 抽屉(%d,%d) 位置被占/越界" % [_hover_drawer_cell.x, _hover_drawer_cell.y]
		else:
			status_hint = " ([R] 旋转)"
		_drag_ghost_label.text = "%s (%dx%d)%s" % [item_name, eff.x, eff.y, status_hint]
		_drag_ghost_panel.position = screen_pos + Vector2(14.0, 14.0)
		_drag_ghost_panel.visible = true


func _finish_press_release(screen_pos: Vector2) -> void:
	var was_dragging: bool = _press_dragging
	var origin: String = _press_origin
	var src_c: _Container = _press_source_container
	var src_uid: String = _press_source_uid
	var drawer_id: int = _press_drawer_item_id
	var item_data: Dictionary = _press_item_data.duplicate(true)
	var rotated: bool = _press_rotated

	if not was_dragging:
		# Short click (< 0.18s and <= 8px): One-click automatic deposit / retrieve!
		_cancel_press_and_drag()
		if origin == "inventory":
			quick_deposit_from_inventory(src_c, src_uid)
		elif origin == "drawer":
			quick_take_to_inventory(drawer_id)
		return

	# Hold & Drag release: compute final drop target
	_update_drag_feedback(screen_pos)
	var eff: Vector2i = _ItemData.effective_size(_ItemData.get_grid_size(item_data), rotated)
	var over_inv: bool = _is_point_over_inventory_panel(screen_pos)
	var target_cell: Vector2i = _hover_drawer_cell
	var target_valid: bool = _hover_drawer_valid
	_cancel_press_and_drag()

	if origin == "inventory":
		if not over_inv and target_cell.x >= 0 and target_valid:
			var removed: Dictionary = _inventory.call("remove_item_by_uid", src_c.container_id, src_uid)
			if not removed.is_empty():
				var new_id: int = _drawer.place_inventory_item(removed, target_cell.x, target_cell.y, rotated)
				if new_id > 0:
					_last_action = "拖拽放入抽屉: %s -> 格(%d,%d)" % [_ItemData.get_display_name(removed), target_cell.x, target_cell.y]
				else:
					_inventory.call("add_item", removed)
		elif over_inv:
			var inv_hit := _hit_test_inventory_at(screen_pos)
			if bool(inv_hit.get("hit", false)):
				var dst_c: _Container = inv_hit["container"]
				var dst_pos: Vector2i = inv_hit["cell"]
				_inventory.call("drop_or_swap_item", src_c, src_uid, dst_c, dst_pos, rotated)
				_last_action = "已在背包内调整: %s" % _ItemData.get_display_name(item_data)
		else:
			_last_action = "拖拽取消（无效落点）: %s 留在背包" % _ItemData.get_display_name(item_data)
		_update_hud()
		return

	if origin == "drawer":
		if over_inv:
			var inv_hit := _hit_test_inventory_at(screen_pos)
			var placed_ok: bool = false
			if bool(inv_hit.get("hit", false)):
				var dst_c: _Container = inv_hit["container"]
				var dst_pos: Vector2i = inv_hit["cell"]
				var uid_res: String = str(_inventory.call("add_item_to_container", dst_c.container_id, item_data, dst_pos, rotated))
				placed_ok = not uid_res.is_empty()
			if not placed_ok:
				var fallback_slot: StringName = _inventory.call("add_item", item_data)
				placed_ok = (fallback_slot != &"")
			if placed_ok:
				_drawer.remove_item_by_id(drawer_id)
				_last_action = "拖拽收回背包: %s" % _ItemData.get_display_name(item_data)
			else:
				_last_action = "背包已满，无法收回 %s（物品保留在抽屉）" % _ItemData.get_display_name(item_data)
		elif target_cell.x >= 0 and target_valid:
			if _drawer.move_item(drawer_id, target_cell.x, target_cell.y, eff, rotated):
				_last_action = "抽屉内移动: %s -> 格(%d,%d)" % [_ItemData.get_display_name(item_data), target_cell.x, target_cell.y]
		else:
			_last_action = "拖拽取消（无效落点）: %s 保留原位" % _ItemData.get_display_name(item_data)
		_update_hud()


func _cancel_press_and_drag() -> void:
	if _press_origin == "drawer" and _press_drawer_item_id > 0 and is_instance_valid(_drawer):
		_drawer.set_item_drag_ghost(_press_drawer_item_id, false)
	if is_instance_valid(_drawer):
		_drawer.set_drag_preview(false)
	if is_instance_valid(_drag_ghost_panel):
		_drag_ghost_panel.visible = false
	_press_active = false
	_press_origin = ""
	_press_dragging = false
	_press_source_container = null
	_press_source_uid = ""
	_press_drawer_item_id = -1
	_press_item_data = {}
	_press_rotated = false
	_hover_drawer_cell = Vector2i(-1, -1)
	_hover_drawer_valid = false


func _input(event: InputEvent) -> void:
	if not _gazing_drawer or not is_instance_valid(_drawer) or not _drawer.is_open:
		super._input(event)
		return

	# Live rotation via R or RMB while dragging
	if _press_active and _press_dragging:
		var want_rotate: bool = false
		if event is InputEventKey:
			var ke := event as InputEventKey
			var kc: int = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			if ke.pressed and not ke.echo and kc == KEY_R:
				want_rotate = true
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				want_rotate = true
		if want_rotate:
			if _ItemData.can_rotate_item(_press_item_data):
				_press_rotated = not _press_rotated
				_update_drag_feedback(_press_current_pos)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion and _press_active:
		var mm := event as InputEventMouseMotion
		_press_current_pos = mm.position
		if not _press_dragging:
			var dist: float = _press_current_pos.distance_to(_press_start_pos)
			var elapsed: int = Time.get_ticks_msec() - _press_start_msec
			if dist > HOLD_DRAG_DIST_PX or elapsed >= HOLD_DRAG_TIME_MSEC:
				_begin_drag(_press_current_pos)
		else:
			_update_drag_feedback(_press_current_pos)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			# 1. Check right-side InventoryHud occupied item first
			var inv_hit := _hit_test_inventory_at(mb.position)
			if bool(inv_hit.get("hit", false)):
				var p: Dictionary = inv_hit["placement"]
				if not p.is_empty():
					_press_active = true
					_press_origin = "inventory"
					_press_dragging = false
					_press_start_msec = Time.get_ticks_msec()
					_press_start_pos = mb.position
					_press_current_pos = mb.position
					_press_source_container = inv_hit["container"]
					_press_source_uid = str(p["uid"])
					_press_item_data = (p["item"] as Dictionary).duplicate(true)
					_press_rotated = bool(p.get("rotated", false))
					get_viewport().set_input_as_handled()
				return

			# 2. If click is outside InventoryHud, raycast 3D drawer placed items
			if not _is_point_over_inventory_panel(mb.position):
				var cam := get_level_camera()
				if is_instance_valid(cam):
					var ray_o: Vector3 = cam.project_ray_origin(mb.position)
					var ray_d: Vector3 = cam.project_ray_normal(mb.position)
					var hit_entry := _drawer.raycast_placed_item(ray_o, ray_d)
					if not hit_entry.is_empty():
						_press_active = true
						_press_origin = "drawer"
						_press_dragging = false
						_press_start_msec = Time.get_ticks_msec()
						_press_start_pos = mb.position
						_press_current_pos = mb.position
						_press_drawer_item_id = int(hit_entry["id"])
						_press_item_data = (hit_entry["item_data"] as Dictionary).duplicate(true)
						_press_rotated = bool(hit_entry.get("rotated", false))
						get_viewport().set_input_as_handled()
						return
		else:
			if _press_active:
				_press_current_pos = mb.position
				_finish_press_release(mb.position)
				get_viewport().set_input_as_handled()
				return
	super._input(event)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _gazing_drawer:
			if _press_active or _is_inventory_open():
				return
			var vp := get_viewport()
			if vp != null and vp.gui_is_dragging():
				return
			var mb := event as InputEventMouseButton
			if _is_point_over_inventory_panel(mb.position):
				return
			_exit_gaze_mode()
			if vp != null:
				vp.set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var key_code: int = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		match key_code:
			KEY_E:
				if _gazing_drawer:
					_drawer.set_open(false, false)
					_exit_gaze_mode()
					get_viewport().set_input_as_handled()
			KEY_1:
				var ok := _drawer.place_proxy_block(Vector2i(1, 1), Color(0.76, 0.58, 0.24), "1x1 Block", 0.080)
				_last_action = "已放入 1x1 占用块" if ok else "空间不足：无法放入 1x1"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_2:
				var ok := _drawer.place_proxy_block(Vector2i(2, 1), Color(0.24, 0.52, 0.72), "2x1 Block", 0.075)
				_last_action = "已放入 2x1 占用块" if ok else "空间不足：无法放入 2x1"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_3:
				var ok := _drawer.place_proxy_block(Vector2i(2, 2), Color(0.68, 0.28, 0.24), "2x2 Block", 0.090)
				_last_action = "已放入 2x2 占用块" if ok else "空间不足：无法放入 2x2"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_X:
				var ok := _drawer.remove_last_item()
				_last_action = "已取出最后一个物体" if ok else "抽屉已空"
				_update_hud()
				get_viewport().set_input_as_handled()
			KEY_C:
				_drawer.clear_items()
				_last_action = "已清空抽屉内部"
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
	_cancel_press_and_drag()
	_drawer.resize_cabinet(cols, rows, cab_h, drw_h)
	_seed_initial_drawer_items()
	if _gazing_drawer:
		_refresh_gaze_camera()
	_last_action = "已调整木柜尺寸: " + title_txt
	_update_hud()


func _on_drawer_state_changed(open: bool) -> void:
	_last_action = "抽屉已拉开 (高俯角 %.0f°)" % _drawer.get_inspect_pitch_deg() if open else "抽屉已合上"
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
		"聚焦" if _gazing_drawer else "自由",
		_drawer.get_item_count(),
		occ,
		total,
		get_inventory_total_item_count(),
		_last_action,
	])
	_status_label.text = "\n".join(lines)
