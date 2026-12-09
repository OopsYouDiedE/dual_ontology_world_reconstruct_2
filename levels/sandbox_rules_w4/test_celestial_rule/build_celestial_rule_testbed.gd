extends SceneTree
## Builds levels/sandbox_rules_w4/test_celestial_rule/test_celestial_rule.tscn — T-03 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w4/test_celestial_rule/build_celestial_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w4/test_celestial_rule/test_celestial_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w4/test_celestial_rule/CelestialRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Armillary := preload("res://world/temporal/CelestialArmillary3D.gd")
const Chest := preload("res://world/temporal/StarLockedChest3D.gd")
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
	scene.name = "CelestialRuleTestbed"
	scene.template_id = "celestial_rule_testbed"
	scene.room_label = "T-03 Celestial Tide Crypt"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0a0c16")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("2e3552")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("c8cbd6", 0.85)
	var obs_floor := Kit.finish("3d3c4f", 0.72, true)
	var crypt_floor := Kit.finish("2c3242", 0.65, true)
	var ceil_mat := Kit.finish("6c7082", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("observatory", 0.0, 0.0, 6.0, 8.0, obs_floor, ceil_mat)
	kit.floor_room("crypt", 6.0, 0.0, 14.0, 8.0, crypt_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(14, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(14, 8), plaster)
	kit.wall("W_Obs", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Crypt", Vector2(6, 0), Vector2(6, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Crypt", Vector2(14, 0), Vector2(14, 8), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("b8c4ff", 1.6, 10.0), "ObsLight", Vector3(3.0, 2.7, 4.0))
	kit.put(shell, _omni("7d8ce0", 1.5, 11.0), "CryptLight", Vector3(10.0, 2.7, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("ObservatoryCrypt", rooms)

	var shaft := Marker3D.new()
	kit.put(hall, shaft, "EscapeShaftMarker", Vector3(1.5, 0.0, 4.0))

	var arm := Armillary.new()
	arm.armillary_id = "crypt_sky"
	arm.alignment_window = 180.0
	arm.closed_cycle = 60.0
	arm.warning_threshold = 45.0
	arm.start_aligned = false
	arm.crypt_bounds = Vector3(7.6, 3.2, 7.6)
	arm.crypt_offset = Vector3(7.0, 1.6, 0.0)
	kit.put(hall, arm, "CryptArmillary", Vector3(3.0, 0.0, 4.0))
	arm.escape_shaft_marker = arm.get_path_to(shaft)

	var chest := Chest.new()
	chest.chest_id = "star_coffer"
	chest.armillary_id = "crypt_sky"
	chest.pry_penalty_seconds = 30.0
	kit.put(hall, chest, "StarLockedCoffer", Vector3(10.0, 0.0, 4.0))

	var stairs := FactSw.new()
	stairs.swap_unseen = false
	stairs.expression = "stars_aligned_crypt_sky"
	stairs.variant_names = PackedStringArray(["Submerged", "StairsOpen"])
	stairs.index = 0
	kit.put(hall, stairs, "TidalStairsDoor", Vector3(5.85, 0.0, 4.0))
	var st_sub := kit.put(stairs, Node3D.new(), "Submerged") as Node3D
	kit.solid_box(st_sub, "SubmergedRock", Vector3(0.34, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("3b445e", 0.65))
	var st_open := kit.put(stairs, Node3D.new(), "StairsOpen") as Node3D
	kit.solid_box(st_open, "OpenStairs", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("f0d478", 0.5))

	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "star_chest_opened_star_coffer"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 0
	kit.put(hall, exit_gate, "ObservatoryExitGate", Vector3(0.35, 0.0, 4.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.mesh_box(eg_lock, "SealPlaqueLocked", Vector3(0.08, 0.42, 0.90), Vector3(-0.22, 1.85, 0.0), Kit.finish("4a445c", 0.6), false)
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.mesh_box(eg_open, "SealPlaqueUnlocked", Vector3(0.08, 0.42, 0.90), Vector3(-0.22, 1.85, 0.0), Kit.flat("48a878", 1.2), false)

	kit.rule_probe(hall, "observatory", Vector3(3.0, 0.0, 6.4))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 5.5))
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
