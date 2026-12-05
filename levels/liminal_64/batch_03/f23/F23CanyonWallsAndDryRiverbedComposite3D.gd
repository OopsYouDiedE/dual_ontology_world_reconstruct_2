@tool
class_name F23CanyonWallsAndDryRiverbedComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F23 · 林下干涸峡谷与巨树倒木独木桥（S09-09，28×20×40m）
## SA-02：东西阶梯岩壁与 1.2m 干砌毛石护崖桥台、E-1 干涸鹅卵石河床与卡谷巨石、
##        E-2 南端 0.8m 石拱排水暗涵与东崖树根洞秘口复合结构。
## 统一坐标系：
##   - X in [0..28m]（西崖 0..7、中央干涸河床 7..21、东崖 21..28）
##   - Y in [-8..+12m]（E-2=-8m 石拱暗涵、E-1=-4m 鹅卵石河床、E0=0m 下级阶地、
##                      E1=+4m 倒木桥标高、E2=+8m 崖顶林缘、E3=+12m 林冠隙）
##   - Z in [0..40m]（南北向峡谷纵向，10×4m）
## 精确留空：中央倒木横跨带 X in [6..22], Z in [14..26], Y=4.0m 留给 SA-04 动态巨树倒木 ab_fallen_log_bridge！
## 约束：全部材质使用 F23Materials，零占位；OccluderInstance3D 仅锚定厚岩壁脊线与谷底巨石内核；
##       水面、风灯、路标贴片严格 SHADOW_CASTING_SETTING_OFF。

const F23Materials := preload("res://levels/liminal_64/batch_03/f23/F23Materials.gd")

const FOOTPRINT_X: float = 28.0
const FOOTPRINT_Z: float = 40.0
const BASE_Y: float = -8.0
const TOP_Y: float = 12.0

@export_enum("A_Canonical", "B_FlashFloodM2", "C_SnappedLogHollow") var variant_mode: int = 0:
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
	root.name = "F23CanyonRoot"
	_mark_generated(root)
	add_child(root)

	_build_canyon_cliffs_and_abutments(root)
	_build_east_root_cave_and_forest_rim(root)
	_build_dry_riverbed_and_choke_boulders(root)
	_build_south_stone_arch_culvert(root)
	_build_canyon_escape_trails(root)
	_build_variant_features(root)
	_build_cobble_and_fern_multimesh(root)
	_build_cliff_and_boulder_occluders(root)


