extends SceneTree
## Builds levels/sandbox_rules_w5/test_essence_rule/test_essence_rule.tscn — E-02 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w5/test_essence_rule/build_essence_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w5/test_essence_rule/test_essence_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w5/test_essence_rule/EssenceRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Altar := preload("res://world/essence/ArcaneAltar3D.gd")
const Tea := preload("res://world/essence/TeaSmokeStation3D.gd")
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
	scene.name = "EssenceRuleTestbed"
	scene.template_id = "essence_rule_testbed"
	scene.room_label = "E-02 Essence Assimilation Sanctum"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0d0b14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("362e48")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cdc9d4", 0.85)
	var hall_floor := Kit.finish("3a3545", 0.7, true)
	var mortal_floor := Kit.finish("426652", 0.78)
	var ascend_floor := Kit.finish("5c4a78", 0.6)
	var ceil_mat := Kit.finish("706c7a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("sanctum", 0.0, 0.0, 10.0, 8.0, hall_floor, ceil_mat)
	kit.floor_room("mortal_exit", 10.0, 0.5, 13.5, 3.5, mortal_floor, ceil_mat)
	kit.floor_room("ascension_exit", 10.0, 4.5, 13.5, 7.5, ascend_floor, ceil_mat)

	kit.wall("N_Sanctum", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Sanctum", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Sanctum", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Sanctum", Vector2(10, 0), Vector2(10, 8), plaster, [
		[2.0, opening, 0.0, DOOR_H + 0.05],
		[6.0, opening, 0.0, DOOR_H + 0.05],
	])
	kit.wall("N_Mortal", Vector2(10, 0.5), Vector2(13.5, 0.5), plaster)
	kit.wall("S_Mortal", Vector2(10, 3.5), Vector2(13.5, 3.5), plaster)
	kit.wall("E_Mortal", Vector2(13.5, 0.5), Vector2(13.5, 3.5), plaster)
	kit.wall("N_Ascend", Vector2(10, 4.5), Vector2(13.5, 4.5), plaster)
	kit.wall("S_Ascend", Vector2(10, 7.5), Vector2(13.5, 7.5), plaster)
	kit.wall("E_Ascend", Vector2(13.5, 4.5), Vector2(13.5, 7.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("cbb8f2", 1.6, 11.0), "SanctumLight", Vector3(5.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "MortalLight", Vector3(11.75, 2.6, 2.0))
	kit.put(shell, _omni("e0d4ff", 1.7, 6.0), "AscendLight", Vector3(11.75, 2.6, 6.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("EssenceSanctum", rooms)

	var altar := Altar.new()
	altar.altar_id = "winter_altar"
	altar.aspect_kind = Altar.AspectKind.WINTER
	altar.strain_per_invoke = 0.55
	altar.warning_window = 10.0
	kit.put(hall, altar, "WinterArcaneAltar", Vector3(5.0, 0.0, 4.0))

	var tea := Tea.new()
	tea.station_id = "hearth_tea_01"
	tea.soothe_amount = 0.55
	kit.put(hall, tea, "HearthTeaStation", Vector3(2.2, 0.0, 2.0))

	# Branch A: Mortal Exit Gate (open while human_privilege_intact == true)
	var mortal_gate := FactSw.new()
	mortal_gate.swap_unseen = false
	mortal_gate.expression = "human_privilege_intact"
	mortal_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	mortal_gate.index = 1
	kit.put(hall, mortal_gate, "MortalExitGate", Vector3(9.65, 0.0, 2.0))
	var mg_l := kit.put(mortal_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(mg_l, "MortalSealed", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("4a4254", 0.6))
	var mg_o := kit.put(mortal_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(mg_o, "MortalOpen", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("48a878", 0.5))

	# Branch B: Stage 3 Non-Human Ascension Gate (open when essence_ascended == true)
	var ascend_gate := FactSw.new()
	ascend_gate.swap_unseen = false
	ascend_gate.expression = "essence_ascended"
	ascend_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	ascend_gate.index = 0
	kit.put(hall, ascend_gate, "AscensionGate", Vector3(9.65, 0.0, 6.0))
	var ag_l := kit.put(ascend_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(ag_l, "AscendSealed", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("3a3048", 0.6))
	var ag_o := kit.put(ascend_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(ag_o, "AscendOpen", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("e0d4ff", 0.4))

	kit.rule_probe(hall, "essence_sanctum", Vector3(2.5, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.2, 0.0, 4.0), -PI * 0.5)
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
