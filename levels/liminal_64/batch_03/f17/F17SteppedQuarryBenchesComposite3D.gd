@tool
class_name F17SteppedQuarryBenchesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F17 · 同心阶梯露天采石场（S10-03，44×44×20m）
## SA-02：同心四级爆破岩壁台阶、爆破避险洞与挡土翼墙复合结构。
## 坐标系：x in [0..44], y in [-12..8], z in [0..44]，中心 (22.0, 0.0, 22.0)，露天无顶 WWR=0%。
## 开放端口：
##   - N/E2  AP_Chasm(24×12)   pos=(22, 8, 0)   -> x in [10..34], y>=8 净空（北缘溢流明渠贴西侧通向 F18）
##   - E/E1  AP_Nave(12×8)     pos=(44, 4, 22)  -> z in [16..28], y in [4..12] 净空
##   - S/E0  AP_Nave(12×8)     pos=(22, 0, 44)  -> x in [16..28], y in [0..8] 贯通切口
##   - W/E-1 AP_Gallery(6×4)   pos=(0, -4, 22)  -> z in [19..25], y in [-4..0] 岩凿暗道端口
##   - UP/E3 AP_Shaft(24×24)   pos=(22, 8, 22)  -> 露天全开放坑口

const F17Materials := preload("res://levels/liminal_64/batch_03/f17/F17Materials.gd")

const FOOTPRINT_X: float = 44.0
const FOOTPRINT_Z: float = 44.0
const BASE_Y: float = -12.0
const TOP_Y: float = 8.0

@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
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
	root.name = "F17SteppedQuarryRoot"
	_mark_generated(root)
	add_child(root)

	_build_sump_and_pit_floor(root)
	_build_concentric_benches(root)
	_build_vertical_quarry_faces(root)
	_build_west_portal_gallery(root)
	_build_perimeter_wing_walls(root)
	_build_blast_shelters_and_magazines(root)
	_build_north_overflow_flume(root)
	_build_water_level_gauges(root)
	_build_timber_guard_posts_and_ruts(root)
	_build_quarry_water(root)
	_build_east_niche_and_variant_c_rockslide(root)
	_build_drill_holes_multimesh(root)
	_build_rock_core_occluders(root)


# ==============================================================================
# 1. 中央泵坑 (E-3, y=-12m) 与 坑底石坪 (E-2, y=-8m)
# ==============================================================================
func _build_sump_and_pit_floor(parent: Node3D) -> void:
	var g := _make_group(parent, "SumpAndPitFloor")
	var mat_dust := F17Materials.stone_dust_bench()
	var mat_slate := F17Materials.split_welsh_slate()
	var mat_edge := F17Materials.fresh_chiseled_edge()
	var mat_iron := F17Materials.cast_iron_flume()

	# E-3 中央泵坑底板 x in [16..28], z in [16..28], 顶面 y=-12.0, 厚 1.2m 防穿模
	_add_box(g, "SumpFloor_Em3", Vector3(22.0, -12.6, 22.0), Vector3(12.0, 1.2, 12.0), mat_dust, true, true)

	# 泵坑铸铁排水篦子（十字暗沟盖板）
	_add_box(g, "SumpGrate_NS", Vector3(22.0, -11.96, 22.0), Vector3(1.4, 0.08, 10.4), mat_iron, false, false)
	_add_box(g, "SumpGrate_EW", Vector3(22.0, -11.96, 22.0), Vector3(10.4, 0.08, 1.4), mat_iron, false, false)

	# E-3 -> E-2 垂直泵坑岩壁（y=-12..-8，厚 1.2m 实心板岩护壁）
	_add_box(g, "SumpWall_N", Vector3(22.0, -10.0, 15.4), Vector3(14.4, 4.0, 1.2), mat_slate, true, false)
	_add_box(g, "SumpWall_S", Vector3(22.0, -10.0, 28.6), Vector3(14.4, 4.0, 1.2), mat_slate, true, false)
	_add_box(g, "SumpWall_W", Vector3(15.4, -10.0, 22.0), Vector3(1.2, 4.0, 12.0), mat_slate, true, false)
	_add_box(g, "SumpWall_E", Vector3(28.6, -10.0, 22.0), Vector3(1.2, 4.0, 12.0), mat_slate, true, false)

	# E-2 坑底石坪环（x in [12..32], z in [12..32] 挖空 [16..28]×[16..28]，顶面 y=-8.0，厚 1.0m）
	_add_ring_bench(g, "Bench_Em2", 12.0, 32.0, 16.0, 28.0, -8.0, 1.0, mat_dust, mat_edge, false, 0.0, 0.0)

	# E-2 外围底层实心岩基裙座（y=-13.0..-9.0），确保坑底封壳厚 >= 1.0m 无漏光
	_add_box(g, "UnderPitSkirt_N", Vector3(22.0, -11.0, 13.4), Vector3(22.0, 4.0, 2.8), mat_slate, false, false)
	_add_box(g, "UnderPitSkirt_S", Vector3(22.0, -11.0, 30.6), Vector3(22.0, 4.0, 2.8), mat_slate, false, false)
	_add_box(g, "UnderPitSkirt_W", Vector3(13.4, -11.0, 22.0), Vector3(2.8, 4.0, 14.4), mat_slate, false, false)
	_add_box(g, "UnderPitSkirt_E", Vector3(30.6, -11.0, 22.0), Vector3(2.8, 4.0, 14.4), mat_slate, false, false)


