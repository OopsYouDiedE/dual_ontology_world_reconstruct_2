extends Node
## Shared focus camera, pointer projection, inventory drag/drop and placement transactions.
const Tuning := preload("res://gameplay/player/GameFeel.tres")

const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const CONTAINER_SCRIPT := preload("res://framework/inventory/InventoryContainer.gd")
const PLACING_MODAL_ID := &"surface_placement"
const FOCUS_PITCH_DEG := 52.0
const GridTable := preload("res://interactables/furniture/grid_table/GridTable.gd")
const PlacementSurface := preload("res://framework/interaction/PlacementSurface.gd")
var _surface := PlacementSurface.new()
var _table: GridTable
## Display desks accept small hand items without opening the main table editor.
var display_desks: Array[GridTable] = []
## Initial exhibits without physics bodies, measured in the desk's local X/Z axes.
var display_blockers: Dictionary[Node3D, Vector2] = {}
var _host: Node
var _player: ShoulderPlayer3D
var _inventory: SLOT_INVENTORY_SCRIPT
var _inventory_hud: INVENTORY_HUD_SCRIPT
var _last_feedback := ""
var _hover_place_angle_deg := 0.0
var snap_to_free := false
## Physical exhibits retain their node after pickup. Spawned inventory previews are disposable.
var recover_small_prop: Callable
var _drop_catcher: Control = null
var _placing_mode: bool = false
var _rot_deg: int = 0
var _hover_valid_surface: bool = false
var _hover_cell: Vector2i = Vector2i.ZERO
var _hover_raw_cell: Vector2i = Vector2i(-1, -1)
var _hover_can_place: bool = false
var _last_hover_screen_pos: Vector2 = Vector2.ZERO
var _has_hover_screen_pos: bool = false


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


func bind(host: Node, table: Node3D, player: ShoulderPlayer3D, inventory: SLOT_INVENTORY_SCRIPT, bag: INVENTORY_HUD_SCRIPT) -> void:
	_host = host
	_table = table
	_player = player
	_inventory = inventory
	_inventory_hud = bag
	_inventory_hud.menu_toggled.connect(_on_inventory_menu_toggled)
	_inventory.inventory_changed.connect(_on_inventory_changed)
	_table.table_resized.connect(_on_table_resized)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_install_table_drop_catcher()

func _modal_guard() -> Node:
	return get_node_or_null("/root/WindowFocusMouseGuard")

func _update_hud() -> void:
	if _host.has_method("_update_hud"):
		_host._update_hud()

func hint() -> String:
	if is_inventory_menu_open():
		return "拖动  摆放     双击  快放     R  旋转     I  收起"
	if _player.is_hand_item_locked():
		return "手中物品已锁定     I  打开背包     L  指向物品解锁     右键 / Esc  返回"
	if get_active_hand_placement().is_empty():
		return "左键  拾取     I  背包     G  网格     右键 / Esc  返回"
	var result := "摆放" if not _hover_valid_surface or _hover_can_place else "位置被占用"
	return "左键  %s     R  旋转 %d°     I  背包     右键 / Esc  返回" % [result, roundi(_hover_place_angle_deg if _hover_valid_surface else float(_rot_deg))]

func _apply_inventory_docking(docked: bool) -> void:
	_inventory_hud.dock_to_surface(docked)

func _sync_drop_catcher_state() -> void:
	if is_instance_valid(_drop_catcher):
		_drop_catcher.visible = _placing_mode and is_inventory_menu_open()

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


func _exit_tree() -> void:
	if is_instance_valid(_inventory_hud) and _inventory_hud.menu_toggled.is_connected(_on_inventory_menu_toggled):
		_inventory_hud.menu_toggled.disconnect(_on_inventory_menu_toggled)
	if is_instance_valid(_inventory):
		if _inventory.inventory_changed.is_connected(_on_inventory_changed):
			_inventory.inventory_changed.disconnect(_on_inventory_changed)
		if _inventory.has_method("clear_quick_place_handler"):
			_inventory.call("clear_quick_place_handler")
	if is_instance_valid(_table) and _table.table_resized.is_connected(_on_table_resized):
		_table.table_resized.disconnect(_on_table_resized)
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.disconnect(_on_viewport_resized)
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", PLACING_MODAL_ID)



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
		})
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_sync_drop_catcher_state()
	_last_feedback = "桌面已就绪"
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
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_last_feedback = "已退出桌面"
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


