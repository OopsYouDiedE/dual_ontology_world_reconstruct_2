extends RefCounted
class_name CitadelV2InteriorDress
## Citadel V2 — 1900 Belle Epoque Interior Landmarks & Stormveil Secondary Micro-Paths.
## Reuses AcademyFurnitureCatalog, CitadelDetailKit, and Roster (6.5-head Hale) to dress
## the 6 buildings and central Rotunda Atrium with Layer-1 colliders, 3-polarity lighting,
## high-altitude walkable timber/iron beams, hidden under-stair alcoves, F2 four-way
## overlooking galleries, and preview observation windows (ZERO floating 3D text).

const DetailKit := preload("res://levels/opening_15m_citadel/CitadelDetailKit.gd")
const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const Roster := preload("res://gameplay/crossing/Roster.gd")

const F2_ELEVATION: float = 4.5
const HIGH_BEAM_Y: float = 8.2
const DOME_OCULUS_Y: float = 11.0
const CLOCK_DIAMETER: float = 3.8
const ROTUNDA_RADIUS: float = 8.4


# ---------------------------------------------------------------------------
# 1. Central Rotunda Atrium Landmark (0, 0, 0)
# ---------------------------------------------------------------------------

static func build_rotunda_atrium_landmark(parent: Node3D, lights_root: Node3D, center: Vector3) -> Dictionary:
	if parent == null:
		return {"pivot": null, "clock": null}

	var rotunda := Node3D.new()
	rotunda.name = "RotundaAtriumLandmark"
	rotunda.position = center
	parent.add_child(rotunda)

	var rotunda_lights := Node3D.new()
	rotunda_lights.name = "RotundaLandmarkLights"
	rotunda_lights.position = center
	if lights_root != null:
		lights_root.add_child(rotunda_lights)
	else:
		rotunda.add_child(rotunda_lights)

	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_slate: StandardMaterial3D = FurnitureCatalog.material("slate_honed")
	var mat_carpet: StandardMaterial3D = FurnitureCatalog.material("leather_oxblood")

	# 1) 11m Giant Foucault Pendulum at (0, 0, 0)
	var pend: Dictionary = DetailKit.build_foucault_pendulum_grand(rotunda, Vector2.ZERO, 0.0, DOME_OCULUS_Y)
	var pivot: Node3D = pend.get("pivot", null) as Node3D

	# 2) Double-faced glowing Gare d'Orsay golden station clock (Ø3.8m)
	var clock_pos := Vector3(0.0, 6.75, 5.85)
	var clock_node: Node3D = _build_orsay_golden_clock_38m(rotunda, rotunda_lights, clock_pos, mat_brass, mat_walnut, mat_iron)

	# 3) Octagonal cast-iron dome rib truss + perimeter colonnade up to 11m oculus
	_build_octagonal_dome_ribs(rotunda, mat_iron, mat_brass, mat_walnut)

	# 4) F2 four-way overlooking ring gallery (Y = +4.5m) with balustrades & preview windows
	_build_f2_four_way_gallery(rotunda, rotunda_lights, mat_oak, mat_walnut, mat_slate, mat_brass, mat_carpet)

	# 5) Stormveil-style high-altitude walkable timber-iron crossbeam catwalk at Y = +8.2m
	_build_rotunda_high_beam_catwalk(rotunda, rotunda_lights, mat_oak, mat_walnut, mat_iron, mat_brass)

	return {
		"pivot": pivot,
		"clock": clock_node,
	}


