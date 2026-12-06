extends RefCounted
class_name CitadelV2ExteriorDistrict
## Citadel V2 — Pure Exterior 3D Vertical Topography & Pathing Precinct (zone_exterior).
## Stormveil whitebox-inspired pure architectural playfield with ZERO fake building shells
## and ZERO glowing-window hollow boxes. Every structure is real walkable stone, masonry,
## cast iron, antique brass, or aged oak with Layer-1 StaticBody3D colliders:
##   Tier 0 (Y = -4.2m):  Sunken 1900 Metropolitan Dual-Track Railway Trench, sleepers,
##                        battered retaining walls, warm signal lamps & sunken platforms.
##   Tier 1 (Y =  0.0m):  Central Flagstone Courtyard Plaza, Open 1900 Stone Cloister Arcade
##                        (true open-arch colonnade), cast-iron streetlamps & central stone fountain.
##   Tier 2 (Y = +5.5m):  +18° rotated West Cliff Rampart Wallwalk (crenellated parapet +
##                        cantilevered wall-hugging stone stairs) & -14° NW Stepped Terrace Ruins.
##   Tier 3 (Y = +11.5m): High-Altitude Flying Buttress Walkways, Cross-Trench Cast-Iron Truss
##                        Skybridge & Elevated Ridge Platforms with ΔY = 5.5m one-way drop-downs.
##   Portals (6):         Deep recessed stone arched portal thresholds (warm amber / cyan-green
##                        interior spill glow) embedded into cliff walls, cloister end, trench
##                        retaining walls, and flying-buttress terminal abutments.
##
## 100% derived from AcademyFurnitureCatalog.material(...). Strictly typed GDScript; zero Label3D.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const SITE_HALF: float = 60.0        # 120m x 120m exterior site (-60..+60)
const TRENCH_HALF_W: float = 6.0     # 12m wide E-W sunken railway trench (Z in [-6, +6])
const TRENCH_DEPTH: float = -4.2     # -4.2m ballast bed elevation
const PLATFORM_Y: float = -3.65      # Sunken maintenance / boarding platform elevation
const MID_RAMPART_Y: float = 5.5     # Mid-tier cliff ramparts & NW terrace ruins elevation
const SKYWAY_Y: float = 11.5         # High-altitude flying buttress & truss skybridge elevation
const DROP_LIP_Y: float = 11.0       # Stepped drop-off lip (ΔY = 5.5m down to Y = +5.5m)

static var _derived_mats: Dictionary = {}


# ---------------------------------------------------------------------------
# Material Helpers (100% derived from AcademyFurnitureCatalog.material)
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return FurnitureCatalog.material(preset)


static func _mat_tinted(
	cache_key: String,
	base_preset: String,
	albedo: Color,
	roughness: float = -1.0,
	metallic: float = -1.0
) -> StandardMaterial3D:
	if _derived_mats.has(cache_key):
		return _derived_mats[cache_key] as StandardMaterial3D
	var m: StandardMaterial3D = _mat(base_preset).duplicate() as StandardMaterial3D
	m.albedo_color = albedo
	if roughness >= 0.0:
		m.roughness = roughness
	if metallic >= 0.0:
		m.metallic = metallic
	_derived_mats[cache_key] = m
	return m


static func _mat_emissive(cache_key: String, color: Color, energy: float) -> StandardMaterial3D:
	if _derived_mats.has(cache_key):
		return _derived_mats[cache_key] as StandardMaterial3D
	var m: StandardMaterial3D = _mat("beeswax_candle").duplicate() as StandardMaterial3D
	m.albedo_color = color
	m.roughness = 0.24
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_derived_mats[cache_key] = m
	return m


static func _mat_limestone() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_limestone", "linen_cream", Color("c7bca9"), 0.85, 0.02)


static func _mat_ashlar_warm() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_ashlar_warm", "linen_cream", Color("a89f90"), 0.86, 0.02)


static func _mat_ashlar_dark() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_ashlar_dark", "slate_honed", Color("3b4047"), 0.82, 0.04)


static func _mat_flagstone() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_flagstone", "slate_honed", Color("51565d"), 0.78, 0.04)


static func _mat_cobble() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_cobble", "slate_honed", Color("34383f"), 0.86, 0.05)


static func _mat_ballast() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_ballast", "slate_honed", Color("292624"), 0.94, 0.02)


static func _mat_steel_rail() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_steel_rail", "iron_wrought", Color("5d6671"), 0.30, 0.88)


static func _mat_creosote_tie() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_creosote_tie", "oak_aged", Color("3d2c1f"), 0.84, 0.0)


static func _mat_water_basin() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_water_basin", "slate_honed", Color("2c4a52"), 0.14, 0.22)


static func _mat_portal_void() -> StandardMaterial3D:
	return _mat_tinted("ext_pure_portal_void", "slate_honed", Color("0d1014"), 0.96, 0.0)


# ---------------------------------------------------------------------------
# Geometry, Collision & Architectural Kit Primitives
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


