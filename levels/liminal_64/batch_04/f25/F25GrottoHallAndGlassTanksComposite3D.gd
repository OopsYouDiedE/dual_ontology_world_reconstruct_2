@tool
class_name F25GrottoHallAndGlassTanksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F25 · 地下玻璃水族馆（S02-09，24×16×36m）
## SA-02：巴黎特罗卡德罗岩洞式承重外墙与仿岩砖拱顶、东西 6m 宽深水巨缸与铸铁承压窗框、
##        E-1 弧形海底玻璃隧道、E-2 砂缸过滤机房环廊与中央圆柱珊瑚缸复合结构。
## 统一坐标系：
##   - X in [0..24m]（西缸 1..7、中央 9m 观景主廊 7.5..16.5、东缸 17..23）
##   - Y in [-8..+8m]（E-2=-8 过滤暗廊、E-1=-4 弧形海底隧道、E0=0 主展厅、
##                     E1=+4 投喂栈道、E2=+8 缸顶维护沿与采光井）
##   - Z in [0..36m]（9×4m 承压窗垛柱距；精确留空 Z=18.0m 给 SA-04 动态弧形防水隔舱滑门 ArchedBulkheadDoorBody）
## 约束：全部材质使用 F25Materials，零占位；OccluderInstance3D 仅锚定展缸后实心混凝土维生墙与 E-2 机房隔墙；
##       玻璃、水体、壁灯罩与贴片严禁遮挡、严禁投阴影 SHADOW_CASTING_SETTING_OFF。

const F25Materials := preload("res://levels/liminal_64/batch_04/f25/F25Materials.gd")

const FOOTPRINT_X: float = 24.0
const FOOTPRINT_Z: float = 36.0
const BASE_Y: float = -8.0
const TOP_Y: float = 8.0

@export_enum("A_Canonical", "B_FullFloodOpticW3", "C_DrainedShatteredTank") var variant_mode: int = 0:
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
	root.name = "F25AquariumRoot"
	_mark_generated(root)
	add_child(root)

	_build_grotto_shell_and_vault(root)
	_build_main_gallery_and_mega_tanks(root)
	_build_central_coral_tank(root)
	_build_underwater_glass_tunnel_em1(root)
	_build_filter_pump_ring_em2(root)
	_build_variant_features(root)
	_build_frame_bolts_multimesh(root)
	_build_life_support_occluders(root)