# ==============================================================================
# 2. 四级同心实心板岩大台阶（E-1 / E0 / E1 / E2）
# ==============================================================================
func _build_concentric_benches(parent: Node3D) -> void:
	var g := _make_group(parent, "ConcentricBenches")
	var mat_dust := F17Materials.stone_dust_bench()
	var mat_edge := F17Materials.fresh_chiseled_edge()

	# Tier 1: E-1 (-4.0m), 外框 [8..36], 内框 [12..32], 宽 4.0m, 实心厚 1.0m
	_add_ring_bench(g, "Bench_Em1", 8.0, 36.0, 12.0, 32.0, -4.0, 1.0, mat_dust, mat_edge, false, 0.0, 0.0)

	# Tier 2: E0 (0.0m), 外框 [4..40], 内框 [8..36], 宽 4.0m, 实心厚 1.0m
	_add_ring_bench(g, "Bench_E0", 4.0, 40.0, 8.0, 36.0, 0.0, 1.0, mat_dust, mat_edge, false, 0.0, 0.0)

	# F17_S_E0 南向端口贯通门槛坪（x in [16..28], z in [40..44], y=0.0）
	_add_box(g, "PortalApron_S_E0", Vector3(22.0, -0.5, 42.0), Vector3(12.0, 1.0, 4.0), mat_dust, true, true)
	_add_box(g, "PortalEdge_S_E0", Vector3(22.0, 0.02, 43.92), Vector3(12.0, 0.08, 0.16), mat_edge, false, false)

	# Tier 3: E1 (+4.0m), 外框 [0..44], 内框 [4..40], 南侧在 x in [16..28] 断开以留出 F17_S_E0 (AP_Nave 12×8)
	_add_ring_bench(g, "Bench_E1", 0.0, 44.0, 4.0, 40.0, 4.0, 1.0, mat_dust, mat_edge, true, 16.0, 28.0)

	# Tier 4: E2 (+8.0m) 坑口北侧巡检环与南侧双翼巡检坪（北侧承载 F17_N_E2 AP_Chasm 24×12）
	_add_box(g, "RimPatrol_E2_N", Vector3(22.0, 7.5, 2.0), Vector3(44.0, 1.0, 4.0), mat_dust, true, true)
	_add_box(g, "RimEdge_E2_N", Vector3(22.0, 8.02, 3.94), Vector3(44.0, 0.10, 0.14), mat_edge, false, false)

	# 南侧 E2 巡检坪在 x in [16..28] 断开以完全净空 F17_S_E0
	_add_box(g, "RimPatrol_E2_SW", Vector3(8.0, 7.5, 42.0), Vector3(16.0, 1.0, 4.0), mat_dust, true, true)
	_add_box(g, "RimEdge_E2_SW", Vector3(8.0, 8.02, 40.06), Vector3(16.0, 0.10, 0.14), mat_edge, false, false)
	_add_box(g, "RimPatrol_E2_SE", Vector3(36.0, 7.5, 42.0), Vector3(16.0, 1.0, 4.0), mat_dust, true, true)
	_add_box(g, "RimEdge_E2_SE", Vector3(36.0, 8.02, 40.06), Vector3(16.0, 0.10, 0.14), mat_edge, false, false)

	# 西侧 E2 高位挡土巡检肩台（x in [0..4], z in [4..40], y=8.0，与北南 E2 闭合形成西高东低的矿坑脊线）
	_add_box(g, "RimPatrol_E2_W", Vector3(2.0, 7.5, 22.0), Vector3(4.0, 1.0, 36.0), mat_dust, true, true)
	_add_box(g, "RimEdge_E2_W", Vector3(3.94, 8.02, 22.0), Vector3(0.14, 0.10, 36.0), mat_edge, false, false)

	# 东侧 E2 巡检翼台仅覆 z in [4..16] 与 z in [28..40]，精确留空 F17_E_E1 (z in [16..28], y in [4..12])
	_add_box(g, "RimPatrol_E2_EN", Vector3(42.0, 7.5, 10.0), Vector3(4.0, 1.0, 12.0), mat_dust, true, true)
	_add_box(g, "RimEdge_E2_EN", Vector3(40.06, 8.02, 10.0), Vector3(0.14, 0.10, 12.0), mat_edge, false, false)
	_add_box(g, "RimPatrol_E2_ES", Vector3(42.0, 7.5, 34.0), Vector3(4.0, 1.0, 12.0), mat_dust, true, true)
	_add_box(g, "RimEdge_E2_ES", Vector3(40.06, 8.02, 34.0), Vector3(0.14, 0.10, 12.0), mat_edge, false, false)


func _add_south_wing_wall(parent: Node3D, base_name: String, cx: float, mat: Material) -> void:
	# 原整块 1.2 x 8 x 4（y 0..8, z 40..44）拆成：北端实心柱、门洞下的路基（顶面 y=4 与 E1 廊面齐平）、门洞上过梁
	_add_box(parent, base_name + "_Post", Vector3(cx, 4.0, 40.6), Vector3(1.2, 8.0, 1.2), mat, true, false)
	_add_box(parent, base_name + "_Sill", Vector3(cx, 2.0, 42.6), Vector3(1.2, 4.0, 2.8), mat, true, false)
	_add_box(parent, base_name + "_Lintel", Vector3(cx, 7.1, 42.6), Vector3(1.2, 1.8, 2.8), mat, true, false)


func _add_ring_bench(
	parent: Node3D,
	prefix: String,
	o_min: float,
	o_max: float,
	i_min: float,
	i_max: float,
	top_y: float,
	thickness: float,
	mat_dust: Material,
	mat_edge: Material,
	split_south: bool,
	gap_x0: float,
	gap_x1: float
) -> void:
	var cy: float = top_y - thickness * 0.5
	var full_w: float = o_max - o_min
	var mid_c: float = (o_min + o_max) * 0.5
	var band_n: float = i_min - o_min
	var band_s: float = o_max - i_max
	var inner_len: float = i_max - i_min
	var edge_y: float = top_y + 0.02

	# 北条带
	_add_box(parent, prefix + "_N", Vector3(mid_c, cy, o_min + band_n * 0.5), Vector3(full_w, thickness, band_n), mat_dust, true, true)
	_add_box(parent, prefix + "_EdgeN", Vector3(mid_c, edge_y, i_min - 0.07), Vector3(inner_len + 0.28, 0.08, 0.14), mat_edge, false, false)

	# 南条带（可按南端口切口断开）
	if not split_south:
		_add_box(parent, prefix + "_S", Vector3(mid_c, cy, i_max + band_s * 0.5), Vector3(full_w, thickness, band_s), mat_dust, true, true)
		_add_box(parent, prefix + "_EdgeS", Vector3(mid_c, edge_y, i_max + 0.07), Vector3(inner_len + 0.28, 0.08, 0.14), mat_edge, false, false)
	else:
		var lw: float = gap_x0 - o_min
		var rw: float = o_max - gap_x1
		if lw > 0.1:
			_add_box(parent, prefix + "_SW", Vector3(o_min + lw * 0.5, cy, i_max + band_s * 0.5), Vector3(lw, thickness, band_s), mat_dust, true, true)
			_add_box(parent, prefix + "_EdgeSW", Vector3((i_min + gap_x0) * 0.5, edge_y, i_max + 0.07), Vector3(maxf(0.2, gap_x0 - i_min), 0.08, 0.14), mat_edge, false, false)
		if rw > 0.1:
			_add_box(parent, prefix + "_SE", Vector3(gap_x1 + rw * 0.5, cy, i_max + band_s * 0.5), Vector3(rw, thickness, band_s), mat_dust, true, true)
			_add_box(parent, prefix + "_EdgeSE", Vector3((gap_x1 + i_max) * 0.5, edge_y, i_max + 0.07), Vector3(maxf(0.2, i_max - gap_x1), 0.08, 0.14), mat_edge, false, false)

	# 西条带
	_add_box(parent, prefix + "_W", Vector3(o_min + band_n * 0.5, cy, mid_c), Vector3(band_n, thickness, inner_len), mat_dust, true, true)
	_add_box(parent, prefix + "_EdgeW", Vector3(i_min - 0.07, edge_y, mid_c), Vector3(0.14, 0.08, inner_len), mat_edge, false, false)

	# 东条带
	_add_box(parent, prefix + "_E", Vector3(i_max + band_s * 0.5, cy, mid_c), Vector3(band_s, thickness, inner_len), mat_dust, true, true)
	_add_box(parent, prefix + "_EdgeE", Vector3(i_max + 0.07, edge_y, mid_c), Vector3(0.14, 0.08, inner_len), mat_edge, false, false)


