@tool
class_name RoomPuzzleBoard3D
extends Node3D
## Free-Placement N×N Polyomino & Composite Terrain Puzzle Board (@tool Node3D).
## - Center-Hub 9×9 default layout with restricted HB doorways (`hub_open_edges`),
##   NW Corner EXIT, 3 Discovery Rooms (EastArchive, SouthVault, WestWorkshop),
##   and 4 symmetric inner-corner Obstacles.
## - Supports arbitrary-shape RoomPuzzlePiece3D children (Tetris I/L/T/Z/O + composite multi-shape rooms)
##   as well as procedural multi-level RoomSpec pieces solved via BoardNetworkSolver (4-Pass DAG).
## - Free placement at any valid (gx, gz) and 90° rotation with strict footprint collision checking.
## - Automatic terrain seam stitching: adjacent passable edges open automatically while sealed HB walls
##   and outer void/obstacle edges stay closed to prevent falling out or shortcutting.
## - Unplaced pieces stay hidden (`visible = false`, collision disabled) unless temporarily inspected in Editor.

signal board_state_changed(eval_result: Dictionary)
signal board_preview_changed(preview_eval: Dictionary)

const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")
const SolverScript := preload("res://world/structure/rogue/BoardNetworkSolver.gd")
const BuilderScript := preload("res://world/structure/rogue/ProceduralRoomBuilder3D.gd")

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
const MINI_LEVEL_STEP := 0.014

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

## Roguelike 4-Pass DAG solver configuration (when false, preserves legacy 2D mode).
@export var use_rogue_solver: bool = false
@export var fixed_voxels: Dictionary = {}
@export var exit_requirements: Dictionary = {
	"require_walk": true,
	"require_power": false,
	"require_water": false,
	"require_light_solid": false,
	"min_level": 0,
}

## Editor-only transient staging: temporarily show an unplaced piece north of the board for direct 3D editing.
var inspect_unplaced_id := ""
var last_eval: Dictionary = {}
var _mini_mat_cache: Dictionary = {}


func _ready() -> void:
	if not is_in_group(&"room_puzzle_boards"):
		add_to_group(&"room_puzzle_boards")
	apply_board_state()


func configure_from_run_data(run_data: Dictionary) -> void:
	if run_data.has("grid_size"):
		var gs := int(run_data["grid_size"])
		if gs > 0:
			grid_width = gs
			grid_height = gs
	if run_data.has("fixed_voxels") and run_data["fixed_voxels"] is Dictionary:
		fixed_voxels = (run_data["fixed_voxels"] as Dictionary).duplicate(true)
	if run_data.has("exit_requirements") and run_data["exit_requirements"] is Dictionary:
		exit_requirements = (run_data["exit_requirements"] as Dictionary).duplicate(true)
	if run_data.has("use_rogue_solver"):
		use_rogue_solver = bool(run_data["use_rogue_solver"])
	elif run_data.has("fixed_voxels"):
		use_rogue_solver = true

	var has_explicit_hub := run_data.has("hub_cells")
	var has_explicit_exit := run_data.has("exit_cells")
	var has_explicit_obs := run_data.has("obstacle_cells")
	var has_explicit_landmarks := run_data.has("landmark_rooms")

	if has_explicit_hub:
		hub_cells = _to_vec2i_array(run_data["hub_cells"])
	if has_explicit_exit:
		exit_cells = _to_vec2i_array(run_data["exit_cells"])
	if has_explicit_obs:
		obstacle_cells = _to_vec2i_array(run_data["obstacle_cells"])
	if has_explicit_landmarks and run_data["landmark_rooms"] is Dictionary:
		var next_lm: Dictionary = {}
		for lname in (run_data["landmark_rooms"] as Dictionary).keys():
			next_lm[str(lname)] = _to_vec2i_array((run_data["landmark_rooms"] as Dictionary)[lname])
		landmark_rooms = next_lm
	if run_data.has("hub_open_edges") and run_data["hub_open_edges"] is Array:
		var next_edges: Array[String] = []
		for e in (run_data["hub_open_edges"] as Array):
			next_edges.append(str(e))
		hub_open_edges = next_edges

	# Derive 2D fixed cell lists from fixed_voxels when not explicitly passed in run_data.
	if not fixed_voxels.is_empty() and (not has_explicit_hub or not has_explicit_exit or not has_explicit_obs or not has_explicit_landmarks):
		var d_hub: Array[Vector2i] = []
		var d_exit: Array[Vector2i] = []
		var d_obs: Array[Vector2i] = []
		var d_lm: Dictionary = {}
		var seen_hub: Dictionary = {}
		var seen_exit: Dictionary = {}
		var seen_obs: Dictionary = {}
		var seen_lm: Dictionary = {}

		for raw_key in fixed_voxels.keys():
			var fpos := SolverScript.parse_vkey(str(raw_key))
			var c2 := Vector2i(fpos.x, fpos.z)
			var fdata: Variant = fixed_voxels[raw_key]
			var region := str((fdata as Dictionary).get("region", "FIXED")) if fdata is Dictionary else "FIXED"
			match region:
				"HB":
					if not seen_hub.has(c2):
						seen_hub[c2] = true
						d_hub.append(c2)
				"EXIT":
					if not seen_exit.has(c2):
						seen_exit[c2] = true
						d_exit.append(c2)
				"OBSTACLE":
					if not seen_obs.has(c2):
						seen_obs[c2] = true
						d_obs.append(c2)
				"FIXED", "":
					pass
				_:
					if not d_lm.has(region):
						d_lm[region] = []
						seen_lm[region] = {}
					var lseen: Dictionary = seen_lm[region]
					if not lseen.has(c2):
						lseen[c2] = true
						(d_lm[region] as Array).append(c2)

		if not has_explicit_hub and not d_hub.is_empty():
			hub_cells = d_hub
		if not has_explicit_exit and not d_exit.is_empty():
			exit_cells = d_exit
		if not has_explicit_obs:
			obstacle_cells = d_obs
		if not has_explicit_landmarks and not d_lm.is_empty():
			landmark_rooms = d_lm