# ==============================================================================
# 1. 巴黎特罗卡德罗岩洞式 1.0m 承重外墙、仿岩砖拱顶（净高 6.8m）与 6% 采光井
# ==============================================================================
func _build_grotto_shell_and_vault(parent: Node3D) -> void:
	var g := _make_group(parent, "GrottoShellAndVault")
	var mat_rock := F25Materials.wet_basalt_grotto()
	var mat_marble := F25Materials.pale_marble_coping()
	var mat_iron := F25Materials.blackened_cast_iron()
	var mat_glass := F25Materials.thick_cast_glass()
	var mat_terrazzo := F25Materials.grey_terrazzo_floor()

	# 西外承重维生墙（X=0.5, 厚 1.0m, Y in [-8..8], Z in [0..36]）
	_add_box(g, "OuterWall_West_1m", Vector3(0.5, 0.0, 18.0), Vector3(1.0, 16.0, 36.0), mat_rock, true, false)

	# 东外承重维生墙（X=23.5, 厚 1.0m）：在东 4 号缸后方 Z in [12.8..15.2], Y in [0..3.4] 留出泵房检修通道口
	_add_box(g, "OuterWall_East_Sub", Vector3(23.5, -4.0, 18.0), Vector3(1.0, 8.0, 36.0), mat_rock, true, false)
	_add_wall_z_with_opening(g, "OuterWall_East_Up", 0.0, 36.0, 23.5, 1.0, 0.0, 8.0, 12.8, 15.2, 0.0, 3.4, mat_rock)

	# 南北 1.0m 厚端墙（Z=0.5 与 Z=35.5），精确留出中央观景主廊 E0(8×6.2m)、E-1 隧道与 E-2 过滤廊开口
	for end_idx: int in range(2):
		var ez: float = 0.5 if end_idx == 0 else 35.5
		var etag: String = "N" if end_idx == 0 else "S"
		# 左右实心缸端墙 X in [0..8] 与 [16..24], Y in [-8..8]
		_add_box(g, "EndWall_%s_W" % etag, Vector3(4.0, 0.0, ez), Vector3(8.0, 16.0, 1.0), mat_rock, true, false)
		_add_box(g, "EndWall_%s_E" % etag, Vector3(20.0, 0.0, ez), Vector3(8.0, 16.0, 1.0), mat_rock, true, false)
		# 中央区段封头（留空 E0: Y=0..6.2、E-1: Y=-4..-0.8、E-2: Y=-8..-4.8）
		_add_box(g, "EndWall_%s_TopHeader" % etag, Vector3(12.0, 7.1, ez), Vector3(8.0, 1.8, 1.0), mat_rock, true, false)
		_add_box(g, "EndWall_%s_Em1Header" % etag, Vector3(12.0, -0.4, ez), Vector3(8.0, 0.8, 1.0), mat_rock, true, false)
		_add_box(g, "EndWall_%s_Em2Header" % etag, Vector3(12.0, -4.4, ez), Vector3(8.0, 0.8, 1.0), mat_rock, true, false)

	# E2(+8.0m) 东西缸顶维护沿平台（X in [0..7.5] 与 [16.5..24]，可走）
	_add_box(g, "TankTopRim_E2_W", Vector3(3.75, 7.75, 18.0), Vector3(7.5, 0.5, 36.0), mat_terrazzo, true, true)
	_add_box(g, "TankTopRim_E2_E", Vector3(20.25, 7.75, 18.0), Vector3(7.5, 0.5, 36.0), mat_terrazzo, true, true)

	# 中央主廊仿岩砖拱顶（净高 6.8m，X in [7.2..16.8]），在 Z=6, 18, 30 留出 3 处总面积 ~6% 采光井开口
	# 拱肩侧壳（X in [7.2..10.2] 与 [13.8..16.8]，斜拱起至 y=6.8m）
	for side_idx: int in range(2):
		var sx: float = 8.7 if side_idx == 0 else 15.3
		var tilt: float = 0.32 if side_idx == 0 else -0.32
		var v_shell := Node3D.new()
		v_shell.name = "VaultHaunch_%d" % side_idx
		v_shell.position = Vector3(sx, 6.25, 18.0)
		v_shell.rotation = Vector3(0.0, 0.0, tilt)
		g.add_child(v_shell)
		_add_box(v_shell, "RockBrick", Vector3.ZERO, Vector3(3.4, 0.55, 35.0), mat_rock, true, false)

	# 拱顶中央平冠板（X in [10.2..13.8], y=6.8m，在 Z in [3.6..8.4], [15.6..20.4], [27.6..32.4] 开 3 处采光井）
	var solid_crown_spans: Array[Vector2] = [
		Vector2(0.8, 3.6), Vector2(8.4, 15.6), Vector2(20.4, 27.6), Vector2(32.4, 35.2)
	]
	for idx: int in range(solid_crown_spans.size()):
		var z0: float = solid_crown_spans[idx].x
		var z1: float = solid_crown_spans[idx].y
		_add_box(g, "VaultCrownSolid_%d" % idx, Vector3(12.0, 7.1, (z0 + z1) * 0.5), Vector3(3.6, 0.6, z1 - z0), mat_rock, true, false)

	# 3 处 6% 采光井井框（y=6.8..8.0）+ 顶面浇铸采光玻璃（严格零阴影）
	for sk_z: float in [6.0, 18.0, 30.0]:
		_add_box(g, "SkylightCurbN_%.0f" % sk_z, Vector3(12.0, 7.55, sk_z - 2.4), Vector3(3.8, 0.9, 0.25), mat_marble, false, false)
		_add_box(g, "SkylightCurbS_%.0f" % sk_z, Vector3(12.0, 7.55, sk_z + 2.4), Vector3(3.8, 0.9, 0.25), mat_marble, false, false)
		_add_box(g, "SkylightCurbW_%.0f" % sk_z, Vector3(10.1, 7.55, sk_z), Vector3(0.25, 0.9, 4.8), mat_marble, false, false)
		_add_box(g, "SkylightCurbE_%.0f" % sk_z, Vector3(13.9, 7.55, sk_z), Vector3(0.25, 0.9, 4.8), mat_marble, false, false)
		var sk_glass := _add_box_mesh(g, "SkylightGlass_%.0f" % sk_z, Vector3(12.0, 7.92, sk_z), Vector3(3.6, 0.08, 4.6), mat_glass)
		sk_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 每 4m 一榀铸铁拱肋加强筋
	for i: int in range(10):
		var rz: float = float(i) * 4.0
		_add_box(g, "VaultIronRib_%02d" % i, Vector3(12.0, 6.72, rz), Vector3(9.4, 0.24, 0.24), mat_iron, false, false)


