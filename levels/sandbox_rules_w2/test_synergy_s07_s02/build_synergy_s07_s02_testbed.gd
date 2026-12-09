extends SceneTree
## Builds levels/sandbox_rules_w2/test_synergy_s07_s02/test_synergy_s07_s02.tscn — S-07 × S-02 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_synergy_s07_s02/build_synergy_s07_s02_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_synergy_s07_s02/test_synergy_s07_s02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_synergy_s07_s02/SynergyS07S02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")
const BndNode := preload("res://world/topology/BoundaryNode3D.gd")
const Busbar := preload("res://world/topology/BoundaryBusbar3D.gd")
const BulkLock := preload("res://world/topology/BulkLock3D.gd")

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
	scene.name = "SynergyS07S02Testbed"
	scene.template_id = "synergy_s07_s02_testbed"
	scene.room_label = "Synergy S-07 x S-02 Quantum Boundary"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c1112")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("324044")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc9bc", 0.85)
	var floor_mat := Kit.finish("54473a", 0.68, true)
	var exit_floor := Kit.finish("4a6b52", 0.80)
	var ceil_mat := Kit.finish("7b7d7a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("sanctum", 0.0, 0.0, 10.0, 9.0, floor_mat, ceil_mat)
	kit.floor_room("east_exit", 10.0, 3.0, 13.0, 6.0, exit_floor, ceil_mat)
	kit.wall("N_Sanctum", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Sanctum", Vector2(0, 9), Vector2(10, 9), plaster)
	kit.wall("W_Sanctum", Vector2(0, 0), Vector2(0, 9), plaster)
	kit.wall("E_Sanctum", Vector2(10, 0), Vector2(10, 9), plaster, [[4.5, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(10, 3), Vector2(13, 3), plaster)
	kit.wall("S_Exit", Vector2(10, 6), Vector2(13, 6), plaster)
	kit.wall("E_Exit", Vector2(13, 3), Vector2(13, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6c4", 1.7, 12.0), "SanctumLight", Vector3(5.0, 2.8, 4.5))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(11.5, 2.6, 4.5))

	var rooms := kit.group("Rooms")
	var sanctum := kit.group("Sanctum", rooms)

	# Safe exit for S-02 QuantumConnectivity
	kit.portal(sanctum, "east_safe_exit", Vector3(10.0, 0.0, 4.5), -PI * 0.5, "sanctum", "east_exit", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})

	# Non-anchoring ceiling glow so looking at north_breaker registers S-02 gaze
	kit.switch_lamp(sanctum, "sanctum_glow", Vector3(5.0, 2.85, 2.8), ["大厅灯", "Sanctum light"], {
		"switchable": false, "hold": 0.0, "glow": 7.5, "energy": 0.6, "range": 8.0, "color": "ffe6bd", "shadow": false, "bulb": 0.06,
	})

	# ── S-02 North Quantum Breaker: Sealed (flux=1) <-> Cut (flux=0) ──
	var north_sec: Dictionary = kit.sector(sanctum, "north_breaker", Vector3(5.0, 0.0, 0.35), PackedStringArray(["Sealed", "Cut"]), {
		"yaw": 0.0, "drift": 2.5, "closed": 1.5,
		"sample_size": Vector3(0.8, 0.8, 0.5),
		"sample_offset": Vector3(0.0, 0.5, 0.0),
		"nudge": Vector3.ZERO, "twist": 0.0,
	})
	var bn_sealed := BndNode.new()
	bn_sealed.room_id = "sanctum"
	bn_sealed.node_id = "north_q_sealed"
	bn_sealed.kind = BndNode.BoundaryKind.SKIRTING_COPPER
	bn_sealed.states = PackedInt32Array([1])
	bn_sealed.state_index = 0
	bn_sealed.interact_radius = 1.6
	bn_sealed.auto_interactable = false
	kit.put(north_sec.Sealed, bn_sealed, "NorthBreakerSealed")

	var bn_cut := BndNode.new()
	bn_cut.room_id = "sanctum"
	bn_cut.node_id = "north_q_cut"
	bn_cut.kind = BndNode.BoundaryKind.SKIRTING_COPPER
	bn_cut.states = PackedInt32Array([0])
	bn_cut.state_index = 0
	bn_cut.interact_radius = 1.6
	bn_cut.auto_interactable = false
	kit.put(north_sec.Cut, bn_cut, "NorthBreakerCut")
	kit.quantum(north_sec.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 2.5, "zone": "sanctum"})
	kit.enamel_sign(sanctum, "NorthBreakerSign", "QUANTUM BREAKER · LOOK AWAY TO FLIP (NO [E])", Vector3(5.0, 2.55, 0.14), 0.0, Vector2(3.35, 0.24), "1d3d36", "d4fff4")

	# West SwitchLamp3D + QuantumAnchor3D targeting north_breaker
	var anchor_lamp: Node3D = kit.switch_lamp(sanctum, "breaker_anchor_lamp", Vector3(0.24, 2.0, 3.0), ["北闸锚定灯", "North breaker anchor"], {
		"lit": false, "hold": 0.0, "glow": 3.5, "energy": 1.5, "range": 4.5, "color": "7ce0ff",
		"bulb": 0.06, "shade": Vector3(0.16, 0.10, 0.16), "shade_y": 0.06,
	})
	(anchor_lamp.get_node("Switch") as Node3D).position = Vector3(0.05, -0.85, 0.0)
	kit.mesh_box(anchor_lamp, "SwitchBox", Vector3(0.14, 0.34, 0.24), Vector3(-0.08, -0.85, 0.0), Kit.finish("323b45", 0.5))
	kit.mesh_box(anchor_lamp, "SwitchLever", Vector3(0.12, 0.05, 0.12), Vector3(0.03, -0.85, 0.0), Kit.flat("e8c468", 0.9), false)
	kit.anchor(sanctum, "north_breaker_hold", Vector3(0.20, 2.35, 2.2), Anchor.Mode.LIGHT_CIRCUIT, [north_sec.sector], {"lamp": anchor_lamp})
	kit.enamel_sign(sanctum, "AnchorSwitchSign", "NORTH BREAKER ANCHOR", Vector3(0.14, 2.55, 3.0), PI * 0.5, Vector2(2.1, 0.24), "19384a", "a8e8ff")

	# ── South Drain BoundaryNode3D + Central BulkLock3D + Busbars ──
	var bn_s := BndNode.new()
	bn_s.room_id = "sanctum"
	bn_s.node_id = "drain_s"
	bn_s.kind = BndNode.BoundaryKind.FLOOR_DRAIN
	bn_s.states = PackedInt32Array([1, 0])
	bn_s.state_index = 0
	bn_s.interact_radius = 1.6
	kit.put(sanctum, bn_s, "SouthDrainValve", Vector3(5.0, 0.0, 8.4))

	var bar_n := Busbar.new()
	bar_n.room_id = "sanctum"
	bar_n.expression = "boundary_sanctum_north_q_sealed != 0"
	bar_n.start_point = Vector3(5.0, 0.0, 4.5)
	bar_n.end_point = Vector3(5.0, 0.0, 0.35)
	kit.put(sanctum, bar_n, "NorthBusbar")

	var bar_s := Busbar.new()
	bar_s.room_id = "sanctum"
	bar_s.expression = "boundary_sanctum_drain_s != 0"
	bar_s.start_point = Vector3(5.0, 0.0, 4.5)
	bar_s.end_point = Vector3(5.0, 0.0, 8.4)
	kit.put(sanctum, bar_s, "SouthBusbar")

	var bulk := BulkLock.new()
	bulk.room_id = "sanctum"
	bulk.solve_mode = BulkLock.SolveMode.ALL_ZERO
	bulk.variant_names = PackedStringArray(["Locked", "Unlocked"])
	bulk.index = 0
	kit.put(sanctum, bulk, "SanctumBulkLock", Vector3(5.0, 0.0, 4.5))
	var b_lock := kit.put(bulk, Node3D.new(), "Locked") as Node3D
	kit.solid_box(b_lock, "SealedCoffer", Vector3(1.1, 0.95, 1.1), Vector3(0.0, 0.475, 0.0), Kit.finish("4a403a", 0.5))
	var b_open := kit.put(bulk, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(b_open, "OpenCoffer", Vector3(1.1, 0.45, 1.1), Vector3(0.0, 0.225, 0.0), Kit.finish("3a7052", 0.6))

	kit.rule_probe(sanctum, "sanctum", Vector3(5.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 6.5))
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
