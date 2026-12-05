@tool
class_name F21FoundryHallAndCastingPitComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F21 · 重型铸造厂与三轴桥式行车厅（S06-05，24×20×48m）
## SA-02：0.8m 耐火红砖外墙与高拱工业钢窗、12 跨双肢铆接钢排架柱与 E2 行车承轨梁、
##        E-1 铸造砂坑/淬火池/26°逃生坡、E0 素水泥地坪与西副跨双座冲天炉复合结构。
## 统一坐标系：
##   - X in [0..24m]（中央主厅 X in [5..19]、西副跨 0..5、东副跨 19..24）
##   - Y in [-4..+16m]（E-1=-4, E0=0, E1=4, E2=8, E3=12, E4=16）
##   - Z in [0..48m]（南北向 12 跨 × 4m）
## 约束：全部材质使用 F21Materials，零占位；OccluderInstance3D 仅锚定厚砖外墙与铸坑混凝土侧壁；
##       玻璃、水面、细斜腹杆、青焰与路标贴片严格 SHADOW_CASTING_SETTING_OFF。

const F21Materials := preload("res://levels/liminal_64/batch_03/f21/F21Materials.gd")

const FOOTPRINT_X: float = 24.0
const FOOTPRINT_Z: float = 48.0
const BASE_Y: float = -4.0
const TOP_Y: float = 16.0
const ESCAPE_RAMP_RAD: float = 0.4537856 # 26.0 deg

@export_enum("A_Canonical", "B_QuenchDropX3", "C_BlueFlameBlastJam") var variant_mode: int = 0:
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
	root.name = "F21FoundryHallRoot"
	_mark_generated(root)
	add_child(root)

	_build_brick_exterior_walls_and_roof(root)
	_build_12bay_steel_portal_and_crane_rails(root)
	_build_casting_pit_and_quench_pool(root)
	_build_main_floor_and_cupola_furnaces(root)
	_build_variant_features(root)
	_build_column_lacing_multimesh(root)
	_build_brick_and_pit_occluders(root)


