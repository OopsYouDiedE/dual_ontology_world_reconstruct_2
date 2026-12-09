extends SceneTree
## Builds levels/sandbox_rules_w2/test_balance_rule/test_balance_rule.tscn — B-01 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_balance_rule/build_balance_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_balance_rule/test_balance_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_balance_rule/BalanceRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
const Scale := preload("res://world/balance/BrassBalanceScale3D.gd")
const Tray := preload("res://world/balance/LedgerTributeTray3D.gd")
const Beacon := preload("res://world/balance/LiquidationBeacon3D.gd")

const DOOR_W := 1.2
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
	scene.name = "BalanceRuleTestbed"
	scene.template_id = "balance_rule_testbed"
	scene.room_label = "B-01 Brass Balance Testbed"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("100e0a")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("423b2c")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d6cbb6", 0.85)
	var floor_mat := Kit.finish("5c4734", 0.68, true)
	var exit_floor := Kit.finish("4a6e52", 0.80)
	var ceil_mat := Kit.finish("827a6c", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("hall", 0.0, 0.0, 10.0, 8.0, floor_mat, ceil_mat)
	kit.floor_room("north_exit", 3.5, -3.0, 6.5, 0.0, exit_floor, ceil_mat)
	kit.wall("N_Hall", Vector2(0, 0), Vector2(10, 0), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Hall", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Hall", Vector2(10, 0), Vector2(10, 8), plaster)
	kit.wall("N_Exit", Vector2(3.5, -3.0), Vector2(6.5, -3.0), plaster)
	kit.wall("W_Exit", Vector2(3.5, -3.0), Vector2(3.5, 0.0), plaster)
	kit.wall("E_Exit", Vector2(6.5, -3.0), Vector2(6.5, 0.0), plaster)

	var shell := kit.group("Shell")
	var hall_light := kit.put(shell, _omni("ffe8c2", 1.8, 12.0), "HallLight", Vector3(5.0, 2.8, 4.0)) as OmniLight3D
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(5.0, 2.6, -1.5))

	var rooms := kit.group("Rooms")
	var hall := kit.group("Hall", rooms)

	# ── 1. Offset BrassBalanceScale3D + LedgerTributeTray3D (clears sightline to North Exit) ──
	kit.furniture(hall, "LedgerCounter", "pedestal_desk", Vector3(3.3, 0.0, 3.6), PI, {"width": 2.2, "depth": 0.8, "height": 0.80})
	var scale := Scale.new()
	scale.scale_id = "main"
	scale.debt_limit = 6
	scale.warning_margin = 1
	scale.initial_debt = 0
	kit.put(hall, scale, "MainBrassScale", Vector3(2.8, 0.81, 3.6))

	var tray := Tray.new()
	tray.tray_id = "main_tray"
	tray.scale_id = "main"
	tray.tribute_value = 2
	tray.max_deposits = 6
	kit.put(hall, tray, "MainTributeTray", Vector3(3.8, 0.81, 3.6))
	kit.mesh_box(tray, "TrayPlate", Vector3(0.42, 0.04, 0.32), Vector3(0.0, 0.02, 0.0), Kit.flat("d4a24c", 0.6), false)

	# ── 2. Two Borrow Desks (+2 and +3 chips) with readable wall plaques ──
	var b2 := kit.solid_box(hall, "BorrowDesk2", Vector3(0.7, 0.8, 0.6), Vector3(2.0, 0.4, 5.4), Kit.finish("6b3e2e", 0.7)) as Node3D
	kit.interactable(b2, "borrow_ledger_2", "捷径赊账簿 (+2)", "Shortcut Ledger (+2)", "赊账 +2 筹码", "Borrow +2 chips", "b01_record_debt:shortcut:2", Vector3(0.0, 0.55, 0.0))
	kit.enamel_sign(hall, "Borrow2Sign", "LIGHT SHORTCUT (+2 DEBT)", Vector3(0.14, 2.0, 5.4), PI * 0.5, Vector2(2.2, 0.26), "5c301c", "ffe2bd")

	var b3 := kit.solid_box(hall, "BorrowDesk3", Vector3(0.7, 0.8, 0.6), Vector3(8.0, 0.4, 5.4), Kit.finish("782c2c", 0.7)) as Node3D
	kit.interactable(b3, "borrow_ledger_3", "重捷径赊账簿 (+3)", "Heavy Shortcut (+3)", "赊账 +3 筹码", "Borrow +3 chips", "b01_record_debt:heavy:3", Vector3(0.0, 0.55, 0.0))
	kit.enamel_sign(hall, "Borrow3Sign", "HEAVY SHORTCUT (+3 DEBT)", Vector3(9.86, 2.0, 5.4), -PI * 0.5, Vector2(2.25, 0.26), "6e1d1d", "ffd6cc")

	# Reset Bell isolated on South-East stand (> 4m away from MainTributeTray)
	kit.solid_box(hall, "ResetStand", Vector3(0.45, 0.78, 0.45), Vector3(8.0, 0.39, 7.1), Kit.finish("5c422c", 0.7))
	var reset_bell := kit.mesh_box(hall, "ResetBell", Vector3(0.12, 0.10, 0.12), Vector3(8.0, 0.83, 7.1), Kit.flat("6ec4e8", 1.0)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位账本", "Reset ledger", "b01_reset", Vector3(0.0, 0.10, 0.0))

	# ── 3. LiquidationBeacon3D + Liquidation-gated North Exit ──
	var beacon := Beacon.new()
	beacon.scale_id = "main"
	beacon.expression = "balance_liquidation"
	kit.put(hall, beacon, "NorthLiquidationBeacon", Vector3(6.4, 2.2, 0.14), 0.0)
	beacon.target_lights = [beacon.get_path_to(hall_light)]

	var exit_door := Port.new()
	exit_door.port_id = "liquidation_exit_gate"
	exit_door.zone = "hall"
	exit_door.leads_to = "north_exit"
	exit_door.expression = "not balance_liquidation"
	exit_door.swap_unseen = false
	exit_door.opening = Vector2(DOOR_W, DOOR_H)
	exit_door.variant_names = PackedStringArray(["Shut", "Open"])
	exit_door.index = 1
	kit.put(hall, exit_door, "LiquidationExitGate", Vector3(5.0, 0.0, 0.0), 0.0)
	var shut := kit.put(exit_door, Node3D.new(), "Shut") as Node3D
	kit.solid_box(shut, "IronLeaf", Vector3(DOOR_W, DOOR_H, 0.18), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("7a2222", 0.55))
	kit.mesh_box(shut, "RedSeal", Vector3(DOOR_W * 0.85, 0.12, 0.24), Vector3(0.0, 1.1, 0.0), Kit.flat("ef2b2b", 1.8), false)
	var open_v := kit.put(exit_door, Node3D.new(), "Open") as Node3D
	kit.door_frame(open_v, DOOR_W, DOOR_H, 75.0)

	kit.enamel_sign(hall, "ExitSign", "EXIT · LOCKS AT HUBRIS LIQUIDATION (6/6)", Vector3(5.0, 2.65, 0.14), 0.0, Vector2(3.15, 0.26), "3b2814", "ffe49a")

	# Rule probe
	kit.rule_probe(hall, "hall", Vector3(5.0, 0.0, 5.2))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 6.4))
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
