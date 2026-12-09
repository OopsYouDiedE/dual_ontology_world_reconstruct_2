extends SceneTree
## Builds levels/sandbox_rules_w5/test_synergy_e02_d04_i02/test_synergy_e02_d04_i02.tscn — E-02 × D-04 × I-02 grand finale.
##   godot --headless --path . -s res://levels/sandbox_rules_w5/test_synergy_e02_d04_i02/build_synergy_e02_d04_i02_testbed.gd

const OUT := "res://levels/sandbox_rules_w5/test_synergy_e02_d04_i02/test_synergy_e02_d04_i02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w5/test_synergy_e02_d04_i02/SynergyE02D04I02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Daemon := preload("res://world/daemon/CountingDaemon3D.gd")
const Supply := preload("res://world/daemon/ScatterSupply3D.gd")
const Telegraph := preload("res://world/cognition/TelegraphDesk3D.gd")
const Altar := preload("res://world/essence/ArcaneAltar3D.gd")
const Tea := preload("res://world/essence/TeaSmokeStation3D.gd")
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
	scene.name = "SynergyE02D04I02Testbed"
	scene.template_id = "synergy_e02_d04_i02_testbed"
	scene.room_label = "Grand Finale E-02 x D-04 x I-02"
	scene.lot_size = 24
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0d0a14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("382e46")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cdc8d4", 0.85)
	var corr_floor := Kit.finish("4a3e38", 0.72, true)
	var sanctum_floor := Kit.finish("383048", 0.65, true)
	var exit_floor := Kit.finish("5c4a78", 0.65)
	var ceil_mat := Kit.finish("706b7a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("outer_corridor", 0.0, 0.0, 10.0, 8.0, corr_floor, ceil_mat)
	kit.floor_room("inner_sanctum", 10.0, 0.0, 18.0, 8.0, sanctum_floor, ceil_mat)
	kit.floor_room("finale_exit", 18.0, 2.0, 21.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(18, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(18, 8), plaster)
	kit.wall("W_Outer", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Sanctum", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Sanctum", Vector2(18, 0), Vector2(18, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(18, 2), Vector2(21, 2), plaster)
	kit.wall("S_Exit", Vector2(18, 6), Vector2(21, 6), plaster)
	kit.wall("E_Exit", Vector2(21, 2), Vector2(21, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffdcb4", 1.6, 11.0), "OuterLight", Vector3(5.0, 2.7, 4.0))
	kit.put(shell, _omni("cbb8f2", 1.6, 11.0), "SanctumLight", Vector3(14.0, 2.7, 4.0))
	kit.put(shell, _omni("e0d4ff", 1.6, 6.0), "ExitLight", Vector3(19.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("GrandFinaleHall", rooms)

	# 1) D-04 CountingDaemon3D + ScatterSupply3D in outer corridor
	var supply := Supply.new()
	supply.supply_id = "finale_coins"
	supply.refill_charges = 3
	kit.put(hall, supply, "FinaleCoinJar", Vector3(2.0, 0.0, 2.0))

	var daemon := Daemon.new()
	daemon.daemon_id = "finale_counter"
	daemon.move_speed = 2.4
	daemon.detect_radius = 9.0
	daemon.attract_radius = 10.0
	daemon.stall_duration = 12.0
	kit.put(hall, daemon, "FinaleCountingDaemon", Vector3(7.5, 0.0, 4.0))

	# 2) I-02 TelegraphDesk3D -> opens SanctumInnerDoor
	var tg := Telegraph.new()
	tg.desk_id = "finale_telegraph"
	tg.zone_id = "outer_corridor"
	tg.exchange_hijacked = false
	tg.raw_syllables = PackedStringArray(["KHA", "SOL", "VEX"])
	tg.paraphrase_decoys = PackedStringArray(["OPEN", "SANCTUM", "NOW"])
	tg.command_fact_key = "tg_cmd_sanctum_open"
	kit.put(hall, tg, "FinaleTelegraphDesk", Vector3(5.0, 0.0, 1.5))

	var inner_door := FactSw.new()
	inner_door.swap_unseen = false
	inner_door.expression = "tg_cmd_sanctum_open"
	inner_door.variant_names = PackedStringArray(["Locked", "Unlocked"])
	inner_door.index = 0
	kit.put(hall, inner_door, "SanctumInnerDoor", Vector3(9.85, 0.0, 4.0))
	var id_l := kit.put(inner_door, Node3D.new(), "Locked") as Node3D
	kit.solid_box(id_l, "InnerSealed", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("5c4838", 0.6))
	var id_o := kit.put(inner_door, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(id_o, "InnerOpen", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("f0c478", 0.5))

	# 3) E-02 ArcaneAltar3D + TeaSmokeStation3D + AscendedFinaleExit in inner sanctum
	var altar := Altar.new()
	altar.altar_id = "finale_altar"
	altar.aspect_kind = Altar.AspectKind.WINTER
	altar.strain_per_invoke = 0.55
	altar.warning_window = 10.0
	kit.put(hall, altar, "FinaleArcaneAltar", Vector3(14.0, 0.0, 4.0))

	var tea := Tea.new()
	tea.station_id = "finale_tea"
	tea.soothe_amount = 0.55
	kit.put(hall, tea, "FinaleTeaStation", Vector3(12.0, 0.0, 2.0))

	var ascend_exit := FactSw.new()
	ascend_exit.swap_unseen = false
	ascend_exit.expression = "tg_cmd_sanctum_open and essence_ascended"
	ascend_exit.variant_names = PackedStringArray(["Locked", "Unlocked"])
	ascend_exit.index = 0
	kit.put(hall, ascend_exit, "AscendedFinaleExit", Vector3(17.65, 0.0, 4.0))
	var ae_l := kit.put(ascend_exit, Node3D.new(), "Locked") as Node3D
	kit.solid_box(ae_l, "FinaleSealed", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("3a3048", 0.6))
	var ae_o := kit.put(ascend_exit, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(ae_o, "FinaleOpen", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("e0d4ff", 0.4))

	kit.rule_probe(hall, "grand_finale", Vector3(3.0, 0.0, 6.2))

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
