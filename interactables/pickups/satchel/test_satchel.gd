extends AcademyLevelBase

const SatchelScript := preload("res://interactables/pickups/satchel/Satchel.gd")
const GridTableScript := preload("res://interactables/furniture/grid_table/GridTable.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")

const ACTION_EQUIP_SATCHEL := "equip_detective_satchel"
const ACTION_PICKUP_PREFIX := "pickup_satchel_test_item::"

@onready var _table: GridTableScript = $GridTable
@onready var _satchel: SatchelScript = $Satchel
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
var _world_pickups_root: Node3D = null
var _world_pickups: Dictionary = {} # pickup_key -> {"node": Node3D, "item": Dictionary, "dropped": bool}
var _pickup_seq: int = 0
var _dropped_count: int = 0
var _last_feedback: String = "Press [E] on the Satchel to equip the 4x2 bag, or pick up detective items."


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_satchel",
		"title": "Detective Satchel Pickup Test",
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


func get_satchel() -> SatchelScript:
	return _satchel


func get_table() -> GridTableScript:
	return _table


func get_world_pickups() -> Dictionary:
	return _world_pickups


func _on_level_ready() -> void:
	if is_instance_valid(_table):
		_table.show_grid_overlay = false
		_table.interact_enabled = false
		var table_inter := _table.get_node_or_null("Interactable")
		if is_instance_valid(table_inter):
			table_inter.set("enabled", false)

	_mount_inventory_hud()
	_build_status_overlay()

	if is_instance_valid(_satchel):
		_satchel.configure_interactable(
			ACTION_EQUIP_SATCHEL,
			_satchel.title_key,
			_satchel.verb_key,
			"detective_satchel",
			true,
			Vector3(0.0, 0.24, 0.0)
		)

	_world_pickups_root = Node3D.new()
	_world_pickups_root.name = "WorldPickups"
	add_child(_world_pickups_root)
	_spawn_table_test_items()

	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-16.0)
	_update_hud()


func _mount_inventory_hud() -> void:
	# Start with NO bag and NO strap (only Hands + 1x2 Pocket)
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
	if _inventory.has_signal("container_equipped"):
		_inventory.connect("container_equipped", Callable(self, "_on_container_equipped"))
	if _inventory.has_signal("items_dropped_to_world"):
		_inventory.connect("items_dropped_to_world", Callable(self, "_on_items_dropped_to_world"))
	if _inventory.has_signal("inventory_full"):
		_inventory.connect("inventory_full", Callable(self, "_on_inventory_full"))
	if _inventory_hud.has_signal("menu_toggled"):
		_inventory_hud.connect("menu_toggled", Callable(self, "_on_inventory_menu_toggled"))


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


func _make_test_item(
	item_id: String,
	display_name: String,
	size_tag: String,
	grid_size: Vector2i,
	category: String,
	description: String,
	visual_kind: String,
	prop_color: Color
) -> Dictionary:
	var d := ITEM_DATA_SCRIPT.make_item(
		item_id,
		display_name,
		size_tag,
		grid_size,
		"",
		0,
		description,
		"",
		Vector2i.ZERO,
		true
	)
	d["category"] = category
	d["visual_kind"] = visual_kind
	d["prop_color"] = [prop_color.r, prop_color.g, prop_color.b]
	return d


func _spawn_table_test_items() -> void:
	var table_y := _table.table_height if is_instance_valid(_table) else 0.78
	var specs: Array[Dictionary] = [
		{
			"item": _make_test_item(
				"case_dossier",
				"Case Dossier",
				ITEM_DATA_SCRIPT.SIZE_MEDIUM,
				Vector2i(2, 1),
				"document",
				"2x1 bound investigation dossier",
				"dossier",
				Color(0.72, 0.58, 0.38)
			),
			"pos": Vector3(0.06, table_y, -1.24),
		},
		{
			"item": _make_test_item(
				"magnifying_lens",
				"Magnifying Lens",
				ITEM_DATA_SCRIPT.SIZE_SMALL,
				Vector2i(1, 1),
				"tool",
				"1x1 brass detective magnifier",
				"lens",
				Color(0.76, 0.60, 0.24)
			),
			"pos": Vector3(0.32, table_y, -1.16),
		},
		{
			"item": _make_test_item(
				"evidence_vial",
				"Evidence Vial",
				ITEM_DATA_SCRIPT.SIZE_MEDIUM,
				Vector2i(1, 2),
				"evidence",
				"1x2 sealed glass sample vial",
				"vial",
				Color(0.28, 0.56, 0.60)
			),
			"pos": Vector3(0.50, table_y, -1.26),
		},
		{
			"item": _make_test_item(
				"brass_key",
				"Brass Key",
				ITEM_DATA_SCRIPT.SIZE_SMALL,
				Vector2i(1, 1),
				"key",
				"1x1 numbered archive key",
				"key",
				Color(0.84, 0.68, 0.26)
			),
			"pos": Vector3(0.18, table_y, -1.04),
		},
	]
	for spec in specs:
		_spawn_world_pickup(spec["item"] as Dictionary, spec["pos"] as Vector3, false)