# ==============================================================================
# 2. 中央 9m 观景主廊、东西 6.0m 深水巨缸、铸铁承压窗框与厚浇铸玻璃壁
# ==============================================================================
func _build_main_gallery_and_mega_tanks(parent: Node3D) -> void:
	var g := _make_group(parent, "MainGalleryAndMegaTanks")
	var mat_terrazzo := F25Materials.grey_terrazzo_floor()
	var mat_iron := F25Materials.blackened_cast_iron()
	var mat_marble := F25Materials.pale_marble_coping()
	var mat_copper := F25Materials.verdigris_copper_trim()
	var mat_glass := F25Materials.thick_cast_glass()
	var mat_water := F25Materials.aquarium_deep_water()
	var mat_rock := F25Materials.wet_basalt_grotto()
	var mat_brass := F25Materials.brass_pump_valve()
	var mat_sconce := F25Materials.gallery_gas_sconce_glow()

	# 中央 9m 观景主廊 E0(0m) 水磨石地坪（X in [7.2..16.8], Z in [0..36]，可走）
	_add_box(g, "MainGalleryFloor_E0", Vector3(12.0, -0.35, 18.0), Vector3(9.6, 0.7, 36.0), mat_terrazzo, true, true)
	# Z=18.0m 处 SA-04 动态弧形防水隔舱滑门 ArchedBulkheadDoorBody 止水门槛（精确留空门洞！）
	_add_box(g, "BulkheadThreshold_Z18", Vector3(12.0, 0.03, 18.0), Vector3(9.0, 0.06, 0.36), mat_marble, false, false)

	# 东西缸底板（Y=-0.2m，可走，供变体 C 东 4 号缸破壁穿行）与 E1(+4m) 投喂栈道
	_add_box(g, "WestTankFloor", Vector3(4.0, -0.45, 18.0), Vector3(6.2, 0.5, 34.4), mat_rock, true, true)
	_add_box(g, "EastTankFloor", Vector3(20.0, -0.45, 18.0), Vector3(6.2, 0.5, 34.4), mat_rock, true, true)
	_add_box(g, "FeedingCatwalk_E1_W", Vector3(5.6, 4.1, 18.0), Vector3(1.6, 0.28, 34.0), mat_iron, true, true)
	_add_box(g, "FeedingCatwalk_E1_E", Vector3(18.4, 4.1, 18.0), Vector3(1.6, 0.28, 34.0), mat_iron, true, true)

	# 东西缸内部仿岩布景与 9×4m 铸铁工字承压窗框 + 厚浇铸玻璃壁（等效 0.5m 刚体碰撞墙）
	for side_idx: int in range(2):
		var frame_x: float = 7.25 if side_idx == 0 else 16.75
		var tank_cx: float = 4.0 if side_idx == 0 else 20.0
		var stag: String = "W" if side_idx == 0 else "E"
		var inward: float = 1.0 if side_idx == 0 else -1.0

		# 下窗台大理石防撞台沿与铜锈底框
		_add_box(g, "TankSill_%s" % stag, Vector3(frame_x, 0.42, 18.0), Vector3(0.56, 0.84, 36.0), mat_marble, true, false)
		_add_box(g, "TankCopperTrim_%s" % stag, Vector3(frame_x + inward * 0.28, 0.86, 18.0), Vector3(0.14, 0.12, 36.0), mat_copper, false, false)
		_add_box(g, "TankTopHeader_%s" % stag, Vector3(frame_x, 5.85, 18.0), Vector3(0.58, 0.65, 36.0), mat_iron, true, false)

		# 10 根每 4m 一柱的铸铁工字承压窗垛柱（Z=0, 4, ..., 36）+ 2300K 煤气壁灯（零阴影）
		for p: int in range(10):
			var pz: float = float(p) * 4.0
			_add_box(g, "PressurePier_%s_%02d" % [stag, p], Vector3(frame_x, 3.0, pz), Vector3(0.62, 6.0, 0.46), mat_iron, true, false)
			if p > 0 and p < 9 and p % 2 == 1:
				var sconce := _add_box_mesh(g, "GallerySconce_%s_%02d" % [stag, p], Vector3(frame_x + inward * 0.40, 3.4, pz), Vector3(0.20, 0.34, 0.22), mat_sconce)
				sconce.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 9 跨厚浇铸玻璃壁（每跨宽 3.54m，高 4.7m，等效 0.5m 刚体碰撞墙，玻璃零阴影）
		for bay: int in range(9):
			var bz: float = float(bay) * 4.0 + 2.0
			# 变体 C：东侧 4 号缸（bay==3, Z in [12..16]）玻璃打碎并清空下窗台局部阻挡，形成直穿泵房的破壁通道！
			var is_shattered_bay: bool = (variant_mode == 2) and (side_idx == 1) and (bay == 3)
			if is_shattered_bay:
				# 碎裂残留玻璃尖齿（严格零阴影，无阻挡碰撞）
				var shard_t := _add_box_mesh(g, "ShatteredGlassTop_E4", Vector3(frame_x, 5.15, bz), Vector3(0.10, 0.65, 3.2), mat_glass)
				shard_t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var shard_l := _add_box_mesh(g, "ShatteredGlassSide_E4", Vector3(frame_x, 2.8, bz - 1.55), Vector3(0.10, 3.2, 0.42), mat_glass)
				shard_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# 破壁过槛踏板（可走）
				_add_box(g, "BreachStep_E4", Vector3(frame_x, 0.55, bz), Vector3(1.1, 0.45, 2.8), mat_marble, true, true)
			else:
				var pane := _add_box_mesh(g, "TankGlass_%s_%02d" % [stag, bay], Vector3(frame_x, 3.18, bz), Vector3(0.16, 4.7, 3.54), mat_glass)
				pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# 等效 0.5m 刚体防穿模碰撞墙
				_add_invisible_collision(g, "TankGlassCol_%s_%02d" % [stag, bay], Vector3(frame_x, 3.18, bz), Vector3(0.50, 4.7, 3.54), false)

			# 缸内局部玄武岩礁石造景（避开东 4 号缸破壁通路）
			if not is_shattered_bay and bay % 2 == 0:
				_add_box(g, "TankReefRock_%s_%02d" % [stag, bay], Vector3(tank_cx - inward * 1.4, 1.1, bz), Vector3(2.2, 2.2, 2.4), mat_rock, false, false)

		# 巨缸水体（严格不投阴影、无遮挡器）
		if variant_mode == 2 and side_idx == 1:
			# 变体 C 东缸 4 号缸放空，仅其余区段保留低水位（Z in [1..12] 与 [16..35]）
			var ew1 := _add_box_mesh(g, "EastWater_LowN", Vector3(tank_cx, 1.0, 6.5), Vector3(5.6, 1.8, 10.6), mat_water)
			ew1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ew2 := _add_box_mesh(g, "EastWater_LowS", Vector3(tank_cx, 1.0, 25.5), Vector3(5.6, 1.8, 18.6), mat_water)
			ew2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var water_h: float = 4.4
			if variant_mode == 1:
				water_h = 5.6 # B_FullFloodOpticW3 满水位高光折射
			elif variant_mode == 2:
				water_h = 1.8 # C_DrainedShatteredTank 西缸降水位
			var w_mesh := _add_box_mesh(g, "TankWater_%s" % stag, Vector3(tank_cx, water_h * 0.5, 18.0), Vector3(5.6, water_h, 33.8), mat_water)
			w_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# E1 投喂栈道黄铜维生总阀
		_add_cylinder(g, "FeedingBrassValve_%s" % stag, Vector3(frame_x - inward * 1.6, 4.9, 18.0), 0.28, 0.14, mat_brass, Vector3(0.0, 0.0, PI * 0.5))


