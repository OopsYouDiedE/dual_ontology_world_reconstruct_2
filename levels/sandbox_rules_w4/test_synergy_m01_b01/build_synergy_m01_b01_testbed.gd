extends SceneTree
## Builds levels/sandbox_rules_w4/test_synergy_m01_b01/test_synergy_m01_b01.tscn — M-01 × B-01 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w4/test_synergy_m01_b01/build_synergy_m01_b01_testbed.gd

const OUT := "res://levels/sandbox_rules_w4/test_synergy_m01_b01/test_synergy_m01_b01.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w4/test_synergy_m01_b01/SynergyM01B01TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Corridor := preload("res://world/matter/HilbertCorridor3D.gd")
const Slot := preload("res://world/matter/DoorplateSlot3D.gd")
const Scale := preload("res://world/balance/BrassBalanceScale3D.gd")
const Beacon := preload("res://world/balance/LiquidationBeacon3D.gd")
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
	scene.name = "SynergyM01B01Testbed"
	scene.template_id = "synergy_m01_b01_testbed"
	scene.room_label = "Synergy M-01 x B-01 Hilbert Balance"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("110d0a")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("42362a")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc7bc", 0.85)
	var room1_floor := Kit.finish("3e3248", 0.72, true)
	var corr_floor := Kit.finish("544338", 0.72, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("756f6a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("secret_room_1", 0.0, 0.5, 4.0, 5.5, room1_floor, ceil_mat)
	kit.floor_room("corridor", 4.0, 0.0, 12.0, 6.0, corr_floor, ceil_mat)
	kit.floor_room("east_exit", 12.0, 1.5, 15.0, 4.5, exit_floor, ceil_mat)

	kit.wall("N_Room1", Vector2(0, 0.5), Vector2(4, 0.5), plaster)
	kit.wall("S_Room1", Vector2(0, 5.5), Vector2(4, 5.5), plaster)
	kit.wall("W_Room1", Vector2(0, 0.5), Vector2(0, 5.5), plaster)
	kit.wall("Mid_Room1", Vector2(4, 0), Vector2(4, 6), plaster, [[3.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Corr", Vector2(4, 0), Vector2(12, 0), plaster)
	kit.wall("S_Corr", Vector2(4, 6), Vector2(12, 6), plaster)
	kit.wall("E_Corr", Vector2(12, 0), Vector2(12, 6), plaster, [[3.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(12, 1.5), Vector2(15, 1.5), plaster)
	kit.wall("S_Exit", Vector2(12, 4.5), Vector2(15, 4.5), plaster)
	kit.wall("E_Exit", Vector2(15, 1.5), Vector2(15, 4.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("c296f0", 1.5, 7.0), "Room1Light", Vector3(2.0, 2.6, 3.0))
	kit.put(shell, _omni("ffe6bd", 1.7, 11.0), "CorrLight", Vector3(8.0, 2.7, 3.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(13.5, 2.6, 3.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("DormBalance", rooms)

	# M-01 HilbertCorridor3D: 1 shift emits debt_m01 = 4, matching B-01 debt_limit = 4!
	var corr := Corridor.new()
	corr.corridor_id = "dorm_b01"
	corr.max_shift = 2
	corr.debt_per_shift = 4
	corr.secret_room_bounds = Vector3(3.6, 3.2, 4.6)
	corr.secret_room_offset = Vector3(-2.5, 1.6, -1.6)
	kit.put(hall, corr, "DormB01Corridor", Vector3(4.5, 0.0, 4.6))

	for i in range(3):
		var sl := Slot.new()
		sl.corridor_id = "dorm_b01"
		sl.base_number = i + 1
		kit.put(hall, sl, "Doorplate_%d" % (i + 1), Vector3(5.5 + float(i) * 2.5, 0.0, 0.15))

	# B-01 BrassBalanceScale3D + LiquidationBeacon3D
	var scale := Scale.new()
	scale.scale_id = "dorm_scale"
	scale.debt_limit = 4
	scale.initial_debt = 0
	kit.put(hall, scale, "DormBalanceScale", Vector3(8.0, 0.0, 5.2))

	var beacon := Beacon.new()
	kit.put(hall, beacon, "DormLiquidationBeacon", Vector3(11.2, 2.4, 3.0))

	# Secret Room 1 Door
	var r1_door := FactSw.new()
	r1_door.swap_unseen = false
	r1_door.expression = "hilbert_room1_open_dorm_b01"
	r1_door.variant_names = PackedStringArray(["Wall", "OpenDoor"])
	r1_door.index = 0
	kit.put(hall, r1_door, "SecretRoom1Door", Vector3(3.85, 0.0, 3.0))
	var d_wall := kit.put(r1_door, Node3D.new(), "Wall") as Node3D
	kit.solid_box(d_wall, "SolidWall", Vector3(0.32, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("5c4a3e", 0.6))
	var d_open := kit.put(r1_door, Node3D.new(), "OpenDoor") as Node3D
	kit.solid_box(d_open, "OpenSill", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("b07ee8", 0.5))

	# Dorm Exit Gate: locked while balance_liquidation is active
	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "not balance_liquidation"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 1
	kit.put(hall, exit_gate, "DormExitGate", Vector3(11.65, 0.0, 3.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExit", Vector3(0.25, 2.1, 1.3), Vector3(0.0, 1.05, 0.0), Kit.finish("6e2e2e", 0.6))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExit", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "dorm_b01", Vector3(8.0, 0.0, 3.8))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(6.0, 0.0, 3.0))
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
