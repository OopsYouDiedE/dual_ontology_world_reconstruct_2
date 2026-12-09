extends SceneTree
## Builds levels/sandbox_rules_w3/test_telegraph_rule/test_telegraph_rule.tscn — I-02 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_telegraph_rule/build_telegraph_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_telegraph_rule/test_telegraph_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_telegraph_rule/TelegraphRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Telegraph := preload("res://world/cognition/TelegraphDesk3D.gd")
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
	scene.name = "TelegraphRuleTestbed"
	scene.template_id = "telegraph_rule_testbed"
	scene.room_label = "I-02 Untranslatable Telegraph Office"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0f0d0a")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("3f372c")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc7bc", 0.85)
	var office_floor := Kit.finish("4f4539", 0.72, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("74706a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("office", 0.0, 0.0, 10.0, 8.0, office_floor, ceil_mat)
	kit.floor_room("east_exit", 10.0, 2.0, 13.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_Office", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Office", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Office", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Office", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(10, 2), Vector2(13, 2), plaster)
	kit.wall("S_Exit", Vector2(10, 6), Vector2(13, 6), plaster)
	kit.wall("E_Exit", Vector2(13, 2), Vector2(13, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6bd", 1.7, 11.0), "OfficeLight", Vector3(5.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(11.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("TelegraphOffice", rooms)

	# 1. Safe exchange desk -> opens SluiceGate
	var safe_desk := Telegraph.new()
	safe_desk.desk_id = "safe_exchange"
	safe_desk.zone_id = "east_wing"
	safe_desk.exchange_hijacked = false
	safe_desk.raw_syllables = PackedStringArray(["KHA", "RUL", "ZIN"])
	safe_desk.paraphrase_decoys = PackedStringArray(["OPEN", "SLUICE", "NOW"])
	safe_desk.command_fact_key = "tg_cmd_sluice_open"
	safe_desk.overload_duration = 12.0
	kit.put(hall, safe_desk, "SafeTelegraphDesk", Vector3(3.0, 0.0, 2.2))

	# 2. Hijacked exchange desk -> emits blank dots on raw transmit; 2.5s abort window
	var bad_desk := Telegraph.new()
	bad_desk.desk_id = "hijacked_exchange"
	bad_desk.zone_id = "west_wing"
	bad_desk.exchange_hijacked = true
	bad_desk.raw_syllables = PackedStringArray(["VEX", "MOR", "KUL"])
	bad_desk.paraphrase_decoys = PackedStringArray(["VENT", "AIR", "NOW"])
	bad_desk.command_fact_key = "tg_cmd_backup_vent"
	bad_desk.abort_window_seconds = 2.5
	bad_desk.overload_duration = 12.0
	kit.put(hall, bad_desk, "HijackedTelegraphDesk", Vector3(7.0, 0.0, 2.2))

	# Consumers (fact_reader) for both command_fact_keys
	var sluice := FactSw.new()
	sluice.swap_unseen = false
	sluice.expression = "tg_cmd_sluice_open"
	sluice.variant_names = PackedStringArray(["Locked", "Unlocked"])
	sluice.index = 0
	kit.put(hall, sluice, "SluiceGate", Vector3(9.65, 0.0, 4.0))
	var s_lock := kit.put(sluice, Node3D.new(), "Locked") as Node3D
	kit.solid_box(s_lock, "ClosedSluice", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("5c4838", 0.6))
	var s_open := kit.put(sluice, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(s_open, "OpenSluice", Vector3(0.25, 0.25, 1.3), Vector3(0.0, 0.125, 0.0), Kit.finish("48a878", 0.5))

	var vent := FactSw.new()
	vent.swap_unseen = false
	vent.expression = "tg_cmd_backup_vent"
	vent.variant_names = PackedStringArray(["Closed", "Open"])
	vent.index = 0
	kit.put(hall, vent, "BackupVent", Vector3(7.0, 0.0, 0.4))
	var v_cl := kit.put(vent, Node3D.new(), "Closed") as Node3D
	kit.solid_box(v_cl, "VentClosed", Vector3(0.8, 0.8, 0.15), Vector3(0.0, 1.6, 0.0), Kit.finish("4a4844", 0.6))
	var v_op := kit.put(vent, Node3D.new(), "Open") as Node3D
	kit.solid_box(v_op, "VentOpen", Vector3(0.8, 0.2, 0.15), Vector3(0.0, 1.9, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "telegraph_office", Vector3(5.0, 0.0, 6.2))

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