static func _to_vec2i_array(raw: Variant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if raw is Array:
		for item in (raw as Array):
			if item is Vector2i:
				out.append(item as Vector2i)
			elif item is Vector3i:
				var v3 := item as Vector3i
				out.append(Vector2i(v3.x, v3.z))
			elif item is Array and (item as Array).size() >= 2:
				var a := item as Array
				out.append(Vector2i(int(a[0]), int(a[1])))
	return out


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
	if absf(global_transform.basis.determinant()) < 1e-6:
		return Vector2i(-1, -1)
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
	return can_place_cells(piece.get_footprint_cells(), at_pos, at_rot, piece)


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


func preview_piece_placement(piece: RoomPuzzlePiece3D, anchor: Vector2i, rot_steps: int) -> Dictionary:
	var norm_steps := _normalize_rot_steps(rot_steps)
	var board_data := _build_solver_board_data(piece)
	var candidate := _piece_to_solver_dict(piece, anchor, norm_steps)
	var preview_eval: Dictionary = SolverScript.preview_placement(board_data, candidate)
	board_preview_changed.emit(preview_eval)
	return preview_eval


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
	if not can_place_cells(piece.get_footprint_cells(), at_pos, at_rot, piece):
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
	# Only assign scene owner to structural anchors (piece root, group containers, interactables);
	# never serialize transient procedural geometry/meshes/colliders into .tscn (prevents 59k-line bloat).
	if node is MeshInstance3D or node is CollisionShape3D or node is StaticBody3D or node is CPUParticles3D:
		return
	node.owner = root_owner
	for child in node.get_children():
		if child is MeshInstance3D or child is CollisionShape3D or child is StaticBody3D or child is CPUParticles3D:
			continue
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


## Preserves each CollisionObject3D's original collision_layer & collision_mask via node meta
## (_orig_collision_layer / _orig_collision_mask), and never forces collision open inside
## VirtualShell or hidden EdgeSeam / SolidifiedCore branches.
func _set_collision_enabled(node: Node, enabled: bool) -> void:
	_set_collision_enabled_recursive(node, enabled, false, true)


func _set_collision_enabled_recursive(node: Node, enabled: bool, preserve_shape_disabled: bool, is_root: bool) -> void:
	if not is_instance_valid(node):
		return

	var nname := String(node.name)
	var is_virtual_shell := (nname == "VirtualShell")
	var next_preserve := preserve_shape_disabled or is_virtual_shell or nname == "EdgeSeams" or nname == "VirtualVoxels"

	var effective_enabled := enabled
	if is_virtual_shell:
		effective_enabled = false
	elif effective_enabled and not is_root and node is Node3D and not (node as Node3D).visible:
		effective_enabled = false

	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		if not co.has_meta("_orig_collision_layer"):
			co.set_meta("_orig_collision_layer", co.collision_layer)
		if not co.has_meta("_orig_collision_mask"):
			co.set_meta("_orig_collision_mask", co.collision_mask)
		if effective_enabled:
			co.collision_layer = int(co.get_meta("_orig_collision_layer", 1))
			co.collision_mask = int(co.get_meta("_orig_collision_mask", 1))
		else:
			co.collision_layer = 0
			co.collision_mask = 0

	if node is CollisionShape3D:
		if not next_preserve:
			(node as CollisionShape3D).disabled = not effective_enabled

	for child in node.get_children():
		_set_collision_enabled_recursive(child, effective_enabled, next_preserve, false)


func _force_update_tree(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is Node3D and node.is_inside_tree():
		(node as Node3D).force_update_transform()
	for child in node.get_children():
		_force_update_tree(child)


static func _normalize_rot_steps(rot_val: int) -> int:
	if abs(rot_val) >= 4 and (rot_val % 90) == 0:
		return posmod(int(round(float(rot_val) / 90.0)), 4)
	return posmod(rot_val, 4)


func _piece_to_solver_dict(piece: PieceScript, anchor: Vector2i, rot_steps: int) -> Dictionary:
	if not is_instance_valid(piece):
		return {}
	var spec_val: Variant = piece.room_spec
	if spec_val == null:
		# Synthesize a level-0 spec dictionary so legacy 2D pieces also work in rogue solver mode.
		var vcells: Array[Vector3i] = []
		var local_set := piece.get_local_cell_set()
		for c2 in piece.get_footprint_cells():
			vcells.append(Vector3i(c2.x, 0, c2.y))
		var vports: Array[Dictionary] = []
		var open_set: Dictionary = {}
		for ek in piece.open_edges:
			open_set[str(ek)] = true
		for c2 in piece.get_footprint_cells():
			for d in DIRS:
				if local_set.has(c2 + Vector2i(DIR_VEC[d])):
					continue
				if not open_set.is_empty() and not open_set.has("%d,%d,%s" % [c2.x, c2.y, d]):
					continue
				vports.append({
					"lx": c2.x,
					"lz": c2.y,
					"level": 0,
					"dir": d,
					"mask": SolverScript.PORT_WALK,
					"net_role": "pass",
				})
		spec_val = {
			"cells": vcells,
			"ports": vports,
		}
	return {
		"piece_id": piece.piece_id,
		"spec": spec_val,
		"anchor": anchor,
		"rotation_steps": posmod(rot_steps, 4),
		"switches": piece.switches,
	}


func _build_fallback_fixed_voxels() -> Dictionary:
	var out: Dictionary = {}
	var hub_set: Dictionary = {}
	for c in hub_cells:
		hub_set[c] = true
	for c in hub_cells:
		var ports: Array[Dictionary] = []
		for d in DIRS:
			if hub_set.has(c + Vector2i(DIR_VEC[d])):
				continue
			if hub_open_edges.is_empty() or hub_open_edges.has("%d,%d,%s" % [c.x, c.y, d]):
				ports.append({"dir": d, "mask": SolverScript.PORT_WALK, "net_role": "pass"})
		out[SolverScript.vkey(c.x, 0, c.y)] = {"region": "HB", "ports": ports}

	var exit_set: Dictionary = {}
	for c in exit_cells:
		exit_set[c] = true
	for c in exit_cells:
		var ports: Array[Dictionary] = []
		for d in DIRS:
			if not exit_set.has(c + Vector2i(DIR_VEC[d])):
				ports.append({"dir": d, "mask": SolverScript.PORT_WALK, "net_role": "pass"})
		out[SolverScript.vkey(c.x, 0, c.y)] = {"region": "EXIT", "ports": ports}

	for c in obstacle_cells:
		out[SolverScript.vkey(c.x, 0, c.y)] = {"region": "OBSTACLE"}

	for lname in landmark_rooms.keys():
		var lcells: Array = landmark_rooms[lname]
		var lset: Dictionary = {}
		for lc in lcells:
			lset[Vector2i(lc)] = true
		for lc in lcells:
			var c2 := Vector2i(lc)
			var ports: Array[Dictionary] = []
			for d in DIRS:
				if not lset.has(c2 + Vector2i(DIR_VEC[d])):
					ports.append({"dir": d, "mask": SolverScript.PORT_WALK, "net_role": "pass"})
			out[SolverScript.vkey(c2.x, 0, c2.y)] = {"region": str(lname), "ports": ports}
	return out


func _build_solver_board_data(exclude_piece: PieceScript = null) -> Dictionary:
	var placed_list: Array = []
	for p in get_pieces():
		if p == exclude_piece or not p.placed:
			continue
		var steps := PieceScript.deg_to_rot_steps(p.grid_rot)
		placed_list.append(_piece_to_solver_dict(p, p.grid_pos, steps))
	var fv: Dictionary = fixed_voxels if not fixed_voxels.is_empty() else _build_fallback_fixed_voxels()
	return {
		"grid_size": maxi(grid_width, grid_height),
		"fixed_voxels": fv,
		"placed_pieces": placed_list,
		"exit_requirements": exit_requirements,
	}


## Adapts BoardNetworkSolver seam_states into the schema expected by ProceduralRoomBuilder3D.apply_seam_states.
static func _adapt_seam_states_for_builder(seam_states: Dictionary, rail_voxels: Dictionary) -> Dictionary:
	var adapted: Dictionary = {}
	for sk in seam_states.keys():
		var raw: Variant = seam_states[sk]
		if not (raw is Dictionary):
			adapted[sk] = raw
			continue
		var sd := raw as Dictionary
		var walk_open := bool(sd.get("walk_open", false))
		var visual_window := bool(sd.get("visual_window", false))
		var mode := "walk" if walk_open else ("window" if visual_window else "solid")
		var water_linked := bool(sd.get("water_linked", false))
		var water_active := bool(sd.get("water_active", false))
		var power_linked := bool(sd.get("power_linked", false))
		var power_active := bool(sd.get("power_active", false))
		var rail_linked := bool(sd.get("rail_linked", false))
		var rail_active := false
		if rail_linked:
			var sk_str := str(sk)
			var last_comma := sk_str.rfind(",")
			if last_comma > 0:
				rail_active = rail_voxels.has(sk_str.substr(0, last_comma))

		var entry := sd.duplicate(false)
		entry["mode"] = mode
		entry["pipe"] = water_linked or water_active
		entry["pipe_active"] = water_active
		entry["wire"] = power_linked or power_active
		entry["wire_active"] = power_active
		entry["rail"] = rail_linked
		entry["rail_active"] = rail_active
		adapted[sk] = entry
	return adapted


func _build_walkable_cell_map() -> Dictionary:
	## Maps Vector2i -> owner_tag ("HB" | "EXIT" | landmark_name | "PIECE:<id>")
	var cmap: Dictionary = {}
	for c in hub_cells:
		cmap[c] = "HB"
	for c in exit_cells:
		cmap[c] = "EXIT"
	for lname in landmark_rooms:
		for c in landmark_rooms[lname]:
			cmap[Vector2i(c)] = str(lname)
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


func _count_unlocked_pieces(pieces: Array[PieceScript], reached_set: Dictionary) -> int:
	var count := 0
	for p in pieces:
		if p.unlocked_at_start or p.placed:
			count += 1
		elif not p.discovery_room.is_empty() and reached_set.has(p.discovery_room):
			count += 1
	return count


## Applies all piece transforms, unplaced hiding, automatic terrain seam walls, and connectivity solver!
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

	var cmap := _build_walkable_cell_map()

	var placed_count := 0
	for p in pieces:
		if p.placed:
			placed_count += 1

	# 2. Rogue 4-Pass DAG Solver mode
	if use_rogue_solver:
		var board_data := _build_solver_board_data()
		var solve_res: Dictionary = SolverScript.solve(board_data)
		var seam_states: Dictionary = solve_res.get("seam_states", {})
		var solid_voxels: Dictionary = solve_res.get("solid_voxels", {})
		var rail_voxels: Dictionary = solve_res.get("rail_voxels", {})
		var walkable_voxels: Dictionary = solve_res.get("walkable_voxels", {})
		var reached_regions: Array = solve_res.get("reached_regions", [])

		var builder_seams := _adapt_seam_states_for_builder(seam_states, rail_voxels)

		# Apply in-place seam & solidifiable light bridge toggles on every placed RoomSpec piece.
		for p in pieces:
			if p.placed and p.room_spec != null:
				var rot_steps := PieceScript.deg_to_rot_steps(p.grid_rot)
				BuilderScript.apply_seam_states(p, builder_seams, p.grid_pos, rot_steps)
				BuilderScript.apply_solid_state(p, solid_voxels, p.grid_pos, rot_steps)
				_set_collision_enabled(p, true)
				_force_update_tree(p)
			elif p.room_spec == null:
				# Legacy EdgeWalls fallback for non-RoomSpec pieces mixed on a rogue board.
				var local_set := p.get_local_cell_set()
				for lc in p.get_footprint_cells():
					for ld in DIRS:
						if local_set.has(lc + Vector2i(DIR_VEC[ld])):
							continue
						var ew := p.get_edge_wall(lc, ld)
						if not is_instance_valid(ew):
							continue
						if not p.placed:
							ew.visible = true
							_set_collision_enabled(ew, false)
							continue
						var wc: Vector2i = p.grid_pos + PieceScript.rotate_cell(lc, p.grid_rot)
						var wd: String = PieceScript.rotate_dir(ld, p.grid_rot)
						var sk := SolverScript.skey(wc.x, 0, wc.y, wd)
						var connected := false
						if seam_states.has(sk) and seam_states[sk] is Dictionary:
							connected = bool((seam_states[sk] as Dictionary).get("walk_open", false))
						else:
							connected = is_edge_passable(wc, wd, cmap)
						ew.visible = not connected
						_set_collision_enabled(ew, not connected)

		# Update FixedRooms EdgeWalls using solver seam_states when available.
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
					var sk := SolverScript.skey(gx, 0, gz, wd)
					var connected := false
					if seam_states.has(sk) and seam_states[sk] is Dictionary:
						connected = bool((seam_states[sk] as Dictionary).get("walk_open", false))
					else:
						connected = is_edge_passable(Vector2i(gx, gz), wd, cmap)
					(child as Node3D).visible = not connected
					_set_collision_enabled(child, not connected)

		var reached_set: Dictionary = {}
		var reached_tags: Array[String] = []
		for r in reached_regions:
			var rs := str(r)
			reached_set[rs] = true
			reached_tags.append(rs)

		var unlocked_count := _count_unlocked_pieces(pieces, reached_set)

		var ev: Dictionary = solve_res.duplicate(false)
		ev["exit_reachable"] = bool(solve_res.get("exit_reachable", false))
		ev["placed_count"] = placed_count
		ev["unlocked_count"] = unlocked_count
		ev["total_pieces"] = pieces.size()
		ev["reached_tags"] = reached_tags
		ev["reached_cells"] = walkable_voxels.size()
		last_eval = ev
		rebuild_center_mini_map(cmap)
		board_state_changed.emit(ev)
		return ev

	# 3. Legacy 2D mode: Auto-open/close perimeter EdgeWalls on every placed piece
	for p in pieces:
		var local_set := p.get_local_cell_set()
		for lc in p.get_footprint_cells():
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
	var fixed_ew_grp_legacy := get_node_or_null("FixedRooms/EdgeWalls")
	if is_instance_valid(fixed_ew_grp_legacy):
		for child in fixed_ew_grp_legacy.get_children():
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

	var reached_tags_legacy: Array[String] = []
	var seen_tags: Dictionary = {}
	for vc in visited:
		var tag := str(cmap[vc])
		if not seen_tags.has(tag):
			seen_tags[tag] = true
			reached_tags_legacy.append(tag)
	reached_tags_legacy.sort()

	var ev_legacy := {
		"exit_reachable": exit_reachable,
		"reached_tags": reached_tags_legacy,
		"reached_cells": visited.size(),
		"placed_count": placed_count,
		"unlocked_count": _count_unlocked_pieces(pieces, seen_tags),
		"total_pieces": pieces.size(),
	}
	last_eval = ev_legacy
	rebuild_center_mini_map(cmap)
	board_state_changed.emit(ev_legacy)
	return ev_legacy


func _get_mini_mat(
	key: String,
	albedo: Color,
	rough := 0.85,
	emission := Color.BLACK,
	emission_energy := 0.0,
	alpha := 1.0
) -> StandardMaterial3D:
	if _mini_mat_cache.has(key):
		return _mini_mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(albedo.r, albedo.g, albedo.b, alpha)
	m.roughness = rough
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	_mini_mat_cache[key] = m
	return m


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


func _mini_add_wall(parent: Node3D, wname: String, g: Vector2i, dir: String, mesh_ns: BoxMesh, mesh_ew: BoxMesh, mat: Material, base_y := 0.0, wall_h := MINI_WALL_H) -> void:
	var cp := _mini_cell_pos(g)
	var half := MINI_CELL * 0.5
	var inset := MINI_WALL_T * 0.5
	var y := base_y + wall_h * 0.5
	match dir:
		"N":
			_mini_add_box(parent, wname, Vector3(cp.x, y, cp.z - half + inset), mesh_ns, mat)
		"S":
			_mini_add_box(parent, wname, Vector3(cp.x, y, cp.z + half - inset), mesh_ns, mat)
		"W":
			_mini_add_box(parent, wname, Vector3(cp.x - half + inset, y, cp.z), mesh_ew, mat)
		"E":
			_mini_add_box(parent, wname, Vector3(cp.x + half - inset, y, cp.z), mesh_ew, mat)


func _mini_add_edge_ribbon(
	parent: Node3D,
	rname: String,
	g: Vector2i,
	dir: String,
	y: float,
	inward_off: float,
	mesh_ns: BoxMesh,
	mesh_ew: BoxMesh,
	mat: Material
) -> void:
	var cp := _mini_cell_pos(g)
	var half := MINI_CELL * 0.5 - inward_off
	match dir:
		"N":
			_mini_add_box(parent, rname, Vector3(cp.x, y, cp.z - half), mesh_ns, mat)
		"S":
			_mini_add_box(parent, rname, Vector3(cp.x, y, cp.z + half), mesh_ns, mat)
		"W":
			_mini_add_box(parent, rname, Vector3(cp.x - half, y, cp.z), mesh_ew, mat)
		"E":
			_mini_add_box(parent, rname, Vector3(cp.x + half, y, cp.z), mesh_ew, mat)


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

	var mat_tray := _get_mini_mat("tray", Color(0.11, 0.14, 0.19), 0.88)
	var mat_slot := _get_mini_mat("slot", Color(0.17, 0.21, 0.28), 0.88)
	var mat_floor_room := _get_mini_mat("floor_room", Color(0.83, 0.85, 0.88), 0.86)
	var mat_floor_hb := _get_mini_mat("floor_hb", Color(0.68, 0.78, 0.88), 0.85)
	var mat_floor_exit := _get_mini_mat("floor_exit", Color(0.66, 0.85, 0.75), 0.85)
	var mat_wall_white := _get_mini_mat("wall_white", Color(0.96, 0.96, 0.94), 0.82)
	var mat_obs := _get_mini_mat("obs", Color(0.36, 0.34, 0.37), 0.88)

	var m_tray := BoxMesh.new()
	m_tray.size = Vector3(float(grid_width) * MINI_CELL + 0.036, 0.004, float(grid_height) * MINI_CELL + 0.036)
	var m_slot := BoxMesh.new()
	m_slot.size = Vector3(MINI_CELL - 0.008, 0.002, MINI_CELL - 0.008)
	var m_floor := BoxMesh.new()
	m_floor.size = Vector3(MINI_CELL - 0.001, MINI_FLOOR_H, MINI_CELL - 0.001)
	var m_obs := BoxMesh.new()
	m_obs.size = Vector3(MINI_CELL * 0.86, MINI_OBS_H, MINI_CELL * 0.86)

	var tray_y := -0.020 if use_rogue_solver else -0.002
	_mini_add_box(mini_root, "MiniTray", Vector3(0.0, tray_y, 0.0), m_tray, mat_tray)

	var obs_set: Dictionary = {}
	for oc in obstacle_cells:
		obs_set[oc] = true
		var op := _mini_cell_pos(oc)
		_mini_add_box(mini_root, "MiniObs_%d_%d" % [oc.x, oc.y], Vector3(op.x, tray_y + 0.002 + MINI_OBS_H * 0.5, op.z), m_obs, mat_obs)

	# Rogue layered 3D anti-noise mini-map rendering
	if use_rogue_solver and not last_eval.is_empty():
		_rebuild_rogue_mini_map(mini_root, obs_set, m_slot, m_floor, mat_slot, mat_floor_hb, mat_floor_exit, mat_wall_white, tray_y)
		return

	var m_wall_ns := BoxMesh.new()
	m_wall_ns.size = Vector3(MINI_CELL, MINI_WALL_H, MINI_WALL_T)
	var m_wall_ew := BoxMesh.new()
	m_wall_ew.size = Vector3(MINI_WALL_T, MINI_WALL_H, MINI_CELL)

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
		for lc in p.get_footprint_cells():
			var wc: Vector2i = p.grid_pos + PieceScript.rotate_cell(lc, p.grid_rot)
			var cp := _mini_cell_pos(wc)
			_mini_add_box(mini_root, "MiniPieceFloor_%s_%d_%d" % [p.piece_id, wc.x, wc.y], Vector3(cp.x, MINI_FLOOR_H * 0.5, cp.z), m_floor, mat_floor_room)
			for ld in DIRS:
				if local_set.has(lc + Vector2i(DIR_VEC[ld])):
					continue
				var wd: String = PieceScript.rotate_dir(ld, p.grid_rot)
				if not is_edge_passable(wc, wd, cmap):
					_mini_add_wall(mini_root, "MiniPieceWall_%s_%d_%d_%s" % [p.piece_id, wc.x, wc.y, wd], wc, wd, m_wall_ns, m_wall_ew, mat_wall_white)


func _rebuild_rogue_mini_map(
	mini_root: Node3D,
	obs_set: Dictionary,
	m_slot: BoxMesh,
	m_floor: BoxMesh,
	mat_slot: Material,
	mat_floor_hb: Material,
	mat_floor_exit: Material,
	mat_wall_white: Material,
	tray_y: float
) -> void:
	var solid_voxels: Dictionary = last_eval.get("solid_voxels", {})
	var virtual_voxels: Dictionary = last_eval.get("virtual_voxels", {})
	var solidified_anchors: Dictionary = last_eval.get("solidified_anchors", {})
	var seam_states: Dictionary = last_eval.get("seam_states", {})
	var light_segments: Array = last_eval.get("light_segments", [])

	# Level-stepped floor materials for instant -1 / 0 / +1 / +2 legibility
	var mat_lv_neg := _get_mini_mat("rogue_lv_neg", Color(0.45, 0.51, 0.58), 0.86)
	var mat_lv_0 := _get_mini_mat("rogue_lv_0", Color(0.82, 0.82, 0.78), 0.84)
	var mat_lv_1 := _get_mini_mat("rogue_lv_1", Color(0.90, 0.86, 0.76), 0.80)
	var mat_lv_2 := _get_mini_mat("rogue_lv_2", Color(0.96, 0.91, 0.78), 0.76)
	var mat_win_wall := _get_mini_mat("rogue_win_wall", Color(0.58, 0.76, 0.86), 0.25, Color(0.35, 0.56, 0.70), 0.25, 0.52)

	# Network ribbon materials (anti-noise: only connected/energized edges are drawn)
	var mat_pipe_linked := _get_mini_mat("rogue_pipe_linked", Color(0.62, 0.24, 0.18), 0.55)
	var mat_pipe_active := _get_mini_mat("rogue_pipe_active", Color(0.84, 0.30, 0.18), 0.35, Color(0.96, 0.38, 0.18), 1.35)
	var mat_wire_linked := _get_mini_mat("rogue_wire_linked", Color(0.22, 0.54, 0.66), 0.50)
	var mat_wire_active := _get_mini_mat("rogue_wire_active", Color(0.26, 0.84, 0.98), 0.30, Color(0.24, 0.86, 1.0), 1.55)
	var mat_rail_linked := _get_mini_mat("rogue_rail_linked", Color(0.46, 0.50, 0.56), 0.45)

	# Light solidification materials
	var mat_light_beam := _get_mini_mat("rogue_light_beam", Color(0.98, 0.84, 0.42), 0.25, Color(1.0, 0.84, 0.36), 1.65, 0.88)
	var mat_virtual_frame := _get_mini_mat("rogue_virtual_frame", Color(0.32, 0.78, 1.0), 0.25, Color(0.28, 0.76, 1.0), 1.15, 0.78)
	var mat_virtual_fill := _get_mini_mat("rogue_virtual_fill", Color(0.32, 0.76, 0.98), 0.25, Color(0.26, 0.72, 0.96), 0.45, 0.22)
	var mat_solid_gold := _get_mini_mat("rogue_solid_gold", Color(0.94, 0.77, 0.36), 0.42, Color(0.98, 0.80, 0.32), 0.85)

	var rogue_wall_h := MINI_WALL_H * 0.48
	var m_wall_ns := BoxMesh.new()
	m_wall_ns.size = Vector3(MINI_CELL, rogue_wall_h, MINI_WALL_T * 0.85)
	var m_wall_ew := BoxMesh.new()
	m_wall_ew.size = Vector3(MINI_WALL_T * 0.85, rogue_wall_h, MINI_CELL)
	var win_wall_h := rogue_wall_h * 0.55
	var m_win_ns := BoxMesh.new()
	m_win_ns.size = Vector3(MINI_CELL * 0.92, win_wall_h, MINI_WALL_T * 0.7)
	var m_win_ew := BoxMesh.new()
	m_win_ew.size = Vector3(MINI_WALL_T * 0.7, win_wall_h, MINI_CELL * 0.92)

	# Slender edge ribbon meshes
	var ribbon_len := MINI_CELL * 0.78
	var ribbon_t := 0.0055
	var ribbon_h := 0.0045
	var m_rib_ns := BoxMesh.new()
	m_rib_ns.size = Vector3(ribbon_len, ribbon_h, ribbon_t)
	var m_rib_ew := BoxMesh.new()
	m_rib_ew.size = Vector3(ribbon_t, ribbon_h, ribbon_len)

	# Virtual voxel wireframe meshes
	var m_vfill := BoxMesh.new()
	m_vfill.size = Vector3(MINI_CELL - 0.012, MINI_FLOOR_H * 0.6, MINI_CELL - 0.012)
	var m_vbar_ns := BoxMesh.new()
	m_vbar_ns.size = Vector3(MINI_CELL - 0.004, 0.005, 0.005)
	var m_vbar_ew := BoxMesh.new()
	m_vbar_ew.size = Vector3(0.005, 0.005, MINI_CELL - 0.004)

	var occupied_2d: Dictionary = {}
	var hub_set: Dictionary = {}
	for hc in hub_cells:
		hub_set[hc] = true
	var exit_set: Dictionary = {}
	for ec in exit_cells:
		exit_set[ec] = true

	# 1. Stepped-elevation solid voxels (level * 0.014m)
	for vk_raw in solid_voxels.keys():
		var vk := str(vk_raw)
		var pos := SolverScript.parse_vkey(vk)
		var g := Vector2i(pos.x, pos.z)
		occupied_2d[g] = true
		var y_base := float(pos.y) * MINI_LEVEL_STEP
		var cp := _mini_cell_pos(g)

		var fmat: Material
		if solidified_anchors.has(vk):
			fmat = mat_solid_gold
		elif hub_set.has(g) and pos.y == 0:
			fmat = mat_floor_hb
		elif exit_set.has(g):
			fmat = mat_floor_exit
		elif pos.y < 0:
			fmat = mat_lv_neg
		elif pos.y == 0:
			fmat = mat_lv_0
		elif pos.y == 1:
			fmat = mat_lv_1
		else:
			fmat = mat_lv_2

		_mini_add_box(mini_root, "MiniVoxel_%d_%d_%d" % [pos.x, pos.y, pos.z], Vector3(cp.x, y_base + MINI_FLOOR_H * 0.5, cp.z), m_floor, fmat)

		# Perimeter walls & connected/energized network edge ribbons
		for d in DIRS:
			var sk := "%s,%s" % [vk, d]
			if not seam_states.has(sk) or not (seam_states[sk] is Dictionary):
				continue
			var sd := seam_states[sk] as Dictionary
			var walk_open := bool(sd.get("walk_open", false))
			var visual_window := bool(sd.get("visual_window", false))
			if not walk_open:
				if visual_window:
					_mini_add_wall(mini_root, "MiniWin_%d_%d_%d_%s" % [pos.x, pos.y, pos.z, d], g, d, m_win_ns, m_win_ew, mat_win_wall, y_base, win_wall_h)
				else:
					_mini_add_wall(mini_root, "MiniWall_%d_%d_%d_%s" % [pos.x, pos.y, pos.z, d], g, d, m_wall_ns, m_wall_ew, mat_wall_white, y_base, rogue_wall_h)

			var rib_y := y_base + MINI_FLOOR_H + 0.0025
			if bool(sd.get("water_active", false)) or bool(sd.get("water_linked", false)):
				var pmat := mat_pipe_active if bool(sd.get("water_active", false)) else mat_pipe_linked
				_mini_add_edge_ribbon(mini_root, "MiniPipe_%d_%d_%d_%s" % [pos.x, pos.y, pos.z, d], g, d, rib_y, 0.006, m_rib_ns, m_rib_ew, pmat)
			if bool(sd.get("power_active", false)) or bool(sd.get("power_linked", false)):
				var wmat := mat_wire_active if bool(sd.get("power_active", false)) else mat_wire_linked
				_mini_add_edge_ribbon(mini_root, "MiniWire_%d_%d_%d_%s" % [pos.x, pos.y, pos.z, d], g, d, rib_y + 0.005, 0.011, m_rib_ns, m_rib_ew, wmat)
			if bool(sd.get("rail_linked", false)):
				_mini_add_edge_ribbon(mini_root, "MiniRail_%d_%d_%d_%s" % [pos.x, pos.y, pos.z, d], g, d, rib_y + 0.001, 0.016, m_rib_ns, m_rib_ew, mat_rail_linked)

	# 2. Unsolidified virtual voxels (translucent cool-blue frame)
	for vk_raw in virtual_voxels.keys():
		var vk := str(vk_raw)
		var pos := SolverScript.parse_vkey(vk)
		var g := Vector2i(pos.x, pos.z)
		occupied_2d[g] = true
		var y_base := float(pos.y) * MINI_LEVEL_STEP
		var cp := _mini_cell_pos(g)
		var half := MINI_CELL * 0.5 - 0.003

		_mini_add_box(mini_root, "MiniVirtFill_%d_%d_%d" % [pos.x, pos.y, pos.z], Vector3(cp.x, y_base + MINI_FLOOR_H * 0.35, cp.z), m_vfill, mat_virtual_fill)
		_mini_add_box(mini_root, "MiniVirtN_%d_%d_%d" % [pos.x, pos.y, pos.z], Vector3(cp.x, y_base + 0.004, cp.z - half), m_vbar_ns, mat_virtual_frame)
		_mini_add_box(mini_root, "MiniVirtS_%d_%d_%d" % [pos.x, pos.y, pos.z], Vector3(cp.x, y_base + 0.004, cp.z + half), m_vbar_ns, mat_virtual_frame)
		_mini_add_box(mini_root, "MiniVirtW_%d_%d_%d" % [pos.x, pos.y, pos.z], Vector3(cp.x - half, y_base + 0.004, cp.z), m_vbar_ew, mat_virtual_frame)
		_mini_add_box(mini_root, "MiniVirtE_%d_%d_%d" % [pos.x, pos.y, pos.z], Vector3(cp.x + half, y_base + 0.004, cp.z), m_vbar_ew, mat_virtual_frame)

	# 3. Empty grid slots on tray
	for gx in grid_width:
		for gz in grid_height:
			var g := Vector2i(gx, gz)
			if occupied_2d.has(g) or obs_set.has(g):
				continue
			var sp := _mini_cell_pos(g)
			_mini_add_box(mini_root, "MiniSlot_%d_%d" % [gx, gz], Vector3(sp.x, tray_y + 0.003, sp.z), m_slot, mat_slot)

	# 4. Warm-gold slender light beam ribbons for light_segments
	for i in range(light_segments.size()):
		var seg_raw: Variant = light_segments[i]
		if not (seg_raw is Dictionary):
			continue
		var seg := seg_raw as Dictionary
		var fv: Vector3i = seg.get("from", Vector3i.ZERO)
		var tv: Vector3i = seg.get("to", Vector3i.ZERO)
		var lv := int(seg.get("level", fv.y))
		var p0 := _mini_cell_pos(Vector2i(fv.x, fv.z))
		var p1 := _mini_cell_pos(Vector2i(tv.x, tv.z))
		var delta := p1 - p0
		var beam_len := delta.length()
		if beam_len < 0.001:
			continue
		var mid := (p0 + p1) * 0.5
		var y_beam := float(lv) * MINI_LEVEL_STEP + MINI_FLOOR_H + 0.012
		var m_beam := BoxMesh.new()
		if absf(delta.x) >= absf(delta.z):
			m_beam.size = Vector3(beam_len + MINI_CELL * 0.35, 0.004, 0.008)
		else:
			m_beam.size = Vector3(0.008, 0.004, beam_len + MINI_CELL * 0.35)
		_mini_add_box(mini_root, "MiniLightBeam_%d" % i, Vector3(mid.x, y_beam, mid.z), m_beam, mat_light_beam)
