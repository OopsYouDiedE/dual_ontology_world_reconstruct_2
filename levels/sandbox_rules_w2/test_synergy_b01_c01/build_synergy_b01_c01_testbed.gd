extends SceneTree
## Builds levels/sandbox_rules_w2/test_synergy_b01_c01/test_synergy_b01_c01.tscn — B-01 × C-01 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_synergy_b01_c01/build_synergy_b01_c01_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_synergy_b01_c01/test_synergy_b01_c01.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_synergy_b01_c01/SynergyB01C01TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
const CheckoutZone := preload("res://world/transaction/CheckoutZone3D.gd")
const CheckoutDesk := preload("res://world/transaction/CheckoutDesk3D.gd")
const CheckoutBell := preload("res://world/transaction/CheckoutBell3D.gd")
const RoomKey := preload("res://world/transaction/RoomKey3D.gd")
const AffiliatedDoor := preload("res://world/transaction/AffiliatedDoor3D.gd")
const TelegraphReset := preload("res://world/transaction/TelegraphReset3D.gd")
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
	scene.name = "SynergyB01C01Testbed"
	scene.template_id = "synergy_b01_c01_testbed"
	scene.room_label = "Synergy B-01 x C-01 Ledger & Checkout"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("100e0c")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("40392f")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d6cbb6", 0.85)
	var alley_wall := Kit.finish("4b525c", 0.88)
	var floor_mat := Kit.finish("634935", 0.68, true)
	var alley_floor := Kit.finish("3a3f46", 0.88)
	var street_floor := Kit.finish("4d6b52", 0.80)
	var ceil_mat := Kit.finish("827a6e", 0.95)
	var opening := DOOR_W + 0.1

	# Lobby (0..10, 0..8) + South Alley (0..10, 8..12.5) + Safe Street (10..13, 8.8..11.6)
	kit.floor_room("lobby", 0.0, 0.0, 10.0, 8.0, floor_mat, ceil_mat)
	kit.floor_room("alley", 0.0, 8.0, 10.0, 12.5, alley_floor, ceil_mat)
	kit.floor_room("safe_street", 10.0, 8.8, 13.0, 11.6, street_floor, ceil_mat)

	kit.wall("N_Lobby", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Lobby", Vector2(0, 8), Vector2(10, 8), plaster, [[3.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Lobby", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Lobby", Vector2(10, 0), Vector2(10, 8), plaster)
	kit.wall("W_Alley", Vector2(0, 8), Vector2(0, 12.5), alley_wall)
	kit.wall("S_Alley", Vector2(0, 12.5), Vector2(10, 12.5), alley_wall)
	kit.wall("E_Alley", Vector2(10, 8), Vector2(10, 12.5), alley_wall, [[2.2, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Safe", Vector2(10, 8.8), Vector2(13, 8.8), alley_wall)
	kit.wall("S_Safe", Vector2(10, 11.6), Vector2(13, 11.6), alley_wall)
	kit.wall("E_Safe", Vector2(13, 8.8), Vector2(13, 11.6), alley_wall)

	var shell := kit.group("Shell")
	var lobby_light := kit.put(shell, _omni("ffe6be", 1.7, 12.0), "LobbyLight", Vector3(5.0, 2.8, 4.0)) as OmniLight3D
	kit.put(shell, _omni("a6d8ff", 1.4, 11.0), "AlleyLight", Vector3(5.0, 2.7, 10.2))
	kit.put(shell, _omni("9effb8", 1.4, 6.0), "StreetLight", Vector3(11.5, 2.6, 10.2))

	var rooms := kit.group("Rooms")
	var lobby := kit.group("Lobby", rooms)
	var alley := kit.group("Alley", rooms)

	# ── C-01 Setup: CheckoutZone3D (start_checked_in=true, breach_debt=2) + Desk + Bell + Key ──
	var zone := CheckoutZone.new()
	zone.hotel_id = "inn"
	zone.bounds_size = Vector3(10.0, 3.4, 8.0)
	zone.bounds_offset = Vector3(0.0, 1.7, 0.0)
	zone.start_checked_in = true
	zone.breach_debt = 2
	kit.put(lobby, zone, "InnCheckoutZone", Vector3(5.0, 0.0, 4.0))

	var key := RoomKey.new()
	key.hotel_id = "inn"
	key.key_id = "room_304"
	key.starts_held = true
	kit.put(lobby, key, "Room304Key", Vector3(5.0, 0.9, 5.0))

	kit.furniture(lobby, "FrontDesk", "pedestal_desk", Vector3(5.0, 0.0, 1.8), PI, {"width": 2.6, "depth": 0.75, "height": 0.80})
	var desk := CheckoutDesk.new()
	desk.hotel_id = "inn"
	kit.put(lobby, desk, "InnCheckoutDesk", Vector3(4.2, 0.81, 1.8))
	kit.mesh_box(desk, "CopperTray", Vector3(0.42, 0.04, 0.30), Vector3(0.0, 0.02, 0.0), Kit.flat("c87632", 0.35), false)
	kit.mesh_box(desk, "TrayIndicator", Vector3(0.12, 0.05, 0.12), Vector3(0.0, 0.05, -0.14), Kit.flat("e8a849", 1.2), false)

	var bell := CheckoutBell.new()
	bell.hotel_id = "inn"
	kit.put(lobby, bell, "InnCheckoutBell", Vector3(5.0, 0.81, 1.8))
	kit.mesh_box(bell, "BellBase", Vector3(0.18, 0.04, 0.18), Vector3(0.0, 0.02, 0.0), Kit.flat("5c4224"), false)
	kit.mesh_box(bell, "BellDome", Vector3(0.14, 0.10, 0.14), Vector3(0.0, 0.09, 0.0), Kit.flat("f5c542", 1.0), false)
	kit.enamel_sign(lobby, "FrontDeskSign", "FRONT DESK · DROP KEY & RING BELL", Vector3(5.0, 2.35, 0.14), 0.0, Vector2(2.6, 0.24), "3b2614", "f7d683")

	# Fire Escape Window (crossing triggers C-01 BREACHED -> debt_c01 = 2!)
	var win := AffiliatedDoor.new()
	win.port_id = "fire_escape_window"
	win.hotel_id = "inn"
	win.door_role = AffiliatedDoor.DoorRole.EMERGENCY_WINDOW
	win.zone = "lobby"
	win.leads_to = "alley"
	win.opening = Vector2(DOOR_W, DOOR_H)
	kit.put(lobby, win, "FireEscapeWindow", Vector3(3.0, 0.0, 8.0), PI)
	kit.door_frame(win, DOOR_W, DOOR_H, 0.0)
	kit.enamel_sign(lobby, "BreachWindowSign", "BREACH WINDOW · +2 DEBT", Vector3(3.0, 2.65, 7.86), PI, Vector2(2.2, 0.24), "6e1d1d", "ffd6cc")

	# Telegraph outside CheckoutZone3D so C-01 audit passes cleanly
	var tel := TelegraphReset.new()
	tel.hotel_id = "inn"
	tel.reset_delay_sec = 1.5
	tel.debt_cost = 1
	kit.put(alley, tel, "AlleyTelegraph", Vector3(2.2, 0.0, 11.4), PI)
	kit.solid_box(tel, "BoothBody", Vector3(0.8, 1.6, 0.65), Vector3(0.0, 0.8, 0.0), Kit.finish("2b5a68", 0.55))

	# ── B-01 Setup: BrassBalanceScale3D (initial_debt=4, limit=6) + Alley Tribute Tray + Liquidation Gate ──
	var scale := Scale.new()
	scale.scale_id = "main"
	scale.debt_limit = 6
	scale.warning_margin = 1
	scale.initial_debt = 4
	kit.put(lobby, scale, "LobbyBrassScale", Vector3(5.9, 0.81, 1.8))

	kit.solid_box(alley, "TributeStand", Vector3(0.7, 0.8, 0.6), Vector3(7.2, 0.4, 11.5), Kit.finish("5c422c", 0.7))
	var tray := Tray.new()
	tray.tray_id = "alley_tray"
	tray.scale_id = "main"
	tray.tribute_value = 2
	tray.max_deposits = 4
	kit.put(alley, tray, "AlleyTributeTray", Vector3(7.2, 0.81, 11.5))
	kit.mesh_box(tray, "TrayPlate", Vector3(0.42, 0.04, 0.32), Vector3(0.0, 0.02, 0.0), Kit.flat("d4a24c", 0.6), false)
	kit.enamel_sign(alley, "AlleyTraySign", "TRIBUTE TRAY (-2 DEBT)", Vector3(7.2, 2.1, 12.36), PI, Vector2(2.0, 0.24), "3b2814", "ffe49a")

	var beacon := Beacon.new()
	beacon.scale_id = "main"
	beacon.expression = "balance_liquidation"
	kit.put(alley, beacon, "AlleyLiquidationBeacon", Vector3(9.84, 2.4, 10.2), -PI * 0.5)
	beacon.target_lights = [beacon.get_path_to(lobby_light)]

	# Alley Liquidation Gate: locks whenever B-01 enters liquidation (4 + 2 = 6)!
	var liq_gate := Port.new()
	liq_gate.port_id = "alley_liquidation_gate"
	liq_gate.zone = "alley"
	liq_gate.leads_to = "safe_street"
	liq_gate.expression = "not balance_liquidation"
	liq_gate.swap_unseen = false
	liq_gate.opening = Vector2(DOOR_W, DOOR_H)
	liq_gate.variant_names = PackedStringArray(["Shut", "Open"])
	liq_gate.index = 1
	kit.put(alley, liq_gate, "AlleyLiquidationGate", Vector3(10.0, 0.0, 10.2), -PI * 0.5)
	var shut := kit.put(liq_gate, Node3D.new(), "Shut") as Node3D
	kit.solid_box(shut, "IronLeaf", Vector3(DOOR_W, DOOR_H, 0.18), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("7a2222", 0.55))
	var open_v := kit.put(liq_gate, Node3D.new(), "Open") as Node3D
	kit.door_frame(open_v, DOOR_W, DOOR_H, 75.0)

	# Rule probes
	kit.rule_probe(lobby, "lobby", Vector3(5.0, 0.0, 4.0))
	kit.rule_probe(alley, "alley", Vector3(5.0, 0.0, 10.2))

	# Player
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
