extends AcademyLevelBase

const GridTableScript := preload("res://interactables/furniture/grid_table/GridTable.gd")
const CrateScript := preload("res://interactables/furniture/crate/Crate.gd")
const CRATE_SCENE_PATH := "res://interactables/furniture/crate/Crate.tscn"
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const PLACING_MODAL_ID := &"crate_table_placing"
const FOCUS_PITCH_DEG := 52.0

@onready var _table: GridTableScript = $GridTable
@onready var _crate_small: CrateScript = $CrateSmall
@onready var _crate_large: CrateScript = $CrateLarge
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
var _carried_crate: CrateScript = null
var _crate_scene: PackedScene = null
var _placing_mode: bool = false
var _rot_deg: int = 0
var _hover_place_angle_deg: float = 0.0
var _hover_valid_surface: bool = false
var _hover_cell: Vector2i = Vector2i.ZERO
var _hover_raw_cell: Vector2i = Vector2i(-1, -1)
var _hover_can_place: bool = false
var _last_hover_screen_pos: Vector2 = Vector2.ZERO
var _has_hover_screen_pos: bool = false
var _spawn_counter: int = 0
var _last_feedback: String = "Start with Brass Key in right hand. Try [E] on 40x40 crate -> hands_busy; [H] stow or [Q] drop, then [E] to carry."


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_crate",
		"title": "Crate Carry, Push & GridTable Placement Test",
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


func get_small_crate() -> CrateScript:
	return _crate_small


func get_large_crate() -> CrateScript:
	return _crate_large


func _on_level_ready() -> void:
	if ResourceLoader.exists(CRATE_SCENE_PATH):
		var res := load(CRATE_SCENE_PATH)
		if res is PackedScene:
			_crate_scene = res as PackedScene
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
	if is_instance_valid(_crate_small) and _crate_small.has_signal("thrown_impacted"):
		if not _crate_small.is_connected("thrown_impacted", Callable(self, "_on_crate_thrown_impacted")):
			_crate_small.connect("thrown_impacted", Callable(self, "_on_crate_thrown_impacted"))
	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-16.0)
		if _player.has_signal("two_handed_throw_requested"):
			if not _player.is_connected("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested")):
				_player.connect("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested"))
	_update_hud()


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
	if _inventory.has_signal("inventory_changed"):
		_inventory.connect("inventory_changed", Callable(self, "_on_inventory_changed"))
	if _inventory.has_signal("hands_busy"):
		_inventory.connect("hands_busy", Callable(self, "_on_hands_busy"))
	if _inventory.has_signal("items_dropped_to_world"):
		_inventory.connect("items_dropped_to_world", Callable(self, "_on_items_dropped_to_world"))
	if _inventory_hud.has_signal("menu_toggled"):
		_inventory_hud.connect("menu_toggled", Callable(self, "_on_inventory_menu_toggled"))


func _populate_initial_inventory() -> void:
	if _inventory == null:
		return
	var brass_key := ITEM_DATA_SCRIPT.make_item(
		"brass_key",
		"Brass Key",
		ITEM_DATA_SCRIPT.SIZE_SMALL,
		Vector2i(1, 1),
		"",
		0,
		"Small 1x1 brass key for testing hands_busy, stow [H], drop [Q], and hand swap [F].",
		"",
		Vector2i.ZERO,
		true
	)
	brass_key["category"] = "key"
	brass_key["table_footprint"] = Vector2i(1, 1)
	brass_key["allow_table_place"] = true
	brass_key["prop_color"] = [0.86, 0.68, 0.28]
	brass_key["prop_height"] = 0.045
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, brass_key)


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
	if action_id.begins_with("carry_crate::"):
		var id_str := action_id.trim_prefix("carry_crate::")
		if id_str.is_valid_int():
			var node := instance_from_id(int(id_str))
			if is_instance_valid(node) and node is CrateScript:
				try_carry_crate(node as CrateScript)
		return
	if action_id.begins_with("pickup_table_item::"):
		var id_str := action_id.trim_prefix("pickup_table_item::")
		if id_str.is_valid_int():
			var obj := instance_from_id(int(id_str)) as Node3D
			if is_instance_valid(obj):
				pickup_object_from_table(obj)