func _spawn_world_pickup(item_data: Dictionary, world_pos: Vector3, is_dropped: bool) -> String:
	_pickup_seq += 1
	var item_id := ITEM_DATA_SCRIPT.get_item_id(item_data)
	var pickup_key := "%s_%d" % [item_id, _pickup_seq]
	var prop := Node3D.new()
	prop.name = "Pickup_" + pickup_key
	prop.position = world_pos
	prop.set_meta(&"whitebox_preserve", true)

	var visual_height := _build_pickup_mesh(prop, item_data)

	var inter := INTERACTABLE_SCRIPT.new()
	inter.name = "Interactable"
	inter.interactable_id = pickup_key
	inter.action_id = ACTION_PICKUP_PREFIX + pickup_key
	var title := ITEM_DATA_SCRIPT.get_display_name(item_data)
	inter.title_zh = title
	inter.title_en = title
	inter.verb_zh = "拾取"
	inter.verb_en = "Pick Up"
	inter.enabled = true
	inter.anchor_offset = Vector3(0.0, visual_height + 0.08, 0.0)
	prop.add_child(inter)

	_world_pickups_root.add_child(prop)
	_world_pickups[pickup_key] = {
		"node": prop,
		"item": item_data.duplicate(true),
		"dropped": is_dropped,
	}
	return pickup_key


func _build_pickup_mesh(parent: Node3D, item_data: Dictionary) -> float:
	var visual_kind := str(item_data.get("visual_kind", "box"))
	var raw_col: Variant = item_data.get("prop_color", [0.68, 0.54, 0.34])
	var col := Color(0.68, 0.54, 0.34)
	if raw_col is Array and (raw_col as Array).size() >= 3:
		col = Color(float(raw_col[0]), float(raw_col[1]), float(raw_col[2]))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.45
	mat.metallic = 0.65 if visual_kind in ["lens", "key"] else 0.08

	match visual_kind:
		"dossier":
			_add_mesh_box(parent, "Folder", Vector3(0.24, 0.028, 0.17), Vector3(0.0, 0.014, 0.0), mat)
			var ribbon_mat := StandardMaterial3D.new()
			ribbon_mat.albedo_color = Color(0.58, 0.16, 0.14)
			ribbon_mat.roughness = 0.6
			_add_mesh_box(parent, "TieRibbon", Vector3(0.028, 0.032, 0.174), Vector3(0.0, 0.016, 0.0), ribbon_mat)
			return 0.034
		"lens":
			var handle_mat := StandardMaterial3D.new()
			handle_mat.albedo_color = Color(0.18, 0.11, 0.07)
			handle_mat.roughness = 0.55
			_add_mesh_cyl(parent, "Handle", 0.011, 0.013, 0.10, Vector3(0.0, 0.014, 0.055), handle_mat, Vector3(90.0, 0.0, 0.0))
			_add_mesh_cyl(parent, "Rim", 0.044, 0.044, 0.014, Vector3(0.0, 0.014, -0.025), mat, Vector3.ZERO)
			var glass_mat := StandardMaterial3D.new()
			glass_mat.albedo_color = Color(0.78, 0.90, 0.95)
			glass_mat.roughness = 0.12
			glass_mat.metallic = 0.15
			_add_mesh_cyl(parent, "Glass", 0.036, 0.036, 0.018, Vector3(0.0, 0.014, -0.025), glass_mat, Vector3.ZERO)
			return 0.032
		"vial":
			_add_mesh_cyl(parent, "GlassTube", 0.024, 0.024, 0.12, Vector3(0.0, 0.06, 0.0), mat, Vector3.ZERO)
			var cork_mat := StandardMaterial3D.new()
			cork_mat.albedo_color = Color(0.56, 0.40, 0.24)
			cork_mat.roughness = 0.82
			_add_mesh_cyl(parent, "Cork", 0.019, 0.017, 0.024, Vector3(0.0, 0.132, 0.0), cork_mat, Vector3.ZERO)
			return 0.145
		"key":
			_add_mesh_cyl(parent, "Bow", 0.022, 0.022, 0.008, Vector3(-0.032, 0.006, 0.0), mat, Vector3.ZERO)
			_add_mesh_box(parent, "Shaft", Vector3(0.068, 0.007, 0.009), Vector3(0.016, 0.006, 0.0), mat)
			_add_mesh_box(parent, "Bit", Vector3(0.014, 0.007, 0.018), Vector3(0.040, 0.006, 0.012), mat)
			return 0.020
		_:
			_add_mesh_box(parent, "ItemBox", Vector3(0.12, 0.08, 0.10), Vector3(0.0, 0.04, 0.0), mat)
			return 0.08


func _add_mesh_box(parent: Node3D, node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)


func _add_mesh_cyl(parent: Node3D, node_name: String, top_r: float, bottom_r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = h
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)


