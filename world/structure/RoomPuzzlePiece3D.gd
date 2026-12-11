@tool
class_name RoomPuzzlePiece3D
extends Node3D
## Arbitrary-shape terrain puzzle piece (basic Tetris polyomino or composite multi-shape room).
## Lives as a direct scene-owned child of RoomPuzzleBoard3D/Pieces so designers can click and
## edit any wall, pillar, ramp, or prop inside it directly in the 3D viewport without subscenes.

const RoomSpecScript := preload("res://world/structure/rogue/RoomSpec.gd")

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

## Procedural roguelike room specification (multi-level 3D voxels, ports, light & props).
## When assigned, footprint, voxels, ports, and display name defer to `room_spec`.
@export var room_spec: RoomSpecScript = null
@export var spec_id: StringName = &""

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

## Runtime interactive mechanism switches (e.g., prism_turn = "left"|"right").
var switches: Dictionary = {}


static func rotate_cell(c: Vector2i, rot_deg: int) -> Vector2i:
	## Clockwise 90-deg rotation in XZ grid (+X = East, +Z = South).
	## Matches Godot Node3D rotation.y = -deg_to_rad(rot_deg).
	var steps := deg_to_rot_steps(rot_deg)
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
	var steps := deg_to_rot_steps(rot_deg)
	return DIRS[(DIRS.find(d) + steps) % 4]


static func deg_to_rot_steps(rot_deg: int) -> int:
	return int(floor(float(posmod(rot_deg, 360)) / 90.0)) % 4


func get_footprint_cells() -> Array[Vector2i]:
	if room_spec != null:
		var fp: Array[Vector2i] = room_spec.get_footprint_2d()
		if not fp.is_empty():
			return fp
	return cells


func get_world_cells(at_pos: Vector2i = grid_pos, at_rot: int = grid_rot) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var src_cells := get_footprint_cells()
	for c in src_cells:
		out.append(at_pos + rotate_cell(c, at_rot))
	return out


func get_world_voxels(at_pos: Vector2i = grid_pos, at_rot: int = grid_rot) -> Array[Vector3i]:
	if room_spec != null and not room_spec.cells.is_empty():
		return room_spec.get_world_cells(at_pos, deg_to_rot_steps(at_rot))
	var out: Array[Vector3i] = []
	for wc in get_world_cells(at_pos, at_rot):
		out.append(Vector3i(wc.x, 0, wc.y))
	return out


func get_world_ports(at_pos: Vector2i = grid_pos, at_rot: int = grid_rot) -> Array[Dictionary]:
	if room_spec != null:
		return room_spec.get_world_ports(at_pos, deg_to_rot_steps(at_rot))
	return []


func get_display_name() -> String:
	if room_spec != null and not room_spec.display_name.strip_edges().is_empty():
		return room_spec.display_name
	if not display_name.strip_edges().is_empty():
		return display_name
	return piece_id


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
	for c in get_footprint_cells():
		s[c] = true
	return s


## Returns the auto-seam EdgeWall node for local cell `c` and local direction `d`, if present.
func get_edge_wall(c: Vector2i, d: String) -> Node3D:
	return get_node_or_null("EdgeWalls/Edge_%d_%d_%s" % [c.x, c.y, d]) as Node3D


func snapshot() -> Dictionary:
	var c_copy: Array[Vector2i] = []
	for c in get_footprint_cells():
		c_copy.append(c)
	var resolved_spec_id: StringName = room_spec.spec_id if room_spec != null else spec_id
	return {
		"placed": placed,
		"grid_pos": grid_pos,
		"grid_rot": grid_rot,
		"cells": c_copy,
		"spec_id": resolved_spec_id,
	}
