extends SceneTree
## Builds levels/sandbox_multi_rules_b/test_gauntlet_cryo_i02_p07_d04/test_gauntlet_cryo_i02_p07_d04.tscn
## Tri-rule gauntlet: I-02 (Raw telegraph) × P-07 (Supercooled flash freeze) × D-04 (Counting daemon).
##   godot --headless --path . -s res://levels/sandbox_multi_rules_b/test_gauntlet_cryo_i02_p07_d04/build_gauntlet_cryo_i02_p07_d04.gd

const OUT := "res://levels/sandbox_multi_rules_b/test_gauntlet_cryo_i02_p07_d04/test_gauntlet_cryo_i02_p07_d04.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const UiStyle := preload("res://framework/ui/UiTheme.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_multi_rules_b/test_gauntlet_cryo_i02_p07_d04/GauntletCryoI02P07D04Level.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Daemon := preload("res://world/daemon/CountingDaemon3D.gd")
const Supply := preload("res://world/daemon/ScatterSupply3D.gd")
const Zone := preload("res://world/thermodynamics/SupercooledZone3D.gd")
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
	scene.name = "GauntletCryoI02P07D04"
	scene.template_id = "gauntlet_cryo_i02_p07_d04"
	scene.room_label = "Gauntlet I-02 x P-07 x D-04 Cryo Telegraph Lockdown"
	scene.lot_size = 24
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("091018")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("2e4254")
	we.ambient_light_energy = 0.48
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("ccd4dc", 0.85)
	var vest_floor := Kit.finish("54473d", 0.72, true)
	var cryo_floor := Kit.finish("2c4456", 0.52, true)
	var tg_floor := Kit.finish("4c453a", 0.70, true)
	var exit_floor := Kit.finish("3d6e56", 0.76)
	var ceil_mat := Kit.finish("6c7680", 0.94)
	var opening := DOOR_W + 0.1

	# Vestibule (0..4, 0..8), Supercooled Cryo Chamber (4..12, 0..8), Telegraph Bay (12..16, 0..8), Sluice Exit (16..19.5, 2..6)
	kit.floor_room("vestibule", 0.0, 0.0, 4.0, 8.0, vest_floor, ceil_mat)
	kit.floor_room("cryo_chamber", 4.0, 0.0, 12.0, 8.0, cryo_floor, ceil_mat)
	kit.floor_room("telegraph_bay", 12.0, 0.0, 16.0, 8.0, tg_floor, ceil_mat)
	kit.floor_room("sluice_exit", 16.0, 2.0, 19.5, 6.0, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(16, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(16, 8), plaster)
	kit.wall("W_Vest", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Cryo", Vector2(4, 0), Vector2(4, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("Mid_Telegraph", Vector2(12, 0), Vector2(12, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Sluice", Vector2(16, 0), Vector2(16, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(16, 2), Vector2(19.5, 2), plaster)
	kit.wall("S_Exit", Vector2(16, 6), Vector2(19.5, 6), plaster)
	kit.wall("E_Exit", Vector2(19.5, 2), Vector2(19.5, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe0b5", 1.8, 10.0), "VestibuleLight", Vector3(2.0, 2.7, 4.0))
	kit.put(shell, _omni("7de2ff", 1.9, 12.0), "CryoChamberLight", Vector3(8.0, 2.7, 4.0))
	kit.put(shell, _omni("ffcf80", 1.8, 10.0), "TelegraphBayLight", Vector3(14.0, 2.7, 4.0))
	kit.put(shell, _omni("7affb2", 1.7, 7.0), "SluiceExitLight", Vector3(17.7, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("CryoTelegraphLockdown", rooms)

	# High-contrast wall plaques
	_plaque(hall, "PlaqueTitle", Vector3(2.0, 2.35, 0.16), 0.0,
		"I-02 × P-07 × D-04 电报过冷封锁室\n1. 按[E]拾碎铜币，入室按[E]抛撒诱停守护进程\n2. 退至门外按[E]投石瞬冻成桥 → 3. 按[E]照抄原始电码开闸", Color("90ecff"))
	_plaque(hall, "PlaqueCryo", Vector3(8.0, 2.35, 0.16), 0.0,
		"P-07 过冷室 (-12℃) × D-04 计数进程\n先在撒币盘按[E]诱停，再退门外按[E]投石冻成冰桥", Color("7cf2ff"))
	_plaque(hall, "PlaqueTelegraph", Vector3(14.0, 2.35, 0.16), 0.0,
		"I-02 原始电码台 (KHA-RUL-ZIN)\n逐音节照抄开水闸；南侧可测总机空点急停", Color("ffd480"))
	_plaque(hall, "PlaqueSluice", Vector3(15.82, 2.35, 4.0), -PI * 0.5,
		"水闸主门\n需冻僵守护进程 + 原始电码指令", Color("7affb2"))

	# 1) P-07 SupercooledZone3D (-12°C chamber, remote nucleation stone right outside vestibule doorway)
	var zone := Zone.new()
	zone.zone_id = "cryo_chamber"
	zone.box_size = Vector3(7.6, 3.2, 7.6)
	zone.box_offset = Vector3(0.0, 1.6, 0.0)
	zone.safe_speed_limit = 1.45
	zone.breath_capacity = 12.0
	zone.nucleate_point_offset = Vector3(-4.5, 0.9, 0.0)
	kit.put(hall, zone, "CryoSupercooledZone", Vector3(8.0, 0.0, 4.0))

	# 2) D-04 ScatterSupply3D + CountingDaemon3D (linked to cryo_chamber freeze_zone_id)
	var supply := Supply.new()
	supply.supply_id = "copper_bowl"
	supply.refill_charges = 3
	kit.put(hall, supply, "CopperCoinBowl", Vector3(2.0, 0.0, 1.8))

	# Explicit in-chamber Scatter Coins interactable ([E] throw_scatter)
	var scatter_spot := kit.put(hall, Node3D.new(), "ScatterCoinsSpot", Vector3(5.6, 0.0, 4.0)) as Node3D
	kit.solid_box(scatter_spot, "ScatterTrayBase", Vector3(0.65, 0.14, 0.65), Vector3(0.0, 0.07, 0.0), Kit.finish("5c4a32", 0.55))
	kit.mesh_box(scatter_spot, "ScatterCoinsGlow", Vector3(0.42, 0.08, 0.42), Vector3(0.0, 0.17, 0.0), Kit.flat("f2c85c", 1.1), false)
	kit.interactable(scatter_spot, "packb_scatter_coins_spot", "过冷室撒币诱饵点", "Scatter Copper Coins [E]",
		"按 E 抛撒碎铜币诱停守护进程", "Press E to scatter coins", "throw_scatter", Vector3(0, 1.05, 0), "Interactable", Vector3(2.4, 3.2, 4.5))

	var daemon := Daemon.new()
	daemon.daemon_id = "cryo_counter"
	daemon.move_speed = 2.4
	daemon.detect_radius = 8.0
	daemon.attract_radius = 10.0
	daemon.stall_duration = 12.0
	daemon.freeze_zone_id = "cryo_chamber"
	kit.put(hall, daemon, "CryoCountingDaemon", Vector3(9.0, 0.0, 4.0))

	# Toxic Acid Pool -> Ice Bridge (FactSwitch3D driven by P-07 supercooled_frozen_cryo_chamber)
	var bridge_sw := FactSw.new()
	bridge_sw.swap_unseen = false
	bridge_sw.expression = "supercooled_frozen_cryo_chamber"
	bridge_sw.variant_names = PackedStringArray(["ToxicPool", "IceBridge"])
	bridge_sw.index = 0
	kit.put(hall, bridge_sw, "ToxicPoolIceBridge", Vector3(10.6, 0.0, 4.0))
	var pool_v := kit.put(bridge_sw, Node3D.new(), "ToxicPool") as Node3D
	kit.mesh_box(pool_v, "AcidSurface", Vector3(2.4, 0.08, 3.6), Vector3(0.0, 0.04, 0.0), Kit.flat("36c858", 1.1), false)
	kit.solid_box(pool_v, "AcidBarrier", Vector3(0.24, 1.8, 1.45), Vector3(1.1, 0.9, 0.0), Kit.flat("2ea84a", 0.55))
	var ice_v := kit.put(bridge_sw, Node3D.new(), "IceBridge") as Node3D
	kit.solid_box(ice_v, "FrozenIceDeck", Vector3(2.5, 0.14, 1.8), Vector3(0.0, 0.07, 0.0), Kit.flat("98ecff", 0.75))

	# 3) I-02 TelegraphDesk3D (Primary sluice desk + Hijacked exchange blank-dots test desk)
	var sluice_desk := Telegraph.new()
	sluice_desk.desk_id = "sluice_desk"
	sluice_desk.zone_id = "cryo_wing"
	sluice_desk.exchange_hijacked = false
	sluice_desk.raw_syllables = PackedStringArray(["KHA", "RUL", "ZIN"])
	sluice_desk.paraphrase_decoys = PackedStringArray(["OPEN", "SLUICE", "NOW"])
	sluice_desk.command_fact_key = "tg_cmd_sluice_open"
	kit.put(hall, sluice_desk, "SluiceTelegraphDesk", Vector3(14.0, 0.0, 2.2))

	var hijack_desk := Telegraph.new()
	hijack_desk.desk_id = "hijack_line"
	hijack_desk.zone_id = "cryo_wing"
	hijack_desk.exchange_hijacked = true
	hijack_desk.raw_syllables = PackedStringArray(["VOR", "NAK"])
	hijack_desk.paraphrase_decoys = PackedStringArray(["TEST", "LINE"])
	hijack_desk.command_fact_key = "tg_cmd_aux_bell"
	kit.put(hall, hijack_desk, "HijackedExchangeDesk", Vector3(14.0, 0.0, 5.8))

	# Consumer for hijack_line's command_fact_key so I-02 audit stays 100% clean
	var aux_ind := FactSw.new()
	aux_ind.swap_unseen = false
	aux_ind.expression = "tg_cmd_aux_bell"
	aux_ind.variant_names = PackedStringArray(["Off", "On"])
	aux_ind.index = 0
	kit.put(hall, aux_ind, "AuxBellIndicator", Vector3(14.0, 1.8, 7.75))
	var ai_off := kit.put(aux_ind, Node3D.new(), "Off") as Node3D
	kit.mesh_box(ai_off, "LampOff", Vector3(0.24, 0.24, 0.14), Vector3.ZERO, Kit.finish("444444", 0.6), false)
	var ai_on := kit.put(aux_ind, Node3D.new(), "On") as Node3D
	kit.mesh_box(ai_on, "LampOn", Vector3(0.24, 0.24, 0.14), Vector3.ZERO, Kit.flat("ffd466", 1.5), false)

	# Main Sluice Gate: opens when daemon is frozen AND raw telegraph command executed
	var sluice_gate := FactSw.new()
	sluice_gate.swap_unseen = false
	sluice_gate.expression = "tg_cmd_sluice_open and daemon_frozen_cryo_counter"
	sluice_gate.variant_names = PackedStringArray(["Locked", "Open"])
	sluice_gate.index = 0
	kit.put(hall, sluice_gate, "MainSluiceGate", Vector3(15.85, 0.0, 4.0))
	var sg_l := kit.put(sluice_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(sg_l, "SluiceSteel", Vector3(0.24, 2.15, 1.35), Vector3(0.0, 1.075, 0.0), Kit.finish("4a5460", 0.55))
	var sg_o := kit.put(sluice_gate, Node3D.new(), "Open") as Node3D
	kit.solid_box(sg_o, "SluiceOpenSill", Vector3(0.24, 0.16, 1.35), Vector3(0.0, 0.08, 0.0), Kit.flat("5ce09a", 0.75))

	var exit_post := kit.put(hall, Node3D.new(), "SluiceExitTrigger", Vector3(17.5, 0.0, 4.0)) as Node3D
	kit.solid_box(exit_post, "ExitPlinth", Vector3(0.48, 1.10, 0.48), Vector3(0.0, 0.55, 0.0), Kit.finish("2f5c46", 0.5))
	kit.mesh_box(exit_post, "ExitLamp", Vector3(0.26, 0.26, 0.26), Vector3(0.0, 1.26, 0.0), Kit.flat("7affb2", 1.5), false)
	kit.interactable(exit_post, "packb_i02_exit_post", "水闸主门出口", "Main Sluice Exit",
		"通过水闸主门通关", "Pass Main Sluice Gate", "packb_i02_exit", Vector3(0, 1.18, 0), "Interactable", Vector3(2.4, 3.0, 4.5))

	# Single-room 3-rule probe (max_rules = 3)
	kit.rule_probe(hall, "gauntlet_i02_p07_d04", Vector3(2.0, 0.0, 6.2), 3)

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 4.0))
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
