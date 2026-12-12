extends AcademyLevelBase

const DeskLampScript := preload("res://interactables/lighting/desk_lamp/DeskLamp.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")

@onready var _desk: Node3D = $StudyDesk
@onready var _lamp: DeskLampScript = $DeskLamp
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node
var _inventory_hud: CanvasLayer
var _status_label: Label
var _targets: Array[Dictionary] = []
var _occluder: StaticBody3D
var _occluder_active: bool = false


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_desk_lamp",
		"title": "台灯白模测试",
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
	_enforce_dark_room_environment()
	_build_desk_and_targets()
	_build_occluder()
	_mount_inventory_hud()
	_build_status_overlay()

	_lamp.configure_interactable("toggle_desk_lamp", _lamp.title_key, _lamp.verb_key, "desk_lamp", true, Vector3(0.0, 0.28, 0.0))
	_lamp.lit_targets_changed.connect(_on_lit_targets_changed)
	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-16.0)
	_update_hud()


func _on_world_rules_attached() -> void:
	_enforce_dark_room_environment()
	_disable_whitebox_fresnel_in_scene()


func _enforce_dark_room_environment() -> void:
	# Strip any auto-injected studio lights and lock 1-1 lights-off darkness
	for lname in ["WhiteboxKeyLight", "WhiteboxFillLight", "CompatibilityFillLight"]:
		var dl := get_node_or_null(lname) as Light3D
		if is_instance_valid(dl):
			dl.visible = false
			dl.queue_free()
	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.005, 0.007, 0.012, 1.0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_sky_contribution = 0.0
		env.ambient_light_color = Color(0.10, 0.13, 0.20, 1.0)
		env.ambient_light_energy = 0.018
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = 0.95
		env.fog_enabled = false


func _disable_whitebox_fresnel_in_scene() -> void:
	# Zero out WhiteboxClay grazing fresnel emission (same as Level 1-1 EnvVol_RoomDark)
	# using local ShaderMaterial clones so shared WhiteboxRenderSystem cache stays untouched.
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
	if is_instance_valid(_desk):
		var th: Variant = _desk.get("table_height")
		if th != null:
			return _desk.global_position.y + float(th)
	return 0.78


func _build_desk_and_targets() -> void:
	var table_y := _get_table_top_y()
	_lamp.position = Vector3(0.0, table_y, 0.16)
	_lamp.head_yaw_deg = 0.0

	var specs: Array[Dictionary] = [
		{"name": "LeatherJournal", "xz": Vector2(0.0, -0.45), "size": Vector3(0.22, 0.05, 0.28), "color": Color(0.46, 0.22, 0.16)},
		{"name": "BrassCompass", "xz": Vector2(-0.46, -0.42), "size": Vector3(0.11, 0.07, 0.11), "color": Color(0.74, 0.58, 0.24)},
		{"name": "InkwellBottle", "xz": Vector2(0.46, -0.40), "size": Vector3(0.10, 0.11, 0.10), "color": Color(0.22, 0.34, 0.48)},
		{"name": "PocketWatch", "xz": Vector2(-0.84, -0.10), "size": Vector3(0.12, 0.06, 0.12), "color": Color(0.78, 0.66, 0.34)},
		{"name": "ArchiveBox", "xz": Vector2(0.84, -0.12), "size": Vector3(0.18, 0.14, 0.18), "color": Color(0.42, 0.36, 0.28)},
	]

	for spec in specs:
		var sz: Vector3 = spec["size"]
		var xz: Vector2 = spec["xz"]
		var body := StaticBody3D.new()
		body.name = String(spec["name"])
		body.position = Vector3(xz.x, table_y + sz.y * 0.5, xz.y)
		body.set_meta(&"whitebox_preserve", true)
		body.add_to_group(&"lightable")
		body.set_meta(&"light_sample_offset", Vector3(0.0, 0.04, 0.0))

		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = spec["size"]
		mi.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec["color"]
		mat.roughness = 0.55
		mi.material_override = mat
		body.add_child(mi)

		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec["size"]
		cs.shape = shape
		body.add_child(cs)

		var badge := MeshInstance3D.new()
		badge.name = "LitBadge"
		var sm := SphereMesh.new()
		sm.radius = 0.026
		sm.height = 0.052
		badge.mesh = sm
		badge.position = Vector3(0.0, (spec["size"] as Vector3).y * 0.5 + 0.07, 0.0)
		var badge_mat := StandardMaterial3D.new()
		badge_mat.albedo_color = Color(0.32, 0.34, 0.38)
		badge.material_override = badge_mat
		body.add_child(badge)

		add_child(body)
		_targets.append({"node": body, "badge_mat": badge_mat})