static func _build_orsay_golden_clock_38m(
	parent: Node3D,
	lights_parent: Node3D,
	pos: Vector3,
	mat_brass: StandardMaterial3D,
	mat_walnut: StandardMaterial3D,
	mat_iron: StandardMaterial3D
) -> Node3D:
	var clk := Node3D.new()
	clk.name = "GareDOrsayGoldenClock_38m"
	clk.position = pos
	parent.add_child(clk)

	var outer_r: float = CLOCK_DIAMETER * 0.5  # 1.90m -> Ø3.8m
	var inner_r: float = outer_r - 0.24        # 1.66m

	# Outer gilded brass bezel & ornamental secondary chapter ring
	_add_torus(clk, inner_r, outer_r, Vector3.ZERO, mat_brass, "ClockOuterBezel", Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(clk, inner_r - 0.34, inner_r - 0.26, Vector3(0.0, 0.0, 0.11), mat_brass, "ChapterRingFront", Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(clk, inner_r - 0.34, inner_r - 0.26, Vector3(0.0, 0.0, -0.11), mat_brass, "ChapterRingBack", Vector3(PI * 0.5, 0.0, 0.0))

	# Luminous warm-amber glass clock face visible from both North and South
	var face_mat: StandardMaterial3D = _make_emissive_mat(Color("f6e7c1"), Color("ffcf7d"), 1.55)
	_add_cyl(clk, inner_r + 0.03, 0.18, Vector3.ZERO, face_mat, "ClockLuminousDial", Vector3(PI * 0.5, 0.0, 0.0), 32)

	# Double-sided 12-hour radial ticks, quarter finials, center hub, and clock hands
	for side_z: float in [-1.0, 1.0]:
		var face_z: float = side_z * 0.11
		_add_cyl(clk, 0.14, 0.06, Vector3(0.0, 0.0, face_z + side_z * 0.02), mat_brass, "CenterBoss_%d" % int(side_z), Vector3(PI * 0.5, 0.0, 0.0), 16)
		for i: int in range(12):
			var ang: float = float(i) * (TAU / 12.0)
			var is_quarter: bool = (i % 3) == 0
			var tick_h: float = 0.34 if is_quarter else 0.22
			var tick_w: float = 0.095 if is_quarter else 0.06
			var rad: float = inner_r - 0.22
			_add_box(
				clk,
				Vector3(tick_w, tick_h, 0.04),
				Vector3(sin(ang) * rad, cos(ang) * rad, face_z),
				mat_iron,
				"HourTick_%d_%d" % [int(side_z), i],
				Vector3(0.0, 0.0, -ang)
			)
		# Ornate hour & minute hands (10:10 classical watchmaker silhouette)
		_add_box(clk, Vector3(0.11, 0.92, 0.04), Vector3(-0.34 * side_z, 0.22, face_z + side_z * 0.03), mat_walnut, "HourHand_%d" % int(side_z), Vector3(0.0, 0.0, 0.95 * side_z))
		_add_box(clk, Vector3(0.075, 1.38, 0.04), Vector3(0.32 * side_z, 0.44, face_z + side_z * 0.05), mat_iron, "MinuteHand_%d" % int(side_z), Vector3(0.0, 0.0, -0.58 * side_z))

	# Twin wrought-iron suspension truss rods anchoring clock to dome drum
	for sx: float in [-0.85, 0.85]:
		_add_box(clk, Vector3(0.12, 2.55, 0.12), Vector3(sx, outer_r + 1.15, 0.0), mat_iron, "SuspensionRod_%d" % int(signf(sx)))
		_add_torus(clk, 0.12, 0.18, Vector3(sx, outer_r + 0.06, 0.0), mat_brass, "SuspensionBracket_%d" % int(signf(sx)), Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(clk, Vector3(2.20, 0.14, 0.18), Vector3(0.0, outer_r + 2.35, 0.0), mat_iron, "SuspensionCrossbar")

	# Double-sided warm golden glow lights in lights_root
	for side_z: float in [-1.35, 1.35]:
		var glow := OmniLight3D.new()
		glow.name = "OrsayClockGlow_%d" % int(signf(side_z))
		glow.position = pos + Vector3(0.0, 0.0, side_z)
		glow.light_color = Color("ffd082")
		glow.light_energy = 2.8
		glow.omni_range = 16.5
		glow.omni_attenuation = 1.35
		lights_parent.add_child(glow)

	return clk


static func _build_octagonal_dome_ribs(
	parent: Node3D,
	mat_iron: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	mat_walnut: StandardMaterial3D
) -> void:
	var dome := Node3D.new()
	dome.name = "OctagonalCastIronDome"
	parent.add_child(dome)

	var drum_y: float = 8.4
	var drum_r: float = ROTUNDA_RADIUS
	var oculus_r: float = 1.85
	var mat_skyglass: StandardMaterial3D = _make_emissive_mat(Color("263957"), Color("5a84c2"), 0.32)

	# Octagonal drum cornice ring at Y = 8.4m & mid purlin ring at Y = 9.85m
	_add_torus(dome, drum_r - 0.16, drum_r + 0.22, Vector3(0.0, drum_y, 0.0), mat_iron, "DomeDrumRing")
	_add_torus(dome, drum_r - 0.08, drum_r + 0.10, Vector3(0.0, drum_y - 0.18, 0.0), mat_brass, "DomeDrumBrassFillet")
	var mid_r: float = (drum_r + oculus_r) * 0.54
	var mid_y: float = (drum_y + DOME_OCULUS_Y) * 0.5 + 0.25
	_add_torus(dome, mid_r - 0.10, mid_r + 0.12, Vector3(0.0, mid_y, 0.0), mat_iron, "DomeMidPurlinRing")

	# 8 perimeter cast-iron columns & 8 arching dome ribs from drum to 11m oculus
	for i: int in range(8):
		var ang: float = float(i) * (TAU / 8.0) + (PI / 8.0)
		var dir_x: float = cos(ang)
		var dir_z: float = sin(ang)

		# Perimeter cast-iron pier rising from F1 (0.0) to drum (8.4m)
		DetailKit.build_cast_iron_column(dome, Vector3(dir_x * drum_r, 0.0, dir_z * drum_r), drum_y)

		# Two-segment curved cast-iron dome rib (lower haunch + upper crown)
		var p0 := Vector3(dir_x * drum_r, drum_y, dir_z * drum_r)
		var p1 := Vector3(dir_x * mid_r, mid_y, dir_z * mid_r)
		var p2 := Vector3(dir_x * oculus_r, DOME_OCULUS_Y - 0.10, dir_z * oculus_r)
		_add_strut_between(dome, p0, p1, 0.22, 0.30, mat_iron, "DomeRibLower_%d" % i)
		_add_strut_between(dome, p1, p2, 0.18, 0.26, mat_iron, "DomeRibUpper_%d" % i)
		_add_strut_between(dome, p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.12, 0.0), 0.07, 0.06, mat_brass, "DomeRibBrass_%d" % i)

		# Clerestory translucent glass panel between adjacent ribs
		var next_ang: float = ang + (TAU / 8.0)
		var face_ang: float = (ang + next_ang) * 0.5
		var panel_r: float = (drum_r + mid_r) * 0.5
		var panel_w: float = 2.0 * panel_r * sin(PI / 8.0) - 0.28
		var panel_pos := Vector3(cos(face_ang) * panel_r, (drum_y + mid_y) * 0.5 + 0.08, sin(face_ang) * panel_r)
		_add_box(dome, Vector3(panel_w, 0.05, 3.2), panel_pos, mat_skyglass, "DomeGlassPanel_%d" % i, Vector3(0.46, -face_ang + PI * 0.5, 0.0))
		_add_box(dome, Vector3(panel_w + 0.24, 0.22, 0.24), Vector3(cos(face_ang) * drum_r, drum_y - 0.08, sin(face_ang) * drum_r), mat_walnut, "DrumCorniceSpan_%d" % i, Vector3(0.0, -face_ang + PI * 0.5, 0.0))


static func _build_f2_four_way_gallery(
	parent: Node3D,
	lights_parent: Node3D,
	mat_oak: StandardMaterial3D,
	mat_walnut: StandardMaterial3D,
	mat_slate: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	mat_carpet: StandardMaterial3D
) -> void:
	var gallery := Node3D.new()
	gallery.name = "F2FourWayOverlookGallery"
	parent.add_child(gallery)

	var inner_half: float = 5.4
	var deck_w: float = 2.8
	var outer_half: float = inner_half + deck_w  # 8.2m
	var full_span: float = outer_half * 2.0      # 16.4m

	# 4-way continuous F2 gallery ring deck (N / S / E / W) with Layer-1 walkable colliders
	_add_solid_box(gallery, "GalleryDeckN", Vector3(0.0, F2_ELEVATION - 0.10, -(inner_half + deck_w * 0.5)), Vector3(full_span, 0.20, deck_w), mat_oak)
	_add_solid_box(gallery, "GalleryDeckS", Vector3(0.0, F2_ELEVATION - 0.10, inner_half + deck_w * 0.5), Vector3(full_span, 0.20, deck_w), mat_oak)
	_add_solid_box(gallery, "GalleryDeckW", Vector3(-(inner_half + deck_w * 0.5), F2_ELEVATION - 0.10, 0.0), Vector3(deck_w, 0.20, inner_half * 2.0), mat_oak)
	_add_solid_box(gallery, "GalleryDeckE", Vector3(inner_half + deck_w * 0.5, F2_ELEVATION - 0.10, 0.0), Vector3(deck_w, 0.20, inner_half * 2.0), mat_oak)

	# Oxblood carpet runners along the 4-way F2 overlooking walkways
	_add_box(gallery, Vector3(inner_half * 2.2, 0.025, 1.35), Vector3(0.0, F2_ELEVATION + 0.012, -(inner_half + deck_w * 0.5)), mat_carpet, "GalleryRunnerN")
	_add_box(gallery, Vector3(inner_half * 2.2, 0.025, 1.35), Vector3(0.0, F2_ELEVATION + 0.012, inner_half + deck_w * 0.5), mat_carpet, "GalleryRunnerS")
	_add_box(gallery, Vector3(1.35, 0.025, inner_half * 2.0), Vector3(-(inner_half + deck_w * 0.5), F2_ELEVATION + 0.012, 0.0), mat_carpet, "GalleryRunnerW")
	_add_box(gallery, Vector3(1.35, 0.025, inner_half * 2.0), Vector3(inner_half + deck_w * 0.5, F2_ELEVATION + 0.012, 0.0), mat_carpet, "GalleryRunnerE")

	# F2 inner void wrought-iron & walnut balustrades on all 4 overlooking edges
	var rail_top: float = F2_ELEVATION + DetailKit.BALCONY_H
	DetailKit.build_detailed_wall(gallery, Vector3(-inner_half, 0.0, -inner_half), Vector3(inner_half, 0.0, -inner_half), F2_ELEVATION, rail_top, "balcony_rail", "warm")
	DetailKit.build_detailed_wall(gallery, Vector3(-inner_half, 0.0, inner_half), Vector3(inner_half, 0.0, inner_half), F2_ELEVATION, rail_top, "balcony_rail", "warm")
	DetailKit.build_detailed_wall(gallery, Vector3(-inner_half, 0.0, -inner_half), Vector3(-inner_half, 0.0, inner_half), F2_ELEVATION, rail_top, "balcony_rail", "warm")
	DetailKit.build_detailed_wall(gallery, Vector3(inner_half, 0.0, -inner_half), Vector3(inner_half, 0.0, inner_half), F2_ELEVATION, rail_top, "balcony_rail", "warm")

	# Underneath fascia beams & brass trim framing the double-height rotunda void
	_add_box(gallery, Vector3(inner_half * 2.0 + 0.3, 0.28, 0.26), Vector3(0.0, F2_ELEVATION - 0.26, -inner_half), mat_walnut, "VoidFasciaN")
	_add_box(gallery, Vector3(inner_half * 2.0 + 0.3, 0.28, 0.26), Vector3(0.0, F2_ELEVATION - 0.26, inner_half), mat_walnut, "VoidFasciaS")
	_add_box(gallery, Vector3(0.26, 0.28, inner_half * 2.0 + 0.3), Vector3(-inner_half, F2_ELEVATION - 0.26, 0.0), mat_walnut, "VoidFasciaW")
	_add_box(gallery, Vector3(0.26, 0.28, inner_half * 2.0 + 0.3), Vector3(inner_half, F2_ELEVATION - 0.26, 0.0), mat_walnut, "VoidFasciaE")

	# 4 corner preview observation windows & warm lanterns on F2 gallery
	var corners: Array[Vector3] = [
		Vector3(-6.7, F2_ELEVATION, -6.7),
		Vector3(6.7, F2_ELEVATION, -6.7),
		Vector3(-6.7, F2_ELEVATION, 6.7),
		Vector3(6.7, F2_ELEVATION, 6.7),
	]
	for ci: int in range(corners.size()):
		var cp: Vector3 = corners[ci]
		var fl: OmniLight3D = DetailKit.build_lighting_fixture(lights_parent, cp + Vector3(0.0, 3.6, 0.0), "warm", true)
		if fl != null:
			fl.light_energy = 1.65
			fl.omni_range = 10.5
		_add_box(gallery, Vector3(0.36, 0.20, 0.36), cp + Vector3(0.0, 0.10, 0.0), mat_slate, "CornerPlinth_%d" % ci)
		_add_box(gallery, Vector3(0.40, 0.04, 0.40), cp + Vector3(0.0, 0.22, 0.0), mat_brass, "CornerTrim_%d" % ci)

	# North & East preview observation windows on the F2 outer gallery wall
	DetailKit.build_detailed_wall(gallery, Vector3(-2.6, 0.0, -outer_half), Vector3(2.6, 0.0, -outer_half), F2_ELEVATION, F2_ELEVATION + 3.8, "window", "neutral")
	DetailKit.build_detailed_wall(gallery, Vector3(outer_half, 0.0, -2.6), Vector3(outer_half, 0.0, 2.6), F2_ELEVATION, F2_ELEVATION + 3.8, "window", "neutral")


static func _build_rotunda_high_beam_catwalk(
	parent: Node3D,
	lights_parent: Node3D,
	mat_oak: StandardMaterial3D,
	mat_walnut: StandardMaterial3D,
	mat_iron: StandardMaterial3D,
	mat_brass: StandardMaterial3D
) -> void:
	# Stormveil signature high-altitude walkable timber-and-iron crossbeam at Y = +8.2m!
	# Offset to Z = -2.15m so it clears the central pendulum wire at (0, y, 0) while offering
	# a dramatic close-up crossing facing the Ø3.8m Gare d'Orsay golden clock at Z = +5.85m.
	var beam_root := Node3D.new()
	beam_root.name = "StormveilHighBeamCatwalk_Y82"
	parent.add_child(beam_root)

	var main_span: float = 16.0
	var beam_z: float = -2.15
	var deck_w: float = 1.15
	_build_walkable_timber_iron_beam(
		beam_root,
		Vector3(-main_span * 0.5, HIGH_BEAM_Y, beam_z),
		Vector3(main_span * 0.5, HIGH_BEAM_Y, beam_z),
		deck_w,
		mat_oak,
		mat_walnut,
		mat_iron,
		mat_brass,
		"MainAtriumCrossbeam"
	)

	# Secondary T-spur beam leading north to the clerestory lookout perch (micro-path branch)
	_build_walkable_timber_iron_beam(
		beam_root,
		Vector3(0.0, HIGH_BEAM_Y, beam_z - deck_w * 0.45),
		Vector3(0.0, HIGH_BEAM_Y, -ROTUNDA_RADIUS + 0.35),
		0.95,
		mat_oak,
		mat_walnut,
		mat_iron,
		mat_brass,
		"NorthClerestorySpurBeam"
	)

	# End corbelled access ledges at West & East drum piers (Y = +8.2m)
	for side: float in [-1.0, 1.0]:
		var lx: float = side * (main_span * 0.5 - 0.35)
		_add_solid_box(beam_root, "BeamAccessLedge_%d" % int(side), Vector3(lx, HIGH_BEAM_Y - 0.12, beam_z), Vector3(1.5, 0.24, 2.2), mat_walnut)
		_add_box(beam_root, Vector3(0.24, 1.10, 0.24), Vector3(lx, HIGH_BEAM_Y - 0.72, beam_z), mat_iron, "LedgeCorbel_%d" % int(side), Vector3(0.0, 0.0, side * 0.42))
		var lantern: OmniLight3D = DetailKit.build_lighting_fixture(lights_parent, Vector3(lx, HIGH_BEAM_Y + 1.45, beam_z), "warm", false)
		if lantern != null:
			lantern.light_energy = 1.25
			lantern.omni_range = 7.5


# ---------------------------------------------------------------------------
# 2. Dress All 6 Buildings with 1900 Furniture, 3-Polarity Lights & Micro-Paths
# ---------------------------------------------------------------------------

static func dress_all_buildings(parent: Node3D, lights_root: Node3D, buildings: Array) -> int:
	if parent == null:
		return 0

	var dress_root := Node3D.new()
	dress_root.name = "CitadelV2InteriorDressRoot"
	parent.add_child(dress_root)

	var total_items: int = 0
	for idx: int in range(buildings.size()):
		var raw: Variant = buildings[idx]
		if not (raw is Dictionary):
			continue
		var b: Dictionary = raw as Dictionary
		var kind: String = _classify_building(b, idx)
		var b_center: Vector3 = _extract_center(b)
		var b_rot_y: float = _extract_rot_y(b, kind)
		var b_size: Vector3 = _extract_size(b)

		var b_node := Node3D.new()
		b_node.name = "InteriorDress_%s_%d" % [kind, idx]
		b_node.position = b_center
		b_node.rotation.y = b_rot_y
		dress_root.add_child(b_node)

		var b_lights := Node3D.new()
		b_lights.name = "InteriorLights_%s_%d" % [kind, idx]
		b_lights.position = b_center
		b_lights.rotation.y = b_rot_y
		if lights_root != null:
			lights_root.add_child(b_lights)
		else:
			b_node.add_child(b_lights)

		match kind:
			"A":
				total_items += _dress_building_a_concourse(b_node, b_lights, b_size)
			"B":
				total_items += _dress_building_b_cliff_guest_wing(b_node, b_lights, b_size)
			"C":
				total_items += _dress_building_c_rotunda_periphery(b_node, b_lights, b_size)
			"D":
				total_items += _dress_building_d_dining_terrace(b_node, b_lights, b_size)
			"E":
				total_items += _dress_building_e_lift_hub_and_archive(b_node, b_lights, b_size)
			_:
				total_items += _dress_building_f_service_viaduct_wing(b_node, b_lights, b_size)

	return total_items


# ---------------------------------------------------------------------------
# Building A — Grand Station Concourse (A 栋大站厅)
# ---------------------------------------------------------------------------

static func _dress_building_a_concourse(root: Node3D, lights_root: Node3D, b_size: Vector3) -> int:
	var count: int = 0
	var mat_carpet: StandardMaterial3D = FurnitureCatalog.material("leather_oxblood")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")

	var half_x: float = clampf(b_size.x * 0.42, 4.5, 9.0)
	var half_z: float = clampf(b_size.z * 0.44, 6.0, 12.0)
	var hall_h: float = clampf(b_size.y, 5.2, 8.5)

	# 1) Red carpet main axis with antique brass edging strips
	var runner_len: float = half_z * 1.85
	_add_box(root, Vector3(2.8, 0.03, runner_len), Vector3(0.0, 0.015, 0.0), mat_carpet, "ConcourseMainRedCarpet")
	for sx: float in [-1.44, 1.44]:
		_add_box(root, Vector3(0.08, 0.034, runner_len), Vector3(sx, 0.017, 0.0), mat_brass, "CarpetBrassTrim_%d" % int(signf(sx)))
	DetailKit.build_bordered_rug(root, Vector3(0.0, 0.0, -half_z * 0.55), Vector2(4.4, 3.2))
	count += 2

	# 2) Cast-iron colonnade flanking the red carpet axis
	var col_z_positions: Array[float] = [-half_z * 0.62, 0.0, half_z * 0.62]
	for cz: float in col_z_positions:
		for sx: float in [-3.1, 3.1]:
			DetailKit.build_cast_iron_column(root, Vector3(sx, 0.0, cz), hall_h)
			count += 1

	# 3) Brass luggage trolleys, waiting benches, concierge desk & potted plants
	DetailKit.build_luggage_trolley(root, Vector3(3.8, 0.0, -half_z * 0.32), -0.32)
	DetailKit.build_luggage_trolley(root, Vector3(-3.9, 0.0, half_z * 0.28), 0.24)
	count += 2

	var bench_z: Array[float] = [-half_z * 0.42, half_z * 0.42]
	for bz: float in bench_z:
		count += _spawn_furn(root, "recipe", "bench", Vector3(-4.1, 0.0, bz), PI * 0.5, Vector3(0.6, 0.65, 1.85))
		count += _spawn_furn(root, "recipe", "bench", Vector3(4.1, 0.0, bz), -PI * 0.5, Vector3(0.6, 0.65, 1.85))
	count += _spawn_furn(root, "recipe", "reception_desk", Vector3(4.2, 0.0, 0.0), -PI * 0.5, Vector3(0.95, 1.10, 2.2))
	count += _spawn_furn(root, "recipe", "banker_lamp", Vector3(4.2, 1.10, -0.45), -PI * 0.5, Vector3(0.30, 0.40, 0.30))
	count += _spawn_furn(root, "recipe", "floor_lamp", Vector3(-4.3, 0.0, -half_z * 0.72), 0.0, Vector3(0.42, 1.75, 0.42))
	count += _spawn_furn(root, "recipe", "floor_lamp", Vector3(4.3, 0.0, half_z * 0.72), 0.0, Vector3(0.42, 1.75, 0.42))
	count += _spawn_furn(root, "recipe", "potted_plant", Vector3(-2.4, 0.0, half_z * 0.78), 0.0, Vector3(0.65, 1.25, 0.65))
	count += _spawn_furn(root, "recipe", "potted_plant", Vector3(2.4, 0.0, half_z * 0.78), 0.0, Vector3(0.65, 1.25, 0.65))

	# 4) Gare d'Orsay glazed skylight ceiling bays overhead
	for sz: float in [-half_z * 0.45, half_z * 0.45]:
		DetailKit.build_orsay_skylight_ceiling(root, Vector3(0.0, hall_h, sz), Vector2(half_x * 2.0, half_z * 0.9), true)
		count += 1

	# 5) Secondary micro-path: Overhanging riveted girder gallery + walkable high timber beam + preview window
	DetailKit.build_gatehouse_overhang_gallery(root, 0.0, -half_z * 0.35, half_x * 1.85, F2_ELEVATION)
	_build_walkable_timber_iron_beam(
		root,
		Vector3(-half_x + 0.4, F2_ELEVATION - 0.15, half_z * 0.25),
		Vector3(half_x - 0.4, F2_ELEVATION - 0.15, half_z * 0.25),
		0.95,
		mat_oak,
		mat_walnut,
		mat_iron,
		mat_brass,
		"ConcourseHighBeam"
	)
	DetailKit.build_detailed_wall(
		root,
		Vector3(-half_x, 0.0, -2.0),
		Vector3(-half_x, 0.0, 2.0),
		F2_ELEVATION,
		F2_ELEVATION + 3.2,
		"window",
		"neutral"
	)
	count += 3

	# 6) Neutral & warm 3-polarity station lanterns
	for lz: float in [-half_z * 0.55, 0.0, half_z * 0.55]:
		var pol: String = "warm" if absf(lz) > 0.1 else "neutral"
		var l: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(0.0, hall_h - 0.32, lz), pol, true)
		if l != null:
			l.light_energy = 1.95 if pol == "warm" else 1.70
			l.omni_range = 12.5
			count += 1

	return count


# ---------------------------------------------------------------------------
# Building B — Cliffside Guest Wing (+18° rotation)
# Room 302 Warm Hearth Suite + Room 304 Cyan-Flame Observatory (with Hale!)
# ---------------------------------------------------------------------------

static func _dress_building_b_cliff_guest_wing(root: Node3D, lights_root: Node3D, b_size: Vector3) -> int:
	var count: int = 0
	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_oxblood: StandardMaterial3D = FurnitureCatalog.material("leather_oxblood")

	var suite_offset_x: float = clampf(b_size.x * 0.24, 3.2, 5.2)
	var pos_302 := Vector3(-suite_offset_x, 0.0, 0.0)
	var pos_304 := Vector3(suite_offset_x, 0.0, 0.0)

	# --- Room 302: Warm Hearth Suite ---
	DetailKit.build_hearth_alcove(root, pos_302 + Vector3(0.0, 0.0, -2.45), 0.0)
	DetailKit.build_bordered_rug(root, pos_302 + Vector3(0.0, 0.0, 0.15), Vector2(4.2, 3.6))
	count += 2
	count += _spawn_furn(root, "recipe", "bed_turned_down", pos_302 + Vector3(-1.75, 0.0, 1.25), 0.0, Vector3(1.6, 0.9, 2.1))
	count += _spawn_furn(root, "recipe", "bedside_cabinet", pos_302 + Vector3(-0.65, 0.0, 1.95), 0.0, Vector3(0.55, 0.72, 0.50))
	count += _spawn_furn(root, "recipe", "pedestal_desk", pos_302 + Vector3(1.55, 0.0, 1.10), -PI * 0.5, Vector3(1.5, 0.85, 0.85))
	count += _spawn_furn(root, "glb", "manor_chair", pos_302 + Vector3(0.85, 0.0, 1.10), -PI * 0.5 + 0.16, Vector3(0.6, 0.9, 0.6))
	count += _spawn_furn(root, "recipe", "banker_lamp", pos_302 + Vector3(1.55, 0.86, 0.95), 0.0, Vector3(0.30, 0.40, 0.30))
	count += _spawn_furn(root, "recipe", "book_stack", pos_302 + Vector3(1.60, 0.86, 1.40), 0.22, Vector3(0.35, 0.30, 0.35))
	count += _spawn_furn(root, "glb", "manor_chair", pos_302 + Vector3(-0.45, 0.0, -0.55), PI - 0.32, Vector3(0.6, 0.9, 0.6))
	count += _spawn_furn(root, "glb", "brass_candle_triple", pos_302 + Vector3(-0.52, 1.68, -2.55), 0.0, Vector3(0.25, 0.35, 0.25))
	count += _spawn_furn(root, "recipe", "bookshelf", pos_302 + Vector3(-2.35, 0.0, -1.35), PI * 0.5, Vector3(0.6, 2.3, 2.0))
	count += _spawn_furn(root, "recipe", "potted_plant", pos_302 + Vector3(1.85, 0.0, -1.95), 0.0, Vector3(0.6, 1.2, 0.6))

	for sx: float in [-1.50, 1.50]:
		var wsc: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, pos_302 + Vector3(sx, 2.05, -2.75), "warm", false)
		if wsc != null:
			wsc.light_energy = 1.15
			wsc.omni_range = 6.8
			count += 1
	var ceil_302: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, pos_302 + Vector3(0.0, 4.15, 0.0), "warm", true)
	if ceil_302 != null:
		ceil_302.light_energy = 1.35
		ceil_302.omni_range = 9.0
		count += 1

	# --- Room 304: Cyan-Flame Observatory + 6.5-Head Hale + Copper Pipe & Red Valve ---
	DetailKit.build_bordered_rug(root, pos_304 + Vector3(0.0, 0.0, -0.15), Vector2(4.4, 3.8))
	count += 1
	count += _spawn_furn(root, "recipe", "pedestal_desk", pos_304 + Vector3(-1.25, 0.0, -0.55), 0.14, Vector3(1.5, 0.85, 0.85))
	count += _spawn_furn(root, "recipe", "pocket_watch", pos_304 + Vector3(-1.02, 0.86, -0.42), 0.0, Vector3(0.20, 0.10, 0.20))
	count += _spawn_furn(root, "recipe", "book_stack", pos_304 + Vector3(-1.65, 0.86, -0.75), 0.25, Vector3(0.35, 0.30, 0.35))
	count += _spawn_furn(root, "recipe", "banker_lamp", pos_304 + Vector3(-1.48, 0.86, -0.32), -0.30, Vector3(0.30, 0.40, 0.30))
	count += _spawn_furn(root, "glb", "manor_chair", pos_304 + Vector3(-1.20, 0.0, 0.35), PI + 0.18, Vector3(0.6, 0.9, 0.6))
	count += _spawn_furn(root, "recipe", "chalkboard", pos_304 + Vector3(-1.15, 0.0, -2.55), 0.0, Vector3(1.6, 2.0, 0.25))
	count += _spawn_furn(root, "recipe", "bookshelf", pos_304 + Vector3(2.15, 0.0, -2.40), 0.0, Vector3(2.0, 2.3, 0.6))
	count += _spawn_furn(root, "recipe", "privacy_screen", pos_304 + Vector3(2.25, 0.0, 1.45), -0.45, Vector3(1.5, 1.9, 0.25))

	# 6.5-head Hale (Roster.attach) in 3/4 view reaching toward copper gas pipe & red valve
	var hale_host := Node3D.new()
	hale_host.name = "CompanionHale304"
	hale_host.position = pos_304 + Vector3(0.75, 0.0, -1.62)
	hale_host.rotation.y = -PI * 0.22
	root.add_child(hale_host)
	if not Roster.attach(hale_host, "hale"):
		_add_box(hale_host, Vector3(0.44, 1.78, 0.32), Vector3(0.0, 0.89, 0.0), mat_iron, "HaleFallbackSilhouette")
	_add_collider(hale_host, Vector3(0.55, 1.80, 0.55), Vector3(0.0, 0.90, 0.0), "HaleCol")
	count += 1

	# Vertical copper gas riser pipe + brass pressure gauge + red iron/oxblood wheel valve
	_build_copper_pipe_and_red_valve(root, pos_304 + Vector3(0.32, 0.0, -2.48), mat_brass, mat_iron, mat_oxblood)
	count += 1

	var cyan_sconce: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, pos_304 + Vector3(1.15, 2.05, -2.58), "cyan", false)
	if cyan_sconce != null:
		cyan_sconce.light_energy = 2.65
		cyan_sconce.omni_range = 8.2
		count += 1
	var ceil_304: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, pos_304 + Vector3(0.0, 4.15, 0.0), "cyan", true)
	if ceil_304 != null:
		ceil_304.light_energy = 1.45
		ceil_304.omni_range = 9.0
		count += 1

	# Secondary micro-path: Preview observation window between 302 & 304 + high walkable beam
	DetailKit.build_detailed_wall(root, Vector3(0.0, 0.0, -2.2), Vector3(0.0, 0.0, 2.2), 0.0, 4.2, "window", "cyan")
	_build_walkable_timber_iron_beam(
		root,
		pos_302 + Vector3(-1.8, 3.45, 2.1),
		pos_304 + Vector3(1.8, 3.45, 2.1),
		0.85,
		mat_oak,
		mat_walnut,
		mat_iron,
		mat_brass,
		"GuestWingLoftBeam"
	)
	count += 2

	return count


