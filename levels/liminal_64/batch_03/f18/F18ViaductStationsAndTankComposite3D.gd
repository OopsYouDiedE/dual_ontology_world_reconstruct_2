@tool
class_name F18ViaductStationsAndTankComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F18 · 水压重力斜坡缆道（S10-04，16×48×24m）
## SA-02：连续砖石拱券高架斜坡路基、上下站房与顶置铸铁水箱复合结构。
## 坐标系：x in [0..16], y in [-4..20+], z in [0..48]
##   - 南端 z in [40..48]：下站台 E0(0m) 与 E-1(-4m) 泄压池
##   - 中段 z in [8..40] ：水平 32m 按 1:2 (26.565°) 爬升 16m 的连续砖拱高架斜坡路基
##   - 北端 z in [0..8]  ：上站台 E4(+16m)、E2(+8m) 承重下厅、顶置铸铁蓄水箱与 4m 水平天轮机架
## 开放端口：
##   - S/E-1 AP_Nave(12×8)    pos=(8, -4, 48) -> x in [2..14], y in [-4..4]
##   - N/E2  AP_Nave(12×8)    pos=(8, 8, 0)   -> x in [2..14], y in [8..16]
##   - E/E0  AP_Gallery(6×4)  pos=(16, 0, 24) -> z in [21..27], y in [0..4]
##   - W/E1  AP_Door(2.4×3.2) pos=(0, 4, 24)  -> z in [22.8..25.2], y in [4..7.2]
##   - UP/E3 AP_Shaft(12×24)  pos=(8, 24, 24) -> 露天双轨斜坡开放顶面

const F18Materials := preload("res://levels/liminal_64/batch_03/f18/F18Materials.gd")

const FOOTPRINT_X: float = 16.0
const FOOTPRINT_Z: float = 48.0
const BASE_Y: float = -4.0
const TOP_Y: float = 20.0
const SLOPE_ANGLE: float = 0.463647609 # atan(0.5) ≈ 26.565 deg
# 侧向检修坡道（见 F18SideStairsCatwalksAndRefugesComposite3D）：z=8 起步、26 度，dy = 16.0m / run 32.8m
const Z_RAMP_BASE: float = 8.0
const RAMP_SLOPE: float = 16.0 / 32.8

@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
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
	root.name = "F18ViaductStationsRoot"
	_mark_generated(root)
	add_child(root)

	_build_viaduct_piers_and_arches(root)
	_build_inclined_deck_and_tracks(root)
	_build_south_lower_station(root)
	_build_north_upper_station(root)
	_build_top_reservoir_and_bullwheel(root)
	_build_variant_features(root)
	_build_sleepers_multimesh(root)
	_build_station_occluders(root)


## 墩身（x0..x1）在 [o0, o1] 处开一道通行拱口：两侧墩肩整高，拱口上方为过梁（y open_top..top_y）。
func _add_pier_with_ramp_opening(g: Node3D, base_name: String, x0: float, x1: float, o0: float, o1: float, pz: float, open_top: float, top_y: float, mat: Material) -> void:
	var span: Array = [[x0, o0, "_JambOuter"], [o1, x1, "_JambInner"]]
	for seg: Array in span:
		var w: float = float(seg[1]) - float(seg[0])
		if w < 0.05:
			continue
		_add_box(g, base_name + String(seg[2]), Vector3((float(seg[0]) + float(seg[1])) * 0.5, BASE_Y + (top_y - BASE_Y) * 0.5, pz), Vector3(w, top_y - BASE_Y, 1.0), mat, true, false)
	var lh: float = top_y - open_top
	_add_box(g, base_name + "_Lintel", Vector3((o0 + o1) * 0.5, open_top + lh * 0.5, pz), Vector3(o1 - o0, lh, 1.0), mat, true, false)



func _deck_y(z_pos: float) -> float:
	return clampf((40.0 - z_pos) * 0.5, 0.0, 16.0)


