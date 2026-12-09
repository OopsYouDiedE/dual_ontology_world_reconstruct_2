extends AcademyLevelBase
class_name ControllerShowcaseTestbedLevel
## Interactive 3D Controller & IK Showcase Gym (`levels/sandbox/controller_showcase_testbed.tscn`).
## Demonstrates the sculpted UE5-Manny-style whitebox mannequin, all 31 bound animations,
## TwoBoneIK3D Foot IK on stairs/slopes, ALS-style spine banking/lean, and interactive stations.

const PlayerScript := preload("res://gameplay/player/ShoulderPlayer3D.gd")

var player: ShoulderPlayer3D
var gym_root: Node3D
var lantern_prop: Node3D
var _hud_panel: PanelContainer
var _hud_label: Label
var _stage_banner: Label
var _lantern_carried := false


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "controller_showcase_testbed",
		"title": "3D Controller & IK Showcase Gym",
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


func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return player


func _on_level_ready() -> void:
	gym_root = Node3D.new()
	gym_root.name = "ControllerGym"
	add_child(gym_root)

	_build_arena()
	_build_foot_ik_zone()
	_build_parkour_zone()
	_build_interactive_stations()
	_spawn_player()
	_build_telemetry_hud()

	# Apply unified 1m-grid whitebox clay across all gym geometry
	WhiteboxRender.apply_to_scene(gym_root)
	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(gym_root)
		runtime.refresh_interactions()


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.hero_id = "whitebox"
	player.position = Vector3(0.0, 0.02, 2.2)
	player.allow_lamp_toggle = true
	player.allow_crouch = true
	player.allow_controller_actions = true
	add_child(player)


func _add_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, role: String = "prop", rot_deg: Vector3 = Vector3.ZERO, add_collision: bool = true) -> MeshInstance3D:
	var body: Node3D = parent
	if add_collision:
		var sb := StaticBody3D.new()
		sb.name = box_name + "_Body"
		sb.position = pos
		sb.rotation_degrees = rot_deg
		parent.add_child(sb)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		sb.add_child(col)
		body = sb

	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = WhiteboxRender.get_material(role)
	if not add_collision:
		mi.position = pos
		mi.rotation_degrees = rot_deg
	body.add_child(mi)
	return mi


func _add_sign(parent: Node3D, text: String, pos: Vector3, rot_y_deg: float = 0.0) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 34
	lbl.pixel_size = 0.0045
	lbl.modulate = Color(0.18, 0.22, 0.28, 1.0)
	lbl.outline_modulate = Color(0.95, 0.96, 0.98, 1.0)
	lbl.outline_size = 6
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.position = pos
	lbl.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	lbl.set_meta("whitebox_preserve", true)
	parent.add_child(lbl)


func _build_arena() -> void:
	# 18m x 18m floor with crisp 1m architectural ruler grid
	_add_box(gym_root, "ArenaFloor", Vector3(18.0, 0.4, 18.0), Vector3(0.0, -0.2, 0.0), "floor")
	# Perimeter walls (4.2m high)
	_add_box(gym_root, "NorthWall", Vector3(18.0, 4.2, 0.35), Vector3(0.0, 2.1, -9.0), "wall")
	_add_box(gym_root, "SouthWall", Vector3(18.0, 4.2, 0.35), Vector3(0.0, 2.1, 9.0), "wall")
	_add_box(gym_root, "EastWall", Vector3(0.35, 4.2, 18.0), Vector3(9.0, 2.1, 0.0), "wall")
	_add_box(gym_root, "WestWall", Vector3(0.35, 4.2, 18.0), Vector3(-9.0, 2.1, 0.0), "wall")


