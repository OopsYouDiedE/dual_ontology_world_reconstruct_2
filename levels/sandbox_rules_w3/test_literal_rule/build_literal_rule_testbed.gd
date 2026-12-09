extends SceneTree
## Builds levels/sandbox_rules_w3/test_literal_rule/test_literal_rule.tscn — C-03 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_literal_rule/build_literal_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_literal_rule/test_literal_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_literal_rule/LiteralRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Plaque := preload("res://world/transaction/LiteralPlaque3D.gd")
const Cart := preload("res://world/transaction/LuggageCart3D.gd")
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
	scene.name = "LiteralRuleTestbed"
	scene.template_id = "literal_rule_testbed"
	scene.room_label = "C-03 Literal Plaque & Luggage Cart"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("100f0c")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("423c32")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc9bc", 0.85)
	var entry_floor := Kit.finish("54493c", 0.72, true)
	var hall_floor := Kit.finish("3d3a34", 0.65, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("76736c", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("entry", 0.0, 0.0, 4.0, 8.0, entry_floor, ceil_mat)
	kit.floor_room("grand_hall", 4.0, 0.0, 12.0, 8.0, hall_floor, ceil_mat)
	kit.floor_room("east_exit", 12.0, 2.0, 15.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(12, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(12, 8), plaster)
	kit.wall("W_Entry", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Entry", Vector2(4, 0), Vector2(4, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Hall", Vector2(12, 0), Vector2(12, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(12, 2), Vector2(15, 2), plaster)
	kit.wall("S_Exit", Vector2(12, 6), Vector2(15, 6), plaster)
	kit.wall("E_Exit", Vector2(15, 2), Vector2(15, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6bd", 1.7, 10.0), "EntryLight", Vector3(2.0, 2.7, 4.0))
	kit.put(shell, _omni("f0cf88", 1.6, 11.0), "HallLight", Vector3(8.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(13.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("GrandHall", rooms)

	var eject := Marker3D.new()
	kit.put(hall, eject, "EjectMarker", Vector3(1.6, 0.0, 4.0))

	var cart := Cart.new()
	cart.cart_id = "hall_cart_01"
	cart.max_speed = 4.2
	kit.put(hall, cart, "HallLuggageCart", Vector3(2.6, 0.0, 4.0))

	var plaque := Plaque.new()
	plaque.plaque_id = "grand_hall"
	plaque.clause_type = Plaque.ClauseType.NO_FEET_ON_FLOOR
	plaque.zone_size = Vector3(7.6, 3.2, 7.6)
	plaque.zone_offset = Vector3(0.0, 1.6, 0.0)
	plaque.grace_seconds = 0.35
	plaque.plaque_text_zh = "午夜后严禁双足踏入大厅"
	plaque.plaque_text_en = "NO TWO FEET ON HALL FLOOR"
	plaque.violation_debt = 2
	kit.put(hall, plaque, "GrandHallPlaque", Vector3(8.0, 0.0, 4.0))
	plaque.eject_marker = plaque.get_path_to(eject)

	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "plaque_loophole_ok_grand_hall and not plaque_violated_grand_hall"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 0
	kit.put(hall, exit_gate, "HallExitGate", Vector3(12.0, 0.0, 4.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExit", Vector3(0.32, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("5c4838", 0.6))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExit", Vector3(0.25, 0.25, 1.3), Vector3(0.0, 0.125, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "grand_hall", Vector3(2.0, 0.0, 6.2))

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