static func _build_copper_pipe_and_red_valve(
	parent: Node3D,
	base_pos: Vector3,
	mat_brass: StandardMaterial3D,
	mat_iron: StandardMaterial3D,
	mat_red_valve: StandardMaterial3D
) -> void:
	var p_root := Node3D.new()
	p_root.name = "CopperGasPipeAndRedValve304"
	p_root.position = base_pos
	parent.add_child(p_root)

	# Copper-brass vertical gas manifold pipe + mounting collars
	_add_cyl(p_root, 0.085, 3.85, Vector3(0.0, 1.925, 0.0), mat_brass, "CopperGasRiser", Vector3.ZERO, 16)
	for cy: float in [0.45, 1.85, 3.25]:
		_add_torus(p_root, 0.08, 0.125, Vector3(0.0, cy, 0.0), mat_iron, "PipeClamp_%d" % int(cy * 10.0))
	_add_collider(p_root, Vector3(0.22, 3.85, 0.22), Vector3(0.0, 1.925, 0.0), "CopperPipeCol")

	# Red handwheel valve at chest height (Y = 1.36m)
	var valve_pos := Vector3(0.0, 1.36, 0.18)
	_add_cyl(p_root, 0.038, 0.22, Vector3(0.0, 1.36, 0.08), mat_brass, "ValveStem", Vector3(PI * 0.5, 0.0, 0.0), 10)
	_add_torus(p_root, 0.14, 0.20, valve_pos, mat_red_valve, "RedValveWheel", Vector3(PI * 0.5, 0.0, 0.0))
	for si: int in range(4):
		var sa: float = float(si) * (PI * 0.25)
		_add_box(p_root, Vector3(0.34, 0.032, 0.032), valve_pos, mat_red_valve, "ValveSpoke_%d" % si, Vector3(0.0, 0.0, sa))


