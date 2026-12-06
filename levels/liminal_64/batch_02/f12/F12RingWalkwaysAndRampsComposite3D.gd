@tool
class_name F12RingWalkwaysAndRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶（S10-06，28×28×24m）SA-05 复合建筑构件：
## 1) E1(+4m) 浮槽外侧固定环廊（r=10.6..12.8m）与内侧随动踏台（r=7.2..9.1m），隔 1.5m 盐水浮槽
##    （跳跨 <=2.1m），护栏四正方向留 1.4m 缺口挂暗铜链 + 24mm 浅白花岗岩压顶 + 白色盐碱结晶路标。
## 2) E2(+8m) 固定外环观察台（衔接 F12_N_E2，附 A0–A7 白瓷方位标）+ 2 座常驻静态伸缩短桥直连
##    E3(+12m) 内壁环桥（宽 1.20m，不受穹顶转角限制防软锁）。
## 3) 外墙四角常驻 15.0 deg（14.93 deg）方转圆贴壁折返坡道（贯通 E-1 -> E0 -> E1 -> E2，平滑 Clip 碰撞）。
## 所有可走 StaticBody3D 加入 "walkable" 组，全用 F12Materials 材质，零占位。

const F12Materials := preload("res://levels/liminal_64/batch_02/f12/F12Materials.gd")

const HALL_CENTER: Vector3 = Vector3(14.0, 0.0, 14.0)
const SEG_COUNT: int = 16