# ==============================================================================
# 1. 东西阶梯岩壁（E-1 -> E0 -> E1 -> E2）与 1.2m 干砌毛石护崖桥台（铸铁滑槽 M0/M1/M2）
# ==============================================================================
func _build_canyon_cliffs_and_abutments(parent: Node3D) -> void:
	var g := _make_group(parent, "CanyonCliffsAndAbutments")
	var mat_rock := F23Materials.wet_canyon_rock()
	var mat_cobble := F23Materials.cobble_riverbed()
	var mat_slot := F23Materials.cast_iron_slot()
	var mat_sign := F23Materials.porcelain_boundary_stone()
	var mat_brass := F23Materials.brass_survey_stake()
	var mat_ridge := F23Materials.debarked_pale_ridge()
	var mat_lantern := F23Materials.storm_lantern_glow()

	# --- A. 西崖阶梯岩体（X in [0..7], Z in [0..40]） ---
	# E0(0m) 下级阶地（X in [0..7], y in [-4..0]，顶面可走）
	_add_box(g, "WestCliff_E0_Base", Vector3(3.5, -2.0, 20.0), Vector3(7.0, 4.0, 40.0), mat_rock, true, true)
	# E1(+4m) 中层岩阶（X in [0..6.0]，精确止于 X=6.0 留空中央倒木带 X in [6..22]）
	_add_box(g, "WestCliff_E1_Bench", Vector3(3.0, 2.0, 20.0), Vector3(6.0, 4.0, 40.0), mat_rock, true, true)
	# E2(+8m) 崖顶林缘（X in [0..3.6]，在 Z in [16..24] 断开以净空 F23_W_E1 AP_Gallery 6×4）
	_add_box(g, "WestCliff_E2_N", Vector3(1.8, 6.0, 8.0), Vector3(3.6, 4.0, 16.0), mat_rock, true, true)
	_add_box(g, "WestCliff_E2_S", Vector3(1.8, 6.0, 32.0), Vector3(3.6, 4.0, 16.0), mat_rock, true, true)

	# --- B. 东崖阶梯岩体（X in [21..28], Z in [0..40]） ---
	# E0(0m) 下级阶地（X in [21..28], y in [-4..0]）
	_add_box(g, "EastCliff_E0_Base", Vector3(24.5, -2.0, 20.0), Vector3(7.0, 4.0, 40.0), mat_rock, true, true)
	# E1(+4m) 中层岩阶（X in [22.0..28.0]，精确起于 X=22.0 留空中央倒木带 X in [6..22]）
	_add_box(g, "EastCliff_E1_Bench", Vector3(25.0, 2.0, 20.0), Vector3(6.0, 4.0, 40.0), mat_rock, true, true)
	# E2(+8m) 崖顶林缘（X in [24.4..28.0]，在 Z in [16..24] 留出东崖树根洞秘口与 F23_E_E1/E2 端口）
	_add_box(g, "EastCliff_E2_N", Vector3(26.2, 6.0, 8.0), Vector3(3.6, 4.0, 16.0), mat_rock, true, true)
	_add_box(g, "EastCliff_E2_S", Vector3(26.2, 6.0, 32.0), Vector3(3.6, 4.0, 16.0), mat_rock, true, true)

	# --- C. 东西 1.2m 干砌毛石护崖桥台与铸铁滑槽石台（Z in [14..26], Y=4.0m，刻 M0/M1/M2 标牌） ---
	for side_idx: int in range(2):
		var ax: float = 5.4 if side_idx == 0 else 22.6 # 宽 1.2m -> [4.8..6.0] 与 [22.0..23.2]
		var stag: String = "W" if side_idx == 0 else "E"
		var inward: float = 1.0 if side_idx == 0 else -1.0

		# 1.2m 厚干砌毛石护崖桥台墙（y in [-4..4]）
		_add_box(g, "AbutmentWall_%s_1p2m" % stag, Vector3(ax, 0.0, 20.0), Vector3(1.2, 8.0, 12.0), mat_rock, true, false)
		# 桥台顶铸铁滑槽石台（Y=4.0m，Z in [14..26]，供倒木端头沿 M0/M1/M2 横向滑移）
		_add_box(g, "CastIronSlidePad_%s" % stag, Vector3(ax, 4.06, 20.0), Vector3(1.24, 0.14, 12.0), mat_slot, true, true)
		_add_box(g, "SlideEdge_%s" % stag, Vector3(ax + inward * 0.56, 4.14, 20.0), Vector3(0.14, 0.08, 12.0), mat_ridge, false, false)

		# M0 / M1 / M2 三档白瓷刻标与黄铜经纬仪定位桩（Z = 16.0, 20.0, 24.0）
		var slot_zs: Array[float] = [16.0, 20.0, 24.0]
		for m_idx: int in range(slot_zs.size()):
			var sz: float = slot_zs[m_idx]
			_add_box(g, "Marker_%s_M%d" % [stag, m_idx], Vector3(ax - inward * 0.72, 4.35, sz), Vector3(0.16, 0.52, 0.42), mat_sign, false, false)
			_add_cylinder(g, "BrassStake_%s_M%d" % [stag, m_idx], Vector3(ax - inward * 0.72, 4.72, sz), 0.08, 0.24, mat_brass, Vector3.ZERO)

		# 桥头 2250K 煤气风灯（零阴影）
		for lz: float in [14.4, 25.6]:
			_add_cylinder(g, "LanternPost_%s_%.0f" % [stag, lz], Vector3(ax - inward * 0.4, 4.9, lz), 0.09, 1.6, mat_slot, Vector3.ZERO)
			var glow := _add_box_mesh(g, "LanternGlow_%s_%.0f" % [stag, lz], Vector3(ax - inward * 0.4, 5.85, lz), Vector3(0.28, 0.38, 0.28), mat_lantern)
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 东西崖面 E1 台阶浅灰砾石路缘
	_add_box(g, "WestApproachDeck", Vector3(2.4, 4.02, 20.0), Vector3(4.6, 0.08, 12.0), mat_cobble, false, false)
	_add_box(g, "EastApproachDeck", Vector3(25.6, 4.02, 20.0), Vector3(4.6, 0.08, 12.0), mat_cobble, false, false)


