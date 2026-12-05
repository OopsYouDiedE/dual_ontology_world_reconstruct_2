@tool
class_name F29CompressorRoomAndCondenserCoilsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F29 · 地下氨冷库与亚稳态冰窖腔室 (S06-08) — SA-03 林德氨压缩机房、顶挂翅片冷凝排管、E2 吊冰天车检修廊与 E1 冰柱林栈道
## 统一坐标系：X in [0..24m], Y in [-8..+8m], Z in [0..28m]
## 所有可走面带真实碰撞入 &"walkable" 组 (检修廊碰撞宽 >= 1.15m)，冰体与冷雾关闭投射阴影。

const F29Materials = preload("res://levels/liminal_64/batch_04/f29/F29Materials.gd")

@export_enum("A_Canonical", "B_FlashFreezeW3P3", "C_BlueFlameShatter")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_iron: StandardMaterial3D
var _mat_basalt: StandardMaterial3D
var _mat_plaster: StandardMaterial3D
var _mat_frost: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_ice: StandardMaterial3D
var _mat_cork: StandardMaterial3D
var _mat_verdigris: StandardMaterial3D
var _mat_blue_flame: StandardMaterial3D
var _mat_sconce: StandardMaterial3D


func plan_kind() -> String:
	return "f29_compressor_room_and_condenser_coils"


