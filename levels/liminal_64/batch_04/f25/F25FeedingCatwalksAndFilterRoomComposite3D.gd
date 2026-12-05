@tool
class_name F25FeedingCatwalksAndFilterRoomComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F25 · 地下玻璃水族馆 (S02-09) — SA-03 E1 投喂栈道与跨缸短桥、E2 缸顶维护宽沿与防软锁格栅、E-2 砂缸过滤机房与泵房控制室
## 统一坐标系：X in [0..24m], Y in [-8..+8m], Z in [0..36m]
## OccluderInstance3D 仅锚定于 E-2(-8m) 地下泵房控制室实体玄武岩墙体。
## 所有玻璃与水体网格关闭投射阴影，可走面全部带真实碰撞入 &"walkable" 组。

const F25Materials = preload("res://levels/liminal_64/batch_04/f25/F25Materials.gd")

@export_enum("A_Canonical", "B_FullFloodOpticW3", "C_DrainedShatteredTank")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_iron: StandardMaterial3D
var _mat_basalt: StandardMaterial3D
var _mat_terrazzo: StandardMaterial3D
var _mat_marble: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_verdigris: StandardMaterial3D
var _mat_salt: StandardMaterial3D
var _mat_sconce: StandardMaterial3D


func plan_kind() -> String:
	return "f25_feeding_catwalks_and_filter_room"


