extends SceneTree
## Builds levels/sandbox_rules/test_synergy_t01_s06/test_synergy_t01_s06.tscn — T-01 × S-06 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules/test_synergy_t01_s06/build_synergy_t01_s06_testbed.gd

const OUT := "res://levels/sandbox_rules/test_synergy_t01_s06/test_synergy_t01_s06.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules/test_synergy_t01_s06/SynergyT01S06TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Cut := preload("res://world/topology/BranchCutPlane3D.gd")
const FactSwitch := preload("res://world/topology/FactSwitch3D.gd")
const Gauge := preload("res://world/topology/PhaseIndicator3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
const Pendulum := preload("res://world/temporal/TemporalPendulum3D.gd")
const SyncPoint := preload("res://world/temporal/PocketWatchSyncPoint3D.gd")
const TempGate := preload("res://world/temporal/TemporalGate3D.gd")

const DOOR_W := 1.4
const DOOR_H := 2.3

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "SynergyT01S06Testbed"
	scene.template_id = "synergy_t01_s06_testbed"
	scene.room_label = "Synergy T-01 x S-06 Pendulum Wing"
	scene.lot_size = 24
	kit = Kit.new(scene, 3.6)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0d0d16")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("36354a")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var hall_wall := Kit.finish("d4c9b8", 0.85)
	var wing_wall := Kit.finish("6d5a7a", 0.88)
	var floor_mat := Kit.finish("5c4838", 0.68, true)
	var wing_floor := Kit.finish("3d344a", 0.80)
	var exit_floor := Kit.finish("4a6e54", 0.80)
	var ceil_mat := Kit.finish("807a72", 0.95)
	var opening := DOOR_W + 0.1

	# 1. Hall (0..9, 0..8) + Normal Exit (2.5..6.5, -3..0)
	kit.floor_room("hall", 0.0, 0.0, 9.0, 8.0, floor_mat, ceil_mat)
	kit.floor_room("normal_exit", 2.5, -3.0, 6.5, 0.0, exit_floor, ceil_mat)
	kit.wall("N_Hall", Vector2(0, 0), Vector2(9, 0), hall_wall, [[4.5, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Hall", Vector2(0, 8), Vector2(9, 8), hall_wall)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 8), hall_wall)
	kit.wall("E_Hall", Vector2(9, 0), Vector2(9, 8), hall_wall)
	kit.wall("N_NormExit", Vector2(2.5, -3.0), Vector2(6.5, -3.0), hall_wall)
	kit.wall("W_NormExit", Vector2(2.5, -3.0), Vector2(2.5, 0.0), hall_wall)
	kit.wall("E_NormExit", Vector2(6.5, -3.0), Vector2(6.5, 0.0), hall_wall)

	# 2. Mis-Warped Spin Wing (13..23, 0..10) + North Return Escape Landing (16..20, -3..0)
	kit.floor_room("spin_wing", 13.0, 0.0, 23.0, 10.0, wing_floor, ceil_mat)
	kit.floor_room("wing_escape", 16.0, -3.0, 20.0, 0.0, exit_floor, ceil_mat)
	kit.wall("N_Wing", Vector2(13, 0), Vector2(23, 0), wing_wall, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Wing", Vector2(13, 10), Vector2(23, 10), wing_wall)
	kit.wall("W_Wing", Vector2(13, 0), Vector2(13, 10), wing_wall)
	kit.wall("E_Wing", Vector2(23, 0), Vector2(23, 10), wing_wall)
	kit.wall("N_WingEsc", Vector2(16, -3), Vector2(20, -3), wing_wall)
	kit.wall("W_WingEsc", Vector2(16, -3), Vector2(16, 0), wing_wall)
	kit.wall("E_WingEsc", Vector2(20, -3), Vector2(20, 0), wing_wall)

	# Central pillar in Mis-Warped Spin Wing at (18.0, 5.0)
	var shell := kit.group("Shell")
	kit.solid_box(shell, "WingPillar", Vector3(1.2, 3.6, 1.2), Vector3(18.0, 1.8, 5.0), Kit.finish("857e76", 0.88))
	kit.put(shell, _omni("ffe6bd", 1.7, 11.0), "HallLight", Vector3(4.5, 3.0, 4.0))
	kit.put(shell, _omni("d4a6ff", 1.8, 13.0), "WingLight", Vector3(18.0, 3.1, 2.5))
	kit.put(shell, _omni("c496ff", 1.3, 11.0), "WingSouthLight", Vector3(18.0, 3.1, 7.8))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "WingEscLight", Vector3(18.0, 2.8, -1.5))

	var rooms := kit.group("Rooms")
	var hall := kit.group("Hall", rooms)
	var norm_grp := kit.group("NormalExit", rooms)
	var wing := kit.group("SpinWing", rooms)

	# ── T-01 Hall Setup ──
	var pend := Pendulum.new()
	pend.pendulum_id = "hall"
	pend.drifting = true
	pend.visual_height = 3.4
	kit.put(hall, pend, "HallPendulum", Vector3(4.5, 0.0, 4.0))

	kit.furniture(hall, "SyncPedestal", "pedestal_desk", Vector3(2.0, 0.0, 5.8), PI * 0.5, {"width": 1.2, "depth": 0.6, "height": 0.78})
	var sp := SyncPoint.new()
	sp.pendulum_id = "hall"
	sp.allow_manual_offset = true
	kit.put(hall, sp, "HallWatchSyncPoint", Vector3(2.0, 0.80, 5.8))
	kit.mesh_box(sp, "WatchStand", Vector3(0.26, 0.14, 0.20), Vector3(-0.20, 0.07, 0.0), Kit.flat("f0b44c", 1.2), false)
	kit.mesh_box(sp, "OffsetLever", Vector3(0.16, 0.18, 0.16), Vector3(0.22, 0.09, 0.0), Kit.flat("e8544a", 1.2), false)
	kit.enamel_sign(hall, "SyncSign", "WATCH SYNC / OFFSET (+1 BEAT)", Vector3(0.14, 2.2, 5.8), PI * 0.5, Vector2(2.3, 0.26), "3d2b14", "ffe49a")

	var norm_m := kit.put(norm_grp, Marker3D.new(), "NormalLanding", Vector3(4.5, 0.0, -1.5)) as Marker3D
	var wing_m := kit.put(wing, Marker3D.new(), "WrongWarpLanding", Vector3(15.5, 0.0, 7.2)) as Marker3D

	var gate := TempGate.new()
	gate.gate_id = "main_iron_gate"
	gate.pendulum_id = "hall"
	gate.gate_size = Vector2(DOOR_W, DOOR_H)
	kit.put(hall, gate, "MainIronGate", Vector3(4.5, 0.0, 0.0), 0.0)
	gate.normal_target = gate.get_path_to(norm_m)
	gate.wrong_warp_target = gate.get_path_to(wing_m)
	kit.solid_box(gate, "IronGateLeaf", Vector3(DOOR_W, DOOR_H, 0.18), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("404752", 0.45))
	kit.enamel_sign(hall, "GateSign", "RESONANT IRON GATE (GREEN=SAFE / RED=WARP)", Vector3(4.5, 2.85, 0.14), 0.0, Vector2(3.15, 0.26), "3b2814", "ffe49a")

	# ── S-06 Spin Wing Setup (pillar cut + gauge + FactSwitch3D reading BOTH rules!) ──
	var cut := Cut.new()
	cut.axis_id = "wing"
	cut.modulus = 2
	cut.start_phase = 0
	cut.size = Vector2(4.4, 3.6)
	cut.hysteresis = 0.2
	kit.put(wing, cut, "WingSpinCut", Vector3(20.8, 0.0, 5.0), 0.0)

	var gauge := Gauge.new()
	gauge.expression = "phase_wing"
	gauge.style = Gauge.Style.ROTATE
	kit.put(wing, gauge, "WingPhaseGauge", Vector3(18.0, 2.1, 4.35), 0.0)
	var needle := kit.mesh_box(gauge, "Needle", Vector3(0.06, 0.34, 0.04), Vector3(0.0, 0.0, 0.04), Kit.flat("c48df2", 1.5), false)
	gauge.needle = gauge.get_path_to(needle)

	var sw := FactSwitch.new()
	sw.expression = "phase_wing == 1 and temporal_gate_warped_main_iron_gate"
	sw.variant_names = PackedStringArray(["Blocked", "ReturnOpen"])
	sw.swap_unseen = false
	sw.index = 0
	kit.put(wing, sw, "WingReturnSwitch", Vector3(18.0, 0.0, 0.0))

	var blocked := kit.put(sw, Node3D.new(), "Blocked") as Node3D
	kit.solid_box(blocked, "SealedWall", Vector3(DOOR_W, DOOR_H, 0.20), Vector3(0.0, DOOR_H * 0.5, 0.0), wing_wall)

	var open_v := kit.put(sw, Node3D.new(), "ReturnOpen") as Node3D
	kit.door_frame(open_v, DOOR_W, DOOR_H, 75.0)
	var ret_port := Port.new()
	ret_port.port_id = "wing_return_portal"
	ret_port.zone = "spin_wing"
	ret_port.leads_to = "wing_escape"
	ret_port.safe_exit = true
	ret_port.opening = Vector2(DOOR_W, DOOR_H)
	kit.put(open_v, ret_port, "WingReturnPortal")

	kit.enamel_sign(wing, "WingSign", "MIS-WARPED WING · ORBIT PILLAR TO REVEAL EXIT", Vector3(18.0, 2.75, 0.14), 0.0, Vector2(3.2, 0.26), "3d2054", "ebd4ff")

	# Rule probes
	kit.rule_probe(hall, "hall", Vector3(4.5, 0.0, 4.0))
	kit.rule_probe(wing, "spin_wing", Vector3(18.0, 0.0, 2.5))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(4.5, 0.0, 6.2))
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
