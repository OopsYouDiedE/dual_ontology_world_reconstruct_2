@tool
class_name F22HarborBasinAndFixedPiersComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F22 · 可沉降模块化浮桥与木桩码头网（S09-07，32×16×40m）
## SA-02：E-1 低潮暗礁石道与滩涂沉船残骸、四周固定高桩码头（E0/E1 + 22° 登岸木坡）、
##        中央灯标塔孤岛（E-1..E3）复合结构。
## 统一坐标系：
##   - X in [0..32m]（西码头 0..6、中央港池 6..26、东码头 26..32）
##   - Y in [-4..+12m]（E-1=-4, E0=0, E1=4, E2=8, E3=12）
##   - Z in [0..40m]（北货栈码头 0..6、中央浮桥港池 6..34、南绞盘码头 34..40）
## 精确留空：中央 6 组 4×8m 浮箱区域（西排 X in [7..15]、东排 X in [17..25]，
##           Z in [8..16], [16..24], [24..32]，避开中央灯标岛 (16, y, 20)）留给 SA-04 动态浮箱网！
## 约束：全部材质使用 F22Materials，零占位；OccluderInstance3D 仅锚定防波堤与岸基挡墙；
##       水面、细拉杆、灯罩严格 SHADOW_CASTING_SETTING_OFF。

const F22Materials := preload("res://levels/liminal_64/batch_03/f22/F22Materials.gd")

const FOOTPRINT_X: float = 32.0
const FOOTPRINT_Z: float = 40.0
const BASE_Y: float = -4.0
const TOP_Y: float = 12.0
const ISLAND_X: float = 16.0
const ISLAND_Z: float = 20.0
const RAMP_SLOPE_RAD: float = 0.38397244 # 22.0 deg

@export_enum("A_Canonical", "B_HighTideW3", "C_HalfSunkBypass") var variant_mode: int = 0:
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
	root.name = "F22HarborBasinRoot"
	_mark_generated(root)
	add_child(root)

	_build_seabed_reef_and_shipwrecks(root)
	_build_harbor_water(root)
	_build_perimeter_fixed_piers(root)
	_build_pier_landing_ramps_22deg(root)
	_build_central_beacon_island(root)
	_build_timber_piles_multimesh(root)
	_build_breakwater_occluders(root)