func shape_key() -> Array:
	return ["f25_feeding_filter_room", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.8, 1.0),
		Vector2(23.2, 1.0),
		Vector2(23.2, 35.0),
		Vector2(0.8, 35.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F25FeedingCatwalksAndFilterRoom"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_e1_feeding_catwalks_and_bridges(root)
	_build_e2_tank_rim_airpump_and_safety_grate(root)
	_build_e_minus2_filter_room_and_control_room(root)


func _init_materials() -> void:
	_mat_iron = F25Materials.blackened_cast_iron()
	_mat_basalt = F25Materials.wet_basalt_grotto()
	_mat_terrazzo = F25Materials.grey_terrazzo_floor()
	_mat_marble = F25Materials.pale_marble_coping()
	_mat_brass = F25Materials.brass_pump_valve()
	_mat_glass = F25Materials.thick_cast_glass()
	_mat_water = F25Materials.aquarium_deep_water()
	_mat_verdigris = F25Materials.verdigris_copper_trim()
	_mat_salt = F25Materials.salt_frost_puddle()
	_mat_sconce = F25Materials.gallery_gas_sconce_glow()


# ==============================================================================
# 1. E1(+4m) 缸中层钢构投喂栈道与跨缸检修短桥 (净高 3.4m、碰撞宽 1.15m)
# ==============================================================================
func _build_e1_feeding_catwalks_and_bridges(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E1FeedingCatwalksAndBridges"
	parent.add_child(g)

	# 沿双侧巨缸内沿布设：西栈道 X=7.60，东栈道 X=16.40，碰撞宽严格 1.15m，顶部净高 3.4m (Y=4.0..7.4m 无阻挡)
	for side_x: float in [7.60, 16.40]:
		var is_west: bool = (side_x < 12.0)
		var tag: String = "West" if is_west else "East"
		var tank_edge_x: float = 6.95 if is_west else 17.05
		var hall_edge_x: float = 8.15 if is_west else 15.85

		# 钢构投喂栈道主面 (碰撞宽 1.15m，入 &"walkable")
		_add_walkable_deck(g, "E1%sFeedingCatwalk" % tag,
			Vector3(side_x, 4.0, 18.0), Vector3(1.15, 0.20, 30.0), _mat_iron, _mat_marble)

		# 0.5m 割边止水槛 (高 0.50m) + 磨白大理石台沿 (紧贴缸壁侧)
		_add_box(g, "E1%sWaterstopCurb" % tag,
			Vector3(tank_edge_x, 4.35, 18.0), Vector3(0.22, 0.50, 30.0), _mat_basalt, true, false)
		_add_box(g, "E1%sMarbleCoping" % tag,
			Vector3(tank_edge_x, 4.63, 18.0), Vector3(0.28, 0.08, 30.0), _mat_marble, false, false)

		# 下方铸铁悬挑牛腿托架 (每隔 4.0m)
		for bz: float in [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0]:
			_add_strut(g, "E1%sBracket_%.0f" % [tag, bz],
				Vector3(tank_edge_x, 2.75, bz), Vector3(hall_edge_x, 3.92, bz), 0.12, _mat_iron)

		# 铜栏 (verdigris_copper_trim)：在三座跨缸检修短桥 Z=10, 18, 26 处精确留出 1.2m 铰链破口！
		# 破口区间：[9.4..10.6], [17.4..18.6], [25.4..26.6]
		var rail_spans: Array[Vector2] = [
			Vector2(3.1, 9.4),
			Vector2(10.6, 17.4),
			Vector2(18.6, 25.4),
			Vector2(26.6, 32.9),
		]
		for r_idx: int in range(rail_spans.size()):
			var sp: Vector2 = rail_spans[r_idx]
			_add_copper_railing(g, "E1%sCopperRail_%d" % [tag, r_idx],
				Vector3(hall_edge_x, 4.10, sp.x), Vector3(hall_edge_x, 4.10, sp.y), 1.05)

		# 1.2m 铰链破口：双侧黄铜铰链立柱 + 向内微敞的铜质铰链小门
		for gap_z: float in [10.0, 18.0, 26.0]:
			for dz: float in [-0.60, 0.60]:
				_add_cylinder(g, "E1%sHingePost_%.0f_%.2f" % [tag, gap_z, dz],
					Vector3(hall_edge_x, 4.66, gap_z + dz), 0.055, 1.12, _mat_brass, Vector3.ZERO, true)
			# 半开铰链铜门扇 (视觉细节，留空通道不挡碰撞)
			var swing_dir: float = -1.0 if is_west else 1.0
			_add_strut(g, "E1%sHingedGateLeaf_%.0f" % [tag, gap_z],
				Vector3(hall_edge_x, 4.72, gap_z - 0.60),
				Vector3(hall_edge_x + swing_dir * 0.48, 4.72, gap_z - 1.02), 0.05, _mat_verdigris)

	# 三座跨缸检修短桥 (Z = 10, 18, 26m，跨 X in [8.15..15.85]，碰撞宽 1.15m，入 &"walkable")
	for bridge_z: float in [10.0, 18.0, 26.0]:
		_add_walkable_deck(g, "E1CrossTankBridge_Z%.0f" % bridge_z,
			Vector3(12.0, 4.0, bridge_z), Vector3(7.70, 0.20, 1.15), _mat_iron, _mat_marble)
		_add_copper_railing(g, "E1BridgeRailN_Z%.0f" % bridge_z,
			Vector3(8.25, 4.10, bridge_z - 0.54), Vector3(15.75, 4.10, bridge_z - 0.54), 1.05)
		_add_copper_railing(g, "E1BridgeRailS_Z%.0f" % bridge_z,
			Vector3(8.25, 4.10, bridge_z + 0.54), Vector3(15.75, 4.10, bridge_z + 0.54), 1.05)
		# 桥中壁灯标柱
		_build_sconce_post(g, "E1BridgeSconce_Z%.0f" % bridge_z, Vector3(12.0, 4.10, bridge_z - 0.54))

	# E1(+4m) -> E2(+8m) 钢构检修梯 (北端两侧 Z = 3.2..9.6，紧贴外沿，平滑 walkable 斜坡碰撞)
	_build_steel_stair_flight(g, "StairE1ToE2West",
		Vector3(7.60, 4.0, 9.2), Vector3(6.25, 8.0, 2.8), 1.10)
	_build_steel_stair_flight(g, "StairE1ToE2East",
		Vector3(16.40, 4.0, 26.8), Vector3(17.75, 8.0, 33.2), 1.10)


# ==============================================================================
# 2. E2(+8m) 缸顶 1.5m 维护宽沿、气泵桥、采光井内环检修道与水下 0.4m 安全格栅/20°登岸坡
# ==============================================================================
func _build_e2_tank_rim_airpump_and_safety_grate(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E2TankRimAndSafetyGrate"
	parent.add_child(g)

	var is_flood_b: bool = (variant_mode == 1)
	var is_drained_c: bool = (variant_mode == 2)

	# 缸顶 1.5m 维护宽沿 + 采光井内环检修道 (全入 &"walkable")
	# 西宽沿：X in [5.50..7.00] (宽 1.50m), Z in [2.0..34.0]
	_add_walkable_deck(g, "E2WestMaintenanceRim",
		Vector3(6.25, 8.0, 18.0), Vector3(1.50, 0.24, 32.0), _mat_terrazzo, _mat_marble)
	# 东宽沿：X in [17.00..18.50] (宽 1.50m), Z in [2.0..34.0]
	_add_walkable_deck(g, "E2EastMaintenanceRim",
		Vector3(17.75, 8.0, 18.0), Vector3(1.50, 0.24, 32.0), _mat_terrazzo, _mat_marble)
	# 北/南采光井内环检修道：Z in [2.0..3.5] 与 Z in [32.5..34.0], X in [7.0..17.0]
	_add_walkable_deck(g, "E2NorthSkylightRing",
		Vector3(12.0, 8.0, 2.75), Vector3(10.0, 0.24, 1.50), _mat_terrazzo, _mat_marble)
	_add_walkable_deck(g, "E2SouthSkylightRing",
		Vector3(12.0, 8.0, 33.25), Vector3(10.0, 0.24, 1.50), _mat_terrazzo, _mat_marble)

	# 采光井内环铜护栏 (在气泵桥 Z=17.2..18.8 处留口)
	_add_copper_railing(g, "E2SkylightRailWN", Vector3(6.95, 8.12, 3.5), Vector3(6.95, 8.12, 17.2), 1.05)
	_add_copper_railing(g, "E2SkylightRailWS", Vector3(6.95, 8.12, 18.8), Vector3(6.95, 8.12, 32.5), 1.05)
	_add_copper_railing(g, "E2SkylightRailEN", Vector3(17.05, 8.12, 3.5), Vector3(17.05, 8.12, 17.2), 1.05)
	_add_copper_railing(g, "E2SkylightRailES", Vector3(17.05, 8.12, 18.8), Vector3(17.05, 8.12, 32.5), 1.05)
	_add_copper_railing(g, "E2SkylightRailN", Vector3(6.95, 8.12, 3.45), Vector3(17.05, 8.12, 3.45), 1.05)
	_add_copper_railing(g, "E2SkylightRailS", Vector3(6.95, 8.12, 32.55), Vector3(17.05, 8.12, 32.55), 1.05)

	# 气泵桥 (横跨中央采光井 Z = 18.0m, X in [7.0..17.0], 宽 1.60m, &"walkable")
	_add_walkable_deck(g, "E2AirPumpBridge",
		Vector3(12.0, 8.0, 18.0), Vector3(10.0, 0.24, 1.60), _mat_iron, _mat_marble)
	_add_copper_railing(g, "E2AirPumpRailN", Vector3(7.0, 8.12, 17.24), Vector3(17.0, 8.12, 17.24), 1.05)
	_add_copper_railing(g, "E2AirPumpRailS", Vector3(7.0, 8.12, 18.76), Vector3(17.0, 8.12, 18.76), 1.05)

	# 气泵桥双台铸铁增氧压气机、黄铜分气阀组与垂入巨缸的铜绿气管
	for comp_x: float in [9.6, 14.4]:
		_add_cylinder(g, "AirCompressorDrum_%.1f" % comp_x,
			Vector3(comp_x, 8.65, 17.65), 0.36, 1.30, _mat_iron, Vector3(0.0, 0.0, PI * 0.5), true)
		_add_cylinder(g, "AirManifoldValve_%.1f" % comp_x,
			Vector3(comp_x, 9.08, 17.65), 0.12, 0.35, _mat_brass, Vector3.ZERO, false)
	_add_cylinder(g, "AerationDropPipeW", Vector3(5.15, 6.2, 18.0), 0.08, 3.6, _mat_verdigris, Vector3.ZERO, false)
	_add_cylinder(g, "AerationDropPipeE", Vector3(18.85, 6.2, 18.0), 0.08, 3.6, _mat_verdigris, Vector3.ZERO, false)

	# 水下 0.4m 透光安全格栅 (Y = 7.60m) + 20° 防滑登岸检修坡防软锁！
	# 位于西巨缸顶 (X in [1.4..5.5]) 与东巨缸顶 (X in [18.5..22.6])，Z in [4.0..32.0]
	for is_west: bool in [true, false]:
		var tag: String = "West" if is_west else "East"
		var grate_cx: float = 3.45 if is_west else 20.55
		# 平整 walkable 安全格栅碰撞体 (置于 Y=7.55m，承接落水玩家防沉底软锁)
		_add_box_collider_only(g, "E2%sUnderwaterGrateCol" % tag,
			Vector3(grate_cx, 7.55, 18.0), Vector3(4.10, 0.10, 28.0), true)

		# 视觉透光格栅肋条 (纵横铸铁肋条，留大孔隙透光)
		for z_i: int in range(15):
			var gz: float = 4.0 + float(z_i) * 2.0
			_add_box(g, "E2%sGrateCrossBar_%d" % [tag, z_i],
				Vector3(grate_cx, 7.58, gz), Vector3(4.05, 0.06, 0.12), _mat_iron, false, false)
		for x_off: float in [-1.5, -0.5, 0.5, 1.5]:
			_add_box(g, "E2%sGrateLongBar_%.1f" % [tag, x_off],
				Vector3(grate_cx + x_off, 7.58, 18.0), Vector3(0.10, 0.06, 28.0), _mat_verdigris, false, false)

		# 3 处 20° 防滑登岸检修坡 (从 Y=7.60 格栅爬升至 Y=8.00 缸顶宽沿，水平投影 1.10m -> atan(0.4/1.1)=20.0°)
		var ramp_edge_x: float = 5.50 if is_west else 18.50
		var ramp_dir_x: float = -1.0 if is_west else 1.0
		for rz: float in [10.0, 18.0, 26.0]:
			var p_low := Vector3(ramp_edge_x + ramp_dir_x * 1.10, 7.60, rz)
			var p_high := Vector3(ramp_edge_x, 8.00, rz)
			_build_landing_ramp(g, "E2%sLandingRamp20Deg_Z%.0f" % [tag, rz], p_low, p_high, 1.35)

		# 水体覆盖面：变体 A 在 Y=7.78 浸没格栅；变体 B (满水光学态) 升至 Y=7.94 齐平宽沿；变体 C 排空露底并结盐霜
		if not is_drained_c:
			var water_y: float = 7.94 if is_flood_b else 7.76
			_add_box(g, "E2%sTankTopWaterSurface" % tag,
				Vector3(grate_cx, water_y, 18.0), Vector3(4.10, 0.06, 28.0), _mat_water, false, false, false)
		else:
			_add_box(g, "E2%sDrainedSaltCrust" % tag,
				Vector3(grate_cx, 7.62, 18.0), Vector3(3.60, 0.03, 24.0), _mat_salt, false, false, false)

	# 采光井四角照明灯柱
	for lx: float in [6.25, 17.75]:
		for lz: float in [3.2, 18.0, 32.8]:
			_build_sconce_post(g, "E2RingSconce_%.1f_%.1f" % [lx, lz], Vector3(lx, 8.12, lz))


# ==============================================================================
# 3. E-2(-8m) 砂缸过滤机房、循环水主渠与地下泵房控制室 (OccluderInstance3D 仅锚定泵房实体墙)
# ==============================================================================
func _build_e_minus2_filter_room_and_control_room(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "EMinus2FilterRoomAndControlRoom"
	parent.add_child(g)

	var is_drained_c: bool = (variant_mode == 2)

	# 机房与泵房磨石地面 (Y = -8.0m, 东西两片，中央 X in [10.8..13.2] 下凹为循环水主渠) — walkable
	_add_walkable_deck(g, "FilterRoomFloorWest",
		Vector3(6.40, -8.0, 18.0), Vector3(8.80, 0.28, 28.0), _mat_terrazzo, _mat_marble)
	_add_walkable_deck(g, "FilterRoomFloorEast",
		Vector3(17.60, -8.0, 18.0), Vector3(8.80, 0.28, 28.0), _mat_terrazzo, _mat_marble)

	# 中央循环水主渠 (X in [10.8..13.2], Y = -8.6m 渠底，Z in [4.0..32.0])
	_add_walkable_deck(g, "MainRecirculationFlumeBed",
		Vector3(12.0, -8.60, 18.0), Vector3(2.40, 0.24, 28.0), _mat_basalt, _mat_iron)
	if not is_drained_c:
		_add_box(g, "FlumeWaterStream",
			Vector3(12.0, -8.22, 18.0), Vector3(2.26, 0.08, 27.6), _mat_water, false, false, false)
	else:
		_add_box(g, "FlumeDrainedSaltPuddle",
			Vector3(12.0, -8.44, 18.0), Vector3(2.10, 0.04, 26.8), _mat_salt, false, false, false)

	# 三座跨渠检修短桥 (Z = 10, 18, 26m，&"walkable")
	for cz: float in [10.0, 18.0, 26.0]:
		_add_walkable_deck(g, "FlumeCrossBridge_Z%.0f" % cz,
			Vector3(12.0, -8.0, cz), Vector3(2.60, 0.22, 1.50), _mat_iron, _mat_marble)

	# --------------------------------------------------------------------------
	# 西侧：4 座大型圆柱砂滤罐与黄铜水泵阀组 (X = 5.4, Z = 10, 15.3, 20.7, 26m)
	# --------------------------------------------------------------------------
	var tank_zs: Array[float] = [10.0, 15.3, 20.7, 26.0]
	for tz: float in tank_zs:
		# 大理石圆墩基座 + 巨型黑色铸铁砂滤罐体 + 铜绿箍带 + 顶穹封头
		_add_cylinder(g, "SandFilterPlinth_%.1f" % tz, Vector3(5.4, -7.72, tz), 1.58, 0.36, _mat_marble, Vector3.ZERO, true)
		_add_cylinder(g, "SandFilterTank_%.1f" % tz, Vector3(5.4, -6.05, tz), 1.42, 3.00, _mat_iron, Vector3.ZERO, true)
		_add_cylinder(g, "SandFilterCopperBand_%.1f" % tz, Vector3(5.4, -5.95, tz), 1.46, 0.20, _mat_verdigris, Vector3.ZERO, false)
		_add_cylinder(g, "SandFilterCap_%.1f" % tz, Vector3(5.4, -4.42, tz), 1.12, 0.28, _mat_iron, Vector3.ZERO, false)

		# 连向中央水渠的铸铁出水管与黄铜水泵阀组
		_add_cylinder(g, "FilterOutletPipe_%.1f" % tz,
			Vector3(8.5, -7.25, tz), 0.20, 3.8, _mat_iron, Vector3(0.0, 0.0, PI * 0.5), true)
		_add_cylinder(g, "BrassPumpValveBody_%.1f" % tz,
			Vector3(8.6, -7.05, tz), 0.28, 0.62, _mat_brass, Vector3.ZERO, true)
		_add_torus(g, "BrassPumpHandwheel_%.1f" % tz,
			Vector3(8.6, -6.62, tz), 0.22, 0.30, _mat_brass, Vector3.ZERO)

	# 沿西侧贯通的集水总管
	_add_cylinder(g, "FilterCollectorHeader",
		Vector3(9.6, -7.25, 18.0), 0.28, 22.0, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0), true)

	# --------------------------------------------------------------------------
	# 东侧：地下泵房控制室 (X in [14.8..21.6], Z in [13.0..23.0], Y in [-8.0..-4.1])
	# 严格遵循要求：OccluderInstance3D 仅锚定于此处泵房实体墙！
	# --------------------------------------------------------------------------
	var wall_h: float = 3.80
	var wall_cy: float = -7.86 + wall_h * 0.5

	# 南实体墙 (Z = 23.0)
	_add_pump_wall_with_occluder(g, "PumpControlSouthWall",
		Vector3(18.2, wall_cy, 23.0), Vector3(6.8, wall_h, 0.44))
	# 东背实体墙 (X = 21.4)
	_add_pump_wall_with_occluder(g, "PumpControlEastWall",
		Vector3(21.4, wall_cy, 18.0), Vector3(0.44, wall_h, 9.8))
	# 西正立面实体墙 (X = 14.9，中央 Z in [17.0..19.0] 留常规拱门入口)
	_add_pump_wall_with_occluder(g, "PumpControlWestWallN",
		Vector3(14.9, wall_cy, 15.0), Vector3(0.44, wall_h, 4.0))
	_add_pump_wall_with_occluder(g, "PumpControlWestWallS",
		Vector3(14.9, wall_cy, 21.0), Vector3(0.44, wall_h, 4.0))
	_add_pump_wall_with_occluder(g, "PumpControlWestDoorHead",
		Vector3(14.9, -4.66, 18.0), Vector3(0.44, 1.20, 2.0))

	# 北实体墙 (Z = 13.0)：变体 A/B 整段封闭；变体 C 在 X in [17.2..19.2] 破壁直通暗门！
	if not is_drained_c:
		_add_pump_wall_with_occluder(g, "PumpControlNorthWallFull",
			Vector3(18.2, wall_cy, 13.0), Vector3(6.8, wall_h, 0.44))
	else:
		_add_pump_wall_with_occluder(g, "PumpControlNorthWallW",
			Vector3(16.0, wall_cy, 13.0), Vector3(2.4, wall_h, 0.44))
		_add_pump_wall_with_occluder(g, "PumpControlNorthWallE",
			Vector3(20.4, wall_cy, 13.0), Vector3(2.4, wall_h, 0.44))
		_add_pump_wall_with_occluder(g, "PumpControlNorthBreachHead",
			Vector3(18.2, -4.66, 13.0), Vector3(2.0, 1.20, 0.44))

		# 变体 C 破壁暗门细节：崩碎厚玻璃片 (禁阴影)、散落玄武岩碎块与内侧暖黄灯标
		for k: int in range(5):
			var shard := MeshInstance3D.new()
			shard.name = "ShatteredTankGlassShard_%d" % k
			var gm := BoxMesh.new()
			gm.size = Vector3(0.55, 0.06, 0.42)
			shard.mesh = gm
			shard.material_override = _mat_glass
			shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shard.position = Vector3(17.3 + float(k) * 0.42, -7.83, 12.1 + float(k % 2) * 1.4)
			shard.rotation = Vector3(0.05, 0.7 * float(k), 0.04)
			g.add_child(shard)
		_build_sconce_post(g, "BreachSecretDoorBeacon", Vector3(17.25, -7.86, 13.45))

	# 控制室平顶盖板与内部水压总控台、黄铜阀门排与照明壁灯
	_add_box(g, "PumpControlRoofSlab",
		Vector3(18.2, -4.06, 18.0), Vector3(7.0, 0.24, 10.4), _mat_basalt, true, false)
	_add_box(g, "PumpControlDesk",
		Vector3(19.6, -7.30, 18.0), Vector3(1.10, 1.12, 4.60), _mat_iron, true, false)
	for vz: float in [16.4, 17.5, 18.5, 19.6]:
		_add_cylinder(g, "ControlBrassLever_%.1f" % vz,
			Vector3(19.05, -6.65, vz), 0.06, 0.55, _mat_brass, Vector3(0.0, 0.0, 0.35), false)
	_build_sconce_post(g, "PumpControlInteriorLamp", Vector3(18.6, -7.86, 18.0))


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _add_pump_wall_with_occluder(parent: Node3D, wall_name: String, center: Vector3, size: Vector3) -> void:
	_add_box(parent, wall_name, center, size, _mat_basalt, true, false)

	# 严格遵循要求：OccluderInstance3D 仅锚定于泵房实体墙
	var occ := OccluderInstance3D.new()
	occ.name = wall_name + "_Occluder"
	var box_occ := BoxOccluder3D.new()
	box_occ.size = size
	occ.occluder = box_occ
	occ.position = center
	parent.add_child(occ)


func _build_landing_ramp(parent: Node3D, ramp_name: String, p_low: Vector3, p_high: Vector3, width: float) -> void:
	var diff: Vector3 = p_high - p_low
	var horiz_len: float = Vector2(diff.x, diff.z).length()
	var total_len: float = diff.length()
	if total_len < 0.05:
		return
	var yaw: float = atan2(diff.x, diff.z)
	var pitch: float = atan2(diff.y, horiz_len)
	var center: Vector3 = (p_low + p_high) * 0.5 - Vector3(0.0, 0.04, 0.0)

	var mi := MeshInstance3D.new()
	mi.name = ramp_name
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.10, total_len)
	mi.mesh = bm
	mi.material_override = _mat_marble
	mi.position = center
	mi.rotation = Vector3(-pitch, yaw, 0.0)
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.name = ramp_name + "_Col"
	body.add_to_group(&"walkable")
	body.position = center
	body.rotation = Vector3(-pitch, yaw, 0.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.12, total_len)
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _build_steel_stair_flight(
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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.10, _mat_iron)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.10, _mat_iron)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_verdigris)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_verdigris)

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
		tread.material_override = _mat_marble if (i % 4 == 0) else _mat_iron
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


func _add_copper_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_brass)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_verdigris)

	var posts: int = maxi(2, int(ceil(length / 1.8)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.055, height, 0.055), _mat_verdigris, false, false)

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


func _build_sconce_post(parent: Node3D, sconce_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = sconce_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "Stem", Vector3(0.0, 0.85, 0.0), 0.04, 1.70, _mat_verdigris, Vector3.ZERO, false)
	var glow := MeshInstance3D.new()
	glow.name = "GasSconceGlow"
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	glow.mesh = sm
	glow.material_override = _mat_sconce
	glow.position = Vector3(0.0, 1.80, 0.0)
	g.add_child(glow)


func _add_box_collider_only(
	parent: Node3D,
	col_name: String,
	center: Vector3,
	size: Vector3,
	is_walkable: bool
) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.position = center
	if is_walkable:
		body.add_to_group(&"walkable")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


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
		_add_box_collider_only(parent, node_name + "_Col", center, size, is_walkable)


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