# ==============================================================================
# 3. 中央圆柱珊瑚缸（(12.0, y, 26.0)，R=2.0m，避开 Z=18m 动态滑门区）
# ==============================================================================
func _build_central_coral_tank(parent: Node3D) -> void:
	var g := _make_group(parent, "CentralCoralTank")
	var mat_marble := F25Materials.pale_marble_coping()
	var mat_iron := F25Materials.blackened_cast_iron()
	var mat_glass := F25Materials.thick_cast_glass()
	var mat_water := F25Materials.aquarium_deep_water()
	var mat_rock := F25Materials.wet_basalt_grotto()

	var cpos := Vector3(12.0, 0.0, 26.0)
	# 大理石圆柱基座（带刚体碰撞）
	_add_cylinder_with_col(g, "CoralPlinth", cpos + Vector3(0.0, 0.45, 0.0), 2.15, 0.90, mat_marble, false)
	# 铸铁顶冠环与 4 根承压立筋
	_add_cylinder(g, "CoralCrownRing", cpos + Vector3(0.0, 5.75, 0.0), 2.12, 0.40, mat_iron, Vector3.ZERO)
	for k: int in range(4):
		var ang: float = float(k) * PI * 0.5 + PI * 0.25
		_add_box(g, "CoralStrut_%d" % k, cpos + Vector3(cos(ang) * 2.02, 3.3, sin(ang) * 2.02), Vector3(0.18, 4.8, 0.18), mat_iron, false, false)

	# 圆柱形厚浇铸玻璃壁 + 内部冷青水柱（严格零阴影）+ 刚体防穿模碰撞体
	var c_glass := _add_cylinder(g, "CoralGlassWall", cpos + Vector3(0.0, 3.3, 0.0), 2.00, 4.7, mat_glass, Vector3.ZERO)
	c_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_invisible_collision(g, "CoralTankCol", cpos + Vector3(0.0, 3.3, 0.0), Vector3(3.75, 4.7, 3.75), false)

	var c_water_h: float = 4.5 if variant_mode != 2 else 1.8
	var c_water := _add_cylinder(g, "CoralWaterCore", cpos + Vector3(0.0, 0.95 + c_water_h * 0.5, 0.0), 1.88, c_water_h, mat_water, Vector3.ZERO)
	c_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 中央仿玄武岩珊瑚礁塔核
	_add_cylinder(g, "CoralBasaltSpire", cpos + Vector3(0.0, 2.4, 0.0), 0.78, 3.0, mat_rock, Vector3.ZERO)