func _on_inventory_menu_toggled(is_open: bool) -> void:
	if not _placing_mode:
		_sync_drop_catcher_state()
		_update_hud()
		return
	_apply_inventory_docking(true)
	_sync_drop_catcher_state()
	if is_open:
		_table.hide_preview()
		_last_feedback = "拖动至桌面，或双击快速摆放"
	else:
		_last_feedback = "左键放置或拾取，右键退出，Tab 切换主手，R 旋转"
	_refresh_focus_camera(0.26)
	call_deferred(&"_sync_focus_camera_after_layout")
	_update_hud()


func _on_inventory_changed() -> void:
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
	var vfov := deg_to_rad(_player.camera_feel.table_fov)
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
	var v_min := maxf(0.18, 122.0 / vp_size.y)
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


func get_active_hand_placement() -> Dictionary:
	if _inventory == null:
		return {}
	var cid: StringName = _inventory.active_hand_id()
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
	var cam := _player.camera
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
	var surface := _prepare_table(_table, item_data, eff_fp)
	var cell := surface.cell_at(surface.nearest(ray["world_pos"]))
	var valid := surface.accepts(surface.index_of(cell))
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
	var surface := _prepare_table(_table, item_data, eff_fp)
	var cell := surface.cell_at(surface.nearest(ray["world_pos"]))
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

	return false


func table_at_drop(target: Vector3, item: Dictionary) -> GridTable:
	if _table not in display_desks and _table.interact_enabled and _over_table(_table, target):
		return _table
	if not ITEM_DATA_SCRIPT.is_two_handed(item):
		for desk in display_desks:
			if is_instance_valid(desk) and _over_table(desk, target):
				return desk
	return null


func configure_placement(surface: PlacementSurface, table: GridTable, item: Dictionary, footprint: Vector2i) -> void:
	table.configure_placement(surface, footprint)
	surface.enabled = item.get("allow_table_place", true)
	surface.available = _slot_available.bind(table, footprint)


func _prepare_table(table: GridTable, item: Dictionary, footprint: Vector2i) -> PlacementSurface:
	var height := maxf(float(item.get("prop_height", 0.20)), 0.08)
	_surface.setup(_player, Vector3(0, height, 0))
	configure_placement(_surface, table, item, footprint)
	return _surface


func _slot_available(cell: Vector2i, table: GridTable, footprint: Vector2i) -> bool:
	if table not in display_desks:
		return true
	var center := table.cell_to_local_center(cell, footprint)
	var span := Vector2(footprint) * table.grid_step
	for prop in display_blockers:
		if not is_instance_valid(prop) or not prop.is_visible_in_tree() or table.is_ancestor_of(prop):
			continue
		var offset := table.to_local(prop.global_position) - center
		var clearance := (span + display_blockers[prop]) * 0.5
		if absf(offset.y) < 0.05 and absf(offset.x) < clearance.x and absf(offset.z) < clearance.y:
			return false
	return true


func _over_table(table: GridTable, target: Vector3) -> bool:
	return absf(table.global_position.y - target.y) < 0.4 and table.is_world_point_over_table(target, 0.14)