func try_carry_crate(crate: CrateScript) -> Dictionary:
	if not is_instance_valid(crate):
		return {"ok": false, "reason": "invalid_crate"}
	if not crate.is_carryable():
		_notify_failure("80x80 crate is push-only and cannot be carried.")
		return {"ok": false, "reason": "not_carryable"}
	if _player.is_carrying_two_handed() or crate.is_carried():
		_notify_failure("Already carrying a two-handed object.")
		return {"ok": false, "reason": "already_carrying"}

	_prepare_hands_for_two_handed()

	var item := crate.make_inventory_item()
	if item.is_empty():
		return {"ok": false, "reason": "invalid_item"}

	var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item))
	if uid.is_empty():
		return {"ok": false, "reason": "hands_busy"}

	crate.set_carried_state(true)
	_player.hold_two_handed(crate)
	_carried_crate = crate
	_last_feedback = "Carrying 40x40 crate two-handed. [Q] drop, hold [LMB] throw, or [E] on GridTable to place."
	_update_hud()
	return {"ok": true, "uid": uid, "crate": crate}


func drop_carried_crate() -> Dictionary:
	if _inventory == null:
		return {"ok": false, "reason": "no_inventory"}
	var dropped: Dictionary = _inventory.call("drop_hand_item", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, true)
	if dropped.is_empty():
		return {"ok": false, "reason": "nothing_in_hand"}
	return {"ok": true, "item": dropped}


func _drop_carried_crate_to_world() -> CrateScript:
	var prop := _player.release_two_handed() if is_instance_valid(_player) else null
	if prop == null and is_instance_valid(_carried_crate):
		prop = _carried_crate
	_carried_crate = null
	if not is_instance_valid(prop):
		return null

	var crate := prop as CrateScript
	var half_h := crate.get_half_height() if crate != null else 0.20
	var drop_xf := _player.compute_drop_transform(0.85, half_h)
	# Crate uses bottom-center pivot (visual + collider offset at +half_h), so lower origin to rest cleanly on floor.
	drop_xf.origin.y = maxf(0.01, drop_xf.origin.y - half_h)

	if prop.get_parent() != self:
		if prop.get_parent() != null:
			prop.get_parent().remove_child(prop)
		add_child(prop)
	prop.global_transform = drop_xf
	if crate != null:
		crate.set_carried_state(false)
	_restore_stowed_hands()
	_last_feedback = "Dropped 40x40 crate in front of player."
	_update_hud()
	return crate


