@tool
class_name F28WatchtowerAndFixedBridgesComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F28 · 五级阶梯船闸 (S05-09) — SA-03 闸长瞭望塔、南北固定跨闸铸铁拱桥、E-1 阀门消力池、3 号闸自开门闸房与五连水位旗杆
## 统一坐标系：X in [0..20m], Y in [-4..+16m], Z in [0..48m] (南低 Z=48, y=0 -> 北高 Z=0, y=8)
## 中央船闸水道 X in [6.2..13.8] 完整留空给 SA-04 动态人字门与五级阶梯水体。
## 所有可走面带真实碰撞入 &"walkable" 组，水体关闭投射阴影。

const F28Materials = preload("res://levels/liminal_64/batch_04/f28/F28Materials.gd")

@export_enum("A_Canonical", "B_WavefrontSurgeLK4", "C_WaterHammerBreach")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_oak: StandardMaterial3D
var _mat_masonry: StandardMaterial3D
var _mat_towpath: StandardMaterial3D
var _mat_coping: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_alkali: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_green: StandardMaterial3D
var _mat_red: StandardMaterial3D
var _mat_lamp: StandardMaterial3D


func plan_kind() -> String:
	return "f28_watchtower_and_fixed_bridges"


func shape_key() -> Array:
	return ["f28_watchtower_bridges", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.5, 0.5),
		Vector2(19.5, 0.5),
		Vector2(19.5, 47.8),
		Vector2(0.5, 47.8),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F28WatchtowerAndFixedBridges"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_north_watchtower_and_e3_arch_bridge(root)
	_build_south_fixed_bridge_and_stilling_basin(root)
	_build_lock3_axiom07_gatehouse_and_flagpoles(root)
	_build_variant_overlays(root)


func _init_materials() -> void:
	_mat_oak = F28Materials.black_oak_miter_gate()
	_mat_masonry = F28Materials.wet_dark_masonry_wall()
	_mat_towpath = F28Materials.granite_towpath()
	_mat_coping = F28Materials.pale_coping_and_footbridge()
	_mat_brass = F28Materials.brass_crank_and_plate()
	_mat_alkali = F28Materials.alkali_waterline_band()
	_mat_water = F28Materials.lock_chamber_water()
	_mat_green = F28Materials.gate_beacon_green()
	_mat_red = F28Materials.gate_beacon_red()
	_mat_lamp = F28Materials.capstan_gaslamp_glow()


