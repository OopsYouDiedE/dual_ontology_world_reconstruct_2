extends SceneTree
## Builds `levels/sandbox/test_room_puzzle_hub/test_room_puzzle_hub.tscn`
## Free-Placement 9×9 Center-Hub Polyomino & Composite Terrain Puzzle (CELL = 2.4m, 21.6m × 21.6m):
## - Center 3×3 Puzzle Room HB (3..5, 3..5) with restricted E/S doorways (`5,4,E` & `4,5,S`).
## - NW Corner EXIT (0,0),(1,0),(0,1) + 4 symmetric inner-corner Obstacles (2,2),(6,2),(2,6),(6,6).
## - 3 Discovery Rooms (EastArchive, SouthVault, WestWorkshop) holding glowing Blueprint Pickups
##   that unlock additional Tetris & 6-cell Composite blocks during exploration!
## - 6 RoomPuzzlePiece3D children (2 initial + 4 discoverable, 27 total piece cells).
## - All geometry lives as direct scene-owned children for direct 3D viewport editing without subscenes.

const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const LevelScript := preload("res://levels/sandbox/test_room_puzzle_hub/RoomPuzzleHubLevel.gd")
const PlayerScript := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const BoardScript := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")

const OUT_PATH := "res://levels/sandbox/test_room_puzzle_hub/test_room_puzzle_hub.tscn"
const CELL := 2.40
const WALL_H := 3.40
const WALL_T := 0.14

var scene: Node3D
var kit: Kit
var floor_mat: Material
var wall_mat: Material
var ceil_mat: Material
var metal_mat: Material
var prop_mat: Material
var obstacle_mat: Material
var hub_floor_mat: Material
var exit_floor_mat: Material
var landmark_floor_mat: Material


func _init() -> void:
	build()
	quit()


func _make_matte_mat(col: Color, rough := 0.78) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _make_emissive_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	m.roughness = 0.45
	return m


func _box_bounds(parent: Node, node_name: String, bmin: Vector3, bmax: Vector3, mat: Material, with_collision := true) -> Node3D:
	var size := bmax - bmin
	assert(size.x > 0.001 and size.y > 0.001 and size.z > 0.001, "Invalid box bounds for %s" % node_name)
	var center := (bmin + bmax) * 0.5
	var bm := BoxMesh.new()
	bm.size = size
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = center
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = bm
		if mat != null:
			mi.material_override = mat
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)
		mi.owner = scene
		cs.owner = scene
		body.owner = scene
		return body
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = center
	mi.mesh = bm
	if mat != null:
		mi.material_override = mat
	parent.add_child(mi)
	mi.owner = scene
	return mi


func _build_cell_floor(parent: Node, prefix: String, cx: float, cz: float, fmat: Material) -> void:
	var half := CELL * 0.5 - 0.002
	_box_bounds(parent, "%s_Floor" % prefix, Vector3(cx - half, -0.18, cz - half), Vector3(cx + half, 0.0, cz + half), fmat)


func _build_edge_wall(parent: Node, wname: String, cx: float, cz: float, dir: String, wmat: Material) -> Node3D:
	var half := CELL * 0.5
	var inset := 0.002
	var span := half - WALL_T - inset
	match dir:
		"N":
			return _box_bounds(parent, wname, Vector3(cx - span, 0.001, cz - half + inset), Vector3(cx + span, WALL_H - 0.04, cz - half + inset + WALL_T), wmat)
		"S":
			return _box_bounds(parent, wname, Vector3(cx - span, 0.001, cz + half - inset - WALL_T), Vector3(cx + span, WALL_H - 0.04, cz + half - inset), wmat)
		"W":
			return _box_bounds(parent, wname, Vector3(cx - half + inset, 0.001, cz - span), Vector3(cx - half + inset + WALL_T, WALL_H - 0.04, cz + span), wmat)
		"E":
			return _box_bounds(parent, wname, Vector3(cx + half - inset - WALL_T, 0.001, cz - span), Vector3(cx + half - inset, WALL_H - 0.04, cz + span), wmat)
	return null


