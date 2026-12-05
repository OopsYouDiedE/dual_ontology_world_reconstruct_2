@tool
class_name F26GalleriesDivingTowerAndArchBridgeComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F26 · 维多利亚公共浴场巨池 (S05-07, Level 37) — SA-03 E1 拱券挑廊与更衣隔间、跨池瓷砖拱桥、高跳台架、E2 暗廊与 E3 检修天桥
## 统一坐标系：X in [0..28m], Y in [-4..+12m], Z in [0..40m]
## 严格规范：
##   - 所有薄隔板均采用 >= 0.50m 实心 BoxShape3D 碰撞防穿模卡死；
##   - 所有跨池桥与检修天桥碰撞宽 >= 1.15m，可走面全部入 &"walkable" 组；
##   - 玻璃、水体与水雾网格全部关闭投射阴影。

const F26Materials = preload("res://levels/liminal_64/batch_04/f26/F26Materials.gd")

@export_enum("A_Canonical", "B_DrainedFloorW0", "C_BacksuckedMistDrop")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_bronze: StandardMaterial3D
var _mat_slate: StandardMaterial3D
var _mat_cream: StandardMaterial3D
var _mat_marble: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_mosaic: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_teak: StandardMaterial3D
var _mat_frosted: StandardMaterial3D
var _mat_globe: StandardMaterial3D


func plan_kind() -> String:
	return "f26_galleries_diving_tower_and_arch_bridge"


func shape_key() -> Array:
	return ["f26_galleries_diving_arch", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.5, 0.5),
		Vector2(27.5, 0.5),
		Vector2(27.5, 39.5),
		Vector2(0.5, 39.5),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F26GalleriesDivingTowerAndArchBridge"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_e1_galleries_and_changing_cubicles(root)
	_build_cross_pool_arch_bridges_and_diving_tower(root)
	_build_e2_dark_cloister_e3_catwalk_and_steam_main(root)
	_build_variant_overlays(root)


func _init_materials() -> void:
	_mat_bronze = F26Materials.dark_bronze_railing()
	_mat_slate = F26Materials.slate_poolside_tile()
	_mat_cream = F26Materials.cream_glazed_tile()
	_mat_marble = F26Materials.carrara_marble_coping()
	_mat_brass = F26Materials.brass_valve_and_depth_plate()
	_mat_mosaic = F26Materials.mosaic_waterline_blue()
	_mat_water = F26Materials.pool_aqua_water()
	_mat_teak = F26Materials.teak_retractable_bridge()
	_mat_frosted = F26Materials.frosted_skylight_glass()
	_mat_globe = F26Materials.cloister_gas_globe_glow()


