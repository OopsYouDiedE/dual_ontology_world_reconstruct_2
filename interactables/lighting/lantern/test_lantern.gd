extends AcademyLevelBase

const LanternScript := preload("res://interactables/lighting/lantern/Lantern.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const COOL_DARKROOM := preload("res://framework/rendering/post/CoolDarkroomVisuals.gd")


class LightableTestProp extends StaticBody3D:
	var category: String = ""
	var base_mat: StandardMaterial3D
	var badge_mat: StandardMaterial3D
	var base_color: Color = Color(0.5, 0.5, 0.5)
	var is_lit: bool = false
	var last_intensity: float = 0.0
	var callback_count: int = 0

	func on_lamp_light_changed(lit: bool, intensity: float, _source: Node) -> void:
		is_lit = lit
		last_intensity = intensity
		callback_count += 1
		if badge_mat != null:
			if lit:
				badge_mat.albedo_color = Color(0.25, 0.96, 0.45)
				badge_mat.emission_enabled = true
				badge_mat.emission = Color(0.28, 0.96, 0.45)
				badge_mat.emission_energy_multiplier = 1.4 + intensity * 1.4
			else:
				badge_mat.albedo_color = Color(0.30, 0.32, 0.36)
				badge_mat.emission_enabled = false
				badge_mat.emission_energy_multiplier = 0.0
		if base_mat != null:
			if lit:
				base_mat.emission_enabled = true
				base_mat.emission = base_color * 0.45
				base_mat.emission_energy_multiplier = 0.35 + intensity * 0.45
			else:
				base_mat.emission_enabled = false
				base_mat.emission_energy_multiplier = 0.0


@onready var _table: Node3D = $StudyTable
@onready var _lantern: LanternScript = $Lantern
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node
var _inventory_hud: CanvasLayer
var _status_label: Label
var _targets: Array[LightableTestProp] = []
var _divider_pillar: StaticBody3D
var _edge_pass: MeshInstance3D = null
var _edge_clarity_enabled: bool = true
var _lantern_state: String = "world" # "world" | "left_hand" | "right_hand" | "stowed"
var _stowed_lit_state: bool = true


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_lantern",
		"title": "提灯白模测试",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": true,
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
	_enforce_dark_room_environment()
	_build_test_props_and_divider()
	_mount_inventory_hud()
	_build_status_overlay()

	var table_y := _get_table_top_y()
	_lantern.position = Vector3(0.0, table_y, 0.0)
	_lantern.configure_interactable("pickup_lantern", _lantern.title_key, _lantern.verb_key, "brass_lantern", true, Vector3(0.0, 0.24, 0.0))
	_lantern.lit_targets_changed.connect(_on_lit_targets_changed)
	_lantern.lamp_toggled.connect(_on_lantern_toggled)

	if is_instance_valid(_player):
		_player.allow_lamp_toggle = true
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-14.0)
		_player.lantern_toggled.connect(_on_player_lantern_toggled)
		if is_instance_valid(_player.camera):
			_edge_pass = COOL_DARKROOM.attach_edge_pass(_player.camera)
			COOL_DARKROOM.set_edge_enabled(_edge_pass, _edge_clarity_enabled)
	_update_hud()


func _on_world_rules_attached() -> void:
	_enforce_dark_room_environment()
	_disable_whitebox_fresnel_in_scene()


func _enforce_dark_room_environment() -> void:
	for lname in ["WhiteboxKeyLight", "WhiteboxFillLight", "CompatibilityFillLight"]:
		var dl := get_node_or_null(lname) as Light3D
		if is_instance_valid(dl):
			dl.visible = false
			dl.queue_free()
	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if is_instance_valid(world_env) and world_env.environment != null:
		COOL_DARKROOM.apply_cool_darkroom_environment(world_env.environment)


func set_edge_clarity_enabled(enabled: bool) -> void:
	_edge_clarity_enabled = enabled
	if is_instance_valid(_edge_pass):
		COOL_DARKROOM.set_edge_enabled(_edge_pass, enabled)
	elif is_instance_valid(_player) and is_instance_valid(_player.camera):
		_edge_pass = COOL_DARKROOM.attach_edge_pass(_player.camera)
		COOL_DARKROOM.set_edge_enabled(_edge_pass, enabled)
	_update_hud()


