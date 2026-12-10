class_name RoomSpec
extends Resource
## Procedural roguelike room data model (1900 Liminal World-OS).
## Coordinate convention matches RoomPuzzlePiece3D:
##   +X = East, +Z = South, clockwise 90 deg rotation: (lx, lz) -> (-lz, lx).
##   Discrete elevation layers: level in {-1, 0, 1, 2} -> Y = level * HALF_STEP (-1.6 / 0.0 / +1.6 / +3.2m).

## Unified architectural module constants
const CELL_SIZE := 2.4
const HALF_STEP := 1.6
const WALL_HEIGHT := 3.2

## Cardinal directions matching RoomPuzzlePiece3D.DIRS / DIR_VEC
const DIRS: Array[String] = ["N", "E", "S", "W"]
const DIR_VEC := {
	"N": Vector2i(0, -1),
	"E": Vector2i(1, 0),
	"S": Vector2i(0, 1),
	"W": Vector2i(-1, 0),
}

## Unified port bitmask constants
const PORT_NONE := 0
const PORT_WALK := 1 << 0
const PORT_VISUAL := 1 << 1
const PORT_LIGHT := 1 << 2
const PORT_WATER := 1 << 3
const PORT_POWER := 1 << 4
const PORT_RAIL := 1 << 5

const VALID_LEVELS: Array[int] = [-1, 0, 1, 2]
const FORBIDDEN_PROP_KEYWORDS: Array[String] = [
	"怀表",
	"提灯",
	"pocket_watch",
	"pocket watch",
	"lantern",
]

@export var spec_id: StringName = &""
@export var display_name: String = ""
@export var archetype: StringName = &""
@export var stage_tier: int = 1
@export var weight: int = 10
@export var theme_color: Color = Color(0.55, 0.62, 0.72)

## Local 3D grid cells: Vector3i(lx, level, lz)
@export var cells: Array[Vector3i] = []

## Per-cell vertical clearance: "lx,level,lz" -> int (1 = 3.2m single height, 2 = 6.4m double atrium)
@export var headroom: Dictionary = {}

## Internal vertical transitions: { "from": Vector3i, "to": Vector3i, "kind": "stair"|"ramp"|"lift" }
@export var vertical_links: Array[Dictionary] = []

## Perimeter/boundary ports:
## { "lx": int, "lz": int, "level": int, "dir": String, "mask": int, "net_role": String }
## net_role: "pass" | "source" | "sink" | "valve" | "fuse_gate" | "prism"
@export var ports: Array[Dictionary] = []

## Light emitters: { "lx": int, "lz": int, "level": int, "dir": String, "range": int, "kind": "natural"|"arc_powered" }
@export var light_emitters: Array[Dictionary] = []

## Light anchors (virtual by default, solidified when illuminated):
## { "lx": int, "lz": int, "level": int, "virtual_by_default": bool }
@export var light_anchors: Array[Dictionary] = []

## 1900 liminal props (strictly no pocket watch or lantern):
## { "id": String, "kind": String, "lx": int, "lz": int, "level": int, "offset": Vector3, "label": String, "item_id": String }
@export var props: Array[Dictionary] = []


static func rotate_local_xz(lx: int, lz: int, rot_steps: int) -> Vector2i:
	var steps := posmod(rot_steps, 4)
	match steps:
		1:
			return Vector2i(-lz, lx)
		2:
			return Vector2i(-lx, -lz)
		3:
			return Vector2i(lz, -lx)
		_:
			return Vector2i(lx, lz)


static func rotate_dir(dir: String, rot_steps: int) -> String:
	var idx := DIRS.find(dir)
	if idx < 0:
		return dir
	return DIRS[posmod(idx + rot_steps, 4)]


static func opposite_dir(dir: String) -> String:
	var idx := DIRS.find(dir)
	if idx < 0:
		return dir
	return DIRS[(idx + 2) % 4]


func get_footprint_2d() -> Array[Vector2i]:
	var seen: Dictionary = {}
	var out: Array[Vector2i] = []
	for c in cells:
		var p := Vector2i(c.x, c.z)
		if not seen.has(p):
			seen[p] = true
			out.append(p)
	return out