# ==============================================================================
# 1. E-1(-4m) 港池海底、低潮暗礁石道与滩涂沉船残骸（变体 C 退潮后贯通暗道）
# ==============================================================================
func _build_seabed_reef_and_shipwrecks(parent: Node3D) -> void:
	var g := _make_group(parent, "SeabedReefAndShipwrecks")
	var mat_brick := F22Materials.warehouse_brick()
	var mat_oak := F22Materials.weathered_oak_deck()
	var mat_tar := F22Materials.tarred_oak_pile()
	var mat_salt := F22Materials.salt_frosted_beam()
	var mat_algae := F22Materials.algae_tide_ring()

	# 港池全底板（E-1 = -4.0m，可走防卡死）
	_add_box(g, "HarborSeabed_Em1", Vector3(16.0, -4.4, 20.0), Vector3(32.0, 0.8, 40.0), mat_brick, true, true)

	# 低潮暗礁石道（顶面 y = -3.0m，处于常态水面 -1.2m 以下、退潮水面 -2.6m 浅滩附近，可走防软锁）
	# 沿中央南北线 X=16 贯通北码头->灯标岛->南码头，以及中央东西线 Z=20 贯通西码头->灯标岛->东码头
	_add_box(g, "ReefCauseway_N", Vector3(16.0, -3.5, 12.0), Vector3(2.2, 1.0, 12.0), mat_salt, true, true)
	_add_box(g, "ReefCauseway_S", Vector3(16.0, -3.5, 28.0), Vector3(2.2, 1.0, 12.0), mat_salt, true, true)
	_add_box(g, "ReefCauseway_W", Vector3(10.0, -3.5, 20.0), Vector3(8.0, 1.0, 2.2), mat_salt, true, true)
	_add_box(g, "ReefCauseway_E", Vector3(22.0, -3.5, 20.0), Vector3(8.0, 1.0, 2.2), mat_salt, true, true)

	# 滩涂沉船残骸（西北角与东南角，顶面 <= -2.7m，不干涉浮箱正常升降；变体 C 退潮露出）
	var wrecks: Array[Dictionary] = [
		{"name": "Shipwreck_NW", "pos": Vector3(10.8, -3.45, 11.2), "rot": Vector3(0.08, 0.52, -0.14)},
		{"name": "Shipwreck_SE", "pos": Vector3(21.2, -3.45, 28.8), "rot": Vector3(-0.06, -2.45, 0.12)},
	]
	for w_idx: int in range(wrecks.size()):
		var wd: Dictionary = wrecks[w_idx]
		var wn := Node3D.new()
		wn.name = String(wd["name"])
		wn.position = wd["pos"] as Vector3
		wn.rotation = wd["rot"] as Vector3
		g.add_child(wn)
		# 龙骨与倾侧残骸甲板（可走）
		_add_box(wn, "KeelDeck", Vector3(0.0, 0.0, 0.0), Vector3(2.6, 0.35, 6.2), mat_oak, true, true)
		_add_box(wn, "AlgaeCrust", Vector3(0.0, 0.20, 0.0), Vector3(2.4, 0.08, 5.8), mat_algae, false, false)
		for rib: int in range(5):
			var rz: float = -2.4 + float(rib) * 1.2
			_add_box(wn, "HullRibL_%d" % rib, Vector3(-1.35, 0.42, rz), Vector3(0.18, 0.95, 0.22), mat_tar, false, false)
			_add_box(wn, "HullRibR_%d" % rib, Vector3(1.35, 0.36, rz), Vector3(0.18, 0.80, 0.22), mat_tar, false, false)


