@tool
class_name F20CanalBasinAndPivotIslandComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F20 · 巴顿平旋渡槽与安德顿升船机（S05-10，28×20×44m）
## SA-02：下运河航道与两岸护岸、中央 8×8m 耐水条石回转墩岛（S-03 不动点）与上运河东西固定引水槽。
## 统一坐标系：
##   - X in [0..28m]（东西向为上运河与平旋渡槽轴，中段 X in [4..24] 留空给 SA-04 SwingAqueductBody）
##   - Y in [-4..+16m]（E-1=-4m, E0=0m, E1=+4m, E2=+8m, E3=+12m）
##   - Z in [0..44m]（南北向为下运河航道轴）
## 约束：全部材质使用 F20Materials，零占位；OccluderInstance3D 仅锚定砖石岸墙与中心墩基座；
##       所有水体、水柱、灯罩与贴片严格 SHADOW_CASTING_SETTING_OFF。

const F20Materials := preload("res://levels/liminal_64/batch_03/f20/F20Materials.gd")

const FOOTPRINT_X: float = 28.0
const FOOTPRINT_Z: float = 44.0
const BASE_Y: float = -4.0
const TOP_Y: float = 16.0
const PIVOT_X: float = 14.0
const PIVOT_Z: float = 22.0
const RAMP_SLOPE_RAD: float = 0.34906585 # 20.0 deg

@export_enum("A_Canonical", "B_SwungOpenSW1", "C_Jammed45HalfSwing") var variant_mode: int = 0:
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
	root.name = "F20CanalBasinRoot"
	_mark_generated(root)
	add_child(root)

	_build_lower_canal_and_banks(root)
	_build_landing_ramps_20deg(root)
	_build_central_pivot_island_and_tower(root)
	_build_upper_approach_aqueducts(root)
	_build_variant_features(root)
	_build_slewing_gear_teeth_multimesh(root)
	_build_masonry_occluders(root)


# ==============================================================================
# 1. 下运河航道（E-1=-4m 河床、y=-2.2m 水面）与东西岸纤道护岸（E0=0m）
# ==============================================================================
func _build_lower_canal_and_banks(parent: Node3D) -> void:
	var g := _make_group(parent, "LowerCanalAndBanks")
	var mat_brick := F20Materials.wet_brick_pier()
	var mat_tow := F20Materials.granite_towpath()
	var mat_coping := F20Materials.pale_coping_steel_edge()
	var mat_water := F20Materials.canal_water()
	var mat_stain := F20Materials.lime_waterline_stain()
	var mat_gauge := F20Materials.porcelain_water_gauge()
	var mat_iron := F20Materials.asphalt_cast_iron()

	# E-1 (-4.0m) 运河河床（X in [6..22], Z in [0..44]，可走防卡死）
	_add_box(g, "CanalBed_Em1", Vector3(14.0, -4.4, 22.0), Vector3(16.0, 0.8, 44.0), mat_tow, true, true)

	# y = -2.2m 下运河水面（X in [6..22], Z in [0..44]，严格不投射阴影）
	var lower_water := _add_box_mesh(g, "LowerCanalWater", Vector3(14.0, -2.2, 22.0), Vector3(16.0, 0.08, 44.0), mat_water)
	lower_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 西岸实心砖石护岸与 E0(0m) 纤道（X in [0..6], Z in [0..44]）
	_add_box(g, "WestBank_Subwall", Vector3(3.0, -2.4, 22.0), Vector3(6.0, 3.2, 44.0), mat_brick, true, false)
	_add_box(g, "WestTowpath_E0", Vector3(3.0, -0.4, 22.0), Vector3(6.0, 0.8, 44.0), mat_tow, true, true)
	_add_box(g, "WestBank_Coping", Vector3(5.88, 0.04, 22.0), Vector3(0.28, 0.10, 44.0), mat_coping, false, false)

	# 东岸实心砖石护岸与 E0(0m) 纤道（X in [22..28], Z in [0..44]）
	_add_box(g, "EastBank_Subwall", Vector3(25.0, -2.4, 22.0), Vector3(6.0, 3.2, 44.0), mat_brick, true, false)
	_add_box(g, "EastTowpath_E0", Vector3(25.0, -0.4, 22.0), Vector3(6.0, 0.8, 44.0), mat_tow, true, true)
	_add_box(g, "EastBank_Coping", Vector3(22.12, 0.04, 22.0), Vector3(0.28, 0.10, 44.0), mat_coping, false, false)

	# 两岸水线盐碱水苔带（y=-2.15m，不投阴影）+ 铸铁系船柱与白瓷水尺
	var w_stain := _add_box_mesh(g, "WestWaterlineStain", Vector3(6.03, -2.15, 22.0), Vector3(0.06, 0.45, 44.0), mat_stain)
	w_stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var e_stain := _add_box_mesh(g, "EastWaterlineStain", Vector3(21.97, -2.15, 22.0), Vector3(0.06, 0.45, 44.0), mat_stain)
	e_stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for bz: float in [4.0, 12.0, 32.0, 40.0]:
		_add_cylinder(g, "WestBollard_%.0f" % bz, Vector3(5.35, 0.35, bz), 0.16, 0.70, mat_iron, Vector3.ZERO)
		_add_cylinder(g, "EastBollard_%.0f" % bz, Vector3(22.65, 0.35, bz), 0.16, 0.70, mat_iron, Vector3.ZERO)

	for gz: float in [10.0, 34.0]:
		_add_box(g, "WestWaterGauge_%.0f" % gz, Vector3(6.04, -1.6, gz), Vector3(0.06, 2.8, 0.36), mat_gauge, false, false)
		_add_box(g, "EastWaterGauge_%.0f" % gz, Vector3(21.96, -1.6, gz), Vector3(0.06, 2.8, 0.36), mat_gauge, false, false)


