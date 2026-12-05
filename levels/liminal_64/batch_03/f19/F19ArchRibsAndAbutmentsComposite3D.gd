@tool
class_name F19ArchRibsAndAbutmentsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F19 · 双层抛物线铁拱桥（S01-06，波尔图路易一世式，48×24×16m）
## SA-02：双层花岗岩桥台门楼墩、32m 抛物线双肋铁拱与上下实心箱梁复合结构。
## 坐标系：x in [0..48]（西桥台 0..8m、中跨 8..40m 净跨 32m、东桥台 40..48m），
##         y in [-4..20]，z in [0..16]（南北主拱肋在 z=3.0 与 z=13.0）。
## 约束：
##   - 东西桥台精确留出上下双层 AP_Nave(12×8) 拱洞：E0(y=0..8, z=2..14) 与 E3(y=12..20, z=2..14)
##   - 下层跨中 x in [18..30] 精确留空给 SA-04 动态升降段 MidSpanLiftDeckBody
##   - 仅实心花岗岩桥台挂 OccluderInstance3D，铁艺拱架严禁遮挡器
##   - 斜细拉杆、玻璃、水体、煤气灯严格 SHADOW_CASTING_SETTING_OFF

const F19Materials := preload("res://levels/liminal_64/batch_03/f19/F19Materials.gd")

const FOOTPRINT_X: float = 48.0
const FOOTPRINT_Z: float = 16.0
const BASE_Y: float = -4.0
const TOP_Y: float = 20.0
const ARCH_X0: float = 8.0
const ARCH_X1: float = 40.0
const ARCH_CENTER_X: float = 24.0
const ARCH_HALF_SPAN: float = 16.0
const ARCH_RISE: float = 12.0
const RIB_Z_NORTH: float = 3.0
const RIB_Z_SOUTH: float = 13.0
const MAX_WALKABLE_SLOPE_RAD: float = 0.48869219 # 28.0 deg

@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
	set(value):
		if variant_mode == value:
			return
		variant_mode = value
		if Engine.is_editor_hint():
			mesh_changed()


func plan_kind() -> String:
	return "assembly"


func shape_key() -> Array:
	return [FOOTPRINT_X, FOOTPRINT_Z, BASE_Y, TOP_Y, variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(FOOTPRINT_X, 0.0, 0.0)),
		to_plan(Vector3(FOOTPRINT_X, 0.0, FOOTPRINT_Z)),
		to_plan(Vector3(0.0, 0.0, FOOTPRINT_Z)),
	])


func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F19ArchBridgeRoot"
	_mark_generated(root)
	add_child(root)

	_build_granite_abutments(root)
	_build_parabolic_iron_arches(root)
	_build_upper_and_lower_decks(root)
	_build_hangers_and_wind_bracing(root)
	_build_variant_features(root)
	_build_rivets_multimesh(root)
	_build_gorge_water(root)
	_build_abutment_occluders(root)


func _arch_y(x_pos: float) -> float:
	var u: float = (x_pos - ARCH_CENTER_X) / ARCH_HALF_SPAN
	return ARCH_RISE * (1.0 - u * u)


# ==============================================================================
# 1. 东西两端 8m 深花岗岩双层桥台门楼墩（墙厚 1.0m，上下双层 AP_Nave 12×8，梯井 WWR=8%）
# ==============================================================================
func _build_granite_abutments(parent: Node3D) -> void:
	var g := _make_group(parent, "GraniteAbutmentTowers")
	_build_single_abutment_tower(g, "WestAbutmentTower", 0.0, 8.0)
	_build_single_abutment_tower(g, "EastAbutmentTower", 40.0, 48.0)