func _disable_whitebox_fresnel_in_scene() -> void:
	var clones: Dictionary = {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.material_override is ShaderMaterial:
			var sm := mi.material_override as ShaderMaterial
			if sm.shader != null and sm.shader.resource_path.to_lower().contains("whiteboxclay"):
				if not clones.has(sm):
					var copy := sm.duplicate() as ShaderMaterial
					copy.set_shader_parameter("fresnel_strength", 0.0)
					clones[sm] = copy
				mi.material_override = clones[sm]
		for i in range(mi.mesh.get_surface_count()):
			var surf_mat := mi.get_surface_override_material(i)
			if surf_mat is ShaderMaterial:
				var sm2 := surf_mat as ShaderMaterial
				if sm2.shader != null and sm2.shader.resource_path.to_lower().contains("whiteboxclay"):
					if not clones.has(sm2):
						var copy2 := sm2.duplicate() as ShaderMaterial
						copy2.set_shader_parameter("fresnel_strength", 0.0)
						clones[sm2] = copy2
					mi.set_surface_override_material(i, clones[sm2])


func _mount_inventory_hud() -> void:
	_inventory = SLOT_INVENTORY_SCRIPT.new()
	_inventory.name = "SlotInventory"
	add_child(_inventory)
	_inventory.inventory_changed.connect(_on_inventory_changed)
	_inventory.hands_swapped.connect(_on_hands_swapped)
	_inventory.items_dropped_to_world.connect(_on_items_dropped_to_world)

	_inventory_hud = INVENTORY_HUD_SCRIPT.new() as CanvasLayer
	_inventory_hud.name = "InventoryHud"
	_inventory_hud.visible = true
	add_child(_inventory_hud)
	if _inventory_hud.has_method("bind_inventory"):
		_inventory_hud.call("bind_inventory", _inventory)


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
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color("f2efe9"))
	panel.add_child(_status_label)
	ui_layer.add_child(panel)


func _get_table_top_y() -> float:
	if is_instance_valid(_table):
		var th: Variant = _table.get("table_height")
		if th != null:
			return _table.global_position.y + float(th)
	return 0.78


func _add_pedestal(ped_name: String, pos: Vector3, size: Vector3) -> void:
	var ped := StaticBody3D.new()
	ped.name = ped_name
	ped.position = pos
	ped.set_meta(&"whitebox_preserve", true)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.20, 0.17)
	mat.roughness = 0.85
	mi.material_override = mat
	ped.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	ped.add_child(cs)
	add_child(ped)


func _build_test_props_and_divider() -> void:
	var table_y := _get_table_top_y()

	# Pedestals for nearby and far targets
	_add_pedestal("NearPedestal", Vector3(1.05, 0.36, 0.35), Vector3(0.42, 0.72, 0.42))
	_add_pedestal("FarPedestal", Vector3(-3.30, 0.40, -3.20), Vector3(0.46, 0.80, 0.46))
	_add_pedestal("OccludedPedestal", Vector3(0.0, 0.38, -1.50), Vector3(0.42, 0.76, 0.42))

	# Thick divider pillar between lantern (0, 0.93, 0) and OccludedCase (0, 0.85, -1.50)
	_divider_pillar = StaticBody3D.new()
	_divider_pillar.name = "DividerPillar"
	_divider_pillar.position = Vector3(0.0, 1.20, -1.02)
	_divider_pillar.collision_layer = 1
	_divider_pillar.set_meta(&"whitebox_preserve", true)
	var p_mi := MeshInstance3D.new()
	var p_bm := BoxMesh.new()
	p_bm.size = Vector3(1.10, 2.40, 0.34)
	p_mi.mesh = p_bm
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.32, 0.24, 0.22)
	p_mat.roughness = 0.82
	p_mi.material_override = p_mat
	_divider_pillar.add_child(p_mi)
	var p_cs := CollisionShape3D.new()
	var p_bs := BoxShape3D.new()
	p_bs.size = Vector3(1.10, 2.40, 0.34)
	p_cs.shape = p_bs
	_divider_pillar.add_child(p_cs)
	add_child(_divider_pillar)

	# 5 lightable targets: 2 Near (<= 1.4m), 2 Far (>= 4.0m), 1 Occluded (~1.5m behind divider)
	var specs: Array[Dictionary] = [
		{
			"name": "NearTableJournal",
			"category": "near",
			"pos": Vector3(-0.48, table_y + 0.035, -0.15),
			"size": Vector3(0.22, 0.07, 0.28),
			"color": Color(0.54, 0.26, 0.18),
		},
		{
			"name": "NearPedestalRelic",
			"category": "near",
			"pos": Vector3(1.05, 0.72 + 0.09, 0.35),
			"size": Vector3(0.18, 0.18, 0.18),
			"color": Color(0.76, 0.60, 0.26),
		},
		{
			"name": "FarBackLeftBust",
			"category": "far",
			"pos": Vector3(-3.30, 0.80 + 0.14, -3.20),
			"size": Vector3(0.22, 0.28, 0.22),
			"color": Color(0.52, 0.56, 0.64),
		},
		{
			"name": "FarBackRightCrate",
			"category": "far",
			"pos": Vector3(3.50, 0.28, -2.90),
			"size": Vector3(0.56, 0.56, 0.56),
			"color": Color(0.46, 0.38, 0.28),
		},
		{
			"name": "OccludedDividerCase",
			"category": "occluded",
			"pos": Vector3(0.0, 0.76 + 0.09, -1.50),
			"size": Vector3(0.24, 0.18, 0.18),
			"color": Color(0.24, 0.42, 0.56),
		},
	]

	for spec in specs:
		var sz: Vector3 = spec["size"]
		var prop := LightableTestProp.new()
		prop.name = String(spec["name"])
		prop.category = String(spec["category"])
		prop.base_color = spec["color"]
		prop.position = spec["pos"]
		prop.set_meta(&"whitebox_preserve", true)
		prop.add_to_group(&"lightable")
		prop.set_meta(&"light_sample_offset", Vector3(0.0, 0.04, 0.0))

		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = sz
		mi.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = prop.base_color
		mat.roughness = 0.52
		mi.material_override = mat
		prop.base_mat = mat
		prop.add_child(mi)

		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		prop.add_child(cs)

		var badge := MeshInstance3D.new()
		badge.name = "LitBadge"
		var sm := SphereMesh.new()
		sm.radius = 0.032
		sm.height = 0.064
		badge.mesh = sm
		badge.position = Vector3(0.0, sz.y * 0.5 + 0.08, 0.0)
		var badge_mat := StandardMaterial3D.new()
		badge_mat.albedo_color = Color(0.30, 0.32, 0.36)
		badge.material_override = badge_mat
		prop.badge_mat = badge_mat
		prop.add_child(badge)

		add_child(prop)
		_targets.append(prop)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "pickup_lantern":
		pickup_lantern()