func _build_corner_posts(parent: Node, prefix: String, c: Vector2i, cx: float, cz: float, cset: Dictionary, wmat: Material) -> void:
	var half := CELL * 0.5
	var inset := 0.002
	var span := half - WALL_T - inset
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var dx := Vector2i(sx, 0)
			var dz := Vector2i(0, sz)
			if cset.has(c + dx) and cset.has(c + dz) and cset.has(c + dx + dz):
				continue
			var x0 := (cx - half + inset) if sx < 0 else (cx + span + 0.001)
			var x1 := (cx - span - 0.001) if sx < 0 else (cx + half - inset)
			var z0 := (cz - half + inset) if sz < 0 else (cz + span + 0.001)
			var z1 := (cz - span - 0.001) if sz < 0 else (cz + half - inset)
			_box_bounds(parent, "%s_Corner_%d_%d_%s%s" % [prefix, c.x, c.y, "W" if sx < 0 else "E", "N" if sz < 0 else "S"],
				Vector3(x0, 0.001, z0), Vector3(x1, WALL_H - 0.04, z1), wmat)


func _build_blueprint_pickup(
	parent: Node,
	node_name: String,
	world_pos: Vector3,
	action_id: String,
	title_zh: String,
	title_en: String,
	col: Color
) -> void:
	var node := Node3D.new()
	kit.put(parent, node, node_name, world_pos)
	_box_bounds(node, "Pedestal", Vector3(-0.36, 0.02, -0.36), Vector3(0.36, 0.92, 0.36), metal_mat)
	var orb := _box_bounds(node, "BlueprintGlow", Vector3(-0.26, 0.98, -0.26), Vector3(0.26, 1.50, 0.26), _make_emissive_mat(col, col, 1.6), false)
	orb.set_meta("whitebox_preserve", true)
	kit.interactable(node, action_id, title_zh, title_en, "拾取地形拼图蓝图", "Collect Terrain Blueprint", action_id, Vector3(0.0, 1.1, 0.0), "Interactable", Vector3(1.8, 2.2, 3.2))


func _build_poly_piece(
	parent: Node,
	pid: String,
	dname: String,
	stype: String,
	col: Color,
	cells: Array[Vector2i],
	unlocked_start: bool,
	disc_room: String
) -> PieceScript:
	var p := PieceScript.new()
	p.name = "Piece_%s" % pid
	p.piece_id = pid
	p.display_name = dname
	p.structure_type = stype
	p.piece_color = col
	p.unlocked_at_start = unlocked_start
	p.discovery_room = disc_room
	p.cells = cells
	p.placed = false
	parent.add_child(p)
	p.owner = scene

	var geo := kit.group("Geometry", p)
	var ew_grp := kit.group("EdgeWalls", p)
	var p_floor := _make_matte_mat(col.darkened(0.62), 0.78)
	var p_wall := _make_matte_mat(col.darkened(0.45), 0.72)
	var p_accent := _make_emissive_mat(col, col, 0.95)

	var cset: Dictionary = {}
	for c in cells:
		cset[c] = true

	for c in cells:
		var cx := float(c.x) * CELL
		var cz := float(c.y) * CELL
		_build_cell_floor(geo, "C_%d_%d" % [c.x, c.y], cx, cz, p_floor)

		# Distinct architectural silhouette per structure type / composite piece
		if stype == "corridor":
			var rib := _box_bounds(geo, "ArchRib_%d_%d" % [c.x, c.y], Vector3(cx - 0.85, WALL_H - 0.34, cz - 0.14), Vector3(cx + 0.85, WALL_H - 0.06, cz + 0.14), p_accent, false)
			rib.set_meta("whitebox_preserve", true)
		elif stype == "gallery":
			_box_bounds(geo, "Plinth_%d_%d" % [c.x, c.y], Vector3(cx - 0.24, 0.02, cz - 0.24), Vector3(cx + 0.24, 0.54, cz + 0.24), prop_mat)
		elif stype == "junction" and c == Vector2i(1, 0):
			_box_bounds(geo, "CenterPillar", Vector3(cx - 0.26, 0.02, cz - 0.26), Vector3(cx + 0.26, WALL_H - 0.08, cz + 0.26), metal_mat)
		elif stype == "bridge":
			var strip := _box_bounds(geo, "BridgeDeck_%d_%d" % [c.x, c.y], Vector3(cx - 0.50, 0.01, cz - 0.50), Vector3(cx + 0.50, 0.07, cz + 0.50), p_accent, false)
			strip.set_meta("whitebox_preserve", true)
		elif pid == "Comp_Court" and c == Vector2i(0, 0):
			_box_bounds(geo, "CourtyardBasin", Vector3(cx + 0.72, 0.02, cz + 0.72), Vector3(cx + 1.68, 0.72, cz + 1.68), metal_mat)
			var glow := _box_bounds(geo, "CourtyardBeacon", Vector3(cx + 0.92, 0.74, cz + 0.92), Vector3(cx + 1.48, 1.04, cz + 1.48), p_accent, false)
			glow.set_meta("whitebox_preserve", true)
		elif pid == "Comp_Cross" and c == Vector2i(1, 1):
			_box_bounds(geo, "CrossVaultBase", Vector3(cx - 0.34, 0.02, cz - 0.34), Vector3(cx + 0.34, 0.84, cz + 0.34), metal_mat)
			var crown := _box_bounds(geo, "CrossVaultCrown", Vector3(cx - 0.55, WALL_H - 0.38, cz - 0.55), Vector3(cx + 0.55, WALL_H - 0.08, cz + 0.55), p_accent, false)
			crown.set_meta("whitebox_preserve", true)

		# Perimeter EdgeWalls & structural corner posts (watertight corners, zero Z-fighting)
		_build_corner_posts(geo, pid, c, cx, cz, cset, p_wall)
		for d in BoardScript.DIRS:
			if not cset.has(c + Vector2i(BoardScript.DIR_VEC[d])):
				_build_edge_wall(ew_grp, "Edge_%d_%d_%s" % [c.x, c.y, d], cx, cz, d, p_wall)

	return p