func pickup_world_item(pickup_key: String) -> StringName:
	if _inventory == null or not _world_pickups.has(pickup_key):
		return &""
	var rec: Dictionary = _world_pickups[pickup_key]
	var item_data: Dictionary = rec["item"]
	var added_slot: StringName = _inventory.call("add_item", item_data.duplicate(true))
	if added_slot == &"":
		_last_feedback = "Inventory full: cannot pick up %s." % ITEM_DATA_SCRIPT.get_display_name(item_data)
		_update_hud()
		return &""
	var node: Node3D = rec["node"]
	if is_instance_valid(node):
		node.queue_free()
	_world_pickups.erase(pickup_key)
	_last_feedback = "Picked up %s -> %s." % [ITEM_DATA_SCRIPT.get_display_name(item_data), String(added_slot)]
	_update_hud()
	return added_slot


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == ACTION_EQUIP_SATCHEL:
		if is_instance_valid(_satchel) and _inventory != null:
			var extra_slots := _satchel.equip_to_inventory(_inventory)
			if extra_slots > 0:
				_last_feedback = "Equipped Detective Satchel (+%d cells, 4x2 bag, 0 strap slots)." % extra_slots
			else:
				_last_feedback = "Could not equip Detective Satchel."
			_update_hud()
		return
	if action_id.begins_with(ACTION_PICKUP_PREFIX):
		var pickup_key := action_id.trim_prefix(ACTION_PICKUP_PREFIX)
		pickup_world_item(pickup_key)


func _on_inventory_changed() -> void:
	_update_hud()


func _on_container_equipped(kind: StringName, container_item: Dictionary, extra_slots: int) -> void:
	_last_feedback = "Container equipped: %s (%s, %d slots)." % [
		String(kind),
		ITEM_DATA_SCRIPT.get_display_name(container_item),
		extra_slots,
	]
	_update_hud()


func _on_items_dropped_to_world(items: Array[Dictionary]) -> void:
	if items.is_empty():
		return
	var base_pos := get_player_position()
	var fwd := Vector3(0.0, 0.0, -1.0)
	if is_instance_valid(_player):
		fwd = Vector3(-sin(_player.yaw), 0.0, -cos(_player.yaw)).normalized()
	for i in range(items.size()):
		var item: Dictionary = items[i]
		var lateral := Vector3(-fwd.z, 0.0, fwd.x) * (float(i) * 0.22)
		var drop_pos := base_pos + fwd * 0.85 + lateral
		drop_pos.x = clampf(drop_pos.x, -4.0, 4.0)
		drop_pos.z = clampf(drop_pos.z, -4.0, 4.0)
		drop_pos.y = 0.0
		_spawn_world_pickup(item, drop_pos, true)
		_dropped_count += 1
		_last_feedback = "Dropped %s onto floor at (%.2f, %.2f)." % [
			ITEM_DATA_SCRIPT.get_display_name(item),
			drop_pos.x,
			drop_pos.z,
		]
	_update_hud()


func _on_inventory_full(item: Dictionary) -> void:
	_last_feedback = "No space for %s." % ITEM_DATA_SCRIPT.get_display_name(item)
	_update_hud()


func _on_inventory_menu_toggled(_is_open: bool) -> void:
	_update_hud()


func _format_slot_item(container_id: StringName) -> String:
	if _inventory == null:
		return "-"
	var c = _inventory.call("get_storage_container", container_id)
	if c == null:
		return "-"
	var item: Dictionary = c.get_item_in_slot(0)
	return ITEM_DATA_SCRIPT.get_display_name(item) if not item.is_empty() else "(empty)"


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or _inventory == null:
		return
	var bag_c = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.CONTAINER_BAG)
	var strap_c = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.CONTAINER_STRAP)
	var pocket_c = _inventory.call("get_storage_container", SLOT_INVENTORY_SCRIPT.SLOT_POCKET)

	var bag_line := "None (equip Satchel on table)"
	if bag_c != null:
		bag_line = "%s (%dx%d, %d/%d cells, %d items)" % [
			bag_c.display_name,
			bag_c.grid_size.x,
			bag_c.grid_size.y,
			bag_c.get_used_cells(),
			bag_c.get_total_cells(),
			bag_c.get_item_count(),
		]
	var strap_line := "None (0 slots)" if strap_c == null else "%s (%d slots)" % [strap_c.display_name, strap_c.max_items]
	var pocket_line := "%d/%d cells" % [pocket_c.get_used_cells(), pocket_c.get_total_cells()] if pocket_c != null else "-"

	var lines: PackedStringArray = [
		"Detective Satchel Test Room (Hands + 1x2 Pocket -> 4x2 Bag, No Strap)",
		"Controls: [E] Equip/Pick Up | [I] Inventory | [F] Swap Hands | [H] Stow Right Hand | [Q] Drop Right Hand",
		"Hands: R=%s | L=%s | Pocket: %s" % [
			_format_slot_item(SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND),
			_format_slot_item(SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND),
			pocket_line,
		],
		"Bag: %s | Strap: %s" % [bag_line, strap_line],
		"World Pickups: %d | Dropped: %d | Status: %s" % [_world_pickups.size(), _dropped_count, _last_feedback],
	]
	_status_label.text = "\n".join(lines)