# ---------------------------------------------------------------------------
# Building C — Central Rotunda Periphery (F1 Alcoves & Reading Nooks)
# ---------------------------------------------------------------------------

static func _dress_building_c_rotunda_periphery(root: Node3D, lights_root: Node3D, _b_size: Vector3) -> int:
	var count: int = 0
	# Perimeter waiting benches, reading stands & warm sconces around the F1 rotunda ring
	var ring_r: float = 6.85
	for i: int in range(4):
		var ang: float = float(i) * (PI * 0.5) + (PI * 0.25)
		var pos := Vector3(cos(ang) * ring_r, 0.0, sin(ang) * ring_r)
		count += _spawn_furn(root, "recipe", "bench", pos, -ang + PI * 0.5, Vector3(1.8, 0.65, 0.6))
		var plant_ang: float = ang + 0.24
		count += _spawn_furn(root, "recipe", "potted_plant", Vector3(cos(plant_ang) * (ring_r + 0.35), 0.0, sin(plant_ang) * (ring_r + 0.35)), 0.0, Vector3(0.6, 1.2, 0.6))
		var l: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(cos(ang) * (ring_r + 0.4), 3.1, sin(ang) * (ring_r + 0.4)), "warm", false)
		if l != null:
			l.light_energy = 1.30
			l.omni_range = 8.0
			count += 1

	# F2 gallery reading tables overlooking the pendulum void
	count += _spawn_furn(root, "recipe", "pedestal_desk", Vector3(-6.6, F2_ELEVATION, 0.0), PI * 0.5, Vector3(0.85, 0.85, 1.5))
	count += _spawn_furn(root, "recipe", "banker_lamp", Vector3(-6.6, F2_ELEVATION + 0.86, 0.3), PI * 0.5, Vector3(0.30, 0.40, 0.30))
	count += _spawn_furn(root, "recipe", "bookshelf", Vector3(6.9, F2_ELEVATION, -3.2), -PI * 0.5, Vector3(0.6, 2.3, 2.0))
	return count