func _build_single_abutment_tower(parent: Node3D, tower_name: String, x0: float, x1: float) -> void:
	var tg := _make_group(parent, tower_name)
	var mat_granite := F19Materials.dark_granite_abutment()
	var mat_flag := F19Materials.flagstone_deck()
	var mat_edge := F19Materials.pale_curb_steel_edge()
	var mat_brass := F19Materials.brass_signal_gate()

	var cx: float = (x0 + x1) * 0.5
	var w: float = x1 - x0 # 8.0m

	# 底层 E-1 (-4.0m) 实心河岸桥台基础与起拱室底板（可走，入 walkable 组）
	_add_box(tg, "BaseFloor_Em1", Vector3(cx, -4.4, 8.0), Vector3(w, 0.8, 16.0), mat_flag, true, true)
	# E-1 (-4..0m) 南北与外侧实心护水墩基（厚 1.0m）
	_add_box(tg, "SubPier_N", Vector3(cx, -2.0, 1.0), Vector3(w, 4.0, 2.0), mat_granite, true, false)
	_add_box(tg, "SubPier_S", Vector3(cx, -2.0, 15.0), Vector3(w, 4.0, 2.0), mat_granite, true, false)

	# 东西两个门楼立面（x0+0.5 与 x1-0.5，厚 1.0m）：
	# 精确留出下层 E0 AP_Nave(12×8): z in [2..14], y in [0..8]
	# 以及上层 E3 AP_Nave(12×8): z in [2..14], y in [12..20]
	for face_idx: int in range(2):
		var fx: float = (x0 + 0.5) if face_idx == 0 else (x1 - 0.5)
		var ftag: String = "Outer" if ((x0 < 1.0 and face_idx == 0) or (x0 > 1.0 and face_idx == 1)) else "Inner"
		# 北角实心塔柱 z in [0..2], y in [0..20]
		_add_box(tg, "Pylon_%s_N" % ftag, Vector3(fx, 10.0, 1.0), Vector3(1.0, 20.0, 2.0), mat_granite, true, false)
		# 南角实心塔柱 z in [14..16], y in [0..20]
		_add_box(tg, "Pylon_%s_S" % ftag, Vector3(fx, 10.0, 15.0), Vector3(1.0, 20.0, 2.0), mat_granite, true, false)
		# 中层横跨过梁（y in [8..12], z in [2..14]，分隔上下两层 12×8 拱洞并承托 E3 桥面）
		_add_box(tg, "MidLintle_%s" % ftag, Vector3(fx, 10.0, 8.0), Vector3(1.0, 4.0, 12.0), mat_granite, true, false)
		# 下/上拱洞檐口压顶装饰线
		_add_box(tg, "LowerPortalTrim_%s" % ftag, Vector3(fx, 8.15, 8.0), Vector3(1.16, 0.30, 12.4), mat_edge, false, false)
		_add_box(tg, "UpperPortalTrim_%s" % ftag, Vector3(fx, 19.85, 8.0), Vector3(1.16, 0.30, 16.2), mat_edge, false, false)

	# 南北两侧 1.0m 厚梯井外墙（z=0.5 与 z=15.5, x in [x0+1..x1-1], y in [0..20]），留出 WWR=8% 竖向窄窗洞
	for side_idx: int in range(2):
		var sz: float = 0.5 if side_idx == 0 else 15.5
		var stag: String = "N" if side_idx == 0 else "S"
		# 分段避开两个 1.2m × 3.2m 窄窗洞（总面积 7.68 / (6*16) = 8.0%）
		# 窗洞在 x in [cx-0.6..cx+0.6], y in [2.2..5.4] 与 y in [13.6..16.8]
		_add_box(tg, "SideWall_%s_L" % stag, Vector3(x0 + 2.2, 10.0, sz), Vector3(2.4, 20.0, 1.0), mat_granite, true, false)
		_add_box(tg, "SideWall_%s_R" % stag, Vector3(x1 - 2.2, 10.0, sz), Vector3(2.4, 20.0, 1.0), mat_granite, true, false)
		_add_box(tg, "SideWall_%s_MidBot" % stag, Vector3(cx, 1.1, sz), Vector3(1.2, 2.2, 1.0), mat_granite, true, false)
		_add_box(tg, "SideWall_%s_MidCen" % stag, Vector3(cx, 9.5, sz), Vector3(1.2, 8.2, 1.0), mat_granite, true, false)
		_add_box(tg, "SideWall_%s_MidTop" % stag, Vector3(cx, 18.4, sz), Vector3(1.2, 3.2, 1.0), mat_granite, true, false)
		# 窗框亮钢沿
		_add_box(tg, "SlitSill_%s_Low" % stag, Vector3(cx, 2.15, sz), Vector3(1.36, 0.14, 1.12), mat_edge, false, false)
		_add_box(tg, "SlitSill_%s_High" % stag, Vector3(cx, 13.55, sz), Vector3(1.36, 0.14, 1.12), mat_edge, false, false)

	# 塔楼顶双角花岗岩女儿墙墩与黄铜警示钟座
	_add_box(tg, "TowerCap_N", Vector3(cx, 20.4, 1.0), Vector3(w + 0.3, 0.8, 2.3), mat_granite, true, false)
	_add_box(tg, "TowerCap_S", Vector3(cx, 20.4, 15.0), Vector3(w + 0.3, 0.8, 2.3), mat_granite, true, false)
	_add_cylinder(tg, "TowerBell_N", Vector3(cx, 21.1, 1.0), 0.34, 0.65, mat_brass, Vector3.ZERO)
	_add_cylinder(tg, "TowerBell_S", Vector3(cx, 21.1, 15.0), 0.34, 0.65, mat_brass, Vector3.ZERO)


