extends RefCounted
class_name CitadelV2ExteriorDistrict
## Citadel V2 — Exterior Multi-Block 1900 District, Negative-Space Trench & Walkable Rooftop Highway.
## Breaks V1's single-box footprint with a 120m x 120m Stormveil/Leyndell-grade urban topography:
##   1. Sunken East-West 1900 Metropolitan Railway Trench (-4.2m deep, 12m wide) with dual steel tracks,
##      sleepers, battered stone retaining walls, cast-iron semaphore signals & warm platform streetlamps.
##   2. West Cliff Stepped Terraces (Y = 0 -> +2.5m -> +5.0m) with grand stone stairs & trench overpasses.
##   3. Inter-building flagstone courtyard plazas & narrow cobblestone alleys with lantern arches.
##   4. Independently rotated 1900 building shells with rusticated stone plinths, multi-story arched
##      facades, 0.95m projecting exterior stealth cornice ledges, and cutaway-capable walkable Mansard
##      pitched roofs with low parapets & clerestory skylights.
##   5. Elevated Stormveil-style Rooftop Ridge Network (ridge catwalks, parapet breaches, rooftop water
##      towers, chimney cover clusters & high-altitude warm beacon lanterns).
##
## 100% reuses AcademyFurnitureCatalog.material(...) presets (and cached tinted duplicates).
## Strictly typed GDScript; solid Layer-1 StaticBody3D colliders on all walkable & blocking geometry.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const SITE_HALF: float = 60.0        # 120m x 120m site (-60..+60)
const TRENCH_HALF_W: float = 6.0     # 12m wide sunken railway trench (-6..+6 in Z)
const TRENCH_DEPTH: float = -4.2     # -4.2m trench floor elevation
const LEDGE_WIDTH: float = 0.95      # 0.95m exterior stealth cornice catwalk
const WALL_THICKNESS: float = 0.42
const PARAPET_HEIGHT: float = 0.78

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
	m.roughness = 0.22
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_derived_mats[cache_key] = m
	return m


static func _mat_glass_translucent(cache_key: String, tint: Color) -> StandardMaterial3D:
	if _derived_mats.has(cache_key):
		return _derived_mats[cache_key] as StandardMaterial3D
	var m: StandardMaterial3D = _mat("linen_cream").duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint
	m.roughness = 0.10
	m.metallic = 0.16
	m.metallic_specular = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_derived_mats[cache_key] = m
	return m


static func _mat_limestone() -> StandardMaterial3D:
	return _mat_tinted("ext_limestone", "linen_cream", Color("c9beab"), 0.84, 0.02)


static func _mat_ashlar_dark() -> StandardMaterial3D:
	return _mat_tinted("ext_ashlar_dark", "slate_honed", Color("3c4148"), 0.82, 0.04)


static func _mat_flagstone() -> StandardMaterial3D:
	return _mat_tinted("ext_flagstone", "slate_honed", Color("4e5258"), 0.78, 0.04)


static func _mat_cobble() -> StandardMaterial3D:
	return _mat_tinted("ext_cobble", "slate_honed", Color("33373e"), 0.86, 0.05)


static func _mat_ballast() -> StandardMaterial3D:
	return _mat_tinted("ext_ballast", "slate_honed", Color("2b2826"), 0.94, 0.02)


static func _mat_zinc_roof() -> StandardMaterial3D:
	return _mat_tinted("ext_zinc_roof", "slate_honed", Color("2c3640"), 0.48, 0.42)


static func _mat_brick_chimney() -> StandardMaterial3D:
	return _mat_tinted("ext_brick_chimney", "leather_oxblood", Color("66382d"), 0.86, 0.02)


static func _mat_steel_rail() -> StandardMaterial3D:
	return _mat_tinted("ext_steel_rail", "iron_wrought", Color("5c6570"), 0.32, 0.88)


static func _mat_creosote_tie() -> StandardMaterial3D:
	return _mat_tinted("ext_creosote_tie", "oak_aged", Color("3e2d20"), 0.84, 0.0)


static func _mat_facade_by_polarity(polarity: String) -> StandardMaterial3D:
	match polarity.to_lower():
		"cyan":
			return _mat_tinted("facade_cyan", "linen_cream", Color("9eaeb4"), 0.82, 0.04)
		"neutral":
			return _mat_tinted("facade_neutral", "linen_cream", Color("b8b2a6"), 0.84, 0.02)
		"industrial":
			return _mat_tinted("facade_industrial", "leather_oxblood", Color("6b453a"), 0.86, 0.03)
		_:
			return _mat_limestone()


static func _mat_window_by_polarity(polarity: String) -> StandardMaterial3D:
	match polarity.to_lower():
		"cyan":
			return _mat_emissive("win_cyan", Color("6de2e8"), 0.55)
		"neutral":
			return _mat_emissive("win_neutral", Color("d8dfe8"), 0.35)
		_:
			return _mat_emissive("win_warm", Color("ffbe68"), 0.65)


# ---------------------------------------------------------------------------
# Geometry & Collision Primitives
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
	segments: int = 14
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


## Builds a walkable staircase with solid treads and side stone stringers from y_bot to y_top.
## Ascends along +dir_xz (must be unit Vector2).
static func _build_stair_flight(
	parent: Node3D,
	start_pos: Vector3,
	dir_xz: Vector2,
	width: float,
	rise: float,
	run: float,
	step_count: int,
	node_name: String
) -> Node3D:
	var stair := Node3D.new()
	stair.name = node_name
	stair.position = start_pos
	var yaw: float = atan2(dir_xz.x, dir_xz.y)
	stair.rotation.y = yaw
	parent.add_child(stair)

	var mat_stone: StandardMaterial3D = _mat_flagstone()
	var mat_curb: StandardMaterial3D = _mat_ashlar_dark()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")

	var n_steps: int = maxi(2, step_count)
	var step_h: float = rise / float(n_steps)
	var step_d: float = run / float(n_steps)

	for i: int in range(n_steps):
		var h_cur: float = step_h * float(i + 1)
		var z_center: float = step_d * (float(i) + 0.5)
		_add_box(
			stair,
			Vector3(width, h_cur, step_d + 0.03),
			Vector3(0.0, h_cur * 0.5, z_center),
			mat_stone,
			"Step_%d" % i
		)

	# Smooth sloped collision ramp so character controller climbs cleanly without snagging
	var slope_len: float = sqrt(rise * rise + run * run)
	var slope_angle: float = atan2(rise, run)
	_add_collider(
		stair,
		Vector3(width, 0.24, slope_len),
		Vector3(0.0, rise * 0.5 - 0.08, run * 0.5),
		"StairRampCol",
		Vector3(-slope_angle, 0.0, 0.0)
	)

	# Side stone stringers + wrought-iron handrails
	for side_sign: float in [-1.0, 1.0]:
		var sx: float = side_sign * (width * 0.5 + 0.18)
		_add_solid_box(
			stair,
			Vector3(0.36, 0.55, slope_len + 0.2),
			Vector3(sx, rise * 0.5 + 0.18, run * 0.5),
			mat_curb,
			"Stringer_%s" % ("R" if side_sign > 0.0 else "L"),
			Vector3(-slope_angle, 0.0, 0.0)
		)
		# Handrail bar
		_add_box(
			stair,
			Vector3(0.07, 0.07, slope_len + 0.15),
			Vector3(sx, rise * 0.5 + 1.02, run * 0.5),
			mat_iron,
			"Rail_%s" % ("R" if side_sign > 0.0 else "L"),
			Vector3(-slope_angle, 0.0, 0.0)
		)
		# Bottom and top newel posts with brass finial
		_add_box(stair, Vector3(0.42, 1.12, 0.42), Vector3(sx, 0.56, 0.0), mat_curb, "NewelBot")
		_add_sphere(stair, 0.12, Vector3(sx, 1.22, 0.0), mat_brass, "FinialBot", 10)
		_add_box(stair, Vector3(0.42, 1.12, 0.42), Vector3(sx, rise + 0.56, run), mat_curb, "NewelTop")
		_add_sphere(stair, 0.12, Vector3(sx, rise + 1.22, run), mat_brass, "FinialTop", 10)

	return stair