# ---------------------------------------------------------------------------
# Building D — Stepped Terrace Dining Salon (-14° rotation)
# ---------------------------------------------------------------------------

static func _dress_building_d_dining_terrace(root: Node3D, lights_root: Node3D, b_size: Vector3) -> int:
	var count: int = 0
	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")

	var half_x: float = clampf(b_size.x * 0.42, 4.2, 8.0)
	var half_z: float = clampf(b_size.z * 0.44, 5.5, 10.5)

	# 1) Hearth alcove + bordered oxblood carpet runner along banquet gallery
	DetailKit.build_hearth_alcove(root, Vector3(-half_x * 0.65, 0.0, -half_z * 0.72), PI * 0.25)
	DetailKit.build_bordered_rug(root, Vector3(0.0, 0.0, 0.0), Vector2(3.8, half_z * 1.45))
	count += 2

	# 2) Long banquet tables + organically scattered chairs + triple brass candelabra + green banker lamps
	var table_z: Array[float] = [-2.2, 0.0, 2.2]
	for tz: float in table_z:
		count += _spawn_furn(root, "glb", "manor_table_long", Vector3(0.0, 0.0, tz), 0.0, Vector3(1.15, 0.82, 2.05))
	for ci: int in range(6):
		var cz: float = -3.0 + float(ci) * 1.22
		var wobble_l: float = (float(ci % 3) - 1.0) * 0.15
		var wobble_r: float = (0.34 if (ci == 2 or ci == 4) else -0.10)
		var pull_out: float = 0.24 if ci == 2 else 0.0
		count += _spawn_furn(root, "glb", "manor_chair", Vector3(0.95, 0.0, cz), -PI * 0.5 + wobble_l, Vector3(0.55, 0.88, 0.55))
		count += _spawn_furn(root, "glb", "manor_chair", Vector3(-0.95 - pull_out, 0.0, cz), PI * 0.5 + wobble_r, Vector3(0.55, 0.88, 0.55))

	# Tabletop 1900 centerpieces: triple brass candlesticks & green-shaded banker lamps
	count += _spawn_furn(root, "glb", "brass_candle_triple", Vector3(0.0, 0.82, -2.35), 0.0, Vector3(0.28, 0.42, 0.28))
	count += _spawn_furn(root, "recipe", "banker_lamp", Vector3(0.0, 0.82, -0.85), 0.12, Vector3(0.30, 0.40, 0.30))
	count += _spawn_furn(root, "glb", "brass_candle_triple", Vector3(0.0, 0.82, 0.65), 0.25, Vector3(0.28, 0.42, 0.28))
	count += _spawn_furn(root, "recipe", "banker_lamp", Vector3(0.0, 0.82, 2.15), -0.18, Vector3(0.30, 0.40, 0.30))

	# Sideboard, crockery shelf, privacy screen, floor lamp & potted plants
	count += _spawn_furn(root, "recipe", "crockery_shelf", Vector3(-half_x + 0.65, 0.0, 1.4), PI * 0.5, Vector3(0.55, 2.05, 1.45))
	count += _spawn_furn(root, "recipe", "privacy_screen", Vector3(-half_x + 1.1, 0.0, -half_z * 0.35), 0.42, Vector3(1.5, 1.9, 0.25))
	count += _spawn_furn(root, "recipe", "floor_lamp", Vector3(-half_x + 0.9, 0.0, half_z * 0.68), 0.0, Vector3(0.42, 1.75, 0.42))
	count += _spawn_furn(root, "recipe", "potted_plant", Vector3(half_x - 0.95, 0.0, -half_z * 0.72), 0.0, Vector3(0.60, 1.25, 0.60))
	count += _spawn_furn(root, "recipe", "potted_plant", Vector3(half_x - 0.95, 0.0, half_z * 0.72), 0.0, Vector3(0.60, 1.25, 0.60))

	# 3) Open terrace balustrade overlooking the rail chasm (+X chasm edge)
	DetailKit.build_terrace_balcony_wall(
		root,
		Vector3(half_x, 0.0, -half_z * 0.85),
		Vector3(half_x, 0.0, half_z * 0.85),
		-1.5,
		0.0,
		4.5
	)
	count += 1

	# 4) Secondary micro-path: Overhead walkable timber ceiling beam above the banquet hall
	_build_walkable_timber_iron_beam(
		root,
		Vector3(-half_x + 0.4, 3.75, -1.8),
		Vector3(half_x - 0.4, 3.75, -1.8),
		0.85,
		mat_oak,
		mat_walnut,
		mat_iron,
		mat_brass,
		"DiningHallRafterBeam"
	)
	count += 1

	# 5) Warm 2700K-3000K banquet sconces & pendant lanterns
	for wz: float in [-2.6, 0.0, 2.6]:
		var dsc: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(-half_x + 0.28, 2.25, wz), "warm", false)
		if dsc != null:
			dsc.light_energy = 1.25
			dsc.omni_range = 6.5
			count += 1
	for lz: float in [-2.2, 2.2]:
		var pend_l: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(0.0, 4.15, lz), "warm", true)
		if pend_l != null:
			pend_l.light_energy = 1.75
			pend_l.omni_range = 10.5
			count += 1

	return count


