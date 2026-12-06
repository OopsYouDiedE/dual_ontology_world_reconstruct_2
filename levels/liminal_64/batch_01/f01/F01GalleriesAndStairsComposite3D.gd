@tool
class_name F01GalleriesAndStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F01 · 叶凯士整层液压升降大厅（S10-07）v3 复合建筑构件：
## 1) 贴合 16 边形砖石鼓筒内壁的多层弧形环廊（E0 全环、E1/E2 半环、E3 穹顶轨窄环）
##    每段含胡桃木/防滑钢甲板、0.5m 钢梁底壳、铸铁三角牛腿斜撑锚入鼓壁与真实 StaticBody3D 碰撞体
## 2) E2(+8.0m) 真实钢桁架赤道仪悬臂桥（0.9m 铸铁腹杆桁架、双工字钢纵梁、锚固墙墩斜撑）
## 3) 贴鼓筒内壁连续螺旋钢楼梯（E-1 -4.0m -> E2 +8.0m，倾角 <= 21.1 deg <= 24 deg，宽 1.6m，逐级踏步+双斜梁+立柱支承）
## 4) 三变体差异：A 标准低位干坑态 / B 高位全展悬臂桥+E1 折返连接台 / C 溢流防雾 +2.0m 落地钢架避险挑台

const F01Materials := preload("res://levels/liminal_64/batch_01/f01/F01Materials.gd")

const SEG_COUNT: int = 16
const RING_INNER_R: float = 9.6
const RING_OUTER_R: float = 12.6
const E3_INNER_R: float = 11.4
const E3_OUTER_R: float = 12.6
const PIER_HALF_W: float = 2.0
## 螺旋钢梯的三段梯段（起止角，度）与梯井：梯段爬升时头顶会穿过上层环廊板，
## 环廊板在梯段上方的外侧（r >= WELL_R）开出梯井，只留内侧 r<WELL_R 的窄走道，保证楼层间可步行连通。
const STAIR_ARC_DEG: float = 56.25
const FLIGHT_START_DEG: Array[float] = [15.0, 82.0, 152.0]
const REFUGE_STAIR_START_DEG: float = 174.5
const REFUGE_STAIR_END_DEG: float = 202.5
const WELL_R: float = 10.5
const WELL_SLAB_BOTTOM: float = 0.6
const WELL_HEAD_CLEARANCE: float = 1.63

@export_enum("A_Canonical", "B_Elevated", "C_Flooded") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		shape_changed()

@export var hall_center: Vector3 = Vector3(14.0, 0.0, 14.0):
	set(v):
		hall_center = v
		shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

## 梯段 flight_idx（0:E-1->E0, 1:E0->E1, 2:E1->E2）顶端所在楼层的环廊板梯井角度区间（弧度）：
## 从“梯面高度 + 头部净空 = 板底”处开始，到梯段顶端结束；x=起，y=止。
static func stair_well_arc(flight_idx: int) -> Vector2:
	var a_start: float = deg_to_rad(FLIGHT_START_DEG[flight_idx])
	var a_end: float = a_start + deg_to_rad(STAIR_ARC_DEG)
	var rise: float = 4.0
	var y_clear_local: float = rise - WELL_SLAB_BOTTOM - WELL_HEAD_CLEARANCE
	var t: float = clampf(y_clear_local / rise, 0.0, 1.0)
	return Vector2(lerpf(a_start, a_end, t), a_end)

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode, hall_center]

