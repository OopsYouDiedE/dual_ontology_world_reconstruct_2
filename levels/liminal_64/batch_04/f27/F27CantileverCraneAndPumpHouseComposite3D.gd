@tool
class_name F27CantileverCraneAndPumpHouseComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F27 · 汤普森干船坞阶梯坞壁 (S05-08) — SA-03 东岸悬臂起重机塔与 E2 跨坞操作天桥、北端地下泵房与西岸木脚手架桥
## 统一坐标系：X in [0..28m], Y in [-8..+8m], Z in [0..48m]
## 所有可走面带真实碰撞入 &"walkable" 组，水体与探照灯光束关闭投射阴影。

const F27Materials = preload("res://levels/liminal_64/batch_04/f27/F27Materials.gd")

@export_enum("A_Canonical", "B_FloodedCaissonG1", "C_CollapsedKeelFlood")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_timber: StandardMaterial3D
var _mat_wet_granite: StandardMaterial3D
var _mat_pale_granite: StandardMaterial3D
var _mat_corner_granite: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_algae: StandardMaterial3D
var _mat_steel: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_searchlight: StandardMaterial3D


func plan_kind() -> String:
	return "f27_cantilever_crane_and_pump_house"


func shape_key() -> Array:
	return ["f27_cantilever_crane_pump", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(1.5, 0.0),
		Vector2(27.8, 0.0),
		Vector2(27.8, 46.0),
		Vector2(1.5, 46.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F27CantileverCraneAndPumpHouse"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_east_cantilever_crane_and_e2_bridge(root)
	_build_north_underground_pump_house(root)
	_build_west_scaffold_bridge_and_searchlights(root)
	_build_variant_overlays(root)


func _init_materials() -> void:
	_mat_timber = F27Materials.tarred_keel_block()
	_mat_wet_granite = F27Materials.wet_dark_granite()
	_mat_pale_granite = F27Materials.dry_pale_granite_floor()
	_mat_corner_granite = F27Materials.polished_granite_corner()
	_mat_brass = F27Materials.brass_pump_wheel_and_gauge()
	_mat_algae = F27Materials.dark_green_waterline_stain()
	_mat_steel = F27Materials.riveted_steel_caisson()
	_mat_water = F27Materials.dock_harbor_water()
	_mat_searchlight = F27Materials.searchlight_gas_glow()


# ==============================================================================
# 1. 东岸悬臂船台起重机塔 (X in [24..27.6], Z in [14..32]) 与 E2(+8m) 跨坞操作天桥
# ==============================================================================
func _build_east_cantilever_crane_and_e2_bridge(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "EastCantileverCraneAndE2Bridge"
	parent.add_child(g)

	# 东岸坞顶起重机轨道基座 (Y = 0.0m, X = 24.2 与 X = 27.4, Z in [13..33])
	for rx: float in [24.20, 27.40]:
		_add_box(g, "EastCraneRailBed_%.2f" % rx,
			Vector3(rx, 0.12, 23.0), Vector3(0.42, 0.24, 20.0), _mat_corner_granite, true, false)
		_add_box(g, "EastCraneSteelRail_%.2f" % rx,
			Vector3(rx, 0.30, 23.0), Vector3(0.16, 0.14, 19.6), _mat_steel, false, false)

	# 重型铆接钢起重机门塔立柱 (Z = 14.5, 20.0, 26.0, 31.5; X = 24.2, 27.4; 高 8.0m 至 E2)
	var col_zs: Array[float] = [14.5, 20.0, 26.0, 31.5]
	var col_xs: Array[float] = [24.2, 27.4]
	for cx: float in col_xs:
		for cz: float in col_zs:
			_add_box(g, "CraneTowerCol_%.1f_%.1f" % [cx, cz],
				Vector3(cx, 4.15, cz), Vector3(0.42, 7.90, 0.42), _mat_steel, true, false)
			# 门塔行走大车轮组
			_add_cylinder(g, "CraneBogieWheel_%.1f_%.1f" % [cx, cz],
				Vector3(cx, 0.52, cz), 0.36, 0.28, _mat_steel, Vector3(0.0, 0.0, PI * 0.5), false)

	# 门塔纵横 X 型铆接钢斜撑 (E0..E1 与 E1..E2)
	for i: int in range(col_zs.size() - 1):
		var z0: float = col_zs[i]
		var z1: float = col_zs[i + 1]
		for cx: float in col_xs:
			_add_strut(g, "TowerXBrace1_%.1f_%d" % [cx, i], Vector3(cx, 0.6, z0), Vector3(cx, 4.0, z1), 0.14, _mat_steel)
			_add_strut(g, "TowerXBrace2_%.1f_%d" % [cx, i], Vector3(cx, 4.0, z0), Vector3(cx, 0.6, z1), 0.14, _mat_steel)
			_add_strut(g, "TowerXBrace3_%.1f_%d" % [cx, i], Vector3(cx, 4.0, z0), Vector3(cx, 7.8, z1), 0.14, _mat_steel)
			_add_strut(g, "TowerXBrace4_%.1f_%d" % [cx, i], Vector3(cx, 7.8, z0), Vector3(cx, 4.0, z1), 0.14, _mat_steel)

	# 24° 起重机塔折坡 (tan(24°) ≈ 0.4452 -> 4.0m 高差对应水平长 8.98m，精确 24° 折返爬升！)
	# 第一段折坡：从 E0(0.0m, Z=14.6) 沿 X=25.0 爬升至 E1(4.0m, Z=23.6)
	_build_24deg_ramp(g, "CraneTowerRampFlight1",
		Vector3(25.0, 0.0, 14.6), Vector3(25.0, 4.0, 23.58), 1.25)
	# E1(+4.0m) 折返休息平台 (X in [24.2..27.4], Z in [23.58..25.60]) — walkable
	_add_walkable_deck(g, "CraneTowerMidLandingE1",
		Vector3(25.80, 4.0, 24.60), Vector3(3.20, 0.22, 2.04), _mat_steel, _mat_corner_granite)
	# 第二段折坡：从 E1(4.0m, Z=23.58) 沿 X=26.6 反向爬升至 E2(8.0m, Z=14.6)
	_build_24deg_ramp(g, "CraneTowerRampFlight2",
		Vector3(26.6, 4.0, 23.58), Vector3(26.6, 8.0, 14.6), 1.25)

	# E2(+8.0m) 起重机塔顶主操作平台 (X in [24.0..27.6], Z in [14.0..32.0]) — walkable
	_add_walkable_deck(g, "E2CraneTowerTopDeck",
		Vector3(25.80, 8.0, 23.0), Vector3(3.60, 0.26, 18.0), _mat_steel, _mat_corner_granite)
	_add_railing(g, "E2TowerRailE", Vector3(27.54, 8.13, 14.1), Vector3(27.54, 8.13, 31.9), 1.05)
	_add_railing(g, "E2TowerRailN", Vector3(24.06, 8.13, 14.1), Vector3(27.54, 8.13, 14.1), 1.05)
	_add_railing(g, "E2TowerRailS", Vector3(24.06, 8.13, 31.9), Vector3(27.54, 8.13, 31.9), 1.05)
	_add_railing(g, "E2TowerRailWN", Vector3(24.06, 8.13, 14.1), Vector3(24.06, 8.13, 22.15), 1.05)
	_add_railing(g, "E2TowerRailWS", Vector3(24.06, 8.13, 23.85), Vector3(24.06, 8.13, 31.9), 1.05)

	# 塔顶东侧铸铁配重块箱与黄铜卷扬控制手柄台
	_add_box(g, "CraneCounterweightBox", Vector3(26.7, 7.15, 23.0), Vector3(1.50, 1.45, 3.20), _mat_wet_granite, true, false)
	_add_box(g, "CraneOperatorConsole", Vector3(24.75, 8.68, 21.4), Vector3(0.95, 1.08, 1.35), _mat_steel, true, false)
	_add_cylinder(g, "CraneBrassControlWheel", Vector3(24.25, 8.95, 21.4), 0.26, 0.08, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)

	# --------------------------------------------------------------------------
	# 向西探出跨坞的 E2(+8.0m) 悬臂操作天桥 (Z = 23.0m, X in [5.8..24.1], 宽 1.65m)
	# --------------------------------------------------------------------------
	_add_walkable_deck(g, "E2CrossDockCantileverWalkway",
		Vector3(14.95, 8.0, 23.0), Vector3(18.30, 0.24, 1.65), _mat_steel, _mat_corner_granite)
	_add_railing(g, "E2CantileverRailN", Vector3(5.9, 8.12, 22.22), Vector3(24.06, 8.12, 22.22), 1.05)
	_add_railing(g, "E2CantileverRailS", Vector3(5.9, 8.12, 23.78), Vector3(24.06, 8.12, 23.78), 1.05)
	_add_railing(g, "E2CantileverTipRailW", Vector3(5.9, 8.12, 22.22), Vector3(5.9, 8.12, 23.78), 1.05)

	# 悬臂底腹渐变深钢桁架 (从东岸支撑端 Y=5.2 斜向上收束至西端悬臂尖 Y=7.75)
	for side_z: float in [22.22, 23.78]:
		_add_strut(g, "CantileverLowerChord_%.2f" % side_z,
			Vector3(24.1, 5.2, side_z), Vector3(6.0, 7.82, side_z), 0.20, _mat_steel)
		for k: int in range(6):
			var x0: float = lerpf(24.1, 6.0, float(k) / 6.0)
			var x1: float = lerpf(24.1, 6.0, float(k + 1) / 6.0)
			var y0: float = lerpf(5.2, 7.82, float(k) / 6.0)
			var y1: float = lerpf(5.2, 7.82, float(k + 1) / 6.0)
			_add_strut(g, "CantileverWebV_%d_%.2f" % [k, side_z], Vector3(x0, y0, side_z), Vector3(x0, 7.9, side_z), 0.12, _mat_steel)
			_add_strut(g, "CantileverWebD_%d_%.2f" % [k, side_z], Vector3(x0, y0, side_z), Vector3(x1, 7.9, side_z), 0.10, _mat_steel)

	# 悬臂吊钩小车、滑轮组与西尖端下挂探照灯
	_add_box(g, "CantileverHoistTrolley", Vector3(14.0, 6.25, 23.0), Vector3(1.85, 0.65, 1.55), _mat_steel, false, false)
	_add_cylinder(g, "CantileverHookCable", Vector3(14.0, 4.10, 23.0), 0.045, 3.6, _mat_steel, Vector3.ZERO, false)
	_add_torus(g, "CantileverBrassHookSheave", Vector3(14.0, 2.25, 23.0), 0.18, 0.30, _mat_brass, Vector3.ZERO)
	_build_searchlight_fixture(g, "CantileverTipSearchlight", Vector3(6.2, 7.45, 23.0), Vector3(0.35, 0.0, -0.35))


# ==============================================================================
# 2. 北端地下泵房与液压闸阀室 (Z in [0..5.5], Y in [-8..-4])
# ==============================================================================
func _build_north_underground_pump_house(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "NorthUndergroundPumpHouse"
	parent.add_child(g)

	var is_flood_b: bool = (variant_mode == 1)

	# 泵房花岗岩地面 (Y = -8.0m, X in [5.5..22.5], Z in [0.0..5.6]) — walkable
	_add_walkable_deck(g, "NorthPumpHouseFloor",
		Vector3(14.0, -8.0, 2.80), Vector3(17.0, 0.28, 5.60), _mat_pale_granite, _mat_corner_granite)

	# 泵房厚花岗岩围墙与顶盖 (Y = -8.0 .. -4.0m)
	_add_box(g, "PumpHouseNorthBackWall", Vector3(14.0, -6.0, 0.25), Vector3(17.0, 4.0, 0.50), _mat_wet_granite, true, false)
	_add_box(g, "PumpHouseWestWall", Vector3(5.75, -6.0, 2.80), Vector3(0.50, 4.0, 5.20), _mat_wet_granite, true, false)
	_add_box(g, "PumpHouseEastWall", Vector3(22.25, -6.0, 2.80), Vector3(0.50, 4.0, 5.20), _mat_wet_granite, true, false)
	# 南侧隔墙留中央与东西检修拱门通往干船坞底
	_add_box(g, "PumpHouseSouthPierW", Vector3(7.6, -6.0, 5.35), Vector3(3.4, 4.0, 0.44), _mat_wet_granite, true, false)
	_add_box(g, "PumpHouseSouthPierMid", Vector3(14.0, -6.0, 5.35), Vector3(3.8, 4.0, 0.44), _mat_wet_granite, true, false)
	_add_box(g, "PumpHouseSouthPierE", Vector3(20.4, -6.0, 5.35), Vector3(3.4, 4.0, 0.44), _mat_wet_granite, true, false)
	_add_box(g, "PumpHouseRoofSlab", Vector3(14.0, -3.92, 2.80), Vector3(17.2, 0.30, 5.80), _mat_wet_granite, true, true)

	# 底部深绿水线藻渍踢脚线 (dark_green_waterline_stain)
	_add_box(g, "PumpHouseAlgaeBandN", Vector3(14.0, -7.45, 0.52), Vector3(16.0, 0.72, 0.06), _mat_algae, false, false)

	# 三台大型离心抽水泵蜗壳 (X = 9.4, 14.0, 18.6; Z = 2.45; Y = -6.75m)
	var pump_xs: Array[float] = [9.4, 14.0, 18.6]
	for px: float in pump_xs:
		_add_box(g, "PumpPlinth_%.1f" % px, Vector3(px, -7.65, 2.45), Vector3(2.2, 0.44, 1.8), _mat_wet_granite, true, false)
		# 蜗壳圆筒 (离心泵主体)
		_add_cylinder(g, "CentrifugalPumpVolute_%.1f" % px,
			Vector3(px, -6.65, 2.45), 0.92, 0.85, _mat_steel, Vector3(0.0, 0.0, PI * 0.5), true)
		# 垂直出水管与吸水管
		_add_cylinder(g, "PumpDischargeRiser_%.1f" % px,
			Vector3(px + 0.55, -5.60, 2.45), 0.24, 2.80, _mat_steel, Vector3.ZERO, true)
		_add_cylinder(g, "PumpBrassGauge_%.1f" % px,
			Vector3(px, -6.65, 2.95), 0.24, 0.10, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)

	# 横向汇流总管与 4 组黄铜泵闸轮 (Z = 4.25m)
	_add_cylinder(g, "PumpHouseHeaderPipe",
		Vector3(14.0, -5.05, 3.65), 0.28, 15.2, _mat_steel, Vector3(0.0, 0.0, PI * 0.5), true)
	var valve_lift: float = 0.22 if is_flood_b else 0.0
	for vx: float in [8.2, 11.8, 16.2, 19.8]:
		_add_cylinder(g, "HydraulicValveBody_%.1f" % vx,
			Vector3(vx, -7.25, 4.30), 0.24, 1.15, _mat_steel, Vector3.ZERO, true)
		_add_cylinder(g, "HydraulicValveStem_%.1f" % vx,
			Vector3(vx, -6.45 + valve_lift, 4.30), 0.055, 0.90, _mat_brass, Vector3.ZERO, false)
		_add_torus(g, "BrassPumpValveWheel_%.1f" % vx,
			Vector3(vx, -5.98 + valve_lift, 4.30), 0.26, 0.34, _mat_brass, Vector3.ZERO)

	# 白瓷吃水尺 (垂直立于北端泵房南立面双侧 X=6.3 与 X=21.7, Z=5.62, 贯通 Y=-8.0..0.0m)
	for dx: float in [6.3, 21.7]:
		_add_box(g, "DraftGaugeBoard_%.1f" % dx,
			Vector3(dx, -4.0, 5.62), Vector3(0.38, 7.80, 0.08), _mat_corner_granite, false, false)
		for tick_i: int in range(8):
			var ty: float = -7.5 + float(tick_i) * 1.0
			_add_box(g, "DraftTick_%.1f_%d" % [dx, tick_i],
				Vector3(dx, ty, 5.68), Vector3(0.28, 0.06, 0.04), _mat_brass, false, false)


# ==============================================================================
# 3. 西岸临时木脚手架桥 (留 2.4m 可跳缺口与 1.2m 碰撞宽) 与探照灯支架
# ==============================================================================
func _build_west_scaffold_bridge_and_searchlights(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "WestScaffoldBridgeAndSearchlights"
	parent.add_child(g)

	# 西岸临时木脚手架桥 (X = 4.60, 严格碰撞宽 1.20m, Y = 0.0m)
	# 精确留出 2.4m 可跳缺口：北段 Z in [8.0..21.8] (长 13.8m)，南段 Z in [24.2..38.0] (长 13.8m)
	var scaffold_segs: Array[Vector2] = [Vector2(8.0, 21.8), Vector2(24.2, 38.0)]
	for s_idx: int in range(scaffold_segs.size()):
		var seg: Vector2 = scaffold_segs[s_idx]
		var seg_len: float = seg.y - seg.x
		var seg_cz: float = (seg.x + seg.y) * 0.5
		# 可走木跳板桥面 (碰撞宽严格 1.20m，入 &"walkable")
		_add_walkable_deck(g, "WestScaffoldDeck_%d" % s_idx,
			Vector3(4.60, 0.0, seg_cz), Vector3(1.20, 0.18, seg_len), _mat_timber, _mat_corner_granite)

		# 脚手架焦油木立柱 (下撑至 Y = -4.0m 阶梯坞壁，每隔 3.4m 一排)
		var posts: int = 5
		for p_i: int in range(posts):
			var pz: float = lerpf(seg.x + 0.3, seg.y - 0.3, float(p_i) / float(posts - 1))
			_add_cylinder(g, "ScaffoldPostW_%d_%d" % [s_idx, p_i],
				Vector3(4.06, -1.9, pz), 0.10, 4.1, _mat_timber, Vector3.ZERO, true)
			_add_cylinder(g, "ScaffoldPostE_%d_%d" % [s_idx, p_i],
				Vector3(5.14, -1.9, pz), 0.10, 4.1, _mat_timber, Vector3.ZERO, true)
			if p_i < posts - 1:
				var pz_next: float = lerpf(seg.x + 0.3, seg.y - 0.3, float(p_i + 1) / float(posts - 1))
				_add_strut(g, "ScaffoldBrace_%d_%d" % [s_idx, p_i],
					Vector3(5.14, -3.5, pz), Vector3(5.14, -0.2, pz_next), 0.08, _mat_timber)

		# 西侧单边安全护栏 (东侧临坞面低挡板，两端缺口边缘完全敞开方便起跳跨越 2.4m 缺口)
		_add_railing(g, "WestScaffoldRail_%d" % s_idx,
			Vector3(4.04, 0.09, seg.x + 0.2), Vector3(4.04, 0.09, seg.y - 0.2), 1.02)

	# 2.4m 可跳缺口两岸泛白起跳石沿标识 (Z = 21.72 与 Z = 24.28)
	_add_box(g, "JumpGapTakeoffLipN", Vector3(4.60, 0.11, 21.70), Vector3(1.20, 0.05, 0.24), _mat_corner_granite, false, false)
	_add_box(g, "JumpGapTakeoffLipS", Vector3(4.60, 0.11, 24.30), Vector3(1.20, 0.05, 0.24), _mat_corner_granite, false, false)

	# 西岸与东岸重型探照灯支架 (各配三脚钢架、黄铜灯壳与发光灯面)
	var west_lamp_zs: Array[float] = [12.0, 21.2, 24.8, 36.0]
	for lz: float in west_lamp_zs:
		_build_searchlight_stand(g, "WestSearchlightStand_Z%.1f" % lz, Vector3(3.15, 0.0, lz), true)
	for ez: float in [13.2, 32.8]:
		_build_searchlight_stand(g, "EastSearchlightStand_Z%.1f" % ez, Vector3(24.5, 0.0, ez), false)


func _build_searchlight_stand(parent: Node3D, stand_name: String, base_pos: Vector3, face_east: bool) -> void:
	var g := Node3D.new()
	g.name = stand_name
	g.position = base_pos
	parent.add_child(g)

	# 三脚铆接钢支架
	_add_strut(g, "TripodLegA", Vector3(-0.55, 0.0, -0.55), Vector3(0.0, 2.15, 0.0), 0.08, _mat_steel)
	_add_strut(g, "TripodLegB", Vector3(0.55, 0.0, -0.55), Vector3(0.0, 2.15, 0.0), 0.08, _mat_steel)
	_add_strut(g, "TripodLegC", Vector3(0.0, 0.0, 0.65), Vector3(0.0, 2.15, 0.0), 0.08, _mat_steel)
	_add_cylinder(g, "StandHead", Vector3(0.0, 2.25, 0.0), 0.18, 0.22, _mat_brass, Vector3.ZERO, true)

	var aim_rot := Vector3(0.0, 0.0, -0.35 if face_east else 0.35)
	_build_searchlight_fixture(g, "LampHead", Vector3(0.0, 2.55, 0.0), aim_rot)


func _build_searchlight_fixture(parent: Node3D, fix_name: String, pos: Vector3, rot: Vector3) -> void:
	var g := Node3D.new()
	g.name = fix_name
	g.position = pos
	g.rotation = rot
	parent.add_child(g)

	_add_cylinder(g, "Housing", Vector3.ZERO, 0.34, 0.58, _mat_steel, Vector3(0.0, 0.0, PI * 0.5), false)
	_add_cylinder(g, "BrassRim", Vector3(0.28, 0.0, 0.0), 0.36, 0.08, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)
	_add_cylinder(g, "GlowLens", Vector3(0.32, 0.0, 0.0), 0.30, 0.05, _mat_searchlight, Vector3(0.0, 0.0, PI * 0.5), false, false)


# ==============================================================================
# 4. 变体专属叠加层 (变体 B 蓄水沉箱 G1 / 变体 C 龙骨墩倾覆溃水)
# ==============================================================================
func _build_variant_overlays(parent: Node3D) -> void:
	if variant_mode == 1:
		# 变体 B (B_FloodedCaissonG1)：北端泵房水池高水位淹没面 + 探照灯斜射光柱 (均关闭阴影)
		var g := Node3D.new()
		g.name = "VariantB_FloodedCaissonOverlay"
		parent.add_child(g)
		_add_box(g, "PumpHouseFloodWater",
			Vector3(14.0, -5.8, 2.8), Vector3(16.0, 0.08, 4.8), _mat_water, false, false, false)
		for lz: float in [12.0, 24.8]:
			_add_cylinder(g, "SearchlightBeamCone_%.1f" % lz,
				Vector3(8.5, 0.4, lz), 1.65, 11.2, _mat_searchlight, Vector3(0.0, 0.0, 1.18), false, false)

	elif variant_mode == 2:
		# 变体 C (C_CollapsedKeelFlood)：龙骨木墩冲垮散落于北泵房门口与西脚手架底部 + 溃水涌流
		var g := Node3D.new()
		g.name = "VariantC_CollapsedKeelFlood"
		parent.add_child(g)

		var timber_pts: Array[Vector3] = [
			Vector3(10.5, -7.45, 6.2), Vector3(12.2, -7.25, 6.8),
			Vector3(15.8, -7.45, 6.4), Vector3(17.4, -7.15, 7.1),
			Vector3(5.6, -3.55, 22.8), Vector3(6.2, -3.35, 23.6),
		]
		for idx: int in range(timber_pts.size()):
			var tp: Vector3 = timber_pts[idx]
			var kb := MeshInstance3D.new()
			kb.name = "CollapsedKeelBlock_%d" % idx
			var bm := BoxMesh.new()
			bm.size = Vector3(1.8, 0.55, 0.65)
			kb.mesh = bm
			kb.material_override = _mat_timber
			kb.position = tp
			kb.rotation = Vector3(0.18 * float(idx % 3), 0.72 * float(idx), 0.25)
			g.add_child(kb)

		# 北泵房闸口涌出洪水白沫浪带 (关闭阴影)
		_add_box(g, "PumpHouseSurgeFoam",
			Vector3(14.0, -7.4, 6.0), Vector3(14.2, 0.25, 3.6), _mat_water, false, false, false)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _build_24deg_ramp(parent: Node3D, ramp_name: String, p0: Vector3, p1: Vector3, width: float) -> void:
	var g := Node3D.new()
	g.name = ramp_name
	parent.add_child(g)

	var diff: Vector3 = p1 - p0
	var horiz_len: float = Vector2(diff.x, diff.z).length()
	var total_len: float = diff.length()
	if total_len < 0.1:
		return

	var yaw: float = atan2(diff.x, diff.z)
	var pitch: float = atan2(diff.y, horiz_len)
	var center: Vector3 = (p0 + p1) * 0.5 - Vector3(0.0, 0.08, 0.0)

	# 坡面钢板与防滑花岗岩边条
	var mi := MeshInstance3D.new()
	mi.name = "RampDeck"
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.16, total_len)
	mi.mesh = bm
	mi.material_override = _mat_steel
	mi.position = center
	mi.rotation = Vector3(-pitch, yaw, 0.0)
	g.add_child(mi)

	# 双侧斜扶手
	var dir_h: Vector3 = Vector3(diff.x, 0.0, diff.z).normalized()
	var side_vec: Vector3 = Vector3(-dir_h.z, 0.0, dir_h.x) * (width * 0.48)
	_add_strut(g, "RampRailL",
		p0 + side_vec + Vector3(0.0, 1.0, 0.0),
		p1 + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_corner_granite)
	_add_strut(g, "RampRailR",
		p0 - side_vec + Vector3(0.0, 1.0, 0.0),
		p1 - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_corner_granite)

	# 平滑斜坡碰撞体 (入 &"walkable" 组)
	var body := StaticBody3D.new()
	body.name = "RampWalkableCol"
	body.add_to_group(&"walkable")
	body.position = center
	body.rotation = Vector3(-pitch, yaw, 0.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.18, total_len)
	col.shape = shape
	body.add_child(col)
	g.add_child(body)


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
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z - size.z * 0.5 + 0.05),
			Vector3(size.x, 0.024, 0.10), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeS",
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z + size.z * 0.5 - 0.05),
			Vector3(size.x, 0.024, 0.10), edge_mat, false, false)
	else:
		_add_box(parent, deck_name + "_EdgeW",
			Vector3(center.x - size.x * 0.5 + 0.05, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.10, 0.024, size.z), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeE",
			Vector3(center.x + size.x * 0.5 - 0.05, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.10, 0.024, size.z), edge_mat, false, false)


func _add_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_corner_granite)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_steel)

	var posts: int = maxi(2, int(ceil(length / 2.0)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_steel, false, false)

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
