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
	apply_board_state()


func grid_to_world(g: Vector2i) -> Vector3:
	var ox := (float(grid_width) - 1.0) * 0.5
	var oz := (float(grid_height) - 1.0) * 0.5
	return Vector3((float(g.x) - ox) * cell_size, 0.0, (float(g.y) - oz) * cell_size)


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
func can_place_piece(piece: PieceScript, at_pos: Vector2i, at_rot: int) -> bool:
	if not is_instance_valid(piece):
		return false
	var occupied: Dictionary = {}
	for other in get_pieces():
		if other == piece or not other.placed:
			continue
		for oc in other.get_world_cells():
			occupied[oc] = other.piece_id

	for wc in piece.get_world_cells(at_pos, at_rot):
		if not is_in_bounds(wc):
			return false
		if get_fixed_cell_kind(wc) != "":
			return false
		if occupied.has(wc):
			return false
	return true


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
	board_state_changed.emit(ev)
	return ev