# ==============================================================================
# 2. 港池三态潮汐水面（A: -1.2m / B: +2.6m 高潮 / C: -2.6m 退潮，严格零阴影）
# ==============================================================================
func _build_harbor_water(parent: Node3D) -> void:
	var water_y: float = -1.2
	if variant_mode == 1:
		water_y = 2.6 # B_HighTideW3 高潮齐平高岸
	elif variant_mode == 2:
		water_y = -2.6 # C_HalfSunkBypass 退潮露出滩涂沉船暗道

	var water := _add_box_mesh(parent, "HarborBasinWater", Vector3(16.0, water_y, 20.0), Vector3(31.8, 0.08, 39.8), F22Materials.harbor_water())
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 3. 四周固定高桩码头（E0=0m 与 E1=+4m），严守 6 组 4×8m 浮箱区与 8 端口净空
# ==============================================================================
func _build_perimeter_fixed_piers(parent: Node3D) -> void:
	var g := _make_group(parent, "PerimeterFixedPiers")
	var mat_oak := F22Materials.weathered_oak_deck()
	var mat_salt := F22Materials.salt_frosted_beam()
	var mat_brick := F22Materials.warehouse_brick()
	var mat_tar := F22Materials.tarred_oak_pile()
	var mat_rope := F22Materials.hemp_rope_and_fender()
	var mat_brass := F22Materials.brass_air_valve()
	var mat_gauge := F22Materials.porcelain_tide_gauge()
	var mat_lamp := F22Materials.bollard_gaslamp_glow()

	# --- A. E0 (0.0m) 四周 0.6m 厚重木甲板高桩码头（全部入 walkable 组） ---
	# 西码头 X in [0..6], Z in [0..40]（在 X in [4.4..6.0], Z in [6..14.6] 留出 22° 登岸木坡槽口）
	_add_box(g, "PierE0_West_Full", Vector3(2.2, -0.3, 20.0), Vector3(4.4, 0.6, 40.0), mat_oak, true, true)
	_add_box(g, "PierE0_West_LipN", Vector3(5.2, -0.3, 3.0), Vector3(1.6, 0.6, 6.0), mat_oak, true, true)
	_add_box(g, "PierE0_West_LipS", Vector3(5.2, -0.3, 27.3), Vector3(1.6, 0.6, 25.4), mat_oak, true, true)
	_add_box(g, "PierE0_West_SaltBeam", Vector3(5.92, 0.04, 27.3), Vector3(0.24, 0.12, 25.4), mat_salt, false, false)

	# 东码头 X in [26..32], Z in [0..40]（在 X in [26.0..27.6], Z in [25.4..34.0] 留出 22° 登岸木坡槽口）
	_add_box(g, "PierE0_East_Full", Vector3(29.8, -0.3, 20.0), Vector3(4.4, 0.6, 40.0), mat_oak, true, true)
	_add_box(g, "PierE0_East_LipN", Vector3(26.8, -0.3, 12.7), Vector3(1.6, 0.6, 25.4), mat_oak, true, true)
	_add_box(g, "PierE0_East_LipS", Vector3(26.8, -0.3, 37.0), Vector3(1.6, 0.6, 6.0), mat_oak, true, true)
	_add_box(g, "PierE0_East_SaltBeam", Vector3(26.08, 0.04, 12.7), Vector3(0.24, 0.12, 25.4), mat_salt, false, false)

	# 北货栈码头 X in [6..26], Z in [0..6]
	_add_box(g, "PierE0_North", Vector3(16.0, -0.3, 3.0), Vector3(20.0, 0.6, 6.0), mat_oak, true, true)
	_add_box(g, "PierE0_North_SaltBeam", Vector3(16.0, 0.04, 5.92), Vector3(20.0, 0.12, 0.24), mat_salt, false, false)

	# 南绞盘码头 X in [6..26], Z in [34..40]
	_add_box(g, "PierE0_South", Vector3(16.0, -0.3, 37.0), Vector3(20.0, 0.6, 6.0), mat_oak, true, true)
	_add_box(g, "PierE0_South_SaltBeam", Vector3(16.0, 0.04, 34.08), Vector3(20.0, 0.12, 0.24), mat_salt, false, false)

	# --- B. E1 (+4.0m) 上层货栈廊与绞盘高岸平台（避开四向 E0 AP_Nave 12×8 主口） ---
	# 北货栈高廊（Z in [0..3.6], y=4.0，左右两段 X in [0..10] 与 [22..32]，以及中央 F22_N_E1 过桥台）
	_add_box(g, "PierE1_North_W", Vector3(5.0, 3.7, 1.8), Vector3(10.0, 0.6, 3.6), mat_oak, true, true)
	_add_box(g, "PierE1_North_E", Vector3(27.0, 3.7, 1.8), Vector3(10.0, 0.6, 3.6), mat_oak, true, true)
	_add_box(g, "PierE1_North_Bridge", Vector3(16.0, 3.7, 1.8), Vector3(12.0, 0.6, 3.6), mat_oak, true, true)
	_add_box(g, "PierE1_North_SaltEdge", Vector3(16.0, 4.04, 3.55), Vector3(32.0, 0.10, 0.18), mat_salt, false, false)

	# 南绞盘高岸翼台（Z in [36.4..40.0], y=4.0，留空中央 X in [10..22] 给 F22_S_E0 AP_Nave 12×8）
	_add_box(g, "PierE1_South_W", Vector3(5.0, 3.7, 38.2), Vector3(10.0, 0.6, 3.6), mat_oak, true, true)
	_add_box(g, "PierE1_South_E", Vector3(27.0, 3.7, 38.2), Vector3(10.0, 0.6, 3.6), mat_oak, true, true)

	# 东西高岸侧廊（X in [0..3.4] 与 [28.6..32.0]，断开 Z in [14..26] 以净空 F22_W_E0 / F22_E_E0 12×8 主口）
	_add_box(g, "PierE1_West_N", Vector3(1.7, 3.7, 8.8), Vector3(3.4, 0.6, 10.4), mat_oak, true, true)
	_add_box(g, "PierE1_West_S", Vector3(1.7, 3.7, 31.2), Vector3(3.4, 0.6, 10.4), mat_oak, true, true)
	_add_box(g, "PierE1_East_N", Vector3(30.3, 3.7, 8.8), Vector3(3.4, 0.6, 10.4), mat_oak, true, true)
	_add_box(g, "PierE1_East_S", Vector3(30.3, 3.7, 31.2), Vector3(3.4, 0.6, 10.4), mat_oak, true, true)

	# --- C. 四角防波堤砖石岸基挡墙（锚定 OccluderInstance3D，避开所有港口大口） ---
	# 北岸西/东货栈砖墙（Z=0.5, X in [0..10] 与 [22..32], y=0..8）
	_add_box(g, "Breakwater_NW", Vector3(5.0, 4.0, 0.5), Vector3(10.0, 8.0, 1.0), mat_brick, true, false)
	_add_box(g, "Breakwater_NE", Vector3(27.0, 4.0, 0.5), Vector3(10.0, 8.0, 1.0), mat_brick, true, false)
	# 南岸西/东防波堤砖墙（Z=39.5, X in [0..10] 与 [22..32], y=0..8）
	_add_box(g, "Breakwater_SW", Vector3(5.0, 4.0, 39.5), Vector3(10.0, 8.0, 1.0), mat_brick, true, false)
	_add_box(g, "Breakwater_SE", Vector3(27.0, 4.0, 39.5), Vector3(10.0, 8.0, 1.0), mat_brick, true, false)

	# --- D. 系缆桩、橡胶护舷、黄铜注气绞盘、白瓷潮尺与 2350K 煤气灯（零阴影） ---
	var bollard_pts: Array[Vector3] = [
		Vector3(5.4, 0.0, 16.0), Vector3(5.4, 0.0, 24.0),
		Vector3(26.6, 0.0, 16.0), Vector3(26.6, 0.0, 24.0),
		Vector3(10.0, 0.0, 5.4), Vector3(22.0, 0.0, 5.4),
		Vector3(10.0, 0.0, 34.6), Vector3(22.0, 0.0, 34.6),
	]
	for i: int in range(bollard_pts.size()):
		var bp: Vector3 = bollard_pts[i]
		_add_cylinder(g, "Bollard_%d" % i, bp + Vector3(0.0, 0.45, 0.0), 0.18, 0.90, mat_tar, Vector3.ZERO)
		_add_cylinder(g, "BollardWinch_%d" % i, bp + Vector3(0.0, 0.96, 0.0), 0.14, 0.16, mat_brass, Vector3.ZERO)
		if i % 2 == 0:
			var lamp := _add_box_mesh(g, "BollardLamp_%d" % i, bp + Vector3(0.0, 1.65, 0.0), Vector3(0.26, 0.36, 0.26), mat_lamp)
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 橡胶护舷与白瓷潮尺（沿东西码头内壁）
	for fz: float in [12.0, 20.0, 28.0]:
		_add_box(g, "Fender_W_%.0f" % fz, Vector3(6.12, -0.9, fz), Vector3(0.24, 1.6, 0.36), mat_rope, false, false)
		_add_box(g, "Fender_E_%.0f" % fz, Vector3(25.88, -0.9, fz), Vector3(0.24, 1.6, 0.36), mat_rope, false, false)
	_add_box(g, "TideGauge_N", Vector3(13.2, -1.2, 6.06), Vector3(0.36, 5.2, 0.08), mat_gauge, false, false)
	_add_box(g, "TideGauge_S", Vector3(18.8, -1.2, 33.94), Vector3(0.36, 5.2, 0.08), mat_gauge, false, false)


