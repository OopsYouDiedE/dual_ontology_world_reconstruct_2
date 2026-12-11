class_name ProceduralRoomBuilder3D
extends RefCounted
## Pure data-driven 1900 liminal 3D whitebox room geometry builder.
## Consumes a RoomSpec-compatible Resource and builds zero-coplanarity whitebox
## architecture, anti-snag half-level stairs, double-height skylight arch ribs,
## three-state EdgeSeams, dual-state solidifiable light voxels, and 1900 props.

@warning_ignore("shadowed_global_identifier")
const MonolithicStairBuilder := preload("res://levels/_shared/MonolithicStairBuilder.gd")

const CELL_SIZE := 2.4
const HALF_STEP := 1.6
const WALL_HEIGHT := 3.2
const INSET := 0.002

const WALL_THICK := 0.14
const FLOOR_THICK := 0.18
const CEIL_THICK := 0.14
const BASEBOARD_H := 0.14
const BASEBOARD_PROTRUSION := 0.015
const PIPE_CEIL_Y := 2.58
const PORT_WATER_BIT := 8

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


static func _get_pipe_flow_shader_mat() -> ShaderMaterial:
	var cache_key := "shader_pipe_flow_active"
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.68, 0.28, 0.18);
uniform vec3 pulse_color : source_color = vec3(0.18, 0.84, 0.98);
uniform float flow_speed = 1.45;
uniform float pulse_freq = 2.6;
uniform float emission_strength = 1.75;

