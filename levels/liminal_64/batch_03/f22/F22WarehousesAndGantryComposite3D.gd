@tool
class_name F22WarehousesAndGantryComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F22 · 可沉降模块化浮桥与木桩码头网 (S09-07) — SA-03 北/东双层货栈、E1 常驻悬挑廊、E2 龙门吊猫道与南岸绞盘仓库亭
## 统一坐标系：X in [0..32m], Y in [-4..+12m], Z in [0..40m]
## 中央港池水域 X in [5.4..25.6], Z in [6.2..34.2] 完整留空给 SA-04 可沉降浮桥网格。
## OccluderInstance3D 仅锚定于北岸货栈、东岸货栈与南岸绞盘仓库亭的实体砖砌墙体。

const F22Materials = preload("res://levels/liminal_64/batch_03/f22/F22Materials.gd")

@export_enum("A_Canonical", "B_HighTideW3", "C_HalfSunkBypass")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_pile: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_deck: StandardMaterial3D
var _mat_beam: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_gauge: StandardMaterial3D
var _mat_brick: StandardMaterial3D
var _mat_rope: StandardMaterial3D
var _mat_algae: StandardMaterial3D
var _mat_lamp: StandardMaterial3D


func plan_kind() -> String:
	return "f22_warehouses_and_gantry"


func shape_key() -> Array:
	return ["f22_warehouses_gantry", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.5, 0.0),
		Vector2(31.8, 0.0),
		Vector2(31.8, 39.8),
		Vector2(0.5, 39.8),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F22WarehousesAndGantry"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_north_and_east_warehouses(root)
	_build_e1_cantilevered_galleries(root)
	_build_e2_roof_bridges_and_gantries(root)
	_build_south_winch_pavilion(root)


func _init_materials() -> void:
	_mat_pile = F22Materials.tarred_oak_pile()
	_mat_water = F22Materials.harbor_water()
	_mat_deck = F22Materials.weathered_oak_deck()
	_mat_beam = F22Materials.salt_frosted_beam()
	_mat_brass = F22Materials.brass_air_valve()
	_mat_gauge = F22Materials.porcelain_tide_gauge()
	_mat_brick = F22Materials.warehouse_brick()
	_mat_rope = F22Materials.hemp_rope_and_fender()
	_mat_algae = F22Materials.algae_tide_ring()
	_mat_lamp = F22Materials.bollard_gaslamp_glow()