func build() -> void:
	scene = Node3D.new()
	scene.name = "RoomPuzzleHubTestbed"
	kit = Kit.new(scene)

	var level := Node3D.new()
	level.set_script(LevelScript)
	kit.put(scene, level, "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.02, 0.025, 0.035)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.58, 0.64, 0.72)
	we.ambient_light_energy = 0.28
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.tonemap_exposure = 0.92
	env.environment = we
	kit.put(level, env, "WorldEnvironment")

	floor_mat = WhiteboxRender.get_material("floor")
	wall_mat = WhiteboxRender.get_material("wall")
	ceil_mat = WhiteboxRender.get_material("ceiling")
	metal_mat = _make_matte_mat(Color(0.24, 0.30, 0.36), 0.60)
	prop_mat = WhiteboxRender.get_material("prop")
	obstacle_mat = _make_matte_mat(Color(0.26, 0.14, 0.16), 0.85)
	hub_floor_mat = _make_matte_mat(Color(0.22, 0.28, 0.38), 0.72)
	exit_floor_mat = _make_matte_mat(Color(0.14, 0.36, 0.26), 0.68)
	landmark_floor_mat = _make_matte_mat(Color(0.36, 0.28, 0.14), 0.72)

	# ── 1. Reusable RoomPuzzleBoard3D (9×9 Center-Hub Free-Placement Terrain Board) ──
	var board := BoardScript.new()
	board.grid_width = 9
	board.grid_height = 9
	board.cell_size = CELL
	kit.put(scene, board, "RoomPuzzleBoard")

	var fixed_grp := kit.group("FixedRooms", board)
	var fixed_ew := kit.group("EdgeWalls", fixed_grp)
	var pieces_grp := kit.group("Pieces", board)

	var fixed_groups := [
		{"name": "HB", "cells": board.hub_cells, "mat": hub_floor_mat},
		{"name": "EXIT", "cells": board.exit_cells, "mat": exit_floor_mat},
	]
	for lname in board.landmark_rooms:
		var arr: Array[Vector2i] = []
		for c in board.landmark_rooms[lname]:
			arr.append(Vector2i(c))
		fixed_groups.append({"name": str(lname), "cells": arr, "mat": landmark_floor_mat})

	for fg in fixed_groups:
		var gnode := kit.group(str(fg["name"]), fixed_grp)
		var fcells: Array = fg["cells"]
		var fset: Dictionary = {}
		for c in fcells:
			fset[c] = true
		for c in fcells:
			var wp := board.grid_to_world(c)
			_build_cell_floor(gnode, "%s_%d_%d" % [str(fg["name"]), c.x, c.y], wp.x, wp.z, fg["mat"])
			_build_corner_posts(gnode, str(fg["name"]), c, wp.x, wp.z, fset, wall_mat)
			for d in BoardScript.DIRS:
				if not fset.has(c + Vector2i(BoardScript.DIR_VEC[d])):
					_build_edge_wall(fixed_ew, "FixedEdge_%d_%d_%s" % [c.x, c.y, d], wp.x, wp.z, d, wall_mat)

	# Build 4 Symmetric Inner-Corner Obstacles
	var obs_grp := kit.group("Obstacles", fixed_grp)
	for oc in board.obstacle_cells:
		var wp := board.grid_to_world(oc)
		var h := CELL * 0.44
		_box_bounds(obs_grp, "Obs_%d_%d" % [oc.x, oc.y], Vector3(wp.x - h, -0.18, wp.z - h), Vector3(wp.x + h, WALL_H + 0.40, wp.z + h), obstacle_mat)

	# Center Hub Puzzle Console Table at (4,4)
	var hb_center := board.grid_to_world(Vector2i(4, 4))
	var console := Node3D.new()
	kit.put(fixed_grp, console, "PuzzleConsole", hb_center)
	_box_bounds(console, "TableBase", Vector3(-0.76, 0.02, -0.60), Vector3(0.76, 1.05, 0.60), prop_mat)
	var screen := _box_bounds(console, "TableScreen", Vector3(-0.62, 1.07, -0.48), Vector3(0.62, 1.15, 0.48), _make_matte_mat(Color(0.11, 0.14, 0.19), 0.85), false)
	screen.set_meta("whitebox_preserve", true)
	kit.interactable(console, "puzzle_console", "中心地形拼图台", "Center Terrain Puzzle Console", "调整地形拼图", "Edit Terrain Board", "toggle_board_mode", Vector3(0.0, 0.9, 0.0), "Interactable", Vector3(1.5, 1.6, 2.8))

	# Exit Beacon inside NW EXIT (0,0)
	var ex_center := board.grid_to_world(Vector2i(0, 0))
	var ex_glow := _box_bounds(fixed_grp, "ExitBeacon", ex_center + Vector3(-0.52, 0.02, -0.52), ex_center + Vector3(0.52, 2.40, 0.52), _make_emissive_mat(Color(0.20, 0.92, 0.56), Color(0.16, 0.88, 0.52), 1.8), false)
	ex_glow.set_meta("whitebox_preserve", true)

	# 3 Discovery Room Blueprint Pickups (unlock additional pieces during exploration!)
	_build_blueprint_pickup(fixed_grp, "BlueprintPickup_East", board.grid_to_world(Vector2i(8, 5)), "discover_east", "东档案室拼图蓝图 (L画廊 + Z天桥)", "East Archive Blueprint (L + Z)", Color("f59e0b"))
	_build_blueprint_pickup(fixed_grp, "BlueprintPickup_South", board.grid_to_world(Vector2i(5, 8)), "discover_south", "南库房复合蓝图 (6格复合庭院)", "South Vault Blueprint (Comp_Court)", Color("a78bfa"))
	_build_blueprint_pickup(fixed_grp, "BlueprintPickup_West", board.grid_to_world(Vector2i(0, 6)), "discover_west", "西工坊复合蓝图 (6格复合十字)", "West Workshop Blueprint (Comp_Cross)", Color("f472b6"))

	# ── 2. 6 Polyomino & Composite Pieces (2 initial + 4 discoverable = 27 total cells!) ──
	var p_t := _build_poly_piece(pieces_grp, "T_Hall", "三岔大厅 T", "junction", Color("38bdf8"),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)], true, "")
	var p_i := _build_poly_piece(pieces_grp, "I_Corr", "拱顶长廊 I", "corridor", Color("2dd4bf"),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], true, "")
	var p_l := _build_poly_piece(pieces_grp, "L_Gal", "拐角画廊 L", "gallery", Color("f59e0b"),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)], false, "EastArchive")
	var p_z := _build_poly_piece(pieces_grp, "Z_Bridge", "错位天桥 Z", "bridge", Color("fb7185"),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)], false, "EastArchive")
	var p_court := _build_poly_piece(pieces_grp, "Comp_Court", "复合庭院廊", "compound", Color("a78bfa"),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)], false, "SouthVault")
	var p_cross := _build_poly_piece(pieces_grp, "Comp_Cross", "复合十字廊", "compound", Color("f472b6"),
		[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)], false, "WestWorkshop")

	# ── 3. Lighting & Player ──
	var lighting := kit.group("Lighting")
	_add_light(lighting, "HubLight", hb_center + Vector3(0.0, 3.0, 0.0), Color(0.84, 0.92, 1.0), 1.5, 14.0)
	_add_light(lighting, "ExitLight", ex_center + Vector3(0.0, 3.0, 0.0), Color(0.32, 0.96, 0.66), 1.5, 14.0)
	_add_light(lighting, "CenterFill", Vector3(0.0, 7.0, 0.0), Color(0.76, 0.82, 0.92), 1.25, 28.0)

	var env_vols := kit.group("EnvironmentVolumes")
	var vol_lit := LocalEnvVol.new()
	vol_lit.active = true
	vol_lit.priority = 10
	vol_lit.box_size = Vector3(32.0, 10.0, 32.0)
	vol_lit.ambient_light_color = Color(0.58, 0.64, 0.72)
	vol_lit.ambient_light_energy = 0.28
	vol_lit.background_color = Color(0.02, 0.025, 0.035)
	kit.put(env_vols, vol_lit, "EnvVol_Lit", Vector3(0.0, 2.0, 0.0))

	var player := PlayerScript.new()
	player.hero_id = "whitebox"
	player.allow_lamp_toggle = false
	player.allow_crouch = true
	player.allow_controller_actions = true
	kit.put(scene, player, "Player", hb_center + Vector3(0.0, 0.04, 1.4))

	# ── 4. Verify all 3 progression presets (initial -> midgame -> full_complex) ──
	# Preset A: Initial (T_Hall connects HB East doorway to EastArchive!)
	p_t.placed = true; p_t.grid_pos = Vector2i(7, 3); p_t.grid_rot = 90
	var init_ev := board.apply_board_state()
	assert(init_ev["reached_tags"].has("EastArchive"), "Initial layout must reach EastArchive!")
	assert(not bool(init_ev["exit_reachable"]), "Initial layout must NOT reach EXIT yet!")

	# Preset B: Midgame (4 pieces reach EastArchive, SouthVault, WestWorkshop!)
	p_i.placed = true; p_i.grid_pos = Vector2i(3, 6); p_i.grid_rot = 0
	p_l.placed = true; p_l.grid_pos = Vector2i(1, 7); p_l.grid_rot = 0
	p_z.placed = true; p_z.grid_pos = Vector2i(2, 4); p_z.grid_rot = 90
	var mid_ev := board.apply_board_state()
	assert(mid_ev["reached_tags"].has("SouthVault") and mid_ev["reached_tags"].has("WestWorkshop"), "Midgame must reach SouthVault & WestWorkshop!")

	# Preset C: Full Complex (all 6 pieces, 27 cells -> EXIT + all 3 discovery rooms!)
	p_court.placed = true; p_court.grid_pos = Vector2i(0, 4); p_court.grid_rot = 270
	p_cross.placed = true; p_cross.grid_pos = Vector2i(2, 0); p_cross.grid_rot = 0
	var full_ev := board.apply_board_state()
	print("FULL_COMPLEX_CHECK exit_reachable=%s placed=%d reached=%s" % [
		str(full_ev["exit_reachable"]), int(full_ev["placed_count"]), str(full_ev["reached_tags"])
	])
	assert(bool(full_ev["exit_reachable"]), "Full 6-piece complex layout must reach EXIT!")

	# Restore clean initial state before saving .tscn
	p_i.placed = false
	p_l.placed = false
	p_z.placed = false
	p_court.placed = false
	p_cross.placed = false
	board.apply_board_state()

	var ps := PackedScene.new()
	assert(ps.pack(scene) == OK, "pack failed")
	assert(ResourceSaver.save(ps, OUT_PATH) == OK, "save failed")
	print("saved %s (%d nodes): OK" % [OUT_PATH, _count_nodes(scene)])
	scene.free()


func _add_light(parent: Node, lname: String, pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = true
	kit.put(parent, l, lname, pos)
	return l


func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n
