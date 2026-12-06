extends RefCounted
class_name CitadelV2InteriorRotunda
## Citadel V2 — Zone 3 (`zone_rotunda_interior`) Standalone Interior Megastructure.
## Independent 1900 Belle Epoque Gare d'Orsay Grand Dome Rotunda Atrium (Ø28m, 18m clear height)
## with 4-tier vertical circulation, 14m Foucault pendulum, Ø4.2m double-faced glowing golden clock,
## Y = 11.5m cross-atrium wrought-iron maintenance catwalk with a 1.9m broken jump gap,
## octagonal wrought-iron elevator shaft (-4.5m..+13.5m), and West 2-tier terraced banquet hall
## (Y = 2.0m & Y = 4.5m).
## Uses exclusively AcademyFurnitureCatalog and CitadelDetailKit. ZERO Label3D nodes.

const DetailKit := preload("res://levels/opening_15m_citadel/CitadelDetailKit.gd")
const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const ROTUNDA_OUTER_R: float = 14.0      # Ø28m outer octagonal envelope
const ROTUNDA_INNER_R: float = 10.2      # Ø20.4m central soaring void
const COLUMN_RING_R: float = 10.45       # 8 giant cast-iron piers supporting dome drum
const DOME_SPRING_Y: float = 13.5        # Octagonal dome springline (F4 promenade)
const DOME_APEX_Y: float = 18.0          # 18m clear height to skylight oculus
const DOME_OCULUS_R: float = 2.4

const PENDULUM_OCULUS_Y: float = 15.35   # 14.0m Foucault pendulum rod length
const CLOCK_DIAMETER: float = 4.2        # Ø4.2m double-faced Gare d'Orsay golden clock

const LIFT_CENTER_XZ := Vector2(11.15, 0.0)
const LIFT_Y_MIN: float = -4.5
const LIFT_Y_MAX: float = 13.5

const CATWALK_Y: float = 11.5
const CATWALK_Z: float = 2.6
const CATWALK_WIDTH: float = 1.50
const CATWALK_GAP_LEN: float = 1.90

const BANQUET_L1_Y: float = 2.0
const BANQUET_L2_Y: float = 4.5

static var _custom_mat_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Public Entry Point
# ---------------------------------------------------------------------------

