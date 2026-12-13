extends "res://interactables/InteractableTest.gd"

const GridTableScript := preload("res://interactables/furniture/grid_table/GridTable.gd")
const CrateScript := preload("res://interactables/furniture/crate/Crate.gd")
const CRATE_SCENE_PATH := "res://interactables/furniture/crate/Crate.tscn"
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")

@onready var _table: GridTableScript = $GridTable
@onready var _crate_small: CrateScript = $CrateSmall
@onready var _crate_large: CrateScript = $CrateLarge

var _carried_crate: CrateScript = null
var _crate_scene: PackedScene = null
var _surface: Node
var _spawn_counter := 0
var _last_feedback := ""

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
	_surface = _interface.bind_surface(_table, true)
	_inventory.hands_busy.connect(_on_hands_busy)
	_inventory.items_dropped_to_world.connect(_on_items_dropped_to_world)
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
	if is_instance_valid(_crate_small) and _crate_small.has_signal("thrown_impacted"):
		if not _crate_small.is_connected("thrown_impacted", Callable(self, "_on_crate_thrown_impacted")):
			_crate_small.connect("thrown_impacted", Callable(self, "_on_crate_thrown_impacted"))
	if is_instance_valid(_player):
		if _player.has_signal("two_handed_throw_requested"):
			if not _player.is_connected("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested")):
				_player.connect("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested"))
	_update_hud()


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


func _on_crate_thrown_impacted(speed: float, collider: Node) -> void:
	var hit_name: String = str(collider.name) if is_instance_valid(collider) else "surface"
	_last_feedback = "Thrown crate impacted %s (%.1f m/s)." % [hit_name, speed]
	_update_hud()


func _notify_failure(msg: String) -> void:
	_last_feedback = msg
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("_show_notice"):
		_inventory_hud.call("_show_notice", msg, Color(0.95, 0.34, 0.34, 1.0))
	_update_hud()


func _rollback_surface_prop(prop: Node3D) -> void:
	if prop is CrateScript:
		prop.set_carried_state(true)
		_player.hold_two_handed(prop)
		_carried_crate = prop
	else:
		prop.queue_free()


func _pickup_large_prop(obj: Node3D, item_data: Dictionary) -> Dictionary:
	if _player.is_carrying_two_handed() or not obj is CrateScript:
		_notify_failure("请先腾出双手")
		return {"ok": false, "reason": "already_carrying"}
	_prepare_hands_for_two_handed()
	var uid: String = _inventory.add_item_to_container(SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item_data)
	if uid.is_empty():
		_restore_stowed_hands()
		return {"ok": false, "reason": "hands_busy"}
	_table.remove_object(obj, false)
	obj.set_table_placed_state(false)
	_rollback_surface_prop(obj)
	return {"ok": true, "slot_id": SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, "item_id": ITEM_DATA_SCRIPT.get_item_id(item_data)}


func _build_prop_node(item_data: Dictionary) -> Node3D:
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
	var fp: Vector2i = _surface._item_base_footprint(item_data)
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
	inter.set("verb_zh", "拾取")
	inter.set("verb_en", "Pick Up")
	inter.set("action_id", "pickup_table_item::%s" % obj_id)
	inter.set("anchor_offset", Vector3(0.0, 0.46 if prop is CrateScript else 0.12, 0.0))
	inter.set("enabled", true)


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