# ==============================================================================
# 2. 东崖 Z=16..24, Y=8m 悬崖树根洞秘口与 E2..E3 巨树林缘林冠
# ==============================================================================
func _build_east_root_cave_and_forest_rim(parent: Node3D) -> void:
	var g := _make_group(parent, "EastRootCaveAndForestRim")
	var mat_bark := F23Materials.dark_giant_bark()
	var mat_moss := F23Materials.wet_green_moss()
	var mat_pine := F23Materials.pine_canopy_needle()
	var mat_rock := F23Materials.wet_canyon_rock()

	# 东崖悬崖树根洞秘口（Z in [16..24], Y=8.0m，X in [24.2..28.0]，底板可走，保留门洞通向 F23_E_E2）
	_add_box(g, "RootCaveFloor_E2", Vector3(26.0, 7.75, 20.0), Vector3(4.0, 0.5, 8.0), mat_rock, true, true)
	# 盘根门拱框架（北根柱 Z=16.2、南根柱 Z=23.8、拱顶盘根梁 Y=11.6，中留 7m×3.4m 树根秘口）
	_add_cylinder(g, "RootArchPillar_N", Vector3(24.4, 9.8, 16.3), 0.55, 4.2, mat_bark, Vector3(0.12, 0.0, -0.08))
	_add_cylinder(g, "RootArchPillar_S", Vector3(24.4, 9.8, 23.7), 0.55, 4.2, mat_bark, Vector3(-0.12, 0.0, -0.08))
	_add_cylinder(g, "RootArchLintel", Vector3(24.4, 11.7, 20.0), 0.52, 8.2, mat_bark, Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(g, "RootCaveMossTrim", Vector3(24.15, 8.05, 20.0), Vector3(0.45, 0.14, 7.4), mat_moss, false, false)

	# 东西崖顶林缘巨型松树干与 E3(+12m) 高空林冠（留出中央 X in [6..22] 露天林冠隙 F23_UP_E3）
	var tree_coords: Array[Vector3] = [
		Vector3(1.8, 8.0, 5.0), Vector3(1.8, 8.0, 13.0), Vector3(1.8, 8.0, 27.0), Vector3(1.8, 8.0, 35.0),
		Vector3(26.2, 8.0, 5.0), Vector3(26.2, 8.0, 13.0), Vector3(26.2, 8.0, 27.0), Vector3(26.2, 8.0, 35.0),
	]
	for idx: int in range(tree_coords.size()):
		var tp: Vector3 = tree_coords[idx]
		_add_cylinder(g, "GiantPineTrunk_%d" % idx, tp + Vector3(0.0, 3.2, 0.0), 0.65, 6.6, mat_bark, Vector3.ZERO)
		# 林冠层（Y=11.4..12.6m，微向峡谷内挑出，严格留空中央采光隙）
		var cx_shift: float = 1.4 if tp.x < 14.0 else -1.4
		var canopy := _add_box_mesh(g, "PineCanopy_%d" % idx, tp + Vector3(cx_shift, 4.0, 0.0), Vector3(4.6, 1.4, 6.2), mat_pine)
		canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 3. E-1(-4m) 干涸鹅卵石河床（平滑 BoxShape3D 滤抖动）、卡谷巨石（视距<=24m）与冲刷路标带
# ==============================================================================
func _build_dry_riverbed_and_choke_boulders(parent: Node3D) -> void:
	var g := _make_group(parent, "DryRiverbedAndChokeBoulders")
	var mat_cobble := F23Materials.cobble_riverbed()
	var mat_rock := F23Materials.wet_canyon_rock()
	var mat_ridge := F23Materials.debarked_pale_ridge()
	var mat_moss := F23Materials.wet_green_moss()

	# 平滑整块鹅卵石河床（X in [7..21], Z in [0..34], y=-4.0；南端 Z in [34..40] 下切进 E-2 石拱暗涵）
	_add_box(g, "SmoothRiverbed_Main", Vector3(14.0, -4.4, 17.0), Vector3(14.0, 0.8, 34.0), mat_cobble, true, true)
	# 南端暗涵两侧高台护肩（Z in [34..40], X in [7..11] 与 [17..21]）
	_add_box(g, "RiverbedShoulder_SW", Vector3(9.0, -4.4, 37.0), Vector3(4.0, 0.8, 6.0), mat_cobble, true, true)
	_add_box(g, "RiverbedShoulder_SE", Vector3(19.0, -4.4, 37.0), Vector3(4.0, 0.8, 6.0), mat_cobble, true, true)

	# 浅白鹅卵石冲刷路标带 + 深绿湿苔衬边（零阴影贴片，引导谷底通行）
	var wash := _add_box_mesh(g, "PaleCobbleWashStrip", Vector3(14.0, -3.98, 17.0), Vector3(2.2, 0.03, 33.0), mat_ridge)
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var moss_w := _add_box_mesh(g, "MossBorder_W", Vector3(12.2, -3.98, 17.0), Vector3(1.0, 0.03, 33.0), mat_moss)
	moss_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var moss_e := _add_box_mesh(g, "MossBorder_E", Vector3(15.8, -3.98, 17.0), Vector3(1.0, 0.03, 33.0), mat_moss)
	moss_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 交错卡谷巨石（自然截断峡谷直视距 <= 24m，位于 Z=10.0 西侧与 Z=28.5 东侧，完全避开中央倒木带）
	_add_box(g, "ChokeBoulder_NorthW", Vector3(10.8, -2.1, 10.0), Vector3(5.8, 3.8, 4.6), mat_rock, true, false)
	_add_box(g, "ChokeBoulderCap_NW", Vector3(10.8, -0.15, 10.0), Vector3(5.2, 0.22, 4.0), mat_moss, false, false)

	_add_box(g, "ChokeBoulder_SouthE", Vector3(17.2, -2.0, 28.5), Vector3(5.8, 4.0, 4.8), mat_rock, true, false)
	_add_box(g, "ChokeBoulderCap_SE", Vector3(17.2, 0.05, 28.5), Vector3(5.2, 0.22, 4.2), mat_moss, false, false)


# ==============================================================================
# 4. 南端 Z=38m 0.8m 厚石拱排水暗涵（E-2 = -8m 涵底 + 缓坡下接入涵）
# ==============================================================================
func _build_south_stone_arch_culvert(parent: Node3D) -> void:
	var g := _make_group(parent, "SouthStoneArchCulvert")
	var mat_rock := F23Materials.wet_canyon_rock()
	var mat_cobble := F23Materials.cobble_riverbed()
	var mat_ridge := F23Materials.debarked_pale_ridge()

	# E-2 (-8.0m) 暗涵底板（X in [11..17], Z in [34..40]，可走）
	_add_box(g, "CulvertFloor_Em2", Vector3(14.0, -8.4, 37.0), Vector3(6.0, 0.8, 6.0), mat_cobble, true, true)
	# 暗涵左右实心石侧墙（厚 0.8m，y in [-8..-5.6]）
	_add_box(g, "CulvertWall_W", Vector3(10.6, -6.8, 37.5), Vector3(0.8, 2.4, 5.0), mat_rock, true, false)
	_add_box(g, "CulvertWall_E", Vector3(17.4, -6.8, 37.5), Vector3(0.8, 2.4, 5.0), mat_rock, true, false)

	# 0.8m 厚石砌拱券（跨 X in [11..17], R=3.0m, 拱顶 y=-4.0m, Z=38m 中心长 4.2m）
	var segs: int = 8
	var r: float = 3.0
	for s: int in range(segs):
		var a0: float = PI * float(s) / float(segs)
		var a1: float = PI * float(s + 1) / float(segs)
		var am: float = (a0 + a1) * 0.5
		var vx: float = 14.0 - cos(am) * r
		var vy: float = -6.8 + sin(am) * 2.8
		var seg_w: float = (TAU * 0.5 * r / float(segs)) + 0.16
		var arch_n := Node3D.new()
		arch_n.name = "CulvertArchSeg_%d" % s
		arch_n.position = Vector3(vx, vy, 38.0)
		arch_n.rotation = Vector3(0.0, 0.0, PI * 0.5 - am)
		g.add_child(arch_n)
		_add_box(arch_n, "StoneBlock", Vector3.ZERO, Vector3(seg_w, 0.80, 4.0), mat_rock, true, false)

	# 从 E-1(-4m) 河床 Z=28 下行至 E-2(-8m) 暗涵口 Z=36 的 24° 平滑石坡（可走防软锁）
	var ramp := Node3D.new()
	ramp.name = "CulvertEntryRamp_24deg"
	ramp.position = Vector3(14.0, -6.0, 31.8)
	ramp.rotation = Vector3(-0.42, 0.0, 0.0)
	g.add_child(ramp)
	_add_box(ramp, "RampDeck", Vector3(0.0, -0.25, 0.0), Vector3(4.2, 0.50, 9.6), mat_cobble, true, true)
	_add_box(ramp, "RampEdge_W", Vector3(-2.0, 0.04, 0.0), Vector3(0.16, 0.08, 9.6), mat_ridge, false, false)
	_add_box(ramp, "RampEdge_E", Vector3(2.0, 0.04, 0.0), Vector3(0.16, 0.08, 9.6), mat_ridge, false, false)


# ==============================================================================
# 5. 谷底返 E0/E1 崖壁贴坡防软锁石道（<=24°）
# ==============================================================================
func _build_canyon_escape_trails(parent: Node3D) -> void:
	var g := _make_group(parent, "CanyonEscapeTrails")
	var mat_cobble := F23Materials.cobble_riverbed()
	var mat_ridge := F23Materials.debarked_pale_ridge()

	# 西北贴崖石坡：从 E-1(-4m, Z=12) 爬升至 E0(0m, Z=3)
	var r1 := Node3D.new()
	r1.name = "Trail_NW_Em1_E0"
	r1.position = Vector3(7.9, -2.0, 7.5)
	r1.rotation = Vector3(0.41, 0.0, 0.0)
	g.add_child(r1)
	_add_box(r1, "Deck", Vector3(0.0, -0.25, 0.0), Vector3(1.8, 0.50, 9.8), mat_cobble, true, true)
	_add_box(r1, "Edge", Vector3(0.84, 0.04, 0.0), Vector3(0.12, 0.08, 9.8), mat_ridge, false, false)

	# 东南贴崖石坡：从 E0(0m, Z=37) 爬升至 E1(+4m, Z=28)
	var r2 := Node3D.new()
	r2.name = "Trail_SE_E0_E1"
	r2.position = Vector3(21.9, 2.0, 32.5)
	r2.rotation = Vector3(0.41, 0.0, 0.0)
	g.add_child(r2)
	_add_box(r2, "Deck", Vector3(0.0, -0.25, 0.0), Vector3(1.8, 0.50, 9.8), mat_cobble, true, true)
	_add_box(r2, "Edge", Vector3(-0.84, 0.04, 0.0), Vector3(0.12, 0.08, 9.8), mat_ridge, false, false)


# ==============================================================================
# 6. 三态变体特征（B: 山洪急流；C: 断裂空心巨木谷底暗道）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_water := F23Materials.torrent_water()
	var mat_bark := F23Materials.dark_giant_bark()
	var mat_ridge := F23Materials.debarked_pale_ridge()

	if variant_mode == 1:
		# B_FlashFloodM2：峡谷暴涨山洪急流（y=-1.6m，严格零阴影）
		var flood := _add_box_mesh(g, "FlashFloodWater", Vector3(14.0, -1.6, 20.0), Vector3(14.0, 0.08, 40.0), mat_water)
		flood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif variant_mode == 2:
		# C_SnappedLogHollow：断裂坠落于河床底的空心巨木筒（位于 Y in [-4.0..-1.4]，完全不干涉 Y=4m 上空）
		_add_box(g, "HollowLog_Floor", Vector3(14.0, -3.75, 20.0), Vector3(11.6, 0.45, 2.4), mat_ridge, true, true)
		_add_box(g, "HollowLog_WallN", Vector3(14.0, -2.55, 18.65), Vector3(11.6, 2.1, 0.45), mat_bark, true, false)
		_add_box(g, "HollowLog_WallS", Vector3(14.0, -2.55, 21.35), Vector3(11.6, 2.1, 0.45), mat_bark, true, false)
		_add_box(g, "HollowLog_Roof", Vector3(14.0, -1.55, 20.0), Vector3(11.6, 0.45, 3.1), mat_bark, true, true)
	else:
		# A_Canonical：仅在南端 E-2 暗涵底部留一缕低水位渗水（零阴影）
		var trickle := _add_box_mesh(g, "CulvertTrickleWater", Vector3(14.0, -7.75, 37.0), Vector3(5.2, 0.05, 5.8), mat_water)
		trickle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 7. 林下蕨类丛与河床装饰砾石 MultiMeshInstance3D 合批（不加抖动碰撞）
# ==============================================================================
func _build_cobble_and_fern_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for iz: int in range(16):
		var fz: float = 2.0 + float(iz) * 2.4
		if fz > 13.5 and fz < 26.5:
			continue
		transforms.append(Transform3D(Basis(Vector3.UP, float(iz) * 0.7), Vector3(6.4, 0.25, fz)))
		transforms.append(Transform3D(Basis(Vector3.UP, float(iz) * 1.1), Vector3(21.6, 0.25, fz)))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.85, 0.55, 0.85)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "UnderstoryFerns_MM"
	mmi.multimesh = mm
	mmi.material_override = F23Materials.pine_canopy_needle()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 8. 厚岩壁脊线与谷底巨石内核 OccluderInstance3D（严格仅锚定不透明实体岩核）