# ==============================================================================
# 1. 8m 纵距连续砖石拱券高架墩与拱腹东西通行口（墩厚 1.0m，避开 z=24 端口）
# ==============================================================================
func _build_viaduct_piers_and_arches(parent: Node3D) -> void:
	var g := _make_group(parent, "ViaductPiersAndArches")
	var mat_brick := F18Materials.wet_brick_viaduct()
	var mat_granite := F18Materials.granite_step_walk()
	var mat_coping := F18Materials.honed_brass_coping()

	# 桥下基础垫层与中段东西贯通地坪（E/E0 端口 z in [21..27], y=0.0 贯通）
	_add_box(g, "ViaductBaseFloor", Vector3(8.0, -4.4, 24.0), Vector3(16.0, 0.8, 32.0), mat_granite, true, true)
	_add_box(g, "MidArchUnderpassFloor_E0", Vector3(8.0, -0.4, 24.0), Vector3(16.0, 0.8, 7.6), mat_granite, true, true)
	# 西侧中段错车栈桥检修平台（衔接 F18_W_E1 x=0, y=4.0, z in [22.8..25.2]）
	_add_box(g, "WestInspectionPad_E1", Vector3(1.5, 3.7, 24.0), Vector3(3.0, 0.6, 5.4), mat_granite, true, true)
	_add_box(g, "WestInspectionEdge_E1", Vector3(2.94, 4.03, 24.0), Vector3(0.14, 0.08, 5.4), mat_coping, false, false)

	# 4 座 8m 纵距实心砖石桥墩（z = 12, 20, 28, 36；墩厚 1.0m，留出中央 z=20..28 净空给 E/E0 与 W/E1）
	var pier_zs: Array[float] = [12.0, 20.0, 28.0, 36.0]
	for idx: int in range(pier_zs.size()):
		var pz: float = pier_zs[idx]
		var top_y: float = _deck_y(pz) - 0.75
		var pier_h: float = top_y - BASE_Y
		if pier_h < 1.0:
			continue
		var cy: float = BASE_Y + pier_h * 0.5
		# 墩体左右双柱墩（中留 8.0m 纵穿泄水检修通道，保证拱腹东西与南北双向通风采光）
		# 两侧 26 度检修坡道（x 0.8..2.2 / 13.8..15.2，0 -> +16m）从墩身穿过：墩身在坡道处凿出通行拱口，
		# 口顶（过梁底）留 >= 2.3m 净空；坡道高于墩顶的墩（z=28、36）不受影响，保持整墩。
		var ramp_y: float = (pz + 0.5 - Z_RAMP_BASE) * RAMP_SLOPE
		var open_top: float = ramp_y + 2.3
		if open_top < top_y - 0.7:
			_add_pier_with_ramp_opening(g, "Pier_%d_W" % idx, 0.0, 3.2, 0.7, 2.4, pz, open_top, top_y, mat_brick)
			_add_pier_with_ramp_opening(g, "Pier_%d_E" % idx, 12.8, 16.0, 13.6, 15.3, pz, open_top, top_y, mat_brick)
		else:
			_add_box(g, "Pier_%d_W" % idx, Vector3(1.6, cy, pz), Vector3(3.2, pier_h, 1.0), mat_brick, true, false)
			_add_box(g, "Pier_%d_E" % idx, Vector3(14.4, cy, pz), Vector3(3.2, pier_h, 1.0), mat_brick, true, false)
		# 中央横系梁与墩帽石（顶部压顶支撑斜板）
		_add_box(g, "PierCap_%d" % idx, Vector3(8.0, top_y - 0.35, pz), Vector3(16.0, 0.7, 1.16), mat_brick, true, false)
		_add_box(g, "PierPlinth_%d_W" % idx, Vector3(1.6, BASE_Y + 0.5, pz), Vector3(3.6, 1.0, 1.36), mat_granite, false, false)
		_add_box(g, "PierPlinth_%d_E" % idx, Vector3(14.4, BASE_Y + 0.5, pz), Vector3(3.6, 1.0, 1.36), mat_granite, false, false)

	# 连续砖石拱券（跨距 8.0m：12..20, 20..28, 28..36，以及两端半跨 8..12 与 36..40）
	var bays: Array[Vector2] = [
		Vector2(12.0, 20.0),
		Vector2(20.0, 28.0),
		Vector2(28.0, 36.0),
	]
	for b_idx: int in range(bays.size()):
		var z0: float = bays[b_idx].x
		var z1: float = bays[b_idx].y
		var z_mid: float = (z0 + z1) * 0.5
		# 拱顶净高随 1:2 斜坡逐跨抬升（拱腹横穿高度 3.4m ~ 11.4m）
		var crown_y: float = _deck_y(z_mid) - 1.0
		var spring_y: float = maxf(BASE_Y + 1.2, crown_y - 3.2)
		var r_z: float = 3.5
		var r_y: float = crown_y - spring_y
		var segs: int = 8
		for s: int in range(segs):
			var a0: float = PI * float(s) / float(segs)
			var a1: float = PI * float(s + 1) / float(segs)
			var am: float = (a0 + a1) * 0.5
			var vz: float = z_mid - cos(am) * r_z
			var vy: float = spring_y + sin(am) * r_y
			var dz_seg: float = absf(cos(a1) - cos(a0)) * r_z
			var dy_seg: float = absf(sin(a1) - sin(a0)) * r_y
			var seg_len: float = sqrt(dz_seg * dz_seg + dy_seg * dy_seg) + 0.14
			var rot_x: float = atan2(sin(a1) - sin(a0), -(cos(a1) - cos(a0)))

			# 西侧外拱券与东侧外拱券（宽 2.4m，形成清晰的砖砌外立面拱洞）
			for side_idx: int in range(2):
				var sx: float = 1.2 if side_idx == 0 else 14.8
				var arch_node := Node3D.new()
				arch_node.name = "ArchRing_B%d_S%d_%d" % [b_idx, s, side_idx]
				arch_node.position = Vector3(sx, vy, vz)
				arch_node.rotation = Vector3(-rot_x, 0.0, 0.0)
				g.add_child(arch_node)
				_add_box(arch_node, "Voussoir", Vector3.ZERO, Vector3(2.4, 0.65, seg_len), mat_brick, false, false)

			# 拱肩实心砖填充（填平拱背至斜坡路基板底之间的三角空隙）
			var spandrel_top: float = _deck_y(vz) - 0.75
			var spandrel_h: float = spandrel_top - (vy + 0.25)
			if spandrel_h > 0.25:
				var sp_cy: float = (vy + 0.25) + spandrel_h * 0.5
				# 拱肩只做到两侧坡道通行口外缘（x 0..0.7 / 15.3..16），不侵入检修坡道（x 0.8..2.2 / 13.8..15.2）
				_add_box(g, "Spandrel_B%d_S%d_W" % [b_idx, s], Vector3(0.35, sp_cy, vz), Vector3(0.7, spandrel_h, dz_seg + 0.18), mat_brick, true, false)
				_add_box(g, "Spandrel_B%d_S%d_E" % [b_idx, s], Vector3(15.65, sp_cy, vz), Vector3(0.7, spandrel_h, dz_seg + 0.18), mat_brick, true, false)