func place_held_item_at_cell(cell: Vector2i, angle_deg: float = -1.0, table: GridTable = _table) -> Dictionary:
	var active := get_active_hand_placement()
	if active.is_empty():
		_last_feedback = "双手为空，可以从背包取出物品"
		_update_hud()
		return {"ok": false, "reason": "no_held_item"}
	var use_angle := float(_rot_deg) if angle_deg < 0.0 else angle_deg
	return place_inventory_item_at_cell(active["container"], str(active["uid"]), cell, use_angle, table)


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
	var cell := _prepare_table(_table, item_data, base_fp).find_free()
	var angle_deg := 0.0
	if cell.x < 0 and ITEM_DATA_SCRIPT.can_rotate_item(item_data) and base_fp.x != base_fp.y:
		var rot_fp := Vector2i(base_fp.y, base_fp.x)
		cell = _prepare_table(_table, item_data, rot_fp).find_free()
		if cell.x >= 0:
			angle_deg = 90.0
	if cell.x < 0:
		_notify_failure("桌面没有足够空间放置%s" % ITEM_DATA_SCRIPT.get_display_name(item_data))
		return {"ok": false, "reason": "table_full"}
	return place_inventory_item_at_cell(src, uid, cell, angle_deg)


func place_inventory_item_at_cell(container_or_id: Variant, uid: String, cell: Vector2i, angle_deg: float = 0.0, table: GridTable = _table) -> Dictionary:
	var src = container_or_id
	if src is StringName or src is String:
		src = _inventory.call("get_storage_container", StringName(src))
	if src == null or uid.is_empty() or table == null:
		return {"ok": false, "reason": "invalid_source"}
	var p: Dictionary = src.get_placement(uid)
	if p.is_empty():
		return {"ok": false, "reason": "item_not_found"}
	if bool(p.get("locked", false)):
		_notify_failure("物品已锁定")
		return {"ok": false, "reason": "item_locked"}

	var item_data: Dictionary = (p["item"] as Dictionary).duplicate(true)
	if not item_data.get("allow_table_place", true):
		_notify_failure("此物品不能放到桌面")
		return {"ok": false, "reason": "not_table_placeable"}
	var base_fp := _item_base_footprint(item_data)
	var eff_fp := table.get_rotated_footprint_for_angle(base_fp, angle_deg)
	var surface := _prepare_table(table, item_data, eff_fp)
	if not surface.accepts(surface.index_of(cell)):
		_notify_failure("无法放置%s，位置 (%d, %d) 已被占用" % [ITEM_DATA_SCRIPT.get_display_name(item_data), cell.x, cell.y])
		return {"ok": false, "reason": "cell_blocked"}

	var removed: Dictionary = _inventory.call("remove_item_by_uid", src.container_id, uid)
	if removed.is_empty():
		return {"ok": false, "reason": "remove_failed"}

	var prop: Node3D = _host._build_prop_node(removed)
	var ok := is_instance_valid(prop) and table.place_item_with_angle(prop, removed, cell, eff_fp, angle_deg, base_fp)
	if not ok:
		_restore_to_source_or_inventory(src, p, removed)
		if is_instance_valid(prop):
			if _host.has_method("_rollback_surface_prop"):
				_host._rollback_surface_prop(prop)
			else:
				prop.queue_free()
		return {"ok": false, "reason": "place_failed"}

	if ITEM_DATA_SCRIPT.is_two_handed(removed):
		_host._restore_stowed_hands()
	if _host.has_method("_attach_table_item_interactable"):
		_host._attach_table_item_interactable(prop, removed)
	_last_feedback = "已放置%s  (%d, %d)  %d°" % [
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
	if not is_instance_valid(obj) or _inventory == null:
		return {"ok": false, "reason": "invalid_object"}
	var table := _table
	for desk in display_desks:
		if is_instance_valid(desk) and desk.is_ancestor_of(obj):
			table = desk
			break
	if not is_instance_valid(table) or not table.is_ancestor_of(obj) or table.get_object_record(obj).is_empty():
		return {"ok": false, "reason": "invalid_object"}
	obj = table.top_object(obj)
	var item_data: Dictionary = table.get_object_item_data(obj)
	if item_data.is_empty():
		return {"ok": false, "reason": "missing_item_data"}

	if ITEM_DATA_SCRIPT.is_two_handed(item_data) and _host.has_method("_pickup_large_prop"):
		var result: Dictionary = _host._pickup_large_prop(obj, item_data)
		_refresh_hover()
		return result
	var stored_slot := _store_item_in_player_inventory(item_data)
	if stored_slot == &"":
		_notify_failure("背包已满，无法拾取%s" % ITEM_DATA_SCRIPT.get_display_name(item_data))
		return {"ok": false, "reason": "inventory_full"}

	table.remove_object(obj, not recover_small_prop.is_valid())
	if recover_small_prop.is_valid():
		recover_small_prop.call(obj)
	_last_feedback = "已拾取%s  ·  %s" % [ITEM_DATA_SCRIPT.get_display_name(item_data), String(stored_slot)]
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
		return
	if get_viewport() == null or not get_viewport().gui_is_dragging():
		return
	var want_rotate := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == Tuning.key_rotate or ke.keycode == Tuning.key_rotate):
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