# ==============================================================================
# 4. 四周码头 22° 登岸木坡防软锁（严格避开中央 6 组 4×8m 浮箱区）
# ==============================================================================
func _build_pier_landing_ramps_22deg(parent: Node3D) -> void:
	var g := _make_group(parent, "PierLandingRamps22Deg")
	var mat_oak := F22Materials.weathered_oak_deck()
	var mat_salt := F22Materials.salt_frosted_beam()

	# 22° 登岸木坡：从 y=-3.2m 爬升至 y=0.0m（E0），水平长 7.92m，斜长 8.54m
	var ramp_len: float = 8.54

	# 西码头内嵌槽口木坡（X=5.2, Z in [6.2..14.2]，完全位于西码头内沿不侵占 X>=7 浮箱区）
	_add_sloped_ramp_z(g, "Ramp22_WestPier", Vector3(5.2, -1.6, 10.2), Vector3(1.5, 0.35, ramp_len), RAMP_SLOPE_RAD, mat_oak, mat_salt)
	# 东码头内嵌槽口木坡（X=26.8, Z in [25.8..33.8]，完全位于东码头内沿不侵占 X<=25 浮箱区）
	_add_sloped_ramp_z(g, "Ramp22_EastPier", Vector3(26.8, -1.6, 29.8), Vector3(1.5, 0.35, ramp_len), -RAMP_SLOPE_RAD, mat_oak, mat_salt)
	# 北码头贴岸木坡（Z=6.8, X in [7.2..15.2]，完全位于 Z in [6.0..7.6] < 8.0 不侵占浮箱区）
	_add_sloped_ramp_x(g, "Ramp22_NorthPier", Vector3(11.2, -1.6, 6.8), Vector3(ramp_len, 0.35, 1.5), -RAMP_SLOPE_RAD, mat_oak, mat_salt)
	# 南码头贴岸木坡（Z=33.2, X in [16.8..24.8]，完全位于 Z in [32.4..34.0] > 32.0 不侵占浮箱区）
	_add_sloped_ramp_x(g, "Ramp22_SouthPier", Vector3(20.8, -1.6, 33.2), Vector3(ramp_len, 0.35, 1.5), RAMP_SLOPE_RAD, mat_oak, mat_salt)