# ==============================================================================
# 4. E-1(-4m) 弧形海底玻璃隧道（简化拱壳 BoxShape3D 碰撞组）
# ==============================================================================
func _build_underwater_glass_tunnel_em1(parent: Node3D) -> void:
	var g := _make_group(parent, "UnderwaterGlassTunnel_Em1")
	var mat_terrazzo := F25Materials.grey_terrazzo_floor()
	var mat_iron := F25Materials.blackened_cast_iron()
	var mat_glass := F25Materials.thick_cast_glass()
	var mat_water := F25Materials.aquarium_deep_water()
	var mat_copper := F25Materials.verdigris_copper_trim()

	# 隧道可行走水磨石底板（X in [9.8..14.2], Y=-4.0, Z in [0..36]）
	_add_box(g, "TunnelFloor_Em1", Vector3(12.0, -4.3, 18.0), Vector3(4.6, 0.6, 36.0), mat_terrazzo, true, true)
	_add_box(g, "TunnelTrim_W", Vector3(9.85, -3.96, 18.0), Vector3(0.18, 0.08, 36.0), mat_copper, false, false)
	_add_box(g, "TunnelTrim_E", Vector3(14.15, -3.96, 18.0), Vector3(0.18, 0.08, 36.0), mat_copper, false, false)

	# 6 段简化弧形玻璃拱壳（R=2.3m，中心 (12.0, -3.4, 18.0)）：玻璃零阴影 + 简化 BoxShape3D 碰撞组
	var segs: int = 6
	var r: float = 2.3
	for s: int in range(segs):
		var a0: float = PI * float(s) / float(segs)
		var a1: float = PI * float(s + 1) / float(segs)
		var am: float = (a0 + a1) * 0.5
		var vx: float = 12.0 - cos(am) * r
		var vy: float = -3.4 + sin(am) * r
		var seg_w: float = (PI * r / float(segs)) + 0.08

		var seg_node := Node3D.new()
		seg_node.name = "TunnelArchGlass_%d" % s
		seg_node.position = Vector3(vx, vy, 18.0)
		seg_node.rotation = Vector3(0.0, 0.0, PI * 0.5 - am)
		g.add_child(seg_node)

		var gm := _add_box_mesh(seg_node, "Glass", Vector3.ZERO, Vector3(seg_w, 0.14, 35.0), mat_glass)
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_invisible_collision(seg_node, "ArchCol", Vector3.ZERO, Vector3(seg_w, 0.32, 35.0), false)

	# 隧道铸铁加固拱肋环（每 4m 一道）
	for i: int in range(9):
		var rz: float = 2.0 + float(i) * 4.0
		_add_box(g, "TunnelRibW_%02d" % i, Vector3(9.65, -2.5, rz), Vector3(0.24, 3.0, 0.24), mat_iron, false, false)
		_add_box(g, "TunnelRibE_%02d" % i, Vector3(14.35, -2.5, rz), Vector3(0.24, 3.0, 0.24), mat_iron, false, false)
		_add_box(g, "TunnelRibTop_%02d" % i, Vector3(12.0, -1.05, rz), Vector3(4.8, 0.24, 0.24), mat_iron, false, false)

	# 隧道外围环绕深水区（X in [5.5..9.5] 与 [14.5..18.5]，Y in [-4.0..-0.6]，严格零阴影）
	var tw_w := _add_box_mesh(g, "TunnelWater_W", Vector3(7.5, -2.3, 18.0), Vector3(3.8, 3.2, 34.0), mat_water)
	tw_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw_e := _add_box_mesh(g, "TunnelWater_E", Vector3(16.5, -2.3, 18.0), Vector3(3.8, 3.2, 34.0), mat_water)
	tw_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 5. E-2(-8m) 砂缸过滤机房环廊与 6 座工业砂滤罐
