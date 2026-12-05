@tool
class_name F35CliffPumpHouseAndUnderseaDriftsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F35 · 海崖嵌壁锡矿与海底矿道（S08-09）
## 康沃尔博塔拉克嵌壁花岗岩泵房与海底双层矿道复合体
## 统一坐标系：X in [0..20m], Y in [-16..+12m]（海面 E0=0m）, Z in [0..40m]

const F35Mats = preload("res://levels/liminal_64/batch_05/f35/F35Materials.gd")

const FOOTPRINT_X: float = 20.0
const FOOTPRINT_Z: float = 40.0
const BASE_Y: float = -16.0
const TOP_Y: float = 12.0

@export_enum("A_CanonicalCliffTinMine", "B_FullPumpDrainP3W0", "C_PumpFailSeaFloodP0W3") var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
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
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F35CliffPumpHouseAndUnderseaDrifts"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_cliff_bedrock_and_seabed(root)
	_build_sea_terrace_and_landing_pier(root)
	_build_cornish_pump_house(root)
	_build_cliff_top_sorting_yard_and_chimney(root)
	_build_pump_shaft_and_stair_links(root)
	_build_undersea_drifts_and_niches(root)
	_build_drift_timber_sets_and_rails_multimesh(root)
	_build_port_frames(root)
	_build_tidal_seawater_and_flooding(root)
	_build_carbide_lamps(root)
	_build_solid_occluders(root)