func _is_lantern_item(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	var item_id := ITEM_DATA_SCRIPT.get_item_id(item).to_lower()
	if item_id.contains("lantern"):
		return true
	var cat := str(item.get("category", "")).to_lower()
	if cat == "lantern" or cat == "light_source":
		return true
	var tags: Variant = item.get("tags", [])
	if tags is Array:
		for t in tags:
			var ts := str(t).to_lower()
			if ts == "lantern" or ts == "light_source":
				return true
	return false


func _prepare_hands_for_two_handed() -> void:
	if not is_instance_valid(_inventory) or not _inventory.has_method("prepare_hands_for_two_handed"):
		return
	var prep_res: Variant = _inventory.call("prepare_hands_for_two_handed")
	if not (prep_res is Dictionary):
		return
	var stowed: Variant = (prep_res as Dictionary).get("stowed", [])
	if not (stowed is Array):
		return
	for rec_var in stowed:
		if not (rec_var is Dictionary):
			continue
		var rec: Dictionary = rec_var
		var target_cid := StringName(str(rec.get("target_container", "")))
		if target_cid == SLOT_INVENTORY_SCRIPT.CONTAINER_STRAP and _is_lantern_item(rec.get("item", {}) as Dictionary):
			if is_instance_valid(_player) and _player.has_method("mount_lantern_to_belt"):
				_player.call("mount_lantern_to_belt")
			break


func _restore_stowed_hands() -> void:
	if not is_instance_valid(_inventory) or not _inventory.has_method("restore_stowed_hands"):
		return
	var restored: Variant = _inventory.call("restore_stowed_hands")
	if not (restored is Array):
		return
	for rec_var in restored:
		if not (rec_var is Dictionary):
			continue
		var rec: Dictionary = rec_var
		if _is_lantern_item(rec.get("item", {}) as Dictionary):
			if is_instance_valid(_player) and _player.has_method("restore_lantern_from_belt"):
				_player.call("restore_lantern_from_belt")
			break


func _clear_two_handed_from_inventory() -> void:
	if not is_instance_valid(_inventory):
		return
	for cid in [SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND]:
		var c = _inventory.call("get_storage_container", cid)
		if c == null:
			continue
		var p: Dictionary = c.get_placement_in_slot(0)
		if p.is_empty():
			continue
		var item_dict: Dictionary = p.get("item", {})
		if ITEM_DATA_SCRIPT.is_two_handed(item_dict):
			_inventory.call("remove_item_by_uid", cid, str(p.get("uid", "")))


func _on_two_handed_throw_requested(
	prop: Node3D,
	impulse_velocity: Vector3,
	_angular_vel: Vector3
) -> void:
	var preset_name: String = "40x40"
	if prop is CrateScript:
		var crate := prop as CrateScript
		preset_name = crate.size_preset
		if crate == _carried_crate:
			_carried_crate = null
	elif is_instance_valid(_carried_crate):
		preset_name = _carried_crate.size_preset
		_carried_crate = null
	_clear_two_handed_from_inventory()
	_restore_stowed_hands()
	var throw_speed: float = impulse_velocity.length()
	if throw_speed > 0.1:
		_last_feedback = "Threw %s crate (%.1f m/s)!" % [preset_name, throw_speed]
	else:
		_last_feedback = "Threw %s crate!" % preset_name
	_update_hud()


func _on_hands_busy(item: Dictionary) -> void:
	_notify_failure("Hands busy: empty both hands ([H] stow or [Q] drop) to carry %s." % ITEM_DATA_SCRIPT.get_display_name(item))


func _on_items_dropped_to_world(items: Array[Dictionary]) -> void:
	for item in items:
		if ITEM_DATA_SCRIPT.is_two_handed(item) or str(item.get("mesh_scene_path", "")) == CRATE_SCENE_PATH:
			_drop_carried_crate_to_world()
		else:
			_last_feedback = "Dropped %s from hand." % ITEM_DATA_SCRIPT.get_display_name(item)
	_update_hud()


func _on_inventory_changed() -> void:
	if _placing_mode and not is_inventory_menu_open():
		_refresh_hover()
	_update_hud()


func _on_inventory_menu_toggled(_is_open: bool) -> void:
	if _placing_mode:
		_table.hide_preview()
	_update_hud()


func _on_table_changed(_obj: Node3D, _cell: Vector2i, _fp: Vector2i) -> void:
	_update_hud()


func _on_table_removed(_obj: Node3D) -> void:
	_update_hud()


func is_inventory_menu_open() -> bool:
	return is_instance_valid(_inventory_hud) and _inventory_hud.has_method("is_menu_open") and bool(_inventory_hud.call("is_menu_open"))


func _on_quick_place_hand_to_table(container: Variant, uid: String) -> bool:
	var res := quick_place_from_inventory(container, uid)
	return bool(res.get("ok", false))


func _on_crate_thrown_impacted(speed: float, collider: Node) -> void:
	var hit_name: String = str(collider.name) if is_instance_valid(collider) else "surface"
	_last_feedback = "Thrown crate impacted %s (%.1f m/s)." % [hit_name, speed]
	_update_hud()


func _enter_placing_mode() -> void:
	if _placing_mode or is_inventory_menu_open():
		return
	_placing_mode = true
	if is_instance_valid(_inventory) and _inventory.has_method("set_quick_place_handler"):
		_inventory.call("set_quick_place_handler", Callable(self, "_on_quick_place_hand_to_table"))
	var cam_xf := compute_focus_camera_transform()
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
	_last_feedback = "Table focus: [Q] or [LMB] places carried crate (4x4); [RMB] picks it back up; [ESC] exits."
	_update_hud()


func _exit_placing_mode() -> void:
	if not _placing_mode:
		return
	if is_instance_valid(_inventory) and _inventory.has_method("clear_quick_place_handler"):
		_inventory.call("clear_quick_place_handler")
	if is_inventory_menu_open():
		_inventory_hud.call("set_menu_open", false)
	_placing_mode = false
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


func compute_focus_camera_transform() -> Transform3D:
	var vp_size := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		var s := get_viewport().get_visible_rect().size
		if s.x > 10.0 and s.y > 10.0:
			vp_size = s
	var aspect := vp_size.x / maxf(vp_size.y, 1.0)
	var vfov := deg_to_rad(ShoulderPlayer3D.TABLE_FOV)
	var tan_v := tan(vfov * 0.5)
	var tan_h := tan_v * aspect
	var tsize := _table.get_table_size()
	var pitch := deg_to_rad(FOCUS_PITCH_DEG)
	var sin_p := sin(pitch)
	var cos_p := cos(pitch)
	var dist_h := tsize.x / (2.0 * 0.80 * tan_h) + (tsize.y * 0.5) * cos_p
	var dist_v := (tsize.y * sin_p) / (2.0 * 0.70 * tan_v) + (tsize.y * 0.5) * cos_p
	var dist := maxf(maxf(dist_h, dist_v) * 1.08, 1.25)
	var look_local := Vector3(0.0, _table.table_height, 0.0)
	var cam_local := look_local + Vector3(0.0, sin_p, cos_p) * dist
	var cam_pos := _table.to_global(cam_local)
	var look_world := _table.to_global(look_local)
	var cam_xf := Transform3D.IDENTITY.looking_at(look_world - cam_pos, Vector3.UP)
	cam_xf.origin = cam_pos
	return cam_xf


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


func place_held_item_at_cell(cell: Vector2i, angle_deg: float = -1.0) -> Dictionary:
	var active := get_active_hand_placement()
	if active.is_empty():
		_last_feedback = "Hands empty: pick up a crate or item first."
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
	if item_data.has("allow_table_place") and not bool(item_data["allow_table_place"]):
		_notify_failure("%s cannot be placed on GridTable." % ITEM_DATA_SCRIPT.get_display_name(item_data))
		return {"ok": false, "reason": "not_table_placeable"}
	var base_fp := _item_base_footprint(item_data)
	var preferred := _hover_cell if _hover_valid_surface else Vector2i(-1, -1)
	var fit := _table.find_best_open_cell_with_rotation(base_fp, preferred, true)
	if not bool(fit.get("ok", false)):
		_notify_failure("Table full: no free %dx%d cells." % [base_fp.x, base_fp.y])
		return {"ok": false, "reason": "table_full"}
	var cell: Vector2i = fit["cell"]
	var angle_deg: float = float(int(fit.get("rot_steps", 0)) * 90)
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
	var item_data: Dictionary = (p["item"] as Dictionary).duplicate(true)
	if item_data.has("allow_table_place") and not bool(item_data["allow_table_place"]):
		_notify_failure("%s cannot be placed on GridTable." % ITEM_DATA_SCRIPT.get_display_name(item_data))
		return {"ok": false, "reason": "not_table_placeable"}

	var base_fp := _item_base_footprint(item_data)
	var eff_fp := _table.get_rotated_footprint_for_angle(base_fp, angle_deg)
	if not _table.can_place(cell, eff_fp):
		_notify_failure("Blocked: cannot place %s at (%d, %d)." % [ITEM_DATA_SCRIPT.get_display_name(item_data), cell.x, cell.y])
		return {"ok": false, "reason": "cell_blocked"}

	var removed: Dictionary = _inventory.call("remove_item_by_uid", src.container_id, uid)
	if removed.is_empty():
		return {"ok": false, "reason": "remove_failed"}

	var prop := _build_or_release_prop_node(removed)
	var ok := _table.place_item_with_angle(prop, removed, cell, eff_fp, angle_deg, base_fp)
	if not ok:
		if prop is CrateScript:
			var c_fail := prop as CrateScript
			c_fail.set_carried_state(true)
			_player.hold_two_handed(c_fail)
			_carried_crate = c_fail
		else:
			prop.queue_free()
		_inventory.call("add_item_to_container", src.container_id, removed)
		return {"ok": false, "reason": "place_failed"}

	if prop is CrateScript:
		(prop as CrateScript).set_table_placed_state(true)
	if ITEM_DATA_SCRIPT.is_two_handed(removed):
		_restore_stowed_hands()
	_attach_table_item_interactable(prop, removed)
	_last_feedback = "Placed %s (%dx%d) at (%d, %d)." % [
		ITEM_DATA_SCRIPT.get_display_name(removed),
		eff_fp.x,
		eff_fp.y,
		cell.x,
		cell.y,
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

	if ITEM_DATA_SCRIPT.is_two_handed(item_data):
		if is_instance_valid(_player) and _player.is_carrying_two_handed():
			_notify_failure("Already carrying a two-handed object.")
			return {"ok": false, "reason": "already_carrying"}
		_prepare_hands_for_two_handed()
		var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item_data))
		if uid.is_empty():
			return {"ok": false, "reason": "hands_busy"}
		_table.remove_object(obj, false)
		if obj is CrateScript:
			var crate := obj as CrateScript
			crate.set_table_placed_state(false)
			crate.set_carried_state(true)
			_player.hold_two_handed(crate)
			_carried_crate = crate
		_last_feedback = "Picked up %s from table (two-handed)." % ITEM_DATA_SCRIPT.get_display_name(item_data)
		if _placing_mode and not is_inventory_menu_open():
			_refresh_hover()
		_update_hud()
		return {"ok": true, "slot_id": SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, "item_id": ITEM_DATA_SCRIPT.get_item_id(item_data)}

	var stored_slot := _store_item_in_player_inventory(item_data)
	if stored_slot == &"":
		_notify_failure("Inventory full: cannot pick up %s." % ITEM_DATA_SCRIPT.get_display_name(item_data))
		return {"ok": false, "reason": "inventory_full"}
	_table.remove_object(obj, true)
	_last_feedback = "Picked up %s -> %s." % [ITEM_DATA_SCRIPT.get_display_name(item_data), String(stored_slot)]
	if _placing_mode and not is_inventory_menu_open():
		_refresh_hover()
	_update_hud()
	return {"ok": true, "slot_id": stored_slot, "item_id": ITEM_DATA_SCRIPT.get_item_id(item_data)}