# ==============================================================================
# 3. 四级垂直劈裂板岩台阶壁面（精确留出避险洞、端口切口与东侧石龛）
# ==============================================================================
func _build_vertical_quarry_faces(parent: Node3D) -> void:
	var g := _make_group(parent, "VerticalQuarryFaces")
	var mat_slate := F17Materials.split_welsh_slate()

	# --- Step 1: y in [-8.0..-4.0], 围合框 [12..32]×[12..32]，厚 1.2m（向外实心侵入） ---
	# 北面 z=11.4, x in [12..32]，留出避险洞 x in [20.5..23.5], y in [-8..-4.6]
	_add_wall_x_with_opening(g, "Face_Step1_N", 12.0, 32.0, 11.4, 1.2, -8.0, -4.0, 20.5, 23.5, -8.0, -4.6, mat_slate)
	# 南面 z=32.6, 全实心
	_add_box(g, "Face_Step1_S", Vector3(22.0, -6.0, 32.6), Vector3(22.4, 4.0, 1.2), mat_slate, true, false)
	# 西面 x=11.4, z in [12..32]，留出避险洞 z in [20.5..23.5], y in [-8..-4.6]
	_add_wall_z_with_opening(g, "Face_Step1_W", 12.0, 32.0, 11.4, 1.2, -8.0, -4.0, 20.5, 23.5, -8.0, -4.6, mat_slate)
	# 东面 x=32.6, 全实心
	_add_box(g, "Face_Step1_E", Vector3(32.6, -6.0, 22.0), Vector3(1.2, 4.0, 22.4), mat_slate, true, false)

	# --- Step 2: y in [-4.0..0.0], 围合框 [8..36]×[8..36]，厚 1.2m ---
	# 北面 z=7.4, 留出炸药洞 x in [20.5..23.5], y in [-4..-0.6]
	_add_wall_x_with_opening(g, "Face_Step2_N", 8.0, 36.0, 7.4, 1.2, -4.0, 0.0, 20.5, 23.5, -4.0, -0.6, mat_slate)
	# 南面 z=36.6, 留出避险洞 x in [20.5..23.5], y in [-4..-0.6]
	_add_wall_x_with_opening(g, "Face_Step2_S", 8.0, 36.0, 36.6, 1.2, -4.0, 0.0, 20.5, 23.5, -4.0, -0.6, mat_slate)
	# 西面 x=7.4, 留出 F17_W_Em1 端口洞口 z in [19.0..25.0], y in [-4.0..0.0]
	_add_wall_z_with_opening(g, "Face_Step2_W", 8.0, 36.0, 7.4, 1.2, -4.0, 0.0, 19.0, 25.0, -4.0, 0.0, mat_slate)
	# 东面 x=36.6, 全实心
	_add_box(g, "Face_Step2_E", Vector3(36.6, -2.0, 22.0), Vector3(1.2, 4.0, 30.4), mat_slate, true, false)

	# --- Step 3: y in [0.0..4.0], 围合框 [4..40]×[4..40]，厚 1.2m ---
	# 北面 z=3.4, 留出避险洞 x in [20.5..23.5], y in [0.0..3.4]
	_add_wall_x_with_opening(g, "Face_Step3_N", 4.0, 40.0, 3.4, 1.2, 0.0, 4.0, 20.5, 23.5, 0.0, 3.4, mat_slate)
	# 南面 z=40.6, 留出 F17_S_E0 主口切口 x in [16.0..28.0], y in [0.0..4.0]
	_add_wall_x_with_opening(g, "Face_Step3_S", 4.0, 40.0, 40.6, 1.2, 0.0, 4.0, 16.0, 28.0, 0.0, 4.0, mat_slate)
	# 西面 x=3.4：z in [19..25] 开 3.0m 高门洞，通到 E0 台西侧岩壁凹腔（岩凿暗道顶板 y=0，entry_bench_w 站位）
	_add_wall_z_with_opening(g, "Face_Step3_W", 2.8, 41.2, 3.4, 1.2, 0.0, 4.0, 19.0, 25.0, 0.0, 3.0, mat_slate)
	# 东面 x=40.6, 在 z in [18.0..26.0] 留出东侧中层挡土石龛凹腔（变体 C 楔石抽除后贯通塌方）
	_add_wall_z_with_opening(g, "Face_Step3_E", 4.0, 40.0, 40.6, 1.2, 0.0, 4.0, 18.0, 26.0, 0.0, 3.3, mat_slate)

	# --- Step 4 (E1 -> E2 坑口内侧高岩壁): y in [4.0..8.0] ---
	# 北侧内壁 z=3.4, 沿北侧 E2 巡检台内沿升起（留空 x in [10..34] 给 F17_N_E2 视觉大开间？不，北侧 E2 台在 z=0..4, y=8，所以 z=4 处是 y=4..8 的垂直岩壁）
	# 两端各退 2.8m（x in [2.8..41.2]）：E1 巡检廊在西北 / 东北转角处与西、东侧廊连成环，不被整幅北壁封死
	_add_box(g, "Face_Step4_N", Vector3(22.0, 6.0, 3.4), Vector3(38.4, 4.0, 1.2), mat_slate, true, false)
	# 南侧内壁 z=40.6，严格断开 x in [16..28] 以净空 F17_S_E0 (AP_Nave 12×8)
	# 两端同样各退 2.8m，西南 / 东南转角处侧廊与南廊相通
	_add_wall_x_with_opening(g, "Face_Step4_S", 2.8, 41.2, 40.6, 1.2, 4.0, 8.0, 16.0, 28.0, 4.0, 8.0, mat_slate)
	# 西侧内壁 x=3.4, z in [4..40]
	# 西侧内壁 x=3.4：z in [12.2..14.0] 留 3.0m 高门洞，接西侧吊机检修梯的 E1 上平台栈桥（F2 / F3 / 14 deg 盘山坡 E1 衔接点 z=14）
	_add_wall_z_with_opening(g, "Face_Step4_W", 4.0, 40.0, 3.4, 1.2, 4.0, 8.0, 12.2, 14.0, 4.0, 7.0, mat_slate)
	# 东侧内壁 x=40.6, 严格断开 z in [16..28] 以净空 F17_E_E1 (AP_Nave 12×8)
	_add_wall_z_with_opening(g, "Face_Step4_E", 4.0, 40.0, 40.6, 1.2, 4.0, 8.0, 16.0, 28.0, 4.0, 8.0, mat_slate)


