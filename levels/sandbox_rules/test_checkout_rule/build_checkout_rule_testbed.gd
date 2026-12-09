extends SceneTree
## Builds levels/sandbox_rules/test_checkout_rule/test_checkout_rule.tscn — C-01 single-mechanic whitebox testbed.
##   godot --headless --path . -s res://levels/sandbox_rules/test_checkout_rule/build_checkout_rule_testbed.gd

const OUT := "res://levels/sandbox_rules/test_checkout_rule/test_checkout_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules/test_checkout_rule/CheckoutRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const CheckoutZone := preload("res://world/transaction/CheckoutZone3D.gd")
const CheckoutDesk := preload("res://world/transaction/CheckoutDesk3D.gd")
const CheckoutBell := preload("res://world/transaction/CheckoutBell3D.gd")
const RoomKey := preload("res://world/transaction/RoomKey3D.gd")
const AffiliatedDoor := preload("res://world/transaction/AffiliatedDoor3D.gd")
const TelegraphReset := preload("res://world/transaction/TelegraphReset3D.gd")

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
	scene.name = "CheckoutRuleTestbed"
	scene.template_id = "checkout_rule_testbed"
	scene.room_label = "C-01 Checkout Rule Testbed"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c1018")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("343f52")
	we.ambient_light_energy = 0.42
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	# ── High-contrast architectural materials ──
	var plaster := Kit.finish("d8ccb6", 0.85)
	var vip_wall := Kit.finish("c5b896", 0.85)
	var alley_wall := Kit.finish("4b525c", 0.9)
	var wood_floor := Kit.finish("6b4c35", 0.65, true)
	var alley_floor := Kit.finish("3a3f46", 0.88)
	var street_floor := Kit.finish("5c6b5c", 0.82)
	var ceil_mat := Kit.finish("8e8678", 0.95)
	var opening := DOOR_W + 0.1

	# Floors & ceilings
	kit.floor_room("lobby", 0.0, 0.0, 10.0, 8.0, wood_floor, ceil_mat)
	kit.floor_room("north_street", 3.4, -3.0, 6.6, 0.0, street_floor, ceil_mat)
	kit.floor_room("vip_archive", 10.0, 2.0, 13.6, 6.0, wood_floor, ceil_mat)
	kit.floor_room("alley", 0.0, 8.0, 10.0, 12.6, alley_floor, ceil_mat)
	kit.floor_room("safe_street", 10.0, 8.8, 13.0, 11.6, street_floor, ceil_mat)

	# Lobby shell walls
	kit.wall("N_Lobby", Vector2(0, 0), Vector2(10, 0), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Lobby", Vector2(0, 8), Vector2(10, 8), plaster, [[2.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Lobby", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Lobby", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])

	# North street landing
	kit.wall("W_NorthStreet", Vector2(3.4, -3.0), Vector2(3.4, 0.0), alley_wall)
	kit.wall("E_NorthStreet", Vector2(6.6, -3.0), Vector2(6.6, 0.0), alley_wall)
	kit.wall("N_NorthStreet", Vector2(3.4, -3.0), Vector2(6.6, -3.0), alley_wall)

	# VIP Archive
	kit.wall("N_Vip", Vector2(10.0, 2.0), Vector2(13.6, 2.0), vip_wall)
	kit.wall("S_Vip", Vector2(10.0, 6.0), Vector2(13.6, 6.0), vip_wall)
	kit.wall("E_Vip", Vector2(13.6, 2.0), Vector2(13.6, 6.0), vip_wall)

	# South Alley
	kit.wall("W_Alley", Vector2(0.0, 8.0), Vector2(0.0, 12.6), alley_wall)
	kit.wall("S_Alley", Vector2(0.0, 12.6), Vector2(10.0, 12.6), alley_wall)
	kit.wall("E_Alley", Vector2(10.0, 8.0), Vector2(10.0, 12.6), alley_wall, [[2.2, opening, 0.0, DOOR_H + 0.05]])

	# Safe Street behind alley gate
	kit.wall("N_SafeStreet", Vector2(10.0, 8.8), Vector2(13.0, 8.8), alley_wall)
	kit.wall("S_SafeStreet", Vector2(10.0, 11.6), Vector2(13.0, 11.6), alley_wall)
	kit.wall("E_SafeStreet", Vector2(13.0, 8.8), Vector2(13.0, 11.6), alley_wall)

	# Lighting (bright, distinct color coding per zone)
	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6b8", 1.8, 12.0), "LobbyLightMain", Vector3(5.0, 2.8, 4.0))
	kit.put(shell, _omni("ffd18c", 1.3, 8.0), "Room304Light", Vector3(2.0, 2.6, 2.4))
	kit.put(shell, _omni("ff8a4c", 1.1, 6.0), "FireWindowGlow", Vector3(2.0, 2.2, 7.3))
	kit.put(shell, _omni("ffe49a", 1.4, 7.0), "VipLight", Vector3(11.8, 2.7, 4.0))
	kit.put(shell, _omni("9ad4ff", 1.4, 11.0), "AlleyLight", Vector3(5.0, 2.7, 10.3))
	kit.put(shell, _omni("9effb8", 1.3, 6.0), "NorthExitLight", Vector3(5.0, 2.6, -1.5))
	kit.put(shell, _omni("9effb8", 1.3, 6.0), "SafeStreetLight", Vector3(11.5, 2.6, 10.2))

	var rooms := kit.group("Rooms")
	var lobby := kit.group("Lobby", rooms)
	var vip := kit.group("VipArchive", rooms)
	var alley := kit.group("Alley", rooms)

	# ── 1. CheckoutZone3D covering the Lobby + Room 304 ──
	var zone := CheckoutZone.new()
	zone.hotel_id = "inn"
	zone.bounds_size = Vector3(10.0, 3.4, 8.0)
	zone.bounds_offset = Vector3(0.0, 1.7, 0.0)
	zone.start_checked_in = false
	zone.breach_grace_sec = 0.2
	kit.put(lobby, zone, "InnCheckoutZone", Vector3(5.0, 0.0, 4.0))

	# ── 2. Room 304 Desk + RoomKey3D ──
	kit.furniture(lobby, "Room304Desk", "pedestal_desk", Vector3(1.5, 0.0, 2.2), PI * 0.5, {"width": 1.2, "depth": 0.65, "height": 0.76})
	var key := RoomKey.new()
	key.hotel_id = "inn"
	key.key_id = "room_304"
	key.starts_held = false
	kit.put(lobby, key, "Room304Key", Vector3(1.5, 0.79, 2.2))
	kit.mesh_box(key, "KeyMesh", Vector3(0.24, 0.04, 0.10), Vector3(0.0, 0.02, 0.0), Kit.flat("ffd24a", 1.4), false)
	kit.enamel_sign(lobby, "Room304Sign", "ROOM 304 · PICK UP KEY", Vector3(0.14, 2.2, 2.2), PI * 0.5, Vector2(1.9, 0.26), "3d2b16", "ffe49a")

	# ── 3. Front Desk: CheckoutDesk3D (Copper Tray) + CheckoutBell3D + Reset Bell (offset east of North Exit) ──
	kit.furniture(lobby, "FrontDeskCounter", "pedestal_desk", Vector3(7.6, 0.0, 1.8), PI, {"width": 2.4, "depth": 0.75, "height": 0.80})
	var desk := CheckoutDesk.new()
	desk.hotel_id = "inn"
	kit.put(lobby, desk, "InnCheckoutDesk", Vector3(7.0, 0.81, 1.8))
	kit.mesh_box(desk, "CopperTray", Vector3(0.42, 0.04, 0.30), Vector3(0.0, 0.02, 0.0), Kit.flat("c87632", 0.3), false)
	kit.mesh_box(desk, "TrayIndicator", Vector3(0.12, 0.05, 0.12), Vector3(0.0, 0.05, -0.14), Kit.flat("e8a849", 1.2), false)

	var bell := CheckoutBell.new()
	bell.hotel_id = "inn"
	kit.put(lobby, bell, "InnCheckoutBell", Vector3(8.0, 0.81, 1.8))
	kit.mesh_box(bell, "BellBase", Vector3(0.18, 0.04, 0.18), Vector3(0.0, 0.02, 0.0), Kit.flat("5c4224"), false)
	kit.mesh_box(bell, "BellDome", Vector3(0.14, 0.10, 0.14), Vector3(0.0, 0.09, 0.0), Kit.flat("f5c542", 0.9), false)

	var reset_bell := kit.mesh_box(lobby, "ResetBell", Vector3(0.10, 0.08, 0.10), Vector3(8.55, 0.85, 1.8), Kit.flat("6ec4e8", 0.8)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位测试关", "Reset testbed", "chk_reset", Vector3(0.0, 0.08, 0.0))
	kit.enamel_sign(lobby, "FrontDeskSign", "FRONT DESK · DROP KEY & RING BELL", Vector3(7.6, 2.25, 0.14), 0.0, Vector2(2.55, 0.26), "3b2614", "f7d683")

	# ── 4. Doors: North Affiliated Exit, East VIP Archive, South Fire Escape Window, Alley Affiliated Gate ──
	_build_affiliated_door(lobby, "NorthAffiliatedExit", Vector3(5.0, 0.0, 0.0), 0.0, "inn",
		AffiliatedDoor.DoorRole.STANDARD_AFFILIATED, "lobby", "north_street", "8a2c2c")
	kit.enamel_sign(lobby, "NorthExitSign", "MAIN AFFILIATED EXIT", Vector3(5.0, 2.75, 0.14), 0.0, Vector2(1.85, 0.24), "1e4a2e", "e6f5ea")

	_build_affiliated_door(lobby, "EastVipDoor", Vector3(10.0, 0.0, 4.0), -PI * 0.5, "inn",
		AffiliatedDoor.DoorRole.VIP_RESIDENT_ONLY, "lobby", "vip_archive", "5a4318")
	kit.enamel_sign(lobby, "VipSign", "VIP ARCHIVE · RESIDENTS ONLY", Vector3(9.86, 2.72, 4.0), -PI * 0.5, Vector2(2.25, 0.24), "473411", "ffe394")

	# VIP Ledger inside VIP Archive
	kit.solid_box(vip, "VipPedestal", Vector3(0.6, 0.8, 0.6), Vector3(12.2, 0.4, 4.0), Kit.finish("5c422c", 0.7, true))
	var ledger := kit.mesh_box(vip, "VipLedger", Vector3(0.32, 0.07, 0.24), Vector3(12.2, 0.84, 4.0), Kit.flat("f5c542", 1.1)) as Node3D
	kit.interactable(ledger, "vip_ledger", "VIP 密档手账", "VIP Archive Ledger", "拿取手账", "Take ledger", "chk_vip_ledger", Vector3(0.0, 0.12, 0.0))

	# South Fire Escape Window (EMERGENCY_WINDOW — crossing while CHECKED_IN triggers BREACHED)
	var win := AffiliatedDoor.new()
	win.port_id = "fire_escape_window"
	win.hotel_id = "inn"
	win.door_role = AffiliatedDoor.DoorRole.EMERGENCY_WINDOW
	win.zone = "lobby"
	win.leads_to = "alley"
	win.opening = Vector2(DOOR_W, DOOR_H)
	kit.put(lobby, win, "FireEscapeWindow", Vector3(2.0, 0.0, 8.0), PI)
	kit.door_frame(win, DOOR_W, DOOR_H, 0.0)
	kit.enamel_sign(lobby, "FireWindowSign", "FIRE ESCAPE WINDOW (BREACH)", Vector3(2.0, 2.72, 7.86), PI, Vector2(2.2, 0.24), "6e1d1d", "ffd6cc")

	# Alley Affiliated Gate (slams red shut on breach!)
	_build_affiliated_door(alley, "AlleyAffiliatedGate", Vector3(10.0, 0.0, 10.2), -PI * 0.5, "inn",
		AffiliatedDoor.DoorRole.STANDARD_AFFILIATED, "alley", "safe_street", "7a2222")
	kit.enamel_sign(alley, "AlleyGateSign", "AFFILIATED STREET GATE", Vector3(9.86, 2.72, 10.2), -PI * 0.5, Vector2(1.95, 0.24), "23384a", "d4ecff")

	# ── 5. Street Corner TelegraphReset3D (outside CheckoutZone3D) ──
	var tel := TelegraphReset.new()
	tel.hotel_id = "inn"
	tel.reset_delay_sec = 2.0
	tel.debt_cost = 1
	kit.put(alley, tel, "StreetTelegraph", Vector3(7.4, 0.0, 11.4), PI)
	kit.solid_box(tel, "BoothBody", Vector3(0.85, 1.75, 0.70), Vector3(0.0, 0.875, 0.0), Kit.finish("2b5a68", 0.55))
	kit.mesh_box(tel, "TelegraphBeacon", Vector3(0.28, 0.16, 0.28), Vector3(0.0, 1.85, 0.0), Kit.flat("62d8f0", 2.2), false)
	kit.enamel_sign(alley, "TelegraphSign", "TELEGRAPH · BANKRUPTCY RESET", Vector3(7.4, 2.35, 12.46), PI, Vector2(2.35, 0.26), "193c47", "a6f0ff")

	# Rule probes
	kit.rule_probe(lobby, "lobby", Vector3(5.0, 0.0, 4.0))
	kit.rule_probe(alley, "alley", Vector3(5.0, 0.0, 10.3))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(4.5, 0.0, 5.2))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _build_affiliated_door(parent: Node3D, node_name: String, pos: Vector3, yaw: float, hotel_id: String,
		role: int, from_zone: String, to_zone: String, shut_color: String) -> AffiliatedDoor3D:
	var door := AffiliatedDoor.new()
	door.port_id = node_name.to_snake_case()
	door.hotel_id = hotel_id
	door.door_role = role
	door.zone = from_zone
	door.leads_to = to_zone
	door.opening = Vector2(DOOR_W, DOOR_H)
	door.variant_names = PackedStringArray(["Shut", "Open"])
	door.index = 1 if role == AffiliatedDoor.DoorRole.STANDARD_AFFILIATED else 0
	kit.put(parent, door, node_name, pos, yaw)

	var shut := kit.put(door, Node3D.new(), "Shut") as Node3D
	kit.solid_box(shut, "IronLeaf", Vector3(DOOR_W, DOOR_H, 0.16), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish(shut_color, 0.55))
	kit.mesh_box(shut, "LockBar", Vector3(DOOR_W * 0.85, 0.10, 0.22), Vector3(0.0, 1.1, 0.0), Kit.flat("ef3b3b", 1.4), false)

	var open_v := kit.put(door, Node3D.new(), "Open") as Node3D
	kit.door_frame(open_v, DOOR_W, DOOR_H, 75.0)
	return door

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.25
	o.shadow_enabled = false
	return o