# ==============================================================================
# 1. 海崖基岩与海底厚岩顶板（>= 4.0m 实心海底岩盖）
# ==============================================================================
func _build_cliff_bedrock_and_seabed(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CliffBedrockAndSeabed"
	parent.add_child(g)

	var mat_rock: Material = F35Mats.dark_hornfels_cliff_rock()
	var mat_ledge: Material = F35Mats.light_gray_crushed_rock_ledge()

	# 1A. 海底实心岩盖：位于海床 Y=-4.5m 与 E-3 矿道顶 Y=-8.8m 之间（实心岩厚 4.30m >= 4.0m）
	# 避开主泵井 (X in [8.0..11.0], Z in [17.5..20.5]) 与东侧矿道联络斜井
	_add_box(g, "SeabedRockCapWest", Vector3(0.0, -8.8, 0.0), Vector3(8.0, -4.5, 40.0), mat_rock, true, false)
	_add_box(g, "SeabedRockCapMidNorth", Vector3(8.0, -8.8, 0.0), Vector3(11.0, -4.5, 17.5), mat_rock, true, false)
	_add_box(g, "SeabedRockCapMidSouth", Vector3(8.0, -8.8, 20.5), Vector3(11.0, -4.5, 40.0), mat_rock, true, false)

	# 1B. 东侧海崖下部基岩体 (X in [11.0..20.0], Y in [-8.8..+4.0m])，沿泵房与矿井分段留空
	_add_box(g, "EastCliffBaseNorth", Vector3(11.0, -8.8, 0.0), Vector3(20.0, 4.0, 17.5), mat_rock, true, false)
	_add_box(g, "EastCliffBaseMidEast", Vector3(13.5, -8.8, 17.5), Vector3(20.0, 4.0, 32.0), mat_rock, true, false)
	_add_box(g, "EastCliffBaseSouth", Vector3(11.0, -8.8, 32.0), Vector3(20.0, 4.0, 40.0), mat_rock, true, false)
	# 泵井东侧联络斜梯上覆岩体
	_add_box(g, "EastCliffShaftUpperCap", Vector3(11.0, -3.5, 17.5), Vector3(13.5, 4.0, 22.0), mat_rock, true, false)

	# 1C. 东侧悬崖中上部岩阶（泵房北侧 Z=0..8 与南侧 Z=30..40 支撑 E3 崖顶平台）
	_add_box(g, "EastCliffUpperNorthCore", Vector3(11.0, 4.0, 0.0), Vector3(20.0, 11.6, 8.0), mat_rock, true, false)
	_add_box(g, "EastCliffUpperSouthCore", Vector3(13.5, 4.0, 30.0), Vector3(20.0, 11.6, 40.0), mat_rock, true, false)

	# 1D. 海崖阶梯岩壁突岩与侵蚀岩台（非平滑方盒，营造康沃尔角岩层理）
	var outcrop_specs: Array = [
		[Vector3(9.4, -4.5, 1.5), Vector3(11.2, 2.2, 7.2)],
		[Vector3(9.8, -4.5, 8.5), Vector3(11.2, 3.6, 15.8)],
		[Vector3(9.6, -4.5, 22.0), Vector3(11.2, 3.2, 28.5)],
		[Vector3(9.2, -4.5, 31.5), Vector3(11.2, 1.8, 37.5)],
		[Vector3(0.0, -4.8, 0.0), Vector3(8.5, -4.3, 14.5)],
		[Vector3(0.0, -4.8, 22.0), Vector3(8.5, -4.3, 39.5)],
	]
	for idx: int in range(outcrop_specs.size()):
		var spec: Array = outcrop_specs[idx]
		_add_box(g, "CliffOutcrop_%d" % idx, spec[0], spec[1], mat_rock, true, false)

	# 1E. 西侧 E-1 (-4.0m) 潮汐暗渠导流堤墙（为 F35_W_Em1 留净口 Z=16..20, Y=-4.0..-0.8）
	_add_box(g, "WestCulvertPierNorth", Vector3(0.0, -4.5, 14.2), Vector3(8.0, -0.4, 16.0), mat_rock, true, false)
	_add_box(g, "WestCulvertPierSouth", Vector3(0.0, -4.5, 20.0), Vector3(8.0, -0.4, 21.8), mat_rock, true, false)
	_add_box(g, "WestCulvertLintel", Vector3(0.0, -0.8, 14.2), Vector3(8.0, -0.1, 21.8), mat_ledge, true, false)
	# E-1 (-4.0m) 暗渠可通行石砌底板（通向主泵井下方联络台）
	_add_box(g, "WestCulvertFloorWalk", Vector3(0.0, -4.5, 16.0), Vector3(8.5, -4.0, 20.0), mat_ledge, true, true)


# ==============================================================================
# 2. E0 (0m) 临海防浪岩台与平硐海上登岸石码头（通向 F35_S_E0）
# ==============================================================================
func _build_sea_terrace_and_landing_pier(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "SeaTerraceAndLandingPier"
	parent.add_child(g)

	var mat_ledge: Material = F35Mats.light_gray_crushed_rock_ledge()
	var mat_coping: Material = F35Mats.salt_bleached_granite_coping()
	var mat_verdigris: Material = F35Mats.verdigris_waterline_stone()
	var mat_iron: Material = F35Mats.cast_iron_pump_bob_and_rails()

	# 2A. 东崖脚防浪岩台 (X in [7.6..11.2], Z in [6.0..28.5], Y=0.0m)
	_add_box(g, "WaveBreakTerraceCore", Vector3(7.6, -4.5, 6.0), Vector3(11.2, -0.35, 28.5), mat_ledge, true, false)
	_add_box(g, "WaveBreakWaterlineBand", Vector3(7.5, -0.35, 6.0), Vector3(11.2, 0.0, 28.5), mat_verdigris, true, true)
	_add_box(g, "WaveBreakSaltCoping", Vector3(7.5, 0.0, 6.0), Vector3(8.15, 0.22, 28.5), mat_coping, true, true)

	# 2B. 南端平硐登岸石码头 (X in [5.5..12.5], Z in [28.5..40.0], Y=0.0m)，直抵 F35_S_E0
	_add_box(g, "LandingPierFoundation", Vector3(5.5, -4.5, 28.5), Vector3(12.5, -0.35, 40.0), mat_ledge, true, false)
	_add_box(g, "LandingPierDeck", Vector3(5.5, -0.35, 28.5), Vector3(12.5, 0.0, 40.0), mat_verdigris, true, true)
	_add_box(g, "LandingPierWestCoping", Vector3(5.45, 0.0, 28.5), Vector3(6.15, 0.24, 40.0), mat_coping, true, true)
	_add_box(g, "LandingPierEastCurb", Vector3(11.85, 0.0, 28.5), Vector3(12.5, 0.24, 40.0), mat_coping, true, true)

	# 2C. 登岸码头铸铁系船柱与防浪铁栏
	var bollard_z: Array = [30.0, 34.0, 38.0]
	for idx: int in range(bollard_z.size()):
		var bz: float = bollard_z[idx]
		_add_cylinder(g, "MooringBollard_%d" % idx, Vector3(5.82, 0.56, bz), 0.16, 0.64, mat_iron, true, false)
		_add_cylinder(g, "MooringCap_%d" % idx, Vector3(5.82, 0.88, bz), 0.22, 0.08, mat_iron, false, false)

	# 2D. 海面平硐防浪短墙（码头北侧挡浪护胸墙）
	_add_box(g, "PierBreakwaterWall", Vector3(5.5, 0.0, 28.2), Vector3(7.6, 1.35, 29.0), mat_ledge, true, false)
	_add_box(g, "PierBreakwaterCap", Vector3(5.45, 1.35, 28.15), Vector3(7.65, 1.55, 29.05), mat_coping, true, false)


# ==============================================================================
# 3. 康沃尔博塔拉克 1.00m 花岗岩干砌嵌壁泵房（E1..E2 净高 7.20m，深凹防浪拱窗 WWR=8%）
# ==============================================================================
func _build_cornish_pump_house(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CornishGranitePumpHouse"
	parent.add_child(g)

	var mat_wall: Material = F35Mats.light_gray_crushed_rock_ledge()
	var mat_coping: Material = F35Mats.salt_bleached_granite_coping()
	var mat_iron: Material = F35Mats.cast_iron_pump_bob_and_rails()
	var mat_timber: Material = F35Mats.tar_black_mine_timber()
	var mat_brass: Material = F35Mats.brass_pump_valve_and_porcelain_depth()

	# 3A. E1 (+4.0m) 泵房主地板（厚度 0.40m -> 地面顶 Y=+4.40m，天棚底 Y=+11.60m -> 净高 7.20m！）
	# 注意为西侧外部主泵井 (X in [8.0..10.0]) 保持净空，泵房占 X in [10.0..20.0], Z in [8.0..30.0]
	_add_box(g, "PumpHouseFloorSlab", Vector3(10.0, 4.0, 8.0), Vector3(20.0, 4.4, 30.0), mat_wall, true, true)
	# E1 门口踏步衔接 F35_E_E1 (Y=4.0 -> 4.4)
	_add_box(g, "PumpHouseEastEntryStep", Vector3(18.6, 4.0, 11.0), Vector3(20.0, 4.2, 15.0), mat_coping, true, true)

	# 3B. 北端与南端 1.00m 实心花岗岩干砌山墙 (Z=8..9 与 Z=29..30)
	_add_box(g, "PumpHouseNorthWall", Vector3(10.0, 4.4, 8.0), Vector3(20.0, 11.6, 9.0), mat_wall, true, false)
	_add_box(g, "PumpHouseSouthWallWest", Vector3(10.0, 4.4, 29.0), Vector3(11.4, 11.6, 30.0), mat_wall, true, false)
	# 南墙留门洞 (X in [11.4..13.2], Y in [4.4..7.2]) 通向崖侧下行石阶至 E0 码头
	_add_box(g, "PumpHouseSouthWallDoorLintel", Vector3(11.4, 7.2, 29.0), Vector3(13.2, 11.6, 30.0), mat_wall, true, false)
	_add_box(g, "PumpHouseSouthWallEast", Vector3(13.2, 4.4, 29.0), Vector3(20.0, 11.6, 30.0), mat_wall, true, false)

	# 3C. 西侧 1.00m 临海承重泵梁墙 (X in [10.0..11.0], Z in [9.0..29.0]) + 3 扇深凹防浪拱窗 (WWR=8%)
	# 窗洞中心 Z = 12.5, 19.0, 25.5；每窗宽 1.8m (半宽 0.9m), 窗台 Y=6.2m, 窗顶 Y=8.8m (高 2.6m)
	# 墙面总面积 20m * 7.2m = 144 m^2; 3 扇窗总面积 ≈ 3 * 1.8 * 2.15 ≈ 11.6 m^2 (WWR ≈ 8.0%)
	_add_box(g, "WestWallLowerApron", Vector3(10.0, 4.4, 9.0), Vector3(11.0, 6.2, 29.0), mat_wall, true, false)
	_add_box(g, "WestWallUpperSpandrel", Vector3(10.0, 8.8, 9.0), Vector3(11.0, 11.6, 29.0), mat_wall, true, false)
	# 窗间实墙墩
	var west_piers: Array = [
		[9.0, 11.6],
		[13.4, 18.1],
		[19.9, 24.6],
		[26.4, 29.0],
	]
	for idx: int in range(west_piers.size()):
		var span: Array = west_piers[idx]
		_add_box(g, "WestWallPier_%d" % idx, Vector3(10.0, 6.2, span[0]), Vector3(11.0, 8.8, span[1]), mat_wall, true, false)

	# 深凹防浪拱窗花岗岩拱券、斜坡防浪窗台与铸铁窗棂
	var win_centers: Array = [12.5, 19.0, 25.5]
	for idx: int in range(win_centers.size()):
		var wz: float = win_centers[idx]
		_add_box(g, "StormWinSill_%d" % idx, Vector3(9.92, 6.02, wz - 0.98), Vector3(11.08, 6.22, wz + 0.98), mat_coping, true, false)
		# 半圆阶梯石拱券头（深凹 1.00m）
		_add_box(g, "StormWinArchLeft_%d" % idx, Vector3(9.95, 8.35, wz - 0.92), Vector3(11.05, 8.82, wz - 0.42), mat_coping, true, false)
		_add_box(g, "StormWinArchRight_%d" % idx, Vector3(9.95, 8.35, wz + 0.42), Vector3(11.05, 8.82, wz + 0.92), mat_coping, true, false)
		_add_box(g, "StormWinKeystone_%d" % idx, Vector3(9.92, 8.58, wz - 0.44), Vector3(11.08, 8.95, wz + 0.44), mat_coping, true, false)
		# 防浪铸铁竖棂与横棂（细杆禁投阴影）
		_add_box(g, "StormWinMullionV_%d" % idx, Vector3(10.46, 6.22, wz - 0.04), Vector3(10.54, 8.60, wz + 0.04), mat_iron, false, false, false)
		_add_box(g, "StormWinMullionH1_%d" % idx, Vector3(10.46, 7.10, wz - 0.90), Vector3(10.54, 7.18, wz + 0.90), mat_iron, false, false, false)
		_add_box(g, "StormWinMullionH2_%d" % idx, Vector3(10.46, 7.95, wz - 0.90), Vector3(10.54, 8.03, wz + 0.90), mat_iron, false, false, false)

	# 3D. 东侧 1.00m 花岗岩内壁 (X in [19.0..20.0], Z in [9.0..29.0])，严格预留 F35_E_E1 与 F35_E_E2
	# F35_E_E1: Z in [11.0..15.0], Y in [4.0..7.4]
	# F35_E_E2: Z in [23.0..27.0], Y in [8.0..11.4]
	_add_box(g, "EastWallSegN", Vector3(19.0, 4.4, 9.0), Vector3(20.0, 11.6, 11.0), mat_wall, true, false)
	_add_box(g, "EastWallAboveE1", Vector3(19.0, 7.4, 11.0), Vector3(20.0, 11.6, 15.0), mat_wall, true, false)
	_add_box(g, "EastWallSegMid", Vector3(19.0, 4.4, 15.0), Vector3(20.0, 11.6, 23.0), mat_wall, true, false)
	_add_box(g, "EastWallBelowE2", Vector3(19.0, 4.4, 23.0), Vector3(20.0, 8.0, 27.0), mat_wall, true, false)
	_add_box(g, "EastWallAboveE2", Vector3(19.0, 11.4, 23.0), Vector3(20.0, 11.6, 27.0), mat_wall, true, false)
	_add_box(g, "EastWallSegS", Vector3(19.0, 4.4, 27.0), Vector3(20.0, 11.6, 29.0), mat_wall, true, false)

	# 3E. 泵房内部 E2 (+8.0m) 铸铁与焦油木夹层巡检栈道（衔接 F35_E_E2）
	_add_box(g, "E2MezzanineEastDeck", Vector3(16.2, 7.75, 9.0), Vector3(19.0, 8.0, 29.0), mat_timber, true, true)
	_add_box(g, "E2MezzanineNorthBridge", Vector3(11.0, 7.75, 9.0), Vector3(16.2, 8.0, 11.4), mat_timber, true, true)
	_add_box(g, "E2MezzanineRailEast", Vector3(16.15, 8.0, 11.4), Vector3(16.25, 9.05, 29.0), mat_iron, true, false, false)
	# 夹层铸铁斜撑牛腿
	for z_idx: int in range(5):
		var cz: float = 11.0 + float(z_idx) * 4.2
		_add_box(g, "MezzanineBeam_%d" % z_idx, Vector3(16.2, 7.45, cz - 0.14), Vector3(19.0, 7.75, cz + 0.14), mat_iron, true, false)

	# 室内阶梯：从 E1 (+4.4m) 沿东墙北侧登至 E2 (+8.0m) 夹层
	var stair_steps: int = 12
	for s: int in range(stair_steps):
		var sy: float = 4.4 + float(s + 1) * (3.6 / float(stair_steps))
		var sz0: float = 21.6 - float(s) * 0.45
		_add_box(g, "PumpRoomStair_%d" % s, Vector3(16.3, sy - 0.16, sz0 - 0.45), Vector3(18.0, sy, sz0), mat_timber, true, true)

	# 3F. 康沃尔巨型铸铁平衡摇臂泵梁（架设在西墙承重梁墩上，悬伸至外侧主泵井中心 X=9.2, Z=19.0）
	_add_box(g, "BobWallButtress", Vector3(9.8, 4.4, 17.6), Vector3(11.6, 8.9, 20.4), mat_coping, true, false)
	# 泵梁铸铁主枢轴与巨型摇臂
	_add_cylinder(g, "PumpBobPivotPin", Vector3(10.7, 9.35, 19.0), 0.34, 1.8, mat_iron, true, false)
	_add_box(g, "PumpBobMainBeam", Vector3(8.5, 9.0, 18.62), Vector3(15.2, 9.72, 19.38), mat_iron, true, false)
	_add_box(g, "PumpBobCounterweight", Vector3(14.0, 8.5, 18.4), Vector3(15.4, 9.9, 19.6), mat_iron, true, false)
	# 高压蒸汽缸与黄铜排汽总阀组（室内主泵台）
	_add_cylinder(g, "CornishSteamCylinder", Vector3(13.8, 6.4, 19.0), 0.92, 4.0, mat_iron, true, false)
	_add_cylinder(g, "CornishBrassValveHead", Vector3(13.8, 8.55, 19.0), 0.52, 0.35, mat_brass, true, false)
	_add_box(g, "SteamValveManifold", Vector3(12.2, 5.2, 16.8), Vector3(13.4, 6.4, 17.6), mat_brass, true, false)


# ==============================================================================
# 4. E3 (+12.0m) 崖顶分选场、花岗岩烟囱基座与 F35_UP_E3 端口
# ==============================================================================
func _build_cliff_top_sorting_yard_and_chimney(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CliffTopSortingYardAndChimney"
	parent.add_child(g)

	var mat_wall: Material = F35Mats.light_gray_crushed_rock_ledge()
	var mat_coping: Material = F35Mats.salt_bleached_granite_coping()
	var mat_timber: Material = F35Mats.tar_black_mine_timber()
	var mat_iron: Material = F35Mats.cast_iron_pump_bob_and_rails()

	# 4A. E3 (+12.0m) 泵房屋顶兼崖顶分选石坪（为 F35_UP_E3 留净口 X in [11.5..15.5], Z in [10.0..16.0]）
	_add_box(g, "E3YardNorth", Vector3(10.0, 11.6, 0.0), Vector3(20.0, 12.0, 10.0), mat_wall, true, true)
	_add_box(g, "E3YardMidWest", Vector3(10.0, 11.6, 10.0), Vector3(11.5, 12.0, 16.0), mat_wall, true, true)
	_add_box(g, "E3YardMidEast", Vector3(15.5, 11.6, 10.0), Vector3(20.0, 12.0, 16.0), mat_wall, true, true)
	_add_box(g, "E3YardSouth", Vector3(10.0, 11.6, 16.0), Vector3(20.0, 12.0, 40.0), mat_wall, true, true)

	# 4B. 临海崖顶防风石矮墙 (X=10.0..10.55) 严格限制在 Y<=12.0 之内？此处护墙顶 12.0m，石坪凹 0.35m 或齐平
	# 为严格遵守外包络 Y in [-16..+12m]，将崖顶护胸墙顶锚定于 Y=12.0m，分选场主坪置于 Y=11.10m (内凹防风坪)
	# 并保留 E3 端口标高 Y=12.0m 的石砌边沿压顶
	_add_box(g, "E3WestParapet", Vector3(10.0, 11.6, 0.0), Vector3(10.65, 12.0, 40.0), mat_coping, true, false)

	# 4C. 康沃尔高耸花岗岩烟囱基座（从崖肩 Y=+4.0m 贯穿至 E3 崖顶 Y=+12.0m，位于北端 X in [15.2..18.8], Z in [2.2..5.8]）
	_add_box(g, "ChimneyBaseLower", Vector3(15.2, 4.0, 2.2), Vector3(18.8, 8.2, 5.8), mat_wall, true, false)
	_add_box(g, "ChimneyBaseUpper", Vector3(15.5, 8.2, 2.5), Vector3(18.5, 11.7, 5.5), mat_wall, true, false)
	_add_box(g, "ChimneyCrownCoping", Vector3(15.4, 11.7, 2.4), Vector3(18.6, 12.0, 5.6), mat_coping, true, false)

	# 4D. 崖顶锡矿选矿石槽与手选木架（南段 Z in [20.0..34.0]）
	var bin_z: Array = [21.5, 26.5, 31.5]
	for idx: int in range(bin_z.size()):
		var bz: float = bin_z[idx]
		_add_box(g, "OreSortingBinWallN_%d" % idx, Vector3(12.2, 11.6, bz - 1.4), Vector3(17.8, 11.98, bz - 1.15), mat_coping, true, false)
		_add_box(g, "OreSortingBinWallS_%d" % idx, Vector3(12.2, 11.6, bz + 1.15), Vector3(17.8, 11.98, bz + 1.4), mat_coping, true, false)
		_add_box(g, "OreSortingTimberGrid_%d" % idx, Vector3(12.4, 11.88, bz - 1.1), Vector3(17.6, 11.98, bz + 1.1), mat_timber, true, true)
	# 选矿溜槽铸铁闸门
	_add_box(g, "SortingChuteGate", Vector3(11.0, 11.6, 25.0), Vector3(12.2, 11.98, 28.0), mat_iron, true, false)


# ==============================================================================
# 5. 主排水泵井、竖向排水总管与多标高联络梯道
# ==============================================================================
func _build_pump_shaft_and_stair_links(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "PumpShaftAndStairLinks"
	parent.add_child(g)

	var mat_iron: Material = F35Mats.cast_iron_pump_bob_and_rails()
	var mat_timber: Material = F35Mats.tar_black_mine_timber()
	var mat_ledge: Material = F35Mats.light_gray_crushed_rock_ledge()
	var mat_brass: Material = F35Mats.brass_pump_valve_and_porcelain_depth()

	# 5A. 主排水立管（铸铁直径 0.52m，自摇臂端 X=9.0, Z=19.0 垂直贯通至 E-4 集水井底 Y=-16.0m）
	_add_cylinder(g, "MainPumpRiserPipe", Vector3(9.0, -3.5, 19.0), 0.26, 25.0, mat_iron, true, false)
	# 伴行蒸汽回水管
	_add_cylinder(g, "AuxDrainPipe", Vector3(9.65, -3.5, 19.65), 0.14, 25.0, mat_iron, false, false, false)

	# 5B. 主泵井各级停歇木台与瓷质水深牌 (E-4=-16, E-3=-12, E-2=-8, E-1=-4, E0=0, E1=+4)
	var landings_y: Array = [-12.0, -8.0, -4.0, 0.0, 4.0]
	for idx: int in range(landings_y.size()):
		var ly: float = landings_y[idx]
		_add_box(g, "ShaftTimberLanding_%d" % idx, Vector3(9.4, ly - 0.18, 17.6), Vector3(11.0, ly, 18.8), mat_timber, true, true)
		_add_box(g, "ShaftDepthPlaque_%d" % idx, Vector3(10.92, ly + 1.15, 18.0), Vector3(11.0, ly + 1.55, 18.7), mat_brass, false, false)

	# 5C. 泵井内焦油木矿工梯架（连接 E-4..E1）
	_add_box(g, "ShaftLadderRailL", Vector3(10.65, -16.0, 17.72), Vector3(10.77, 4.4, 17.84), mat_timber, true, false, false)
	_add_box(g, "ShaftLadderRailR", Vector3(10.65, -16.0, 18.42), Vector3(10.77, 4.4, 18.54), mat_timber, true, false, false)

	# 5D. 南崖侧露天石阶：连接 E1 (+4.4m) 泵房南门与 E0 (0.0m) 登岸码头 (X in [11.2..13.4], Z in [30.0..38.0])
	var ext_steps: int = 16
	for s: int in range(ext_steps):
		var sy: float = 4.4 - float(s + 1) * (4.4 / float(ext_steps))
		var sz0: float = 30.0 + float(s) * 0.5
		_add_box(g, "CliffExteriorStair_%d" % s, Vector3(11.2, sy - 0.28, sz0), Vector3(13.4, sy, sz0 + 0.52), mat_ledge, true, true)

	# 5E. 海底 E-3 (-12m) 至 E-4 (-16m) 矿工联络斜梯道 (X in [11.0..13.4], Z in [22.0..31.6])
	var mine_steps: int = 16
	for s: int in range(mine_steps):
		var sy: float = -12.0 - float(s + 1) * (4.0 / float(mine_steps))
		var sz0: float = 22.0 + float(s) * 0.6
		_add_box(g, "UnderseaDriftStair_%d" % s, Vector3(11.0, sy - 0.25, sz0), Vector3(13.4, sy, sz0 + 0.62), mat_timber, true, true)


# ==============================================================================
# 6. 海底双层平硐矿道（E-3=-12m & E-4=-16m，净断面 3.0x3.2m，每 18m 设 1.2m 深避车硐室）
# ==============================================================================
func _build_undersea_drifts_and_niches(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "UnderseaDriftsAndNiches"
	parent.add_child(g)

	var mat_rock: Material = F35Mats.dark_hornfels_cliff_rock()
	var mat_ledge: Material = F35Mats.light_gray_crushed_rock_ledge()
	var mat_timber: Material = F35Mats.tar_black_mine_timber()
	var mat_brass: Material = F35Mats.brass_pump_valve_and_porcelain_depth()

	# 两层矿道底标高：E-3 = -12.0m (顶 -8.8m), E-4 = -16.0m (顶 -12.8m)
	# 主平硐中心 X=5.0m，净宽 X in [3.5..6.5] (3.00m)，Z in [2.0..38.0]
	# 西侧避车/错车硐室每 18m 一处：Z=10.0m (Z in [8.8..11.2]) 与 Z=28.0m (Z in [26.8..29.2])，向西凹进 1.2m (X in [2.3..3.5])
	var tier_floors: Array = [-12.0, -16.0]
	for t_idx: int in range(tier_floors.size()):
		var fy: float = tier_floors[t_idx]
		var cy: float = fy + 3.2
		var tag: String = "E3" if t_idx == 0 else "E4"

		# 矿道碎石道床底板（可通行）
		_add_box(g, "DriftFloor_%s" % tag, Vector3(2.3, fy - 0.4, 2.0), Vector3(11.0, fy, 38.0), mat_ledge, true, true)
		# 两层间 0.80m 实心岩层隔板（位于 E-4 顶 -12.8m 至 E-3 底 -12.0m，避开主泵井 X in [8..11], Z in [17.5..20.5] 与斜梯）
		if t_idx == 1:
			_add_box(g, "InterTierRockFloorWest", Vector3(0.0, -12.8, 0.0), Vector3(8.0, -12.0, 40.0), mat_rock, true, false)
			_add_box(g, "InterTierRockFloorMidN", Vector3(8.0, -12.8, 0.0), Vector3(11.0, -12.0, 17.5), mat_rock, true, false)
			_add_box(g, "InterTierRockFloorMidS", Vector3(8.0, -12.8, 20.5), Vector3(11.0, -12.0, 40.0), mat_rock, true, false)

		# 北端与南端实心采矿掌子面封头岩体
		_add_box(g, "DriftNorthHeading_%s" % tag, Vector3(0.0, fy, 0.0), Vector3(20.0, cy, 2.0), mat_rock, true, false)
		_add_box(g, "DriftSouthHeading_%s" % tag, Vector3(0.0, fy, 38.0), Vector3(20.0, cy, 40.0), mat_rock, true, false)

		# 西侧深部围岩背墙 (X in [0.0..2.3])
		_add_box(g, "DriftWestOuterRock_%s" % tag, Vector3(0.0, fy, 2.0), Vector3(2.3, cy, 38.0), mat_rock, true, false)
		# 西侧矿道岩壁 (X in [2.3..3.5])，在 Z=8.8..11.2 与 Z=26.8..29.2 留出 1.2m 深避车硐室！
		_add_box(g, "DriftWestWallSeg0_%s" % tag, Vector3(2.3, fy, 2.0), Vector3(3.5, cy, 8.8), mat_rock, true, false)
		_add_box(g, "DriftWestWallSeg1_%s" % tag, Vector3(2.3, fy, 11.2), Vector3(3.5, cy, 26.8), mat_rock, true, false)
		_add_box(g, "DriftWestWallSeg2_%s" % tag, Vector3(2.3, fy, 29.2), Vector3(3.5, cy, 38.0), mat_rock, true, false)

		# 两个 1.2m 深避车硐室的顶部岩眉、石凳、焦油木门框与瓷质标深牌
		var niche_z: Array = [10.0, 28.0]
		for n_idx: int in range(niche_z.size()):
			var nz: float = niche_z[n_idx]
			_add_box(g, "NicheLintel_%s_%d" % [tag, n_idx], Vector3(2.3, fy + 2.6, nz - 1.2), Vector3(3.5, cy, nz + 1.2), mat_rock, true, false)
			_add_box(g, "NicheTimberHeader_%s_%d" % [tag, n_idx], Vector3(3.22, fy + 2.42, nz - 1.22), Vector3(3.52, fy + 2.64, nz + 1.22), mat_timber, true, false)
			_add_box(g, "NicheRefugeBench_%s_%d" % [tag, n_idx], Vector3(2.32, fy, nz - 0.95), Vector3(2.85, fy + 0.48, nz + 0.95), mat_ledge, true, true)
			_add_box(g, "NicheDepthPlaque_%s_%d" % [tag, n_idx], Vector3(2.31, fy + 1.55, nz - 0.32), Vector3(2.37, fy + 1.92, nz + 0.32), mat_brass, false, false)

		# 东侧矿道岩壁 (X in [6.5..20.0])，在 Z=17.5..20.5 留出通向主泵井的横巷，并在 Z=22.0..32.0 留出斜梯道腔
		_add_box(g, "DriftEastWallNorth_%s" % tag, Vector3(6.5, fy, 2.0), Vector3(20.0, cy, 17.5), mat_rock, true, false)
		_add_box(g, "DriftEastWallMid_%s" % tag, Vector3(6.5, fy, 20.5), Vector3(11.0, cy, 38.0), mat_rock, true, false)
		_add_box(g, "DriftEastWallFarEast_%s" % tag, Vector3(13.4, fy, 17.5), Vector3(20.0, cy, 38.0), mat_rock, true, false)
		_add_box(g, "DriftEastWallSouthBlock_%s" % tag, Vector3(11.0, fy, 32.0), Vector3(13.4, cy, 38.0), mat_rock, true, false)

		# 横巷支护顶梁（主平硐 X=6.5 到泵井 X=11.0）
		_add_box(g, "CrosscutBeamA_%s" % tag, Vector3(6.5, cy - 0.28, 17.55), Vector3(11.0, cy, 17.85), mat_timber, true, false)
		_add_box(g, "CrosscutBeamB_%s" % tag, Vector3(6.5, cy - 0.28, 20.15), Vector3(11.0, cy, 20.45), mat_timber, true, false)


# ==============================================================================
# 7. 每 4.0m 重型焦油矿木棚架（18 组）与海底矿车铸铁轨道（MultiMeshInstance3D 批处理）
# ==============================================================================
func _build_drift_timber_sets_and_rails_multimesh(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "DriftTimberSetsAndRails"
	parent.add_child(g)

	var mat_timber: Material = F35Mats.tar_black_mine_timber()
	var mat_iron: Material = F35Mats.cast_iron_pump_bob_and_rails()

	var tier_floors: Array = [-12.0, -16.0]
	var station_z: Array = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]

	# 7A. 重型焦油矿木立柱 (每组 2 根 × 9 站 × 2 层 = 36 根)
	var post_xforms: Array[Transform3D] = []
	var cap_xforms: Array[Transform3D] = []
	var brace_xforms: Array[Transform3D] = []

	for fy_raw in tier_floors:
		var fy: float = float(fy_raw)
		for sz_raw in station_z:
			var sz: float = float(sz_raw)
			# 左右立柱（净宽内侧 X=3.64 与 X=6.36，底 fy 至顶 fy+2.92）
			post_xforms.append(Transform3D(Basis.IDENTITY, Vector3(3.64, fy + 1.46, sz)))
			post_xforms.append(Transform3D(Basis.IDENTITY, Vector3(6.36, fy + 1.46, sz)))
			# 顶部重型顶梁 (横跨 X=3.5..6.5，顶紧贴 fy+3.20)
			cap_xforms.append(Transform3D(Basis.IDENTITY, Vector3(5.0, fy + 3.04, sz)))
			# 左右 45° 斜撑角木
			var b_left := Basis(Vector3(0.0, 0.0, 1.0), -0.785398)
			var b_right := Basis(Vector3(0.0, 0.0, 1.0), 0.785398)
			brace_xforms.append(Transform3D(b_left, Vector3(3.98, fy + 2.66, sz)))
			brace_xforms.append(Transform3D(b_right, Vector3(6.02, fy + 2.66, sz)))

	_add_multimesh_box(g, "TimberPortalPostsMM", Vector3(0.28, 2.92, 0.28), post_xforms, mat_timber, true)
	_add_multimesh_box(g, "TimberPortalCapsMM", Vector3(3.04, 0.32, 0.30), cap_xforms, mat_timber, true)
	_add_multimesh_box(g, "TimberPortalBracesMM", Vector3(0.20, 0.88, 0.22), brace_xforms, mat_timber, true)

	# 7B. 矿道双轨铸铁轨道与枕木（细轨禁投阴影）
	var sleeper_xforms: Array[Transform3D] = []
	var rail_xforms: Array[Transform3D] = []
	for fy_raw in tier_floors:
		var fy: float = float(fy_raw)
		rail_xforms.append(Transform3D(Basis.IDENTITY, Vector3(4.45, fy + 0.08, 20.0)))
		rail_xforms.append(Transform3D(Basis.IDENTITY, Vector3(5.55, fy + 0.08, 20.0)))
		for s: int in range(36):
			var tz: float = 2.5 + float(s) * 1.0
			sleeper_xforms.append(Transform3D(Basis.IDENTITY, Vector3(5.0, fy + 0.03, tz)))

	_add_multimesh_box(g, "DriftRailSleepersMM", Vector3(1.55, 0.06, 0.16), sleeper_xforms, mat_timber, false)
	_add_multimesh_box(g, "DriftIronRailsMM", Vector3(0.08, 0.10, 35.6), rail_xforms, mat_iron, false)


# ==============================================================================
# 8. 全部 5 个拼接端口石砌门框与标牌（绝不封堵净口）
#    F35_E_E2, F35_E_E1, F35_W_Em1, F35_S_E0, F35_UP_E3
# ==============================================================================
func _build_port_frames(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "ReservedPortFrames"
	parent.add_child(g)

	var mat_coping: Material = F35Mats.salt_bleached_granite_coping()
	var mat_timber: Material = F35Mats.tar_black_mine_timber()

	# F35_E_E1: X=20, Z in [11..15], Y in [4.0..7.4]
	_add_box(g, "PortFrame_F35_E_E1_Top", Vector3(18.92, 7.36, 10.8), Vector3(20.0, 7.64, 15.2), mat_coping, true, false)
	# F35_E_E2: X=20, Z in [23..27], Y in [8.0..11.4]
	_add_box(g, "PortFrame_F35_E_E2_Top", Vector3(18.92, 11.34, 22.8), Vector3(20.0, 11.62, 27.2), mat_coping, true, false)
	# F35_W_Em1: X=0, Z in [16..20], Y in [-4.0..-0.8]
	_add_box(g, "PortFrame_F35_W_Em1_Arch", Vector3(0.0, -0.82, 15.8), Vector3(0.55, -0.45, 20.2), mat_coping, true, false)
	# F35_S_E0: Z=40, X in [6..12], Y in [0.0..3.6]（南码头入口两侧石墩）
	_add_box(g, "PortPillar_F35_S_E0_W", Vector3(5.5, 0.0, 39.2), Vector3(6.1, 2.2, 40.0), mat_coping, true, false)
	_add_box(g, "PortPillar_F35_S_E0_E", Vector3(11.9, 0.0, 39.2), Vector3(12.5, 2.2, 40.0), mat_coping, true, false)
	# F35_UP_E3: Y=12.0, X in [11.5..15.5], Z in [10.0..16.0]（崖顶井口四边焦油木护框）
	_add_box(g, "PortCurb_F35_UP_E3_N", Vector3(11.4, 11.78, 9.75), Vector3(15.6, 12.0, 10.0), mat_timber, true, false)
	_add_box(g, "PortCurb_F35_UP_E3_S", Vector3(11.4, 11.78, 16.0), Vector3(15.6, 12.0, 16.25), mat_timber, true, false)
	_add_box(g, "PortCurb_F35_UP_E3_W", Vector3(11.25, 11.78, 10.0), Vector3(11.5, 12.0, 16.0), mat_timber, true, false)
	_add_box(g, "PortCurb_F35_UP_E3_E", Vector3(15.5, 11.78, 10.0), Vector3(15.75, 12.0, 16.0), mat_timber, true, false)


# ==============================================================================
# 9. 大西洋潮汐海水与三变体水位演替（全部 Alpha 水面严格禁用阴影）
# ==============================================================================
func _build_tidal_seawater_and_flooding(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "AtlanticTidalSeawater"
	parent.add_child(g)

	var mat_water: Material = F35Mats.atlantic_tidal_seawater()
	var mat_timber: Material = F35Mats.tar_black_mine_timber()

	var sea_y: float = 0.0
	if variant_mode == 1:
		sea_y = -0.60
	elif variant_mode == 2:
		sea_y = 0.75

	# 西侧大西洋海面（避开南登岸码头与东防浪台，覆盖 X in [0..10.2], Z in [0..40]）
	_add_water_plane(g, "AtlanticSeaSurfaceMain", Vector3(0.0, sea_y, 0.0), Vector3(7.6, sea_y, 28.5), mat_water)
	_add_water_plane(g, "AtlanticSeaSurfaceSouth", Vector3(0.0, sea_y, 28.5), Vector3(5.5, sea_y, 40.0), mat_water)
	_add_water_plane(g, "AtlanticSeaSurfaceNorth", Vector3(7.6, sea_y, 0.0), Vector3(10.8, sea_y, 6.0), mat_water)

	if variant_mode == 0:
		# A 典范态：E-4 矿道底部 0.22m 浅积水（集水沟运行）
		_add_water_plane(g, "E4CanonicalBilgeWater", Vector3(2.3, -15.78, 2.0), Vector3(11.0, -15.78, 38.0), mat_water)
	elif variant_mode == 1:
		# B 全泵抽干 P3/W0：矿道彻底抽干，E-4 铺设干燥焦油木跳板栈道
		_add_box(g, "E4DryDuckboardWalk", Vector3(4.1, -16.0, 3.0), Vector3(5.9, -15.88, 37.0), mat_timber, true, true)
	elif variant_mode == 2:
		# C 泵机停摆海水倒灌 P0/W3：E-4 全淹 (-13.1m)，E-3 齐腰深倒灌 (-11.1m)，加设应急漂浮木跳板
		_add_water_plane(g, "E4FloodedSeaWater", Vector3(2.3, -13.10, 2.0), Vector3(11.0, -13.10, 38.0), mat_water)
		_add_water_plane(g, "E3FloodedSeaWater", Vector3(2.3, -11.10, 2.0), Vector3(11.0, -11.10, 38.0), mat_water)
		_add_box(g, "E3EmergencyCatwalkPlank", Vector3(4.3, -10.92, 3.0), Vector3(5.7, -10.78, 37.0), mat_timber, true, true)


# ==============================================================================
# 10. 2350K 暖橙乙炔矿灯（Alpha 玻璃罩严格禁投阴影）
# ==============================================================================
func _build_carbide_lamps(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "WarmCarbideLamps"
	parent.add_child(g)

	var mat_lamp: Material = F35Mats.warm_carbide_lamp_glass()
	var mat_brass: Material = F35Mats.brass_pump_valve_and_porcelain_depth()

	var lamp_positions: Array = [
		# 泵房内壁
		Vector3(11.18, 6.8, 15.0),
		Vector3(11.18, 6.8, 23.0),
		Vector3(18.82, 9.8, 18.0),
		# E0 登岸码头
		Vector3(7.4, 2.1, 29.2),
		# E-3 避车硐室与泵井口
		Vector3(2.55, -9.8, 10.0),
		Vector3(2.55, -9.8, 28.0),
		Vector3(7.4, -9.5, 19.0),
		# E-4 避车硐室与泵井口
		Vector3(2.55, -13.8, 10.0),
		Vector3(2.55, -13.8, 28.0),
		Vector3(7.4, -13.5, 19.0),
	]
	for idx: int in range(lamp_positions.size()):
		var pos: Vector3 = lamp_positions[idx]
		_add_cylinder(g, "CarbideLampCap_%d" % idx, pos + Vector3(0.0, 0.16, 0.0), 0.11, 0.08, mat_brass, false, false, false)
		_add_cylinder(g, "CarbideLampGlass_%d" % idx, pos, 0.09, 0.24, mat_lamp, false, false, false)


# ==============================================================================
# 11. OccluderInstance3D（严格仅锚定实心花岗岩基岩与实心干砌泵房承重墙核）
# ==============================================================================
func _build_solid_occluders(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "SolidGraniteOccluders"
	parent.add_child(g)

	# 1. 海底 4.3m 实心岩盖内核（绝不侵入矿道与水面）
	_add_box_occluder(g, "Occ_SeabedRockCapWest", Vector3(0.2, -8.6, 0.2), Vector3(7.8, -4.7, 39.8))
	# 2. 东侧下部实心海崖基岩核
	_add_box_occluder(g, "Occ_EastCliffNorth", Vector3(11.3, -8.5, 0.3), Vector3(19.7, 3.8, 17.2))
	_add_box_occluder(g, "Occ_EastCliffMid", Vector3(13.8, -8.5, 17.8), Vector3(19.7, 3.8, 31.7))
	_add_box_occluder(g, "Occ_EastCliffSouth", Vector3(11.3, -8.5, 32.3), Vector3(19.7, 3.8, 39.7))
	# 3. 东侧上部实心岩崖核（北端与南端）
	_add_box_occluder(g, "Occ_EastCliffUpperNorth", Vector3(11.3, 4.2, 0.3), Vector3(19.7, 11.4, 7.8))
	_add_box_occluder(g, "Occ_EastCliffUpperSouth", Vector3(13.8, 4.2, 30.2), Vector3(19.7, 11.4, 39.7))
	# 4. 泵房实心北山墙与实心东墙中段（远离端口与拱窗）
	_add_box_occluder(g, "Occ_PumpHouseNorthWall", Vector3(10.2, 4.6, 8.15), Vector3(19.8, 11.4, 8.85))
	_add_box_occluder(g, "Occ_PumpHouseEastMidWall", Vector3(19.15, 4.6, 15.2), Vector3(19.85, 11.4, 22.8))


# ==============================================================================
# 几何构建辅助方法
# ==============================================================================
func _add_box(
	parent: Node3D,
	node_name: String,
	p_min: Vector3,
	p_max: Vector3,
	mat: Material,
	with_collision: bool = true,
	walkable: bool = false,
	cast_shadows: bool = true
) -> MeshInstance3D:
	var size: Vector3 = p_max - p_min
	if size.x <= 0.001 or size.y <= 0.001 or size.z <= 0.001:
		return null
	var center: Vector3 = (p_min + p_max) * 0.5

	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if with_collision:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Body"
		if walkable:
			sb.add_to_group(&"walkable")
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)

	return mi


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	radius: float,
	height: float,
	mat: Material,
	with_collision: bool = true,
	walkable: bool = false,
	cast_shadows: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = center
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if with_collision:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Body"
		if walkable:
			sb.add_to_group(&"walkable")
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)

	return mi


func _add_water_plane(
	parent: Node3D,
	node_name: String,
	p_min: Vector3,
	p_max: Vector3,
	mat: Material
) -> MeshInstance3D:
	var sx: float = absf(p_max.x - p_min.x)
	var sz: float = absf(p_max.z - p_min.z)
	if sx <= 0.001 or sz <= 0.001:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = Vector2(sx, sz)
	pm.subdivide_width = 8
	pm.subdivide_depth = 12
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3((p_min.x + p_max.x) * 0.5, p_min.y, (p_min.z + p_max.z) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_multimesh_box(
	parent: Node3D,
	node_name: String,
	box_size: Vector3,
	transforms: Array[Transform3D],
	mat: Material,
	cast_shadows: bool = true
) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = box_size
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	mmi.multimesh = mm
	mmi.material_override = mat
	if not cast_shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


func _add_box_occluder(parent: Node3D, node_name: String, p_min: Vector3, p_max: Vector3) -> OccluderInstance3D:
	var size: Vector3 = p_max - p_min
	var occ := OccluderInstance3D.new()
	occ.name = node_name
	var box_occ := BoxOccluder3D.new()
	box_occ.size = size
	occ.occluder = box_occ
	occ.position = (p_min + p_max) * 0.5
	parent.add_child(occ)
	return occ
