@tool
class_name F20AndertonPortalAndPumpHouseComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F20 · 巴顿平旋渡槽与安德顿升船机 (S05-10) — SA-03 升船机铸铁门架、中层环廊与下层水压蓄能泵房
## 统一坐标系：X in [0..28m], Y in [-4..+16m], Z in [0..44m]
## 严格留空 SA-04 动态双船厢垂直井道：
##   北厢井道：中心 (25.0, y, 13.0)，净空 5.2×8.4m -> X in [22.4..27.6], Z in [8.8..17.2]
##   南厢井道：中心 (25.0, y, 31.0)，净空 5.2×8.4m -> X in [22.4..27.6], Z in [26.8..35.2]
## OccluderInstance3D 仅锚定于下层 E-1(-4m) 蓄能泵房实体砖墙，不覆于铸铁门架或井道。

const F20Materials = preload("res://levels/liminal_64/batch_03/f20/F20Materials.gd")

@export_enum("A_Canonical", "B_SwungOpenSW1", "C_Jammed45HalfSwing")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_iron: StandardMaterial3D
var _mat_brick: StandardMaterial3D
var _mat_granite: StandardMaterial3D
var _mat_coping: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_porcelain: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_rubber: StandardMaterial3D
var _mat_gaslamp: StandardMaterial3D
var _mat_lime: StandardMaterial3D


func plan_kind() -> String:
	return "f20_anderton_portal_and_pump_house"