# ==============================================================================
# 5. 中央灯标塔孤岛（中心 (16, y, 20)，4×4m 石砌基座 + 铁架灯标塔至 E3=+12m 环台）
# ==============================================================================
func _build_central_beacon_island(parent: Node3D) -> void:
	var g := _make_group(parent, "CentralBeaconTowerIsland")
	var mat_brick := F22Materials.warehouse_brick()
	var mat_salt := F22Materials.salt_frosted_beam()
	var mat_tar := F22Materials.tarred_oak_pile()
	var mat_oak := F22Materials.weathered_oak_deck()
	var mat_brass := F22Materials.brass_air_valve()
	var mat_lamp := F22Materials.bollard_gaslamp_glow()

	# 4×4m 实心石砌孤岛基座（X in [14..18], Z in [18..22], y in [-4..0]，顶面可走）
	_add_box(g, "IslandMasonryBase", Vector3(ISLAND_X, -2.0, ISLAND_Z), Vector3(4.0, 4.0, 4.0), mat_brick, true, true)
	_add_box(g, "IslandSaltCoping", Vector3(ISLAND_X, 0.05, ISLAND_Z), Vector3(4.16, 0.12, 4.16), mat_salt, false, false)

	# 铁架灯标塔四根斜收主腿（从 E0=0m 四角 ±1.5m 收分至 E3=+12m 四角 ±0.9m）
	var legs: Array[Vector2] = [
		Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)
	]
	for idx: int in range(4):
		var s: Vector2 = legs[idx]
		var p_bot := Vector3(ISLAND_X + s.x * 1.45, 0.0, ISLAND_Z + s.y * 1.45)
		var p_top := Vector3(ISLAND_X + s.x * 0.90, 12.0, ISLAND_Z + s.y * 0.90)
		_add_strut(g, "BeaconLeg_%d" % idx, p_bot, p_top, 0.22, mat_tar, true)

	# 三层水平横框与细斜剪刀撑（y=4, 8, 12m；细斜拉杆严格零阴影）
	for tier: int in range(3):
		var y0: float = float(tier) * 4.0
		var y1: float = y0 + 4.0
		var r0: float = lerpf(1.45, 0.90, y0 / 12.0)
		var r1: float = lerpf(1.45, 0.90, y1 / 12.0)
		# 水平横梁
		_add_box(g, "BeaconRingN_%d" % tier, Vector3(ISLAND_X, y1, ISLAND_Z - r1), Vector3(r1 * 2.0, 0.16, 0.16), mat_tar, false, false)
		_add_box(g, "BeaconRingS_%d" % tier, Vector3(ISLAND_X, y1, ISLAND_Z + r1), Vector3(r1 * 2.0, 0.16, 0.16), mat_tar, false, false)
		_add_box(g, "BeaconRingW_%d" % tier, Vector3(ISLAND_X - r1, y1, ISLAND_Z), Vector3(0.16, 0.16, r1 * 2.0), mat_tar, false, false)
		_add_box(g, "BeaconRingE_%d" % tier, Vector3(ISLAND_X + r1, y1, ISLAND_Z), Vector3(0.16, 0.16, r1 * 2.0), mat_tar, false, false)
		# 南北东西细斜交叉撑（零阴影）
		_add_strut(g, "BeaconDiagN_%d" % tier, Vector3(ISLAND_X - r0, y0, ISLAND_Z - r0), Vector3(ISLAND_X + r1, y1, ISLAND_Z - r1), 0.09, mat_tar, false)
		_add_strut(g, "BeaconDiagS_%d" % tier, Vector3(ISLAND_X + r0, y0, ISLAND_Z + r0), Vector3(ISLAND_X - r1, y1, ISLAND_Z + r1), 0.09, mat_tar, false)
		_add_strut(g, "BeaconDiagW_%d" % tier, Vector3(ISLAND_X - r0, y0, ISLAND_Z + r0), Vector3(ISLAND_X - r1, y1, ISLAND_Z - r1), 0.09, mat_tar, false)
		_add_strut(g, "BeaconDiagE_%d" % tier, Vector3(ISLAND_X + r0, y0, ISLAND_Z - r0), Vector3(ISLAND_X + r1, y1, ISLAND_Z + r1), 0.09, mat_tar, false)

	# E3 (+12.0m) 灯标环台（可走，入 walkable 组）+ 黄铜雾钟桅杆 + 2350K 航标主灯（零阴影）
	_add_box(g, "BeaconRingDeck_E3", Vector3(ISLAND_X, 11.85, ISLAND_Z), Vector3(3.6, 0.30, 3.6), mat_oak, true, true)
	_add_box(g, "BeaconRailN", Vector3(ISLAND_X, 12.45, ISLAND_Z - 1.74), Vector3(3.6, 0.90, 0.10), mat_tar, false, false)
	_add_box(g, "BeaconRailS", Vector3(ISLAND_X, 12.45, ISLAND_Z + 1.74), Vector3(3.6, 0.90, 0.10), mat_tar, false, false)
	_add_box(g, "BeaconRailW", Vector3(ISLAND_X - 1.74, 12.45, ISLAND_Z), Vector3(0.10, 0.90, 3.6), mat_tar, false, false)
	_add_box(g, "BeaconRailE", Vector3(ISLAND_X + 1.74, 12.45, ISLAND_Z), Vector3(0.10, 0.90, 3.6), mat_tar, false, false)
	_add_cylinder(g, "BeaconBrassMast", Vector3(ISLAND_X, 13.0, ISLAND_Z), 0.16, 2.0, mat_brass, Vector3.ZERO)
	var lantern := _add_box_mesh(g, "BeaconLanternGlow", Vector3(ISLAND_X, 13.55, ISLAND_Z), Vector3(0.68, 0.86, 0.68), mat_lamp)
	lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 四周码头群桩 MultiMeshInstance3D 合批（严格避开中央 6 组浮箱区）