# ==============================================================================
# 1. 北岸 (Z in [0..5.2], X in [1..31]) 与东岸 (X in [26.8..31.5], Z in [5..35]) 双层货栈
# ==============================================================================
func _build_north_and_east_warehouses(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "NorthAndEastWarehouses"
	parent.add_child(g)

	var is_high_tide: bool = (variant_mode == 1)
	var is_bypass_open: bool = (variant_mode == 2)
	var algae_y: float = 0.55 if is_high_tide else -0.35

	# ---- 北岸木桩基础与底层码头平台 (E0 = 0m) ----
	var north_pile_xs: Array[float] = [1.4, 5.4, 9.4, 13.4, 18.6, 22.6, 26.6, 30.6]
	for px: float in north_pile_xs:
		_add_harbor_pile(g, "NorthFrontPile_%.1f" % px, Vector3(px, -2.0, 5.0), 0.24, 4.1, algae_y)
		_add_harbor_pile(g, "NorthRearPile_%.1f" % px, Vector3(px, -2.0, 1.0), 0.24, 4.1, algae_y)

	# 北岸 E0 装卸木甲板 (避开中央海关封锁暗口 X in [14.2..17.8] 以便变体 C 暴露暗道)
	_add_walkable_deck(g, "NorthQuayApronW", Vector3(7.6, 0.0, 4.9), Vector3(13.2, 0.24, 1.8), _mat_deck, _mat_beam)
	_add_walkable_deck(g, "NorthQuayApronE", Vector3(24.4, 0.0, 4.9), Vector3(13.2, 0.24, 1.8), _mat_deck, _mat_beam)
	# 暗口上方码头过桥板 (Y = 0.0m, 保持 E0 表面连续可走)
	_add_walkable_deck(g, "NorthQuayApronMid", Vector3(16.0, 0.0, 5.15), Vector3(3.6, 0.20, 1.3), _mat_deck, _mat_beam)

	# 北岸双层货栈砖砌主体 (Z in [0.4..4.4], X in [1.0..31.0], Y in [0.0..8.0])
	# OccluderInstance3D 仅锚定于此处实体砖墙！
	_add_brick_wall_with_occluder(g, "NorthWarehouseBackWall",
		Vector3(16.0, 4.0, 0.55), Vector3(30.0, 8.0, 0.44))
	_add_brick_wall_with_occluder(g, "NorthWarehouseWestGable",
		Vector3(1.15, 4.0, 2.45), Vector3(0.44, 8.0, 3.80))
	_add_brick_wall_with_occluder(g, "NorthWarehouseEastGable",
		Vector3(30.85, 4.0, 2.45), Vector3(0.44, 8.0, 3.80))

	# 北岸南立面砖墙分段 (中央 X in [14.2..17.8], Y in [0.0..2.2] 为海关封锁暗口)
	_add_brick_wall_with_occluder(g, "NorthWarehouseFrontW",
		Vector3(7.6, 4.0, 4.25), Vector3(13.2, 8.0, 0.40))
	_add_brick_wall_with_occluder(g, "NorthWarehouseFrontE",
		Vector3(24.4, 4.0, 4.25), Vector3(13.2, 8.0, 0.40))
	_add_brick_wall_with_occluder(g, "NorthWarehouseFrontMidUpper",
		Vector3(16.0, 5.1, 4.25), Vector3(3.6, 5.8, 0.40))

	# 海关封锁仓库底木桩暗口 (X in [14.2..17.8], Z in [1.2..4.6])
	_build_customs_secret_pile_hatch(g, is_bypass_open, algae_y)

	# 北岸货栈二层装卸木门装饰与外立面盐霜横梁
	for door_x: float in [6.0, 11.5, 20.5, 25.5]:
		_add_box(g, "NorthCargoDoor_E1_%.1f" % door_x,
			Vector3(door_x, 5.35, 4.46), Vector3(1.8, 2.4, 0.10), _mat_pile, false, false)
		_add_box(g, "NorthDoorLintel_%.1f" % door_x,
			Vector3(door_x, 6.65, 4.48), Vector3(2.1, 0.22, 0.16), _mat_beam, false, false)

	# ---- 东岸双层货栈 (X in [26.8..31.5], Z in [5.0..35.0], Y in [0.0..8.0]) ----
	var east_pile_zs: Array[float] = [6.0, 10.0, 14.0, 18.0, 22.0, 26.0, 30.0, 34.0]
	for pz: float in east_pile_zs:
		_add_harbor_pile(g, "EastFrontPile_%.0f" % pz, Vector3(26.9, -2.0, pz), 0.24, 4.1, algae_y)
		_add_harbor_pile(g, "EastRearPile_%.0f" % pz, Vector3(31.1, -2.0, pz), 0.24, 4.1, algae_y)

	# 东岸 E0 码头前沿木板道 (X in [25.9..27.5], Z in [5.4..35.2]) — walkable
	_add_walkable_deck(g, "EastQuayApron",
		Vector3(26.70, 0.0, 20.3), Vector3(1.60, 0.24, 29.8), _mat_deck, _mat_beam)

	# 东岸双层砖墙主体 (X in [27.3..31.4], Z in [5.0..35.0], Y in [0.0..8.0]) — 带 OccluderInstance3D
	_add_brick_wall_with_occluder(g, "EastWarehouseBackWall",
		Vector3(31.25, 4.0, 20.0), Vector3(0.44, 8.0, 30.0))
	_add_brick_wall_with_occluder(g, "EastWarehouseFrontWall",
		Vector3(27.50, 4.0, 20.0), Vector3(0.40, 8.0, 29.6))
	_add_brick_wall_with_occluder(g, "EastWarehouseSouthGable",
		Vector3(29.38, 4.0, 34.85), Vector3(3.80, 8.0, 0.44))

	# 东岸货栈装卸门、麻绳护舷与白瓷潮汐水尺
	for dz: float in [10.0, 18.0, 26.0, 32.0]:
		_add_box(g, "EastCargoDoor_E1_%.0f" % dz,
			Vector3(27.28, 5.35, dz), Vector3(0.10, 2.4, 1.9), _mat_pile, false, false)
	for gz: float in [12.0, 28.0]:
		_add_box(g, "PorcelainTideGauge_%.0f" % gz,
			Vector3(26.55, 0.4, gz), Vector3(0.08, 3.6, 0.28), _mat_gauge, false, false)
		_add_cylinder(g, "HempQuayFender_%.0f" % gz,
			Vector3(25.82, -0.3, gz + 1.4), 0.22, 1.5, _mat_rope, Vector3.ZERO, false)


func _build_customs_secret_pile_hatch(parent: Node3D, is_open: bool, algae_y: float) -> void:
	var g := Node3D.new()
	g.name = "CustomsSecretPileHatch"
	parent.add_child(g)

	# 暗口两侧加强焦油橡木桩与砖拱过梁
	_add_harbor_pile(g, "CustomsJambW", Vector3(14.35, -1.0, 4.25), 0.22, 6.2, algae_y)
	_add_harbor_pile(g, "CustomsJambE", Vector3(17.65, -1.0, 4.25), 0.22, 6.2, algae_y)
	_add_box(g, "CustomsLintBeam", Vector3(16.0, 2.22, 4.25), Vector3(3.8, 0.30, 0.52), _mat_beam, true, false)

	if not is_open:
		# 变体 A/B：海关木板严密钉封 + 麻绳封条 + 黄铜海关锁栓
		for i: int in range(6):
			var py: float = 0.25 + float(i) * 0.33
			_add_box(g, "CustomsSealPlank_%d" % i,
				Vector3(16.0, py, 4.28), Vector3(3.15, 0.26, 0.14), _mat_pile, true, false)
		_add_strut(g, "CustomsCrossBraceA", Vector3(14.5, 0.2, 4.38), Vector3(17.5, 2.0, 4.38), 0.10, _mat_beam)
		_add_strut(g, "CustomsCrossBraceB", Vector3(14.5, 2.0, 4.38), Vector3(17.5, 0.2, 4.38), 0.10, _mat_beam)
		_add_box(g, "CustomsBrassSeal", Vector3(16.0, 1.15, 4.46), Vector3(0.45, 0.32, 0.08), _mat_brass, false, false)
	else:
		# 变体 C (C_HalfSunkBypass)：封板撬裂歪斜，暴露仓库底木桩暗口与可走低位跳板通道！
		var broken_a := MeshInstance3D.new()
		broken_a.name = "PriedCustomsPlankL"
		var bma := BoxMesh.new()
		bma.size = Vector3(1.4, 0.26, 0.12)
		broken_a.mesh = bma
		broken_a.material_override = _mat_pile
		broken_a.position = Vector3(14.65, 1.45, 4.42)
		broken_a.rotation = Vector3(0.0, 0.22, -0.48)
		g.add_child(broken_a)

		var broken_b := MeshInstance3D.new()
		broken_b.name = "PriedCustomsPlankR"
		var bmb := BoxMesh.new()
		bmb.size = Vector3(1.5, 0.26, 0.12)
		broken_b.mesh = bmb
		broken_b.material_override = _mat_pile
		broken_b.position = Vector3(17.25, 0.55, 4.55)
		broken_b.rotation = Vector3(0.18, -0.35, 0.32)
		g.add_child(broken_b)

		# 暗口内部木桩通道踏板 (walkable，连通至仓库底暗廊 Z=1.0..4.5)
		_add_walkable_deck(g, "UnderWarehouseSecretBoardwalk",
			Vector3(16.0, -0.15, 2.75), Vector3(3.10, 0.20, 3.6), _mat_deck, _mat_beam)
		# 暗口内侧引导煤气警示灯
		_build_bollard_lamp(g, "CustomsSecretLantern", Vector3(14.75, -0.05, 3.85))


# ==============================================================================
# 2. E1(+4m) 北岸与东岸常驻悬挑廊 (全线高位闭环，浮桥全沉仍可通行防软锁)
# ==============================================================================
func _build_e1_cantilevered_galleries(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E1CantileveredGalleries"
	parent.add_child(g)

	# 北岸 E1(+4m) 常驻悬挑廊 (Z in [4.45..6.15], X in [1.0..27.4], 宽 1.7m) — walkable
	_add_walkable_deck(g, "E1NorthCantileverGallery",
		Vector3(14.20, 4.0, 5.30), Vector3(26.40, 0.24, 1.70), _mat_deck, _mat_beam)

	# 东岸 E1(+4m) 常驻悬挑廊 (X in [25.70..27.40], Z in [6.15..35.60], 宽 1.7m) — walkable
	_add_walkable_deck(g, "E1EastCantileverGallery",
		Vector3(26.55, 4.0, 20.875), Vector3(1.70, 0.24, 29.45), _mat_deck, _mat_beam)

	# 南东高位衔接悬挑天桥 (Z in [34.4..35.8], X in [19.6..27.4], 连通东岸悬挑廊与南岸绞盘亭上层阳台) — walkable
	_add_walkable_deck(g, "E1SouthEastLinkBridge",
		Vector3(23.50, 4.0, 35.10), Vector3(7.80, 0.24, 1.40), _mat_deck, _mat_beam)

	# 悬挑廊底部焦油橡木斜撑牛腿
	var north_brace_xs: Array[float] = [2.0, 6.0, 10.0, 14.0, 18.0, 22.0, 26.0]
	for bx: float in north_brace_xs:
		_add_strut(g, "NorthE1Brace_%.0f" % bx,
			Vector3(bx, 2.35, 4.45), Vector3(bx, 3.90, 6.05), 0.16, _mat_pile)

	var east_brace_zs: Array[float] = [8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0]
	for bz: float in east_brace_zs:
		_add_strut(g, "EastE1Brace_%.0f" % bz,
			Vector3(27.30, 2.35, bz), Vector3(25.80, 3.90, bz), 0.16, _mat_pile)

	# E1 悬挑廊安全护栏 (全线连续防跌落，仅在楼梯口留出衔接缺口)
	_add_railing(g, "E1NorthSouthRail", Vector3(2.4, 4.12, 6.10), Vector3(25.74, 4.12, 6.10), 1.05)
	_add_railing(g, "E1NorthWestEndRail", Vector3(1.05, 4.12, 4.5), Vector3(1.05, 4.12, 6.10), 1.05)
	_add_railing(g, "E1EastWestRailN", Vector3(25.74, 4.12, 6.10), Vector3(25.74, 4.12, 26.2), 1.05)
	_add_railing(g, "E1EastWestRailS", Vector3(25.74, 4.12, 27.6), Vector3(25.74, 4.12, 34.45), 1.05)
	_add_railing(g, "E1SELinkRailN", Vector3(19.7, 4.12, 34.45), Vector3(25.74, 4.12, 34.45), 1.05)
	_add_railing(g, "E1SELinkRailS", Vector3(19.7, 4.12, 35.75), Vector3(27.35, 4.12, 35.75), 1.05)

	# E0 <-> E1 木构外挂楼梯 (西北侧与东南侧，坡度 ~27° 平滑 walkable 斜坡碰撞)
	_build_timber_stair_flight(g, "StairE0ToE1NorthWest",
		Vector3(1.75, 0.0, 12.6), Vector3(1.75, 4.0, 6.0), 1.15)
	_build_timber_stair_flight(g, "StairE0ToE1East",
		Vector3(25.10, 0.0, 34.0), Vector3(25.10, 4.0, 26.9), 1.15)

	# E1 <-> E2 东岸外挂楼梯 (沿 X=26.45, Z=14.0..21.2 登上东货栈屋顶连桥与龙门吊猫道)
	_build_timber_stair_flight(g, "StairE1ToE2East",
		Vector3(26.45, 4.0, 21.4), Vector3(26.45, 8.0, 14.0), 1.10)

	# E1 悬挑廊照明煤气灯柱
	for lx: float in [4.0, 12.0, 20.0, 26.0]:
		_build_bollard_lamp(g, "E1NorthLamp_%.0f" % lx, Vector3(lx, 4.12, 5.95))
	for lz: float in [14.0, 22.0, 30.0]:
		_build_bollard_lamp(g, "E1EastLamp_%.0f" % lz, Vector3(25.88, 4.12, lz))


# ==============================================================================
# 3. E2(+8m) 货栈屋顶连桥、双跨高架龙门吊架 (Z=12m, Z=28m) 与高架皮带天桥
# ==============================================================================
func _build_e2_roof_bridges_and_gantries(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E2RoofBridgesAndGantries"
	parent.add_child(g)

	var is_high_tide: bool = (variant_mode == 1)
	var algae_y: float = 0.55 if is_high_tide else -0.35

	# 北岸货栈屋顶检修连桥 (Z in [2.2..4.6], X in [1.4..30.6], Y = 8.0m) — walkable
	_add_walkable_deck(g, "E2NorthRoofBridge",
		Vector3(16.0, 8.0, 3.4), Vector3(29.2, 0.26, 2.4), _mat_deck, _mat_beam)
	# 东岸货栈屋顶检修连桥 (X in [27.4..29.8], Z in [4.6..34.6], Y = 8.0m) — walkable
	_add_walkable_deck(g, "E2EastRoofBridge",
		Vector3(28.6, 8.0, 19.6), Vector3(2.4, 0.26, 30.0), _mat_deck, _mat_beam)

	# 屋顶外缘女儿墙与护栏
	_add_railing(g, "E2NorthRoofRailN", Vector3(1.5, 8.13, 2.25), Vector3(30.5, 8.13, 2.25), 1.05)
	_add_railing(g, "E2NorthRoofRailS", Vector3(5.6, 8.13, 4.55), Vector3(27.3, 8.13, 4.55), 1.05)
	_add_railing(g, "E2EastRoofRailE", Vector3(29.75, 8.13, 4.6), Vector3(29.75, 8.13, 34.5), 1.05)
	# 东屋顶西缘护栏 (在 Z=11.3..12.7 与 Z=27.3..28.7 留出龙门吊猫道入口，Z=13.4..14.6 留楼梯口)
	_add_railing(g, "E2EastRoofRailW1", Vector3(27.45, 8.13, 4.6), Vector3(27.45, 8.13, 11.3), 1.05)
	_add_railing(g, "E2EastRoofRailW2", Vector3(27.45, 8.13, 14.6), Vector3(27.45, 8.13, 27.3), 1.05)
	_add_railing(g, "E2EastRoofRailW3", Vector3(27.45, 8.13, 28.7), Vector3(27.45, 8.13, 34.5), 1.05)

	# 双跨高架龙门吊架 (Z = 12.0m 与 Z = 28.0m，跨 X in [4.0..28.0])
	var gantry_zs: Array[float] = [12.0, 28.0]
	for gz: float in gantry_zs:
		_build_gantry_crane_span(g, "GantryBridge_Z%.0f" % gz, gz, algae_y)

	# 高架皮带天桥 (沿西侧 X in [3.8..5.6], Z in [4.6..28.8], Y = 8.0m，串联北货栈屋顶与两座龙门吊)
	_add_walkable_deck(g, "E2ConveyorSkybridgeDeck",
		Vector3(4.70, 8.0, 16.7), Vector3(1.80, 0.24, 24.2), _mat_deck, _mat_beam)
	_add_railing(g, "ConveyorWestRail", Vector3(3.85, 8.12, 4.6), Vector3(3.85, 8.12, 28.7), 1.05)
	_add_railing(g, "ConveyorEastRailA", Vector3(5.55, 8.12, 4.6), Vector3(5.55, 8.12, 11.3), 1.05)
	_add_railing(g, "ConveyorEastRailB", Vector3(5.55, 8.12, 12.7), Vector3(5.55, 8.12, 27.3), 1.05)

	# 皮带天桥输送带机架与托辊 (布置于天桥西侧 0.65m 宽带，保留 1.1m 净宽供玩家通行)
	_add_box(g, "ConveyorBeltBed", Vector3(4.22, 8.72, 16.7), Vector3(0.56, 0.16, 23.4), _mat_pile, true, false)
	for rz: float in [6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0]:
		_add_cylinder(g, "ConveyorRoller_%.0f" % rz,
			Vector3(4.22, 8.84, rz), 0.08, 0.52, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)
		# 皮带天桥上方拱形防雨钢木支架
		_add_strut(g, "ConveyorArchL_%.0f" % rz, Vector3(3.85, 8.12, rz), Vector3(3.85, 10.6, rz), 0.10, _mat_beam)
		_add_strut(g, "ConveyorArchR_%.0f" % rz, Vector3(5.55, 8.12, rz), Vector3(5.55, 10.6, rz), 0.10, _mat_beam)
		_add_strut(g, "ConveyorArchTop_%.0f" % rz, Vector3(3.85, 10.6, rz), Vector3(5.55, 10.6, rz), 0.10, _mat_beam)


func _build_gantry_crane_span(parent: Node3D, gantry_name: String, gz: float, algae_y: float) -> void:
	var g := Node3D.new()
	g.name = gantry_name
	parent.add_child(g)

	# 西侧水中 A 型木构/盐霜门腿 (X = 4.2, Z = gz ± 1.1, 扎入水底 Y=-4.0m)
	for dz: float in [-1.05, 1.05]:
		_add_harbor_pile(g, "WestLegPile_%.2f" % dz, Vector3(4.2, -2.0, gz + dz), 0.28, 4.2, algae_y)
		_add_strut(g, "WestAFrameLeg_%.2f" % dz,
			Vector3(4.2, 0.0, gz + dz), Vector3(4.5, 8.2, gz + dz * 0.65), 0.28, _mat_pile)
	_add_strut(g, "WestLegXBraceA", Vector3(4.2, 1.0, gz - 1.0), Vector3(4.45, 7.6, gz + 0.7), 0.14, _mat_beam)
	_add_strut(g, "WestLegXBraceB", Vector3(4.2, 1.0, gz + 1.0), Vector3(4.45, 7.6, gz - 0.7), 0.14, _mat_beam)

	# 东侧支腿 (落于 X = 27.6 东岸货栈顶框，不阻挡 E1 悬挑廊)
	for dz: float in [-0.75, 0.75]:
		_add_box(g, "EastGantryPedestal_%.2f" % dz,
			Vector3(27.55, 9.1, gz + dz), Vector3(0.36, 2.2, 0.36), _mat_pile, true, false)

	# 跨越港池的 E2(+8m) 龙门吊横梁检修猫道 (X in [4.2..27.6], 宽 1.4m) — walkable
	_add_walkable_deck(g, "GantryCatwalkDeck",
		Vector3(15.9, 8.0, gz), Vector3(23.4, 0.24, 1.40), _mat_deck, _mat_beam)
	_add_railing(g, "GantryCatwalkRailN", Vector3(5.6, 8.12, gz - 0.66), Vector3(27.4, 8.12, gz - 0.66), 1.05)
	_add_railing(g, "GantryCatwalkRailS", Vector3(5.6, 8.12, gz + 0.66), Vector3(27.4, 8.12, gz + 0.66), 1.05)

	# 上弦龙门吊主桁架梁 (Y = 10.4m, 跨 X in [4.0..28.0]) 与腹杆
	_add_box(g, "TopTrussChordN", Vector3(16.0, 10.45, gz - 0.72), Vector3(24.0, 0.28, 0.22), _mat_beam, false, false)
	_add_box(g, "TopTrussChordS", Vector3(16.0, 10.45, gz + 0.72), Vector3(24.0, 0.28, 0.22), _mat_beam, false, false)
	for i: int in range(6):
		var x0: float = 4.6 + float(i) * 3.8
		var x1: float = x0 + 3.8
		for side_z: float in [-0.72, 0.72]:
			_add_strut(g, "TrussDiagA_%d_%.2f" % [i, side_z],
				Vector3(x0, 8.1, gz + side_z), Vector3(x1, 10.4, gz + side_z), 0.12, _mat_pile)
			_add_strut(g, "TrussVert_%d_%.2f" % [i, side_z],
				Vector3(x0, 8.1, gz + side_z), Vector3(x0, 10.4, gz + side_z), 0.12, _mat_beam)
		_add_box(g, "TopCrossTie_%d" % i, Vector3(x0, 10.45, gz), Vector3(0.20, 0.20, 1.60), _mat_beam, false, false)

	# 龙门吊中央起吊卷扬小车、黄铜气阀与垂挂麻绳吊索
	var trolley_x: float = 13.5 if gz < 20.0 else 19.0
	_add_box(g, "HoistTrolleyHousing", Vector3(trolley_x, 10.95, gz), Vector3(2.1, 0.95, 1.65), _mat_pile, false, false)
	_add_cylinder(g, "HoistBrassValve", Vector3(trolley_x + 0.85, 11.15, gz - 0.86), 0.16, 0.12, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)
	_add_cylinder(g, "HoistSlingDrop", Vector3(trolley_x, 9.25, gz), 0.05, 2.2, _mat_rope, Vector3.ZERO, false)


# ==============================================================================
# 4. 南岸绞盘仓库亭 (Z in [35.0..39.5], X in [12.0..20.0]) — WWR≈6%、黄铜绞盘鼓、锚链导轮
# ==============================================================================
func _build_south_winch_pavilion(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "SouthWinchPavilion"
	parent.add_child(g)

	var is_high_tide: bool = (variant_mode == 1)
	var algae_y: float = 0.55 if is_high_tide else -0.35

	# 南岸木桩基础与码头基座 (E0 = 0m, X in [11.2..20.8], Z in [34.4..39.8]) — walkable
	for px: float in [11.6, 14.5, 17.5, 20.4]:
		_add_harbor_pile(g, "SouthFrontPile_%.1f" % px, Vector3(px, -2.0, 34.7), 0.24, 4.1, algae_y)
		_add_harbor_pile(g, "SouthRearPile_%.1f" % px, Vector3(px, -2.0, 39.4), 0.24, 4.1, algae_y)

	_add_walkable_deck(g, "SouthWinchQuayDeck",
		Vector3(16.0, 0.0, 37.1), Vector3(9.6, 0.26, 5.4), _mat_deck, _mat_beam)

	# 绞盘仓库亭实体砖墙 (X in [12.0..20.0], Z in [35.2..39.4], Y in [0.0..4.0])
	# OccluderInstance3D 锚定于此仓库墙体！
	_add_brick_wall_with_occluder(g, "WinchHouseBackWall",
		Vector3(16.0, 2.0, 39.35), Vector3(8.0, 4.0, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseWestWall",
		Vector3(12.18, 2.0, 37.30), Vector3(0.36, 4.0, 4.10))
	_add_brick_wall_with_occluder(g, "WinchHouseEastWall",
		Vector3(19.82, 2.0, 37.30), Vector3(0.36, 4.0, 4.10))

	# 北立面 (Z = 35.30)：中央拱门洞 (X in [14.9..17.1], Y in [0..2.6]) + 双侧小窗 (各 0.75×0.65m, WWR≈6%)
	_add_brick_wall_with_occluder(g, "WinchHouseNorthPierWL",
		Vector3(12.68, 2.0, 35.30), Vector3(1.00, 4.0, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthWinSillW",
		Vector3(13.56, 1.05, 35.30), Vector3(0.76, 2.10, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthWinHeadW",
		Vector3(13.56, 3.38, 35.30), Vector3(0.76, 1.24, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthPierWM",
		Vector3(14.42, 2.0, 35.30), Vector3(0.96, 4.0, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthDoorHead",
		Vector3(16.00, 3.32, 35.30), Vector3(2.20, 1.36, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthPierEM",
		Vector3(17.58, 2.0, 35.30), Vector3(0.96, 4.0, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthWinSillE",
		Vector3(18.44, 1.05, 35.30), Vector3(0.76, 2.10, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthWinHeadE",
		Vector3(18.44, 3.38, 35.30), Vector3(0.76, 1.24, 0.36))
	_add_brick_wall_with_occluder(g, "WinchHouseNorthPierER",
		Vector3(19.32, 2.0, 35.30), Vector3(1.00, 4.0, 0.36))

	# 小窗窗框与门楣盐霜梁
	for wx: float in [13.56, 18.44]:
		_add_box(g, "SmallWindowSill_%.2f" % wx, Vector3(wx, 2.10, 35.25), Vector3(0.86, 0.08, 0.44), _mat_beam, false, false)
		_add_box(g, "SmallWindowMullion_%.2f" % wx, Vector3(wx, 2.43, 35.30), Vector3(0.06, 0.66, 0.08), _mat_pile, false, false)
	_add_box(g, "WinchDoorLintel", Vector3(16.0, 2.66, 35.25), Vector3(2.50, 0.22, 0.44), _mat_beam, false, false)

	# 绞盘仓库亭平顶观潮阳台 (Y = 4.0m，与东岸 E1 悬挑廊高位闭环无缝连通) — walkable
	_add_walkable_deck(g, "WinchPavilionRoofBalcony",
		Vector3(16.0, 4.0, 37.30), Vector3(8.4, 0.26, 4.6), _mat_deck, _mat_beam)
	_add_railing(g, "WinchRoofRailN", Vector3(11.9, 4.13, 35.05), Vector3(19.7, 4.13, 35.05), 1.05)
	_add_railing(g, "WinchRoofRailW", Vector3(11.9, 4.13, 35.05), Vector3(11.9, 4.13, 39.55), 1.05)
	_add_railing(g, "WinchRoofRailS", Vector3(11.9, 4.13, 39.55), Vector3(20.1, 4.13, 39.55), 1.05)
	_add_railing(g, "WinchRoofRailE", Vector3(20.1, 4.13, 35.80), Vector3(20.1, 4.13, 39.55), 1.05)

	# --------------------------------------------------------------------------
	# 黄铜绞盘鼓 (Brass Winch Drum) 与锚链导轮 (Anchor Chain Fairlead Sheaves)
	# --------------------------------------------------------------------------
	# 室内/门廊主黄铜绞盘鼓 @ (16.0, 1.05, 37.35)
	_add_box(g, "WinchFrameL", Vector3(14.55, 0.88, 37.35), Vector3(0.28, 1.50, 1.25), _mat_pile, true, false)
	_add_box(g, "WinchFrameR", Vector3(17.45, 0.88, 37.35), Vector3(0.28, 1.50, 1.25), _mat_pile, true, false)
	_add_cylinder(g, "BrassWinchDrumCore",
		Vector3(16.0, 1.08, 37.35), 0.56, 2.55, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), true)
	# 绞盘鼓两端大法兰盘与缠绕粗麻/锚缆圈
	for fx: float in [14.85, 17.15]:
		_add_cylinder(g, "WinchDrumFlange_%.2f" % fx,
			Vector3(fx, 1.08, 37.35), 0.78, 0.12, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)
	_add_cylinder(g, "WinchRopeWrap",
		Vector3(16.0, 1.08, 37.35), 0.63, 1.95, _mat_rope, Vector3(0.0, 0.0, PI * 0.5), false)
	# 绞盘气动制动阀手轮 (变体 B 高潮压时亮起压力警示灯)
	_add_torus(g, "WinchBrakeWheel", Vector3(14.32, 1.15, 37.35), 0.28, 0.36, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))

	# 码头前沿双组锚链导轮 (Z = 34.72, X = 14.2 与 X = 17.8) 与绷紧锚链
	for sx: float in [14.2, 17.8]:
		_add_box(g, "FairleadBase_%.1f" % sx, Vector3(sx, 0.35, 34.72), Vector3(0.62, 0.46, 0.62), _mat_pile, true, false)
		_add_torus(g, "AnchorChainSheave_%.1f" % sx,
			Vector3(sx, 0.66, 34.72), 0.20, 0.32, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))
		# 锚链斜向拉入港池浮桥系泊点
		_add_strut(g, "AnchorChainLine_%.1f" % sx,
			Vector3(sx, 0.66, 34.65), Vector3(sx, -0.45, 31.4), 0.06, _mat_rope)
		# 码头系缆煤气警示灯柱
		_build_bollard_lamp(g, "SouthQuayBollardLamp_%.1f" % sx, Vector3(sx + (-1.4 if sx < 16.0 else 1.4), 0.13, 34.75))


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _add_harbor_pile(
	parent: Node3D,
	pile_name: String,
	center: Vector3,
	radius: float,
	height: float,
	algae_y: float
) -> void:
	_add_cylinder(parent, pile_name, center, radius, height, _mat_pile, Vector3.ZERO, true)
	# 潮汐水线藻类绿环 (随变体 B 高潮位抬升)
	_add_cylinder(parent, pile_name + "_Algae",
		Vector3(center.x, algae_y, center.z), radius + 0.025, 0.42, _mat_algae, Vector3.ZERO, false)


func _add_brick_wall_with_occluder(parent: Node3D, wall_name: String, center: Vector3, size: Vector3) -> void:
	_add_box(parent, wall_name, center, size, _mat_brick, true, false)

	# 严格遵循要求：OccluderInstance3D 仅锚定于仓库实体砖墙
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
	# 盐霜木压边条 (视觉辨识)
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


func _add_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return

	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.065, _mat_beam)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.045, _mat_pile)

	var posts: int = maxi(2, int(ceil(length / 2.0)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.08, height, 0.08), _mat_pile, false, false)

	var mid: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, height * 0.5, 0.0)
	var body := StaticBody3D.new()
	body.name = "RailCollider"
	body.position = mid
	body.rotation.y = atan2(diff.x, diff.z)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.10, height, length)
	col.shape = shape
	body.add_child(col)
	g.add_child(body)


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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.14, _mat_pile)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.14, _mat_pile)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.055, _mat_beam)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.055, _mat_beam)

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
		tread.material_override = _mat_beam if (i % 4 == 0) else _mat_deck
		tread.position = sp
		tread.rotation.y = yaw
		g.add_child(tread)

	# 平滑斜坡碰撞 Clip (入 &"walkable" 组)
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


func _build_bollard_lamp(parent: Node3D, lamp_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lamp_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "BollardPost", Vector3(0.0, 0.55, 0.0), 0.12, 1.10, _mat_pile, Vector3.ZERO, true)
	_add_cylinder(g, "LampStem", Vector3(0.0, 1.40, 0.0), 0.045, 0.70, _mat_brass, Vector3.ZERO, false)
	var glow := MeshInstance3D.new()
	glow.name = "LampGlow"
	var sm := SphereMesh.new()
	sm.radius = 0.15
	sm.height = 0.30
	glow.mesh = sm
	glow.material_override = _mat_lamp
	glow.position = Vector3(0.0, 1.82, 0.0)
	g.add_child(glow)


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