# ==============================================================================
# 1. 0.8m 耐火红砖外墙、高拱工业钢窗（WWR≈32%）与 E4(+16m) 锯齿/气楼天窗框架
# ==============================================================================
func _build_brick_exterior_walls_and_roof(parent: Node3D) -> void:
	var g := _make_group(parent, "BrickWallsAndRoofMonitor")
	var mat_brick := F21Materials.sooty_fire_brick()
	var mat_steel := F21Materials.soot_steel_truss()
	var mat_glass: Material = F21Materials.graphite_smeared_glass() if variant_mode == 2 else F21Materials.cab_glass_pane()
	var mat_sky_glass := F21Materials.cab_glass_pane()

	# --- A. 东西外墙（X=0.4 与 X=23.6，厚 0.8m，12 跨×4m） ---
	# 地下段 y in [-4..0]：东墙实心，西墙在 Z in [22.8..25.2], y in [-4..-0.8] 留出 F21_W_Em1 (2.4×3.2)
	_add_box(g, "EastSubWall_Em1", Vector3(23.6, -2.0, 24.0), Vector3(0.8, 4.0, 48.0), mat_brick, true, false)
	_add_wall_z_with_opening(g, "WestSubWall_Em1", 0.0, 48.0, 0.4, 0.8, -4.0, 0.0, 22.8, 25.2, -4.0, -0.8, mat_brick)

	# 地上段 y in [0..12.6]：
	# 中央 Z in [18..30], y in [0..8] 留出东西主厅大跨口；其余 9 跨（Z=0..16 与 32..48）满设 WWR≈32% 高拱钢窗
	for side_idx: int in range(2):
		var wx: float = 0.4 if side_idx == 0 else 23.6
		var stag: String = "W" if side_idx == 0 else "E"
		for bay: int in range(12):
			var z0: float = float(bay) * 4.0
			var z1: float = z0 + 4.0
			var zm: float = (z0 + z1) * 0.5
			if bay >= 5 and bay <= 6:
				# 中央 Z in [20..28] 留出 8×8m 厂房大口，仅保留顶部过梁 y in [8.0..12.6]
				_add_box(g, "Wall_%s_PortalHead_%02d" % [stag, bay], Vector3(wx, 10.3, zm), Vector3(0.8, 4.6, 4.0), mat_brick, true, false)
			else:
				# 实心砖壁柱 + 下窗台 y=0..2.6 + 上过梁 y=9.4..12.6，中间开 2.6×6.8m 高工业窗（WWR≈35%）
				_add_wall_z_with_opening(g, "Wall_%s_Bay_%02d" % [stag, bay], z0, z1, wx, 0.8, 0.0, 12.6, zm - 1.3, zm + 1.3, 2.6, 9.4, mat_brick)
				var pane := _add_box_mesh(g, "WinGlass_%s_%02d" % [stag, bay], Vector3(wx, 6.0, zm), Vector3(0.08, 6.8, 2.6), mat_glass)
				pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# 工业钢窗十字窗棂（零阴影）
				var mv := _add_box_mesh(g, "WinMullV_%s_%02d" % [stag, bay], Vector3(wx, 6.0, zm), Vector3(0.14, 6.8, 0.10), mat_steel)
				mv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var mh1 := _add_box_mesh(g, "WinMullH1_%s_%02d" % [stag, bay], Vector3(wx, 4.8, zm), Vector3(0.14, 0.10, 2.6), mat_steel)
				mh1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var mh2 := _add_box_mesh(g, "WinMullH2_%s_%02d" % [stag, bay], Vector3(wx, 7.2, zm), Vector3(0.14, 0.10, 2.6), mat_steel)
				mh2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# --- B. 南北山墙（Z=0.4 与 Z=47.6，厚 0.8m），精确留出 E0 AP_Nave(12×8) 与 E2 AP_Gallery(6×4) ---
	for end_idx: int in range(2):
		var ez: float = 0.4 if end_idx == 0 else 47.6
		var etag: String = "N" if end_idx == 0 else "S"
		# 地下段 y=-4..0 全实心
		_add_box(g, "GableSub_%s" % etag, Vector3(12.0, -2.0, ez), Vector3(24.0, 4.0, 0.8), mat_brick, true, false)
		# E0 段 y=0..8：留空 X in [6..18]（12×8m 主门洞）
		_add_box(g, "GableLow_%s_W" % etag, Vector3(3.0, 4.0, ez), Vector3(6.0, 8.0, 0.8), mat_brick, true, false)
		_add_box(g, "GableLow_%s_E" % etag, Vector3(21.0, 4.0, ez), Vector3(6.0, 8.0, 0.8), mat_brick, true, false)
		# E2 段 y=8..12：留空 X in [9..15]（6×4m 行车猫道廊口）
		_add_box(g, "GableMid_%s_W" % etag, Vector3(4.5, 10.0, ez), Vector3(9.0, 4.0, 0.8), mat_brick, true, false)
		_add_box(g, "GableMid_%s_E" % etag, Vector3(19.5, 10.0, ez), Vector3(9.0, 4.0, 0.8), mat_brick, true, false)
		# 顶部山墙封头 y=12..14.6
		_add_box(g, "GableTop_%s" % etag, Vector3(12.0, 13.3, ez), Vector3(24.0, 2.6, 0.8), mat_brick, true, false)

	# --- C. 波朗索钢屋架与 E4(+16m) 气楼天窗框架 ---
	# 东西副跨与主跨斜屋面（留出中央 X in [9..15] 气楼天窗采光与排烟口）
	var roof_w := Node3D.new()
	roof_w.name = "RoofSlope_W"
	roof_w.position = Vector3(4.5, 13.6, 24.0)
	roof_w.rotation = Vector3(0.0, 0.0, 0.22)
	g.add_child(roof_w)
	_add_box(roof_w, "Deck", Vector3.ZERO, Vector3(9.4, 0.28, 48.0), mat_steel, true, false)

	var roof_e := Node3D.new()
	roof_e.name = "RoofSlope_E"
	roof_e.position = Vector3(19.5, 13.6, 24.0)
	roof_e.rotation = Vector3(0.0, 0.0, -0.22)
	g.add_child(roof_e)
	_add_box(roof_e, "Deck", Vector3.ZERO, Vector3(9.4, 0.28, 48.0), mat_steel, true, false)

	# 中央气楼天窗立框（X=9.0 与 X=15.0，y=14.5..16.0）与气楼顶翼板（零阴影采光天窗）
	_add_box(g, "MonitorCurb_W", Vector3(9.0, 15.25, 24.0), Vector3(0.28, 1.5, 47.2), mat_steel, false, false)
	_add_box(g, "MonitorCurb_E", Vector3(15.0, 15.25, 24.0), Vector3(0.28, 1.5, 47.2), mat_steel, false, false)
	var m_glass_w := _add_box_mesh(g, "MonitorGlass_W", Vector3(9.0, 15.25, 24.0), Vector3(0.08, 1.2, 44.0), mat_sky_glass)
	m_glass_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m_glass_e := _add_box_mesh(g, "MonitorGlass_E", Vector3(15.0, 15.25, 24.0), Vector3(0.08, 1.2, 44.0), mat_sky_glass)
	m_glass_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 气楼顶部挑檐（中留 Z in [14..34] 对应 F21_UP_E3 20×6m 排烟天窗净空）
	_add_box(g, "MonitorCap_N", Vector3(12.0, 16.05, 7.0), Vector3(6.8, 0.24, 14.0), mat_steel, false, false)
	_add_box(g, "MonitorCap_S", Vector3(12.0, 16.05, 41.0), Vector3(6.8, 0.24, 14.0), mat_steel, false, false)

	# 13 榀钢屋架下弦与斜腹杆（每 4m 一榀，细斜杆严格零阴影）
	for i: int in range(13):
		var tz: float = float(i) * 4.0
		_add_box(g, "RoofTrussTie_%02d" % i, Vector3(12.0, 12.6, tz), Vector3(22.4, 0.26, 0.24), mat_steel, false, false)
		_add_strut_no_shadow(g, "TrussDiagW_%02d" % i, Vector3(5.2, 12.6, tz), Vector3(9.0, 14.6, tz), 0.14, mat_steel)
		_add_strut_no_shadow(g, "TrussDiagE_%02d" % i, Vector3(18.8, 12.6, tz), Vector3(15.0, 14.6, tz), 0.14, mat_steel)