func plan_outline() -> PackedVector2Array:
	var r := RING_OUTER_R
	var c := hall_center
	return PackedVector2Array([
		to_plan(Vector3(c.x - r, 0.0, c.z - r)),
		to_plan(Vector3(c.x + r, 0.0, c.z - r)),
		to_plan(Vector3(c.x + r, 0.0, c.z + r)),
		to_plan(Vector3(c.x - r, 0.0, c.z + r)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "GalleriesAndStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F01Materials.cast_iron()
	var m_wood := F01Materials.walnut_parquet()
	var m_coping := F01Materials.granite_coping()
	var m_brass := F01Materials.polished_brass()
	var m_brick := F01Materials.dark_brick()

	# ── 1. Multi-level 16-gon ring galleries anchored to brick drum wall ──
	# E0 (0.0m): full 16-segment observation ring + 32 cast-iron corbels
	var e0_segs: Array[int] = []
	for i in range(SEG_COUNT):
		e0_segs.append(i)
	_build_ring_gallery(
		root, "Gallery_E0_ObsRing", 0.0, RING_INNER_R, RING_OUTER_R, 0.50,
		e0_segs, true, m_wood, m_iron, m_coping, m_brass, [11, 12], [stair_well_arc(0)]
	)

	# E1 (+4.0m): counterweight pulley inspection half-ring (East -> South -> West: segs 0..8)
	var e1_segs: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8]
	_build_ring_gallery(
		root, "Gallery_E1_PulleyHalfRing", 4.0, RING_INNER_R, RING_OUTER_R, 0.50,
		e1_segs, true, m_wood, m_iron, m_coping, m_brass, [3, 4], [stair_well_arc(1)]
	)

	# E2 (+8.0m): upper observation half-ring (West -> North -> East: segs 8..15, 0)
	var e2_segs: Array[int] = [8, 9, 10, 11, 12, 13, 14, 15, 0]
	_build_ring_gallery(
		root, "Gallery_E2_UpperHalfRing", 8.0, RING_INNER_R, RING_OUTER_R, 0.50,
		e2_segs, true, m_wood, m_iron, m_coping, m_brass, [11, 12], [stair_well_arc(2)]
	)

	# E3 (+11.6m): narrow dome rotation track inspection ring (1.2m collision width)
	var e3_segs: Array[int] = []
	for i in range(SEG_COUNT):
		e3_segs.append(i)
	_build_ring_gallery(
		root, "Gallery_E3_DomeTrackRing", 11.6, E3_INNER_R, E3_OUTER_R, 0.42,
		e3_segs, false, m_iron, m_iron, m_coping, m_brass, []
	)

	# ── 2. Real steel-truss equatorial cantilever bridge at E2 (+8.0m) ──
	var bridge_full_extend: bool = (variant_mode == 1)
	_build_equatorial_truss_bridge(root, bridge_full_extend, m_iron, m_coping, m_brass, m_brick)

	# ── 3. Continuous wall-hugging helical steel staircase (E-1 -4m -> E2 +8m, <= 24 deg) ──
	_build_helical_wall_stairs(root, m_iron, m_wood, m_brass, m_coping)

	# ── 4. Variant-specific structural additions ──
	if variant_mode == 1:
		# Variant B: E1 (+4.0m) switchback connector platform with diagonal braces
		_build_variant_b_e1_connector(root, m_iron, m_wood, m_coping, m_brass)
	elif variant_mode == 2:
		# Variant C: +2.0m anti-fog refuge balcony on heavy pit-grounded steel columns
		_build_variant_c_refuge_balcony(root, m_iron, m_wood, m_coping, m_brass, m_brick)


# ==============================================================================
# 1. 16-GON CURVED RING GALLERIES + CORBELS + COLLISION
# ==============================================================================
func _build_ring_gallery(
	parent: Node3D,
	group_name: String,
	y_top: float,
	r_in: float,
	r_out: float,
	slab_thick: float,
	seg_indices: Array[int],
	with_corbels: bool,
	m_deck: Material,
	m_iron: Material,
	m_coping: Material,
	m_brass: Material,
	railing_gap_segs: Array[int],
	well_arcs: Array[Vector2] = [],
	flush_deck: bool = false
) -> void:
	var grp := Node3D.new()
	grp.name = group_name
	parent.add_child(grp)

	var d_theta: float = TAU / float(SEG_COUNT)
	var r_mid: float = 0.5 * (r_in + r_out)
	var radial_w: float = r_out - r_in
	var deck_h: float = 0.12
	var shell_h: float = maxf(0.30, slab_thick - deck_h)

	for idx in seg_indices:
		var a0: float = float(idx) * d_theta
		var a1: float = float(idx + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)

		var seg_node := Node3D.new()
		seg_node.name = "Seg_%02d" % idx
		grp.add_child(seg_node)

		# 梯井：该扇段内落入 well_arcs 的角度区间只保留内侧窄走道（r_in..WELL_R），外侧让给下方上行的梯段
		var touches_well: bool = _beside_stair_flight(a0, a1)
		var cuts: Array[float] = [a0, a1]
		for w in well_arcs:
			for wa in [w.x, w.y]:
				if wa > a0 + 1e-4 and wa < a1 - 1e-4:
					cuts.append(wa)
		cuts.sort()
		for pi in range(cuts.size() - 1):
			var pa0: float = cuts[pi]
			var pa1: float = cuts[pi + 1]
			var pam: float = 0.5 * (pa0 + pa1)
			var p_out: float = r_out
			for w in well_arcs:
				if pam > w.x and pam < w.y:
					p_out = minf(r_out, WELL_R)
			var psfx: String = "" if cuts.size() == 2 else "_%d" % pi

			# Exact trapezoidal prism for top deck (walnut / steel)
			var deck_mesh := _make_arc_trapezoid_mesh(r_in, p_out, pa0, pa1, y_top - deck_h, y_top)
			_add_mesh_node(seg_node, "Deck" + psfx, deck_mesh, hall_center, Vector3.ZERO, m_deck, true)

			# Thick steel-beam under-shell (0.5m total depth with deck)
			var shell_mesh := _make_arc_trapezoid_mesh(r_in + 0.08, p_out, pa0, pa1, y_top - slab_thick, y_top - deck_h)
			_add_mesh_node(seg_node, "UnderShell" + psfx, shell_mesh, hall_center, Vector3.ZERO, m_iron, true)

			# Bright granite coping bevel strip on inner walkable rim (no-yellow-paint wayfinding)
			var coping_mesh := _make_arc_trapezoid_mesh(r_in - 0.04, r_in + 0.20, pa0, pa1, y_top - 0.06, y_top + 0.04)
			_add_mesh_node(seg_node, "InnerCoping" + psfx, coping_mesh, hall_center, Vector3.ZERO, m_coping, false)

			if flush_deck or touches_well:
				# 与梯段相接的扇段：精确凸弧楔体碰撞，与梯段共用径向边，接缝处没有凸角 / 台阶
				_add_static_arc_ramp(seg_node, "Col_Deck" + psfx, pa0, pa1, y_top, y_top, r_in, p_out, slab_thick)
			else:
				# Real StaticBody3D collision box aligned to segment tangent
				var p_r_mid: float = 0.5 * (r_in + p_out)
				var p_chord: float = 2.0 * p_r_mid * sin((pa1 - pa0) * 0.5) * 1.04
				var p_pos := hall_center + Vector3(cos(pam) * p_r_mid, y_top - slab_thick * 0.5, sin(pam) * p_r_mid)
				_add_static_box(seg_node, "Col_Deck" + psfx, p_pos, Vector3(p_out - r_in, slab_thick, p_chord), Vector3(0.0, -pam, 0.0))

		# Cast-iron triangular corbel brackets anchored into brick drum wall (2 per segment = 32 on E0!)
		if with_corbels:
			for frac in [0.22, 0.78]:
				var ac: float = lerpf(a0, a1, frac)
				if _in_well(ac, well_arcs):
					continue
				_add_wall_corbel(seg_node, "Corbel_%d" % int(frac * 100), ac, y_top - slab_thick, r_in + 0.15, r_out, m_iron)
		else:
			# E3 narrow eave bracket (1 per segment = 16 total)
			_add_wall_corbel(seg_node, "EaveCorbel", am, y_top - slab_thick, r_in + 0.1, r_out, m_iron, 0.95)

		# Inner cast-iron balustrade + brass top handrail (skipping intentional access gaps)
		if not (idx in railing_gap_segs):
			_add_segment_railing(seg_node, a0, a1, y_top, r_in + 0.08, m_iron, m_brass)


## 扇段 [a0, a1] 是否与任一螺旋梯段（含 C 变体避险梯）的角度范围重叠：这些扇段的甲板碰撞用精确楔体。
func _beside_stair_flight(a0: float, a1: float) -> bool:
	var ranges: Array[Vector2] = []
	for fs in FLIGHT_START_DEG:
		ranges.append(Vector2(deg_to_rad(fs), deg_to_rad(fs + STAIR_ARC_DEG)))
	if variant_mode == 2:
		ranges.append(Vector2(deg_to_rad(REFUGE_STAIR_START_DEG), deg_to_rad(REFUGE_STAIR_END_DEG)))
	for rg in ranges:
		if rg.x < a1 and rg.y > a0:
			return true
	return false


func _in_well(ang: float, well_arcs: Array[Vector2]) -> bool:
	for w in well_arcs:
		if ang > w.x and ang < w.y:
			return true
	return false


func _add_wall_corbel(
	parent: Node3D,
	cname: String,
	angle_rad: float,
	y_under: float,
	r_tip: float,
	r_wall: float,
	m_iron: Material,
	drop_h: float = 1.85
) -> void:
	var croot := Node3D.new()
	croot.name = cname
	croot.position = hall_center + Vector3(0.0, y_under, 0.0)
	croot.rotation = Vector3(0.0, -angle_rad, 0.0)
	parent.add_child(croot)

	var span: float = r_wall - r_tip
	var r_mid: float = 0.5 * (r_tip + r_wall)

	# 1) Wall anchor backplate bolted to brick drum
	_add_box_mesh(croot, "WallPlate", Vector3(r_wall - 0.11, -drop_h * 0.5, 0.0), Vector3(0.22, drop_h, 0.34), Vector3.ZERO, m_iron)

	# 2) Horizontal cantilever I-beam rib (web + bottom flange)
	_add_box_mesh(croot, "IBeamWeb", Vector3(r_mid, -0.18, 0.0), Vector3(span, 0.36, 0.12), Vector3.ZERO, m_iron)
	_add_box_mesh(croot, "IBeamFlange", Vector3(r_mid, -0.36, 0.0), Vector3(span, 0.07, 0.28), Vector3.ZERO, m_iron)

	# 3) Inclined cast-iron compression strut from wall foot up to inner beam tip
	var p_wall_foot := Vector3(r_wall - 0.14, -drop_h + 0.18, 0.0)
	var p_tip := Vector3(r_tip + 0.18, -0.22, 0.0)
	_add_strut_between(croot, "DiagStrut", p_wall_foot, p_tip, 0.18, 0.22, m_iron)

	# 4) Central diagonal web brace inside corbel triangle
	var p_mid_wall := Vector3(r_wall - 0.14, -drop_h * 0.45, 0.0)
	var p_mid_beam := Vector3(r_mid, -0.22, 0.0)
	_add_strut_between(croot, "GussetBrace", p_mid_wall, p_mid_beam, 0.12, 0.14, m_iron)


func _add_segment_railing(
	parent: Node3D,
	a0: float,
	a1: float,
	y_top: float,
	r_rail: float,
	m_iron: Material,
	m_brass: Material
) -> void:
	var rail_h: float = 1.05
	var p0 := hall_center + Vector3(cos(a0) * r_rail, y_top, sin(a0) * r_rail)
	var p1 := hall_center + Vector3(cos(a1) * r_rail, y_top, sin(a1) * r_rail)
	var pm := 0.5 * (p0 + p1)

	# Three vertical stanchions per segment
	for i in range(3):
		var pt := p0.lerp(p1, float(i) * 0.5)
		_add_box_mesh(parent, "Post_%d" % i, pt + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.09, rail_h, 0.09), Vector3.ZERO, m_iron)

	# Brass top handrail + mid iron horizontal bar
	_add_strut_between(parent, "TopBrassRail", p0 + Vector3(0.0, rail_h, 0.0), p1 + Vector3(0.0, rail_h, 0.0), 0.07, 0.08, m_brass)
	_add_strut_between(parent, "MidIronRail", p0 + Vector3(0.0, rail_h * 0.52, 0.0), p1 + Vector3(0.0, rail_h * 0.52, 0.0), 0.05, 0.05, m_iron)
	# Solid kickplate toe-board
	_add_strut_between(parent, "KickPlate", p0 + Vector3(0.0, 0.09, 0.0), p1 + Vector3(0.0, 0.09, 0.0), 0.16, 0.05, m_iron)

	# Railing guard collider
	var seg_len: float = p0.distance_to(p1)
	var am: float = 0.5 * (a0 + a1)
	_add_static_box(parent, "Col_Rail", pm + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.14, rail_h, seg_len), Vector3(0.0, -am, 0.0))