func pickup_lantern() -> bool:
	if _lantern_state != "world" or not is_instance_valid(_lantern) or _inventory == null:
		return false
	var item: Dictionary = _lantern.make_inventory_item()
	var placed_uid: String = _inventory.add_item_to_container(SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND, item)
	if placed_uid.is_empty():
		placed_uid = _inventory.add_item_to_container(SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item)
	if placed_uid.is_empty():
		return false
	_sync_carried_lantern_from_inventory()
	return true


func _find_lantern_location() -> String:
	if _inventory == null:
		return "world"
	var lh: Variant = _inventory.get_storage_container(SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND)
	if lh != null:
		var lp: Dictionary = lh.get_placement_in_slot(0)
		if not lp.is_empty() and str((lp["item"] as Dictionary).get("id", "")) == "brass_lantern":
			return "left_hand"
	var rh: Variant = _inventory.get_storage_container(SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND)
	if rh != null:
		var rp: Dictionary = rh.get_placement_in_slot(0)
		if not rp.is_empty() and str((rp["item"] as Dictionary).get("id", "")) == "brass_lantern":
			return "right_hand"
	for cid in [SLOT_INVENTORY_SCRIPT.SLOT_POCKET, SLOT_INVENTORY_SCRIPT.CONTAINER_BAG, SLOT_INVENTORY_SCRIPT.CONTAINER_STRAP]:
		var c: Variant = _inventory.get_storage_container(cid)
		if c == null:
			continue
		for p in c.get_placements():
			if str((p["item"] as Dictionary).get("id", "")) == "brass_lantern":
				return "stowed"
	return "world"


func _sync_carried_lantern_from_inventory() -> void:
	if not is_instance_valid(_lantern) or not is_instance_valid(_player):
		return
	var target_state := _find_lantern_location()
	if target_state == _lantern_state:
		_update_hud()
		return

	var prev_state := _lantern_state
	_lantern_state = target_state

	match target_state:
		"left_hand":
			_lantern.visible = true
			_lantern.set_world_collision_enabled(false)
			_lantern.configure_interactable("pickup_lantern", _lantern.title_key, _lantern.verb_key, "brass_lantern", false, Vector3(0.0, 0.24, 0.0))
			_player.hold_lantern(_lantern)
			_lantern.set_carrier_exclude_rid(_player.get_rid())
			if prev_state == "stowed":
				_lantern.set_lamp_on(_stowed_lit_state)
			_player.lantern_lit = _lantern.is_on
			_lantern.force_rescan()
			_lantern.request_rescan()
		"right_hand":
			_lantern.visible = true
			_lantern.set_world_collision_enabled(false)
			_lantern.configure_interactable("pickup_lantern", _lantern.title_key, _lantern.verb_key, "brass_lantern", false, Vector3(0.0, 0.24, 0.0))
			_player.held_lantern = _lantern
			if _lantern.get_parent() != _player.right_hand:
				_lantern.reparent(_player.right_hand, false)
			_lantern.transform = ShoulderPlayer3D.LANTERN_RING_GRIP.affine_inverse()
			_lantern.set_carrier_exclude_rid(_player.get_rid())
			if prev_state == "stowed":
				_lantern.set_lamp_on(_stowed_lit_state)
			_player.lantern_lit = _lantern.is_on
			_lantern.force_rescan()
			_lantern.request_rescan()
		"stowed":
			_stowed_lit_state = _lantern.is_on
			_lantern.set_lamp_on(false)
			_lantern.visible = false
			_lantern.set_world_collision_enabled(false)
			_lantern.set_carrier_exclude_rid(RID())
			if _player.held_lantern == _lantern:
				_player.held_lantern = null
			if _lantern.get_parent() != self:
				_lantern.reparent(self, false)
			_lantern.force_rescan()
		"world":
			_drop_lantern_to_world()

	_update_hud()


