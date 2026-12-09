extends SceneTree
## Builds levels/sandbox_rules_w3/test_synergy_i02_s02/test_synergy_i02_s02.tscn — I-02 × S-02 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_synergy_i02_s02/build_synergy_i02_s02_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_synergy_i02_s02/test_synergy_i02_s02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_synergy_i02_s02/SynergyI02S02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")
const Telegraph := preload("res://world/cognition/TelegraphDesk3D.gd")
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
	scene.name = "SynergyI02S02Testbed"
	scene.template_id = "synergy_i02_s02_testbed"
	scene.room_label = "Synergy I-02 x S-02 Blackout Unanchor"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0d0d10")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("363840")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc9bc", 0.85)
	var hall_floor := Kit.finish("4f463b", 0.72, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("747270", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("relay_hall", 0.0, 0.0, 10.0, 8.0, hall_floor, ceil_mat)
	kit.floor_room("east_exit", 10.0, 2.5, 13.0, 5.5, exit_floor, ceil_mat)

	kit.wall("N_Hall", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Hall", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Hall", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(10, 2.5), Vector2(13, 2.5), plaster)
	kit.wall("S_Exit", Vector2(10, 5.5), Vector2(13, 5.5), plaster)
	kit.wall("E_Exit", Vector2(13, 2.5), Vector2(13, 5.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6bd", 1.5, 10.0), "HallAmbient", Vector3(5.0, 2.8, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(11.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("RelayHall", rooms)

	# Safe exit for S-02 QuantumConnectivity
	kit.portal(hall, "east_safe_exit", Vector3(10.0, 0.0, 4.0), -PI * 0.5, "relay_hall", "east_exit", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})

	# S-02 ObservedSector3D at east doorway: Blocked (0) <-> OpenDoor (1)
	var exit_sec: Dictionary = kit.sector(hall, "exit_wall", Vector3(9.65, 0.0, 4.0), PackedStringArray(["Blocked", "OpenDoor"]), {
		"yaw": 0.0, "drift": 2.5, "closed": 1.5,
		"sample_size": Vector3(0.4, 2.0, 1.4),
		"sample_offset": Vector3(0.0, 1.0, 0.0),
		"nudge": Vector3.ZERO, "twist": 0.0,
	})
	kit.solid_box(exit_sec.Blocked, "QuantumWallSlab", Vector3(0.3, 2.2, 1.5), Vector3(0.0, 1.1, 0.0), Kit.finish("5c4438", 0.6))
	kit.solid_box(exit_sec.OpenDoor, "OpenThreshold", Vector3(0.3, 0.15, 1.5), Vector3(0.0, 0.075, 0.0), Kit.finish("48a878", 0.5))
	kit.quantum(exit_sec.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 2.5, "zone": "relay_hall"})

	# Unreachable always-lit SwitchLamp3D + QuantumAnchor3D pinning exit_wall in Blocked state
	var distant_lamp: Node3D = kit.switch_lamp(hall, "distant_anchor_lamp", Vector3(8.5, 2.9, 1.2), ["远端常亮锚定灯", "Distant always-on anchor lamp"], {
		"lit": true, "switchable": false, "hold": 0.0, "glow": 4.0, "energy": 1.6, "range": 6.0, "color": "7ce0ff",
		"bulb": 0.07, "shade": Vector3(0.18, 0.10, 0.18), "shade_y": 0.06,
	})
	kit.anchor(hall, "exit_wall_hold", Vector3(8.5, 2.6, 1.2), Anchor.Mode.LIGHT_CIRCUIT, [exit_sec.sector], {"lamp": distant_lamp})

	# I-02 TelegraphDesk3D wired to knock out distant_anchor_lamp during 12s grid overload!
	var desk := Telegraph.new()
	desk.desk_id = "relay_desk"
	desk.zone_id = "relay_hall"
	desk.exchange_hijacked = false
	desk.raw_syllables = PackedStringArray(["ZOL", "KAI", "REN"])
	desk.paraphrase_decoys = PackedStringArray(["CUT", "POWER", "NOW"])
	desk.command_fact_key = "tg_cmd_relay_ping"
	desk.overload_duration = 12.0
	kit.put(hall, desk, "RelayTelegraphDesk", Vector3(3.0, 0.0, 2.2))
	desk.overload_lamp_paths = [desk.get_path_to(distant_lamp)]

	# Indicator consuming tg_cmd_relay_ping so I-02 audit passes cleanly
	var ping_ind := FactSw.new()
	ping_ind.swap_unseen = false
	ping_ind.expression = "tg_cmd_relay_ping"
	ping_ind.variant_names = PackedStringArray(["Idle", "Pinged"])
	ping_ind.index = 0
	kit.put(hall, ping_ind, "RelayPingLamp", Vector3(3.0, 0.0, 0.4))
	var p0 := kit.put(ping_ind, Node3D.new(), "Idle") as Node3D
	kit.solid_box(p0, "IdleBox", Vector3(0.3, 0.3, 0.15), Vector3(0.0, 1.5, 0.0), Kit.finish("4a4844", 0.6))
	var p1 := kit.put(ping_ind, Node3D.new(), "Pinged") as Node3D
	kit.solid_box(p1, "PingBox", Vector3(0.3, 0.3, 0.15), Vector3(0.0, 1.5, 0.0), Kit.finish("5cd69a", 0.5))

	kit.rule_probe(hall, "relay_hall", Vector3(5.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 5.0))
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
