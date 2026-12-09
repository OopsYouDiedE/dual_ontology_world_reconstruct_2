extends SceneTree
## Builds levels/sandbox_rules/test_synergy_i03_s02/test_synergy_i03_s02.tscn — I-03 × S-02 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules/test_synergy_i03_s02/build_synergy_i03_s02_testbed.gd

const OUT := "res://levels/sandbox_rules/test_synergy_i03_s02/test_synergy_i03_s02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules/test_synergy_i03_s02/SynergyI03S02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")
const MapBoard := preload("res://world/cognition/AnnotatedMapBoard3D.gd")
const WaxPlayer := preload("res://world/cognition/WaxCylinderPlayer3D.gd")
const MisSign := preload("res://world/cognition/MisleadingSign3D.gd")

const DOOR_W := 1.2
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
	scene.name = "SynergyI03S02Testbed"
	scene.template_id = "synergy_i03_s02_testbed"
	scene.room_label = "Synergy I-03 x S-02 Media & Quantum Anchor"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c0e14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("363c4a")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc5b6", 0.85)
	var floor_mat := Kit.finish("594434", 0.68, true)
	var exit_floor := Kit.finish("4b6b52", 0.82)
	var ceil_mat := Kit.finish("7d776e", 0.95)
	var opening := DOOR_W + 0.1

	# Hall (0..10, 0..9) + North Quantum Exit (3.5..6.5, -3..0) + South Safe Stairs (3.5..6.5, 9..11.5)
	kit.floor_room("hall", 0.0, 0.0, 10.0, 9.0, floor_mat, ceil_mat)
	kit.floor_room("north_street", 3.5, -3.0, 6.5, 0.0, exit_floor, ceil_mat)
	kit.floor_room("south_stairs", 3.5, 9.0, 6.5, 11.5, exit_floor, ceil_mat)

	kit.wall("N_Hall", Vector2(0, 0), Vector2(10, 0), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Hall", Vector2(0, 9), Vector2(10, 9), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 9), plaster)
	kit.wall("E_Hall", Vector2(10, 0), Vector2(10, 9), plaster)
	kit.wall("N_NorthSt", Vector2(3.5, -3.0), Vector2(6.5, -3.0), plaster)
	kit.wall("W_NorthSt", Vector2(3.5, -3.0), Vector2(3.5, 0.0), plaster)
	kit.wall("E_NorthSt", Vector2(6.5, -3.0), Vector2(6.5, 0.0), plaster)
	kit.wall("S_SouthSt", Vector2(3.5, 11.5), Vector2(6.5, 11.5), plaster)
	kit.wall("W_SouthSt", Vector2(3.5, 9.0), Vector2(3.5, 11.5), plaster)
	kit.wall("E_SouthSt", Vector2(6.5, 9.0), Vector2(6.5, 11.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6c2", 1.6, 12.0), "HallLight", Vector3(5.0, 2.8, 4.5))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "NorthLight", Vector3(5.0, 2.6, -1.5))

	var rooms := kit.group("Rooms")
	var hall := kit.group("Hall", rooms)
	var north_grp := kit.group("NorthStreet", rooms)

	# ── S-02 North Quantum Exit + Safe exits so QuantumConnectivity passes with 0 warnings ──
	var north_sec: Dictionary = kit.sector(hall, "north_exit", Vector3(5.0, 0.0, 0.0), PackedStringArray(["Wall", "Door"]), {
		"yaw": 0.0, "drift": 2.5, "closed": 1.5,
		"sample_size": Vector3(DOOR_W, DOOR_H, 0.22),
		"sample_offset": Vector3(0.0, DOOR_H * 0.5, 0.12),
		"clearance_size": Vector3(DOOR_W + 0.1, DOOR_H, 0.5),
		"clearance_offset": Vector3(0.0, DOOR_H * 0.5, 0.0),
		"nudge": Vector3(0.0, 0.0, 0.02), "twist": 1.0,
	})
	kit.plaster_fill(north_sec.Wall, DOOR_W, DOOR_H, plaster)
	kit.door_frame(north_sec.Door, DOOR_W, DOOR_H, 75.0)
	kit.portal(north_sec.Door, "north_quantum_door", Vector3.ZERO, 0.0, "hall", "north_street", {"opening": Vector2(DOOR_W, DOOR_H)})
	kit.quantum(north_sec.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 2.5, "zone": "hall"})

	kit.portal(hall, "south_safe_stairs", Vector3(5.0, 0.0, 9.0), PI, "hall", "south_stairs", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})
	kit.portal(north_grp, "north_safe_exit", Vector3(5.0, 0.0, -3.0), 0.0, "north_street", "city_road", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})

	# Non-anchoring ceiling glow so looking at north_exit registers S-02 gaze
	kit.switch_lamp(hall, "hall_glow", Vector3(5.0, 2.85, 3.0), ["走廊灯", "Hall light"], {
		"switchable": false, "hold": 0.0, "glow": 7.5, "energy": 0.6, "range": 8.0, "color": "ffe6bd", "shadow": false, "bulb": 0.06,
	})

	# ── Left Switch = TRUE Anchor (wired to north_exit); Right Switch = DECOY ──
	var left_lamp: Node3D = kit.switch_lamp(hall, "real_anchor_lamp", Vector3(0.24, 2.0, 3.2), ["左侧电闸", "Left switch"], {
		"lit": false, "hold": 0.0, "glow": 3.5, "energy": 1.5, "range": 4.5, "color": "7ce0ff",
		"bulb": 0.06, "shade": Vector3(0.16, 0.10, 0.16), "shade_y": 0.06,
	})
	(left_lamp.get_node("Switch") as Node3D).position = Vector3(0.05, -0.85, 0.0)
	kit.mesh_box(left_lamp, "SwitchBox", Vector3(0.14, 0.34, 0.24), Vector3(-0.08, -0.85, 0.0), Kit.finish("323b45", 0.5))
	kit.mesh_box(left_lamp, "SwitchLever", Vector3(0.12, 0.05, 0.12), Vector3(0.03, -0.85, 0.0), Kit.flat("e8c468", 0.9), false)
	kit.anchor(hall, "real_north_hold", Vector3(0.20, 2.35, 2.4), Anchor.Mode.LIGHT_CIRCUIT, [north_sec.sector], {"lamp": left_lamp})

	var right_lamp: Node3D = kit.switch_lamp(hall, "decoy_lamp", Vector3(9.76, 2.0, 3.2), ["右侧电闸", "Right switch"], {
		"lit": false, "hold": 0.0, "glow": 3.5, "energy": 1.5, "range": 4.5, "color": "ff9e7c",
		"bulb": 0.06, "shade": Vector3(0.16, 0.10, 0.16), "shade_y": 0.06,
	})
	(right_lamp.get_node("Switch") as Node3D).position = Vector3(-0.05, -0.85, 0.0)
	kit.mesh_box(right_lamp, "SwitchBox", Vector3(0.14, 0.34, 0.24), Vector3(0.08, -0.85, 0.0), Kit.finish("323b45", 0.5))
	kit.mesh_box(right_lamp, "SwitchLever", Vector3(0.12, 0.05, 0.12), Vector3(-0.03, -0.85, 0.0), Kit.flat("e8c468", 0.9), false)

	# ── I-03 AnnotatedMapBoard3D + WaxCylinderPlayer3D + Two MisleadingSign3D plaques ──
	var map_b := MapBoard.new()
	map_b.map_id = "circuit_map"
	map_b.printed_label = "PRINTED: RIGHT SWITCH = ANCHOR"
	map_b.pencil_truth_label = "CREASE: LEFT SWITCH = TRUE ANCHOR"
	kit.put(hall, map_b, "CircuitMapBoard", Vector3(2.4, 1.55, 8.74), PI)
	kit.mesh_box(map_b, "MapBacking", Vector3(2.25, 0.98, 0.06), Vector3.ZERO, Kit.finish("c9bfa6", 0.9))

	kit.furniture(hall, "WaxDesk", "pedestal_desk", Vector3(7.7, 0.0, 8.2), PI, {"width": 2.0, "depth": 0.65, "height": 0.78})
	var wax := WaxPlayer.new()
	wax.cylinder_id = "tech_tape"
	wax.safe_replay_limit = 3
	kit.put(hall, wax, "TechWaxPlayer", Vector3(8.15, 0.80, 8.2), PI)
	kit.mesh_box(wax, "PhonoBox", Vector3(0.42, 0.20, 0.32), Vector3(0.0, 0.10, 0.0), Kit.finish("5c3d24", 0.65, true))
	kit.mesh_box(wax, "DampCloth", Vector3(0.20, 0.04, 0.18), Vector3(0.95, 0.02, 0.0), Kit.flat("8cc8e8", 0.6), false)

	var left_sign := MisSign.new()
	left_sign.sign_id = "left_switch_sign"
	left_sign.pollution_expression = "wax_polluted_tech_tape"
	left_sign.clean_text = "LEFT CIRCUIT SWITCH"
	left_sign.polluted_text = "LEFT: DECOY (DO NOT USE)"
	left_sign.swap_unseen = true
	kit.put(hall, left_sign, "LeftSwitchSign", Vector3(0.14, 2.55, 3.2), PI * 0.5)

	var right_sign := MisSign.new()
	right_sign.sign_id = "right_switch_sign"
	right_sign.pollution_expression = "wax_polluted_tech_tape"
	right_sign.clean_text = "RIGHT CIRCUIT SWITCH"
	right_sign.polluted_text = "RIGHT: TRUE ANCHOR"
	right_sign.swap_unseen = true
	kit.put(hall, right_sign, "RightSwitchSign", Vector3(9.86, 2.55, 3.2), -PI * 0.5)

	# Rule probe (dual rules: S-02 + I-03)
	kit.rule_probe(hall, "hall", Vector3(5.0, 0.0, 4.5))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 5.5))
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
