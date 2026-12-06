extends RefCounted
class_name CitadelV2HollowPipeKit
## Citadel V2 — Leyndell-Grade Dual-Mode Hollow Underground Pipe Network Kit.
##
## Breakthrough over V1 solid cylinders: every pipe is built from 8 riveted
## octagonal cast-iron shell plates with individual thin StaticBody3D colliders,
## leaving a true Ø2.0m+ walkable/crawlable interior cavity while supporting
## top iron-and-oak catwalks, 1.6m top drop hatches, hollow junctions with
## Bourdon pressure gauges & red valve handwheels, 1.8m jump gaps, and
## multi-tier one-way drop-downs into a vaulted brick cistern.

const SHELL_THICKNESS: float = 0.11
const CATWALK_WIDTH: float = 1.16
const CATWALK_THICKNESS: float = 0.09
const RAIL_HEIGHT: float = 0.96
const HATCH_LEN: float = 1.60
const UPPER_TIER_Y: float = -6.0
const LOWER_TIER_Y: float = -11.5
const CISTERN_FLOOR_Y: float = -14.2
const CISTERN_WATER_Y: float = -13.55

const CYAN_COLD_COLOR: Color = Color("38e2ff")
const BOILER_ORANGE_COLOR: Color = Color("ff9d42")
const INNER_LAMP_WARM_COLOR: Color = Color("ffd68a")
const INNER_LAMP_COOL_COLOR: Color = Color("c8f6ff")

static var _mat_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Material Helpers (100% derived from AcademyFurnitureCatalog.material(...))
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return AcademyFurnitureCatalog.material(preset)


static func _mat_tinted(
	key: String,
	base_preset: String,
	albedo: Color,
	roughness: float = -1.0,
	metallic: float = -1.0,
	rim: float = 0.0
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = _mat(base_preset).duplicate() as StandardMaterial3D
	m.albedo_color = albedo
	if roughness >= 0.0:
		m.roughness = roughness
	if metallic >= 0.0:
		m.metallic = metallic
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.72
	_mat_cache[key] = m
	return m


static func _mat_cast_iron() -> StandardMaterial3D:
	return _mat_tinted("v2_cast_iron", "iron_wrought", Color("2f3c4c"), 0.28, 0.74, 0.72)


static func _mat_cast_iron_inner() -> StandardMaterial3D:
	return _mat_tinted("v2_cast_iron_inner", "iron_wrought", Color("2a3645"), 0.32, 0.62, 0.62)


static func _mat_brass() -> StandardMaterial3D:
	return _mat("brass_antique")


static func _mat_catwalk_oak() -> StandardMaterial3D:
	return _mat("oak_aged")


static func _mat_valve_red() -> StandardMaterial3D:
	return _mat_tinted("v2_valve_red", "leather_oxblood", Color("8f211c"), 0.34, 0.35, 0.30)


static func _mat_deep_brick() -> StandardMaterial3D:
	return _mat_tinted("v2_deep_brick", "slate_honed", Color("503f38"), 0.80, 0.04, 0.24)


static func _mat_wet_stone() -> StandardMaterial3D:
	return _mat_tinted("v2_wet_stone", "slate_honed", Color("2d3844"), 0.44, 0.10, 0.36)


static func _mat_gauge_face() -> StandardMaterial3D:
	return _mat("linen_cream")


static func _mat_water() -> StandardMaterial3D:
	if _mat_cache.has("v2_cistern_water"):
		return _mat_cache["v2_cistern_water"] as StandardMaterial3D
	var m: StandardMaterial3D = _mat("slate_honed").duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.06, 0.19, 0.24, 0.84)
	m.roughness = 0.08
	m.metallic = 0.22
	m.metallic_specular = 0.90
	m.rim_enabled = true
	m.rim = 0.32
	m.rim_tint = 0.85
	_mat_cache["v2_cistern_water"] = m
	return m


