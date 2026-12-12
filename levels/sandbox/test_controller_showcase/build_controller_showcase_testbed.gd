extends SceneTree
## Builds levels/sandbox/test_controller_showcase/test_controller_showcase.tscn using the project's
## editor-editable LevelStructure3D + SmartFloorZone3D + SmartWall3D + AcademyInteractable
## architecture (same pipeline as build_observation_testbed.gd).
##   Godot --headless --path . -s levels/sandbox/test_controller_showcase/build_controller_showcase_testbed.gd

const OUT := "res://levels/sandbox/test_controller_showcase/test_controller_showcase.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/test_controller_showcase/ControllerShowcaseTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")

const WALL_H := 4.2
const HALF := 9.0

var scene: Node3D
var kit: Kit


func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()


func _add_sign(parent: Node, node_name: String, text: String, pos: Vector3, yaw_deg: float = 0.0) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 34
	lbl.pixel_size = 0.0045
	lbl.modulate = Color(0.18, 0.22, 0.28, 1.0)
	lbl.outline_modulate = Color(0.95, 0.96, 0.98, 1.0)
	lbl.outline_size = 6
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.set_meta("whitebox_preserve", true)
	kit.put(parent, lbl, node_name, pos, deg_to_rad(yaw_deg))


func build() -> void:
	scene = Structure.new()
	scene.name = "ControllerShowcaseTestbed"
	scene.template_id = "controller_showcase_testbed"
	scene.room_label = "3D Controller & IK Showcase Gym"
	scene.lot_size = 20
	kit = Kit.new(scene, WALL_H)

	# Level controller + bright whitebox AgX studio environment
	var level := LevelScript.new()
	kit.put(scene, level, "Level")
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.76, 0.80, 0.85)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.84, 0.88, 0.93)
	we.ambient_light_energy = 0.62
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(level, env, "WorldEnvironment")

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.98, 0.94)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	kit.put(level, sun, "KeySun", Vector3(0.0, 6.0, 0.0))

	# ── Editor-editable architectural shell (SmartFloorZone3D + SmartWall3D) ──
	var floor_mat: Material = WhiteboxRender.get_material("floor")
	var wall_mat: Material = WhiteboxRender.get_material("wall")
	var door_mat: Material = WhiteboxRender.get_material("door")
	var inter_mat: Material = WhiteboxRender.get_material("interactable")
	var ceil_mat: Material = WhiteboxRender.get_material("ceiling")

	kit.floor_room("arena", -HALF, -HALF, HALF, HALF, floor_mat, ceil_mat)
	kit.wall("N_Arena", Vector2(-HALF, -HALF), Vector2(HALF, -HALF), wall_mat)
	kit.wall("S_Arena", Vector2(-HALF, HALF), Vector2(HALF, HALF), wall_mat)
	kit.wall("W_Arena", Vector2(-HALF, -HALF), Vector2(-HALF, HALF), wall_mat)
	kit.wall("E_Arena", Vector2(HALF, -HALF), Vector2(HALF, HALF), wall_mat)

	# ── Foot IK Zone: ergonomic 0.18m x 0.42m stairs + 16° ramp + stepping pads ──
	var ik_zone := kit.group("FootIKZone")
	for i in range(5):
		var h := (i + 1) * 0.18
		kit.solid_box(ik_zone, "StairStep_%d" % i, Vector3(2.0, h, 0.42), Vector3(4.2, h * 0.5, 1.60 - i * 0.42), door_mat)
	kit.solid_box(ik_zone, "StairLanding", Vector3(4.4, 0.90, 2.0), Vector3(5.4, 0.45, -1.29), wall_mat)

	var ramp: Node3D = kit.solid_box(ik_zone, "SlopeRamp", Vector3(2.0, 0.20, 3.27), Vector3(6.6, 0.354, 1.28), floor_mat)
	ramp.rotation_degrees = Vector3(16.0, 0.0, 0.0)

	kit.solid_box(ik_zone, "FootIKPad_Low", Vector3(0.85, 0.14, 0.85), Vector3(3.4, 0.07, 3.4), door_mat)
	kit.solid_box(ik_zone, "FootIKPad_Mid", Vector3(0.85, 0.24, 0.85), Vector3(4.4, 0.12, 3.4), door_mat)
	_add_sign(ik_zone, "FootIKSign", "FOOT IK · STAIRS & RAMP", Vector3(5.4, 2.2, -2.2), 0.0)

	# ── Parkour Zone: 1.8m jump-climb wall + 1.0m climb block + 1.35m crouch/slide arch ──
	var parkour := kit.group("ParkourZone")
	kit.solid_box(parkour, "ClimbWall_1_8m", Vector3(1.8, 1.8, 1.4), Vector3(-3.3, 0.9, -5.2), door_mat)
	kit.solid_box(parkour, "ClimbBlock_1m", Vector3(2.2, 1.0, 1.4), Vector3(-1.1, 0.5, -5.2), door_mat)
	kit.solid_box(parkour, "SlideArchLeft", Vector3(0.35, 2.4, 1.4), Vector3(1.1, 1.2, -5.2), wall_mat)
	kit.solid_box(parkour, "SlideArchRight", Vector3(0.35, 2.4, 1.4), Vector3(3.1, 1.2, -5.2), wall_mat)
	kit.solid_box(parkour, "SlideArchTop", Vector3(2.35, 1.05, 1.4), Vector3(2.1, 1.875, -5.2), door_mat)
	_add_sign(parkour, "ParkourSign", "JUMP-CLIMB 1.8m · CLIMB 1m · CROUCH / SLIDE ARCH", Vector3(-0.2, 2.8, -5.8), 0.0)

	# ── Interactive Stations (authored AcademyInteractable nodes) ──
	var st_zone := kit.group("InteractiveStations")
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
		var host: Node3D = kit.solid_box(st_zone, st["id"], sz, pos + Vector3(0.0, sz.y * 0.5, 0.0), inter_mat)
		kit.interactable(host, st["id"], st["label"], st["label"], "互动", "Use", st["action"], Vector3(0.0, sz.y * 0.5 + 0.35, 0.0), "Interactable")

	# Demo lantern resting on the lantern stand
	var lantern := Node3D.new()
	kit.put(st_zone, lantern, "DemoLantern", Vector3(-5.2, 1.05, -4.0))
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
	kit.put(lantern, bulb, "Bulb")
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.86, 0.58)
	light.light_energy = 1.4
	light.omni_range = 5.5
	kit.put(lantern, light, "Light")

	_add_sign(st_zone, "StationsSign", "INTERACTIVE STATIONS (PRESS E)", Vector3(-5.2, 2.4, 0.4), 90.0)

	# ── Player (whitebox 3D controller) ──
	var player := Player.new()
	player.hero_id = "whitebox"
	player.allow_lamp_toggle = true
	player.allow_crouch = true
	player.allow_controller_actions = true
	kit.put(scene, player, "Player", Vector3(0.0, 0.02, 2.2))

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])
