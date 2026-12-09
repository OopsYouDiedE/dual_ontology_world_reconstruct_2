extends SceneTree
## Builds levels/sandbox_rules_w3/test_synergy_i01_c01/test_synergy_i01_c01.tscn — I-01 × C-01 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_synergy_i01_c01/build_synergy_i01_c01_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_synergy_i01_c01/test_synergy_i01_c01.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_synergy_i01_c01/SynergyI01C01TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Ledger := preload("res://world/cognition/GuestLedger3D.gd")
const Notary := preload("res://world/cognition/NotaryReissueDesk3D.gd")
const Zone := preload("res://world/transaction/CheckoutZone3D.gd")
const Desk := preload("res://world/transaction/CheckoutDesk3D.gd")
const Bell := preload("res://world/transaction/CheckoutBell3D.gd")
const RKey := preload("res://world/transaction/RoomKey3D.gd")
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
	scene.name = "SynergyI01C01Testbed"
	scene.template_id = "synergy_i01_c01_testbed"
	scene.room_label = "Synergy I-01 x C-01 Registry & Checkout"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c1016")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("363d4a")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cec8be", 0.85)
	var lobby_floor := Kit.finish("54493e", 0.72, true)
	var vault_floor := Kit.finish("323d4e", 0.72, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("72767e", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("notary_vault", -4.0, 2.0, 0.0, 6.0, vault_floor, ceil_mat)
	kit.floor_room("inn_lobby", 0.0, 0.0, 10.0, 8.0, lobby_floor, ceil_mat)
	kit.floor_room("east_exit", 10.0, 2.0, 14.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_Lobby", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Lobby", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Lobby", Vector2(0, 0), Vector2(0, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Lobby", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Vault", Vector2(-4, 2), Vector2(0, 2), plaster)
	kit.wall("S_Vault", Vector2(-4, 6), Vector2(0, 6), plaster)
	kit.wall("W_Vault", Vector2(-4, 2), Vector2(-4, 6), plaster)
	kit.wall("N_Exit", Vector2(10, 2), Vector2(14, 2), plaster)
	kit.wall("S_Exit", Vector2(10, 6), Vector2(14, 6), plaster)
	kit.wall("E_Exit", Vector2(14, 2), Vector2(14, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6c0", 1.7, 11.0), "LobbyLight", Vector3(5.0, 2.7, 4.0))
	kit.put(shell, _omni("8ab8ff", 1.4, 7.0), "VaultLight", Vector3(-2.0, 2.6, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(12.0, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var inn := kit.group("HarborInn", rooms)

	# C-01 CheckoutZone covers both inn_lobby and notary_vault (-4..10, 0..8)
	var zone := Zone.new()
	zone.hotel_id = "harbor_inn"
	zone.bounds_size = Vector3(14.5, 3.4, 8.4)
	zone.bounds_offset = Vector3(0.0, 1.7, 0.0)
	zone.start_checked_in = true
	kit.put(inn, zone, "HarborInnZone", Vector3(3.0, 0.0, 4.0))

	kit.furniture(inn, "KeySideTable", "pedestal_desk", Vector3(3.0, 0.0, 5.5), 0.0, {"width": 0.9, "depth": 0.6, "height": 0.78})
	var key := RKey.new()
	key.hotel_id = "harbor_inn"
	key.key_id = "room_101"
	kit.put(inn, key, "Room101Key", Vector3(3.0, 0.80, 5.5))
	kit.mesh_box(key, "KeyMesh", Vector3(0.26, 0.05, 0.12), Vector3(0.0, 0.03, 0.0), Kit.flat("ffd24a", 1.5), false)

	kit.furniture(inn, "FrontDeskCounter", "pedestal_desk", Vector3(7.45, 0.0, 2.0), PI, {"width": 2.2, "depth": 0.75, "height": 0.80})
	var desk := Desk.new()
	desk.hotel_id = "harbor_inn"
	kit.put(inn, desk, "HarborFrontDesk", Vector3(7.0, 0.81, 2.0))
	kit.mesh_box(desk, "CopperTray", Vector3(0.42, 0.04, 0.30), Vector3(0.0, 0.02, 0.0), Kit.flat("c87632", 0.35), false)
	kit.mesh_box(desk, "TrayIndicator", Vector3(0.12, 0.05, 0.12), Vector3(0.0, 0.05, -0.14), Kit.flat("e8a849", 1.2), false)

	var bell := Bell.new()
	bell.hotel_id = "harbor_inn"
	bell.ring_cooldown = 0.0
	kit.put(inn, bell, "HarborCheckoutBell", Vector3(7.9, 0.81, 2.0))
	kit.mesh_box(bell, "BellBase", Vector3(0.18, 0.04, 0.18), Vector3(0.0, 0.02, 0.0), Kit.flat("5c4224"), false)
	kit.mesh_box(bell, "BellDome", Vector3(0.14, 0.10, 0.14), Vector3(0.0, 0.09, 0.0), Kit.flat("f5c542", 1.0), false)

	# I-01 GuestLedger & NotaryReissueDesk
	var ledger := Ledger.new()
	ledger.ledger_id = "inn_register"
	ledger.deceased_names = PackedStringArray(["沈清安 / S. Vance", "林伯衡 / B. Lin"])
	ledger.option_exact_name = "沈清安 / S. Vance"
	ledger.option_taboo_name = "沈清宀（缺末笔） / S. Vanc-"
	ledger.option_homophone_name = "沈青岸 / S. Vain"
	kit.put(inn, ledger, "InnGuestLedger", Vector3(3.0, 0.0, 2.2))

	var notary := Notary.new()
	notary.desk_id = "inn_notary"
	notary.cooldown_seconds = 0.5
	kit.put(inn, notary, "InnNotaryDesk", Vector3(-2.0, 0.0, 4.0))

	# Ghost passage to Notary Vault (latches open once unlocked so reissuing living status never traps player!)
	var ghost_gate := FactSw.new()
	ghost_gate.swap_unseen = false
	ghost_gate.latch = true
	ghost_gate.expression = "identity_voided"
	ghost_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	ghost_gate.index = 0
	kit.put(inn, ghost_gate, "GhostNotaryGate", Vector3(0.0, 0.0, 4.0))
	var gg_lock := kit.put(ghost_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(gg_lock, "SealedGhostGate", Vector3(0.32, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("3a3a4a", 0.6))
	var gg_open := kit.put(ghost_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(gg_open, "OpenGhostGate", Vector3(0.28, 0.16, 1.5), Vector3(0.0, 0.08, 0.0), Kit.finish("5c7ec4", 0.5))

	# East Inn Exit: opens only when C-01 checkout complete AND identity_living == true
	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "not checkout_pending and identity_living"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 0
	kit.put(inn, exit_gate, "InnExitGate", Vector3(10.0, 0.0, 4.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExitGate", Vector3(0.32, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("5c4234", 0.6))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExitGate", Vector3(0.28, 0.16, 1.5), Vector3(0.0, 0.08, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(inn, "harbor_inn", Vector3(5.0, 0.0, 6.4))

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