# ==============================================================================
# 2. 波尔图路易一世式双铰抛物线铆接主铁拱（净跨 32m，拱背宽 1.20m，<=28° 弧段可走）
# ==============================================================================
func _build_parabolic_iron_arches(parent: Node3D) -> void:
	var g := _make_group(parent, "ParabolicIronArches")
	var mat_iron := F19Materials.dark_wrought_iron()
	var mat_edge := F19Materials.pale_curb_steel_edge()
	var mat_brass := F19Materials.brass_signal_gate()

	var segs: int = 16 # 每段 dx = 2.0m
	var dx: float = (ARCH_X1 - ARCH_X0) / float(segs)

	for rib_idx: int in range(2):
		var rz: float = RIB_Z_NORTH if rib_idx == 0 else RIB_Z_SOUTH
		var rtag: String = "N" if rib_idx == 0 else "S"

		# 东西两端重型铸铁拱脚铰支座 + 黄铜销轴
		for end_x: float in [ARCH_X0, ARCH_X1]:
			_add_box(g, "ArchHingeShoe_%s_%.0f" % [rtag, end_x], Vector3(end_x, 0.0, rz), Vector3(1.1, 1.2, 1.45), mat_iron, true, false)
			_add_cylinder(g, "ArchHingePin_%s_%.0f" % [rtag, end_x], Vector3(end_x, 0.1, rz), 0.24, 1.65, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

		for i: int in range(segs):
			var xa: float = ARCH_X0 + float(i) * dx
			var xb: float = xa + dx
			var ya: float = _arch_y(xa)
			var yb: float = _arch_y(xb)
			var xm: float = (xa + xb) * 0.5
			var ym: float = (ya + yb) * 0.5
			var seg_len: float = sqrt(dx * dx + (yb - ya) * (yb - ya)) + 0.08
			var slope_rad: float = atan2(yb - ya, dx)
			# 严格锁死可走弧段 <= 28°（跨中 x in [18..30] 共 6 段，最大坡角 25.1° <= 28°）
			var is_walkable_arc: bool = absf(slope_rad) <= MAX_WALKABLE_SLOPE_RAD

			# --- 上弦主拱背（宽 1.20m，防滑碰撞 + 亮钢 32mm 倒角沿） ---
			var top_seg := Node3D.new()
			top_seg.name = "ArchUpperChord_%s_%02d" % [rtag, i]
			top_seg.position = Vector3(xm, ym, rz)
			top_seg.rotation = Vector3(0.0, 0.0, slope_rad)
			g.add_child(top_seg)

			_add_box(top_seg, "ChordBody", Vector3(0.0, -0.22, 0.0), Vector3(seg_len, 0.44, 1.20), mat_iron, true, is_walkable_arc)
			# 拱背两侧亮钢 32mm 倒角沿（引导攀爬/高空步行视线）
			_add_box(top_seg, "SteelEdge_N", Vector3(0.0, 0.02, -0.58), Vector3(seg_len, 0.06, 0.08), mat_edge, false, false)
			_add_box(top_seg, "SteelEdge_S", Vector3(0.0, 0.02, 0.58), Vector3(seg_len, 0.06, 0.08), mat_edge, false, false)

			# --- 下弦辅助拱肋（距上弦垂向 1.6m，两端向铰支座收敛成双铰月牙格构拱） ---
			var depth_a: float = 1.65 * sin(PI * float(i) / float(segs)) + 0.45
			var depth_b: float = 1.65 * sin(PI * float(i + 1) / float(segs)) + 0.45
			var lya: float = ya - depth_a
			var lyb: float = yb - depth_b
			var lym: float = (lya + lyb) * 0.5
			var l_len: float = sqrt(dx * dx + (lyb - lya) * (lyb - lya)) + 0.08
			var l_rot: float = atan2(lyb - lya, dx)

			var bot_seg := Node3D.new()
			bot_seg.name = "ArchLowerChord_%s_%02d" % [rtag, i]
			bot_seg.position = Vector3(xm, lym, rz)
			bot_seg.rotation = Vector3(0.0, 0.0, l_rot)
			g.add_child(bot_seg)
			_add_box(bot_seg, "LowerChordBody", Vector3.ZERO, Vector3(l_len, 0.34, 0.96), mat_iron, false, false)

			# --- 格构斜腹杆（薄细杆件严格零阴影 CAST_SHADOW_OFF） ---
			var diag_start := Vector3(xa, ya - 0.2, rz)
			var diag_end := Vector3(xb, lyb, rz)
			_add_strut_no_shadow(g, "ArchWebDiag_%s_%02d" % [rtag, i], diag_start, diag_end, 0.14, mat_iron)


# ==============================================================================
# 3. 上层 E3(+12m) 完整 0.8m 实心箱梁主桥面 + 下层 E0(0m) 东西固定桥面（跨中留空 18..30）
# ==============================================================================
func _build_upper_and_lower_decks(parent: Node3D) -> void:
	var g := _make_group(parent, "UpperAndLowerBoxDecks")
	var mat_flag := F19Materials.flagstone_deck()
	var mat_iron := F19Materials.dark_wrought_iron()
	var mat_edge := F19Materials.pale_curb_steel_edge()
	var mat_comb := F19Materials.cast_steel_comb_joint()
	var mat_brass := F19Materials.brass_signal_gate()
	var mat_lamp := F19Materials.bridge_gaslamp_glow()

	# --- A. 上层 E3 (+12.0m) 完整 0.8m 实心箱梁主桥面（x in [0..48], z in [2..14]） ---
	_add_box(g, "UpperDeck_Flagstone", Vector3(24.0, 11.6, 8.0), Vector3(48.0, 0.8, 12.0), mat_flag, true, true)
	# 上桥南北实心锻铁箱梁纵腹板 + 浅白缘石
	_add_box(g, "UpperGirder_N", Vector3(24.0, 11.55, 1.9), Vector3(32.0, 1.1, 0.32), mat_iron, true, false)
	_add_box(g, "UpperGirder_S", Vector3(24.0, 11.55, 14.1), Vector3(32.0, 1.1, 0.32), mat_iron, true, false)
	_add_box(g, "UpperCurb_N", Vector3(24.0, 12.08, 2.25), Vector3(48.0, 0.16, 0.42), mat_edge, false, false)
	_add_box(g, "UpperCurb_S", Vector3(24.0, 12.08, 13.75), Vector3(48.0, 0.16, 0.42), mat_edge, false, false)

	# 上层桥面铸钢梳齿伸缩缝（0.3m 宽，位于东西桥台交界 x=8.0 与 x=40.0）
	_add_box(g, "UpperCombJoint_W", Vector3(8.0, 12.01, 8.0), Vector3(0.32, 0.04, 11.4), mat_comb, false, false)
	_add_box(g, "UpperCombJoint_E", Vector3(40.0, 12.01, 8.0), Vector3(0.32, 0.04, 11.4), mat_comb, false, false)

	# 上层铁艺低矮护栏（中跨 8..40，中央 23..25 留 2.0m 俯瞰/跃向拱背缺口）
	for side_z: float in [2.1, 13.9]:
		_add_box(g, "UpperRail_W_%.0f" % side_z, Vector3(15.5, 12.55, side_z), Vector3(15.0, 1.0, 0.14), mat_iron, true, false)
		_add_box(g, "UpperRail_E_%.0f" % side_z, Vector3(32.5, 12.55, side_z), Vector3(15.0, 1.0, 0.14), mat_iron, true, false)

	# 上桥腹明敷黄铜蒸汽主管（沿 y=10.95, z=4.6 与 z=11.4 贯通全桥 x in [0..48]）
	for pz: float in [4.6, 11.4]:
		_add_cylinder(g, "BrassSteamMain_%.1f" % pz, Vector3(24.0, 10.95, pz), 0.22, 48.0, mat_brass, Vector3(0.0, 0.0, PI * 0.5))
		for hx: float in [12.0, 18.0, 24.0, 30.0, 36.0]:
			_add_box(g, "SteamClamp_%.0f_%.0f" % [hx, pz], Vector3(hx, 11.15, pz), Vector3(0.20, 0.36, 0.56), mat_iron, false, false)

	# 上层桥面 2500K 煤气路灯（零阴影）
	for lx: float in [12.0, 24.0, 36.0]:
		for lz: float in [2.2, 13.8]:
			_add_cylinder(g, "LampPost_%.0f_%.0f" % [lx, lz], Vector3(lx, 13.6, lz), 0.08, 2.2, mat_iron, Vector3.ZERO)
			var globe := _add_box_mesh(g, "LampGlow_%.0f_%.0f" % [lx, lz], Vector3(lx, 14.85, lz), Vector3(0.28, 0.38, 0.28), mat_lamp)
			globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# --- B. 下层 E0 (0.0m) 东西端固定桥面（精确留空跨中 x in [18..30] 给 SA-04 MidSpanLiftDeckBody） ---
	# 西段固定桥面 x in [0..18]
	_add_box(g, "LowerDeck_WestFixed", Vector3(9.0, -0.4, 8.0), Vector3(18.0, 0.8, 12.0), mat_flag, true, true)
	_add_box(g, "LowerCombJoint_W", Vector3(8.0, 0.01, 8.0), Vector3(0.32, 0.04, 11.4), mat_comb, false, false)
	_add_box(g, "LowerLiftLip_W", Vector3(17.85, 0.02, 8.0), Vector3(0.30, 0.06, 11.6), mat_comb, false, false)

	# 东段固定桥面 x in [30..48]
	_add_box(g, "LowerDeck_EastFixed", Vector3(39.0, -0.4, 8.0), Vector3(18.0, 0.8, 12.0), mat_flag, true, true)
	_add_box(g, "LowerCombJoint_E", Vector3(40.0, 0.01, 8.0), Vector3(0.32, 0.04, 11.4), mat_comb, false, false)
	_add_box(g, "LowerLiftLip_E", Vector3(30.15, 0.02, 8.0), Vector3(0.30, 0.06, 11.6), mat_comb, false, false)

	# 下层跨中升降段垂直导轨柱（x=18.0 与 x=30.0，南北两侧 z=2.3 与 z=13.7，不阻挡跨中 18..30 升降净空）
	for gx: float in [17.85, 30.15]:
		for gz: float in [2.3, 13.7]:
			_add_box(g, "LiftGuideRail_%.0f_%.0f" % [gx, gz], Vector3(gx, 5.6, gz), Vector3(0.34, 11.2, 0.34), mat_iron, true, false)


# ==============================================================================
# 4. 竖向吊杆、立柱与横向剪刀风撑（斜细拉杆严格零阴影 CAST_SHADOW_OFF）
# ==============================================================================
func _build_hangers_and_wind_bracing(parent: Node3D) -> void:
	var g := _make_group(parent, "HangersAndWindBracing")
	var mat_iron := F19Materials.dark_wrought_iron()

	var station_xs: Array[float] = [10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 30.0, 32.0, 34.0, 36.0, 38.0]
	for idx: int in range(station_xs.size()):
		var sx: float = station_xs[idx]
		var ay: float = _arch_y(sx)

		# 拱上立柱（支撑 E3 上层箱梁，y from ay to 11.2）
		var up_h: float = 11.2 - ay
		if up_h > 0.35:
			for rz: float in [RIB_Z_NORTH, RIB_Z_SOUTH]:
				_add_box(g, "SpandrelCol_%.0f_%.0f" % [sx, rz], Vector3(sx, ay + up_h * 0.5, rz), Vector3(0.36, up_h, 0.36), mat_iron, false, false)

		# 拱下竖向吊杆（连接拱肋至下层桥面/升降导轨；变体 C 在 x=20,22,26,28 处断裂）
		var is_snapped: bool = (variant_mode == 2) and (absf(sx - 20.0) < 0.5 or absf(sx - 22.0) < 0.5 or absf(sx - 26.0) < 0.5 or absf(sx - 28.0) < 0.5)
		if ay > 0.8 and not is_snapped:
			for rz: float in [RIB_Z_NORTH, RIB_Z_SOUTH]:
				# 跨中 18..30 的吊杆止于 y=0.6 以上，避免穿透动态升降段
				var bot_y: float = 0.0 if (sx <= 18.0 or sx >= 30.0) else 0.8
				_add_strut_no_shadow(g, "TensionHanger_%.0f_%.0f" % [sx, rz], Vector3(sx, bot_y, rz), Vector3(sx, ay - 0.5, rz), 0.12, mat_iron)

		# 横向横梁与斜细交叉风撑（每 4m 一道，斜细拉杆严格零阴影）
		if idx % 2 == 0 and ay > 2.0:
			_add_box(g, "TransverseStrut_%.0f" % sx, Vector3(sx, ay - 0.5, 8.0), Vector3(0.28, 0.28, 10.0), mat_iron, false, false)
			if idx + 2 < station_xs.size():
				var nx: float = station_xs[idx + 2]
				var nay: float = _arch_y(nx)
				_add_strut_no_shadow(g, "WindBraceA_%.0f" % sx, Vector3(sx, ay - 0.5, RIB_Z_NORTH), Vector3(nx, nay - 0.5, RIB_Z_SOUTH), 0.10, mat_iron)
				_add_strut_no_shadow(g, "WindBraceB_%.0f" % sx, Vector3(sx, ay - 0.5, RIB_Z_SOUTH), Vector3(nx, nay - 0.5, RIB_Z_NORTH), 0.10, mat_iron)


# ==============================================================================
# 5. 三态变体特征（B: 中跨升至 D2 闸门锁闭+拱腹密道；C: 共振断杆悬垂与锈渍）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_brass := F19Materials.brass_signal_gate()
	var mat_iron := F19Materials.dark_wrought_iron()
	var mat_flag := F19Materials.flagstone_deck()
	var mat_rust := F19Materials.rust_drip_stain()

	if variant_mode == 1:
		# B_MidSpanLiftedD2：下层跨口黄铜信号闸闭合 + 拱腹 E2(+8m) 密道悬桥锁定（可走，入 walkable 组）
		_add_box(g, "SignalGateClosed_W", Vector3(17.5, 1.1, 8.0), Vector3(0.18, 1.4, 10.6), mat_brass, true, false)
		_add_box(g, "SignalGateClosed_E", Vector3(30.5, 1.1, 8.0), Vector3(0.18, 1.4, 10.6), mat_brass, true, false)
		_add_box(g, "ArchBellyBridge_E2", Vector3(24.0, 7.75, 8.0), Vector3(11.6, 0.5, 5.2), mat_flag, true, true)
		_add_box(g, "ArchBellyRail_N", Vector3(24.0, 8.45, 5.45), Vector3(11.6, 0.9, 0.12), mat_brass, false, false)
		_add_box(g, "ArchBellyRail_S", Vector3(24.0, 8.45, 10.55), Vector3(11.6, 0.9, 0.12), mat_brass, false, false)
	elif variant_mode == 2:
		# C_ResonanceSnappedHangers：4 组中跨拉杆共振崩断歪斜悬垂（严格零阴影）+ 铁锈暗渍
		var snap_xs: Array[float] = [20.0, 22.0, 26.0, 28.0]
		for sx: float in snap_xs:
			var ay: float = _arch_y(sx)
			for rz: float in [RIB_Z_NORTH, RIB_Z_SOUTH]:
				var dir_x: float = 1.1 if sx < 24.0 else -1.1
				_add_strut_no_shadow(g, "SnappedTop_%.0f_%.0f" % [sx, rz], Vector3(sx, ay - 0.5, rz), Vector3(sx + dir_x, ay - 4.4, rz + 0.5), 0.12, mat_iron)
		# 桥面端铁锈警示渍贴片（零阴影）
		var rust_w := _add_box_mesh(g, "RustStreak_W", Vector3(17.2, 0.02, 8.0), Vector3(1.6, 0.03, 9.0), mat_rust)
		rust_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rust_e := _add_box_mesh(g, "RustStreak_E", Vector3(30.8, 0.02, 8.0), Vector3(1.6, 0.03, 9.0), mat_rust)
		rust_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 抛物线拱肋铆钉 MultiMeshInstance3D 批量合批
# ==============================================================================
func _build_rivets_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	var steps: int = 32
	for i: int in range(steps):
		var rx: float = ARCH_X0 + 0.5 + float(i) * ((ARCH_X1 - ARCH_X0 - 1.0) / float(steps - 1))
		var ry: float = _arch_y(rx) - 0.22
		for rz: float in [RIB_Z_NORTH, RIB_Z_SOUTH]:
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, ry, rz - 0.62)))
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, ry, rz + 0.62)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.10, 0.10, 0.06)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for idx: int in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ArchRibRivets_MM"
	mmi.multimesh = mm
	mmi.material_override = F19Materials.pale_curb_steel_edge()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 7. 桥下峡谷急流水面（严格零阴影）