# ==============================================================================
# 4. 西侧底层岩凿端口暗道 F17_W_Em1 (x in [0..8], z in [19..25], y in [-4..0])
# ==============================================================================
func _build_west_portal_gallery(parent: Node3D) -> void:
	var g := _make_group(parent, "WestPortalGallery_W_Em1")
	var mat_dust := F17Materials.stone_dust_bench()
	var mat_slate := F17Materials.split_welsh_slate()
	var mat_edge := F17Materials.fresh_chiseled_edge()

	# 暗道可行走底板（y=-4.0, 厚 1.0m）
	_add_box(g, "WestAdit_Floor", Vector3(4.0, -4.5, 22.0), Vector3(8.0, 1.0, 6.0), mat_dust, true, true)
	# 暗道北/南侧衬砌实心岩壁（厚 1.0m）
	_add_box(g, "WestAdit_WallN", Vector3(4.0, -2.0, 18.5), Vector3(8.0, 4.0, 1.0), mat_slate, true, false)
	_add_box(g, "WestAdit_WallS", Vector3(4.0, -2.0, 25.5), Vector3(8.0, 4.0, 1.0), mat_slate, true, false)
	# 暗道岩顶板（y=-0.4..0.0 与 E0 台阶无缝衔接，实心厚 0.8m 支撑上方 E0/E1）
	_add_box(g, "WestAdit_Roof", Vector3(4.0, -0.4, 22.0), Vector3(8.0, 0.8, 7.6), mat_slate, true, false)
	# 暗道西端口（x=0）新凿石券门框
	_add_box(g, "WestAdit_PortalLintel", Vector3(0.3, -0.2, 22.0), Vector3(0.6, 0.45, 6.8), mat_edge, false, false)
	_add_box(g, "WestAdit_PortalJambN", Vector3(0.3, -2.0, 18.8), Vector3(0.6, 4.0, 0.45), mat_edge, false, false)
	_add_box(g, "WestAdit_PortalJambS", Vector3(0.3, -2.0, 25.2), Vector3(0.6, 4.0, 0.45), mat_edge, false, false)


# ==============================================================================
# 5. 外围阶梯毛石挡土翼墙与边界封壳（严守 5 端口净空）
# ==============================================================================
func _build_perimeter_wing_walls(parent: Node3D) -> void:
	var g := _make_group(parent, "PerimeterWingWalls")
	var mat_slate := F17Materials.split_welsh_slate()
	var mat_edge := F17Materials.fresh_chiseled_edge()

	# --- 外围底裙封壳（y=-12..4，确保外侧面不露空洞） ---
	# 北外封壳 z=0.5, y=-12..4
	_add_box(g, "OuterShell_N_Low", Vector3(22.0, -4.0, 0.5), Vector3(44.0, 16.0, 1.0), mat_slate, true, false)
	# 南外封壳 z=43.5, y=-12..0（全宽），y=0..4 在 x in [16..28] 断开给 F17_S_E0
	_add_box(g, "OuterShell_S_Sub", Vector3(22.0, -6.0, 43.5), Vector3(44.0, 12.0, 1.0), mat_slate, true, false)
	_add_wall_x_with_opening(g, "OuterShell_S_Mid", 0.0, 44.0, 43.5, 1.0, 0.0, 4.0, 16.0, 28.0, 0.0, 4.0, mat_slate)
	# 西外封壳 x=0.5, 在 z in [19..25], y in [-4..0] 留出 F17_W_Em1 端口
	_add_box(g, "OuterShell_W_Sub", Vector3(0.5, -8.0, 22.0), Vector3(1.0, 8.0, 44.0), mat_slate, true, false)
	_add_wall_z_with_opening(g, "OuterShell_W_Em1", 0.0, 44.0, 0.5, 1.0, -4.0, 0.0, 19.0, 25.0, -4.0, 0.0, mat_slate)
	_add_box(g, "OuterShell_W_High", Vector3(0.5, 2.0, 22.0), Vector3(1.0, 4.0, 44.0), mat_slate, true, false)
	# 东外封壳 x=43.5, y=-12..4 全实心（F17_E_E1 在 y=4..12）
	_add_box(g, "OuterShell_E_Low", Vector3(43.5, -4.0, 22.0), Vector3(1.0, 16.0, 44.0), mat_slate, true, false)

	# --- 高位阶梯挡土翼墙（夹护各开放端口） ---
	# 北端口 F17_N_E2 (x in [10..34], y>=8) 两侧挡土翼墙（y=8..10.4）
	_add_box(g, "WingWall_N_W", Vector3(5.0, 9.2, 0.6), Vector3(10.0, 2.4, 1.2), mat_slate, true, false)
	_add_box(g, "WingCap_N_W", Vector3(5.0, 10.45, 0.6), Vector3(10.2, 0.16, 1.35), mat_edge, false, false)
	_add_box(g, "WingWall_N_E", Vector3(39.0, 9.2, 0.6), Vector3(10.0, 2.4, 1.2), mat_slate, true, false)
	_add_box(g, "WingCap_N_E", Vector3(39.0, 10.45, 0.6), Vector3(10.2, 0.16, 1.35), mat_edge, false, false)

	# 南端口 F17_S_E0 (x in [16..28], y in [0..8]) 两侧切口挡土翼墙（z in [40..44], y=0..8）
	# 翼墙在 E1 巡检廊（z in [41.2..42.7]）处各开 1.5m 宽、2.4m 高门洞，让南廊能走到 E1 南缘栈桥（entry_south_rim）
	_add_south_wing_wall(g, "WingWall_S_W", 15.4, mat_slate)
	_add_south_wing_wall(g, "WingWall_S_E", 28.6, mat_slate)
	_add_box(g, "WingParapet_S_W", Vector3(8.0, 9.0, 43.4), Vector3(16.0, 2.0, 1.2), mat_slate, true, false)
	_add_box(g, "WingParapet_S_E", Vector3(36.0, 9.0, 43.4), Vector3(16.0, 2.0, 1.2), mat_slate, true, false)

	# 东端口 F17_E_E1 (z in [16..28], y in [4..12]) 两侧挡土翼墙（x in [40..44], y=4..8）
	_add_box(g, "WingWall_E_N", Vector3(42.0, 6.0, 15.4), Vector3(4.0, 4.0, 1.2), mat_slate, true, false)
	_add_box(g, "WingWall_E_S", Vector3(42.0, 6.0, 28.6), Vector3(4.0, 4.0, 1.2), mat_slate, true, false)
	_add_box(g, "WingParapet_E_N", Vector3(43.4, 9.0, 8.0), Vector3(1.2, 2.0, 16.0), mat_slate, true, false)
	_add_box(g, "WingParapet_E_S", Vector3(43.4, 9.0, 36.0), Vector3(1.2, 2.0, 16.0), mat_slate, true, false)

	# 西侧 E2 高位外挡土矮墙（x=0.6, y=8..9.8）
	_add_box(g, "WingParapet_W", Vector3(0.6, 8.9, 22.0), Vector3(1.2, 1.8, 42.0), mat_slate, true, false)
	_add_box(g, "WingCap_W", Vector3(0.6, 9.85, 22.0), Vector3(1.35, 0.14, 42.2), mat_edge, false, false)


