class_name ProceduralRoomBuilder3D
extends RefCounted
## Pure data-driven 1900 liminal 3D whitebox room geometry builder.
## Consumes a RoomSpec-compatible Resource and builds zero-coplanarity whitebox
## architecture, anti-snag half-level stairs, double-height skylight arch ribs,
## three-state EdgeSeams, dual-state solidifiable light voxels, and 1900 props.

const CELL_SIZE := 2.4
const HALF_STEP := 1.6
const WALL_HEIGHT := 3.2
const INSET := 0.002

const WALL_THICK := 0.14
const FLOOR_THICK := 0.18
const CEIL_THICK := 0.14
const BASEBOARD_H := 0.14
const BASEBOARD_PROTRUSION := 0.015

const DIRS := ["N", "E", "S", "W"]
const DIR_VEC := {
	"N": Vector2i(0, -1),
	"E": Vector2i(1, 0),
	"S": Vector2i(0, 1),
	"W": Vector2i(-1, 0),
}

## Static shared material cache to prevent redundant allocations across pieces.
static var _mat_cache: Dictionary = {}


static func clear_material_cache() -> void:
	_mat_cache.clear()


## ── Material Helpers (Static Cached) ─────────────────────────────────────────

static func _get_matte_mat(key: String, col: Color, rough := 0.78, metallic := 0.0) -> StandardMaterial3D:
	var cache_key := "matte_%s" % key
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	_mat_cache[cache_key] = m
	return m


static func _get_emissive_mat(key: String, albedo: Color, emission: Color, energy := 1.35, rough := 0.42, metallic := 0.15) -> StandardMaterial3D:
	var cache_key := "emissive_%s" % key
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metallic
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	_mat_cache[cache_key] = m
	return m


static func _get_translucent_mat(
	key: String,
	albedo: Color,
	emission: Color,
	energy := 0.6,
	rough := 0.2,
	double_sided := false
) -> StandardMaterial3D:
	var cache_key := "trans_%s" % key
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = albedo
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[cache_key] = m
	return m


static func _palette() -> Dictionary:
	return {
		"stone_light": _get_matte_mat("stone_light", Color(0.74, 0.71, 0.64), 0.78, 0.0),
		"stone_warm": _get_matte_mat("stone_warm", Color(0.68, 0.64, 0.57), 0.80, 0.0),
		"stone_sunken": _get_matte_mat("stone_sunken", Color(0.42, 0.45, 0.47), 0.84, 0.0),
		"stone_sunken_alt": _get_matte_mat("stone_sunken_alt", Color(0.37, 0.40, 0.43), 0.86, 0.0),
		"stone_upper": _get_matte_mat("stone_upper", Color(0.76, 0.70, 0.60), 0.74, 0.0),
		"stone_curb": _get_matte_mat("stone_curb", Color(0.49, 0.47, 0.44), 0.85, 0.0),
		"wall_plaster": _get_matte_mat("wall_plaster", Color(0.78, 0.75, 0.69), 0.82, 0.0),
		"wall_dado": _get_matte_mat("wall_dado", Color(0.56, 0.52, 0.46), 0.78, 0.0),
		"baseboard": _get_matte_mat("baseboard", Color(0.32, 0.28, 0.25), 0.72, 0.05),
		"ceiling": _get_matte_mat("ceiling", Color(0.66, 0.64, 0.60), 0.86, 0.0),
		"cast_iron": _get_matte_mat("cast_iron", Color(0.19, 0.21, 0.24), 0.52, 0.62),
		"rail_steel": _get_matte_mat("rail_steel", Color(0.36, 0.39, 0.43), 0.44, 0.72),
		"rail_active": _get_emissive_mat("rail_active", Color(0.54, 0.62, 0.70), Color(0.45, 0.78, 0.96), 1.15, 0.36, 0.65),
		"brass": _get_matte_mat("brass", Color(0.76, 0.58, 0.24), 0.34, 0.82),
		"copper_plate": _get_matte_mat("copper_plate", Color(0.68, 0.36, 0.22), 0.42, 0.74),
		"pipe_idle": _get_matte_mat("pipe_idle", Color(0.58, 0.22, 0.16), 0.48, 0.55),
		"pipe_active": _get_emissive_mat("pipe_active", Color(0.78, 0.28, 0.18), Color(0.95, 0.38, 0.18), 1.45, 0.38, 0.45),
		"wire_idle": _get_matte_mat("wire_idle", Color(0.24, 0.54, 0.64), 0.38, 0.18),
		"wire_active": _get_emissive_mat("wire_active", Color(0.34, 0.82, 0.94), Color(0.24, 0.84, 0.98), 1.65, 0.28, 0.15),
		"porcelain": _get_matte_mat("porcelain", Color(0.84, 0.90, 0.92), 0.28, 0.05),
		"marble": _get_matte_mat("marble", Color(0.85, 0.83, 0.79), 0.46, 0.0),
		"walnut": _get_matte_mat("walnut", Color(0.31, 0.21, 0.14), 0.68, 0.0),
		"paper": _get_matte_mat("paper", Color(0.89, 0.86, 0.78), 0.88, 0.0),
		"crimson": _get_matte_mat("crimson", Color(0.62, 0.15, 0.15), 0.65, 0.05),
		"book_navy": _get_matte_mat("book_navy", Color(0.16, 0.24, 0.36), 0.76, 0.0),
		"book_ochre": _get_matte_mat("book_ochre", Color(0.62, 0.46, 0.18), 0.76, 0.0),
		"book_green": _get_matte_mat("book_green", Color(0.18, 0.34, 0.24), 0.76, 0.0),
		"glass_window": _get_translucent_mat("glass_window", Color(0.62, 0.76, 0.84, 0.32), Color(0.35, 0.50, 0.60), 0.18, 0.14, true),
		"glass_prism": _get_translucent_mat("glass_prism", Color(0.76, 0.92, 0.98, 0.52), Color(0.55, 0.85, 1.0), 0.55, 0.08, true),
		"skylight_beam": _get_translucent_mat("skylight_beam", Color(0.98, 0.84, 0.48, 0.14), Color(1.0, 0.86, 0.50), 0.75, 0.30, true),
		"virtual_shell": _get_translucent_mat("virtual_shell", Color(0.34, 0.72, 0.96, 0.34), Color(0.28, 0.76, 1.0), 0.95, 0.20, true),
		"virtual_frame": _get_emissive_mat("virtual_frame", Color(0.42, 0.82, 1.0), Color(0.30, 0.78, 1.0), 1.35, 0.30, 0.15),
		"solid_gold_stone": _get_matte_mat("solid_gold_stone", Color(0.84, 0.71, 0.42), 0.56, 0.18),
		"solid_gold_vein": _get_emissive_mat("solid_gold_vein", Color(0.96, 0.80, 0.38), Color(1.0, 0.82, 0.34), 1.30, 0.32, 0.35),
		"arc_glow": _get_emissive_mat("arc_glow", Color(0.92, 0.97, 1.0), Color(0.82, 0.94, 1.0), 1.85, 0.18, 0.0),
		"blueprint_glow": _get_emissive_mat("blueprint_glow", Color(0.22, 0.76, 0.92), Color(0.20, 0.82, 0.98), 1.25, 0.32, 0.10),
	}


## ── Primitive Geometry Builders (All Tagged whitebox_preserve=true) ──────────

static func _mark_preserve(node: Node) -> void:
	node.set_meta("whitebox_preserve", true)


static func _make_group(parent: Node, group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	_mark_preserve(g)
	parent.add_child(g)
	return g


static func _box_bounds(
	parent: Node,
	node_name: String,
	bmin: Vector3,
	bmax: Vector3,
	mat: Material,
	with_collision := true
) -> Node3D:
	var size := bmax - bmin
	if size.x <= 0.0005 or size.y <= 0.0005 or size.z <= 0.0005:
		return null
	var center := (bmin + bmax) * 0.5
	var bm := BoxMesh.new()
	bm.size = size
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = center
		_mark_preserve(body)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = bm
		if mat != null:
			mi.material_override = mat
		_mark_preserve(mi)
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)
		return body
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = center
	mi.mesh = bm
	if mat != null:
		mi.material_override = mat
	_mark_preserve(mi)
	parent.add_child(mi)
	return mi


static func _cylinder(
	parent: Node,
	node_name: String,
	pos: Vector3,
	top_r: float,
	bottom_r: float,
	height: float,
	mat: Material,
	rot_deg := Vector3.ZERO,
	segments := 12,
	with_collision := false
) -> Node3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = segments
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = pos
		body.rotation_degrees = rot_deg
		_mark_preserve(body)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = cm
		if mat != null:
			mi.material_override = mat
		_mark_preserve(mi)
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var cshape := CylinderShape3D.new()
		cshape.radius = maxf(top_r, bottom_r)
		cshape.height = height
		cs.shape = cshape
		body.add_child(cs)
		parent.add_child(body)
		return body
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.mesh = cm
	if mat != null:
		mi.material_override = mat
	_mark_preserve(mi)
	parent.add_child(mi)
	return mi


static func _prism(
	parent: Node,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	rot_deg := Vector3.ZERO
) -> MeshInstance3D:
	var pm := PrismMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.mesh = pm
	if mat != null:
		mi.material_override = mat
	_mark_preserve(mi)
	parent.add_child(mi)
	return mi