# ==============================================================================
# 2. REAL STEEL-TRUSS EQUATORIAL CANTILEVER BRIDGE (E2 +8.0m)
# ==============================================================================
func _build_equatorial_truss_bridge(
	parent: Node3D,
	full_extend: bool,
	m_iron: Material,
	m_coping: Material,
	m_brass: Material,
	m_brick: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "EquatorialCantileverTrussBridge_E2"
	parent.add_child(grp)

	# Bridge extends southward from North E2 gallery inner rim (z = 14 - 9.6 = 4.4)
	# toward the central 4x4m isolation pier north face (z = 14 - 2.0 = 12.0).
	var y_deck: float = 8.0
	var x_c: float = hall_center.x
	var z_start: float = hall_center.z - RING_INNER_R
	var bridge_len: float = (RING_INNER_R - PIER_HALF_W) if full_extend else 5.6
	var z_end: float = z_start + bridge_len
	var z_mid: float = 0.5 * (z_start + z_end)
	var bridge_w: float = 2.4
	var half_w: float = bridge_w * 0.5

	# 1) Non-slip steel plate deck + bright coping edge strips + real StaticBody3D
	_add_box_mesh(grp, "SteelPlateDeck", Vector3(x_c, y_deck - 0.08, z_mid), Vector3(bridge_w, 0.16, bridge_len), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "DeckEdgeTrimL", Vector3(x_c - half_w + 0.10, y_deck + 0.01, z_mid), Vector3(0.18, 0.04, bridge_len), Vector3.ZERO, m_coping)
	_add_box_mesh(grp, "DeckEdgeTrimR", Vector3(x_c + half_w - 0.10, y_deck + 0.01, z_mid), Vector3(0.18, 0.04, bridge_len), Vector3.ZERO, m_coping)
	_add_static_box(grp, "Col_BridgeDeck", Vector3(x_c, y_deck - 0.25, z_mid), Vector3(bridge_w, 0.50, bridge_len), Vector3.ZERO)

	# 2) Twin heavy under-deck I-beam longitudinal stringers (web + bottom flange)
	for sx in [-1.0, 1.0]:
		var bx: float = x_c + sx * (half_w - 0.22)
		_add_box_mesh(grp, "IBeamWeb_%s" % ("R" if sx > 0 else "L"), Vector3(bx, y_deck - 0.36, z_mid), Vector3(0.14, 0.42, bridge_len + 0.8), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "IBeamFlange_%s" % ("R" if sx > 0 else "L"), Vector3(bx, y_deck - 0.58, z_mid), Vector3(0.32, 0.08, bridge_len + 0.8), Vector3.ZERO, m_iron)

	# Transverse cross-beams every 1.2m
	var bay_count: int = maxi(4, int(round(bridge_len / 1.2)))
	var bay_len: float = bridge_len / float(bay_count)
	for i in range(bay_count + 1):
		var zb: float = z_start + float(i) * bay_len
		_add_box_mesh(grp, "CrossBeam_%02d" % i, Vector3(x_c, y_deck - 0.34, zb), Vector3(bridge_w, 0.24, 0.16), Vector3.ZERO, m_iron)

	# 3) 0.9m-tall riveted cast-iron Warren side trusses on both sides
	var truss_h: float = 0.92
	for sx in [-1.0, 1.0]:
		var side_tag := "R" if sx > 0 else "L"
		var tx: float = x_c + sx * (half_w - 0.08)
		# Top chord (iron + brass handrail cap) & bottom chord
		_add_box_mesh(grp, "TrussTopChord_%s" % side_tag, Vector3(tx, y_deck + truss_h, z_mid), Vector3(0.12, 0.10, bridge_len), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "TrussBrassCap_%s" % side_tag, Vector3(tx, y_deck + truss_h + 0.06, z_mid), Vector3(0.10, 0.05, bridge_len), Vector3.ZERO, m_brass)
		_add_box_mesh(grp, "TrussBotChord_%s" % side_tag, Vector3(tx, y_deck + 0.06, z_mid), Vector3(0.12, 0.10, bridge_len), Vector3.ZERO, m_iron)
		# Truss guard collider
		_add_static_box(grp, "Col_Truss_%s" % side_tag, Vector3(tx, y_deck + truss_h * 0.5, z_mid), Vector3(0.16, truss_h, bridge_len), Vector3.ZERO)

		# Vertical posts + alternating diagonal Warren struts
		for i in range(bay_count + 1):
			var zp: float = z_start + float(i) * bay_len
			_add_box_mesh(grp, "TrussPost_%s_%02d" % [side_tag, i], Vector3(tx, y_deck + truss_h * 0.5, zp), Vector3(0.10, truss_h, 0.10), Vector3.ZERO, m_iron)
			if i < bay_count:
				var z_next: float = zp + bay_len
				var p_a := Vector3(tx, y_deck + (0.08 if i % 2 == 0 else truss_h - 0.04), zp)
				var p_b := Vector3(tx, y_deck + (truss_h - 0.04 if i % 2 == 0 else 0.08), z_next)
				_add_strut_between(grp, "TrussDiag_%s_%02d" % [side_tag, i], p_a, p_b, 0.08, 0.08, m_iron)

	# 4) Heavy masonry wall-pier anchor seat & twin diagonal steel knee-braces
	var z_drum_anchor: float = hall_center.z - RING_OUTER_R + 0.25
	for sx in [-1.0, 1.0]:
		var bx: float = x_c + sx * (half_w - 0.22)
		var tag := "R" if sx > 0 else "L"
		# Masonry wall corbel seat
		_add_box_mesh(grp, "AnchorPierSeat_%s" % tag, Vector3(bx, y_deck - 1.4, z_drum_anchor), Vector3(0.65, 2.8, 0.85), Vector3.ZERO, m_brick)
		# Primary long diagonal knee-brace from drum wall pier to bridge underside
		_add_strut_between(
			grp, "CantileverKneeBrace_%s" % tag,
			Vector3(bx, y_deck - 2.6, z_drum_anchor + 0.2),
			Vector3(bx, y_deck - 0.52, z_start + 2.8),
			0.22, 0.24, m_iron
		)
		# Secondary inner brace from gallery ring rim to bridge underside
		_add_strut_between(
			grp, "RimKneeBrace_%s" % tag,
			Vector3(bx, y_deck - 1.5, z_start - 0.2),
			Vector3(bx, y_deck - 0.52, z_start + 1.6),
			0.16, 0.18, m_iron
		)
		# Variant B: pier-side locking knee-brace anchored into central isolation pier
		if full_extend:
			_add_strut_between(
				grp, "PierDockBrace_%s" % tag,
				Vector3(bx, y_deck - 1.8, z_end + 0.05),
				Vector3(bx, y_deck - 0.52, z_end - 1.8),
				0.18, 0.20, m_iron
			)


# ==============================================================================
# 3. CONTINUOUS WALL-HUGGING HELICAL STEEL STAIRS (E-1 -4m -> E2 +8m, <= 24 deg)
# ==============================================================================
func _build_helical_wall_stairs(
	parent: Node3D,
	m_iron: Material,
	m_wood: Material,
	m_brass: Material,
	m_coping: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "WallHelicalSteelStairs"
	parent.add_child(grp)

	# 3 continuous flights hugging the inner brick drum wall (r = 11.4m, width = 1.6m):
	# Each 4.0m vertical rise spans 56.25 deg (2.5 segments):
	# Centerline arc = 11.4 * 0.98175 = 11.19m -> slope = 19.67 deg
	# Inner-edge arc (r=10.6m) = 10.41m -> slope = 21.02 deg <= 24.0 deg!
	var r_mid: float = 11.4
	var stair_w: float = 1.6
	var d_flight: float = deg_to_rad(56.25)

	# Flight 1: E-1 (-4.0m) -> E0 (0.0m) along SE-E wall
	_build_curved_stair_flight(grp, "Flight_Em1_to_E0", -4.0, 0.0, deg_to_rad(15.0), deg_to_rad(15.0) + d_flight, r_mid, stair_w, 20, -4.0, m_iron, m_wood, m_brass, m_coping)
	# Flight 2: E0 (0.0m) -> E1 (+4.0m) along S-SW wall
	_build_curved_stair_flight(grp, "Flight_E0_to_E1", 0.0, 4.0, deg_to_rad(82.0), deg_to_rad(82.0) + d_flight, r_mid, stair_w, 20, 0.0, m_iron, m_wood, m_brass, m_coping)
	# Flight 3: E1 (+4.0m) -> E2 (+8.0m) along W-NW wall
	_build_curved_stair_flight(grp, "Flight_E1_to_E2", 4.0, 8.0, deg_to_rad(152.0), deg_to_rad(152.0) + d_flight, r_mid, stair_w, 20, 4.0, m_iron, m_wood, m_brass, m_coping)


func _build_curved_stair_flight(
	parent: Node3D,
	fname: String,
	y_start: float,
	y_end: float,
	a_start: float,
	a_end: float,
	r_mid: float,
	width: float,
	step_count: int,
	support_base_y: float,
	m_iron: Material,
	m_wood: Material,
	m_brass: Material,
	m_coping: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var r_in: float = r_mid - width * 0.5
	var r_out: float = r_mid + width * 0.5
	var dy_step: float = (y_end - y_start) / float(step_count)
	var da_step: float = (a_end - a_start) / float(step_count)
	var tread_depth: float = absf(r_mid * da_step) * 1.15

	# 1) Individual walnut + iron treads
	for i in range(step_count):
		var a_mid: float = a_start + (float(i) + 0.5) * da_step
		var y_tread: float = y_start + (float(i) + 1.0) * dy_step
		var pos_t := hall_center + Vector3(cos(a_mid) * r_mid, y_tread - 0.04, sin(a_mid) * r_mid)
		var rot_y := -a_mid
		_add_box_mesh(fnode, "Tread_%02d" % i, pos_t, Vector3(width - 0.12, 0.08, tread_depth), Vector3(0.0, rot_y, 0.0), m_wood)
		# Bright nosing lip on step front for clear visual reading
		var pos_nose := hall_center + Vector3(cos(a_mid) * r_mid, y_tread - 0.02, sin(a_mid) * r_mid)
		_add_box_mesh(fnode, "Nose_%02d" % i, pos_nose, Vector3(width - 0.16, 0.03, 0.08), Vector3(0.0, rot_y, 0.0), m_coping)

	# 2) Twin cast-iron curved side stringers + handrails + smooth collision ramp segments (5 sub-runs)
	var sub_runs: int = 5
	for s in range(sub_runs):
		var t0: float = float(s) / float(sub_runs)
		var t1: float = float(s + 1) / float(sub_runs)
		var sa0: float = lerpf(a_start, a_end, t0)
		var sa1: float = lerpf(a_start, a_end, t1)
		var sy0: float = lerpf(y_start, y_end, t0)
		var sy1: float = lerpf(y_start, y_end, t1)

		# Inner & outer cast-iron inclined stringer beams + brass handrails
		for r_side in [r_in, r_out]:
			var side_tag := "In" if is_equal_approx(r_side, r_in) else "Out"
			var p0 := hall_center + Vector3(cos(sa0) * r_side, sy0 - 0.14, sin(sa0) * r_side)
			var p1 := hall_center + Vector3(cos(sa1) * r_side, sy1 - 0.14, sin(sa1) * r_side)
			_add_strut_between(fnode, "Stringer_%s_%d" % [side_tag, s], p0, p1, 0.28, 0.10, m_iron)

			var h0 := p0 + Vector3(0.0, 1.12, 0.0)
			var h1 := p1 + Vector3(0.0, 1.12, 0.0)
			_add_strut_between(fnode, "Handrail_%s_%d" % [side_tag, s], h0, h1, 0.06, 0.07, m_brass)

			# Baluster post at segment start
			_add_box_mesh(fnode, "RailPost_%s_%d" % [side_tag, s], p0 + Vector3(0.0, 0.56, 0.0), Vector3(0.07, 1.12, 0.07), Vector3.ZERO, m_iron)

		# Smooth helical StaticBody3D ramp collider (strictly <= 24 deg): each half sub-run is an exact
		# convex arc wedge that shares its radial edges with the neighbours -> no ridge/lip at the joints
		for half in range(2):
			var ha0: float = lerpf(sa0, sa1, float(half) * 0.5)
			var ha1: float = lerpf(sa0, sa1, float(half + 1) * 0.5)
			var hy0: float = lerpf(sy0, sy1, float(half) * 0.5)
			var hy1: float = lerpf(sy0, sy1, float(half + 1) * 0.5)
			_add_static_arc_ramp(fnode, "Col_Ramp_%d_%d" % [s, half], ha0, ha1, hy0, hy1, r_in, r_out, 0.24)

		# Grounded steel support columns & wall brackets under intermediate flight stations
		if s > 0:
			var col_h: float = maxf(0.5, sy0 - support_base_y - 0.16)
			var p_col_in := hall_center + Vector3(cos(sa0) * r_in, support_base_y + col_h * 0.5, sin(sa0) * r_in)
			_add_cyl_mesh(fnode, "SupportCol_%d" % s, p_col_in, 0.13, col_h, m_iron)
			# Wall-anchored corbel tie into outer brick drum
			var p_wall := hall_center + Vector3(cos(sa0) * RING_OUTER_R, sy0 - 0.9, sin(sa0) * RING_OUTER_R)
			var p_beam := hall_center + Vector3(cos(sa0) * r_in, sy0 - 0.20, sin(sa0) * r_in)
			_add_strut_between(fnode, "WallTieStrut_%d" % s, p_wall, p_beam, 0.14, 0.14, m_iron)


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS (GROUNDED, ZERO FLOATING)
# ==============================================================================
func _build_variant_b_e1_connector(
	parent: Node3D,
	m_iron: Material,
	m_wood: Material,
	m_coping: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_E1_SwitchbackPlatform"
	parent.add_child(grp)

	# Switchback connector balcony at E1 (+4.0m) on the East-North transition (segs 14..15)
	_build_ring_gallery(
		grp, "E1_ConnectorArc", 4.0, RING_INNER_R - 0.4, RING_OUTER_R, 0.50,
		[14, 15], true, m_wood, m_iron, m_coping, m_brass, []
	)


func _build_variant_c_refuge_balcony(
	parent: Node3D,
	m_iron: Material,
	m_wood: Material,
	m_coping: Material,
	m_brass: Material,
	m_brick: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_AntiFogRefuge_P2m"
	parent.add_child(grp)

	var y_refuge: float = 2.0
	var y_pit: float = -4.0
	var r_in: float = 9.4
	var r_out: float = RING_OUTER_R
	var refuge_segs: Array[int] = [9, 10, 11]

	# 1) Curved refuge platform at +2.0m with wall corbels & full collision
	_build_ring_gallery(
		grp, "RefugeArc_P2m", y_refuge, r_in, r_out, 0.50,
		refuge_segs, true, m_wood, m_iron, m_coping, m_brass, [9], [], true
	)

	# 2) 4 heavy floor-standing steel support columns reaching all the way down to E-1 (-4.0m)
	var d_theta: float = TAU / float(SEG_COUNT)
	var col_h: float = (y_refuge - 0.50) - y_pit
	var col_angles: Array[float] = [
		9.0 * d_theta,
		10.0 * d_theta,
		11.0 * d_theta,
		12.0 * d_theta,
	]
	for i in range(col_angles.size()):
		var ang: float = col_angles[i]
		var cx: float = hall_center.x + cos(ang) * (r_in + 0.35)
		var cz: float = hall_center.z + sin(ang) * (r_in + 0.35)
		# Heavy cast-iron column shaft
		_add_cyl_mesh(grp, "RefugeColumn_%02d" % i, Vector3(cx, y_pit + col_h * 0.5, cz), 0.28, col_h, m_iron)
		# Masonry plinth footing on pit floor
		_add_box_mesh(grp, "RefugePlinth_%02d" % i, Vector3(cx, y_pit + 0.35, cz), Vector3(0.90, 0.70, 0.90), Vector3.ZERO, m_brick)
		# Real column collision
		_add_static_box(grp, "Col_RefugeCol_%02d" % i, Vector3(cx, y_pit + col_h * 0.5, cz), Vector3(0.60, col_h, 0.60), Vector3.ZERO)

		# Diagonal X-bracing between adjacent columns
		if i < col_angles.size() - 1:
			var ang_n: float = col_angles[i + 1]
			var nx: float = hall_center.x + cos(ang_n) * (r_in + 0.35)
			var nz: float = hall_center.z + sin(ang_n) * (r_in + 0.35)
			_add_strut_between(grp, "RefugeXBraceA_%02d" % i, Vector3(cx, y_pit + 0.7, cz), Vector3(nx, y_refuge - 0.6, nz), 0.14, 0.14, m_iron)
			_add_strut_between(grp, "RefugeXBraceB_%02d" % i, Vector3(nx, y_pit + 0.7, nz), Vector3(cx, y_refuge - 0.6, cz), 0.14, 0.14, m_iron)

	# 3) Dedicated access stair from E0 (0.0m) up to +2.0m refuge (28 deg arc, top flush with refuge deck start at 202.5 deg)
	_build_curved_stair_flight(
		grp, "Stair_E0_to_RefugeP2m", 0.0, y_refuge,
		deg_to_rad(REFUGE_STAIR_START_DEG), deg_to_rad(REFUGE_STAIR_END_DEG), 11.4, 1.6, 10, 0.0,
		m_iron, m_wood, m_brass, m_coping
	)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _make_arc_trapezoid_mesh(
	r_in: float,
	r_out: float,
	a0: float,
	a1: float,
	y_bot: float,
	y_top: float
) -> ArrayMesh:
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

	# Top face (+Y)
	_st_quad(st, p_in0_t, p_out0_t, p_out1_t, p_in1_t)
	# Bottom face (-Y)
	_st_quad(st, p_in1_b, p_out1_b, p_out0_b, p_in0_b)
	# Inner face (facing hall center)
	_st_quad(st, p_in0_b, p_in0_t, p_in1_t, p_in1_b)
	# Outer face (against brick drum)
	_st_quad(st, p_out1_b, p_out1_t, p_out0_t, p_out0_b)
	# Start cap
	_st_quad(st, p_out0_b, p_out0_t, p_in0_t, p_in0_b)
	# End cap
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


func _add_cyl_mesh(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material
) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	return _add_mesh_node(parent, cname, cm, pos, Vector3.ZERO, mat, true)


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
	var bm := BoxMesh.new()
	bm.size = Vector3(thick_x, thick_y, length)
	var mi := MeshInstance3D.new()
	mi.name = sname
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


func _add_static_arc_ramp(
	parent: Node3D,
	cname: String,
	a0: float,
	a1: float,
	y0: float,
	y1: float,
	r_in: float,
	r_out: float,
	thickness: float
) -> StaticBody3D:
	var pts := PackedVector3Array()
	for corner in [[a0, y0, r_in], [a0, y0, r_out], [a1, y1, r_out], [a1, y1, r_in]]:
		var ang: float = corner[0]
		var rr: float = corner[2]
		var x: float = hall_center.x + cos(ang) * rr
		var z: float = hall_center.z + sin(ang) * rr
		pts.append(Vector3(x, corner[1], z))
		pts.append(Vector3(x, corner[1] - thickness, z))
	var sb := StaticBody3D.new()
	sb.name = cname
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	cs.shape = hull
	sb.add_child(cs)
	parent.add_child(sb)
	return sb
