@tool
class_name F30ChurchBellTowerAndDamSpillwayComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F30 · 水库沉没村镇屋顶跳岛群 (S09-05, Level 7) — SA-03 东北沉没教堂钟楼与北侧大坝溢洪道顶桥
## 统一坐标系：X in [0..36m], Y in [-8..+14.5m], Z in [0..40m]
## 建筑规范：
##   - 东北角沉没教堂钟楼 8×8m (X in [26..34], Z in [4..12])，0.80m 厚乱石壁，Y=-8m 拔升至顶；
##   - 北侧大坝溢洪道顶桥 (X in [0..36], Z in [0..3.5], Y=+12.0m) 与钟楼 E3(+12m) 无缝连通，
##     中央留空 AP_Chasm 泄洪拱口，绝不封死 F30_N_E0 端口；
##   - 所有可走面带真实碰撞入 &"walkable" 组，水体与发光玻璃关闭投射阴影。

const F30Mats = preload("res://levels/liminal_64/batch_04/f30/F30Materials.gd")

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_water: StandardMaterial3D
var _mat_rubble: StandardMaterial3D
var _mat_slate: StandardMaterial3D
var _mat_limestone: StandardMaterial3D
var _mat_timber: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_gauge: StandardMaterial3D
var _mat_cobble: StandardMaterial3D
var _mat_lantern: StandardMaterial3D
var _mat_mirror: StandardMaterial3D
var _mat_iron: StandardMaterial3D


func plan_kind() -> String:
	return "f30_church_bell_tower_and_dam_spillway"