func _build_occluder() -> void:
	_occluder = StaticBody3D.new()
	_occluder.name = "OccluderScreen"
	_occluder.set_meta(&"whitebox_preserve", true)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.38, 0.04)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.24, 0.22)
	mat.roughness = 0.7
	mi.material_override = mat
	_occluder.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.55, 0.38, 0.04)
	cs.shape = bs
	_occluder.add_child(cs)
	add_child(_occluder)
	_apply_occluder_state()


func _apply_occluder_state() -> void:
	var table_y := _get_table_top_y()
	if _occluder_active:
		_occluder.position = Vector3(0.0, table_y + 0.19, -0.18)
		_occluder.visible = true
		_occluder.collision_layer = 1
	else:
		_occluder.position = Vector3(0.0, -5.0, -0.18)
		_occluder.visible = false
		_occluder.collision_layer = 0
	if is_instance_valid(_lamp):
		_lamp.force_rescan()
		_lamp.request_rescan()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "toggle_desk_lamp":
		_lamp.toggle()
		_update_hud()


func _process(delta: float) -> void:
	var changed := false
	if Input.is_key_pressed(KEY_J):
		_lamp.rotate_head(75.0 * delta)
		changed = true
	if Input.is_key_pressed(KEY_K):
		_lamp.rotate_head(-75.0 * delta)
		changed = true
	if changed:
		_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			_occluder_active = not _occluder_active
			_apply_occluder_state()
			_update_hud()


func _on_lit_targets_changed(_lit_nodes: Array) -> void:
	_refresh_badges()
	_update_hud()


func _refresh_badges() -> void:
	for entry in _targets:
		var node: Node3D = entry["node"]
		var badge_mat: StandardMaterial3D = entry["badge_mat"]
		var lit: bool = bool(node.get_meta(DeskLampScript.META_LIT, false))
		var intensity: float = float(node.get_meta(DeskLampScript.META_INTENSITY, 0.0))
		if lit:
			badge_mat.albedo_color = Color(0.25, 0.95, 0.45)
			badge_mat.emission_enabled = true
			badge_mat.emission = Color(0.30, 0.95, 0.45)
			badge_mat.emission_energy_multiplier = 1.2 + intensity * 1.4
		else:
			badge_mat.albedo_color = Color(0.30, 0.32, 0.36)
			badge_mat.emission_enabled = false
			badge_mat.emission_energy_multiplier = 0.0


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	_refresh_badges()
	var lines: PackedStringArray = []
	lines.append("台灯白模测试 (含主角 & 正式 HUD — 昏暗房间光照标记)")
	lines.append("操作: [WASD] 移动 | 靠近按 [E] 开关 | [J/K] 旋转灯头 | [B] 遮挡板 | [I] 背包 | [F4] 视角")
	lines.append("状态: %s | 灯头偏航: %.0f° | 遮挡板: %s" % [
		"开启" if _lamp.is_on else "关闭",
		_lamp.head_yaw_deg,
		"阻挡中" if _occluder_active else "移除",
	])
	var lit_count := 0
	for entry in _targets:
		var node: Node3D = entry["node"]
		var lit: bool = bool(node.get_meta(DeskLampScript.META_LIT, false))
		var intensity: float = float(node.get_meta(DeskLampScript.META_INTENSITY, 0.0))
		var in_grp: bool = node.is_in_group(DeskLampScript.LIT_GROUP)
		if lit:
			lit_count += 1
		lines.append("  • %-14s | lit=%-5s | intensity=%.2f | group=%s" % [
			node.name,
			str(lit),
			intensity,
			"lit_objects" if in_grp else "-",
		])
	lines.append("已自动标记光照物体: %d / %d" % [lit_count, _targets.size()])
	_status_label.text = "\n".join(lines)