func _build_foot_ik_zone() -> void:
	var zone := Node3D.new()
	zone.name = "FootIKZone"
	gym_root.add_child(zone)
	# 5-step staircase on east side (x = 4.2, rising toward -z)
	for i in range(5):
		var h := (i + 1) * 0.22
		_add_box(zone, "StairStep_%d" % i, Vector3(2.0, h, 0.44), Vector3(4.2, h * 0.5, 1.6 - i * 0.44), "door")
	# Top landing platform
	_add_box(zone, "StairLanding", Vector3(4.4, 1.1, 2.0), Vector3(5.4, 0.55, -1.4), "wall")
	# Smooth 18-degree slope ramp descending back to +z
	_add_box(zone, "SlopeRamp", Vector3(2.0, 0.22, 3.6), Vector3(6.6, 0.48, 1.25), "floor", Vector3(18.0, 0.0, 0.0))
	# Uneven Foot IK stepping pads
	_add_box(zone, "FootIKPad_Low", Vector3(0.85, 0.16, 0.85), Vector3(3.4, 0.08, 3.4), "door")
	_add_box(zone, "FootIKPad_Mid", Vector3(0.85, 0.28, 0.85), Vector3(4.4, 0.14, 3.4), "door")
	_add_sign(zone, "FOOT IK · STAIRS & RAMP", Vector3(5.4, 2.2, -2.2), 0.0)


func _build_parkour_zone() -> void:
	var zone := Node3D.new()
	zone.name = "ParkourZone"
	gym_root.add_child(zone)
	# 1.0m mantle/climb block
	_add_box(zone, "ClimbBlock_1m", Vector3(2.4, 1.0, 1.4), Vector3(-1.2, 0.5, -5.2), "door")
	# Low clearance slide/crouch archway (1.35m clearance)
	_add_box(zone, "SlideArchLeft", Vector3(0.35, 2.4, 1.4), Vector3(1.1, 1.2, -5.2), "wall")
	_add_box(zone, "SlideArchRight", Vector3(0.35, 2.4, 1.4), Vector3(3.1, 1.2, -5.2), "wall")
	_add_box(zone, "SlideArchTop", Vector3(2.35, 1.05, 1.4), Vector3(2.1, 1.875, -5.2), "door")
	_add_sign(zone, "CLIMB 1m · CROUCH / SLIDE ARCH", Vector3(0.5, 2.8, -5.8), 0.0)


func _build_interactive_stations() -> void:
	var zone := Node3D.new()
	zone.name = "InteractiveStations"
	gym_root.add_child(zone)

	var stations := [
		{"id": "st_lantern", "label": "提灯台 (idle_lantern / walk_carry)", "action": "station_lantern", "pos": Vector3(-5.2, 0.0, -4.0), "size": Vector3(0.6, 0.9, 0.6)},
		{"id": "st_interact", "label": "控制台 (interact)", "action": "station_interact", "pos": Vector3(-5.2, 0.0, -2.2), "size": Vector3(0.9, 1.05, 0.55)},
		{"id": "st_pickup", "label": "拾取台 (pickup)", "action": "station_pickup", "pos": Vector3(-5.2, 0.0, -0.4), "size": Vector3(0.9, 0.78, 0.65)},
		{"id": "st_chest", "label": "补给箱 (chest_open)", "action": "station_chest", "pos": Vector3(-5.2, 0.0, 1.4), "size": Vector3(0.95, 0.58, 0.6)},
		{"id": "st_push", "label": "推箱 (push)", "action": "station_push", "pos": Vector3(-5.2, 0.0, 3.2), "size": Vector3(0.95, 0.95, 0.95)},
		{"id": "st_repair", "label": "修理机 (repair)", "action": "station_repair", "pos": Vector3(-5.2, 0.0, 5.0), "size": Vector3(0.85, 0.85, 0.7)},
		{"id": "st_sit", "label": "长椅 (sit_enter / sit / sit_exit)", "action": "station_sit", "pos": Vector3(-2.6, 0.0, 5.4), "size": Vector3(1.5, 0.46, 0.55)},
		{"id": "st_talk", "label": "通讯桩 (talk)", "action": "station_talk", "pos": Vector3(-0.2, 0.0, 5.4), "size": Vector3(0.55, 1.55, 0.55)},
	]

	for st in stations:
		var pos: Vector3 = st["pos"]
		var sz: Vector3 = st["size"]
		_add_box(zone, st["id"], sz, pos + Vector3(0.0, sz.y * 0.5, 0.0), "interactable")
		var inter := AcademyInteractable.new()
		inter.name = st["id"] + "_Interactable"
		inter.position = pos + Vector3(0.0, sz.y + 0.15, 0.0)
		inter.interactable_id = st["id"]
		inter.title_zh = st["label"]
		inter.title_en = st["label"]
		inter.verb_zh = "互动"
		inter.verb_en = "Use"
		inter.action_id = st["action"]
		inter.anchor_offset = Vector3(0.0, 0.25, 0.0)
		zone.add_child(inter)

	# Glowing whitebox lantern prop resting on the lantern stand
	lantern_prop = Node3D.new()
	lantern_prop.name = "DemoLantern"
	lantern_prop.position = Vector3(-5.2, 1.05, -4.0)
	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.09
	sph.height = 0.22
	bulb.mesh = sph
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(1.0, 0.88, 0.55)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.80, 0.38)
	em.emission_energy_multiplier = 2.0
	bulb.material_override = em
	bulb.set_meta("whitebox_preserve", true)
	lantern_prop.add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.86, 0.58)
	light.light_energy = 1.4
	light.omni_range = 5.5
	lantern_prop.add_child(light)
	zone.add_child(lantern_prop)

	_add_sign(zone, "INTERACTIVE STATIONS (PRESS E)", Vector3(-5.2, 2.4, 0.4), 90.0)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if not is_instance_valid(player):
		return
	match action_id:
		"station_lantern":
			_toggle_demo_lantern()
		"station_interact":
			player.trigger_controller_action(&"interact")
		"station_pickup":
			player.trigger_controller_action(&"pickup")
		"station_chest":
			player.trigger_controller_action(&"chest_open")
		"station_push":
			player.trigger_controller_action(&"push")
		"station_repair":
			player.trigger_controller_action(&"repair")
		"station_sit":
			player.trigger_controller_action(&"sit")
		"station_talk":
			player.trigger_controller_action(&"talk")


