extends SceneTree
## Builds levels/sandbox_rules_w5/test_counting_daemon/test_counting_daemon.tscn — D-04 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w5/test_counting_daemon/build_counting_daemon_testbed.gd

const OUT := "res://levels/sandbox_rules_w5/test_counting_daemon/test_counting_daemon.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w5/test_counting_daemon/CountingDaemonTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Daemon := preload("res://world/daemon/CountingDaemon3D.gd")
const Supply := preload("res://world/daemon/ScatterSupply3D.gd")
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
	scene.name = "CountingDaemonTestbed"
	scene.template_id = "counting_daemon_testbed"
	scene.room_label = "D-04 Counting Loop Hall"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("120b0c")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("422e30")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc7bc", 0.85)
	var hall_floor := Kit.finish("4a413b", 0.72, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("746c6a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("hall", 0.0, 0.0, 14.0, 8.0, hall_floor, ceil_mat)
	kit.floor_room("east_exit", 14.0, 2.0, 17.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_Hall", Vector2(0, 0), Vector2(14, 0), plaster)
	kit.wall("S_Hall", Vector2(0, 8), Vector2(14, 8), plaster)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Hall", Vector2(14, 0), Vector2(14, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(14, 2), Vector2(17, 2), plaster)
	kit.wall("S_Exit", Vector2(14, 6), Vector2(17, 6), plaster)
	kit.wall("E_Exit", Vector2(17, 2), Vector2(17, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffdcb4", 1.7, 13.0), "HallLight", Vector3(7.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(15.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("DaemonHall", rooms)

	var plate := Marker3D.new()
	kit.put(hall, plate, "FloorPressurePlate", Vector3(7.0, 0.0, 4.0))
	kit.solid_box(hall, "PressurePlatePad", Vector3(1.6, 0.06, 1.6), Vector3(7.0, 0.03, 4.0), Kit.finish("b8964c", 0.5))

	var supply := Supply.new()
	supply.supply_id = "coin_jar_01"
	supply.refill_charges = 3
	kit.put(hall, supply, "CoinSupplyJar", Vector3(2.2, 0.0, 2.0))

	var daemon := Daemon.new()
	daemon.daemon_id = "counter_01"
	daemon.move_speed = 2.6
	daemon.detect_radius = 8.0
	daemon.attract_radius = 9.0
	daemon.stall_duration = 12.0
	daemon.plate_radius = 1.4
	kit.put(hall, daemon, "CountingDaemon", Vector3(10.5, 0.0, 4.0))
	daemon.pressure_plate_marker = daemon.get_path_to(plate)

	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "daemon_on_plate_counter_01 and counting_daemon_stalled"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 0
	kit.put(hall, exit_gate, "PlateExitGate", Vector3(13.65, 0.0, 4.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExit", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("5c3a3a", 0.6))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExit", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "daemon_hall", Vector3(3.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 4.0), -PI * 0.5)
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