func get_world_cells(anchor: Vector2i, rot_steps: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for c in cells:
		var r := rotate_local_xz(c.x, c.z, rot_steps)
		out.append(Vector3i(anchor.x + r.x, c.y, anchor.y + r.y))
	return out


func get_world_ports(anchor: Vector2i, rot_steps: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in ports:
		var lx := int(p.get("lx", 0))
		var lz := int(p.get("lz", 0))
		var level := int(p.get("level", 0))
		var r := rotate_local_xz(lx, lz, rot_steps)
		var wx := anchor.x + r.x
		var wz := anchor.y + r.y
		out.append({
			"wx": wx,
			"wz": wz,
			"level": level,
			"cell": Vector3i(wx, level, wz),
			"dir": rotate_dir(str(p.get("dir", "N")), rot_steps),
			"mask": int(p.get("mask", PORT_NONE)),
			"net_role": str(p.get("net_role", "pass")),
		})
	return out


func get_world_vertical_links(anchor: Vector2i, rot_steps: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for link in vertical_links:
		var from_v: Vector3i = link.get("from", Vector3i.ZERO)
		var to_v: Vector3i = link.get("to", Vector3i.ZERO)
		var rf := rotate_local_xz(from_v.x, from_v.z, rot_steps)
		var rt := rotate_local_xz(to_v.x, to_v.z, rot_steps)
		out.append({
			"from": Vector3i(anchor.x + rf.x, from_v.y, anchor.y + rf.y),
			"to": Vector3i(anchor.x + rt.x, to_v.y, anchor.y + rt.y),
			"kind": str(link.get("kind", "stair")),
		})
	return out


func get_world_light_emitters(anchor: Vector2i, rot_steps: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in light_emitters:
		var lx := int(e.get("lx", 0))
		var lz := int(e.get("lz", 0))
		var level := int(e.get("level", 0))
		var r := rotate_local_xz(lx, lz, rot_steps)
		var wx := anchor.x + r.x
		var wz := anchor.y + r.y
		out.append({
			"wx": wx,
			"wz": wz,
			"level": level,
			"cell": Vector3i(wx, level, wz),
			"dir": rotate_dir(str(e.get("dir", "N")), rot_steps),
			"range": int(e.get("range", 4)),
			"kind": str(e.get("kind", "natural")),
		})
	return out


func get_world_light_anchors(anchor: Vector2i, rot_steps: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in light_anchors:
		var lx := int(a.get("lx", 0))
		var lz := int(a.get("lz", 0))
		var level := int(a.get("level", 0))
		var r := rotate_local_xz(lx, lz, rot_steps)
		var wx := anchor.x + r.x
		var wz := anchor.y + r.y
		out.append({
			"wx": wx,
			"wz": wz,
			"level": level,
			"cell": Vector3i(wx, level, wz),
			"virtual_by_default": bool(a.get("virtual_by_default", true)),
		})
	return out


func validate_complexity() -> Dictionary:
	var errors: Array[String] = []

	if display_name.strip_edges().is_empty():
		errors.append("display_name is empty")

	for c in cells:
		if not VALID_LEVELS.has(c.y):
			errors.append("cell %s has invalid level %d (must be in -1..2)" % [str(c), c.y])

	for i in range(vertical_links.size()):
		var link: Dictionary = vertical_links[i]
		var from_v: Vector3i = link.get("from", Vector3i.ZERO)
		var to_v: Vector3i = link.get("to", Vector3i.ZERO)
		var delta := absi(to_v.y - from_v.y)
		if delta != 1:
			errors.append("vertical_link[%d] has |delta_level|=%d (must be 1)" % [i, delta])

	var mechanisms: Dictionary = {}
	for p in ports:
		var mask := int(p.get("mask", PORT_NONE))
		if (mask & PORT_WATER) != 0:
			mechanisms["water"] = true
		if (mask & PORT_POWER) != 0:
			mechanisms["power"] = true
		if (mask & PORT_RAIL) != 0:
			mechanisms["rail"] = true
		if (mask & PORT_LIGHT) != 0:
			mechanisms["light"] = true
	if not light_emitters.is_empty() or not light_anchors.is_empty():
		mechanisms["light"] = true

	var active_mechanisms: Array[String] = []
	for k in mechanisms.keys():
		active_mechanisms.append(str(k))
	if active_mechanisms.size() > 2:
		errors.append("active mechanism count %d exceeds limit 2: %s" % [active_mechanisms.size(), str(active_mechanisms)])

	var texts_to_check: Array[String] = [
		str(spec_id),
		display_name,
		str(archetype),
	]
	for prop in props:
		texts_to_check.append(str(prop.get("id", "")))
		texts_to_check.append(str(prop.get("kind", "")))
		texts_to_check.append(str(prop.get("label", "")))
		texts_to_check.append(str(prop.get("item_id", "")))

	for txt in texts_to_check:
		var low := txt.to_lower()
		for kw in FORBIDDEN_PROP_KEYWORDS:
			if low.contains(kw):
				errors.append("forbidden keyword '%s' found in '%s'" % [kw, txt])

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"active_mechanisms": active_mechanisms,
		"mechanism_count": active_mechanisms.size(),
	}


func to_dict() -> Dictionary:
	var cells_arr: Array = []
	for c in cells:
		cells_arr.append([c.x, c.y, c.z])

	var links_arr: Array = []
	for link in vertical_links:
		var from_v: Vector3i = link.get("from", Vector3i.ZERO)
		var to_v: Vector3i = link.get("to", Vector3i.ZERO)
		links_arr.append({
			"from": [from_v.x, from_v.y, from_v.z],
			"to": [to_v.x, to_v.y, to_v.z],
			"kind": str(link.get("kind", "stair")),
		})

	var props_arr: Array = []
	for prop in props:
		var off: Vector3 = prop.get("offset", Vector3.ZERO)
		props_arr.append({
			"id": str(prop.get("id", "")),
			"kind": str(prop.get("kind", "")),
			"lx": int(prop.get("lx", 0)),
			"lz": int(prop.get("lz", 0)),
			"level": int(prop.get("level", 0)),
			"offset": [off.x, off.y, off.z],
			"label": str(prop.get("label", "")),
			"item_id": str(prop.get("item_id", "")),
		})

	return {
		"spec_id": str(spec_id),
		"display_name": display_name,
		"archetype": str(archetype),
		"stage_tier": stage_tier,
		"weight": weight,
		"theme_color": [theme_color.r, theme_color.g, theme_color.b, theme_color.a],
		"cells": cells_arr,
		"headroom": headroom.duplicate(true),
		"vertical_links": links_arr,
		"ports": ports.duplicate(true),
		"light_emitters": light_emitters.duplicate(true),
		"light_anchors": light_anchors.duplicate(true),
		"props": props_arr,
	}


static func from_dict(d: Dictionary) -> RoomSpec:
	var spec: RoomSpec = new()
	spec.spec_id = StringName(str(d.get("spec_id", "")))
	spec.display_name = str(d.get("display_name", ""))
	spec.archetype = StringName(str(d.get("archetype", "")))
	spec.stage_tier = int(d.get("stage_tier", 1))
	spec.weight = int(d.get("weight", 10))

	var col_val: Variant = d.get("theme_color", Color(0.55, 0.62, 0.72))
	if col_val is Color:
		spec.theme_color = col_val
	elif col_val is Array and col_val.size() >= 3:
		var a := float(col_val[3]) if col_val.size() >= 4 else 1.0
		spec.theme_color = Color(float(col_val[0]), float(col_val[1]), float(col_val[2]), a)
	elif col_val is String:
		spec.theme_color = Color(col_val)

	var parsed_cells: Array[Vector3i] = []
	for item in d.get("cells", []):
		parsed_cells.append(_to_vec3i(item))
	spec.cells = parsed_cells

	var hr_val: Variant = d.get("headroom", {})
	if hr_val is Dictionary:
		spec.headroom = hr_val.duplicate(true)

	var parsed_links: Array[Dictionary] = []
	for item in d.get("vertical_links", []):
		if item is Dictionary:
			parsed_links.append({
				"from": _to_vec3i(item.get("from", Vector3i.ZERO)),
				"to": _to_vec3i(item.get("to", Vector3i.ZERO)),
				"kind": str(item.get("kind", "stair")),
			})
	spec.vertical_links = parsed_links

	var parsed_ports: Array[Dictionary] = []
	for item in d.get("ports", []):
		if item is Dictionary:
			parsed_ports.append(item.duplicate(true))
	spec.ports = parsed_ports

	var parsed_emitters: Array[Dictionary] = []
	for item in d.get("light_emitters", []):
		if item is Dictionary:
			parsed_emitters.append(item.duplicate(true))
	spec.light_emitters = parsed_emitters

	var parsed_anchors: Array[Dictionary] = []
	for item in d.get("light_anchors", []):
		if item is Dictionary:
			parsed_anchors.append(item.duplicate(true))
	spec.light_anchors = parsed_anchors

	var parsed_props: Array[Dictionary] = []
	for item in d.get("props", []):
		if item is Dictionary:
			parsed_props.append({
				"id": str(item.get("id", "")),
				"kind": str(item.get("kind", "")),
				"lx": int(item.get("lx", 0)),
				"lz": int(item.get("lz", 0)),
				"level": int(item.get("level", 0)),
				"offset": _to_vec3(item.get("offset", Vector3.ZERO)),
				"label": str(item.get("label", "")),
				"item_id": str(item.get("item_id", "")),
			})
	spec.props = parsed_props

	return spec


static func _to_vec3i(v: Variant) -> Vector3i:
	if v is Vector3i:
		return v
	if v is Array and v.size() >= 3:
		return Vector3i(int(v[0]), int(v[1]), int(v[2]))
	return Vector3i.ZERO


static func _to_vec3(v: Variant) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and v.size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ZERO