# ==============================================================================
# 6. 嵌入各层岩壁的爆破避险洞与炸药洞（3.0×3.4m，洞顶厚 0.6m 防斜坡岩缝穿模）
# ==============================================================================
func _build_blast_shelters_and_magazines(parent: Node3D) -> void:
	var g := _make_group(parent, "BlastSheltersAndMagazines")
	# [name, cx, floor_y, cz, facing_dir_vec, is_magazine]
	# facing_dir 指向坑内（洞口朝向）
	_add_shelter_cavity(g, "Shelter_Em2_North", Vector3(22.0, -8.0, 10.5), Vector3(0.0, 0.0, 1.0), false)
	_add_shelter_cavity(g, "Shelter_Em2_West", Vector3(10.5, -8.0, 22.0), Vector3(1.0, 0.0, 0.0), false)
	_add_shelter_cavity(g, "Magazine_Em1_North", Vector3(22.0, -4.0, 6.5), Vector3(0.0, 0.0, 1.0), true)
	_add_shelter_cavity(g, "Shelter_Em1_South", Vector3(22.0, -4.0, 37.5), Vector3(0.0, 0.0, -1.0), false)
	_add_shelter_cavity(g, "Shelter_E0_North", Vector3(22.0, 0.0, 2.5), Vector3(0.0, 0.0, 1.0), false)


func _add_shelter_cavity(
	parent: Node3D,
	shelter_name: String,
	center_floor: Vector3,
	facing: Vector3,
	is_magazine: bool
) -> void:
	var sg := _make_group(parent, shelter_name)
	sg.position = center_floor
	if absf(facing.x) > 0.5:
		sg.rotation.y = PI * 0.5 if facing.x > 0.0 else -PI * 0.5
	elif facing.z < -0.5:
		sg.rotation.y = PI

	var mat_slate := F17Materials.split_welsh_slate()
	var mat_dust := F17Materials.stone_dust_bench()
	var mat_edge := F17Materials.fresh_chiseled_edge()
	var mat_timber := F17Materials.tarred_derrick_timber()
	var mat_iron := F17Materials.cast_iron_flume()
	var mat_sign := F17Materials.porcelain_bench_sign()
	var mat_lamp := F17Materials.carbide_lamp_glow()

	# 局部坐标：洞口在 +Z (z=+1.5)，洞深 3.0m (z in [-1.5..+1.5])，净宽 3.0m (x in [-1.5..+1.5])，净高 3.4m (y in [0..3.4])
	# 可走底板（厚 0.6m，入 walkable 组）
	var floor_body := _add_box(sg, "Floor", Vector3(0.0, -0.3, 0.0), Vector3(3.4, 0.6, 3.2), mat_dust, true, true)
	if floor_body != null:
		floor_body.add_to_group(&"blast_shelter")

	# 洞顶实心板岩厚 0.6m (y in [3.4..4.0]) 防斜坡岩缝穿模
	_add_box(sg, "RoofSlab_0p6m", Vector3(0.0, 3.7, -0.1), Vector3(4.2, 0.6, 3.4), mat_slate, true, false)
	# 后壁与左右侧壁（厚 0.6m 实心围护）
	_add_box(sg, "BackWall", Vector3(0.0, 1.7, -1.75), Vector3(4.2, 3.4, 0.5), mat_slate, true, false)
	_add_box(sg, "SideWall_L", Vector3(-1.8, 1.7, -0.1), Vector3(0.6, 3.4, 3.2), mat_slate, true, false)
	_add_box(sg, "SideWall_R", Vector3(1.8, 1.7, -0.1), Vector3(0.6, 3.4, 3.2), mat_slate, true, false)

	# 洞口新凿泛白石框 + 焦油重木防爆门楣撑柱
	_add_box(sg, "PortalLintel", Vector3(0.0, 3.28, 1.48), Vector3(3.36, 0.28, 0.32), mat_edge, false, false)
	_add_box(sg, "PortalJambL", Vector3(-1.54, 1.65, 1.48), Vector3(0.24, 3.3, 0.32), mat_edge, false, false)
	_add_box(sg, "PortalJambR", Vector3(1.54, 1.65, 1.48), Vector3(0.24, 3.3, 0.32), mat_edge, false, false)
	_add_box(sg, "TimberPropL", Vector3(-1.32, 1.6, 1.1), Vector3(0.22, 3.2, 0.22), mat_timber, false, false)
	_add_box(sg, "TimberPropR", Vector3(1.32, 1.6, 1.1), Vector3(0.22, 3.2, 0.22), mat_timber, false, false)

	# 白瓷编号牌 + 铸铁防爆通气百叶 + 洞内电石作业灯（不投阴影）
	_add_box(sg, "PorcelainSign", Vector3(0.0, 3.55, 1.66), Vector3(0.95, 0.30, 0.06), mat_sign, false, false)
	_add_box(sg, "BlastVent", Vector3(0.95, 2.75, -1.46), Vector3(0.65, 0.45, 0.10), mat_iron, false, false)
	var lamp := _add_box_mesh(sg, "CarbideLamp", Vector3(0.0, 3.12, -0.6), Vector3(0.22, 0.28, 0.22), mat_lamp)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if is_magazine:
		# 炸药洞特有：半开厚重铸铁防爆门扇与木垫台
		_add_box(sg, "MagazineIronDoor", Vector3(-1.05, 1.55, 0.72), Vector3(0.12, 3.05, 1.25), mat_iron, true, false)
		_add_box(sg, "PowderRack", Vector3(0.55, 0.45, -1.05), Vector3(1.5, 0.9, 0.7), mat_timber, true, false)