# ==============================================================================
# 2. 两岸与中心岛每 10m 一座 20° 半浸水登岸石坡（返 E0 防软锁）
# ==============================================================================
func _build_landing_ramps_20deg(parent: Node3D) -> void:
	var g := _make_group(parent, "LandingRamps20Deg")
	var mat_tow := F20Materials.granite_towpath()
	var mat_coping := F20Materials.pale_coping_steel_edge()

	# 坡度 20°：从 y=-2.5m（半浸于 -2.2m 水下）爬升至 y=0.0m，水平长 6.87m，斜长 7.31m
	var ramp_len: float = 7.32
	# 西岸（x=6.75）与东岸（x=21.25）每隔 ~10m 布设 4 对登岸坡
	var bank_zs: Array[float] = [6.0, 16.0, 28.0, 38.0]
	for i: int in range(bank_zs.size()):
		var cz: float = bank_zs[i]
		# 交替朝向保证南北来向均可顺行上岸
		var dir_sign: float = 1.0 if (i % 2 == 0) else -1.0
		_add_sloped_ramp_z(g, "WestLandingRamp_%d" % i, Vector3(6.75, -1.25, cz), Vector3(1.5, 0.45, ramp_len), RAMP_SLOPE_RAD * dir_sign, mat_tow, mat_coping)
		_add_sloped_ramp_z(g, "EastLandingRamp_%d" % i, Vector3(21.25, -1.25, cz), Vector3(1.5, 0.45, ramp_len), RAMP_SLOPE_RAD * dir_sign, mat_tow, mat_coping)

	# 中央回转墩岛南北端各设一座 20° 半浸水登岛石坡（衔接 E0 环岛纤道）
	_add_sloped_ramp_z(g, "IslandLandingRamp_N", Vector3(14.0, -1.25, 14.3), Vector3(2.0, 0.45, ramp_len), -RAMP_SLOPE_RAD, mat_tow, mat_coping)
	_add_sloped_ramp_z(g, "IslandLandingRamp_S", Vector3(14.0, -1.25, 29.7), Vector3(2.0, 0.45, ramp_len), RAMP_SLOPE_RAD, mat_tow, mat_coping)


