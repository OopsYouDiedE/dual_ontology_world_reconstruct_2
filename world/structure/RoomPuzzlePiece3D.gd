@tool
class_name RoomPuzzlePiece3D
extends Node3D
## Arbitrary-shape terrain puzzle piece (basic Tetris polyomino or composite multi-shape room).
## Lives as a direct scene-owned child of RoomPuzzleBoard3D/Pieces so designers can click and
## edit any wall, pillar, ramp, or prop inside it directly in the 3D viewport without subscenes.

const DIRS := ["N", "E", "S", "W"]
const DIR_VEC := {
	"N": Vector2i(0, -1),
	"E": Vector2i(1, 0),
	"S": Vector2i(0, 1),
	"W": Vector2i(-1, 0),
}

@export var piece_id: String = "P1"
@export var display_name: String = "拼图块"
@export var structure_type: String = "corridor" ## corridor | gallery | junction | bridge | compound
@export var piece_color: Color = Color("38bdf8")

## Progressive discovery metadata:
##   unlocked_at_start = true  -> available in HB from the start of the level
##   unlocked_at_start = false -> must be discovered inside `discovery_room` during exploration
@export var unlocked_at_start: bool = true
@export var discovery_room: String = ""

## Arbitrary set of local grid cells (dx, dz) defining this piece's terrain footprint.
## Supports basic Tetris shapes (I, L, T, Z, O) AND arbitrary composite shapes!
@export var cells: Array[Vector2i] = [Vector2i(0, 0)]

## Optional local doorway whitelist ("lx,lz,DIR"). Empty = all perimeter edges auto-seam open.
@export var open_edges: Array[String] = []

@export var placed: bool = false
@export var grid_pos: Vector2i = Vector2i.ZERO
@export_enum("0:0", "90:90", "180:180", "270:270") var grid_rot: int = 0


static func rotate_cell(c: Vector2i, rot_deg: int) -> Vector2i:
	## Clockwise 90-deg rotation in XZ grid (+X = East, +Z = South).
	## Matches Godot Node3D rotation.y = -deg_to_rad(rot_deg).
	var steps := (posmod(rot_deg, 360) / 90) % 4
	var x := c.x
	var z := c.y
	match steps:
		1:
			return Vector2i(-z, x)
		2:
			return Vector2i(-x, -z)
		3:
			return Vector2i(z, -x)
		_:
			return Vector2i(x, z)


static func rotate_dir(d: String, rot_deg: int) -> String:
	var steps := (posmod(rot_deg, 360) / 90) % 4
	return DIRS[(DIRS.find(d) + steps) % 4]


func get_world_cells(at_pos: Vector2i = grid_pos, at_rot: int = grid_rot) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in cells:
		out.append(at_pos + rotate_cell(c, at_rot))
	return out


func get_world_open_edges(at_pos: Vector2i = grid_pos, at_rot: int = grid_rot) -> Dictionary:
	var out: Dictionary = {}
	for key in open_edges:
		var parts := str(key).split(",")
		if parts.size() != 3:
			continue
		var lc := Vector2i(int(parts[0]), int(parts[1]))
		var wc := at_pos + rotate_cell(lc, at_rot)
		var wd := rotate_dir(parts[2], at_rot)
		out["%d,%d,%s" % [wc.x, wc.y, wd]] = true
	return out


func get_local_cell_set() -> Dictionary:
	var s: Dictionary = {}
	for c in cells:
		s[c] = true
	return s


## Returns the auto-seam EdgeWall node for local cell `c` and local direction `d`, if present.
func get_edge_wall(c: Vector2i, d: String) -> Node3D:
	return get_node_or_null("EdgeWalls/Edge_%d_%d_%s" % [c.x, c.y, d]) as Node3D


func snapshot() -> Dictionary:
	var c_copy: Array[Vector2i] = []
	for c in cells:
		c_copy.append(c)
	return {
		"placed": placed,
		"grid_pos": grid_pos,
		"grid_rot": grid_rot,
		"cells": c_copy,
	}