# ==============================================================================
# 1. 北端高闸首闸长瞭望塔 (X in [0.8..5.5], Z in [0.8..5.5], Y=8..14.5m) 与 E3(+12m) 上游跨闸拱桥
# ==============================================================================
func _build_north_watchtower_and_e3_arch_bridge(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "NorthWatchtowerAndE3ArchBridge"
	parent.add_child(g)

	# 瞭望塔基座楼板 (Y = 8.0m) 与四壁石砌塔身 (Y = 8.0 .. 12.0m)
	_add_walkable_deck(g, "WatchtowerGroundDeck",
		Vector3(3.15, 8.0, 3.15), Vector3(4.70, 0.28, 4.70), _mat_towpath, _mat_coping)

	_add_box(g, "WatchtowerWallN", Vector3(3.15, 10.0, 0.98), Vector3(4.70, 4.0, 0.36), _mat_masonry, true, false)
	_add_box(g, "WatchtowerWallW", Vector3(0.98, 10.0, 3.15), Vector3(0.36, 4.0, 4.34), _mat_masonry, true, false)
	_add_box(g, "WatchtowerWallE", Vector3(5.32, 10.0, 3.15), Vector3(0.36, 4.0, 4.34), _mat_masonry, true, false)
	# 南壁留入口门洞 (X in [2.3..4.0], Y in [8.0..10.5])
	_add_box(g, "WatchtowerWallS_L", Vector3(1.55, 10.0, 5.32), Vector3(1.50, 4.0, 0.36), _mat_masonry, true, false)
	_add_box(g, "WatchtowerWallS_R", Vector3(4.75, 10.0, 5.32), Vector3(1.50, 4.0, 0.36), _mat_masonry, true, false)
	_add_box(g, "WatchtowerWallS_Head", Vector3(3.15, 11.25, 5.32), Vector3(1.70, 1.50, 0.36), _mat_masonry, true, false)

	# 瞭望塔 E3(+12.0m) 观景平台与挑檐阳台 — walkable
	_add_walkable_deck(g, "WatchtowerE3ObservationDeck",
		Vector3(3.15, 12.0, 3.15), Vector3(5.20, 0.26, 5.20), _mat_towpath, _mat_coping)
	# 瞭望亭四角铸铁立柱与坡顶灯塔冠 (Y = 12.1 .. 14.5m)
	for dx: float in [-1.65, 1.65]:
		for dz: float in [-1.65, 1.65]:
			_add_box(g, "CupolaPost_%.2f_%.2f" % [dx, dz],
				Vector3(3.15 + dx, 13.15, 3.15 + dz), Vector3(0.22, 2.10, 0.22), _mat_oak, true, false)
	_add_box(g, "WatchtowerCupolaRoof", Vector3(3.15, 14.32, 3.15), Vector3(4.10, 0.36, 4.10), _mat_masonry, true, false)
	_add_cylinder(g, "WatchtowerFinialLamp", Vector3(3.15, 14.72, 3.15), 0.24, 0.45, _mat_lamp, Vector3.ZERO, false)

	# 瞭望塔内主信号操盘台与红绿通航信号灯
	_add_box(g, "WatchtowerSignalDesk", Vector3(3.15, 12.65, 3.15), Vector3(1.40, 1.05, 0.90), _mat_oak, true, false)
	_add_cylinder(g, "WatchtowerBrassCrank", Vector3(3.15, 13.25, 3.15), 0.26, 0.14, _mat_brass, Vector3.ZERO, false)
	var beacon_mat: Material = _mat_green if variant_mode == 0 else _mat_red
	_add_sphere(g, "WatchtowerMasterBeacon", Vector3(3.15, 13.95, 5.45), 0.22, beacon_mat)

	# 瞭望塔 E3 栏杆 (东侧 Z=2.3..4.1 留跨闸桥入口，南侧 X=1.2..2.4 留外楼梯口)
	_add_railing(g, "WatchtowerRailN", Vector3(0.62, 12.13, 0.62), Vector3(5.68, 12.13, 0.62), 1.05)
	_add_railing(g, "WatchtowerRailW", Vector3(0.62, 12.13, 0.62), Vector3(0.62, 12.13, 5.68), 1.05)
	_add_railing(g, "WatchtowerRailS", Vector3(2.40, 12.13, 5.68), Vector3(5.68, 12.13, 5.68), 1.05)

	# 西侧登塔斜梯 (从北高闸首西岸 Y=8.0m 登至瞭望塔 E3 Y=12.0m)
	_build_lock_stair_flight(g, "StairToWatchtowerE3",
		Vector3(1.65, 8.0, 12.2), Vector3(1.65, 12.0, 5.65), 1.15)

	# --------------------------------------------------------------------------
	# E3(+12.0m) 上游引水跨闸铸铁拱桥 (Z = 3.2m, 跨 X in [5.6..16.2], 宽 1.65m)
	# 确保五级人字门全开时北端仍高位闭环防软锁！
	# --------------------------------------------------------------------------
	_add_walkable_deck(g, "E3NorthFixedArchBridgeDeck",
		Vector3(10.90, 12.0, 3.20), Vector3(10.60, 0.24, 1.65), _mat_coping, _mat_oak)
	_add_railing(g, "E3NorthBridgeRailN", Vector3(5.70, 12.12, 2.42), Vector3(16.10, 12.12, 2.42), 1.05)
	_add_railing(g, "E3NorthBridgeRailS", Vector3(5.70, 12.12, 3.98), Vector3(16.10, 12.12, 3.98), 1.05)

	# 拱桥下腹分段铸铁拱肋 (从 X=5.8 与 X=14.4 闸墙顶 Y=9.6 起拱至 Y=11.8)
	var segs: int = 8
	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var x0: float = lerpf(5.8, 14.4, t0)
		var x1: float = lerpf(5.8, 14.4, t1)
		var y0: float = 9.8 + sin(t0 * PI) * 1.95
		var y1: float = 9.8 + sin(t1 * PI) * 1.95
		_add_strut(g, "E3ArchRibN_%d" % i, Vector3(x0, y0, 2.48), Vector3(x1, y1, 2.48), 0.22, _mat_oak)
		_add_strut(g, "E3ArchRibS_%d" % i, Vector3(x0, y0, 3.92), Vector3(x1, y1, 3.92), 0.22, _mat_oak)

	# 东端落脚平台 (E3 = +12.0m) 与下至东岸高闸首 (Y = 8.0m) 的铸铁斜梯
	_add_walkable_deck(g, "E3EastBridgeLanding",
		Vector3(17.10, 12.0, 3.20), Vector3(2.00, 0.24, 2.10), _mat_coping, _mat_oak)
	_add_box(g, "E3EastLandingPier", Vector3(17.10, 10.0, 3.20), Vector3(1.60, 4.0, 1.60), _mat_masonry, true, false)
	_build_lock_stair_flight(g, "StairE3BridgeToEastQuay",
		Vector3(17.10, 12.0, 4.25), Vector3(17.10, 8.0, 11.2), 1.15)


# ==============================================================================
# 2. 南端下闸首固定跨闸铸铁拱桥 (Z = 46.0m, Y = 1.2m) 与 E-1(-4m) 阀门室/消力池护堤
# ==============================================================================
func _build_south_fixed_bridge_and_stilling_basin(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "SouthFixedBridgeAndStillingBasin"
	parent.add_child(g)

	# 南端下闸首固定跨闸铸铁拱桥 (Z = 46.0m, 顶面 Y = 1.2m, 跨 X in [4.8..15.2], 宽 1.65m) — walkable
	_add_walkable_deck(g, "SouthFixedArchBridgeDeck",
		Vector3(10.0, 1.20, 46.0), Vector3(10.40, 0.22, 1.65), _mat_coping, _mat_oak)
	_add_railing(g, "SouthBridgeRailN", Vector3(4.85, 1.31, 45.22), Vector3(15.15, 1.31, 45.22), 1.02)
	_add_railing(g, "SouthBridgeRailS", Vector3(4.85, 1.31, 46.78), Vector3(15.15, 1.31, 46.78), 1.02)

	# 拱桥两翼缓坡引道 (从东西岸 E0=0.0m 平缓升至桥面 Y=1.20m，坡度 ~19°) — walkable
	_build_lock_stair_flight(g, "SouthBridgeRampW",
		Vector3(1.4, 0.0, 46.0), Vector3(4.85, 1.20, 46.0), 1.55)
	_build_lock_stair_flight(g, "SouthBridgeRampE",
		Vector3(18.6, 0.0, 46.0), Vector3(15.15, 1.20, 46.0), 1.55)

	# 铸铁拱肋与桥头煤气灯柱
	for i: int in range(6):
		var t0: float = float(i) / 6.0
		var t1: float = float(i + 1) / 6.0
		var x0: float = lerpf(5.6, 14.4, t0)
		var x1: float = lerpf(5.6, 14.4, t1)
		var y0: float = -0.15 + sin(t0 * PI) * 1.15
		var y1: float = -0.15 + sin(t1 * PI) * 1.15
		_add_strut(g, "SouthArchRibN_%d" % i, Vector3(x0, y0, 45.28), Vector3(x1, y1, 45.28), 0.20, _mat_oak)
		_add_strut(g, "SouthArchRibS_%d" % i, Vector3(x0, y0, 46.72), Vector3(x1, y1, 46.72), 0.20, _mat_oak)
	_build_capstan_lamp(g, "SouthBridgeLampW", Vector3(4.95, 1.31, 45.22))
	_build_capstan_lamp(g, "SouthBridgeLampE", Vector3(15.05, 1.31, 45.22))

	# --------------------------------------------------------------------------
	# E-1(-4m) 阀门室与消力池护堤 (Z in [41.5..48.0], Y in [-4.0..0.0m])
	# --------------------------------------------------------------------------
	# 消力池西/东砖石护堤墙与白碱水渍带
	_add_box(g, "StillingBasinWallW", Vector3(5.65, -2.0, 44.8), Vector3(0.60, 4.0, 6.4), _mat_masonry, true, false)
	_add_box(g, "StillingBasinWallE", Vector3(14.35, -2.0, 44.8), Vector3(0.60, 4.0, 6.4), _mat_masonry, true, false)
	_add_box(g, "StillingAlkaliW", Vector3(5.98, -2.6, 44.8), Vector3(0.06, 0.70, 6.2), _mat_alkali, false, false)
	_add_box(g, "StillingAlkaliE", Vector3(14.02, -2.6, 44.8), Vector3(0.06, 0.70, 6.2), _mat_alkali, false, false)

	# 消力池底部花岗岩消能齿墩 (位于 Y = -4.0 .. -2.6m 池底)
	_add_walkable_deck(g, "StillingBasinFloor",
		Vector3(10.0, -4.0, 44.8), Vector3(8.2, 0.30, 6.4), _mat_towpath, _mat_masonry)
	for bx: float in [7.6, 10.0, 12.4]:
		_add_box(g, "StillingBaffleBlock_%.1f" % bx,
			Vector3(bx, -3.35, 44.2), Vector3(0.95, 1.15, 1.10), _mat_masonry, true, false)

	# 东侧 E-1(-4m) 地下泄水阀门室 (X in [14.6..19.2], Z in [42.0..47.4], Y = -4.0..-0.2m)
	_add_walkable_deck(g, "LowerValveRoomFloor",
		Vector3(16.9, -4.0, 44.7), Vector3(4.6, 0.28, 5.4), _mat_towpath, _mat_coping)
	_add_box(g, "LowerValveRoomBackWall", Vector3(19.1, -2.0, 44.7), Vector3(0.40, 4.0, 5.4), _mat_masonry, true, false)
	_add_box(g, "LowerValveRoomRoof", Vector3(16.9, -0.14, 44.7), Vector3(4.6, 0.28, 5.4), _mat_towpath, true, true)
	# 阀门室黄铜泄水手轮与竖向传动丝杆
	for vz: float in [43.2, 44.7, 46.2]:
		_add_cylinder(g, "CulvertValveStem_%.1f" % vz, Vector3(15.6, -2.6, vz), 0.06, 2.6, _mat_brass, Vector3.ZERO, false)
		_add_torus(g, "CulvertValveWheel_%.1f" % vz, Vector3(15.6, -2.1, vz), 0.26, 0.34, _mat_brass, Vector3.ZERO)
		_add_box(g, "CulvertValveHousing_%.1f" % vz, Vector3(15.6, -3.55, vz), Vector3(0.65, 0.72, 0.65), _mat_oak, true, false)


# ==============================================================================
# 3. 3 号闸旁带铜闩的自开门闸房 (公理 07) 与 5 根连排浮标水位旗杆
# ==============================================================================
func _build_lock3_axiom07_gatehouse_and_flagpoles(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "Lock3GatehouseAndFiveFlagpoles"
	parent.add_child(g)

	var is_breach_c: bool = (variant_mode == 2)
	var is_surge_b: bool = (variant_mode == 1)

	# --------------------------------------------------------------------------
	# 3 号闸旁自开门闸房 (公理 07) @ 东岸 X in [14.8..19.2], Z in [21.8..26.2], 标高 Y = 4.0m
	# --------------------------------------------------------------------------
	var gh := Node3D.new()
	gh.name = "Lock3Axiom07Gatehouse"
	g.add_child(gh)

	_add_walkable_deck(gh, "GatehouseFloor",
		Vector3(17.0, 4.0, 24.0), Vector3(4.4, 0.24, 4.4), _mat_towpath, _mat_coping)
	# 北/南/东石砌墙与屋顶
	_add_box(gh, "GatehouseWallN", Vector3(17.0, 5.75, 21.95), Vector3(4.4, 3.3, 0.34), _mat_masonry, true, false)
	_add_box(gh, "GatehouseWallS", Vector3(17.0, 5.75, 26.05), Vector3(4.4, 3.3, 0.34), _mat_masonry, true, false)
	_add_box(gh, "GatehouseWallE", Vector3(19.03, 5.75, 24.0), Vector3(0.34, 3.3, 3.8), _mat_masonry, true, false)
	# 西正立面 (面向 3 号船闸) 留门洞 Z in [23.25..24.75], Y in [4.1..6.5]
	_add_box(gh, "GatehouseWallW_N", Vector3(14.97, 5.75, 22.60), Vector3(0.34, 3.3, 1.30), _mat_masonry, true, false)
	_add_box(gh, "GatehouseWallW_S", Vector3(14.97, 5.75, 25.40), Vector3(0.34, 3.3, 1.30), _mat_masonry, true, false)
	_add_box(gh, "GatehouseWallW_Head", Vector3(14.97, 6.95, 24.0), Vector3(0.34, 0.90, 1.50), _mat_masonry, true, false)
	_add_box(gh, "GatehouseRoof", Vector3(17.0, 7.55, 24.0), Vector3(4.8, 0.32, 4.8), _mat_coping, true, false)

	# 闸房门枢与铜闩 (公理 07)：变体 A/B 闭锁上闩；变体 C 铜闩自开、门扉向内大敞！
	var door_pivot := Node3D.new()
	door_pivot.name = "SelfOpeningDoorPivot"
	door_pivot.position = Vector3(14.97, 4.12, 23.28)
	if is_breach_c:
		door_pivot.rotation.y = -1.28 # 铜闩自开，门扇大敞约 73°
	gh.add_child(door_pivot)

	_add_box(door_pivot, "OakGatehouseDoorLeaf",
		Vector3(0.0, 1.18, 0.72), Vector3(0.14, 2.34, 1.42), _mat_oak, true, false)
	# 醒目黄铜插闩 (铜闩，变体 C 向门中滑退解锁)
	var latch_z: float = 1.05 if is_breach_c else 1.36
	_add_box(door_pivot, "BrassAxiom07LatchBolt",
		Vector3(-0.10, 1.25, latch_z), Vector3(0.08, 0.14, 0.56), _mat_brass, false, false)
	_add_box(door_pivot, "BrassLatchPlate",
		Vector3(-0.08, 1.25, 1.22), Vector3(0.05, 0.32, 0.42), _mat_brass, false, false)

	# 闸房门楣警示信号灯与室内绞盘灯
	var gh_beacon_mat: Material = _mat_red if is_breach_c else _mat_green
	_add_sphere(gh, "GatehouseLintBeacon", Vector3(14.72, 6.85, 24.0), 0.16, gh_beacon_mat)
	_build_capstan_lamp(gh, "GatehouseInteriorLamp", Vector3(17.6, 4.12, 24.0))

	# --------------------------------------------------------------------------
	# 5 根连排浮标水位旗杆 (沿西岸 X = 5.45 随五级船闸阶梯递增：Z = 40, 32, 24, 16, 8)
	# --------------------------------------------------------------------------
	var lock_steps: Array[Vector2] = [
		Vector2(40.0, 0.0), # 1 号闸
		Vector2(32.0, 2.0), # 2 号闸
		Vector2(24.0, 4.0), # 3 号闸
		Vector2(16.0, 6.0), # 4 号闸 (LK4)
		Vector2(8.0, 8.0),  # 5 号闸
	]
	for idx: int in range(lock_steps.size()):
		var ls: Vector2 = lock_steps[idx]
		var fz: float = ls.x
		var fy: float = ls.y
		var pole := Node3D.new()
		pole.name = "FloatWaterLevelFlagpole_%d" % (idx + 1)
		pole.position = Vector3(5.45, fy, fz)
		g.add_child(pole)

		_add_box(pole, "Plinth", Vector3(0.0, 0.25, 0.0), Vector3(0.56, 0.50, 0.56), _mat_towpath, true, false)
		_add_cylinder(pole, "Mast", Vector3(0.0, 2.25, 0.0), 0.06, 3.80, _mat_brass, Vector3.ZERO, true)
		_add_box(pole, "CrossArm", Vector3(0.0, 3.65, 0.0), Vector3(0.95, 0.08, 0.08), _mat_oak, false, false)

		# 浮标水位指示球高度：变体 B 下 4 号闸 (idx==3) 飙升至顶部涌浪高位，其余随梯级错落
		var float_h: float = 1.65 + float(idx % 2) * 0.45
		var is_alarm: bool = false
		if is_surge_b and idx == 3:
			float_h = 3.35
			is_alarm = true
		elif is_breach_c and (idx == 2 or idx == 3):
			float_h = 3.25 if idx == 3 else 0.95
			is_alarm = true

		_add_sphere(pole, "FloatLevelBall", Vector3(0.0, float_h, 0.0), 0.22, _mat_coping)
		_add_sphere(pole, "PoleBeaconLamp", Vector3(0.42, 3.65, 0.0), 0.14, _mat_red if is_alarm else _mat_green)


# ==============================================================================
# 4. 变体专属叠加层 (变体 B 4 号闸涌浪 / 变体 C 3/4 号闸旁散落崩断木梁)
# ==============================================================================
func _build_variant_overlays(parent: Node3D) -> void:
	if variant_mode == 1:
		# 变体 B (B_WavefrontSurgeLK4)：4 号闸 (Z=16, Y=6) 涌浪溢出堤顶的激流水带 (禁阴影)
		var g := Node3D.new()
		g.name = "VariantB_WavefrontSurgeLK4"
		parent.add_child(g)
		_add_box(g, "LK4SurgeCrest", Vector3(10.0, 6.45, 16.0), Vector3(8.6, 0.35, 3.4), _mat_water, false, false, false)
		_add_box(g, "StillingBasinHighWater", Vector3(10.0, -1.9, 44.8), Vector3(8.0, 0.12, 6.0), _mat_water, false, false, false)

	elif variant_mode == 2:
		# 变体 C (C_WaterHammerBreach)：3/4 号闸旁散落崩断黑橡木梁 (Z = 15..26m)
		var g := Node3D.new()
		g.name = "VariantC_SnappedTimberBeams"
		parent.add_child(g)

		var beam_pts: Array[Vector3] = [
			Vector3(4.2, 4.18, 22.8), Vector3(3.6, 4.22, 24.6),
			Vector3(15.6, 4.20, 21.2), Vector3(16.1, 4.18, 26.8),
			Vector3(4.1, 6.20, 15.6), Vector3(15.8, 6.22, 16.8),
			Vector3(16.4, 6.18, 18.2),
		]
		for i: int in range(beam_pts.size()):
			var bp: Vector3 = beam_pts[i]
			var bm := MeshInstance3D.new()
			bm.name = "SnappedOakBeam_%d" % i
			var box := BoxMesh.new()
			box.size = Vector3(0.38, 0.34, 2.35 + float(i % 2) * 0.75)
			bm.mesh = box
			bm.material_override = _mat_oak
			bm.position = bp
			bm.rotation = Vector3(0.08 * float(i % 3), 0.55 * float(i) + 0.3, 0.10)
			g.add_child(bm)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _build_lock_stair_flight(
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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.12, _mat_oak)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.12, _mat_oak)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_coping)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_coping)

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
		tread.material_override = _mat_coping if (i % 3 == 0) else _mat_towpath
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

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.05, _mat_coping)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.035, _mat_oak)

	var posts: int = maxi(2, int(ceil(length / 1.8)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_oak, false, false)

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


func _build_capstan_lamp(parent: Node3D, lamp_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lamp_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "Post", Vector3(0.0, 0.90, 0.0), 0.05, 1.80, _mat_oak, Vector3.ZERO, false)
	_add_sphere(g, "GasGlow", Vector3(0.0, 1.92, 0.0), 0.16, _mat_lamp)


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