func _store_item_in_player_inventory(item_data: Dictionary) -> StringName:
	if _inventory == null or item_data.is_empty():
		return &""
	for hand_cid in [SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND]:
		var hand_c = _inventory.call("get_storage_container", hand_cid)
		if hand_c != null and hand_c.is_empty():
			var uid := str(_inventory.call("add_item_to_container", hand_cid, item_data))
			if not uid.is_empty():
				return hand_cid
	return _inventory.call("add_item", item_data)


func _build_or_release_prop_node(item_data: Dictionary) -> Node3D:
	_spawn_counter += 1
	var scene_path := str(item_data.get("mesh_scene_path", ""))
	if scene_path == CRATE_SCENE_PATH:
		var carried := _player.release_two_handed() if is_instance_valid(_player) else null
		if carried == null and is_instance_valid(_carried_crate):
			carried = _carried_crate
		_carried_crate = null
		if is_instance_valid(carried) and carried is CrateScript:
			return carried
		if _crate_scene != null:
			var spawned := _crate_scene.instantiate() as CrateScript
			if is_instance_valid(spawned):
				spawned.name = "PlacedCrate_%d" % _spawn_counter
				spawned.size_preset = str(item_data.get("size_preset", "40x40"))
				return spawned

	var root := Node3D.new()
	var item_id := ITEM_DATA_SCRIPT.get_item_id(item_data)
	root.name = "TableProp_%s_%d" % [item_id, _spawn_counter]
	var fp := _item_base_footprint(item_data)
	var h := float(item_data.get("prop_height", 0.06))
	var size := Vector3(float(fp.x) * _table.grid_step - 0.014, h, float(fp.y) * _table.grid_step - 0.014)
	var col_arr: Variant = item_data.get("prop_color", [0.86, 0.68, 0.28])
	var col := Color(0.86, 0.68, 0.28)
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
	mat.roughness = 0.45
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
	var obj_id := str(prop.get_instance_id())
	var inter := prop.get_node_or_null("Interactable")
	if inter == null:
		inter = INTERACTABLE_SCRIPT.new()
		inter.name = "Interactable"
		prop.add_child(inter)
	inter.set("interactable_id", "table_item_%s" % obj_id)
	inter.set("title_zh", display_name)
	inter.set("title_en", display_name)
	inter.set("verb_zh", "Pick Up")
	inter.set("verb_en", "Pick Up")
	inter.set("action_id", "pickup_table_item::%s" % obj_id)
	inter.set("anchor_offset", Vector3(0.0, 0.46 if prop is CrateScript else 0.12, 0.0))
	inter.set("enabled", true)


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
	var desired_cell := _table.world_to_cell(hit_pos, eff_fp)
	var snapped := false
	var auto_rotated := false
	var preview_fp := eff_fp
	_hover_place_angle_deg = float(_rot_deg)
	if _table.can_place(desired_cell, eff_fp):
		_hover_cell = desired_cell
		_hover_can_place = true
	else:
		var fit := _table.find_best_open_cell_with_rotation(eff_fp, desired_cell, true)
		if bool(fit.get("ok", false)):
			_hover_cell = fit["cell"]
			preview_fp = fit["footprint"]
			_hover_place_angle_deg = fposmod(float(_rot_deg) + float(int(fit.get("rot_steps", 0)) * 90), 360.0)
			_hover_can_place = true
			snapped = true
			auto_rotated = bool(fit.get("rotated", false))
		else:
			_hover_cell = desired_cell
			_hover_can_place = false
	_table.update_preview(_hover_cell, preview_fp, _hover_can_place, _hover_place_angle_deg, snapped, auto_rotated)
	_update_hud()