void fragment() {
	float wave = 0.5 + 0.5 * sin((UV.y * pulse_freq - TIME * flow_speed) * 6.2831853);
	float pulse = smoothstep(0.58, 0.96, wave);
	ALBEDO = mix(base_color, pulse_color, pulse * 0.55);
	METALLIC = 0.62;
	ROUGHNESS = mix(0.38, 0.20, pulse);
	EMISSION = pulse_color * (0.32 + pulse * emission_strength);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_mat_cache[cache_key] = sm
	return sm


static func _get_light_bridge_deck_shader_mat() -> ShaderMaterial:
	var cache_key := "shader_light_bridge_deck"
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 core_cyan : source_color = vec3(0.42, 0.92, 1.0);
uniform vec3 edge_gold : source_color = vec3(1.0, 0.86, 0.45);
uniform float flow_speed = 1.15;

void fragment() {
	float edge_mask = smoothstep(0.32, 0.49, abs(UV.x - 0.5));
	float flow = 0.5 + 0.5 * sin((UV.y * 5.0 - TIME * flow_speed) * 6.2831853);
	float grid_x = smoothstep(0.88, 0.98, abs(sin(UV.x * 18.8495)));
	float grid_y = smoothstep(0.88, 0.98, abs(sin((UV.y * 4.0 - TIME * 0.35) * 6.2831853)));
	float lattice = max(grid_x, grid_y) * 0.45;
	vec3 col = mix(core_cyan, edge_gold, edge_mask * 0.72);
	ALBEDO = col;
	ALPHA = clamp(0.42 + edge_mask * 0.36 + lattice * 0.26 + flow * 0.10, 0.38, 0.86);
	ROUGHNESS = 0.14;
	METALLIC = 0.10;
	EMISSION = col * (1.45 + flow * 0.75 + lattice * 1.10 + edge_mask * 0.85);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_mat_cache[cache_key] = sm
	return sm


static func _get_light_bridge_edge_shader_mat() -> ShaderMaterial:
	var cache_key := "shader_light_bridge_edge"
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, cull_disabled;

uniform vec3 cyan_col : source_color = vec3(0.56, 0.96, 1.0);
uniform vec3 gold_col : source_color = vec3(1.0, 0.88, 0.44);

void fragment() {
	float pulse = 0.5 + 0.5 * sin((UV.y * 3.5 - TIME * 1.8) * 6.2831853);
	vec3 col = mix(cyan_col, gold_col, pulse * 0.55);
	ALBEDO = col;
	ALPHA = 0.88;
	ROUGHNESS = 0.12;
	EMISSION = col * (2.2 + pulse * 1.35);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_mat_cache[cache_key] = sm
	return sm


static func _get_tar_seep_mat() -> StandardMaterial3D:
	var cache_key := "tar_seep_gloss"
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#030305")
	m.roughness = 0.04
	m.metallic = 0.20
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.03
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat_cache[cache_key] = m
	return m


static func _get_tar_wet_rim_mat() -> StandardMaterial3D:
	var cache_key := "tar_wet_rim"
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.04, 0.045, 0.06, 0.54)
	m.roughness = 0.03
	m.metallic = 0.24
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.02
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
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
		"valve_red": _get_matte_mat("valve_red", Color(0.78, 0.14, 0.12), 0.34, 0.35),
		"copper_plate": _get_matte_mat("copper_plate", Color(0.68, 0.36, 0.22), 0.42, 0.74),
		"pipe_idle": _get_matte_mat("pipe_idle", Color(0.60, 0.24, 0.16), 0.44, 0.62),
		"pipe_active": _get_pipe_flow_shader_mat(),
		"pipe_flow_active": _get_pipe_flow_shader_mat(),
		"wire_idle": _get_matte_mat("wire_idle", Color(0.075, 0.082, 0.098), 0.68, 0.12),
		"wire_active": _get_emissive_mat("wire_active", Color(0.10, 0.11, 0.13), Color(0.92, 0.68, 0.22), 0.42, 0.48, 0.18),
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
		"solid_gold_stone": _get_matte_mat("solid_gold_stone", Color(0.88, 0.76, 0.46), 0.48, 0.22),
		"solid_gold_vein": _get_emissive_mat("solid_gold_vein", Color(1.0, 0.86, 0.44), Color(1.0, 0.84, 0.36), 2.35, 0.24, 0.35),
		"arc_glow": _get_emissive_mat("arc_glow", Color(0.92, 0.97, 1.0), Color(0.82, 0.94, 1.0), 1.85, 0.18, 0.0),
		"blueprint_glow": _get_emissive_mat("blueprint_glow", Color(0.22, 0.76, 0.92), Color(0.20, 0.82, 0.98), 1.25, 0.32, 0.10),
		"tar_seep": _get_tar_seep_mat(),
		"tar_wet_rim": _get_tar_wet_rim_mat(),
		"tar_mote": _get_translucent_mat("tar_mote", Color(0.02, 0.022, 0.032, 0.90), Color(0.05, 0.06, 0.09), 0.35, 0.14, false),
		"light_bridge_deck": _get_light_bridge_deck_shader_mat(),
		"light_bridge_edge": _get_light_bridge_edge_shader_mat(),
		"light_bridge_mote": _get_translucent_mat("light_bridge_mote", Color(0.62, 0.96, 1.0, 0.78), Color(0.50, 0.92, 1.0), 2.1, 0.15, false),
		"chasm_abyss": _get_matte_mat("chasm_abyss", Color(0.028, 0.048, 0.088), 0.92, 0.05),
		"black_needle": _get_matte_mat("black_needle", Color(0.04, 0.04, 0.05), 0.38, 0.15),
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
		var body_mi := MeshInstance3D.new()
		body_mi.name = "Mesh"
		body_mi.mesh = bm
		if mat != null:
			body_mi.material_override = mat
		_mark_preserve(body_mi)
		body.add_child(body_mi)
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
		var body_mi := MeshInstance3D.new()
		body_mi.name = "Mesh"
		body_mi.mesh = cm
		if mat != null:
			body_mi.material_override = mat
		_mark_preserve(body_mi)
		body.add_child(body_mi)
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
		return posmod(int(round(float(rot_steps) / 90.0)), 4)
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
	for old_name in ["Geometry", "EdgeSeams", "VirtualVoxels", "Props", "WaterPipeNetwork"]:
		var old_node := piece.get_node_or_null(old_name)
		if old_node != null:
			piece.remove_child(old_node)
			old_node.queue_free()

	var geo_root := _make_group(piece, "Geometry")
	var seams_root := _make_group(piece, "EdgeSeams")
	var virtual_root := _make_group(piece, "VirtualVoxels")
	var props_root := _make_group(piece, "Props")
	var water_pipe_root := _make_group(piece, "WaterPipeNetwork")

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
	var is_light_bridge_room := str(_spec_get(spec, "archetype", "")) == "light_bridge"

	# 1. Build per-cell floors, curbs/balustrades/columns, ceilings, skylight arch ribs, and EdgeSeams.
	for c in cells:
		var hr := _get_cell_headroom(spec, c)
		var is_open_bridge_cell := anchor_set.has(c) or (is_light_bridge_room and c.y >= 2)
		if anchor_set.has(c):
			var vnode := _build_virtual_voxel(virtual_root, c, pal)
			virtual_nodes[c] = vnode
		else:
			_build_layered_cell(geo_root, c, hr, cell_set, stair_open_edges, pal, is_open_bridge_cell)

		if hr >= 2:
			_build_atrium_arch_and_skylight(geo_root, c, hr, pal)

		# Corner posts for watertight zero-Z-fighting perimeters (skip tall solid posts on open bridge chasm cells).
		if not anchor_set.has(c) and not is_open_bridge_cell:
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
			_build_edge_seam(seams_root, c, d, hr, pal, is_open_bridge_cell)

	# 1b. Build wet-glossy outer black tar seepage puddles & restrained slow floating motes along outer wall roots.
	_build_outer_tar_seepage(geo_root, cells, anchor_set, cell_set, stair_open_edges, is_light_bridge_room, pal)

	# 2. Build anti-snag half-level stairs for vertical_links.
	for idx in range(stair_links.size()):
		var sl: Dictionary = stair_links[idx]
		_build_half_level_stair(geo_root, idx, sl["lo"] as Vector3i, sl["hi"] as Vector3i, pal)

	# 2b. Build continuous overhead water pipe network (SurfaceTool + hangers) for rooms with PORT_WATER.
	_build_internal_water_pipe_network(water_pipe_root, spec, cells, pal)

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
	pal: Dictionary,
	is_open_bridge_cell := false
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
	if is_open_bridge_cell:
		floor_mat = pal["chasm_abyss"] if abs(c.z) > 0 else pal["stone_sunken"]
	elif c.y < 0:
		floor_mat = pal["stone_sunken"] if checker else pal["stone_sunken_alt"]
	elif c.y > 0:
		floor_mat = pal["stone_upper"] if checker else pal["stone_light"]
	else:
		floor_mat = pal["stone_light"] if checker else pal["stone_warm"]

	# Primary floor slab (for open bridge flanking cells c.z != 0, lower floor down into the dark chasm so sides drop away!).
	if is_open_bridge_cell and abs(c.z) > 0:
		var chasm_y := fy - 3.6
		_box_bounds(
			parent,
			"%s_ChasmDropFloor" % prefix,
			Vector3(cx - half, chasm_y - FLOOR_THICK, cz - half),
			Vector3(cx + half, chasm_y, cz + half),
			pal["chasm_abyss"],
			true
		)
		# Slim bridge pier pylon rising from the chasm floor to support the light bridge edge
		_box_bounds(
			parent,
			"%s_ChasmPier" % prefix,
			Vector3(cx - 0.18, chasm_y, cz - 0.18),
			Vector3(cx + 0.18, fy - 0.16, cz + 0.18),
			pal["cast_iron"],
			false
		)
		_box_bounds(
			parent,
			"%s_ChasmPierCap" % prefix,
			Vector3(cx - 0.24, fy - 0.16, cz - 0.24),
			Vector3(cx + 0.24, fy - 0.04, cz + 0.24),
			pal["brass"],
			false
		)
		return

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

	# Ceiling slab (only for single-height non-bridge cells; open bridge cells remain open to the abyss/sky).
	if headroom == 1 and not is_open_bridge_cell:
		var ceil_y := fy + WALL_HEIGHT
		_box_bounds(
			parent,
			"%s_Ceiling" % prefix,
			Vector3(cx - half, ceil_y, cz - half),
			Vector3(cx + half, ceil_y + CEIL_THICK, cz + half),
			pal["ceiling"],
			true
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
		# Diagonal haunch brackets (strictly inset inside wall face to prevent exterior triangle clipping).
		for sx in [-1, 1]:
			var haunch := _box_bounds(grp, "HaunchX_%d_%d" % [sz, sx], Vector3(-0.34, -0.045, -0.045), Vector3(0.34, 0.045, 0.045), pal["cast_iron"], false)
			if haunch != null:
				haunch.position = Vector3(cx + float(sx) * (half - 0.46), spring_y + 0.42, rz)
				haunch.rotation_degrees = Vector3(0.0, 0.0, float(-sx) * 42.0)

	for sx in [-1, 1]:
		var rx := cx + float(sx) * (half - 0.06)
		_box_bounds(grp, "ArchCrownZ_%d" % sx, Vector3(rx - 0.055, top_y - 0.24, cz - half + 0.14), Vector3(rx + 0.055, top_y - 0.06, cz + half - 0.14), pal["cast_iron"], false)

	# Skylight glass coffer frame & iron muntin mullions at 6.4m (full-cell colliding cover eliminates 0.20m perimeter gap).
	var sky_y := top_y - 0.05
	var sky_half := half - 0.12
	var cover_half := CELL_SIZE * 0.5 - INSET
	_box_bounds(grp, "SkylightMullionX", Vector3(cx - sky_half, sky_y - 0.03, cz - 0.03), Vector3(cx + sky_half, sky_y + 0.03, cz + 0.03), pal["cast_iron"], false)
	_box_bounds(grp, "SkylightMullionZ", Vector3(cx - 0.028, sky_y - 0.026, cz - sky_half), Vector3(cx + 0.028, sky_y + 0.026, cz + sky_half), pal["cast_iron"], false)
	_box_bounds(grp, "SkylightGlass", Vector3(cx - cover_half, top_y, cz - cover_half), Vector3(cx + cover_half, top_y + CEIL_THICK, cz + cover_half), pal["glass_window"], true)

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

	# Unified monolithic cast-iron / marble stair flight (single 2-surface ArrayMesh, with_collision = false).
	MonolithicStairBuilder.build_local_split_flight(
		stair_grp,
		"HalfStairFlightMesh",
		start_z,
		step_run,
		step_rise,
		step_count,
		half_w,
		pal["cast_iron"],
		pal["marble"]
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

	# Cast-iron side stringers and handrails on both sides (trimmed 0.24m so sloped ends never clip outer walls).
	var trim_slope := maxf(0.4, slope_len - 0.24)
	for sx in [-1, 1]:
		var rx := float(sx) * (half_w + 0.055)
		# Sloped cast-iron stringer beam.
		var stringer := _box_bounds(
			stair_grp,
			"Stringer_%s" % ("L" if sx < 0 else "R"),
			Vector3(-0.04, -0.10, -trim_slope * 0.5),
			Vector3(0.04, 0.10, trim_slope * 0.5),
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
			Vector3(-0.032, -0.032, -trim_slope * 0.5),
			Vector3(0.032, 0.032, trim_slope * 0.5),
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


## ── Outer Room Wet-Glossy Black Tar Seepage & Sparse Slow Motes ──────────────

static func _add_tar_puddle_cluster(
	parent: Node,
	cluster_name: String,
	center: Vector3,
	yaw_deg: float,
	pal: Dictionary,
	with_motes := true
) -> void:
	var grp := _make_group(parent, cluster_name)
	grp.position = center
	grp.rotation_degrees.y = yaw_deg

	# Organic multi-lobe flat puddles hugging Y = floor_y + 0.015 (radius 0.55..0.95m, reaching 0.25..0.45m onto walkway tiles, zero Z-fighting, zero thick black sticks).
	var lobes: Array = [
		{"pos": Vector3(0.0, 0.015, 0.12), "rx": 0.72, "rz": 0.46, "rot": 6.0},
		{"pos": Vector3(-0.48, 0.0153, 0.20), "rx": 0.46, "rz": 0.34, "rot": -14.0},
		{"pos": Vector3(0.46, 0.0156, 0.08), "rx": 0.44, "rz": 0.32, "rot": 18.0},
		{"pos": Vector3(0.16, 0.0159, 0.40), "rx": 0.38, "rz": 0.28, "rot": -8.0},
		{"pos": Vector3(-0.22, 0.0162, 0.36), "rx": 0.30, "rz": 0.24, "rot": 12.0},
	]
	for i in range(lobes.size()):
		var lb: Dictionary = lobes[i]
		var lpos: Vector3 = lb["pos"]
		var rx: float = float(lb["rx"])
		var rz: float = float(lb["rz"])
		var rot_y: float = float(lb["rot"])
		# Ultra-thin translucent wet-sheen outer oil film for specular rim contrast
		var rim_mi := MeshInstance3D.new()
		rim_mi.name = "TarWetRim_%d" % i
		var rim_cm := CylinderMesh.new()
		rim_cm.top_radius = 1.0
		rim_cm.bottom_radius = 1.0
		rim_cm.height = 0.003
		rim_cm.radial_segments = 16
		rim_mi.mesh = rim_cm
		rim_mi.material_override = pal["tar_wet_rim"]
		rim_mi.position = Vector3(lpos.x, 0.0125, lpos.z)
		rim_mi.scale = Vector3(rx * 1.18, 1.0, rz * 1.18)
		rim_mi.rotation_degrees.y = rot_y
		rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark_preserve(rim_mi)
		grp.add_child(rim_mi)

		# High-viscosity deep charcoal-black glossy tar puddle body
		var mi := MeshInstance3D.new()
		mi.name = "TarLobe_%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 0.005
		cm.radial_segments = 16
		mi.mesh = cm
		mi.material_override = pal["tar_seep"]
		mi.position = lpos
		mi.scale = Vector3(rx, 1.0, rz)
		mi.rotation_degrees.y = rot_y
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark_preserve(mi)
		grp.add_child(mi)

	# Restrained slow-drifting dark motes hovering 0.15m..0.90m above the seepage puddle (zero thick black sticks)
	if with_motes:
		var motes := CPUParticles3D.new()
		motes.name = "TarMotes"
		motes.position = Vector3(0.0, 0.16, 0.18)
		motes.emitting = true
		motes.amount = 10
		motes.lifetime = 4.6
		motes.preprocess = 2.4
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		motes.emission_box_extents = Vector3(0.62, 0.08, 0.38)
		motes.direction = Vector3(0.0, 1.0, 0.0)
		motes.spread = 22.0
		motes.gravity = Vector3(0.0, 0.012, 0.0)
		motes.initial_velocity_min = 0.08
		motes.initial_velocity_max = 0.17
		motes.scale_amount_min = 0.032
		motes.scale_amount_max = 0.056
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 6
		sm.rings = 4
		sm.material = pal["tar_mote"]
		motes.mesh = sm
		_mark_preserve(motes)
		grp.add_child(motes)


static func _build_outer_tar_seepage(
	parent: Node,
	cells: Array[Vector3i],
	anchor_set: Dictionary,
	cell_set: Dictionary,
	stair_open_edges: Dictionary,
	is_light_bridge_room: bool,
	pal: Dictionary
) -> void:
	var tar_grp := _make_group(parent, "OuterTarSeepage")
	var half := CELL_SIZE * 0.5
	var wall_in := half - WALL_THICK - BASEBOARD_PROTRUSION - 0.34
	var puddle_idx := 0

	for c in cells:
		if anchor_set.has(c):
			continue
		if is_light_bridge_room and c.y >= 2:
			continue
		var origin := _cell_origin(c)
		var placed_in_cell := 0
		for d in DIRS:
			if placed_in_cell >= 2:
				break
			var dv: Vector2i = DIR_VEC[d]
			var nb := Vector3i(c.x + dv.x, c.y, c.z + dv.y)
			if cell_set.has(nb):
				continue
			if stair_open_edges.has("%d,%d,%d,%s" % [c.x, c.y, c.z, d]):
				continue
			# Place organic seepage puddle hugging the wall-floor root and extending onto walkway tiles
			var pos := origin
			var yaw_deg := 0.0
			match d:
				"N":
					pos += Vector3(0.0, 0.0, -wall_in)
					yaw_deg = 0.0
				"S":
					pos += Vector3(0.0, 0.0, wall_in)
					yaw_deg = 180.0
				"W":
					pos += Vector3(-wall_in, 0.0, 0.0)
					yaw_deg = 90.0
				"E":
					pos += Vector3(wall_in, 0.0, 0.0)
					yaw_deg = -90.0
			_add_tar_puddle_cluster(tar_grp, "TarSeep_%d" % puddle_idx, pos, yaw_deg, pal, true)
			puddle_idx += 1
			placed_in_cell += 1


## ── Three-State EdgeSeam (Zero-Rebuild In-Place Toggle) ──────────────────────

static func _build_edge_seam(
	seams_root: Node,
	c: Vector3i,
	dir: String,
	headroom: int,
	pal: Dictionary,
	is_open_bridge_cell := false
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
	# For open light-bridge chasm cells, render a low open bridge balustrade + invisible safety barrier
	# instead of an opaque beige plaster wall so the deep chasm drop is clearly visible on both sides.
	var solid_grp := _make_group(seam, "SolidWall")
	if is_open_bridge_cell:
		_box_bounds(solid_grp, "BridgeRailTop", Vector3(-span, 0.78, 0.02), Vector3(span, 0.84, 0.08), pal["brass"], false)
		_box_bounds(solid_grp, "BridgeRailEnergy", Vector3(-span + 0.08, 0.44, 0.03), Vector3(span - 0.08, 0.48, 0.07), pal["light_bridge_edge"], false)
		_box_bounds(solid_grp, "BridgeCurbLow", Vector3(-span, INSET, 0.01), Vector3(span, 0.10, 0.09), pal["cast_iron"], false)
		for bi in range(4):
			var bx := lerpf(-span + 0.10, span - 0.10, float(bi) / 3.0)
			_box_bounds(solid_grp, "BridgePost_%d" % bi, Vector3(bx - 0.024, 0.08, 0.02), Vector3(bx + 0.024, 0.82, 0.08), pal["cast_iron"], false)
		_collision_only_box(solid_grp, "BridgeSafetyBarrierCol", Vector3(0.0, 1.15, WALL_THICK * 0.5), Vector3(span * 2.0, 2.30, WALL_THICK))
	else:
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

	# 4. PipeFlange (unified overhead ceiling water/steam pipe at floor + PIPE_CEIL_Y (2.58m), centered offset = 0.0).
	var pipe_grp := _make_group(seam, "PipeFlange")
	var pipe_y := PIPE_CEIL_Y
	var p_stub := _cylinder(pipe_grp, "PipeStub", Vector3(0.0, pipe_y, WALL_THICK * 0.5 + 0.11), 0.062, 0.062, 0.32, pal["pipe_idle"], Vector3(90.0, 0.0, 0.0), 12, false)
	p_stub.set_meta("network_indicator", true)
	var p_flange := _cylinder(pipe_grp, "FlangeRing", Vector3(0.0, pipe_y, WALL_THICK + 0.03), 0.115, 0.115, 0.048, pal["brass"], Vector3(90.0, 0.0, 0.0), 12, false)
	_mark_preserve(p_flange)
	var p_flange_out := _cylinder(pipe_grp, "FlangeRingOuter", Vector3(0.0, pipe_y, 0.025), 0.112, 0.112, 0.046, pal["brass"], Vector3(90.0, 0.0, 0.0), 12, false)
	_mark_preserve(p_flange_out)
	var p_band := _cylinder(pipe_grp, "PressureBand", Vector3(0.0, pipe_y, WALL_THICK + 0.20), 0.074, 0.074, 0.06, pal["pipe_idle"], Vector3(90.0, 0.0, 0.0), 12, false)
	p_band.set_meta("network_indicator", true)
	# Steam leak particle emitter for active-water disconnected pipe ends (toggled in apply_seam_states).
	var steam := CPUParticles3D.new()
	steam.name = "SteamLeakParticles"
	steam.position = Vector3(0.0, pipe_y, WALL_THICK + 0.24)
	steam.emitting = false
	steam.visible = false
	steam.amount = 18
	steam.lifetime = 1.05
	steam.explosiveness = 0.12
	steam.direction = Vector3(0.0, -0.15, 1.0)
	steam.spread = 28.0
	steam.gravity = Vector3(0.0, 0.55, 0.0)
	steam.initial_velocity_min = 0.45
	steam.initial_velocity_max = 1.15
	steam.scale_amount_min = 0.06
	steam.scale_amount_max = 0.16
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.5
	puff_mesh.height = 1.0
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	puff_mesh.material = _get_translucent_mat("steam_puff", Color(0.86, 0.94, 0.98, 0.48), Color(0.65, 0.88, 0.98), 0.35, 0.6, false)
	steam.mesh = puff_mesh
	_mark_preserve(steam)
	pipe_grp.add_child(steam)
	pipe_grp.visible = false

	# 5. WireConduit (matte black flat ribbon cable hugging floor & lower wall, strictly separated from upper water pipes).
	var wire_grp := _make_group(seam, "WireConduit")
	var w_line := _box_bounds(wire_grp, "ConduitWire", Vector3(-span + 0.08, 0.004, WALL_THICK + 0.022), Vector3(span - 0.08, 0.018, WALL_THICK + 0.132), pal["wire_idle"], false)
	if w_line != null:
		w_line.set_meta("network_indicator", true)
	var w_wall := _box_bounds(wire_grp, "ConduitWallRibbon", Vector3(-span + 0.08, 0.020, WALL_THICK + 0.004), Vector3(span - 0.08, 0.102, WALL_THICK + 0.020), pal["wire_idle"], false)
	if w_wall != null:
		w_wall.set_meta("network_indicator", true)
	for ii in [-1, 0, 1]:
		var ix := float(ii) * 0.55
		_box_bounds(wire_grp, "CableCleat_%d" % ii, Vector3(ix - 0.026, 0.019, WALL_THICK + 0.018), Vector3(ix + 0.026, 0.032, WALL_THICK + 0.144), pal["cast_iron"], false)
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
	var room_water_active := false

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
		var water_leaking := false
		var water_cell_active := false
		var has_wire := false
		var wire_active := false
		var has_rail := false
		var rail_active := false

		if state_val is String:
			mode = _normalize_seam_mode(str(state_val))
		elif state_val is Dictionary:
			var sd := state_val as Dictionary
			mode = _normalize_seam_mode(str(sd.get("mode", sd.get("state", sd.get("seam", "solid")))))
			has_pipe = bool(sd.get("water_port", false)) or bool(sd.get("pipe", sd.get("has_pipe", sd.get("pipe_connected", false))))
			pipe_active = bool(sd.get("pipe_active", sd.get("pipe_powered", sd.get("water_active", sd.get("steam_active", false)))))
			water_leaking = bool(sd.get("water_leaking", false))
			water_cell_active = bool(sd.get("water_cell_active", false))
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
			if pipe_active or water_leaking:
				has_pipe = true
			if wire_active:
				has_wire = true
			if rail_active:
				has_rail = true

		if pipe_active or water_cell_active:
			room_water_active = true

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

		# In-place toggle of network conduits, flow shader, and open-end steam leak particles.
		var pipe_node := seam.get_node_or_null("PipeFlange") as Node3D
		if pipe_node != null:
			pipe_node.visible = has_pipe
			if has_pipe:
				var use_active := pipe_active or water_leaking
				_set_subtree_material(pipe_node, pal["pipe_flow_active"] if use_active else pal["pipe_idle"], "network_indicator")
			var steam_node := pipe_node.get_node_or_null("SteamLeakParticles") as CPUParticles3D
			if steam_node != null:
				steam_node.visible = water_leaking
				steam_node.emitting = water_leaking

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

	# Sync internal continuous overhead water pipe network flow material.
	var water_net := piece.get_node_or_null("WaterPipeNetwork") as Node3D
	if water_net != null:
		_set_subtree_material(water_net, pal["pipe_flow_active"] if room_water_active else pal["pipe_idle"], "water_pipe_mesh")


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

	# 0. Deep dark slate-blue void chasm below the light bridge voxel (always visible, creates dramatic chasm drop!).
	var chasm_grp := _make_group(vnode, "ChasmAbyss")
	var chasm_depth := 4.2
	_box_bounds(chasm_grp, "AbyssFloor", Vector3(-half * 1.45, -chasm_depth - 0.18, -half * 1.45), Vector3(half * 1.45, -chasm_depth, half * 1.45), pal["chasm_abyss"], false)
	# Twin deep bridge pier struts descending into the dark void on the sides
	for sz in [-1, 1]:
		var pz := float(sz) * (half - 0.16)
		_box_bounds(chasm_grp, "AbyssPier_%d" % sz, Vector3(-0.14, -chasm_depth, pz - 0.14), Vector3(0.14, -0.22, pz + 0.14), pal["cast_iron"], false)
	var abyss_light := OmniLight3D.new()
	abyss_light.name = "AbyssUnderGlow"
	abyss_light.position = Vector3(0.0, -1.85, 0.0)
	abyss_light.light_color = Color(0.16, 0.56, 0.92)
	abyss_light.light_energy = 1.65
	abyss_light.omni_range = 6.5
	abyss_light.shadow_enabled = false
	chasm_grp.add_child(abyss_light)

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

	# 2. SolidifiedCore (default hidden & collision disabled — translucent cyan-white/blue-gold glowing Light Bridge!).
	# Narrowed glowing energy span (1.68m wide along Z, leaving open abyssal sightlines on both flanks) + solid invisible collider.
	var score := _make_group(vnode, "SolidifiedCore")
	var bridge_half_w := 0.84
	_collision_only_box(score, "SolidBridgeWalkCol", Vector3(0.0, -FLOOR_THICK * 0.5, 0.0), Vector3(half * 2.0, FLOOR_THICK, bridge_half_w * 2.0 + 0.16))
	# Translucent glowing cyan-white/blue-gold energy ribbon deck (see-through to the chasm below!)
	_box_bounds(score, "LightBridgeEnergyDeck", Vector3(-half, -0.065, -bridge_half_w), Vector3(half, 0.0, bridge_half_w), pal["light_bridge_deck"], false)
	# Glowing flowing energy edge ribbons along both bridge flanks (local Z = +-bridge_half_w)
	_box_bounds(score, "EnergyEdgeRibbonN", Vector3(-half, -0.04, -bridge_half_w - 0.05), Vector3(half, 0.065, -bridge_half_w + 0.04), pal["light_bridge_edge"], false)
	_box_bounds(score, "EnergyEdgeRibbonS", Vector3(-half, -0.04, bridge_half_w - 0.04), Vector3(half, 0.065, bridge_half_w + 0.05), pal["light_bridge_edge"], false)
	# Central golden-cyan light-stitch spine & transverse energy ribs
	_box_bounds(score, "LightStitchCore", Vector3(-half + 0.04, 0.004, -0.08), Vector3(half - 0.04, 0.018, 0.08), pal["solid_gold_vein"], false)
	for ri in [-1, 0, 1]:
		var rx := float(ri) * 0.78
		_box_bounds(score, "EnergyCrossRib_%d" % ri, Vector3(rx - 0.032, -0.075, -bridge_half_w - 0.04), Vector3(rx + 0.032, 0.006, bridge_half_w + 0.04), pal["brass"], false)
	# Low open bridge stanchions & luminous waist-high energy guide rails on both flanks
	for sz in [-1, 1]:
		var bz := float(sz) * (bridge_half_w + 0.06)
		_box_bounds(score, "EnergySideGuide_%d" % sz, Vector3(-half + 0.04, 0.68, bz - 0.022), Vector3(half - 0.04, 0.74, bz + 0.022), pal["light_bridge_edge"], false)
		for sx in [-1, 1]:
			var bx := float(sx) * (half - 0.24)
			_box_bounds(score, "BridgePylon_%d_%d" % [sz, sx], Vector3(bx - 0.036, -0.08, bz - 0.036), Vector3(bx + 0.036, 0.72, bz + 0.036), pal["cast_iron"], false)
			_box_bounds(score, "BridgePylonTip_%d_%d" % [sz, sx], Vector3(bx - 0.046, 0.72, bz - 0.046), Vector3(bx + 0.046, 0.86, bz + 0.046), pal["solid_gold_vein"], false)
	# Subtle rising cyan-white light motes along the solidified energy bridge
	var lmotes := CPUParticles3D.new()
	lmotes.name = "BridgeLightMotes"
	lmotes.position = Vector3(0.0, 0.08, 0.0)
	lmotes.emitting = true
	lmotes.amount = 14
	lmotes.lifetime = 2.6
	lmotes.preprocess = 1.5
	lmotes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lmotes.emission_box_extents = Vector3(half * 0.9, 0.08, bridge_half_w)
	lmotes.direction = Vector3(0.0, 1.0, 0.0)
	lmotes.spread = 18.0
	lmotes.gravity = Vector3(0.0, 0.05, 0.0)
	lmotes.initial_velocity_min = 0.14
	lmotes.initial_velocity_max = 0.34
	lmotes.scale_amount_min = 0.018
	lmotes.scale_amount_max = 0.036
	var lsm := SphereMesh.new()
	lsm.radius = 0.5
	lsm.height = 1.0
	lsm.radial_segments = 6
	lsm.rings = 4
	lsm.material = pal["light_bridge_mote"]
	lmotes.mesh = lsm
	_mark_preserve(lmotes)
	score.add_child(lmotes)
	var b_light := OmniLight3D.new()
	b_light.name = "BridgeGlowLight"
	b_light.position = Vector3(0.0, 0.85, 0.0)
	b_light.light_color = Color(0.45, 0.92, 1.0)
	b_light.light_energy = 2.15
	b_light.omni_range = 6.8
	b_light.shadow_enabled = false
	score.add_child(b_light)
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


## ── Continuous Overhead Water Pipe Network (SurfaceTool + Ceiling Hangers) ──

static func _append_pipe_segment_st(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	radius: float,
	uv_start: float,
	sides := 10
) -> float:
	var diff := p1 - p0
	var seg_len := diff.length()
	if seg_len < 0.005:
		return uv_start
	var axis := diff / seg_len
	var ref_up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var right := axis.cross(ref_up).normalized()
	var up := right.cross(axis).normalized()
	var uv_end := uv_start + seg_len

	for i in range(sides):
		var a0 := float(i) * TAU / float(sides)
		var a1 := float(i + 1) * TAU / float(sides)
		var n0 := right * cos(a0) + up * sin(a0)
		var n1 := right * cos(a1) + up * sin(a1)
		var v00 := p0 + n0 * radius
		var v01 := p0 + n1 * radius
		var v10 := p1 + n0 * radius
		var v11 := p1 + n1 * radius
		var u0 := float(i) / float(sides)
		var u1 := float(i + 1) / float(sides)

		st.set_normal(n0); st.set_uv(Vector2(u0, uv_start)); st.add_vertex(v00)
		st.set_normal(n1); st.set_uv(Vector2(u1, uv_start)); st.add_vertex(v01)
		st.set_normal(n1); st.set_uv(Vector2(u1, uv_end)); st.add_vertex(v11)

		st.set_normal(n0); st.set_uv(Vector2(u0, uv_start)); st.add_vertex(v00)
		st.set_normal(n1); st.set_uv(Vector2(u1, uv_end)); st.add_vertex(v11)
		st.set_normal(n0); st.set_uv(Vector2(u0, uv_end)); st.add_vertex(v10)

	return uv_end


static func _add_pipe_joint_node(parent: Node, node_name: String, pos: Vector3, radius: float, mat: Material) -> void:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.mesh = sm
	mi.material_override = mat
	mi.set_meta("water_pipe_mesh", true)
	_mark_preserve(mi)
	parent.add_child(mi)


static func _add_pipe_hanger(parent: Node, node_name: String, pipe_pos: Vector3, ceil_y: float, pal: Dictionary) -> void:
	var rod_h := ceil_y - pipe_pos.y
	if rod_h < 0.08 or rod_h > 3.6:
		return
	_cylinder(parent, "%s_Ring" % node_name, pipe_pos, 0.076, 0.076, 0.045, pal["cast_iron"], Vector3.ZERO, 10, false)
	_cylinder(parent, "%s_Rod" % node_name, Vector3(pipe_pos.x, pipe_pos.y + rod_h * 0.5, pipe_pos.z), 0.016, 0.016, rod_h, pal["cast_iron"], Vector3.ZERO, 8, false)
	_box_bounds(parent, "%s_Plate" % node_name, Vector3(pipe_pos.x - 0.06, ceil_y - 0.02, pipe_pos.z - 0.06), Vector3(pipe_pos.x + 0.06, ceil_y, pipe_pos.z + 0.06), pal["brass"], false)


static func _build_internal_water_pipe_network(
	water_pipe_root: Node3D,
	spec: Resource,
	cells: Array[Vector3i],
	pal: Dictionary
) -> void:
	var raw_ports: Variant = _spec_get(spec, "ports", [])
	if not (raw_ports is Array):
		return
	var water_ports: Array[Dictionary] = []
	for p_raw in raw_ports:
		if not (p_raw is Dictionary):
			continue
		var pd := p_raw as Dictionary
		if (int(pd.get("mask", 0)) & PORT_WATER_BIT) == 0:
			continue
		water_ports.append(pd)
	if water_ports.is_empty():
		return

	# Choose central manifold XZ (nearest cell to water-port centroid).
	var sum_xz := Vector2.ZERO
	var min_lv := 99
	var max_lv := -99
	for wp in water_ports:
		var c := Vector3i(int(wp.get("lx", 0)), int(wp.get("level", 0)), int(wp.get("lz", 0)))
		var o := _cell_origin(c)
		sum_xz += Vector2(o.x, o.z)
		min_lv = mini(min_lv, c.y)
		max_lv = maxi(max_lv, c.y)
	var avg_xz := sum_xz / float(water_ports.size())
	var hub_cell := cells[0] if not cells.is_empty() else Vector3i.ZERO
	var best_d2 := 1e9
	for c in cells:
		var o := _cell_origin(c)
		var d2 := Vector2(o.x, o.z).distance_squared_to(avg_xz)
		if d2 < best_d2:
			best_d2 = d2
			hub_cell = c
	var hub_origin := _cell_origin(hub_cell)
	var hub_xz := Vector2(hub_origin.x, hub_origin.z)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pipe_r := 0.056
	var half := CELL_SIZE * 0.5
	var uv_acc := 0.0
	var joint_seen: Dictionary = {}
	var hanger_idx := 0

	var add_joint := func(pt: Vector3, jname: String) -> void:
		var jk := "%d_%d_%d" % [roundi(pt.x * 20.0), roundi(pt.y * 20.0), roundi(pt.z * 20.0)]
		if not joint_seen.has(jk):
			joint_seen[jk] = true
			_add_pipe_joint_node(water_pipe_root, jname, pt, pipe_r * 1.32, pal["pipe_idle"])

	# Route each PORT_WATER port from edge flange -> cell center -> orthogonal elbow -> hub XZ at (floor_y + PIPE_CEIL_Y).
	for idx in range(water_ports.size()):
		var wp: Dictionary = water_ports[idx]
		var c := Vector3i(int(wp.get("lx", 0)), int(wp.get("level", 0)), int(wp.get("lz", 0)))
		var dir := str(wp.get("dir", "N"))
		var o := _cell_origin(c)
		var py := o.y + PIPE_CEIL_Y
		var ceil_y := o.y + float(_get_cell_headroom(spec, c)) * WALL_HEIGHT
		var dv: Vector2i = DIR_VEC.get(dir, Vector2i.ZERO)

		var flange_pt := Vector3(
			o.x + float(dv.x) * (half - WALL_THICK - 0.08),
			py,
			o.z + float(dv.y) * (half - WALL_THICK - 0.08)
		)
		var cell_pt := Vector3(o.x, py, o.z)
		var corner_pt := Vector3(hub_xz.x, py, o.z)
		var hub_pt := Vector3(hub_xz.x, py, hub_xz.y)

		uv_acc = _append_pipe_segment_st(st, flange_pt, cell_pt, pipe_r, uv_acc)
		add_joint.call(cell_pt, "Joint_Port_%d" % idx)
		var f_rot := Vector3(90.0, 0.0, 0.0) if dv.y != 0 else Vector3(0.0, 0.0, 90.0)
		var f_cap := _cylinder(water_pipe_root, "PortFlangeCap_%d" % idx, flange_pt, pipe_r * 1.85, pipe_r * 1.85, 0.052, pal["brass"], f_rot, 12, false)
		_mark_preserve(f_cap)
		_add_pipe_hanger(water_pipe_root, "Hanger_%d" % hanger_idx, (flange_pt + cell_pt) * 0.5, ceil_y, pal)
		hanger_idx += 1

		if cell_pt.distance_to(corner_pt) > 0.05:
			uv_acc = _append_pipe_segment_st(st, cell_pt, corner_pt, pipe_r, uv_acc)
			add_joint.call(corner_pt, "Elbow_%d" % idx)
			_add_pipe_hanger(water_pipe_root, "Hanger_%d" % hanger_idx, (cell_pt + corner_pt) * 0.5, ceil_y, pal)
			hanger_idx += 1

		if corner_pt.distance_to(hub_pt) > 0.05:
			uv_acc = _append_pipe_segment_st(st, corner_pt, hub_pt, pipe_r, uv_acc)
			add_joint.call(hub_pt, "TeeHub_%d" % idx)
			_add_pipe_hanger(water_pipe_root, "Hanger_%d" % hanger_idx, (corner_pt + hub_pt) * 0.5, ceil_y, pal)
			hanger_idx += 1

	# Cross-level vertical riser at hub_xz when water ports span multiple elevation levels.
	if max_lv > min_lv:
		var p_bot := Vector3(hub_xz.x, float(min_lv) * HALF_STEP + PIPE_CEIL_Y, hub_xz.y)
		var p_top := Vector3(hub_xz.x, float(max_lv) * HALF_STEP + PIPE_CEIL_Y, hub_xz.y)
		uv_acc = _append_pipe_segment_st(st, p_bot, p_top, pipe_r * 1.06, uv_acc)
		add_joint.call(p_bot, "RiserElbowBot")
		add_joint.call(p_top, "RiserElbowTop")
		# Brass collar band at riser midpoint.
		_cylinder(water_pipe_root, "RiserCollar", (p_bot + p_top) * 0.5, 0.092, 0.092, 0.08, pal["brass"], Vector3.ZERO, 12, false)

	var pipe_mesh := st.commit()
	if pipe_mesh != null and pipe_mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.name = "ContinuousPipes"
		mi.mesh = pipe_mesh
		mi.material_override = pal["pipe_idle"]
		mi.set_meta("water_pipe_mesh", true)
		_mark_preserve(mi)
		water_pipe_root.add_child(mi)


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
		elif pd.has("lx") or pd.has("lz") or pd.has("level"):
			cell = _to_vec3i(pd, default_cell)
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
		elif po.get("lx") != null or po.get("lz") != null or po.get("level") != null:
			cell = Vector3i(
				int(po.get("lx") if po.get("lx") != null else default_cell.x),
				int(po.get("level") if po.get("level") != null else default_cell.y),
				int(po.get("lz") if po.get("lz") != null else default_cell.z)
			)
		if po.get("offset") is Vector3:
			offset = po.get("offset") as Vector3
		if po.get("yaw_deg") != null:
			yaw_deg = float(po.get("yaw_deg"))

	if kind.is_empty():
		return null

	# Ground-standing props MUST sit flush on floor (offset.y = 0.0) to eliminate floating props.
	const OVERHEAD_PROP_KINDS := ["skylight_well", "porcelain_insulator"]
	if not OVERHEAD_PROP_KINDS.has(kind):
		offset.y = 0.0

	var node_name := custom_name if not custom_name.is_empty() else "Prop_%d_%s" % [idx, kind]
	var prop := _make_group(props_root, node_name)
	prop.position = _cell_origin(cell) + offset
	prop.rotation_degrees.y = yaw_deg
	prop.set_meta("prop_kind", kind)
	prop.set_meta("prop_id", node_name)
	prop.set_meta("local_cell", cell)

	match kind:
		"valve_wheel":
			_prop_valve_wheel(prop, pal)
		"brass_handwheel":
			_prop_brass_handwheel(prop, pal)
		"cast_iron_valve":
			_prop_cast_iron_valve(prop, pal)
		"copper_pipe":
			_prop_copper_pipe(prop, pal)
		"pressure_gauge":
			_prop_pressure_gauge(prop, pal)
		"fuse_box", "porcelain_switch", "switch_lever":
			_prop_fuse_box(prop, pal)
		"brass_prism":
			_prop_brass_prism(prop, pal)
		"drafting_table", "blueprint_table":
			_prop_drafting_table(prop, pal)
		"minecart":
			_prop_minecart(prop, pal)
		"bookshelf":
			_prop_bookshelf(prop, pal)
		"arc_column", "arc_emitter":
			_prop_arc_column(prop, pal)
		"blueprint_pedestal", "anchor_pylon":
			_prop_blueprint_pedestal(prop, pal)
		"cast_iron_railing":
			_box_bounds(prop, "RailingBarTop", Vector3(-0.78, 0.88, -0.03), Vector3(0.78, 0.94, 0.03), pal["brass"], true)
			_box_bounds(prop, "RailingBarBot", Vector3(-0.78, 0.14, -0.025), Vector3(0.78, 0.19, 0.025), pal["cast_iron"], false)
			for ri in range(4):
				var rx := lerpf(-0.70, 0.70, float(ri) / 3.0)
				_box_bounds(prop, "RailingPost_%d" % ri, Vector3(rx - 0.022, INSET, -0.022), Vector3(rx + 0.022, 0.90, 0.022), pal["cast_iron"], false)
		"porcelain_insulator":
			_box_bounds(prop, "InsulatorRack", Vector3(-0.04, -0.04, -0.46), Vector3(0.04, 0.04, 0.46), pal["cast_iron"], false)
			for ii in [-1, 0, 1]:
				_cylinder(prop, "PorcKnob_%d" % ii, Vector3(0.06, 0.0, float(ii) * 0.34), 0.032, 0.042, 0.08, pal["porcelain"], Vector3(0.0, 0.0, 90.0), 10, false)
			_box_bounds(prop, "InsulatorWire", Vector3(0.09, -0.014, -0.56), Vector3(0.118, 0.014, 0.56), pal["wire_idle"], false)
		"skylight_well":
			_box_bounds(prop, "WellFrameN", Vector3(-0.82, -0.06, -0.82), Vector3(0.82, 0.06, -0.74), pal["cast_iron"], false)
			_box_bounds(prop, "WellFrameS", Vector3(-0.82, -0.06, 0.74), Vector3(0.82, 0.06, 0.82), pal["cast_iron"], false)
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


static func _build_spoked_wheel(parent: Node3D, wheel_name: String, pos: Vector3, rim_mat: Material, spoke_mat: Material, rim_r := 0.23) -> Node3D:
	var wheel := _make_group(parent, wheel_name)
	wheel.position = pos
	_cylinder(wheel, "CenterHub", Vector3.ZERO, 0.048, 0.048, 0.056, spoke_mat, Vector3(90.0, 0.0, 0.0), 10, false)
	for i in range(8):
		var a := float(i) * TAU / 8.0
		var seg := _box_bounds(wheel, "Rim_%d" % i, Vector3(-0.092, -0.022, -0.022), Vector3(0.092, 0.022, 0.022), rim_mat, false)
		if seg != null:
			seg.position = Vector3(cos(a) * rim_r, sin(a) * rim_r, 0.0)
			seg.rotation.z = a + PI * 0.5
	for i in range(4):
		var a := float(i) * PI * 0.25
		var sz_half := 0.015 - float(i) * 0.0015
		var sp := _box_bounds(wheel, "Spoke_%d" % i, Vector3(-rim_r + 0.02, -0.014 + float(i) * 0.001, -sz_half), Vector3(rim_r - 0.02, 0.014 - float(i) * 0.001, sz_half), spoke_mat, false)
		if sp != null:
			sp.rotation.z = a
	return wheel


static func _add_mounted_pressure_gauge(parent: Node3D, prefix: String, pos: Vector3, dial_r: float, pal: Dictionary) -> void:
	_cylinder(parent, "%s_Casing" % prefix, pos, dial_r, dial_r, 0.085, pal["brass"], Vector3(90.0, 0.0, 0.0), 18, false)
	_cylinder(parent, "%s_Dial" % prefix, pos + Vector3(0.0, 0.0, 0.046), dial_r * 0.86, dial_r * 0.86, 0.012, pal["porcelain"], Vector3(90.0, 0.0, 0.0), 18, false)
	for ti in range(8):
		var ta := float(ti) * TAU / 8.0
		var tk := _box_bounds(parent, "%s_Tick_%d" % [prefix, ti], Vector3(-0.007, -0.020, -0.005), Vector3(0.007, 0.020, 0.005), pal["black_needle"], false)
		if tk != null:
			tk.position = pos + Vector3(cos(ta) * (dial_r * 0.68), sin(ta) * (dial_r * 0.68), 0.054)
			tk.rotation.z = ta + PI * 0.5
	var needle := _box_bounds(parent, "%s_Needle" % prefix, Vector3(-0.012, 0.0, -0.006), Vector3(0.012, dial_r * 0.72, 0.006), pal["black_needle"], false)
	if needle != null:
		needle.position = pos + Vector3(0.0, 0.0, 0.060)
		needle.rotation_degrees.z = -38.0
	_cylinder(parent, "%s_Hub" % prefix, pos + Vector3(0.0, 0.0, 0.062), 0.022, 0.022, 0.014, pal["black_needle"], Vector3(90.0, 0.0, 0.0), 10, false)


static func _prop_brass_handwheel(prop: Node3D, pal: Dictionary) -> void:
	# Grounded industrial pump valve stand with floor flange, vertical riser to ceiling main (PIPE_CEIL_Y),
	# prominent large red/brass multi-spoke handwheel (diameter 0.56m) at chest-eye height (Y = 1.32m),
	# and white-face black-needle round pressure gauge directly mounted at Y = 1.54m.
	prop.set_meta("valve_prop", true)
	prop.set_meta("requires_handwheel", false)
	# Floor flange & bolted base collar.
	_cylinder(prop, "FloorFlange", Vector3(0.0, 0.032, 0.0), 0.20, 0.22, 0.060, pal["cast_iron"], Vector3.ZERO, 12, true)
	_cylinder(prop, "BaseCollar", Vector3(0.0, 0.09, 0.0), 0.11, 0.13, 0.06, pal["brass"], Vector3.ZERO, 12, false)
	# Lower riser into cast-iron valve body at chest height (Y = 1.32m).
	_cylinder(prop, "LowerRiser", Vector3(0.0, 0.60, 0.0), 0.064, 0.064, 1.12, pal["pipe_idle"], Vector3.ZERO, 12, true)
	_box_bounds(prop, "ValveBody", Vector3(-0.15, 1.18, -0.13), Vector3(0.15, 1.46, 0.13), pal["cast_iron"], true)
	_cylinder(prop, "ValveBonnet", Vector3(0.0, 1.32, 0.14), 0.072, 0.088, 0.08, pal["brass"], Vector3(90.0, 0.0, 0.0), 12, false)
	_cylinder(prop, "Stem", Vector3(0.0, 1.32, 0.22), 0.028, 0.028, 0.16, pal["brass"], Vector3(90.0, 0.0, 0.0), 10, false)
	# Upper vertical riser reaching unified ceiling main height (PIPE_CEIL_Y = 2.58m).
	var upper_h := PIPE_CEIL_Y - 1.46
	_cylinder(prop, "UpperRiser", Vector3(0.0, 1.46 + upper_h * 0.5, 0.0), 0.058, 0.058, upper_h, pal["pipe_idle"], Vector3.ZERO, 12, false)
	_cylinder(prop, "CeilTeeCollar", Vector3(0.0, PIPE_CEIL_Y, 0.0), 0.098, 0.098, 0.11, pal["brass"], Vector3.ZERO, 12, false)
	# Prominent large red/brass spoked handwheel (diameter 0.56m >= 0.45m, always visible at Y = 1.32m).
	_build_spoked_wheel(prop, "InstalledWheel", Vector3(0.0, 1.32, 0.30), pal["valve_red"], pal["brass"], 0.28)
	# Companion white-dial black-needle round pressure gauge mounted right above valve at Y = 1.54m (offset slightly to side).
	_cylinder(prop, "GaugeArm", Vector3(0.18, 1.52, 0.04), 0.022, 0.022, 0.36, pal["brass"], Vector3(0.0, 0.0, 90.0), 8, false)
	_add_mounted_pressure_gauge(prop, "ValveGauge", Vector3(0.36, 1.52, 0.08), 0.20, pal)


static func _prop_cast_iron_valve(prop: Node3D, pal: Dictionary) -> void:
	# Grounded cast-iron check valve with floor flange, vertical riser to ceiling main (PIPE_CEIL_Y),
	# cast-iron valve housing, bright red/brass spoked handwheel (0.56m) at Y = 1.32m, and white-dial black-needle gauge.
	prop.set_meta("valve_prop", true)
	prop.set_meta("requires_handwheel", false)
	_cylinder(prop, "FloorFlange", Vector3(0.0, 0.032, 0.0), 0.20, 0.22, 0.060, pal["cast_iron"], Vector3.ZERO, 12, true)
	_cylinder(prop, "LowerRiser", Vector3(0.0, 0.60, 0.0), 0.064, 0.064, 1.12, pal["pipe_idle"], Vector3.ZERO, 12, true)
	_box_bounds(prop, "ValveBody", Vector3(-0.15, 1.18, -0.13), Vector3(0.15, 1.46, 0.13), pal["cast_iron"], true)
	_cylinder(prop, "ValveBonnet", Vector3(0.0, 1.32, 0.14), 0.068, 0.082, 0.08, pal["cast_iron"], Vector3(90.0, 0.0, 0.0), 12, false)
	_cylinder(prop, "Stem", Vector3(0.0, 1.32, 0.22), 0.026, 0.026, 0.16, pal["brass"], Vector3(90.0, 0.0, 0.0), 10, false)
	var upper_h := PIPE_CEIL_Y - 1.46
	_cylinder(prop, "UpperRiser", Vector3(0.0, 1.46 + upper_h * 0.5, 0.0), 0.058, 0.058, upper_h, pal["pipe_idle"], Vector3.ZERO, 12, false)
	_cylinder(prop, "CeilTeeCollar", Vector3(0.0, PIPE_CEIL_Y, 0.0), 0.098, 0.098, 0.11, pal["brass"], Vector3.ZERO, 12, false)
	_build_spoked_wheel(prop, "InstalledWheel", Vector3(0.0, 1.32, 0.30), pal["valve_red"], pal["brass"], 0.28)
	_add_mounted_pressure_gauge(prop, "CheckValveGauge", Vector3(0.0, 1.72, 0.10), 0.19, pal)


static func _prop_copper_pipe(prop: Node3D, pal: Dictionary) -> void:
	# Grounded copper pipe manifold: dual floor flanges, horizontal manifold header, brass pressure bands,
	# twin vertical risers feeding into the overhead ceiling main, plus prominent eye-level red/brass handwheel & white/black gauge.
	for sx in [-1, 1]:
		var px := float(sx) * 0.34
		_cylinder(prop, "FloorFlange_%d" % sx, Vector3(px, 0.03, 0.0), 0.14, 0.16, 0.056, pal["cast_iron"], Vector3.ZERO, 12, true)
		_cylinder(prop, "Riser_%d" % sx, Vector3(px, PIPE_CEIL_Y * 0.5, 0.0), 0.055, 0.055, PIPE_CEIL_Y - 0.04, pal["pipe_idle"], Vector3.ZERO, 12, true)
		_cylinder(prop, "TopCollar_%d" % sx, Vector3(px, PIPE_CEIL_Y, 0.0), 0.088, 0.088, 0.09, pal["brass"], Vector3.ZERO, 12, false)
	# Horizontal manifold crossbar at y = 1.32m and upper tie header at y = PIPE_CEIL_Y.
	_cylinder(prop, "ManifoldHeader", Vector3(0.0, 1.32, 0.0), 0.068, 0.068, 0.82, pal["pipe_idle"], Vector3(0.0, 0.0, 90.0), 12, true)
	_cylinder(prop, "ManifoldBandC", Vector3(0.0, 1.32, 0.0), 0.082, 0.082, 0.10, pal["brass"], Vector3(0.0, 0.0, 90.0), 12, false)
	_cylinder(prop, "TopHeader", Vector3(0.0, PIPE_CEIL_Y, 0.0), 0.060, 0.060, 0.76, pal["pipe_idle"], Vector3(0.0, 0.0, 90.0), 12, false)
	# Eye-level red/brass spoked handwheel (diameter 0.50m) on left riser + white-dial black-needle gauge on right riser.
	_cylinder(prop, "RiserWheelStem", Vector3(-0.34, 1.32, 0.12), 0.025, 0.025, 0.18, pal["brass"], Vector3(90.0, 0.0, 0.0), 10, false)
	_build_spoked_wheel(prop, "RiserHandwheel", Vector3(-0.34, 1.32, 0.22), pal["valve_red"], pal["brass"], 0.25)
	_add_mounted_pressure_gauge(prop, "RiserPressureGauge", Vector3(0.34, 1.48, 0.10), 0.20, pal)


static func _prop_pressure_gauge(prop: Node3D, pal: Dictionary) -> void:
	# Cast-iron stand, large 0.48m-diameter brass gauge casing at eye level (Y = 1.48m), high-contrast white porcelain dial & black needle.
	_box_bounds(prop, "BasePlinth", Vector3(-0.18, INSET, -0.18), Vector3(0.18, 0.10, 0.18), pal["cast_iron"], true)
	_cylinder(prop, "StandPipe", Vector3(0.0, 0.69, 0.0), 0.044, 0.052, 1.18, pal["pipe_idle"], Vector3.ZERO, 10, true)
	_add_mounted_pressure_gauge(prop, "MainGauge", Vector3(0.0, 1.48, 0.0), 0.24, pal)
	_cylinder(prop, "TopReliefValve", Vector3(0.0, 1.76, 0.0), 0.026, 0.026, 0.10, pal["brass"], Vector3.ZERO, 8, false)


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