@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 28.0)),
		to_plan(Vector3(0.0, 0.0, 28.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F12RingWalkwaysAndRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_dome := F12Materials.dark_steel_blue_dome()
	var m_basalt := F12Materials.basalt_floor()
	var m_stone := F12Materials.garnier_limestone()
	var m_coping := F12Materials.pale_granite_coping()
	var m_brass := F12Materials.brass_equatorial()
	var m_azimuth := F12Materials.porcelain_azimuth()
	var m_redline := F12Materials.red_float_line()
	var m_brine := F12Materials.brine_water()
	var m_salt := F12Materials.salt_rime_crust()
	var m_beam := F12Materials.starlight_beam_glow()
	var m_lamp := F12Materials.gaslight_trough_glow()
	var m_canvas := F12Materials.canvas_shroud()

	# ── 1. E1 (+4.0m) outer fixed ring gallery + 1.5m brine trough + inner co-moving ring ──
	_build_e1_trough_and_rings(root, m_basalt, m_stone, m_dome, m_coping, m_brass, m_redline, m_brine, m_salt, m_lamp)

	# ── 2. E2 (+8.0m) fixed outer observation ring + E3 (+12.0m) inner ring + 2 static E2->E3 bridges ──
	_build_e2_and_e3_rings_with_bridges(root, m_basalt, m_stone, m_dome, m_coping, m_brass, m_azimuth)

	# ── 3. Four symmetric concealed 15 deg square-to-circle corner switchback ramps (E-1 -> E2) ──
	_build_four_corner_15deg_ramps(root, m_basalt, m_stone, m_coping, m_brass)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_brine_optic(root, m_dome, m_coping, m_brass, m_beam)
	elif variant_mode == 2:
		_build_variant_c_dry_sump_salt_rime(root, m_salt, m_basalt, m_canvas, m_dome)


# ==============================================================================
# 1. E1 (+4.0m) OUTER FIXED GALLERY + 1.5m BRINE TROUGH + INNER CO-MOVING RING
# ==============================================================================
func _build_e1_trough_and_rings(
	parent: Node3D,
	m_basalt: Material,
	m_stone: Material,
	m_dome: Material,
	m_coping: Material,
	m_brass: Material,
	m_redline: Material,
	m_brine: Material,
	m_salt: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_BrineTroughAndConcentricRings_P4m"
	parent.add_child(grp)

	var y_e1: float = 4.0
	var slab_t: float = 0.52
	var d_theta: float = TAU / float(SEG_COUNT)
	var gap_segs: Array[int] = [0, 4, 8, 12]  # Cardinal 1.4m chain-hung jump openings

	# Outer fixed gallery (r: 10.6..12.8m) & Inner co-moving platform (r: 7.2..9.1m)
	# Separated by exact 1.5m magnesium-chloride brine trough (r: 9.1..10.6m)
	for i in range(SEG_COUNT):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var sn := Node3D.new()
		sn.name = "E1Seg_%02d" % i
		grp.add_child(sn)

		# Outer fixed gallery deck + limestone under-shell + walkable collider + wall corbel
		var out_m := _make_arc_prism(10.6, 12.8, a0, a1, y_e1 - slab_t, y_e1)
		_add_mesh_node(sn, "OuterDeck", out_m, HALL_CENTER, Vector3.ZERO, m_basalt, true)
		var out_cope := _make_arc_prism(10.56, 10.80, a0, a1, y_e1 - 0.05, y_e1 + 0.03)
		_add_mesh_node(sn, "OuterCoping24mm", out_cope, HALL_CENTER, Vector3.ZERO, m_coping, false)
		var out_salt := _make_arc_prism(10.52, 10.68, a0, a1, y_e1 - 0.14, y_e1 - 0.04)
		_add_mesh_node(sn, "OuterSaltCrust", out_salt, HALL_CENTER, Vector3.ZERO, m_salt, false)

		var chord_out: float = 2.0 * 11.7 * sin(d_theta * 0.5) * 1.05
		_add_walkable_box(sn, "Col_OuterE1", HALL_CENTER + Vector3(cos(am) * 11.7, y_e1 - slab_t * 0.5, sin(am) * 11.7), Vector3(2.2, slab_t, chord_out), Vector3(0.0, -am, 0.0))
		_add_radial_corbel(sn, "OuterCorbel", am, y_e1 - slab_t, 10.8, 12.8, 1.50, m_stone)

		# Inner co-moving platform ring (r: 7.2..9.1m) grounded on ring piers down to E0
		var in_m := _make_arc_prism(7.2, 9.1, a0, a1, y_e1 - slab_t, y_e1)
		_add_mesh_node(sn, "InnerPlatform", in_m, HALL_CENTER, Vector3.ZERO, m_dome, true)
		var in_cope := _make_arc_prism(8.90, 9.14, a0, a1, y_e1 - 0.05, y_e1 + 0.03)
		_add_mesh_node(sn, "InnerCoping24mm", in_cope, HALL_CENTER, Vector3.ZERO, m_coping, false)
		var chord_in: float = 2.0 * 8.15 * sin(d_theta * 0.5) * 1.05
		_add_walkable_box(sn, "Col_InnerE1", HALL_CENTER + Vector3(cos(am) * 8.15, y_e1 - slab_t * 0.5, sin(am) * 8.15), Vector3(1.9, slab_t, chord_in), Vector3(0.0, -am, 0.0))
		if i % 2 == 0:
			_add_box_mesh(sn, "InnerPier", HALL_CENTER + Vector3(cos(am) * 8.15, 1.75, sin(am) * 8.15), Vector3(0.45, 3.5, 0.45), Vector3(0.0, -am, 0.0), m_stone)

		# Brine trough bottom floor (y = 2.2m) & 2.4m red enamel float line
		var trough_bot := _make_arc_prism(9.05, 10.65, a0, a1, 1.7, 2.2)
		_add_mesh_node(sn, "TroughBottom", trough_bot, HALL_CENTER, Vector3.ZERO, m_stone, true)
		var red_m := _make_arc_prism(10.55, 10.65, a0, a1, 3.35, 3.52)
		_add_mesh_node(sn, "RedFloatLine", red_m, HALL_CENTER, Vector3.ZERO, m_redline, false)

		# Translucent brine water surface (present in A & B, drained in Variant C!)
		if variant_mode != 2:
			var y_w: float = 3.65 if variant_mode == 1 else 3.40
			var wm := _make_arc_prism(9.10, 10.60, a0, a1, y_w - 0.08, y_w)
			_add_mesh_node(sn, "BrineWater", wm, HALL_CENTER, Vector3.ZERO, m_brine, false)

		# Outer railing with 1.4m cardinal gaps hung with dark bronze/steel chains
		var r_rail: float = 10.72
		var p0 := HALL_CENTER + Vector3(cos(a0) * r_rail, y_e1, sin(a0) * r_rail)
		var p1 := HALL_CENTER + Vector3(cos(a1) * r_rail, y_e1, sin(a1) * r_rail)
		if i in gap_segs:
			var pa := p0.lerp(p1, 0.28)
			var pb := p0.lerp(p1, 0.72)
			_add_rail_seg(sn, "RailGapA", p0, pa, m_dome, m_brass)
			_add_rail_seg(sn, "RailGapB", pb, p1, m_dome, m_brass)
			# Hanging dark chain sag across the 1.4m gap
			var p_sag := 0.5 * (pa + pb) + Vector3(0.0, 0.55, 0.0)
			_add_strut_between(sn, "ChainSagL", pa + Vector3(0.0, 0.90, 0.0), p_sag, 0.05, 0.05, m_dome)
			_add_strut_between(sn, "ChainSagR", p_sag, pb + Vector3(0.0, 0.90, 0.0), 0.05, 0.05, m_dome)
		else:
			_add_rail_seg(sn, "RailFull", p0, p1, m_dome, m_brass)

		if i % 4 == 2:
			var p_l := HALL_CENTER + Vector3(cos(am) * 12.5, y_e1 + 2.2, sin(am) * 12.5)
			_add_box_mesh(sn, "TroughGasLamp", p_l, Vector3(0.24, 0.34, 0.24), Vector3.ZERO, m_lamp, false)


# ==============================================================================
# 2. E2 (+8.0m) OBSERVATION RING + E3 (+12.0m) INNER RING + 2 STATIC BRIDGES
# ==============================================================================
func _build_e2_and_e3_rings_with_bridges(
	parent: Node3D,
	m_basalt: Material,
	m_stone: Material,
	m_dome: Material,
	m_coping: Material,
	m_brass: Material,
	m_azimuth: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_ObservationAndE3_InnerWallRing"
	parent.add_child(grp)

	var d_theta: float = TAU / float(SEG_COUNT)
	# E2 (+8.0m) fixed outer observation ring (r: 10.4..12.8m)
	for i in range(SEG_COUNT):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var dm := _make_arc_prism(10.4, 12.8, a0, a1, 7.46, 8.0)
		_add_mesh_node(grp, "E2Deck_%02d" % i, dm, HALL_CENTER, Vector3.ZERO, m_basalt, true)
		var cm := _make_arc_prism(10.36, 10.60, a0, a1, 7.95, 8.03)
		_add_mesh_node(grp, "E2Coping_%02d" % i, cm, HALL_CENTER, Vector3.ZERO, m_coping, false)
		var chord: float = 2.0 * 11.6 * sin(d_theta * 0.5) * 1.05
		_add_walkable_box(grp, "Col_E2_%02d" % i, HALL_CENTER + Vector3(cos(am) * 11.6, 7.73, sin(am) * 11.6), Vector3(2.4, 0.54, chord), Vector3(0.0, -am, 0.0))
		_add_radial_corbel(grp, "E2Corbel_%02d" % i, am, 7.46, 10.6, 12.8, 1.60, m_stone)

		# 8 porcelain A0-A7 azimuth quadrant plaques
		if i % 2 == 0:
			var p_az := HALL_CENTER + Vector3(cos(am) * 12.6, 9.6, sin(am) * 12.6)
			_add_box_mesh(grp, "AzimuthPlaque_%d" % (i / 2), p_az, Vector3(0.08, 0.45, 0.72), Vector3(0.0, -am, 0.0), m_azimuth, false)

	# North E2 port threshold apron flush to F12_N_E2 (z = 0.8)
	_add_box_mesh(grp, "E2_NorthPortThreshold", Vector3(14.0, 7.73, 1.6), Vector3(6.4, 0.54, 1.8), Vector3.ZERO, m_basalt)
	_add_walkable_box(grp, "Col_E2_NorthPort", Vector3(14.0, 7.73, 1.6), Vector3(6.4, 0.54, 1.8), Vector3.ZERO)

	# E3 (+12.0m) inner wall ring bridge (r: 10.8..12.0m, width = 1.20m)
	for i in range(SEG_COUNT):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var em := _make_arc_prism(10.8, 12.0, a0, a1, 11.52, 12.0)
		_add_mesh_node(grp, "E3Ring_%02d" % i, em, HALL_CENTER, Vector3.ZERO, m_dome, true)
		var ec := _make_arc_prism(10.76, 10.96, a0, a1, 11.95, 12.03)
		_add_mesh_node(grp, "E3Coping_%02d" % i, ec, HALL_CENTER, Vector3.ZERO, m_coping, false)
		var chord3: float = 2.0 * 11.4 * sin(d_theta * 0.5) * 1.05
		_add_walkable_box(grp, "Col_E3_%02d" % i, HALL_CENTER + Vector3(cos(am) * 11.4, 11.76, sin(am) * 11.4), Vector3(1.20, 0.48, chord3), Vector3(0.0, -am, 0.0))
		_add_radial_corbel(grp, "E3Corbel_%02d" % i, am, 11.52, 10.9, 12.4, 1.40, m_dome)

	# 2 Permanent static telescopic short bridges connecting E2 (+8.0m) -> E3 (+12.0m)
	# Independent of dome rotation! East (x=25.4) & West (x=2.6), run = 9.6m, dy = 4.0m -> 22.62 deg <= 28 deg!
	for is_west in [true, false]:
		var tag := "W" if is_west else "E"
		var xb: float = 2.6 if is_west else 25.4
		var p0 := Vector3(xb, 8.0, 9.2)
		var p1 := Vector3(xb, 12.0, 18.8)
		_add_strut_between(grp, "StaticE2E3Bridge_%s" % tag, p0 + Vector3(0.0, -0.18, 0.0), p1 + Vector3(0.0, -0.18, 0.0), 0.36, 1.20, m_dome)
		_add_strut_between(grp, "StaticE2E3Rail_%s" % tag, p0 + Vector3(0.0, 1.02, 0.0), p1 + Vector3(0.0, 1.02, 0.0), 0.06, 0.06, m_brass)
		_add_walkable_ramp_between(grp, "Col_StaticE2E3Bridge_%s" % tag, p0 + Vector3(0.0, -0.18, 0.0), p1 + Vector3(0.0, -0.18, 0.0), 1.20, 0.36)


# ==============================================================================
# 3. FOUR CONCEALED 15 DEG SQUARE-TO-CIRCLE CORNER SWITCHBACK RAMPS (E-1 -> E2)
# ==============================================================================
func _build_four_corner_15deg_ramps(
	parent: Node3D,
	m_basalt: Material,
	m_stone: Material,
	m_coping: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FourCornerSquareToCircleRamps_15deg"
	parent.add_child(grp)

	# 4 symmetric outer-corner 2-leg switchbacks per 4.0m story:
	# Each half-flight: dy = 2.0m, run = 7.5m -> atan2(2.0, 7.5) = 14.93 deg (~15 deg <= 28 deg)!
	var corners: Array[Dictionary] = [
		{"name": "Corner_NW", "cx": 1.6,  "cz": 1.6,  "dx": 1.0,  "dz": 1.0},
		{"name": "Corner_NE", "cx": 26.4, "cz": 1.6,  "dx": -1.0, "dz": 1.0},
		{"name": "Corner_SE", "cx": 26.4, "cz": 26.4, "dx": -1.0, "dz": -1.0},
		{"name": "Corner_SW", "cx": 1.6,  "cz": 26.4, "dx": 1.0,  "dz": -1.0},
	]
	for co in corners:
		var cnode := Node3D.new()
		cnode.name = String(co["name"])
		grp.add_child(cnode)
		var cx: float = float(co["cx"])
		var cz: float = float(co["cz"])
		var dx: float = float(co["dx"])
		var dz: float = float(co["dz"])

		for ti in range(3):  # E-1(-4m)->E0(0m), E0(0m)->E1(+4m), E1(+4m)->E2(+8m)
			var y0: float = -4.0 + float(ti) * 4.0
			var y_mid: float = y0 + 2.0
			var y1: float = y0 + 4.0
			var p_start := Vector3(cx + dx * 7.5, y0, cz)
			var p_corner := Vector3(cx, y_mid, cz)
			var p_end := Vector3(cx, y1, cz + dz * 7.5)

			# Both legs meet the flat 1.8m landing at its edge (0.9m from the corner centre) so the ramp
			# surface runs flush into the landing top instead of stopping against a 0.24m lip.
			var p_land_a := Vector3(cx + dx * 0.9, y_mid, cz)
			var p_land_b := Vector3(cx, y_mid, cz + dz * 0.9)
			_build_half_ramp(cnode, "T%d_LegA" % ti, p_start, p_land_a, 1.35, m_basalt, m_stone, m_coping, m_brass)
			_add_box_mesh(cnode, "T%d_CornerLand" % ti, p_corner + Vector3(0.0, -0.20, 0.0), Vector3(1.8, 0.40, 1.8), Vector3.ZERO, m_stone)
			_add_walkable_box(cnode, "Col_T%d_CornerLand" % ti, p_corner + Vector3(0.0, -0.20, 0.0), Vector3(1.8, 0.40, 1.8), Vector3.ZERO)
			_build_half_ramp(cnode, "T%d_LegB" % ti, p_land_b, p_end, 1.35, m_basalt, m_stone, m_coping, m_brass)

			# Flat 1.6m landing pads where a leg meets a ring level (E1 arrival / E1 departure / E2 arrival), so the
			# ramp ends run onto a full-width stone threshold before the (curved) ring deck begins.
			if ti == 1:
				_build_ring_landing_pad(cnode, "T1_E1ArrivalPad", p_end, Vector3(0.0, 0.0, dz), dx, dz, m_stone)
			if ti == 2:
				_build_ring_landing_pad(cnode, "T2_E1DeparturePad", p_start, Vector3(dx, 0.0, 0.0), dx, dz, m_stone)
				_build_ring_landing_pad(cnode, "T2_E2ArrivalPad", p_end, Vector3(0.0, 0.0, dz), dx, dz, m_stone)


## Flat 1.8m x 1.6m stone landing pad flush with a ramp end (p_edge = the ramp end point, along = travel direction
## beyond it); widened 0.45m toward the hall so it overlaps the curved ring deck. Top surface = p_edge.y.
func _build_ring_landing_pad(parent: Node3D, pname: String, p_edge: Vector3, along: Vector3, dx: float, dz: float, mat: Material) -> void:
	var pad_len := 1.6
	var pad_w := 1.8
	var thick := 0.40
	var is_z_leg := absf(along.z) > 0.5
	var size: Vector3
	var center: Vector3
	if is_z_leg:
		size = Vector3(pad_w, thick, pad_len)
		center = Vector3(p_edge.x + dx * 0.225, p_edge.y - thick * 0.5, p_edge.z + along.z * (pad_len * 0.5 - 0.07))
	else:
		size = Vector3(pad_len, thick, pad_w)
		center = Vector3(p_edge.x + along.x * (pad_len * 0.5 - 0.07), p_edge.y - thick * 0.5, p_edge.z + dz * 0.225)
	_add_box_mesh(parent, pname, center, size, Vector3.ZERO, mat)
	_add_walkable_box(parent, "Col_" + pname, center, size, Vector3.ZERO)


func _build_half_ramp(
	parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_basalt: Material,
	m_stone: Material,
	m_coping: Material,
	m_brass: Material
) -> void:
	_add_strut_between(parent, rname + "_Deck", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), 0.28, width, m_basalt)
	_add_strut_between(parent, rname + "_Base", p0 + Vector3(0.0, -0.36, 0.0), p1 + Vector3(0.0, -0.36, 0.0), 0.22, width - 0.10, m_stone)
	_add_strut_between(parent, rname + "_Rail", p0 + Vector3(0.0, 0.98, 0.0), p1 + Vector3(0.0, 0.98, 0.0), 0.05, 0.06, m_brass)
	_add_box_mesh(parent, rname + "_Lip", p1 + Vector3(0.0, 0.02, 0.0), Vector3(0.24, 0.04, 0.24), Vector3.ZERO, m_coping, false)
	_add_walkable_ramp_between(parent, "Col_" + rname, p0 + Vector3(0.0, -0.16, 0.0), p1 + Vector3(0.0, -0.16, 0.0), width, 0.32)


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_brine_optic(
	parent: Node3D,
	m_dome: Material,
	m_coping: Material,
	m_brass: Material,
	m_beam: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_BrineFloatOpticAlign"
	parent.add_child(grp)

	# Elevated W3 floating summit spur at North E2 (+8m -> +12m) + 7300K starlight beam
	_add_box_mesh(grp, "OpticSummitSpur", Vector3(14.0, 9.8, 5.2), Vector3(2.8, 0.40, 3.2), Vector3.ZERO, m_dome)
	_add_box_mesh(grp, "OpticSummitEdge", Vector3(14.0, 10.02, 6.72), Vector3(2.84, 0.05, 0.18), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_OpticSummitSpur", Vector3(14.0, 9.8, 5.2), Vector3(2.8, 0.40, 3.2), Vector3.ZERO)
	_add_box_mesh(grp, "OpticBrassDial", Vector3(14.0, 10.8, 4.4), Vector3(0.80, 0.80, 0.30), Vector3.ZERO, m_brass)
	# Volumetric-style starlight beam shaft slicing diagonally across dome slit
	_add_strut_between(grp, "StarlightBeamShaft", Vector3(14.0, 21.0, 6.0), Vector3(14.0, 4.0, 20.0), 1.6, 1.6, m_beam)


func _build_variant_c_dry_sump_salt_rime(
	parent: Node3D,
	m_salt: Material,
	m_basalt: Material,
	m_canvas: Material,
	m_dome: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_DrySumpSaltRime"
	parent.add_child(grp)

	# Exposed dry annular trough floor walkable ring (y = 2.2m) coated with salt rime crust
	var d_theta: float = TAU / float(SEG_COUNT)
	for i in range(SEG_COUNT):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var sm := _make_arc_prism(9.1, 10.6, a0, a1, 2.20, 2.34)
		_add_mesh_node(grp, "DryTroughSalt_%02d" % i, sm, HALL_CENTER, Vector3.ZERO, m_salt, false)
		var chord: float = 2.0 * 9.85 * sin(d_theta * 0.5) * 1.05
		_add_walkable_box(grp, "Col_DryTrough_%02d" % i, HALL_CENTER + Vector3(cos(am) * 9.85, 2.10, sin(am) * 9.85), Vector3(1.5, 0.40, chord), Vector3(0.0, -am, 0.0))

	# Heavy canvas shrouds draped over E2 side windows to block 06 glass reflections
	for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
		var ps := HALL_CENTER + Vector3(cos(ang) * 12.6, 10.0, sin(ang) * 12.6)
		_add_box_mesh(grp, "CanvasShroud_%d" % int(rad_to_deg(ang)), ps, Vector3(0.14, 3.2, 2.8), Vector3(0.0, -ang, 0.0), m_canvas)
		_add_box_mesh(grp, "ShroudBar_%d" % int(rad_to_deg(ang)), ps + Vector3(0.0, 1.65, 0.0), Vector3(0.20, 0.14, 3.0), Vector3(0.0, -ang, 0.0), m_dome)
	# Grounded basalt step-down into dry trough at North axis
	_add_box_mesh(grp, "DryTroughStepDown", Vector3(14.0, 3.1, 4.1), Vector3(1.8, 1.8, 1.4), Vector3.ZERO, m_basalt)
	_add_walkable_box(grp, "Col_DryTroughStepDown", Vector3(14.0, 3.1, 4.1), Vector3(1.8, 1.8, 1.4), Vector3.ZERO)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_rail_seg(parent: Node3D, rname: String, p0: Vector3, p1: Vector3, m_iron: Material, m_brass: Material) -> void:
	if p0.distance_to(p1) < 0.15:
		return
	var h: float = 1.05
	_add_box_mesh(parent, rname + "_P0", p0 + Vector3(0.0, h * 0.5, 0.0), Vector3(0.08, h, 0.08), Vector3.ZERO, m_iron)
	_add_box_mesh(parent, rname + "_P1", p1 + Vector3(0.0, h * 0.5, 0.0), Vector3(0.08, h, 0.08), Vector3.ZERO, m_iron)
	_add_strut_between(parent, rname + "_Top", p0 + Vector3(0.0, h, 0.0), p1 + Vector3(0.0, h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_Mid", p0 + Vector3(0.0, h * 0.5, 0.0), p1 + Vector3(0.0, h * 0.5, 0.0), 0.04, 0.04, m_iron)


func _add_radial_corbel(parent: Node3D, cname: String, angle_rad: float, y_under: float, r_tip: float, r_wall: float, drop_h: float, mat: Material) -> void:
	var croot := Node3D.new()
	croot.name = cname
	croot.position = HALL_CENTER + Vector3(0.0, y_under, 0.0)
	croot.rotation = Vector3(0.0, -angle_rad, 0.0)
	parent.add_child(croot)
	_add_box_mesh(croot, "WallPlate", Vector3(r_wall - 0.12, -drop_h * 0.5, 0.0), Vector3(0.24, drop_h, 0.34), Vector3.ZERO, mat)
	_add_strut_between(croot, "DiagStrut", Vector3(r_wall - 0.14, -drop_h + 0.16, 0.0), Vector3(r_tip, -0.10, 0.0), 0.18, 0.22, mat)


func _make_arc_prism(r_in: float, r_out: float, a0: float, a1: float, y_bot: float, y_top: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p_in0_b := Vector3(cos(a0) * r_in, y_bot, sin(a0) * r_in)
	var p_out0_b := Vector3(cos(a0) * r_out, y_bot, sin(a0) * r_out)
	var p_out1_b := Vector3(cos(a1) * r_out, y_bot, sin(a1) * r_out)
	var p_in1_b := Vector3(cos(a1) * r_in, y_bot, sin(a1) * r_in)

	var p_in0_t := Vector3(p_in0_b.x, y_top, p_in0_b.z)
	var p_out0_t := Vector3(p_out0_b.x, y_top, p_out0_b.z)
	var p_out1_t := Vector3(p_out1_b.x, y_top, p_out1_b.z)
	var p_in1_t := Vector3(p_in1_b.x, y_top, p_in1_b.z)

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


func _add_mesh_node(parent: Node3D, mname: String, mesh_res: Mesh, pos: Vector3, rot: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh_res
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box_mesh(parent: Node3D, bname: String, pos: Vector3, sz: Vector3, rot: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return _add_mesh_node(parent, bname, bm, pos, rot, mat, cast_shadow)


func _add_strut_between(parent: Node3D, sname: String, p0: Vector3, p1: Vector3, thick_y: float, thick_x: float, mat: Material) -> MeshInstance3D:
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


func _add_walkable_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.rotation = rot
	sb.add_to_group(&"walkable")
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_walkable_ramp_between(parent: Node3D, cname: String, p0: Vector3, p1: Vector3, width: float, thickness: float) -> StaticBody3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = 0.5 * (p0 + p1)
	sb.add_to_group(&"walkable")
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