static func build_rotunda_interior(parent: Node3D, lights_root: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "zone_rotunda_interior"
	if parent != null:
		parent.add_child(root)

	var rotunda_lights := Node3D.new()
	rotunda_lights.name = "ZoneRotundaInteriorLights"
	if lights_root != null:
		lights_root.add_child(rotunda_lights)
	else:
		root.add_child(rotunda_lights)

	# 1) Ground floor (Y = 0.0m), octagonal outer walls (0..13.5m), B1 lift pit
	_build_ground_floor_and_shell(root, rotunda_lights)

	# 2) 8 giant cast-iron columns with brass capitals & 18m champagne-amber Orsay dome
	_build_giant_columns_and_orsay_dome(root, rotunda_lights)

	# 3) 14m giant Foucault pendulum + Ø4.2m double-faced glowing Orsay golden clock
	var pendulum_pivot: Node3D = _build_pendulum_and_orsay_clock(root, rotunda_lights)

	# 4) Three-tier wrought-iron wraparound galleries (Y = 4.5 / 9.0 / 13.5m),
	#    symmetrical twin-flight imperial staircases & -4.5..+13.5m octagonal lift shaft
	_build_galleries_and_vertical_circulation(root, rotunda_lights)

	# 5) Y = 11.5m cross-atrium wrought-iron maintenance catwalk with 1.9m jump gap
	_build_high_catwalk_with_jump_gap(root, rotunda_lights)

	# 6) West 2-tier terraced 1900 banquet hall (Y = 2.0m & Y = 4.5m)
	_build_west_tiered_banquet_hall(root, rotunda_lights)

	return {
		"root": root,
		"pendulum_pivot": pendulum_pivot,
	}


# ---------------------------------------------------------------------------
# 1. Ground Floor (Ø28m Octagon), Perimeter Walls & B1 Lift Pit
# ---------------------------------------------------------------------------

static func _build_ground_floor_and_shell(root: Node3D, lights_parent: Node3D) -> void:
	var shell := Node3D.new()
	shell.name = "RotundaGroundAndShell"
	root.add_child(shell)

	var mat_slate: StandardMaterial3D = FurnitureCatalog.material("slate_honed")
	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_cream: StandardMaterial3D = FurnitureCatalog.material("linen_cream")

	var outer_apothem: float = ROTUNDA_OUTER_R * cos(PI / 8.0)  # ~12.934m
	var inner_apothem: float = ROTUNDA_INNER_R * cos(PI / 8.0)  # ~9.424m
	var floor_thick: float = 0.30

	# Central octagonal marble/slate grand floor (solid Layer-1 walkable floor up to inner ring)
	_add_solid_box(shell, "AtriumCenterFloorCore", Vector3(0.0, -floor_thick * 0.5, 0.0), Vector3(inner_apothem * 2.05, floor_thick, inner_apothem * 2.05), mat_slate)
	_add_cyl(shell, ROTUNDA_INNER_R + 0.35, 0.04, Vector3(0.0, 0.01, 0.0), mat_oak, "AtriumParquetRing", Vector3.ZERO, 8)
	_add_cyl(shell, ROTUNDA_INNER_R - 1.45, 0.048, Vector3(0.0, 0.014, 0.0), mat_slate, "AtriumMarbleField", Vector3.ZERO, 32)
	_add_torus(shell, ROTUNDA_INNER_R - 1.52, ROTUNDA_INNER_R - 1.38, Vector3(0.0, 0.036, 0.0), mat_brass, "AtriumFloorBrassRing")

	# 8 radial brass inlay spokes across the grand atrium floor
	for i: int in range(8):
		var ang: float = float(i) * (TAU / 8.0)
		_add_box(
			shell,
			Vector3(ROTUNDA_INNER_R - 3.6, 0.025, 0.12),
			Vector3(cos(ang) * 6.4, 0.022, sin(ang) * 6.4),
			mat_brass,
			"FloorBrassSpoke_%d" % i,
			Vector3(0.0, -ang, 0.0)
		)

	# Perimeter ground floor ring segments (8 octagonal bays, leaving East lift shaft well open)
	for i: int in range(8):
		var a0: float = float(i) * (TAU / 8.0) + (PI / 8.0)
		var a1: float = a0 + (TAU / 8.0)
		var face_ang: float = (a0 + a1) * 0.5
		var nx: float = cos(face_ang)
		var nz: float = sin(face_ang)
		var mid_r: float = (inner_apothem + outer_apothem) * 0.5
		var bay_depth: float = outer_apothem - inner_apothem + 0.45
		var bay_width: float = 2.0 * outer_apothem * tan(PI / 8.0) + 0.6

		# East bay (i == 7, face_ang == 0 -> +X) splits N/S around elevator pit at (11.15, 0.0)
		if i == 7:
			for sz_sign: float in [-1.0, 1.0]:
				var sub_z: float = sz_sign * 3.55
				_add_solid_box(
					shell,
					"GroundFloorEastSplit_%d" % int(sz_sign),
					Vector3(mid_r, -floor_thick * 0.5, sub_z),
					Vector3(bay_depth, floor_thick, 3.6),
					mat_oak
				)
			# Brass rim framing the open lift shaft pit at F1
			_add_torus(shell, 1.72, 1.92, Vector3(LIFT_CENTER_XZ.x, 0.03, LIFT_CENTER_XZ.y), mat_brass, "LiftPitBrassRimF1")
		else:
			var seg_center := Vector3(nx * mid_r, -floor_thick * 0.5, nz * mid_r)
			_add_solid_box_rot(
				shell,
				"GroundFloorBay_%d" % i,
				seg_center,
				Vector3(bay_width, floor_thick, bay_depth),
				Vector3(0.0, -face_ang + PI * 0.5, 0.0),
				mat_oak
			)

	# B1 Elevator Shaft Pit Enclosure (Y = -4.5m..0.0m) so looking down the shaft reveals B1
	var pit_h: float = 4.5
	var pit_r: float = 2.35
	_add_solid_box(shell, "LiftPitFloorB1", Vector3(LIFT_CENTER_XZ.x, LIFT_Y_MIN - 0.15, LIFT_CENTER_XZ.y), Vector3(5.2, 0.30, 5.2), mat_slate)
	for pi: int in range(8):
		var pa: float = float(pi) * (TAU / 8.0)
		var ppos := Vector3(LIFT_CENTER_XZ.x + cos(pa) * pit_r, LIFT_Y_MIN + pit_h * 0.5, LIFT_CENTER_XZ.y + sin(pa) * pit_r)
		_add_solid_box_rot(shell, "LiftPitWall_%d" % pi, ppos, Vector3(2.05, pit_h, 0.24), Vector3(0.0, -pa + PI * 0.5, 0.0), mat_iron)
	var b1_light := OmniLight3D.new()
	b1_light.name = "LiftPitB1Light"
	b1_light.position = Vector3(LIFT_CENTER_XZ.x, LIFT_Y_MIN + 2.2, LIFT_CENTER_XZ.y)
	b1_light.light_color = Color("ffb35c")
	b1_light.light_energy = 1.8
	b1_light.omni_range = 8.0
	lights_parent.add_child(b1_light)

	# Outer Octagonal Perimeter Walls (Y = 0.0m..13.5m across 3 tiers)
	# Face i == 3 (West, -X) is kept OPEN into the West Tiered Banquet Hall!
	var tier_ys: Array[float] = [0.0, 4.5, 9.0, 13.5]
	for i: int in range(8):
		if i == 3:
			# West face: monumental walnut & brass arch lintel at Y = 10.6..13.5m framing the banquet hall opening
			var w_a0: float = float(i) * (TAU / 8.0) + (PI / 8.0)
			var w_a1: float = w_a0 + (TAU / 8.0)
			var p_start := Vector3(cos(w_a0) * ROTUNDA_OUTER_R, 0.0, sin(w_a0) * ROTUNDA_OUTER_R)
			var p_end := Vector3(cos(w_a1) * ROTUNDA_OUTER_R, 0.0, sin(w_a1) * ROTUNDA_OUTER_R)
			DetailKit.build_detailed_wall(shell, p_start, p_end, 10.6, DOME_SPRING_Y, "solid", "warm")
			continue

		var a0: float = float(i) * (TAU / 8.0) + (PI / 8.0)
		var a1: float = a0 + (TAU / 8.0)
		var p0 := Vector3(cos(a0) * ROTUNDA_OUTER_R, 0.0, sin(a0) * ROTUNDA_OUTER_R)
		var p1 := Vector3(cos(a1) * ROTUNDA_OUTER_R, 0.0, sin(a1) * ROTUNDA_OUTER_R)

		for ti: int in range(3):
			var y_bot: float = tier_ys[ti]
			var y_top: float = tier_ys[ti + 1]
			var kind: String = "solid"
			if ti == 0 and (i == 1 or i == 5):
				kind = "archway"  # Grand North & South entry portals
			elif ti >= 1:
				kind = "window"   # Tall Belle Epoque gallery windows on F2 & F3
			DetailKit.build_detailed_wall(shell, p0, p1, y_bot, y_top, kind, "warm")

		# Corner walnut & brass monumental wall pilaster at outer vertices
		var corner_pos := Vector3(cos(a0) * (ROTUNDA_OUTER_R - 0.15), DOME_SPRING_Y * 0.5, sin(a0) * (ROTUNDA_OUTER_R - 0.15))
		_add_box(shell, Vector3(0.55, DOME_SPRING_Y, 0.55), corner_pos, mat_walnut, "OuterWallCornerPier_%d" % i, Vector3(0.0, -a0, 0.0))
		_add_box(shell, Vector3(0.64, 0.22, 0.64), Vector3(corner_pos.x, DOME_SPRING_Y - 0.18, corner_pos.z), mat_brass, "OuterWallCornerCap_%d" % i, Vector3(0.0, -a0, 0.0))

	# Subtle warm plaster frieze band under the dome eave
	_add_torus(shell, ROTUNDA_OUTER_R - 0.35, ROTUNDA_OUTER_R + 0.05, Vector3(0.0, DOME_SPRING_Y - 0.12, 0.0), mat_cream, "OuterFriezeRing")


# ---------------------------------------------------------------------------
# 2. 8 Giant Cast-Iron Columns & 18m Champagne-Amber Orsay Dome
# ---------------------------------------------------------------------------

static func _build_giant_columns_and_orsay_dome(root: Node3D, lights_parent: Node3D) -> void:
	var dome := Node3D.new()
	dome.name = "OrsayOctagonalDome_18m"
	root.add_child(dome)

	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_slate: StandardMaterial3D = FurnitureCatalog.material("slate_honed")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_champagne_glass: StandardMaterial3D = _mat_champagne_skylight()

	# 8 Giant Cast-Iron Columns (Y = 0.0m..13.5m) with ornate brass capitals
	for i: int in range(8):
		var ang: float = float(i) * (TAU / 8.0) + (PI / 8.0)
		var cx: float = cos(ang) * COLUMN_RING_R
		var cz: float = sin(ang) * COLUMN_RING_R
		_build_giant_rotunda_column(dome, Vector3(cx, 0.0, cz), DOME_SPRING_Y, ang, i, mat_slate, mat_iron, mat_brass)

		# Monumental cast-iron radial tie-beam connecting each column capital to the outer octagonal wall
		var p_in := Vector3(cos(ang) * COLUMN_RING_R, DOME_SPRING_Y - 0.28, sin(ang) * COLUMN_RING_R)
		var p_out := Vector3(cos(ang) * ROTUNDA_OUTER_R, DOME_SPRING_Y - 0.28, sin(ang) * ROTUNDA_OUTER_R)
		_add_strut_between(dome, p_in, p_out, 0.34, 0.42, mat_iron, "GalleryRoofTieBeam_%d" % i)
		_add_strut_between(dome, p_in + Vector3(0.0, -0.22, 0.0), p_out + Vector3(0.0, -0.22, 0.0), 0.14, 0.08, mat_brass, "GalleryRoofTieBrass_%d" % i)

	# Octagonal Drum Cornice Ring at Y = 13.5m (springline)
	_add_torus(dome, COLUMN_RING_R - 0.22, COLUMN_RING_R + 0.30, Vector3(0.0, DOME_SPRING_Y, 0.0), mat_iron, "DomeDrumMainRing")
	_add_torus(dome, COLUMN_RING_R - 0.12, COLUMN_RING_R + 0.18, Vector3(0.0, DOME_SPRING_Y - 0.26, 0.0), mat_brass, "DomeDrumBrassMolding")

	# Outer gallery ring ceiling (closing Y = 13.5m..14.0m between COLUMN_RING_R and ROTUNDA_OUTER_R)
	var outer_ap: float = ROTUNDA_OUTER_R * cos(PI / 8.0)
	var col_ap: float = COLUMN_RING_R * cos(PI / 8.0)
	var soffit_r: float = (outer_ap + col_ap) * 0.5
	var soffit_d: float = outer_ap - col_ap + 0.65
	var soffit_w: float = 2.0 * outer_ap * tan(PI / 8.0) + 0.7
	for i: int in range(8):
		var a0: float = float(i) * (TAU / 8.0) + (PI / 8.0)
		var face_ang: float = a0 + (PI / 8.0)
		var spos := Vector3(cos(face_ang) * soffit_r, DOME_SPRING_Y + 0.22, sin(face_ang) * soffit_r)
		_add_box(dome, Vector3(soffit_w, 0.32, soffit_d), spos, mat_walnut, "GalleryCeilingRing_%d" % i, Vector3(0.0, -face_ang + PI * 0.5, 0.0))
		# Decorative drum arch spandrel beam between adjacent columns
		var cpos := Vector3(cos(face_ang) * col_ap, DOME_SPRING_Y - 0.32, sin(face_ang) * col_ap)
		var chord: float = 2.0 * COLUMN_RING_R * sin(PI / 8.0)
		_add_box(dome, Vector3(chord, 0.42, 0.36), cpos, mat_iron, "DrumSpandrelBeam_%d" % i, Vector3(0.0, -face_ang + PI * 0.5, 0.0))
		_add_box(dome, Vector3(chord - 0.2, 0.08, 0.42), cpos + Vector3(0.0, -0.22, 0.0), mat_brass, "DrumSpandrelBrass_%d" % i, Vector3(0.0, -face_ang + PI * 0.5, 0.0))

	# Curved Radial Cast-Iron Dome Ribs (4 segments per rib from Y = 13.5m to Y = 18.0m)
	# Parametric elliptical vault profile: r(t) = lerp(COLUMN_RING_R, DOME_OCULUS_R, 1 - cos(t * PI/2)),
	# y(t) = DOME_SPRING_Y + (DOME_APEX_Y - DOME_SPRING_Y) * sin(t * PI/2)
	var rib_steps: int = 4
	var dome_h: float = DOME_APEX_Y - DOME_SPRING_Y  # 4.5m vault rise
	var profile_r: Array[float] = []
	var profile_y: Array[float] = []
	for s: int in range(rib_steps + 1):
		var t: float = float(s) / float(rib_steps)
		var theta: float = t * (PI * 0.5)
		var r_val: float = lerpf(DOME_OCULUS_R, COLUMN_RING_R, cos(theta))
		var y_val: float = DOME_SPRING_Y + dome_h * sin(theta)
		profile_r.append(r_val)
		profile_y.append(y_val)

	# Concentric cast-iron purlin rings at intermediate vault heights
	for s: int in range(1, rib_steps):
		var pr: float = profile_r[s]
		var py: float = profile_y[s]
		_add_torus(dome, pr - 0.14, pr + 0.16, Vector3(0.0, py, 0.0), mat_iron, "DomePurlinRing_%d" % s)
		_add_torus(dome, pr - 0.08, pr + 0.09, Vector3(0.0, py - 0.14, 0.0), mat_brass, "DomePurlinBrass_%d" % s)

	# Crown Oculus Ring at Y = 18.0m + Champagne-Amber Glazed Oculus Cap
	_add_torus(dome, DOME_OCULUS_R - 0.22, DOME_OCULUS_R + 0.24, Vector3(0.0, DOME_APEX_Y, 0.0), mat_iron, "DomeOculusIronRing")
	_add_torus(dome, DOME_OCULUS_R - 0.16, DOME_OCULUS_R + 0.12, Vector3(0.0, DOME_APEX_Y - 0.18, 0.0), mat_brass, "DomeOculusBrassRing")
	_add_cyl(dome, DOME_OCULUS_R + 0.05, 0.08, Vector3(0.0, DOME_APEX_Y + 0.16, 0.0), mat_champagne_glass, "DomeOculusSkylightCap", Vector3.ZERO, 24)
	# Radial brass lantern spokes inside the oculus
	for oi: int in range(8):
		var oa: float = float(oi) * (TAU / 8.0)
		_add_box(dome, Vector3(DOME_OCULUS_R * 2.0, 0.10, 0.09), Vector3(0.0, DOME_APEX_Y + 0.04, 0.0), mat_brass, "OculusCrownSpoke_%d" % oi, Vector3(0.0, oa, 0.0))

	# 8 Primary Radial Ribs + 8 Secondary Mullion Ribs + 32 Warm Champagne-Amber Skylight Glass Panels
	for i: int in range(8):
		var ang: float = float(i) * (TAU / 8.0) + (PI / 8.0)
		var next_ang: float = ang + (TAU / 8.0)
		var mid_ang: float = (ang + next_ang) * 0.5

		for s: int in range(rib_steps):
			var r0: float = profile_r[s]
			var y0: float = profile_y[s]
			var r1: float = profile_r[s + 1]
			var y1: float = profile_y[s + 1]

			# Primary heavy cast-iron dome rib + gilded brass underside fillet
			var p0 := Vector3(cos(ang) * r0, y0, sin(ang) * r0)
			var p1 := Vector3(cos(ang) * r1, y1, sin(ang) * r1)
			_add_strut_between(dome, p0, p1, 0.28, 0.38, mat_iron, "DomePrimaryRib_%d_%d" % [i, s])
			_add_strut_between(dome, p0 + Vector3(0.0, -0.18, 0.0), p1 + Vector3(0.0, -0.16, 0.0), 0.10, 0.08, mat_brass, "DomePrimaryRibBrass_%d_%d" % [i, s])

			# Secondary bisecting mullion rib
			var m0 := Vector3(cos(mid_ang) * r0, y0, sin(mid_ang) * r0)
			var m1 := Vector3(cos(mid_ang) * r1, y1, sin(mid_ang) * r1)
			_add_strut_between(dome, m0, m1, 0.12, 0.18, mat_iron, "DomeSecondaryRib_%d_%d" % [i, s])

			# Warm champagne-amber skylight glass panel spanning this octagonal vault bay segment
			var r_mid: float = (r0 + r1) * 0.5 * cos(PI / 8.0)
			var y_mid: float = (y0 + y1) * 0.5 + 0.08
			var seg_len: float = Vector2(r0 - r1, y1 - y0).length() + 0.14
			var seg_pitch: float = atan2(y1 - y0, r0 - r1)
			var bay_w: float = 2.0 * ((r0 + r1) * 0.5) * sin(PI / 8.0) + 0.16
			var glass_pos := Vector3(cos(mid_ang) * r_mid, y_mid, sin(mid_ang) * r_mid)
			# Orient box so local Z tilts radially inward/upward along the vault curve
			var radial_in := Vector3(-cos(mid_ang), 0.0, -sin(mid_ang))
			var tangent := Vector3(-sin(mid_ang), 0.0, cos(mid_ang))
			var slope_dir: Vector3 = (radial_in * cos(seg_pitch) + Vector3.UP * sin(seg_pitch)).normalized()
			var panel_normal: Vector3 = tangent.cross(slope_dir).normalized()
			var basis := Basis(tangent, panel_normal, slope_dir)
			var glass_mi := MeshInstance3D.new()
			glass_mi.name = "ChampagneSkylightPane_%d_%d" % [i, s]
			var bm := BoxMesh.new()
			bm.size = Vector3(bay_w, 0.06, seg_len)
			glass_mi.mesh = bm
			glass_mi.material_override = mat_champagne_glass
			glass_mi.transform = Transform3D(basis, glass_pos)
			dome.add_child(glass_mi)

	# Warm champagne-amber dome zenith daylight pools in lights_parent
	var zenith_light := OmniLight3D.new()
	zenith_light.name = "DomeChampagneZenithLight"
	zenith_light.position = Vector3(0.0, DOME_APEX_Y - 1.2, 0.0)
	zenith_light.light_color = Color("f2d29b")
	zenith_light.light_energy = 4.2
	zenith_light.omni_range = 28.0
	zenith_light.omni_attenuation = 1.15
	lights_parent.add_child(zenith_light)

	for li: int in range(4):
		var la: float = float(li) * (PI * 0.5) + (PI * 0.25)
		var dl := OmniLight3D.new()
		dl.name = "DomeVaultGlow_%d" % li
		dl.position = Vector3(cos(la) * 6.8, 15.0, sin(la) * 6.8)
		dl.light_color = Color("e5c58e")
		dl.light_energy = 2.4
		dl.omni_range = 18.0
		dl.omni_attenuation = 1.3
		lights_parent.add_child(dl)


static func _build_giant_rotunda_column(
	parent: Node3D,
	base_pos: Vector3,
	height: float,
	radial_ang: float,
	idx: int,
	mat_slate: StandardMaterial3D,
	mat_iron: StandardMaterial3D,
	mat_brass: StandardMaterial3D
) -> void:
	var col := Node3D.new()
	col.name = "GiantCastIronColumn_%d" % idx
	col.position = base_pos
	col.rotation.y = -radial_ang
	parent.add_child(col)

	# Monumental stepped honed-slate plinth & octagonal cast-iron pedestal
	_add_box(col, Vector3(1.12, 0.48, 1.12), Vector3(0.0, 0.24, 0.0), mat_slate, "PlinthLower")
	_add_box(col, Vector3(0.92, 0.52, 0.92), Vector3(0.0, 0.74, 0.0), mat_slate, "PlinthUpper")
	_add_cyl(col, 0.44, 0.65, Vector3(0.0, 1.32, 0.0), mat_iron, "PedestalBase", Vector3.ZERO, 8)
	_add_torus(col, 0.36, 0.48, Vector3(0.0, 1.66, 0.0), mat_brass, "BaseBrassTorus")

	# Tall 13.5m fluted/octagonal cast-iron shaft
	var shaft_bot: float = 1.66
	var shaft_top: float = height - 0.85
	var shaft_h: float = maxf(2.0, shaft_top - shaft_bot)
	_add_cyl(col, 0.34, shaft_h, Vector3(0.0, shaft_bot + shaft_h * 0.5, 0.0), mat_iron, "GiantIronShaft", Vector3.ZERO, 12)

	# Gilded brass astragal collar bands aligned with F2 (4.5m) & F3 (9.0m) gallery decks
	for ring_y: float in [4.5, 9.0]:
		_add_torus(col, 0.33, 0.45, Vector3(0.0, ring_y, 0.0), mat_brass, "GalleryCollar_%d" % int(ring_y))
		_add_cyl(col, 0.41, 0.24, Vector3(0.0, ring_y, 0.0), mat_iron, "GalleryCollarSleeve_%d" % int(ring_y), Vector3.ZERO, 12)

	# Ornate Gilded Brass Belle Epoque Capital (Y = 12.65m..13.5m)
	_add_torus(col, 0.34, 0.48, Vector3(0.0, shaft_top, 0.0), mat_brass, "CapitalNeckRing")
	var bell := MeshInstance3D.new()
	bell.name = "BrassCapitalBell"
	var bell_mesh := CylinderMesh.new()
	bell_mesh.top_radius = 0.56
	bell_mesh.bottom_radius = 0.36
	bell_mesh.height = 0.54
	bell_mesh.radial_segments = 12
	bell.mesh = bell_mesh
	bell.material_override = mat_brass
	bell.position = Vector3(0.0, shaft_top + 0.28, 0.0)
	col.add_child(bell)
	_add_box(col, Vector3(1.16, 0.22, 1.16), Vector3(0.0, height - 0.16, 0.0), mat_iron, "CapitalAbacus")
	_add_box(col, Vector3(1.22, 0.07, 1.22), Vector3(0.0, height - 0.29, 0.0), mat_brass, "CapitalAbacusTrim")

	# 4 cast-iron scroll corbel brackets flaring from capital to support drum & dome ribs
	for di: int in range(4):
		var da: float = float(di) * (PI * 0.5)
		var dir := Vector3(cos(da), 0.0, sin(da))
		_add_box(col, Vector3(1.25, 0.14, 0.12), dir * 0.68 + Vector3(0.0, height - 0.82, 0.0), mat_iron, "CapitalCorbel_%d" % di, Vector3(0.0, -da, 0.64))
		_add_torus(col, 0.16, 0.22, dir * 0.56 + Vector3(0.0, height - 0.60, 0.0), mat_brass, "CapitalVolute_%d" % di, Vector3(PI * 0.5, -da, 0.0))

	# Solid Layer-1 collider for giant column
	_add_collider(col, Vector3(0.95, height, 0.95), Vector3(0.0, height * 0.5, 0.0), "GiantColumnCol")


# ---------------------------------------------------------------------------
# 3. 14m Giant Foucault Pendulum & Ø4.2m Double-Faced Glowing Orsay Clock
# ---------------------------------------------------------------------------

static func _build_pendulum_and_orsay_clock(root: Node3D, lights_parent: Node3D) -> Node3D:
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_oxblood: StandardMaterial3D = FurnitureCatalog.material("leather_oxblood")

	# 1) 14m Giant Foucault Pendulum (pivot at Y = 15.17m, bob clearance 1.15m -> 14.02m rod)
	var pend: Dictionary = DetailKit.build_foucault_pendulum_grand(root, Vector2.ZERO, 0.0, PENDULUM_OCULUS_Y)
	var pendulum_pivot: Node3D = pend.get("pivot", null) as Node3D

	# Ornate wrought-iron & brass suspension crown anchoring pendulum oculus (15.35m) to 18.0m dome oculus
	var crown := Node3D.new()
	crown.name = "PendulumOculusSuspensionCrown"
	root.add_child(crown)
	for ci: int in range(8):
		var ca: float = float(ci) * (TAU / 8.0)
		var p_bot := Vector3(cos(ca) * 1.55, PENDULUM_OCULUS_Y, sin(ca) * 1.55)
		var p_top := Vector3(cos(ca) * DOME_OCULUS_R, DOME_APEX_Y - 0.08, sin(ca) * DOME_OCULUS_R)
		_add_strut_between(crown, p_bot, p_top, 0.09, 0.09, mat_iron, "SuspensionStrut_%d" % ci)
		_add_sphere(crown, 0.09, p_bot + Vector3(0.0, -0.05, 0.0), mat_brass, "SuspensionNode_%d" % ci, 10)
	_add_cyl(crown, 0.09, DOME_APEX_Y - PENDULUM_OCULUS_Y, Vector3(0.0, (DOME_APEX_Y + PENDULUM_OCULUS_Y) * 0.5, 0.0), mat_brass, "CentralAnchorShaft", Vector3.ZERO, 12)

	# Ceremonial perimeter brass stanchions & oxblood cordon rails framing the marble compass (r = 3.55m)
	var cordon := Node3D.new()
	cordon.name = "CompassStanchionRing"
	root.add_child(cordon)
	var cordon_r: float = 3.55
	for si: int in range(8):
		var a0: float = float(si) * (TAU / 8.0) + (PI / 8.0)
		var a1: float = a0 + (TAU / 8.0)
		var p0 := Vector3(cos(a0) * cordon_r, 0.0, sin(a0) * cordon_r)
		var p1 := Vector3(cos(a1) * cordon_r, 0.0, sin(a1) * cordon_r)
		_add_cyl(cordon, 0.11, 0.08, p0 + Vector3(0.0, 0.04, 0.0), mat_brass, "StanchionBase_%d" % si, Vector3.ZERO, 12)
		_add_cyl(cordon, 0.032, 0.92, p0 + Vector3(0.0, 0.48, 0.0), mat_brass, "StanchionPost_%d" % si, Vector3.ZERO, 10)
		_add_sphere(cordon, 0.06, p0 + Vector3(0.0, 0.98, 0.0), mat_brass, "StanchionFinial_%d" % si, 10)
		# Leave East & West cardinal gaps open for walking close, connect other spans with oxblood rope bar
		if si != 3 and si != 7:
			_add_strut_between(cordon, p0 + Vector3(0.0, 0.78, 0.0), p1 + Vector3(0.0, 0.78, 0.0), 0.045, 0.045, mat_oxblood, "VelvetCordon_%d" % si)

	# 2) High-Suspended Double-Faced Glowing Gare d'Orsay Golden Station Clock (Ø4.2m)
	# Hung at Z = -7.6m, Y = 9.4m (top 11.5m, bottom 7.3m), facing both North and South across the atrium
	var clock_pos := Vector3(0.0, 9.4, -7.6)
	_build_orsay_golden_clock_42m(root, lights_parent, clock_pos, mat_brass, mat_walnut, mat_iron)

	return pendulum_pivot


static func _build_orsay_golden_clock_42m(
	parent: Node3D,
	lights_parent: Node3D,
	pos: Vector3,
	mat_brass: StandardMaterial3D,
	mat_walnut: StandardMaterial3D,
	mat_iron: StandardMaterial3D
) -> Node3D:
	var clk := Node3D.new()
	clk.name = "GareDOrsayGoldenClock_42m"
	clk.position = pos
	parent.add_child(clk)

	var outer_r: float = CLOCK_DIAMETER * 0.5  # 2.10m -> Ø4.2m
	var inner_r: float = outer_r - 0.28        # 1.82m

	# Heavy gilded brass outer bezel, decorative stepped molding & dual chapter rings
	_add_torus(clk, inner_r, outer_r, Vector3.ZERO, mat_brass, "ClockOuterBezel", Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(clk, outer_r - 0.06, outer_r + 0.08, Vector3.ZERO, mat_iron, "ClockOuterIronRim", Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(clk, inner_r - 0.36, inner_r - 0.28, Vector3(0.0, 0.0, 0.13), mat_brass, "ChapterRingFront", Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(clk, inner_r - 0.36, inner_r - 0.28, Vector3(0.0, 0.0, -0.13), mat_brass, "ChapterRingBack", Vector3(PI * 0.5, 0.0, 0.0))

	# Ornate Belle Epoque gilded crown crest & bottom finial
	_add_torus(clk, 0.26, 0.38, Vector3(0.0, outer_r + 0.24, 0.0), mat_brass, "ClockCrownMedallion", Vector3(PI * 0.5, 0.0, 0.0))
	_add_sphere(clk, 0.18, Vector3(0.0, outer_r + 0.64, 0.0), mat_brass, "ClockCrownFinial", 14)
	_add_sphere(clk, 0.16, Vector3(0.0, -(outer_r + 0.20), 0.0), mat_brass, "ClockBottomFinial", 14)

	# Double-sided luminous warm champagne-gold dial face
	var face_mat: StandardMaterial3D = _mat_emissive("orsay_clock_42_face", Color("f6e7c1"), Color("ffd07d"), 1.65)
	_add_cyl(clk, inner_r + 0.04, 0.22, Vector3.ZERO, face_mat, "ClockLuminousDial", Vector3(PI * 0.5, 0.0, 0.0), 36)

	# Double-sided 12-hour radial ticks, quarter bosses, center hub & 10:10 ornate hands
	for side_z: float in [-1.0, 1.0]:
		var fz: float = side_z * 0.13
		_add_cyl(clk, 0.16, 0.08, Vector3(0.0, 0.0, fz + side_z * 0.03), mat_brass, "CenterBoss_%d" % int(side_z), Vector3(PI * 0.5, 0.0, 0.0), 16)
		for i: int in range(12):
			var ang: float = float(i) * (TAU / 12.0)
			var is_quarter: bool = (i % 3) == 0
			var tick_h: float = 0.40 if is_quarter else 0.26
			var tick_w: float = 0.11 if is_quarter else 0.065
			var rad: float = inner_r - 0.24
			_add_box(
				clk,
				Vector3(tick_w, tick_h, 0.045),
				Vector3(sin(ang) * rad, cos(ang) * rad, fz),
				mat_iron,
				"HourTick_%d_%d" % [int(side_z), i],
				Vector3(0.0, 0.0, -ang)
			)
			if is_quarter:
				_add_sphere(clk, 0.07, Vector3(sin(ang) * (outer_r + 0.02), cos(ang) * (outer_r + 0.02), fz), mat_brass, "QuarterBoss_%d_%d" % [int(side_z), i], 10)
		# Classical 10:10 watchmaker hands
		_add_box(clk, Vector3(0.12, 1.05, 0.045), Vector3(-0.38 * side_z, 0.25, fz + side_z * 0.035), mat_walnut, "HourHand_%d" % int(side_z), Vector3(0.0, 0.0, 0.95 * side_z))
		_add_box(clk, Vector3(0.085, 1.54, 0.045), Vector3(0.36 * side_z, 0.49, fz + side_z * 0.055), mat_iron, "MinuteHand_%d" % int(side_z), Vector3(0.0, 0.0, -0.58 * side_z))

	# Twin heavy wrought-iron suspension truss rods anchoring clock up to the Y = 13.5m dome drum
	var rod_h: float = maxf(1.2, (DOME_SPRING_Y - pos.y) - outer_r + 0.35)
	for sx: float in [-1.05, 1.05]:
		_add_box(clk, Vector3(0.14, rod_h, 0.14), Vector3(sx, outer_r + rod_h * 0.5 - 0.15, 0.0), mat_iron, "SuspensionRod_%d" % int(signf(sx)))
		_add_torus(clk, 0.14, 0.22, Vector3(sx, outer_r + 0.04, 0.0), mat_brass, "SuspensionClevis_%d" % int(signf(sx)), Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(clk, Vector3(2.8, 0.18, 0.22), Vector3(0.0, outer_r + rod_h - 0.22, 0.0), mat_iron, "SuspensionHeaderBeam")

	# Double-sided warm golden glow lights in lights_parent
	for side_z: float in [-1.55, 1.55]:
		var glow := OmniLight3D.new()
		glow.name = "OrsayClock42Glow_%d" % int(signf(side_z))
		glow.position = pos + Vector3(0.0, 0.0, side_z)
		glow.light_color = Color("ffd082")
		glow.light_energy = 3.2
		glow.omni_range = 19.0
		glow.omni_attenuation = 1.3
		lights_parent.add_child(glow)

	return clk


# ---------------------------------------------------------------------------
# 4. Three-Tier Wrought-Iron Galleries (Y = 4.5 / 9.0 / 13.5m),
#    Symmetrical Imperial Grand Staircases & Octagonal Elevator Shaft
# ---------------------------------------------------------------------------

static func _build_galleries_and_vertical_circulation(root: Node3D, lights_parent: Node3D) -> void:
	var galleries := Node3D.new()
	galleries.name = "ThreeTierGalleriesAndCirculation"
	root.add_child(galleries)

	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_carpet: StandardMaterial3D = FurnitureCatalog.material("leather_oxblood")

	var outer_ap: float = ROTUNDA_OUTER_R * cos(PI / 8.0)  # ~12.934m
	var inner_ap: float = ROTUNDA_INNER_R * cos(PI / 8.0)  # ~9.424m
	var mid_r: float = (outer_ap + inner_ap) * 0.5
	var deck_d: float = outer_ap - inner_ap + 0.35
	var deck_w: float = 2.0 * outer_ap * tan(PI / 8.0) + 0.45
	var deck_t: float = 0.24

	# Build three wraparound octagonal wrought-iron galleries at Y = 4.5m, 9.0m, 13.5m
	var gallery_levels: Array[float] = [4.5, 9.0, 13.5]
	for level_idx: int in range(gallery_levels.size()):
		var gy: float = gallery_levels[level_idx]
		var tier := Node3D.new()
		tier.name = "GalleryTier_Y%d" % int(round(gy * 10.0))
		galleries.add_child(tier)

		for i: int in range(8):
			var a0: float = float(i) * (TAU / 8.0) + (PI / 8.0)
			var a1: float = a0 + (TAU / 8.0)
			var face_ang: float = (a0 + a1) * 0.5
			var nx: float = cos(face_ang)
			var nz: float = sin(face_ang)

			# Inner void edge vertices for balustrade & fascia
			var v0 := Vector3(cos(a0) * ROTUNDA_INNER_R, 0.0, sin(a0) * ROTUNDA_INNER_R)
			var v1 := Vector3(cos(a1) * ROTUNDA_INNER_R, 0.0, sin(a1) * ROTUNDA_INNER_R)
			var chord: float = v0.distance_to(v1)

			# Walkable deck slab (split around East elevator shaft on face i == 7)
			if i == 7:
				for sz_sign: float in [-1.0, 1.0]:
					_add_solid_box(
						tier,
						"GalleryDeckEastSplit_%d" % int(sz_sign),
						Vector3(mid_r, gy - deck_t * 0.5, sz_sign * 3.55),
						Vector3(deck_d, deck_t, 3.6),
						mat_oak
					)
				# Walkway bridge on the inner (west) side of the elevator shaft so the ring stays continuous
				_add_solid_box(
					tier,
					"GalleryDeckEastFrontStrip",
					Vector3(inner_ap + 0.45, gy - deck_t * 0.5, 0.0),
					Vector3(1.10, deck_t, 3.6),
					mat_oak
				)
			elif i == 3 and level_idx == 0:
				# West face on F2 (Y = 4.5m): open directly onto West Upper Banquet Terrace; keep side aprons
				for sz_sign: float in [-1.0, 1.0]:
					_add_solid_box(
						tier,
						"GalleryDeckWestBanquetApron_%d" % int(sz_sign),
						Vector3(-mid_r, gy - deck_t * 0.5, sz_sign * 4.2),
						Vector3(deck_d, deck_t, 3.0),
						mat_oak
					)
			else:
				var seg_pos := Vector3(nx * mid_r, gy - deck_t * 0.5, nz * mid_r)
				_add_solid_box_rot(
					tier,
					"GalleryDeck_%d" % i,
					seg_pos,
					Vector3(deck_w, deck_t, deck_d),
					Vector3(0.0, -face_ang + PI * 0.5, 0.0),
					mat_oak
				)
				# Oxblood carpet runner along the gallery promenade
				_add_box(
					tier,
					Vector3(chord + 0.6, 0.025, 1.45),
					Vector3(nx * mid_r, gy + 0.012, nz * mid_r),
					mat_carpet,
					"GalleryCarpet_%d" % i,
					Vector3(0.0, -face_ang + PI * 0.5, 0.0)
				)

			# Underneath walnut fascia beam, brass soffit trim & cast-iron corbels
			var edge_mid := Vector3(nx * inner_ap, gy - 0.24, nz * inner_ap)
			_add_box(tier, Vector3(chord + 0.25, 0.30, 0.28), edge_mid, mat_walnut, "GalleryFascia_%d" % i, Vector3(0.0, -face_ang + PI * 0.5, 0.0))
			_add_box(tier, Vector3(chord + 0.20, 0.05, 0.32), edge_mid + Vector3(0.0, -0.16, 0.0), mat_brass, "GalleryFasciaBrass_%d" % i, Vector3(0.0, -face_ang + PI * 0.5, 0.0))

			# Inner void wrought-iron balustrade (leave clean opening on F2 South for imperial stair landing
			# and on F2 West where the terrace opens to the banquet hall)
			var skip_full_rail: bool = (level_idx == 0 and (i == 1 or i == 3))
			if not skip_full_rail:
				DetailKit.build_detailed_wall(tier, v0, v1, gy, gy + DetailKit.BALCONY_H, "balcony_rail", "warm")
			elif level_idx == 0 and i == 1:
				# South F2 bay: split balustrade leaving central 2.8m opening for twin imperial stair arrival
				var dir_s: Vector3 = (v1 - v0).normalized()
				var half_gap: float = 1.65
				var mid_v: Vector3 = (v0 + v1) * 0.5
				DetailKit.build_detailed_wall(tier, v0, mid_v - dir_s * half_gap, gy, gy + DetailKit.BALCONY_H, "balcony_rail", "warm")
				DetailKit.build_detailed_wall(tier, mid_v + dir_s * half_gap, v1, gy, gy + DetailKit.BALCONY_H, "balcony_rail", "warm")

			# Warm Belle Epoque gallery ceiling gas lanterns on alternating bays
			if (i + level_idx) % 2 == 0 and i != 3:
				var lamp_pos := Vector3(nx * mid_r, gy + 3.85, nz * mid_r)
				if level_idx == 2:
					lamp_pos.y = gy + 2.45  # Wall-height sconce/lantern under the 13.5m drum eave
				var omni: OmniLight3D = DetailKit.build_lighting_fixture(lights_parent, lamp_pos, "warm", level_idx < 2)
				if omni != null:
					omni.light_energy = 1.65
					omni.omni_range = 11.5

	# --- Symmetrical Twin-Flight Imperial Grand Staircases ---

	# A) F1 (0.0m) -> F2 (4.5m): Monumental South Imperial Twin Staircase
	# Central wide lower flight rising from (0, 0.0, 4.9) to grand mid-landing at (0, 2.25, 8.6)
	DetailKit.build_split_stair(galleries, Vector3(0.0, 0.0, 4.85), Vector3(0.0, 2.25, 8.55), 3.0)
	_add_solid_box(galleries, "ImperialMidLandingS", Vector3(0.0, 2.13, 9.65), Vector3(5.6, 0.24, 2.4), mat_walnut)
	_add_box(galleries, Vector3(4.8, 0.025, 1.6), Vector3(0.0, 2.265, 9.65), mat_carpet, "ImperialMidLandingCarpet")
	# Twin symmetrical curved/angled upper flights splitting East & West from mid-landing to F2 (4.5m)
	DetailKit.build_split_stair(galleries, Vector3(-2.6, 2.25, 9.65), Vector3(-6.4, 4.5, 8.15), 2.1)
	DetailKit.build_split_stair(galleries, Vector3(2.6, 2.25, 9.65), Vector3(6.4, 4.5, 8.15), 2.1)
	# Twin decorative brass floor pedestals flanking the grand stair foot
	for sx: float in [-1.85, 1.85]:
		_add_box(galleries, Vector3(0.46, 1.15, 0.46), Vector3(sx, 0.575, 4.65), mat_walnut, "GrandStairNewelPedestal")
		_add_sphere(galleries, 0.18, Vector3(sx, 1.32, 4.65), _mat_emissive("stair_globe", Color("ffe0a3"), Color("ffbf66"), 2.4), "GrandStairGlobe", 14)

	# B) F2 (4.5m) -> F3 (9.0m): Symmetrical Twin Dog-Leg Grand Staircases along NE & SE gallery bays
	for side_z: float in [-1.0, 1.0]:
		var sz_name: String = "SE" if side_z > 0.0 else "NE"
		var land_pos := Vector3(8.5, 6.75, side_z * 7.6)
		DetailKit.build_split_stair(galleries, Vector3(5.2, 4.5, side_z * 9.8), Vector3(7.6, 6.75, side_z * 8.2), 1.9)
		_add_solid_box(galleries, "MidLandingF2F3_%s" % sz_name, land_pos - Vector3(0.0, 0.12, 0.0), Vector3(2.4, 0.24, 2.4), mat_walnut)
		DetailKit.build_split_stair(galleries, Vector3(8.8, 6.75, side_z * 6.6), Vector3(10.6, 9.0, side_z * 3.8), 1.9)

	# C) F3 (9.0m) -> Catwalk Access (11.5m) -> F4 Promenade (13.5m): Symmetrical East & West Ascent
	for side_x: float in [-1.0, 1.0]:
		var sx_name: String = "E" if side_x > 0.0 else "W"
		var cw_land := Vector3(side_x * 10.6, CATWALK_Y, CATWALK_Z)
		# Lower iron-and-oak stair from F3 (9.0m) up to Y = 11.5m catwalk access landing
		DetailKit.build_split_stair(galleries, Vector3(side_x * 10.8, 9.0, CATWALK_Z + 3.8), Vector3(side_x * 10.8, CATWALK_Y, CATWALK_Z + 0.9), 1.75)
		_add_solid_box(galleries, "CatwalkAccessLanding_%s" % sx_name, cw_land - Vector3(0.0, 0.12, 0.0), Vector3(2.5, 0.24, 2.2), mat_iron)
		# Upper stair continuing from Y = 11.5m catwalk access landing up to F4 (13.5m) gallery
		DetailKit.build_split_stair(galleries, Vector3(side_x * 10.8, CATWALK_Y, CATWALK_Z - 0.9), Vector3(side_x * 10.8, 13.5, CATWALK_Z - 3.6), 1.75)

	# --- Octagonal Wrought-Iron Elevator Shaft (-4.5m .. +13.5m) ---
	var lift_shaft: Node3D = DetailKit.build_vertical_lift_shaft(galleries, LIFT_CENTER_XZ, LIFT_Y_MIN, LIFT_Y_MAX)
	if lift_shaft != null:
		# Add gilded brass floor-indicator rings & plaques for F3 (9.0m) and F4 (13.5m)
		var dial_mat: StandardMaterial3D = _mat_emissive("lift_upper_dial", Color("f6e7c1"), Color("ffd690"), 0.95)
		for extra_y: float in [9.0, 13.5]:
			var local_y: float = extra_y - LIFT_Y_MIN
			_add_torus(lift_shaft, 1.61, 1.75, Vector3(0.0, local_y, 0.0), mat_brass, "UpperFloorRing_%d" % int(extra_y))
			var plaque_y: float = minf(LIFT_Y_MAX - LIFT_Y_MIN - 0.35, local_y + 2.55)
			_add_box(lift_shaft, Vector3(0.08, 0.28, 0.92), Vector3(-1.62, plaque_y, 0.0), mat_brass, "UpperIndicatorPlaque_%d" % int(extra_y))
			_add_cyl(lift_shaft, 0.22, 0.06, Vector3(-1.66, plaque_y + 0.05, 0.0), dial_mat, "UpperIndicatorDial_%d" % int(extra_y), Vector3(0.0, 0.0, PI * 0.5), 16)


# ---------------------------------------------------------------------------
# 5. Y = 11.5m High-Altitude Cross-Atrium Wrought-Iron Catwalk & 1.9m Jump Gap
# ---------------------------------------------------------------------------

static func _build_high_catwalk_with_jump_gap(root: Node3D, lights_parent: Node3D) -> void:
	var cw := Node3D.new()
	cw.name = "HighAltitudeCatwalk_Y115_JumpGap"
	cw.position = Vector3(0.0, CATWALK_Y, CATWALK_Z)
	root.add_child(cw)

	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_warn: StandardMaterial3D = _mat_emissive("catwalk_gap_warn", Color("ffe066"), Color("ffbf26"), 3.8)

	var half_span_outer: float = 9.55
	var half_gap: float = CATWALK_GAP_LEN * 0.5  # 0.95m -> exact 1.90m broken jumpable gap!
	var half_w: float = CATWALK_WIDTH * 0.5      # 0.75m
	var rail_h: float = 1.02

	# Build West span (-9.55 .. -0.95) and East span (+0.95 .. +9.55)
	for side: float in [-1.0, 1.0]:
		var x_outer: float = side * half_span_outer
		var x_inner: float = side * half_gap
		var span_len: float = absf(x_outer - x_inner)  # 8.60m
		var cx: float = (x_outer + x_inner) * 0.5
		var tag: String = "W" if side < 0.0 else "E"

		# Grated iron deck + solid Layer-1 walkable collider
		_add_solid_box(cw, "CatwalkDeck_%s" % tag, Vector3(cx, -0.05, 0.0), Vector3(span_len, 0.10, CATWALK_WIDTH), mat_iron)

		# Transverse iron grate ribs every 0.45m for rich 1900 industrial silhouette
		var rib_n: int = int(floor(span_len / 0.45))
		for ri: int in range(rib_n + 1):
			var rx: float = minf(x_outer, x_inner) + float(ri) * (span_len / float(maxi(1, rib_n)))
			_add_box(cw, Vector3(0.045, 0.12, CATWALK_WIDTH - 0.10), Vector3(rx, -0.04, 0.0), mat_brass, "GrateRib_%s_%d" % [tag, ri])

		# Underside wrought-iron Warren truss stringers & diagonal web struts
		for sz: float in [-half_w + 0.06, half_w - 0.06]:
			_add_box(cw, Vector3(span_len, 0.14, 0.08), Vector3(cx, -0.14, sz), mat_iron, "TopChord_%s" % tag)
			_add_box(cw, Vector3(span_len - 0.4, 0.12, 0.08), Vector3(cx, -0.78, sz), mat_iron, "BotChord_%s" % tag)
			_add_box(cw, Vector3(span_len, 0.10, 0.05), Vector3(cx, 0.05, sz), mat_brass, "ToeBoard_%s" % tag)

			# Side safety handrails (top brass rail, mid iron bar, vertical stanchions)
			_add_box(cw, Vector3(span_len - 0.12, 0.055, 0.06), Vector3(cx, rail_h, sz), mat_brass, "TopHandrail_%s" % tag)
			_add_box(cw, Vector3(span_len - 0.12, 0.04, 0.04), Vector3(cx, rail_h * 0.54, sz), mat_iron, "MidRail_%s" % tag)
			var post_n: int = maxi(4, int(round(span_len / 1.2)))
			for pi: int in range(post_n + 1):
				var px: float = minf(x_outer, x_inner) + 0.08 + (span_len - 0.16) * (float(pi) / float(post_n))
				_add_cyl(cw, 0.024, rail_h, Vector3(px, rail_h * 0.5, sz), mat_iron, "Stanchion_%s_%d" % [tag, pi], Vector3.ZERO, 8)
				_add_sphere(cw, 0.04, Vector3(px, rail_h + 0.03, sz), mat_brass, "StanchionCap_%s_%d" % [tag, pi], 8)
				# Diagonal underside truss web struts
				if pi < post_n:
					var next_px: float = minf(x_outer, x_inner) + 0.08 + (span_len - 0.16) * (float(pi + 1) / float(post_n))
					var p_a := Vector3(px, -0.14 if (pi % 2 == 0) else -0.78, sz)
					var p_b := Vector3(next_px, -0.78 if (pi % 2 == 0) else -0.14, sz)
					_add_strut_between(cw, p_a, p_b, 0.06, 0.06, mat_iron, "TrussDiag_%s_%d" % [tag, pi])

			# Solid Layer-1 side railing colliders so player won't slip off the sides while sprinting to jump
			_add_collider(cw, Vector3(span_len, rail_h, 0.10), Vector3(cx, rail_h * 0.5, sz), "CatwalkRailCol_%s" % tag)

		# Suspension tie-rods anchoring catwalk overhead to the 13.5m dome drum ring
		for hang_x: float in [x_outer - side * 2.2, x_inner + side * 1.4]:
			for sz: float in [-half_w + 0.06, half_w - 0.06]:
				_add_cyl(cw, 0.025, 2.4, Vector3(hang_x, 1.2, sz), mat_iron, "OverheadHangerRod_%s" % tag, Vector3.ZERO, 8)

		# Dramatic sheared/broken iron edge stubs & bent railing tips framing the 1.9m jump gap
		var edge_x: float = x_inner
		_add_box(cw, Vector3(0.18, 0.12, CATWALK_WIDTH + 0.08), Vector3(edge_x, -0.02, 0.0), mat_brass, "JumpEdgeThreshold_%s" % tag)
		_add_box(cw, Vector3(0.42, 0.08, 0.14), Vector3(edge_x - side * 0.18, -0.26, -0.35), mat_iron, "BrokenGirderStubA_%s" % tag, Vector3(0.15, 0.12, side * 0.52))
		_add_box(cw, Vector3(0.36, 0.07, 0.12), Vector3(edge_x - side * 0.14, -0.32, 0.42), mat_iron, "BrokenGirderStubB_%s" % tag, Vector3(-0.12, -0.18, side * 0.68))

		# Warm yellow warning beacons on both sides of the broken gap edge!
		var beacon_x: float = edge_x + side * 0.22
		for sz: float in [-half_w + 0.06, half_w - 0.06]:
			_add_cyl(cw, 0.036, 1.38, Vector3(beacon_x, 0.69, sz), mat_iron, "WarningPost_%s" % tag, Vector3.ZERO, 10)
			_add_torus(cw, 0.09, 0.13, Vector3(beacon_x, 1.38, sz), mat_brass, "WarningCage_%s" % tag)
			_add_sphere(cw, 0.10, Vector3(beacon_x, 1.38, sz), mat_warn, "WarningBeaconBulb_%s" % tag, 14)

		var warn_light := OmniLight3D.new()
		warn_light.name = "CatwalkGapWarningLight_%s" % tag
		warn_light.position = Vector3(beacon_x, CATWALK_Y + 1.45, CATWALK_Z)
		warn_light.light_color = Color("ffd24c")
		warn_light.light_energy = 2.4
		warn_light.omni_range = 8.5
		warn_light.omni_attenuation = 1.45
		lights_parent.add_child(warn_light)


# ---------------------------------------------------------------------------
# 6. West Two-Tier Terraced 1900 Banquet Hall (Y = 2.0m & Y = 4.5m)
# ---------------------------------------------------------------------------

static func _build_west_tiered_banquet_hall(root: Node3D, lights_parent: Node3D) -> void:
	var banquet := Node3D.new()
	banquet.name = "WestTieredBanquetHall"
	root.add_child(banquet)

	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_slate: StandardMaterial3D = FurnitureCatalog.material("slate_honed")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_flame: StandardMaterial3D = _mat_emissive("banquet_candle_flame", Color("ffdf94"), Color("ffaa33"), 3.6)

	var hall_z_half: float = 9.4
	var t1_x_east: float = -9.55
	var t1_x_west: float = -16.6
	var t2_x_west: float = -24.0
	var ceil_y: float = 10.6

	# --- A) Structural Terraced Floors, Retaining Walls & Open Wrought-Iron Balustrades ---

	# Lower Terrace (Y = 2.0m): X in [-16.6, -9.55], Z in [-9.4, +9.4]
	var t1_w: float = absf(t1_x_east - t1_x_west)
	var t1_cx: float = (t1_x_east + t1_x_west) * 0.5
	_add_solid_box(banquet, "LowerTerraceDeck_Y20", Vector3(t1_cx, BANQUET_L1_Y - 0.14, 0.0), Vector3(t1_w, 0.28, hall_z_half * 2.0), mat_oak)
	# Retaining masonry & walnut wainscot plinth under Y = 2.0m edge facing atrium
	_add_solid_box(banquet, "LowerTerracePlinthN", Vector3(t1_x_east + 0.12, BANQUET_L1_Y * 0.5, -5.6), Vector3(0.32, BANQUET_L1_Y, 7.6), mat_walnut)
	_add_solid_box(banquet, "LowerTerracePlinthS", Vector3(t1_x_east + 0.12, BANQUET_L1_Y * 0.5, 5.6), Vector3(0.32, BANQUET_L1_Y, 7.6), mat_walnut)
	# Open wrought-iron terrace balustrades on Y = 2.0m facing the rotunda (split for central stair)
	DetailKit.build_detailed_wall(banquet, Vector3(t1_x_east, 0.0, -hall_z_half), Vector3(t1_x_east, 0.0, -1.8), BANQUET_L1_Y, BANQUET_L1_Y + DetailKit.BALCONY_H, "balcony_rail", "warm")
	DetailKit.build_detailed_wall(banquet, Vector3(t1_x_east, 0.0, 1.8), Vector3(t1_x_east, 0.0, hall_z_half), BANQUET_L1_Y, BANQUET_L1_Y + DetailKit.BALCONY_H, "balcony_rail", "warm")
	# Grand central ceremonial staircase from Rotunda Floor (0.0m) up to Lower Terrace (2.0m)
	DetailKit.build_split_stair(banquet, Vector3(-6.35, 0.0, 0.0), Vector3(t1_x_east, BANQUET_L1_Y, 0.0), 3.4)

	# Upper Terrace (Y = 4.5m): X in [-24.0, -16.6], Z in [-9.4, +9.4]
	var t2_w: float = absf(t1_x_west - t2_x_west)
	var t2_cx: float = (t1_x_west + t2_x_west) * 0.5
	_add_solid_box(banquet, "UpperTerraceDeck_Y45", Vector3(t2_cx, BANQUET_L2_Y - 0.14, 0.0), Vector3(t2_w, 0.28, hall_z_half * 2.0), mat_oak)
	# Retaining wainscot wall between Y = 2.0m and Y = 4.5m
	_add_solid_box(banquet, "UpperTerracePlinthC", Vector3(t1_x_west + 0.12, BANQUET_L1_Y + 1.25, 0.0), Vector3(0.32, 2.5, 11.4), mat_walnut)
	# Open wrought-iron terrace balustrade along Y = 4.5m overlooking Lower Terrace & 18m Atrium
	DetailKit.build_detailed_wall(banquet, Vector3(t1_x_west, 0.0, -5.6), Vector3(t1_x_west, 0.0, 5.6), BANQUET_L2_Y, BANQUET_L2_Y + DetailKit.BALCONY_H, "balcony_rail", "warm")
	# Symmetrical North & South grand stairs connecting Lower Terrace (2.0m) up to Upper Terrace (4.5m)
	DetailKit.build_split_stair(banquet, Vector3(t1_x_west + 3.4, BANQUET_L1_Y, -7.4), Vector3(t1_x_west, BANQUET_L2_Y, -7.4), 2.4)
	DetailKit.build_split_stair(banquet, Vector3(t1_x_west + 3.4, BANQUET_L1_Y, 7.4), Vector3(t1_x_west, BANQUET_L2_Y, 7.4), 2.4)

	# Flanking side walkways at Y = 4.5m seamlessly connecting Upper Banquet Terrace to F2 Rotunda Gallery
	for sz_sign: float in [-1.0, 1.0]:
		_add_solid_box(banquet, "BanquetF2GalleryBridge_%d" % int(sz_sign), Vector3(t1_cx, BANQUET_L2_Y - 0.14, sz_sign * 8.6), Vector3(t1_w + 1.6, 0.28, 1.8), mat_oak)
		DetailKit.build_detailed_wall(
			banquet,
			Vector3(t1_x_west, 0.0, sz_sign * 7.75),
			Vector3(t1_x_east, 0.0, sz_sign * 7.75),
			BANQUET_L2_Y,
			BANQUET_L2_Y + DetailKit.BALCONY_H,
			"balcony_rail",
			"warm"
		)

	# Banquet Hall Perimeter Walls (West back wall, North & South walls) + Coffered Ceiling
	DetailKit.build_detailed_wall(banquet, Vector3(t2_x_west, 0.0, -hall_z_half), Vector3(t2_x_west, 0.0, hall_z_half), BANQUET_L2_Y, ceil_y, "window", "warm")
	DetailKit.build_detailed_wall(banquet, Vector3(t2_x_west, 0.0, -hall_z_half), Vector3(t1_x_east, 0.0, -hall_z_half), BANQUET_L1_Y, ceil_y, "solid", "warm")
	DetailKit.build_detailed_wall(banquet, Vector3(t2_x_west, 0.0, hall_z_half), Vector3(t1_x_east, 0.0, hall_z_half), BANQUET_L1_Y, ceil_y, "solid", "warm")
	DetailKit.build_coffered_ceiling(banquet, Vector3((t2_x_west + t1_x_east) * 0.5, 0.0, 0.0), Vector2(absf(t1_x_east - t2_x_west) + 0.6, hall_z_half * 2.0 + 0.6), ceil_y)

	# Cast-iron columns framing the terrace step line
	for cz: float in [-5.6, 5.6]:
		DetailKit.build_cast_iron_column(banquet, Vector3(t1_x_west, BANQUET_L2_Y, cz), ceil_y - BANQUET_L2_Y)

	# --- B) Double-Layered Bordered Burgundy Rugs (双层镶边酒红地毯) ---
	# Lower Terrace (Y = 2.0m): North & South banquet carpets (outer bordered rug + elevated inner inlay rug)
	for rz: float in [-4.5, 4.5]:
		DetailKit.build_bordered_rug(banquet, Vector3(-13.1, BANQUET_L1_Y, rz), Vector2(5.2, 5.8))
		DetailKit.build_bordered_rug(banquet, Vector3(-13.1, BANQUET_L1_Y + 0.018, rz), Vector2(3.4, 4.4))
	# Upper Terrace (Y = 4.5m): Monumental grand double-layered burgundy carpet beneath the head banquet tables
	DetailKit.build_bordered_rug(banquet, Vector3(-20.2, BANQUET_L2_Y, 0.0), Vector2(5.8, 13.8))
	DetailKit.build_bordered_rug(banquet, Vector3(-20.2, BANQUET_L2_Y + 0.018, 0.0), Vector2(3.8, 11.6))

	# --- C) Lower Terrace (Y = 2.0m) Banquet Tables, Staggered Chairs, Candelabra & Banker Lamps ---
	for cluster_z: float in [-4.5, 4.5]:
		_dress_banquet_table_run(
			banquet,
			lights_parent,
			Vector3(-13.1, BANQUET_L1_Y, cluster_z),
			2,
			mat_flame
		)

	# --- D) Upper Terrace (Y = 4.5m) Grand Head Banquet Table Run ---
	_dress_banquet_table_run(
		banquet,
		lights_parent,
		Vector3(-20.2, BANQUET_L2_Y, 0.0),
		4,
		mat_flame
	)

	# --- E) Sideboards, Green-Shaded Banker Lamps, Potted Plants & Wall Sconces ---
	for sz_sign: float in [-1.0, 1.0]:
		var sb_pos := Vector3(-23.25, BANQUET_L2_Y, sz_sign * 5.2)
		FurnitureCatalog.spawn_glb(banquet, "manor_shelf_large", sb_pos, PI * 0.5, 1.0)
		_add_collider(banquet, Vector3(0.75, 2.2, 1.9), sb_pos + Vector3(0.0, 1.1, 0.0), "SideboardCol_%d" % int(sz_sign))
		FurnitureCatalog.spawn_recipe(banquet, "potted_plant", Vector3(-17.4, BANQUET_L2_Y, sz_sign * 5.1), 0.0)
		FurnitureCatalog.spawn_recipe(banquet, "potted_plant", Vector3(-10.4, BANQUET_L1_Y, sz_sign * 7.8), 0.0)
		# Ornate brass floor lamps flanking the upper banquet terrace
		FurnitureCatalog.spawn_recipe(banquet, "floor_lamp", Vector3(-22.8, BANQUET_L2_Y, sz_sign * 7.8), 0.0)

	# Central walnut credenza against West wall with twin green-shaded banker lamps
	var cred_pos := Vector3(-23.2, BANQUET_L2_Y, 0.0)
	FurnitureCatalog.spawn_recipe(banquet, "work_counter", cred_pos, PI * 0.5)
	_add_collider(banquet, Vector3(0.85, 0.90, 2.0), cred_pos + Vector3(0.0, 0.45, 0.0), "CredenzaCol")
	FurnitureCatalog.spawn_recipe(banquet, "banker_lamp", cred_pos + Vector3(0.05, 0.92, -0.55), PI * 0.5 + 0.15)
	FurnitureCatalog.spawn_recipe(banquet, "banker_lamp", cred_pos + Vector3(0.05, 0.92, 0.55), PI * 0.5 - 0.18)

	# Warm Belle Epoque ceiling gas lanterns illuminating both banquet terraces
	for lx: float in [-13.1, -20.2]:
		for lz: float in [-4.5, 0.0, 4.5]:
			var l_omni: OmniLight3D = DetailKit.build_lighting_fixture(lights_parent, Vector3(lx, ceil_y - 0.18, lz), "warm", true)
			if l_omni != null:
				l_omni.light_energy = 2.0
				l_omni.omni_range = 12.5


static func _dress_banquet_table_run(
	parent: Node3D,
	lights_parent: Node3D,
	center: Vector3,
	table_count: int,
	mat_flame: StandardMaterial3D
) -> void:
	var table_step: float = 2.25
	var total_len: float = float(table_count) * table_step
	var z_start: float = -total_len * 0.5 + table_step * 0.5
	var tabletop_y: float = center.y + 0.82

	# Spawn long manor dining tables end-to-end along Z with Layer-1 colliders
	for ti: int in range(table_count):
		var tz: float = center.z + z_start + float(ti) * table_step
		var tpos := Vector3(center.x, center.y, tz)
		FurnitureCatalog.spawn_glb(parent, "manor_table_long", tpos, 0.0, 1.0)
		_add_collider(parent, Vector3(1.18, 0.82, 2.10), tpos + Vector3(0.0, 0.41, 0.0), "BanquetTableCol_%d" % ti)

		# Alternating glowing triple brass candelabra & green-shaded banker lamps on the tabletop
		if ti % 2 == 0:
			var cpos := Vector3(center.x, tabletop_y, tz - 0.25)
			FurnitureCatalog.spawn_glb(parent, "brass_candle_triple", cpos, float(ti) * 0.35, 1.0)
			# Glowing warm candle flame beads on the triple candelabra
			for fx: float in [-0.11, 0.0, 0.11]:
				_add_sphere(parent, 0.026, cpos + Vector3(fx, 0.38 + (0.04 if fx == 0.0 else 0.0), 0.0), mat_flame, "CandleFlame", 8)
			var c_light := OmniLight3D.new()
			c_light.name = "CandelabraLight_%d" % ti
			c_light.position = cpos + Vector3(0.0, 0.58, 0.0)
			c_light.light_color = Color("ffbe6b")
			c_light.light_energy = 1.45
			c_light.omni_range = 6.5
			c_light.omni_attenuation = 1.6
			lights_parent.add_child(c_light)
		else:
			var lpos := Vector3(center.x, tabletop_y, tz + 0.15)
			FurnitureCatalog.spawn_recipe(parent, "banker_lamp", lpos, 0.22 * (1.0 if (ti % 4 == 1) else -1.0))
			var b_light := OmniLight3D.new()
			b_light.name = "BankerLampPool_%d" % ti
			b_light.position = lpos + Vector3(0.0, 0.38, 0.0)
			b_light.light_color = Color("d8ffba")
			b_light.light_energy = 0.85
			b_light.omni_range = 4.2
			b_light.omni_attenuation = 1.7
			lights_parent.add_child(b_light)

	# Staggered dining chairs along both East & West flanks of the banquet table run
	var chair_slots: int = table_count * 2
	for ci: int in range(chair_slots):
		var cz: float = center.z - total_len * 0.5 + 0.55 + float(ci) * (total_len - 1.10) / float(maxi(1, chair_slots - 1))
		# Deterministic organic stagger (wobble yaw & occasional pulled-out chair)
		var wobble_e: float = 0.26 if (ci % 3 == 1) else (-0.18 if (ci % 2 == 0) else 0.08)
		var wobble_w: float = -0.32 if (ci % 3 == 2) else (0.15 if (ci % 2 == 1) else -0.06)
		var pull_e: float = 0.24 if (ci % 3 == 1) else 0.04
		var pull_w: float = 0.28 if (ci % 4 == 2) else 0.02

		var chair_id_e: String = "manor_chair" if (ci % 2 == 0) else "academy_side_chair"
		var chair_id_w: String = "academy_side_chair" if (ci % 3 == 0) else "manor_chair"

		var pos_e := Vector3(center.x + 0.94 + pull_e, center.y, cz)
		var pos_w := Vector3(center.x - 0.94 - pull_w, center.y, cz)
		FurnitureCatalog.spawn_glb(parent, chair_id_e, pos_e, -PI * 0.5 + wobble_e, 1.0)
		FurnitureCatalog.spawn_glb(parent, chair_id_w, pos_w, PI * 0.5 + wobble_w, 1.0)


# ---------------------------------------------------------------------------
# Material & Geometry Primitives (Exclusively derived from AcademyFurnitureCatalog)
# ---------------------------------------------------------------------------

static func _mat_champagne_skylight() -> StandardMaterial3D:
	var key := "champagne_skylight_e5c58e"
	if _custom_mat_cache.has(key):
		return _custom_mat_cache[key] as StandardMaterial3D
	var m := FurnitureCatalog.material("linen_cream").duplicate() as StandardMaterial3D
	var champagne := Color("e5c58e")
	m.albedo_color = Color(champagne.r, champagne.g, champagne.b, 0.84)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.14
	m.metallic = 0.08
	m.metallic_specular = 0.82
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = champagne
	m.emission_energy_multiplier = 0.72
	_custom_mat_cache[key] = m
	return m


static func _mat_emissive(key: String, albedo: Color, emission_col: Color, energy: float) -> StandardMaterial3D:
	if _custom_mat_cache.has(key):
		return _custom_mat_cache[key] as StandardMaterial3D
	var m := FurnitureCatalog.material("beeswax_candle").duplicate() as StandardMaterial3D
	m.albedo_color = albedo
	m.roughness = 0.24
	m.emission_enabled = true
	m.emission = emission_col
	m.emission_energy_multiplier = energy
	_custom_mat_cache[key] = m
	return m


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
	radial_segments: int = 16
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


static func _add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Sphere",
	radial_segments: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segments
	mesh.rings = maxi(8, radial_segments / 2)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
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
	mesh.rings = 32
	mesh.ring_segments = 14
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


static func _add_solid_box(parent: Node3D, node_name: String, center: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	return _add_solid_box_rot(parent, node_name, center, size, Vector3.ZERO, mat)


static func _add_solid_box_rot(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	rot: Vector3,
	mat: Material
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.rotation = rot
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	parent.add_child(body)
	return body


static func _add_strut_between(
	parent: Node3D,
	a: Vector3,
	b: Vector3,
	width: float,
	depth: float,
	mat: Material,
	node_name: String
) -> MeshInstance3D:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.05:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(width, depth, length)
	mi.mesh = bm
	mi.material_override = mat
	var mid: Vector3 = (a + b) * 0.5
	var dir: Vector3 = diff / length
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(dir, up_ref), mid)
	parent.add_child(mi)
	return mi
