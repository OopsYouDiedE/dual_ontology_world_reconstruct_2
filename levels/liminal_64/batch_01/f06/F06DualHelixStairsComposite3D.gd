@tool
class_name F06DualHelixStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋（S08-06，16×36×16m）复合建筑构件：
## 1) 同心双螺旋石梯（层间净高 3.4m >= 2.2m，坡度严格 <= 24 deg）：
##    - 内螺旋勤务石坡（r = 1.9..3.3m，宽 1.4m，E0 0m -> E3 +28m，7 圈，板厚 0.60m + 砖石牛腿 + 全碰撞体）
##    - 外螺旋悬挑防浪步道（r = 5.2..6.6m，宽 1.4m，+4m -> +28m，6 圈，底面全配花岗岩牛腿托架与拱托，
##      每 180 deg 设拱窗互通石坎；变体 B/C 展示 2.3m 风化断口并在内侧保留零跳跃切内螺旋拱口）
## 2) E-1 (-4.0m) 1.8m 宽环形防波堤承接台阶 + 洞库返 E0 18 deg 落地石坡（零落海软锁）。

const F06Materials := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

const TOWER_CENTER: Vector3 = Vector3(8.0, 0.0, 8.0)
const INNER_R0: float = 1.9    # leaves a 0.8m gap to the r = 1.08m hoist column so a walker never wedges against it
const INNER_R1: float = 3.3    # width = 1.4m; E2 ring starts at r = 3.55m
const OUTER_R0: float = 5.2
const OUTER_R1: float = 6.6    # width = 1.4m
const SEGS_PER_TURN: int = 12
const RISE_PER_TURN: float = 4.0

@export_enum("A_Canonical", "B_ShutterTideW3", "C_FogHornLock") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F06DualHelixStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_granite := F06Materials.wet_granite_step()
	var m_wall := F06Materials.limewash_wall()
	var m_sill := F06Materials.salt_limestone_sill()
	var m_iron := F06Materials.salt_cast_iron()
	var m_brass := F06Materials.brass_lens_gear()
	var m_salt := F06Materials.sea_salt_crust()
	var m_lantern := F06Materials.porcelain_lantern()

	# ── 1. E-1 (-4.0m) annular breakwater catch steps & 18 deg cavern return ramp to E0 ──
	_build_breakwater_and_cavern_ramp(root, m_granite, m_sill, m_iron, m_brass, m_salt)

	# ── 2. Inner service stone spiral (r = 1.9..3.3m, E0 0m -> E3 +28m, 0.60m thick) ──
	_build_inner_helix(root, m_granite, m_wall, m_sill, m_brass, m_lantern)

	# ── 3. Outer cantilevered sea-spray helix (r = 5.2..6.6m, +4m -> +28m) + 180 deg crossovers ──
	var with_weathered_gaps: bool = (variant_mode == 1 or variant_mode == 2)
	_build_outer_helix_and_crossovers(root, with_weathered_gaps, m_granite, m_sill, m_iron, m_brass, m_salt)

	# ── 4. Variant-specific structural additions ──
	if variant_mode == 1:
		_build_variant_b_tidal_sluice_spurs(root, m_granite, m_iron, m_brass, m_lantern)
	elif variant_mode == 2:
		_build_variant_c_fog_horn_terrace(root, m_granite, m_sill, m_iron, m_brass, m_salt)