func shape_key() -> Array:
	return ["f30_church_dam_spillway", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(36.0, 0.0),
		Vector2(36.0, 14.0),
		Vector2(24.0, 14.0),
		Vector2(24.0, 3.8),
		Vector2(0.0, 3.8),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F30ChurchBellTowerAndDamSpillway"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_northeast_church_bell_tower(root)
	_build_north_dam_spillway_top_bridge(root)
	_build_variant_overlays(root)


func _init_materials() -> void:
	_mat_water = F30Mats.dark_cyan_reservoir_water()
	_mat_rubble = F30Mats.wet_rubble_stone_wall()
	_mat_slate = F30Mats.rain_slate_roof_tile()
	_mat_limestone = F30Mats.weathered_limestone_ridge()
	_mat_timber = F30Mats.aged_timber_bridge()
	_mat_brass = F30Mats.brass_mooring_ring()
	_mat_gauge = F30Mats.white_porcelain_water_gauge()
	_mat_cobble = F30Mats.mossy_cobble_street()
	_mat_lantern = F30Mats.warm_lantern_glass()
	_mat_mirror = F30Mats.flood_beacon_mirror()
	_mat_iron = F30Mats.weathered_iron_hardware()


# ==============================================================================
# 1. 东北角沉没教堂钟楼 (8×8m: X in [26..34], Z in [4..12], 0.80m 厚乱石壁, Y=-8..+14.5m+)
# ==============================================================================
func _build_northeast_church_bell_tower(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "NortheastChurchBellTower"
	parent.add_child(g)

	var is_high_water_b: bool = (variant_mode == 1)
	var is_drained_c: bool = (variant_mode == 2)

	var cx: float = 30.0
	var cz: float = 8.0
	var wall_t: float = 0.80 # 严格 0.80m 厚乱石壁

	# --------------------------------------------------------------------------
	# A. 水下礼拜堂基座与下段钟楼乱石墙 (Y = -8.0 .. +8.0m)
	# --------------------------------------------------------------------------
	# 教堂水下底板 (Y = -8.0m) — walkable
	_add_walkable_deck(g, "ChurchBaseFloor",
		Vector3(cx, -8.0, cz), Vector3(8.4, 0.36, 8.4), _mat_cobble, _mat_limestone)

	# 四角厚重石隅柱 (从 Y = -8.0 贯通至 E2 = +8.0m，宽 2.20m，厚 0.80m，四面中间留出 3.6m 宽半淹拱窗与底座拱门)
	var corner_xs: Array[float] = [27.1, 32.9]
	var corner_zs: Array[float] = [5.1, 10.9]
	for px: float in corner_xs:
		for pz: float in corner_zs:
			_add_box(g, "TowerCornerMass_%.1f_%.1f" % [px, pz],
				Vector3(px, 0.0, pz), Vector3(2.20, 16.0, 2.20), _mat_rubble, true, false)
			# 风化石灰岩转角隅石装饰 (每隔 3.0m)
			for qy: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
				_add_box(g, "CornerQuoin_%.1f_%.1f_%.0f" % [px, pz, qy],
					Vector3(px, qy, pz), Vector3(2.28, 0.42, 2.28), _mat_limestone, false, false)

	# 东西南北四面窗间墙与半淹拱窗 (Y = -8.0 .. +8.0m)
	# 北墙 (Z = 4.40, 厚 0.80m)：下半段实心挡水，上部 Y = 0..4m 留半淹窄拱窗
	_add_box(g, "TowerNorthLowerWall", Vector3(cx, -4.0, 4.40), Vector3(3.60, 8.0, wall_t), _mat_rubble, true, false)
	_add_box(g, "TowerNorthUpperWall", Vector3(cx, 6.0, 4.40), Vector3(3.60, 4.0, wall_t), _mat_rubble, true, false)
	_add_box(g, "TowerNorthArchSill", Vector3(cx, 0.15, 4.40), Vector3(3.68, 0.30, 0.92), _mat_limestone, false, false)
	_add_box(g, "TowerNorthArchHead", Vector3(cx, 3.85, 4.40), Vector3(3.68, 0.38, 0.92), _mat_limestone, false, false)

	# 南墙 (Z = 11.60, 厚 0.80m)：下段实心 + Y = -1.5..+3.5m 半淹双联拱窗 + 上段过梁
	_add_box(g, "TowerSouthLowerWall", Vector3(cx, -4.75, 11.60), Vector3(3.60, 6.5, wall_t), _mat_rubble, true, false)
	_add_box(g, "TowerSouthUpperWall", Vector3(cx, 5.75, 11.60), Vector3(3.60, 4.5, wall_t), _mat_rubble, true, false)
	_add_box(g, "TowerSouthWindowMullion", Vector3(cx, 1.0, 11.60), Vector3(0.42, 5.0, 0.64), _mat_limestone, true, false)
	_add_box(g, "TowerSouthWindowArch", Vector3(cx, 3.45, 11.60), Vector3(3.68, 0.36, 0.92), _mat_limestone, false, false)

	# 东墙 (X = 33.60, 厚 0.80m)：同南墙半淹拱窗
	_add_box(g, "TowerEastLowerWall", Vector3(33.60, -4.75, cz), Vector3(wall_t, 6.5, 3.60), _mat_rubble, true, false)
	_add_box(g, "TowerEastUpperWall", Vector3(33.60, 5.75, cz), Vector3(wall_t, 4.5, 3.60), _mat_rubble, true, false)
	_add_box(g, "TowerEastWindowMullion", Vector3(33.60, 1.0, cz), Vector3(0.64, 5.0, 0.42), _mat_limestone, true, false)

	# 西墙 (X = 26.40, 厚 0.80m)：底部留出教堂正门拱洞 (Y = -7.8 .. -3.4m)，中部半淹拱窗 (Y = 0.0 .. 4.0m)
	_add_box(g, "TowerWestPortalLintel", Vector3(26.40, -1.7, cz), Vector3(wall_t, 3.4, 3.60), _mat_rubble, true, false)
	_add_box(g, "TowerWestUpperWall", Vector3(26.40, 6.0, cz), Vector3(wall_t, 4.0, 3.60), _mat_rubble, true, false)
	_add_box(g, "TowerWestArchHeader", Vector3(26.40, -3.35, cz), Vector3(0.92, 0.38, 3.68), _mat_limestone, false, false)
	_add_box(g, "TowerWestWindowSill", Vector3(26.40, 0.12, cz), Vector3(0.92, 0.28, 3.68), _mat_limestone, false, false)

	# 水下礼拜堂向西/南延伸的残墙断垣 (Y = -8.0 .. +2.6m)
	_add_box(g, "NaveRuinWallSouthW", Vector3(26.40, -3.2, 14.8), Vector3(wall_t, 9.6, 5.6), _mat_rubble, true, false)
	_add_box(g, "NaveRuinWallSouthE", Vector3(33.60, -4.0, 14.2), Vector3(wall_t, 8.0, 4.4), _mat_rubble, true, false)
	_add_box(g, "NaveRuinWallWestSpur", Vector3(23.8, -3.8, 11.60), Vector3(4.6, 8.4, wall_t), _mat_rubble, true, false)
	# 西外墙白瓷水位尺与黄铜系船环
	_add_box(g, "TowerPorcelainWaterGauge", Vector3(25.96, 2.0, 10.6), Vector3(0.08, 11.6, 0.32), _mat_gauge, false, false)
	for my: float in [0.5, 4.2, 7.6]:
		_add_torus(g, "TowerBrassMooringRing_%.1f" % my,
			Vector3(25.92, my, 5.6), 0.14, 0.22, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))

	# 钟楼内部 E1(+4.0m) 过渡木楼板与内部爬升木梯 (连通 E1 -> E2 -> E3)
	_add_walkable_deck(g, "TowerInteriorFloorE1",
		Vector3(cx, 4.0, cz), Vector3(6.4, 0.24, 6.4), _mat_timber, _mat_limestone)
	_build_timber_stair_flight(g, "TowerStairE1ToE2",
		Vector3(28.2, 4.0, 10.2), Vector3(28.2, 8.0, 5.6), 1.15)
	_build_timber_stair_flight(g, "TowerStairE2ToE3",
		Vector3(31.8, 8.0, 5.8), Vector3(31.8, 12.0, 10.2), 1.15)

	# --------------------------------------------------------------------------
	# B. E2(+8.0m) 钟楼阳台 (南/西侧刻意留 1.5m 坍塌石栏缺口作为 0.5 秒路标)
	# --------------------------------------------------------------------------
	_add_walkable_deck(g, "TowerE2BalconyDeck",
		Vector3(cx, 8.0, cz), Vector3(10.2, 0.30, 10.2), _mat_limestone, _mat_rubble)

	# 北/东侧完整石栏胸墙 (高 1.0m)
	_add_box(g, "E2BalconyParapetN", Vector3(cx, 8.62, 3.05), Vector3(10.2, 0.96, 0.36), _mat_rubble, true, false)
	_add_box(g, "E2BalconyParapetE", Vector3(34.95, 8.62, cz), Vector3(0.36, 0.96, 9.8), _mat_rubble, true, false)

	# 南侧石栏 (Z = 12.95)：在 X in [29.25..30.75] 刻意留出 1.50m 坍塌石栏缺口！
	_add_box(g, "E2BalconyParapetSW", Vector3(27.08, 8.62, 12.95), Vector3(4.35, 0.96, 0.36), _mat_rubble, true, false)
	_add_box(g, "E2BalconyParapetSE", Vector3(32.92, 8.62, 12.95), Vector3(4.35, 0.96, 0.36), _mat_rubble, true, false)
	_add_box(g, "E2SouthGapRubbleLip", Vector3(cx, 8.20, 12.95), Vector3(1.50, 0.14, 0.42), _mat_limestone, false, false)

	# 西侧石栏 (X = 25.05)：在 Z in [7.25..8.75] 刻意留出 1.50m 坍塌石栏缺口！
	_add_box(g, "E2BalconyParapetWN", Vector3(25.05, 8.62, 5.12), Vector3(0.36, 0.96, 4.25), _mat_rubble, true, false)
	_add_box(g, "E2BalconyParapetWS", Vector3(25.05, 8.62, 10.88), Vector3(0.36, 0.96, 4.25), _mat_rubble, true, false)
	_add_box(g, "E2WestGapRubbleLip", Vector3(25.05, 8.20, cz), Vector3(0.42, 0.14, 1.50), _mat_limestone, false, false)

	# 阳台缺口旁暖光提灯路标 (强化 0.5 秒空间视觉锚点)
	_build_warm_lantern(g, "E2SouthGapBeacon", Vector3(29.10, 9.18, 12.95))
	_build_warm_lantern(g, "E2WestGapBeacon", Vector3(25.05, 9.18, 7.10))

	# 钟楼 E2..E3 之间四隅乱石主墩 (Y = 8.0 .. 12.0m, 0.80m 厚壁)
	for px: float in corner_xs:
		for pz: float in corner_zs:
			_add_box(g, "TowerMidPier_%.1f_%.1f" % [px, pz],
				Vector3(px, 10.0, pz), Vector3(2.20, 4.0, 2.20), _mat_rubble, true, false)

	# --------------------------------------------------------------------------
	# C. E3(+12.0m) 教堂钟室 (净高 3.40m，四面拱窗、悬吊黄铜巨钟、洪水纪念铜碑、顶部浮标反光镜支架)
	# --------------------------------------------------------------------------
	# 钟室地面与外环廊 (Y = 12.0m，与北侧大坝溢洪道顶桥齐平无缝连通！) — walkable
	_add_walkable_deck(g, "TowerE3BelfryFloor",
		Vector3(cx, 12.0, cz), Vector3(8.8, 0.30, 8.8), _mat_limestone, _mat_rubble)

	# 四隅钟室石柱 (净高 3.40m: Y = 12.15 .. 15.55m，形成宽敞四面拱窗)
	var belfry_h: float = 3.40
	var belfry_cy: float = 12.15 + belfry_h * 0.5
	for px: float in [26.85, 33.15]:
		for pz: float in [4.85, 11.15]:
			_add_box(g, "BelfryCornerPier_%.2f_%.2f" % [px, pz],
				Vector3(px, belfry_cy, pz), Vector3(1.50, belfry_h, 1.50), _mat_rubble, true, false)

	# 四面拱窗风化石灰岩拱顶楣梁与铁花窗棂 (北面 Z=4.40 留空衔接大坝顶桥，其余三面设低矮石栏窗台)
	_add_box(g, "BelfryArchHeadN", Vector3(cx, 15.35, 4.45), Vector3(5.0, 0.42, wall_t), _mat_limestone, true, false)
	_add_box(g, "BelfryArchHeadS", Vector3(cx, 15.35, 11.55), Vector3(5.0, 0.42, wall_t), _mat_limestone, true, false)
	_add_box(g, "BelfryArchHeadW", Vector3(26.45, 15.35, cz), Vector3(wall_t, 0.42, 5.0), _mat_limestone, true, false)
	_add_box(g, "BelfryArchHeadE", Vector3(33.55, 15.35, cz), Vector3(wall_t, 0.42, 5.0), _mat_limestone, true, false)

	_add_box(g, "BelfrySillS", Vector3(cx, 12.55, 11.55), Vector3(4.8, 0.80, 0.56), _mat_rubble, true, false)
	_add_box(g, "BelfrySillW", Vector3(26.45, 12.55, cz), Vector3(0.56, 0.80, 4.8), _mat_rubble, true, false)
	_add_box(g, "BelfrySillE", Vector3(33.55, 12.55, cz), Vector3(0.56, 0.80, 4.8), _mat_rubble, true, false)

	# 外墙刻蚀洪水纪念铜碑 (brass_mooring_ring)
	_add_box(g, "FloodMemorialPlaqueFrame", Vector3(26.02, 13.35, 10.85), Vector3(0.12, 1.15, 0.88), _mat_limestone, false, false)
	_add_box(g, "FloodMemorialBrassPlaque", Vector3(25.95, 13.35, 10.85), Vector3(0.06, 0.92, 0.66), _mat_brass, false, false)

	# 钟室横跨老木吊梁与悬吊黄铜巨钟 (中心 (30.0, 14.0, 8.0))
	_add_box(g, "BellYokeMainBeam", Vector3(cx, 14.95, cz), Vector3(6.4, 0.38, 0.42), _mat_timber, true, false)
	_build_giant_brass_church_bell(g, "GiantBrassChurchBell", Vector3(cx, 14.35, cz))

	# 钟室石板瓦缓坡顶冠 (rain_slate_roof_tile)
	_add_box(g, "BelfrySlateRoofBase", Vector3(cx, 15.72, cz), Vector3(8.6, 0.34, 8.6), _mat_slate, true, false)
	_add_box(g, "BelfrySlateRoofCrown", Vector3(cx, 16.08, cz), Vector3(5.4, 0.38, 5.4), _mat_slate, false, false)

	# 钟楼顶部浮标反光镜支架 (flood_beacon_mirror，W3 变体 B 展开高角度并点亮高水位信标向 F06/F25 输出 OpticPulse)
	_build_top_beacon_mirror_rig(g, "TowerTopBeaconMirrorRig", Vector3(cx, 16.28, cz), is_high_water_b)

	# --------------------------------------------------------------------------
	# D. 变体 C 专属：完整展现水下教堂底座石阶与西侧大拱门
	# --------------------------------------------------------------------------
	if is_drained_c:
		# 教堂西正门前 5 级苔藓圆石大石阶 (从 Y=-8.0 拾级而上至正门门槛 Y=-7.0m，全入 &"walkable")
		for st_i: int in range(5):
			var sx: float = 24.4 + float(st_i) * 0.42
			var sy: float = -7.85 + float(st_i) * 0.20
			_add_walkable_deck(g, "ChurchSubmergedStep_%d" % st_i,
				Vector3(sx, sy, cz), Vector3(0.46, 0.22, 4.20), _mat_cobble, _mat_limestone)
		# 水下教堂拱门双侧石柱与风化石灰岩尖拱门框
		_add_box(g, "SubmergedPortalPillarN", Vector3(25.88, -5.6, 6.25), Vector3(0.46, 4.5, 0.46), _mat_limestone, true, false)
		_add_box(g, "SubmergedPortalPillarS", Vector3(25.88, -5.6, 9.75), Vector3(0.46, 4.5, 0.46), _mat_limestone, true, false)
		_add_strut(g, "SubmergedPortalArchL", Vector3(25.88, -3.45, 6.25), Vector3(25.88, -2.55, cz), 0.36, _mat_limestone)
		_add_strut(g, "SubmergedPortalArchR", Vector3(25.88, -3.45, 9.75), Vector3(25.88, -2.55, cz), 0.36, _mat_limestone)
		_build_warm_lantern(g, "SubmergedPortalLantern", Vector3(25.75, -4.8, 6.25))


func _build_giant_brass_church_bell(parent: Node3D, bell_name: String, top_pivot: Vector3) -> void:
	var g := Node3D.new()
	g.name = bell_name
	g.position = top_pivot
	parent.add_child(g)

	# 铸铁吊耳与木质钟轭
	_add_box(g, "BellHeadstock", Vector3(0.0, 0.42, 0.0), Vector3(1.60, 0.34, 0.46), _mat_timber, false, false)
	_add_cylinder(g, "BellIronStrap", Vector3(0.0, 0.22, 0.0), 0.26, 0.36, _mat_iron, Vector3.ZERO, false)
	# 多层收分黄铜钟体 (肩部 -> 钟腰 -> 钟裙 -> 钟口唇)
	_add_tapered_cylinder(g, "BellShoulder", Vector3(0.0, -0.10, 0.0), 0.36, 0.56, 0.38, _mat_brass)
	_add_tapered_cylinder(g, "BellWaist", Vector3(0.0, -0.58, 0.0), 0.56, 0.78, 0.62, _mat_brass)
	_add_tapered_cylinder(g, "BellSoundBow", Vector3(0.0, -1.06, 0.0), 0.78, 1.06, 0.38, _mat_brass)
	_add_torus(g, "BellRimLip", Vector3(0.0, -1.24, 0.0), 0.94, 1.08, _mat_brass, Vector3.ZERO)
	# 铸铁钟舌与垂挂拉钟绳
	_add_cylinder(g, "BellClapperRod", Vector3(0.0, -0.78, 0.0), 0.055, 1.25, _mat_iron, Vector3.ZERO, false)
	_add_sphere(g, "BellClapperBall", Vector3(0.0, -1.38, 0.0), 0.16, _mat_iron)


func _build_top_beacon_mirror_rig(parent: Node3D, rig_name: String, base_pos: Vector3, high_water_b: bool) -> void:
	var g := Node3D.new()
	g.name = rig_name
	g.position = base_pos
	parent.add_child(g)

	# 四脚熟铁反光镜底座支架
	for dx: float in [-0.75, 0.75]:
		for dz: float in [-0.75, 0.75]:
			_add_strut(g, "MirrorLeg_%.2f_%.2f" % [dx, dz],
				Vector3(dx, 0.0, dz), Vector3(dx * 0.28, 1.45, dz * 0.28), 0.08, _mat_iron)
	_add_cylinder(g, "MirrorSwivelHub", Vector3(0.0, 1.52, 0.0), 0.22, 0.24, _mat_brass, Vector3.ZERO, false)

	# 反光镜俯仰架：变体 B 展开高角度 (+0.42 rad) 向 F06/F25 发射 OpticPulse 并点亮高水位信标！
	var dish_pivot := Node3D.new()
	dish_pivot.name = "MirrorDishPivot"
	dish_pivot.position = Vector3(0.0, 1.75, 0.0)
	dish_pivot.rotation = Vector3(0.42 if high_water_b else -0.35, -0.45, 0.0)
	g.add_child(dish_pivot)

	_add_cylinder(dish_pivot, "MirrorBacking", Vector3(0.0, 0.0, -0.08), 1.05, 0.12, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0), false)
	_add_torus(dish_pivot, "MirrorBrassRim", Vector3(0.0, 0.0, 0.02), 0.96, 1.08, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cylinder(dish_pivot, "FloodBeaconMirrorFace", Vector3(0.0, 0.0, 0.04), 0.96, 0.05, _mat_mirror, Vector3(PI * 0.5, 0.0, 0.0), false, false)

	# 焦距灯芯与变体 B 高水位信标强光球 + 脉冲光束
	_add_sphere(dish_pivot, "MirrorFocalLamp", Vector3(0.0, 0.0, 0.52), 0.22 if high_water_b else 0.12, _mat_lantern)
	if high_water_b:
		_add_cylinder(dish_pivot, "OpticPulseBeam",
			Vector3(0.0, 0.0, 4.2), 1.35, 7.6, _mat_lantern, Vector3(PI * 0.5, 0.0, 0.0), false, false)


# ==============================================================================
# 2. 北侧大坝溢洪道顶桥 (X in [0..36], Z in [0..3.5], Y = +12.0m，留空 AP_Chasm 泄洪拱口)
# ==============================================================================
func _build_north_dam_spillway_top_bridge(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "NorthDamSpillwayTopBridge"
	parent.add_child(g)

	# 坝顶厚实检修桥面 (X in [0.0..36.0], Z in [0.0..3.5], Y = +12.0m) — walkable
	_add_walkable_deck(g, "DamSpillwayTopRoadway",
		Vector3(18.0, 12.0, 1.75), Vector3(36.0, 0.42, 3.50), _mat_cobble, _mat_limestone)

	# 与东北教堂钟室 E3(+12m) 无缝连通的短接驳廊 (X in [28.4..31.6], Z in [3.5..4.4], Y = +12.0m) — walkable
	_add_walkable_deck(g, "DamToChurchE3Connector",
		Vector3(30.0, 12.0, 3.95), Vector3(3.20, 0.34, 1.00), _mat_limestone, _mat_rubble)

	# 北侧通长石垛胸墙 (Z = 0.22) 与南侧石垛胸墙 (Z = 3.28，在 X in [28.4..31.6] 留出钟室入口)
	_add_box(g, "DamParapetNorth", Vector3(18.0, 12.68, 0.22), Vector3(36.0, 1.02, 0.44), _mat_rubble, true, false)
	_add_box(g, "DamParapetNorthCap", Vector3(18.0, 13.24, 0.22), Vector3(36.0, 0.14, 0.52), _mat_limestone, false, false)

	_add_box(g, "DamParapetSouthW", Vector3(14.2, 12.68, 3.28), Vector3(28.4, 1.02, 0.44), _mat_rubble, true, false)
	_add_box(g, "DamParapetSouthWCap", Vector3(14.2, 13.24, 3.28), Vector3(28.4, 0.14, 0.52), _mat_limestone, false, false)
	_add_box(g, "DamParapetSouthE", Vector3(33.8, 12.68, 3.28), Vector3(4.4, 1.02, 0.44), _mat_rubble, true, false)
	_add_box(g, "DamParapetSouthECap", Vector3(33.8, 13.24, 3.28), Vector3(4.4, 0.14, 0.52), _mat_limestone, false, false)

	# 坝顶石垛每隔 4m 设防风灯墩与铸铁泄洪闸启闭手轮
	for lx: float in [4.0, 12.5, 23.5, 34.5]:
		_add_box(g, "DamMerlonPier_%.1f" % lx, Vector3(lx, 12.85, 3.28), Vector3(0.75, 1.38, 0.62), _mat_limestone, true, false)
		_build_warm_lantern(g, "DamBridgeLantern_%.1f" % lx, Vector3(lx, 13.56, 3.28))

	# --------------------------------------------------------------------------
	# 重力坝底立墩至 Y = -8.0m：
	# 中央 X in [13.5..22.5] 留出 9.0m 宽 AP_Chasm 主泄洪拱口，绝不封死 F30_N_E0 端口！
	# 两侧 X in [6.5..11.5] 与 [24.5..33.5] 亦留副泄洪拱洞。
	# --------------------------------------------------------------------------
	var dam_piers: Array[Vector2] = [
		Vector2(3.25, 6.50),  # 西岸坝肩墩 X in [0.0..6.5]
		Vector2(12.50, 2.00), # 中西溢洪道分水墩 X in [11.5..13.5]
		Vector2(23.50, 2.00), # 中东溢洪道分水墩 X in [22.5..24.5]
		Vector2(34.75, 2.50), # 东岸坝肩墩 X in [33.5..36.0]
	]
	for pi: int in range(dam_piers.size()):
		var dp: Vector2 = dam_piers[pi]
		# 梯形重力坝实体立墩 (Y = -8.0 .. +11.8m)
		_add_box(g, "DamGravityPier_%d" % pi,
			Vector3(dp.x, 1.90, 1.75), Vector3(dp.y, 19.8, 3.40), _mat_rubble, true, false)
		# 下部扩大迎水破冰分水尖 (Y = -8.0 .. +2.0m)
		_add_box(g, "DamPierCutwater_%d" % pi,
			Vector3(dp.x, -3.0, 3.55), Vector3(dp.y * 0.72, 10.0, 0.90), _mat_limestone, true, false)

	# 泄洪拱口上部石灰岩圆拱肩 (保留 AP_Chasm 宽大拱口 Y = -8.0 .. +9.2m 畅通)
	var arch_bays: Array[Vector2] = [
		Vector2(6.5, 11.5),
		Vector2(13.5, 22.5), # 主 AP_Chasm 泄洪拱口
		Vector2(24.5, 33.5),
	]
	for bi: int in range(arch_bays.size()):
		var bay: Vector2 = arch_bays[bi]
		var bx_mid: float = (bay.x + bay.y) * 0.5
		var b_span: float = bay.y - bay.x
		# 拱券顶梁 (Y = +10.2 .. +11.8m)
		_add_box(g, "SpillwayArchCrown_%d" % bi,
			Vector3(bx_mid, 11.0, 1.75), Vector3(b_span, 1.60, 3.30), _mat_rubble, true, false)
		# 两侧斜角拱腋石撑
		_add_strut(g, "SpillwayArchHaunchL_%d" % bi,
			Vector3(bay.x + 0.1, 8.6, 1.75), Vector3(bay.x + b_span * 0.28, 10.5, 1.75), 0.85, _mat_limestone)
		_add_strut(g, "SpillwayArchHaunchR_%d" % bi,
			Vector3(bay.y - 0.1, 8.6, 1.75), Vector3(bay.y - b_span * 0.28, 10.5, 1.75), 0.85, _mat_limestone)
		# 泄洪口顶部铸铁闸门启闭机架与黄铜手轮
		_add_box(g, "SpillwayHoistFrame_%d" % bi,
			Vector3(bx_mid, 12.65, 0.65), Vector3(1.60, 1.05, 0.45), _mat_iron, true, false)
		_add_torus(g, "SpillwayHoistWheel_%d" % bi,
			Vector3(bx_mid, 13.05, 0.92), 0.24, 0.32, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0))


# ==============================================================================
# 3. 变体专属叠加层 (变体 B 溢洪道高水位泄流幕)
# ==============================================================================
func _build_variant_overlays(parent: Node3D) -> void:
	if variant_mode == 1:
		# 变体 B (B_HighWaterW3TowerBridge)：北侧溢洪道拱口倾泻暗青泄洪水幕 (禁阴影、零碰撞)
		var g := Node3D.new()
		g.name = "VariantB_HighWaterSpillwayFlow"
		parent.add_child(g)
		_add_box(g, "SpillwayOverflowCurtainMain",
			Vector3(18.0, 3.5, 3.35), Vector3(8.4, 9.6, 0.35), _mat_water, false, false, false)
		_add_box(g, "SpillwayOverflowCurtainW",
			Vector3(9.0, 3.5, 3.35), Vector3(4.4, 9.6, 0.35), _mat_water, false, false, false)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _build_timber_stair_flight(
	parent: Node3D,
	stair_name: String,
	p_start: Vector3,
	p_end: Vector3,
	width: float
) -> void:
	var g := Node3D.new()
	g.name = stair_name
	parent.add_child(g)

	var diff: Vector3 = p_end - p_start
	var horiz_len: float = Vector2(diff.x, diff.z).length()
	var total_len: float = diff.length()
	if total_len < 0.1:
		return

	var dir_h: Vector3 = Vector3(diff.x, 0.0, diff.z).normalized()
	var side_vec: Vector3 = Vector3(-dir_h.z, 0.0, dir_h.x) * (width * 0.46)
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.12, _mat_timber)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.12, _mat_timber)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_iron)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_iron)

	var steps: int = maxi(4, int(round(absf(diff.y) / 0.25)))
	var tread_depth: float = horiz_len / float(steps) + 0.05
	var yaw: float = atan2(diff.x, diff.z)
	for i: int in range(steps):
		var t: float = (float(i) + 0.5) / float(steps)
		var sp: Vector3 = p_start.lerp(p_end, t)
		var tread := MeshInstance3D.new()
		tread.name = "Tread_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.07, tread_depth)
		tread.mesh = box
		tread.material_override = _mat_timber
		tread.position = sp
		tread.rotation.y = yaw
		g.add_child(tread)

	var ramp_body := StaticBody3D.new()
	ramp_body.name = "StairWalkableClip"
	ramp_body.add_to_group(&"walkable")
	ramp_body.position = (p_start + p_end) * 0.5 - Vector3(0.0, 0.06, 0.0)
	var pitch: float = atan2(diff.y, horiz_len)
	ramp_body.rotation = Vector3(-pitch, yaw, 0.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.14, total_len)
	col.shape = shape
	ramp_body.add_child(col)
	g.add_child(ramp_body)