# ==============================================================================
# 2. 1:2 (26.6°) 连续高架斜坡路基板（厚 0.8m）、双侧检修步道与 0.6m 止挡墩
# ==============================================================================
func _build_inclined_deck_and_tracks(parent: Node3D) -> void:
	var g := _make_group(parent, "InclinedDeckAndTracks")
	var mat_granite := F18Materials.granite_step_walk()
	var mat_brick := F18Materials.wet_brick_viaduct()
	var mat_rail := F18Materials.black_sleeper_rail()
	var mat_coping := F18Materials.honed_brass_coping()
	var mat_iron := F18Materials.cast_iron_tank()

	# 斜坡主路基容器：中心 (8.0, 8.0, 24.0)，长 sqrt(32^2 + 16^2) = 35.777m，绕 X 轴抬升北端 (-Z 朝上)
	var slope_len: float = sqrt(32.0 * 32.0 + 16.0 * 16.0)
	var slope_root := Node3D.new()
	slope_root.name = "SlopeDeckFrame"
	slope_root.position = Vector3(8.0, 8.0, 24.0)
	slope_root.rotation = Vector3(SLOPE_ANGLE, 0.0, 0.0)
	g.add_child(slope_root)

	# 0.8m 厚主斜坡承重板（可走，入 walkable 组）
	# 两条 26 度检修坡道（x 0.8..2.2 / 13.8..15.2，朝 +z 升高）在 z≈24（Abt 错车点，y=+8m）与这块朝 -z 升高的
	# 路基板交叉：板在坡道通行口（x 0.7..2.4 / 13.6..15.3）、z 20.5..26 段整幅开槽，坡道从槽中穿过。
	var lane_l0: float = (20.5 - 24.0) / cos(SLOPE_ANGLE)
	var lane_l1: float = (26.0 - 24.0) / cos(SLOPE_ANGLE)
	var half_len: float = slope_len * 0.5
	# 中央板：x 2.4..13.6（本地 x -5.6..5.6）整长；两侧边条 x 0..0.7 / 15.3..16 整长（托住护缘）；
	# 坡道通行口 x 0.7..2.4 / 13.6..15.3（本地中心 ±6.45，宽 1.7）只在交叉段之外保留前后两段。
	_add_box(slope_root, "MainInclinedSlab_0p8m", Vector3(0.0, -0.4, 0.0), Vector3(11.2, 0.8, slope_len), mat_granite, true, true)
	_add_box(slope_root, "MainInclinedSlab_Edge_W", Vector3(-7.65, -0.4, 0.0), Vector3(0.7, 0.8, slope_len), mat_granite, true, true)
	_add_box(slope_root, "MainInclinedSlab_Edge_E", Vector3(7.65, -0.4, 0.0), Vector3(0.7, 0.8, slope_len), mat_granite, true, true)
	for lane_x: float in [-6.45, 6.45]:
		var tag: String = "W" if lane_x < 0.0 else "E"
		_add_box(slope_root, "MainInclinedSlab_Lane%s_Lo" % tag, Vector3(lane_x, -0.4, (-half_len + lane_l0) * 0.5), Vector3(1.7, 0.8, lane_l0 + half_len), mat_granite, true, true)
		_add_box(slope_root, "MainInclinedSlab_Lane%s_Hi" % tag, Vector3(lane_x, -0.4, (lane_l1 + half_len) * 0.5), Vector3(1.7, 0.8, half_len - lane_l1), mat_granite, true, true)

	# 东西两侧 0.7m 高低矮砖石护缘与磨白黄铜压顶（保留露天顶面 UP/E3 AP_Shaft 12×24 完全开放）
	_add_box(slope_root, "SlopeCurb_W", Vector3(-7.65, 0.35, 0.0), Vector3(0.7, 0.7, slope_len), mat_brick, true, false)
	_add_box(slope_root, "SlopeCoping_W", Vector3(-7.65, 0.74, 0.0), Vector3(0.78, 0.08, slope_len), mat_coping, false, false)
	_add_box(slope_root, "SlopeCurb_E", Vector3(7.65, 0.35, 0.0), Vector3(0.7, 0.7, slope_len), mat_brick, true, false)
	_add_box(slope_root, "SlopeCoping_E", Vector3(7.65, 0.74, 0.0), Vector3(0.78, 0.08, slope_len), mat_coping, false, false)

	# 双侧贴坡检修踏缘警示带（磨白石棱，划分行人与轨道区）
	_add_box(slope_root, "WalkEdge_W", Vector3(-5.1, 0.04, 0.0), Vector3(0.18, 0.08, slope_len), mat_coping, false, false)
	_add_box(slope_root, "WalkEdge_E", Vector3(5.1, 0.04, 0.0), Vector3(0.18, 0.08, slope_len), mat_coping, false, false)

	# 4 条连续 1:2 钢轨（双轨含中段 Abt 错车道展宽段）+ 中央钢索滑轮槽
	var rail_xs: Array[float] = [-3.6, -1.8, 1.8, 3.6]
	for r_idx: int in range(rail_xs.size()):
		var rx: float = rail_xs[r_idx]
		_add_box(slope_root, "SteelRail_%d" % r_idx, Vector3(rx, 0.14, 0.0), Vector3(0.12, 0.16, slope_len), mat_rail, false, false)
	_add_box(slope_root, "CenterCableTrough", Vector3(0.0, 0.05, 0.0), Vector3(0.65, 0.10, slope_len), mat_iron, false, false)

	# 下站端（z=41.2, y=0.0）与上站端（z=6.8, y=16.0）0.6m 实心缓冲止挡墩
	_add_box(g, "LowerBufferPier_W", Vector3(5.3, 0.65, 41.3), Vector3(2.4, 1.3, 0.6), mat_brick, true, false)
	_add_box(g, "LowerBufferHead_W", Vector3(5.3, 0.85, 40.92), Vector3(2.0, 0.45, 0.24), mat_iron, false, false)
	_add_box(g, "LowerBufferPier_E", Vector3(10.7, 0.65, 41.3), Vector3(2.4, 1.3, 0.6), mat_brick, true, false)
	_add_box(g, "LowerBufferHead_E", Vector3(10.7, 0.85, 40.92), Vector3(2.0, 0.45, 0.24), mat_iron, false, false)

	_add_box(g, "UpperBufferPier_W", Vector3(5.3, 16.65, 6.7), Vector3(2.4, 1.3, 0.6), mat_brick, true, false)
	_add_box(g, "UpperBufferHead_W", Vector3(5.3, 16.85, 7.08), Vector3(2.0, 0.45, 0.24), mat_iron, false, false)
	_add_box(g, "UpperBufferPier_E", Vector3(10.7, 16.65, 6.7), Vector3(2.4, 1.3, 0.6), mat_brick, true, false)
	_add_box(g, "UpperBufferHead_E", Vector3(10.7, 16.85, 7.08), Vector3(2.0, 0.45, 0.24), mat_iron, false, false)