# ==============================================================================
# 2. 12 跨双肢铆接钢排架柱（Z=0..48, X=5.2/18.8）、E2 牛腿承轨梁、行车大轨与 0.8m 止挡墩
# ==============================================================================
func _build_12bay_steel_portal_and_crane_rails(parent: Node3D) -> void:
	var g := _make_group(parent, "SteelPortalAndCraneRails")
	var mat_steel := F21Materials.soot_steel_truss()
	var mat_rail := F21Materials.pale_pit_curb_and_rail()
	var mat_floor := F21Materials.molding_sand_floor()
	var mat_brass := F21Materials.brass_lever_and_tonnage_plate()

	for i: int in range(13):
		var cz: float = float(i) * 4.0
		# 西排架双肢柱（外肢 X=4.85 达屋架 y=12.6，内肢 X=5.55 托 E2 牛腿 y=7.6）
		_add_box(g, "ColW_Outer_%02d" % i, Vector3(4.85, 6.3, cz), Vector3(0.32, 12.6, 0.36), mat_steel, true, false)
		_add_box(g, "ColW_Inner_%02d" % i, Vector3(5.55, 3.8, cz), Vector3(0.32, 7.6, 0.36), mat_steel, true, false)
		_add_box(g, "CorbelW_%02d" % i, Vector3(5.45, 7.35, cz), Vector3(1.15, 0.55, 0.42), mat_steel, false, false)

		# 东排架双肢柱（外肢 X=19.15，内肢 X=18.45）
		_add_box(g, "ColE_Outer_%02d" % i, Vector3(19.15, 6.3, cz), Vector3(0.32, 12.6, 0.36), mat_steel, true, false)
		_add_box(g, "ColE_Inner_%02d" % i, Vector3(18.45, 3.8, cz), Vector3(0.32, 7.6, 0.36), mat_steel, true, false)
		_add_box(g, "CorbelE_%02d" % i, Vector3(18.55, 7.35, cz), Vector3(1.15, 0.55, 0.42), mat_steel, false, false)

	# E2 (+8.0m) 重型工字钢行车承轨大梁与亮钢行车大轨（全长 Z in [0.8..47.2]）
	for rx: float in [5.55, 18.45]:
		_add_box(g, "CraneGirder_%.1f" % rx, Vector3(rx, 7.75, 24.0), Vector3(0.58, 0.72, 46.4), mat_steel, true, false)
		_add_box(g, "CraneRail_%.1f" % rx, Vector3(rx, 8.20, 24.0), Vector3(0.22, 0.18, 46.4), mat_rail, true, false)
		# 南北两端 0.8m 弹簧止挡墩（Z=1.2 与 Z=46.8）
		_add_box(g, "BufferStopN_%.1f" % rx, Vector3(rx, 8.65, 1.2), Vector3(0.62, 0.90, 0.80), mat_steel, true, false)
		_add_cylinder(g, "BufferSpringN_%.1f" % rx, Vector3(rx, 8.70, 1.72), 0.18, 0.28, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
		_add_box(g, "BufferStopS_%.1f" % rx, Vector3(rx, 8.65, 46.8), Vector3(0.62, 0.90, 0.80), mat_steel, true, false)
		_add_cylinder(g, "BufferSpringS_%.1f" % rx, Vector3(rx, 8.70, 46.28), 0.18, 0.28, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# E2 副跨侧行车检修猫道（X in [3.2..4.6] 与 [19.4..20.8]，y=8.0，可走）+ 吨位标牌
	_add_box(g, "E2_CraneCatwalk_W", Vector3(3.9, 7.8, 24.0), Vector3(1.4, 0.4, 46.4), mat_floor, true, true)
	_add_box(g, "E2_CraneCatwalk_E", Vector3(20.1, 7.8, 24.0), Vector3(1.4, 0.4, 46.4), mat_floor, true, true)
	_add_box(g, "TonnagePlate_W", Vector3(5.88, 7.75, 24.0), Vector3(0.08, 0.52, 2.2), mat_brass, false, false)
	_add_box(g, "TonnagePlate_E", Vector3(18.12, 7.75, 24.0), Vector3(0.08, 0.52, 2.2), mat_brass, false, false)


# ==============================================================================
# 3. E-1(-4m) 铸造砂坑、冷却坑外环干道、26° 逃生坡与 Z=28m 淬火池
# ==============================================================================
func _build_casting_pit_and_quench_pool(parent: Node3D) -> void:
	var g := _make_group(parent, "CastingPitAndQuenchPool")
	var mat_sand := F21Materials.molding_sand_floor()
	var mat_brick := F21Materials.sooty_fire_brick()
	var mat_curb := F21Materials.pale_pit_curb_and_rail()
	var mat_steel := F21Materials.soot_steel_truss()
	var mat_water := F21Materials.quench_pool_water()

	# 铸造砂坑底板（X in [7.5..16.5], Z in [10..38], y=-4.0，可走）
	_add_box(g, "CastingPitFloor_Em1", Vector3(12.0, -4.4, 24.0), Vector3(9.0, 0.8, 28.0), mat_sand, true, true)

	# 铸坑四向实心混凝土/砖侧壁（y=-4..0，厚 0.9m）
	_add_box(g, "PitWall_N", Vector3(12.0, -2.0, 9.55), Vector3(10.8, 4.0, 0.9), mat_brick, true, false)
	_add_box(g, "PitWall_S", Vector3(12.0, -2.0, 38.45), Vector3(10.8, 4.0, 0.9), mat_brick, true, false)
	_add_box(g, "PitWall_W", Vector3(7.05, -2.0, 24.0), Vector3(0.9, 4.0, 28.0), mat_brick, true, false)
	_add_box(g, "PitWall_E", Vector3(16.95, -2.0, 24.0), Vector3(0.9, 4.0, 28.0), mat_brick, true, false)

	# 周圈 0.5m 泛白混凝土防误踩挡沿（E0=0m 坑口，北侧 X in [10.8..13.2] 留出 26° 逃生坡出口）
	_add_box(g, "PitCurb_N_L", Vector3(8.9, 0.22, 9.75), Vector3(3.8, 0.44, 0.50), mat_curb, true, false)
	_add_box(g, "PitCurb_N_R", Vector3(15.1, 0.22, 9.75), Vector3(3.8, 0.44, 0.50), mat_curb, true, false)
	_add_box(g, "PitCurb_S", Vector3(12.0, 0.22, 38.25), Vector3(10.0, 0.44, 0.50), mat_curb, true, false)
	_add_box(g, "PitCurb_W", Vector3(7.25, 0.22, 24.0), Vector3(0.50, 0.44, 28.0), mat_curb, true, false)
	_add_box(g, "PitCurb_E", Vector3(16.75, 0.22, 24.0), Vector3(0.50, 0.44, 28.0), mat_curb, true, false)

	# 坑底型砂输送道（西侧 X=8.2, Z in [11..37]）与外环干道导边
	_add_box(g, "SandConveyorTrough", Vector3(8.2, -3.72, 24.0), Vector3(0.95, 0.56, 25.5), mat_steel, true, false)

	# 26° 冷却坑逃生坡返 E0（X=12.0, 宽 2.4m，从 (12,-4,18.2) 爬升至 (12,0,10.0)，可走防软锁）
	var ramp_node := Node3D.new()
	ramp_node.name = "CoolingPitEscapeRamp_26deg"
	ramp_node.position = Vector3(12.0, -2.0, 14.1)
	ramp_node.rotation = Vector3(ESCAPE_RAMP_RAD, 0.0, 0.0)
	g.add_child(ramp_node)
	_add_box(ramp_node, "RampDeck", Vector3(0.0, -0.25, 0.0), Vector3(2.4, 0.50, 9.15), mat_sand, true, true)
	_add_box(ramp_node, "RampEdge_W", Vector3(-1.14, 0.05, 0.0), Vector3(0.12, 0.10, 9.15), mat_curb, false, false)
	_add_box(ramp_node, "RampEdge_E", Vector3(1.14, 0.05, 0.0), Vector3(0.12, 0.10, 9.15), mat_curb, false, false)

	# Z=28m 淬火池（X in [9..15], Z in [25..31]）：池沿护栏 + 深青黑淬火水面（严格零阴影）
	_add_box(g, "QuenchRim_N", Vector3(12.0, -3.65, 25.0), Vector3(6.4, 0.70, 0.40), mat_curb, true, false)
	_add_box(g, "QuenchRim_S", Vector3(12.0, -3.65, 31.0), Vector3(6.4, 0.70, 0.40), mat_curb, true, false)
	_add_box(g, "QuenchRim_W", Vector3(9.0, -3.65, 28.0), Vector3(0.40, 0.70, 6.0), mat_curb, true, false)
	_add_box(g, "QuenchRim_E", Vector3(15.0, -3.65, 28.0), Vector3(0.40, 0.70, 6.0), mat_curb, true, false)
	var q_water := _add_box_mesh(g, "QuenchPoolWater", Vector3(12.0, -3.45, 28.0), Vector3(5.6, 0.06, 5.6), mat_water)
	q_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 4. E0(0m) 主车间素水泥地坪、石英砂路标与西副跨双座冲天炉（X=2.4, Z=14/34m）
# ==============================================================================
func _build_main_floor_and_cupola_furnaces(parent: Node3D) -> void:
	var g := _make_group(parent, "MainFloorAndCupolas")
	var mat_floor := F21Materials.molding_sand_floor()
	var mat_quartz := F21Materials.quartz_sand_wayfinding()
	var mat_steel := F21Materials.soot_steel_truss()
	var mat_brick := F21Materials.sooty_fire_brick()
	var mat_molten := F21Materials.molten_ladle_glow()
	var mat_brass := F21Materials.brass_lever_and_tonnage_plate()

	# 环绕铸坑 [7.5..16.5]×[10..38] 的 E0(0m) 素水泥车间地坪（全部入 walkable 组）
	_add_box(g, "Floor_E0_North", Vector3(12.0, -0.4, 5.0), Vector3(24.0, 0.8, 10.0), mat_floor, true, true)
	_add_box(g, "Floor_E0_South", Vector3(12.0, -0.4, 43.0), Vector3(24.0, 0.8, 10.0), mat_floor, true, true)
	_add_box(g, "Floor_E0_West", Vector3(3.75, -0.4, 24.0), Vector3(7.5, 0.8, 28.0), mat_floor, true, true)
	_add_box(g, "Floor_E0_East", Vector3(20.25, -0.4, 24.0), Vector3(7.5, 0.8, 28.0), mat_floor, true, true)

	# 浅白石英砂 4m 网格路标（零阴影）
	for qx: float in [6.2, 17.8]:
		var strip := _add_box_mesh(g, "QuartzStrip_%.1f" % qx, Vector3(qx, 0.015, 24.0), Vector3(0.28, 0.02, 44.0), mat_quartz)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 西副跨双座高大冲天炉（X=2.4, Z=14.0 与 Z=34.0）带炽热浇注口
	for idx: int in range(2):
		var fz: float = 14.0 if idx == 0 else 34.0
		var fg := _make_group(g, "CupolaFurnace_%d" % idx)
		fg.position = Vector3(2.4, 0.0, fz)

		# 炉基墩与 4 根铸铁支腿（y=0..1.4m）
		_add_box(fg, "HearthBase", Vector3(0.0, 0.25, 0.0), Vector3(3.2, 0.50, 3.2), mat_brick, true, false)
		for lx: float in [-1.05, 1.05]:
			for lz: float in [-1.05, 1.05]:
				_add_cylinder(fg, "Leg_%.0f_%.0f" % [lx * 10.0, lz * 10.0], Vector3(lx, 0.95, lz), 0.16, 1.3, mat_steel, Vector3.ZERO)

		# 炉缸与高大铆接钢壳炉身（R=1.38m，从 y=1.4 升至 y=13.4m 贯通西副跨屋顶）
		_add_cylinder_with_col(fg, "FurnaceStack", Vector3(0.0, 7.4, 0.0), 1.38, 12.0, mat_steel, false)
		# 鼓风风箱环（y=2.6m）与黄铜风压表盘
		_add_cylinder(fg, "WindBoxRing", Vector3(0.0, 2.6, 0.0), 1.62, 0.95, mat_brick, Vector3.ZERO)
		_add_cylinder(fg, "BlastGauge", Vector3(1.66, 2.6, 0.0), 0.22, 0.12, mat_brass, Vector3(0.0, 0.0, PI * 0.5))

		# 朝东（+X）炽热出铁浇注口（2200K 铁水自发光）
		_add_box(fg, "PourSpoutTrough", Vector3(1.75, 1.45, 0.0), Vector3(1.15, 0.36, 0.65), mat_steel, true, false)
		var molten := _add_box_mesh(fg, "MoltenSpoutGlow", Vector3(1.82, 1.64, 0.0), Vector3(0.95, 0.12, 0.42), mat_molten)
		molten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 5. 三态变体特征（B: 淬火钢锭入池；C: 崩开熔渣防爆门与焦炉气管青焰区）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_molten := F21Materials.molten_ladle_glow()
	var mat_steel := F21Materials.soot_steel_truss()
	var mat_brass := F21Materials.brass_lever_and_tonnage_plate()
	var mat_blue := F21Materials.blue_flame_hazard_glow()

	if variant_mode == 1:
		# B_QuenchDropX3：炽热巨型钢锭落入 Z=28m 淬火池，生汽升压
		_add_box(g, "QuenchIngotHot", Vector3(12.0, -3.25, 28.0), Vector3(2.4, 1.4, 2.4), mat_molten, true, false)
		_add_box(g, "SteamValveRack", Vector3(15.6, -3.2, 28.0), Vector3(0.5, 1.6, 2.2), mat_brass, false, false)
	elif variant_mode == 2:
		# C_BlueFlameBlastJam：震爆崩开的熔渣防爆门 + 破裂焦炉煤气管青焰喷射区（严格零阴影）
		for fz: float in [14.0, 34.0]:
			var door := Node3D.new()
			door.name = "BlownSlagDoor_%.0f" % fz
			door.position = Vector3(4.3, 1.1, fz + 1.2)
			door.rotation = Vector3(0.22, 0.78, -0.35)
			g.add_child(door)
			_add_box(door, "SteelPlate", Vector3.ZERO, Vector3(0.18, 1.6, 1.25), mat_steel, true, false)

		# 破裂焦炉煤气主管（沿西副跨 X=4.1, Z in [16..24], y=1.8m）与 4 簇冷青蓝煤气喷焰（不投阴影）
		_add_cylinder(g, "RupturedCokeGasPipe", Vector3(4.1, 1.8, 20.0), 0.24, 9.0, mat_steel, Vector3(PI * 0.5, 0.0, 0.0))
		for k: int in range(4):
			var bz: float = 16.8 + float(k) * 2.1
			var flame := _add_box_mesh(g, "BlueFlameJet_%d" % k, Vector3(5.3, 2.0, bz), Vector3(2.4, 1.15, 0.75), mat_blue)
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 双肢钢排架柱缀板 MultiMeshInstance3D 合批
# ==============================================================================
func _build_column_lacing_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for i: int in range(13):
		var cz: float = float(i) * 4.0
		for row: int in range(4):
			var ly: float = 1.4 + float(row) * 1.65
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(5.2, ly, cz)))
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(18.8, ly, cz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.82, 0.16, 0.34)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for idx: int in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ColumnLacingBattens_MM"
	mmi.multimesh = mm
	mmi.material_override = F21Materials.soot_steel_truss()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 7. 厚砖外墙与铸坑混凝土侧壁 OccluderInstance3D（严格仅锚定不透明实体墙）