# ==============================================================================
func _build_filter_pump_ring_em2(parent: Node3D) -> void:
	var g := _make_group(parent, "FilterPumpRing_Em2")
	var mat_terrazzo := F25Materials.grey_terrazzo_floor()
	var mat_rock := F25Materials.wet_basalt_grotto()
	var mat_iron := F25Materials.blackened_cast_iron()
	var mat_brass := F25Materials.brass_pump_valve()
	var mat_sconce := F25Materials.gallery_gas_sconce_glow()

	# E-2(-8m) 机房全地坪（可走）
	_add_box(g, "FilterRoomFloor_Em2", Vector3(12.0, -8.35, 18.0), Vector3(22.0, 0.7, 34.8), mat_terrazzo, true, true)
	# 中央实心混凝土维生隔墙核心（X in [8.5..15.5], Z in [7..29], Y in [-8..-4.6]，形成外环机房通道）
	_add_box(g, "FilterCoreDivider", Vector3(12.0, -6.3, 18.0), Vector3(7.0, 3.4, 22.0), mat_rock, true, false)

	# 东西两侧 6 座大型铸铁砂滤罐与黄铜水泵阀组
	for fz: float in [9.0, 18.0, 27.0]:
		for fx: float in [3.2, 20.8]:
			_add_cylinder_with_col(g, "SandFilterTank_%.0f_%.0f" % [fx, fz], Vector3(fx, -6.4, fz), 1.15, 3.1, mat_iron, false)
			var inward: float = 1.0 if fx < 12.0 else -1.0
			_add_cylinder(g, "FilterValve_%.0f_%.0f" % [fx, fz], Vector3(fx + inward * 1.25, -6.8, fz), 0.24, 0.16, mat_brass, Vector3(0.0, 0.0, PI * 0.5))

	# 机房 2300K 暗廊煤气壁灯（零阴影）
	for lz: float in [6.0, 18.0, 30.0]:
		var lamp := _add_box_mesh(g, "FilterLamp_%.0f" % lz, Vector3(8.35, -5.6, lz), Vector3(0.18, 0.30, 0.20), mat_sconce)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 三态变体特征（C: 东 4 号缸爆缸溢流海水盐霜地洼与碎玻璃碴）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	if variant_mode != 2:
		return
	var g := _make_group(parent, "VariantC_ShatteredPuddles")
	var mat_salt := F25Materials.salt_frost_puddle()
	var mat_glass := F25Materials.thick_cast_glass()

	# 溢流海水在主展厅与东 4 号缸底留下的湿咸白盐霜地洼（零阴影）
	var p1 := _add_box_mesh(g, "SaltPuddle_Gallery", Vector3(14.5, 0.02, 14.0), Vector3(5.6, 0.03, 5.2), mat_salt)
	p1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p2 := _add_box_mesh(g, "SaltPuddle_TankE4", Vector3(20.0, -0.18, 14.0), Vector3(5.4, 0.03, 3.6), mat_salt)
	p2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 地面散落厚浇铸碎玻璃片（零阴影）
	for i: int in range(5):
		var gx: float = 14.6 + float(i) * 0.55
		var gz: float = 12.8 + float(i % 3) * 1.05
		var sh := _add_box_mesh(g, "FloorGlassShard_%d" % i, Vector3(gx, 0.04, gz), Vector3(0.45, 0.05, 0.32), mat_glass)
		sh.rotation.y = float(i) * 0.85
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 7. 铸铁承压窗框铆钉螺栓 MultiMeshInstance3D 合批
# ==============================================================================
func _build_frame_bolts_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for p: int in range(10):
		var pz: float = float(p) * 4.0
		for row: int in range(4):
			var by: float = 1.2 + float(row) * 1.35
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(7.58, by, pz)))
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(16.42, by, pz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.12, 0.12)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PressureFrameBolts_MM"
	mmi.multimesh = mm
	mmi.material_override = F25Materials.brass_pump_valve()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 8. 展缸后实心混凝土维生墙 OccluderInstance3D（严禁在玻璃或水体上设遮挡！）