# ==============================================================================
# 1. E-1 (-4.0m) ANNULAR BREAKWATER CATCH STEPS & 18 DEG CAVERN RETURN RAMP
# ==============================================================================
func _build_breakwater_and_cavern_ramp(
	parent: Node3D,
	m_granite: Material,
	m_sill: Material,
	m_iron: Material,
	m_brass: Material,
	m_salt: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "Em1_BreakwaterAndCavernRamp"
	parent.add_child(grp)

	var d_theta: float = TAU / float(SEGS_PER_TURN)
	var r_bw_in: float = 5.2
	var r_bw_out: float = 7.4  # 2.2m >= 1.8m wide breakwater catch apron
	var r_mid: float = 0.5 * (r_bw_in + r_bw_out)

	# Grounded stepped granite breakwater ring (-4.0m -> -3.2m) with sea-guard outer wall
	for i in range(SEGS_PER_TURN):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var base_m := _make_helical_prism_mesh(r_bw_in, r_bw_out, a0, a1, -4.0, -3.2, -4.0, -3.2)
		_add_mesh_node(grp, "BreakwaterStep_%02d" % i, base_m, TOWER_CENTER, Vector3.ZERO, m_granite, true)
		var salt_m := _make_helical_prism_mesh(r_bw_out - 0.24, r_bw_out, a0, a1, -3.2, -3.02, -3.2, -3.02)
		_add_mesh_node(grp, "SaltRim_%02d" % i, salt_m, TOWER_CENTER, Vector3.ZERO, m_salt, false)

		var chord: float = 2.0 * r_mid * sin(d_theta * 0.5) * 1.05
		var p_mid := TOWER_CENTER + Vector3(cos(am) * r_mid, -3.6, sin(am) * r_mid)
		_add_static_box(grp, "Col_Breakwater_%02d" % i, p_mid, Vector3(r_bw_out - r_bw_in, 0.80, chord), Vector3(0.0, -am, 0.0))

		# Anti-fall-into-sea outer iron railing + solid curb collider
		var p0 := TOWER_CENTER + Vector3(cos(a0) * (r_bw_out - 0.12), -3.2, sin(a0) * (r_bw_out - 0.12))
		var p1 := TOWER_CENTER + Vector3(cos(a1) * (r_bw_out - 0.12), -3.2, sin(a1) * (r_bw_out - 0.12))
		_add_strut_between(grp, "SeaGuardRail_%02d" % i, p0 + Vector3(0.0, 1.05, 0.0), p1 + Vector3(0.0, 1.05, 0.0), 0.08, 0.08, m_iron)
		_add_static_box(grp, "Col_SeaGuard_%02d" % i, 0.5 * (p0 + p1) + Vector3(0.0, 0.55, 0.0), Vector3(0.18, 1.10, p0.distance_to(p1)), Vector3(0.0, -am, 0.0))

	# Continuous 17.3 deg cavern stone return ramp from E-1 (-3.2m) up to E0 (0.0m) vestibule
	# Spans 4 segments (120 deg) at r_mid = 5.9m -> arc = 12.35m, dy = 3.2m -> slope = 14.53 deg <= 20 deg!
	var ramp_segs: int = 4
	var dy_r: float = 3.2 / float(ramp_segs)
	for s in range(ramp_segs):
		var a0: float = float(s) * d_theta
		var a1: float = float(s + 1) * d_theta
		var y0: float = -3.2 + float(s) * dy_r
		var y1: float = -3.2 + float(s + 1) * dy_r
		# Solid grounded masonry spandrel ramp down to -4.0m
		var rm := _make_helical_prism_mesh(5.2, 7.0, a0, a1, -4.0, y0, -4.0, y1)
		_add_mesh_node(grp, "CavernRamp_%02d" % s, rm, TOWER_CENTER, Vector3.ZERO, m_granite, true)
		var sm := _make_helical_prism_mesh(6.8, 7.0, a0, a1, y0 - 0.06, y0 + 0.04, y1 - 0.06, y1 + 0.04)
		_add_mesh_node(grp, "CavernRampEdge_%02d" % s, sm, TOWER_CENTER, Vector3.ZERO, m_sill, false)
		var pm0 := TOWER_CENTER + Vector3(cos(a0) * 6.1, y0 - 0.25, sin(a0) * 6.1)
		var pm1 := TOWER_CENTER + Vector3(cos(a1) * 6.1, y1 - 0.25, sin(a1) * 6.1)
		_add_static_ramp_between(grp, "Col_CavernRamp_%02d" % s, pm0, pm1, 1.8, 0.50)
		_add_strut_between(grp, "CavernRail_%02d" % s, pm0 + Vector3(0.0, 1.25, 0.0), pm1 + Vector3(0.0, 1.25, 0.0), 0.06, 0.06, m_brass)


# ==============================================================================
# 2. INNER SERVICE STONE SPIRAL (r = 1.9..3.3m, E0 0m -> E3 +28m, 7 TURNS)
# ==============================================================================
func _build_inner_helix(
	parent: Node3D,
	m_granite: Material,
	m_wall: Material,
	m_sill: Material,
	m_brass: Material,
	m_lantern: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "InnerServiceHelix_0m_to_28m"
	parent.add_child(grp)

	# 7 full turns: 0.0m -> +28.0m (4.0m rise per turn, 3.4m vertical headroom >= 2.2m)
	# Centerline r = 2.6m -> slope = 13.8 deg; inner edge r = 1.9m -> slope = 18.5 deg <= 24 deg!
	var total_segs: int = SEGS_PER_TURN * 7
	var dy_seg: float = RISE_PER_TURN / float(SEGS_PER_TURN)
	var d_theta: float = TAU / float(SEGS_PER_TURN)
	var r_mid: float = 0.5 * (INNER_R0 + INNER_R1)
	var rad_w: float = INNER_R1 - INNER_R0  # 1.4m
	var slab_t: float = 0.60

	# Four continuous inner hoist-shaft masonry piers grounding the inner helix (-4m -> +28m)
	for k in range(4):
		var pa: float = float(k) * PI * 0.5
		var pos := TOWER_CENTER + Vector3(cos(pa) * (INNER_R0 - 0.22), 12.0, sin(pa) * (INNER_R0 - 0.22))
		_add_box_mesh(grp, "InnerHoistPier_%d" % k, pos, Vector3(0.44, 32.0, 0.44), Vector3(0.0, -pa, 0.0), m_wall)

	for s in range(total_segs):
		var a0: float = float(s) * d_theta
		var a1: float = float(s + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var y0: float = float(s) * dy_seg
		var y1: float = float(s + 1) * dy_seg
		var ym: float = 0.5 * (y0 + y1)

		var sn := Node3D.new()
		sn.name = "InSeg_%03d" % s
		grp.add_child(sn)

		# 0.16m wet granite step deck + 0.44m limewash stone vault soffit = 0.60m total thickness
		var dm := _make_helical_prism_mesh(INNER_R0, INNER_R1, a0, a1, y0 - 0.16, y0, y1 - 0.16, y1)
		_add_mesh_node(sn, "StepDeck", dm, TOWER_CENTER, Vector3.ZERO, m_granite, true)
		var vm := _make_helical_prism_mesh(INNER_R0, INNER_R1, a0, a1, y0 - slab_t, y0 - 0.16, y1 - slab_t, y1 - 0.16)
		_add_mesh_node(sn, "VaultSoffit", vm, TOWER_CENTER, Vector3.ZERO, m_wall, true)
		var em := _make_helical_prism_mesh(INNER_R0 - 0.03, INNER_R0 + 0.14, a0, a1, y0 - 0.06, y0 + 0.03, y1 - 0.06, y1 + 0.03)
		_add_mesh_node(sn, "InnerEdge", em, TOWER_CENTER, Vector3.ZERO, m_sill, false)

		# Collision: two half-angle ramp boxes per 30 deg segment (a single chord box sags 0.09m inside the stair rim
		# mid-chord and leaves a notch at every seam that a walker hugging the rim catches on)
		var p0 := TOWER_CENTER + Vector3(cos(a0) * r_mid, y0 - 0.30, sin(a0) * r_mid)
		var pm := TOWER_CENTER + Vector3(cos(am) * r_mid, ym - 0.30, sin(am) * r_mid)
		var p1 := TOWER_CENTER + Vector3(cos(a1) * r_mid, y1 - 0.30, sin(a1) * r_mid)
		_add_static_ramp_between(sn, "Col_InHelix", p0, pm, rad_w, slab_t)
		_add_static_ramp_between(sn, "Col_InHelix_B", pm, p1, rad_w, slab_t)

		# Radial stone corbel anchoring the deck underside into the central hoist column (r = 1.08m)
		if s % 2 == 0 and ym > 0.5:
			_add_stone_corbel(sn, "InCorbel", am, ym - slab_t, r_mid, 1.25, 1.15, m_wall)

		# Continuous curved inner brass handrail facing central hoist shaft
		var r0 := TOWER_CENTER + Vector3(cos(a0) * (INNER_R0 + 0.08), y0 + 1.02, sin(a0) * (INNER_R0 + 0.08))
		var r1 := TOWER_CENTER + Vector3(cos(a1) * (INNER_R0 + 0.08), y1 + 1.02, sin(a1) * (INNER_R0 + 0.08))
		_add_strut_between(sn, "BrassRail", r0, r1, 0.06, 0.06, m_brass)

		# Staggered porcelain sconce lantern along inner wall
		if s % 9 == 4:
			var pl := TOWER_CENTER + Vector3(cos(am) * (INNER_R1 - 0.22), ym + 2.1, sin(am) * (INNER_R1 - 0.22))
			_add_box_mesh(sn, "InnerLantern", pl, Vector3(0.22, 0.30, 0.22), Vector3.ZERO, m_lantern, false)



# ==============================================================================
# 3. OUTER CANTILEVERED SEA-SPRAY HELIX (+4m -> +28m) + 180 DEG CROSSOVERS
# ==============================================================================
func _build_outer_helix_and_crossovers(
	parent: Node3D,
	with_weathered_gaps: bool,
	m_granite: Material,
	m_sill: Material,
	m_iron: Material,
	m_brass: Material,
	m_salt: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "OuterCantileverHelix_4m_to_28m"
	parent.add_child(grp)

	# 6 full turns from +4.0m up to +28.0m lantern gallery (4.0m rise per turn)
	# Centerline r = 5.9m -> slope = 6.16 deg <= 24 deg!
	var total_segs: int = SEGS_PER_TURN * 6
	var y_base: float = 4.0
	var dy_seg: float = RISE_PER_TURN / float(SEGS_PER_TURN)
	var d_theta: float = TAU / float(SEGS_PER_TURN)
	var r_mid: float = 0.5 * (OUTER_R0 + OUTER_R1)
	var rad_w: float = OUTER_R1 - OUTER_R0  # 1.4m
	var slab_t: float = 0.60

	# Variant B/C weathered 2.3m gap indices (at +12m turn & +20m turn, right beside 180-deg crossovers!)
	var gap_segs: Array = [25, 49] if with_weathered_gaps else []

	for s in range(total_segs):
		var a0: float = float(s) * d_theta
		var a1: float = float(s + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var y0: float = y_base + float(s) * dy_seg
		var y1: float = y_base + float(s + 1) * dy_seg
		var ym: float = 0.5 * (y0 + y1)

		# Every 180 deg (s % 6 == 0): arched crossover threshold connecting outer helix to inner helix
		# (the +16m crossing at s = 36 is NOT a fixed sill: F06FresnelOpticBusComposite3D's retractable inter-helix
		# bridge carries it, so shutter-closed variant B can really cut inner/outer access at E4)
		if s % 6 == 0 and s != 36:
			var r_cross_mid: float = 0.5 * (INNER_R1 + OUTER_R0)  # 4.2m
			var cross_len: float = OUTER_R0 - INNER_R1 + 0.20      # bridges the gap between stair rim and outer helix (through the drum portals)
			# sill top sits 0.06m below the deck level: the stair rim rises/falls 0.17m across the 1.6m sill, so with the
			# sill a hair low every step between stair, sill and the landing beyond stays under the 0.1m a walker can climb
			var p_cross := TOWER_CENTER + Vector3(cos(a0) * r_cross_mid, y0 - 0.22, sin(a0) * r_cross_mid)
			var rot_c := Vector3(0.0, -a0, 0.0)
			_add_box_mesh(grp, "CrossoverSill_%03d" % s, p_cross, Vector3(cross_len, 0.32, 1.6), rot_c, m_sill)
			_add_static_box(grp, "Col_Crossover_%03d" % s, p_cross, Vector3(cross_len, 0.34, 1.6), rot_c)

		# Skip weathered gap segments in Variant B/C (leaving broken salt-crust corbel stubs)
		if s in gap_segs:
			_add_stone_corbel(grp, "BrokenCorbelStub_%03d" % s, am, ym - slab_t, OUTER_R0 + 0.1, OUTER_R0 + 0.75, 1.2, m_salt)
			continue

		var sn := Node3D.new()
		sn.name = "OutSeg_%03d" % s
		grp.add_child(sn)

		# 0.60m thick granite cantilevered deck + bright salt-limestone outer coping
		var dm := _make_helical_prism_mesh(OUTER_R0, OUTER_R1, a0, a1, y0 - slab_t, y0, y1 - slab_t, y1)
		_add_mesh_node(sn, "CantileverDeck", dm, TOWER_CENTER, Vector3.ZERO, m_granite, true)
		var em := _make_helical_prism_mesh(OUTER_R1 - 0.18, OUTER_R1 + 0.04, a0, a1, y0 - 0.08, y0 + 0.04, y1 - 0.08, y1 + 0.04)
		_add_mesh_node(sn, "OuterSill", em, TOWER_CENTER, Vector3.ZERO, m_sill, false)

		var p0 := TOWER_CENTER + Vector3(cos(a0) * r_mid, y0 - 0.30, sin(a0) * r_mid)
		var pm := TOWER_CENTER + Vector3(cos(am) * r_mid, ym - 0.30, sin(am) * r_mid)
		var p1 := TOWER_CENTER + Vector3(cos(a1) * r_mid, y1 - 0.30, sin(a1) * r_mid)
		_add_static_ramp_between(sn, "Col_OutHelix", p0, pm, rad_w, slab_t)
		_add_static_ramp_between(sn, "Col_OutHelix_B", pm, p1, rad_w, slab_t)

		# Heavy stepped granite corbel bracket anchored into outer drum wall (r = 5.2m) on EVERY segment!
		_add_outer_granite_corbel(sn, "GraniteCorbel", am, ym - slab_t, OUTER_R0, OUTER_R1 - 0.12, 1.65, m_granite, m_salt)

		# Heavy salt-cast-iron sea-spray outer balustrade + brass top rail
		var r_rail: float = OUTER_R1 - 0.10
		var b0 := TOWER_CENTER + Vector3(cos(a0) * r_rail, y0, sin(a0) * r_rail)
		var b1 := TOWER_CENTER + Vector3(cos(a1) * r_rail, y1, sin(a1) * r_rail)
		_add_box_mesh(sn, "IronPost", b0 + Vector3(0.0, 0.58, 0.0), Vector3(0.10, 1.15, 0.10), Vector3.ZERO, m_iron)
		_add_strut_between(sn, "OuterTopRail", b0 + Vector3(0.0, 1.15, 0.0), b1 + Vector3(0.0, 1.15, 0.0), 0.07, 0.08, m_iron)
		_add_strut_between(sn, "OuterMidRail", b0 + Vector3(0.0, 0.58, 0.0), b1 + Vector3(0.0, 0.58, 0.0), 0.05, 0.05, m_brass)



# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_tidal_sluice_spurs(
	parent: Node3D,
	m_granite: Material,
	m_iron: Material,
	m_brass: Material,
	m_lantern: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_TidalSluiceSpurs"
	parent.add_child(grp)

	# Heavy cantilevered sluice-gate operator platform at E0 (+4.0m) anchored on granite corbels
	var p_spur := TOWER_CENTER + Vector3(0.0, 4.0, -6.4)
	_add_box_mesh(grp, "SluiceSpurDeck", p_spur + Vector3(0.0, -0.30, 0.0), Vector3(3.2, 0.60, 1.8), Vector3.ZERO, m_granite)
	_add_static_box(grp, "Col_SluiceSpur", p_spur + Vector3(0.0, -0.30, 0.0), Vector3(3.2, 0.60, 1.8), Vector3.ZERO)
	_add_strut_between(grp, "SluiceBraceL", p_spur + Vector3(-1.2, -2.2, 1.0), p_spur + Vector3(-1.2, -0.55, -0.7), 0.24, 0.24, m_iron)
	_add_strut_between(grp, "SluiceBraceR", p_spur + Vector3(1.2, -2.2, 1.0), p_spur + Vector3(1.2, -0.55, -0.7), 0.24, 0.24, m_iron)
	_add_box_mesh(grp, "SluiceGearPost", p_spur + Vector3(0.0, 0.55, -0.5), Vector3(0.22, 1.1, 0.22), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "SluiceBeacon", p_spur + Vector3(0.0, 1.30, -0.5), Vector3(0.32, 0.36, 0.32), Vector3.ZERO, m_lantern, false)


func _build_variant_c_fog_horn_terrace(
	parent: Node3D,
	m_granite: Material,
	m_sill: Material,
	m_iron: Material,
	m_brass: Material,
	m_salt: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_FogHornTerrace_P24m"
	parent.add_child(grp)

	# Expanded cantilevered fog-horn terrace at E2 (+24.0m) on massive stepped granite corbels
	var p_ter := TOWER_CENTER + Vector3(6.6, 24.0, 0.0)
	_add_box_mesh(grp, "FogTerraceDeck", p_ter + Vector3(0.0, -0.30, 0.0), Vector3(2.4, 0.60, 4.2), Vector3.ZERO, m_granite)
	_add_box_mesh(grp, "FogTerraceEdge", p_ter + Vector3(1.12, 0.02, 0.0), Vector3(0.22, 0.08, 4.24), Vector3.ZERO, m_sill, false)
	_add_static_box(grp, "Col_FogTerrace", p_ter + Vector3(0.0, -0.30, 0.0), Vector3(2.4, 0.60, 4.2), Vector3.ZERO)
	for sz: float in [-1.5, 0.0, 1.5]:
		_add_strut_between(grp, "FogCorbel_%d" % int(sz * 10), p_ter + Vector3(-1.3, -2.4, sz), p_ter + Vector3(1.0, -0.55, sz), 0.28, 0.30, m_salt)
	# Twin brass diaphone fog-horn trumpets
	for sz: float in [-0.9, 0.9]:
		_add_box_mesh(grp, "FogHornBase_%d" % int(sz * 10), p_ter + Vector3(0.4, 0.6, sz), Vector3(0.45, 1.2, 0.45), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "FogHornBell_%d" % int(sz * 10), p_ter + Vector3(1.0, 1.25, sz), Vector3(1.4, 0.55, 0.55), Vector3.ZERO, m_brass)


# ==============================================================================
# CORBEL & HELICAL GEOMETRY HELPERS
# ==============================================================================
func _add_stone_corbel(
	parent: Node3D,
	cname: String,
	angle_rad: float,
	y_under: float,
	r_in: float,
	r_wall: float,
	drop_h: float,
	mat: Material
) -> void:
	var croot := Node3D.new()
	croot.name = cname
	croot.position = TOWER_CENTER + Vector3(0.0, y_under, 0.0)
	croot.rotation = Vector3(0.0, -angle_rad, 0.0)
	parent.add_child(croot)
	_add_strut_between(croot, "DiagStone", Vector3(r_wall - 0.10, -drop_h, 0.0), Vector3(r_in, -0.08, 0.0), 0.26, 0.32, mat)


func _add_outer_granite_corbel(
	parent: Node3D,
	cname: String,
	angle_rad: float,
	y_under: float,
	r_wall: float,
	r_tip: float,
	drop_h: float,
	m_granite: Material,
	m_salt: Material
) -> void:
	var croot := Node3D.new()
	croot.name = cname
	croot.position = TOWER_CENTER + Vector3(0.0, y_under, 0.0)
	croot.rotation = Vector3(0.0, -angle_rad, 0.0)
	parent.add_child(croot)

	# Stepped granite wall corbel + diagonal arch-brace projecting outward from r_wall to r_tip
	_add_box_mesh(croot, "WallAnchor", Vector3(r_wall + 0.14, -drop_h * 0.5, 0.0), Vector3(0.28, drop_h, 0.44), Vector3.ZERO, m_granite)
	_add_strut_between(croot, "GraniteStrut", Vector3(r_wall + 0.16, -drop_h + 0.14, 0.0), Vector3(r_tip, -0.08, 0.0), 0.28, 0.36, m_granite)
	_add_box_mesh(croot, "CorbelSaltCap", Vector3(0.5 * (r_wall + r_tip), -0.20, 0.0), Vector3(r_tip - r_wall, 0.18, 0.38), Vector3.ZERO, m_salt)


func _make_helical_prism_mesh(
	r_in: float,
	r_out: float,
	a0: float,
	a1: float,
	y0_bot: float,
	y0_top: float,
	y1_bot: float,
	y1_top: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p_in0_b := Vector3(cos(a0) * r_in, y0_bot, sin(a0) * r_in)
	var p_out0_b := Vector3(cos(a0) * r_out, y0_bot, sin(a0) * r_out)
	var p_out1_b := Vector3(cos(a1) * r_out, y1_bot, sin(a1) * r_out)
	var p_in1_b := Vector3(cos(a1) * r_in, y1_bot, sin(a1) * r_in)

	var p_in0_t := Vector3(p_in0_b.x, y0_top, p_in0_b.z)
	var p_out0_t := Vector3(p_out0_b.x, y0_top, p_out0_b.z)
	var p_out1_t := Vector3(p_out1_b.x, y1_top, p_out1_b.z)
	var p_in1_t := Vector3(p_in1_b.x, y1_top, p_in1_b.z)

	_st_quad(st, p_in0_t, p_out0_t, p_out1_t, p_in1_t)
	_st_quad(st, p_in1_b, p_out1_b, p_out0_b, p_in0_b)
	_st_quad(st, p_in0_b, p_in0_t, p_in1_t, p_in1_b)
	_st_quad(st, p_out1_b, p_out1_t, p_out0_t, p_out0_b)
	_st_quad(st, p_out0_b, p_out0_t, p_in0_t, p_in0_b)
	_st_quad(st, p_in1_b, p_in1_t, p_out1_t, p_out1_b)

	st.generate_normals()
	return st.commit()


func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(d)


func _add_mesh_node(
	parent: Node3D,
	mname: String,
	mesh_res: Mesh,
	pos: Vector3,
	rot: Vector3,
	mat: Material,
	cast_shadow: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh_res
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box_mesh(
	parent: Node3D,
	bname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3,
	mat: Material,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return _add_mesh_node(parent, bname, bm, pos, rot, mat, cast_shadow)


func _add_strut_between(
	parent: Node3D,
	sname: String,
	p0: Vector3,
	p1: Vector3,
	thick_y: float,
	thick_x: float,
	mat: Material
) -> MeshInstance3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var mi := MeshInstance3D.new()
	mi.name = sname
	var bm := BoxMesh.new()
	bm.size = Vector3(thick_x, thick_y, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = 0.5 * (p0 + p1)
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up)
	parent.add_child(mi)
	return mi


func _add_static_box(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.rotation = rot
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_static_ramp_between(
	parent: Node3D,
	cname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	thickness: float
) -> StaticBody3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = 0.5 * (p0 + p1)
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	sb.basis = Basis.looking_at(dir, up)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, thickness, length + 0.14)
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb
