@tool
class_name F30SunkenVillageHousesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F30 · 水库沉没村镇屋顶跳岛群（S09-05，Level 7，36×16×40m）
## SA-02：水下干涸石板村街与古井、半淹石桥、三大沉没石屋簇（12m 网格、0.60m 乱石墙、
##        0.50m 屋构、WWR≈16% 老虎窗、顶部平削 1.20m 宽防滑屋脊碰撞盒）与西侧干石堤/重力坝弧形翼墙。
## 统一坐标系：X in [0..36m]，Y in [-8..+8m]（常水位 E0=0m），Z in [0..40m]。
## 约束：全部材质使用 F30Mats，零占位；严禁在 38° 陡瓦面上放置可行走碰撞体；
##       OccluderInstance3D 仅锚定大体积实心石屋内核与西侧干石堤。

const F30Mats = preload("res://levels/liminal_64/batch_04/f30/F30Materials.gd")

const FOOTPRINT_X: float = 36.0
const FOOTPRINT_Z: float = 40.0
const BASE_Y: float = -8.0
const TOP_Y: float = 8.0
const ROOF_PITCH_RAD: float = 0.66322512 # 38.0 deg

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0") var variant_mode: int = 0:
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
	root.name = "F30SunkenVillageRoot"
	_mark_generated(root)
	add_child(root)

	_build_village_street_well_and_bridge(root)
	_build_southwest_farmhouse(root)
	_build_southeast_townhall(root)
	_build_northwest_mill_house(root)
	_build_west_embankment_and_wing_walls(root)
	_build_variant_details(root)
	_build_mooring_rings_multimesh(root)
	_build_solid_house_occluders(root)