# ==============================================================================
func _build_life_support_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "LifeSupportWallOccluders")
	# 西侧完整实心维生后墙（X=0.5）
	_add_occluder_box(g, "Occ_WestLifeSupportWall", Vector3(0.5, 0.0, 18.0), Vector3(0.6, 15.2, 34.8))
	# 东侧实心维生后墙（避开东 4 号缸后方 Z in [12.4..15.6] 破壁泵房通道！）
	_add_occluder_box(g, "Occ_EastLifeSupport_N", Vector3(23.5, 0.0, 6.2), Vector3(0.6, 15.2, 11.8))
	_add_occluder_box(g, "Occ_EastLifeSupport_S", Vector3(23.5, 0.0, 25.8), Vector3(0.6, 15.2, 19.6))
	# E-2(-8m) 机房中央实心混凝土隔墙核
	_add_occluder_box(g, "Occ_FilterCoreDivider", Vector3(12.0, -6.3, 18.0), Vector3(6.2, 2.8, 21.0))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
func _add_wall_z_with_opening(
	parent: Node3D,
	base_name: String,
	z0: float,
	z1: float,
	cx: float,
	thickness: float,
	y0: float,
	y1: float,
	op_z0: float,
	op_z1: float,
	op_y0: float,
	op_y1: float,
	mat: Material
) -> void:
	var h: float = y1 - y0
	var cy: float = (y0 + y1) * 0.5
	var ld: float = op_z0 - z0
	if ld > 0.05:
		_add_box(parent, base_name + "_N", Vector3(cx, cy, z0 + ld * 0.5), Vector3(thickness, h, ld), mat, true, false)
	var rd: float = z1 - op_z1
	if rd > 0.05:
		_add_box(parent, base_name + "_S", Vector3(cx, cy, op_z1 + rd * 0.5), Vector3(thickness, h, rd), mat, true, false)
	var op_d: float = op_z1 - op_z0
	var op_cz: float = (op_z0 + op_z1) * 0.5
	var top_h: float = y1 - op_y1
	if top_h > 0.05:
		_add_box(parent, base_name + "_Top", Vector3(cx, op_y1 + top_h * 0.5, op_cz), Vector3(thickness, top_h, op_d), mat, true, false)
	var bot_h: float = op_y0 - y0
	if bot_h > 0.05:
		_add_box(parent, base_name + "_Bot", Vector3(cx, y0 + bot_h * 0.5, op_cz), Vector3(thickness, bot_h, op_d), mat, true, false)


func _add_invisible_collision(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, is_walkable: bool) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	if is_walkable:
		sb.add_to_group(&"walkable")
	parent.add_child(sb)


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
	cm.radial_segments = 16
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