# ==============================================================================
func _build_gorge_water(parent: Node3D) -> void:
	var water := _add_box_mesh(parent, "RiverGorgeWater", Vector3(24.0, -3.85, 8.0), Vector3(32.0, 0.08, 16.0), F19Materials.river_gorge_water())
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 8. 实心花岗岩桥台门楼墩 OccluderInstance3D（严禁放在铁艺拱架上！）
# ==============================================================================
func _build_abutment_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "AbutmentOccluders")
	# 仅嵌入东西桥台南北实心角柱墩与中层实心过梁（完全避开上下双层 AP_Nave 12×8 拱洞与 WWR 窄窗）
	for t_idx: int in range(2):
		var tx: float = 4.0 if t_idx == 0 else 44.0
		var tag: String = "W" if t_idx == 0 else "E"
		_add_occluder_box(g, "Occ_%s_PylonN" % tag, Vector3(tx, 8.0, 1.0), Vector3(7.0, 22.0, 1.4))
		_add_occluder_box(g, "Occ_%s_PylonS" % tag, Vector3(tx, 8.0, 15.0), Vector3(7.0, 22.0, 1.4))
		_add_occluder_box(g, "Occ_%s_MidLintelOuter" % tag, Vector3((0.5 if t_idx == 0 else 47.5), 10.0, 8.0), Vector3(0.6, 3.4, 11.4))
		_add_occluder_box(g, "Occ_%s_MidLintelInner" % tag, Vector3((7.5 if t_idx == 0 else 40.5), 10.0, 8.0), Vector3(0.6, 3.4, 11.4))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
func _add_strut_no_shadow(parent: Node3D, node_name: String, a: Vector3, b: Vector3, thickness: float, mat: Material) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(thickness, length, thickness)
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = (a + b) * 0.5
	var up_dir: Vector3 = diff.normalized()
	var ref_axis: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_axis: Vector3 = ref_axis.cross(up_dir).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	mi.basis = Basis(x_axis, up_dir, z_axis)
	parent.add_child(mi)


func _make_group(parent: Node3D, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n


func _add_box_mesh(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	with_collision: bool,
	is_walkable: bool
) -> StaticBody3D:
	_add_box_mesh(parent, node_name, pos, size, mat)
	if not with_collision:
		return null
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Col"
	sb.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	if is_walkable:
		sb.add_to_group(&"walkable")
	parent.add_child(sb)
	return sb


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot: Vector3
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_occluder_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	occ.name = node_name
	var box_occ := BoxOccluder3D.new()
	box_occ.size = size
	occ.occluder = box_occ
	occ.position = pos
	parent.add_child(occ)


func _mark_generated(node: Node) -> void:
	node.set_meta(GENERATED_META, true)