static func _collision_only_box(
	parent: Node,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	rot_rad := Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation = rot_rad
	_mark_preserve(body)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


static func _set_subtree_collision_enabled(node: Node, enabled: bool) -> void:
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not enabled
	for child in node.get_children():
		_set_subtree_collision_enabled(child, enabled)


static func _set_subtree_material(node: Node, mat: Material, meta_tag := "") -> void:
	if node is MeshInstance3D:
		if meta_tag.is_empty() or node.get_meta(meta_tag, false):
			(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_set_subtree_material(child, mat, meta_tag)


## ── Coordinate & Spec Normalization Helpers ──────────────────────────────────

static func _normalize_rot_steps(rot_steps: int) -> int:
	if abs(rot_steps) >= 4 and (rot_steps % 90) == 0:
		return posmod(rot_steps / 90, 4)
	return posmod(rot_steps, 4)


static func _rotate_cell_2d(c: Vector2i, steps: int) -> Vector2i:
	var s := _normalize_rot_steps(steps)
	match s:
		1:
			return Vector2i(-c.y, c.x)
		2:
			return Vector2i(-c.x, -c.y)
		3:
			return Vector2i(c.y, -c.x)
		_:
			return c


static func _rotate_dir(d: String, steps: int) -> String:
	var idx := DIRS.find(d)
	if idx < 0:
		return d
	return DIRS[(idx + _normalize_rot_steps(steps)) % 4]


static func _to_vec3i(val: Variant, fallback := Vector3i.ZERO) -> Vector3i:
	if val is Vector3i:
		return val as Vector3i
	if val is Vector2i:
		var v2 := val as Vector2i
		return Vector3i(v2.x, 0, v2.y)
	if val is Vector3:
		var v3 := val as Vector3
		return Vector3i(roundi(v3.x), roundi(v3.y), roundi(v3.z))
	if val is Dictionary:
		var d := val as Dictionary
		var lx := int(d.get("lx", d.get("x", fallback.x)))
		var lv := int(d.get("level", d.get("y", fallback.y)))
		var lz := int(d.get("lz", d.get("z", fallback.z)))
		return Vector3i(lx, lv, lz)
	return fallback


static func _spec_get(spec: Resource, prop_name: String, default_val: Variant) -> Variant:
	if spec == null:
		return default_val
	var v: Variant = spec.get(prop_name)
	return default_val if v == null else v


static func _get_cell_headroom(spec: Resource, cell: Vector3i) -> int:
	var hr: Variant = _spec_get(spec, "headroom", 1)
	if hr is int:
		return maxi(1, int(hr))
	if hr is float:
		return maxi(1, int(round(float(hr))))
	if hr is Dictionary:
		var hd := hr as Dictionary
		if hd.has(cell):
			return maxi(1, int(hd[cell]))
		var k3 := "%d,%d,%d" % [cell.x, cell.y, cell.z]
		if hd.has(k3):
			return maxi(1, int(hd[k3]))
		var v2 := Vector2i(cell.x, cell.z)
		if hd.has(v2):
			return maxi(1, int(hd[v2]))
	return 1


static func _cell_origin(cell: Vector3i) -> Vector3:
	return Vector3(float(cell.x) * CELL_SIZE, float(cell.y) * HALF_STEP, float(cell.z) * CELL_SIZE)


## ── Main Entry: build_piece_geometry ─────────────────────────────────────────

static func build_piece_geometry(piece: Node3D, spec: Resource) -> Dictionary:
	assert(piece != null, "ProceduralRoomBuilder3D.build_piece_geometry requires a valid piece Node3D")
	var pal := _palette()

	# Clean any previously generated groups on this piece.
	for old_name in ["Geometry", "EdgeSeams", "VirtualVoxels", "Props"]:
		var old_node := piece.get_node_or_null(old_name)
		if old_node != null:
			piece.remove_child(old_node)
			old_node.queue_free()

	var geo_root := _make_group(piece, "Geometry")
	var seams_root := _make_group(piece, "EdgeSeams")
	var virtual_root := _make_group(piece, "VirtualVoxels")
	var props_root := _make_group(piece, "Props")

	# Parse cells.
	var raw_cells: Variant = _spec_get(spec, "cells", [])
	var cells: Array[Vector3i] = []
	var cell_set: Dictionary = {}
	if raw_cells is Array:
		for item in raw_cells:
			var c := _to_vec3i(item)
			if not cell_set.has(c):
				cell_set[c] = true
				cells.append(c)

	# Parse light_anchors (default virtual cells).
	var raw_anchors: Variant = _spec_get(spec, "light_anchors", [])
	var anchor_set: Dictionary = {}
	if raw_anchors is Array:
		for item in raw_anchors:
			var vc := _to_vec3i(item)
			if item is Dictionary and (item as Dictionary).has("cell"):
				vc = _to_vec3i((item as Dictionary)["cell"])
			anchor_set[vc] = true
			if not cell_set.has(vc):
				cell_set[vc] = true
				cells.append(vc)
	elif raw_anchors is Dictionary:
		for k in (raw_anchors as Dictionary).keys():
			var vc := _to_vec3i(k)
			anchor_set[vc] = true
			if not cell_set.has(vc):
				cell_set[vc] = true
				cells.append(vc)

	# Parse vertical_links and record internal stair seam openings so walls don't block stairs.
	var raw_links: Variant = _spec_get(spec, "vertical_links", [])
	var stair_links: Array[Dictionary] = []
	var stair_open_edges: Dictionary = {}
	if raw_links is Array:
		for link in raw_links:
			var from_c := Vector3i.ZERO
			var to_c := Vector3i.ZERO
			var valid := false
			if link is Dictionary:
				var ld := link as Dictionary
				if ld.has("from") and ld.has("to"):
					from_c = _to_vec3i(ld["from"])
					to_c = _to_vec3i(ld["to"])
					valid = true
				elif ld.has("a") and ld.has("b"):
					from_c = _to_vec3i(ld["a"])
					to_c = _to_vec3i(ld["b"])
					valid = true
			elif link is Object:
				var lo := link as Object
				var lf: Variant = lo.get("from")
				var lt: Variant = lo.get("to")
				if lf != null and lt != null:
					from_c = _to_vec3i(lf)
					to_c = _to_vec3i(lt)
					valid = true
			if valid and abs(to_c.y - from_c.y) == 1:
				var lo_c := from_c if from_c.y < to_c.y else to_c
				var hi_c := to_c if from_c.y < to_c.y else from_c
				stair_links.append({"lo": lo_c, "hi": hi_c})
				var d2 := Vector2i(hi_c.x - lo_c.x, hi_c.z - lo_c.z)
				var dir_lo_to_hi := _vec2_to_dir(d2)
				var dir_hi_to_lo := _vec2_to_dir(-d2)
				if not dir_lo_to_hi.is_empty():
					stair_open_edges["%d,%d,%d,%s" % [lo_c.x, lo_c.y, lo_c.z, dir_lo_to_hi]] = true
					stair_open_edges["%d,%d,%d,%s" % [hi_c.x, hi_c.y, hi_c.z, dir_hi_to_lo]] = true

	var virtual_nodes: Dictionary = {}

	# 1. Build per-cell floors, curbs/balustrades/columns, ceilings, skylight arch ribs, and EdgeSeams.
	for c in cells:
		var hr := _get_cell_headroom(spec, c)
		if anchor_set.has(c):
			var vnode := _build_virtual_voxel(virtual_root, c, pal)
			virtual_nodes[c] = vnode
		else:
			_build_layered_cell(geo_root, c, hr, cell_set, stair_open_edges, pal)

		if hr >= 2:
			_build_atrium_arch_and_skylight(geo_root, c, hr, pal)

		# Corner posts for watertight zero-Z-fighting perimeters.
		if not anchor_set.has(c):
			_build_corner_posts(geo_root, c, hr, cell_set, pal)

		# Three-state EdgeSeams on all exposed perimeter edges.
		for d in DIRS:
			var dv: Vector2i = DIR_VEC[d]
			var nb := Vector3i(c.x + dv.x, c.y, c.z + dv.y)
			if cell_set.has(nb):
				continue
			var edge_key := "%d,%d,%d,%s" % [c.x, c.y, c.z, d]
			if stair_open_edges.has(edge_key):
				continue
			_build_edge_seam(seams_root, c, d, hr, pal)

	# 2. Build anti-snag half-level stairs for vertical_links.
	for idx in range(stair_links.size()):
		var sl: Dictionary = stair_links[idx]
		_build_half_level_stair(geo_root, idx, sl["lo"] as Vector3i, sl["hi"] as Vector3i, pal)

	# 3. Build 1900 liminal room props.
	var prop_nodes: Array[Node3D] = []
	var raw_props: Variant = _spec_get(spec, "props", [])
	var default_cell := cells[0] if not cells.is_empty() else Vector3i.ZERO
	if raw_props is Array:
		for idx in range((raw_props as Array).size()):
			var pdef: Variant = (raw_props as Array)[idx]
			var pnode := _build_prop(props_root, idx, pdef, default_cell, pal)
			if pnode != null:
				prop_nodes.append(pnode)

	return {
		"seams_root": seams_root,
		"virtual_nodes": virtual_nodes,
		"prop_nodes": prop_nodes,
	}


static func _vec2_to_dir(v: Vector2i) -> String:
	for d in DIRS:
		if DIR_VEC[d] == v:
			return d
	return ""


## ── Layered Floor, Sunken Curb, Elevated Railings & Columns, Ceilings ────────

static func _build_layered_cell(
	parent: Node,
	c: Vector3i,
	headroom: int,
	cell_set: Dictionary,
	stair_open_edges: Dictionary,
	pal: Dictionary
) -> void:
	var origin := _cell_origin(c)
	var cx := origin.x
	var fy := origin.y
	var cz := origin.z
	var half := CELL_SIZE * 0.5 - INSET
	var prefix := "C_%d_%d_%d" % [c.x, c.y, c.z]

	# Choose warm stone / terrazzo material with subtle level & checker variation.
	var checker := posmod(c.x + c.z, 2) == 0
	var floor_mat: Material
	if c.y < 0:
		floor_mat = pal["stone_sunken"] if checker else pal["stone_sunken_alt"]
	elif c.y > 0:
		floor_mat = pal["stone_upper"] if checker else pal["stone_light"]
	else:
		floor_mat = pal["stone_light"] if checker else pal["stone_warm"]

	# Primary floor slab.
	_box_bounds(
		parent,
		"%s_Floor" % prefix,
		Vector3(cx - half, fy - FLOOR_THICK, cz - half),
		Vector3(cx + half, fy, cz + half),
		floor_mat,
		true
	)

	# Terrazzo brass inlay border strip (inset 0.002m proud of floor for zero coplanarity).
	var inlay_half := half - 0.16
	_box_bounds(
		parent,
		"%s_FloorInlay" % prefix,
		Vector3(cx - inlay_half, fy + INSET, cz - inlay_half),
		Vector3(cx + inlay_half, fy + INSET + 0.006, cz + inlay_half),
		pal["stone_warm"] if checker else pal["stone_light"],
		false
	)

	# Ceiling slab (only for single-height cells; headroom >= 2 gets skylight coffer).
	if headroom == 1:
		var ceil_y := fy + WALL_HEIGHT
		_box_bounds(
			parent,
			"%s_Ceiling" % prefix,
			Vector3(cx - half, ceil_y, cz - half),
			Vector3(cx + half, ceil_y + CEIL_THICK, cz + half),
			pal["ceiling"],
			false
		)

	# Perimeter trims per exposed edge: 0.015m proud baseboard + level-specific details.
	var span := CELL_SIZE * 0.5 - WALL_THICK - INSET * 2.0
	for d in DIRS:
		var dv: Vector2i = DIR_VEC[d]
		var nb := Vector3i(c.x + dv.x, c.y, c.z + dv.y)
		if cell_set.has(nb):
			continue
		if stair_open_edges.has("%d,%d,%d,%s" % [c.x, c.y, c.z, d]):
			continue

		# 0.015m proud baseboard / dado skirt along interior face of wall plane.
		_build_edge_strip(
			parent,
			"%s_Baseboard_%s" % [prefix, d],
			cx,
			fy + INSET,
			cz,
			d,
			span,
			WALL_THICK + INSET,
			BASEBOARD_PROTRUSION,
			BASEBOARD_H,
			pal["baseboard"],
			false
		)

		# Level < 0 (sunken pump room): masonry retaining curb.
		if c.y < 0:
			_build_edge_strip(
				parent,
				"%s_PumpCurb_%s" % [prefix, d],
				cx,
				fy + INSET,
				cz,
				d,
				span,
				WALL_THICK + BASEBOARD_PROTRUSION + INSET * 2.0,
				0.08,
				0.18,
				pal["stone_curb"],
				true
			)

		# Level > 0 (elevated gallery): cast-iron guardrail accent inside edge.
		if c.y > 0:
			_build_elevated_balustrade(parent, "%s_Rail_%s" % [prefix, d], cx, fy, cz, d, span, pal)

	# Level > 0: base load-bearing columns descending to y = 0 where unsupported below.
	if c.y > 0 and not cell_set.has(Vector3i(c.x, c.y - 1, c.z)):
		var col_top := fy - FLOOR_THICK - INSET
		if col_top > 0.05:
			var off := CELL_SIZE * 0.5 - 0.24
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					var px := cx + float(sx) * off
					var pz := cz + float(sz) * off
					var col_name := "%s_SupportCol_%s%s" % [prefix, "W" if sx < 0 else "E", "N" if sz < 0 else "S"]
					_box_bounds(
						parent,
						"%s_Plinth" % col_name,
						Vector3(px - 0.14, INSET, pz - 0.14),
						Vector3(px + 0.14, minf(0.24, col_top), pz + 0.14),
						pal["stone_curb"],
						true
					)
					if col_top > 0.26:
						_cylinder(
							parent,
							col_name,
							Vector3(px, (0.24 + col_top) * 0.5, pz),
							0.085,
							0.095,
							col_top - 0.24 - INSET,
							pal["cast_iron"],
							Vector3.ZERO,
							10,
							true
						)


static func _build_edge_strip(
	parent: Node,
	strip_name: String,
	cx: float,
	y0: float,
	cz: float,
	dir: String,
	half_span: float,
	inward_offset: float,
	thickness: float,
	height: float,
	mat: Material,
	with_collision: bool
) -> Node3D:
	var half := CELL_SIZE * 0.5
	var y1 := y0 + height
	match dir:
		"N":
			var z0 := cz - half + inward_offset
			return _box_bounds(parent, strip_name, Vector3(cx - half_span, y0, z0), Vector3(cx + half_span, y1, z0 + thickness), mat, with_collision)
		"S":
			var z1 := cz + half - inward_offset
			return _box_bounds(parent, strip_name, Vector3(cx - half_span, y0, z1 - thickness), Vector3(cx + half_span, y1, z1), mat, with_collision)
		"W":
			var x0 := cx - half + inward_offset
			return _box_bounds(parent, strip_name, Vector3(x0, y0, cz - half_span), Vector3(x0 + thickness, y1, cz + half_span), mat, with_collision)
		"E":
			var x1 := cx + half - inward_offset
			return _box_bounds(parent, strip_name, Vector3(x1 - thickness, y0, cz - half_span), Vector3(x1, y1, cz + half_span), mat, with_collision)
	return null


static func _build_elevated_balustrade(
	parent: Node,
	prefix: String,
	cx: float,
	fy: float,
	cz: float,
	dir: String,
	half_span: float,
	pal: Dictionary
) -> void:
	var inward := WALL_THICK + BASEBOARD_PROTRUSION + 0.03
	# Top handrail at 0.92m and lower rail at 0.16m.
	_build_edge_strip(parent, "%s_TopBar" % prefix, cx, fy + 0.88, cz, dir, half_span, inward, 0.045, 0.045, pal["cast_iron"], false)
	_build_edge_strip(parent, "%s_BotBar" % prefix, cx, fy + 0.14, cz, dir, half_span, inward, 0.035, 0.035, pal["cast_iron"], false)
	# Brass cap strip on top of handrail.
	_build_edge_strip(parent, "%s_BrassCap" % prefix, cx, fy + 0.925 + INSET, cz, dir, half_span, inward + 0.005, 0.035, 0.016, pal["brass"], false)

	# 4 vertical cast-iron balusters.
	var half := CELL_SIZE * 0.5
	for i in range(4):
		var t := lerpf(-half_span + 0.12, half_span - 0.12, float(i) / 3.0)
		var pos := Vector3.ZERO
		match dir:
			"N":
				pos = Vector3(cx + t, fy + 0.51, cz - half + inward + 0.022)
			"S":
				pos = Vector3(cx + t, fy + 0.51, cz + half - inward - 0.022)
			"W":
				pos = Vector3(cx - half + inward + 0.022, fy + 0.51, cz + t)
			"E":
				pos = Vector3(cx + half - inward - 0.022, fy + 0.51, cz + t)
		_box_bounds(
			parent,
			"%s_Post_%d" % [prefix, i],
			pos - Vector3(0.016, 0.35, 0.016),
			pos + Vector3(0.016, 0.35, 0.016),
			pal["cast_iron"],
			false
		)


static func _build_corner_posts(
	parent: Node,
	c: Vector3i,
	headroom: int,
	cell_set: Dictionary,
	pal: Dictionary
) -> void:
	var origin := _cell_origin(c)
	var cx := origin.x
	var fy := origin.y
	var cz := origin.z
	var half := CELL_SIZE * 0.5
	var span := half - WALL_THICK - INSET
	var post_h := float(headroom) * WALL_HEIGHT - INSET * 2.0

	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var nb_x := Vector3i(c.x + sx, c.y, c.z)
			var nb_z := Vector3i(c.x, c.y, c.z + sz)
			var nb_xz := Vector3i(c.x + sx, c.y, c.z + sz)
			if cell_set.has(nb_x) and cell_set.has(nb_z) and cell_set.has(nb_xz):
				continue
			var x0 := (cx - half + INSET) if sx < 0 else (cx + span + INSET)
			var x1 := (cx - span - INSET) if sx < 0 else (cx + half - INSET)
			var z0 := (cz - half + INSET) if sz < 0 else (cz + span + INSET)
			var z1 := (cz - span - INSET) if sz < 0 else (cz + half - INSET)
			_box_bounds(
				parent,
				"Corner_%d_%d_%d_%s%s" % [c.x, c.y, c.z, "W" if sx < 0 else "E", "N" if sz < 0 else "S"],
				Vector3(x0, fy + INSET, z0),
				Vector3(x1, fy + post_h, z1),
				pal["wall_dado"],
				true
			)


## ── Double-Height Atrium Arch Ribs & Skylight (headroom == 2) ────────────────

static func _build_atrium_arch_and_skylight(parent: Node, c: Vector3i, headroom: int, pal: Dictionary) -> void:
	var origin := _cell_origin(c)
	var cx := origin.x
	var fy := origin.y
	var cz := origin.z
	var top_y := fy + float(headroom) * WALL_HEIGHT # 6.4m when headroom == 2
	var half := CELL_SIZE * 0.5 - WALL_THICK - 0.04
	var prefix := "Atrium_%d_%d_%d" % [c.x, c.y, c.z]
	var grp := _make_group(parent, prefix)

	# 4 corner cast-iron pilasters rising to springline (top_y - 1.1m).
	var spring_y := top_y - 1.15
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var px := cx + float(sx) * (half - 0.06)
			var pz := cz + float(sz) * (half - 0.06)
			_box_bounds(
				grp,
				"Pilaster_%s%s" % ["W" if sx < 0 else "E", "N" if sz < 0 else "S"],
				Vector3(px - 0.065, fy + 0.02, pz - 0.065),
				Vector3(px + 0.065, spring_y, pz + 0.065),
				pal["cast_iron"],
				false
			)

	# Overhead cast-iron arch ribs along X and Z (segmented haunch + crown beam).
	for sz in [-1, 1]:
		var rz := cz + float(sz) * (half - 0.06)
		# Horizontal tie beam + crown beam.
		_box_bounds(grp, "ArchCrownX_%d" % sz, Vector3(cx - half + 0.14, top_y - 0.24, rz - 0.055), Vector3(cx + half - 0.14, top_y - 0.06, rz + 0.055), pal["cast_iron"], false)
		_box_bounds(grp, "TieRodX_%d" % sz, Vector3(cx - half + 0.08, spring_y - 0.04, rz - 0.02), Vector3(cx + half - 0.08, spring_y, rz + 0.02), pal["brass"], false)
		# Diagonal haunch brackets.
		for sx in [-1, 1]:
			var haunch := _box_bounds(grp, "HaunchX_%d_%d" % [sz, sx], Vector3(-0.48, -0.05, -0.05), Vector3(0.48, 0.05, 0.05), pal["cast_iron"], false)
			if haunch != null:
				haunch.position = Vector3(cx + float(sx) * (half - 0.36), spring_y + 0.44, rz)
				haunch.rotation_degrees = Vector3(0.0, 0.0, float(-sx) * 42.0)

	for sx in [-1, 1]:
		var rx := cx + float(sx) * (half - 0.06)
		_box_bounds(grp, "ArchCrownZ_%d" % sx, Vector3(rx - 0.055, top_y - 0.24, cz - half + 0.14), Vector3(rx + 0.055, top_y - 0.06, cz + half - 0.14), pal["cast_iron"], false)

	# Skylight glass coffer frame & iron muntin mullions at 6.4m.
	var sky_y := top_y - 0.05
	var sky_half := half - 0.12
	_box_bounds(grp, "SkylightMullionX", Vector3(cx - sky_half, sky_y - 0.03, cz - 0.03), Vector3(cx + sky_half, sky_y + 0.03, cz + 0.03), pal["cast_iron"], false)
	_box_bounds(grp, "SkylightMullionZ", Vector3(cx - 0.028, sky_y - 0.026, cz - sky_half), Vector3(cx + 0.028, sky_y + 0.026, cz + sky_half), pal["cast_iron"], false)
	_box_bounds(grp, "SkylightGlass", Vector3(cx - sky_half + 0.04, sky_y + 0.03 + INSET, cz - sky_half + 0.04), Vector3(cx + sky_half - 0.04, sky_y + 0.055, cz + sky_half - 0.04), pal["glass_window"], false)

	# Warm golden skylight beam indicator sheets (crossed translucent shafts).
	var beam_h := top_y - fy - 0.9
	var beam_mid_y := fy + 0.55 + beam_h * 0.5
	var beam_a := _box_bounds(grp, "SkylightBeam_A", Vector3(-0.56, -beam_h * 0.5, -0.004), Vector3(0.56, beam_h * 0.5, 0.004), pal["skylight_beam"], false)
	if beam_a != null:
		beam_a.position = Vector3(cx, beam_mid_y, cz)
		beam_a.rotation_degrees = Vector3(6.0, 25.0, 4.0)
	var beam_b := _box_bounds(grp, "SkylightBeam_B", Vector3(-0.54, -(beam_h - 0.04) * 0.5, -0.003), Vector3(0.54, (beam_h - 0.04) * 0.5, 0.003), pal["skylight_beam"], false)
	if beam_b != null:
		beam_b.position = Vector3(cx, beam_mid_y + 0.01, cz)
		beam_b.rotation_degrees = Vector3(-4.0, 115.0, 6.0)


## ── Anti-Snag Half-Level Stairs (8 Visual Steps + 1 Smooth 33.7° Ramp) ───────

static func _build_half_level_stair(
	parent: Node,
	idx: int,
	lo_c: Vector3i,
	hi_c: Vector3i,
	pal: Dictionary
) -> void:
	var lo_origin := _cell_origin(lo_c)
	var stair_grp := _make_group(parent, "HalfStair_%d_%d_%d_%d" % [idx, lo_c.x, lo_c.y, lo_c.z])
	stair_grp.position = lo_origin

	# Determine horizontal travel direction (+Z in stair local space goes from lo -> hi).
	var d2 := Vector2i(hi_c.x - lo_c.x, hi_c.z - lo_c.z)
	var yaw := 0.0
	if d2 == Vector2i(0, 1):
		yaw = 0.0
	elif d2 == Vector2i(1, 0):
		yaw = PI * 0.5
	elif d2 == Vector2i(0, -1):
		yaw = PI
	elif d2 == Vector2i(-1, 0):
		yaw = -PI * 0.5
	stair_grp.rotation.y = yaw

	var run_len := CELL_SIZE # 2.4m
	var rise_h := HALF_STEP # 1.6m
	var stair_w := 1.64
	var half_w := stair_w * 0.5
	var step_count := 8
	var step_run := run_len / float(step_count) # 0.30m
	var step_rise := rise_h / float(step_count) # 0.20m
	var start_z := -run_len * 0.5

	# 8 cast-iron / marble visual steps (with_collision = false so feet never snag).
	for i in range(step_count):
		var z0 := start_z + float(i) * step_run + INSET
		var z1 := start_z + float(i + 1) * step_run - INSET
		var y_top := float(i + 1) * step_rise
		var y_bot := maxf(INSET, float(i) * step_rise - 0.04)
		# Cast-iron riser body.
		_box_bounds(
			stair_grp,
			"StepRiser_%d" % i,
			Vector3(-half_w, y_bot, z0),
			Vector3(half_w, y_top - 0.036, z1),
			pal["cast_iron"],
			false
		)
		# Honed marble tread cap.
		_box_bounds(
			stair_grp,
			"StepTread_%d" % i,
			Vector3(-half_w - 0.01, y_top - 0.034, z0 - 0.012),
			Vector3(half_w + 0.01, y_top, z1),
			pal["marble"],
			false
		)

	# 1 smooth physics ramp collider (atan2(1.6, 2.4) = 33.69° gentle slope, anti-snag!).
	var slope_angle := atan2(rise_h, run_len)
	var slope_len := sqrt(run_len * run_len + rise_h * rise_h)
	var ramp_thick := 0.16
	# Offset center perpendicular downward by ramp_thick * 0.5 so top surface matches exact line (0,0)->(run,rise).
	var normal_down := Vector3(0.0, -cos(slope_angle), sin(slope_angle)) * (ramp_thick * 0.5)
	var ramp_center := Vector3(0.0, rise_h * 0.5, 0.0) + normal_down
	_collision_only_box(
		stair_grp,
		"SmoothRampCol",
		ramp_center,
		Vector3(stair_w, ramp_thick, slope_len),
		Vector3(-slope_angle, 0.0, 0.0)
	)

	# Cast-iron side stringers and handrails on both sides.
	for sx in [-1, 1]:
		var rx := float(sx) * (half_w + 0.055)
		# Sloped cast-iron stringer beam.
		var stringer := _box_bounds(
			stair_grp,
			"Stringer_%s" % ("L" if sx < 0 else "R"),
			Vector3(-0.04, -0.11, -slope_len * 0.5),
			Vector3(0.04, 0.11, slope_len * 0.5),
			pal["cast_iron"],
			false
		)
		if stringer != null:
			stringer.position = Vector3(rx, rise_h * 0.5, 0.0)
			stringer.rotation = Vector3(-slope_angle, 0.0, 0.0)

		# Sloped handrail (0.88m above ramp) + brass cap.
		var rail := _box_bounds(
			stair_grp,
			"Handrail_%s" % ("L" if sx < 0 else "R"),
			Vector3(-0.032, -0.032, -slope_len * 0.5),
			Vector3(0.032, 0.032, slope_len * 0.5),
			pal["brass"],
			false
		)
		if rail != null:
			rail.position = Vector3(rx, rise_h * 0.5 + 0.88, 0.0)
			rail.rotation = Vector3(-slope_angle, 0.0, 0.0)

		# 4 vertical cast-iron balusters per side.
		for bi in range(4):
			var t := float(bi) / 3.0
			var bz := lerpf(start_z + 0.16, -start_z - 0.16, t)
			var by := lerpf(0.08, rise_h - 0.08, t)
			_box_bounds(
				stair_grp,
				"Baluster_%s_%d" % ["L" if sx < 0 else "R", bi],
				Vector3(rx - 0.018, by, bz - 0.018),
				Vector3(rx + 0.018, by + 0.86, bz + 0.018),
				pal["cast_iron"],
				false
			)


## ── Three-State EdgeSeam (Zero-Rebuild In-Place Toggle) ──────────────────────

static func _build_edge_seam(
	seams_root: Node,
	c: Vector3i,
	dir: String,
	headroom: int,
	pal: Dictionary
) -> Node3D:
	var seam := _make_group(seams_root, "Seam_%d_%d_%d_%s" % [c.x, c.y, c.z, dir])
	seam.set_meta("local_cell", c)
	seam.set_meta("local_dir", dir)
	seam.set_meta("headroom", headroom)

	# Position seam at the interior center of the cell edge; local -Z points outward through the seam.
	var origin := _cell_origin(c)
	var half := CELL_SIZE * 0.5
	var edge_pos := origin
	var yaw := 0.0
	match dir:
		"N":
			edge_pos += Vector3(0.0, 0.0, -half + INSET)
			yaw = 0.0
		"E":
			edge_pos += Vector3(half - INSET, 0.0, 0.0)
			yaw = -PI * 0.5
		"S":
			edge_pos += Vector3(0.0, 0.0, half - INSET)
			yaw = PI
		"W":
			edge_pos += Vector3(-half + INSET, 0.0, 0.0)
			yaw = PI * 0.5
	seam.position = edge_pos
	seam.rotation.y = yaw

	# In seam local space:
	#   X in [-span, +span] along edge width
	#   Y in [0, wall_h] upward from cell floor
	#   Z in [0, WALL_THICK] inward into cell (Z=0 is outer seam face, Z=WALL_THICK is inner wall face)
	var span := half - WALL_THICK - INSET * 2.0
	var wall_h := float(headroom) * WALL_HEIGHT - INSET * 2.0

	# 1. SolidWall (default visible, with collision).
	var solid_grp := _make_group(seam, "SolidWall")
	_box_bounds(
		solid_grp,
		"WallBody",
		Vector3(-span, INSET, 0.0),
		Vector3(span, wall_h, WALL_THICK),
		pal["wall_plaster"],
		true
	)
	_box_bounds(
		solid_grp,
		"DadoRail",
		Vector3(-span + INSET, 1.04, WALL_THICK + INSET),
		Vector3(span - INSET, 1.12, WALL_THICK + 0.018),
		pal["wall_dado"],
		false
	)
	solid_grp.visible = true

	# 2. WalkArch (default hidden, NO collision — cast-iron doorway arch decoration).
	var arch_grp := _make_group(seam, "WalkArch")
	var jamb_w := 0.16
	var open_h := 2.55
	_box_bounds(arch_grp, "JambL", Vector3(-span, INSET, 0.0), Vector3(-span + jamb_w, open_h - 0.14 - INSET, WALL_THICK + 0.02), pal["cast_iron"], false)
	_box_bounds(arch_grp, "JambR", Vector3(span - jamb_w, INSET, 0.0), Vector3(span, open_h - 0.14 - INSET, WALL_THICK + 0.02), pal["cast_iron"], false)
	_box_bounds(arch_grp, "Lintel", Vector3(-span, open_h + INSET, 0.0), Vector3(span, wall_h, WALL_THICK + 0.02), pal["wall_dado"], false)
	_box_bounds(arch_grp, "ArchBeam", Vector3(-span, open_h - 0.14, 0.0), Vector3(span, open_h, WALL_THICK + 0.035), pal["cast_iron"], false)
	_box_bounds(arch_grp, "BrassTrim", Vector3(-span + jamb_w + INSET, open_h - 0.165, WALL_THICK + 0.025), Vector3(span - jamb_w - INSET, open_h - 0.14 - INSET, WALL_THICK + 0.045), pal["brass"], false)
	_box_bounds(arch_grp, "ThresholdPlate", Vector3(-span + jamb_w, INSET, 0.0), Vector3(span - jamb_w, 0.010, WALL_THICK), pal["cast_iron"], false)
	arch_grp.visible = false

	# 3. HighDiffWindow (default hidden — lower solid parapet + upper iron grille glass, visible but impassable).
	var win_grp := _make_group(seam, "HighDiffWindow")
	var sill_h := 1.05
	var win_top := 2.65
	_box_bounds(win_grp, "LowerWall", Vector3(-span, INSET, 0.0), Vector3(span, sill_h, WALL_THICK), pal["wall_dado"], true)
	_box_bounds(win_grp, "SillCap", Vector3(-span, sill_h + INSET, -0.01), Vector3(span, sill_h + 0.06, WALL_THICK + 0.025), pal["stone_curb"], true)
	_box_bounds(win_grp, "UpperHeader", Vector3(-span, win_top + INSET, 0.0), Vector3(span, wall_h, WALL_THICK), pal["wall_plaster"], true)
	# Transparent glass pane + impassable window collider.
	_box_bounds(win_grp, "WindowGlass", Vector3(-span + 0.06, sill_h + 0.070, WALL_THICK * 0.42), Vector3(span - 0.06, win_top - 0.02, WALL_THICK * 0.58), pal["glass_window"], false)
	_collision_only_box(win_grp, "WindowBlockerCol", Vector3(0.0, (sill_h + win_top) * 0.5, WALL_THICK * 0.5), Vector3(span * 2.0, win_top - sill_h, WALL_THICK))
	# Cast-iron window grille bars (5 vertical + 2 horizontal).
	for vi in range(5):
		var gx := lerpf(-span + 0.12, span - 0.12, float(vi) / 4.0)
		_box_bounds(win_grp, "GrilleV_%d" % vi, Vector3(gx - 0.018, sill_h + 0.065, WALL_THICK * 0.25), Vector3(gx + 0.018, win_top - 0.01, WALL_THICK * 0.75), pal["cast_iron"], false)
	for hi in range(2):
		var gy := lerpf(sill_h + 0.48, win_top - 0.42, float(hi))
		_box_bounds(win_grp, "GrilleH_%d" % hi, Vector3(-span + 0.04, gy - 0.018, WALL_THICK * 0.28), Vector3(span - 0.04, gy + 0.018, WALL_THICK * 0.72), pal["cast_iron"], false)
	win_grp.visible = false
	_set_subtree_collision_enabled(win_grp, false)

	# 4. PipeFlange (rust-copper-red overhead water/steam pipe at floor + 2.65m).
	var pipe_grp := _make_group(seam, "PipeFlange")
	var pipe_y := 2.65
	var p_stub := _cylinder(pipe_grp, "PipeStub", Vector3(0.0, pipe_y, WALL_THICK + 0.16), 0.065, 0.065, 0.36, pal["pipe_idle"], Vector3(90.0, 0.0, 0.0), 12, false)
	p_stub.set_meta("network_indicator", true)
	var p_flange := _cylinder(pipe_grp, "FlangeRing", Vector3(0.0, pipe_y, WALL_THICK + 0.04), 0.115, 0.115, 0.045, pal["cast_iron"], Vector3(90.0, 0.0, 0.0), 12, false)
	_mark_preserve(p_flange)
	var p_band := _cylinder(pipe_grp, "PressureBand", Vector3(0.0, pipe_y, WALL_THICK + 0.24), 0.074, 0.074, 0.06, pal["pipe_idle"], Vector3(90.0, 0.0, 0.0), 12, false)
	p_band.set_meta("network_indicator", true)
	pipe_grp.visible = false

	# 5. WireConduit (cyan porcelain insulator + wire offset 0.06m from inner wall face).
	var wire_grp := _make_group(seam, "WireConduit")
	var wire_y := 2.30
	var wire_z := WALL_THICK + 0.06
	var w_line := _box_bounds(wire_grp, "ConduitWire", Vector3(-span + 0.08, wire_y - 0.014, wire_z - 0.014), Vector3(span - 0.08, wire_y + 0.014, wire_z + 0.014), pal["wire_idle"], false)
	if w_line != null:
		w_line.set_meta("network_indicator", true)
	for ii in [-1, 0, 1]:
		var ix := float(ii) * 0.55
		_cylinder(wire_grp, "Insulator_%d" % ii, Vector3(ix, wire_y, WALL_THICK + 0.03), 0.030, 0.038, 0.056, pal["porcelain"], Vector3(90.0, 0.0, 0.0), 10, false)
	wire_grp.visible = false

	# 6. RailJoint (iron-grey narrow-gauge rail fishplate at floor + 0.012m).
	var rail_grp := _make_group(seam, "RailJoint")
	var rail_y := 0.012
	var gauge_half := 0.34
	for sx in [-1, 1]:
		var rx := float(sx) * gauge_half
		var r_bar := _box_bounds(rail_grp, "RailBar_%s" % ("L" if sx < 0 else "R"), Vector3(rx - 0.024, rail_y, 0.0), Vector3(rx + 0.024, rail_y + 0.042, WALL_THICK + 0.42), pal["rail_steel"], false)
		if r_bar != null:
			r_bar.set_meta("network_indicator", true)
		_box_bounds(rail_grp, "Fishplate_%s" % ("L" if sx < 0 else "R"), Vector3(rx - 0.042, rail_y + 0.004, 0.02), Vector3(rx + 0.042, rail_y + 0.034, WALL_THICK + 0.14), pal["cast_iron"], false)
	_box_bounds(rail_grp, "SleeperTie", Vector3(-gauge_half - 0.14, INSET, WALL_THICK + 0.18), Vector3(gauge_half + 0.14, rail_y - INSET, WALL_THICK + 0.30), pal["walnut"], false)
	rail_grp.visible = false

	return seam


static func apply_seam_states(piece: Node3D, seam_states: Dictionary, anchor: Vector2i, rot_steps: int) -> void:
	if piece == null:
		return
	var seams_root := piece.get_node_or_null("EdgeSeams")
	if seams_root == null:
		return
	var pal := _palette()
	var steps := _normalize_rot_steps(rot_steps)

	for child in seams_root.get_children():
		if not (child is Node3D):
			continue
		var seam := child as Node3D
		if not seam.has_meta("local_cell") or not seam.has_meta("local_dir"):
			continue
		var lc: Vector3i = seam.get_meta("local_cell")
		var ldir: String = str(seam.get_meta("local_dir"))
		var w2 := anchor + _rotate_cell_2d(Vector2i(lc.x, lc.z), steps)
		var wdir := _rotate_dir(ldir, steps)

		var state_val: Variant = _lookup_seam_state(seam_states, w2.x, lc.y, w2.y, wdir)
		var mode := "solid"
		var has_pipe := false
		var pipe_active := false
		var has_wire := false
		var wire_active := false
		var has_rail := false
		var rail_active := false

		if state_val is String:
			mode = _normalize_seam_mode(str(state_val))
		elif state_val is Dictionary:
			var sd := state_val as Dictionary
			mode = _normalize_seam_mode(str(sd.get("mode", sd.get("state", sd.get("seam", "solid")))))
			has_pipe = bool(sd.get("pipe", sd.get("has_pipe", sd.get("pipe_connected", false))))
			pipe_active = bool(sd.get("pipe_active", sd.get("pipe_powered", sd.get("water_active", sd.get("steam_active", false)))))
			has_wire = bool(sd.get("wire", sd.get("has_wire", sd.get("wire_connected", false))))
			wire_active = bool(sd.get("wire_active", sd.get("wire_powered", sd.get("power_active", false))))
			has_rail = bool(sd.get("rail", sd.get("has_rail", sd.get("rail_connected", false))))
			rail_active = bool(sd.get("rail_active", sd.get("rail_powered", false)))
			if sd.has("networks") and sd["networks"] is Dictionary:
				var net := sd["networks"] as Dictionary
				has_pipe = has_pipe or bool(net.get("pipe", false))
				has_wire = has_wire or bool(net.get("wire", false))
				has_rail = has_rail or bool(net.get("rail", false))
			if sd.has("active_networks") and sd["active_networks"] is Array:
				var an := sd["active_networks"] as Array
				pipe_active = pipe_active or an.has("pipe")
				wire_active = wire_active or an.has("wire")
				rail_active = rail_active or an.has("rail")
			if pipe_active:
				has_pipe = true
			if wire_active:
				has_wire = true
			if rail_active:
				has_rail = true

		# In-place toggle of the 3 structural seam modes (zero node rebuild).
		var solid_node := seam.get_node_or_null("SolidWall") as Node3D
		var arch_node := seam.get_node_or_null("WalkArch") as Node3D
		var win_node := seam.get_node_or_null("HighDiffWindow") as Node3D

		var is_solid := (mode == "solid")
		var is_arch := (mode == "walk")
		var is_win := (mode == "window")

		if solid_node != null:
			solid_node.visible = is_solid
			_set_subtree_collision_enabled(solid_node, is_solid)
		if arch_node != null:
			arch_node.visible = is_arch
		if win_node != null:
			win_node.visible = is_win
			_set_subtree_collision_enabled(win_node, is_win)

		# In-place toggle of network conduits and emissive state.
		var pipe_node := seam.get_node_or_null("PipeFlange") as Node3D
		if pipe_node != null:
			pipe_node.visible = has_pipe
			if has_pipe:
				_set_subtree_material(pipe_node, pal["pipe_active"] if pipe_active else pal["pipe_idle"], "network_indicator")

		var wire_node := seam.get_node_or_null("WireConduit") as Node3D
		if wire_node != null:
			wire_node.visible = has_wire
			if has_wire:
				_set_subtree_material(wire_node, pal["wire_active"] if wire_active else pal["wire_idle"], "network_indicator")

		var rail_node := seam.get_node_or_null("RailJoint") as Node3D
		if rail_node != null:
			rail_node.visible = has_rail
			if has_rail:
				_set_subtree_material(rail_node, pal["rail_active"] if rail_active else pal["rail_steel"], "network_indicator")


static func _lookup_seam_state(seam_states: Dictionary, wx: int, level: int, wz: int, wdir: String) -> Variant:
	var k_comma := "%d,%d,%d,%s" % [wx, level, wz, wdir]
	if seam_states.has(k_comma):
		return seam_states[k_comma]
	var k_under := "%d_%d_%d_%s" % [wx, level, wz, wdir]
	if seam_states.has(k_under):
		return seam_states[k_under]
	var v3 := Vector3i(wx, level, wz)
	if seam_states.has(v3) and seam_states[v3] is Dictionary:
		var cell_dict := seam_states[v3] as Dictionary
		if cell_dict.has(wdir):
			return cell_dict[wdir]
	if level == 0:
		var k2 := "%d,%d,%s" % [wx, wz, wdir]
		if seam_states.has(k2):
			return seam_states[k2]
	return null


static func _normalize_seam_mode(raw: String) -> String:
	var m := raw.strip_edges().to_lower()
	match m:
		"walk", "arch", "walk_arch", "open", "door", "doorway", "pass":
			return "walk"
		"window", "high_diff", "high_diff_window", "grille", "view_only":
			return "window"
		_:
			return "solid"


## ── Solidifiable Light Dual-State Voxels (VirtualShell / SolidifiedCore) ─────

static func _build_virtual_voxel(virtual_root: Node, c: Vector3i, pal: Dictionary) -> Node3D:
	var vnode := _make_group(virtual_root, "Voxel_%d_%d_%d" % [c.x, c.y, c.z])
	vnode.position = _cell_origin(c)
	vnode.set_meta("local_cell", c)

	var half := CELL_SIZE * 0.5 - INSET * 2.0

	# 1. VirtualShell (default visible, NO collision — translucent cool-blue wireframe volume).
	var vshell := _make_group(vnode, "VirtualShell")
	_box_bounds(vshell, "VirtualDeck", Vector3(-half + 0.08, -0.06, -half + 0.08), Vector3(half - 0.08, -INSET, half - 0.08), pal["virtual_shell"], false)
	# Perimeter luminous edge frame rails.
	var r_t := 0.036
	_box_bounds(vshell, "FrameN", Vector3(-half, -0.06, -half), Vector3(half, 0.01, -half + r_t), pal["virtual_frame"], false)
	_box_bounds(vshell, "FrameS", Vector3(-half, -0.06, half - r_t), Vector3(half, 0.01, half), pal["virtual_frame"], false)
	_box_bounds(vshell, "FrameW", Vector3(-half, -0.06, -half + r_t + INSET), Vector3(-half + r_t, 0.01, half - r_t - INSET), pal["virtual_frame"], false)
	_box_bounds(vshell, "FrameE", Vector3(half - r_t, -0.06, -half + r_t + INSET), Vector3(half, 0.01, half - r_t - INSET), pal["virtual_frame"], false)
	# Corner vertical light-anchor ticks.
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var px := float(sx) * (half - 0.04)
			var pz := float(sz) * (half - 0.04)
			_box_bounds(vshell, "Tick_%d_%d" % [sx, sz], Vector3(px - 0.02, 0.02, pz - 0.02), Vector3(px + 0.02, 0.42, pz + 0.02), pal["virtual_frame"], false)
	vshell.visible = true

	# 2. SolidifiedCore (default hidden & collision disabled — warm-gold stone bridge/platform).
	var score := _make_group(vnode, "SolidifiedCore")
	_box_bounds(score, "SolidBridgeDeck", Vector3(-half, -FLOOR_THICK, -half), Vector3(half, 0.0, half), pal["solid_gold_stone"], true)
	# Warm-gold luminous inlay veins & brass edge curbs.
	_box_bounds(score, "GoldVeinX", Vector3(-half + 0.14, INSET, -0.045), Vector3(half - 0.14, INSET + 0.012, 0.045), pal["solid_gold_vein"], false)
	_box_bounds(score, "GoldVeinZ", Vector3(-0.042, INSET + 0.002, -half + 0.14), Vector3(0.042, INSET + 0.010, half - 0.14), pal["solid_gold_vein"], false)
	_box_bounds(score, "BrassCurbN", Vector3(-half + 0.02, INSET, -half + 0.02), Vector3(half - 0.02, 0.05, -half + 0.08), pal["brass"], false)
	_box_bounds(score, "BrassCurbS", Vector3(-half + 0.02, INSET, half - 0.08), Vector3(half - 0.02, 0.05, half - 0.02), pal["brass"], false)
	score.visible = false
	_set_subtree_collision_enabled(score, false)

	return vnode


static func apply_solid_state(piece: Node3D, solid_voxels: Dictionary, anchor: Vector2i, rot_steps: int) -> void:
	if piece == null:
		return
	var virtual_root := piece.get_node_or_null("VirtualVoxels")
	if virtual_root == null:
		return
	var steps := _normalize_rot_steps(rot_steps)

	for child in virtual_root.get_children():
		if not (child is Node3D):
			continue
		var vnode := child as Node3D
		if not vnode.has_meta("local_cell"):
			continue
		var lc: Vector3i = vnode.get_meta("local_cell")
		var w2 := anchor + _rotate_cell_2d(Vector2i(lc.x, lc.z), steps)
		var wv := Vector3i(w2.x, lc.y, w2.y)
		var is_solid := _is_voxel_solid(solid_voxels, wv)

		var vshell := vnode.get_node_or_null("VirtualShell") as Node3D
		var score := vnode.get_node_or_null("SolidifiedCore") as Node3D
		if vshell != null:
			vshell.visible = not is_solid
		if score != null:
			score.visible = is_solid
			_set_subtree_collision_enabled(score, is_solid)


static func _is_voxel_solid(solid_voxels: Dictionary, wv: Vector3i) -> bool:
	if solid_voxels.has(wv):
		return bool(solid_voxels[wv])
	var k3 := "%d,%d,%d" % [wv.x, wv.y, wv.z]
	if solid_voxels.has(k3):
		return bool(solid_voxels[k3])
	if wv.y == 0:
		var v2 := Vector2i(wv.x, wv.z)
		if solid_voxels.has(v2):
			return bool(solid_voxels[v2])
		var k2 := "%d,%d" % [wv.x, wv.z]
		if solid_voxels.has(k2):
			return bool(solid_voxels[k2])
	return false


## ── 1900 Liminal Room Props (No Pocket Watches, No Lanterns) ─────────────────

static func _build_prop(
	props_root: Node,
	idx: int,
	pdef: Variant,
	default_cell: Vector3i,
	pal: Dictionary
) -> Node3D:
	var kind := ""
	var cell := default_cell
	var offset := Vector3.ZERO
	var yaw_deg := 0.0
	var custom_name := ""

	if pdef is Dictionary:
		var pd := pdef as Dictionary
		kind = str(pd.get("kind", "")).strip_edges().to_lower()
		if pd.has("cell"):
			cell = _to_vec3i(pd["cell"], default_cell)
		if pd.has("offset") and pd["offset"] is Vector3:
			offset = pd["offset"] as Vector3
		if pd.has("yaw_deg"):
			yaw_deg = float(pd["yaw_deg"])
		elif pd.has("rot_y"):
			yaw_deg = rad_to_deg(float(pd["rot_y"]))
		elif pd.has("dir"):
			yaw_deg = _dir_to_yaw_deg(str(pd["dir"]))
		custom_name = str(pd.get("name", pd.get("id", "")))
	elif pdef is Object:
		var po := pdef as Object
		kind = str(po.get("kind") if po.get("kind") != null else "").strip_edges().to_lower()
		if po.get("cell") != null:
			cell = _to_vec3i(po.get("cell"), default_cell)
		if po.get("offset") is Vector3:
			offset = po.get("offset") as Vector3
		if po.get("yaw_deg") != null:
			yaw_deg = float(po.get("yaw_deg"))

	if kind.is_empty():
		return null

	var node_name := custom_name if not custom_name.is_empty() else "Prop_%d_%s" % [idx, kind]
	var prop := _make_group(props_root, node_name)
	prop.position = _cell_origin(cell) + offset
	prop.rotation_degrees.y = yaw_deg
	prop.set_meta("prop_kind", kind)
	prop.set_meta("local_cell", cell)

	match kind:
		"valve_wheel":
			_prop_valve_wheel(prop, pal)
		"pressure_gauge":
			_prop_pressure_gauge(prop, pal)
		"fuse_box":
			_prop_fuse_box(prop, pal)
		"brass_prism":
			_prop_brass_prism(prop, pal)
		"drafting_table":
			_prop_drafting_table(prop, pal)
		"minecart":
			_prop_minecart(prop, pal)
		"bookshelf":
			_prop_bookshelf(prop, pal)
		"arc_column":
			_prop_arc_column(prop, pal)
		"blueprint_pedestal":
			_prop_blueprint_pedestal(prop, pal)
		_:
			# Generic 1900 iron plinth fallback for unknown prop kinds.
			_box_bounds(prop, "GenericPlinth", Vector3(-0.24, INSET, -0.24), Vector3(0.24, 0.72, 0.24), pal["cast_iron"], true)

	return prop


static func _dir_to_yaw_deg(d: String) -> float:
	match d.to_upper():
		"N":
			return 0.0
		"E":
			return -90.0
		"S":
			return 180.0
		"W":
			return 90.0
		_:
			return 0.0


static func _prop_valve_wheel(prop: Node3D, pal: Dictionary) -> void:
	# Floor pipe flange, riser, valve manifold body, and spoked brass handwheel.
	_cylinder(prop, "FloorFlange", Vector3(0.0, 0.03, 0.0), 0.18, 0.20, 0.056, pal["cast_iron"], Vector3.ZERO, 12, true)
	_cylinder(prop, "RiserPipe", Vector3(0.0, 0.48, 0.0), 0.075, 0.075, 0.84, pal["pipe_idle"], Vector3.ZERO, 12, true)
	_box_bounds(prop, "ValveBody", Vector3(-0.14, 0.86, -0.11), Vector3(0.14, 1.08, 0.11), pal["cast_iron"], true)
	_cylinder(prop, "Stem", Vector3(0.0, 0.97, 0.17), 0.026, 0.026, 0.14, pal["brass"], Vector3(90.0, 0.0, 0.0), 10, false)
	var wheel := _make_group(prop, "BrassWheel")
	wheel.position = Vector3(0.0, 0.97, 0.25)
	_cylinder(wheel, "CenterHub", Vector3.ZERO, 0.045, 0.045, 0.05, pal["brass"], Vector3(90.0, 0.0, 0.0), 10, false)
	# 8-segment brass rim + 4 radial spokes.
	var rim_r := 0.22
	for i in range(8):
		var a := float(i) * TAU / 8.0
		var seg := _box_bounds(wheel, "Rim_%d" % i, Vector3(-0.088, -0.020, -0.020), Vector3(0.088, 0.020, 0.020), pal["brass"], false)
		if seg != null:
			seg.position = Vector3(cos(a) * rim_r, sin(a) * rim_r, 0.0)
			seg.rotation.z = a + PI * 0.5
	for i in range(4):
		var a := float(i) * PI * 0.25
		var sz_half := 0.014 - float(i) * 0.0015
		var sp := _box_bounds(wheel, "Spoke_%d" % i, Vector3(-rim_r + 0.02, -0.014 + float(i) * 0.001, -sz_half), Vector3(rim_r - 0.02, 0.014 - float(i) * 0.001, sz_half), pal["brass"], false)
		if sp != null:
			sp.rotation.z = a


static func _prop_pressure_gauge(prop: Node3D, pal: Dictionary) -> void:
	# Cast-iron stand, brass gauge casing, porcelain dial face, and crimson needle.
	_box_bounds(prop, "BasePlinth", Vector3(-0.16, INSET, -0.16), Vector3(0.16, 0.10, 0.16), pal["cast_iron"], true)
	_cylinder(prop, "StandPipe", Vector3(0.0, 0.64, 0.0), 0.042, 0.050, 1.08, pal["pipe_idle"], Vector3.ZERO, 10, true)
	_cylinder(prop, "BrassCasing", Vector3(0.0, 1.32, 0.0), 0.20, 0.20, 0.09, pal["brass"], Vector3(90.0, 0.0, 0.0), 16, false)
	_cylinder(prop, "DialFace", Vector3(0.0, 1.32, 0.048), 0.168, 0.168, 0.012, pal["porcelain"], Vector3(90.0, 0.0, 0.0), 16, false)
	var needle := _box_bounds(prop, "GaugeNeedle", Vector3(-0.010, 0.0, -0.006), Vector3(0.010, 0.13, 0.006), pal["crimson"], false)
	if needle != null:
		needle.position = Vector3(0.0, 1.32, 0.060)
		needle.rotation_degrees.z = -38.0
	_cylinder(prop, "TopReliefValve", Vector3(0.0, 1.56, 0.0), 0.024, 0.024, 0.09, pal["brass"], Vector3.ZERO, 8, false)


static func _prop_fuse_box(prop: Node3D, pal: Dictionary) -> void:
	# Heavy iron switchgear cabinet with brass knife-switch and 3 top porcelain insulators.
	_box_bounds(prop, "StandLegs", Vector3(-0.28, INSET, -0.14), Vector3(0.28, 0.78, 0.14), pal["cast_iron"], true)
	_box_bounds(prop, "CabinetBody", Vector3(-0.34, 0.78 + INSET, -0.18), Vector3(0.34, 1.62, 0.18), pal["cast_iron"], true)
	_box_bounds(prop, "PanelPlate", Vector3(-0.28, 0.86, 0.18 + INSET), Vector3(0.28, 1.54, 0.205), pal["wall_dado"], false)
	_box_bounds(prop, "CopperBusbar", Vector3(-0.22, 1.32, 0.21), Vector3(0.22, 1.37, 0.235), pal["copper_plate"], false)
	var lever := _box_bounds(prop, "KnifeSwitch", Vector3(-0.022, 0.0, -0.022), Vector3(0.022, 0.26, 0.022), pal["brass"], false)
	if lever != null:
		lever.position = Vector3(0.0, 1.04, 0.23)
		lever.rotation_degrees.x = 28.0
	for ii in [-1, 0, 1]:
		var ix := float(ii) * 0.18
		_cylinder(prop, "PorcelainInsulator_%d" % ii, Vector3(ix, 1.71, 0.0), 0.036, 0.054, 0.16, pal["porcelain"], Vector3.ZERO, 10, false)
		_cylinder(prop, "InsulatorCap_%d" % ii, Vector3(ix, 1.80, 0.0), 0.024, 0.024, 0.03, pal["wire_active"], Vector3.ZERO, 10, false)


static func _prop_brass_prism(prop: Node3D, pal: Dictionary) -> void:
	# Rotatable brass optical beam-splitter prism on stone plinth and brass yoke.
	_box_bounds(prop, "StoneBase", Vector3(-0.28, INSET, -0.28), Vector3(0.28, 0.18, 0.28), pal["stone_curb"], true)
	_cylinder(prop, "PedestalCol", Vector3(0.0, 0.56, 0.0), 0.10, 0.14, 0.74, pal["cast_iron"], Vector3.ZERO, 12, true)
	_cylinder(prop, "AzimuthRing", Vector3(0.0, 0.96, 0.0), 0.22, 0.22, 0.05, pal["brass"], Vector3.ZERO, 16, false)
	var turret := _make_group(prop, "PrismTurret")
	turret.position = Vector3(0.0, 0.99, 0.0)
	_box_bounds(turret, "YokeBase", Vector3(-0.20, INSET, -0.05), Vector3(0.20, 0.05, 0.05), pal["brass"], false)
	_box_bounds(turret, "YokeArmL", Vector3(-0.20, 0.05 + INSET, -0.04), Vector3(-0.15, 0.42, 0.04), pal["brass"], false)
	_box_bounds(turret, "YokeArmR", Vector3(0.15, 0.05 + INSET, -0.04), Vector3(0.20, 0.42, 0.04), pal["brass"], false)
	_prism(turret, "OpticalPrism", Vector3(0.0, 0.28, 0.0), Vector3(0.26, 0.34, 0.26), pal["glass_prism"], Vector3(0.0, 0.0, 0.0))


static func _prop_drafting_table(prop: Node3D, pal: Dictionary) -> void:
	# Architectural trestle drafting table with tilted board, blueprint sheet, and brass T-square.
	for sx in [-1, 1]:
		var lx := float(sx) * 0.62
		_box_bounds(prop, "LegFront_%d" % sx, Vector3(lx - 0.045, INSET, 0.28), Vector3(lx + 0.045, 0.86, 0.36), pal["walnut"], true)
		_box_bounds(prop, "LegBack_%d" % sx, Vector3(lx - 0.045, INSET, -0.36), Vector3(lx + 0.045, 0.98, -0.28), pal["walnut"], true)
	_box_bounds(prop, "CrossBrace", Vector3(-0.62, 0.24, -0.04), Vector3(0.62, 0.32, 0.04), pal["cast_iron"], false)
	var board_grp := _make_group(prop, "DraftingBoard")
	board_grp.position = Vector3(0.0, 0.95, 0.0)
	board_grp.rotation_degrees.x = 12.0
	_box_bounds(board_grp, "BoardSlab", Vector3(-0.78, -0.03, -0.48), Vector3(0.78, 0.03, 0.48), pal["walnut"], true)
	_box_bounds(board_grp, "BlueprintSheet", Vector3(-0.64, 0.03 + INSET, -0.36), Vector3(0.56, 0.038, 0.36), pal["paper"], false)
	_box_bounds(board_grp, "BrassTSquare", Vector3(-0.68, 0.040, -0.06), Vector3(0.46, 0.052, -0.01), pal["brass"], false)
	_box_bounds(board_grp, "Inkwell", Vector3(0.60, 0.03 + INSET, -0.34), Vector3(0.70, 0.11, -0.24), pal["cast_iron"], false)


static func _prop_minecart(prop: Node3D, pal: Dictionary) -> void:
	# Heavy cast-iron counterweight minecart on short narrow-gauge rail cradle.
	for sx in [-1, 1]:
		var rx := float(sx) * 0.34
		_box_bounds(prop, "ShortRail_%d" % sx, Vector3(rx - 0.025, INSET, -0.66), Vector3(rx + 0.025, 0.044, 0.66), pal["rail_steel"], false)
		for sz in [-1, 1]:
			_cylinder(prop, "Wheel_%d_%d" % [sx, sz], Vector3(rx, 0.16, float(sz) * 0.36), 0.12, 0.12, 0.055, pal["cast_iron"], Vector3(0.0, 0.0, 90.0), 12, false)
	_box_bounds(prop, "Chassis", Vector3(-0.40, 0.22, -0.54), Vector3(0.40, 0.30, 0.54), pal["cast_iron"], true)
	_box_bounds(prop, "HopperBody", Vector3(-0.46, 0.30 + INSET, -0.58), Vector3(0.46, 0.92, 0.58), pal["cast_iron"], true)
	# Stacked counterweight iron ingots protruding slightly above rim.
	_box_bounds(prop, "WeightIngot_A", Vector3(-0.34, 0.92 + INSET, -0.42), Vector3(-0.04, 1.06, 0.38), pal["rail_steel"], false)
	_box_bounds(prop, "WeightIngot_B", Vector3(0.04, 0.92 + INSET, -0.36), Vector3(0.34, 1.08, 0.42), pal["brass"], false)


static func _prop_bookshelf(prop: Node3D, pal: Dictionary) -> void:
	# Tall 1900 archival walnut bookcase with 5 shelves and bound ledger rows.
	var w := 1.36
	var hw := w * 0.5
	var h := 2.44
	var d := 0.38
	var hd := d * 0.5
	_box_bounds(prop, "BackPanel", Vector3(-hw, INSET, -hd), Vector3(hw, h, -hd + 0.04), pal["walnut"], true)
	_box_bounds(prop, "SideL", Vector3(-hw, INSET, -hd + 0.04 + INSET), Vector3(-hw + 0.06, h, hd), pal["walnut"], true)
	_box_bounds(prop, "SideR", Vector3(hw - 0.06, INSET, -hd + 0.04 + INSET), Vector3(hw, h, hd), pal["walnut"], true)
	_box_bounds(prop, "CrownMolding", Vector3(-hw - 0.04, h + INSET, -hd - 0.02), Vector3(hw + 0.04, h + 0.09, hd + 0.04), pal["walnut"], false)

	var book_mats: Array[Material] = [pal["crimson"], pal["book_navy"], pal["book_ochre"], pal["book_green"]]
	for si in range(5):
		var sy := 0.14 + float(si) * 0.46
		_box_bounds(prop, "Shelf_%d" % si, Vector3(-hw + 0.06 + INSET, sy, -hd + 0.045), Vector3(hw - 0.06 - INSET, sy + 0.036, hd - 0.01), pal["walnut"], false)
		# Ledger blocks on each shelf.
		for bi in range(4):
			var bx0 := -hw + 0.10 + float(bi) * 0.29
			var bh := 0.28 + float((si + bi) % 3) * 0.04
			var bm := book_mats[(si + bi) % book_mats.size()]
			_box_bounds(prop, "Ledger_%d_%d" % [si, bi], Vector3(bx0, sy + 0.038, -hd + 0.08), Vector3(bx0 + 0.25, sy + 0.038 + bh, hd - 0.06), bm, false)


static func _prop_arc_column(prop: Node3D, pal: Dictionary) -> void:
	# Tall 1900 industrial carbon-arc column with brass electrode arms and glowing arc core.
	_box_bounds(prop, "BasePlinth", Vector3(-0.28, INSET, -0.28), Vector3(0.28, 0.24, 0.28), pal["stone_curb"], true)
	_cylinder(prop, "ColumnShaft", Vector3(0.0, 1.32, 0.0), 0.09, 0.14, 2.14, pal["cast_iron"], Vector3.ZERO, 12, true)
	_cylinder(prop, "InsulatorCollar", Vector3(0.0, 2.44, 0.0), 0.13, 0.13, 0.10, pal["porcelain"], Vector3.ZERO, 12, false)
	# Twin brass electrode struts and glowing carbon-arc chamber.
	for sx in [-1, 1]:
		_box_bounds(prop, "ElectrodeArm_%d" % sx, Vector3(float(sx) * 0.14 - 0.025, 2.49, -0.025), Vector3(float(sx) * 0.14 + 0.025, 2.94, 0.025), pal["brass"], false)
	_cylinder(prop, "ArcCoreGlow", Vector3(0.0, 2.74, 0.0), 0.085, 0.085, 0.34, pal["arc_glow"], Vector3.ZERO, 12, false)
	_cylinder(prop, "TopCap", Vector3(0.0, 2.98, 0.0), 0.16, 0.19, 0.07, pal["cast_iron"], Vector3.ZERO, 12, false)


static func _prop_blueprint_pedestal(prop: Node3D, pal: Dictionary) -> void:
	# Stepped stone & iron lectern holding an etched copper-plate blueprint slab.
	_box_bounds(prop, "PlinthStep", Vector3(-0.42, INSET, -0.34), Vector3(0.42, 0.12, 0.34), pal["stone_curb"], true)
	_box_bounds(prop, "PedestalBody", Vector3(-0.32, 0.12 + INSET, -0.24), Vector3(0.32, 0.96, 0.24), pal["cast_iron"], true)
	var lectern := _make_group(prop, "LecternTop")
	lectern.position = Vector3(0.0, 1.00, 0.0)
	lectern.rotation_degrees.x = 18.0
	_box_bounds(lectern, "CopperPlate", Vector3(-0.38, -0.025, -0.28), Vector3(0.38, 0.025, 0.28), pal["copper_plate"], true)
	_box_bounds(lectern, "BlueprintEtching", Vector3(-0.32, 0.025 + INSET, -0.22), Vector3(0.32, 0.036, 0.22), pal["blueprint_glow"], false)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box_bounds(
				lectern,
				"BrassClamp_%d_%d" % [sx, sz],
				Vector3(float(sx) * 0.33 - 0.03, 0.026, float(sz) * 0.23 - 0.03),
				Vector3(float(sx) * 0.33 + 0.03, 0.052, float(sz) * 0.23 + 0.03),
				pal["brass"],
				false
			)