## Builds a vintage 1900 cast-iron Parisian streetlamp with warm globe and optional OmniLight3D.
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

	# Fluted octagonal plinth + tapered post
	_add_cyl(lamp, 0.16, 0.22, 0.72, Vector3(0.0, 0.36, 0.0), mat_iron, "Plinth", Vector3.ZERO, 8)
	_add_cyl(lamp, 0.06, 0.10, height - 0.9, Vector3(0.0, 0.72 + (height - 0.9) * 0.5, 0.0), mat_iron, "Shaft", Vector3.ZERO, 10)
	_add_cyl(lamp, 0.14, 0.08, 0.16, Vector3(0.0, height - 0.22, 0.0), mat_brass, "Collar", Vector3.ZERO, 10)
	# Lantern cage + warm glowing globe + conical hood
	_add_sphere(lamp, 0.21, Vector3(0.0, height + 0.04, 0.0), mat_glow, "Globe", 12)
	_add_cyl(lamp, 0.04, 0.28, 0.24, Vector3(0.0, height + 0.30, 0.0), mat_iron, "Hood", Vector3.ZERO, 8)
	_add_sphere(lamp, 0.05, Vector3(0.0, height + 0.44, 0.0), mat_brass, "Finial", 8)
	_add_collider(lamp, Vector3(0.36, height, 0.36), Vector3(0.0, height * 0.5, 0.0), "PostCol")

	if add_light and lights_root != null:
		_add_omni_light(
			lights_root,
			pos + Vector3(0.0, height + 0.08, 0.0),
			Color("ffbe66"),
			light_energy,
			light_range,
			"%s_Light" % node_name
		)

	return lamp


# ---------------------------------------------------------------------------
# 1. Exterior 120m x 120m Terrain, Sunken Railway Trench, West Cliff Terraces,
#    Courtyard Plazas & Cobblestone Alleys
# ---------------------------------------------------------------------------