func _try_place_held() -> void:
	if not _hover_valid_surface:
		return
	if not _hover_can_place:
		_notify_failure("Cannot place here: space blocked or out of table bounds.")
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


func _unhandled_input(event: InputEvent) -> void:
	if not _placing_mode:
		if not _has_active_modal() and event is InputEventKey:
			var ke0 := event as InputEventKey
			if ke0.pressed and not ke0.echo:
				var code0 := ke0.physical_keycode if ke0.physical_keycode != KEY_NONE else ke0.keycode
				if code0 == KEY_F4 and is_instance_valid(_player):
					_player.toggle_view()
					get_viewport().set_input_as_handled()
		return

	if _inspector_visible or is_inventory_menu_open():
		return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			match code:
				KEY_ESCAPE:
					_exit_placing_mode()
					get_viewport().set_input_as_handled()
				KEY_I:
					if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("toggle_menu"):
						_inventory_hud.call("toggle_menu")
						get_viewport().set_input_as_handled()
				KEY_F:
					if _inventory != null and bool(_inventory.call("swap_hands")):
						_refresh_hover()
					get_viewport().set_input_as_handled()
				KEY_Q:
					if _inventory != null and _inventory.has_method("try_quick_place_hand"):
						_inventory.call("try_quick_place_hand")
						_refresh_hover()
					get_viewport().set_input_as_handled()
				KEY_H:
					if _inventory != null and _inventory.has_method("stow_hand_item"):
						var stowed := str(_inventory.call("stow_hand_item", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND))
						if not stowed.is_empty():
							_last_feedback = "Stowed right-hand item into pocket."
							_refresh_hover()
						_update_hud()
					get_viewport().set_input_as_handled()
				KEY_R:
					_rot_deg = posmod(_rot_deg + 90, 360)
					_refresh_hover()
					get_viewport().set_input_as_handled()
				KEY_G:
					_table.show_grid_overlay = not _table.show_grid_overlay
					_update_hud()
					get_viewport().set_input_as_handled()
				KEY_E:
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_update_hover_from_screen((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_update_hover_from_screen(mb.position)
				if mb.button_index == MOUSE_BUTTON_LEFT:
					if get_active_hand_placement().is_empty():
						_try_pickup_hovered()
					else:
						_try_place_held()
				else:
					_try_pickup_hovered()
			get_viewport().set_input_as_handled()


func _notify_failure(msg: String) -> void:
	_last_feedback = msg
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("_show_notice"):
		_inventory_hud.call("_show_notice", msg, Color(0.95, 0.34, 0.34, 1.0))
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or not is_instance_valid(_table):
		return
	var active := get_active_hand_placement()
	var held_desc := "Both Hands Empty"
	if not active.is_empty():
		var item_data: Dictionary = active["item"]
		var fp := _item_base_footprint(item_data)
		var grip := "2H" if ITEM_DATA_SCRIPT.is_two_handed(item_data) else "1H"
		held_desc = "%s [%s, %dx%d]" % [ITEM_DATA_SCRIPT.get_display_name(item_data), grip, fp.x, fp.y]
	var lines: PackedStringArray = []
	lines.append("Crate Interactable Whitebox (40x40 Carry/Table + 80x80 Push-Only)")
	lines.append("Explore: [WASD] Move/Push | [E] Carry 40x40 or Focus Table | [H] Stow | [F] Swap Hands | [Q] Drop")
	lines.append("Table Focus: [Q]/[LMB] Place Carried (4x4) | [RMB] Pick Up | [R] Rotate | [ESC] Exit")
	lines.append("Mode: %s | Carrying 2H: %s | On Table: %d" % [
		"Table Focus" if _placing_mode else "Exploration",
		"YES" if (is_instance_valid(_player) and _player.is_carrying_two_handed()) else "NO",
		_table.get_placed_count(),
	])
	lines.append("Active Hand: %s" % held_desc)
	lines.append("Status: %s" % _last_feedback)
	_status_label.text = "\n".join(lines)