# ==============================================================================
# 3. 南下站房（z in [40..48]，净高 7.2m，含 E-1 泄压池、WWR=22% 零阴影窗与 S/E-1 端口）
# ==============================================================================
func _build_south_lower_station(parent: Node3D) -> void:
	var g := _make_group(parent, "SouthLowerStation")
	var mat_brick := F18Materials.wet_brick_viaduct()
	var mat_granite := F18Materials.granite_step_walk()
	var mat_coping := F18Materials.honed_brass_coping()
	var mat_iron := F18Materials.cast_iron_tank()
	var mat_glass := F18Materials.ballast_glass(false)
	var mat_water := F18Materials.discharge_water()
	var mat_lamp := F18Materials.station_gaslamp_glow()

	# E-1 (-4.0m) 泄压池底板（可走，衔接 S/E-1 AP_Nave 12×8）
	_add_box(g, "LowerDischargeFloor_Em1", Vector3(8.0, -4.4, 44.0), Vector3(16.0, 0.8, 8.0), mat_granite, true, true)
	# 泄压池内部排水格栅与水面（严格不投阴影）
	_add_box(g, "DischargeGrate", Vector3(8.0, -3.96, 42.6), Vector3(6.8, 0.08, 3.6), mat_iron, false, false)
	var pool_water := _add_box_mesh(g, "DischargePoolWater", Vector3(8.0, -3.55, 42.6), Vector3(6.6, 0.06, 3.4), mat_water)
	pool_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# E0 (0.0m) 下站台双侧候车站台（中间留出 x in [3.6..12.4] 俯瞰泄压池并保证 S/E-1 端口 y in [-4..4] 完全净空）
	_add_box(g, "LowerPlat_W", Vector3(1.8, -0.4, 44.0), Vector3(3.6, 0.8, 8.0), mat_granite, true, true)
	_add_box(g, "LowerPlat_E", Vector3(14.2, -0.4, 44.0), Vector3(3.6, 0.8, 8.0), mat_granite, true, true)
	_add_box(g, "LowerPlatEdge_W", Vector3(3.55, 0.03, 44.0), Vector3(0.14, 0.08, 8.0), mat_coping, false, false)
	_add_box(g, "LowerPlatEdge_E", Vector3(12.45, 0.03, 44.0), Vector3(0.14, 0.08, 8.0), mat_coping, false, false)

	# 南端墙（z=47.6, 厚 0.8m, y=-4..7.6），严格留出 S/E-1 AP_Nave(12×8): x in [2..14], y in [-4..4]
	_add_wall_x_with_opening(g, "LowerStation_WallS", 0.0, 16.0, 47.6, 0.8, -4.0, 7.6, 2.0, 14.0, -4.0, 4.0, mat_brick)
	_add_box(g, "LowerPortalArchTrim", Vector3(8.0, 4.18, 47.6), Vector3(12.4, 0.36, 0.96), mat_coping, false, false)

	# 东西实心砖墙（y=-4..7.6, z in [40..48]），开 WWR≈22% 高窗（玻璃零阴影）
	_add_station_window_wall_z(g, "LowerStation_WallW", 0.4, 0.8, 40.0, 48.0, -4.0, 7.6, 42.2, 45.8, 2.2, 5.4, mat_brick, mat_glass, mat_iron)
	_add_station_window_wall_z(g, "LowerStation_WallE", 15.6, 0.8, 40.0, 48.0, -4.0, 7.6, 42.2, 45.8, 2.2, 5.4, mat_brick, mat_glass, mat_iron)

	# 下站房屋顶（室内净高 7.2m：顶板底 y=7.2m，厚 0.6m，带檐口与煤气柱灯）
	_add_box(g, "LowerStation_Roof", Vector3(8.0, 7.5, 44.0), Vector3(16.4, 0.6, 8.4), mat_brick, true, false)
	_add_box(g, "LowerStation_Cornice", Vector3(8.0, 7.85, 44.0), Vector3(16.8, 0.16, 8.8), mat_coping, false, false)

	# 站房煤气柱灯（2400K 暖光，不投阴影）
	for lx: float in [2.6, 13.4]:
		var lamp := _add_box_mesh(g, "LowerLamp_%.0f" % lx, Vector3(lx, 2.6, 44.0), Vector3(0.28, 0.42, 0.28), mat_lamp)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 4. 北上站房（z in [0..8]，含 E2 下厅衔接 N/E2 端口 + E4(+16m) 上站台净高 7.2m）