func shape_key() -> Array:
	return ["f29_compressor_condenser", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(1.0, 1.0),
		Vector2(23.0, 1.0),
		Vector2(23.0, 27.0),
		Vector2(1.0, 27.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F29CompressorRoomAndCondenserCoils"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_east_linde_compressor_room(root)
	_build_overhead_condenser_coils_and_e2_crane_gallery(root)
	_build_e1_ice_pillar_catwalk_and_ice_chute(root)
	_build_variant_overlays(root)


func _init_materials() -> void:
	_mat_iron = F29Materials.ammonia_compressor_iron()
	_mat_basalt = F29Materials.wet_cold_basalt_floor()
	_mat_plaster = F29Materials.frosted_plaster_wall()
	_mat_frost = F29Materials.white_frost_ice_edge()
	_mat_brass = F29Materials.brass_cutoff_valve()
	_mat_ice = F29Materials.solid_metastable_ice()
	_mat_cork = F29Materials.cork_insulation_panel()
	_mat_verdigris = F29Materials.verdigris_valve_marker()
	_mat_blue_flame = F29Materials.blue_flame_ammonia_glow()
	_mat_sconce = F29Materials.explosion_proof_sconce_glow()


# ==============================================================================
# 1. 东侧林德氨压缩机房 (X in [18.5..22.8], Z in [6..22], Y = -4..0m)
# ==============================================================================
func _build_east_linde_compressor_room(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "EastLindeCompressorRoom"
	parent.add_child(g)

	# 压缩机房湿冷玄武岩地面 (Y = -4.0m) — walkable
	_add_walkable_deck(g, "CompressorRoomFloor",
		Vector3(20.65, -4.0, 14.0), Vector3(4.50, 0.28, 16.40), _mat_basalt, _mat_frost)

	# 隔热软木夹层与结霜抹灰墙体 (Y = -4.0 .. 0.0m)
	_add_box(g, "CompRoomWallN", Vector3(20.65, -2.0, 5.95), Vector3(4.40, 4.0, 0.36), _mat_plaster, true, false)
	_add_box(g, "CompRoomWallS", Vector3(20.65, -2.0, 22.05), Vector3(4.40, 4.0, 0.36), _mat_plaster, true, false)
	_add_box(g, "CompRoomWallE", Vector3(22.75, -2.0, 14.0), Vector3(0.36, 4.0, 16.0), _mat_cork, true, false)
	# 西侧隔墙 (X = 18.60，留中央拱门 Z in [12.8..15.2] 与检修观察窗)
	_add_box(g, "CompRoomWallW_N", Vector3(18.60, -2.0, 9.40), Vector3(0.36, 4.0, 6.80), _mat_plaster, true, false)
	_add_box(g, "CompRoomWallW_S", Vector3(18.60, -2.0, 18.60), Vector3(0.36, 4.0, 6.80), _mat_plaster, true, false)
	_add_box(g, "CompRoomWallW_Head", Vector3(18.60, -0.65, 14.0), Vector3(0.36, 1.30, 2.40), _mat_plaster, true, false)
	# 机房顶盖 (Y = 0.0m, 兼作 E0 东侧走道面) — walkable
	_add_walkable_deck(g, "CompressorRoomRoofDeck",
		Vector3(20.65, 0.0, 14.0), Vector3(4.60, 0.28, 16.60), _mat_basalt, _mat_frost)

	# --------------------------------------------------------------------------
	# 两台巨型卧式林德氨压缩机缸体与 2.4m 铸铁飞轮 (Z = 9.8m 与 Z = 18.2m)
	# --------------------------------------------------------------------------
	for comp_z: float in [9.8, 18.2]:
		var fw_z: float = comp_z + 1.85 if comp_z < 14.0 else comp_z - 1.85
		# 压缩机混凝土底座与卧式主缸体
		_add_box(g, "LindePlinth_%.1f" % comp_z, Vector3(20.85, -3.58, comp_z), Vector3(2.8, 0.56, 1.65), _mat_basalt, true, false)
		_add_cylinder(g, "LindeHorizontalCylinder_%.1f" % comp_z,
			Vector3(20.85, -2.75, comp_z), 0.62, 2.75, _mat_iron, Vector3(0.0, 0.0, PI * 0.5), true)
		# 缸端结霜氨气进出法兰
		_add_cylinder(g, "LindeFrostFlange_%.1f" % comp_z,
			Vector3(19.55, -2.75, comp_z), 0.68, 0.16, _mat_frost, Vector3(0.0, 0.0, PI * 0.5), false)
		# 连杆曲轴箱与主轴
		_add_cylinder(g, "LindeCrankShaft_%.1f" % comp_z,
			Vector3(21.4, -2.75, (comp_z + fw_z) * 0.5), 0.16, 2.1, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0), false)

		# 巨型铸铁飞轮 (直径 2.2m，绕 Z 轴竖立于 XZ/XY 平面)
		_build_cast_iron_flywheel(g, "LindeFlywheel_%.1f" % comp_z, Vector3(21.4, -2.55, fw_z), 1.10)

	# --------------------------------------------------------------------------
	# 黄铜截止阀组与白瓷压力表盘排 (沿西内壁 X = 19.05, Z in [8.0..20.0])
	# --------------------------------------------------------------------------
	_add_cylinder(g, "AmmoniaDischargeHeader",
		Vector3(19.15, -1.65, 14.0), 0.16, 14.4, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0), true)
	for vz: float in [8.2, 11.4, 16.6, 19.8]:
		_add_cylinder(g, "BrassCutoffBody_%.1f" % vz, Vector3(19.15, -1.65, vz), 0.22, 0.42, _mat_brass, Vector3.ZERO, false)
		_add_torus(g, "BrassCutoffWheel_%.1f" % vz, Vector3(19.15, -1.32, vz), 0.18, 0.24, _mat_brass, Vector3.ZERO)
		_add_cylinder(g, "VerdigrisMarkerRing_%.1f" % vz, Vector3(19.15, -1.65, vz + 0.32), 0.20, 0.10, _mat_verdigris, Vector3(PI * 0.5, 0.0, 0.0), false)

	# 三枚白瓷氨压表盘 (面向 +X 机房通道)
	for gz: float in [10.0, 14.0, 18.0]:
		_add_cylinder(g, "PorcelainGaugeBezel_%.1f" % gz,
			Vector3(18.88, -2.10, gz), 0.36, 0.12, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)
		_add_cylinder(g, "PorcelainGaugeFace_%.1f" % gz,
			Vector3(18.95, -2.10, gz), 0.31, 0.04, _mat_frost, Vector3(0.0, 0.0, PI * 0.5), false)
		var needle_ang: float = 0.25 if variant_mode == 0 else (1.75 if variant_mode == 1 else -1.55)
		var needle := MeshInstance3D.new()
		needle.name = "GaugeNeedle_%.1f" % gz
		var nbox := BoxMesh.new()
		nbox.size = Vector3(0.025, 0.24, 0.035)
		needle.mesh = nbox
		needle.material_override = _mat_iron
		needle.position = Vector3(18.99, -2.10, gz)
		needle.rotation = Vector3(-needle_ang, 0.0, 0.0)
		g.add_child(needle)

	# 机房防爆壁灯
	for lz: float in [7.2, 14.0, 20.8]:
		_build_explosion_proof_sconce(g, "CompRoomSconce_%.1f" % lz, Vector3(22.45, -1.2, lz))

	# 从 E-1(-4m) 压缩机房北端连通至 E0(0m) 与 E1(+4m) 的铸铁检修楼梯
	_build_cold_stair_flight(g, "StairCompRoomToE0", Vector3(17.4, -4.0, 6.2), Vector3(17.4, 0.0, 12.8), 1.18)
	_build_cold_stair_flight(g, "StairE0ToE1East", Vector3(20.3, 0.0, 21.8), Vector3(20.3, 4.0, 15.2), 1.18)


func _build_cast_iron_flywheel(parent: Node3D, wheel_name: String, center: Vector3, radius: float) -> void:
	var g := Node3D.new()
	g.name = wheel_name
	g.position = center
	parent.add_child(g)

	_add_torus(g, "Rim", Vector3.ZERO, radius - 0.14, radius, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cylinder(g, "Hub", Vector3.ZERO, 0.24, 0.30, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)
	for k: int in range(6):
		var ang: float = float(k) * PI / 3.0
		var spoke := MeshInstance3D.new()
		spoke.name = "Spoke_%d" % k
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, radius * 1.85, 0.10)
		spoke.mesh = bm
		spoke.material_override = _mat_iron
		spoke.rotation = Vector3(0.0, 0.0, ang)
		g.add_child(spoke)


# ==============================================================================
# 2. 顶挂铸铁翅片冷凝排管架 (Y = +6.2m) 与 E2(+8m) 吊冰天车轨道梁检修廊 (碰撞宽 >= 1.15m)
# ==============================================================================
func _build_overhead_condenser_coils_and_e2_crane_gallery(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CondenserCoilsAndE2CraneGallery"
	parent.add_child(g)

	var is_shatter_c: bool = (variant_mode == 2)

	# 4 排顶挂铸铁翅片冷凝排管架 (Y = +6.2m, X = 6.0, 10.0, 14.0, 18.0, Z in [4.0..24.0])
	var coil_xs: Array[float] = [6.0, 10.0, 14.0, 18.0]
	for cx: float in coil_xs:
		var ruptured_pipe: bool = is_shatter_c and (is_equal_approx(cx, 10.0) or is_equal_approx(cx, 14.0))
		if not ruptured_pipe:
			# 完整双层结霜氨冷凝排管
			_add_cylinder(g, "CondenserPipeUpper_%.0f" % cx,
				Vector3(cx, 6.45, 14.0), 0.16, 20.0, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0), true)
			_add_cylinder(g, "CondenserPipeLower_%.0f" % cx,
				Vector3(cx, 5.95, 14.0), 0.16, 20.0, _mat_frost, Vector3(PI * 0.5, 0.0, 0.0), true)
		else:
			# 变体 C：顶部两根结霜氨管 (X=10 与 X=14) 在 Z=14m 中段震裂断开并向外弯折！
			_add_cylinder(g, "CondenserPipeNorthSeg_%.0f" % cx,
				Vector3(cx, 6.20, 8.2), 0.17, 8.6, _mat_frost, Vector3(PI * 0.5, 0.0, 0.0), true)
			_add_cylinder(g, "CondenserPipeSouthSeg_%.0f" % cx,
				Vector3(cx, 6.20, 19.8), 0.17, 8.6, _mat_frost, Vector3(PI * 0.5, 0.0, 0.0), true)
			# 震裂外翻管口与蓝焰氨气裂口微光
			_add_strut(g, "RupturedPipeStubN_%.0f" % cx,
				Vector3(cx, 6.20, 12.4), Vector3(cx + (0.35 if cx < 12.0 else -0.35), 5.65, 13.5), 0.24, _mat_frost)
			_add_strut(g, "RupturedPipeStubS_%.0f" % cx,
				Vector3(cx, 6.20, 15.6), Vector3(cx + (-0.35 if cx < 12.0 else 0.35), 5.75, 14.5), 0.24, _mat_frost)
			_add_sphere(g, "AmmoniaRuptureBlueGlow_%.0f" % cx, Vector3(cx, 5.85, 14.0), 0.32, _mat_blue_flame)

		# 铸铁散热翅片 (每 1.8m 一组圆片/方片翅片) 与顶部吊杆
		for fi: int in range(11):
			var fz: float = 5.0 + float(fi) * 1.8
			if ruptured_pipe and absf(fz - 14.0) < 1.9:
				continue
			_add_box(g, "CondenserFin_%.0f_%d" % [cx, fi],
				Vector3(cx, 6.20, fz), Vector3(0.54, 0.92, 0.06), _mat_iron, false, false)
		for hz: float in [6.0, 14.0, 22.0]:
			_add_strut(g, "CondenserHanger_%.0f_%.0f" % [cx, hz],
				Vector3(cx, 6.55, hz), Vector3(cx, 8.0, hz), 0.08, _mat_iron)

	# --------------------------------------------------------------------------
	# E2(+8.0m) 吊冰天车轨道梁检修廊 (碰撞宽 1.40m >= 1.15m，全入 &"walkable")
	# --------------------------------------------------------------------------
	_add_walkable_deck(g, "E2WestCraneGallery",
		Vector3(2.30, 8.0, 14.0), Vector3(1.40, 0.22, 24.4), _mat_iron, _mat_frost)
	_add_walkable_deck(g, "E2EastCraneGallery",
		Vector3(21.70, 8.0, 14.0), Vector3(1.40, 0.22, 24.4), _mat_iron, _mat_frost)
	_add_walkable_deck(g, "E2NorthCrossGallery",
		Vector3(12.0, 8.0, 2.50), Vector3(18.0, 0.22, 1.40), _mat_iron, _mat_frost)
	_add_walkable_deck(g, "E2SouthCrossGallery",
		Vector3(12.0, 8.0, 25.50), Vector3(18.0, 0.22, 1.40), _mat_iron, _mat_frost)

	# 吊冰天车轨道钢梁与跨厅吊冰行车大梁 (Z = 14.0m)
	_add_box(g, "IceCraneRunwayBeamW", Vector3(3.05, 7.65, 14.0), Vector3(0.38, 0.55, 24.0), _mat_iron, true, false)
	_add_box(g, "IceCraneRunwayBeamE", Vector3(20.95, 7.65, 14.0), Vector3(0.38, 0.55, 24.0), _mat_iron, true, false)
	_add_box(g, "IceHoistBridgeGirder", Vector3(12.0, 7.55, 14.0), Vector3(18.0, 0.44, 0.65), _mat_iron, true, false)
	_add_box(g, "IceHoistTrolley", Vector3(12.0, 7.10, 14.0), Vector3(1.30, 0.48, 0.90), _mat_brass, false, false)

	# E2 检修廊安全护栏 (留西侧楼梯口)
	_add_railing(g, "E2WestInnerRail", Vector3(2.96, 8.11, 3.2), Vector3(2.96, 8.11, 24.8), 1.05)
	_add_railing(g, "E2EastInnerRail", Vector3(21.04, 8.11, 3.2), Vector3(21.04, 8.11, 24.8), 1.05)
	_add_railing(g, "E2NorthInnerRail", Vector3(2.96, 8.11, 3.18), Vector3(21.04, 8.11, 3.18), 1.05)
	_add_railing(g, "E2SouthInnerRail", Vector3(2.96, 8.11, 24.82), Vector3(21.04, 8.11, 24.82), 1.05)

	# E1(+4m) -> E2(+8m) 铸铁检修斜梯 (位于西侧 Z = 18.2..24.8)
	_build_cold_stair_flight(g, "StairE1ToE2West", Vector3(3.55, 4.0, 18.4), Vector3(2.30, 8.0, 24.8), 1.18)


# ==============================================================================
# 3. E1(+4m) 冰柱林架空木格栅栈道与上层碎冰滑槽台 (铁栏冻裂留 1.2m 缺口)
# ==============================================================================
func _build_e1_ice_pillar_catwalk_and_ice_chute(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E1IcePillarCatwalkAndIceChute"
	parent.add_child(g)

	# 东西双侧架空木格栅栈道 (软木防滑格栅面，宽 1.40m >= 1.15m，入 &"walkable")
	_add_walkable_deck(g, "E1WestGratingCatwalk",
		Vector3(3.70, 4.0, 14.0), Vector3(1.40, 0.20, 22.0), _mat_cork, _mat_frost)
	_add_walkable_deck(g, "E1EastGratingCatwalk",
		Vector3(20.30, 4.0, 14.0), Vector3(1.40, 0.20, 22.0), _mat_cork, _mat_frost)
	# 穿行冰柱林的中央架空木格栅短桥 (Z = 14.0m, 跨 X in [4.4..19.6], 宽 1.35m, &"walkable")
	_add_walkable_deck(g, "E1MidIcePillarBridge",
		Vector3(12.0, 4.0, 14.0), Vector3(15.20, 0.20, 1.35), _mat_cork, _mat_frost)

	# 栈道铁栏冻裂缺口 (严格留出 1.20m 缺口 + 冻裂冰棱与歪折铁栏残桩)：
	# 西栈道内侧 X=4.36 在 Z=10.0 留 1.2m 缺口 [9.4..10.6]，且在 Z=13.3..14.7 接中桥
	_add_railing(g, "E1WestRail1", Vector3(4.36, 4.10, 3.2), Vector3(4.36, 4.10, 9.4), 1.05)
	_add_railing(g, "E1WestRail2", Vector3(4.36, 4.10, 10.6), Vector3(4.36, 4.10, 13.32), 1.05)
	_add_railing(g, "E1WestRail3", Vector3(4.36, 4.10, 14.68), Vector3(4.36, 4.10, 24.8), 1.05)
	_build_frost_cracked_rail_gap(g, "E1WestFrostGap_Z10", Vector3(4.36, 4.10, 10.0), 1.20, true)

	# 东栈道内侧 X=19.64 在 Z=18.0 留 1.2m 缺口 [17.4..18.6]
	_add_railing(g, "E1EastRail1", Vector3(19.64, 4.10, 3.2), Vector3(19.64, 4.10, 13.32), 1.05)
	_add_railing(g, "E1EastRail2", Vector3(19.64, 4.10, 14.68), Vector3(19.64, 4.10, 17.4), 1.05)
	_add_railing(g, "E1EastRail3", Vector3(19.64, 4.10, 18.6), Vector3(19.64, 4.10, 24.8), 1.05)
	_build_frost_cracked_rail_gap(g, "E1EastFrostGap_Z18", Vector3(19.64, 4.10, 18.0), 1.20, true)

	# 中桥北/南护栏在 X=12.0 处留 1.2m 冻裂缺口 [11.4..12.6]
	_add_railing(g, "E1MidBridgeRailNW", Vector3(4.4, 4.10, 13.35), Vector3(11.4, 4.10, 13.35), 1.05)
	_add_railing(g, "E1MidBridgeRailNE", Vector3(12.6, 4.10, 13.35), Vector3(19.6, 4.10, 13.35), 1.05)
	_add_railing(g, "E1MidBridgeRailSW", Vector3(4.4, 4.10, 14.65), Vector3(11.4, 4.10, 14.65), 1.05)
	_add_railing(g, "E1MidBridgeRailSE", Vector3(12.6, 4.10, 14.65), Vector3(19.6, 4.10, 14.65), 1.05)
	_build_frost_cracked_rail_gap(g, "E1MidBridgeFrostGapN", Vector3(12.0, 4.10, 13.35), 1.20, false)

	# --------------------------------------------------------------------------
	# 上层碎冰滑槽台 (西侧 X in [1.1..3.1], Z in [9.8..16.2], Y = 4.0m)
	# --------------------------------------------------------------------------
	_add_walkable_deck(g, "CrushedIceChutePlatform",
		Vector3(2.10, 4.0, 13.0), Vector3(2.00, 0.24, 6.40), _mat_cork, _mat_frost)
	# 碎冰机铸铁料斗与黄铜扳闸
	_add_box(g, "IceCrusherHopper", Vector3(1.85, 4.95, 13.0), Vector3(1.25, 1.55, 1.85), _mat_iron, true, false)
	_add_cylinder(g, "IceChuteBrassLever", Vector3(2.55, 4.85, 14.1), 0.05, 0.85, _mat_brass, Vector3(0.35, 0.0, 0.0), false)
	# 斜向碎冰滑槽 (从碎冰料斗向东下倾至冰窖下层，视觉斜槽 + 碎冰块堆)
	_add_strut(g, "IceChuteTroughL", Vector3(2.4, 4.45, 12.55), Vector3(6.2, 1.35, 12.55), 0.16, _mat_iron)
	_add_strut(g, "IceChuteTroughR", Vector3(2.4, 4.45, 13.45), Vector3(6.2, 1.35, 13.45), 0.16, _mat_iron)
	_add_strut(g, "IceChuteBed", Vector3(2.4, 4.35, 13.0), Vector3(6.2, 1.25, 13.0), 0.82, _mat_frost)
	for ic_i: int in range(4):
		_add_box(g, "CrushedIceChunk_%d" % ic_i,
			Vector3(1.9 + float(ic_i) * 0.25, 5.82 + float(ic_i % 2) * 0.12, 12.6 + float(ic_i % 3) * 0.35),
			Vector3(0.36, 0.28, 0.36), _mat_ice, false, false, false)

	# 冰柱林栈道防爆照明壁灯
	for lz: float in [6.0, 14.0, 22.0]:
		_build_explosion_proof_sconce(g, "E1WestSconce_%.0f" % lz, Vector3(3.12, 5.4, lz))
		_build_explosion_proof_sconce(g, "E1EastSconce_%.0f" % lz, Vector3(20.88, 5.4, lz))


func _build_frost_cracked_rail_gap(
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
	var off: Vector3 = Vector3(0.0, 0.0, half_w) if along_z else Vector3(half_w, 0.0, 0.0)
	# 冻裂歪斜的断栏残桩与结霜冰棱
	_add_strut(g, "CrackedStubA", center - off, center - off + Vector3(0.18, 0.72, 0.10), 0.06, _mat_iron)
	_add_strut(g, "CrackedStubB", center + off, center + off + Vector3(-0.16, 0.68, -0.10), 0.06, _mat_iron)
	_add_box(g, "FrostCrackRim", center + Vector3(0.0, 0.04, 0.0),
		Vector3(0.14, 0.08, gap_width) if along_z else Vector3(gap_width, 0.08, 0.14), _mat_frost, false, false)


# ==============================================================================
# 4. 变体专属叠加层 (变体 B 骤冻冰凌 W3P3 / 变体 C 顶部两根结霜氨管震裂喷冷雾)
# ==============================================================================
func _build_variant_overlays(parent: Node3D) -> void:
	if variant_mode == 1:
		# 变体 B (B_FlashFreezeW3P3)：冷凝排管下方垂挂密集亚稳态冰凌幕 (关闭阴影、零碰撞)
		var g := Node3D.new()
		g.name = "VariantB_FlashFreezeIcicles"
		parent.add_child(g)
		for cx: float in [6.0, 10.0, 14.0, 18.0]:
			for iz: float in [7.0, 11.0, 17.0, 21.0]:
				var ic := MeshInstance3D.new()
				ic.name = "CondenserIcicle_%.0f_%.0f" % [cx, iz]
				var cone := CylinderMesh.new()
				cone.top_radius = 0.22
				cone.bottom_radius = 0.02
				cone.height = 1.65
				ic.mesh = cone
				ic.material_override = _mat_ice
				ic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ic.position = Vector3(cx, 5.05, iz)
				g.add_child(ic)

	elif variant_mode == 2:
		# 变体 C (C_BlueFlameShatter)：顶部 X=10m 与 X=14m 两根震裂氨管向下喷涌高压冷雾幕 (全部禁阴影、零碰撞)
		var g := Node3D.new()
		g.name = "VariantC_RupturedAmmoniaColdMist"
		parent.add_child(g)
		for cx: float in [10.0, 14.0]:
			# 向下扩散的冷雾喷柱
			var plume := MeshInstance3D.new()
			plume.name = "AmmoniaColdMistJet_%.0f" % cx
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.28
			cyl.bottom_radius = 1.95
			cyl.height = 4.60
			cyl.radial_segments = 18
			plume.mesh = cyl
			plume.material_override = _mat_frost
			plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			plume.position = Vector3(cx, 3.65, 14.0)
			g.add_child(plume)

			# 裂口周边幽蓝氨焰冷光晕
			_add_box(g, "BlueFlameMistGlow_%.0f" % cx,
				Vector3(cx, 4.95, 14.0), Vector3(1.10, 1.35, 1.10), _mat_blue_flame, false, false, false)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _build_cold_stair_flight(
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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.12, _mat_iron)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.12, _mat_iron)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_frost)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_frost)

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
		tread.material_override = _mat_frost if (i % 4 == 0) else _mat_iron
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


func _add_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_frost)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_iron)

	var posts: int = maxi(2, int(ceil(length / 1.8)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_iron, false, false)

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


func _build_explosion_proof_sconce(parent: Node3D, sconce_name: String, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = sconce_name
	g.position = pos
	parent.add_child(g)

	_add_cylinder(g, "Cage", Vector3.ZERO, 0.14, 0.28, _mat_brass, Vector3.ZERO, false)
	_add_sphere(g, "GlowBulb", Vector3(0.0, -0.06, 0.0), 0.11, _mat_sconce)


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
