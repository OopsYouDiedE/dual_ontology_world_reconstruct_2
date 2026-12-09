extends SceneTree
## Builds levels/sandbox_multi_rules_b/test_gauntlet_observatory_t03_m02_d02/test_gauntlet_observatory_t03_m02_d02.tscn
## Tri-rule gauntlet: T-03 (Celestial armillary) × M-02 (Silver dry plate) × D-02 (Linear patrol + screen).
##   godot --headless --path . -s res://levels/sandbox_multi_rules_b/test_gauntlet_observatory_t03_m02_d02/build_gauntlet_observatory_t03_m02_d02.gd

const OUT := "res://levels/sandbox_multi_rules_b/test_gauntlet_observatory_t03_m02_d02/test_gauntlet_observatory_t03_m02_d02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const UiStyle := preload("res://framework/ui/UiTheme.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_multi_rules_b/test_gauntlet_observatory_t03_m02_d02/GauntletObservatoryT03M02D02Level.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Armillary := preload("res://world/temporal/CelestialArmillary3D.gd")
const PlateSrc := preload("res://world/matter/DryPlateSource3D.gd")
const PlateWall := preload("res://world/matter/PlateTargetWall3D.gd")
const Daemon := preload("res://world/daemon/LinearPatrolDaemon3D.gd")
const Screen := preload("res://world/daemon/ScreenObstacle3D.gd")
const FactSw := preload("res://world/topology/FactSwitch3D.gd")