func _build_warm_lantern(parent: Node3D, lantern_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lantern_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "Post", Vector3(0.0, 0.28, 0.0), 0.05, 0.56, _mat_iron, Vector3.ZERO, false)
	_add_sphere(g, "WarmGlassGlobe", Vector3(0.0, 0.68, 0.0), 0.16, _mat_lantern)
	_add_cylinder(g, "Cap", Vector3(0.0, 0.88, 0.0), 0.18, 0.06, _mat_iron, Vector3.ZERO, false)


func _add_walkable_deck(
	parent: Node3D,
	deck_name: String,
	center: Vector3,
	size: Vector3,
	main_mat: Material,
	edge_mat: Material
) -> void:
	_add_box(parent, deck_name, center, size, main_mat, true, true)
	if size.x >= size.z:
		_add_box(parent, deck_name + "_EdgeN",
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z - size.z * 0.5 + 0.06),
			Vector3(size.x, 0.024, 0.12), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeS",
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z + size.z * 0.5 - 0.06),
			Vector3(size.x, 0.024, 0.12), edge_mat, false, false)
	else:
		_add_box(parent, deck_name + "_EdgeW",
			Vector3(center.x - size.x * 0.5 + 0.06, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.12, 0.024, size.z), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeE",
			Vector3(center.x + size.x * 0.5 - 0.06, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.12, 0.024, size.z), edge_mat, false, false)


func _add_box(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	mat: Material,
	with_collider: bool,
	is_walkable: bool,
	cast_shadows: bool = true
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if with_collider:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.position = center
		if is_walkable:
			body.add_to_group(&"walkable")
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot: Vector3,
	with_collider: bool,
	cast_shadows: bool = true
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 18
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation = rot
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if with_collider:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.position = center
		body.rotation = rot
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)


func _add_tapered_cylinder(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	top_r: float,
	bot_r: float,
	height: float,
	mat: Material
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 20
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)


func _add_sphere(parent: Node3D, node_name: String, center: Vector3, radius: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _add_torus(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	inner_r: float,
	outer_r: float,
	mat: Material,
	rot: Vector3
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 20
	mesh.ring_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation = rot
	parent.add_child(mi)


func _add_strut(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	thickness: float,
	mat: Material
) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.01:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, length)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = (p0 + p1) * 0.5
	var dir: Vector3 = diff / length
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up_ref)
	parent.add_child(mi)