# ---------------------------------------------------------------------------
# Building E — Lift Safe Hub & Clocktower Archive (with Hidden Under-Stair Alcove!)
# ---------------------------------------------------------------------------

static func _dress_building_e_lift_hub_and_archive(root: Node3D, lights_root: Node3D, b_size: Vector3) -> int:
	var count: int = 0
	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_slate: StandardMaterial3D = FurnitureCatalog.material("slate_honed")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")
	var mat_carpet: StandardMaterial3D = FurnitureCatalog.material("leather_oxblood")

	var half_x: float = clampf(b_size.x * 0.42, 4.2, 7.5)
	var half_z: float = clampf(b_size.z * 0.42, 4.2, 7.5)

	# 1) Warm Hearth Sanctuary (Liftside Safe Hub)
	var hub_pos := Vector3(-half_x * 0.42, 0.0, half_z * 0.36)
	DetailKit.build_hearth_alcove(root, hub_pos + Vector3(-1.35, 0.0, 1.35), PI * 0.75)
	DetailKit.build_bordered_rug(root, hub_pos, Vector2(3.8, 3.6))
	count += 2
	count += _spawn_furn(root, "recipe", "bench", hub_pos + Vector3(1.15, 0.0, 1.10), -0.35, Vector3(1.8, 0.65, 0.60))
	count += _spawn_furn(root, "glb", "brass_candle_triple", hub_pos + Vector3(-1.35, 1.68, 1.25), 0.0, Vector3(0.28, 0.40, 0.28))
	count += _spawn_furn(root, "recipe", "reception_desk", hub_pos + Vector3(0.65, 0.0, -1.45), 0.0, Vector3(2.2, 1.1, 0.9))

	for sx: float in [-1.45, 1.45]:
		var lsc: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, hub_pos + Vector3(sx, 2.20, -2.45), "warm", false)
		if lsc != null:
			lsc.light_energy = 1.40
			lsc.omni_range = 7.2
			count += 1

	# 2) Clocktower Archive: flanking bookshelves, archive chalkboard, study desk & volumes
	var arch_pos := Vector3(half_x * 0.42, 0.0, -half_z * 0.32)
	DetailKit.build_bordered_rug(root, arch_pos, Vector2(3.6, 3.8))
	count += 1
	count += _spawn_furn(root, "recipe", "bookshelf", arch_pos + Vector3(-1.95, 0.0, -1.2), PI * 0.5, Vector3(0.6, 2.3, 2.0))
	count += _spawn_furn(root, "recipe", "bookshelf", arch_pos + Vector3(1.95, 0.0, -1.2), -PI * 0.5, Vector3(0.6, 2.3, 2.0))
	count += _spawn_furn(root, "recipe", "chalkboard", arch_pos + Vector3(0.0, 0.0, -2.35), 0.0, Vector3(1.6, 2.0, 0.25))
	count += _spawn_furn(root, "recipe", "pedestal_desk", arch_pos + Vector3(0.0, 0.0, 0.95), 0.0, Vector3(1.5, 0.85, 0.85))
	count += _spawn_furn(root, "recipe", "high_back_chair", arch_pos + Vector3(0.0, 0.0, 1.75), PI, Vector3(0.65, 1.15, 0.65))
	count += _spawn_furn(root, "recipe", "book_stack", arch_pos + Vector3(0.42, 0.86, 0.90), 0.20, Vector3(0.35, 0.30, 0.35))
	count += _spawn_furn(root, "recipe", "inkwell_quill", arch_pos + Vector3(-0.35, 0.86, 0.85), 0.0, Vector3(0.18, 0.16, 0.18))
	count += _spawn_furn(root, "recipe", "loose_papers", arch_pos + Vector3(0.05, 0.86, 1.05), 0.12, Vector3(0.30, 0.06, 0.25))
	count += _spawn_furn(root, "recipe", "banker_lamp", arch_pos + Vector3(-0.55, 0.86, 1.05), -0.25, Vector3(0.30, 0.40, 0.30))

	var arch_light: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, arch_pos + Vector3(0.0, 4.15, 0.0), "neutral", true)
	if arch_light != null:
		arch_light.light_energy = 1.55
		arch_light.omni_range = 9.5
		count += 1

	# 3) Stormveil Hidden Under-Stair Alcove Secret Passage!
	var stair_start := Vector3(-half_x * 0.55, 0.0, -half_z * 0.78)
	var stair_end := Vector3(half_x * 0.25, F2_ELEVATION, -half_z * 0.78)
	DetailKit.build_split_stair(root, stair_start, stair_end, 1.95)
	count += 1

	count += _build_under_stair_secret_alcove(
		root,
		lights_root,
		Vector3(half_x * 0.05, 0.0, -half_z * 0.78),
		mat_oak,
		mat_walnut,
		mat_slate,
		mat_brass,
		mat_carpet
	)

	# 4) Preview observation window overlooking the archive from F2 landing
	DetailKit.build_detailed_wall(
		root,
		Vector3(-1.8, 0.0, -half_z),
		Vector3(1.8, 0.0, -half_z),
		F2_ELEVATION,
		F2_ELEVATION + 3.2,
		"window",
		"warm"
	)
	count += 1

	return count