func _add_sloped_ramp_z(
	parent: Node3D,
	ramp_name: String,
	pos: Vector3,
	size: Vector3,
	rot_x: float,
	mat_walk: Material,
	mat_edge: Material
) -> void:
	var rn := Node3D.new()
	rn.name = ramp_name
	rn.position = pos
	rn.rotation = Vector3(rot_x, 0.0, 0.0)
	parent.add_child(rn)
	_add_box(rn, "Slab", Vector3(0.0, -size.y * 0.5, 0.0), size, mat_walk, true, true)
	_add_box(rn, "CopingL", Vector3(-size.x * 0.46, 0.03, 0.0), Vector3(0.10, 0.06, size.z), mat_edge, false, false)
	_add_box(rn, "CopingR", Vector3(size.x * 0.46, 0.03, 0.0), Vector3(0.10, 0.06, size.z), mat_edge, false, false)


# ==============================================================================
# 3. 中央 8×8m 耐水条石回转墩岛（S-03 不动点）、E-1 干坑、分度齿圈与 E3 控制塔
# ==============================================================================
func _build_central_pivot_island_and_tower(parent: Node3D) -> void:
	var g := _make_group(parent, "CentralPivotIslandAndTower")
	var mat_brick := F20Materials.wet_brick_pier()
	var mat_tow := F20Materials.granite_towpath()
	var mat_coping := F20Materials.pale_coping_steel_edge()
	var mat_iron := F20Materials.asphalt_cast_iron()
	var mat_brass := F20Materials.brass_lever_and_gauge()
	var mat_porcelain := F20Materials.porcelain_water_gauge()
	var mat_lamp := F20Materials.tower_gaslamp_glow()

	# --- A. E-1 (-4..0m) 8×8m 耐水条石基座与内部柱塞干坑/轴承检修室 ---
	# 干坑底板（y=-4.0，可走）
	_add_box(g, "IslandDrySumpFloor_Em1", Vector3(PIVOT_X, -4.3, PIVOT_Z), Vector3(8.0, 0.6, 8.0), mat_tow, true, true)
	# 东西防水隔墙（x=10.5, x=17.5）与南北带检修门墙（留出 1.8m 宽进入干坑检修柱塞轴承）
	_add_box(g, "DryRoomWall_W", Vector3(10.5, -2.0, PIVOT_Z), Vector3(1.0, 4.0, 8.0), mat_brick, true, false)
	_add_box(g, "DryRoomWall_E", Vector3(17.5, -2.0, PIVOT_Z), Vector3(1.0, 4.0, 8.0), mat_brick, true, false)
	_add_box(g, "DryRoomWall_N_L", Vector3(11.9, -2.0, 18.5), Vector3(2.2, 4.0, 1.0), mat_brick, true, false)
	_add_box(g, "DryRoomWall_N_R", Vector3(16.1, -2.0, 18.5), Vector3(2.2, 4.0, 1.0), mat_brick, true, false)
	_add_box(g, "DryRoomWall_S", Vector3(PIVOT_X, -2.0, 25.5), Vector3(6.2, 4.0, 1.0), mat_brick, true, false)
	# 中央液压回转柱塞与止推轴承座
	_add_cylinder(g, "CentralHydraulicRam", Vector3(PIVOT_X, -2.0, PIVOT_Z), 0.72, 4.0, mat_iron, Vector3.ZERO)
	_add_cylinder(g, "RamBrassCollar", Vector3(PIVOT_X, -1.6, PIVOT_Z), 0.86, 0.36, mat_brass, Vector3.ZERO)

	# --- B. E0 (0.0m) 环岛纤道台（9.2×9.2m 挑沿，可走） ---
	_add_box(g, "IslandTowpath_E0", Vector3(PIVOT_X, -0.4, PIVOT_Z), Vector3(9.2, 0.8, 9.2), mat_tow, true, true)
	_add_box(g, "IslandCoping_N", Vector3(PIVOT_X, 0.04, 17.48), Vector3(9.3, 0.10, 0.22), mat_coping, false, false)
	_add_box(g, "IslandCoping_S", Vector3(PIVOT_X, 0.04, 26.52), Vector3(9.3, 0.10, 0.22), mat_coping, false, false)
	_add_box(g, "IslandCoping_W", Vector3(9.48, 0.04, PIVOT_Z), Vector3(0.22, 0.10, 9.0), mat_coping, false, false)
	_add_box(g, "IslandCoping_E", Vector3(18.52, 0.04, PIVOT_Z), Vector3(0.22, 0.10, 9.0), mat_coping, false, false)

	# --- C. E0..E2 (0..8m) 砖石圆柱回转墩（R=3.5m）+ E2 顶面红白分度齿圈基座 ---
	_add_cylinder_with_col(g, "PivotDrumPier_E0_E2", Vector3(PIVOT_X, 4.0, PIVOT_Z), 3.45, 8.0, mat_brick, false)
	# E2 (+8.0m) 墩顶承台与铸铁滚轮导轨圈
	_add_cylinder_with_col(g, "PivotCapRing_E2", Vector3(PIVOT_X, 7.75, PIVOT_Z), 3.85, 0.5, mat_tow, true)
	_add_cylinder(g, "RollerTrackBase", Vector3(PIVOT_X, 8.08, PIVOT_Z), 3.65, 0.16, mat_iron, Vector3.ZERO)

	# 红白交替分度齿圈刻度块（16 段，湿红褐砖与白瓷交替）
	var segs: int = 16
	for s: int in range(segs):
		var ang: float = float(s) * TAU / float(segs)
		var sx: float = PIVOT_X + cos(ang) * 3.76
		var sz: float = PIVOT_Z + sin(ang) * 3.76
		var mat_seg: Material = mat_porcelain if (s % 2 == 0) else mat_brick
		var sn := Node3D.new()
		sn.name = "IndexDialSeg_%02d" % s
		sn.position = Vector3(sx, 7.82, sz)
		sn.rotation = Vector3(0.0, -ang, 0.0)
		g.add_child(sn)
		_add_box(sn, "Block", Vector3.ZERO, Vector3(0.22, 0.34, 1.25), mat_seg, false, false)

	# --- D. 圆柱形砖砌回转控制塔（R=2.6m, y in [8.0..15.4m]，即 E2..E3+3.4m）与 E3(+12m) 顶廊 ---
	_add_cylinder_with_col(g, "ControlTowerShaft", Vector3(PIVOT_X, 11.7, PIVOT_Z), 2.6, 7.4, mat_brick, false)
	# E3 (+12.0m) 悬挑环形控制廊台（R=3.55m，可走，入 walkable 组）
	_add_cylinder_with_col(g, "ControlTowerGallery_E3", Vector3(PIVOT_X, 11.82, PIVOT_Z), 3.55, 0.36, mat_tow, true)
	# 塔顶圆锥檐盖（y=15.4..16.2）
	_add_cylinder(g, "ControlTowerRoof", Vector3(PIVOT_X, 15.65, PIVOT_Z), 2.95, 0.50, mat_iron, Vector3.ZERO)
	_add_cylinder(g, "ControlTowerFinial", Vector3(PIVOT_X, 16.3, PIVOT_Z), 0.16, 0.90, mat_brass, Vector3.ZERO)

	# E3 顶廊黄铜回转操纵杆与 4 盏 2450K 煤气灯（不投阴影）
	for k: int in range(4):
		var a: float = float(k) * PI * 0.5 + PI * 0.25
		var gx: float = PIVOT_X + cos(a) * 3.15
		var gz: float = PIVOT_Z + sin(a) * 3.15
		_add_cylinder(g, "TowerBrassLever_%d" % k, Vector3(gx, 12.55, gz), 0.08, 1.1, mat_brass, Vector3.ZERO)
		var lamp := _add_box_mesh(g, "TowerLamp_%d" % k, Vector3(PIVOT_X + cos(a) * 2.85, 14.3, PIVOT_Z + sin(a) * 2.85), Vector3(0.28, 0.38, 0.28), mat_lamp)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 4. 上运河东西固定引水槽（E2=+8m，X in [0..4] 与 [24..28]，中跨 4..24 留空给 SA-04）
