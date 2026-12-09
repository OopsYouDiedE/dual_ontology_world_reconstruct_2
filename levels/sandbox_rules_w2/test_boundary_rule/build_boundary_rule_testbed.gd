extends SceneTree
## Builds levels/sandbox_rules_w2/test_boundary_rule/test_boundary_rule.tscn — S-07 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_boundary_rule/build_boundary_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_boundary_rule/test_boundary_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_boundary_rule/BoundaryRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const BndNode := preload("res://world/topology/BoundaryNode3D.gd")
const Busbar := preload("res://world/topology/BoundaryBusbar3D.gd")
const BulkLock := preload("res://world/topology/BulkLock3D.gd")

const DOOR_W := 1.4
const DOOR_H := 2.3

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "BoundaryRuleTestbed"
	scene.template_id = "boundary_rule_testbed"
	scene.room_label = "S-07 Bulk-Boundary Testbed"
	scene.lot_size = 22
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c1211")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("324240")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d0ccc0", 0.85)
	var floor_mat := Kit.finish("54463a", 0.68, true)
	var east_floor := Kit.finish("445250", 0.78)
	var ceil_mat := Kit.finish("7b7d7a", 0.95)
	var opening := DOOR_W + 0.1

	# West Hall (ALL_ZERO: 0..9, 0..8) + East Hall (FLUX_SUM: 9..17, 0..8)
	kit.floor_room("circuit_hall", 0.0, 0.0, 9.0, 8.0, floor_mat, ceil_mat)
	kit.floor_room("flux_hall", 9.0, 0.0, 17.0, 8.0, east_floor, ceil_mat)
	kit.wall("N_All", Vector2(0, 0), Vector2(17, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(17, 8), plaster)
	kit.wall("W_All", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_All", Vector2(17, 0), Vector2(17, 8), plaster)
	kit.wall("MidWall", Vector2(9, 0), Vector2(9, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6c4", 1.8, 12.0), "WestHallLight", Vector3(4.5, 2.8, 4.0))
	kit.put(shell, _omni("b8f0e4", 1.7, 11.0), "EastHallLight", Vector3(13.0, 2.8, 4.0))

	var rooms := kit.group("Rooms")
	var west := kit.group("CircuitHall", rooms)
	var east := kit.group("FluxHall", rooms)

	# ── 1. West Hall (ALL_ZERO): Central Sealed Coffer + 3 Boundary Nodes + 3 Brass Busbars ──
	var bulk_w := BulkLock.new()
	bulk_w.room_id = "circuit_hall"
	bulk_w.solve_mode = BulkLock.SolveMode.ALL_ZERO
	bulk_w.variant_names = PackedStringArray(["Locked", "Unlocked"])
	bulk_w.index = 0
	kit.put(west, bulk_w, "CentralBulkCoffer", Vector3(4.5, 0.0, 4.0))
	var w_lock := kit.put(bulk_w, Node3D.new(), "Locked") as Node3D
	kit.solid_box(w_lock, "SealedIronBox", Vector3(1.1, 0.9, 0.9), Vector3(0.0, 0.45, 0.0), Kit.finish("4a403a", 0.5))
	kit.mesh_box(w_lock, "LockBand", Vector3(1.14, 0.14, 0.94), Vector3(0.0, 0.45, 0.0), Kit.flat("f0a836", 1.2), false)
	var w_open := kit.put(bulk_w, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(w_open, "OpenBox", Vector3(1.1, 0.55, 0.9), Vector3(0.0, 0.275, 0.0), Kit.finish("3a6e5c", 0.6))
	kit.mesh_box(w_open, "RelicGlow", Vector3(0.32, 0.22, 0.32), Vector3(0.0, 0.66, 0.0), Kit.flat("4ee07a", 2.0), false)

	_add_bnd_and_bar(west, "circuit_hall", "skirting_w", BndNode.BoundaryKind.SKIRTING_COPPER, PackedInt32Array([1, 0]),
		Vector3(0.25, 0.0, 4.0), Vector3(4.5, 0.0, 4.0))
	_add_bnd_and_bar(west, "circuit_hall", "window_n", BndNode.BoundaryKind.WINDOW_TRACK, PackedInt32Array([1, 0]),
		Vector3(4.5, 0.0, 0.25), Vector3(4.5, 0.0, 4.0))
	_add_bnd_and_bar(west, "circuit_hall", "drain_s", BndNode.BoundaryKind.FLOOR_DRAIN, PackedInt32Array([1, 0]),
		Vector3(4.5, 0.0, 7.6), Vector3(4.5, 0.0, 4.0))
	kit.enamel_sign(west, "WestSign", "HALL 1 · BREAK ALL 3 BOUNDARY CIRCUITS", Vector3(4.5, 2.55, 0.14), 0.0, Vector2(3.0, 0.26), "1d3d36", "d4fff4")

	# ── 2. East Hall (FLUX_SUM target=0): 2 Valves [1, 0, -1] starting at +1, +1 ──
	var bulk_e := BulkLock.new()
	bulk_e.room_id = "flux_hall"
	bulk_e.solve_mode = BulkLock.SolveMode.FLUX_SUM
	bulk_e.target_flux = 0
	bulk_e.variant_names = PackedStringArray(["Locked", "Unlocked"])
	bulk_e.index = 0
	kit.put(east, bulk_e, "EastFluxLock", Vector3(13.0, 0.0, 4.0))
	var e_lock := kit.put(bulk_e, Node3D.new(), "Locked") as Node3D
	kit.solid_box(e_lock, "FluxVaultClosed", Vector3(1.1, 1.0, 1.1), Vector3(0.0, 0.5, 0.0), Kit.finish("3d4a54", 0.5))
	var e_open := kit.put(bulk_e, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(e_open, "FluxVaultOpen", Vector3(1.1, 0.45, 1.1), Vector3(0.0, 0.225, 0.0), Kit.finish("3a7052", 0.6))

	_add_bnd_and_bar(east, "flux_hall", "valve_a", BndNode.BoundaryKind.FLOOR_DRAIN, PackedInt32Array([1, 0, -1]),
		Vector3(13.0, 0.0, 0.3), Vector3(13.0, 0.0, 4.0))
	_add_bnd_and_bar(east, "flux_hall", "valve_b", BndNode.BoundaryKind.THRESHOLD_SHUNT, PackedInt32Array([1, 0, -1]),
		Vector3(13.0, 0.0, 7.6), Vector3(13.0, 0.0, 4.0))
	kit.enamel_sign(east, "EastSign", "HALL 2 · FLUX SUM = 0 (SET ONE TO -1 OR BOTH TO 0)", Vector3(13.0, 2.55, 0.14), 0.0, Vector2(3.55, 0.26), "1d3d36", "d4fff4")

	kit.rule_probe(west, "circuit_hall", Vector3(4.5, 0.0, 5.8))
	kit.rule_probe(east, "flux_hall", Vector3(13.0, 0.0, 5.8))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(4.5, 0.0, 6.2))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _add_bnd_and_bar(parent: Node3D, rk: String, nk: String, kind: int, states: PackedInt32Array, pos: Vector3, bulk_pos: Vector3) -> void:
	var bn := BndNode.new()
	bn.room_id = rk
	bn.node_id = nk
	bn.kind = kind
	bn.states = states
	bn.state_index = 0
	bn.interact_radius = 1.6
	kit.put(parent, bn, "Boundary_" + nk.to_pascal_case(), pos)

	var bar := Busbar.new()
	bar.room_id = rk
	bar.expression = "boundary_%s_%s != 0" % [rk, nk]
	bar.start_point = bulk_pos
	bar.end_point = pos
	kit.put(parent, bar, "Busbar_" + nk.to_pascal_case())

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.25
	o.shadow_enabled = false
	return o
