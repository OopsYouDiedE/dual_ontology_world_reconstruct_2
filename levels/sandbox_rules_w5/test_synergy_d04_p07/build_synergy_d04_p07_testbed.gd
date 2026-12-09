extends SceneTree
## Builds levels/sandbox_rules_w5/test_synergy_d04_p07/test_synergy_d04_p07.tscn — D-04 × P-07 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w5/test_synergy_d04_p07/build_synergy_d04_p07_testbed.gd

const OUT := "res://levels/sandbox_rules_w5/test_synergy_d04_p07/test_synergy_d04_p07.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w5/test_synergy_d04_p07/SynergyD04P07TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Daemon := preload("res://world/daemon/CountingDaemon3D.gd")
const Supply := preload("res://world/daemon/ScatterSupply3D.gd")
const Zone := preload("res://world/thermodynamics/SupercooledZone3D.gd")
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
	scene.name = "SynergyD04P07Testbed"
	scene.template_id = "synergy_d04_p07_testbed"
	scene.room_label = "Synergy D-04 x P-07 Freeze the Daemon"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0b1016")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("304050")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("c8cfd6", 0.85)
	var vest_floor := Kit.finish("4f463d", 0.72, true)
	var ice_floor := Kit.finish("344654", 0.55, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("707880", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("vestibule", 0.0, 0.0, 4.0, 8.0, vest_floor, ceil_mat)
	kit.floor_room("ice_trap", 4.0, 0.0, 12.0, 8.0, ice_floor, ceil_mat)
	kit.floor_room("east_exit", 12.0, 2.0, 15.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(12, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(12, 8), plaster)
	kit.wall("W_Vest", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Vest", Vector2(4, 0), Vector2(4, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Trap", Vector2(12, 0), Vector2(12, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(12, 2), Vector2(15, 2), plaster)
	kit.wall("S_Exit", Vector2(12, 6), Vector2(15, 6), plaster)
	kit.wall("E_Exit", Vector2(15, 2), Vector2(15, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6bd", 1.6, 10.0), "VestLight", Vector3(2.0, 2.7, 4.0))
	kit.put(shell, _omni("8fd8ff", 1.6, 11.0), "IceLight", Vector3(8.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(13.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("FreezeTrapHall", rooms)

	# P-07 SupercooledZone3D
	var zone := Zone.new()
	zone.zone_id = "ice_trap"
	zone.box_size = Vector3(7.6, 3.2, 7.6)
	zone.box_offset = Vector3(0.0, 1.6, 0.0)
	zone.safe_speed_limit = 1.45
	zone.breath_capacity = 12.0
	zone.nucleate_point_offset = Vector3(-4.5, 0.9, 0.0)
	kit.put(hall, zone, "IceTrapZone", Vector3(8.0, 0.0, 4.0))

	# D-04 ScatterSupply3D + CountingDaemon3D wired to freeze_zone_id = "ice_trap"
	var supply := Supply.new()
	supply.supply_id = "coin_jar_01"
	supply.refill_charges = 3
	kit.put(hall, supply, "CoinSupplyJar", Vector3(2.0, 0.0, 2.0))

	var daemon := Daemon.new()
	daemon.daemon_id = "counter_ice"
	daemon.move_speed = 2.6
	daemon.detect_radius = 9.0
	daemon.attract_radius = 10.0
	daemon.stall_duration = 12.0
	daemon.freeze_zone_id = "ice_trap"
	kit.put(hall, daemon, "IceCountingDaemon", Vector3(11.0, 0.0, 4.0))

	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "daemon_frozen_counter_ice"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 0
	kit.put(hall, exit_gate, "FrozenDaemonExitGate", Vector3(11.65, 0.0, 4.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExit", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("5c3a3a", 0.6))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExit", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "freeze_trap", Vector3(2.0, 0.0, 6.2))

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