# ==============================================================================
# 7. 坑口铸铁溢流明渠（位于北缘 E2，直通 F17_N_E2 -> F18）
# ==============================================================================
func _build_north_overflow_flume(parent: Node3D) -> void:
	var g := _make_group(parent, "NorthOverflowFlume")
	var mat_iron := F17Materials.cast_iron_flume()
	var mat_brass := F17Materials.brass_winch_handle()
	var mat_water := F17Materials.quarry_pool_water()

	# 沿 x=11.4, z in [0.0..4.2], y=8.0 敷设 U 型铸铁溢流明渠（贴近 F17_N_E2 西侧不阻通行）
	_add_box(g, "FlumeBottom", Vector3(11.4, 8.06, 2.1), Vector3(1.30, 0.12, 4.2), mat_iron, true, true)
	_add_box(g, "FlumeWallW", Vector3(10.81, 8.34, 2.1), Vector3(0.12, 0.56, 4.2), mat_iron, true, false)
	_add_box(g, "FlumeWallE", Vector3(11.99, 8.34, 2.1), Vector3(0.12, 0.56, 4.2), mat_iron, true, false)

	# 铸铁加强肋与进水格栅
	for idx: int in range(4):
		var fz: float = 0.4 + float(idx) * 1.15
		_add_box(g, "FlumeRib_%d" % idx, Vector3(11.4, 8.34, fz), Vector3(1.48, 0.10, 0.14), mat_iron, false, false)

	# 溢流闸门与黄铜手轮
	_add_box(g, "FlumeSluiceFrame", Vector3(11.4, 8.85, 3.6), Vector3(1.52, 1.35, 0.18), mat_iron, false, false)
	_add_cylinder(g, "FlumeBrassWheel", Vector3(11.4, 9.62, 3.6), 0.24, 0.08, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# 渠内溢流水面（变体 B 高水位满流，变体 A/C 浅流；严格不投阴影）
	var water_y: float = 8.48 if variant_mode == 1 else 8.20
	var flume_water := _add_box_mesh(g, "FlumeWaterSurface", Vector3(11.4, water_y, 2.1), Vector3(1.04, 0.04, 4.16), mat_water)
	flume_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 8. 垂直岩壁白漆水位尺（多级贯通读数）
# ==============================================================================
func _build_water_level_gauges(parent: Node3D) -> void:
	var g := _make_group(parent, "WaterLevelGauges")
	var mat_white := F17Materials.porcelain_bench_sign()
	var mat_iron := F17Materials.cast_iron_flume()
	var mat_brass := F17Materials.brass_winch_handle()

	# 北向台阶岩壁水位尺组（朝 +Z）
	_add_gauge_staff(g, "Gauge_N_Em2", Vector3(16.6, -6.0, 12.04), Vector3(0.0, 0.0, 1.0), 3.6, mat_white, mat_iron, mat_brass)
	_add_gauge_staff(g, "Gauge_N_Em1", Vector3(16.6, -2.0, 8.04), Vector3(0.0, 0.0, 1.0), 3.6, mat_white, mat_iron, mat_brass)
	_add_gauge_staff(g, "Gauge_N_E0", Vector3(16.6, 2.0, 4.04), Vector3(0.0, 0.0, 1.0), 3.6, mat_white, mat_iron, mat_brass)

	# 东向台阶岩壁水位尺组（朝 -X）
	_add_gauge_staff(g, "Gauge_E_Em2", Vector3(31.96, -6.0, 16.6), Vector3(-1.0, 0.0, 0.0), 3.6, mat_white, mat_iron, mat_brass)
	_add_gauge_staff(g, "Gauge_E_Em1", Vector3(35.96, -2.0, 16.6), Vector3(-1.0, 0.0, 0.0), 3.6, mat_white, mat_iron, mat_brass)


func _add_gauge_staff(
	parent: Node3D,
	staff_name: String,
	center_pos: Vector3,
	normal_dir: Vector3,
	height: float,
	mat_white: Material,
	mat_iron: Material,
	mat_brass: Material
) -> void:
	var sg := _make_group(parent, staff_name)
	sg.position = center_pos
	if absf(normal_dir.x) > 0.5:
		sg.rotation.y = -PI * 0.5 if normal_dir.x < 0.0 else PI * 0.5

	_add_box(sg, "StaffBoard", Vector3(0.0, 0.0, 0.0), Vector3(0.42, height, 0.05), mat_white, false, false)
	for t: int in range(7):
		var ty: float = -height * 0.5 + 0.3 + float(t) * 0.5
		var tw: float = 0.34 if (t % 2 == 0) else 0.22
		_add_box(sg, "Tick_%d" % t, Vector3(-0.04, ty, 0.032), Vector3(tw, 0.055, 0.02), mat_iron, false, false)
	# 顶部黄铜水准标桩钉
	_add_cylinder(sg, "BrassPin", Vector3(0.0, height * 0.5 + 0.08, 0.04), 0.06, 0.10, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))


# ==============================================================================
# 9. 焦油木护栏桩（留 1.6m 跃口缺口与系绳桩）+ 白灰车辙路标
# ==============================================================================
func _build_timber_guard_posts_and_ruts(parent: Node3D) -> void:
	var g := _make_group(parent, "TimberPostsAndChalkRuts")
	var mat_timber := F17Materials.tarred_derrick_timber()
	var mat_brass := F17Materials.brass_winch_handle()
	var mat_chalk := F17Materials.chalk_wheel_rut()

	# 在 E0 与 E1 关键跃口边缘放置焦油系绳半桩（留出 1.6m 跳跃缺口，不阻挡主坡道）
	var post_coords: Array[Vector3] = [
		Vector3(21.2, 0.0, 35.6),
		Vector3(22.8, 0.0, 35.6),
		Vector3(21.2, 4.0, 4.4),
		Vector3(22.8, 4.0, 4.4),
		Vector3(4.4, 4.0, 21.2),
		Vector3(4.4, 4.0, 22.8),
		Vector3(39.6, 4.0, 14.8),
		Vector3(39.6, 4.0, 29.2),
	]
	for i: int in range(post_coords.size()):
		var p: Vector3 = post_coords[i]
		_add_cylinder(g, "Bollard_%d" % i, p + Vector3(0.0, 0.42, 0.0), 0.11, 0.84, mat_timber, Vector3.ZERO)
		_add_cylinder(g, "BollardCap_%d" % i, p + Vector3(0.0, 0.86, 0.0), 0.12, 0.05, mat_brass, Vector3.ZERO)

	# 白灰运石车辙（薄贴片，不投阴影）
	var ruts: Array[Dictionary] = [
		{"p": Vector3(22.0, 0.015, 6.0), "s": Vector3(28.0, 0.02, 0.35)},
		{"p": Vector3(22.0, 0.015, 38.0), "s": Vector3(28.0, 0.02, 0.35)},
		{"p": Vector3(22.0, 8.015, 2.0), "s": Vector3(32.0, 0.02, 0.35)},
	]
	for idx: int in range(ruts.size()):
		var d: Dictionary = ruts[idx]
		var m := _add_box_mesh(g, "ChalkRut_%d" % idx, d["p"] as Vector3, d["s"] as Vector3, mat_chalk)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 10. 坑底深水潭（变体 B 高水位漫淹至 E-1 托浮吊篮 Q2；严格不投阴影）
