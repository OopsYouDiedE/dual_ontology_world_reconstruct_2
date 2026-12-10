@tool
class_name RoomPuzzleBoard3D
extends Node3D
## Free-Placement N×N Polyomino & Composite Terrain Puzzle Board (@tool Node3D).
## - Center-Hub 9×9 default layout with restricted HB doorways (`hub_open_edges`),
##   NW Corner EXIT, 3 Discovery Rooms (EastArchive, SouthVault, WestWorkshop),
##   and 4 symmetric inner-corner Obstacles.
## - Supports arbitrary-shape RoomPuzzlePiece3D children (Tetris I/L/T/Z/O + composite multi-shape rooms).
## - Free placement at any valid (gx, gz) and 90° rotation with strict footprint collision checking.
## - Automatic terrain seam stitching: adjacent passable edges open automatically while sealed HB walls
##   and outer void/obstacle edges stay closed to prevent falling out or shortcutting.
## - Unplaced pieces stay hidden (`visible = false`, collision disabled) unless temporarily inspected in Editor.

signal board_state_changed(eval_result: Dictionary)

const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")

const DIRS := ["N", "E", "S", "W"]
const DIR_VEC := {
	"N": Vector2i(0, -1),
	"E": Vector2i(1, 0),
	"S": Vector2i(0, 1),
	"W": Vector2i(-1, 0),
}
const OPP_DIR := {"N": "S", "E": "W", "S": "N", "W": "E"}

const MINI_CELL := 0.092
const MINI_FLOOR_H := 0.006
const MINI_WALL_H := 0.115
const MINI_WALL_T := 0.008
const MINI_OBS_H := 0.130

@export var grid_width: int = 9
@export var grid_height: int = 9
@export var cell_size: float = 2.4

## Fixed terrain definitions on the 9×9 Center-Hub grid:
##   hub_cells: 3×3 center puzzle-control room (3..5, 3..5)
##   hub_open_edges: ONLY these HB perimeter edges allow auto-seam doorway opening ("gx,gz,DIR").
##                   Leave empty to allow all HB perimeter edges to open.
##   exit_cells: NW corner goal room
##   landmark_rooms: 3 progressive discovery rooms holding blueprint pickups
##   obstacle_cells: 4 symmetric inner-corner solid monoliths
@export var hub_cells: Array[Vector2i] = [
	Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3),
	Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4),
	Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5),
]
@export var hub_open_edges: Array[String] = ["5,4,E", "4,5,S"]
@export var exit_cells: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
]
@export var obstacle_cells: Array[Vector2i] = [
	Vector2i(2, 2), Vector2i(6, 2), Vector2i(2, 6), Vector2i(6, 6),
]
@export var landmark_rooms: Dictionary = {
	"EastArchive": [Vector2i(8, 4), Vector2i(8, 5)],
	"SouthVault": [Vector2i(4, 8), Vector2i(5, 8)],
	"WestWorkshop": [Vector2i(0, 5), Vector2i(0, 6)],
}

## Editor-only transient staging: temporarily show an unplaced piece north of the board for direct 3D editing.
var inspect_unplaced_id := ""
var last_eval: Dictionary = {}


func _ready() -> void:
	if not is_in_group(&"room_puzzle_boards"):
		add_to_group(&"room_puzzle_boards")
	apply_board_state()


func grid_to_world(g: Vector2i) -> Vector3:
	var ox := (float(grid_width) - 1.0) * 0.5
	var oz := (float(grid_height) - 1.0) * 0.5
	return Vector3((float(g.x) - ox) * cell_size, 0.0, (float(g.y) - oz) * cell_size)


func world_to_grid(world_pos: Vector3) -> Vector2i:
	var local_pos := to_local(world_pos)
	var ox := (float(grid_width) - 1.0) * 0.5
	var oz := (float(grid_height) - 1.0) * 0.5
	var gx := int(roundf(local_pos.x / maxf(cell_size, 0.01) + ox))
	var gz := int(roundf(local_pos.z / maxf(cell_size, 0.01) + oz))
	var g := Vector2i(gx, gz)
	return g if is_in_bounds(g) else Vector2i(-1, -1)