static func _build_under_stair_secret_alcove(
	parent: Node3D,
	lights_root: Node3D,
	alcove_pos: Vector3,
	mat_oak: StandardMaterial3D,
	mat_walnut: StandardMaterial3D,
	mat_slate: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	mat_carpet: StandardMaterial3D
) -> int:
	var alcove := Node3D.new()
	alcove.name = "UnderStairSecretAlcovePassage"
	alcove.position = alcove_pos
	parent.add_child(alcove)

	var count: int = 0
	# Recessed walnut portal frame tucked neatly under the upper half of the staircase (2.1m clear height)
	for side: float in [-0.88, 0.88]:
		_add_solid_box(alcove, "AlcoveJamb_%d" % int(signf(side)), Vector3(side, 1.05, 0.92), Vector3(0.18, 2.10, 0.24), mat_walnut)
	_add_solid_box(alcove, "AlcoveLintel", Vector3(0.0, 2.12, 0.92), Vector3(1.96, 0.16, 0.26), mat_walnut)
	_add_box(alcove, Vector3(1.88, 0.04, 0.28), Vector3(0.0, 2.04, 0.92), mat_brass, "AlcoveLintelBrassTrim")

	# Secret passage slate floor runner & hidden wainscot interior walls
	_add_box(alcove, Vector3(1.60, 0.04, 2.40), Vector3(0.0, 0.02, -0.15), mat_slate, "AlcoveSlateFloor")
	_add_box(alcove, Vector3(0.95, 0.045, 2.15), Vector3(0.0, 0.024, -0.15), mat_carpet, "AlcoveSecretRunner")
	_add_solid_box(alcove, "AlcoveBackWall", Vector3(0.0, 1.05, -1.32), Vector3(1.86, 2.10, 0.18), mat_oak)

	# Hidden cache props inside the under-stair alcove
	count += _spawn_furn(alcove, "glb", "manor_chest", Vector3(-0.32, 0.04, -0.65), 0.18, Vector3(0.95, 0.65, 0.62))
	count += _spawn_furn(alcove, "glb", "supply_crates", Vector3(0.45, 0.04, -0.82), -0.25, Vector3(0.75, 0.72, 0.75))
	count += _spawn_furn(alcove, "recipe", "caged_lamp", Vector3(0.0, 1.85, -0.45), 0.0, Vector3(0.24, 0.34, 0.24))

	# Subtle warm-cyan beckoning micro-light drawing observant players into the secret alcove
	var secret_l := OmniLight3D.new()
	secret_l.name = "UnderStairAlcoveBeacon"
	secret_l.position = alcove_pos + Vector3(0.0, 1.55, -0.25)
	secret_l.light_color = Color("5ae0d8")
	secret_l.light_energy = 1.35
	secret_l.omni_range = 5.4
	secret_l.omni_attenuation = 1.65
	lights_root.add_child(secret_l)
	count += 1

	return count


# ---------------------------------------------------------------------------
# Building F — Service / Boiler / Viaduct Connector Wing (6th Building)
# ---------------------------------------------------------------------------

static func _dress_building_f_service_viaduct_wing(root: Node3D, lights_root: Node3D, b_size: Vector3) -> int:
	var count: int = 0
	var mat_oak: StandardMaterial3D = FurnitureCatalog.material("oak_aged")
	var mat_walnut: StandardMaterial3D = FurnitureCatalog.material("walnut_varnish")
	var mat_iron: StandardMaterial3D = FurnitureCatalog.material("iron_wrought")
	var mat_brass: StandardMaterial3D = FurnitureCatalog.material("brass_antique")

	var half_x: float = clampf(b_size.x * 0.40, 3.8, 7.0)
	var half_z: float = clampf(b_size.z * 0.40, 3.8, 7.0)

	count += _spawn_furn(root, "recipe", "work_counter", Vector3(-half_x * 0.55, 0.0, -half_z * 0.45), 0.0, Vector3(1.8, 0.95, 0.8))
	count += _spawn_furn(root, "recipe", "stove", Vector3(half_x * 0.55, 0.0, -half_z * 0.50), 0.0, Vector3(1.1, 1.2, 0.9))
	count += _spawn_furn(root, "glb", "supply_crates", Vector3(half_x * 0.48, 0.0, half_z * 0.45), 0.30, Vector3(1.1, 1.0, 1.1))
	count += _spawn_furn(root, "glb", "manor_chest", Vector3(-half_x * 0.52, 0.0, half_z * 0.48), -0.18, Vector3(1.0, 0.70, 0.65))
	count += _spawn_furn(root, "recipe", "schematic", Vector3(-half_x * 0.55, 0.96, -half_z * 0.45), 0.0, Vector3(0.50, 0.05, 0.40))

	# High walkable service timber beam + preview window
	_build_walkable_timber_iron_beam(
		root,
		Vector3(-half_x + 0.3, 3.55, 0.0),
		Vector3(half_x - 0.3, 3.55, 0.0),
		0.90,
		mat_oak,
		mat_walnut,
		mat_iron,
		mat_brass,
		"ServiceWingCrossbeam"
	)
	DetailKit.build_detailed_wall(root, Vector3(0.0, 0.0, -half_z), Vector3(2.8, 0.0, -half_z), 0.0, 4.0, "window", "cyan")
	count += 2

	var l_cyan: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(0.0, 3.95, 0.0), "cyan", true)
	if l_cyan != null:
		l_cyan.light_energy = 1.65
		l_cyan.omni_range = 10.0
		count += 1
	return count