static func _add_collider(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	node_name: String = "Collider",
	rot: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = pos
	body.rotation = rot
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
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
	var mi := _add_box(parent, size, pos, mat, node_name, rot)
	_add_collider(parent, size, pos, "%s_Col" % node_name, rot)
	return mi


static func _add_cyl(
	parent: Node3D,
	top_r: float,
	bot_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Cyl",
	rot: Vector3 = Vector3.ZERO,
	segments: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Sphere",
	segments: int = 12
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(6, segments / 2)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_omni_light(
	lights_root: Node3D,
	pos: Vector3,
	color: Color,
	energy: float,
	omni_range: float,
	node_name: String,
	cast_shadow: bool = false
) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = omni_range
	l.omni_attenuation = 1.45
	l.shadow_enabled = cast_shadow
	lights_root.add_child(l)
	return l


## Builds a true segmented semicircular stone arch (voussoirs + keystone) spanning along local X,
## centered at spring_center, with clear open space beneath it.
static func _build_stone_arch_ring(
	parent: Node3D,
	spring_center: Vector3,
	clear_radius: float,
	arch_depth: float,
	ring_thickness: float,
	segments: int,
	mat_stone: Material,
	mat_keystone: Material,
	node_prefix: String,
	add_colliders: bool = false
) -> void:
	var segs: int = maxi(5, segments)
	var mid_r: float = clear_radius + ring_thickness * 0.5
	var seg_arc: float = (PI * mid_r) / float(segs) * 1.12
	for i: int in range(segs):
		var t: float = (float(i) + 0.5) / float(segs)
		var ang: float = t * PI
		var vx: float = cos(ang) * mid_r
		var vy: float = sin(ang) * mid_r
		var is_key: bool = (i == segs / 2)
		var v_thick: float = ring_thickness * (1.28 if is_key else 1.0)
		var v_depth: float = arch_depth * (1.14 if is_key else 1.0)
		var v_mat: Material = mat_keystone if is_key else mat_stone
		var v_pos: Vector3 = spring_center + Vector3(vx, vy, 0.0)
		var v_rot := Vector3(0.0, 0.0, ang - PI * 0.5)
		if add_colliders:
			_add_solid_box(parent, Vector3(seg_arc, v_thick, v_depth), v_pos, v_mat, "%s_V%d" % [node_prefix, i], v_rot)
		else:
			_add_box(parent, Vector3(seg_arc, v_thick, v_depth), v_pos, v_mat, "%s_V%d" % [node_prefix, i], v_rot)


## Builds a walkable stone staircase ascending along +dir_xz (unit Vector2) with solid treads,
## smooth sloped Layer-1 collision ramp, stone stringers, and wrought-iron handrails.
static func _build_stair_flight(
	parent: Node3D,
	start_pos: Vector3,
	dir_xz: Vector2,
	width: float,
	rise: float,
	run: float,
	step_count: int,
	node_name: String,
	with_railings: bool = true,
	cantilevered: bool = false
) -> Node3D:
	var stair := Node3D.new()
	stair.name = node_name
	stair.position = start_pos
	var yaw: float = atan2(dir_xz.x, dir_xz.y)
	stair.rotation.y = yaw
	parent.add_child(stair)

	var mat_tread: StandardMaterial3D = _mat_flagstone()
	var mat_curb: StandardMaterial3D = _mat_ashlar_dark()
	var mat_trim: StandardMaterial3D = _mat_limestone()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")

	var n_steps: int = maxi(2, step_count)
	var step_h: float = rise / float(n_steps)
	var step_d: float = run / float(n_steps)

	for i: int in range(n_steps):
		var h_cur: float = step_h * float(i + 1)
		var z_center: float = step_d * (float(i) + 0.5)
		if cantilevered:
			# Floating cantilevered stone slab step with projecting corbel bracket underneath
			_add_box(
				stair,
				Vector3(width, step_h + 0.14, step_d + 0.05),
				Vector3(0.0, h_cur - (step_h + 0.14) * 0.5, z_center),
				mat_tread,
				"CantStep_%d" % i
			)
			if i % 2 == 0:
				_add_box(
					stair,
					Vector3(width * 0.78, 0.36, 0.28),
					Vector3(-width * 0.10, h_cur - step_h - 0.24, z_center),
					mat_trim,
					"Corbel_%d" % i
				)
		else:
			_add_box(
				stair,
				Vector3(width, h_cur, step_d + 0.03),
				Vector3(0.0, h_cur * 0.5, z_center),
				mat_tread,
				"Step_%d" % i
			)

	# Smooth sloped Layer-1 ramp collider so character controller climbs cleanly
	var slope_len: float = sqrt(rise * rise + run * run)
	var slope_angle: float = atan2(rise, run)
	_add_collider(
		stair,
		Vector3(width, 0.24, slope_len),
		Vector3(0.0, rise * 0.5 - 0.08, run * 0.5),
		"StairRampCol",
		Vector3(-slope_angle, 0.0, 0.0)
	)

	if with_railings:
		var sides: Array[float] = []
		if cantilevered:
			sides.append(1.0)
		else:
			sides.append_array([-1.0, 1.0])
		for side_sign: float in sides:
			var sx: float = side_sign * (width * 0.5 + 0.14)
			if not cantilevered:
				_add_solid_box(
					stair,
					Vector3(0.32, 0.52, slope_len + 0.2),
					Vector3(sx, rise * 0.5 + 0.16, run * 0.5),
					mat_curb,
					"Stringer_%s" % ("R" if side_sign > 0.0 else "L"),
					Vector3(-slope_angle, 0.0, 0.0)
				)
			# Iron handrail + vertical stanchions
			_add_box(
				stair,
				Vector3(0.07, 0.07, slope_len + 0.15),
				Vector3(sx, rise * 0.5 + 0.98, run * 0.5),
				mat_iron,
				"Rail_%s" % ("R" if side_sign > 0.0 else "L"),
				Vector3(-slope_angle, 0.0, 0.0)
			)
			var post_n: int = maxi(2, int(floor(run / 2.2)))
			for pi: int in range(post_n + 1):
				var frac: float = float(pi) / float(post_n)
				_add_box(
					stair,
					Vector3(0.07, 0.98, 0.07),
					Vector3(sx, frac * rise + 0.49, frac * run),
					mat_iron,
					"Post_%d" % pi
				)
			_add_box(stair, Vector3(0.36, 1.08, 0.36), Vector3(sx, 0.54, 0.0), mat_curb, "NewelBot")
			_add_sphere(stair, 0.11, Vector3(sx, 1.16, 0.0), mat_brass, "FinialBot", 10)
			_add_box(stair, Vector3(0.36, 1.08, 0.36), Vector3(sx, rise + 0.54, run), mat_curb, "NewelTop")
			_add_sphere(stair, 0.11, Vector3(sx, rise + 1.16, run), mat_brass, "FinialTop", 10)

	return stair


## Builds a vintage 1900 cast-iron Parisian streetlamp with glowing warm globe & optional OmniLight3D.
static func _build_vintage_lamp(
	parent: Node3D,
	lights_root: Node3D,
	pos: Vector3,
	height: float,
	node_name: String,
	add_light: bool = true,
	light_energy: float = 2.4,
	light_range: float = 16.0
) -> Node3D:
	var lamp := Node3D.new()
	lamp.name = node_name
	lamp.position = pos
	parent.add_child(lamp)

	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_glow: StandardMaterial3D = _mat_emissive("lamp_warm_globe", Color("ffd082"), 2.8)

	_add_cyl(lamp, 0.16, 0.22, 0.72, Vector3(0.0, 0.36, 0.0), mat_iron, "Plinth", Vector3.ZERO, 8)
	_add_cyl(lamp, 0.06, 0.10, height - 0.9, Vector3(0.0, 0.72 + (height - 0.9) * 0.5, 0.0), mat_iron, "Shaft", Vector3.ZERO, 10)
	_add_cyl(lamp, 0.14, 0.08, 0.16, Vector3(0.0, height - 0.22, 0.0), mat_brass, "Collar", Vector3.ZERO, 10)
	_add_sphere(lamp, 0.21, Vector3(0.0, height + 0.04, 0.0), mat_glow, "Globe", 12)
	_add_cyl(lamp, 0.04, 0.28, 0.24, Vector3(0.0, height + 0.30, 0.0), mat_iron, "Hood", Vector3.ZERO, 8)
	_add_sphere(lamp, 0.05, Vector3(0.0, height + 0.44, 0.0), mat_brass, "Finial", 8)
	_add_collider(lamp, Vector3(0.36, height, 0.36), Vector3(0.0, height * 0.5, 0.0), "PostCol")

	if add_light and lights_root != null:
		var world_lpos: Vector3 = pos + Vector3(0.0, height + 0.08, 0.0)
		_add_omni_light(
			lights_root,
			world_lpos,
			Color("ffbe66"),
			light_energy,
			light_range,
			"%s_Light" % node_name
		)

	return lamp


## Builds a crenellated castle parapet (垛口女儿墙) along local Z from -length/2 to +length/2,
## with optional open breach interval [breach_z_min, breach_z_max] for stairs or drop-downs.
static func _build_crenellated_parapet(
	parent: Node3D,
	x_pos: float,
	y_base: float,
	z_start: float,
	z_end: float,
	mat_wall: Material,
	mat_cap: Material,
	node_prefix: String,
	breach_z_min: float = 9999.0,
	breach_z_max: float = -9999.0
) -> void:
	var merlon_len: float = 1.45
	var embrasure_len: float = 0.85
	var pitch: float = merlon_len + embrasure_len
	var z_cur: float = z_start
	var idx: int = 0
	while z_cur < z_end - 0.35:
		var seg_end: float = minf(z_cur + merlon_len, z_end)
		var seg_mid: float = (z_cur + seg_end) * 0.5
		var seg_len: float = seg_end - z_cur
		if seg_mid < breach_z_min or seg_mid > breach_z_max:
			# Base breastwork + merlon tooth + beveled stone coping cap
			_add_solid_box(parent, Vector3(0.46, 1.28, seg_len), Vector3(x_pos, y_base + 0.64, seg_mid), mat_wall, "%s_Merlon_%d" % [node_prefix, idx])
			_add_box(parent, Vector3(0.56, 0.14, seg_len + 0.08), Vector3(x_pos, y_base + 1.34, seg_mid), mat_cap, "%s_Cap_%d" % [node_prefix, idx])
		# Low sill across the embrasure gap
		var emb_start: float = seg_end
		var emb_end: float = minf(z_cur + pitch, z_end)
		if emb_end > emb_start + 0.15:
			var emb_mid: float = (emb_start + emb_end) * 0.5
			if emb_mid < breach_z_min or emb_mid > breach_z_max:
				_add_solid_box(parent, Vector3(0.42, 0.62, emb_end - emb_start), Vector3(x_pos, y_base + 0.31, emb_mid), mat_wall, "%s_Sill_%d" % [node_prefix, idx])
		z_cur += pitch
		idx += 1


# ---------------------------------------------------------------------------
# PUBLIC ENTRY POINTS
# ---------------------------------------------------------------------------

## Compatibility entry point retained for CitadelV2Builder.gd.
## Builds the complete pure exterior vertical precinct and returns its root Node3D.
static func build_exterior_terrain_and_trench(parent: Node3D, lights_root: Node3D) -> Node3D:
	var result: Dictionary = build_pure_exterior_precinct(parent, lights_root)
	return result["root"] as Node3D


## Primary entry point: builds the complete 4-tier Stormveil-grade pure exterior precinct
## (zero fake building boxes) plus 6 deep recessed stone portal thresholds.
static func build_pure_exterior_precinct(parent: Node3D, lights_root: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "CitadelV2_PureExteriorPrecinct"
	parent.add_child(root)

	var lroot: Node3D = lights_root if lights_root != null else root

	# Tier 0: Y = -4.2m Sunken Dual-Track Metropolitan Railway Trench & Site Banks
	var trench_root: Node3D = _build_tier0_sunken_railway_trench(root, lroot)

	# Tier 1: Y = 0.0m Central Flagstone Courtyard, Open Cloister Arcade, Fountain & Lamps
	var courtyard_root: Node3D = _build_tier1_courtyard_and_cloister(root, lroot)

	# Tier 2: Y = +5.5m Rotated +18° West Cliff Rampart & -14° NW Stepped Terrace Ruins
	var rampart_root: Node3D = _build_tier2_mid_cliff_ramparts(root, lroot)

	# Tier 3: Y = +11.5m High-Altitude Flying Buttress Walkways, Truss Skybridges & Drop-Downs
	var skyway_info: Dictionary = _build_tier3_flying_buttress_skyways(root, lroot)
	var skyway_root: Node3D = skyway_info["root"] as Node3D
	var drop_downs: Array = skyway_info["drop_downs"] as Array

	# 6 Real Deep Recessed Stone Arched Portal Thresholds (Warm Orange / Cyan-Green Spill)
	var portal_info: Dictionary = _build_six_portal_thresholds(root, lroot)
	var portals_root: Node3D = portal_info["root"] as Node3D
	var portals: Array = portal_info["portals"] as Array

	return {
		"root": root,
		"zone": "zone_exterior",
		"layers": {
			"trench_neg4_2": trench_root,
			"courtyard_0_0": courtyard_root,
			"rampart_pos5_5": rampart_root,
			"skyway_pos11_5": skyway_root,
			"portals": portals_root,
		},
		"portals": portals,
		"drop_downs": drop_downs,
		"stats": {
			"portal_count": portals.size(),
			"elevation_tiers": 4,
			"drop_down_count": drop_downs.size(),
		},
	}


# ---------------------------------------------------------------------------
# TIER 0 (Y = -4.2m): Sunken 1900 Metropolitan Dual-Track Railway Trench
# ---------------------------------------------------------------------------

static func _build_tier0_sunken_railway_trench(parent: Node3D, lights_root: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Tier0_SunkenRailwayTrench_Neg4_2m"
	parent.add_child(root)

	var mat_ground: StandardMaterial3D = _mat_ashlar_dark()
	var mat_flagstone: StandardMaterial3D = _mat_flagstone()
	var mat_cobble: StandardMaterial3D = _mat_cobble()
	var mat_ballast: StandardMaterial3D = _mat_ballast()
	var mat_rail: StandardMaterial3D = _mat_steel_rail()
	var mat_tie: StandardMaterial3D = _mat_creosote_tie()
	var mat_stone: StandardMaterial3D = _mat_limestone()
	var mat_ashlar: StandardMaterial3D = _mat_ashlar_warm()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_sig_amber: StandardMaterial3D = _mat_emissive("sig_amber", Color("ffab40"), 3.2)
	var mat_sig_cyan: StandardMaterial3D = _mat_emissive("sig_cyan", Color("42ebd8"), 2.9)

	# --- 0A. Split 120m x 120m Site Base Leaving the 12m E-W Railway Chasm Open ---
	var bank_depth: float = SITE_HALF - TRENCH_HALF_W
	var bank_center_z: float = TRENCH_HALF_W + bank_depth * 0.5
	_add_solid_box(root, Vector3(SITE_HALF * 2.0, 0.6, bank_depth), Vector3(0.0, -0.3, -bank_center_z), mat_ground, "GroundNorthBank")
	_add_solid_box(root, Vector3(SITE_HALF * 2.0, 0.6, bank_depth), Vector3(0.0, -0.3, bank_center_z), mat_ground, "GroundSouthBank")

	# --- 0B. Trench Ballast Bed (Y = -4.2m) & Recessed Stone Boarding Platforms (Y = -3.65m) ---
	_add_solid_box(root, Vector3(SITE_HALF * 2.0, 0.5, TRENCH_HALF_W * 2.0 + 1.4), Vector3(0.0, TRENCH_DEPTH - 0.25, 0.0), mat_ballast, "TrenchBallastBed")

	for side_z: float in [-1.0, 1.0]:
		var tag: String = "S" if side_z > 0.0 else "N"
		var plat_z: float = side_z * (TRENCH_HALF_W - 1.05)
		_add_solid_box(root, Vector3(SITE_HALF * 2.0, 0.55, 2.1), Vector3(0.0, TRENCH_DEPTH + 0.275, plat_z), mat_flagstone, "SunkenPlatform_%s" % tag)
		# Brass platform safety curb
		_add_box(root, Vector3(SITE_HALF * 2.0, 0.06, 0.14), Vector3(0.0, PLATFORM_Y + 0.03, side_z * (TRENCH_HALF_W - 2.04)), mat_brass, "PlatformBrassEdge_%s" % tag)
		# Oak station waiting benches along the recessed platforms
		for bx: float in [-26.0, -4.0, 20.0]:
			_add_solid_box(root, Vector3(2.4, 0.10, 0.52), Vector3(bx, PLATFORM_Y + 0.46, side_z * (TRENCH_HALF_W - 0.65)), mat_oak, "PlatBench_%s_%d" % [tag, int(bx)])
			_add_box(root, Vector3(0.10, 0.46, 0.44), Vector3(bx - 0.95, PLATFORM_Y + 0.23, side_z * (TRENCH_HALF_W - 0.65)), mat_iron, "PlatBenchLegA")
			_add_box(root, Vector3(0.10, 0.46, 0.44), Vector3(bx + 0.95, PLATFORM_Y + 0.23, side_z * (TRENCH_HALF_W - 0.65)), mat_iron, "PlatBenchLegB")

	# --- 0C. Dual Steel Tracks (Gauge 1.44m) + Creosote Sleepers ---
	var track_centers: Array[float] = [-2.05, 2.05]
	var half_gauge: float = 0.72
	for t_idx: int in range(track_centers.size()):
		var tz: float = track_centers[t_idx]
		_add_box(root, Vector3(SITE_HALF * 2.0, 0.14, 2.5), Vector3(0.0, TRENCH_DEPTH + 0.07, tz), mat_cobble, "BallastCrown_%d" % t_idx)
		for r_side: float in [-1.0, 1.0]:
			var rz: float = tz + r_side * half_gauge
			_add_box(root, Vector3(SITE_HALF * 2.0, 0.15, 0.11), Vector3(0.0, TRENCH_DEPTH + 0.255, rz), mat_rail, "SteelRail_%d_%s" % [t_idx, "S" if r_side > 0.0 else "N"])
		var x_tie: float = -SITE_HALF + 0.6
		var tie_idx: int = 0
		while x_tie <= SITE_HALF - 0.6:
			_add_box(root, Vector3(0.24, 0.12, 2.22), Vector3(x_tie, TRENCH_DEPTH + 0.14, tz), mat_tie, "Sleeper_%d_%d" % [t_idx, tie_idx])
			x_tie += 1.25
			tie_idx += 1

	# --- 0D. Stone Retaining Walls, Battered Buttresses, Blind Arches & Rim Railings ---
	# Leave clear openings at the two trench portal thresholds:
	#   North trench portal at X = -8.0m (Z = -6.0m)
	#   South trench portal at X = +12.0m (Z = +6.0m)
	var wall_h: float = absf(TRENCH_DEPTH)
	for side_z: float in [-1.0, 1.0]:
		var tag: String = "S" if side_z > 0.0 else "N"
		var wall_z: float = side_z * (TRENCH_HALF_W + 0.45)
		var portal_x: float = 12.0 if side_z > 0.0 else -8.0
		var gap_half: float = 2.0

		# Left & right continuous retaining wall segments flanking the recessed trench portal
		var left_len: float = (portal_x - gap_half) - (-SITE_HALF)
		var left_cx: float = (-SITE_HALF + (portal_x - gap_half)) * 0.5
		var right_len: float = SITE_HALF - (portal_x + gap_half)
		var right_cx: float = ((portal_x + gap_half) + SITE_HALF) * 0.5
		_add_solid_box(root, Vector3(left_len, wall_h, 0.9), Vector3(left_cx, TRENCH_DEPTH * 0.5, wall_z), mat_ground, "RetainingWall_%s_W" % tag)
		_add_solid_box(root, Vector3(right_len, wall_h, 0.9), Vector3(right_cx, TRENCH_DEPTH * 0.5, wall_z), mat_ground, "RetainingWall_%s_E" % tag)
		# Stone coping along ground rim
		_add_solid_box(root, Vector3(SITE_HALF * 2.0, 0.22, 1.18), Vector3(0.0, 0.11, wall_z - side_z * 0.06), mat_stone, "RetainingCoping_%s" % tag)

		# Buttress piers + stone arch spandrels every 8.0m
		var bx: float = -56.0
		var b_idx: int = 0
		while bx <= 56.0:
			if absf(bx - portal_x) > 2.2:
				_add_solid_box(root, Vector3(1.15, wall_h + 0.14, 0.68), Vector3(bx, TRENCH_DEPTH * 0.5, side_z * (TRENCH_HALF_W - 0.14)), mat_ashlar, "TrenchButtress_%s_%d" % [tag, b_idx])
			if bx < 56.0:
				var seg_mid: float = bx + 4.0
				if absf(seg_mid - portal_x) > 2.5:
					_add_box(root, Vector3(6.85, 0.44, 0.28), Vector3(seg_mid, -0.58, side_z * (TRENCH_HALF_W - 0.04)), mat_stone, "BlindArchLintel_%s_%d" % [tag, b_idx])
				# Wrought-iron rim balustrade with intentional openings at bridges & stairs
				var near_opening: bool = (
					absf(seg_mid - (-20.0)) < 3.4
					or absf(seg_mid - 28.0) < 3.4
					or absf(seg_mid - (-14.0)) < 3.2
					or absf(seg_mid - 18.0) < 3.2
				)
				if not near_opening:
					_add_solid_box(root, Vector3(6.8, 0.96, 0.12), Vector3(seg_mid, 0.68, side_z * (TRENCH_HALF_W + 0.26)), mat_iron, "RimBalustrade_%s_%d" % [tag, b_idx])
			bx += 8.0
			b_idx += 1

	# --- 0E. Two Stone Maintenance Stair Flights Descending from Y = 0.0m to Platform Y = -3.65m ---
	_build_stair_flight(
		root,
		Vector3(-16.5, PLATFORM_Y, -(TRENCH_HALF_W - 1.05)),
		Vector2(1.0, 0.0),
		1.75,
		absf(PLATFORM_Y),
		6.2,
		14,
		"TrenchDescentStair_North"
	)
	_build_stair_flight(
		root,
		Vector3(21.5, PLATFORM_Y, TRENCH_HALF_W - 1.05),
		Vector2(-1.0, 0.0),
		1.75,
		absf(PLATFORM_Y),
		6.2,
		14,
		"TrenchDescentStair_South"
	)

	# --- 0F. Cast-Iron Signal Gantries & Warm Yellow Signal Lamps ---
	var signal_xs: Array[float] = [-34.0, 0.0, 34.0]
	for s_idx: int in range(signal_xs.size()):
		var sx: float = signal_xs[s_idx]
		var sig := Node3D.new()
		sig.name = "RailwaySignalGantry_%d" % s_idx
		sig.position = Vector3(sx, TRENCH_DEPTH, 0.0)
		root.add_child(sig)

		for sz: float in [-4.95, 4.95]:
			_add_solid_box(sig, Vector3(0.38, 7.6, 0.38), Vector3(0.0, 3.8, sz), mat_iron, "GantryLeg")
			_add_box(sig, Vector3(0.62, 0.56, 0.62), Vector3(0.0, 0.28, sz), mat_stone, "GantryPlinth")
		_add_solid_box(sig, Vector3(0.46, 0.56, 10.4), Vector3(0.0, 7.35, 0.0), mat_iron, "GantrySpan")
		for ti: int in range(2):
			var tz: float = track_centers[ti]
			_add_box(sig, Vector3(0.36, 1.12, 0.42), Vector3(0.0, 6.55, tz), mat_iron, "SignalHousing_%d" % ti)
			_add_sphere(sig, 0.15, Vector3(0.20, 6.78, tz), mat_sig_amber, "WarmSignalLens_%d" % ti, 10)
			_add_sphere(sig, 0.13, Vector3(-0.20, 6.30, tz), mat_sig_cyan, "CyanSignalLens_%d" % ti, 10)
			_add_box(sig, Vector3(0.08, 0.18, 1.15), Vector3(0.0, 7.75, tz + 0.55), mat_brass, "SemaphoreArm_%d" % ti, Vector3(0.36, 0.0, 0.0))

		_add_omni_light(
			lights_root,
			Vector3(sx, TRENCH_DEPTH + 6.45, 0.0),
			Color("ffba5a"),
			2.1,
			16.0,
			"TrenchSignalLight_%d" % s_idx
		)

	# Warm Yellow Platform Streetlamps along sunken platforms & upper rim
	for lx_low: float in [-24.0, -2.0, 22.0]:
		_build_vintage_lamp(root, lights_root, Vector3(lx_low, PLATFORM_Y, -(TRENCH_HALF_W - 0.45)), 2.85, "TrenchPlatLamp_N_%d" % int(lx_low), true, 2.0, 14.0)
	for lx_rim: float in [-38.0, -14.0, 10.0, 36.0]:
		_build_vintage_lamp(root, lights_root, Vector3(lx_rim, 0.0, -TRENCH_HALF_W - 0.95), 4.2, "TrenchRimLamp_N_%d" % int(lx_rim), true, 2.2, 18.0)
		_build_vintage_lamp(root, lights_root, Vector3(lx_rim + 4.0, 0.0, TRENCH_HALF_W + 0.95), 4.2, "TrenchRimLamp_S_%d" % int(lx_rim), false)

	# --- 0G. Two Masonry Arch Overpasses Spanning the Trench at Y = 0.0m ---
	for b_idx: int in range(2):
		var bx: float = -20.0 if b_idx == 0 else 28.0
		var bridge := Node3D.new()
		bridge.name = "TrenchMasonryOverpass_%d" % b_idx
		bridge.position = Vector3(bx, 0.0, 0.0)
		root.add_child(bridge)

		_add_solid_box(bridge, Vector3(5.8, 0.52, 13.8), Vector3(0.0, -0.26, 0.0), mat_flagstone, "BridgeDeck")
		for side_x: float in [-2.72, 2.72]:
			_add_solid_box(bridge, Vector3(0.36, 1.05, 13.6), Vector3(side_x, 0.525, 0.0), mat_stone, "BridgeParapet")
			_add_box(bridge, Vector3(0.46, 0.14, 13.8), Vector3(side_x, 1.10, 0.0), mat_ground, "BridgeCoping")
		for end_z: float in [-5.1, 5.1]:
			_add_box(bridge, Vector3(6.0, 1.45, 1.8), Vector3(0.0, -1.15, end_z), mat_ashlar, "BridgeArchHaunch")

	return root


# ---------------------------------------------------------------------------
# TIER 1 (Y = 0.0m): Central Flagstone Courtyard, Open 1900 Stone Cloister
#                    Arcade (true transparent stone arches), Fountain & Lamps
# ---------------------------------------------------------------------------

static func _build_tier1_courtyard_and_cloister(parent: Node3D, lights_root: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Tier1_CourtyardAndCloister_0m"
	parent.add_child(root)

	var mat_flagstone: StandardMaterial3D = _mat_flagstone()
	var mat_cobble: StandardMaterial3D = _mat_cobble()
	var mat_stone: StandardMaterial3D = _mat_limestone()
	var mat_ashlar: StandardMaterial3D = _mat_ashlar_warm()
	var mat_dark: StandardMaterial3D = _mat_ashlar_dark()
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_water: StandardMaterial3D = _mat_water_basin()

	# --- 1A. Central Flagstone Courtyard Plaza (centered at X = 4.0, Z = -24.0) ---
	var plaza_center := Vector3(4.0, 0.0, -24.0)
	var plaza := Node3D.new()
	plaza.name = "CentralCourtyardPlaza"
	plaza.position = plaza_center
	root.add_child(plaza)

	var pw: float = 28.0
	var pd: float = 22.0
	_add_solid_box(plaza, Vector3(pw, 0.10, pd), Vector3(0.0, 0.05, 0.0), mat_flagstone, "PlazaFlagstoneApron")
	# Decorative concentric stone paving strips
	_add_box(plaza, Vector3(pw - 1.6, 0.12, 0.45), Vector3(0.0, 0.06, -pd * 0.5 + 0.8), mat_stone, "PavingBorderN")
	_add_box(plaza, Vector3(pw - 1.6, 0.12, 0.45), Vector3(0.0, 0.06, pd * 0.5 - 0.8), mat_stone, "PavingBorderS")
	_add_box(plaza, Vector3(0.45, 0.12, pd - 1.6), Vector3(-pw * 0.5 + 0.8, 0.06, 0.0), mat_stone, "PavingBorderW")
	_add_box(plaza, Vector3(0.45, 0.12, pd - 1.6), Vector3(pw * 0.5 - 0.8, 0.06, 0.0), mat_stone, "PavingBorderE")

	# --- 1B. Central 1900 Sculpted Stone Fountain ---
	var fountain := Node3D.new()
	fountain.name = "CentralStoneFountain"
	fountain.position = Vector3(0.0, 0.10, 0.0)
	plaza.add_child(fountain)

	# Stepped octagonal plinth & basin rim
	_add_cyl(fountain, 3.35, 3.55, 0.24, Vector3(0.0, 0.12, 0.0), mat_dark, "FountainStepBase", Vector3.ZERO, 8)
	_add_cyl(fountain, 2.75, 2.90, 0.68, Vector3(0.0, 0.58, 0.0), mat_stone, "FountainBasinWall", Vector3.ZERO, 8)
	_add_cyl(fountain, 2.42, 2.42, 0.08, Vector3(0.0, 0.82, 0.0), mat_water, "FountainWaterSurface", Vector3.ZERO, 16)
	_add_collider(fountain, Vector3(5.6, 0.92, 5.6), Vector3(0.0, 0.46, 0.0), "FountainBasinCol")
	# Central fluted stone pedestal + tiered antique brass overflow bowls + astrolabe finial
	_add_cyl(fountain, 0.52, 0.72, 2.15, Vector3(0.0, 1.55, 0.0), mat_ashlar, "FountainPedestal", Vector3.ZERO, 8)
	_add_cyl(fountain, 1.38, 0.62, 0.34, Vector3(0.0, 2.45, 0.0), mat_brass, "LowerBrassBowl", Vector3.ZERO, 14)
	_add_cyl(fountain, 0.28, 0.38, 0.95, Vector3(0.0, 3.05, 0.0), mat_stone, "UpperSpire", Vector3.ZERO, 8)
	_add_cyl(fountain, 0.78, 0.32, 0.24, Vector3(0.0, 3.58, 0.0), mat_brass, "UpperBrassBowl", Vector3.ZERO, 12)
	_add_sphere(fountain, 0.26, Vector3(0.0, 3.96, 0.0), mat_brass, "FountainFinial", 12)

	# 4 courtyard oak-and-iron benches around the fountain
	for b_idx: int in range(4):
		var ang: float = float(b_idx) * PI * 0.5 + PI * 0.25
		var bench := Node3D.new()
		bench.name = "CourtyardBench_%d" % b_idx
		bench.position = Vector3(cos(ang) * 6.2, 0.10, sin(ang) * 6.2)
		bench.rotation.y = -ang + PI * 0.5
		plaza.add_child(bench)
		_add_solid_box(bench, Vector3(2.2, 0.10, 0.58), Vector3(0.0, 0.48, 0.0), mat_oak, "Seat")
		_add_box(bench, Vector3(2.2, 0.48, 0.08), Vector3(0.0, 0.78, -0.26), mat_oak, "Backrest")
		for lx: float in [-0.88, 0.88]:
			_add_box(bench, Vector3(0.10, 0.48, 0.52), Vector3(lx, 0.24, 0.0), mat_iron, "Leg")

	# --- 1C. Open 1900 Stone Cloister Arcade (Cloister Arcade — TRUE open pass-through arches!) ---
	# Wraps the North, East, and South sides of the courtyard with open vaulted bays (never a sealed box).
	# Players can walk freely through every arch bay AND along the upper gallery roof if reached.
	var cloister := Node3D.new()
	cloister.name = "OpenCloisterArcade_1900"
	cloister.position = plaza_center
	root.add_child(cloister)

	# North Cloister Wing: 6 open bays spanning X in [-13.5, +13.5], Z = -11.5 (depth 3.6m)
	_build_open_cloister_wing(
		cloister,
		Vector3(0.0, 0.0, -11.8),
		0.0,
		6,
		4.5,
		3.6,
		4.8,
		"CloisterNorth",
		mat_stone,
		mat_ashlar,
		mat_dark,
		mat_flagstone
	)
	# East Cloister Wing: 4 open bays spanning Z in [-9.0, +9.0], X = +14.2 (leads directly to Portal #3)
	_build_open_cloister_wing(
		cloister,
		Vector3(14.2, 0.0, 0.0),
		PI * 0.5,
		4,
		4.5,
		3.6,
		4.8,
		"CloisterEast",
		mat_stone,
		mat_ashlar,
		mat_dark,
		mat_flagstone
	)
	# South Cloister Wing (facing the railway trench rim): 4 open bays leaving central sightline open
	_build_open_cloister_wing(
		cloister,
		Vector3(-4.5, 0.0, 11.8),
		PI,
		4,
		4.5,
		3.6,
		4.8,
		"CloisterSouth",
		mat_stone,
		mat_ashlar,
		mat_dark,
		mat_flagstone
	)

	# --- 1D. Cast-Iron Parisian Streetlamps Framing the Courtyard & Promenade ---
	var lamp_world_positions: Array[Vector3] = [
		plaza_center + Vector3(-9.5, 0.10, -7.2),
		plaza_center + Vector3(9.5, 0.10, -7.2),
		plaza_center + Vector3(-9.5, 0.10, 7.2),
		plaza_center + Vector3(9.5, 0.10, 7.2),
		Vector3(-12.5, 0.0, -10.5),
		Vector3(24.0, 0.0, -11.0),
		Vector3(6.0, 0.0, 18.0),
		Vector3(-12.0, 0.0, 16.0),
	]
	for li: int in range(lamp_world_positions.size()):
		var lp: Vector3 = lamp_world_positions[li]
		_build_vintage_lamp(root, lights_root, lp, 4.15, "CourtyardStreetLamp_%d" % li, (li % 2 == 0), 2.3, 18.0)

	# --- 1E. South Bank Flagstone Forecourt & Cobblestone Promenade Links ---
	_add_solid_box(root, Vector3(24.0, 0.08, 18.0), Vector3(6.0, 0.04, 22.0), mat_flagstone, "SouthForecourtApron")
	# Cobblestone promenade links to the West and East trench overpasses
	_add_box(root, Vector3(5.6, 0.06, 20.0), Vector3(-20.0, 0.03, -16.5), mat_cobble, "PromenadeWestN")
	_add_box(root, Vector3(5.6, 0.06, 20.0), Vector3(-20.0, 0.03, 16.5), mat_cobble, "PromenadeWestS")
	_add_box(root, Vector3(5.6, 0.06, 20.0), Vector3(28.0, 0.03, -16.5), mat_cobble, "PromenadeEastN")
	_add_box(root, Vector3(5.6, 0.06, 20.0), Vector3(28.0, 0.03, 16.5), mat_cobble, "PromenadeEastS")

	# Free-standing stone ruin arcade arch framing the South Forecourt overlook (open pass-through)
	var s_arch := Node3D.new()
	s_arch.name = "SouthForecourtTriumphalArch"
	s_arch.position = Vector3(6.0, 0.0, 14.0)
	root.add_child(s_arch)
	for sx: float in [-2.8, 2.8]:
		_add_solid_box(s_arch, Vector3(1.1, 4.6, 1.25), Vector3(sx, 2.3, 0.0), mat_ashlar, "ArchPier")
		_add_box(s_arch, Vector3(1.32, 0.32, 1.46), Vector3(sx, 4.68, 0.0), mat_stone, "ArchCapital")
	_build_stone_arch_ring(s_arch, Vector3(0.0, 3.4, 0.0), 2.15, 1.15, 0.48, 9, mat_stone, mat_dark, "SouthArchRing", false)
	_add_solid_box(s_arch, Vector3(7.1, 0.56, 1.38), Vector3(0.0, 6.08, 0.0), mat_stone, "ArchEntablature")

	return root


## Builds a strictly OPEN-ARCHED 1900 stone cloister colonnade (two parallel rows of piers
## linked by true semicircular stone arch rings & transverse vault ribs, with a walkable
## upper stone cornice gallery on top — NEVER enclosed with walls).
static func _build_open_cloister_wing(
	parent: Node3D,
	origin: Vector3,
	yaw_rad: float,
	bay_count: int,
	bay_span: float,
	gallery_depth: float,
	pier_height: float,
	node_name: String,
	mat_stone: Material,
	mat_ashlar: Material,
	mat_dark: Material,
	mat_flagstone: Material
) -> Node3D:
	var wing := Node3D.new()
	wing.name = node_name
	wing.position = origin
	wing.rotation.y = yaw_rad
	parent.add_child(wing)

	var total_len: float = float(bay_count) * bay_span
	var half_len: float = total_len * 0.5
	var half_d: float = gallery_depth * 0.5
	var spring_y: float = pier_height - 1.35
	var clear_r: float = (bay_span - 0.85) * 0.5

	# Raised stone gallery walkway floor
	_add_solid_box(wing, Vector3(total_len + 1.0, 0.16, gallery_depth + 0.6), Vector3(0.0, 0.08, 0.0), mat_flagstone, "GalleryFloor")

	# Piers on both front (+half_d) and rear (-half_d) faces — all bays remain 100% open!
	for pi: int in range(bay_count + 1):
		var px: float = -half_len + float(pi) * bay_span
		for side_z: float in [-1.0, 1.0]:
			var pz: float = side_z * half_d
			_add_solid_box(wing, Vector3(0.76, pier_height, 0.76), Vector3(px, pier_height * 0.5, pz), mat_ashlar, "Pier_%d_%s" % [pi, "F" if side_z > 0.0 else "B"])
			_add_box(wing, Vector3(0.96, 0.28, 0.96), Vector3(px, 0.24, pz), mat_dark, "Base_%d" % pi)
			_add_box(wing, Vector3(0.98, 0.26, 0.98), Vector3(px, spring_y, pz), mat_stone, "Capital_%d" % pi)
		# Transverse stone vault rib spanning from front pier to rear pier overhead
		_add_box(wing, Vector3(0.42, 0.42, gallery_depth), Vector3(px, pier_height + 0.18, 0.0), mat_stone, "VaultRib_%d" % pi)

		# True open stone arch rings along both front & back arcade faces
		if pi < bay_count:
			var bay_cx: float = px + bay_span * 0.5
			for side_z: float in [-1.0, 1.0]:
				_build_stone_arch_ring(
					wing,
					Vector3(bay_cx, spring_y, side_z * half_d),
					clear_r,
					0.68,
					0.36,
					9,
					mat_stone,
					mat_dark,
					"BayArch_%d_%s" % [pi, "F" if side_z > 0.0 else "B"],
					false
				)

	# Walkable upper stone entablature & cornice slab atop the open arcade
	var deck_y: float = pier_height + 0.52
	_add_solid_box(wing, Vector3(total_len + 1.2, 0.36, gallery_depth + 1.0), Vector3(0.0, deck_y, 0.0), mat_stone, "CloisterUpperDeck")
	# Low decorative stone cornice coping along upper gallery edges
	for side_z: float in [-1.0, 1.0]:
		_add_box(wing, Vector3(total_len + 1.35, 0.22, 0.26), Vector3(0.0, deck_y + 0.28, side_z * (half_d + 0.42)), mat_dark, "UpperCorniceTrim")

	return wing


# ---------------------------------------------------------------------------
# TIER 2 (Y = +5.5m): Rotated +18° West Cliff Rampart Wallwalk (crenellations
#                     + cantilevered wall-hugging stairs) & -14° NW Stepped
#                     Terrace Ruins
# ---------------------------------------------------------------------------

static func _build_tier2_mid_cliff_ramparts(parent: Node3D, lights_root: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Tier2_MidCliffRamparts_Pos5_5m"
	parent.add_child(root)

	var mat_stone: StandardMaterial3D = _mat_limestone()
	var mat_ashlar: StandardMaterial3D = _mat_ashlar_warm()
	var mat_dark: StandardMaterial3D = _mat_ashlar_dark()
	var mat_flagstone: StandardMaterial3D = _mat_flagstone()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")

	# =========================================================================
	# 2A. Rotated +18° West Cliff Rampart Wallwalk (Y = +5.5m, SW/W Flank)
	# =========================================================================
	var west_rampart := Node3D.new()
	west_rampart.name = "WestCliffRampart_Plus18Deg"
	west_rampart.position = Vector3(-30.0, 0.0, 24.0)
	west_rampart.rotation_degrees.y = 18.0
	root.add_child(west_rampart)

	var r_len: float = 32.0
	var r_wid: float = 5.4
	# Massive battered stone curtain substructure rising from Y = 0.0m to Y = +5.5m
	_add_solid_box(west_rampart, Vector3(r_wid, MID_RAMPART_Y, r_len), Vector3(0.0, MID_RAMPART_Y * 0.5, 0.0), mat_ashlar, "RampartCoreMass")
	# Walkable flagstone wallwalk deck cap at Y = +5.5m
	_add_solid_box(west_rampart, Vector3(r_wid + 0.45, 0.22, r_len + 0.45), Vector3(0.0, MID_RAMPART_Y - 0.11, 0.0), mat_flagstone, "RampartWalkDeck")

	# Stepped external stone buttresses rhythmically bracing the outer cliff face
	var bz: float = -r_len * 0.5 + 2.5
	var b_idx: int = 0
	while bz <= r_len * 0.5 - 2.0:
		_add_solid_box(west_rampart, Vector3(1.15, MID_RAMPART_Y - 0.4, 1.35), Vector3(r_wid * 0.5 + 0.55, (MID_RAMPART_Y - 0.4) * 0.5, bz), mat_dark, "OuterButtress_%d" % b_idx)
		_add_solid_box(west_rampart, Vector3(1.45, 2.6, 1.55), Vector3(r_wid * 0.5 + 0.72, 1.3, bz), mat_dark, "OuterFootButtress_%d" % b_idx)
		bz += 6.2
		b_idx += 1

	# Crenellated parapet (垛口女儿墙) along the East overlook edge (+X), leaving a breach
	# at Z in [-4.5, -1.2] for the cantilevered wall-hugging stone stairs
	_build_crenellated_parapet(
		west_rampart,
		r_wid * 0.5 - 0.12,
		MID_RAMPART_Y,
		-r_len * 0.5 + 0.4,
		r_len * 0.5 - 0.4,
		mat_stone,
		mat_dark,
		"WestRampartMerlonE",
		-4.5,
		-1.2
	)
	# Rear low guard wall along West edge (-X)
	_add_solid_box(west_rampart, Vector3(0.42, 0.85, r_len), Vector3(-r_wid * 0.5 + 0.15, MID_RAMPART_Y + 0.425, 0.0), mat_stone, "RampartRearParapet")

	# Cantilevered Wall-Hugging Stone Stairs (贴墙悬挑石阶) clinging to the East masonry face!
	# Ascends from Y = 0.0m (Z = +10.2) along -Z to Y = +5.5m (Z = -2.8), turning onto the wallwalk
	_build_stair_flight(
		west_rampart,
		Vector3(r_wid * 0.5 + 1.05, 0.0, 10.2),
		Vector2(0.0, -1.0),
		1.95,
		MID_RAMPART_Y,
		11.8,
		20,
		"CantileveredWallStair_Plus18",
		true,
		true
	)
	# Stone entry landing bracket at top of cantilevered stairs (Y = +5.5m)
	_add_solid_box(west_rampart, Vector3(2.25, 0.36, 3.1), Vector3(r_wid * 0.5 + 1.05, MID_RAMPART_Y - 0.18, -2.95), mat_flagstone, "CantileverTopLanding")
	_add_box(west_rampart, Vector3(1.85, 0.95, 0.45), Vector3(r_wid * 0.5 + 0.85, MID_RAMPART_Y - 0.82, -1.8), mat_stone, "LandingCorbelA")
	_add_box(west_rampart, Vector3(1.85, 0.95, 0.45), Vector3(r_wid * 0.5 + 0.85, MID_RAMPART_Y - 0.82, -4.1), mat_stone, "LandingCorbelB")

	# Rampart watch-brazier streetlamp at Y = +5.5m
	_build_vintage_lamp(west_rampart, lights_root, Vector3(1.4, MID_RAMPART_Y, -11.5), 3.6, "WestRampartLamp_N", false)
	_add_omni_light(lights_root, Vector3(-31.5, MID_RAMPART_Y + 3.6, 13.5), Color("ffbe66"), 2.3, 18.0, "WestRampartLight_N")

	# =========================================================================
	# 2B. Rotated -14° Northwest Stepped Terrace Ruins (Y = +2.75m -> +5.5m)
	# =========================================================================
	var nw_ruins := Node3D.new()
	nw_ruins.name = "NWSteppedTerraceRuins_Minus14Deg"
	nw_ruins.position = Vector3(-31.0, 0.0, -25.0)
	nw_ruins.rotation_degrees.y = -14.0
	root.add_child(nw_ruins)

	# Lower Stepped Terrace (Y = +2.75m): X in [+2.5, +13.5], Z in [-14.0, +14.0]
	_add_solid_box(nw_ruins, Vector3(11.0, 2.75, 28.0), Vector3(8.0, 1.375, 0.0), mat_ashlar, "NWLowerTerrace_2_75m")
	_add_box(nw_ruins, Vector3(0.42, 0.24, 28.2), Vector3(13.45, 2.75, 0.0), mat_stone, "NWLowerRimTrim")

	# Upper Bastion Terrace (Y = +5.5m): X in [-11.5, +2.5], Z in [-15.5, +15.5]
	_add_solid_box(nw_ruins, Vector3(14.0, MID_RAMPART_Y, 31.0), Vector3(-4.5, MID_RAMPART_Y * 0.5, 0.0), mat_flagstone, "NWUpperTerrace_5_5m")
	_add_box(nw_ruins, Vector3(0.48, 0.24, 31.2), Vector3(2.45, MID_RAMPART_Y, 0.0), mat_stone, "NWUpperRimTrim")

	# Grand Stone Stair Flight 1: Y = 0.0m -> Y = +2.75m (ascending West onto Lower Terrace)
	_build_stair_flight(nw_ruins, Vector3(18.6, 0.0, 4.5), Vector2(-1.0, 0.0), 4.2, 2.75, 5.2, 11, "NWStair_0_to_2_75")
	# Grand Stone Stair Flight 2: Y = +2.75m -> Y = +5.5m (ascending West onto Upper Bastion Terrace)
	_build_stair_flight(nw_ruins, Vector3(7.6, 2.75, -4.5), Vector2(-1.0, 0.0), 4.0, 2.75, 5.2, 11, "NWStair_2_75_to_5_5")

	# Crenellated Ruined Parapet along East overlook of Upper Terrace (broken notches)
	_build_crenellated_parapet(nw_ruins, 2.25, MID_RAMPART_Y, -14.8, 14.8, mat_stone, mat_dark, "NWRuinMerlon", -7.2, -1.8)

	# Ruined Open Stone Archways & Jagged Broken Bastion Walls (zero enclosed boxes!)
	var ruin_arch := Node3D.new()
	ruin_arch.name = "NWRuinOpenArchway"
	ruin_arch.position = Vector3(-4.0, MID_RAMPART_Y, 6.0)
	nw_ruins.add_child(ruin_arch)
	for sx: float in [-2.4, 2.4]:
		_add_solid_box(ruin_arch, Vector3(0.95, 4.2, 1.05), Vector3(sx, 2.1, 0.0), mat_ashlar, "RuinPier")
	_build_stone_arch_ring(ruin_arch, Vector3(0.0, 3.15, 0.0), 1.85, 0.96, 0.42, 9, mat_stone, mat_dark, "RuinArch", false)
	# Stepped broken wall fragments & fallen column drums as tactical cover
	_add_solid_box(nw_ruins, Vector3(0.65, 2.6, 4.8), Vector3(-9.8, MID_RAMPART_Y + 1.3, 8.5), mat_stone, "BrokenWallStubA")
	_add_solid_box(nw_ruins, Vector3(0.65, 1.4, 3.2), Vector3(-9.8, MID_RAMPART_Y + 0.7, 4.6), mat_stone, "BrokenWallStubB")
	_add_cyl(nw_ruins, 0.58, 0.58, 2.4, Vector3(-1.5, MID_RAMPART_Y + 0.56, 11.2), mat_ashlar, "FallenColumnDrumA", Vector3(0.0, 0.35, PI * 0.5), 12)
	_add_collider(nw_ruins, Vector3(2.4, 1.15, 1.15), Vector3(-1.5, MID_RAMPART_Y + 0.56, 11.2), "FallenColumnColA", Vector3(0.0, 0.35, 0.0))
	_add_solid_box(nw_ruins, Vector3(1.1, 0.75, 0.95), Vector3(-6.2, MID_RAMPART_Y + 0.375, -1.5), mat_dark, "RubbleCoverA", Vector3(0.0, 0.42, 0.0))

	# Warm overlook light on NW Ruins
	_build_vintage_lamp(nw_ruins, lights_root, Vector3(1.2, MID_RAMPART_Y, 2.2), 3.8, "NWRuinOverlookLamp", false)
	_add_omni_light(lights_root, Vector3(-28.5, MID_RAMPART_Y + 3.8, -22.5), Color("ffbe66"), 2.4, 20.0, "NWRuinOverlookLight")

	# =========================================================================
	# 2C. Mid-Level Broken Stone Causeway / Jump-Bridge Spanning the Trench Lip
	#     at Y = +5.5m (Links +18° West Rampart <-> -14° NW Terrace Ruins)
	# =========================================================================
	var causeway := Node3D.new()
	causeway.name = "MidTierBrokenStoneCauseway_5_5m"
	causeway.position = Vector3(-28.5, MID_RAMPART_Y, 0.0)
	root.add_child(causeway)

	# North & South stone causeway piers spanning out over the trench, separated by a 2.6m Stormveil jump gap
	_add_solid_box(causeway, Vector3(3.4, 0.48, 7.6), Vector3(0.0, -0.24, -5.1), mat_flagstone, "CausewaySpanN")
	_add_solid_box(causeway, Vector3(3.4, 0.48, 7.6), Vector3(0.0, -0.24, 5.1), mat_flagstone, "CausewaySpanS")
	# Supporting masonry piers descending into the trench edge
	_add_solid_box(causeway, Vector3(3.6, MID_RAMPART_Y + 4.2, 1.4), Vector3(0.0, -2.1 - MID_RAMPART_Y * 0.5, -7.2), mat_dark, "CausewayPierN")
	_add_solid_box(causeway, Vector3(3.6, MID_RAMPART_Y + 4.2, 1.4), Vector3(0.0, -2.1 - MID_RAMPART_Y * 0.5, 7.2), mat_dark, "CausewayPierS")
	# Broken iron railings flanking the jump gap + brass beacon lanterns
	for sz: float in [-5.1, 5.1]:
		_add_solid_box(causeway, Vector3(0.14, 0.92, 6.8), Vector3(-1.58, 0.46, sz), mat_iron, "CausewayRailW")
		_add_solid_box(causeway, Vector3(0.14, 0.92, 6.8), Vector3(1.58, 0.46, sz), mat_iron, "CausewayRailE")
	_add_sphere(causeway, 0.16, Vector3(1.58, 1.12, -1.45), _mat_emissive("gap_beacon", Color("ffbe62"), 2.8), "JumpGapBeaconN", 10)
	_add_sphere(causeway, 0.16, Vector3(1.58, 1.12, 1.45), _mat_emissive("gap_beacon", Color("ffbe62"), 2.8), "JumpGapBeaconS", 10)

	return root


# ---------------------------------------------------------------------------
# TIER 3 (Y = +11.5m): High-Altitude Flying Buttress Walkways, Cross-Trench
#                      Cast-Iron Truss Skybridge & Elevated Ridge Platforms
#                      with ΔY = 5.5m One-Way Drop-Downs to Mid Ramparts
# ---------------------------------------------------------------------------

static func _build_tier3_flying_buttress_skyways(parent: Node3D, lights_root: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Tier3_FlyingButtressSkyways_Pos11_5m"
	parent.add_child(root)

	var mat_stone: StandardMaterial3D = _mat_limestone()
	var mat_ashlar: StandardMaterial3D = _mat_ashlar_warm()
	var mat_dark: StandardMaterial3D = _mat_ashlar_dark()
	var mat_flagstone: StandardMaterial3D = _mat_flagstone()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_walnut: StandardMaterial3D = _mat("walnut_varnish")
	var mat_lantern: StandardMaterial3D = _mat_emissive("skyway_lantern", Color("ffbe62"), 3.2)

	var drop_downs: Array[Dictionary] = []

	# =========================================================================
	# 3A. Stone Switchback Ascent from NW Terrace (Y = +5.5m) up to Skyway (Y = +11.5m)
	# =========================================================================
	# Mid landing at Y = +8.5m, X = -22.5, Z = -34.0
	_add_solid_box(root, Vector3(4.2, 8.5, 4.2), Vector3(-22.5, 4.25, -34.0), mat_dark, "SkywayAscentTowerPier")
	_add_solid_box(root, Vector3(4.5, 0.24, 4.5), Vector3(-22.5, 8.5, -34.0), mat_flagstone, "SkywayAscentLanding_8_5m")
	# Flight A: Y = +5.5m -> Y = +8.5m (from NW Terrace edge ascending North-East)
	_build_stair_flight(root, Vector3(-27.2, MID_RAMPART_Y, -34.0), Vector2(1.0, 0.0), 2.3, 3.0, 4.8, 12, "SkywayAscentFlightA")
	# Flight B: Y = +8.5m -> Y = +11.5m (turning East along Z = -34.0 onto the North Ridge Bastion)
	_build_stair_flight(root, Vector3(-20.4, 8.5, -34.0), Vector2(1.0, 0.0), 2.3, 3.0, 5.2, 12, "SkywayAscentFlightB")

	# =========================================================================
	# 3B. High-Altitude Flying Buttress Walkways (Y = +11.5m)
	# =========================================================================
	# North-West to North-East Flying Buttress Spine: X in [-15.2, +22.0], Z = -34.0, Y = +11.5m
	_build_flying_buttress_walkway(
		root,
		lights_root,
		Vector3(-15.2, SKYWAY_Y, -34.0),
		Vector3(22.0, SKYWAY_Y, -34.0),
		2.6,
		5,
		"FlyingButtressSpine_North",
		mat_stone,
		mat_ashlar,
		mat_dark,
		mat_flagstone,
		mat_iron
	)
	# Western Flying Buttress Spur leading South toward the Trench Skybridge: X = -10.0, Z in [-34.0, -14.0]
	_build_flying_buttress_walkway(
		root,
		lights_root,
		Vector3(-10.0, SKYWAY_Y, -34.0),
		Vector3(-10.0, SKYWAY_Y, -14.0),
		2.5,
		3,
		"FlyingButtressSpur_West",
		mat_stone,
		mat_ashlar,
		mat_dark,
		mat_flagstone,
		mat_iron
	)
	# South-West Flying Buttress Arcade linking the Skybridge South landing to the West Ridge Bastion
	_build_flying_buttress_walkway(
		root,
		lights_root,
		Vector3(-10.0, SKYWAY_Y, 14.0),
		Vector3(-24.0, SKYWAY_Y, 22.0),
		2.5,
		3,
		"FlyingButtressSpur_SW",
		mat_stone,
		mat_ashlar,
		mat_dark,
		mat_flagstone,
		mat_iron
	)

	# =========================================================================
	# 3C. Cross-Trench Cast-Iron Truss Skybridge (Y = +11.5m, 15.7m above rails!)
	# =========================================================================
	_build_iron_truss_skybridge(
		root,
		lights_root,
		Vector3(-10.0, SKYWAY_Y, -14.0),
		Vector3(-10.0, SKYWAY_Y, 14.0),
		2.7,
		"CrossTrenchTrussSkybridge_West",
		mat_oak,
		mat_iron,
		mat_brass,
		mat_lantern
	)
	# Secondary Eastern Truss Skybridge leaping across the trench from East North Bastion to South Overlook
	_build_iron_truss_skybridge(
		root,
		lights_root,
		Vector3(18.0, SKYWAY_Y, -14.0),
		Vector3(18.0, SKYWAY_Y, 14.0),
		2.3,
		"CrossTrenchTrussSkybridge_East",
		mat_oak,
		mat_iron,
		mat_brass,
		mat_lantern
	)
	# High-altitude East Connector Walkway linking North Buttress Spine (Z=-34) to East Skybridge (Z=-14)
	_build_flying_buttress_walkway(
		root,
		lights_root,
		Vector3(18.0, SKYWAY_Y, -34.0),
		Vector3(18.0, SKYWAY_Y, -14.0),
		2.4,
		3,
		"FlyingButtressSpur_East",
		mat_stone,
		mat_ashlar,
		mat_dark,
		mat_flagstone,
		mat_iron
	)

	# =========================================================================
	# 3D. Elevated Ridge Platforms (Y = +11.5m) with One-Way Drop-Downs (ΔY = 5.5m)
	# =========================================================================
	# Ridge Platform 1: Southwest Ridge Bastion (X = -24.0, Z = +22.0, Y = +11.5m)
	# Features a stepped 1.0m drop-off lip at Y = +11.0m directly overlooking the +18° West Cliff
	# Rampart at Y = +5.5m -> exact ΔY = 5.5m one-way drop-down!
	var sw_ridge := Node3D.new()
	sw_ridge.name = "HighRidgePlatform_SW_11_5m"
	sw_ridge.position = Vector3(-24.0, SKYWAY_Y, 22.0)
	root.add_child(sw_ridge)

	# Tall tapered stone bastion pier supporting the ridge platform from ground
	_add_solid_box(sw_ridge, Vector3(6.4, SKYWAY_Y, 6.4), Vector3(0.0, -SKYWAY_Y * 0.5, 0.0), mat_dark, "RidgeBastionPier")
	_add_solid_box(sw_ridge, Vector3(7.6, 0.36, 7.6), Vector3(0.0, -0.18, 0.0), mat_flagstone, "RidgeBastionDeck")
	# Crenellated parapets on North, East & South edges; West edge has a deliberate 2.6m breach
	_add_solid_box(sw_ridge, Vector3(7.6, 1.05, 0.42), Vector3(0.0, 0.525, -3.6), mat_stone, "RidgeParapetN")
	_add_solid_box(sw_ridge, Vector3(7.6, 1.05, 0.42), Vector3(0.0, 0.525, 3.6), mat_stone, "RidgeParapetS")
	# Stepped one-way drop-down stone lip projecting West at Y = +11.0m (ΔY = 5.5m to Y = +5.5m rampart)
	_add_solid_box(sw_ridge, Vector3(2.2, 0.32, 3.0), Vector3(-4.6, -0.50 - 0.16, 0.0), mat_stone, "OneWayDropLip_DY5_5m")
	_add_box(sw_ridge, Vector3(1.8, 0.65, 0.45), Vector3(-4.3, -1.0, -1.1), mat_dark, "DropLipCorbelN")
	_add_box(sw_ridge, Vector3(1.8, 0.65, 0.45), Vector3(-4.3, -1.0, 1.1), mat_dark, "DropLipCorbelS")
	# High-altitude brass beacon lantern marking the one-way drop-down
	_add_cyl(sw_ridge, 0.05, 0.08, 2.2, Vector3(-3.6, 1.1, -1.7), mat_iron, "DropBeaconPost", Vector3.ZERO, 8)
	_add_sphere(sw_ridge, 0.18, Vector3(-3.6, 2.3, -1.7), mat_lantern, "DropBeaconGlobe", 10)
	_add_omni_light(lights_root, Vector3(-27.6, SKYWAY_Y + 2.3, 20.3), Color("ffbe62"), 2.4, 16.0, "SWDropBeaconLight")

	drop_downs.append({
		"id": "drop_sw_ridge_to_west_rampart",
		"from": Vector3(-28.6, DROP_LIP_Y, 22.0),
		"to": Vector3(-30.0, MID_RAMPART_Y, 22.0),
		"delta_y": DROP_LIP_Y - MID_RAMPART_Y,
		"one_way": true,
	})

	# Ridge Platform 2: Northwest High Watch-Platform (X = -15.2, Z = -34.0, Y = +11.5m)
	# Also features a stepped Y = +11.0m drop-off lip overlooking the -14° NW Terrace Ruins (Y = +5.5m)
	var nw_ridge := Node3D.new()
	nw_ridge.name = "HighRidgePlatform_NW_11_5m"
	nw_ridge.position = Vector3(-15.2, SKYWAY_Y, -34.0)
	root.add_child(nw_ridge)

	_add_solid_box(nw_ridge, Vector3(5.8, SKYWAY_Y, 5.8), Vector3(0.0, -SKYWAY_Y * 0.5, 0.0), mat_dark, "NWRidgePier")
	_add_solid_box(nw_ridge, Vector3(6.8, 0.36, 6.8), Vector3(0.0, -0.18, 0.0), mat_flagstone, "NWRidgeDeck")
	_add_solid_box(nw_ridge, Vector3(2.0, 0.32, 2.8), Vector3(-4.2, -0.50 - 0.16, 2.2), mat_stone, "NWOneWayDropLip_DY5_5m")
	# Iconic 1900 iron-trestle rooftop water tower on the South-East Ridge Overlook for skyline silhouette
	var se_ridge := Node3D.new()
	se_ridge.name = "HighRidgePlatform_SE_11_5m"
	se_ridge.position = Vector3(18.0, SKYWAY_Y, 17.2)
	root.add_child(se_ridge)
	_add_solid_box(se_ridge, Vector3(6.2, SKYWAY_Y, 6.2), Vector3(0.0, -SKYWAY_Y * 0.5, 0.0), mat_dark, "SERidgePier")
	_add_solid_box(se_ridge, Vector3(7.2, 0.36, 7.2), Vector3(0.0, -0.18, 0.0), mat_flagstone, "SERidgeDeck")
	_build_skyway_water_tower(se_ridge, Vector3(1.6, 0.0, 1.4), "SkywayWaterTower_SE", mat_walnut, mat_iron, mat_dark)

	drop_downs.append({
		"id": "drop_nw_ridge_to_nw_terrace",
		"from": Vector3(-19.4, DROP_LIP_Y, -31.8),
		"to": Vector3(-24.0, MID_RAMPART_Y, -28.0),
		"delta_y": DROP_LIP_Y - MID_RAMPART_Y,
		"one_way": true,
	})

	return {
		"root": root,
		"drop_downs": drop_downs,
	}


## Builds a Stormveil-style elevated stone Flying Buttress Walkway from `a` to `b` at Y = a.y,
## supported by tall outer masonry buttress piers and arched flying buttress ribs.
static func _build_flying_buttress_walkway(
	parent: Node3D,
	lights_root: Node3D,
	a: Vector3,
	b: Vector3,
	width: float,
	buttress_count: int,
	node_name: String,
	mat_stone: Material,
	mat_ashlar: Material,
	mat_dark: Material,
	mat_flagstone: Material,
	mat_iron: Material
) -> Node3D:
	var diff: Vector3 = b - a
	var full_len: float = diff.length()
	if full_len < 1.0:
		return null

	var mid: Vector3 = (a + b) * 0.5
	var yaw: float = atan2(diff.x, diff.z)
	var walk_y: float = mid.y

	var grp := Node3D.new()
	grp.name = node_name
	grp.position = Vector3(mid.x, 0.0, mid.z)
	grp.rotation.y = yaw
	parent.add_child(grp)

	# Walkable elevated stone deck + stone spine beam underneath
	_add_solid_box(grp, Vector3(width, 0.34, full_len), Vector3(0.0, walk_y - 0.17, 0.0), mat_flagstone, "WalkwayDeck")
	_add_box(grp, Vector3(width * 0.72, 0.62, full_len), Vector3(0.0, walk_y - 0.65, 0.0), mat_ashlar, "SpineBeam")

	# Low open stone parapet posts & iron handrail bars along both sides
	for sx_sign: float in [-1.0, 1.0]:
		var sx: float = sx_sign * (width * 0.5 - 0.14)
		_add_solid_box(grp, Vector3(0.24, 0.42, full_len), Vector3(sx, walk_y + 0.21, 0.0), mat_stone, "CurbWall_%s" % ("R" if sx_sign > 0.0 else "L"))
		_add_box(grp, Vector3(0.07, 0.07, full_len), Vector3(sx, walk_y + 0.96, 0.0), mat_iron, "TopRail_%s" % ("R" if sx_sign > 0.0 else "L"))

	# Massive Flying Buttress Piers + Diagonal Arched Flyer Ribs descending to ground
	var n_b: int = maxi(2, buttress_count)
	for bi: int in range(n_b):
		var frac: float = (float(bi) + 0.5) / float(n_b)
		var bz: float = -full_len * 0.5 + frac * full_len
		# Central slim stone arcade pier under the deck
		_add_solid_box(grp, Vector3(1.15, walk_y - 0.8, 1.15), Vector3(0.0, (walk_y - 0.8) * 0.5, bz), mat_dark, "SpinePier_%d" % bi)
		_add_box(grp, Vector3(1.48, 0.45, 1.48), Vector3(0.0, 0.225, bz), mat_stone, "SpinePlinth_%d" % bi)

		# Twin outer flying buttress piers + angled stone flyer struts on both flanks
		for sx_sign: float in [-1.0, 1.0]:
			var outer_x: float = sx_sign * (width * 0.5 + 3.2)
			var outer_h: float = walk_y * 0.68
			_add_solid_box(grp, Vector3(1.35, outer_h, 1.45), Vector3(outer_x, outer_h * 0.5, bz), mat_ashlar, "OuterButtressPier_%d_%s" % [bi, "R" if sx_sign > 0.0 else "L"])
			# Stepped pinnacle cap atop outer buttress pier
			_add_box(grp, Vector3(1.55, 0.35, 1.65), Vector3(outer_x, outer_h + 0.175, bz), mat_stone, "ButtressCap_%d" % bi)
			_add_box(grp, Vector3(0.75, 1.35, 0.75), Vector3(outer_x, outer_h + 1.0, bz), mat_stone, "ButtressPinnacle_%d" % bi)
			# Upper & lower angled stone flyer ribs arching from outer pier up to the walkway spine
			var flyer_p0 := Vector3(outer_x - sx_sign * 0.45, outer_h - 0.6, bz)
			var flyer_p1 := Vector3(sx_sign * (width * 0.45), walk_y - 0.45, bz)
			var f_diff: Vector3 = flyer_p1 - flyer_p0
			var f_len: float = f_diff.length()
			var f_mid: Vector3 = (flyer_p0 + flyer_p1) * 0.5
			var f_ang_z: float = atan2(f_diff.y, f_diff.x)
			_add_solid_box(grp, Vector3(f_len, 0.62, 0.72), f_mid, mat_stone, "FlyerRibUpper_%d" % bi, Vector3(0.0, 0.0, f_ang_z))
			# Lower secondary flyer strut
			var f_mid_low: Vector3 = f_mid + Vector3(0.0, -1.65, 0.0)
			_add_box(grp, Vector3(f_len * 0.94, 0.44, 0.58), f_mid_low, mat_dark, "FlyerRibLower_%d" % bi, Vector3(0.0, 0.0, f_ang_z))

	# Mid-span warm beacon light
	if lights_root != null:
		_add_omni_light(lights_root, mid + Vector3(0.0, 2.2, 0.0), Color("ffbe62"), 2.0, 16.0, "%s_MidLight" % node_name)

	return grp


## Builds a riveted 1900 cast-iron truss skybridge leaping across the sunken railway trench.
static func _build_iron_truss_skybridge(
	parent: Node3D,
	lights_root: Node3D,
	a: Vector3,
	b: Vector3,
	width: float,
	node_name: String,
	mat_oak: Material,
	mat_iron: Material,
	mat_brass: Material,
	mat_lantern: Material
) -> Node3D:
	var diff: Vector3 = b - a
	var full_len: float = diff.length()
	if full_len < 1.0:
		return null

	var mid: Vector3 = (a + b) * 0.5
	var yaw: float = atan2(diff.x, diff.z)
	var pitch: float = -atan2(diff.y, maxf(0.001, Vector2(diff.x, diff.z).length()))

	var bridge := Node3D.new()
	bridge.name = node_name
	bridge.position = mid
	bridge.rotation = Vector3(pitch, yaw, 0.0)
	parent.add_child(bridge)

	# Aged oak timber deck + steel longitudinal stringers + solid Layer-1 collider
	_add_solid_box(bridge, Vector3(width, 0.22, full_len), Vector3(0.0, -0.11, 0.0), mat_oak, "TrussDeck")
	var half_w: float = width * 0.5
	for sx_sign: float in [-1.0, 1.0]:
		var sx: float = sx_sign * half_w
		# Lower & upper steel chords
		_add_box(bridge, Vector3(0.22, 0.34, full_len), Vector3(sx, -0.28, 0.0), mat_iron, "LowerChord")
		_add_box(bridge, Vector3(0.20, 0.24, full_len), Vector3(sx, 2.85, 0.0), mat_iron, "UpperChord")
		# Solid safety guardrail collider along side truss
		_add_solid_box(bridge, Vector3(0.14, 1.05, full_len), Vector3(sx, 0.525, 0.0), mat_iron, "SideGuardrail")

	# Vertical truss posts, overhead cross-beams & X-bracing bays
	var bay_n: int = maxi(4, int(floor(full_len / 4.2)))
	var bay_len: float = full_len / float(bay_n)
	var diag_len: float = sqrt(bay_len * bay_len + 2.85 * 2.85)
	var diag_ang: float = atan2(2.85, bay_len)

	for bi: int in range(bay_n + 1):
		var bz: float = -full_len * 0.5 + float(bi) * bay_len
		_add_box(bridge, Vector3(0.18, 3.05, 0.18), Vector3(-half_w, 1.42, bz), mat_iron, "TrussPostL_%d" % bi)
		_add_box(bridge, Vector3(0.18, 3.05, 0.18), Vector3(half_w, 1.42, bz), mat_iron, "TrussPostR_%d" % bi)
		_add_box(bridge, Vector3(width + 0.32, 0.22, 0.22), Vector3(0.0, 2.92, bz), mat_iron, "OverheadBeam_%d" % bi)
		if bi < bay_n:
			var bmid_z: float = bz + bay_len * 0.5
			for sx_sign: float in [-1.0, 1.0]:
				var sx: float = sx_sign * half_w
				_add_box(bridge, Vector3(0.09, 0.09, diag_len), Vector3(sx, 1.42, bmid_z), mat_iron, "DiagA_%d" % bi, Vector3(diag_ang, 0.0, 0.0))
				_add_box(bridge, Vector3(0.09, 0.09, diag_len), Vector3(sx, 1.42, bmid_z), mat_iron, "DiagB_%d" % bi, Vector3(-diag_ang, 0.0, 0.0))

	# Mid-span suspended warm brass lantern beacon
	_add_sphere(bridge, 0.22, Vector3(0.0, 2.48, 0.0), mat_lantern, "MidSpanLantern", 10)
	_add_cyl(bridge, 0.05, 0.26, 0.20, Vector3(0.0, 2.70, 0.0), mat_brass, "LanternHood", Vector3.ZERO, 8)
	if lights_root != null:
		_add_omni_light(lights_root, mid + Vector3(0.0, 2.45, 0.0), Color("ffbe62"), 2.6, 19.0, "%s_MidLight" % node_name)

	return bridge


static func _build_skyway_water_tower(
	parent: Node3D,
	local_pos: Vector3,
	node_name: String,
	mat_walnut: Material,
	mat_iron: Material,
	mat_dark: Material
) -> Node3D:
	var wt := Node3D.new()
	wt.name = node_name
	wt.position = local_pos
	parent.add_child(wt)

	for sx: float in [-1.05, 1.05]:
		for sz: float in [-1.05, 1.05]:
			_add_solid_box(wt, Vector3(0.20, 2.6, 0.20), Vector3(sx, 1.3, sz), mat_iron, "TrestleLeg")
	_add_solid_box(wt, Vector3(2.8, 0.20, 2.8), Vector3(0.0, 2.65, 0.0), mat_iron, "TankDeck")
	_add_cyl(wt, 1.32, 1.36, 2.8, Vector3(0.0, 4.15, 0.0), mat_walnut, "StaveTank", Vector3.ZERO, 16)
	_add_collider(wt, Vector3(2.7, 2.9, 2.7), Vector3(0.0, 4.15, 0.0), "TankCol")
	for hy: float in [3.25, 4.10, 4.95]:
		_add_cyl(wt, 1.40, 1.40, 0.11, Vector3(0.0, hy, 0.0), mat_iron, "TensionHoop", Vector3.ZERO, 16)
	_add_cyl(wt, 0.08, 1.56, 1.25, Vector3(0.0, 6.18, 0.0), mat_dark, "ConicalCap", Vector3.ZERO, 16)

	return wt


# ---------------------------------------------------------------------------
# 6 REAL DEEP RECESSED STONE ARCHED PORTAL THRESHOLDS (Zero Fake Boxes!)
# ---------------------------------------------------------------------------

static func _build_six_portal_thresholds(parent: Node3D, lights_root: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "PortalThresholds_6"
	parent.add_child(root)

	# 6 authentic recessed stone arch portals embedded organically into cliffs, cloister end,
	# sunken trench retaining walls, and the high-altitude flying buttress terminal abutment.
	var specs: Array[Dictionary] = [
		{
			"id": "portal_cliff_rampart_base",
			"pos": Vector3(-25.8, 0.0, 24.5),
			"yaw_deg": 108.0,   # Faces East-Southeast out from base of +18° West Cliff Rampart
			"polarity": "warm",
			"destination_hint": "lower_bastion_interior",
			"width": 2.6,
			"height": 3.5,
		},
		{
			"id": "portal_nw_ruin_vault",
			"pos": Vector3(-37.8, MID_RAMPART_Y, -26.2),
			"yaw_deg": 76.0,    # Faces East out from -14° NW Stepped Terrace bastion wall
			"polarity": "warm",
			"destination_hint": "archive_cloister_interior",
			"width": 2.5,
			"height": 3.4,
		},
		{
			"id": "portal_cloister_east_end",
			"pos": Vector3(20.6, 0.0, -24.0),
			"yaw_deg": -90.0,   # Faces West into the Central Courtyard from East Cloister Arcade end
			"polarity": "warm",
			"destination_hint": "grand_rotunda_interior",
			"width": 2.8,
			"height": 3.8,
		},
		{
			"id": "portal_trench_north_wall",
			"pos": Vector3(-8.0, PLATFORM_Y, -6.05),
			"yaw_deg": 0.0,     # Faces South (+Z) into the sunken railway trench from North retaining wall
			"polarity": "cyan",
			"destination_hint": "b1_hollow_pipe_north",
			"width": 2.4,
			"height": 3.1,
		},
		{
			"id": "portal_trench_south_wall",
			"pos": Vector3(12.0, PLATFORM_Y, 6.05),
			"yaw_deg": 180.0,   # Faces North (-Z) into the sunken railway trench from South retaining wall
			"polarity": "cyan",
			"destination_hint": "b1_drainage_vault_south",
			"width": 2.4,
			"height": 3.1,
		},
		{
			"id": "portal_skyway_buttress_end",
			"pos": Vector3(22.2, SKYWAY_Y, -34.0),
			"yaw_deg": -90.0,   # Faces West along the Y = +11.5m North Flying Buttress Spine
			"polarity": "cyan",
			"destination_hint": "high_belfry_observatory",
			"width": 2.3,
			"height": 3.3,
		},
	]

	var portals_out: Array[Dictionary] = []
	for spec: Dictionary in specs:
		var p_node: Node3D = _build_portal_threshold(root, lights_root, spec)
		var entry: Dictionary = spec.duplicate()
		entry["node"] = p_node
		portals_out.append(entry)

	return {
		"root": root,
		"portals": portals_out,
	}


## Builds a single deep recessed stone arched portal threshold (2.6m deep stone tunnel recess
## with battered buttress cheeks, true voussoir arch ring, raised threshold step, wrought-iron
## portcullis grille header, dark interior recess & warm orange or cyan-green spill glow).
static func _build_portal_threshold(parent: Node3D, lights_root: Node3D, spec: Dictionary) -> Node3D:
	var pid: String = str(spec.get("id", "portal"))
	var pos: Vector3 = spec.get("pos", Vector3.ZERO) as Vector3
	var yaw_deg: float = float(spec.get("yaw_deg", 0.0))
	var polarity: String = str(spec.get("polarity", "warm")).to_lower()
	var pw: float = float(spec.get("width", 2.5))
	var ph: float = float(spec.get("height", 3.4))
	var recess_d: float = 2.6

	var mat_stone: StandardMaterial3D = _mat_limestone()
	var mat_ashlar: StandardMaterial3D = _mat_ashlar_warm()
	var mat_dark: StandardMaterial3D = _mat_ashlar_dark()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_void: StandardMaterial3D = _mat_portal_void()

	var is_cyan: bool = (polarity == "cyan")
	var glow_col: Color = Color("3cebd2") if is_cyan else Color("ff9e42")
	var mat_glow: StandardMaterial3D = _mat_emissive("portal_glow_%s" % polarity, glow_col, 2.6)

	var pnode := Node3D.new()
	pnode.name = "PortalThreshold_%s" % pid
	pnode.position = pos
	pnode.rotation_degrees.y = yaw_deg
	parent.add_child(pnode)

	var half_w: float = pw * 0.5
	var spring_y: float = ph - half_w

	# Raised stone threshold slab extending forward (+Z) and into the recess (-Z)
	_add_solid_box(pnode, Vector3(pw + 1.8, 0.16, recess_d + 1.2), Vector3(0.0, 0.08, -recess_d * 0.5 + 0.4), mat_dark, "ThresholdSlab")

	# Heavy battered stone side jambs / cheek walls framing the 2.6m deep tunnel recess
	for sx_sign: float in [-1.0, 1.0]:
		var jx: float = sx_sign * (half_w + 0.55)
		_add_solid_box(pnode, Vector3(1.10, ph + 1.1, recess_d + 0.5), Vector3(jx, (ph + 1.1) * 0.5, -recess_d * 0.5), mat_ashlar, "PortalCheek_%s" % ("R" if sx_sign > 0.0 else "L"))
		# Projecting front buttress pilaster + plinth + capital
		_add_box(pnode, Vector3(0.68, ph + 0.65, 0.65), Vector3(sx_sign * (half_w + 0.42), (ph + 0.65) * 0.5, 0.22), mat_stone, "PortalPilaster")
		_add_box(pnode, Vector3(0.84, 0.36, 0.82), Vector3(sx_sign * (half_w + 0.42), 0.26, 0.24), mat_dark, "PortalBase")
		# Flanking brass wall sconce bracket at shoulder height
		_add_box(pnode, Vector3(0.14, 0.26, 0.32), Vector3(sx_sign * (half_w + 0.46), 2.15, 0.58), mat_brass, "SconceBracket")
		_add_sphere(pnode, 0.12, Vector3(sx_sign * (half_w + 0.46), 2.34, 0.68), mat_glow, "SconceOrb", 8)

	# True multi-voussoir stone arch ring on the front face + recessed inner arch rib
	_build_stone_arch_ring(pnode, Vector3(0.0, spring_y, 0.16), half_w, 0.72, 0.44, 9, mat_stone, mat_dark, "PortalOuterArch", false)
	_build_stone_arch_ring(pnode, Vector3(0.0, spring_y, -recess_d * 0.55), half_w * 0.94, 0.48, 0.34, 7, mat_ashlar, mat_dark, "PortalInnerArch", false)

	# Solid stone hood/barrel-vault ceiling capping the tunnel recess (no building box!)
	_add_solid_box(pnode, Vector3(pw + 2.3, 0.72, recess_d + 0.8), Vector3(0.0, ph + 0.68, -recess_d * 0.5 + 0.08), mat_stone, "PortalHoodCap")
	_add_box(pnode, Vector3(pw + 2.55, 0.22, 0.68), Vector3(0.0, ph + 1.12, 0.24), mat_dark, "PortalHoodCornice")

	# Raised wrought-iron portcullis teeth along the upper arch throat (open for entry)
	var bar_n: int = 5
	for bi: int in range(bar_n):
		var bx: float = -half_w + 0.32 + float(bi) * ((pw - 0.64) / float(bar_n - 1))
		_add_box(pnode, Vector3(0.06, 0.72, 0.06), Vector3(bx, ph - 0.45, -0.35), mat_iron, "PortcullisTooth_%d" % bi)
	_add_box(pnode, Vector3(pw + 0.1, 0.08, 0.08), Vector3(0.0, ph - 0.68, -0.35), mat_iron, "PortcullisCrossbar")

	# Deep dark interior recess backplate + inner vertical light-spill veil (warm amber or cyan-green)
	_add_solid_box(pnode, Vector3(pw + 0.4, ph + 0.4, 0.28), Vector3(0.0, ph * 0.5, -recess_d), mat_void, "PortalBackVoid")
	_add_box(pnode, Vector3(pw * 0.84, ph * 0.78, 0.06), Vector3(0.0, ph * 0.44, -recess_d + 0.24), mat_glow, "PortalSpillVeil")

	# Localized spill OmniLight3D illuminating the deep recess and outer stone threshold
	if lights_root != null:
		var fwd := Vector3(sin(deg_to_rad(yaw_deg)), 0.0, cos(deg_to_rad(yaw_deg)))
		var light_world: Vector3 = pos + Vector3(0.0, ph * 0.52, 0.0) - fwd * 0.85
		_add_omni_light(lights_root, light_world, glow_col, 2.8, 13.5, "PortalLight_%s" % pid)

	return pnode
