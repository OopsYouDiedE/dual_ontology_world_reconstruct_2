extends Node
## Drawer focus and two-way transfer between a physical grid and the docked bag.
const Tuning := preload("res://gameplay/player/GameFeel.tres")

const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
var _inventory: SLOT_INVENTORY_SCRIPT
var _inventory_hud: INVENTORY_HUD_SCRIPT
var _player: ShoulderPlayer3D
var _host: Node
const DresserDrawerScript := preload("res://interactables/furniture/dresser_drawer/DresserDrawer.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")

const GAZE_MODAL_ID := &"dresser_drawer_gaze"
const INVENTORY_RIGHT_DOCK_FRACTION: float = 0.36
const INVENTORY_PANEL_MARGIN_PX: float = 20.0
const HOLD_DRAG_TIME_MSEC: int = 180
const HOLD_DRAG_DIST_PX: float = 8.0

var _drawer: DresserDrawerScript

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


func bind(host: Node, drawer: Node3D, player: ShoulderPlayer3D, inventory: SLOT_INVENTORY_SCRIPT, bag: INVENTORY_HUD_SCRIPT) -> void:
	_host = host
	_drawer = drawer
	_player = player
	_inventory = inventory
	_inventory_hud = bag
	_inventory_hud.menu_toggled.connect(_on_inventory_menu_toggled)
	_inventory.inventory_changed.connect(_on_inventory_changed)
	get_viewport().size_changed.connect(_refresh_gaze_camera, CONNECT_DEFERRED)
	_build_drag_ghost_overlay()


func _update_hud() -> void:
	if _host.has_method("_update_hud"):
		_host._update_hud()


func _exit_tree() -> void:
	_cancel_press_and_drag()
	if is_instance_valid(_inventory_hud) and _inventory_hud.menu_toggled.is_connected(_on_inventory_menu_toggled):
		_inventory_hud.menu_toggled.disconnect(_on_inventory_menu_toggled)
	if is_instance_valid(_inventory):
		if _inventory.inventory_changed.is_connected(_on_inventory_changed):
			_inventory.inventory_changed.disconnect(_on_inventory_changed)
		if _inventory.has_method("clear_quick_place_handler"):
			_inventory.call("clear_quick_place_handler")
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_refresh_gaze_camera):
		vp.size_changed.disconnect(_refresh_gaze_camera)
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", GAZE_MODAL_ID)



func _modal_guard() -> Node:
	return get_tree().root.get_node_or_null("WindowFocusMouseGuard") if is_inside_tree() else null


func _is_inventory_open() -> bool:
	return is_instance_valid(_inventory_hud) and _inventory_hud.has_method("is_menu_open") and bool(_inventory_hud.call("is_menu_open"))


func _apply_inventory_hud_layout(dock_right: bool) -> void:
	_inventory_hud.dock_to_surface(dock_right)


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
	var cam_xf: Transform3D = _drawer.get_inspect_camera_transform(reserve_right, _player.camera_feel.table_fov, aspect)
	if _player.state == ShoulderPlayer3D.TABLE_FOCUS:
		_player.set_table_focus_target(cam_xf, 0.20)
	else:
		_player.enter_table_focus(cam_xf, _drawer.get_stand_position(), _drawer.get_stand_yaw(), false)


func _build_drag_ghost_overlay() -> void:
	_drag_ghost_panel = PanelContainer.new()
	_drag_ghost_panel.name = "DrawerDragGhost"
	_drag_ghost_panel.visible = false
	_drag_ghost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost_panel.z_index = 200
	var palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
	var style := palette.box(palette.background, Vector2(12, 8), 7, palette.accent)
	_drag_ghost_panel.add_theme_stylebox_override("panel", style)
	_drag_ghost_label = Label.new()
	_drag_ghost_label.add_theme_font_override("font", palette.font)
	_drag_ghost_label.add_theme_font_size_override("font_size", 12)
	_drag_ghost_label.add_theme_color_override("font_color", Color("f2efe9"))
	_drag_ghost_panel.add_child(_drag_ghost_label)
	_inventory_hud.add_child(_drag_ghost_panel)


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
	if is_instance_valid(_drawer) and _drawer.is_open:
		_drawer.set_open(false, false)
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("set_menu_open") and _is_inventory_open():
		_inventory_hud.call("set_menu_open", false)
	_apply_inventory_hud_layout(false)
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", GAZE_MODAL_ID)
	_player.leave_focus()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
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
		_exit_gaze_mode()
		return
	_refresh_gaze_camera()
	_update_hud()


func _on_inventory_changed() -> void:
	# Shortcuts can move or lock the source while the pointer is still down.
	if _press_active and _press_origin == "inventory" and (
			_press_source_container.get_placement(_press_source_uid).is_empty()
			or _press_source_container.is_locked(_press_source_uid)):
		_cancel_press_and_drag()
	_update_hud()


# === InventoryHud Hit-Testing Helpers ===

func _hit_test_inventory_at(screen_pos: Vector2) -> Dictionary:
	return _inventory_hud.hit_test_inventory_at(screen_pos)


func get_inventory_item_screen_center(container_id: StringName, uid: String) -> Vector2:
	return _inventory_hud.get_inventory_item_screen_center(container_id, uid)


func get_drawer_item_screen_center(item_id: int) -> Vector2:
	var cam := _player.camera
	if not is_instance_valid(cam) or not is_instance_valid(_drawer):
		return Vector2(-1.0, -1.0)
	return cam.unproject_position(_drawer.get_item_world_center(item_id))


func get_drawer_cell_screen_center(col: int, row: int) -> Vector2:
	var cam := _player.camera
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
		var cam := _player.camera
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
		var vp := get_viewport()
		var ghost_pos := screen_pos + Vector2(14.0, 14.0)
		if vp != null:
			var vp_size := vp.get_visible_rect().size
			ghost_pos.x = clampf(ghost_pos.x, 0.0, maxf(0.0, vp_size.x - _drag_ghost_panel.size.x))
			ghost_pos.y = clampf(ghost_pos.y, 0.0, maxf(0.0, vp_size.y - _drag_ghost_panel.size.y))
		_drag_ghost_panel.position = ghost_pos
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
		if src_c.is_locked(src_uid):
			return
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
		return

	# Walking away closes both the docked bag and its camera owner.
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if code in [Tuning.key_move_up, Tuning.key_move_left, Tuning.key_move_down, Tuning.key_move_right, Tuning.key_interact] and not get_viewport().gui_get_focus_owner() is LineEdit:
			var guard := _modal_guard()
			if guard != null and guard.get_top_modal_id() in [GAZE_MODAL_ID, INVENTORY_HUD_SCRIPT.MODAL_ID]:
				_exit_gaze_mode()
				get_viewport().set_input_as_handled()
				return

	# Live rotation via R while dragging
	if _press_active and event.is_action_pressed(&"ui_cancel"):
		_cancel_press_and_drag()
		get_viewport().set_input_as_handled()
		return
	if _press_active and _press_dragging:
		var want_rotate: bool = false
		if event is InputEventKey:
			var ke := event as InputEventKey
			var kc: int = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			if ke.pressed and not ke.echo and kc == Tuning.key_rotate:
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
					if p.get("locked", false):
						_host.runtime.toast("物品已锁定，指向物品按 L 解锁")
						get_viewport().set_input_as_handled()
						return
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
				var cam := _player.camera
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var key_code: int = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		match key_code:
			Tuning.key_interact:
				if _gazing_drawer:
					_drawer.set_open(false, false)
					_exit_gaze_mode()
					get_viewport().set_input_as_handled()