func _unhandled_input(event: InputEvent) -> void:
	if not _placing_mode:
		return
	var guard := _modal_guard()
	if guard == null or guard.get_top_modal_id() not in [PLACING_MODAL_ID, INVENTORY_HUD_SCRIPT.MODAL_ID]:
		return

	if is_inventory_menu_open():
		if event is InputEventKey:
			var ke_bag := event as InputEventKey
			if ke_bag.pressed and not ke_bag.echo:
				var code_bag := ke_bag.physical_keycode if ke_bag.physical_keycode != KEY_NONE else ke_bag.keycode
				if code_bag == Tuning.key_rotate and (get_viewport() == null or not get_viewport().gui_is_dragging()):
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
				Tuning.key_rotate:
					rotate_held_item()
					get_viewport().set_input_as_handled()
				Tuning.key_grid:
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
				_exit_placing_mode()
				get_viewport().set_input_as_handled()



func _refresh_hover() -> void:
	if _has_hover_screen_pos:
		_update_hover_from_screen(_last_hover_screen_pos)
	elif get_viewport() != null:
		_update_hover_from_screen(get_viewport().get_mouse_position())
	else:
		_update_hud()


func _update_hover_from_screen(screen_pos: Vector2) -> void:
	if not is_instance_valid(_table):
		return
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
	var surface := _prepare_table(_table, item_data, eff_fp)
	var desired_cell := surface.cell_at(surface.nearest(hit_pos))
	var snapped := false
	var auto_rotated := false
	var preview_fp := eff_fp
	_hover_place_angle_deg = float(_rot_deg)
	_hover_cell = desired_cell
	var unlocked := not bool(active.placement.get("locked", false))
	_hover_can_place = unlocked and surface.accepts(surface.index_of(desired_cell))
	if not _hover_can_place and unlocked and surface.enabled and snap_to_free:
		var fit := surface.find_free(desired_cell)
		if fit.x < 0 and eff_fp.x != eff_fp.y and ITEM_DATA_SCRIPT.can_rotate_item(item_data):
			var rotated := Vector2i(eff_fp.y, eff_fp.x)
			fit = _prepare_table(_table, item_data, rotated).find_free(desired_cell)
			if fit.x >= 0:
				preview_fp = rotated
				_hover_place_angle_deg = fposmod(float(_rot_deg) + 90.0, 360.0)
				auto_rotated = true
		if fit.x >= 0:
			_hover_cell = fit
			_hover_can_place = true
			snapped = true
	_table.update_preview(_hover_cell, preview_fp, _hover_can_place, _hover_place_angle_deg, snapped, auto_rotated)
	_update_hud()


func _try_place_held() -> void:
	if not _hover_valid_surface or not is_instance_valid(_player):
		return
	if _player.is_hand_item_locked():
		_notify_failure("物品已锁定")
		return
	if not _hover_can_place:
		_notify_failure("位置被占用或超出桌面边界")
		return
	place_held_item_at_cell(_hover_cell, _hover_place_angle_deg)


func _try_pickup_hovered() -> void:
	if not _hover_valid_surface or _table == null:
		return
	var obj := _table.get_object_at_cell(_hover_raw_cell)
	if not is_instance_valid(obj):
		obj = _table.get_object_at_cell(_hover_cell)
	if is_instance_valid(obj):
		pickup_object_from_table(obj)
