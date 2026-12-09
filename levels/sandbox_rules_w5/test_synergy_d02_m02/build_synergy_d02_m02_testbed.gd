extends SceneTree
## Builds levels/sandbox_rules_w5/test_synergy_d02_m02/test_synergy_d02_m02.tscn — D-02 × M-02 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w5/test_synergy_d02_m02/build_synergy_d02_m02_testbed.gd

const OUT := "res://levels/sandbox_rules_w5/test_synergy_d02_m02/test_synergy_d02_m02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w5/test_synergy_d02_m02/SynergyD02M02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Daemon := preload("res://world/daemon/LinearPatrolDaemon3D.gd")
const Screen := preload("res://world/daemon/ScreenObstacle3D.gd")
const PlateSrc := preload("res://world/matter/DryPlateSource3D.gd")
const PlateWall := preload("res://world/matter/PlateTargetWall3D.gd")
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
	scene.name = "SynergyD02M02Testbed"
	scene.template_id = "synergy_d02_m02_testbed"
	scene.room_label = "Synergy D-02 x M-02 Screen & Dry Plate"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("110d0b")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("42352c")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc7bc", 0.85)
	var corr_floor := Kit.finish("4f4238", 0.72, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("756d66", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("corridor", 0.0, 0.0, 14.0, 6.0, corr_floor, ceil_mat)
	kit.floor_room("west_escape", -4.0, 1.5, 0.0, 4.5, exit_floor, ceil_mat)

	kit.wall("N_Corr", Vector2(0, 0), Vector2(14, 0), plaster)
	kit.wall("S_Corr", Vector2(0, 6), Vector2(14, 6), plaster)
	kit.wall("E_Corr", Vector2(14, 0), Vector2(14, 6), plaster)
	kit.wall("W_Corr", Vector2(0, 0), Vector2(0, 6), plaster, [[3.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Esc", Vector2(-4, 1.5), Vector2(0, 1.5), plaster)
	kit.wall("S_Esc", Vector2(-4, 4.5), Vector2(0, 4.5), plaster)
	kit.wall("W_Esc", Vector2(-4, 1.5), Vector2(-4, 4.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe0b8", 1.7, 13.0), "CorrLight", Vector3(7.0, 2.7, 3.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "EscLight", Vector3(-2.0, 2.6, 3.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("ScreenExposureHall", rooms)

	var knockback := Marker3D.new()
	kit.put(hall, knockback, "EscapeKnockback", Vector3(2.2, 0.0, 3.0))

	# D-02 Folding Screen + LinearPatrolDaemon3D
	var screen := Screen.new()
	screen.screen_id = "corridor_screen"
	screen.obstacle_kind = Screen.ObstacleKind.FOLDING_SCREEN
	screen.durability = 10.0
	screen.deployed = false
	kit.put(hall, screen, "CorridorFoldingScreen", Vector3(6.5, 0.0, 3.0))

	var daemon := Daemon.new()
	daemon.daemon_id = "patrol_01"
	daemon.patrol_axis = Vector3(1.0, 0.0, 0.0)
	daemon.patrol_speed = 3.2
	daemon.patrol_span = 10.0
	daemon.charge_range = 10.0
	daemon.snag_radius = 1.25
	kit.put(hall, daemon, "LinearPatrolDaemon", Vector3(10.0, 0.0, 3.0))

	# M-02 Darkroom + Door Source + West Dead-End Target Wall
	var darkroom := PlateSrc.new()
	darkroom.source_id = "corr_darkroom"
	darkroom.is_darkroom_station = true
	kit.put(hall, darkroom, "CorrDarkroomTray", Vector3(2.0, 0.0, 1.0))

	var src := PlateSrc.new()
	src.source_id = "arch_door_src"
	src.plate_kind = "door"
	src.is_darkroom_station = false
	kit.put(hall, src, "ArchDoorSource", Vector3(4.5, 0.0, 0.35))

	var wall := PlateWall.new()
	wall.wall_id = "escape_target_wall"
	wall.accepts_kind = "door"
	wall.exposure_duration = 15.0
	kit.put(hall, wall, "EscapeTargetWall", Vector3(0.35, 0.0, 3.0))
	wall.eject_marker = wall.get_path_to(knockback)

	var esc_sw := FactSw.new()
	esc_sw.swap_unseen = false
	esc_sw.expression = "plate_wall_open_escape_target_wall"
	esc_sw.variant_names = PackedStringArray(["SolidWall", "ExposedDoor"])
	esc_sw.index = 0
	kit.put(hall, esc_sw, "EscapeDoorSwitch", Vector3(0.05, 0.0, 3.0))
	var es_s := kit.put(esc_sw, Node3D.new(), "SolidWall") as Node3D
	kit.solid_box(es_s, "SolidWallMesh", Vector3(0.18, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("5c5246", 0.7))
	var es_o := kit.put(esc_sw, Node3D.new(), "ExposedDoor") as Node3D
	kit.solid_box(es_o, "OpenDoorMesh", Vector3(0.18, 0.16, 1.3), Vector3(0.0, 0.08, 0.0), Kit.finish("f0d890", 0.5))

	kit.rule_probe(hall, "screen_exposure", Vector3(3.0, 0.0, 4.8))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(3.0, 0.0, 3.0), -PI * 0.5)
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.25
	o.shadow_enabled = false
	return o