# ==============================================================================
# 1. 水下干涸石板村街（Y=-7.6m）、广场古井（X=17, Z=18）与半淹石桥（X=13..21, Z=28..34）
# ==============================================================================
func _build_village_street_well_and_bridge(parent: Node3D) -> void:
	var g := _make_group(parent, "VillageStreetWellAndBridge")
	var mat_street := F30Mats.mossy_cobble_street()
	var mat_wall := F30Mats.wet_rubble_stone_wall()
	var mat_ridge := F30Mats.weathered_limestone_ridge()
	var mat_iron := F30Mats.weathered_iron_hardware()
	var mat_brass := F30Mats.brass_mooring_ring()

	# 谷底水库基底与村镇石板地坪（Y=-7.6m，可走）
	_add_box(g, "ReservoirFloor", Vector3(19.75, -8.0, 20.0), Vector3(32.5, 0.8, 40.0), mat_street, true, true)
	# 宽 6m 村镇主街（X in [14..20], Z in [4..36], Y=-7.6m）及两侧泛白石路缘
	_add_box(g, "MainVillageStreet", Vector3(17.0, -7.56, 20.0), Vector3(6.0, 0.10, 32.0), mat_street, true, true)
	_add_box(g, "StreetCurb_W", Vector3(13.9, -7.50, 20.0), Vector3(0.28, 0.16, 32.0), mat_ridge, false, false)
	_add_box(g, "StreetCurb_E", Vector3(20.1, -7.50, 20.0), Vector3(0.28, 0.16, 32.0), mat_ridge, false, false)

	# 广场石砌古井（X=17.0, Z=18.0, Y=-7.6..-5.6m）
	var well_g := _make_group(g, "TownSquareWell")
	well_g.position = Vector3(17.0, -7.6, 18.0)
	_add_box(well_g, "WellPlazaPad", Vector3(0.0, 0.08, 0.0), Vector3(5.2, 0.16, 5.2), mat_ridge, true, true)
	_add_cylinder_with_col(well_g, "WellStoneDrum", Vector3(0.0, 0.85, 0.0), 1.05, 1.70, mat_wall, false)
	_add_cylinder(well_g, "WellCopingRim", Vector3(0.0, 1.78, 0.0), 1.16, 0.22, mat_ridge, Vector3.ZERO)
	# 井口锻铁支架与黄铜滑轮
	_add_box(well_g, "WellFrameL", Vector3(-0.92, 2.55, 0.0), Vector3(0.14, 1.6, 0.14), mat_iron, false, false)
	_add_box(well_g, "WellFrameR", Vector3(0.92, 2.55, 0.0), Vector3(0.14, 1.6, 0.14), mat_iron, false, false)
	_add_box(well_g, "WellCrossbar", Vector3(0.0, 3.30, 0.0), Vector3(2.05, 0.14, 0.14), mat_iron, false, false)
	_add_cylinder(well_g, "WellBrassPulley", Vector3(0.0, 3.12, 0.0), 0.20, 0.12, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# 半淹石桥（X in [13..21], Z in [28..34]，拱背顶 Y=-0.2m 可走，连通西南农舍与东南市政厅）
	var br_g := _make_group(g, "SemiSubmergedStoneBridge")
	# 东西石桥墩（Y=-7.6..-0.6m）
	_add_box(br_g, "BridgePier_W", Vector3(13.7, -4.1, 31.0), Vector3(1.4, 7.0, 6.0), mat_wall, true, false)
	_add_box(br_g, "BridgePier_E", Vector3(20.3, -4.1, 31.0), Vector3(1.4, 7.0, 6.0), mat_wall, true, false)
	# 拱券跨体（6 段石拱跨 X in [14.4..19.6]，顶面平接 Y=-0.2m）
	for s: int in range(6):
		var a0: float = 0.25 + (PI - 0.50) * float(s) / 6.0
		var a1: float = 0.25 + (PI - 0.50) * float(s + 1) / 6.0
		var am: float = (a0 + a1) * 0.5
		var vx: float = 17.0 - cos(am) * 2.7
		var vy: float = -2.8 + sin(am) * 2.2
		var seg_n := Node3D.new()
		seg_n.name = "BridgeArchSeg_%d" % s
		seg_n.position = Vector3(vx, vy, 31.0)
		seg_n.rotation = Vector3(0.0, 0.0, PI * 0.5 - am)
		br_g.add_child(seg_n)
		_add_box(seg_n, "Voussoir", Vector3.ZERO, Vector3(1.25, 0.55, 5.8), mat_wall, false, false)

	# 拱背顶 Y=-0.2m 可走桥面（宽 8m × 深 6m，防滑石板 + 两侧泛白矮栏）
	_add_box(br_g, "BridgeCrownDeck", Vector3(17.0, -0.50, 31.0), Vector3(8.2, 0.60, 6.0), mat_street, true, true)
	_add_box(br_g, "BridgeParapet_N", Vector3(17.0, 0.08, 28.22), Vector3(8.2, 0.56, 0.44), mat_ridge, true, false)
	_add_box(br_g, "BridgeParapet_S", Vector3(17.0, 0.08, 33.78), Vector3(8.2, 0.56, 0.44), mat_ridge, true, false)


# ==============================================================================
# 2. 石屋簇 A：西南低矮农舍（X in [4..12], Z in [26..34]）
#    低平顶 Y=+0.5m + 坡屋顶脊道 Y=+4.0m（1.20m 平削防滑脊道）+ 0.5m 湿黑水线 + 老虎窗
# ==============================================================================
func _build_southwest_farmhouse(parent: Node3D) -> void:
	var g := _make_group(parent, "SW_LowFarmhouse")
	var mat_wall := F30Mats.wet_rubble_stone_wall()
	var mat_ridge := F30Mats.weathered_limestone_ridge()
	var mat_iron := F30Mats.weathered_iron_hardware()
	var mat_lantern := F30Mats.warm_lantern_glass()

	# 主体 0.60m 乱石墙箱体（X in [4..10], Z in [26..34], Y in [-7.6..+1.5]）
	_add_box(g, "SW_MainBody", Vector3(7.0, -3.05, 30.0), Vector3(6.0, 9.1, 8.0), mat_wall, true, false)
	# 东侧低平顶露台附屋（X in [10..12], Z in [26..34], 顶面 Y=+0.5m 可走）
	_add_box(g, "SW_LowTerraceBase", Vector3(11.0, -3.55, 30.0), Vector3(2.0, 8.1, 8.0), mat_wall, true, true)
	_add_box(g, "SW_LowTerraceCoping", Vector3(11.90, 0.55, 30.0), Vector3(0.24, 0.12, 8.0), mat_ridge, false, false)

	# 0.5m 湿黑水线腰饰（变体 B 抬升至高水位 Y=+3.4m，常态位于 Y=0.0m）
	var stain_y: float = 3.4 if variant_mode == 1 else 0.0
	_add_box(g, "SW_WaterlineBelt", Vector3(7.0, stain_y, 30.0), Vector3(6.14, 0.50, 8.14), mat_iron, false, false)

	# 38° 陡坡屋面（纯视觉不置行走碰撞）+ 顶部平削 1.20m 宽刚体屋脊碰撞盒（Y=+4.0m）
	_build_pitched_roof_with_safe_ridge(g, "SW_Roof", Vector3(7.0, 4.0, 30.0), 6.4, 8.2, 1.5, mat_ridge)

	# 山墙老虎窗（WWR≈16%，东向面街 + 2350K 阁楼风灯零阴影）
	_add_dormer_window(g, "SW_Dormer_E", Vector3(9.35, 2.55, 30.0), Vector3(1.0, 0.0, 0.0), mat_wall, mat_ridge, mat_lantern)


# ==============================================================================
# 3. 石屋簇 B：东南市政厅/仓库（X in [22..32], Z in [24..34]）
#    二层半沉回廊 Y=+4.0m + 高位石灰岩脊瓦屋脊 Y=+8.0m（1.20m 平顶刚体脊道）
# ==============================================================================
func _build_southeast_townhall(parent: Node3D) -> void:
	var g := _make_group(parent, "SE_TownHallWarehouse")
	var mat_wall := F30Mats.wet_rubble_stone_wall()
	var mat_ridge := F30Mats.weathered_limestone_ridge()
	var mat_iron := F30Mats.weathered_iron_hardware()
	var mat_brass := F30Mats.brass_mooring_ring()
	var mat_lantern := F30Mats.warm_lantern_glass()

	# 下层实心乱石主体（X in [22..32], Z in [24..34], Y in [-7.6..+4.0]）
	_add_box(g, "SE_LowerMass", Vector3(27.0, -1.8, 29.0), Vector3(10.0, 11.6, 10.0), mat_wall, true, false)

	# 二层半沉回廊露台（Y=+4.0m，沿西侧 X in [22..24.4] 敞开廊道，可走，配 4 根乱石拱柱）
	_add_box(g, "SE_CloisterDeck_Y4", Vector3(23.2, 3.75, 29.0), Vector3(2.4, 0.50, 10.0), mat_ridge, true, true)
	for cz: float in [24.6, 27.5, 30.5, 33.4]:
		_add_box(g, "SE_CloisterPier_%.1f" % cz, Vector3(22.4, 5.2, cz), Vector3(0.65, 2.8, 0.65), mat_wall, true, false)
	# 上层内退石墙内核（X in [24.4..32.0], Z in [24..34], Y in [4.0..5.2]）
	_add_box(g, "SE_UpperCore", Vector3(28.2, 4.6, 29.0), Vector3(7.6, 1.2, 10.0), mat_wall, true, false)

	# 湿黑水线腰饰 + 洪水纪念黄铜碑
	var stain_y: float = 3.6 if variant_mode == 1 else 0.0
	_add_box(g, "SE_WaterlineBelt", Vector3(27.0, stain_y, 29.0), Vector3(10.14, 0.50, 10.14), mat_iron, false, false)
	_add_box(g, "SE_FloodMemorialPlaque", Vector3(24.36, 4.85, 29.0), Vector3(0.08, 0.72, 1.20), mat_brass, false, false)

	# 38° 高位坡屋面 + 顶部平削 1.20m 宽刚体屋脊碰撞盒（Y=+8.0m）
	_build_pitched_roof_with_safe_ridge(g, "SE_HighRoof", Vector3(27.2, 8.0, 29.0), 9.6, 10.2, 5.0, mat_ridge)

	# 东西对称老虎窗（WWR≈16%）
	_add_dormer_window(g, "SE_Dormer_W1", Vector3(23.5, 6.2, 26.8), Vector3(-1.0, 0.0, 0.0), mat_wall, mat_ridge, mat_lantern)
	_add_dormer_window(g, "SE_Dormer_W2", Vector3(23.5, 6.2, 31.2), Vector3(-1.0, 0.0, 0.0), mat_wall, mat_ridge, mat_lantern)


# ==============================================================================
# 4. 石屋簇 C：西北磨坊民居（X in [4..12], Z in [6..16]）
#    半沉阁楼露台 Y=+4.0m + 残垣山墙挑板跳台对接 E0 + 屋脊 Y=+4.5m
# ==============================================================================
func _build_northwest_mill_house(parent: Node3D) -> void:
	var g := _make_group(parent, "NW_MillResidence")
	var mat_wall := F30Mats.wet_rubble_stone_wall()
	var mat_ridge := F30Mats.weathered_limestone_ridge()
	var mat_timber := F30Mats.aged_timber_bridge()
	var mat_iron := F30Mats.weathered_iron_hardware()
	var mat_lantern := F30Mats.warm_lantern_glass()

	# 主体乱石磨坊墙体（X in [4..9.4], Z in [6..16], Y in [-7.6..+2.2]）
	_add_box(g, "NW_MainMass", Vector3(6.7, -2.7, 11.0), Vector3(5.4, 9.8, 10.0), mat_wall, true, false)

	# 东侧半沉阁楼露台（X in [9.4..12.0], Z in [7.0..15.0], 顶面 Y=+4.0m 可走）
	_add_box(g, "NW_AtticTerraceBase", Vector3(10.7, -1.8, 11.0), Vector3(2.6, 11.6, 8.0), mat_wall, true, true)
	_add_box(g, "NW_AtticCoping", Vector3(11.90, 4.05, 11.0), Vector3(0.24, 0.12, 8.0), mat_ridge, false, false)

	# 残垣山墙挑板跳台对接 E0（南侧山墙 X in [10.4..13.2], Z=15.6, Y=+0.2m 可走跳台）
	_add_box(g, "NW_RuinedGableWall", Vector3(10.7, 2.2, 15.6), Vector3(2.4, 4.4, 0.60), mat_wall, true, false)
	_add_box(g, "NW_CantileverJumpBoard_E0", Vector3(12.2, 0.15, 15.6), Vector3(2.8, 0.24, 1.4), mat_timber, true, true)
	_add_box(g, "NW_JumpBoardLip", Vector3(13.52, 0.29, 15.6), Vector3(0.16, 0.08, 1.4), mat_ridge, false, false)

	# 水线腰饰
	var stain_y: float = 3.5 if variant_mode == 1 else 0.0
	_add_box(g, "NW_WaterlineBelt", Vector3(6.7, stain_y, 11.0), Vector3(5.54, 0.50, 10.14), mat_iron, false, false)

	# 38° 坡屋面 + 顶部平削 1.20m 宽刚体屋脊碰撞盒（Y=+4.5m）
	_build_pitched_roof_with_safe_ridge(g, "NW_MillRoof", Vector3(6.7, 4.5, 11.0), 5.8, 10.2, 2.2, mat_ridge)

	# 东向阁楼老虎窗
	_add_dormer_window(g, "NW_Dormer_E", Vector3(8.8, 3.1, 11.0), Vector3(1.0, 0.0, 0.0), mat_wall, mat_ridge, mat_lantern)


# ==============================================================================
# 5. 西侧常驻干石堤（X in [0..3.5], Z in [0..40], Y=-8..+8m）与南北重力坝弧形护坦翼墙
# ==============================================================================
func _build_west_embankment_and_wing_walls(parent: Node3D) -> void:
	var g := _make_group(parent, "WestEmbankmentAndWingWalls")
	var mat_wall := F30Mats.wet_rubble_stone_wall()
	var mat_ridge := F30Mats.weathered_limestone_ridge()
	var mat_street := F30Mats.mossy_cobble_street()
	var mat_gauge := F30Mats.white_porcelain_water_gauge()

	# 三级阶梯干石陆岸（从 Y=-8 筑至 Y=+8m，全部入 walkable 组）
	# 下阶 E0 (Y=0.0m, X in [2.3..3.5])
	_add_box(g, "Embankment_TierE0", Vector3(2.9, -4.0, 20.0), Vector3(1.2, 8.0, 40.0), mat_wall, true, true)
	_add_box(g, "Embankment_CopingE0", Vector3(3.42, 0.05, 20.0), Vector3(0.20, 0.10, 40.0), mat_ridge, false, false)
	# 中阶 E1 (Y=+4.0m, X in [1.2..2.3])
	_add_box(g, "Embankment_TierE1", Vector3(1.75, -2.0, 20.0), Vector3(1.1, 12.0, 40.0), mat_wall, true, true)
	_add_box(g, "Embankment_CopingE1", Vector3(2.22, 4.05, 20.0), Vector3(0.20, 0.10, 40.0), mat_ridge, false, false)
	# 坝顶 E2 (Y=+8.0m, X in [0.0..1.2])
	_add_box(g, "Embankment_TierE2", Vector3(0.6, 0.0, 20.0), Vector3(1.2, 16.0, 40.0), mat_wall, true, true)
	_add_box(g, "Embankment_CopingE2", Vector3(1.12, 8.05, 20.0), Vector3(0.22, 0.12, 40.0), mat_ridge, false, false)

	# 干石堤内置 22° 登岸石坡（连通 E0 -> E1 -> E2 防软锁）
	var r1 := Node3D.new()
	r1.name = "EmbankmentRamp_E0_E1"
	r1.position = Vector3(2.9, 2.0, 20.0)
	r1.rotation = Vector3(0.38, 0.0, 0.0)
	g.add_child(r1)
	_add_box(r1, "Slope", Vector3(0.0, -0.22, 0.0), Vector3(1.1, 0.44, 10.6), mat_street, true, true)

	# 南北两端重力坝弧形护坦翼墙（锁死 Z=0 与 Z=40 水面切面）
	for end_idx: int in range(2):
		var base_z: float = 0.8 if end_idx == 0 else 39.2
		var dir_z: float = 1.0 if end_idx == 0 else -1.0
		var tag: String = "North" if end_idx == 0 else "South"
		for seg: int in range(4):
			var ang: float = float(seg) * 0.22 * dir_z
			var sx: float = 4.5 + float(seg) * 2.2
			var sz: float = base_z + dir_z * (0.4 + float(seg) * float(seg) * 0.22)
			var wn := Node3D.new()
			wn.name = "CurvedWingWall_%s_%d" % [tag, seg]
			wn.position = Vector3(sx, 0.0, sz)
			wn.rotation = Vector3(0.0, -ang, 0.0)
			g.add_child(wn)
			_add_box(wn, "DamWing", Vector3.ZERO, Vector3(2.5, 16.0, 1.2), mat_wall, true, false)
			_add_box(wn, "DamWingCap", Vector3(0.0, 8.06, 0.0), Vector3(2.55, 0.14, 1.32), mat_ridge, false, false)

	# 干石堤白瓷水位标尺
	_add_box(g, "EmbankmentWaterGauge", Vector3(3.54, 1.6, 20.0), Vector3(0.06, 6.4, 0.42), mat_gauge, false, false)


# ==============================================================================
# 6. 变体差异细节（B: 屋脊警戒标与反光镜；C: 枯水露底村街石砖、井口与干涸桥墩细节）
# ==============================================================================
func _build_variant_details(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantDetails")
	var mat_gauge := F30Mats.white_porcelain_water_gauge()
	var mat_mirror := F30Mats.flood_beacon_mirror()
	var mat_ridge := F30Mats.weathered_limestone_ridge()
	var mat_brass := F30Mats.brass_mooring_ring()

	if variant_mode == 1:
		# B_HighWaterW3TowerBridge：高位屋脊白瓷警戒标与银铜反光镜路标
		var ridge_beacons: Array[Vector3] = [
			Vector3(7.0, 4.45, 26.4),
			Vector3(7.0, 4.45, 33.6),
			Vector3(27.2, 8.45, 24.4),
			Vector3(27.2, 8.45, 33.6),
			Vector3(6.7, 4.95, 15.6),
		]
		for i: int in range(ridge_beacons.size()):
			var bp: Vector3 = ridge_beacons[i]
			_add_box(g, "HighWaterSign_%d" % i, bp, Vector3(0.18, 0.72, 0.48), mat_gauge, false, false)
			_add_box(g, "FloodBeaconMirror_%d" % i, bp + Vector3(0.0, 0.52, 0.0), Vector3(0.28, 0.28, 0.10), mat_mirror, false, false)
	elif variant_mode == 2:
		# C_DrainedVillageStreetW0：枯水露底村街排水石砖、桥墩露底基座与古井露底铜环
		_add_box(g, "DryBridgePlinth_W", Vector3(13.7, -7.2, 31.0), Vector3(2.0, 0.8, 6.6), mat_ridge, true, false)
		_add_box(g, "DryBridgePlinth_E", Vector3(20.3, -7.2, 31.0), Vector3(2.0, 0.8, 6.6), mat_ridge, true, false)
		for sz: float in [8.0, 14.0, 22.0, 26.0]:
			_add_box(g, "DryStreetSteppingSlab_%.0f" % sz, Vector3(17.0, -7.48, sz), Vector3(4.8, 0.12, 1.4), mat_ridge, true, true)
		_add_cylinder(g, "DryWellBrassRing", Vector3(17.0, -6.9, 16.92), 0.14, 0.08, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))


# ==============================================================================
# 7. 黄铜系缆环 MultiMeshInstance3D 合批
# ==============================================================================
func _build_mooring_rings_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for iz: int in range(8):
		var rz: float = 4.0 + float(iz) * 4.5
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(3.56, 0.35, rz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(2.36, 4.35, rz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.14
	cm.height = 0.08
	cm.radial_segments = 10
	mm.mesh = cm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BrassMooringRings_MM"
	mmi.multimesh = mm
	mmi.material_override = F30Mats.brass_mooring_ring()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 8. 大体积实心石屋体块与西干石堤 OccluderInstance3D
# ==============================================================================
func _build_solid_house_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "SolidHouseOccluders")
	_add_occluder_box(g, "Occ_SW_Farmhouse", Vector3(7.0, -3.2, 30.0), Vector3(5.2, 8.2, 7.2))
	_add_occluder_box(g, "Occ_SE_TownHall", Vector3(27.0, -1.8, 29.0), Vector3(9.0, 10.6, 9.0))
	_add_occluder_box(g, "Occ_NW_MillHouse", Vector3(6.7, -2.8, 11.0), Vector3(4.6, 8.8, 9.0))
	_add_occluder_box(g, "Occ_WestEmbankment", Vector3(1.2, -1.0, 20.0), Vector3(2.0, 13.0, 38.4))


# ==============================================================================
# 屋顶与老虎窗构造辅助函数（严禁在 38° 陡瓦面上放置可走碰撞，仅保留顶部 1.20m 平削防滑脊道！）
# ==============================================================================
func _build_pitched_roof_with_safe_ridge(
	parent: Node3D,
	prefix: String,
	ridge_pos: Vector3,
	total_w: float,
	total_d: float,
	eave_y: float,
	mat_ridge: Material
) -> void:
	var mat_slate := F30Mats.rain_slate_roof_tile()
	var mat_wall := F30Mats.wet_rubble_stone_wall()

	# 顶部平削 1.20m 宽防滑屋脊碰撞盒（0.50m 屋构厚，入 walkable 组）
	_add_box(parent, prefix + "_FlatRidgeWalk_1p2m", ridge_pos - Vector3(0.0, 0.25, 0.0), Vector3(1.20, 0.50, total_d), mat_ridge, true, true)

	# 东西两侧 38° 陡坡石板瓦屋面（纯视觉 MeshInstance3D，严禁踩 38° 陡瓦面！）
	var half_span: float = maxf(0.8, (total_w - 1.0) * 0.5)
	var rise: float = maxf(0.5, ridge_pos.y - eave_y)
	var slope_len: float = sqrt(half_span * half_span + rise * rise)
	var pitch: float = atan2(rise, half_span)
	var mid_y: float = (ridge_pos.y + eave_y) * 0.5 - 0.15

	for side_idx: int in range(2):
		var sign_x: float = -1.0 if side_idx == 0 else 1.0
		var stag: String = "W" if side_idx == 0 else "E"
		var snode := Node3D.new()
		snode.name = "%s_SlateSlope_%s" % [prefix, stag]
		snode.position = Vector3(ridge_pos.x + sign_x * (0.55 + half_span * 0.5), mid_y, ridge_pos.z)
		snode.rotation = Vector3(0.0, 0.0, -sign_x * pitch)
		parent.add_child(snode)
		# 纯视觉瓦面（无碰撞）
		_add_box_mesh(snode, "SlateTiles", Vector3.ZERO, Vector3(slope_len, 0.28, total_d), mat_slate)

	# 南北山墙填充封头（防止斜屋面下透空）
	var gable_h: float = maxf(0.4, rise - 0.3)
	for gz_sign: float in [-1.0, 1.0]:
		_add_box(parent, "%s_GableFill_%.0f" % [prefix, gz_sign], Vector3(ridge_pos.x, eave_y + gable_h * 0.5, ridge_pos.z + gz_sign * (total_d * 0.5 - 0.35)), Vector3(total_w * 0.65, gable_h, 0.60), mat_wall, true, false)


func _add_dormer_window(
	parent: Node3D,
	dname: String,
	pos: Vector3,
	facing: Vector3,
	mat_wall: Material,
	mat_ridge: Material,
	mat_lantern: Material
) -> void:
	var dg := _make_group(parent, dname)
	dg.position = pos
	if absf(facing.x) > 0.5:
		dg.rotation.y = PI * 0.5 if facing.x > 0.0 else -PI * 0.5

	_add_box(dg, "DormerBox", Vector3(0.0, 0.0, 0.0), Vector3(1.5, 1.5, 1.3), mat_wall, false, false)
	_add_box(dg, "DormerCap", Vector3(0.0, 0.82, 0.05), Vector3(1.75, 0.20, 1.5), mat_ridge, false, false)
	var pane := _add_box_mesh(dg, "DormerGlowPane", Vector3(0.0, 0.0, 0.68), Vector3(1.05, 1.05, 0.06), mat_lantern)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	cm.radial_segments = 14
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