# ==============================================================================
func _build_quarry_water(parent: Node3D) -> void:
	var g := _make_group(parent, "QuarryPoolWater")
	var mat_water := F17Materials.quarry_pool_water()

	if variant_mode == 1:
		# B_FloodedPitBasketQ2：水位升至 y=-2.2m（覆盖 E-3 泵坑、E-2 坑底并漫淹 E-1 台阶 1.8m）
		var high_water := _add_box_mesh(g, "FloodWater_High", Vector3(22.0, -2.2, 22.0), Vector3(27.8, 0.08, 27.8), mat_water)
		high_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		# A_Canonical / C_AxiomRockslideChute：泵坑常态积水 y=-11.35m
		var low_water := _add_box_mesh(g, "SumpWater_Low", Vector3(22.0, -11.35, 22.0), Vector3(11.8, 0.06, 11.8), mat_water)
		low_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 11. 东侧中层挡土石龛楔石 & 变体 C 贯通三级碎石塌方滑道
# ==============================================================================
func _build_east_niche_and_variant_c_rockslide(parent: Node3D) -> void:
	var g := _make_group(parent, "EastRetainingNicheAndSlide")
	var mat_slate := F17Materials.split_welsh_slate()
	var mat_edge := F17Materials.fresh_chiseled_edge()
	var mat_brass := F17Materials.brass_winch_handle()
	var mat_dust := F17Materials.stone_dust_bench()
	var mat_timber := F17Materials.tarred_derrick_timber()

	# 东侧中层挡土石龛内衬（x in [40.0..43.0], z in [18.0..26.0], y in [0.0..3.4]）
	# 石龛可走底板（顶面 y=0，与 E0 东环台齐平；entry_bench_e 站在龛内 x=41.5）
	_add_box(g, "EastNiche_Floor", Vector3(41.5, -0.5, 22.0), Vector3(3.0, 1.0, 8.0), mat_dust, true, true)
	_add_box(g, "EastNiche_Back", Vector3(42.7, 1.7, 22.0), Vector3(0.6, 3.4, 8.4), mat_slate, true, false)
	_add_box(g, "EastNiche_SideN", Vector3(41.4, 1.7, 17.7), Vector3(2.8, 3.4, 0.6), mat_slate, true, false)
	_add_box(g, "EastNiche_SideS", Vector3(41.4, 1.7, 26.3), Vector3(2.8, 3.4, 0.6), mat_slate, true, false)
	_add_box(g, "EastNiche_Roof", Vector3(41.4, 3.7, 22.0), Vector3(3.0, 0.6, 8.8), mat_slate, true, false)
	_add_box(g, "EastNiche_ArchLintel", Vector3(40.05, 3.32, 22.0), Vector3(0.45, 0.36, 8.4), mat_edge, false, false)

	if variant_mode != 2:
		# 变体 A/B：中央锁闭楔石完好就位 + 黄铜拉拔销
		_add_box(g, "RetainingKeystone", Vector3(40.2, 1.7, 22.0), Vector3(1.1, 2.8, 2.2), mat_edge, true, false)
		_add_cylinder(g, "KeystoneBrassPin", Vector3(39.6, 1.8, 22.0), 0.14, 0.28, mat_brass, Vector3(0.0, 0.0, PI * 0.5))
		# 两侧挡土垒石（北侧垒石收短到 z in [19.9..20.7]，龛口北端留 1.9m 宽侧道走到龛内 entry_bench_e）
		_add_box(g, "NicheFill_N", Vector3(40.5, 1.6, 20.3), Vector3(1.4, 3.2, 0.8), mat_slate, true, false)
		_add_box(g, "NicheFill_S", Vector3(40.5, 1.6, 24.4), Vector3(1.4, 3.2, 2.2), mat_slate, true, false)
	else:
		# 变体 C (C_AxiomRockslideChute)：楔石抽除后倾泻出贯通三级（E1 -> E0 -> E-1 -> E-2）的碎石塌方滑道
		# 滑道从 (x=40.5, y=3.2, z=21.5) 连续斜倾至 (x=28.5, y=-8.0, z=21.5)
		var chute_segments: Array[Dictionary] = [
			# 上段：E1/石龛口 -> E0 (x=40.4..36.0, y=3.2..0.0)
			{"pos": Vector3(38.2, 1.45, 21.5), "size": Vector3(5.6, 0.9, 6.8), "rot_z": 0.61},
			# 中段：E0 -> E-1 (x=36.0..32.0, y=0.0..-4.0)
			{"pos": Vector3(34.0, -2.05, 21.5), "size": Vector3(5.8, 0.95, 7.6), "rot_z": 0.74},
			# 下段：E-1 -> E-2 坑底 (x=32.0..28.4, y=-4.0..-8.0)
			{"pos": Vector3(30.2, -6.05, 21.5), "size": Vector3(5.6, 0.95, 8.4), "rot_z": 0.74},
		]
		for i: int in range(chute_segments.size()):
			var seg: Dictionary = chute_segments[i]
			var ramp_node := Node3D.new()
			ramp_node.name = "RockslideChuteSeg_%d" % i
			ramp_node.position = seg["pos"] as Vector3
			ramp_node.rotation = Vector3(0.0, 0.0, float(seg["rot_z"]))
			g.add_child(ramp_node)
			_add_box(ramp_node, "ChuteBody", Vector3.ZERO, seg["size"] as Vector3, mat_dust, true, true)

		# 坑底碎石扇形堆积与散落大块板岩（覆盖东侧吊机基座与局部上层坡）
		var boulders: Array[Dictionary] = [
			{"p": Vector3(39.4, 4.6, 20.2), "s": Vector3(1.8, 1.2, 1.6), "r": Vector3(0.18, 0.42, 0.25)},
			{"p": Vector3(37.6, 1.9, 23.8), "s": Vector3(2.1, 1.5, 1.9), "r": Vector3(-0.22, 0.85, 0.31)},
			{"p": Vector3(35.2, -1.1, 18.8), "s": Vector3(2.3, 1.6, 2.0), "r": Vector3(0.30, 1.15, -0.18)},
			{"p": Vector3(33.4, -3.2, 24.4), "s": Vector3(2.0, 1.4, 2.2), "r": Vector3(-0.15, 0.55, 0.40)},
			{"p": Vector3(29.8, -7.2, 20.4), "s": Vector3(2.6, 1.7, 2.3), "r": Vector3(0.12, 0.72, 0.22)},
			{"p": Vector3(28.6, -7.3, 23.5), "s": Vector3(2.2, 1.5, 2.0), "r": Vector3(-0.20, 1.40, -0.14)},
		]
		for b_idx: int in range(boulders.size()):
			var bd: Dictionary = boulders[b_idx]
			var b_node := Node3D.new()
			b_node.name = "SlideBoulder_%d" % b_idx
			b_node.position = bd["p"] as Vector3
			b_node.rotation = bd["r"] as Vector3
			g.add_child(b_node)
			_add_box(b_node, "Rock", Vector3.ZERO, bd["s"] as Vector3, mat_slate, true, false)

		# 压毁的东侧焦油木吊臂残件
		var beam := Node3D.new()
		beam.name = "CrushedCraneTimber"
		beam.position = Vector3(36.8, 0.9, 22.8)
		beam.rotation = Vector3(0.18, 0.35, 0.65)
		g.add_child(beam)
		_add_box(beam, "BrokenBoom", Vector3.ZERO, Vector3(5.2, 0.38, 0.38), mat_timber, true, false)