func _toggle_demo_lantern() -> void:
	if not is_instance_valid(player) or not is_instance_valid(lantern_prop):
		return
	if not _lantern_carried:
		_lantern_carried = true
		player.hold_lantern(lantern_prop, Transform3D.IDENTITY)
	else:
		_lantern_carried = false
		player.held_lantern = null
		lantern_prop.reparent(gym_root, true)
		lantern_prop.position = Vector3(-5.2, 1.05, -4.0)


func _build_telemetry_hud() -> void:
	_hud_panel = PanelContainer.new()
	_hud_panel.name = "ControllerTelemetryPanel"
	_hud_panel.position = Vector2(18, 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.13, 0.78)
	sb.border_color = Color(0.75, 0.80, 0.88, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	_hud_panel.add_theme_stylebox_override("panel", sb)

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 14)
	_hud_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	_hud_panel.add_child(_hud_label)
	ui_layer.add_child(_hud_panel)

	_stage_banner = Label.new()
	_stage_banner.name = "ShowcaseStageBanner"
	_stage_banner.position = Vector2(18, 668)
	_stage_banner.add_theme_font_size_override("font_size", 20)
	_stage_banner.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	_stage_banner.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.10, 0.9))
	_stage_banner.add_theme_constant_override("outline_size", 4)
	_stage_banner.text = ""
	ui_layer.add_child(_stage_banner)


func set_showcase_banner(text: String) -> void:
	if is_instance_valid(_stage_banner):
		_stage_banner.text = text


func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(_hud_label):
		return
	var anim := player.visual.get_meta("character_animator", null) as CharacterAnimator if is_instance_valid(player.visual) else null
	var clip := str(anim.current_clip()) if anim != null else "none"
	var foot_ik := anim.is_feature_enabled(&"foot_ik") if anim != null else false
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_hud_label.text = (
		"3D Controller Showcase · gl_compatibility (AgX + 1m Grid)\n"
		+ "Clip: %s   |   Speed: %.2f m/s   |   Grounded: %s   |   Foot IK: %s\n"
		+ "WASD 移动 · Shift 冲刺 · Alt 慢步 · C/Ctrl 蹲/滑铲 · Space 跳 · Z 翻滚 · G 攀爬 · E 交互 · 1-9 全动作"
	) % [clip, speed, "ON" if player.is_on_floor() else "AIR", "ON" if foot_ik else "OFF"]