# ==============================================================================
func _build_cliff_and_boulder_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "CliffAndBoulderOccluders")
	# 东西厚岩壁脊线核心（避开所有端口与东崖树根洞秘口）
	_add_occluder_box(g, "Occ_WestCliff_Low", Vector3(2.8, 0.0, 20.0), Vector3(4.6, 7.2, 38.8))
	_add_occluder_box(g, "Occ_EastCliff_Low", Vector3(25.2, 0.0, 20.0), Vector3(4.6, 7.2, 38.8))
	_add_occluder_box(g, "Occ_WestCliff_HighN", Vector3(1.8, 6.0, 8.0), Vector3(3.0, 3.4, 15.0))
	_add_occluder_box(g, "Occ_WestCliff_HighS", Vector3(1.8, 6.0, 32.0), Vector3(3.0, 3.4, 15.0))
	_add_occluder_box(g, "Occ_EastCliff_HighN", Vector3(26.2, 6.0, 8.0), Vector3(3.0, 3.4, 15.0))
	_add_occluder_box(g, "Occ_EastCliff_HighS", Vector3(26.2, 6.0, 32.0), Vector3(3.0, 3.4, 15.0))
	# 两座谷底卡谷巨石实心内核
	_add_occluder_box(g, "Occ_ChokeBoulder_NW", Vector3(10.8, -2.1, 10.0), Vector3(5.0, 3.2, 3.8))
	_add_occluder_box(g, "Occ_ChokeBoulder_SE", Vector3(17.2, -2.0, 28.5), Vector3(5.0, 3.4, 4.0))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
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