func shape_key() -> Array:
	return ["f20_anderton_portal", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(20.4, 7.0),
		Vector2(28.0, 7.0),
		Vector2(28.0, 37.0),
		Vector2(20.4, 37.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F20AndertonPortalAndPumpHouse"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_anderton_cast_iron_portal(root)
	_build_e3_sheave_skybridge_and_pulleys(root)
	_build_e1_mid_inspection_ring_gallery(root)
	_build_e_minus1_pump_house_and_ram_pit(root)
	_build_upstream_guillotine_sluice(root)


func _init_materials() -> void:
	_mat_iron = F20Materials.asphalt_cast_iron()
	_mat_brick = F20Materials.wet_brick_pier()
	_mat_granite = F20Materials.granite_towpath()
	_mat_coping = F20Materials.pale_coping_steel_edge()
	_mat_brass = F20Materials.brass_lever_and_gauge()
	_mat_porcelain = F20Materials.porcelain_water_gauge()
	_mat_water = F20Materials.canal_water()
	_mat_rubber = F20Materials.rubber_seal_gasket()
	_mat_gaslamp = F20Materials.tower_gaslamp_glow()
	_mat_lime = F20Materials.lime_waterline_stain()


# ==============================================================================
# 1. 东侧安德顿升船机 15.2m 铸铁门架 (X in [22.2..27.8], Z in [8..36])
# ==============================================================================
func _build_anderton_cast_iron_portal(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "AndertonCastIronPortal"
	parent.add_child(g)

	# 沿 Z 轴 4.0m 导向柱节间排列：Z = 8, 12, 16, 20, 24, 28, 32, 36
	# 柱心位于 X = 22.20 与 X = 27.80，柱宽 0.32m -> 净空 X in [22.36..27.64]，完整保留 5.2m 船厢井道
	var col_xs: Array[float] = [22.20, 27.80]
	var col_zs: Array[float] = [8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]
	var portal_bot_y: float = -0.2
	var portal_top_y: float = 15.0 # 总高 15.2m
	var portal_h: float = portal_top_y - portal_bot_y

	for cx: float in col_xs:
		for cz: float in col_zs:
			# 深基础砖石支墩 (Y = -4.0 .. -0.2)
			_add_box(g, "PierFoot_%.1f_%.1f" % [cx, cz],
				Vector3(cx, -2.1, cz), Vector3(0.56, 3.8, 0.56), _mat_brick, true, false)
			_add_box(g, "PlinthCap_%.1f_%.1f" % [cx, cz],
				Vector3(cx, -0.1, cz), Vector3(0.52, 0.24, 0.52), _mat_granite, true, false)

			# 铸铁主导向立柱 (15.2m)
			_add_box(g, "GuideCol_%.1f_%.1f" % [cx, cz],
				Vector3(cx, portal_bot_y + portal_h * 0.5, cz),
				Vector3(0.30, portal_h, 0.32), _mat_iron, true, false)

			# 导向立柱装饰铸铁箍环 (每 3.8m 一道)
			var ring_ys: Array[float] = [0.4, 4.0, 8.0, 12.0, 14.85]
			for ry: float in ring_ys:
				_add_box(g, "ColCollar_%.1f_%.1f_%.1f" % [cx, cz, ry],
					Vector3(cx, ry, cz), Vector3(0.38, 0.18, 0.40), _mat_iron, false, false)

			# 朝向井道的窄导向滑槽脊 (仅凸出至 22.36 / 27.64，不侵占 22.4..27.6 井道)
			var inward_sign: float = 1.0 if cx < 25.0 else -1.0
			_add_box(g, "GuideRail_%.1f_%.1f" % [cx, cz],
				Vector3(cx + inward_sign * 0.16, portal_bot_y + portal_h * 0.5, cz),
				Vector3(0.05, portal_h - 0.6, 0.12), _mat_coping, false, false)

	# 纵向铸铁联系桁梁与斜撑 (仅沿 X=22.20 与 X=27.80 两侧立面，不阻挡井道)
	var girder_ys: Array[float] = [4.0, 8.2, 12.0, 14.8]
	for cx: float in col_xs:
		for gy: float in girder_ys:
			_add_box(g, "LongGirder_%.1f_%.1f" % [cx, gy],
				Vector3(cx, gy, 22.0), Vector3(0.24, 0.36, 28.4), _mat_iron, false, false)

		# 节间 X 型铸铁斜撑 (在 E1..E3 之间增强工业门架韵律)
		for i: int in range(col_zs.size() - 1):
			var z0: float = col_zs[i]
			var z1: float = col_zs[i + 1]
			var zm: float = (z0 + z1) * 0.5
			# 上部 E2..E3 节间斜撑 (Y = 8.2 .. 12.0)
			_add_strut(g, "BraceA_%.1f_%d" % [cx, i],
				Vector3(cx, 8.4, z0 + 0.2), Vector3(cx, 11.8, z1 - 0.2), 0.08, _mat_iron)
			_add_strut(g, "BraceB_%.1f_%d" % [cx, i],
				Vector3(cx, 11.8, z0 + 0.2), Vector3(cx, 8.4, z1 - 0.2), 0.08, _mat_iron)
			# 顶部拱券铸铁装饰角撑 (Y = 12.2 .. 14.7)
			_add_strut(g, "CrownArchL_%.1f_%d" % [cx, i],
				Vector3(cx, 12.2, z0 + 0.15), Vector3(cx, 14.65, zm), 0.09, _mat_iron)
			_add_strut(g, "CrownArchR_%.1f_%d" % [cx, i],
				Vector3(cx, 12.2, z1 - 0.15), Vector3(cx, 14.65, zm), 0.09, _mat_iron)

	# 横向门架联系梁：仅布置在井道外侧端头 (Z=8.0, 36.0) 与中隔区 (Z=18.0, 20.0, 24.0, 26.0)
	# 以及高空 14.8m 顶冠横梁 (高于船厢顶部行程，支撑滑轮组)
	var mid_cross_zs: Array[float] = [8.0, 18.0, 20.0, 24.0, 26.0, 36.0]
	for cz: float in mid_cross_zs:
		_add_box(g, "MidCrossBeam_E1_%.1f" % cz,
			Vector3(25.0, 3.82, cz), Vector3(5.6, 0.36, 0.28), _mat_iron, false, false)
		_add_box(g, "MidCrossBeam_E2_%.1f" % cz,
			Vector3(25.0, 8.2, cz), Vector3(5.6, 0.32, 0.26), _mat_iron, false, false)
		_add_box(g, "MidCrossBeam_E3_%.1f" % cz,
			Vector3(25.0, 11.82, cz), Vector3(5.6, 0.38, 0.30), _mat_iron, false, false)

	var top_crown_zs: Array[float] = [8.0, 10.5, 15.5, 18.0, 22.0, 26.0, 28.5, 33.5, 36.0]
	for cz: float in top_crown_zs:
		_add_box(g, "TopCrownBeam_%.1f" % cz,
			Vector3(25.0, 14.85, cz), Vector3(5.8, 0.42, 0.34), _mat_iron, true, false)


# ==============================================================================
# 2. 顶部 E3(+12m) 配重滑轮天桥与巨型铸铁滑轮组
# ==============================================================================
func _build_e3_sheave_skybridge_and_pulleys(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E3SheaveSkybridgeAndPulleys"
	parent.add_child(g)

	# E3(+12m) 西侧通长检修天桥 (X in [20.7..22.34], Z in [7.2..36.8]) — walkable
	_add_walkable_deck(g, "E3WestSkybridge",
		Vector3(21.52, 12.0, 22.0), Vector3(1.64, 0.22, 29.6), _mat_iron, _mat_coping)

	# E3(+12m) 中央机械检修天桥平台 (位于南北井道之间 Z in [17.8..26.2], X in [22.34..27.8]) — walkable
	_add_walkable_deck(g, "E3CentralMachineryDeck",
		Vector3(25.07, 12.0, 22.0), Vector3(5.46, 0.24, 8.4), _mat_iron, _mat_coping)

	# E3(+12m) 南北端头过桥 (Z in [7.2..8.6] 与 Z in [35.4..36.8]) — walkable
	_add_walkable_deck(g, "E3NorthCrossBridge",
		Vector3(25.07, 12.0, 7.9), Vector3(5.46, 0.22, 1.4), _mat_iron, _mat_coping)
	_add_walkable_deck(g, "E3SouthCrossBridge",
		Vector3(25.07, 12.0, 36.1), Vector3(5.46, 0.22, 1.4), _mat_iron, _mat_coping)

	# E3 栏杆 (外缘与中央平台井道侧)
	_add_railing(g, "E3WestOuterRail", Vector3(20.74, 12.11, 7.3), Vector3(20.74, 12.11, 36.7), 1.1)
	_add_railing(g, "E3NorthOuterRail", Vector3(20.74, 12.11, 7.25), Vector3(27.75, 12.11, 7.25), 1.1)
	_add_railing(g, "E3SouthOuterRail", Vector3(20.74, 12.11, 36.75), Vector3(27.75, 12.11, 36.75), 1.1)
	_add_railing(g, "E3CentralNorthShaftRail", Vector3(22.35, 12.11, 17.85), Vector3(27.75, 12.11, 17.85), 1.1)
	_add_railing(g, "E3CentralSouthShaftRail", Vector3(22.35, 12.11, 26.15), Vector3(27.75, 12.11, 26.15), 1.1)
	_add_railing(g, "E3WestNorthShaftRail", Vector3(22.30, 12.11, 8.6), Vector3(22.30, 12.11, 17.8), 1.1)
	_add_railing(g, "E3WestSouthShaftRail", Vector3(22.30, 12.11, 26.2), Vector3(22.30, 12.11, 35.4), 1.1)

	# 巨型铸铁配重滑轮组 (高悬于 Y = 14.35m，轮径 2.4m，轮面沿 X 轴垂直布置于两侧导向轴上方)
	# 避开船厢净空：滑轮置于井道正上方高空 Y=13.2..15.6m，钢索贴导向柱内侧垂落
	var sheave_zs: Array[float] = [10.5, 15.5, 28.5, 33.5]
	var sheave_xs: Array[float] = [22.65, 27.35]
	for sz: float in sheave_zs:
		# 横跨主轴承大轴
		_add_cylinder(g, "SheaveAxle_%.1f" % sz,
			Vector3(25.0, 14.35, sz), 0.14, 5.6, _mat_brass,
			Vector3(0.0, 0.0, PI * 0.5), false)
		for sx: float in sheave_xs:
			_build_giant_sheave_wheel(g, "GiantSheave_%.1f_%.1f" % [sx, sz], Vector3(sx, 14.35, sz), 1.15)
			# 滑轮轴承座 (坐落于 14.85m 顶冠梁上方)
			_add_box(g, "BearingPedestal_%.1f_%.1f" % [sx, sz],
				Vector3(sx, 15.18, sz), Vector3(0.32, 0.36, 0.52), _mat_iron, false, false)

	# 中央天桥配重平衡阀台与煤气灯柱
	_add_box(g, "E3ValveConsole", Vector3(25.0, 12.65, 22.0), Vector3(1.6, 1.1, 1.0), _mat_iron, true, false)
	_add_cylinder(g, "E3BrassControlWheel", Vector3(24.15, 13.0, 22.0), 0.32, 0.06, _mat_brass,
		Vector3(0.0, 0.0, PI * 0.5), false)
	var lamp_zs: Array[float] = [8.0, 18.2, 25.8, 36.0]
	for lz: float in lamp_zs:
		_build_gaslamp_post(g, "E3GasLamp_%.1f" % lz, Vector3(20.9, 12.11, lz))


func _build_giant_sheave_wheel(parent: Node3D, node_name: String, center: Vector3, radius: float) -> void:
	var wheel := Node3D.new()
	wheel.name = node_name
	wheel.position = center
	parent.add_child(wheel)

	# 轮缘 (TorusMesh 绕 Z 轴竖立，再绕 Y 转 90° 使轮面平行于 YZ 平面)
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.14
	torus.outer_radius = radius
	torus.rings = 24
	torus.ring_segments = 12
	rim.mesh = torus
	rim.material_override = _mat_iron
	rim.rotation = Vector3(0.0, 0.0, PI * 0.5)
	wheel.add_child(rim)

	# 铜质轮毂
	_add_cylinder(wheel, "Hub", Vector3.ZERO, 0.26, 0.28, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)

	# 6 根铸铁辐条
	for k: int in range(6):
		var ang: float = float(k) * PI / 3.0
		var spoke := MeshInstance3D.new()
		spoke.name = "Spoke_%d" % k
		var box := BoxMesh.new()
		box.size = Vector3(0.08, radius * 1.88, 0.10)
		spoke.mesh = box
		spoke.material_override = _mat_iron
		spoke.rotation = Vector3(ang, 0.0, 0.0)
		wheel.add_child(spoke)


# ==============================================================================
# 3. E1(+4m) 升船机中层铸铁环廊 (环绕双船厢井道，留 1.5m 链门缺口)
# ==============================================================================
func _build_e1_mid_inspection_ring_gallery(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E1MidInspectionRingGallery"
	parent.add_child(g)

	# 西侧主检修环廊 (X in [20.5..22.34], Z in [7.2..36.8], 宽 1.84m) — walkable
	_add_walkable_deck(g, "E1WestRingWalkway",
		Vector3(21.42, 4.0, 22.0), Vector3(1.84, 0.24, 29.6), _mat_iron, _mat_coping)

	# 中央双井间隔平台 (X in [22.34..27.85], Z in [17.5..26.5]) — 兼作下层泵房顶盖，walkable
	_add_walkable_deck(g, "E1CentralPlatform",
		Vector3(25.10, 4.0, 22.0), Vector3(5.51, 0.28, 9.0), _mat_iron, _mat_coping)

	# 北端环廊 (X in [22.34..27.85], Z in [7.2..8.65]) — walkable
	_add_walkable_deck(g, "E1NorthEndGallery",
		Vector3(25.10, 4.0, 7.925), Vector3(5.51, 0.24, 1.45), _mat_iron, _mat_coping)

	# 南端环廊 (X in [22.34..27.85], Z in [35.35..36.8]) — walkable
	_add_walkable_deck(g, "E1SouthEndGallery",
		Vector3(25.10, 4.0, 36.075), Vector3(5.51, 0.24, 1.45), _mat_iron, _mat_coping)

	# 西侧环廊底部悬挑铸铁牛腿托架 (每隔 4.0m 一道)
	var corbel_zs: Array[float] = [8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]
	for cz: float in corbel_zs:
		_add_strut(g, "E1Corbel_%.1f" % cz,
			Vector3(22.15, 2.35, cz), Vector3(20.62, 3.92, cz), 0.14, _mat_iron)

	# 外缘栏杆 (西外缘留中央泵房/渡槽衔接通道开口 Z in [20.2..23.8]，其余封闭)
	_add_railing(g, "E1WestOuterRailN", Vector3(20.56, 4.12, 7.3), Vector3(20.56, 4.12, 20.2), 1.05)
	_add_railing(g, "E1WestOuterRailS", Vector3(20.56, 4.12, 23.8), Vector3(20.56, 4.12, 36.7), 1.05)
	_add_railing(g, "E1NorthOuterRail", Vector3(20.56, 4.12, 7.26), Vector3(27.78, 4.12, 7.26), 1.05)
	_add_railing(g, "E1SouthOuterRail", Vector3(20.56, 4.12, 36.74), Vector3(27.78, 4.12, 36.74), 1.05)

	# 中央平台朝向南北船厢井道的护栏
	_add_railing(g, "E1CentralNorthRail", Vector3(22.34, 4.14, 17.56), Vector3(27.78, 4.14, 17.56), 1.05)
	_add_railing(g, "E1CentralSouthRail", Vector3(22.34, 4.14, 26.44), Vector3(27.78, 4.14, 26.44), 1.05)

	# 井道西侧护栏：严格留出对应北厢 (Z=13.0) 与南厢 (Z=31.0) 的 1.5m 可开启链门缺口！
	# 北厢链门缺口：Z in [12.25..13.75]
	_add_railing(g, "E1NorthShaftRailA", Vector3(22.30, 4.12, 8.65), Vector3(22.30, 4.12, 12.25), 1.05)
	_add_railing(g, "E1NorthShaftRailB", Vector3(22.30, 4.12, 13.75), Vector3(22.30, 4.12, 17.50), 1.05)
	_build_chain_gate_opening(g, "NorthCaissonChainGate", Vector3(22.30, 4.12, 13.0), 1.5)

	# 南厢链门缺口：Z in [30.25..31.75]
	_add_railing(g, "E1SouthShaftRailA", Vector3(22.30, 4.12, 26.50), Vector3(22.30, 4.12, 30.25), 1.05)
	_add_railing(g, "E1SouthShaftRailB", Vector3(22.30, 4.12, 31.75), Vector3(22.30, 4.12, 35.35), 1.05)
	_build_chain_gate_opening(g, "SouthCaissonChainGate", Vector3(22.30, 4.12, 31.0), 1.5)

	# 瓷釉水位标尺板 (紧邻链门缺口北/南立柱)
	_add_box(g, "NorthPorcelainGauge", Vector3(22.14, 5.4, 11.75), Vector3(0.06, 2.2, 0.24), _mat_porcelain, false, false)
	_add_box(g, "SouthPorcelainGauge", Vector3(22.14, 5.4, 32.25), Vector3(0.06, 2.2, 0.24), _mat_porcelain, false, false)

	# 连接 E1(+4m) 至 E3(+12m) 的西侧铸铁斜梯 (折返楼梯，坡度 ~26.5° 带平滑 walkable 斜坡碰撞)
	_build_iron_stair_flight(g, "StairE1ToE2",
		Vector3(21.15, 4.0, 26.2), Vector3(21.15, 8.0, 34.2), 1.05)
	_add_walkable_deck(g, "E2MidStairLanding",
		Vector3(21.15, 8.0, 35.1), Vector3(1.25, 0.20, 1.8), _mat_iron, _mat_coping)
	_build_iron_stair_flight(g, "StairE2ToE3",
		Vector3(21.15, 8.0, 34.2), Vector3(21.15, 12.0, 26.2), 1.05)

	# 连接 E0(0m) 至 E1(+4m) 的西侧铸铁斜梯 (位于 Z=8.2..16.2，贴西外缘外侧 X=20.05)
	_build_iron_stair_flight(g, "StairE0ToE1",
		Vector3(19.95, 0.0, 16.0), Vector3(19.95, 4.0, 8.4), 1.05)
	_add_walkable_deck(g, "E1StairEntryLanding",
		Vector3(19.95, 4.0, 7.8), Vector3(1.15, 0.22, 1.2), _mat_iron, _mat_coping)


func _build_chain_gate_opening(parent: Node3D, gate_name: String, center: Vector3, gap_width: float) -> void:
	var g := Node3D.new()
	g.name = gate_name
	parent.add_child(g)

	var half_w: float = gap_width * 0.5
	# 双侧黄铜链门立柱与顶球
	for sign_z: float in [-1.0, 1.0]:
		var pz: float = center.z + sign_z * half_w
		_add_cylinder(g, "GatePost_%.0f" % sign_z,
			Vector3(center.x, center.y + 0.58, pz), 0.06, 1.16, _mat_brass, Vector3.ZERO, true)
		_add_sphere(g, "GateFinial_%.0f" % sign_z,
			Vector3(center.x, center.y + 1.20, pz), 0.09, _mat_brass)

	# 门槛橡胶防滑压条与浅白钢边警示线
	_add_box(g, "GateSill", Vector3(center.x - 0.06, center.y + 0.01, center.z),
		Vector3(0.24, 0.04, gap_width), _mat_coping, false, false)

	# 可开启垂挂警示铁链 (低挂或向一侧解开，不设实体碰撞，方便玩家跨入船厢)
	var chain_segs: int = 7
	for i: int in range(chain_segs):
		var t0: float = float(i) / float(chain_segs)
		var t1: float = float(i + 1) / float(chain_segs)
		var z0: float = lerpf(center.z - half_w, center.z + half_w, t0)
		var z1: float = lerpf(center.z - half_w, center.z + half_w, t1)
		# 悬链弧线，在变体 A 下轻挂，变体 B/C 垂落到底部开启状态
		var sag: float = 0.24 if variant_mode == 0 else 0.72
		var y0: float = center.y + 0.92 - sin(t0 * PI) * sag
		var y1: float = center.y + 0.92 - sin(t1 * PI) * sag
		_add_strut(g, "ChainSeg_%d" % i,
			Vector3(center.x, y0, z0), Vector3(center.x, y1, z1), 0.025, _mat_rubber)


# ==============================================================================
# 4. 下层 E-1(-4m) 水压蓄能泵房与柱塞缸底坑 (X in [22.5..27.8], Z in [18..26])
# ==============================================================================
func _build_e_minus1_pump_house_and_ram_pit(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "EMinus1PumpHouseAndRamPit"
	parent.add_child(g)

	# 泵房地面 (Y = -4.0m, X in [21.0..27.9], Z in [17.5..26.5]) — walkable
	_add_walkable_deck(g, "PumpHouseFloor",
		Vector3(24.45, -4.0, 22.0), Vector3(6.9, 0.30, 9.0), _mat_granite, _mat_coping)

	# 西侧下沉楼梯 (从 E0 0m 沿 Z=17.8..25.8 外侧或南侧下到 E-1 -4m 泵房入口)
	_add_walkable_deck(g, "PumpHouseWestApproach",
		Vector3(20.1, -4.0, 22.0), Vector3(1.8, 0.28, 3.6), _mat_granite, _mat_coping)
	_build_iron_stair_flight(g, "StairE0ToPumpHouse",
		Vector3(19.95, 0.0, 29.8), Vector3(19.95, -4.0, 23.2), 1.15)

	# 底部砖石防潮石灰水渍踢脚线 (lime_waterline_stain)
	_add_box(g, "LimeStainNorth", Vector3(25.15, -3.55, 18.08), Vector3(5.0, 0.65, 0.06), _mat_lime, false, false)
	_add_box(g, "LimeStainSouth", Vector3(25.15, -3.55, 25.92), Vector3(5.0, 0.65, 0.06), _mat_lime, false, false)
	_add_box(g, "LimeStainEast", Vector3(27.42, -3.55, 22.0), Vector3(0.06, 0.65, 7.8), _mat_lime, false, false)

	# 泵房实体砖砌隔墙 (Y = -4.0 .. +3.85m, 高 7.85m)
	# 注意：OccluderInstance3D 仅锚定于此处的实体砖墙！
	# 北墙 (Z = 17.85, X in [22.5..27.8])
	_add_brick_wall_with_occluder(g, "PumpHouseNorthBrickWall",
		Vector3(25.15, -0.075, 17.85), Vector3(5.30, 7.85, 0.42))
	# 南墙 (Z = 26.15, X in [22.5..27.8])
	_add_brick_wall_with_occluder(g, "PumpHouseSouthBrickWall",
		Vector3(25.15, -0.075, 26.15), Vector3(5.30, 7.85, 0.42))
	# 东背墙 (X = 27.65, Z in [18.06..25.94])
	_add_brick_wall_with_occluder(g, "PumpHouseEastBrickWall",
		Vector3(27.65, -0.075, 22.0), Vector3(0.42, 7.85, 7.88))

	# 西入口砖墙 (X = 22.65)：留出中央高拱门洞 (Z in [20.6..23.4], Y in [-4.0..-0.6]) 供玩家进出泵房
	_add_brick_wall_with_occluder(g, "PumpHouseWestBrickNorthPier",
		Vector3(22.65, -0.075, 19.33), Vector3(0.42, 7.85, 2.54))
	_add_brick_wall_with_occluder(g, "PumpHouseWestBrickSouthPier",
		Vector3(22.65, -0.075, 24.67), Vector3(0.42, 7.85, 2.54))
	_add_brick_wall_with_occluder(g, "PumpHouseWestBrickLintel",
		Vector3(22.65, 1.625, 22.0), Vector3(0.42, 4.45, 2.80))

	# 泵房入口花岗岩过梁与门框
	_add_box(g, "PumpHouseDoorHeader", Vector3(22.65, -0.62, 22.0), Vector3(0.50, 0.24, 3.10), _mat_granite, false, false)

	# --------------------------------------------------------------------------
	# 蓄能塔 (Hydraulic Accumulator Tower) @ (25.55, y, 22.0)
	# 变体 B (B_SwungOpenSW1) 升至高压泄汽高位！
	# --------------------------------------------------------------------------
	var is_high_pressure: bool = (variant_mode == 1)
	var acc_lift: float = 2.45 if is_high_pressure else 0.0

	# 蓄能塔混凝土/花岗岩圆形基座与铸铁固定缸筒
	_add_cylinder(g, "AccumulatorPlinth", Vector3(25.55, -3.65, 22.0), 1.38, 0.70, _mat_granite, Vector3.ZERO, true)
	_add_cylinder(g, "AccumulatorLowerCylinder", Vector3(25.55, -2.05, 22.0), 0.72, 2.60, _mat_iron, Vector3.ZERO, true)
	_add_cylinder(g, "AccumulatorGasketCollar", Vector3(25.55, -0.72, 22.0), 0.78, 0.16, _mat_rubber, Vector3.ZERO, false)

	# 亮铜柱塞杆 (高压升起时外露更长)
	var ram_h: float = 1.40 + acc_lift
	_add_cylinder(g, "AccumulatorBrassPlunger",
		Vector3(25.55, -0.70 + ram_h * 0.5, 22.0), 0.34, ram_h, _mat_brass, Vector3.ZERO, true)

	# 蓄能配重铁桶 (随 acc_lift 升降)
	var drum_y: float = -0.35 + acc_lift
	_add_cylinder(g, "AccumulatorBallastDrum",
		Vector3(25.55, drum_y, 22.0), 1.18, 2.15, _mat_iron, Vector3.ZERO, true)
	# 配重桶铆钉箍环
	for ring_dy: float in [-0.85, 0.0, 0.85]:
		_add_cylinder(g, "AccumulatorBand_%.2f" % ring_dy,
			Vector3(25.55, drum_y + ring_dy, 22.0), 1.23, 0.10, _mat_coping, Vector3.ZERO, false)

	# 蓄能塔双侧竖向导向铁柱 (固定在底板与 E1 顶板之间)
	for guide_dz: float in [-1.42, 1.42]:
		_add_box(g, "AccGuidePost_%.2f" % guide_dz,
			Vector3(25.55, -0.1, 22.0 + guide_dz), Vector3(0.16, 7.6, 0.18), _mat_iron, true, false)

	# 变体 B：高压泄汽高位指示与安全泄压阀喷口微光
	if is_high_pressure:
		_add_cylinder(g, "SteamReliefValve", Vector3(25.55, drum_y + 1.28, 22.0), 0.20, 0.42, _mat_brass, Vector3.ZERO, false)
		_add_sphere(g, "SteamReleaseGlowBeacon", Vector3(25.55, drum_y + 1.62, 22.0), 0.24, _mat_gaslamp)
		_add_cylinder(g, "SteamPlumeColumn", Vector3(25.55, drum_y + 2.15, 22.0), 0.16, 0.90, _mat_gaslamp, Vector3.ZERO, false, false)

	# --------------------------------------------------------------------------
	# 高压铸铁输水总管与南北柱塞缸底坑 (Z=13.0 与 Z=31.0 下方)
	# --------------------------------------------------------------------------
	# 主集水歧管 (沿 Z 轴贯通泵房，向南北伸出至南北液压柱塞缸底坑)
	_add_cylinder(g, "MainHighPressureManifold",
		Vector3(24.15, -3.10, 22.0), 0.22, 18.6, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0), true)
	# 支管连向蓄能塔
	_add_cylinder(g, "AccFeedPipe",
		Vector3(24.85, -3.10, 22.0), 0.18, 1.4, _mat_iron, Vector3(0.0, 0.0, PI * 0.5), true)

	# 管路螺栓法兰与橡胶密封垫 + 黄铜截止手轮
	var flange_zs: Array[float] = [19.2, 20.6, 22.0, 23.4, 24.8]
	for fz: float in flange_zs:
		_add_cylinder(g, "PipeFlange_%.1f" % fz,
			Vector3(24.15, -3.10, fz), 0.29, 0.10, _mat_rubber, Vector3(PI * 0.5, 0.0, 0.0), false)
	for vz: float in [20.2, 23.8]:
		_add_cylinder(g, "ValveStem_%.1f" % vz, Vector3(24.15, -2.55, vz), 0.05, 0.85, _mat_brass, Vector3.ZERO, false)
		_add_torus(g, "ValveWheel_%.1f" % vz, Vector3(24.15, -2.10, vz), 0.22, 0.28, _mat_brass, Vector3.ZERO)

	# 南北双柱塞缸底坑 (位于 Y = -4.0m 井底，低于船厢行程，配铸铁缸套、橡胶密封圈与积水底潭)
	var ram_zs: Array[float] = [13.0, 31.0]
	for rz: float in ram_zs:
		_add_walkable_deck(g, "RamPitFloor_%.1f" % rz,
			Vector3(25.0, -4.0, rz), Vector3(5.6, 0.28, 8.6), _mat_brick, _mat_granite)
		_add_cylinder(g, "HydraulicRamCasing_%.1f" % rz,
			Vector3(25.0, -3.15, rz), 0.62, 1.55, _mat_iron, Vector3.ZERO, true)
		_add_cylinder(g, "HydraulicRamGasket_%.1f" % rz,
			Vector3(25.0, -2.36, rz), 0.68, 0.14, _mat_rubber, Vector3.ZERO, false)
		# 井底浅积水 (禁用投影)
		_add_box(g, "RamPitSumpWater_%.1f" % rz,
			Vector3(25.0, -3.76, rz), Vector3(5.0, 0.06, 8.0), _mat_water, false, false, false)

	# --------------------------------------------------------------------------
	# 巨型圆形水压表盘 (直径 1.45m，挂于泵房西内壁醒目位置 X=23.1, Y=-1.45, Z=19.8)
	# --------------------------------------------------------------------------
	_build_giant_pressure_gauge(g, "GiantHydraulicPressureGauge",
		Vector3(23.02, -1.45, 19.65), is_high_pressure)

	# 泵房内两盏煤气壁灯
	_build_gaslamp_post(g, "PumpHouseLampN", Vector3(23.15, -3.85, 18.45))
	_build_gaslamp_post(g, "PumpHouseLampS", Vector3(23.15, -3.85, 25.55))


func _build_giant_pressure_gauge(parent: Node3D, node_name: String, center: Vector3, high_pressure: bool) -> void:
	var g := Node3D.new()
	g.name = node_name
	g.position = center
	parent.add_child(g)

	# 铸铁外壳底座 + 黄铜外圈表框 (面向 +X 泵房内部操作区)
	_add_cylinder(g, "GaugeCase", Vector3(-0.08, 0.0, 0.0), 0.76, 0.22, _mat_iron, Vector3(0.0, 0.0, PI * 0.5), false)
	_add_torus(g, "GaugeBrassBezel", Vector3(0.04, 0.0, 0.0), 0.68, 0.78, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))
	# 白瓷表盘面
	_add_cylinder(g, "GaugePorcelainFace", Vector3(0.03, 0.0, 0.0), 0.67, 0.04, _mat_porcelain, Vector3(0.0, 0.0, PI * 0.5), false)

	# 12 枚刻度辐射块
	for i: int in range(12):
		var ang: float = -PI * 0.75 + float(i) * (PI * 1.5 / 11.0)
		var tick_y: float = cos(ang) * 0.54
		var tick_z: float = sin(ang) * 0.54
		var tick := MeshInstance3D.new()
		tick.name = "Tick_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.03, 0.11, 0.035)
		tick.mesh = box
		tick.material_override = _mat_gaslamp if (i >= 9 and high_pressure) else _mat_iron
		tick.position = Vector3(0.06, tick_y, tick_z)
		tick.rotation = Vector3(-ang, 0.0, 0.0)
		g.add_child(tick)

	# 压力指针：A=常压(0.15 rad)，B=高压红区(1.95 rad)，C=失压偏斜(-1.45 rad)
	var needle_ang: float = 0.15
	if variant_mode == 1:
		needle_ang = 1.95
	elif variant_mode == 2:
		needle_ang = -1.45

	var needle_pivot := Node3D.new()
	needle_pivot.name = "NeedlePivot"
	needle_pivot.position = Vector3(0.08, 0.0, 0.0)
	needle_pivot.rotation = Vector3(-needle_ang, 0.0, 0.0)
	g.add_child(needle_pivot)

	_add_box(needle_pivot, "NeedleBlade", Vector3(0.0, 0.22, 0.0), Vector3(0.025, 0.56, 0.045), _mat_brass, false, false)
	_add_cylinder(g, "NeedleHub", Vector3(0.09, 0.0, 0.0), 0.08, 0.08, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)

	# 连向总管的铜质毛细压力导压管
	_add_cylinder(g, "CapillaryTube", Vector3(0.0, -1.0, 0.0), 0.035, 1.65, _mat_brass, Vector3.ZERO, false)


# ==============================================================================
# 5. 上游断头台水闸门 (变体 C 强制撬开 0.8m 缝隙暗室入口)
# ==============================================================================
func _build_upstream_guillotine_sluice(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "UpstreamGuillotineSluice"
	parent.add_child(g)

	# 上游断头台水闸门框架位于 E0..E1 西侧水渠衔接口 (X = 21.55, Z in [19.8..24.2], Y in [0.0..4.0m])
	var gate_x: float = 21.55
	var gate_z: float = 22.0
	var is_pried_open: bool = (variant_mode == 2)

	# 闸口花岗岩底槛与暗室入口踏面 — walkable
	_add_walkable_deck(g, "SluiceSillFloor",
		Vector3(21.55, 0.0, gate_z), Vector3(1.6, 0.24, 4.4), _mat_granite, _mat_coping)

	# 双侧铸铁闸槽立柱
	for dz: float in [-1.85, 1.85]:
		_add_box(g, "SluiceFramePost_%.2f" % dz,
			Vector3(gate_x, 2.1, gate_z + dz), Vector3(0.38, 4.2, 0.34), _mat_iron, true, false)
		_add_box(g, "SluiceRubberSeal_%.2f" % dz,
			Vector3(gate_x, 2.0, gate_z + dz * 0.90), Vector3(0.14, 3.8, 0.08), _mat_rubber, false, false)

	# 顶部螺杆提升机架与黄铜手轮
	_add_box(g, "SluiceTopBeam", Vector3(gate_x, 4.18, gate_z), Vector3(0.46, 0.32, 4.2), _mat_iron, true, false)
	_add_cylinder(g, "SluiceLeadScrew", Vector3(gate_x, 4.75, gate_z), 0.07, 1.4, _mat_brass, Vector3.ZERO, false)
	_add_torus(g, "SluiceHandwheel", Vector3(gate_x, 5.25, gate_z), 0.34, 0.42, _mat_brass, Vector3.ZERO)

	# 断头台铸铁闸板本体：
	# 变体 A/B：严密落座于 Y=0.12m 橡胶密封底槛；
	# 变体 C (C_Jammed45HalfSwing)：被强行撬开 0.8m 缝隙 (底部抬升至 Y = 0.92m，略微歪斜卡死)，露出暗室入口！
	var gate_h: float = 2.85
	var gate_bottom_y: float = 0.92 if is_pried_open else 0.12
	var gate_leaf := Node3D.new()
	gate_leaf.name = "GuillotineGateLeaf"
	gate_leaf.position = Vector3(gate_x, gate_bottom_y + gate_h * 0.5, gate_z)
	if is_pried_open:
		gate_leaf.rotation = Vector3(0.045, 0.0, 0.0) # 撬开卡死微倾
	g.add_child(gate_leaf)

	_add_box(gate_leaf, "GatePlate", Vector3.ZERO, Vector3(0.18, gate_h, 3.36), _mat_iron, true, false)
	for rib_y: float in [-1.05, 0.0, 1.05]:
		_add_box(gate_leaf, "GateRib_%.2f" % rib_y,
			Vector3(-0.11, rib_y, 0.0), Vector3(0.08, 0.14, 3.32), _mat_iron, false, false)
	_add_box(gate_leaf, "GateBottomRubber",
		Vector3(0.0, -gate_h * 0.5 + 0.05, 0.0), Vector3(0.22, 0.10, 3.36), _mat_rubber, false, false)

	# 变体 C：撬开 0.8m 缝隙内的卡楔铁撬棍、暗室入口通道踏板与微弱警示反光
	if is_pried_open:
		# 卡在 0.8m 缝隙左右两侧的钢楔支撑杆
		_add_strut(g, "PryWedgeNorth",
			Vector3(gate_x - 0.18, 0.12, gate_z - 1.28),
			Vector3(gate_x + 0.08, 0.94, gate_z - 1.18), 0.07, _mat_coping)
		_add_strut(g, "PryWedgeSouth",
			Vector3(gate_x - 0.16, 0.12, gate_z + 1.25),
			Vector3(gate_x + 0.06, 0.96, gate_z + 1.12), 0.07, _mat_brass)
		# 暗室入口延伸短踏板 (引导进入泵房上层暗廊，walkable)
		_add_walkable_deck(g, "DarkChamberEntrySlab",
			Vector3(22.45, 0.0, gate_z), Vector3(1.1, 0.22, 3.1), _mat_brick, _mat_coping)
		# 暗室深处暗红/暖黄检修微光指示
		_add_box(g, "DarkChamberThresholdGlow",
			Vector3(22.75, 0.22, gate_z), Vector3(0.08, 0.06, 1.2), _mat_gaslamp, false, false, false)


# ==============================================================================
# 通用构建辅助方法 (全部零占位、严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _add_brick_wall_with_occluder(parent: Node3D, wall_name: String, center: Vector3, size: Vector3) -> void:
	_add_box(parent, wall_name, center, size, _mat_brick, true, false)

	# 严格遵循要求：OccluderInstance3D 仅锚定于泵房实体砖墙
	var occ := OccluderInstance3D.new()
	occ.name = wall_name + "_Occluder"
	var box_occ := BoxOccluder3D.new()
	box_occ.size = size
	occ.occluder = box_occ
	occ.position = center
	parent.add_child(occ)


func _add_walkable_deck(
	parent: Node3D,
	deck_name: String,
	center: Vector3,
	size: Vector3,
	main_mat: Material,
	edge_mat: Material
) -> void:
	_add_box(parent, deck_name, center, size, main_mat, true, true)
	# 浅白压顶钢边防滑镶条 (纯视觉细化)
	_add_box(parent, deck_name + "_EdgeN",
		Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z - size.z * 0.5 + 0.06),
		Vector3(size.x, 0.024, 0.12), edge_mat, false, false)
	_add_box(parent, deck_name + "_EdgeS",
		Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z + size.z * 0.5 - 0.06),
		Vector3(size.x, 0.024, 0.12), edge_mat, false, false)


func _add_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return

	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	# 上扶手 + 中横杆 + 踢脚挡板
	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_coping)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_iron)
	_add_strut(g, "KickRail", p0 + Vector3(0.0, 0.08, 0.0), p1 + Vector3(0.0, 0.08, 0.0), 0.05, _mat_iron)

	# 沿线立柱 (每 ~1.6m 一根)
	var posts: int = maxi(2, int(ceil(length / 1.6)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_iron, false, false)

	# 简化护栏碰撞墙 (防跌落，不入 walkable)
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


func _build_iron_stair_flight(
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

	# 双侧铸铁斜梁
	var dir_h: Vector3 = Vector3(diff.x, 0.0, diff.z).normalized()
	var side_vec: Vector3 = Vector3(-dir_h.z, 0.0, dir_h.x) * (width * 0.46)
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.12, _mat_iron)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.12, _mat_iron)
	# 双侧斜扶手
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.04, _mat_coping)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.04, _mat_coping)

	# 视觉踏步 (每级 ~0.25m 升程)
	var steps: int = maxi(4, int(round(absf(diff.y) / 0.25)))
	var tread_depth: float = horiz_len / float(steps) + 0.05
	var yaw: float = atan2(diff.x, diff.z)
	for i: int in range(steps):
		var t: float = (float(i) + 0.5) / float(steps)
		var sp: Vector3 = p_start.lerp(p_end, t)
		var tread := MeshInstance3D.new()
		tread.name = "Tread_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.06, tread_depth)
		tread.mesh = box
		tread.material_override = _mat_coping if (i % 4 == 0) else _mat_iron
		tread.position = sp
		tread.rotation.y = yaw
		g.add_child(tread)

	# 平滑斜坡碰撞 Clip (入 &"walkable" 组，消除踏步抖动)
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


func _build_gaslamp_post(parent: Node3D, lamp_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lamp_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "Pole", Vector3(0.0, 1.15, 0.0), 0.045, 2.30, _mat_iron, Vector3.ZERO, false)
	_add_cylinder(g, "Collar", Vector3(0.0, 2.25, 0.0), 0.12, 0.08, _mat_brass, Vector3.ZERO, false)
	_add_sphere(g, "LanternGlow", Vector3(0.0, 2.45, 0.0), 0.16, _mat_gaslamp)
	_add_cylinder(g, "Cap", Vector3(0.0, 2.66, 0.0), 0.18, 0.07, _mat_iron, Vector3.ZERO, false)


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
