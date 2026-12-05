@tool
class_name F26GrandPoolAndTileColonnadeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F26 · 维多利亚公共浴场巨池（S05-07，Level 37，28×16×40m）
## SA-02：0.8m 承重釉面砖外墙、1.0m 方柱砖拱列、桶形磨砂天窗、1.0m 防水混凝土巨池槽
##       （全周 12° 缓坡/浅水台阶、水下分水拱门 >=2.15m、池心岛、南北同步停摆大挂钟）与 E-1 瓷砖暗渠锅炉廊。
## 统一坐标系：
##   - X in [0..28m]（西更衣回廊 0..6、中央 16m 巨池主厅 6..22 [池槽 8..20]、东更衣回廊 22..28）
##   - Y in [-4..+12m]（E-1=-4 瓷砖暗渠与锅炉廊、E0=0 池岸与更衣回廊、E1=+4 二层拱券观景廊、
##                      E2=+8 屋架下弦与错位连拱廊、E3=+12 桶形磨砂天窗顶）
##   - Z in [0..40m]（10×4m 砖拱柱距）
## 约束：全部材质使用 F26Materials，零占位；OccluderInstance3D 仅锚定外围承重砖墙与粗方柱核；
##       水面、磨砂天窗玻璃、细拉杆、球灯严格 SHADOW_CASTING_SETTING_OFF 且零遮挡。

const F26Materials := preload("res://levels/liminal_64/batch_04/f26/F26Materials.gd")

const FOOTPRINT_X: float = 28.0
const FOOTPRINT_Z: float = 40.0
const BASE_Y: float = -4.0
const TOP_Y: float = 12.0
const POOL_RAMP_RAD: float = 0.20943951 # 12.0 deg

@export_enum("A_Canonical", "B_DrainedFloorW0", "C_BacksuckedMistDrop") var variant_mode: int = 0:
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
	root.name = "F26GrandPoolRoot"
	_mark_generated(root)
	add_child(root)

	_build_exterior_glazed_walls_and_clocks(root)
	_build_square_pier_colonnade_and_galleries(root)
	_build_barrel_frosted_skylight_roof(root)
	_build_grand_pool_basin_and_island(root)
	_build_em1_culvert_and_boiler_corridor(root)
	_build_pool_water_and_float_valve(root)
	_build_balusters_multimesh(root)
	_build_wall_and_pier_occluders(root)


