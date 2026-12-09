extends SceneTree
## Builds levels/sandbox_rules_w3/test_synergy_c02_s02/test_synergy_c02_s02.tscn — C-02 × S-02 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_synergy_c02_s02/build_synergy_c02_s02_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_synergy_c02_s02/test_synergy_c02_s02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_synergy_c02_s02/SynergyC02S02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")
const Wainscot := preload("res://world/transaction/WainscotChain3D.gd")
const Ward := preload("res://world/transaction/OminousWard3D.gd")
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
	scene.name = "SynergyC02S02Testbed"
	scene.template_id = "synergy_c02_s02_testbed"
	scene.room_label = "Synergy C-02 x S-02 Quantum Wainscot"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0e0c15")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("3a3346")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc7bc", 0.85)
	var tea_floor := Kit.finish("5c4f3d", 0.72, true)
	var ward_floor := Kit.finish("43374d", 0.72, true)
	var exit_floor := Kit.finish("4a6b52", 0.80)
	var ceil_mat := Kit.finish("75727a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("tea_room", 0.0, 0.0, 6.0, 8.0, tea_floor, ceil_mat)
	kit.floor_room("purple_sanctum", 6.0, 0.0, 13.0, 8.0, ward_floor, ceil_mat)
	kit.floor_room("east_exit", 13.0, 2.5, 16.0, 5.5, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(13, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(13, 8), plaster)
	kit.wall("W_Tea", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Partition", Vector2(6, 0), Vector2(6, 8), plaster, [
		[1.4, opening, 0.0, DOOR_H + 0.05],
	])
	kit.wall("E_Ward", Vector2(13, 0), Vector2(13, 8), plaster, [
		[4.0, opening, 0.0, DOOR_H + 0.05],
	])
	kit.wall("N_Exit", Vector2(13, 2.5), Vector2(16, 2.5), plaster)
	kit.wall("S_Exit", Vector2(13, 5.5), Vector2(16, 5.5), plaster)
	kit.wall("E_Exit", Vector2(16, 2.5), Vector2(16, 5.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffebc4", 1.7, 10.0), "TeaLight", Vector3(3.0, 2.7, 4.0))
	kit.put(shell, _omni("b880e8", 1.4, 10.0), "WardLight", Vector3(9.5, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(14.5, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("QuantumWainscotHall", rooms)

	# Safe exit for S-02 QuantumConnectivity
	kit.portal(hall, "east_safe_exit", Vector3(13.0, 0.0, 4.0), -PI * 0.5, "tea_room", "east_exit", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})

	# Non-anchoring glow so gaze hits gap_wall cleanly
	kit.switch_lamp(hall, "hall_glow", Vector3(4.5, 2.85, 2.2), ["廊灯", "Hall light"], {
		"switchable": false, "hold": 0.0, "glow": 7.5, "energy": 0.6, "range": 8.0, "color": "ffe6bd", "shadow": false, "bulb": 0.06,
	})

	# ── S-02 Quantum Gap Wall: Broken (0) <-> Intact (1) ──
	var gap_sec: Dictionary = kit.sector(hall, "gap_wall", Vector3(6.2, 0.0, 0.35), PackedStringArray(["Broken", "Intact"]), {
		"yaw": 0.0, "drift": 2.5, "closed": 1.5,
		"sample_size": Vector3(1.8, 1.0, 0.5),
		"sample_offset": Vector3(0.0, 0.9, 0.0),
		"nudge": Vector3.ZERO, "twist": 0.0,
	})
	kit.solid_box(gap_sec.Broken, "BrokenStub", Vector3(0.35, 0.16, 0.16), Vector3(-0.7, 0.95, 0.0), Kit.finish("783a3a", 0.7))
	kit.solid_box(gap_sec.Intact, "IntactRailBridge", Vector3(2.0, 0.18, 0.16), Vector3(0.0, 0.95, 0.0), Kit.finish("c8a052", 0.5))
	kit.quantum(gap_sec.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 2.5, "zone": "tea_room"})

	# Tea room SwitchLamp3D + QuantumAnchor3D targeting gap_wall
	var anchor_lamp: Node3D = kit.switch_lamp(hall, "gap_anchor_lamp", Vector3(0.24, 2.0, 2.6), ["墙裙锚定灯", "Wainscot anchor lamp"], {
		"lit": false, "hold": 0.0, "glow": 3.5, "energy": 1.5, "range": 4.5, "color": "7ce0ff",
		"bulb": 0.06, "shade": Vector3(0.16, 0.10, 0.16), "shade_y": 0.06,
	})
	(anchor_lamp.get_node("Switch") as Node3D).position = Vector3(0.05, -0.85, 0.0)
	kit.mesh_box(anchor_lamp, "SwitchBox", Vector3(0.14, 0.34, 0.24), Vector3(-0.08, -0.85, 0.0), Kit.finish("323b45", 0.5))
	kit.mesh_box(anchor_lamp, "SwitchLever", Vector3(0.12, 0.05, 0.12), Vector3(0.03, -0.85, 0.0), Kit.flat("e8c468", 0.9), false)
	kit.anchor(hall, "gap_wall_hold", Vector3(0.20, 2.35, 2.0), Anchor.Mode.LIGHT_CIRCUIT, [gap_sec.sector], {"lamp": anchor_lamp})
	kit.enamel_sign(hall, "WainscotAnchorSign", "WAINSCOT ANCHOR SWITCH", Vector3(0.14, 2.55, 2.6), PI * 0.5, Vector2(2.2, 0.24), "19384a", "a8e8ff")

	# ── C-02 WainscotChain3D (bridged via FactExpression: variant_gap_wall == 1) & OminousWard3D ──
	var evict := Marker3D.new()
	kit.put(hall, evict, "EvictMarker", Vector3(1.5, 0.0, 2.4))

	var chain := Wainscot.new()
	chain.chain_id = "sanctum_rail"
	chain.points = PackedVector3Array([
		Vector3(1.5, 0.0, 0.6),
		Vector3(5.2, 0.0, 0.6),
		Vector3(7.2, 0.0, 0.6),
		Vector3(11.8, 0.0, 0.6),
		Vector3(11.8, 0.0, 4.0),
	])
	chain.start_zone_radius = 1.4
	chain.reach_radius = 1.15
	chain.coyote_seconds = 0.45
	chain.start_is_auspicious = true
	chain.bridge_segment_index = 1
	chain.bridge_expression = "variant_gap_wall == 1"
	kit.put(hall, chain, "SanctumWainscotChain")

	var ward := Ward.new()
	ward.ward_id = "purple_sanctum"
	ward.box_size = Vector3(6.6, 3.2, 7.6)
	ward.box_offset = Vector3(0.0, 1.6, 0.0)
	ward.required_chain_id = "sanctum_rail"
	ward.penalty_grace = 0.6
	kit.put(hall, ward, "PurpleSanctumWard", Vector3(9.5, 0.0, 4.0))
	ward.evict_marker = ward.get_path_to(evict)

	var gate := FactSw.new()
	gate.expression = "ward_exempt_purple_sanctum"
	gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	gate.index = 0
	kit.put(hall, gate, "SanctumExitGate", Vector3(12.5, 0.0, 4.0))
	var g_lock := kit.put(gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(g_lock, "SealedGate", Vector3(0.4, 2.1, 1.4), Vector3(0.0, 1.05, 0.0), Kit.finish("4f365c", 0.5))
	var g_open := kit.put(gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(g_open, "OpenGate", Vector3(0.4, 0.4, 1.4), Vector3(0.0, 0.2, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "quantum_wainscot", Vector3(3.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 4.0))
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
