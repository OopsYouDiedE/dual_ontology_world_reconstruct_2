extends SceneTree
## Builds levels/sandbox_rules_w4/test_supercooled_rule/test_supercooled_rule.tscn — P-07 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w4/test_supercooled_rule/build_supercooled_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w4/test_supercooled_rule/test_supercooled_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w4/test_supercooled_rule/SupercooledRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Zone := preload("res://world/thermodynamics/SupercooledZone3D.gd")
const Fragile := preload("res://world/thermodynamics/FragileTriggerProp3D.gd")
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
	scene.name = "SupercooledRuleTestbed"
	scene.template_id = "supercooled_rule_testbed"
	scene.room_label = "P-07 Supercooled Ice Cellar"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0a1016")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("2d4252")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("c8d0d6", 0.85)
	var vest_floor := Kit.finish("4f4940", 0.72, true)
	var ice_floor := Kit.finish("344654", 0.55, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("6f7a82", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("vestibule", 0.0, 0.0, 4.0, 8.0, vest_floor, ceil_mat)
	kit.floor_room("ice_cellar", 4.0, 0.0, 12.0, 8.0, ice_floor, ceil_mat)
	kit.floor_room("east_exit", 12.0, 2.0, 15.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(12, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(12, 8), plaster)
	kit.wall("W_Vest", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Vest", Vector2(4, 0), Vector2(4, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Cellar", Vector2(12, 0), Vector2(12, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(12, 2), Vector2(15, 2), plaster)
	kit.wall("S_Exit", Vector2(12, 6), Vector2(15, 6), plaster)
	kit.wall("E_Exit", Vector2(15, 2), Vector2(15, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6bd", 1.6, 10.0), "VestLight", Vector3(2.0, 2.7, 4.0))
	kit.put(shell, _omni("8fd8ff", 1.6, 11.0), "CellarLight", Vector3(8.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(13.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("IceCellar", rooms)

	var zone := Zone.new()
	zone.zone_id = "ice_cellar"
	zone.box_size = Vector3(7.6, 3.2, 7.6)
	zone.box_offset = Vector3(0.0, 1.6, 0.0)
	zone.safe_speed_limit = 1.45
	zone.breath_capacity = 12.0
	zone.nucleate_point_offset = Vector3(-4.5, 0.9, 0.0)
	kit.put(hall, zone, "IceCellarZone", Vector3(8.0, 0.0, 4.0))

	var needle := Fragile.new()
	needle.zone_id = "ice_cellar"
	needle.prop_id = "silver_needle"
	needle.bump_radius = 1.1
	kit.put(hall, needle, "SilverNeedleProp", Vector3(7.5, 0.0, 2.5))

	# Toxic pool freezes into SolidIceBridge when supercooled_frozen_ice_cellar == true
	var bridge := FactSw.new()
	bridge.swap_unseen = false
	bridge.expression = "supercooled_frozen_ice_cellar"
	bridge.variant_names = PackedStringArray(["LiquidHazard", "SolidIceBridge"])
	bridge.index = 0
	kit.put(hall, bridge, "ToxicPoolBridge", Vector3(9.5, 0.0, 5.5))
	var b_liq := kit.put(bridge, Node3D.new(), "LiquidHazard") as Node3D
	kit.solid_box(b_liq, "ToxicPool", Vector3(3.2, 0.08, 1.6), Vector3(0.0, 0.04, 0.0), Kit.finish("2b5e4a", 0.3))
	var b_ice := kit.put(bridge, Node3D.new(), "SolidIceBridge") as Node3D
	kit.solid_box(b_ice, "IceBridge", Vector3(3.2, 0.14, 1.6), Vector3(0.0, 0.07, 0.0), Kit.finish("a8e6ff", 0.2))

	kit.rule_probe(hall, "ice_cellar", Vector3(2.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 4.0), -PI * 0.5)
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