# ---------------------------------------------------------------------------
# Shared Secondary Micro-Path Builder: Walkable Timber-and-Iron Crossbeam
# ---------------------------------------------------------------------------

static func _build_walkable_timber_iron_beam(
	parent: Node3D,
	start_pos: Vector3,
	end_pos: Vector3,
	width: float,
	mat_oak: StandardMaterial3D,
	mat_walnut: StandardMaterial3D,
	mat_iron: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	beam_name: String
) -> void:
	var delta: Vector3 = end_pos - start_pos
	var span: float = Vector2(delta.x, delta.z).length()
	if span < 0.5:
		return

	var beam := Node3D.new()
	beam.name = beam_name
	beam.position = (start_pos + end_pos) * 0.5
	beam.rotation.y = atan2(-delta.z, delta.x)
	parent.add_child(beam)

	# Heavy oak top planks flush with Y = 0.0 (exact walkable elevation)
	_add_box(beam, Vector3(span, 0.14, width), Vector3(0.0, -0.07, 0.0), mat_oak, "OakDeckPlanks")
	# Flanking walnut stringer rails & low safety kick-curbs
	for side: float in [-1.0, 1.0]:
		var sz: float = side * (width * 0.5 - 0.05)
		_add_box(beam, Vector3(span, 0.24, 0.10), Vector3(0.0, -0.14, sz), mat_walnut, "WalnutStringer_%d" % int(side))
		_add_box(beam, Vector3(span, 0.08, 0.06), Vector3(0.0, 0.04, sz), mat_brass, "KickCurb_%d" % int(side))

	# Underside riveted wrought-iron girder & transverse ribs
	_add_box(beam, Vector3(span, 0.28, width * 0.42), Vector3(0.0, -0.30, 0.0), mat_iron, "UndersideIronGirder")
	var rib_n: int = maxi(2, int(floor(span / 2.2)))
	for ri: int in range(rib_n + 1):
		var rx: float = -span * 0.5 + span * (float(ri) / float(rib_n))
		_add_box(beam, Vector3(0.10, 0.34, width + 0.06), Vector3(rx, -0.24, 0.0), mat_iron, "CrossRib_%d" % ri)
		_add_cyl(beam, 0.028, width + 0.10, Vector3(rx, -0.14, 0.0), mat_brass, "RivetBolt_%d" % ri, Vector3(PI * 0.5, 0.0, 0.0), 8)

	# Solid Layer-1 walkable StaticBody3D collider flush with top of oak planks
	_add_collider(beam, Vector3(span, 0.24, width), Vector3(0.0, -0.12, 0.0), "HighBeamWalkCol")


# ---------------------------------------------------------------------------
# Building Metadata Extraction Helpers
# ---------------------------------------------------------------------------

static func _classify_building(b: Dictionary, idx: int) -> String:
	var raw_id: String = ""
	for k: String in ["code", "id", "building_id", "wing", "name", "role"]:
		if b.has(k):
			raw_id += " " + str(b[k]).to_lower()
	raw_id = raw_id.strip_edges()

	if raw_id == "a" or raw_id.contains("building_a") or raw_id.contains("wing_a") or raw_id.contains("gatehouse") or raw_id.contains("concourse") or raw_id.contains("station"):
		return "A"
	if raw_id == "b" or raw_id.contains("building_b") or raw_id.contains("wing_b") or raw_id.contains("guest") or raw_id.contains("cliff") or raw_id.contains("302") or raw_id.contains("304"):
		return "B"
	if raw_id == "c" or raw_id.contains("building_c") or raw_id.contains("wing_c") or raw_id.contains("rotunda") or raw_id.contains("atrium") or raw_id.contains("dome"):
		return "C"
	if raw_id == "d" or raw_id.contains("building_d") or raw_id.contains("wing_d") or raw_id.contains("dining") or raw_id.contains("terrace") or raw_id.contains("restaurant"):
		return "D"
	if raw_id == "e" or raw_id.contains("building_e") or raw_id.contains("wing_e") or raw_id.contains("lift") or raw_id.contains("archive") or raw_id.contains("clocktower") or raw_id.contains("hub"):
		return "E"
	if raw_id == "f" or raw_id.contains("building_f") or raw_id.contains("wing_f") or raw_id.contains("boiler") or raw_id.contains("viaduct") or raw_id.contains("service"):
		return "F"

	var fallback: Array[String] = ["A", "B", "C", "D", "E", "F"]
	return fallback[idx % fallback.size()]


static func _extract_center(b: Dictionary) -> Vector3:
	for k: String in ["center", "origin", "pos", "position"]:
		if b.has(k) and b[k] is Vector3:
			return b[k] as Vector3
	var cx: float = float(b.get("x", 0.0))
	var cy: float = float(b.get("floor_y", b.get("y", 0.0)))
	var cz: float = float(b.get("z", 0.0))
	return Vector3(cx, cy, cz)


static func _extract_rot_y(b: Dictionary, kind: String) -> float:
	for k: String in ["rot_deg", "yaw_deg", "rotation_deg"]:
		if b.has(k):
			return deg_to_rad(float(b[k]))
	for k: String in ["rot_y", "yaw", "rotation_y"]:
		if b.has(k):
			var v: float = float(b[k])
			if absf(v) > TAU:
				return deg_to_rad(v)
			return v
	if kind == "B":
		return deg_to_rad(18.0)
	if kind == "D":
		return deg_to_rad(-14.0)
	return 0.0


static func _extract_size(b: Dictionary) -> Vector3:
	if b.has("size") and b["size"] is Vector3:
		return b["size"] as Vector3
	if b.has("footprint") and b["footprint"] is Vector2:
		var fp: Vector2 = b["footprint"] as Vector2
		return Vector3(fp.x, float(b.get("height", 6.5)), fp.y)
	return Vector3(
		float(b.get("width", 14.0)),
		float(b.get("height", 6.5)),
		float(b.get("depth", 16.0))
	)


# ---------------------------------------------------------------------------
# Primitive, Collider & Furniture Spawn Helpers (Layer-1 Guaranteed)
# ---------------------------------------------------------------------------

static func _spawn_furn(parent: Node3D, kind: String, cid: String, pos: Vector3, yaw: float, col_sz: Vector3) -> int:
	var n: Node3D = null
	if kind == "glb":
		n = FurnitureCatalog.spawn_glb(parent, cid, pos, yaw, 0.85, "")
	else:
		n = FurnitureCatalog.spawn_recipe(parent, cid, pos, yaw, {}, "")
	if n == null:
		return 0
	var body := StaticBody3D.new()
	body.name = "Col_" + cid
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos + Vector3(0.0, col_sz.y * 0.5, 0.0)
	body.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = col_sz
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return 1


static func _make_emissive_mat(albedo: Color, emission_col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.26
	m.emission_enabled = true
	m.emission = emission_col
	m.emission_energy_multiplier = energy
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
	mesh.rings = 28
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


static func _add_solid_box(parent: Node3D, n: String, center: Vector3, sz: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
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