# ==============================================================================
# 12. 爆破钻孔锚栓与岩棱楔块 MultiMeshInstance3D 合批
# ==============================================================================
func _build_drill_holes_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	# 沿 3 级主垂直岩壁布设爆破炮眼锚固垫板（均匀稀疏分布，低 Draw Call）
	var tiers: Array[Dictionary] = [
		{"min": 12.5, "max": 31.5, "y": -6.0},
		{"min": 8.5, "max": 35.5, "y": -2.0},
		{"min": 4.5, "max": 39.5, "y": 2.0},
	]
	for tier: Dictionary in tiers:
		var t_min: float = float(tier["min"])
		var t_max: float = float(tier["max"])
		var ty: float = float(tier["y"])
		var count: int = int(floor((t_max - t_min) / 3.2))
		for i: int in range(count):
			var c: float = t_min + 1.4 + float(i) * 3.2
			# 避开中央 3m 避险洞与端口洞口区间
			if absf(c - 22.0) < 3.6:
				continue
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(c, ty, t_min - 0.04)))
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(c, ty, t_max + 0.04)))
			transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(t_min - 0.04, ty, c)))
			transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(t_max + 0.04, ty, c)))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box_m := BoxMesh.new()
	box_m.size = Vector3(0.24, 0.24, 0.08)
	mm.mesh = box_m
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BlastBoltPlates_MM"
	mmi.multimesh = mm
	mmi.material_override = F17Materials.cast_iron_flume()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 13. 实心板岩台阶核 OccluderInstance3D（严格内嵌于实心岩体，避开所有洞穴与端口）
# ==============================================================================
func _build_rock_core_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "RockCoreOccluders")
	# 四角实心山体岩核（x in [0.8..7.2] / [36.8..43.2], z in [0.8..7.2] / [36.8..43.2], y in [-11.5..3.2]）
	_add_occluder_box(g, "Occ_Corner_NW", Vector3(4.0, -4.2, 4.0), Vector3(6.2, 14.4, 6.2))
	_add_occluder_box(g, "Occ_Corner_NE", Vector3(40.0, -4.2, 4.0), Vector3(6.2, 14.4, 6.2))
	_add_occluder_box(g, "Occ_Corner_SW", Vector3(4.0, -4.2, 40.0), Vector3(6.2, 14.4, 6.2))
	_add_occluder_box(g, "Occ_Corner_SE", Vector3(40.0, -4.2, 40.0), Vector3(6.2, 14.4, 6.2))

	# 底层实心岩台核心（避开避险洞与西暗道）
	_add_occluder_box(g, "Occ_Core_S_Low", Vector3(22.0, -8.5, 38.5), Vector3(24.0, 6.0, 5.0))
	_add_occluder_box(g, "Occ_Core_E_Low", Vector3(38.5, -8.5, 22.0), Vector3(5.0, 6.0, 24.0))
	_add_occluder_box(g, "Occ_Core_N_Low", Vector3(22.0, -10.0, 5.5), Vector3(24.0, 3.6, 4.2))
	_add_occluder_box(g, "Occ_Core_W_Low", Vector3(5.5, -8.5, 22.0), Vector3(4.2, 6.0, 22.0))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
func _add_wall_x_with_opening(
	parent: Node3D,
	base_name: String,
	x0: float,
	x1: float,
	cz: float,
	thickness: float,
	y0: float,
	y1: float,
	op_x0: float,
	op_x1: float,
	op_y0: float,
	op_y1: float,
	mat: Material
) -> void:
	var h: float = y1 - y0
	var cy: float = (y0 + y1) * 0.5
	var left_w: float = op_x0 - x0
	if left_w > 0.05:
		_add_box(parent, base_name + "_L", Vector3(x0 + left_w * 0.5, cy, cz), Vector3(left_w, h, thickness), mat, true, false)
	var right_w: float = x1 - op_x1
	if right_w > 0.05:
		_add_box(parent, base_name + "_R", Vector3(op_x1 + right_w * 0.5, cy, cz), Vector3(right_w, h, thickness), mat, true, false)
	var op_w: float = op_x1 - op_x0
	var op_cx: float = (op_x0 + op_x1) * 0.5
	var top_h: float = y1 - op_y1
	if top_h > 0.05:
		_add_box(parent, base_name + "_Top", Vector3(op_cx, op_y1 + top_h * 0.5, cz), Vector3(op_w, top_h, thickness), mat, true, false)
	var bot_h: float = op_y0 - y0
	if bot_h > 0.05:
		_add_box(parent, base_name + "_Bot", Vector3(op_cx, y0 + bot_h * 0.5, cz), Vector3(op_w, bot_h, thickness), mat, true, false)


func _add_wall_z_with_opening(
	parent: Node3D,
	base_name: String,
	z0: float,
	z1: float,
	cx: float,
	thickness: float,
	y0: float,
	y1: float,
	op_z0: float,
	op_z1: float,
	op_y0: float,
	op_y1: float,
	mat: Material
) -> void:
	var h: float = y1 - y0
	var cy: float = (y0 + y1) * 0.5
	var left_d: float = op_z0 - z0
	if left_d > 0.05:
		_add_box(parent, base_name + "_N", Vector3(cx, cy, z0 + left_d * 0.5), Vector3(thickness, h, left_d), mat, true, false)
	var right_d: float = z1 - op_z1
	if right_d > 0.05:
		_add_box(parent, base_name + "_S", Vector3(cx, cy, op_z1 + right_d * 0.5), Vector3(thickness, h, right_d), mat, true, false)
	var op_d: float = op_z1 - op_z0
	var op_cz: float = (op_z0 + op_z1) * 0.5
	var top_h: float = y1 - op_y1
	if top_h > 0.05:
		_add_box(parent, base_name + "_Top", Vector3(cx, op_y1 + top_h * 0.5, op_cz), Vector3(thickness, top_h, op_d), mat, true, false)
	var bot_h: float = op_y0 - y0
	if bot_h > 0.05:
		_add_box(parent, base_name + "_Bot", Vector3(cx, y0 + bot_h * 0.5, op_cz), Vector3(thickness, bot_h, op_d), mat, true, false)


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