static func build_exterior_terrain_and_trench(parent: Node3D, lights_root: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "CitadelV2_ExteriorTerrainAndTrench"
	parent.add_child(root)

	var lroot: Node3D = lights_root if lights_root != null else root

	var mat_ground: StandardMaterial3D = _mat_ashlar_dark()
	var mat_flagstone: StandardMaterial3D = _mat_flagstone()
	var mat_cobble: StandardMaterial3D = _mat_cobble()
	var mat_ballast: StandardMaterial3D = _mat_ballast()
	var mat_rail: StandardMaterial3D = _mat_steel_rail()
	var mat_tie: StandardMaterial3D = _mat_creosote_tie()
	var mat_stone_wall: StandardMaterial3D = _mat_limestone()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_sig_cyan: StandardMaterial3D = _mat_emissive("sig_cyan", Color("3ef0d8"), 3.2)
	var mat_sig_amber: StandardMaterial3D = _mat_emissive("sig_amber", Color("ff9e3d"), 3.0)

	# --- 1A. Split 120m x 120m Site Base Leaving the 12m E-W Railway Trench Open ---
	var site_node := Node3D.new()
	site_node.name = "SiteBase120m"
	root.add_child(site_node)

	# North bank: X in [-60, +60], Z in [-60, -6] -> depth 54m, center Z = -33.0
	_add_solid_box(
		site_node,
		Vector3(SITE_HALF * 2.0, 0.6, SITE_HALF - TRENCH_HALF_W),
		Vector3(0.0, -0.3, -(TRENCH_HALF_W + (SITE_HALF - TRENCH_HALF_W) * 0.5)),
		mat_ground,
		"GroundNorthBank"
	)
	# South bank: X in [-60, +60], Z in [+6, +60] -> depth 54m, center Z = +33.0
	_add_solid_box(
		site_node,
		Vector3(SITE_HALF * 2.0, 0.6, SITE_HALF - TRENCH_HALF_W),
		Vector3(0.0, -0.3, TRENCH_HALF_W + (SITE_HALF - TRENCH_HALF_W) * 0.5),
		mat_ground,
		"GroundSouthBank"
	)

	# --- 1B. Sunken 1900 Metropolitan Railway Trench (-4.2m deep, 12m wide, 120m E-W) ---
	var trench := Node3D.new()
	trench.name = "SunkenRailwayTrench"
	root.add_child(trench)

	# Ballast bed at Y = -4.2m
	_add_solid_box(
		trench,
		Vector3(SITE_HALF * 2.0, 0.5, TRENCH_HALF_W * 2.0 + 1.2),
		Vector3(0.0, TRENCH_DEPTH - 0.25, 0.0),
		mat_ballast,
		"TrenchBallastBed"
	)

	# Narrow recessed maintenance service platforms along both retaining walls (Y = -3.65m)
	for side_z: float in [-1.0, 1.0]:
		var plat_z: float = side_z * (TRENCH_HALF_W - 0.95)
		_add_solid_box(
			trench,
			Vector3(SITE_HALF * 2.0, 0.55, 1.9),
			Vector3(0.0, TRENCH_DEPTH + 0.275, plat_z),
			mat_flagstone,
			"ServicePlatform_%s" % ("S" if side_z > 0.0 else "N")
		)
		# Brass safety edge curb along maintenance platform
		_add_box(
			trench,
			Vector3(SITE_HALF * 2.0, 0.06, 0.12),
			Vector3(0.0, TRENCH_DEPTH + 0.56, side_z * (TRENCH_HALF_W - 1.88)),
			mat_brass,
			"PlatformEdgeTrim_%s" % ("S" if side_z > 0.0 else "N")
		)

	# Dual-track steel rails (Track North at Z = -2.15, Track South at Z = +2.15; gauge = 1.44m)
	var track_centers: Array[float] = [-2.15, 2.15]
	var half_gauge: float = 0.72
	for t_idx: int in range(track_centers.size()):
		var tz: float = track_centers[t_idx]
		# Gravel ballast ridge under each track
		_add_box(
			trench,
			Vector3(SITE_HALF * 2.0, 0.14, 2.55),
			Vector3(0.0, TRENCH_DEPTH + 0.07, tz),
			mat_cobble,
			"BallastCrown_%d" % t_idx
		)
		# Two continuous steel rails per track
		for r_side: float in [-1.0, 1.0]:
			var rz: float = tz + r_side * half_gauge
			# Rail flange + head
			_add_box(
				trench,
				Vector3(SITE_HALF * 2.0, 0.14, 0.11),
				Vector3(0.0, TRENCH_DEPTH + 0.25, rz),
				mat_rail,
				"SteelRail_%d_%s" % [t_idx, "S" if r_side > 0.0 else "N"]
			)
		# Creosote timber sleepers every 1.25m along the 120m run
		var x_tie: float = -SITE_HALF + 0.6
		var tie_idx: int = 0
		while x_tie <= SITE_HALF - 0.6:
			_add_box(
				trench,
				Vector3(0.24, 0.12, 2.25),
				Vector3(x_tie, TRENCH_DEPTH + 0.14, tz),
				mat_tie,
				"Tie_%d_%d" % [t_idx, tie_idx]
			)
			x_tie += 1.25
			tie_idx += 1

	# Stone retaining walls, battered buttresses, blind arches, stone coping & safety railings
	var wall_h: float = absf(TRENCH_DEPTH)
	for side_z: float in [-1.0, 1.0]:
		var wall_z: float = side_z * (TRENCH_HALF_W + 0.45)
		var tag: String = "S" if side_z > 0.0 else "N"
		_add_solid_box(
			trench,
			Vector3(SITE_HALF * 2.0, wall_h, 0.9),
			Vector3(0.0, TRENCH_DEPTH * 0.5, wall_z),
			mat_ground,
			"RetainingWall_%s" % tag
		)
		# Stone coping ledge at ground rim
		_add_solid_box(
			trench,
			Vector3(SITE_HALF * 2.0, 0.22, 1.18),
			Vector3(0.0, 0.11, wall_z - side_z * 0.06),
			mat_stone_wall,
			"RetainingCoping_%s" % tag
		)

		# Buttress piers + recessed arch headers every 8.0m
		var bx: float = -56.0
		var b_idx: int = 0
		while bx <= 56.0:
			_add_solid_box(
				trench,
				Vector3(1.1, wall_h + 0.15, 0.65),
				Vector3(bx, TRENCH_DEPTH * 0.5, side_z * (TRENCH_HALF_W - 0.15)),
				mat_stone_wall,
				"Buttress_%s_%d" % [tag, b_idx]
			)
			# Decorative blind arch lintel spanning to next pier
			if bx < 56.0:
				_add_box(
					trench,
					Vector3(6.9, 0.42, 0.28),
					Vector3(bx + 4.0, -0.55, side_z * (TRENCH_HALF_W - 0.05)),
					mat_stone_wall,
					"BlindArchLintel_%s_%d" % [tag, b_idx]
				)
				# Wrought-iron rim balustrade with intentional drop/vault gaps at X = -8 and +16
				var seg_mid: float = bx + 4.0
				if absf(seg_mid - (-4.0)) > 2.0 and absf(seg_mid - 12.0) > 2.0 and absf(seg_mid - (-20.0)) > 3.0 and absf(seg_mid - 28.0) > 3.0:
					_add_solid_box(
						trench,
						Vector3(6.8, 0.96, 0.12),
						Vector3(seg_mid, 0.68, side_z * (TRENCH_HALF_W + 0.25)),
						mat_iron,
						"RimRail_%s_%d" % [tag, b_idx]
					)
			bx += 8.0
			b_idx += 1

	# Two stone maintenance staircases descending from ground level (Y=0) into the trench (Y=-3.65)
	_build_stair_flight(
		trench,
		Vector3(-12.0, TRENCH_DEPTH + 0.55, -(TRENCH_HALF_W - 1.1)),
		Vector2(1.0, 0.0),
		1.7,
		absf(TRENCH_DEPTH) - 0.55,
		6.2,
		14,
		"TrenchAccessStair_North"
	)
	_build_stair_flight(
		trench,
		Vector3(16.0, TRENCH_DEPTH + 0.55, TRENCH_HALF_W - 1.1),
		Vector2(-1.0, 0.0),
		1.7,
		absf(TRENCH_DEPTH) - 0.55,
		6.2,
		14,
		"TrenchAccessStair_South"
	)

	# Vintage Cast-Iron Railway Signal Gantries & Semaphore Signals
	var signal_xs: Array[float] = [-32.0, 0.0, 32.0]
	for s_idx: int in range(signal_xs.size()):
		var sx: float = signal_xs[s_idx]
		var sig := Node3D.new()
		sig.name = "RailwaySignalGantry_%d" % s_idx
		sig.position = Vector3(sx, TRENCH_DEPTH, 0.0)
		trench.add_child(sig)

		# Twin lattice steel legs on N & S platforms + overhead gantry beam
		for sz: float in [-4.85, 4.85]:
			_add_solid_box(sig, Vector3(0.38, 7.6, 0.38), Vector3(0.0, 3.8, sz), mat_iron, "GantryLeg")
			_add_box(sig, Vector3(0.58, 0.55, 0.58), Vector3(0.0, 0.28, sz), mat_stone_wall, "GantryFooting")
		_add_solid_box(sig, Vector3(0.45, 0.58, 10.2), Vector3(0.0, 7.35, 0.0), mat_iron, "GantrySpan")
		# Signal hoods + glowing cyan/amber lenses over both tracks
		for track_i: int in range(2):
			var tz: float = track_centers[track_i]
			_add_box(sig, Vector3(0.36, 1.15, 0.42), Vector3(0.0, 6.55, tz), mat_iron, "SignalBox_%d" % track_i)
			_add_sphere(sig, 0.14, Vector3(0.20, 6.78, tz), mat_sig_cyan, "LensCyan_%d" % track_i, 10)
			_add_sphere(sig, 0.14, Vector3(-0.20, 6.32, tz), mat_sig_amber, "LensAmber_%d" % track_i, 10)
			# Semaphore arm
			_add_box(
				sig,
				Vector3(0.08, 0.18, 1.15),
				Vector3(0.0, 7.75, tz + 0.55),
				mat_brass,
				"SemaphoreArm_%d" % track_i,
				Vector3(0.38, 0.0, 0.0)
			)

		# Subtle railway signal light
		_add_omni_light(
			lroot,
			Vector3(sx, TRENCH_DEPTH + 6.4, 0.0),
			Color("66e0d4") if (s_idx % 2 == 0) else Color("ffaa52"),
			1.9,
			15.0,
			"RailwaySignalLight_%d" % s_idx
		)

	# Warm Yellow Platform Streetlamps lining trench embankments & lower service platforms
	var rim_lamp_xs: Array[float] = [-40.0, -16.0, 8.0, 36.0]
	for i: int in range(rim_lamp_xs.size()):
		var lx: float = rim_lamp_xs[i]
		_build_vintage_lamp(trench, lroot, Vector3(lx, 0.0, -TRENCH_HALF_W - 0.95), 4.2, "RimLamp_N_%d" % i, true, 2.3, 18.0)
		_build_vintage_lamp(trench, lroot, Vector3(lx + 4.0, 0.0, TRENCH_HALF_W + 0.95), 4.2, "RimLamp_S_%d" % i, true, 2.3, 18.0)
	# Lower trench platform lamps for moody subterranean rail illumination
	for lx_low: float in [-22.0, 2.0, 24.0]:
		_build_vintage_lamp(
			trench,
			lroot,
			Vector3(lx_low, TRENCH_DEPTH + 0.55, -(TRENCH_HALF_W - 0.45)),
			2.85,
			"TrenchLowLamp_%d" % int(lx_low),
			true,
			2.0,
			14.0
		)

	# --- 1C. Two Stone Arch Overpasses Spanning the Railway Trench ---
	var bridge_xs: Array[float] = [-20.0, 28.0]
	for b_idx: int in range(bridge_xs.size()):
		var bx: float = bridge_xs[b_idx]
		var bridge := Node3D.new()
		bridge.name = "TrenchStoneOverpass_%d" % b_idx
		bridge.position = Vector3(bx, 0.0, 0.0)
		trench.add_child(bridge)

		# Walkable bridge deck at Y = 0.0 (5.6m wide, 13.6m long across the 12m trench)
		_add_solid_box(bridge, Vector3(5.6, 0.52, 13.6), Vector3(0.0, -0.26, 0.0), mat_flagstone, "BridgeDeck")
		# Low stone parapets on East & West edges of the bridge
		for side_x: float in [-2.62, 2.62]:
			_add_solid_box(bridge, Vector3(0.36, 1.05, 13.4), Vector3(side_x, 0.525, 0.0), mat_stone_wall, "BridgeParapet")
			_add_box(bridge, Vector3(0.46, 0.14, 13.6), Vector3(side_x, 1.10, 0.0), mat_ground, "BridgeCoping")
		# Under-deck stone arch haunches framing the rail clearance
		for end_z: float in [-5.1, 5.1]:
			_add_box(bridge, Vector3(5.8, 1.45, 1.8), Vector3(0.0, -1.15, end_z), mat_stone_wall, "ArchHaunch")

	# --- 1D. West Cliff Stepped Terraces (Y = 0 -> +2.5m -> +5.0m) ---
	var terraces := Node3D.new()
	terraces.name = "WestCliffSteppedTerraces"
	root.add_child(terraces)

	# Build both North (Z in [-58, -7.2]) and South (Z in [+7.2, +58]) cliff wings
	# so the E-W railway trench cuts dramatically between two cliff escarpments!
	var wing_ranges: Array[Vector2] = [Vector2(-58.0, -7.2), Vector2(7.2, 58.0)]
	for w_idx: int in range(wing_ranges.size()):
		var z_min: float = wing_ranges[w_idx].x
		var z_max: float = wing_ranges[w_idx].y
		var z_mid: float = (z_min + z_max) * 0.5
		var z_len: float = z_max - z_min
		var wtag: String = "North" if w_idx == 0 else "South"

		# Tier 1 Terrace: X in [-42, -26], Y = +2.5m
		_add_solid_box(
			terraces,
			Vector3(16.0, 2.5, z_len),
			Vector3(-34.0, 1.25, z_mid),
			mat_flagstone,
			"CliffTier1_%s" % wtag
		)
		# Tier 1 East stone retaining cornice & stepped buttresses
		_add_box(
			terraces,
			Vector3(0.45, 0.24, z_len + 0.2),
			Vector3(-25.95, 2.48, z_mid),
			mat_stone_wall,
			"Tier1RimTrim_%s" % wtag
		)
		# Tier 2 Terrace: X in [-60, -42], Y = +5.0m
		_add_solid_box(
			terraces,
			Vector3(18.0, 5.0, z_len),
			Vector3(-51.0, 2.5, z_mid),
			mat_flagstone,
			"CliffTier2_%s" % wtag
		)
		_add_box(
			terraces,
			Vector3(0.45, 0.24, z_len + 0.2),
			Vector3(-41.95, 4.98, z_mid),
			mat_stone_wall,
			"Tier2RimTrim_%s" % wtag
		)

		# Overlook parapet walls along terrace edges (with stair openings)
		var stair_z: float = -22.0 if w_idx == 0 else 22.0
		_add_solid_box(
			terraces,
			Vector3(0.35, 0.92, absf(stair_z - 3.0 - z_min)),
			Vector3(-26.18, 2.96, (z_min + (stair_z - 3.0)) * 0.5),
			mat_stone_wall,
			"Tier1ParapetA_%s" % wtag
		)
		_add_solid_box(
			terraces,
			Vector3(0.35, 0.92, absf(z_max - (stair_z + 3.0))),
			Vector3(-26.18, 2.96, ((stair_z + 3.0) + z_max) * 0.5),
			mat_stone_wall,
			"Tier1ParapetB_%s" % wtag
		)

		# Grand Stone Staircase: Y=0.0 -> Y=+2.5m (ascending West at X = -21.5 -> -26.0)
		_build_stair_flight(
			terraces,
			Vector3(-21.2, 0.0, stair_z),
			Vector2(-1.0, 0.0),
			4.6,
			2.5,
			4.8,
			10,
			"GrandStair_0_to_25_%s" % wtag
		)
		# Grand Stone Staircase: Y=+2.5m -> Y=+5.0m (ascending West at X = -37.2 -> -42.0)
		_build_stair_flight(
			terraces,
			Vector3(-37.2, 2.5, stair_z + (6.0 if w_idx == 0 else -6.0)),
			Vector2(-1.0, 0.0),
			4.4,
			2.5,
			4.8,
			10,
			"GrandStair_25_to_50_%s" % wtag
		)

		# Cliff-top overlook lamp
		_build_vintage_lamp(
			terraces,
			lroot,
			Vector3(-42.8, 5.0, stair_z),
			4.0,
			"CliffOverlookLamp_%s" % wtag,
			true,
			2.2,
			18.0
		)

	# --- 1E. Inter-Building Flagstone Courtyard Plazas & Narrow Cobblestone Alleys ---
	var plazas := Node3D.new()
	plazas.name = "CourtyardPlazasAndAlleys"
	root.add_child(plazas)

	# North Grand Courtyard Plaza (centered around X = 4.0, Z = -26.0)
	_build_courtyard_plaza(plazas, lroot, Vector3(4.0, 0.0, -26.0), Vector2(22.0, 18.0), "NorthPlaza", mat_flagstone, mat_stone_wall, mat_brass, mat_oak)
	# South Market Courtyard Plaza (centered around X = 6.0, Z = +28.0)
	_build_courtyard_plaza(plazas, lroot, Vector3(6.0, 0.0, 28.0), Vector2(20.0, 16.0), "SouthPlaza", mat_flagstone, mat_stone_wall, mat_brass, mat_oak)

	# Narrow Cobblestone Alleys with overhead wrought-iron lantern arches
	var alleys: Array[Dictionary] = [
		{"name": "Alley_NE", "pos": Vector3(24.0, 0.0, -28.0), "size": Vector2(4.2, 30.0), "rot_y": 0.14},
		{"name": "Alley_NW", "pos": Vector3(-14.0, 0.0, -32.0), "size": Vector2(3.8, 26.0), "rot_y": -0.18},
		{"name": "Alley_SE", "pos": Vector3(25.0, 0.0, 28.0), "size": Vector2(4.0, 28.0), "rot_y": -0.12},
		{"name": "Alley_SW", "pos": Vector3(-13.5, 0.0, 30.0), "size": Vector2(3.8, 26.0), "rot_y": 0.16},
	]
	for a_idx: int in range(alleys.size()):
		var al: Dictionary = alleys[a_idx]
		var a_root := Node3D.new()
		a_root.name = str(al["name"])
		a_root.position = al["pos"] as Vector3
		a_root.rotation.y = float(al["rot_y"])
		plazas.add_child(a_root)

		var sz: Vector2 = al["size"] as Vector2
		# Cobblestone runner slightly proud of ground + curb edges
		_add_box(a_root, Vector3(sz.x, 0.06, sz.y), Vector3(0.0, 0.03, 0.0), mat_cobble, "CobbleStrip")
		for side_x: float in [-1.0, 1.0]:
			_add_box(a_root, Vector3(0.28, 0.12, sz.y), Vector3(side_x * (sz.x * 0.5 + 0.12), 0.06, 0.0), mat_stone_wall, "AlleyCurb")
		# Overhead wrought-iron alley archway with hanging lantern
		for az: float in [-sz.y * 0.28, sz.y * 0.28]:
			_add_box(a_root, Vector3(0.14, 4.4, 0.14), Vector3(-sz.x * 0.5, 2.2, az), mat_iron, "ArchPostL")
			_add_box(a_root, Vector3(0.14, 4.4, 0.14), Vector3(sz.x * 0.5, 2.2, az), mat_iron, "ArchPostR")
			_add_box(a_root, Vector3(sz.x + 0.2, 0.18, 0.18), Vector3(0.0, 4.35, az), mat_iron, "ArchCrossbar")
			_add_sphere(a_root, 0.17, Vector3(0.0, 4.02, az), _mat_emissive("alley_lantern", Color("ffbe66"), 2.4), "AlleyLantern", 10)

	return root


static func _build_courtyard_plaza(
	parent: Node3D,
	lights_root: Node3D,
	center: Vector3,
	size_xz: Vector2,
	node_name: String,
	mat_flagstone: StandardMaterial3D,
	mat_stone: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	mat_oak: StandardMaterial3D
) -> Node3D:
	var plaza := Node3D.new()
	plaza.name = node_name
	plaza.position = center
	parent.add_child(plaza)

	# Raised decorative flagstone apron
	_add_box(plaza, Vector3(size_xz.x, 0.08, size_xz.y), Vector3(0.0, 0.04, 0.0), mat_flagstone, "FlagstoneApron")
	# Perimeter stone curb border
	_add_box(plaza, Vector3(size_xz.x + 0.4, 0.12, 0.35), Vector3(0.0, 0.06, -size_xz.y * 0.5), mat_stone, "CurbN")
	_add_box(plaza, Vector3(size_xz.x + 0.4, 0.12, 0.35), Vector3(0.0, 0.06, size_xz.y * 0.5), mat_stone, "CurbS")
	_add_box(plaza, Vector3(0.35, 0.12, size_xz.y), Vector3(-size_xz.x * 0.5, 0.06, 0.0), mat_stone, "CurbW")
	_add_box(plaza, Vector3(0.35, 0.12, size_xz.y), Vector3(size_xz.x * 0.5, 0.06, 0.0), mat_stone, "CurbE")

	# Central octagonal 1900 stone fountain / astrolabe plinth
	_add_cyl(plaza, 2.3, 2.45, 0.55, Vector3(0.0, 0.275, 0.0), mat_stone, "FountainBasin", Vector3.ZERO, 8)
	_add_collider(plaza, Vector3(4.5, 0.6, 4.5), Vector3(0.0, 0.3, 0.0), "FountainBasinCol")
	_add_cyl(plaza, 0.48, 0.62, 1.9, Vector3(0.0, 1.25, 0.0), mat_stone, "FountainPillar", Vector3.ZERO, 8)
	_add_cyl(plaza, 1.15, 0.55, 0.32, Vector3(0.0, 2.25, 0.0), mat_brass, "FountainBowl", Vector3.ZERO, 12)
	_add_sphere(plaza, 0.24, Vector3(0.0, 2.65, 0.0), mat_brass, "FountainFinial", 12)

	# 4 courtyard oak-and-iron benches framing the fountain
	for b_idx: int in range(4):
		var ang: float = float(b_idx) * PI * 0.5 + PI * 0.25
		var b_pos := Vector3(cos(ang) * 5.2, 0.0, sin(ang) * 5.2)
		var bench := Node3D.new()
		bench.name = "Bench_%d" % b_idx
		bench.position = b_pos
		bench.rotation.y = -ang + PI * 0.5
		plaza.add_child(bench)
		_add_solid_box(bench, Vector3(2.1, 0.10, 0.58), Vector3(0.0, 0.48, 0.0), mat_oak, "Seat")
		_add_box(bench, Vector3(2.1, 0.48, 0.08), Vector3(0.0, 0.78, -0.26), mat_oak, "Backrest")
		for lx: float in [-0.85, 0.85]:
			_add_box(bench, Vector3(0.10, 0.48, 0.52), Vector3(lx, 0.24, 0.0), _mat("iron_wrought"), "Leg")

	# Plaza central warm light
	_build_vintage_lamp(plaza, lights_root, Vector3(size_xz.x * 0.35, 0.08, -size_xz.y * 0.32), 4.1, "%s_LampA" % node_name, true, 2.2, 18.0)
	_build_vintage_lamp(plaza, lights_root, Vector3(-size_xz.x * 0.35, 0.08, size_xz.y * 0.32), 4.1, "%s_LampB" % node_name, false)

	return plaza


# ---------------------------------------------------------------------------
# 2. Rotated 1900 Building Shell with Exterior 0.95m Stealth Cornice Ledge
#    & Cutaway-Capable Walkable Mansard Pitched Roof + Parapet + Skylights
# ---------------------------------------------------------------------------

static func build_1900_building_shell(parent: Node3D, cutaway_roofs: Node3D, spec: Dictionary) -> Node3D:
	var bldg_id: String = str(spec.get("id", "bldg_1900"))
	var raw_center: Variant = spec.get("center", Vector3.ZERO)
	var center: Vector3 = raw_center if raw_center is Vector3 else Vector3.ZERO
	var raw_size: Variant = spec.get("size", Vector3(18.0, 12.6, 14.0))
	var size: Vector3 = raw_size if raw_size is Vector3 else Vector3(18.0, 12.6, 14.0)
	var yaw_deg: float = float(spec.get("yaw_deg", 0.0))
	var floors: int = maxi(1, int(spec.get("floors", 3)))
	var has_walkable_roof: bool = bool(spec.get("has_walkable_roof", true))
	var polarity: String = str(spec.get("polarity", "warm"))

	var w: float = maxf(6.0, size.x)
	var d: float = maxf(6.0, size.z)
	var wall_h: float = size.y if size.y > 1.0 else float(floors) * 4.2
	var floor_h: float = wall_h / float(floors)
	var half_w: float = w * 0.5
	var half_d: float = d * 0.5

	var bldg_root := Node3D.new()
	bldg_root.name = "Building1900_%s" % bldg_id
	bldg_root.position = center
	bldg_root.rotation_degrees.y = yaw_deg
	parent.add_child(bldg_root)

	var mat_plinth: StandardMaterial3D = _mat_ashlar_dark()
	var mat_facade: StandardMaterial3D = _mat_facade_by_polarity(polarity)
	var mat_trim: StandardMaterial3D = _mat_limestone()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_zinc: StandardMaterial3D = _mat_zinc_roof()
	var mat_win: StandardMaterial3D = _mat_window_by_polarity(polarity)
	var mat_glass: StandardMaterial3D = _mat_glass_translucent("skylight_glass", Color(0.82, 0.90, 0.96, 0.32))
	var mat_brick: StandardMaterial3D = _mat_brick_chimney()

	# --- 2A. Rusticated Stone Plinth Base (1.15m tall, proud by 0.18m) ---
	var plinth_h: float = minf(1.15, floor_h * 0.35)
	_add_solid_box(
		bldg_root,
		Vector3(w + 0.36, plinth_h, d + 0.36),
		Vector3(0.0, plinth_h * 0.5, 0.0),
		mat_plinth,
		"StonePlinth"
	)
	_add_box(
		bldg_root,
		Vector3(w + 0.46, 0.16, d + 0.46),
		Vector3(0.0, plinth_h + 0.08, 0.0),
		mat_trim,
		"PlinthWaterTable"
	)

	# --- 2B. Four Multi-Story Arched-Window Facades ---
	var facades: Array[Dictionary] = [
		{"name": "South", "pos": Vector3(0.0, 0.0, half_d), "rot_y": 0.0, "span": w, "has_door": true},
		{"name": "North", "pos": Vector3(0.0, 0.0, -half_d), "rot_y": PI, "span": w, "has_door": false},
		{"name": "East", "pos": Vector3(half_w, 0.0, 0.0), "rot_y": PI * 0.5, "span": d, "has_door": true},
		{"name": "West", "pos": Vector3(-half_w, 0.0, 0.0), "rot_y": -PI * 0.5, "span": d, "has_door": false},
	]

	for f_dict: Dictionary in facades:
		var fname: String = str(f_dict["name"])
		var fpos: Vector3 = f_dict["pos"] as Vector3
		var frot: float = float(f_dict["rot_y"])
		var span: float = float(f_dict["span"])
		var has_door: bool = bool(f_dict["has_door"])

		var fnode := Node3D.new()
		fnode.name = "Facade_%s" % fname
		fnode.position = fpos
		fnode.rotation.y = frot
		bldg_root.add_child(fnode)

		# Main structural wall shell (leaving ground-floor entrance archway clear if has_door)
		if has_door and span >= 6.0:
			var door_w: float = 2.6
			var door_h: float = minf(3.2, floor_h - 0.5)
			var side_w: float = (span - door_w) * 0.5
			# Left & right ground piers + upper continuous wall above door
			_add_solid_box(fnode, Vector3(side_w, door_h, WALL_THICKNESS), Vector3(-(door_w + side_w) * 0.5, door_h * 0.5, -WALL_THICKNESS * 0.5), mat_facade, "WallGroundL")
			_add_solid_box(fnode, Vector3(side_w, door_h, WALL_THICKNESS), Vector3((door_w + side_w) * 0.5, door_h * 0.5, -WALL_THICKNESS * 0.5), mat_facade, "WallGroundR")
			_add_solid_box(fnode, Vector3(span, wall_h - door_h, WALL_THICKNESS), Vector3(0.0, door_h + (wall_h - door_h) * 0.5, -WALL_THICKNESS * 0.5), mat_facade, "WallUpper")
			# Arched stone portal surround + brass canopy
			_add_box(fnode, Vector3(0.36, door_h + 0.3, 0.34), Vector3(-door_w * 0.5 - 0.14, (door_h + 0.3) * 0.5, 0.12), mat_trim, "PortalJambL")
			_add_box(fnode, Vector3(0.36, door_h + 0.3, 0.34), Vector3(door_w * 0.5 + 0.14, (door_h + 0.3) * 0.5, 0.12), mat_trim, "PortalJambR")
			_add_box(fnode, Vector3(door_w + 0.9, 0.45, 0.44), Vector3(0.0, door_h + 0.22, 0.16), mat_trim, "PortalLintel")
			_add_box(fnode, Vector3(door_w + 1.1, 0.14, 1.05), Vector3(0.0, door_h + 0.52, 0.48), mat_brass, "PortalCanopy")
		else:
			_add_solid_box(fnode, Vector3(span, wall_h, WALL_THICKNESS), Vector3(0.0, wall_h * 0.5, -WALL_THICKNESS * 0.5), mat_facade, "WallFull")

		# Horizontal belt courses / stringcourses per floor
		for fl: int in range(1, floors + 1):
			var by: float = float(fl) * floor_h
			_add_box(fnode, Vector3(span + 0.32, 0.24, 0.26), Vector3(0.0, by, 0.10), mat_trim, "BeltCourse_%d" % fl)

		# Pilasters & Arched Windows across bays
		var bay_count: int = maxi(2, int(floor(span / 3.6)))
		var bay_w: float = (span - 1.2) / float(bay_count)
		for b_i: int in range(bay_count + 1):
			var px: float = -span * 0.5 + 0.6 + float(b_i) * bay_w
			_add_box(fnode, Vector3(0.36, wall_h - plinth_h, 0.18), Vector3(px, plinth_h + (wall_h - plinth_h) * 0.5, 0.08), mat_trim, "Pilaster_%d" % b_i)

			if b_i < bay_count:
				var wx: float = px + bay_w * 0.5
				for fl: int in range(floors):
					# Skip center ground bay where portal is located
					if fl == 0 and has_door and absf(wx) < 1.8:
						continue
					var wy: float = float(fl) * floor_h + floor_h * 0.54
					var win_w: float = minf(1.55, bay_w * 0.52)
					var win_h: float = minf(2.05, floor_h * 0.52)
					# Glowing recessed window pane + dark iron frame + arched stone voussoir header + sill
					_add_box(fnode, Vector3(win_w, win_h, 0.08), Vector3(wx, wy, 0.03), mat_win, "WinPane_%d_%d" % [fl, b_i])
					_add_box(fnode, Vector3(win_w + 0.18, 0.10, 0.14), Vector3(wx, wy, 0.07), mat_iron, "WinTransom_%d_%d" % [fl, b_i])
					_add_box(fnode, Vector3(0.08, win_h, 0.14), Vector3(wx, wy, 0.07), mat_iron, "WinMullion_%d_%d" % [fl, b_i])
					_add_box(fnode, Vector3(win_w + 0.34, 0.18, 0.28), Vector3(wx, wy - win_h * 0.5 - 0.09, 0.12), mat_trim, "WinSill_%d_%d" % [fl, b_i])
					# Stepped Belle Epoque arch header (crown + keystone)
					_add_box(fnode, Vector3(win_w + 0.30, 0.24, 0.22), Vector3(wx, wy + win_h * 0.5 + 0.12, 0.10), mat_trim, "WinArch_%d_%d" % [fl, b_i])
					_add_box(fnode, Vector3(0.32, 0.38, 0.28), Vector3(wx, wy + win_h * 0.5 + 0.20, 0.14), mat_trim, "WinKeystone_%d_%d" % [fl, b_i])

	# --- 2C. Exterior Projecting Cornice Narrow Stealth Ledge (0.95m wide, solid walkable collider!) ---
	var ledge_y: float = wall_h - 0.30
	var ledge_root := Node3D.new()
	ledge_root.name = "ExteriorStealthCorniceLedge_095m"
	bldg_root.add_child(ledge_root)

	# 4 continuous 0.95m-wide perimeter walkways wrapping the upper facade
	var ledge_thick: float = 0.22
	# North & South runs (full width + 2 * LEDGE_WIDTH to wrap corners seamlessly)
	for side_z: float in [-1.0, 1.0]:
		var lz: float = side_z * (half_d + LEDGE_WIDTH * 0.5)
		_add_solid_box(
			ledge_root,
			Vector3(w + LEDGE_WIDTH * 2.0, ledge_thick, LEDGE_WIDTH),
			Vector3(0.0, ledge_y, lz),
			mat_trim,
			"CorniceLedge_%s" % ("S" if side_z > 0.0 else "N")
		)
		# Low decorative wrought-iron lip (0.26m tall — keeps player oriented without blocking jump-off)
		_add_box(
			ledge_root,
			Vector3(w + LEDGE_WIDTH * 2.0, 0.26, 0.06),
			Vector3(0.0, ledge_y + 0.22, side_z * (half_d + LEDGE_WIDTH - 0.04)),
			mat_iron,
			"LedgeLip_%s" % ("S" if side_z > 0.0 else "N")
		)
		# Carved stone corbel brackets supporting the 0.95m overhang every 2.5m
		var cx: float = -half_w + 1.0
		while cx <= half_w - 1.0:
			_add_box(
				ledge_root,
				Vector3(0.24, 0.42, LEDGE_WIDTH * 0.82),
				Vector3(cx, ledge_y - 0.28, side_z * (half_d + LEDGE_WIDTH * 0.40)),
				mat_plinth,
				"CorbelNS"
			)
			cx += 2.5

	# East & West runs
	for side_x: float in [-1.0, 1.0]:
		var lx: float = side_x * (half_w + LEDGE_WIDTH * 0.5)
		_add_solid_box(
			ledge_root,
			Vector3(LEDGE_WIDTH, ledge_thick, d),
			Vector3(lx, ledge_y, 0.0),
			mat_trim,
			"CorniceLedge_%s" % ("E" if side_x > 0.0 else "W")
		)
		_add_box(
			ledge_root,
			Vector3(0.06, 0.26, d),
			Vector3(side_x * (half_w + LEDGE_WIDTH - 0.04), ledge_y + 0.22, 0.0),
			mat_iron,
			"LedgeLip_%s" % ("E" if side_x > 0.0 else "W")
		)
		var cz: float = -half_d + 1.0
		while cz <= half_d - 1.0:
			_add_box(
				ledge_root,
				Vector3(LEDGE_WIDTH * 0.82, 0.42, 0.24),
				Vector3(side_x * (half_w + LEDGE_WIDTH * 0.40), ledge_y - 0.28, cz),
				mat_plinth,
				"CorbelEW"
			)
			cz += 2.5

	# --- 2D. Cutaway-Capable Walkable Mansard Pitched Roof + Low Parapet + Skylights ---
	var roof_parent: Node3D = cutaway_roofs if cutaway_roofs != null else bldg_root
	var roof_root := Node3D.new()
	roof_root.name = "MansardRoof_%s" % bldg_id
	roof_root.position = center
	roof_root.rotation_degrees.y = yaw_deg
	roof_parent.add_child(roof_root)

	var mansard_h: float = 2.35
	var inset: float = 1.45
	var top_w: float = maxf(3.2, w - inset * 2.0)
	var top_d: float = maxf(3.2, d - inset * 2.0)
	var deck_y: float = wall_h + mansard_h

	# Sloped Mansard zinc-clad apron faces on all 4 sides (angled inward by atan2(inset, mansard_h))
	var slope_len: float = sqrt(inset * inset + mansard_h * mansard_h)
	var slope_pitch: float = atan2(inset, mansard_h)
	var mid_y: float = wall_h + mansard_h * 0.5

	# North & South Mansard slopes
	for side_z: float in [-1.0, 1.0]:
		var sz: float = side_z * (half_d - inset * 0.5)
		var rot_x: float = -side_z * slope_pitch
		if has_walkable_roof:
			_add_solid_box(roof_root, Vector3(w - 0.2, slope_len, 0.22), Vector3(0.0, mid_y, sz), mat_zinc, "MansardSlope_%s" % ("S" if side_z > 0.0 else "N"), Vector3(rot_x, 0.0, 0.0))
		else:
			_add_box(roof_root, Vector3(w - 0.2, slope_len, 0.22), Vector3(0.0, mid_y, sz), mat_zinc, "MansardSlope_%s" % ("S" if side_z > 0.0 else "N"), Vector3(rot_x, 0.0, 0.0))
		# Protruding gabled dormer windows along the Mansard slope
		var dormer_count: int = maxi(1, int(floor(w / 5.2)))
		var d_step: float = (w - 3.0) / float(maxi(1, dormer_count))
		for di: int in range(dormer_count):
			var dx: float = -w * 0.5 + 1.5 + d_step * (float(di) + 0.5)
			var dormer := Node3D.new()
			dormer.name = "Dormer_%s_%d" % ["S" if side_z > 0.0 else "N", di]
			dormer.position = Vector3(dx, wall_h + mansard_h * 0.44, side_z * (half_d - 0.42))
			roof_root.add_child(dormer)
			_add_box(dormer, Vector3(1.35, 1.45, 1.1), Vector3.ZERO, mat_trim, "DormerBody")
			_add_box(dormer, Vector3(0.92, 0.98, 0.08), Vector3(0.0, 0.0, side_z * 0.56), mat_win, "DormerGlass")
			_add_box(dormer, Vector3(1.52, 0.22, 1.25), Vector3(0.0, 0.80, 0.0), mat_zinc, "DormerCap")

	# East & West Mansard slopes
	for side_x: float in [-1.0, 1.0]:
		var sx: float = side_x * (half_w - inset * 0.5)
		var rot_z: float = side_x * slope_pitch
		if has_walkable_roof:
			_add_solid_box(roof_root, Vector3(0.22, slope_len, d - 0.2), Vector3(sx, mid_y, 0.0), mat_zinc, "MansardSlope_%s" % ("E" if side_x > 0.0 else "W"), Vector3(0.0, 0.0, rot_z))
		else:
			_add_box(roof_root, Vector3(0.22, slope_len, d - 0.2), Vector3(sx, mid_y, 0.0), mat_zinc, "MansardSlope_%s" % ("E" if side_x > 0.0 else "W"), Vector3(0.0, 0.0, rot_z))

	# Upper Walkable Roof Deck (at Y = wall_h + mansard_h)
	if has_walkable_roof:
		_add_solid_box(
			roof_root,
			Vector3(top_w + 0.3, 0.28, top_d + 0.3),
			Vector3(0.0, deck_y - 0.14, 0.0),
			mat_zinc,
			"WalkableRoofDeck"
		)
	else:
		_add_box(
			roof_root,
			Vector3(top_w + 0.3, 0.28, top_d + 0.3),
			Vector3(0.0, deck_y - 0.14, 0.0),
			mat_zinc,
			"RoofDeck"
		)

	# Low Roof Parapet Wall with Deliberate 2.2m Parkour Breaches at the Center of Each Side
	var gap_w: float = 2.2
	if top_w > gap_w + 1.2:
		var seg_w: float = (top_w - gap_w) * 0.5
		for side_z: float in [-1.0, 1.0]:
			var pz: float = side_z * (top_d * 0.5)
			_add_solid_box(roof_root, Vector3(seg_w, PARAPET_HEIGHT, 0.28), Vector3(-(gap_w + seg_w) * 0.5, deck_y + PARAPET_HEIGHT * 0.5, pz), mat_trim, "ParapetNS_L")
			_add_solid_box(roof_root, Vector3(seg_w, PARAPET_HEIGHT, 0.28), Vector3((gap_w + seg_w) * 0.5, deck_y + PARAPET_HEIGHT * 0.5, pz), mat_trim, "ParapetNS_R")
			# Brass ridge-crest railing along parapet top
			_add_box(roof_root, Vector3(seg_w, 0.12, 0.08), Vector3(-(gap_w + seg_w) * 0.5, deck_y + PARAPET_HEIGHT + 0.06, pz), mat_brass, "ParapetCrestL")
			_add_box(roof_root, Vector3(seg_w, 0.12, 0.08), Vector3((gap_w + seg_w) * 0.5, deck_y + PARAPET_HEIGHT + 0.06, pz), mat_brass, "ParapetCrestR")
	if top_d > gap_w + 1.2:
		var seg_d: float = (top_d - gap_w) * 0.5
		for side_x: float in [-1.0, 1.0]:
			var px: float = side_x * (top_w * 0.5)
			_add_solid_box(roof_root, Vector3(0.28, PARAPET_HEIGHT, seg_d), Vector3(px, deck_y + PARAPET_HEIGHT * 0.5, -(gap_w + seg_d) * 0.5), mat_trim, "ParapetEW_N")
			_add_solid_box(roof_root, Vector3(0.28, PARAPET_HEIGHT, seg_d), Vector3(px, deck_y + PARAPET_HEIGHT * 0.5, (gap_w + seg_d) * 0.5), mat_trim, "ParapetEW_S")

	# Clerestory Pitched Skylight Lanterns on the Walkable Roof Deck
	var sky_w: float = clampf(top_w * 0.42, 2.2, 6.4)
	var sky_d: float = clampf(top_d * 0.34, 1.8, 3.8)
	var skylight := Node3D.new()
	skylight.name = "RoofSkylightLantern"
	skylight.position = Vector3(0.0, deck_y, 0.0)
	roof_root.add_child(skylight)

	_add_solid_box(skylight, Vector3(sky_w, 0.45, sky_d), Vector3(0.0, 0.225, 0.0), mat_iron, "SkylightCurb")
	# Pitched glass panels (two angled panes meeting at a brass ridge beam)
	var pane_d: float = sqrt((sky_d * 0.5) * (sky_d * 0.5) + 0.85 * 0.85)
	var pane_ang: float = atan2(0.85, sky_d * 0.5)
	_add_box(skylight, Vector3(sky_w - 0.12, 0.06, pane_d), Vector3(0.0, 0.86, -sky_d * 0.25), mat_glass, "SkylightGlassN", Vector3(pane_ang, 0.0, 0.0))
	_add_box(skylight, Vector3(sky_w - 0.12, 0.06, pane_d), Vector3(0.0, 0.86, sky_d * 0.25), mat_glass, "SkylightGlassS", Vector3(-pane_ang, 0.0, 0.0))
	_add_box(skylight, Vector3(sky_w + 0.16, 0.14, 0.14), Vector3(0.0, 1.28, 0.0), mat_brass, "SkylightRidgeBeam")
	# Transverse wrought-iron glazing ribs
	var rib_count: int = maxi(2, int(floor(sky_w / 1.4)))
	for ri: int in range(rib_count + 1):
		var rx: float = -sky_w * 0.5 + float(ri) * (sky_w / float(rib_count))
		_add_box(skylight, Vector3(0.07, 0.09, pane_d), Vector3(rx, 0.88, -sky_d * 0.25), mat_iron, "RibN_%d" % ri, Vector3(pane_ang, 0.0, 0.0))
		_add_box(skylight, Vector3(0.07, 0.09, pane_d), Vector3(rx, 0.88, sky_d * 0.25), mat_iron, "RibS_%d" % ri, Vector3(-pane_ang, 0.0, 0.0))

	# Twin Corner Brick Chimney Stacks for silhouette & rooftop cover
	for c_sign: float in [-1.0, 1.0]:
		var cx: float = c_sign * (top_w * 0.36)
		var cz: float = -c_sign * (top_d * 0.32)
		_add_solid_box(roof_root, Vector3(1.15, 2.2, 0.95), Vector3(cx, deck_y + 1.1, cz), mat_brick, "RoofChimney_%s" % ("A" if c_sign > 0.0 else "B"))
		_add_box(roof_root, Vector3(1.32, 0.22, 1.12), Vector3(cx, deck_y + 2.25, cz), mat_trim, "ChimneyCap")
		_add_cyl(roof_root, 0.16, 0.18, 0.55, Vector3(cx - 0.22, deck_y + 2.6, cz), mat_iron, "FluePipeA", Vector3.ZERO, 8)
		_add_cyl(roof_root, 0.16, 0.18, 0.55, Vector3(cx + 0.22, deck_y + 2.6, cz), mat_iron, "FluePipeB", Vector3.ZERO, 8)

	return bldg_root


# ---------------------------------------------------------------------------
# 3. Stormveil-Style Rooftop Ridge Network (Elevated Second Main Highway)
# ---------------------------------------------------------------------------

static func build_rooftop_ridge_network(parent: Node3D, lights_root: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "CitadelV2_RooftopRidgeNetwork"
	parent.add_child(root)

	var lroot: Node3D = lights_root if lights_root != null else root

	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_walnut: StandardMaterial3D = _mat("walnut_varnish")
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_stone: StandardMaterial3D = _mat_limestone()
	var mat_brick: StandardMaterial3D = _mat_brick_chimney()
	var mat_lantern: StandardMaterial3D = _mat_emissive("rooftop_lantern_glow", Color("ffbe62"), 3.2)

	# --- 3A. Elevated Rooftop Ridge Catwalks & Sky-Bridges ---
	# Connects North District roofs, West Cliff roofs, South District roofs, and East Clock/Station roofs
	# across the sunken railway canyon at Y = 12.8m .. 15.6m.
	var bridges: Array[Dictionary] = [
		# Central Grand Sky-Bridge leaping across the sunken railway trench (North <-> South)
		{"name": "CanyonRidgeBridge_Central", "a": Vector3(2.0, 14.8, -14.0), "b": Vector3(4.5, 14.8, 14.0), "width": 2.2, "truss": true},
		# Western Cliff-to-North High Ridge Walkway (descending gently from West cliff roofs)
		{"name": "WestCliffToNorthRidge", "a": Vector3(-30.0, 15.8, -18.0), "b": Vector3(-12.0, 14.8, -20.0), "width": 1.75, "truss": false},
		# North Courtyard Perimeter Ridge Spine (West-North <-> East-North)
		{"name": "NorthPlazaRidgeSpine", "a": Vector3(-12.0, 14.8, -20.0), "b": Vector3(22.0, 14.4, -18.0), "width": 1.65, "truss": false},
		# East Canyon Sky-Catwalk leaping across the railway trench on the eastern flank
		{"name": "CanyonRidgeBridge_East", "a": Vector3(26.0, 14.4, -14.0), "b": Vector3(28.0, 13.6, 14.0), "width": 1.85, "truss": true},
		# South District Ridge Spine (East-South <-> West-South)
		{"name": "SouthPlazaRidgeSpine", "a": Vector3(26.0, 13.6, 18.0), "b": Vector3(-14.0, 14.2, 20.0), "width": 1.70, "truss": false},
		# West Cliff Canyon Overlook Catwalk (South-West <-> West Cliff Tier 2)
		{"name": "WestCliffSouthRidge", "a": Vector3(-14.0, 14.2, 20.0), "b": Vector3(-32.0, 15.6, 16.0), "width": 1.75, "truss": false},
	]

	for br: Dictionary in bridges:
		var a: Vector3 = br["a"] as Vector3
		var b: Vector3 = br["b"] as Vector3
		var w: float = float(br["width"])
		var is_truss: bool = bool(br["truss"])
		_build_ridge_catwalk(root, lroot, a, b, w, is_truss, str(br["name"]), mat_oak, mat_iron, mat_brass, mat_lantern)

	# --- 3B. Parapet Breaches & Jump-Off Launch Nodes (Stormveil Rooftop Parkour Affordances) ---
	var breaches: Array[Dictionary] = [
		{"name": "Breach_NorthHub", "pos": Vector3(2.0, 14.8, -14.0), "yaw": 0.0},
		{"name": "Breach_SouthHub", "pos": Vector3(4.5, 14.8, 14.0), "yaw": PI},
		{"name": "Breach_WestOverlook", "pos": Vector3(-30.0, 15.8, -18.0), "yaw": 1.45},
		{"name": "Breach_EastHub", "pos": Vector3(26.0, 14.4, -14.0), "yaw": -0.15},
	]
	for br_info: Dictionary in breaches:
		var bpos: Vector3 = br_info["pos"] as Vector3
		var byaw: float = float(br_info["yaw"])
		var bnode := Node3D.new()
		bnode.name = str(br_info["name"])
		bnode.position = bpos
		bnode.rotation.y = byaw
		root.add_child(bnode)

		# Walkable stone landing pad framing the parapet breach
		_add_solid_box(bnode, Vector3(4.6, 0.32, 3.4), Vector3(0.0, -0.16, 0.0), mat_stone, "BreachPad")
		# Broken parapet wing walls flanking a 2.3m open jump-off notch
		_add_solid_box(bnode, Vector3(1.15, 0.92, 0.36), Vector3(-1.72, 0.46, 1.5), mat_stone, "ParapetStubL")
		_add_solid_box(bnode, Vector3(1.15, 0.72, 0.36), Vector3(1.72, 0.36, 1.5), mat_stone, "ParapetStubR")
		# Weathered stone rubble blocks & brass beacon marker at the breach edge
		_add_box(bnode, Vector3(0.55, 0.35, 0.48), Vector3(-1.25, 0.175, 1.1), mat_stone, "RubbleA", Vector3(0.0, 0.4, 0.0))
		_add_box(bnode, Vector3(0.42, 0.24, 0.38), Vector3(1.22, 0.12, 1.05), mat_stone, "RubbleB", Vector3(0.0, -0.5, 0.0))
		# High-altitude warm lantern bracket illuminating the breach jump-off
		_build_rooftop_lantern_post(bnode, lroot, bpos, Vector3(-1.85, 0.92, 1.5), "%s_Beacon" % str(br_info["name"]), mat_iron, mat_brass, mat_lantern, true)

	# --- 3C. Iconic 1900 Rooftop Water Towers (Landmarks + Tactical Cover) ---
	var water_towers: Array[Dictionary] = [
		{"name": "WaterTower_NW", "pos": Vector3(-14.0, 14.8, -22.5)},
		{"name": "WaterTower_SE", "pos": Vector3(24.5, 13.6, 19.5)},
		{"name": "WaterTower_WestCliff", "pos": Vector3(-34.0, 15.6, 14.0)},
	]
	for wt: Dictionary in water_towers:
		_build_rooftop_water_tower(root, wt["pos"] as Vector3, str(wt["name"]), mat_walnut, mat_iron, _mat_zinc_roof())

	# --- 3D. Rooftop Chimney & Vent Cover Clusters Along the Ridge Highway ---
	var cover_clusters: Array[Vector3] = [
		Vector3(-6.0, 14.8, -19.2),
		Vector3(12.0, 14.6, -18.8),
		Vector3(14.0, 13.9, 18.8),
		Vector3(-4.0, 14.1, 19.5),
		Vector3(27.0, 14.0, 0.0),
	]
	for c_idx: int in range(cover_clusters.size()):
		var cp: Vector3 = cover_clusters[c_idx]
		var cluster := Node3D.new()
		cluster.name = "RooftopCoverCluster_%d" % c_idx
		cluster.position = cp
		root.add_child(cluster)

		# Brick chimney stack + stone cap + twin iron steam cowls (solid tactical cover)
		_add_solid_box(cluster, Vector3(1.5, 1.95, 1.15), Vector3(0.0, 0.975, 0.0), mat_brick, "ChimneyCover")
		_add_box(cluster, Vector3(1.68, 0.22, 1.32), Vector3(0.0, 2.02, 0.0), mat_stone, "ChimneyCap")
		_add_cyl(cluster, 0.16, 0.20, 0.65, Vector3(-0.32, 2.42, 0.0), mat_iron, "CowlA", Vector3.ZERO, 8)
		_add_cyl(cluster, 0.16, 0.20, 0.65, Vector3(0.32, 2.42, 0.0), mat_iron, "CowlB", Vector3.ZERO, 8)
		# Adjacent low access-hatch bulkhead (crouch-height cover)
		_add_solid_box(cluster, Vector3(1.25, 0.95, 1.05), Vector3(1.55, 0.475, 0.25), mat_iron, "HatchBulkhead")

	return root


static func _build_ridge_catwalk(
	parent: Node3D,
	lights_root: Node3D,
	a: Vector3,
	b: Vector3,
	width: float,
	is_truss: bool,
	node_name: String,
	mat_oak: StandardMaterial3D,
	mat_iron: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	mat_lantern: StandardMaterial3D
) -> Node3D:
	var diff: Vector3 = b - a
	var horiz_len: float = Vector2(diff.x, diff.z).length()
	var full_len: float = diff.length()
	if full_len < 0.5:
		return null

	var mid: Vector3 = (a + b) * 0.5
	var yaw: float = atan2(diff.x, diff.z)
	var pitch: float = -atan2(diff.y, maxf(0.001, horiz_len))

	var cat := Node3D.new()
	cat.name = node_name
	cat.position = mid
	cat.rotation = Vector3(pitch, yaw, 0.0)
	parent.add_child(cat)

	# Walkable timber plank deck + steel under-stringers + solid Layer-1 collider
	_add_solid_box(cat, Vector3(width, 0.18, full_len), Vector3(0.0, -0.09, 0.0), mat_oak, "Deck")
	for side_x: float in [-1.0, 1.0]:
		var sx: float = side_x * (width * 0.5 - 0.08)
		_add_box(cat, Vector3(0.14, 0.28, full_len), Vector3(sx, -0.26, 0.0), mat_iron, "StringerBeam")
		# Guardrail top bar + posts every 3.0m
		_add_box(cat, Vector3(0.07, 0.07, full_len), Vector3(sx, 0.96, 0.0), mat_iron, "Handrail")
		var post_count: int = maxi(2, int(floor(full_len / 3.0)))
		for pi: int in range(post_count + 1):
			var pz: float = -full_len * 0.5 + float(pi) * (full_len / float(post_count))
			_add_box(cat, Vector3(0.08, 1.02, 0.08), Vector3(sx, 0.48, pz), mat_iron, "Post_%d" % pi)

	# Riveted wrought-iron overhead truss arches for long canyon sky-bridges
	if is_truss:
		var arch_count: int = maxi(2, int(floor(full_len / 6.5)))
		for ai: int in range(arch_count + 1):
			var az: float = -full_len * 0.5 + float(ai) * (full_len / float(arch_count))
			_add_box(cat, Vector3(0.14, 2.85, 0.14), Vector3(-width * 0.5, 1.42, az), mat_iron, "TrussColL_%d" % ai)
			_add_box(cat, Vector3(0.14, 2.85, 0.14), Vector3(width * 0.5, 1.42, az), mat_iron, "TrussColR_%d" % ai)
			_add_box(cat, Vector3(width + 0.24, 0.18, 0.18), Vector3(0.0, 2.82, az), mat_iron, "TrussBeam_%d" % ai)
		# Mid-span suspended warm lantern beacon
		_add_sphere(cat, 0.20, Vector3(0.0, 2.48, 0.0), mat_lantern, "MidSpanLantern", 10)
		_add_cyl(cat, 0.05, 0.24, 0.18, Vector3(0.0, 2.66, 0.0), mat_brass, "LanternCap", Vector3.ZERO, 8)
		if lights_root != null:
			_add_omni_light(lights_root, mid + Vector3(0.0, 2.4, 0.0), Color("ffbe62"), 2.5, 18.0, "%s_MidLight" % node_name)

	return cat


static func _build_rooftop_lantern_post(
	parent: Node3D,
	lights_root: Node3D,
	world_origin: Vector3,
	local_pos: Vector3,
	node_name: String,
	mat_iron: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	mat_lantern: StandardMaterial3D,
	add_light: bool
) -> void:
	_add_cyl(parent, 0.05, 0.07, 1.95, local_pos + Vector3(0.0, 0.975, 0.0), mat_iron, "%s_Post" % node_name, Vector3.ZERO, 8)
	_add_box(parent, Vector3(0.06, 0.06, 0.52), local_pos + Vector3(0.0, 1.88, 0.24), mat_iron, "%s_Arm" % node_name)
	_add_sphere(parent, 0.16, local_pos + Vector3(0.0, 1.66, 0.44), mat_lantern, "%s_Globe" % node_name, 10)
	_add_cyl(parent, 0.04, 0.20, 0.16, local_pos + Vector3(0.0, 1.82, 0.44), mat_brass, "%s_Hood" % node_name, Vector3.ZERO, 8)
	if add_light and lights_root != null:
		_add_omni_light(
			lights_root,
			world_origin + Vector3(0.0, 2.6, 0.0),
			Color("ffbc5e"),
			2.3,
			16.0,
			"%s_Light" % node_name
		)


static func _build_rooftop_water_tower(
	parent: Node3D,
	base_pos: Vector3,
	node_name: String,
	mat_walnut: StandardMaterial3D,
	mat_iron: StandardMaterial3D,
	mat_zinc: StandardMaterial3D
) -> Node3D:
	var wt := Node3D.new()
	wt.name = node_name
	wt.position = base_pos
	parent.add_child(wt)

	# 4 braced wrought-iron trestle legs (2.8m tall — player can crouch/weave beneath or use as cover)
	var leg_offset: float = 1.15
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_solid_box(wt, Vector3(0.22, 2.8, 0.22), Vector3(sx * leg_offset, 1.4, sz * leg_offset), mat_iron, "TrestleLeg")
	# Platform deck under barrel
	_add_solid_box(wt, Vector3(3.1, 0.22, 3.1), Vector3(0.0, 2.85, 0.0), mat_iron, "TankPlatform")
	# Wooden-stave cylindrical water tank + 3 wrought-iron tension hoops + conical zinc cap
	_add_cyl(wt, 1.45, 1.48, 3.1, Vector3(0.0, 4.5, 0.0), mat_walnut, "WoodenTank", Vector3.ZERO, 16)
	_add_collider(wt, Vector3(2.9, 3.2, 2.9), Vector3(0.0, 4.5, 0.0), "TankCol")
	for hy: float in [3.55, 4.45, 5.35]:
		_add_cyl(wt, 1.52, 1.52, 0.12, Vector3(0.0, hy, 0.0), mat_iron, "IronHoop", Vector3.ZERO, 16)
	_add_cyl(wt, 0.08, 1.72, 1.35, Vector3(0.0, 6.72, 0.0), mat_zinc, "ConicalRoof", Vector3.ZERO, 16)

	return wt