# ==============================================================================
func _build_timber_piles_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	# 西码头 (X=1.2, 4.0) 与东码头 (X=28.0, 30.8) 沿 Z=2..38 每 4m 一排
	for iz: int in range(10):
		var pz: float = 2.0 + float(iz) * 4.0
		for px: float in [1.2, 4.0, 28.0, 30.8]:
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, -2.0, pz)))
	# 北码头 (Z=1.5, 5.2) 与南码头 (Z=34.8, 38.5) 沿 X=8..24 每 4m 一排
	for ix: int in range(5):
		var px: float = 8.0 + float(ix) * 4.0
		for pz: float in [1.5, 5.2, 34.8, 38.5]:
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, -2.0, pz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.24
	cm.height = 4.2
	cm.radial_segments = 10
	mm.mesh = cm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "HarborOakPiles_MM"
	mmi.multimesh = mm
	mmi.material_override = F22Materials.tarred_oak_pile()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 7. 防波堤与岸基挡墙 OccluderInstance3D（仅锚定实心砖石体）
# ==============================================================================
func _build_breakwater_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "BreakwaterOccluders")
	_add_occluder_box(g, "Occ_Breakwater_NW", Vector3(5.0, 4.0, 0.5), Vector3(9.4, 7.4, 0.6))
	_add_occluder_box(g, "Occ_Breakwater_NE", Vector3(27.0, 4.0, 0.5), Vector3(9.4, 7.4, 0.6))
	_add_occluder_box(g, "Occ_Breakwater_SW", Vector3(5.0, 4.0, 39.5), Vector3(9.4, 7.4, 0.6))
	_add_occluder_box(g, "Occ_Breakwater_SE", Vector3(27.0, 4.0, 39.5), Vector3(9.4, 7.4, 0.6))
	# 中央灯标岛实心石砌基座核（y in [-3.6..-0.4]）
	_add_occluder_box(g, "Occ_BeaconIslandBase", Vector3(ISLAND_X, -2.0, ISLAND_Z), Vector3(3.4, 3.2, 3.4))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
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
	_add_box(rn, "Deck", Vector3(0.0, -size.y * 0.5, 0.0), size, mat_walk, true, true)
	_add_box(rn, "EdgeL", Vector3(-size.x * 0.45, 0.04, 0.0), Vector3(0.10, 0.08, size.z), mat_edge, false, false)
	_add_box(rn, "EdgeR", Vector3(size.x * 0.45, 0.04, 0.0), Vector3(0.10, 0.08, size.z), mat_edge, false, false)


func _add_sloped_ramp_x(
	parent: Node3D,
	ramp_name: String,
	pos: Vector3,
	size: Vector3,
	rot_z: float,
	mat_walk: Material,
	mat_edge: Material
) -> void:
	var rn := Node3D.new()
	rn.name = ramp_name
	rn.position = pos
	rn.rotation = Vector3(0.0, 0.0, rot_z)
	parent.add_child(rn)
	_add_box(rn, "Deck", Vector3(0.0, -size.y * 0.5, 0.0), size, mat_walk, true, true)
	_add_box(rn, "EdgeN", Vector3(0.0, 0.04, -size.z * 0.45), Vector3(size.x, 0.08, 0.10), mat_edge, false, false)
	_add_box(rn, "EdgeS", Vector3(0.0, 0.04, size.z * 0.45), Vector3(size.x, 0.08, 0.10), mat_edge, false, false)


func _add_strut(parent: Node3D, node_name: String, a: Vector3, b: Vector3, thickness: float, mat: Material, cast_shadows: bool) -> void:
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
	if not cast_shadows:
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
