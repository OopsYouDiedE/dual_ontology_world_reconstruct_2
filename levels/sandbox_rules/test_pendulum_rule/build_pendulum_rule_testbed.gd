extends SceneTree
## Builds levels/sandbox_rules/test_pendulum_rule/test_pendulum_rule.tscn — T-01 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules/test_pendulum_rule/build_pendulum_rule_testbed.gd

const OUT := "res://levels/sandbox_rules/test_pendulum_rule/test_pendulum_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules/test_pendulum_rule/PendulumRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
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
	scene.name = "PendulumRuleTestbed"
	scene.template_id = "pendulum_rule_testbed"
	scene.room_label = "T-01 Pendulum Rule Testbed"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.8)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0d0e14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("363a4c")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var hall_wall := Kit.finish("d6cbb8", 0.85)
	var exit_wall := Kit.finish("b5cfb8", 0.85)
	var wing_wall := Kit.finish("6b5978", 0.88)
	var hall_floor := Kit.finish("5c4738", 0.68, true)
	var exit_floor := Kit.finish("4d6b52", 0.80)
	var wing_floor := Kit.finish("3b3247", 0.82)
	var ceil_mat := Kit.finish("847e74", 0.95)
	var opening := DOOR_W + 0.1

	# 1. Pendulum Hall (0..10, 0..9)
	kit.floor_room("hall", 0.0, 0.0, 10.0, 9.0, hall_floor, ceil_mat)
	kit.wall("N_Hall", Vector2(0, 0), Vector2(10, 0), hall_wall, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Hall", Vector2(0, 9), Vector2(10, 9), hall_wall)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 9), hall_wall)
	kit.wall("E_Hall", Vector2(10, 0), Vector2(10, 9), hall_wall)

	# 2. Normal Safe Exit Room (North: 2.5..7.5, -4.0..0.0)
	kit.floor_room("normal_exit", 2.5, -4.0, 7.5, 0.0, exit_floor, ceil_mat)
	kit.wall("N_Exit", Vector2(2.5, -4.0), Vector2(7.5, -4.0), exit_wall)
	kit.wall("W_Exit", Vector2(2.5, -4.0), Vector2(2.5, 0.0), exit_wall)
	kit.wall("E_Exit", Vector2(7.5, -4.0), Vector2(7.5, 0.0), exit_wall)

	# 3. Safe Mis-Warped Wing (East isolated chamber: 13.0..19.0, 1.0..7.0)
	kit.floor_room("miswarped_wing", 13.0, 1.0, 19.0, 7.0, wing_floor, ceil_mat)
	kit.wall("N_Wing", Vector2(13.0, 1.0), Vector2(19.0, 1.0), wing_wall)
	kit.wall("S_Wing", Vector2(13.0, 7.0), Vector2(19.0, 7.0), wing_wall)
	kit.wall("W_Wing", Vector2(13.0, 1.0), Vector2(13.0, 7.0), wing_wall)
	kit.wall("E_Wing", Vector2(19.0, 1.0), Vector2(19.0, 7.0), wing_wall)

	# High-contrast zone lighting
	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6bc", 1.8, 12.0), "HallLight", Vector3(5.0, 3.2, 4.5))
	kit.put(shell, _omni("9effb8", 1.6, 8.0), "NormalExitLight", Vector3(5.0, 2.9, -2.0))
	kit.put(shell, _omni("d4a6ff", 1.7, 9.0), "MisWarpedWingLight", Vector3(16.0, 3.0, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("Hall", rooms)
	var exit_grp := kit.group("NormalExit", rooms)
	var wing := kit.group("MisWarpedWing", rooms)

	# ── TemporalPendulum3D (12.24m master clock, 8.1s distorted resonance) ──
	var pend := Pendulum.new()
	pend.pendulum_id = "hall"
	pend.drifting = true
	pend.double_tick_every_n_half_cycles = 2
	pend.double_tick_duration_s = 2.0
	pend.visual_height = 3.6
	kit.put(hall, pend, "HallPendulum", Vector3(5.0, 0.0, 4.5))
	kit.enamel_sign(hall, "PendulumSign", "12.24M FOUCAULT PENDULUM (8.1s DRIFT)", Vector3(0.14, 2.6, 4.5), PI * 0.5, Vector2(2.8, 0.26), "3d2b14", "ffe49a")

	# ── PocketWatchSyncPoint3D (Sync + Manual Offset +1 beat) ──
	kit.furniture(hall, "SyncPedestal", "pedestal_desk", Vector3(2.2, 0.0, 6.6), PI * 0.5, {"width": 1.2, "depth": 0.6, "height": 0.78})
	var sp := SyncPoint.new()
	sp.pendulum_id = "hall"
	sp.allow_manual_offset = true
	kit.put(hall, sp, "HallWatchSyncPoint", Vector3(2.2, 0.80, 6.6))
	kit.mesh_box(sp, "WatchStand", Vector3(0.26, 0.14, 0.20), Vector3(-0.20, 0.07, 0.0), Kit.flat("f0b44c", 1.2), false)
	kit.mesh_box(sp, "OffsetLever", Vector3(0.16, 0.18, 0.16), Vector3(0.22, 0.09, 0.0), Kit.flat("e8544a", 1.2), false)
	kit.enamel_sign(hall, "SyncSign", "WATCH SYNC / OFFSET (+1 BEAT)", Vector3(0.14, 2.2, 6.6), PI * 0.5, Vector2(2.3, 0.26), "3d2b14", "ffe49a")

	# Reset Bell
	var reset_bell := kit.mesh_box(hall, "ResetBell", Vector3(0.10, 0.08, 0.10), Vector3(8.0, 0.85, 6.6), Kit.flat("6ec4e8", 0.8)) as Node3D
	kit.solid_box(hall, "ResetStand", Vector3(0.5, 0.8, 0.5), Vector3(8.0, 0.4, 6.6), Kit.finish("5c422c", 0.7, true))
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位测试关", "Reset testbed", "t01_reset", Vector3(0.0, 0.08, 0.0))

	# Target Markers
	var normal_m := kit.put(exit_grp, Marker3D.new(), "NormalLanding", Vector3(5.0, 0.0, -2.0)) as Marker3D
	kit.enamel_sign(exit_grp, "NormalSign", "NORMAL EXIT · SAFE PASSAGE", Vector3(5.0, 2.2, -3.86), 0.0, Vector2(2.2, 0.26), "1d4a2c", "d4ffe0")

	var wing_m := kit.put(wing, Marker3D.new(), "WrongWarpLanding", Vector3(15.0, 0.0, 4.0)) as Marker3D
	kit.enamel_sign(wing, "WingSign", "MIS-WARPED WING · SAFE SANDBOX", Vector3(16.0, 2.4, 1.14), 0.0, Vector2(2.5, 0.26), "3d2054", "ebd4ff")

	# Hidden Wing Key + One-Way Return Door inside Mis-Warped Wing
	kit.solid_box(wing, "KeyPedestal", Vector3(0.6, 0.8, 0.6), Vector3(17.6, 0.4, 4.0), Kit.finish("4f3c5e", 0.65))
	var wkey := kit.mesh_box(wing, "HiddenWingKey", Vector3(0.28, 0.06, 0.12), Vector3(17.6, 0.85, 4.0), Kit.flat("ffd24a", 1.8)) as Node3D
	kit.interactable(wkey, "wing_hidden_key", "废翼隐藏钥匙", "Hidden Wing Key", "拾取钥匙", "Take key", "t01_take_wing_key", Vector3(0.0, 0.12, 0.0))

	var ret_door := kit.solid_box(wing, "ReturnDoorMesh", Vector3(0.18, 2.1, 1.1), Vector3(13.15, 1.05, 4.0), Kit.finish("3a7052", 0.55)) as Node3D
	kit.interactable(ret_door, "wing_return_door", "单向回程门", "One-Way Return Door", "返回大厅", "Return to hall", "t01_return_hall", Vector3(0.26, 0.25, 0.0))

	# ── TemporalGate3D (Main Resonant Iron Gate on North Wall) ──
	var gate := TempGate.new()
	gate.gate_id = "main_iron_gate"
	gate.pendulum_id = "hall"
	gate.gate_size = Vector2(DOOR_W, DOOR_H)
	kit.put(hall, gate, "MainIronGate", Vector3(5.0, 0.0, 0.0), 0.0)
	gate.normal_target = gate.get_path_to(normal_m)
	gate.wrong_warp_target = gate.get_path_to(wing_m)
	kit.solid_box(gate, "IronGateLeaf", Vector3(DOOR_W, DOOR_H, 0.18), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("404752", 0.45))
	kit.enamel_sign(hall, "GateSign", "RESONANT IRON GATE (GREEN=SAFE / RED=WARP)", Vector3(5.0, 2.85, 0.14), 0.0, Vector2(3.15, 0.26), "3b2814", "ffe49a")

	# Rule probe
	kit.rule_probe(hall, "hall", Vector3(5.0, 0.0, 4.5))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 7.0))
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