# ==============================================================================
func _build_north_upper_station(parent: Node3D) -> void:
	var g := _make_group(parent, "NorthUpperStation")
	var mat_brick := F18Materials.wet_brick_viaduct()
	var mat_granite := F18Materials.granite_step_walk()
	var mat_coping := F18Materials.honed_brass_coping()
	var mat_iron := F18Materials.cast_iron_tank()
	var mat_glass := F18Materials.ballast_glass(false)
	var mat_lamp := F18Materials.station_gaslamp_glow()

	# 下部实心基座墙（y=-4..8, z in [0..8]）：支撑上站房，同时留出内部地下承重墩
	_add_box(g, "UpperSubWall_N", Vector3(8.0, 2.0, 0.4), Vector3(16.0, 12.0, 0.8), mat_brick, true, false)
	_add_box(g, "UpperSubWall_W", Vector3(0.4, 2.0, 4.0), Vector3(0.8, 12.0, 8.0), mat_brick, true, false)
	_add_box(g, "UpperSubWall_E", Vector3(15.6, 2.0, 4.0), Vector3(0.8, 12.0, 8.0), mat_brick, true, false)
	# 南墙两端只做到检修坡道（x 0.8..2.2 / 13.8..15.2）以内，留出坡道从 E0 平地起步的通路；
	# 原先 x 0..3.2 / 12.8..16 整块墙正好封死两条 26 度坡道的起点。
	_add_box(g, "UpperSubWall_S_W", Vector3(2.775, 2.0, 7.6), Vector3(0.85, 12.0, 0.8), mat_brick, true, false)
	_add_box(g, "UpperSubWall_S_E", Vector3(13.225, 2.0, 7.6), Vector3(0.85, 12.0, 0.8), mat_brick, true, false)

	# E2 (+8.0m) 上站下厅底板（衔接 N/E2 AP_Nave 12×8: z=0, x in [2..14], y in [8..16]）
	_add_box(g, "UpperHallFloor_E2", Vector3(8.0, 7.6, 4.0), Vector3(16.0, 0.8, 8.0), mat_granite, true, true)
	# E4 (+16.0m) 上站主平台（z in [0..8], y=16.0, 净高 7.2m 至 y=23.2m）
	_add_box(g, "UpperStationFloor_E4", Vector3(8.0, 15.6, 4.0), Vector3(16.0, 0.8, 8.0), mat_granite, true, true)
	_add_box(g, "UpperStationEdge_S", Vector3(8.0, 16.03, 7.92), Vector3(14.4, 0.08, 0.16), mat_coping, false, false)

	# 北端墙（z=0.4, 厚 0.8m, y=8..23.2）：
	# - 下段 y=8..16 严格留出 N/E2 AP_Nave(12×8): x in [2..14], y in [8..16]
	_add_wall_x_with_opening(g, "UpperStation_WallN_Low", 0.0, 16.0, 0.4, 0.8, 8.0, 16.0, 2.0, 14.0, 8.0, 16.0, mat_brick)
	_add_box(g, "UpperPortalArchTrim", Vector3(8.0, 15.82, 0.4), Vector3(12.4, 0.36, 0.96), mat_coping, false, false)
	# - 上段 y=16..23.2 实心砖墙（中央开大型高窗采光，玻璃零阴影）
	_add_wall_x_with_opening(g, "UpperStation_WallN_High", 0.0, 16.0, 0.4, 0.8, 16.0, 23.2, 4.5, 11.5, 17.6, 20.6, mat_brick)
	var nw_glass := _add_box_mesh(g, "UpperWallN_Glass", Vector3(8.0, 19.1, 0.4), Vector3(7.0, 3.0, 0.08), mat_glass)
	nw_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 东西实心砖墙（y=8..23.2, z in [0..8]），每侧开 WWR≈22% 高窗（玻璃零阴影）
	_add_station_window_wall_z(g, "UpperStation_WallW", 0.4, 0.8, 0.0, 8.0, 8.0, 23.2, 2.0, 6.0, 17.4, 21.0, mat_brick, mat_glass, mat_iron)
	_add_station_window_wall_z(g, "UpperStation_WallE", 15.6, 0.8, 0.0, 8.0, 8.0, 23.2, 2.0, 6.0, 17.4, 21.0, mat_brick, mat_glass, mat_iron)

	# 上站房屋盖环梁（y=23.2，中央留出铸铁蓄水箱承托钢梁）
	_add_box(g, "UpperRoofBeam_N", Vector3(8.0, 23.4, 0.8), Vector3(16.4, 0.5, 1.6), mat_brick, true, false)
	_add_box(g, "UpperRoofBeam_S", Vector3(8.0, 23.4, 7.2), Vector3(16.4, 0.5, 1.6), mat_brick, true, false)
	_add_box(g, "UpperRoofBeam_W", Vector3(1.2, 23.4, 4.0), Vector3(2.4, 0.5, 4.8), mat_brick, true, false)
	_add_box(g, "UpperRoofBeam_E", Vector3(14.8, 23.4, 4.0), Vector3(2.4, 0.5, 4.8), mat_brick, true, false)

	for lx: float in [2.6, 13.4]:
		var lamp := _add_box_mesh(g, "UpperLamp_%.0f" % lx, Vector3(lx, 18.6, 4.4), Vector3(0.28, 0.42, 0.28), mat_lamp)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 5. 上站顶置大型铸铁蓄水箱、注水闸台与 4m 水平天轮机架
