extends SceneTree
## Builds levels/sandbox_rules_w4/test_synergy_p07_s05/test_synergy_p07_s05.tscn — P-07 × S-05 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w4/test_synergy_p07_s05/build_synergy_p07_s05_testbed.gd

const OUT := "res://levels/sandbox_rules_w4/test_synergy_p07_s05/test_synergy_p07_s05.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w4/test_synergy_p07_s05/SynergyP07S05TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Zone := preload("res://world/thermodynamics/SupercooledZone3D.gd")
const Transit := preload("res://world/topology/LiminalTransitZone3D.gd")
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
	scene.name = "SynergyP07S05Testbed"
	scene.template_id = "synergy_p07_s05_testbed"
	scene.room_label = "Synergy P-07 x S-05 Frozen Liminal Escape"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0b1117")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("304454")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("c8d0d6", 0.85)
	var hall_floor := Kit.finish("344654", 0.58, true)
	var escape_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("707a82", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("frozen_hall", 0.0, 0.0, 10.0, 8.0, hall_floor, ceil_mat)
	kit.floor_room("south_liminal", 0.5, 8.0, 4.5, 11.0, escape_floor, ceil_mat)

	kit.wall("N_Hall", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Hall", Vector2(10, 0), Vector2(10, 8), plaster)
	kit.wall("S_Hall", Vector2(0, 8), Vector2(10, 8), plaster, [[2.5, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Esc", Vector2(0.5, 8), Vector2(0.5, 11), plaster)
	kit.wall("E_Esc", Vector2(4.5, 8), Vector2(4.5, 11), plaster)
	kit.wall("S_Esc", Vector2(0.5, 11), Vector2(4.5, 11), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("8fd8ff", 1.6, 11.0), "HallLight", Vector3(5.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "EscapeLight", Vector3(2.5, 2.6, 9.5))

	var rooms := kit.group("Rooms")
	var hall := kit.group("FrozenLiminalHall", rooms)

	# P-07 SupercooledZone3D covering the main hall
	var zone := Zone.new()
	zone.zone_id = "frozen_hall"
	zone.box_size = Vector3(8.5, 3.2, 5.2)
	zone.box_offset = Vector3(0.0, 1.6, 0.0)
	zone.safe_speed_limit = 1.45
	zone.breath_capacity = 12.0
	zone.nucleate_point_offset = Vector3(-4.0, 0.9, 2.8)
	kit.put(hall, zone, "FrozenHallZone", Vector3(5.0, 0.0, 2.8))

	# Main Exit: seals with ice when frozen_hall flash-freezes
	var main_exit := FactSw.new()
	main_exit.swap_unseen = false
	main_exit.expression = "not supercooled_frozen_frozen_hall"
	main_exit.variant_names = PackedStringArray(["IceSealed", "Open"])
	main_exit.index = 1
	kit.put(hall, main_exit, "FrozenHallExit", Vector3(9.65, 0.0, 4.0))
	var me_ice := kit.put(main_exit, Node3D.new(), "IceSealed") as Node3D
	kit.solid_box(me_ice, "IceWall", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("a8e6ff", 0.25))
	var _me_open := kit.put(main_exit, Node3D.new(), "Open") as Node3D

	# S-05 Revolving Door adjacent to hall -> dwell 2.8s shifts to unfrozen layer 1
	var revolver := Transit.new()
	revolver.transit_id = "ice_revolver"
	revolver.mode = Transit.TransitMode.REVOLVING_DOOR
	revolver.zone_radius = 1.6
	revolver.dwell_thresholds = PackedFloat32Array([2.5, 5.5])
	revolver.layer_count = 3
	kit.put(hall, revolver, "IceRevolvingDoor", Vector3(2.5, 0.0, 6.2))
	kit.mesh_box(revolver, "BrassTriggerMat", Vector3(2.9, 0.03, 2.9), Vector3(0.0, 0.015, 0.0), Kit.flat("e0b248", 0.55), false)
	kit.mesh_box(revolver, "LeftBrassPillar", Vector3(0.16, 2.4, 0.16), Vector3(-1.40, 1.2, 0.0), Kit.finish("8a622a", 0.4), false)
	kit.mesh_box(revolver, "RightBrassPillar", Vector3(0.16, 2.4, 0.16), Vector3(1.40, 1.2, 0.0), Kit.finish("8a622a", 0.4), false)
	kit.enamel_sign(hall, "RevolvingSign", "REVOLVING TRANSIT · DWELL 2.5s TO UNLOCK ESCAPE", Vector3(2.5, 2.68, 7.86), PI, Vector2(3.35, 0.24), "3b2814", "ffe49a")

	# Unfrozen Liminal Escape Gate: centered on S_Hall opening (x=2.5, z=8.0)
	var esc_gate := FactSw.new()
	esc_gate.swap_unseen = false
	esc_gate.expression = "transit_layer_ice_revolver == 1"
	esc_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	esc_gate.index = 0
	kit.put(hall, esc_gate, "LiminalEscapeGate", Vector3(2.5, 0.0, 7.95))
	var eg_lock := kit.put(esc_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedLiminal", Vector3(1.64, 2.34, 0.28), Vector3(0.0, 1.17, 0.0), Kit.finish("4a4854", 0.6))
	var eg_open := kit.put(esc_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenLiminal", Vector3(1.5, 0.16, 0.26), Vector3(0.0, 0.08, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "frozen_liminal", Vector3(6.0, 0.0, 6.5))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 6.2))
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
