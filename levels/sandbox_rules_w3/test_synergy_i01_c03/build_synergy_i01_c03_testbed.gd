extends SceneTree
## Builds levels/sandbox_rules_w3/test_synergy_i01_c03/test_synergy_i01_c03.tscn — I-01 × C-03 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_synergy_i01_c03/build_synergy_i01_c03_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_synergy_i01_c03/test_synergy_i01_c03.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_synergy_i01_c03/SynergyI01C03TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Ledger := preload("res://world/cognition/GuestLedger3D.gd")
const Notary := preload("res://world/cognition/NotaryReissueDesk3D.gd")
const Plaque := preload("res://world/transaction/LiteralPlaque3D.gd")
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
	scene.name = "SynergyI01C03Testbed"
	scene.template_id = "synergy_i01_c03_testbed"
	scene.room_label = "Synergy I-01 x C-03 Ghost Loophole"
	scene.lot_size = 22
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0d0f14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("363a45")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cdc8be", 0.85)
	var lobby_floor := Kit.finish("52473c", 0.72, true)
	var vault_floor := Kit.finish("3a3734", 0.65, true)
	var wing_floor := Kit.finish("354542", 0.75, true)
	var ceil_mat := Kit.finish("727478", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("reg_lobby", 0.0, 0.0, 5.0, 8.0, lobby_floor, ceil_mat)
	kit.floor_room("no_living_hall", 5.0, 0.0, 12.0, 8.0, vault_floor, ceil_mat)
	kit.floor_room("notary_wing", 12.0, 0.0, 17.0, 8.0, wing_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(17, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(17, 8), plaster)
	kit.wall("W_Lobby", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_West", Vector2(5, 0), Vector2(5, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("Mid_East", Vector2(12, 0), Vector2(12, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Wing", Vector2(17, 0), Vector2(17, 8), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6bd", 1.7, 10.0), "LobbyLight", Vector3(2.5, 2.7, 4.0))
	kit.put(shell, _omni("f0cf88", 1.5, 10.0), "VaultLight", Vector3(8.5, 2.7, 4.0))
	kit.put(shell, _omni("9effc4", 1.6, 8.0), "WingLight", Vector3(14.5, 2.7, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("VaultComplex", rooms)

	var eject := Marker3D.new()
	kit.put(hall, eject, "EjectMarker", Vector3(2.0, 0.0, 4.5))

	# West: I-01 GuestLedger3D
	var ledger := Ledger.new()
	ledger.ledger_id = "vault_register"
	ledger.deceased_names = PackedStringArray(["沈清安 / S. Vance", "林伯衡 / B. Lin"])
	ledger.option_exact_name = "沈清安 / S. Vance"
	ledger.option_taboo_name = "沈清宀（缺末笔） / S. Vanc-"
	ledger.option_homophone_name = "沈青岸 / S. Vain"
	kit.put(hall, ledger, "VaultGuestLedger", Vector3(2.5, 0.0, 2.2))

	# Center: C-03 NO_LIVING_ENTRY LiteralPlaque3D
	var plaque := Plaque.new()
	plaque.plaque_id = "vault_hall"
	plaque.clause_type = Plaque.ClauseType.NO_LIVING_ENTRY
	plaque.zone_size = Vector3(6.6, 3.2, 7.6)
	plaque.zone_offset = Vector3(0.0, 1.6, 0.0)
	plaque.grace_seconds = 0.35
	plaque.plaque_text_zh = "严禁在册活人入内"
	plaque.plaque_text_en = "NO REGISTERED LIVING ENTRY"
	plaque.violation_debt = 2
	kit.put(hall, plaque, "NoLivingPlaque", Vector3(8.5, 0.0, 4.0))
	plaque.eject_marker = plaque.get_path_to(eject)

	# East: I-01 NotaryReissueDesk3D + LivingExitGate
	var notary := Notary.new()
	notary.desk_id = "vault_notary"
	notary.cooldown_seconds = 0.5
	kit.put(hall, notary, "VaultNotaryDesk", Vector3(14.0, 0.0, 2.65))

	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "plaque_loophole_ok_vault_hall and identity_living"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 0
	kit.put(hall, exit_gate, "LivingExitGate", Vector3(16.65, 0.0, 4.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExit", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("5c4838", 0.6))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExit", Vector3(0.25, 0.25, 1.3), Vector3(0.0, 0.125, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "vault_complex", Vector3(2.5, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 4.5))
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
