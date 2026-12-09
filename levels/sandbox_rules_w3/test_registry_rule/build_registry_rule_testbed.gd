extends SceneTree
## Builds levels/sandbox_rules_w3/test_registry_rule/test_registry_rule.tscn — I-01 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_registry_rule/build_registry_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_registry_rule/test_registry_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_registry_rule/RegistryRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Ledger := preload("res://world/cognition/GuestLedger3D.gd")
const Notary := preload("res://world/cognition/NotaryReissueDesk3D.gd")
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
	scene.name = "RegistryRuleTestbed"
	scene.template_id = "registry_rule_testbed"
	scene.room_label = "I-01 Guest Ledger Taboo & Reissue"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0b0f17")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("2e3a4d")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cbc8c0", 0.85)
	var lobby_floor := Kit.finish("4f463d", 0.72, true)
	var annex_floor := Kit.finish("343f4f", 0.72, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("6f747d", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("notary_annex", -5.0, 2.0, 0.0, 6.0, annex_floor, ceil_mat)
	kit.floor_room("lobby", 0.0, 0.0, 10.0, 8.0, lobby_floor, ceil_mat)
	kit.floor_room("living_exit", 10.0, 2.0, 14.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_Lobby", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Lobby", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Lobby", Vector2(0, 0), Vector2(0, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Lobby", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Annex", Vector2(-5, 2), Vector2(0, 2), plaster)
	kit.wall("S_Annex", Vector2(-5, 6), Vector2(0, 6), plaster)
	kit.wall("W_Annex", Vector2(-5, 2), Vector2(-5, 6), plaster)
	kit.wall("N_Exit", Vector2(10, 2), Vector2(14, 2), plaster)
	kit.wall("S_Exit", Vector2(10, 6), Vector2(14, 6), plaster)
	kit.wall("E_Exit", Vector2(14, 2), Vector2(14, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe8c2", 1.7, 11.0), "LobbyLight", Vector3(5.0, 2.7, 4.0))
	kit.put(shell, _omni("8ab8ff", 1.5, 7.0), "AnnexLight", Vector3(-2.5, 2.6, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(12.0, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("RegistryHall", rooms)

	var ledger := Ledger.new()
	ledger.ledger_id = "lobby_register"
	ledger.deceased_names = PackedStringArray(["沈清安 / S. Vance", "林伯衡 / B. Lin", "周允执 / Y. Zhou"])
	ledger.option_exact_name = "沈清安 / S. Vance"
	ledger.option_taboo_name = "沈清宀（缺末笔） / S. Vanc-"
	ledger.option_homophone_name = "沈青岸 / S. Vain"
	ledger.allow_resign = true
	kit.put(hall, ledger, "LobbyGuestLedger", Vector3(5.0, 0.0, 2.4))

	var notary := Notary.new()
	notary.desk_id = "notary_desk_01"
	notary.cooldown_seconds = 0.5
	kit.put(hall, notary, "AnnexNotaryDesk", Vector3(-2.5, 0.0, 4.0))

	# West Ghost Passage: opens ONLY when identity_voided == true
	var ghost_gate := FactSw.new()
	ghost_gate.swap_unseen = false
	ghost_gate.expression = "identity_voided"
	ghost_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	ghost_gate.index = 0
	kit.put(hall, ghost_gate, "GhostPassageGate", Vector3(0.0, 0.0, 4.0))
	var gl_lock := kit.put(ghost_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(gl_lock, "SealedGhostDoor", Vector3(0.32, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("3a3a4a", 0.6))
	var gl_open := kit.put(ghost_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(gl_open, "OpenGhostDoor", Vector3(0.28, 0.16, 1.5), Vector3(0.0, 0.08, 0.0), Kit.finish("5c7ec4", 0.5))

	# East Living Main Gate: opens ONLY when ledger signed AND identity_living == true
	var living_gate := FactSw.new()
	living_gate.swap_unseen = false
	living_gate.expression = "ledger_signed_lobby_register and identity_living"
	living_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	living_gate.index = 0
	kit.put(hall, living_gate, "LivingMainGate", Vector3(10.0, 0.0, 4.0))
	var lv_lock := kit.put(living_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(lv_lock, "SealedLivingDoor", Vector3(0.32, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("5a4438", 0.6))
	var lv_open := kit.put(living_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(lv_open, "OpenLivingDoor", Vector3(0.28, 0.16, 1.5), Vector3(0.0, 0.08, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "registry_hall", Vector3(5.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 5.2))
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