# ==============================================================================
# 1. E1(+4m) 二层拱券观景挑廊与更衣隔间列 (东西两侧 X in [0.8..6.0] 与 [22.0..27.2])
# ==============================================================================
func _build_e1_galleries_and_changing_cubicles(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E1GalleriesAndCubicles"
	parent.add_child(g)

	# 东西两侧 E1(+4m) 挑廊楼板 (宽 5.2m, Z in [2.0..38.0]) — walkable
	_add_walkable_deck(g, "E1WestGalleryDeck",
		Vector3(3.40, 4.0, 20.0), Vector3(5.20, 0.26, 36.0), _mat_cream, _mat_marble)
	_add_walkable_deck(g, "E1EastGalleryDeck",
		Vector3(24.60, 4.0, 20.0), Vector3(5.20, 0.26, 36.0), _mat_cream, _mat_marble)

	# 蓝马赛克挑廊裙边与立柱拱券列 (每隔 4.0m)
	_add_box(g, "E1WestMosaicFrieze", Vector3(6.02, 3.74, 20.0), Vector3(0.08, 0.28, 36.0), _mat_mosaic, false, false)
	_add_box(g, "E1EastMosaicFrieze", Vector3(21.98, 3.74, 20.0), Vector3(0.08, 0.28, 36.0), _mat_mosaic, false, false)

	var bay_zs: Array[float] = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]
	for bz: float in bay_zs:
		for is_west: bool in [true, false]:
			var tag: String = "W" if is_west else "E"
			var col_x: float = 5.68 if is_west else 22.32
			# 下柱与上柱 (Y = 0 .. 8.0m)
			_add_box(g, "ArcadePier_%s_%.0f" % [tag, bz],
				Vector3(col_x, 4.0, bz), Vector3(0.54, 8.0, 0.54), _mat_cream, true, false)
			_add_box(g, "ArcadeCap_%s_%.0f" % [tag, bz],
				Vector3(col_x, 7.62, bz), Vector3(0.64, 0.24, 0.64), _mat_mosaic, false, false)
			_add_box(g, "ArcadeBase_%s_%.0f" % [tag, bz],
				Vector3(col_x, 4.30, bz), Vector3(0.62, 0.34, 0.62), _mat_marble, false, false)

	# 拱券挑廊顶楣梁 (E1..E2 拱肋)
	_add_box(g, "ArcadeSpandrelW", Vector3(5.68, 7.75, 20.0), Vector3(0.46, 0.50, 34.0), _mat_cream, true, false)
	_add_box(g, "ArcadeSpandrelE", Vector3(22.32, 7.75, 20.0), Vector3(0.46, 0.50, 34.0), _mat_cream, true, false)

	# --------------------------------------------------------------------------
	# 更衣隔间列 (东西外侧 X in [0.8..3.1] 与 [24.9..27.2]，Z = 6, 10, 14, 18, 22, 26, 30, 34)
	# 严格规范：薄隔板视觉精巧，但碰撞箱厚度统一 >= 0.52m 实心碰撞！
	# --------------------------------------------------------------------------
	var div_zs: Array[float] = [6.0, 10.0, 14.0, 18.0, 22.0, 26.0, 30.0, 34.0]
	for dz: float in div_zs:
		for is_west: bool in [true, false]:
			var tag: String = "W" if is_west else "E"
			var cx: float = 1.95 if is_west else 26.05
			var front_x: float = 3.08 if is_west else 24.92
			# 隔间横向薄隔板 (视觉厚 0.16m，实心 BoxShape3D 碰撞厚 0.52m >= 0.5m)
			_add_thin_panel_thick_col(g, "CubiclePartition_%s_%.0f" % [tag, dz],
				Vector3(cx, 5.45, dz), Vector3(2.25, 2.65, 0.16), Vector3(2.25, 2.65, 0.52), _mat_teak)
			# 隔间顶压条与黄铜房号铭牌
			_add_box(g, "CubicleCap_%s_%.0f" % [tag, dz],
				Vector3(cx, 6.82, dz), Vector3(2.30, 0.10, 0.22), _mat_marble, false, false)
			_add_box(g, "CubicleBrassPlate_%s_%.0f" % [tag, dz],
				Vector3(front_x, 6.25, dz + 0.12), Vector3(0.06, 0.20, 0.26), _mat_brass, false, false)

	# 隔间前额通长楣板与柚木换衣长凳
	_add_box(g, "CubicleHeaderW", Vector3(3.05, 6.82, 20.0), Vector3(0.22, 0.34, 28.4), _mat_cream, false, false)
	_add_box(g, "CubicleHeaderE", Vector3(24.95, 6.82, 20.0), Vector3(0.22, 0.34, 28.4), _mat_cream, false, false)
	for bench_z: float in [8.0, 16.0, 24.0, 32.0]:
		_add_box(g, "CubicleBenchW_%.0f" % bench_z, Vector3(1.35, 4.52, bench_z), Vector3(0.55, 0.48, 2.2), _mat_teak, true, false)
		_add_box(g, "CubicleBenchE_%.0f" % bench_z, Vector3(26.65, 4.52, bench_z), Vector3(0.55, 0.48, 2.2), _mat_teak, true, false)

	# --------------------------------------------------------------------------
	# 挑廊临池铁栏 (dark_bronze_railing)：
	# 避开跨池拱桥 Z=12, 28 (各留 1.8m 通口)，并在跃点 Z=20.0 与 Z=32.0 精确留出 1.3m 缺口挂白棉绳！
	# --------------------------------------------------------------------------
	var rail_spans: Array[Vector2] = [
		Vector2(2.2, 11.1),
		Vector2(12.9, 19.35),
		Vector2(20.65, 27.1),
		Vector2(28.9, 31.35),
		Vector2(32.65, 37.8),
	]
	for r_idx: int in range(rail_spans.size()):
		var sp: Vector2 = rail_spans[r_idx]
		_add_bronze_railing(g, "E1WestPoolRail_%d" % r_idx, Vector3(5.92, 4.13, sp.x), Vector3(5.92, 4.13, sp.y), 1.05)
		_add_bronze_railing(g, "E1EastPoolRail_%d" % r_idx, Vector3(22.08, 4.13, sp.x), Vector3(22.08, 4.13, sp.y), 1.05)

	# 1.3m 跃点缺口：黄铜立柱 + 垂挂白棉绳 (无碰撞)
	for leap_z: float in [20.0, 32.0]:
		_build_cotton_rope_leap_gap(g, "WestLeapGap_Z%.0f" % leap_z, Vector3(5.92, 4.13, leap_z), 1.30, true)
		_build_cotton_rope_leap_gap(g, "EastLeapGap_Z%.0f" % leap_z, Vector3(22.08, 4.13, leap_z), 1.30, true)

	# 挑廊暖黄煤气球灯
	for lz: float in [6.0, 14.0, 22.0, 30.0]:
		_build_cloister_globe(g, "E1GlobeW_%.0f" % lz, Vector3(4.2, 7.35, lz))
		_build_cloister_globe(g, "E1GlobeE_%.0f" % lz, Vector3(23.8, 7.35, lz))

	# E0 <-> E1 与 E1 <-> E2 浴场大理石/石板楼梯 (平滑 walkable 斜坡碰撞)
	_build_bath_stair_flight(g, "StairE0ToE1West", Vector3(4.5, 0.0, 9.6), Vector3(4.5, 4.0, 2.6), 1.25)
	_build_bath_stair_flight(g, "StairE0ToE1East", Vector3(23.5, 0.0, 9.6), Vector3(23.5, 4.0, 2.6), 1.25)
	_build_bath_stair_flight(g, "StairE1ToE2West", Vector3(4.4, 4.0, 30.2), Vector3(3.4, 8.0, 37.2), 1.20)
	_build_bath_stair_flight(g, "StairE1ToE2East", Vector3(23.6, 4.0, 30.2), Vector3(24.6, 8.0, 37.2), 1.20)