# ==============================================================================
func _build_top_reservoir_and_bullwheel(parent: Node3D) -> void:
	var g := _make_group(parent, "TopReservoirAndBullwheel")
	var mat_iron := F18Materials.cast_iron_tank()
	var mat_rail := F18Materials.black_sleeper_rail()
	var mat_brass := F18Materials.brass_water_valve()
	var mat_water := F18Materials.discharge_water()
	var mat_granite := F18Materials.granite_step_walk()

	# --- A. 顶置大型铸铁分片蓄水箱（y in [20.6..23.4], z in [1.2..5.8], x in [2.8..13.2]） ---
	# 承重铸铁工字托梁
	for bx: float in [3.6, 6.5, 9.5, 12.4]:
		_add_box(g, "TankBeam_%.1f" % bx, Vector3(bx, 20.4, 3.5), Vector3(0.36, 0.45, 6.2), mat_iron, false, false)

	# 分片铆接铸铁水箱底板与四壁（10.4m × 2.6m × 4.6m）
	_add_box(g, "TankBottom", Vector3(8.0, 20.75, 3.5), Vector3(10.4, 0.28, 4.6), mat_iron, true, false)
	_add_box(g, "TankWall_N", Vector3(8.0, 22.05, 1.32), Vector3(10.4, 2.5, 0.24), mat_iron, true, false)
	_add_box(g, "TankWall_S", Vector3(8.0, 22.05, 5.68), Vector3(10.4, 2.5, 0.24), mat_iron, true, false)
	_add_box(g, "TankWall_W", Vector3(2.92, 22.05, 3.5), Vector3(0.24, 2.5, 4.6), mat_iron, true, false)
	_add_box(g, "TankWall_E", Vector3(13.08, 22.05, 3.5), Vector3(0.24, 2.5, 4.6), mat_iron, true, false)

	# 水箱外加强肋（每 2.0m 一道铸铁立肋）
	for r: int in range(5):
		var rx: float = 4.0 + float(r) * 2.0
		_add_box(g, "TankRib_S_%d" % r, Vector3(rx, 22.05, 5.84), Vector3(0.14, 2.4, 0.14), mat_rail, false, false)

	# 蓄水箱内部水面（零阴影）
	var tank_water := _add_box_mesh(g, "TankWaterSurface", Vector3(8.0, 22.85, 3.5), Vector3(9.9, 0.06, 4.1), mat_water)
	tank_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# --- B. 注水闸台（位于 E4 上站台 z=5.8, y=16.0） ---
	_add_box(g, "SluiceDeck", Vector3(8.0, 16.35, 5.6), Vector3(7.6, 0.7, 1.6), mat_granite, true, true)
	# 双根垂向铸铁注水立管（从水箱底 y=20.6 贯通至注水闸台 y=16.6）+ 黄铜注水手轮阀
	for px: float in [5.3, 10.7]:
		_add_cylinder(g, "FillPipe_%.1f" % px, Vector3(px, 18.6, 5.4), 0.22, 4.0, mat_iron, Vector3.ZERO)
		_add_cylinder(g, "BrassValveBody_%.1f" % px, Vector3(px, 17.3, 5.65), 0.18, 0.28, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cylinder(g, "BrassValveWheel_%.1f" % px, Vector3(px, 17.3, 5.86), 0.34, 0.07, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# --- C. 4m 水平天轮机架（中心 (8.0, 15.1, 4.2)，直径 4.0m，R=2.0m） ---
	# 铸铁天轮底座主梁与中心立轴
	_add_box(g, "BullwheelFrame_W", Vector3(5.4, 15.1, 4.2), Vector3(0.45, 0.55, 4.6), mat_iron, true, false)
	_add_box(g, "BullwheelFrame_E", Vector3(10.6, 15.1, 4.2), Vector3(0.45, 0.55, 4.6), mat_iron, true, false)
	_add_box(g, "BullwheelCrossBeam", Vector3(8.0, 14.75, 4.2), Vector3(5.6, 0.45, 0.65), mat_iron, true, false)
	_add_cylinder(g, "BullwheelAxle", Vector3(8.0, 15.15, 4.2), 0.24, 1.35, mat_brass, Vector3.ZERO)

	# 4.0m 直径水平铸铁天轮轮毂与 12 段轮缘 + 6 根辐条
	_add_cylinder(g, "BullwheelHub", Vector3(8.0, 15.18, 4.2), 0.52, 0.34, mat_rail, Vector3.ZERO)
	for sp: int in range(6):
		var ang: float = float(sp) * PI / 3.0
		var spoke := Node3D.new()
		spoke.name = "BullwheelSpoke_%d" % sp
		spoke.position = Vector3(8.0, 15.18, 4.2)
		spoke.rotation = Vector3(0.0, ang, 0.0)
		g.add_child(spoke)
		_add_box(spoke, "Arm", Vector3(0.0, 0.0, 0.0), Vector3(3.85, 0.16, 0.18), mat_rail, false, false)

	var rim_segs: int = 12
	for rs: int in range(rim_segs):
		var ra: float = float(rs) * TAU / float(rim_segs)
		var rx: float = 8.0 + cos(ra) * 1.95
		var rz: float = 4.2 + sin(ra) * 1.95
		var rim_n := Node3D.new()
		rim_n.name = "BullwheelRim_%d" % rs
		rim_n.position = Vector3(rx, 15.18, rz)
		rim_n.rotation = Vector3(0.0, -ra, 0.0)
		g.add_child(rim_n)
		_add_box(rim_n, "Seg", Vector3.ZERO, Vector3(0.24, 0.28, 1.08), mat_rail, false, false)


# ==============================================================================
# 6. 三态变体机关（B: 中段双车并排水平横渡桥；C: 水锤道岔卡死与溢流爆管）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_teak := F18Materials.teak_funicular_car()
	var mat_iron := F18Materials.cast_iron_tank()
	var mat_rail := F18Materials.black_sleeper_rail()
	var mat_brass := F18Materials.brass_water_valve()
	var mat_glass_full := F18Materials.ballast_glass(true)
	var mat_water := F18Materials.discharge_water()

	if variant_mode == 1:
		# B_MidLoopHorizontalBridge：中段 z=24, y=8.0 双车并排锁止形成水平横渡桥（可走，入 walkable 组）
		_add_box(g, "MidBridgeDeck_W", Vector3(5.3, 8.15, 24.0), Vector3(4.6, 0.42, 4.4), mat_teak, true, true)
		_add_box(g, "MidBridgeDeck_E", Vector3(10.7, 8.15, 24.0), Vector3(4.6, 0.42, 4.4), mat_teak, true, true)
		_add_box(g, "MidBridgeLinkPlate", Vector3(8.0, 8.20, 24.0), Vector3(1.2, 0.30, 3.8), mat_iron, true, true)
		# 满水绿标刻度玻璃窗（零阴影）与黄铜锁止栓
		var g_w := _add_box_mesh(g, "BallastFullGlass_W", Vector3(5.3, 7.65, 26.25), Vector3(2.8, 0.55, 0.10), mat_glass_full)
		g_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var g_e := _add_box_mesh(g, "BallastFullGlass_E", Vector3(10.7, 7.65, 26.25), Vector3(2.8, 0.55, 0.10), mat_glass_full)
		g_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_cylinder(g, "MidBridgeLockPin", Vector3(8.0, 8.55, 22.3), 0.14, 0.50, mat_brass, Vector3.ZERO)
	elif variant_mode == 2:
		# C_WaterHammerSwitchJam：中段 Abt 道岔因水锤冲击卡死偏转 + 压力水管爆裂倾泻水幕
		var jam_l := Node3D.new()
		jam_l.name = "JammedSwitchBlade_L"
		jam_l.position = Vector3(6.2, 8.35, 24.0)
		jam_l.rotation = Vector3(SLOPE_ANGLE, 0.34, 0.12)
		g.add_child(jam_l)
		_add_box(jam_l, "Blade", Vector3.ZERO, Vector3(0.32, 0.38, 4.8), mat_rail, true, false)

		var jam_r := Node3D.new()
		jam_r.name = "JammedSwitchBlade_R"
		jam_r.position = Vector3(9.8, 8.35, 24.0)
		jam_r.rotation = Vector3(SLOPE_ANGLE, -0.28, -0.10)
		g.add_child(jam_r)
		_add_box(jam_r, "Blade", Vector3.ZERO, Vector3(0.32, 0.38, 4.8), mat_rail, true, false)

		# 爆裂铸铁压力管与倾泻溢流水幕（严格不投阴影）
		_add_cylinder(g, "RupturedPipe", Vector3(3.1, 8.6, 23.4), 0.24, 3.2, mat_iron, Vector3(SLOPE_ANGLE, 0.0, 0.0))
		var spill := Node3D.new()
		spill.name = "WaterHammerSpill"
		spill.position = Vector3(8.0, 6.2, 27.6)
		spill.rotation = Vector3(SLOPE_ANGLE, 0.0, 0.0)
		g.add_child(spill)
		var spill_m := _add_box_mesh(spill, "SpillSheet", Vector3.ZERO, Vector3(7.6, 0.05, 11.5), mat_water)
		spill_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 7. 斜坡黑枕木 MultiMeshInstance3D 批量合批
# ==============================================================================
func _build_sleepers_multimesh(parent: Node3D) -> void:
	var slope_len: float = sqrt(32.0 * 32.0 + 16.0 * 16.0)
	var count: int = 44
	var transforms: Array[Transform3D] = []
	var slope_basis := Basis(Vector3.RIGHT, SLOPE_ANGLE)
	var center := Vector3(8.0, 8.0, 24.0)

	for i: int in range(count):
		var local_z: float = -slope_len * 0.5 + 0.6 + float(i) * ((slope_len - 1.2) / float(count - 1))
		for track_x: float in [-2.7, 2.7]:
			var local_pos := Vector3(track_x, 0.05, local_z)
			var world_pos: Vector3 = center + slope_basis * local_pos
			transforms.append(Transform3D(slope_basis, world_pos))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(2.5, 0.12, 0.24)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for idx: int in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "InclinedSleepers_MM"
	mmi.multimesh = mm
	mmi.material_override = F18Materials.black_sleeper_rail()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 8. 上下站房实心砖墙 OccluderInstance3D（避开窗洞与全部 5 个端口）
# ==============================================================================
func _build_station_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "StationWallOccluders")
	# 下站房东西实心下半墙（y=-4..2.0, z in [40.4..47.6]）
	_add_occluder_box(g, "Occ_LowerStation_W", Vector3(0.4, -1.0, 44.0), Vector3(0.5, 5.6, 7.2))
	_add_occluder_box(g, "Occ_LowerStation_E", Vector3(15.6, -1.0, 44.0), Vector3(0.5, 5.6, 7.2))
	# 上站房下部基座实心三向墙（y=-3.5..7.4, 避开 y=8..16 的 N/E2 端口）
	_add_occluder_box(g, "Occ_UpperSub_N", Vector3(8.0, 2.0, 0.4), Vector3(14.8, 10.6, 0.5))
	_add_occluder_box(g, "Occ_UpperSub_W", Vector3(0.4, 2.0, 4.0), Vector3(0.5, 10.6, 7.2))
	_add_occluder_box(g, "Occ_UpperSub_E", Vector3(15.6, 2.0, 4.0), Vector3(0.5, 10.6, 7.2))
	# 上站房中层实心东西侧墙（y=8.4..17.0, 窗洞在 y=17.4..21.0 以上）
	_add_occluder_box(g, "Occ_UpperHall_W", Vector3(0.4, 12.7, 4.0), Vector3(0.5, 8.2, 7.2))
	_add_occluder_box(g, "Occ_UpperHall_E", Vector3(15.6, 12.7, 4.0), Vector3(0.5, 8.2, 7.2))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
func _add_station_window_wall_z(
	parent: Node3D,
	base_name: String,
	cx: float,
	thickness: float,
	z0: float,
	z1: float,
	y0: float,
	y1: float,
	win_z0: float,
	win_z1: float,
	win_y0: float,
	win_y1: float,
	mat_brick: Material,
	mat_glass: Material,
	mat_iron: Material
) -> void:
	_add_wall_z_with_opening(parent, base_name, z0, z1, cx, thickness, y0, y1, win_z0, win_z1, win_y0, win_y1, mat_brick)
	var wz: float = (win_z0 + win_z1) * 0.5
	var wy: float = (win_y0 + win_y1) * 0.5
	var wd: float = win_z1 - win_z0
	var wh: float = win_y1 - win_y0
	var glass := _add_box_mesh(parent, base_name + "_Glass", Vector3(cx, wy, wz), Vector3(0.08, wh, wd), mat_glass)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 铸铁十字窗棂（不投阴影）
	var m_v := _add_box_mesh(parent, base_name + "_MullionV", Vector3(cx, wy, wz), Vector3(0.14, wh, 0.10), mat_iron)
	m_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m_h := _add_box_mesh(parent, base_name + "_MullionH", Vector3(cx, wy, wz), Vector3(0.14, 0.10, wd), mat_iron)
	m_h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	var lw: float = op_x0 - x0
	if lw > 0.05:
		_add_box(parent, base_name + "_L", Vector3(x0 + lw * 0.5, cy, cz), Vector3(lw, h, thickness), mat, true, false)
	var rw: float = x1 - op_x1
	if rw > 0.05:
		_add_box(parent, base_name + "_R", Vector3(op_x1 + rw * 0.5, cy, cz), Vector3(rw, h, thickness), mat, true, false)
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
	var ld: float = op_z0 - z0
	if ld > 0.05:
		_add_box(parent, base_name + "_N", Vector3(cx, cy, z0 + ld * 0.5), Vector3(thickness, h, ld), mat, true, false)
	var rd: float = z1 - op_z1
	if rd > 0.05:
		_add_box(parent, base_name + "_S", Vector3(cx, cy, op_z1 + rd * 0.5), Vector3(thickness, h, rd), mat, true, false)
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