# ==============================================================================
# 1. 0.8m 承重釉面砖外墙（底层全封闭盲墙）与南北端墙同步停摆防水大挂钟（公理 08）
# ==============================================================================
func _build_exterior_glazed_walls_and_clocks(parent: Node3D) -> void:
	var g := _make_group(parent, "ExteriorGlazedWallsAndClocks")
	var mat_tile := F26Materials.cream_glazed_tile()
	var mat_marble := F26Materials.carrara_marble_coping()
	var mat_bronze := F26Materials.dark_bronze_railing()
	var mat_brass := F26Materials.brass_valve_and_depth_plate()
	var mat_blue := F26Materials.mosaic_waterline_blue()

	# 东西 0.8m 厚全封闭釉面瓷砖盲墙（X=0.4 与 X=27.6，Y in [-4..8.4]）
	_add_box(g, "OuterWall_West_0p8m", Vector3(0.4, 2.2, 20.0), Vector3(0.8, 12.4, 40.0), mat_tile, true, false)
	_add_box(g, "OuterWall_East_0p8m", Vector3(27.6, 2.2, 20.0), Vector3(0.8, 12.4, 40.0), mat_tile, true, false)
	# 东西外墙中腰深蓝马赛克装饰线
	_add_box(g, "WallMosaic_W", Vector3(0.83, 1.4, 20.0), Vector3(0.06, 0.36, 38.4), mat_blue, false, false)
	_add_box(g, "WallMosaic_E", Vector3(27.17, 1.4, 20.0), Vector3(0.06, 0.36, 38.4), mat_blue, false, false)

	# 南北 0.8m 厚山墙（Z=0.4 与 Z=39.6），留出 E0 中央入口（X in [10..18], Y in [0..4.2]）与 E-1 暗渠口
	for end_idx: int in range(2):
		var ez: float = 0.4 if end_idx == 0 else 39.6
		var etag: String = "N" if end_idx == 0 else "S"
		var inward: float = 1.0 if end_idx == 0 else -1.0

		_add_box(g, "EndWall_%s_W" % etag, Vector3(5.0, 2.2, ez), Vector3(10.0, 12.4, 0.8), mat_tile, true, false)
		_add_box(g, "EndWall_%s_E" % etag, Vector3(23.0, 2.2, ez), Vector3(10.0, 12.4, 0.8), mat_tile, true, false)
		# 中央拱顶高墙段（Y in [4.2..11.6]，承载防水釉面大挂钟）
		_add_box(g, "EndWall_%s_Upper" % etag, Vector3(14.0, 7.9, ez), Vector3(8.0, 7.4, 0.8), mat_tile, true, false)
		# 地下隔梁（Y in [-0.8..0.0]）
		_add_box(g, "EndWall_%s_SubHeader" % etag, Vector3(14.0, -0.4, ez), Vector3(8.0, 0.8, 0.8), mat_tile, true, false)

		# 同步停摆的防水釉面大挂钟（公理 08：南北两钟完全同指 11:55）
		var clock_z: float = ez + inward * 0.46
		var cg := _make_group(g, "StalledWallClock_%s" % etag)
		cg.position = Vector3(14.0, 6.4, clock_z)
		_add_cylinder(cg, "Bezel", Vector3.ZERO, 1.52, 0.18, mat_bronze, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cylinder(cg, "GlazedDial", Vector3(0.0, 0.0, inward * 0.04), 1.38, 0.14, mat_marble, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cylinder(cg, "CenterHub", Vector3(0.0, 0.0, inward * 0.14), 0.14, 0.10, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
		# 时针（近 12 点）与分针（指 11 点 / 55 分），两钟朝向与停摆刻度完全同步
		var h_hand := _add_box_mesh(cg, "HourHand", Vector3(-0.04, 0.36, inward * 0.14), Vector3(0.10, 0.78, 0.05), mat_bronze)
		h_hand.rotation.z = 0.08 * inward
		var m_hand := _add_box_mesh(cg, "MinuteHand", Vector3(-0.28 * inward, 0.48, inward * 0.16), Vector3(0.07, 1.12, 0.05), mat_bronze)
		m_hand.rotation.z = 0.52 * inward


# ==============================================================================
# 2. 1.0m 方柱砖拱列（10×4m 柱距）、E0 更衣回廊、E1 观景廊与 E2 错位连拱廊
# ==============================================================================
func _build_square_pier_colonnade_and_galleries(parent: Node3D) -> void:
	var g := _make_group(parent, "SquarePierColonnadeAndGalleries")
	var mat_tile := F26Materials.cream_glazed_tile()
	var mat_slate := F26Materials.slate_poolside_tile()
	var mat_marble := F26Materials.carrara_marble_coping()
	var mat_bronze := F26Materials.dark_bronze_railing()
	var mat_blue := F26Materials.mosaic_waterline_blue()
	var mat_globe := F26Materials.cloister_gas_globe_glow()

	# E0 (0.0m) 东西更衣回廊与南北池岸防滑地坪（全部入 walkable 组）
	_add_box(g, "DeckE0_WestCloister", Vector3(4.0, -0.35, 20.0), Vector3(8.0, 0.7, 40.0), mat_slate, true, true)
	_add_box(g, "DeckE0_EastCloister", Vector3(24.0, -0.35, 20.0), Vector3(8.0, 0.7, 40.0), mat_slate, true, true)
	_add_box(g, "DeckE0_NorthEnd", Vector3(14.0, -0.35, 3.0), Vector3(12.0, 0.7, 6.0), mat_slate, true, true)
	_add_box(g, "DeckE0_SouthEnd", Vector3(14.0, -0.35, 37.0), Vector3(12.0, 0.7, 6.0), mat_slate, true, true)

	# E1 (+4.0m) 二层拱券观景廊（东西 X in [0.8..6.0] 与 [22.0..27.2]，南北端连廊 Z in [0.8..4.5] 与 [35.5..39.2]）
	_add_box(g, "GalleryE1_West", Vector3(3.4, 3.75, 20.0), Vector3(5.2, 0.5, 38.4), mat_slate, true, true)
	_add_box(g, "GalleryE1_East", Vector3(24.6, 3.75, 20.0), Vector3(5.2, 0.5, 38.4), mat_slate, true, true)
	_add_box(g, "GalleryE1_North", Vector3(14.0, 3.75, 2.6), Vector3(16.0, 0.5, 3.6), mat_slate, true, true)
	_add_box(g, "GalleryE1_South", Vector3(14.0, 3.75, 37.4), Vector3(16.0, 0.5, 3.6), mat_slate, true, true)
	# E1 观景廊大理石挑边与暗古铜扶手顶杆
	_add_box(g, "GalleryE1_RailTop_W", Vector3(5.85, 4.95, 20.0), Vector3(0.10, 0.08, 36.0), mat_bronze, true, false)
	_add_box(g, "GalleryE1_RailTop_E", Vector3(22.15, 4.95, 20.0), Vector3(0.10, 0.08, 36.0), mat_bronze, true, false)

	# 1.0m 方柱砖拱列（X=6.0 与 X=22.0，Z=0, 4, ..., 40 共 11 柱 10 跨）
	for side_idx: int in range(2):
		var px: float = 6.0 if side_idx == 0 else 22.0
		var stag: String = "W" if side_idx == 0 else "E"
		var inward: float = 1.0 if side_idx == 0 else -1.0

		for i: int in range(11):
			var pz: float = float(i) * 4.0
			# 1.0×1.0m 釉面方柱（Y in [0..8.4]）
			_add_box(g, "SquarePier_%s_%02d" % [stag, i], Vector3(px, 4.2, pz), Vector3(1.0, 8.4, 1.0), mat_tile, true, false)
			# 柱脚深蓝马赛克踢脚环 + E1 柱头大理石线脚
			_add_box(g, "PierBase_%s_%02d" % [stag, i], Vector3(px, 0.25, pz), Vector3(1.08, 0.50, 1.08), mat_blue, false, false)
			_add_box(g, "PierCap_%s_%02d" % [stag, i], Vector3(px, 3.95, pz), Vector3(1.14, 0.24, 1.14), mat_marble, false, false)

			# 每跨拱券（E0->E1 下层券 + E1->E2 错位连拱券，严禁遮挡器）
			if i < 10:
				var zm: float = pz + 2.0
				_add_box(g, "ArchSpandrelLow_%s_%02d" % [stag, i], Vector3(px, 3.45, zm), Vector3(0.86, 0.90, 3.0), mat_tile, true, false)
				_add_box(g, "ArchSpandrelHigh_%s_%02d" % [stag, i], Vector3(px, 7.65, zm), Vector3(0.86, 1.10, 3.0), mat_tile, true, false)
				# 拱券悬吊 2550K 煤气球灯（零阴影）
				if i % 2 == 0:
					var globe := _add_box_mesh(g, "GasGlobe_%s_%02d" % [stag, i], Vector3(px + inward * 0.65, 3.15, zm), Vector3(0.32, 0.36, 0.32), mat_globe)
					globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# E2 (+8.0m) 错位连拱检修廊与副跨实心屋面
		var side_cx: float = 3.0 if side_idx == 0 else 25.0
		_add_box(g, "SideRoof_%s_E2" % stag, Vector3(side_cx, 8.4, 20.0), Vector3(6.2, 0.5, 40.0), mat_tile, true, true)


# ==============================================================================
# 3. 桶形钢木桁架磨砂天窗（E2..E3, Y=8..12m，中跨通长 WWR≈34%，玻璃零阴影）
# ==============================================================================
func _build_barrel_frosted_skylight_roof(parent: Node3D) -> void:
	var g := _make_group(parent, "BarrelFrostedSkylightRoof")
	var mat_teak := F26Materials.teak_retractable_bridge()
	var mat_bronze := F26Materials.dark_bronze_railing()
	var mat_glass := F26Materials.frosted_skylight_glass()

	# 11 榀桶形拱屋架（跨 X in [6..22]，中心 X=14.0, R=8.0m, 拱顶 Y=12.0m）
	var arch_segs: int = 8
	for s: int in range(arch_segs):
		var a0: float = 0.25 + (PI - 0.50) * float(s) / float(arch_segs)
		var a1: float = 0.25 + (PI - 0.50) * float(s + 1) / float(arch_segs)
		var am: float = (a0 + a1) * 0.5
		var vx: float = 14.0 - cos(am) * 8.0
		var vy: float = 8.0 + sin(am) * 4.0
		var seg_w: float = 2.45
		var rot_z: float = atan2(sin(a1) - sin(a0), -(cos(a1) - cos(a0)))

		# 通长磨砂玻璃天窗带（严格零阴影、无遮挡器）
		var pane_n := Node3D.new()
		pane_n.name = "BarrelSkylightPane_%d" % s
		pane_n.position = Vector3(vx, vy, 20.0)
		pane_n.rotation = Vector3(0.0, 0.0, rot_z)
		g.add_child(pane_n)
		var gm := _add_box_mesh(pane_n, "FrostedGlass", Vector3.ZERO, Vector3(seg_w, 0.10, 38.8), mat_glass)
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 每 4m 一榀木拱肋
		for b: int in range(11):
			var bz: float = float(b) * 4.0
			var rib_n := Node3D.new()
			rib_n.name = "BarrelRib_%d_%02d" % [s, b]
			rib_n.position = Vector3(vx, vy - 0.16, bz)
			rib_n.rotation = Vector3(0.0, 0.0, rot_z)
			g.add_child(rib_n)
			_add_box(rib_n, "TimberArch", Vector3.ZERO, Vector3(seg_w, 0.24, 0.24), mat_teak, false, false)

	# 屋架下弦细钢拉杆（Y=8.2m，严格零阴影）
	for b: int in range(11):
		var bz: float = float(b) * 4.0
		var tie := _add_box_mesh(g, "TrussTieRod_%02d" % b, Vector3(14.0, 8.2, bz), Vector3(15.6, 0.10, 0.10), mat_bronze)
		tie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 4. 1.0m 厚防水混凝土巨池槽（X in [8..20], Z in [6..34], Y in [-4..0]）
#    + 全周 12° 缓坡与浅水台阶 + 水下分水拱门 (>=2.15m) + 池心岛石墩
# ==============================================================================
func _build_grand_pool_basin_and_island(parent: Node3D) -> void:
	var g := _make_group(parent, "GrandPoolBasinAndIsland")
	var mat_tile := F26Materials.cream_glazed_tile()
	var mat_slate := F26Materials.slate_poolside_tile()
	var mat_marble := F26Materials.carrara_marble_coping()
	var mat_blue := F26Materials.mosaic_waterline_blue()
	var mat_brass := F26Materials.brass_valve_and_depth_plate()

	# 池槽底板（Y=-3.6m，厚 0.8m 防水混凝土，可走）
	_add_box(g, "PoolBasinFloor", Vector3(14.0, -4.0, 20.0), Vector3(12.0, 0.8, 28.0), mat_slate, true, true)

	# 1.0m 厚防水混凝土四壁（X=7.5/20.5, Z=5.5/34.5, Y in [-4..0]）
	_add_box(g, "PoolWall_W_1m", Vector3(7.5, -2.0, 20.0), Vector3(1.0, 4.0, 28.0), mat_tile, true, false)
	_add_box(g, "PoolWall_E_1m", Vector3(20.5, -2.0, 20.0), Vector3(1.0, 4.0, 28.0), mat_tile, true, false)
	_add_box(g, "PoolWall_N_1m", Vector3(14.0, -2.0, 5.5), Vector3(14.0, 4.0, 1.0), mat_tile, true, false)
	_add_box(g, "PoolWall_S_1m", Vector3(14.0, -2.0, 34.5), Vector3(14.0, 4.0, 1.0), mat_tile, true, false)

	# 白瓷壁深蓝马赛克水位线镶带（Y=-0.45m）+ 卡拉拉大理石池沿（E0=0m）
	_add_box(g, "MosaicBand_W", Vector3(8.02, -0.45, 20.0), Vector3(0.05, 0.30, 28.0), mat_blue, false, false)
	_add_box(g, "MosaicBand_E", Vector3(19.98, -0.45, 20.0), Vector3(0.05, 0.30, 28.0), mat_blue, false, false)
	_add_box(g, "MosaicBand_N", Vector3(14.0, -0.45, 6.02), Vector3(12.0, 0.30, 0.05), mat_blue, false, false)
	_add_box(g, "MosaicBand_S", Vector3(14.0, -0.45, 33.98), Vector3(12.0, 0.30, 0.05), mat_blue, false, false)

	_add_box(g, "PoolCoping_W", Vector3(7.82, 0.04, 20.0), Vector3(0.42, 0.10, 28.8), mat_marble, false, false)
	_add_box(g, "PoolCoping_E", Vector3(20.18, 0.04, 20.0), Vector3(0.42, 0.10, 28.8), mat_marble, false, false)
	_add_box(g, "PoolCoping_N", Vector3(14.0, 0.04, 5.82), Vector3(12.8, 0.10, 0.42), mat_marble, false, false)
	_add_box(g, "PoolCoping_S", Vector3(14.0, 0.04, 34.18), Vector3(12.8, 0.10, 0.42), mat_marble, false, false)

	# --- 四边全周 12° 渐进缓坡与宽幅浅水台阶防软锁 ---
	# 北端与南端 12° 宽幅渐进缓坡（宽 4.4m，从 y=-1.6m 爬升至 E0=0.0m，水平长 7.5m）
	var ramp_n := Node3D.new()
	ramp_n.name = "PoolGradualRamp_N_12deg"
	ramp_n.position = Vector3(14.0, -0.80, 9.75)
	ramp_n.rotation = Vector3(POOL_RAMP_RAD, 0.0, 0.0)
	g.add_child(ramp_n)
	_add_box(ramp_n, "Slope", Vector3(0.0, -0.25, 0.0), Vector3(4.4, 0.50, 7.65), mat_marble, true, true)

	var ramp_s := Node3D.new()
	ramp_s.name = "PoolGradualRamp_S_12deg"
	ramp_s.position = Vector3(14.0, -0.80, 30.25)
	ramp_s.rotation = Vector3(-POOL_RAMP_RAD, 0.0, 0.0)
	g.add_child(ramp_s)
	_add_box(ramp_s, "Slope", Vector3(0.0, -0.25, 0.0), Vector3(4.4, 0.50, 7.65), mat_marble, true, true)

	# 东西两侧宽幅浅水台阶（3 级阶梯，每级宽 0.8m、落差 0.55m，全可走防软锁）
	for st: int in range(3):
		var sy: float = -0.55 * float(st + 1)
		var offset_x: float = 0.4 + float(st) * 0.75
		_add_box(g, "PoolStep_W_%d" % st, Vector3(8.0 + offset_x, sy - 0.25, 20.0), Vector3(0.80, 0.50, 22.0), mat_marble, true, true)
		_add_box(g, "PoolStep_E_%d" % st, Vector3(20.0 - offset_x, sy - 0.25, 20.0), Vector3(0.80, 0.50, 22.0), mat_marble, true, true)

	# --- 水下分水拱门（Z=14.0 与 Z=26.0，中央门洞宽 5.2m，净高 2.4m >= 2.15m！） ---
	for az: float in [14.0, 26.0]:
		_add_box(g, "UnderwaterArchPierW_%.0f" % az, Vector3(9.7, -2.1, az), Vector3(3.4, 3.0, 0.8), mat_tile, true, false)
		_add_box(g, "UnderwaterArchPierE_%.0f" % az, Vector3(18.3, -2.1, az), Vector3(3.4, 3.0, 0.8), mat_tile, true, false)
		# 顶部过梁底面在 y = -1.2m，距池底 y = -3.6m 净高 2.40m >= 2.15m
		_add_box(g, "UnderwaterArchLintel_%.0f" % az, Vector3(14.0, -0.90, az), Vector3(5.2, 0.60, 0.8), mat_tile, true, false)

	# --- 池心岛石墩 (14.0, 0.0, 20.0) ---
	_add_box(g, "CenterIslandPier", Vector3(14.0, -1.8, 20.0), Vector3(3.6, 3.6, 3.6), mat_tile, true, true)
	_add_box(g, "CenterIslandCoping", Vector3(14.0, 0.05, 20.0), Vector3(3.8, 0.10, 3.8), mat_marble, false, false)
	_add_box(g, "IslandDepthPlate", Vector3(14.0, -0.35, 18.18), Vector3(0.95, 0.36, 0.06), mat_brass, false, false)


# ==============================================================================
# 5. E-1(-4m) 瓷砖暗渠浅水涉水道与锅炉蒸汽管廊
# ==============================================================================
func _build_em1_culvert_and_boiler_corridor(parent: Node3D) -> void:
	var g := _make_group(parent, "Em1CulvertAndBoilerCorridor")
	var mat_slate := F26Materials.slate_poolside_tile()
	var mat_bronze := F26Materials.dark_bronze_railing()
	var mat_brass := F26Materials.brass_valve_and_depth_plate()
	var mat_water := F26Materials.pool_aqua_water()

	# 环绕池槽外侧的 E-1(-4.0m) 瓷砖暗渠涉水道底板（东西 X in [0.8..7.0] 与 [21.0..27.2]，南北 Z in [0.8..5.0] 与 [35.0..39.2]）
	_add_box(g, "CulvertFloor_W", Vector3(3.9, -4.35, 20.0), Vector3(6.2, 0.7, 38.4), mat_slate, true, true)
	_add_box(g, "CulvertFloor_E", Vector3(24.1, -4.35, 20.0), Vector3(6.2, 0.7, 38.4), mat_slate, true, true)
	_add_box(g, "CulvertFloor_N", Vector3(14.0, -4.35, 2.9), Vector3(14.0, 0.7, 4.2), mat_slate, true, true)
	_add_box(g, "CulvertFloor_S", Vector3(14.0, -4.35, 37.1), Vector3(14.0, 0.7, 4.2), mat_slate, true, true)

	# 锅炉蒸汽主管道与黄铜进水阀（沿东西暗渠外墙 X=1.35 与 X=26.65，Y=-1.6m）
	for px: float in [1.35, 26.65]:
		_add_cylinder(g, "BoilerSteamPipe_%.1f" % px, Vector3(px, -1.6, 20.0), 0.24, 36.0, mat_bronze, Vector3(PI * 0.5, 0.0, 0.0))
		for vz: float in [10.0, 20.0, 30.0]:
			_add_cylinder(g, "BoilerBrassValve_%.0f_%.0f" % [px, vz], Vector3(px + (0.32 if px < 14.0 else -0.32), -1.6, vz), 0.22, 0.10, mat_brass, Vector3(0.0, 0.0, PI * 0.5))

	# 暗渠浅水涉水面（变体 B 排干，A/C 留 0.28m 浅水，严格零阴影）
	if variant_mode != 1:
		var cw_w := _add_box_mesh(g, "CulvertWater_W", Vector3(3.9, -3.72, 20.0), Vector3(5.8, 0.05, 37.6), mat_water)
		cw_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cw_e := _add_box_mesh(g, "CulvertWater_E", Vector3(24.1, -3.72, 20.0), Vector3(5.8, 0.05, 37.6), mat_water)
		cw_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 巨池三态水位 + 池底陶瓷浮球阀与排污暗门（变体 C 碎裂浮球阀）
# ==============================================================================
func _build_pool_water_and_float_valve(parent: Node3D) -> void:
	var g := _make_group(parent, "PoolWaterAndFloatValve")
	var mat_water := F26Materials.pool_aqua_water()
	var mat_marble := F26Materials.carrara_marble_coping()
	var mat_bronze := F26Materials.dark_bronze_railing()
	var mat_brass := F26Materials.brass_valve_and_depth_plate()

	# 巨池水面（严格零阴影、无遮挡器）
	if variant_mode == 0:
		var w0 := _add_box_mesh(g, "GrandPoolWater_Full", Vector3(14.0, -0.35, 20.0), Vector3(11.9, 0.08, 27.9), mat_water)
		w0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif variant_mode == 2:
		# C_BacksuckedMistDrop：倒吸半落水位 y=-1.85m
		var w2 := _add_box_mesh(g, "GrandPoolWater_HalfDrop", Vector3(14.0, -1.85, 20.0), Vector3(11.9, 0.08, 27.9), mat_water)
		w2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 池底排污暗门与陶瓷浮球阀（位于池心岛南侧 (14.0, -3.55, 23.6)）
	_add_box(g, "DrainHatchFrame", Vector3(14.0, -3.56, 23.6), Vector3(1.8, 0.12, 1.8), mat_bronze, true, false)
	if variant_mode != 2:
		# 完好白瓷浮球阀 + 黄铜连杆
		_add_cylinder(g, "FloatValveArm", Vector3(14.0, -3.15, 23.6), 0.06, 0.85, mat_brass, Vector3(0.0, 0.0, 0.35))
		_add_cylinder(g, "CeramicFloatBall", Vector3(14.25, -2.75, 23.6), 0.36, 0.58, mat_marble, Vector3.ZERO)
	else:
		# 变体 C：碎裂的陶瓷浮球阀残片与掀开的排污暗门
		_add_box(g, "BrokenHatchLid", Vector3(15.1, -3.2, 23.6), Vector3(0.14, 1.4, 1.5), mat_bronze, false, false)
		for k: int in range(4):
			var ang: float = float(k) * 1.45
			var shard := _add_box_mesh(g, "ShatteredCeramic_%d" % k, Vector3(14.0 + cos(ang) * 0.65, -3.50, 23.6 + sin(ang) * 0.65), Vector3(0.32, 0.16, 0.24), mat_marble)
			shard.rotation = Vector3(0.25, ang, -0.18)


# ==============================================================================
# 7. 二层观景廊暗古铜栏杆立柱 MultiMeshInstance3D 合批
# ==============================================================================
func _build_balusters_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for iz: int in range(36):
		var bz: float = 2.0 + float(iz) * 1.0
		if fmod(bz, 4.0) < 0.6 or fmod(bz, 4.0) > 3.4:
			continue
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(5.85, 4.48, bz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(22.15, 4.48, bz)))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.92, 0.07)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GalleryBalusters_MM"
	mmi.multimesh = mm
	mmi.material_override = F26Materials.dark_bronze_railing()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 8. 外围承重砖墙与粗方柱核 OccluderInstance3D（水面/拱券严禁遮挡！）
# ==============================================================================
func _build_wall_and_pier_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "WallAndPierOccluders")
	# 东西承重盲墙
	_add_occluder_box(g, "Occ_OuterWall_W", Vector3(0.4, 2.2, 20.0), Vector3(0.5, 11.6, 38.8))
	_add_occluder_box(g, "Occ_OuterWall_E", Vector3(27.6, 2.2, 20.0), Vector3(0.5, 11.6, 38.8))
	# 南北端墙两侧实心段（避开中央 E0/E-1 入口）
	_add_occluder_box(g, "Occ_EndWall_NW", Vector3(5.0, 2.2, 0.4), Vector3(9.2, 11.6, 0.5))
	_add_occluder_box(g, "Occ_EndWall_NE", Vector3(23.0, 2.2, 0.4), Vector3(9.2, 11.6, 0.5))
	_add_occluder_box(g, "Occ_EndWall_SW", Vector3(5.0, 2.2, 39.6), Vector3(9.2, 11.6, 0.5))
	_add_occluder_box(g, "Occ_EndWall_SE", Vector3(23.0, 2.2, 39.6), Vector3(9.2, 11.6, 0.5))
	# 代表性粗方柱内核（间隔锚定 4 对主方柱）
	for pz: float in [8.0, 16.0, 24.0, 32.0]:
		_add_occluder_box(g, "Occ_PierW_%.0f" % pz, Vector3(6.0, 4.2, pz), Vector3(0.7, 7.6, 0.7))
		_add_occluder_box(g, "Occ_PierE_%.0f" % pz, Vector3(22.0, 4.2, pz), Vector3(0.7, 7.6, 0.7))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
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