static func _mat_emissive(key: String, col: Color, energy: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = _mat("beeswax_candle").duplicate() as StandardMaterial3D
	m.albedo_color = col
	m.roughness = 0.22
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


# ---------------------------------------------------------------------------
# Low-Level Mesh, Collider & Light Primitives
# ---------------------------------------------------------------------------

static func _add_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	node_name: String = "Box",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cyl(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Cyl",
	rot: Vector3 = Vector3.ZERO,
	radial_segments: int = 14
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = radial_segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_torus(
	parent: Node3D,
	inner_r: float,
	outer_r: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Torus",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 20
	mesh.ring_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_box_collider(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	node_name: String = "Col",
	rot: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = pos
	body.rotation = rot
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


static func _add_solid_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	node_name: String = "SolidBox",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = _add_box(parent, size, pos, mat, node_name, rot)
	_add_box_collider(parent, size, pos, "%s_Col" % node_name, rot)
	return mi


static func _add_omni_light(
	lights_parent: Node3D,
	pos: Vector3,
	col: Color,
	energy: float,
	omni_range: float,
	node_name: String = "PipeOmniLight",
	cast_shadow: bool = false
) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = col
	light.light_energy = energy
	light.omni_range = omni_range
	light.omni_attenuation = 1.22
	light.shadow_enabled = cast_shadow
	lights_parent.add_child(light)
	return light


static func _make_pipe_basis(forward_dir: Vector3) -> Basis:
	var f: Vector3 = forward_dir.normalized()
	var ref_up: Vector3 = Vector3.UP
	if absf(f.dot(ref_up)) > 0.97:
		ref_up = Vector3.RIGHT
	var r: Vector3 = ref_up.cross(f).normalized()
	var u: Vector3 = f.cross(r).normalized()
	return Basis(r, u, f)


# ---------------------------------------------------------------------------
# 1. Hollow 8-Panel Octagonal Riveted Pipe Segment (Dual-Mode: Inside + Top)
# ---------------------------------------------------------------------------

static func build_hollow_pipe_segment(
	parent: Node3D,
	p0: Vector3,
	p1: Vector3,
	radius: float = 1.15,
	with_catwalk: bool = true,
	open_top_hatch: bool = false
) -> Node3D:
	var root := Node3D.new()
	root.name = "HollowPipeSegment"
	if parent != null:
		parent.add_child(root)

	var delta: Vector3 = p1 - p0
	var length: float = delta.length()
	if length < 0.08:
		return root

	var eff_radius: float = maxf(0.85, radius)
	var wall_t: float = SHELL_THICKNESS
	var r_mid: float = eff_radius - wall_t * 0.5
	# Octagon side width at outer radius + 0.06m seam overlap for watertight bevels
	var panel_w: float = 2.0 * eff_radius * tan(PI / 8.0) + 0.06
	var half_len: float = length * 0.5
	var has_hatch: bool = open_top_hatch and length >= 2.20
	var hatch_half: float = minf(HATCH_LEN * 0.5, half_len - 0.35)

	root.position = (p0 + p1) * 0.5
	root.basis = _make_pipe_basis(delta)

	var iron_mat: StandardMaterial3D = _mat_cast_iron()
	var inner_mat: StandardMaterial3D = _mat_cast_iron_inner()
	var brass_mat: StandardMaterial3D = _mat_brass()
	var oak_mat: StandardMaterial3D = _mat_catwalk_oak()

	# 8 octagonal shell panels:
	# i = 0 -> bottom horizontal interior floor (-PI/2)
	# i = 4 -> top horizontal roof (+PI/2)
	for i: int in range(8):
		var angle: float = -PI * 0.5 + float(i) * (PI * 0.25)
		var normal_2d := Vector2(cos(angle), sin(angle))
		var rot_z: float = angle + PI * 0.5
		var panel_mat: StandardMaterial3D = inner_mat if i == 0 else iron_mat

		if has_hatch and i == 4:
			# Split top panel around the 1.6m drop hatch so player can fall cleanly inside
			var side_span: float = half_len - hatch_half
			if side_span > 0.08:
				var z_neg: float = -half_len + side_span * 0.5
				var z_pos: float = half_len - side_span * 0.5
				_add_solid_box(
					root,
					Vector3(panel_w, wall_t, side_span),
					Vector3(normal_2d.x * r_mid, normal_2d.y * r_mid, z_neg),
					panel_mat,
					"ShellPanel_4_Neg",
					Vector3(0.0, 0.0, rot_z)
				)
				_add_solid_box(
					root,
					Vector3(panel_w, wall_t, side_span),
					Vector3(normal_2d.x * r_mid, normal_2d.y * r_mid, z_pos),
					panel_mat,
					"ShellPanel_4_Pos",
					Vector3(0.0, 0.0, rot_z)
				)
		else:
			_add_solid_box(
				root,
				Vector3(panel_w, wall_t, length),
				Vector3(normal_2d.x * r_mid, normal_2d.y * r_mid, 0.0),
				panel_mat,
				"ShellPanel_%d" % i,
				Vector3(0.0, 0.0, rot_z)
			)

	# Interior bottom drainage ribs (visual only, flush enough never to snag player)
	var rib_count: int = maxi(2, int(floor(length / 1.1)))
	var rib_y: float = -(eff_radius - wall_t) + 0.012
	for r_idx: int in range(rib_count):
		var t_rib: float = (float(r_idx) + 0.5) / float(rib_count)
		var z_rib: float = lerpf(-half_len + 0.25, half_len - 0.25, t_rib)
		_add_box(
			root,
			Vector3(panel_w * 0.72, 0.024, 0.06),
			Vector3(0.0, rib_y, z_rib),
			brass_mat,
			"InnerRib_%d" % r_idx
		)

	# Brass riveted flange rings along the exterior (strictly outside shell, hollow!)
	var ring_positions: Array[float] = []
	ring_positions.append(-half_len + 0.14)
	ring_positions.append(half_len - 0.14)
	var mid_rings: int = int(floor(length / 3.0)) - 1
	for m_idx: int in range(mid_rings):
		var z_ring: float = lerpf(-half_len + 0.14, half_len - 0.14, float(m_idx + 1) / float(mid_rings + 1))
		if has_hatch and absf(z_ring) < hatch_half + 0.22:
			continue
		ring_positions.append(z_ring)

	var flange_r: float = eff_radius + 0.055
	var flange_w: float = 2.0 * (flange_r + 0.04) * tan(PI / 8.0) + 0.04
	for ring_i: int in range(ring_positions.size()):
		var rz: float = ring_positions[ring_i]
		for side_i: int in range(8):
			var a: float = -PI * 0.5 + float(side_i) * (PI * 0.25)
			var n2 := Vector2(cos(a), sin(a))
			_add_box(
				root,
				Vector3(flange_w, 0.09, 0.14),
				Vector3(n2.x * flange_r, n2.y * flange_r, rz),
				brass_mat,
				"BrassFlange_%d_%d" % [ring_i, side_i],
				Vector3(0.0, 0.0, a + PI * 0.5)
			)
			# Corner brass rivet bolt
			var va: float = a + PI / 8.0
			var vn := Vector2(cos(va), sin(va))
			_add_cyl(
				root,
				0.036,
				0.19,
				Vector3(vn.x * (flange_r + 0.03), vn.y * (flange_r + 0.03), rz),
				brass_mat,
				"Rivet_%d_%d" % [ring_i, side_i],
				Vector3(PI * 0.5, 0.0, 0.0),
				6
			)

	# Open 1.6m top drop hatch coaming + propped iron lid
	if has_hatch:
		var hatch_y: float = eff_radius + 0.10
		var hatch_w: float = panel_w * 0.92
		var rim_h: float = 0.16
		var rim_t: float = 0.09
		_add_box(root, Vector3(hatch_w + 0.12, rim_h, rim_t), Vector3(0.0, hatch_y, -hatch_half - rim_t * 0.5), brass_mat, "HatchRim_Neg")
		_add_box(root, Vector3(hatch_w + 0.12, rim_h, rim_t), Vector3(0.0, hatch_y, hatch_half + rim_t * 0.5), brass_mat, "HatchRim_Pos")
		_add_box(root, Vector3(rim_t, rim_h, hatch_half * 2.0 + rim_t * 2.0), Vector3(-hatch_w * 0.5 - rim_t * 0.5, hatch_y, 0.0), brass_mat, "HatchRim_L")
		_add_box(root, Vector3(rim_t, rim_h, hatch_half * 2.0 + rim_t * 2.0), Vector3(hatch_w * 0.5 + rim_t * 0.5, hatch_y, 0.0), brass_mat, "HatchRim_R")
		# Open hinged iron hatch lid propped open on the -Z side
		_add_box(
			root,
			Vector3(hatch_w * 0.94, 0.07, hatch_half * 1.55),
			Vector3(0.0, hatch_y + 0.56, -hatch_half - 0.24),
			iron_mat,
			"HatchLidOpen",
			Vector3(-1.26, 0.0, 0.0)
		)
		# Brass glow beacon strips inside the hatch lip to signal drop-in affordance
		var cyan_glow: StandardMaterial3D = _mat_emissive("v2_cyan_strip", CYAN_COLD_COLOR, 1.8)
		_add_box(root, Vector3(hatch_w * 0.85, 0.03, 0.04), Vector3(0.0, hatch_y - 0.05, hatch_half + 0.01), cyan_glow, "HatchGuideStrip")

	# 2 interior top-arch explosion-proof industrial lamps (emissive globe + low-radius fill)
	_build_interior_arch_lamps(root, length, eff_radius, wall_t, has_hatch, hatch_half, brass_mat)

	# Top iron-and-oak catwalk & handrails (skip if nearly vertical shaft)
	var pitch_abs: float = absf(delta.normalized().y)
	if with_catwalk and pitch_abs < 0.72:
		_build_pipe_catwalk(root, length, eff_radius, has_hatch, hatch_half, iron_mat, oak_mat, brass_mat, pitch_abs > 0.25)

	return root


static func _build_interior_arch_lamps(
	root: Node3D,
	length: float,
	eff_radius: float,
	wall_t: float,
	has_hatch: bool,
	hatch_half: float,
	brass_mat: StandardMaterial3D
) -> void:
	var half_len: float = length * 0.5
	var inner_top_y: float = eff_radius - wall_t
	var z_off: float = minf(half_len * 0.52, maxf(0.18, half_len - 0.30))
	if has_hatch:
		z_off = clampf(maxf(z_off, hatch_half + 0.34), 0.24, maxf(0.24, half_len - 0.22))

	var warm_globe_mat: StandardMaterial3D = _mat_emissive("v2_inner_lamp_warm", INNER_LAMP_WARM_COLOR, 2.6)
	var cool_globe_mat: StandardMaterial3D = _mat_emissive("v2_inner_lamp_cool", INNER_LAMP_COOL_COLOR, 2.6)
	var lamp_z_list: Array[float] = [-z_off, z_off]

	for l_idx: int in range(lamp_z_list.size()):
		var lz: float = lamp_z_list[l_idx]
		var is_warm: bool = (l_idx == 0)
		var lamp_col: Color = INNER_LAMP_WARM_COLOR if is_warm else INNER_LAMP_COOL_COLOR
		var globe_mat: StandardMaterial3D = warm_globe_mat if is_warm else cool_globe_mat
		# Brass bulkhead base flush to interior top arch
		_add_cyl(root, 0.11, 0.045, Vector3(0.0, inner_top_y - 0.025, lz), brass_mat, "InnerLampBase_%d" % l_idx, Vector3.ZERO, 10)
		# Subtle emissive explosion-proof glass dome
		_add_cyl(root, 0.075, 0.095, Vector3(0.0, inner_top_y - 0.085, lz), globe_mat, "InnerLampGlobe_%d" % l_idx, Vector3.ZERO, 10)
		# Protective brass guard ring
		_add_torus(root, 0.078, 0.098, Vector3(0.0, inner_top_y - 0.075, lz), brass_mat, "InnerLampGuard_%d" % l_idx)
		# Low-radius interior fill light illuminating octagonal walls & bottom ribs
		_add_omni_light(
			root,
			Vector3(0.0, inner_top_y - 0.24, lz),
			lamp_col,
			1.95,
			6.0,
			"InnerPipeLampOmni_%d" % l_idx,
			false
		)


static func _build_pipe_catwalk(
	root: Node3D,
	length: float,
	eff_radius: float,
	has_hatch: bool,
	hatch_half: float,
	iron_mat: StandardMaterial3D,
	oak_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D,
	add_cleats: bool
) -> void:
	var half_len: float = length * 0.5
	var deck_y: float = eff_radius + 0.14
	var deck_w: float = CATWALK_WIDTH

	# Walkable catwalk deck (split around open_top_hatch so drop-in hole stays clear)
	if has_hatch:
		var span: float = half_len - hatch_half - 0.06
		if span > 0.10:
			var zn: float = -half_len + span * 0.5
			var zp: float = half_len - span * 0.5
			_add_solid_box(root, Vector3(deck_w, CATWALK_THICKNESS, span), Vector3(0.0, deck_y, zn), oak_mat, "CatwalkDeck_Neg")
			_add_solid_box(root, Vector3(deck_w, CATWALK_THICKNESS, span), Vector3(0.0, deck_y, zp), oak_mat, "CatwalkDeck_Pos")
	else:
		_add_solid_box(root, Vector3(deck_w, CATWALK_THICKNESS, length), Vector3(0.0, deck_y, 0.0), oak_mat, "CatwalkDeck")

	# Iron side stringers along both edges
	for side_sign: float in [-1.0, 1.0]:
		var sx: float = side_sign * (deck_w * 0.5 + 0.03)
		var tag: String = "L" if side_sign < 0.0 else "R"
		_add_box(root, Vector3(0.06, 0.12, length), Vector3(sx, deck_y, 0.0), iron_mat, "CatwalkStringer_%s" % tag)

	# Saddle brackets connecting catwalk to pipe crown
	var bracket_count: int = maxi(2, int(floor(length / 2.2)) + 1)
	for b_idx: int in range(bracket_count):
		var zb: float = lerpf(-half_len + 0.35, half_len - 0.35, float(b_idx) / float(maxi(1, bracket_count - 1)))
		if has_hatch and absf(zb) < hatch_half + 0.18:
			continue
		_add_box(root, Vector3(deck_w + 0.16, 0.08, 0.12), Vector3(0.0, eff_radius + 0.05, zb), iron_mat, "CatwalkBracket_%d" % b_idx)

	# Anti-slip cleats for sloped cross-over pipes
	if add_cleats:
		var cleat_count: int = maxi(3, int(floor(length / 0.55)))
		for c_idx: int in range(cleat_count):
			var zc: float = lerpf(-half_len + 0.2, half_len - 0.2, float(c_idx) / float(maxi(1, cleat_count - 1)))
			if has_hatch and absf(zc) < hatch_half + 0.15:
				continue
			_add_box(root, Vector3(deck_w * 0.86, 0.025, 0.05), Vector3(0.0, deck_y + CATWALK_THICKNESS * 0.5 + 0.01, zc), iron_mat, "Cleat_%d" % c_idx)

	# Visual wrought-iron & brass handrails (kept non-blocking so players can leap between pipes cleanly)
	var post_count: int = maxi(2, int(floor(length / 1.9)) + 1)
	var rail_top_y: float = deck_y + RAIL_HEIGHT
	var rail_mid_y: float = deck_y + RAIL_HEIGHT * 0.52
	for side_sign: float in [-1.0, 1.0]:
		var rx: float = side_sign * (deck_w * 0.5 + 0.02)
		var tag: String = "L" if side_sign < 0.0 else "R"
		# Top brass handrail & mid wrought-iron bar (leave short 0.9m leap bays near ends)
		var rail_len: float = maxf(0.4, length - 0.4)
		_add_box(root, Vector3(0.045, 0.045, rail_len), Vector3(rx, rail_top_y, 0.0), brass_mat, "TopRail_%s" % tag)
		_add_box(root, Vector3(0.035, 0.035, rail_len), Vector3(rx, rail_mid_y, 0.0), iron_mat, "MidRail_%s" % tag)
		for p_idx: int in range(post_count):
			var zp: float = lerpf(-half_len + 0.22, half_len - 0.22, float(p_idx) / float(maxi(1, post_count - 1)))
			_add_box(root, Vector3(0.05, RAIL_HEIGHT, 0.05), Vector3(rx, deck_y + RAIL_HEIGHT * 0.5, zp), iron_mat, "RailPost_%s_%d" % [tag, p_idx])


# ---------------------------------------------------------------------------
# 2. Hollow Pipe Junction (T / L / X / DROP) + Red Valve + Bourdon Gauge + Cyan Light
# ---------------------------------------------------------------------------

static func build_hollow_pipe_junction(
	parent: Node3D,
	center: Vector3,
	radius: float = 1.20,
	kind: String = "T",
	has_sump_hole: bool = false
) -> Node3D:
	var root := Node3D.new()
	root.name = "HollowPipeJunction_%s" % kind.to_upper()
	root.position = center
	if parent != null:
		parent.add_child(root)

	var eff_r: float = maxf(0.95, radius)
	var half_ext: float = eff_r * 1.16
	var span: float = half_ext * 2.0
	var wall_t: float = 0.14
	var opening_w: float = eff_r * 1.78
	var opening_h: float = eff_r * 1.78

	var iron_mat: StandardMaterial3D = _mat_cast_iron()
	var inner_mat: StandardMaterial3D = _mat_cast_iron_inner()
	var brass_mat: StandardMaterial3D = _mat_brass()
	var valve_mat: StandardMaterial3D = _mat_valve_red()
	var gauge_mat: StandardMaterial3D = _mat_gauge_face()
	var cyan_glow: StandardMaterial3D = _mat_emissive("v2_cyan_bulb", CYAN_COLD_COLOR, 2.4)

	var k: String = kind.to_upper()
	var open_neg_x: bool = true
	var open_pos_x: bool = (k != "L" and k != "ELBOW")
	var open_pos_z: bool = (k == "T" or k == "L" or k == "ELBOW" or k == "X" or k == "CROSS")
	var open_neg_z: bool = (k == "X" or k == "CROSS")
	var open_top: bool = (k == "DROP" or k == "WELL" or k == "SHAFT")
	var open_bottom: bool = has_sump_hole or (k == "DROP" or k == "WELL" or k == "SHAFT")

	# Floor slab (solid or framed 1.55m sump drop hole)
	var floor_y: float = -eff_r + wall_t * 0.5
	if open_bottom:
		var hole_s: float = minf(1.56, span - 0.56)
		var apron: float = (span - hole_s) * 0.5
		_add_solid_box(root, Vector3(span, wall_t, apron), Vector3(0.0, floor_y, -(hole_s + apron) * 0.5), inner_mat, "SumpFloor_NegZ")
		_add_solid_box(root, Vector3(span, wall_t, apron), Vector3(0.0, floor_y, (hole_s + apron) * 0.5), inner_mat, "SumpFloor_PosZ")
		_add_solid_box(root, Vector3(apron, wall_t, hole_s), Vector3(-(hole_s + apron) * 0.5, floor_y, 0.0), inner_mat, "SumpFloor_NegX")
		_add_solid_box(root, Vector3(apron, wall_t, hole_s), Vector3((hole_s + apron) * 0.5, floor_y, 0.0), inner_mat, "SumpFloor_PosX")
		# Brass sump drop collar
		var collar_y: float = floor_y - 0.12
		_add_box(root, Vector3(hole_s + 0.16, 0.24, 0.08), Vector3(0.0, collar_y, -hole_s * 0.5), brass_mat, "SumpCollar_NegZ")
		_add_box(root, Vector3(hole_s + 0.16, 0.24, 0.08), Vector3(0.0, collar_y, hole_s * 0.5), brass_mat, "SumpCollar_PosZ")
		_add_box(root, Vector3(0.08, 0.24, hole_s), Vector3(-hole_s * 0.5, collar_y, 0.0), brass_mat, "SumpCollar_NegX")
		_add_box(root, Vector3(0.08, 0.24, hole_s), Vector3(hole_s * 0.5, collar_y, 0.0), brass_mat, "SumpCollar_PosX")
	else:
		_add_solid_box(root, Vector3(span, wall_t, span), Vector3(0.0, floor_y, 0.0), inner_mat, "JunctionFloor")

	# Roof slab (walkable catwalk deck or open drop-well collar)
	var roof_y: float = eff_r + wall_t * 0.5
	if open_top:
		var hole_t: float = minf(1.60, span - 0.56)
		var apron_t: float = (span - hole_t) * 0.5
		_add_solid_box(root, Vector3(span, wall_t, apron_t), Vector3(0.0, roof_y, -(hole_t + apron_t) * 0.5), iron_mat, "DropRoof_NegZ")
		_add_solid_box(root, Vector3(span, wall_t, apron_t), Vector3(0.0, roof_y, (hole_t + apron_t) * 0.5), iron_mat, "DropRoof_PosZ")
		_add_solid_box(root, Vector3(apron_t, wall_t, hole_t), Vector3(-(hole_t + apron_t) * 0.5, roof_y, 0.0), iron_mat, "DropRoof_NegX")
		_add_solid_box(root, Vector3(apron_t, wall_t, hole_t), Vector3((hole_t + apron_t) * 0.5, roof_y, 0.0), iron_mat, "DropRoof_PosX")
		_add_box(root, Vector3(hole_t + 0.18, 0.18, 0.09), Vector3(0.0, roof_y + 0.12, -hole_t * 0.5), brass_mat, "TopWellRim_NegZ")
		_add_box(root, Vector3(hole_t + 0.18, 0.18, 0.09), Vector3(0.0, roof_y + 0.12, hole_t * 0.5), brass_mat, "TopWellRim_PosZ")
	else:
		_add_solid_box(root, Vector3(span, wall_t, span), Vector3(0.0, roof_y, 0.0), iron_mat, "JunctionRoof")
		# Walkable catwalk crossover plate on top of junction
		_add_box(root, Vector3(span * 0.72, 0.05, span * 0.72), Vector3(0.0, roof_y + wall_t * 0.5 + 0.025, 0.0), _mat_catwalk_oak(), "JunctionTopDeck")

	# 4 vertical faces: open portal frames or solid bulkhead plates
	_build_junction_face(root, Vector3(-half_ext, 0.0, 0.0), 0.0, true, open_neg_x, span, eff_r * 2.0, opening_w, opening_h, wall_t, iron_mat, brass_mat, "NegX")
	_build_junction_face(root, Vector3(half_ext, 0.0, 0.0), 0.0, true, open_pos_x, span, eff_r * 2.0, opening_w, opening_h, wall_t, iron_mat, brass_mat, "PosX")
	_build_junction_face(root, Vector3(0.0, 0.0, -half_ext), 0.0, false, open_neg_z, span, eff_r * 2.0, opening_w, opening_h, wall_t, iron_mat, brass_mat, "NegZ")
	_build_junction_face(root, Vector3(0.0, 0.0, half_ext), 0.0, false, open_pos_z, span, eff_r * 2.0, opening_w, opening_h, wall_t, iron_mat, brass_mat, "PosZ")

	# Heavy brass corner reinforcement columns
	for cx: float in [-half_ext, half_ext]:
		for cz: float in [-half_ext, half_ext]:
			_add_box(root, Vector3(0.22, eff_r * 2.15, 0.22), Vector3(cx, 0.0, cz), brass_mat, "CornerStrut")

	# Red cast-iron valve handwheel mounted on exterior (-Z bulkhead or corner)
	var valve_pos := Vector3(0.0, 0.18, -half_ext - 0.28) if not open_neg_z else Vector3(half_ext + 0.28, 0.25, -half_ext * 0.65)
	var valve_rot := Vector3(PI * 0.5, 0.0, 0.0) if not open_neg_z else Vector3(0.0, 0.0, PI * 0.5)
	_build_red_valve_wheel(root, valve_pos, valve_rot, valve_mat, brass_mat)

	# 1900 Brass Bourdon Pressure Gauge mounted beside the valve
	var gauge_pos := Vector3(0.66, 0.42, -half_ext - 0.16) if not open_neg_z else Vector3(half_ext + 0.16, 0.62, -half_ext * 0.35)
	var gauge_rot := Vector3(PI * 0.5, 0.0, 0.0) if not open_neg_z else Vector3(0.0, 0.0, PI * 0.5)
	_build_bourdon_pressure_gauge(root, gauge_pos, gauge_rot, brass_mat, gauge_mat, iron_mat)

	# Cyan rim OmniLight3D + caged bulkhead lamp inside/near junction crown
	var lamp_pos := Vector3(0.0, eff_r - 0.22, 0.0)
	_add_cyl(root, 0.13, 0.22, lamp_pos, cyan_glow, "JunctionCyanLamp", Vector3.ZERO, 10)
	_add_torus(root, 0.11, 0.15, lamp_pos + Vector3(0.0, 0.08, 0.0), brass_mat, "LampCageRim")
	_add_omni_light(root, lamp_pos - Vector3(0.0, 0.12, 0.0), CYAN_COLD_COLOR, 2.6, 11.5, "JunctionCyanOmni", false)

	return root


static func _build_junction_face(
	root: Node3D,
	face_pos: Vector3,
	_unused_rot: float,
	is_x_face: bool,
	is_open: bool,
	span: float,
	height: float,
	opening_w: float,
	opening_h: float,
	wall_t: float,
	iron_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D,
	tag: String
) -> void:
	var frame_root := Node3D.new()
	frame_root.name = "Face_%s" % tag
	frame_root.position = face_pos
	if is_x_face:
		frame_root.rotation.y = PI * 0.5
	root.add_child(frame_root)

	if not is_open:
		_add_solid_box(frame_root, Vector3(span, height, wall_t), Vector3.ZERO, iron_mat, "Bulkhead_%s" % tag)
		# Brass cross-brace on closed bulkhead
		_add_box(frame_root, Vector3(span * 0.85, 0.12, wall_t + 0.06), Vector3.ZERO, brass_mat, "BulkheadBraceH_%s" % tag)
		_add_box(frame_root, Vector3(0.12, height * 0.85, wall_t + 0.06), Vector3.ZERO, brass_mat, "BulkheadBraceV_%s" % tag)
		return

	# Open hollow portal frame (lintel, sill, left & right jambs)
	var jamb_w: float = maxf(0.14, (span - opening_w) * 0.5)
	var lintel_h: float = maxf(0.14, (height - opening_h) * 0.5)
	_add_solid_box(frame_root, Vector3(span, lintel_h, wall_t), Vector3(0.0, (opening_h + lintel_h) * 0.5, 0.0), iron_mat, "PortalLintel_%s" % tag)
	_add_solid_box(frame_root, Vector3(span, lintel_h, wall_t), Vector3(0.0, -(opening_h + lintel_h) * 0.5, 0.0), iron_mat, "PortalSill_%s" % tag)
	_add_solid_box(frame_root, Vector3(jamb_w, opening_h, wall_t), Vector3(-(opening_w + jamb_w) * 0.5, 0.0, 0.0), iron_mat, "PortalJambL_%s" % tag)
	_add_solid_box(frame_root, Vector3(jamb_w, opening_h, wall_t), Vector3((opening_w + jamb_w) * 0.5, 0.0, 0.0), iron_mat, "PortalJambR_%s" % tag)
	# Brass portal flange collar
	_add_box(frame_root, Vector3(opening_w + 0.24, 0.10, wall_t + 0.08), Vector3(0.0, opening_h * 0.5 + 0.05, 0.0), brass_mat, "FlangeTop_%s" % tag)
	_add_box(frame_root, Vector3(opening_w + 0.24, 0.10, wall_t + 0.08), Vector3(0.0, -opening_h * 0.5 - 0.05, 0.0), brass_mat, "FlangeBot_%s" % tag)


static func _build_red_valve_wheel(
	parent: Node3D,
	pos: Vector3,
	rot: Vector3,
	valve_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D
) -> void:
	var wheel := Node3D.new()
	wheel.name = "RedValveHandwheel"
	wheel.position = pos
	wheel.rotation = rot
	parent.add_child(wheel)

	# Threaded brass stem back into the bulkhead
	_add_cyl(wheel, 0.055, 0.36, Vector3(0.0, 0.16, 0.0), brass_mat, "ValveStem", Vector3.ZERO, 10)
	_add_cyl(wheel, 0.10, 0.09, Vector3.ZERO, brass_mat, "ValveHub", Vector3.ZERO, 10)
	# Red cast-iron rim
	_add_torus(wheel, 0.28, 0.36, Vector3.ZERO, valve_mat, "ValveRim")
	# 4 spokes
	_add_box(wheel, Vector3(0.62, 0.045, 0.045), Vector3.ZERO, valve_mat, "SpokeA")
	_add_box(wheel, Vector3(0.045, 0.045, 0.62), Vector3.ZERO, valve_mat, "SpokeB")


static func _build_bourdon_pressure_gauge(
	parent: Node3D,
	pos: Vector3,
	rot: Vector3,
	brass_mat: StandardMaterial3D,
	face_mat: StandardMaterial3D,
	iron_mat: StandardMaterial3D
) -> void:
	var gauge := Node3D.new()
	gauge.name = "BourdonPressureGauge"
	gauge.position = pos
	gauge.rotation = rot
	parent.add_child(gauge)

	# Brass siphon stem & cylindrical bezel
	_add_cyl(gauge, 0.025, 0.28, Vector3(0.0, 0.0, 0.24), brass_mat, "SiphonTube", Vector3(PI * 0.5, 0.0, 0.0), 8)
	_add_cyl(gauge, 0.19, 0.09, Vector3.ZERO, brass_mat, "GaugeBezel", Vector3.ZERO, 16)
	# Cream enamel dial face
	_add_cyl(gauge, 0.155, 0.02, Vector3(0.0, -0.045, 0.0), face_mat, "GaugeDial", Vector3.ZERO, 16)
	# Iron Bourdon indicator needle
	_add_box(gauge, Vector3(0.13, 0.015, 0.018), Vector3(0.03, -0.06, -0.02), iron_mat, "GaugeNeedle", Vector3(0.0, 0.55, 0.0))
	_add_cyl(gauge, 0.024, 0.03, Vector3(0.0, -0.06, 0.0), brass_mat, "NeedlePin", Vector3.ZERO, 8)


# ---------------------------------------------------------------------------
# 3. Two-Tier Underworks Labyrinth (Y = -6.0m & Y = -11.5m, 18+ Hollow Pipes)
# ---------------------------------------------------------------------------

static func build_underworks_labyrinth(
	parent: Node3D,
	lights_root: Node3D,
	seed_val: int = 1900
) -> Dictionary:
	var root := Node3D.new()
	root.name = "CitadelV2UnderworksLabyrinth"
	if parent != null:
		parent.add_child(root)

	var light_target: Node3D = lights_root if lights_root != null else root
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var pipe_count: int = 0
	var light_count: int = 0

	var u_y: float = UPPER_TIER_Y
	var l_y: float = LOWER_TIER_Y

	# -----------------------------------------------------------------------
	# A. Deep-Well Vaulted Brick & Stone Cistern Chamber + Standing Water
	# -----------------------------------------------------------------------
	_build_cistern_chamber(root)

	# -----------------------------------------------------------------------
	# B. UPPER TIER (Y = -6.0m): Main Trunks, Jump Gaps, Diagonal 35° & Curved Twin Pipes
	# -----------------------------------------------------------------------
	# 1-2. West & East main trunk pipes flanking central T-junction (with 1.6m top drop hatch on East trunk)
	build_hollow_pipe_segment(root, Vector3(-17.5, u_y, 0.0), Vector3(-1.4, u_y, 0.0), 1.15, true, false)
	pipe_count += 1
	build_hollow_pipe_segment(root, Vector3(1.4, u_y, 0.0), Vector3(13.0, u_y, 0.0), 1.15, true, true)
	pipe_count += 1
	# Central Upper T-Junction (connects West, East, and South branch)
	build_hollow_pipe_junction(root, Vector3(0.0, u_y, 0.0), 1.20, "T", false)
	light_count += 1

	# 3. South branch from central T-junction with a 1.8m jumpable gap before South Drop-Well!
	build_hollow_pipe_segment(root, Vector3(0.0, u_y, 1.4), Vector3(0.0, u_y, 8.2), 1.15, true, false)
	pipe_count += 1
	# Jump Gap #1: Z = 8.2m -> Z = 10.0m (exact 1.80m clear leap!)
	build_hollow_pipe_segment(root, Vector3(0.0, u_y, 10.0), Vector3(0.0, u_y, 16.5), 1.15, true, true)
	pipe_count += 1

	# 4-5. Curved Twin Pipes (弯曲双管) sweeping from West-North to North-East (3 segments each = 6 segments!)
	var twin_a_pts: Array[Vector3] = [
		Vector3(-15.0, u_y, -5.0),
		Vector3(-10.2, u_y, -10.8),
		Vector3(-3.2, u_y, -13.6),
		Vector3(4.5, u_y, -13.6)
	]
	var twin_b_pts: Array[Vector3] = [
		Vector3(-12.2, u_y, -3.4),
		Vector3(-8.2, u_y, -8.2),
		Vector3(-2.4, u_y, -10.6),
		Vector3(4.5, u_y, -10.6)
	]
	for idx: int in range(3):
		build_hollow_pipe_segment(root, twin_a_pts[idx], twin_a_pts[idx + 1], 1.12, true, idx == 1)
		pipe_count += 1
		build_hollow_pipe_segment(root, twin_b_pts[idx], twin_b_pts[idx + 1], 1.12, true, false)
		pipe_count += 1

	# 6. Diagonal 35° Cross-Over Pipe #1 (horizontal 35° yaw crossing from SW to NE)
	build_hollow_pipe_segment(root, Vector3(-13.5, u_y, 9.5), Vector3(-4.2, u_y, 3.0), 1.15, true, false)
	pipe_count += 1

	# 7. Diagonal 35° Inclined Cross-Over Pipe #2 (sloping down from Upper Tier Y=-6.0 to Lower Tier Y=-11.5)
	# Horizontal run ~7.85m, vertical drop 5.5m -> atan2(5.5, 7.85) ≈ 35.0°!
	build_hollow_pipe_segment(root, Vector3(13.2, u_y, -1.8), Vector3(13.2, l_y, -9.65), 1.15, true, false)
	pipe_count += 1

	# 8. Upper East Overhang Pipe (One-Way Drop #2: drops from upper pipe top straight onto Lower East pipe hatch)
	build_hollow_pipe_segment(root, Vector3(6.5, u_y, 4.8), Vector3(14.5, u_y, 4.8), 1.15, true, false)
	pipe_count += 1
	# Upper North-East Sump Drop Junction (One-Way Drop #3: has_sump_hole = true -> drops to lower cistern trunk)
	build_hollow_pipe_junction(root, Vector3(6.0, u_y, -12.0), 1.22, "DROP", true)
	light_count += 1

	# -----------------------------------------------------------------------
	# C. LOWER TIER (Y = -11.5m): Deep Cistern Conduits, Jump Gaps & Catch Pipes
	# -----------------------------------------------------------------------
	# 9-10. Lower Main West-East Spine (catches Drop #1 from Upper East hatch & Drop #3 from NE Sump)
	build_hollow_pipe_segment(root, Vector3(-18.0, l_y, 0.0), Vector3(-1.4, l_y, 0.0), 1.18, true, true)
	pipe_count += 1
	build_hollow_pipe_segment(root, Vector3(1.4, l_y, 0.0), Vector3(16.5, l_y, 0.0), 1.18, true, true)
	pipe_count += 1
	# Lower Central X-Junction with sump grate
	build_hollow_pipe_junction(root, Vector3(0.0, l_y, 0.0), 1.24, "X", true)
	light_count += 1

	# 11-12. Lower North Boiler Feed Pipe (with 1.8m jumpable gap toward the distant orange boiler!)
	build_hollow_pipe_segment(root, Vector3(0.0, l_y, -1.4), Vector3(0.0, l_y, -9.2), 1.15, true, false)
	pipe_count += 1
	# Jump Gap #2: Z = -9.2m -> Z = -11.0m (exact 1.80m clear leap over cistern water!)
	build_hollow_pipe_segment(root, Vector3(0.0, l_y, -11.0), Vector3(0.0, l_y, -18.8), 1.15, true, false)
	pipe_count += 1

	# 13-14. Lower South Conduit & Catch-Pipe beneath Upper South Drop
	build_hollow_pipe_segment(root, Vector3(0.0, l_y, 1.4), Vector3(0.0, l_y, 15.5), 1.15, true, true)
	pipe_count += 1
	build_hollow_pipe_junction(root, Vector3(0.0, l_y, 16.9), 1.20, "L", false)
	light_count += 1

	# 15. Lower East Catch-Pipe directly below Upper East Overhang (One-Way Drop #2 landing with open_top_hatch = true)
	build_hollow_pipe_segment(root, Vector3(5.5, l_y, 4.8), Vector3(16.0, l_y, 4.8), 1.18, true, true)
	pipe_count += 1

	# 16. Lower NE Catch-Pipe directly below Upper NE DROP Junction (One-Way Drop #3 landing)
	build_hollow_pipe_segment(root, Vector3(6.0, l_y, -17.5), Vector3(6.0, l_y, -6.5), 1.18, true, true)
	pipe_count += 1

	# 17. Lower Diagonal 35° Cross-Over Pipe #3 (SW cistern diagonal bridge)
	build_hollow_pipe_segment(root, Vector3(-15.5, l_y, 12.0), Vector3(-5.2, l_y, 4.8), 1.15, true, false)
	pipe_count += 1

	# 18. Lower West Parallel Twin Pipe (1.8m lateral leap from Lower Main West Spine!)
	# Spine outer edge at Z = -1.18m, parallel twin outer edge at Z = -2.98m -> center at Z = -4.16m (exact 1.80m gap!)
	build_hollow_pipe_segment(root, Vector3(-16.0, l_y, -4.16), Vector3(-4.5, l_y, -4.16), 1.18, true, false)
	pipe_count += 1

	# 19. Lower West-South Drain Branch
	build_hollow_pipe_segment(root, Vector3(-1.4, l_y, 16.9), Vector3(-14.0, l_y, 16.9), 1.15, true, false)
	pipe_count += 1

	# 20. Upper-to-Lower Steep Auxiliary Sloped Steam Pipe (NW 35° visual/traversable ramp)
	build_hollow_pipe_segment(root, Vector3(-14.5, u_y, -5.0), Vector3(-14.5, l_y, -12.85), 1.12, true, false)
	pipe_count += 1

	# -----------------------------------------------------------------------
	# D. Distant Boiler Furnace Facade (Warm Orange #ff9d42 Focal Point)
	# -----------------------------------------------------------------------
	_build_distant_boiler_furnace(root, Vector3(0.0, l_y + 1.2, -21.2))

	# -----------------------------------------------------------------------
	# E. High-Contrast Lighting: Cyan Cold Rim (#38e2ff) vs. Boiler Warm Orange (#ff9d42)
	# -----------------------------------------------------------------------
	var cyan_light_positions: Array[Vector3] = [
		Vector3(-9.5, u_y + 2.4, 0.0),
		Vector3(7.5, u_y + 2.4, 0.0),
		Vector3(-7.0, u_y + 2.2, -9.8),
		Vector3(0.0, u_y + 2.1, 9.1),       # Illuminates Jump Gap #1
		Vector3(10.5, u_y + 2.1, 4.8),      # Illuminates One-Way Drop #2
		Vector3(-9.0, l_y + 2.3, -2.1),     # Illuminates lateral 1.8m leap
		Vector3(8.5, l_y + 2.3, 4.8),       # Lower East catch-pipe cyan rim
		Vector3(0.0, l_y + 2.2, -10.1),     # Illuminates Jump Gap #2 over water
		Vector3(-10.0, l_y + 2.1, 9.0)
	]
	for c_idx: int in range(cyan_light_positions.size()):
		var jitter: float = rng.randf_range(-0.18, 0.18)
		var lpos: Vector3 = cyan_light_positions[c_idx] + Vector3(jitter, 0.0, jitter)
		_add_omni_light(
			light_target,
			lpos,
			CYAN_COLD_COLOR,
			4.2,
			16.0,
			"UnderworksCyanRim_%d" % c_idx,
			false
		)
		light_count += 1

	# Warm orange distant boiler furnace lights (#ff9d42) for dramatic depth contrast
	var boiler_light_positions: Array[Vector3] = [
		Vector3(0.0, l_y + 1.8, -19.2),
		Vector3(-5.2, l_y + 3.2, -19.6),
		Vector3(5.2, l_y + 3.2, -19.6),
		Vector3(0.0, u_y + 1.4, -18.5)
	]
	for b_idx: int in range(boiler_light_positions.size()):
		_add_omni_light(
			light_target,
			boiler_light_positions[b_idx],
			BOILER_ORANGE_COLOR,
			4.8,
			18.0,
			"BoilerWarmOrange_%d" % b_idx,
			false
		)
		light_count += 1

	# Account for the 2 interior arch lamps built inside each hollow pipe segment
	light_count += pipe_count * 2

	return {
		"root": root,
		"pipe_count": pipe_count,
		"light_count": light_count
	}


# ---------------------------------------------------------------------------
# Cistern Architecture & Distant Boiler Helpers
# ---------------------------------------------------------------------------

static func _build_cistern_chamber(parent: Node3D) -> void:
	var cistern := Node3D.new()
	cistern.name = "DeepWellBrickCistern"
	parent.add_child(cistern)

	var brick_mat: StandardMaterial3D = _mat_deep_brick()
	var stone_mat: StandardMaterial3D = _mat_wet_stone()
	var iron_mat: StandardMaterial3D = _mat_cast_iron()
	var water_mat: StandardMaterial3D = _mat_water()

	var half_w: float = 20.5
	var half_d: float = 21.8
	var wall_h: float = 14.5
	var wall_mid_y: float = CISTERN_FLOOR_Y + wall_h * 0.5

	# Submerged stone cistern floor (solid collider so player never falls into void)
	_add_solid_box(
		cistern,
		Vector3(half_w * 2.0 + 1.0, 0.8, half_d * 2.0 + 1.0),
		Vector3(0.0, CISTERN_FLOOR_Y - 0.4, 0.0),
		stone_mat,
		"CisternFloor"
	)

	# Standing dark reflective cistern water surface (visual only)
	_add_box(
		cistern,
		Vector3(half_w * 2.0, 0.06, half_d * 2.0),
		Vector3(0.0, CISTERN_WATER_Y, 0.0),
		water_mat,
		"CisternWaterPlane"
	)

	# 4 deep-well brick perimeter walls
	_add_solid_box(cistern, Vector3(half_w * 2.0, wall_h, 0.8), Vector3(0.0, wall_mid_y, -half_d), brick_mat, "CisternWall_North")
	_add_solid_box(cistern, Vector3(half_w * 2.0, wall_h, 0.8), Vector3(0.0, wall_mid_y, half_d), brick_mat, "CisternWall_South")
	_add_solid_box(cistern, Vector3(0.8, wall_h, half_d * 2.0), Vector3(-half_w, wall_mid_y, 0.0), brick_mat, "CisternWall_West")
	_add_solid_box(cistern, Vector3(0.8, wall_h, half_d * 2.0), Vector3(half_w, wall_mid_y, 0.0), brick_mat, "CisternWall_East")

	# Vaulted masonry pilasters & iron tie-beams for Leyndell cathedral-sewer scale
	for px: float in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		_add_box(cistern, Vector3(1.1, wall_h, 1.1), Vector3(px, wall_mid_y, -half_d + 0.6), stone_mat, "NorthPilaster")
		_add_box(cistern, Vector3(1.1, wall_h, 1.1), Vector3(px, wall_mid_y, half_d - 0.6), stone_mat, "SouthPilaster")
	for pz: float in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		_add_box(cistern, Vector3(1.1, wall_h, 1.1), Vector3(-half_w + 0.6, wall_mid_y, pz), stone_mat, "WestPilaster")
		_add_box(cistern, Vector3(1.1, wall_h, 1.1), Vector3(half_w - 0.6, wall_mid_y, pz), stone_mat, "EastPilaster")
		# Overhead iron tie-beam spanning the deep well
		_add_box(cistern, Vector3(half_w * 2.0 - 1.0, 0.36, 0.32), Vector3(0.0, -1.8, pz), iron_mat, "OverheadTieBeam")

	# Massive masonry support piers rising from cistern floor under key junctions
	var pier_coords: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(6.0, -12.0),
		Vector2(-12.0, -4.0),
		Vector2(12.0, 4.8),
		Vector2(0.0, 16.9)
	]
	for p_idx: int in range(pier_coords.size()):
		var pc: Vector2 = pier_coords[p_idx]
		_add_solid_box(
			cistern,
			Vector3(1.5, 2.2, 1.5),
			Vector3(pc.x, CISTERN_FLOOR_Y + 1.1, pc.y),
			stone_mat,
			"CisternSupportPier_%d" % p_idx
		)


static func _build_distant_boiler_furnace(parent: Node3D, pos: Vector3) -> void:
	var boiler := Node3D.new()
	boiler.name = "DistantBoilerFurnace"
	boiler.position = pos
	parent.add_child(boiler)

	var iron_mat: StandardMaterial3D = _mat_cast_iron()
	var brass_mat: StandardMaterial3D = _mat_brass()
	var fire_mat: StandardMaterial3D = _mat_emissive("v2_boiler_ember", BOILER_ORANGE_COLOR, 4.5)

	# Colossal horizontal 1900 industrial boiler drum
	_add_cyl(boiler, 2.4, 10.5, Vector3(0.0, 2.4, 0.0), iron_mat, "BoilerDrum", Vector3(0.0, 0.0, PI * 0.5), 18)
	# Brass pressure bands around boiler drum
	for bx: float in [-4.0, -1.4, 1.4, 4.0]:
		_add_cyl(boiler, 2.52, 0.24, Vector3(bx, 2.4, 0.0), brass_mat, "BoilerBand", Vector3(0.0, 0.0, PI * 0.5), 18)

	# 3 glowing orange furnace firebox grates at base
	for fx: float in [-3.4, 0.0, 3.4]:
		_add_box(boiler, Vector3(2.1, 1.6, 0.32), Vector3(fx, -0.35, 1.35), fire_mat, "FurnaceFirebox")
		# Vertical iron grate bars across glowing embers
		for gx: float in [-0.75, -0.25, 0.25, 0.75]:
			_add_box(boiler, Vector3(0.09, 1.72, 0.14), Vector3(fx + gx, -0.35, 1.56), iron_mat, "FireboxGrateBar")
		_add_box(boiler, Vector3(2.35, 0.18, 0.40), Vector3(fx, 0.52, 1.45), brass_mat, "FireboxLintel")
