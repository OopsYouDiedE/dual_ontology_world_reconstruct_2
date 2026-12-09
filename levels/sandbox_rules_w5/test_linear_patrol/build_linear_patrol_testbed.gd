extends SceneTree
## Builds levels/sandbox_rules_w5/test_linear_patrol/test_linear_patrol.tscn — D-02 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w5/test_linear_patrol/build_linear_patrol_testbed.gd

const OUT := "res://levels/sandbox_rules_w5/test_linear_patrol/test_linear_patrol.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w5/test_linear_patrol/LinearPatrolTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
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
	scene.name = "LinearPatrolTestbed"
	scene.template_id = "linear_patrol_testbed"
	scene.room_label = "D-02 Linear Patrol Corridor"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("110d0a")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("42332a")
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
	kit.floor_room("east_exit", 14.0, 1.5, 17.0, 4.5, exit_floor, ceil_mat)

	kit.wall("N_Corr", Vector2(0, 0), Vector2(14, 0), plaster)
	kit.wall("S_Corr", Vector2(0, 6), Vector2(14, 6), plaster)
	kit.wall("W_Corr", Vector2(0, 0), Vector2(0, 6), plaster)
	kit.wall("E_Corr", Vector2(14, 0), Vector2(14, 6), plaster, [[3.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(14, 1.5), Vector2(17, 1.5), plaster)
	kit.wall("S_Exit", Vector2(14, 4.5), Vector2(17, 4.5), plaster)
	kit.wall("E_Exit", Vector2(17, 1.5), Vector2(17, 4.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe0b8", 1.7, 13.0), "CorrLight", Vector3(7.0, 2.7, 3.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(15.5, 2.6, 3.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("LinearCorridor", rooms)

	var screen := Screen.new()
	screen.screen_id = "corner_screen_01"
	screen.obstacle_kind = Screen.ObstacleKind.FOLDING_SCREEN
	screen.durability = 10.0
	screen.deployed = false
	kit.put(hall, screen, "CornerFoldingScreen", Vector3(6.5, 0.0, 3.0))

	var daemon := Daemon.new()
	daemon.daemon_id = "patrol_01"
	daemon.patrol_axis = Vector3(1.0, 0.0, 0.0)
	daemon.patrol_speed = 3.2
	daemon.patrol_span = 10.0
	daemon.charge_range = 10.0
	daemon.snag_radius = 1.25
	kit.put(hall, daemon, "LinearPatrolDaemon", Vector3(10.0, 0.0, 3.0))

	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "linear_daemon_snagged"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 0
	kit.put(hall, exit_gate, "SnagWindowExitGate", Vector3(13.65, 0.0, 3.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExit", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("5c3e32", 0.6))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExit", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "linear_corridor", Vector3(3.0, 0.0, 4.6))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.5, 0.0, 3.0), -PI * 0.5)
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