# ==============================================================================
func _build_brick_and_pit_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "BrickAndPitOccluders")
	# 东西耐火砖外墙窗下实心下半墙（y=0.2..2.4，避开中央 Z in [18..30] 端口）
	_add_occluder_box(g, "Occ_WallW_N", Vector3(0.4, 1.3, 9.6), Vector3(0.5, 2.2, 18.8))
	_add_occluder_box(g, "Occ_WallW_S", Vector3(0.4, 1.3, 38.4), Vector3(0.5, 2.2, 18.8))
	_add_occluder_box(g, "Occ_WallE_N", Vector3(23.6, 1.3, 9.6), Vector3(0.5, 2.2, 18.8))
	_add_occluder_box(g, "Occ_WallE_S", Vector3(23.6, 1.3, 38.4), Vector3(0.5, 2.2, 18.8))
	# 南北山墙实心角墩（X in [0.4..5.6] 与 [18.4..23.6]，避开中央 E0/E2 门洞）
	_add_occluder_box(g, "Occ_GableN_W", Vector3(3.0, 5.8, 0.4), Vector3(5.2, 11.4, 0.5))
	_add_occluder_box(g, "Occ_GableN_E", Vector3(21.0, 5.8, 0.4), Vector3(5.2, 11.4, 0.5))
	_add_occluder_box(g, "Occ_GableS_W", Vector3(3.0, 5.8, 47.6), Vector3(5.2, 11.4, 0.5))
	_add_occluder_box(g, "Occ_GableS_E", Vector3(21.0, 5.8, 47.6), Vector3(5.2, 11.4, 0.5))
	# 铸造砂坑实心混凝土东西侧壁（y=-3.6..-0.4）
	_add_occluder_box(g, "Occ_PitSide_W", Vector3(7.05, -2.0, 24.0), Vector3(0.6, 3.2, 27.2))
	_add_occluder_box(g, "Occ_PitSide_E", Vector3(16.95, -2.0, 24.0), Vector3(0.6, 3.2, 27.2))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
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
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_cylinder_with_col(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	is_walkable: bool
) -> StaticBody3D:
	_add_cylinder(parent, node_name, pos, radius, height, mat, Vector3.ZERO)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Col"
	sb.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(radius * 1.85, height, radius * 1.85)
	cs.shape = shape
	sb.add_child(cs)
	if is_walkable:
		sb.add_to_group(&"walkable")
	parent.add_child(sb)
	return sb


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