# ==============================================================================
# 2. 跨池瓷砖拱桥 (Z=12m 与 Z=28m, E1=+4.0m) 与高跳台架 (Z=32m) — 打断主厅长直视距 <=32m
# ==============================================================================
func _build_cross_pool_arch_bridges_and_diving_tower(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CrossPoolArchBridgesAndDivingTower"
	parent.add_child(g)

	# 两座跨池瓷砖拱桥 (Z=12.0m 与 Z=28.0m，跨 X in [6.0..22.0]，碰撞宽 1.70m >= 1.15m)
	for bz: float in [12.0, 28.0]:
		_build_tiled_arch_bridge(g, "CrossPoolArchBridge_Z%.0f" % bz, bz)

	# --------------------------------------------------------------------------
	# 高跳台架 (Z = 32.0m，中心 X = 14.0m) — 带卡拉拉大理石跳沿，打破南端长直视距
	# --------------------------------------------------------------------------
	var td := Node3D.new()
	td.name = "HighDivingTower_Z32"
	g.add_child(td)

	var tx: float = 14.0
	var tz: float = 32.0

	# 底部瓷砖池底柱基 (Y = -3.8 .. +0.2m)
	_add_box(td, "DivingTowerSubBase", Vector3(tx, -1.8, tz), Vector3(3.2, 4.0, 2.6), _mat_slate, true, false)
	_add_box(td, "DivingTowerBaseTrim", Vector3(tx, 0.25, tz), Vector3(3.4, 0.22, 2.8), _mat_mosaic, false, false)

	# 四根维多利亚深青铜立柱与斜撑框架 (Y = 0.2 .. 7.4m)
	for dx: float in [-1.15, 1.15]:
		for dz: float in [-0.95, 0.95]:
			_add_box(td, "TowerCol_%.2f_%.2f" % [dx, dz],
				Vector3(tx + dx, 3.80, tz + dz), Vector3(0.22, 7.20, 0.22), _mat_bronze, true, false)
	_add_strut(td, "TowerXBraceW1", Vector3(tx - 1.15, 0.4, tz - 0.95), Vector3(tx - 1.15, 4.0, tz + 0.95), 0.10, _mat_bronze)
	_add_strut(td, "TowerXBraceW2", Vector3(tx - 1.15, 4.0, tz - 0.95), Vector3(tx - 1.15, 0.4, tz + 0.95), 0.10, _mat_bronze)
	_add_strut(td, "TowerXBraceE1", Vector3(tx + 1.15, 0.4, tz - 0.95), Vector3(tx + 1.15, 4.0, tz + 0.95), 0.10, _mat_bronze)
	_add_strut(td, "TowerXBraceE2", Vector3(tx + 1.15, 4.0, tz - 0.95), Vector3(tx + 1.15, 0.4, tz + 0.95), 0.10, _mat_bronze)

	# 中层跳台 (E1 = +4.0m) 与卡拉拉大理石跳沿 (北探至 Z = 29.8m) — walkable (宽 2.6m)
	_add_walkable_deck(td, "DivingDeckMid_E1",
		Vector3(tx, 4.0, tz), Vector3(2.60, 0.24, 2.30), _mat_cream, _mat_marble)
	_add_walkable_deck(td, "DivingBoardMidMarble",
		Vector3(tx, 4.02, tz - 1.65), Vector3(1.45, 0.18, 1.60), _mat_marble, _mat_brass)

	# 顶层高跳台 (E2 = +7.2m) 与悬挑卡拉拉大理石高跳沿 (北探至 Z = 29.2m) — walkable
	_add_walkable_deck(td, "DivingDeckHigh_E2",
		Vector3(tx, 7.20, tz), Vector3(2.60, 0.26, 2.30), _mat_cream, _mat_marble)
	_add_walkable_deck(td, "DivingBoardHighMarble",
		Vector3(tx, 7.24, tz - 1.90), Vector3(1.45, 0.18, 2.10), _mat_marble, _mat_brass)
	# 顶层跳台三侧青铜护栏 (北侧跳沿完全敞开)
	_add_bronze_railing(td, "DivingHighRailW", Vector3(tx - 1.24, 7.33, tz - 1.05), Vector3(tx - 1.24, 7.33, tz + 1.10), 1.05)
	_add_bronze_railing(td, "DivingHighRailE", Vector3(tx + 1.24, 7.33, tz - 1.05), Vector3(tx + 1.24, 7.33, tz + 1.10), 1.05)
	_add_bronze_railing(td, "DivingHighRailS", Vector3(tx - 1.24, 7.33, tz + 1.10), Vector3(tx + 1.24, 7.33, tz + 1.10), 1.05)

	# 水深黄铜警示铭牌与塔顶灯球
	_add_box(td, "DivingDepthBrassPlate", Vector3(tx, 5.8, tz - 1.10), Vector3(0.95, 0.45, 0.08), _mat_brass, false, false)
	_build_cloister_globe(td, "DivingTowerGlobeW", Vector3(tx - 1.24, 8.45, tz + 1.10))
	_build_cloister_globe(td, "DivingTowerGlobeE", Vector3(tx + 1.24, 8.45, tz + 1.10))

	# 连接 Z=28m 拱桥至高跳台中层 (E1=+4.0m) 的柚木联络短桥 (宽 1.35m >= 1.15m, walkable)
	_add_walkable_deck(td, "BridgeToDivingTowerLink",
		Vector3(tx + 1.55, 4.0, 30.0), Vector3(1.35, 0.20, 2.80), _mat_teak, _mat_marble)
	# 中层 E1(+4.0m) 登顶层 E2(+7.2m) 跳台斜梯 (平滑 walkable)
	_build_bath_stair_flight(td, "DivingTowerClimbStair",
		Vector3(tx, 4.0, tz + 1.25), Vector3(tx, 7.20, tz + 4.45), 1.20)
	_add_walkable_deck(td, "DivingStairTopLanding",
		Vector3(tx, 7.20, tz + 5.15), Vector3(1.60, 0.22, 1.40), _mat_cream, _mat_marble)


func _build_tiled_arch_bridge(parent: Node3D, bridge_name: String, bz: float) -> void:
	var g := Node3D.new()
	g.name = bridge_name
	parent.add_child(g)

	# 桥面主甲板 (E1 = +4.0m, 跨 X in [5.9..22.1], 碰撞宽 1.70m >= 1.15m, &"walkable")
	_add_walkable_deck(g, "BridgeDeck",
		Vector3(14.0, 4.0, bz), Vector3(16.2, 0.28, 1.70), _mat_cream, _mat_marble)

	# 分段仿石瓷砖圆弧拱肋 (9 段阶梯起拱，由两侧 X=6.2/21.8 池墩向上起拱至中央 Y=3.7m，形成醒目池厅中景隔断)
	var arch_segs: int = 9
	for i: int in range(arch_segs):
		var t0: float = float(i) / float(arch_segs)
		var t1: float = float(i + 1) / float(arch_segs)
		var x0: float = lerpf(6.1, 21.9, t0)
		var x1: float = lerpf(6.1, 21.9, t1)
		var y0: float = 1.65 + sin(t0 * PI) * 2.10
		var y1: float = 1.65 + sin(t1 * PI) * 2.10
		_add_strut(g, "ArchRibN_%d" % i, Vector3(x0, y0, bz - 0.72), Vector3(x1, y1, bz - 0.72), 0.34, _mat_cream)
		_add_strut(g, "ArchRibS_%d" % i, Vector3(x0, y0, bz + 0.72), Vector3(x1, y1, bz + 0.72), 0.34, _mat_cream)
		# 拱腹蓝马赛克装饰块
		var xm: float = (x0 + x1) * 0.5
		var ym: float = (y0 + y1) * 0.5
		var spandrel_h: float = maxf(0.20, 3.84 - ym)
		_add_box(g, "ArchSpandrel_%d" % i,
			Vector3(xm, ym + spandrel_h * 0.5, bz), Vector3(1.55, spandrel_h, 1.44), _mat_cream, false, false)

	# 桥侧青铜护栏 (在拱桥正中 X = 14.0 处留出 1.3m 跃水缺口并挂白棉绳)
	_add_bronze_railing(g, "BridgeRailNW", Vector3(6.0, 4.14, bz - 0.80), Vector3(13.35, 4.14, bz - 0.80), 1.02)
	_add_bronze_railing(g, "BridgeRailNE", Vector3(14.65, 4.14, bz - 0.80), Vector3(22.0, 4.14, bz - 0.80), 1.02)
	_add_bronze_railing(g, "BridgeRailSW", Vector3(6.0, 4.14, bz + 0.80), Vector3(13.35, 4.14, bz + 0.80), 1.02)
	_add_bronze_railing(g, "BridgeRailSE", Vector3(14.65, 4.14, bz + 0.80), Vector3(22.0, 4.14, bz + 0.80), 1.02)
	_build_cotton_rope_leap_gap(g, "BridgeCenterLeapN", Vector3(14.0, 4.14, bz - 0.80), 1.30, false)
	_build_cotton_rope_leap_gap(g, "BridgeCenterLeapS", Vector3(14.0, 4.14, bz + 0.80), 1.30, false)


func _build_cotton_rope_leap_gap(
	parent: Node3D,
	gap_name: String,
	center: Vector3,
	gap_width: float,
	along_z: bool
) -> void:
	var g := Node3D.new()
	g.name = gap_name
	parent.add_child(g)

	var half_w: float = gap_width * 0.5
	var p_a: Vector3 = center + (Vector3(0.0, 0.0, -half_w) if along_z else Vector3(-half_w, 0.0, 0.0))
	var p_b: Vector3 = center + (Vector3(0.0, 0.0, half_w) if along_z else Vector3(half_w, 0.0, 0.0))

	_add_cylinder(g, "LeapPostA", p_a + Vector3(0.0, 0.55, 0.0), 0.055, 1.10, _mat_brass, Vector3.ZERO, true)
	_add_cylinder(g, "LeapPostB", p_b + Vector3(0.0, 0.55, 0.0), 0.055, 1.10, _mat_brass, Vector3.ZERO, true)

	# 垂挂白棉绳 (6 段柔和悬链线，无碰撞)
	var segs: int = 6
	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var q0: Vector3 = p_a.lerp(p_b, t0) + Vector3(0.0, 0.88 - sin(t0 * PI) * 0.28, 0.0)
		var q1: Vector3 = p_a.lerp(p_b, t1) + Vector3(0.0, 0.88 - sin(t1 * PI) * 0.28, 0.0)
		_add_strut(g, "WhiteCottonRope_%d" % i, q0, q1, 0.035, _mat_marble)


# ==============================================================================
# 3. E2(+8m) 错位连拱暗廊、E3(+11m) 拱顶下弦检修天桥 + 明敷包箍蒸汽主管直通 F29
# ==============================================================================
func _build_e2_dark_cloister_e3_catwalk_and_steam_main(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E2CloisterE3CatwalkAndSteamMain"
	parent.add_child(g)

	# E2(+8m) 东西错位连拱暗廊 (X in [1.0..5.2] 与 [22.8..27.0], Z in [2.0..38.0]) — walkable
	_add_walkable_deck(g, "E2WestCloisterFloor",
		Vector3(3.10, 8.0, 20.0), Vector3(4.20, 0.24, 36.0), _mat_slate, _mat_marble)
	_add_walkable_deck(g, "E2EastCloisterFloor",
		Vector3(24.90, 8.0, 20.0), Vector3(4.20, 0.24, 36.0), _mat_slate, _mat_marble)

	# 错位连拱暗廊内侧厚拱墩 (西侧偶排 Z=6,14,22,30；东侧奇排 Z=10,18,26,34 — 形成错位节奏，厚 >= 0.56m)
	var west_cloister_zs: Array[float] = [6.0, 14.0, 22.0, 30.0, 36.0]
	for wz: float in west_cloister_zs:
		_add_box(g, "E2WestCloisterPier_%.0f" % wz,
			Vector3(5.00, 9.85, wz), Vector3(0.56, 3.60, 1.35), _mat_cream, true, false)
	var east_cloister_zs: Array[float] = [4.0, 10.0, 18.0, 26.0, 34.0]
	for ez: float in east_cloister_zs:
		_add_box(g, "E2EastCloisterPier_%.0f" % ez,
			Vector3(23.00, 9.85, ez), Vector3(0.56, 3.60, 1.35), _mat_cream, true, false)

	# E2 暗廊临池安全护栏与顶部磨砂采光玻璃条 (禁阴影)
	_add_bronze_railing(g, "E2WestCloisterRail", Vector3(5.12, 8.12, 4.8), Vector3(5.12, 8.12, 35.2), 1.05)
	_add_bronze_railing(g, "E2EastCloisterRail", Vector3(22.88, 8.12, 4.8), Vector3(22.88, 8.12, 35.2), 1.05)
	_add_box(g, "FrostedSkylightW", Vector3(8.5, 11.75, 20.0), Vector3(4.6, 0.08, 36.0), _mat_frosted, false, false, false)
	_add_box(g, "FrostedSkylightE", Vector3(19.5, 11.75, 20.0), Vector3(4.6, 0.08, 36.0), _mat_frosted, false, false, false)

	# 拱顶下弦钢拱肋 (Z = 4, 8, ..., 36，跨 X = 4.8 .. 23.2，起拱至 Y = 11.8m)
	for rz: float in [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]:
		_add_strut(g, "VaultChordTie_%.0f" % rz, Vector3(4.8, 11.0, rz), Vector3(23.2, 11.0, rz), 0.16, _mat_bronze)
		_add_strut(g, "VaultRibL_%.0f" % rz, Vector3(4.8, 11.0, rz), Vector3(14.0, 12.0, rz), 0.22, _mat_bronze)
		_add_strut(g, "VaultRibR_%.0f" % rz, Vector3(23.2, 11.0, rz), Vector3(14.0, 12.0, rz), 0.22, _mat_bronze)

	# E3(+11m) 拱顶下弦检修天桥 (X in [13.3..14.7], 宽 1.40m >= 1.15m, Z in [3.2..36.8]) — walkable
	_add_walkable_deck(g, "E3VaultInspectionCatwalk",
		Vector3(14.0, 11.0, 20.0), Vector3(1.40, 0.20, 33.6), _mat_teak, _mat_bronze)
	_add_bronze_railing(g, "E3CatwalkRailW", Vector3(13.34, 11.10, 4.6), Vector3(13.34, 11.10, 35.4), 1.05)
	_add_bronze_railing(g, "E3CatwalkRailE", Vector3(14.66, 11.10, 4.6), Vector3(14.66, 11.10, 35.4), 1.05)

	# E3 两端横向检修过桥 (Z = 4.0 与 Z = 36.0，宽 1.35m >= 1.15m) + 衔接 E2(+8m) 暗廊斜梯
	for end_z: float in [4.0, 36.0]:
		_add_walkable_deck(g, "E3CrossCatwalk_%.0f" % end_z,
			Vector3(14.0, 11.0, end_z), Vector3(18.4, 0.20, 1.35), _mat_teak, _mat_bronze)
		var out_z: float = end_z - 0.62 if end_z < 20.0 else end_z + 0.62
		_add_bronze_railing(g, "E3CrossOuterRail_%.0f" % end_z,
			Vector3(4.9, 11.10, out_z), Vector3(23.1, 11.10, out_z), 1.05)
	_build_bath_stair_flight(g, "StairE2ToE3West", Vector3(3.1, 8.0, 10.2), Vector3(3.1, 11.0, 4.6), 1.15)
	_build_bath_stair_flight(g, "StairE2ToE3East", Vector3(24.9, 8.0, 29.8), Vector3(24.9, 11.0, 35.4), 1.15)

	# --------------------------------------------------------------------------
	# 明敷包箍蒸汽主管直通 F29 (贯通 Z = 0.0 .. 40.0m)
	# --------------------------------------------------------------------------
	var pipe_coords: Array[Vector2] = [Vector2(21.65, 7.42), Vector2(15.25, 10.62)]
	for pi: int in range(pipe_coords.size()):
		var pc: Vector2 = pipe_coords[pi]
		_add_cylinder(g, "F29SteamMainPipe_%d" % pi,
			Vector3(pc.x, pc.y, 20.0), 0.26, 40.0, _mat_bronze, Vector3(PI * 0.5, 0.0, 0.0), true)
		# 每 2.5m 一道黄铜包箍环
		for band_i: int in range(1, 16):
			var bz: float = float(band_i) * 2.5
			_add_cylinder(g, "SteamClampBand_%d_%d" % [pi, band_i],
				Vector3(pc.x, pc.y, bz), 0.30, 0.14, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)
		# 南北直通 F29 穿墙法兰盘
		for fz: float in [0.15, 39.85]:
			_add_cylinder(g, "F29BulkheadFlange_%d_%.2f" % [pi, fz],
				Vector3(pc.x, pc.y, fz), 0.44, 0.22, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)


# ==============================================================================
# 4. 变体专属叠加层 (变体 B 排空池底 W0 / 变体 C 倒吸雾幕骤降)
# ==============================================================================
func _build_variant_overlays(parent: Node3D) -> void:
	if variant_mode == 1:
		# 变体 B (B_DrainedFloorW0)：暴露低位石板维修垫台、下放柚木检修渡板与黄铜排空指示灯
		var g := Node3D.new()
		g.name = "VariantB_DrainedFloorW0"
		parent.add_child(g)
		_add_walkable_deck(g, "DrainedTeakServiceWalk",
			Vector3(14.0, -3.55, 20.0), Vector3(1.80, 0.18, 22.0), _mat_teak, _mat_brass)
		for bz: float in [12.0, 28.0]:
			_add_box(g, "DrainedValveBeacon_%.0f" % bz,
				Vector3(14.0, 3.55, bz - 0.88), Vector3(0.45, 0.25, 0.12), _mat_globe, false, false, false)

	elif variant_mode == 2:
		# 变体 C (C_BacksuckedMistDrop)：从蒸汽主管与拱桥下方翻涌倒吸的半透明蒸汽雾幕 (全部禁阴影、零碰撞)
		var g := Node3D.new()
		g.name = "VariantC_BacksuckedMistDrop"
		parent.add_child(g)

		var mist_zs: Array[float] = [12.0, 20.0, 28.0, 32.0]
		for mz: float in mist_zs:
			_add_box(g, "MistCurtainVeil_%.0f" % mz,
				Vector3(14.0, 3.2, mz), Vector3(14.8, 5.2, 1.8), _mat_frosted, false, false, false)
		# 蒸汽主管泄汽雾柱
		for vz: float in [10.0, 20.0, 30.0]:
			_add_cylinder(g, "SteamMainVentPlume_%.0f" % vz,
				Vector3(15.25, 8.8, vz), 0.75, 3.4, _mat_frosted, Vector3.ZERO, false, false)


# ==============================================================================
# 通用构建辅助方法 (严格类型、薄隔板 >=0.5m 实心碰撞、可走面入 &"walkable")
# ==============================================================================
func _add_thin_panel_thick_col(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	visual_size: Vector3,
	col_size: Vector3,
	mat: Material
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = visual_size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.name = node_name + "_SolidCol"
	body.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = col_size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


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


func _add_bronze_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.05, _mat_brass)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.035, _mat_bronze)

	var posts: int = maxi(2, int(ceil(length / 1.8)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_bronze, false, false)

	var mid: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, height * 0.5, 0.0)
	var body := StaticBody3D.new()
	body.name = "RailCollider"
	body.position = mid
	body.rotation.y = atan2(diff.x, diff.z)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.08, height, length)
	col.shape = shape
	body.add_child(col)
	g.add_child(body)


func _build_bath_stair_flight(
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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.12, _mat_bronze)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.12, _mat_bronze)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_brass)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_brass)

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
		tread.material_override = _mat_marble if (i % 2 == 0) else _mat_slate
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


func _build_cloister_globe(parent: Node3D, globe_name: String, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = globe_name
	g.position = pos
	parent.add_child(g)

	_add_cylinder(g, "Stem", Vector3(0.0, 0.22, 0.0), 0.035, 0.44, _mat_bronze, Vector3.ZERO, false)
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	var mi := MeshInstance3D.new()
	mi.name = "GasGlobe"
	mi.mesh = sm
	mi.material_override = _mat_globe
	g.add_child(mi)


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