func raycast_grid_cell(ray_origin: Vector3, ray_dir: Vector3) -> Vector2i:
	var inv := global_transform.affine_inverse()
	var lo := inv * ray_origin
	var ld := (inv.basis * ray_dir).normalized()
	if absf(ld.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := -lo.y / ld.y
	if t < 0.0:
		return Vector2i(-1, -1)
	var hit_local := lo + ld * t
	var ox := (float(grid_width) - 1.0) * 0.5
	var oz := (float(grid_height) - 1.0) * 0.5
	var gx := int(roundf(hit_local.x / maxf(cell_size, 0.01) + ox))
	var gz := int(roundf(hit_local.z / maxf(cell_size, 0.01) + oz))
	var g := Vector2i(gx, gz)
	return g if is_in_bounds(g) else Vector2i(-1, -1)


func get_inspect_stage_pos() -> Vector3:
	return Vector3(0.0, 0.0, -(float(grid_height) * 0.5 + 2.6) * cell_size)


func get_pieces() -> Array[PieceScript]:
	var out: Array[PieceScript] = []
	var grp := get_node_or_null("Pieces")
	var parent: Node = grp if is_instance_valid(grp) else self
	for child in parent.get_children():
		if child is PieceScript:
			out.append(child as PieceScript)
	return out


func get_piece(pid: String) -> PieceScript:
	for p in get_pieces():
		if p.piece_id == pid:
			return p
	return null


func get_fixed_cell_kind(g: Vector2i) -> String:
	if g in hub_cells:
		return "HB"
	if g in exit_cells:
		return "EXIT"
	if g in obstacle_cells:
		return "OBSTACLE"
	for lname in landmark_rooms:
		var arr: Array = landmark_rooms[lname]
		if g in arr:
			return str(lname)
	return ""


func is_in_bounds(g: Vector2i) -> bool:
	return g.x >= 0 and g.x < grid_width and g.y >= 0 and g.y < grid_height


## Checks if `piece` can be placed at `(at_pos, at_rot)` without going out-of-bounds
## or overlapping fixed terrain / other placed pieces.
func can_place_cells(cells_arr: Array[Vector2i], at_pos: Vector2i, at_rot: int, ignore_piece: PieceScript = null) -> bool:
	if cells_arr.is_empty():
		return false
	var occupied: Dictionary = {}
	for other in get_pieces():
		if other == ignore_piece or not other.placed:
			continue
		for oc in other.get_world_cells():
			occupied[oc] = other.piece_id

	for c in cells_arr:
		var wc := at_pos + PieceScript.rotate_cell(c, at_rot)
		if not is_in_bounds(wc):
			return false
		if get_fixed_cell_kind(wc) != "":
			return false
		if occupied.has(wc):
			return false
	return true


func can_place_piece(piece: PieceScript, at_pos: Vector2i, at_rot: int) -> bool:
	if not is_instance_valid(piece):
		return false
	return can_place_cells(piece.cells, at_pos, at_rot, piece)


func evaluate_doorway_links(cells_arr: Array[Vector2i], local_open_edges: Array[String], at_pos: Vector2i, at_rot: int) -> Dictionary:
	var valid_fp := can_place_cells(cells_arr, at_pos, at_rot)
	var cmap := _build_walkable_cell_map()
	var own_set: Dictionary = {}
	var world_cells: Array[Vector2i] = []
	for c in cells_arr:
		var wc := at_pos + PieceScript.rotate_cell(c, at_rot)
		own_set[wc] = true
		world_cells.append(wc)
	var allowed_world_edges: Dictionary = {}
	for key in local_open_edges:
		var ep := str(key).split(",")
		if ep.size() == 3:
			var wc := at_pos + PieceScript.rotate_cell(Vector2i(int(ep[0]), int(ep[1])), at_rot)
			var wd := PieceScript.rotate_dir(ep[2], at_rot)
			allowed_world_edges["%d,%d,%s" % [wc.x, wc.y, wd]] = true
	var connected := 0
	var blocked_by_hb := false
	for wc in world_cells:
		for d in DIRS:
			var nb := wc + Vector2i(DIR_VEC[d])
			if own_set.has(nb) or not cmap.has(nb):
				continue
			if not allowed_world_edges.is_empty() and not allowed_world_edges.has("%d,%d,%s" % [wc.x, wc.y, d]):
				continue
			var nb_tag := str(cmap[nb])
			if nb_tag == "HB":
				var opp := str(OPP_DIR[d])
				if hub_open_edges.is_empty() or hub_open_edges.has("%d,%d,%s" % [nb.x, nb.y, opp]):
					connected += 1
				else:
					blocked_by_hb = true
			else:
				connected += 1
	return {
		"valid_footprint": valid_fp,
		"connected_edges": connected,
		"blocked_by_hb": blocked_by_hb,
	}


func make_unique_piece_id(base_id: String) -> String:
	var clean := base_id.strip_edges()
	if clean == "":
		clean = "Piece"
	if get_piece(clean) == null:
		return clean
	var idx := 2
	while get_piece("%s_%d" % [clean, idx]) != null:
		idx += 1
	return "%s_%d" % [clean, idx]


func register_piece(piece: PieceScript, at_pos: Vector2i, at_rot: int, scene_owner: Node = null) -> bool:
	if not is_instance_valid(piece):
		return false
	if not can_place_cells(piece.cells, at_pos, at_rot, piece):
		return false
	var grp := get_node_or_null("Pieces")
	if not is_instance_valid(grp):
		grp = Node3D.new()
		grp.name = "Pieces"
		add_child(grp)
		if scene_owner != null:
			grp.owner = scene_owner
	if piece.get_parent() != grp:
		if piece.get_parent() != null:
			piece.get_parent().remove_child(piece)
		grp.add_child(piece)
	if scene_owner != null:
		_set_owner_recursive(piece, scene_owner)
	piece.placed = true
	piece.grid_pos = at_pos
	piece.grid_rot = posmod(at_rot, 360)
	apply_board_state()
	return true


func _set_owner_recursive(node: Node, root_owner: Node) -> void:
	node.owner = root_owner
	for child in node.get_children():
		if child.scene_file_path == "":
			_set_owner_recursive(child, root_owner)
		else:
			child.owner = root_owner


func get_piece_at_cell(g: Vector2i) -> PieceScript:
	for p in get_pieces():
		if not p.placed:
			continue
		if g in p.get_world_cells():
			return p
	return null


func capture_layout() -> Dictionary:
	var out: Dictionary = {}
	for p in get_pieces():
		out[p.piece_id] = {
			"placed": p.placed,
			"grid_pos": p.grid_pos,
			"grid_rot": p.grid_rot,
		}
	return out


func restore_layout(layout: Dictionary) -> void:
	for p in get_pieces():
		if layout.has(p.piece_id):
			var d: Dictionary = layout[p.piece_id]
			p.placed = bool(d.get("placed", false))
			p.grid_pos = Vector2i(d.get("grid_pos", Vector2i.ZERO))
			p.grid_rot = int(d.get("grid_rot", 0))
		else:
			p.placed = false
	inspect_unplaced_id = ""
	apply_board_state()


func _set_collision_enabled(node: Node, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		co.collision_layer = 1 if enabled else 0
		co.collision_mask = 1 if enabled else 0
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not enabled
	for child in node.get_children():
		_set_collision_enabled(child, enabled)


func _force_update_tree(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is Node3D and node.is_inside_tree():
		(node as Node3D).force_update_transform()
	for child in node.get_children():
		_force_update_tree(child)


func _build_walkable_cell_map() -> Dictionary:
	## Maps Vector2i -> owner_tag ("HB" | "EXIT" | landmark_name | "PIECE:<id>")
	var cmap: Dictionary = {}
	for c in hub_cells:
		cmap[c] = "HB"
	for c in exit_cells:
		cmap[c] = "EXIT"
	for lname in landmark_rooms:
		for c in landmark_rooms[lname]:
			cmap[c] = str(lname)
	for p in get_pieces():
		if not p.placed:
			continue
		for wc in p.get_world_cells():
			cmap[wc] = "PIECE:%s" % p.piece_id
	return cmap


## True iff `from_cell -> from_cell + DIR_VEC[dir]` is an open walkable seam.
## Enforces `hub_open_edges` so HB only connects through its designated doorways (e.g., E & S).
func is_edge_passable(from_cell: Vector2i, dir: String, cmap: Dictionary) -> bool:
	if not DIR_VEC.has(dir):
		return false
	var to_cell: Vector2i = from_cell + Vector2i(DIR_VEC[dir])
	if not cmap.has(from_cell) or not cmap.has(to_cell):
		return false
	var from_tag := str(cmap[from_cell])
	var to_tag := str(cmap[to_cell])
	if from_tag == "HB" and to_tag != "HB":
		if hub_open_edges.is_empty():
			return true
		return hub_open_edges.has("%d,%d,%s" % [from_cell.x, from_cell.y, dir])
	if to_tag == "HB" and from_tag != "HB":
		if hub_open_edges.is_empty():
			return true
		var opp := str(OPP_DIR[dir])
		return hub_open_edges.has("%d,%d,%s" % [to_cell.x, to_cell.y, opp])
	if from_tag.begins_with("PIECE:") and from_tag != to_tag:
		var fp := get_piece(from_tag.substr(6))
		if is_instance_valid(fp) and not fp.open_edges.is_empty():
			var allowed := fp.get_world_open_edges()
			if not allowed.has("%d,%d,%s" % [from_cell.x, from_cell.y, dir]):
				return false
	if to_tag.begins_with("PIECE:") and from_tag != to_tag:
		var tp := get_piece(to_tag.substr(6))
		if is_instance_valid(tp) and not tp.open_edges.is_empty():
			var opp2 := str(OPP_DIR[dir])
			var allowed2 := tp.get_world_open_edges()
			if not allowed2.has("%d,%d,%s" % [to_cell.x, to_cell.y, opp2]):
				return false
	return true


## Applies all piece transforms, unplaced hiding, automatic terrain seam walls, and BFS connectivity!
func apply_board_state() -> Dictionary:
	var in_editor := Engine.is_editor_hint()
	var pieces := get_pieces()

	# 1. Position and show/hide each piece (unplaced pieces stay hidden unless inspected in Editor!)
	for idx in pieces.size():
		var p := pieces[idx]
		if p.placed:
			p.position = grid_to_world(p.grid_pos)
			p.rotation = Vector3(0.0, -deg_to_rad(float(p.grid_rot)), 0.0)
			_force_update_tree(p)
			p.visible = true
			_set_collision_enabled(p, true)
			_force_update_tree(p)
		elif in_editor and inspect_unplaced_id == p.piece_id:
			p.position = get_inspect_stage_pos()
			p.rotation = Vector3.ZERO
			_force_update_tree(p)
			p.visible = true
			_set_collision_enabled(p, false)
			_force_update_tree(p)
		else:
			p.visible = false
			_set_collision_enabled(p, false)
			p.position = Vector3(-40.0 + float(idx) * 18.0, -40.0, 0.0)
			p.rotation = Vector3.ZERO
			_force_update_tree(p)

	# 2. Build unified walkable cell map for automatic terrain seam stitching
	var cmap := _build_walkable_cell_map()

	# 3. Auto-open/close perimeter EdgeWalls on every placed piece (respecting hub_open_edges!)
	for p in pieces:
		var local_set := p.get_local_cell_set()
		for lc in p.cells:
			for ld in DIRS:
				if local_set.has(lc + Vector2i(DIR_VEC[ld])):
					continue # interior seam between cells of the same piece
				var ew := p.get_edge_wall(lc, ld)
				if not is_instance_valid(ew):
					continue
				if not p.placed:
					ew.visible = true
					_set_collision_enabled(ew, false)
					continue
				var wc: Vector2i = p.grid_pos + PieceScript.rotate_cell(lc, p.grid_rot)
				var wd: String = PieceScript.rotate_dir(ld, p.grid_rot)
				var connected := is_edge_passable(wc, wd, cmap)
				ew.visible = not connected
				_set_collision_enabled(ew, not connected)

	# 4. Auto-open/close FixedRooms EdgeWalls (FixedRooms/EdgeWalls/FixedEdge_<gx>_<gz>_<dir>)
	var fixed_ew_grp := get_node_or_null("FixedRooms/EdgeWalls")
	if is_instance_valid(fixed_ew_grp):
		for child in fixed_ew_grp.get_children():
			if not (child is Node3D):
				continue
			var parts := child.name.split("_")
			if parts.size() == 4 and parts[0] == "FixedEdge":
				var gx := int(parts[1])
				var gz := int(parts[2])
				var wd := parts[3]
				var connected := is_edge_passable(Vector2i(gx, gz), wd, cmap)
				(child as Node3D).visible = not connected
				_set_collision_enabled(child, not connected)

	# 5. BFS Walkability from HB (strictly obeying hub_open_edges!)
	var visited: Dictionary = {}
	var q: Array[Vector2i] = []
	for c in hub_cells:
		visited[c] = true
		q.append(c)
	while not q.is_empty():
		var u: Vector2i = q.pop_front()
		for d in DIRS:
			var v: Vector2i = u + Vector2i(DIR_VEC[d])
			if not visited.has(v) and is_edge_passable(u, d, cmap):
				visited[v] = true
				q.append(v)

	var exit_reachable := false
	for ec in exit_cells:
		if visited.has(ec):
			exit_reachable = true
			break

	var reached_tags: Array[String] = []
	var seen_tags: Dictionary = {}
	for vc in visited:
		var tag := str(cmap[vc])
		if not seen_tags.has(tag):
			seen_tags[tag] = true
			reached_tags.append(tag)
	reached_tags.sort()

	var placed_count := 0
	for p in pieces:
		if p.placed:
			placed_count += 1

	var ev := {
		"exit_reachable": exit_reachable,
		"reached_tags": reached_tags,
		"reached_cells": visited.size(),
		"placed_count": placed_count,
		"total_pieces": pieces.size(),
	}
	last_eval = ev
	rebuild_center_mini_map(cmap)
	board_state_changed.emit(ev)
	return ev


func _mini_cell_pos(g: Vector2i) -> Vector3:
	var ox := (float(grid_width) - 1.0) * 0.5
	var oz := (float(grid_height) - 1.0) * 0.5
	return Vector3((float(g.x) - ox) * MINI_CELL, 0.0, (float(g.y) - oz) * MINI_CELL)


func _mini_add_box(parent: Node3D, node_name: String, pos: Vector3, box_mesh: BoxMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.mesh = box_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("whitebox_preserve", true)
	parent.add_child(mi)
	return mi


func _mini_add_wall(parent: Node3D, wname: String, g: Vector2i, dir: String, mesh_ns: BoxMesh, mesh_ew: BoxMesh, mat: Material) -> void:
	var cp := _mini_cell_pos(g)
	var half := MINI_CELL * 0.5
	var inset := MINI_WALL_T * 0.5
	var y := MINI_WALL_H * 0.5
	match dir:
		"N":
			_mini_add_box(parent, wname, Vector3(cp.x, y, cp.z - half + inset), mesh_ns, mat)
		"S":
			_mini_add_box(parent, wname, Vector3(cp.x, y, cp.z + half - inset), mesh_ns, mat)
		"W":
			_mini_add_box(parent, wname, Vector3(cp.x - half + inset, y, cp.z), mesh_ew, mat)
		"E":
			_mini_add_box(parent, wname, Vector3(cp.x + half - inset, y, cp.z), mesh_ew, mat)


## Rebuilds the macro whitebox architectural map on FixedRooms/PuzzleConsole (without interior detail props).
func rebuild_center_mini_map(cmap: Dictionary = {}) -> void:
	var console := get_node_or_null("FixedRooms/PuzzleConsole") as Node3D
	if not is_instance_valid(console):
		return
	if cmap.is_empty():
		cmap = _build_walkable_cell_map()

	var mini_root := console.get_node_or_null("MiniMapRoot") as Node3D
	if not is_instance_valid(mini_root):
		mini_root = Node3D.new()
		mini_root.name = "MiniMapRoot"
		console.add_child(mini_root)
	mini_root.position = Vector3(0.0, 1.152, 0.0)
	mini_root.set_meta("whitebox_preserve", true)

	for ch in mini_root.get_children():
		mini_root.remove_child(ch)
		ch.queue_free()

	var mat_tray := StandardMaterial3D.new()
	mat_tray.albedo_color = Color(0.11, 0.14, 0.19)
	mat_tray.roughness = 0.88

	var mat_slot := StandardMaterial3D.new()
	mat_slot.albedo_color = Color(0.17, 0.21, 0.28)
	mat_slot.roughness = 0.88

	var mat_floor_room := StandardMaterial3D.new()
	mat_floor_room.albedo_color = Color(0.83, 0.85, 0.88)
	mat_floor_room.roughness = 0.86

	var mat_floor_hb := StandardMaterial3D.new()
	mat_floor_hb.albedo_color = Color(0.68, 0.78, 0.88)
	mat_floor_hb.roughness = 0.85

	var mat_floor_exit := StandardMaterial3D.new()
	mat_floor_exit.albedo_color = Color(0.66, 0.85, 0.75)
	mat_floor_exit.roughness = 0.85

	var mat_wall_white := StandardMaterial3D.new()
	mat_wall_white.albedo_color = Color(0.96, 0.96, 0.94)
	mat_wall_white.roughness = 0.82

	var mat_obs := StandardMaterial3D.new()
	mat_obs.albedo_color = Color(0.36, 0.34, 0.37)
	mat_obs.roughness = 0.88

	var m_tray := BoxMesh.new()
	m_tray.size = Vector3(float(grid_width) * MINI_CELL + 0.036, 0.004, float(grid_height) * MINI_CELL + 0.036)
	var m_slot := BoxMesh.new()
	m_slot.size = Vector3(MINI_CELL - 0.008, 0.002, MINI_CELL - 0.008)
	var m_floor := BoxMesh.new()
	m_floor.size = Vector3(MINI_CELL - 0.001, MINI_FLOOR_H, MINI_CELL - 0.001)
	var m_wall_ns := BoxMesh.new()
	m_wall_ns.size = Vector3(MINI_CELL, MINI_WALL_H, MINI_WALL_T)
	var m_wall_ew := BoxMesh.new()
	m_wall_ew.size = Vector3(MINI_WALL_T, MINI_WALL_H, MINI_CELL)
	var m_obs := BoxMesh.new()
	m_obs.size = Vector3(MINI_CELL * 0.86, MINI_OBS_H, MINI_CELL * 0.86)

	_mini_add_box(mini_root, "MiniTray", Vector3(0.0, -0.002, 0.0), m_tray, mat_tray)

	var obs_set: Dictionary = {}
	for oc in obstacle_cells:
		obs_set[oc] = true
		var op := _mini_cell_pos(oc)
		_mini_add_box(mini_root, "MiniObs_%d_%d" % [oc.x, oc.y], Vector3(op.x, MINI_OBS_H * 0.5, op.z), m_obs, mat_obs)

	# 1. Empty 9x9 grid slots
	for gx in grid_width:
		for gz in grid_height:
			var g := Vector2i(gx, gz)
			if cmap.has(g) or obs_set.has(g):
				continue
			var sp := _mini_cell_pos(g)
			_mini_add_box(mini_root, "MiniSlot_%d_%d" % [gx, gz], Vector3(sp.x, 0.001, sp.z), m_slot, mat_slot)

	# 2. Fixed surrounding rooms & center HB (macro floor + outer walls only, NO detail props)
	var fixed_groups: Array[Dictionary] = [
		{"tag": "HB", "cells": hub_cells, "mat": mat_floor_hb},
		{"tag": "EXIT", "cells": exit_cells, "mat": mat_floor_exit},
	]
	for lname in landmark_rooms:
		var larr: Array[Vector2i] = []
		for lc in landmark_rooms[lname]:
			larr.append(Vector2i(lc))
		fixed_groups.append({"tag": str(lname), "cells": larr, "mat": mat_floor_room})

	for fg in fixed_groups:
		var tag := str(fg["tag"])
		var fcells: Array = fg["cells"]
		var fmat: Material = fg["mat"]
		var fset: Dictionary = {}
		for c in fcells:
			fset[c] = true
		for c in fcells:
			var cp := _mini_cell_pos(c)
			_mini_add_box(mini_root, "MiniFloor_%s_%d_%d" % [tag, c.x, c.y], Vector3(cp.x, MINI_FLOOR_H * 0.5, cp.z), m_floor, fmat)
			for d in DIRS:
				if fset.has(c + Vector2i(DIR_VEC[d])):
					continue
				if not is_edge_passable(c, d, cmap):
					_mini_add_wall(mini_root, "MiniWall_%s_%d_%d_%s" % [tag, c.x, c.y, d], c, d, m_wall_ns, m_wall_ew, mat_wall_white)

	# 3. Placed polyomino / composite rooms (macro floor + outer walls only, NO interior detail props)
	for p in get_pieces():
		if not p.placed:
			continue
		var local_set := p.get_local_cell_set()
		for lc in p.cells:
			var wc: Vector2i = p.grid_pos + PieceScript.rotate_cell(lc, p.grid_rot)
			var cp := _mini_cell_pos(wc)
			_mini_add_box(mini_root, "MiniPieceFloor_%s_%d_%d" % [p.piece_id, wc.x, wc.y], Vector3(cp.x, MINI_FLOOR_H * 0.5, cp.z), m_floor, mat_floor_room)
			for ld in DIRS:
				if local_set.has(lc + Vector2i(DIR_VEC[ld])):
					continue
				var wd: String = PieceScript.rotate_dir(ld, p.grid_rot)
				if not is_edge_passable(wc, wd, cmap):
					_mini_add_wall(mini_root, "MiniPieceWall_%s_%d_%d_%s" % [p.piece_id, wc.x, wc.y, wd], wc, wd, m_wall_ns, m_wall_ew, mat_wall_white)
