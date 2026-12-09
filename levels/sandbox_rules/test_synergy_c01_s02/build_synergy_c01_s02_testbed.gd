extends SceneTree
## Builds levels/sandbox_rules/test_synergy_c01_s02/test_synergy_c01_s02.tscn — C-01 × S-02 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules/test_synergy_c01_s02/build_synergy_c01_s02_testbed.gd

const OUT := "res://levels/sandbox_rules/test_synergy_c01_s02/test_synergy_c01_s02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules/test_synergy_c01_s02/SynergyC01S02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")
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
	scene.name = "SynergyC01S02Testbed"
	scene.template_id = "synergy_c01_s02_testbed"
	scene.room_label = "Synergy C-01 x S-02 Burning Lobby"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("160b08")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("4a2a1e")
	we.ambient_light_energy = 0.42
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("c8b49c", 0.85)
	var alley_wall := Kit.finish("4a4e57", 0.9)
	var floor_mat := Kit.finish("5e3e29", 0.65, true)
	var street_mat := Kit.finish("4f6250", 0.85)
	var ceil_mat := Kit.finish("6e5d52", 0.95)
	var opening := DOOR_W + 0.1

	# Floors & ceilings
	kit.floor_room("lobby", 0.0, 0.0, 10.0, 9.0, floor_mat, ceil_mat)
	kit.floor_room("north_street", 3.4, -3.0, 6.6, 0.0, street_mat, ceil_mat)
	kit.floor_room("east_alley", 10.0, 2.5, 13.8, 6.5, alley_wall, ceil_mat)
	kit.floor_room("street_stairs", 13.8, 3.6, 15.6, 5.4, street_mat, ceil_mat)

	# Lobby walls
	kit.wall("N_Lobby", Vector2(0, 0), Vector2(10, 0), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Lobby", Vector2(0, 9), Vector2(10, 9), plaster)
	kit.wall("W_Lobby", Vector2(0, 0), Vector2(0, 9), plaster)
	kit.wall("E_Lobby", Vector2(10, 0), Vector2(10, 9), plaster, [[4.5, opening, 0.0, DOOR_H + 0.05]])

	# North street
	kit.wall("W_NorthStreet", Vector2(3.4, -3.0), Vector2(3.4, 0.0), alley_wall)
	kit.wall("E_NorthStreet", Vector2(6.6, -3.0), Vector2(6.6, 0.0), alley_wall)
	kit.wall("N_NorthStreet", Vector2(3.4, -3.0), Vector2(6.6, -3.0), alley_wall)

	# East alley + safe stairs
	kit.wall("N_EastAlley", Vector2(10.0, 2.5), Vector2(13.8, 2.5), alley_wall)
	kit.wall("S_EastAlley", Vector2(10.0, 6.5), Vector2(13.8, 6.5), alley_wall)
	kit.wall("E_EastAlley", Vector2(13.8, 2.5), Vector2(13.8, 6.5), alley_wall, [[2.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Stairs", Vector2(13.8, 3.6), Vector2(15.6, 3.6), alley_wall)
	kit.wall("S_Stairs", Vector2(13.8, 5.4), Vector2(15.6, 5.4), alley_wall)
	kit.wall("E_Stairs", Vector2(15.6, 3.6), Vector2(15.6, 5.4), alley_wall)

	# Burning lobby fire glow + cool exterior contrast
	var shell := kit.group("Shell")
	kit.put(shell, _omni("ff944d", 1.7, 11.0), "FireGlowCenter", Vector3(5.0, 2.7, 4.5))
	kit.put(shell, _omni("ff6a33", 1.1, 7.0), "FireGlowCorner", Vector3(1.5, 1.8, 7.5))
	kit.put(shell, _omni("9effb8", 1.4, 6.0), "NorthStreetLight", Vector3(5.0, 2.6, -1.5))
	kit.put(shell, _omni("9ad4ff", 1.3, 8.0), "EastAlleyLight", Vector3(11.9, 2.6, 4.5))

	var rooms := kit.group("Rooms")
	var lobby := kit.group("Lobby", rooms)
	var alley := kit.group("EastAlley", rooms)

	# ── C-01 CheckoutZone3D (start_checked_in = true, key starts held) ──
	var zone := CheckoutZone.new()
	zone.hotel_id = "inn"
	zone.bounds_size = Vector3(10.0, 3.4, 9.0)
	zone.bounds_offset = Vector3(0.0, 1.7, 0.0)
	zone.start_checked_in = true
	zone.breach_grace_sec = 0.2
	kit.put(lobby, zone, "InnCheckoutZone", Vector3(5.0, 0.0, 4.5))

	var key := RoomKey.new()
	key.hotel_id = "inn"
	key.key_id = "room_304"
	key.starts_held = true
	kit.put(lobby, key, "Room304Key", Vector3(5.0, 0.9, 5.0))
	kit.mesh_box(key, "KeyMesh", Vector3(0.22, 0.04, 0.10), Vector3(0.0, 0.02, 0.0), Kit.flat("ffd24a", 1.4), false)

	# ── S-02 North Quantum Exit carrying a C-01 AffiliatedDoor3D inside its Door variant ──
	var north_sec: Dictionary = kit.sector(lobby, "north_exit", Vector3(5.0, 0.0, 0.0), PackedStringArray(["Wall", "Door"]), {
		"yaw": 0.0, "drift": 3.0, "closed": 1.5,
		"sample_size": Vector3(DOOR_W, DOOR_H, 0.22),
		"sample_offset": Vector3(0.0, DOOR_H * 0.5, 0.12),
		"clearance_size": Vector3(DOOR_W + 0.1, DOOR_H, 0.5),
		"clearance_offset": Vector3(0.0, DOOR_H * 0.5, 0.0),
		"nudge": Vector3(0.0, 0.0, 0.02), "twist": 1.0,
	})
	kit.plaster_fill(north_sec.Wall, DOOR_W, DOOR_H, plaster)
	# Door variant holds AffiliatedDoor3D (STANDARD_AFFILIATED)
	var north_door := AffiliatedDoor.new()
	north_door.port_id = "north_affiliated_exit"
	north_door.hotel_id = "inn"
	north_door.door_role = AffiliatedDoor.DoorRole.STANDARD_AFFILIATED
	north_door.zone = "lobby"
	north_door.leads_to = "north_street"
	north_door.opening = Vector2(DOOR_W, DOOR_H)
	north_door.variant_names = PackedStringArray(["Shut", "Open"])
	north_door.index = 1
	kit.put(north_sec.Door, north_door, "NorthAffiliatedDoor", Vector3.ZERO, 0.0)
	var n_shut := kit.put(north_door, Node3D.new(), "Shut") as Node3D
	kit.solid_box(n_shut, "IronLeaf", Vector3(DOOR_W, DOOR_H, 0.16), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("8a2c2c", 0.55))
	var n_open := kit.put(north_door, Node3D.new(), "Open") as Node3D
	kit.door_frame(n_open, DOOR_W, DOOR_H, 75.0)
	kit.quantum(north_sec.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 3.0, "zone": "lobby"})
	kit.enamel_sign(lobby, "NorthExitSign", "NORTH QUANTUM AFFILIATED EXIT", Vector3(5.0, 2.72, 0.14), 0.0, Vector2(2.4, 0.26), "1d4034", "d6ffe8")

	# ── S-02 West SwitchLamp3D + QuantumAnchor3D (LIGHT_CIRCUIT) targeting north_exit ──
	var anchor_lamp: Node3D = kit.switch_lamp(lobby, "exit_anchor_lamp", Vector3(0.24, 2.0, 3.0), ["锚定电路灯", "Exit anchor circuit"], {
		"lit": false, "hold": 0.0, "glow": 4.2, "energy": 1.6, "range": 5.0, "color": "7ce0ff",
		"bulb": 0.06, "shade": Vector3(0.18, 0.10, 0.18), "shade_y": 0.06,
	})
	(anchor_lamp.get_node("Switch") as Node3D).position = Vector3(0.05, -0.85, 0.0)
	kit.mesh_box(anchor_lamp, "SwitchPlate", Vector3(0.06, 0.24, 0.16), Vector3(-0.08, -0.85, 0.0), Kit.flat("36424d"))
	kit.anchor(lobby, "north_exit_hold", Vector3(0.20, 2.35, 2.2), Anchor.Mode.LIGHT_CIRCUIT, [north_sec.sector], {"lamp": anchor_lamp})
	kit.enamel_sign(lobby, "AnchorLampSign", "QUANTUM ANCHOR SWITCH", Vector3(0.14, 2.55, 3.0), PI * 0.5, Vector2(1.95, 0.24), "19384a", "a8e8ff")

	# ── C-01 South Front Desk (facing away from North!) ──
	kit.furniture(lobby, "SouthFrontDesk", "pedestal_desk", Vector3(5.0, 0.0, 8.15), 0.0, {"width": 2.4, "depth": 0.75, "height": 0.80})
	var desk := CheckoutDesk.new()
	desk.hotel_id = "inn"
	kit.put(lobby, desk, "InnCheckoutDesk", Vector3(4.4, 0.81, 8.15))
	kit.mesh_box(desk, "CopperTray", Vector3(0.42, 0.04, 0.30), Vector3(0.0, 0.02, 0.0), Kit.flat("c87632", 0.3), false)
	kit.mesh_box(desk, "TrayIndicator", Vector3(0.12, 0.05, 0.12), Vector3(0.0, 0.05, 0.14), Kit.flat("e8a849", 1.2), false)

	var bell := CheckoutBell.new()
	bell.hotel_id = "inn"
	kit.put(lobby, bell, "InnCheckoutBell", Vector3(5.5, 0.81, 8.15))
	kit.mesh_box(bell, "BellBase", Vector3(0.18, 0.04, 0.18), Vector3(0.0, 0.02, 0.0), Kit.flat("5c4224"), false)
	kit.mesh_box(bell, "BellDome", Vector3(0.14, 0.10, 0.14), Vector3(0.0, 0.09, 0.0), Kit.flat("f5c542", 0.9), false)

	var reset_bell := kit.mesh_box(lobby, "ResetBell", Vector3(0.10, 0.08, 0.10), Vector3(6.05, 0.85, 8.15), Kit.flat("6ec4e8", 0.8)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位联动关", "Reset synergy testbed", "syn_reset", Vector3(0.0, 0.08, 0.0))
	kit.enamel_sign(lobby, "SouthDeskSign", "SOUTH FRONT DESK · DROP KEY & RING BELL", Vector3(5.0, 2.45, 8.86), PI, Vector2(2.9, 0.26), "3b2614", "f7d683")

	# ── East Emergency Fire Window + Alley Telegraph + Safe Exit (satisfies both C-01 & S-02 audits) ──
	var win := AffiliatedDoor.new()
	win.port_id = "fire_escape_window"
	win.hotel_id = "inn"
	win.door_role = AffiliatedDoor.DoorRole.EMERGENCY_WINDOW
	win.zone = "lobby"
	win.leads_to = "east_alley"
	win.opening = Vector2(DOOR_W, DOOR_H)
	kit.put(lobby, win, "FireEscapeWindow", Vector3(10.0, 0.0, 4.5), -PI * 0.5)
	kit.door_frame(win, DOOR_W, DOOR_H, 0.0)
	kit.enamel_sign(lobby, "FireWindowSign", "FIRE ESCAPE (BREACHES C-01)", Vector3(9.86, 2.72, 4.5), -PI * 0.5, Vector2(2.2, 0.24), "6e1d1d", "ffd6cc")

	var tel := TelegraphReset.new()
	tel.hotel_id = "inn"
	tel.reset_delay_sec = 1.5
	tel.debt_cost = 1
	kit.put(alley, tel, "AlleyTelegraph", Vector3(11.8, 0.0, 5.9), PI)
	kit.solid_box(tel, "BoothBody", Vector3(0.85, 1.75, 0.70), Vector3(0.0, 0.875, 0.0), Kit.finish("2b5a68", 0.55))
	kit.mesh_box(tel, "TelegraphBeacon", Vector3(0.28, 0.16, 0.28), Vector3(0.0, 1.85, 0.0), Kit.flat("62d8f0", 2.2), false)

	kit.portal(alley, "alley_safe_stairs", Vector3(13.8, 0.0, 4.5), -PI * 0.5, "east_alley", "street_stairs", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})
	kit.enamel_sign(alley, "SafeStairsSign", "SAFE STAIRS", Vector3(13.66, 2.52, 4.5), -PI * 0.5, Vector2(0.9, 0.20), "1f4a2e", "e6f5ea")

	# Non-anchoring lobby ceiling glow so looking at north_exit registers S-02 gaze
	kit.switch_lamp(lobby, "lobby_fire_glow", Vector3(5.0, 2.85, 3.2), ["大堂火光", "Lobby firelight"], {
		"switchable": false, "hold": 0.0, "glow": 7.5, "energy": 0.65, "range": 8.0, "color": "ffb36b",
		"shadow": false, "bulb": 0.06,
	})
	# Safe exit from north_street so QuantumConnectivity verifies north_street is never stranded
	var north_street_grp := kit.group("NorthStreet", rooms)
	kit.portal(north_street_grp, "north_street_safe", Vector3(5.0, 0.0, -3.0), 0.0, "north_street", "city_boulevard", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})

	# Rule probe (dual rules: S-02 + C-01)
	kit.rule_probe(lobby, "lobby", Vector3(5.0, 0.0, 4.5))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 4.5))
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