func _drop_lantern_to_world() -> void:
	if not is_instance_valid(_lantern) or not is_instance_valid(_player):
		return
	var was_stowed_off := (not _lantern.visible)
	if _player.held_lantern == _lantern:
		_player.held_lantern = null
	if _lantern.get_parent() != self:
		_lantern.reparent(self, true)
	var drop_xf: Transform3D = _player.compute_drop_transform(0.85, 0.0)
	_lantern.global_transform = drop_xf
	_lantern.visible = true
	if was_stowed_off:
		_lantern.set_lamp_on(_stowed_lit_state)
	_lantern.set_world_collision_enabled(true)
	_lantern.set_carrier_exclude_rid(RID())
	_lantern.configure_interactable("pickup_lantern", _lantern.title_key, _lantern.verb_key, "brass_lantern", true, Vector3(0.0, 0.24, 0.0))
	_lantern.force_rescan()
	_lantern.request_rescan()


func _on_inventory_changed() -> void:
	_sync_carried_lantern_from_inventory()


func _on_hands_swapped(_left_item: Dictionary, _right_item: Dictionary) -> void:
	_sync_carried_lantern_from_inventory()


func _on_items_dropped_to_world(items: Array[Dictionary]) -> void:
	for item in items:
		if str(item.get("id", "")) == "brass_lantern":
			_lantern_state = "world"
			_drop_lantern_to_world()
			_update_hud()
			return


func _on_lantern_toggled(_enabled: bool) -> void:
	if is_instance_valid(_player) and _player.held_lantern == _lantern:
		_player.lantern_lit = _lantern.is_on
	_update_hud()


func _on_player_lantern_toggled(_lit: bool) -> void:
	_update_hud()


func _on_lit_targets_changed(_lit_nodes: Array) -> void:
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	match ke.physical_keycode:
		KEY_R:
			# Fallback when lantern is in right hand (ShoulderPlayer3D handles left hand natively)
			if _lantern_state == "right_hand" and is_instance_valid(_lantern):
				_lantern.toggle()
				get_viewport().set_input_as_handled()
		KEY_H:
			# Fallback when lantern is in left hand (InventoryHud handles right hand natively)
			if _lantern_state == "left_hand" and _inventory != null:
				var stowed_uid: String = _inventory.stow_hand_item(SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND)
				if not stowed_uid.is_empty():
					get_viewport().set_input_as_handled()


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or not is_instance_valid(_lantern):
		return
	var lines: PackedStringArray = []
	lines.append("提灯白模测试 (短距局部照明 + 遮挡 + 拾取/切手/收纳/丢弃)")
	lines.append("操作: [WASD] 移动 | [E] 拾取 | [R] 开关 | [F] 换手 | [H] 收纳 | [Q] 丢弃/放置 | [I] 背包")
	lines.append("提灯状态: %s | 持有位置: %s | 半径: %.1fm" % [
		"开启" if _lantern.is_on else "关闭",
		_lantern_state,
		_lantern.light_radius,
	])
	var lit_count := 0
	for prop in _targets:
		var lit: bool = bool(prop.get_meta(LanternScript.META_LIT, false))
		var intensity: float = float(prop.get_meta(LanternScript.META_INTENSITY, 0.0))
		var in_grp: bool = prop.is_in_group(LanternScript.LIT_GROUP)
		if lit:
			lit_count += 1
		lines.append("  • %-19s [%-8s] | lit=%-5s | intensity=%.2f | group=%s" % [
			prop.name,
			prop.category,
			str(lit),
			intensity,
			"lit_objects" if in_grp else "-",
		])
	lines.append("已标记光照物体: %d / %d" % [lit_count, _targets.size()])
	_status_label.text = "\n".join(lines)