const DOOR_W := 1.4
const DOOR_H := 2.2

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "GauntletObservatoryT03M02D02"
	scene.template_id = "gauntlet_observatory_t03_m02_d02"
	scene.room_label = "Gauntlet T-03 x M-02 x D-02 Observatory Darkroom Patrol"
	scene.lot_size = 24
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0a0c16")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("323852")
	we.ambient_light_energy = 0.48
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d0cdc4", 0.85)
	var obs_floor := Kit.finish("3e3b52", 0.70, true)
	var crypt_floor := Kit.finish("2b3446", 0.65, true)
	var exit_floor := Kit.finish("3d6e56", 0.76)
	var ceil_mat := Kit.finish("686b7a", 0.94)
	var opening := DOOR_W + 0.1

	# West Observatory & Darkroom (0..8, 0..8), Patrol Basement (8..16, 0..8), East Escape (16..19.5, 2..6)
	kit.floor_room("observatory_darkroom", 0.0, 0.0, 8.0, 8.0, obs_floor, ceil_mat)
	kit.floor_room("patrol_basement", 8.0, 0.0, 16.0, 8.0, crypt_floor, ceil_mat)
	kit.floor_room("east_escape", 16.0, 2.0, 19.5, 6.0, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(16, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(16, 8), plaster)
	kit.wall("W_Obs", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Stairs", Vector2(8, 0), Vector2(8, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Crypt", Vector2(16, 0), Vector2(16, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Esc", Vector2(16, 2), Vector2(19.5, 2), plaster)
	kit.wall("S_Esc", Vector2(16, 6), Vector2(19.5, 6), plaster)
	kit.wall("E_Esc", Vector2(19.5, 2), Vector2(19.5, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffd896", 1.8, 11.0), "ObservatoryLight", Vector3(4.0, 2.7, 4.0))
	kit.put(shell, _omni("8ca4ff", 1.8, 12.0), "BasementPatrolLight", Vector3(12.0, 2.7, 4.0))
	kit.put(shell, _omni("7affb2", 1.7, 7.0), "EscapeLight", Vector3(17.7, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("ObservatoryPatrolHall", rooms)

	# High-contrast wall plaques
	_plaque(hall, "PlaqueTitle", Vector3(4.0, 2.35, 0.16), 0.0,
		"T-03 × M-02 × D-02 星象暗房巡检廊\n1. 校准黄铜浑天仪浮现地下石阶\n2. 廊端展开屏风卡死巡检10s → 3. 拍门并赴尽头二次曝光脱身", Color("ffd980"))
	_plaque(hall, "PlaqueDoorSource", Vector3(5.8, 2.25, 0.16), 0.0,
		"M-02 母版门\n在此拍摄银盐干版", Color("f2d488"))
	_plaque(hall, "PlaqueScreen", Vector3(10.2, 2.25, 0.16), 0.0,
		"D-02 折叠屏风\n巡检逼近时展开，拐角卡死 10s", Color("ff9e7d"))
	_plaque(hall, "PlaqueTargetWall", Vector3(15.82, 2.35, 4.0), -PI * 0.5,
		"M-02 银盐靶墙\n二次曝光造出 15s 脱身门洞", Color("9ee8ff"))

	var shaft := Marker3D.new()
	kit.put(hall, shaft, "EscapeShaftMarker", Vector3(1.8, 0.0, 6.2))
	var knockback := Marker3D.new()
	kit.put(hall, knockback, "CryptKnockback", Vector3(13.2, 0.0, 4.0))

	# 1) T-03 CelestialArmillary3D + TidalStairsGate
	var arm := Armillary.new()
	arm.armillary_id = "star_hall"
	arm.alignment_window = 180.0
	arm.closed_cycle = 60.0
	arm.start_aligned = false
	arm.crypt_bounds = Vector3(7.6, 3.2, 7.4)
	arm.crypt_offset = Vector3(8.5, 1.6, 0.0)
	kit.put(hall, arm, "BrassArmillary", Vector3(3.5, 0.0, 4.0))
	arm.escape_shaft_marker = arm.get_path_to(shaft)

	var stairs := FactSw.new()
	stairs.swap_unseen = false
	stairs.expression = "stars_aligned_star_hall"
	stairs.variant_names = PackedStringArray(["Submerged", "StairsOpen"])
	stairs.index = 0
	kit.put(hall, stairs, "TidalStairsGate", Vector3(7.85, 0.0, 4.0))
	var st_sub := kit.put(stairs, Node3D.new(), "Submerged") as Node3D
	kit.solid_box(st_sub, "SubmergedSlab", Vector3(0.24, 2.15, 1.35), Vector3(0.0, 1.075, 0.0), Kit.finish("34405c", 0.65))
	var st_open := kit.put(stairs, Node3D.new(), "StairsOpen") as Node3D
	kit.solid_box(st_open, "StoneStairStep1", Vector3(0.28, 0.16, 1.35), Vector3(0.0, 0.08, 0.0), Kit.flat("f0d478", 0.6))

	# 2) D-02 Folding Screen + LinearPatrolDaemon3D
	var screen := Screen.new()
	screen.screen_id = "corridor_screen"
	screen.obstacle_kind = Screen.ObstacleKind.FOLDING_SCREEN
	screen.durability = 10.0
	screen.deployed = false
	kit.put(hall, screen, "CorridorFoldingScreen", Vector3(10.2, 0.0, 4.0))

	var daemon := Daemon.new()
	daemon.daemon_id = "inspector_01"
	daemon.patrol_axis = Vector3(1.0, 0.0, 0.0)
	daemon.patrol_speed = 3.0
	daemon.patrol_span = 6.0
	daemon.charge_range = 9.0
	daemon.snag_radius = 1.3
	kit.put(hall, daemon, "LinearPatrolInspector", Vector3(13.6, 0.0, 4.0))

	# 3) M-02 Darkroom Station + Master Door Source + Basement Target Wall
	var darkroom := PlateSrc.new()
	darkroom.source_id = "obs_darkroom"
	darkroom.is_darkroom_station = true
	kit.put(hall, darkroom, "ObsDarkroomTray", Vector3(1.6, 0.0, 1.4))

	var src := PlateSrc.new()
	src.source_id = "master_door"
	src.plate_kind = "door"
	src.is_darkroom_station = false
	kit.put(hall, src, "MasterDoorSource", Vector3(5.8, 0.0, 0.35))

	var wall := PlateWall.new()
	wall.wall_id = "crypt_escape_wall"
	wall.accepts_kind = "door"
	wall.exposure_duration = 15.0
	kit.put(hall, wall, "CryptEscapeTargetWall", Vector3(15.65, 0.0, 4.0))
	wall.eject_marker = wall.get_path_to(knockback)

	var esc_sw := FactSw.new()
	esc_sw.swap_unseen = false
	esc_sw.expression = "plate_wall_open_crypt_escape_wall"
	esc_sw.variant_names = PackedStringArray(["SolidWall", "ExposedDoor"])
	esc_sw.index = 0
	kit.put(hall, esc_sw, "ExposedEscapeDoor", Vector3(15.95, 0.0, 4.0))
	var es_s := kit.put(esc_sw, Node3D.new(), "SolidWall") as Node3D
	kit.solid_box(es_s, "DeadEndStone", Vector3(0.20, 2.15, 1.35), Vector3(0.0, 1.075, 0.0), Kit.finish("4a4854", 0.7))
	var es_o := kit.put(esc_sw, Node3D.new(), "ExposedDoor") as Node3D
	kit.solid_box(es_o, "ExposedSill", Vector3(0.20, 0.16, 1.35), Vector3(0.0, 0.08, 0.0), Kit.flat("f0d890", 0.85))

	var exit_post := kit.put(hall, Node3D.new(), "BasementEscapeTrigger", Vector3(17.5, 0.0, 4.0)) as Node3D
	kit.solid_box(exit_post, "ExitPlinth", Vector3(0.48, 1.10, 0.48), Vector3(0.0, 0.55, 0.0), Kit.finish("2f5c46", 0.5))
	kit.mesh_box(exit_post, "ExitLamp", Vector3(0.26, 0.26, 0.26), Vector3(0.0, 1.26, 0.0), Kit.flat("7affb2", 1.5), false)
	kit.interactable(exit_post, "packb_t03_exit_post", "地下脱身出口", "Basement Escape Exit",
		"穿过曝光门通关", "Escape Through Exposed Door", "packb_t03_exit", Vector3(0, 1.18, 0), "Interactable", Vector3(2.4, 3.0, 4.5))

	# Single-room 3-rule probe (max_rules = 3)
	kit.rule_probe(hall, "gauntlet_t03_m02_d02", Vector3(4.0, 0.0, 6.4), 3)

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.2, 0.0, 4.0))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _plaque(parent: Node, node_name: String, pos: Vector3, yaw: float, text: String, col: Color) -> void:
	var p := kit.put(parent, Node3D.new(), node_name, pos, yaw) as Node3D
	kit.mesh_box(p, "Trim", Vector3(2.68, 0.86, 0.03), Vector3(0.0, 0.0, -0.012), Kit.flat("8c7042", 0.25), false)
	kit.mesh_box(p, "Board", Vector3(2.6, 0.78, 0.05), Vector3.ZERO, Kit.finish("241f2a", 0.55), false)
	var lbl := Label3D.new()
	lbl.font = UiStyle.make_font()
	lbl.text = text
	lbl.font_size = 34
	lbl.pixel_size = 0.0036
	lbl.shaded = false
	lbl.double_sided = true
	lbl.render_priority = 4
	lbl.modulate = col
	lbl.outline_size = 8
	lbl.outline_modulate = Color("0a080c")
	kit.put(p, lbl, "Label", Vector3(0.0, 0.0, 0.06))

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.2
	o.shadow_enabled = false
	return o