#    + 橡胶水密领圈、止水门槛与常驻固定人行拱桥防软锁
# ==============================================================================
func _build_upper_approach_aqueducts(parent: Node3D) -> void:
	var g := _make_group(parent, "UpperApproachAqueducts")
	_build_single_approach_trough(g, "WestApproach", 0.0, 4.0, true)
	_build_single_approach_trough(g, "EastApproach", 24.0, 28.0, false)


func _build_single_approach_trough(parent: Node3D, prefix: String, x0: float, x1: float, is_west: bool) -> void:
	var ag := _make_group(parent, prefix)
	var mat_iron := F20Materials.asphalt_cast_iron()
	var mat_brick := F20Materials.wet_brick_pier()
	var mat_tow := F20Materials.granite_towpath()
	var mat_coping := F20Materials.pale_coping_steel_edge()
	var mat_rubber := F20Materials.rubber_seal_gasket()
	var mat_water := F20Materials.canal_water()
	var mat_brass := F20Materials.brass_lever_and_gauge()

	var cx: float = (x0 + x1) * 0.5
	var w: float = x1 - x0 # 4.0m
	var mate_x: float = x1 if is_west else x0 # x=4.0 or x=24.0
	var inner_sign: float = 1.0 if is_west else -1.0

	# 桥墩支承（从 E0=0m 升至 E2=8m，位于 Z in [16..18] 与 [26..28]，中留 Z in [18..26] 供两岸纤道畅通下穿）
	_add_box(ag, "SupportPier_N", Vector3(cx, 4.0, 17.0), Vector3(w, 8.0, 2.0), mat_brick, true, false)
	_add_box(ag, "SupportPier_S", Vector3(cx, 4.0, 27.0), Vector3(w, 8.0, 2.0), mat_brick, true, false)
	# 纤道上穿拱过梁（y in [5.4..7.6]，确保下方 E0 纤道净高 5.4m）
	_add_box(ag, "TowpathArchLintel", Vector3(cx, 6.5, PIVOT_Z), Vector3(w, 2.2, 8.0), mat_brick, true, false)

	# 上运河 E2(+8m) 实心钢箱槽底与 1.0m 厚南北实心钢箱槽壁（Z in [18..26]）
	_add_box(ag, "TroughFloor_E2", Vector3(cx, 7.8, PIVOT_Z), Vector3(w, 0.4, 8.0), mat_iron, true, true)
	_add_box(ag, "TroughWall_N_1m", Vector3(cx, 9.4, 18.5), Vector3(w, 2.8, 1.0), mat_iron, true, false)
	_add_box(ag, "TroughWall_S_1m", Vector3(cx, 9.4, 25.5), Vector3(w, 2.8, 1.0), mat_iron, true, false)
	_add_box(ag, "TroughTopWalk_N", Vector3(cx, 10.84, 18.5), Vector3(w, 0.10, 1.08), mat_coping, false, false)
	_add_box(ag, "TroughTopWalk_S", Vector3(cx, 10.84, 25.5), Vector3(w, 0.10, 1.08), mat_coping, false, false)

	# 槽内高架运河水面（y=9.8m，严格不投阴影）
	var upper_water := _add_box_mesh(ag, "UpperApproachWater", Vector3(cx, 9.8, PIVOT_Z), Vector3(w - 0.16, 0.08, 5.9), mat_water)
	upper_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 内端口（x=4.0 / x=24.0）橡胶楔形水密领圈 + 亮钢止水门槛
	_add_box(ag, "RubberSeal_Bot", Vector3(mate_x - inner_sign * 0.12, 8.08, PIVOT_Z), Vector3(0.24, 0.24, 6.4), mat_rubber, true, false)
	_add_box(ag, "RubberSeal_N", Vector3(mate_x - inner_sign * 0.12, 9.45, 19.05), Vector3(0.24, 2.7, 0.28), mat_rubber, false, false)
	_add_box(ag, "RubberSeal_S", Vector3(mate_x - inner_sign * 0.12, 9.45, 24.95), Vector3(0.24, 2.7, 0.28), mat_rubber, false, false)
	_add_box(ag, "WaterstopSill", Vector3(mate_x - inner_sign * 0.26, 8.12, PIVOT_Z), Vector3(0.18, 0.26, 6.2), mat_coping, false, false)

	# 闸门龙门架 + 黄铜启闭机
	_add_box(ag, "GateGantry_N", Vector3(mate_x - inner_sign * 0.45, 11.4, 18.5), Vector3(0.45, 4.0, 0.45), mat_iron, true, false)
	_add_box(ag, "GateGantry_S", Vector3(mate_x - inner_sign * 0.45, 11.4, 25.5), Vector3(0.45, 4.0, 0.45), mat_iron, true, false)
	_add_box(ag, "GateGantry_Top", Vector3(mate_x - inner_sign * 0.45, 13.4, PIVOT_Z), Vector3(0.55, 0.48, 8.0), mat_iron, true, false)
	_add_cylinder(ag, "GateBrassWinch", Vector3(mate_x - inner_sign * 0.45, 13.85, PIVOT_Z), 0.34, 0.50, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# E2 闸门外常驻固定人行拱桥（跨引水槽 Z in [16.5..27.5]，防渡槽旋开时软锁，全可走）
	var bx: float = 1.6 if is_west else 26.4
	# 桥面跨中平段（y=11.15m，跨 Z in [18.5..25.5]）
	_add_box(ag, "Footbridge_Crown", Vector3(bx, 11.0, PIVOT_Z), Vector3(1.8, 0.32, 7.2), mat_tow, true, true)
	# 南北两侧缓坡踏段（坡度 ~22° 下接 Z=15.0 / 29.0 处 E2 岸台，带护栏）
	_add_sloped_ramp_z(ag, "Footbridge_RampN", Vector3(bx, 9.65, 16.2), Vector3(1.8, 0.32, 5.2), -0.42, mat_tow, mat_coping)
	_add_sloped_ramp_z(ag, "Footbridge_RampS", Vector3(bx, 9.65, 27.8), Vector3(1.8, 0.32, 5.2), 0.42, mat_tow, mat_coping)
	_add_box(ag, "Footbridge_RailW", Vector3(bx - 0.85, 11.6, PIVOT_Z), Vector3(0.10, 0.9, 7.2), mat_iron, false, false)
	_add_box(ag, "Footbridge_RailE", Vector3(bx + 0.85, 11.6, PIVOT_Z), Vector3(0.10, 0.9, 7.2), mat_iron, false, false)
	# 南北 E2 桥台落地小平台
	_add_box(ag, "E2_Landing_N", Vector3(cx, 7.8, 14.2), Vector3(w, 0.4, 3.2), mat_tow, true, true)
	_add_box(ag, "E2_Landing_S", Vector3(cx, 7.8, 29.8), Vector3(w, 0.4, 3.2), mat_tow, true, true)


# ==============================================================================
# 5. 三态变体特征（B: SW1 闭闸保水；C: 爆裂胶垫下泻水柱与半浸水码头水渍）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_iron := F20Materials.asphalt_cast_iron()
	var mat_rubber := F20Materials.rubber_seal_gasket()
	var mat_water := F20Materials.canal_water()
	var mat_stain := F20Materials.lime_waterline_stain()

	if variant_mode == 1:
		# B_SwungOpenSW1：东西引水槽断水闸板完全落底封水
		_add_box(g, "SealGateClosed_W", Vector3(3.65, 9.4, PIVOT_Z), Vector3(0.24, 2.8, 6.0), mat_iron, true, false)
		_add_box(g, "SealGateClosed_E", Vector3(24.35, 9.4, PIVOT_Z), Vector3(0.24, 2.8, 6.0), mat_iron, true, false)
	elif variant_mode == 2:
		# C_Jammed45HalfSwing：东西对接胶垫爆裂脱出 + 高压下泻水柱（严格零阴影）+ 半浸水码头水渍
		for sx: float in [4.18, 23.82]:
			var torn := Node3D.new()
			torn.name = "TornGasket_%.0f" % sx
			torn.position = Vector3(sx, 8.6, 20.6)
			torn.rotation = Vector3(0.28, 0.42, -0.35)
			g.add_child(torn)
			_add_box(torn, "RubberFlap", Vector3.ZERO, Vector3(0.24, 1.45, 0.36), mat_rubber, false, false)

			# 从 E2(+8.8m) 倾泻至下运河 y=-2.2m 的双股暴泻水柱（不投阴影）
			var jet1 := _add_cylinder(g, "GushWaterColumnA_%.0f" % sx, Vector3(sx, 3.3, 20.8), 0.36, 11.0, mat_water, Vector3.ZERO)
			jet1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var jet2 := _add_cylinder(g, "GushWaterColumnB_%.0f" % sx, Vector3(sx, 3.3, 23.2), 0.30, 11.0, mat_water, Vector3.ZERO)
			jet2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 半浸水码头与中心岛环道大片湿滑水渍贴片（不投阴影）
		var stains: Array[Dictionary] = [
			{"p": Vector3(5.1, 0.02, 22.0), "s": Vector3(1.8, 0.03, 9.6)},
			{"p": Vector3(22.9, 0.02, 22.0), "s": Vector3(1.8, 0.03, 9.6)},
			{"p": Vector3(PIVOT_X, 0.02, 18.2), "s": Vector3(6.8, 0.03, 1.8)},
			{"p": Vector3(PIVOT_X, 0.02, 25.8), "s": Vector3(6.8, 0.03, 1.8)},
		]
		for i: int in range(stains.size()):
			var d: Dictionary = stains[i]
			var sm := _add_box_mesh(g, "QuaySplashStain_%d" % i, d["p"] as Vector3, d["s"] as Vector3, mat_stain)
			sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 回转齿圈齿块 MultiMeshInstance3D 合批
# ==============================================================================
func _build_slewing_gear_teeth_multimesh(parent: Node3D) -> void:
	var count: int = 64
	var transforms: Array[Transform3D] = []
	for i: int in range(count):
		var ang: float = float(i) * TAU / float(count)
		var tx: float = PIVOT_X + cos(ang) * 3.68
		var tz: float = PIVOT_Z + sin(ang) * 3.68
		transforms.append(Transform3D(Basis(Vector3.UP, -ang), Vector3(tx, 8.10, tz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.20, 0.16, 0.14)
	mm.mesh = bm
	mm.instance_count = count
	for i: int in range(count):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SlewingGearTeeth_MM"
	mmi.multimesh = mm
	mmi.material_override = F20Materials.asphalt_cast_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 7. 砖石岸墙与中心墩实心基座 OccluderInstance3D（仅锚定实心砖石体）
# ==============================================================================
func _build_masonry_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "MasonryOccluders")
	# 东西两岸实心护岸地下体（y in [-3.6..-0.6]，完全位于实心护岸内部）
	_add_occluder_box(g, "Occ_WestBank", Vector3(3.0, -2.1, 22.0), Vector3(5.2, 2.8, 42.8))
	_add_occluder_box(g, "Occ_EastBank", Vector3(25.0, -2.1, 22.0), Vector3(5.2, 2.8, 42.8))
	# 中央回转圆墩实心内核（y in [0.6..7.4]，避开 E-1 干坑检修室与 E2 齿圈）
	_add_occluder_box(g, "Occ_PivotPierCore", Vector3(PIVOT_X, 4.0, PIVOT_Z), Vector3(4.6, 6.6, 4.6))
	# 控制塔实心砖筒核心（y in [8.4..15.0]）
	_add_occluder_box(g, "Occ_ControlTowerCore", Vector3(PIVOT_X, 11.7, PIVOT_Z), Vector3(3.4, 6.4, 3.4))
	# 东西引水槽实心支承墩（Z=17 / Z=27）
	_add_occluder_box(g, "Occ_WestPier_N", Vector3(2.0, 4.0, 17.0), Vector3(3.4, 7.2, 1.4))
	_add_occluder_box(g, "Occ_WestPier_S", Vector3(2.0, 4.0, 27.0), Vector3(3.4, 7.2, 1.4))
	_add_occluder_box(g, "Occ_EastPier_N", Vector3(26.0, 4.0, 17.0), Vector3(3.4, 7.2, 1.4))
	_add_occluder_box(g, "Occ_EastPier_S", Vector3(26.0, 4.0, 27.0), Vector3(3.4, 7.2, 1.4))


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
