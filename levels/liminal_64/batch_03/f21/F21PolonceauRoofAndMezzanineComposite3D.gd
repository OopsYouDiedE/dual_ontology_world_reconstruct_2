@tool
class_name F21PolonceauRoofAndMezzanineComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F21 · 重型铸造厂与三轴桥式行车厅 (S06-05) — SA-03 波朗索钢屋架、气楼天窗、东西钢夹层与 E2 牛腿检修廊
## 统一坐标系：X in [0..24m], Y in [-4..+16m], Z in [0..48m]
## 主厅中央跨 X in [6.0..18.0] 净空完整留给 SA-04 三轴桥式行车与地面铸造坑/淬火池。
## OccluderInstance3D 仅锚定于 E1(+4m) 东副跨配电控制室实体砖砌隔墙。

const F21Materials = preload("res://levels/liminal_64/batch_03/f21/F21Materials.gd")

@export_enum("A_Canonical", "B_QuenchDropX3", "C_BlueFlameBlastJam")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_steel: StandardMaterial3D
var _mat_brick: StandardMaterial3D
var _mat_sand: StandardMaterial3D
var _mat_curb: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_molten: StandardMaterial3D
var _mat_cab_glass: StandardMaterial3D
var _mat_skylight_glass: StandardMaterial3D
var _mat_quartz: StandardMaterial3D
var _mat_blue_flame: StandardMaterial3D
var _mat_quench_water: StandardMaterial3D


func plan_kind() -> String:
	return "f21_polonceau_roof_and_mezzanine"


func shape_key() -> Array:
	return ["f21_polonceau_roof_mezzanine", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.4, 0.4),
		Vector2(23.6, 0.4),
		Vector2(23.6, 47.6),
		Vector2(0.4, 47.6),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F21PolonceauRoofAndMezzanine"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_polonceau_roof_and_clerestory(root)
	_build_e1_side_mezzanines_and_control_room(root)
	_build_e2_corbel_crane_galleries(root)
	_build_variant_overlays(root)


func _init_materials() -> void:
	_mat_steel = F21Materials.soot_steel_truss()
	_mat_brick = F21Materials.sooty_fire_brick()
	_mat_sand = F21Materials.molding_sand_floor()
	_mat_curb = F21Materials.pale_pit_curb_and_rail()
	_mat_brass = F21Materials.brass_lever_and_tonnage_plate()
	_mat_molten = F21Materials.molten_ladle_glow()
	_mat_cab_glass = F21Materials.cab_glass_pane()
	_mat_skylight_glass = F21Materials.graphite_smeared_glass()
	_mat_quartz = F21Materials.quartz_sand_wayfinding()
	_mat_blue_flame = F21Materials.blue_flame_hazard_glow()
	_mat_quench_water = F21Materials.quench_pool_water()


# ==============================================================================
# 1. 波朗索 (Polonceau) 钢屋架、气楼天窗与 E3(+12m) 天窗检修猫道
# ==============================================================================
func _build_polonceau_roof_and_clerestory(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "PolonceauRoofAndClerestory"
	parent.add_child(g)

	var truss_zs: Array[float] = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0]
	var is_blast_jam: bool = (variant_mode == 2)

	for tz: float in truss_zs:
		# 主跨钢屋架支座柱顶段 (Y = 8.0 .. 12.2, X = 4.9 与 X = 19.1)
		_add_box(g, "UpperNaveColW_%.0f" % tz, Vector3(4.9, 10.1, tz), Vector3(0.42, 4.2, 0.42), _mat_steel, true, false)
		_add_box(g, "UpperNaveColE_%.0f" % tz, Vector3(19.1, 10.1, tz), Vector3(0.42, 4.2, 0.42), _mat_steel, true, false)

		# 副跨单坡钢屋架斜梁 (X=0.8..4.9 与 X=19.1..23.2)
		_add_strut(g, "AisleRafterW_%.0f" % tz, Vector3(0.8, 9.6, tz), Vector3(4.9, 12.0, tz), 0.22, _mat_steel)
		_add_strut(g, "AisleTieW_%.0f" % tz, Vector3(0.8, 9.6, tz), Vector3(4.9, 9.6, tz), 0.14, _mat_steel)
		_add_strut(g, "AisleRafterE_%.0f" % tz, Vector3(23.2, 9.6, tz), Vector3(19.1, 12.0, tz), 0.22, _mat_steel)
		_add_strut(g, "AisleTieE_%.0f" % tz, Vector3(23.2, 9.6, tz), Vector3(19.1, 9.6, tz), 0.14, _mat_steel)

		# 主跨经典波朗索 (Polonceau / Fink) 三角钢屋架：
		# 上弦双坡主梁：(4.9, 12.0) -> (12.0, 14.85) <- (19.1, 12.0)
		var p_left := Vector3(4.9, 12.0, tz)
		var p_right := Vector3(19.1, 12.0, tz)
		var p_ridge := Vector3(12.0, 14.85, tz)
		var p_mid_l := p_left.lerp(p_ridge, 0.5)   # (8.45, 13.425, tz)
		var p_mid_r := p_right.lerp(p_ridge, 0.5)  # (15.55, 13.425, tz)
		var p_tie_l := Vector3(9.15, 12.28, tz)
		var p_tie_r := Vector3(14.85, 12.28, tz)

		# 上弦主梁
		_add_strut(g, "MainRafterL_%.0f" % tz, p_left, p_ridge, 0.24, _mat_steel)
		_add_strut(g, "MainRafterR_%.0f" % tz, p_right, p_ridge, 0.24, _mat_steel)
		# 起拱下弦拉杆 (Polonceau 标志性三段起拱拉杆)
		_add_strut(g, "LowerTieL_%.0f" % tz, p_left, p_tie_l, 0.13, _mat_steel)
		_add_strut(g, "LowerTieC_%.0f" % tz, p_tie_l, p_tie_r, 0.14, _mat_steel)
		_add_strut(g, "LowerTieR_%.0f" % tz, p_tie_r, p_right, 0.13, _mat_steel)
		# 波朗索斜向受压短撑 + 中央受拉腹杆
		_add_strut(g, "PolonceauStrutL_%.0f" % tz, p_mid_l, p_tie_l, 0.14, _mat_steel)
		_add_strut(g, "PolonceauStrutR_%.0f" % tz, p_mid_r, p_tie_r, 0.14, _mat_steel)
		_add_strut(g, "WebTieL_%.0f" % tz, p_tie_l, p_ridge, 0.10, _mat_steel)
		_add_strut(g, "WebTieR_%.0f" % tz, p_tie_r, p_ridge, 0.10, _mat_steel)
		# 水平检修猫道吊杆 (将 E3 猫道稳固吊挂在屋架下弦)
		_add_strut(g, "CatwalkHangerL_%.0f" % tz, Vector3(11.3, 12.28, tz), Vector3(11.3, 12.0, tz), 0.08, _mat_steel)
		_add_strut(g, "CatwalkHangerR_%.0f" % tz, Vector3(12.7, 12.28, tz), Vector3(12.7, 12.0, tz), 0.08, _mat_steel)

		# 气楼天窗竖框 (X = 9.5 与 X = 14.5, Y = 13.8 .. 15.65)
		var dmg_tilt: float = 0.0
		if is_blast_jam and tz >= 16.0 and tz <= 32.0:
			dmg_tilt = 0.18 if int(tz) % 8 == 0 else -0.14

		var cl_l_top := Vector3(9.5 + dmg_tilt, 15.65 - absf(dmg_tilt) * 0.4, tz)
		var cl_r_top := Vector3(14.5 - dmg_tilt, 15.65 - absf(dmg_tilt) * 0.4, tz)
		var cl_peak := Vector3(12.0, 16.0, tz)
		_add_strut(g, "ClerestoryPostL_%.0f" % tz, Vector3(9.5, 13.85, tz), cl_l_top, 0.16, _mat_steel)
		_add_strut(g, "ClerestoryPostR_%.0f" % tz, Vector3(14.5, 13.85, tz), cl_r_top, 0.16, _mat_steel)
		_add_strut(g, "ClerestoryCapL_%.0f" % tz, cl_l_top, cl_peak, 0.16, _mat_steel)
		_add_strut(g, "ClerestoryCapR_%.0f" % tz, cl_r_top, cl_peak, 0.16, _mat_steel)

	# 纵向钢屋面檩条与气楼天窗通长玻璃窗扇 (Z in [2.0..46.0])
	var purlin_pts: Array[Vector2] = [
		Vector2(6.4, 12.60), Vector2(8.0, 13.24),
		Vector2(16.0, 13.24), Vector2(17.6, 12.60),
		Vector2(9.5, 15.65), Vector2(14.5, 15.65), Vector2(12.0, 16.0),
	]
	for pi: int in range(purlin_pts.size()):
		var pt: Vector2 = purlin_pts[pi]
		_add_box(g, "RoofPurlin_%d" % pi,
			Vector3(pt.x, pt.y, 24.0), Vector3(0.16, 0.18, 44.6), _mat_steel, false, false)

	# 气楼天窗玻璃长带 (煤灰污玻璃，禁阴影；变体 C 中段震裂缺口)
	for side_x: float in [9.5, 14.5]:
		if not is_blast_jam:
			_add_box(g, "ClerestoryGlass_%.1f" % side_x,
				Vector3(side_x, 14.78, 24.0), Vector3(0.06, 1.55, 40.0), _mat_skylight_glass, false, false, false)
		else:
			# 震裂天窗：南北保留，中段 Z=16..32 改为歪斜断裂窗框与残玻
			_add_box(g, "ClerestoryGlassN_%.1f" % side_x,
				Vector3(side_x, 14.78, 10.0), Vector3(0.06, 1.55, 12.0), _mat_skylight_glass, false, false, false)
			_add_box(g, "ClerestoryGlassS_%.1f" % side_x,
				Vector3(side_x, 14.78, 38.0), Vector3(0.06, 1.55, 12.0), _mat_skylight_glass, false, false, false)
			var cracked_zs: Array[float] = [18.0, 22.0, 26.0, 30.0]
			for cz: float in cracked_zs:
				var pane := MeshInstance3D.new()
				pane.name = "ShatteredSkylight_%.1f_%.0f" % [side_x, cz]
				var bm := BoxMesh.new()
				bm.size = Vector3(0.08, 1.35, 3.2)
				pane.mesh = bm
				pane.material_override = _mat_skylight_glass
				pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pane.position = Vector3(side_x + (0.22 if side_x < 12.0 else -0.22), 14.65, cz)
				pane.rotation = Vector3(0.12, 0.08, 0.24 if side_x < 12.0 else -0.24)
				g.add_child(pane)

	# E3(+12m) 屋架下弦天窗检修猫道 (X in [11.3..12.7], Z in [2.0..46.0]) — walkable
	_add_walkable_deck(g, "E3RoofClerestoryCatwalk",
		Vector3(12.0, 12.0, 24.0), Vector3(1.40, 0.20, 44.0), _mat_steel, _mat_curb)
	# E3 检修猫道双侧护栏 (两端 Z=4.0 与 Z=44.0 留出横向连接通道口)
	_add_railing(g, "E3CatwalkRailW", Vector3(11.34, 12.10, 4.7), Vector3(11.34, 12.10, 43.3), 1.1)
	_add_railing(g, "E3CatwalkRailE", Vector3(12.66, 12.10, 4.7), Vector3(12.66, 12.10, 43.3), 1.1)

	# E3 两端横向检修过桥 (Z=4.0 与 Z=44.0，从中央猫道连通至 X=5.3 与 X=18.7，衔接下层爬梯/楼梯)
	for end_z: float in [4.0, 44.0]:
		_add_walkable_deck(g, "E3CrossBridge_%.0f" % end_z,
			Vector3(12.0, 12.0, end_z), Vector3(14.6, 0.20, 1.35), _mat_steel, _mat_curb)
		var outer_z: float = end_z - 0.62 if end_z < 24.0 else end_z + 0.62
		var inner_z: float = end_z + 0.62 if end_z < 24.0 else end_z - 0.62
		_add_railing(g, "E3CrossOuterRail_%.0f" % end_z,
			Vector3(4.75, 12.10, outer_z), Vector3(19.25, 12.10, outer_z), 1.1)
		_add_railing(g, "E3CrossInnerRailW_%.0f" % end_z,
			Vector3(5.85, 12.10, inner_z), Vector3(11.34, 12.10, inner_z), 1.1)
		_add_railing(g, "E3CrossInnerRailE_%.0f" % end_z,
			Vector3(12.66, 12.10, inner_z), Vector3(18.15, 12.10, inner_z), 1.1)

	# 连接 E2(+8m) 至 E3(+12m) 的南北端检修斜梯 (位于 Z=4.8..12.8 紧贴副跨内侧 X=4.95 / X=19.05)
	_build_steel_stair_flight(g, "StairE2ToE3West",
		Vector3(5.20, 8.0, 12.2), Vector3(5.20, 12.0, 4.65), 1.0)
	_build_steel_stair_flight(g, "StairE2ToE3East",
		Vector3(18.80, 8.0, 35.8), Vector3(18.80, 12.0, 43.35), 1.0)


# ==============================================================================
# 2. E1(+4m) 东西副跨柱间钢夹层、冲天炉加料台、配电控制室与砂箱堆垛区
# ==============================================================================
func _build_e1_side_mezzanines_and_control_room(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E1SideMezzaninesAndControlRoom"
	parent.add_child(g)

	# 东西副跨钢夹层立柱 (Z = 4, 8, ..., 44，Y = 0 .. 8.0m)
	var col_zs: Array[float] = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0]
	var col_xs: Array[float] = [0.95, 4.85, 19.15, 23.05]
	for cx: float in col_xs:
		for cz: float in col_zs:
			_add_box(g, "MezzCol_%.1f_%.0f" % [cx, cz],
				Vector3(cx, 4.0, cz), Vector3(0.36, 8.0, 0.36), _mat_steel, true, false)

	# 西副跨钢夹层楼板 (X in [0.8..5.0], Z in [2.0..46.0], Y = 4.0m) — walkable
	_add_walkable_deck(g, "E1WestMezzanineDeck",
		Vector3(2.90, 4.0, 24.0), Vector3(4.20, 0.24, 44.0), _mat_steel, _mat_curb)

	# 东副跨钢夹层楼板 (X in [19.0..23.2], Z in [2.0..46.0], Y = 4.0m) — walkable
	_add_walkable_deck(g, "E1EastMezzanineDeck",
		Vector3(21.10, 4.0, 24.0), Vector3(4.20, 0.24, 44.0), _mat_steel, _mat_curb)

	# 西副跨临主厅内缘护栏 (X = 4.94, 在 Z=22.8..25.2 留出冲天炉加料溜槽作业口)
	_add_railing(g, "E1WestRailN", Vector3(4.94, 4.12, 2.2), Vector3(4.94, 4.12, 22.8), 1.05)
	_add_railing(g, "E1WestRailS", Vector3(4.94, 4.12, 25.2), Vector3(4.94, 4.12, 45.8), 1.05)
	# 东副跨临主厅内缘护栏 (X = 19.06, 避开配电控制室正立面 Z=18..28)
	_add_railing(g, "E1EastRailN", Vector3(19.06, 4.12, 2.2), Vector3(19.06, 4.12, 18.0), 1.05)
	_add_railing(g, "E1EastRailS", Vector3(19.06, 4.12, 28.0), Vector3(19.06, 4.12, 45.8), 1.05)

	# E0(0m) <-> E1(+4m) 东西副跨钢楼梯 (位于北侧 Z=4.8..12.4，平滑 walkable 斜坡碰撞)
	_build_steel_stair_flight(g, "StairE0ToE1West",
		Vector3(2.8, 0.0, 12.6), Vector3(2.8, 4.0, 5.0), 1.2)
	_build_steel_stair_flight(g, "StairE0ToE1East",
		Vector3(21.2, 0.0, 12.6), Vector3(21.2, 4.0, 5.0), 1.2)

	# E1(+4m) <-> E2(+8m) 东西副跨钢楼梯 (位于南侧 Z=35.0..42.8)
	_build_steel_stair_flight(g, "StairE1ToE2West",
		Vector3(4.1, 4.0, 35.0), Vector3(5.2, 8.0, 42.6), 1.1)
	_build_steel_stair_flight(g, "StairE1ToE2East",
		Vector3(19.9, 4.0, 35.0), Vector3(18.8, 8.0, 42.6), 1.1)

	# --------------------------------------------------------------------------
	# 西副跨：冲天炉加料平台 (X in [0.8..5.0], Z in [18.0..30.0])
	# --------------------------------------------------------------------------
	# 耐火砖炉前加料铺面 (略高于钢板 0.04m，带碰撞入 walkable)
	_add_walkable_deck(g, "CupolaChargingBrickPad",
		Vector3(2.90, 4.06, 24.0), Vector3(3.80, 0.14, 11.2), _mat_brick, _mat_curb)

	# 冲天炉炉身竖筒 (从下层贯穿至 E2 以上，坐落于 X=1.85, Z=24.0)
	_add_cylinder(g, "CupolaFurnaceStack", Vector3(1.85, 6.2, 24.0), 1.02, 12.4, _mat_brick, Vector3.ZERO, true)
	for band_y: float in [4.5, 6.0, 7.5, 9.2, 11.0]:
		_add_cylinder(g, "CupolaSteelBand_%.1f" % band_y, Vector3(1.85, band_y, 24.0), 1.08, 0.16, _mat_steel, Vector3.ZERO, false)

	# 炉前加料口铸铁料斗与铁水微光喉口 (面向 +X 平台操作区)
	_add_box(g, "CupolaChargingHopper", Vector3(2.95, 5.15, 24.0), Vector3(0.85, 1.35, 1.50), _mat_steel, true, false)
	_add_box(g, "CupolaFurnaceThroatGlow", Vector3(2.88, 5.15, 24.0), Vector3(0.12, 0.92, 1.12), _mat_molten, false, false, false)

	# 炉前配料磅秤台、黄铜吨位铭牌与焦炭/生铁料斗车
	_add_box(g, "ChargingScalePlatform", Vector3(3.6, 4.18, 20.6), Vector3(1.4, 0.14, 1.8), _mat_steel, true, true)
	_add_box(g, "TonnageBrassPlate", Vector3(3.05, 5.95, 22.8), Vector3(0.08, 0.55, 0.95), _mat_brass, false, false)
	for cart_z: float in [21.2, 26.8]:
		_add_box(g, "CokeSkipCart_%.1f" % cart_z, Vector3(3.7, 4.68, cart_z), Vector3(1.05, 0.85, 1.35), _mat_steel, true, false)
		_add_box(g, "CokeMound_%.1f" % cart_z, Vector3(3.7, 5.14, cart_z), Vector3(0.92, 0.24, 1.20), _mat_sand, false, false)

	# --------------------------------------------------------------------------
	# 东副跨：配电控制室砖砌隔墙 (X in [19.2..23.1], Z in [18.0..28.0], Y in [4.0..7.75])
	# 严格遵循要求：OccluderInstance3D 仅锚定于此配电室实体砖砌隔墙！
	# --------------------------------------------------------------------------
	var wall_h: float = 3.70
	var wall_cy: float = 4.12 + wall_h * 0.5
	# 北砖墙 (Z = 18.0)
	_add_brick_wall_with_occluder(g, "ControlRoomNorthWall",
		Vector3(21.15, wall_cy, 18.0), Vector3(3.90, wall_h, 0.34))
	# 南砖墙 (Z = 28.0)
	_add_brick_wall_with_occluder(g, "ControlRoomSouthWall",
		Vector3(21.15, wall_cy, 28.0), Vector3(3.90, wall_h, 0.34))
	# 东背砖墙 (X = 23.05)
	_add_brick_wall_with_occluder(g, "ControlRoomEastWall",
		Vector3(23.05, wall_cy, 23.0), Vector3(0.34, wall_h, 9.80))

	# 西前墙 (X = 19.30)：分段留出观测玻璃窗 (Z=19.2..22.0, Y=5.2..6.7) 与入口门洞 (Z=24.4..26.0, Y=4.1..6.6)
	_add_brick_wall_with_occluder(g, "ControlRoomWestPierN",
		Vector3(19.30, wall_cy, 18.60), Vector3(0.34, wall_h, 1.20))
	_add_brick_wall_with_occluder(g, "ControlRoomWestWinSill",
		Vector3(19.30, 4.66, 20.60), Vector3(0.34, 1.08, 2.80))
	_add_brick_wall_with_occluder(g, "ControlRoomWestWinHeader",
		Vector3(19.30, 7.26, 20.60), Vector3(0.34, 1.12, 2.80))
	_add_brick_wall_with_occluder(g, "ControlRoomWestPierMid",
		Vector3(19.30, wall_cy, 23.20), Vector3(0.34, wall_h, 2.40))
	_add_brick_wall_with_occluder(g, "ControlRoomWestDoorHeader",
		Vector3(19.30, 7.21, 25.20), Vector3(0.34, 1.22, 1.60))
	_add_brick_wall_with_occluder(g, "ControlRoomWestPierS",
		Vector3(19.30, wall_cy, 27.00), Vector3(0.34, wall_h, 2.00))

	# 配电室观测窗玻璃 (禁阴影) 与平顶盖板
	_add_box(g, "ControlRoomWindowGlass",
		Vector3(19.30, 5.95, 20.60), Vector3(0.06, 1.50, 2.76), _mat_cab_glass, false, false, false)
	_add_box(g, "ControlRoomRoofSlab",
		Vector3(21.15, 7.86, 23.0), Vector3(4.10, 0.24, 10.34), _mat_steel, true, false)

	# 配电室内部高压配电屏柜、黄铜刀闸手柄与仪表盘
	for panel_z: float in [19.8, 21.8, 23.8, 25.8]:
		_add_box(g, "SwitchboardCabinet_%.1f" % panel_z,
			Vector3(22.25, 5.35, panel_z), Vector3(0.75, 2.40, 1.55), _mat_steel, true, false)
		_add_box(g, "BrassKnifeSwitch_%.1f" % panel_z,
			Vector3(21.84, 5.55, panel_z), Vector3(0.10, 0.52, 0.42), _mat_brass, false, false)
		_add_box(g, "ControlDialStrip_%.1f" % panel_z,
			Vector3(21.84, 6.20, panel_z), Vector3(0.08, 0.26, 1.10), _mat_quartz, false, false)

	# --------------------------------------------------------------------------
	# 砂箱堆垛区 (东副跨 Z=30..34.5 与西副跨 Z=13.5..17.5、Z=30.5..34.5)
	# --------------------------------------------------------------------------
	_build_flask_stack(g, "EastFlaskStackA", Vector3(21.2, 4.12, 31.2), 3)
	_build_flask_stack(g, "EastFlaskStackB", Vector3(21.5, 4.12, 33.4), 2)
	_build_flask_stack(g, "WestFlaskStackA", Vector3(2.4, 4.12, 15.2), 3)
	_build_flask_stack(g, "WestFlaskStackB", Vector3(2.3, 4.12, 32.0), 2)
	# 夹层石英砂防滑导向带 (quartz_sand_wayfinding)
	_add_box(g, "WestWayfindingStrip", Vector3(4.25, 4.13, 24.0), Vector3(0.28, 0.02, 38.0), _mat_quartz, false, false)
	_add_box(g, "EastWayfindingStrip", Vector3(19.85, 4.13, 10.5), Vector3(0.28, 0.02, 14.0), _mat_quartz, false, false)


func _build_flask_stack(parent: Node3D, stack_name: String, base_pos: Vector3, tiers: int) -> void:
	var g := Node3D.new()
	g.name = stack_name
	g.position = base_pos
	parent.add_child(g)

	for i: int in range(tiers):
		var y_mid: float = 0.28 + float(i) * 0.56
		var yaw_off: float = 0.06 * float(i % 2 * 2 - 1)
		var box := MeshInstance3D.new()
		box.name = "FlaskFrame_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(1.55, 0.52, 1.45)
		box.mesh = bm
		box.material_override = _mat_steel
		box.position = Vector3(0.0, y_mid, 0.0)
		box.rotation.y = yaw_off
		g.add_child(box)

		# 砂箱顶层型砂填充
		var sand := MeshInstance3D.new()
		sand.name = "FlaskSand_%d" % i
		var sm := BoxMesh.new()
		sm.size = Vector3(1.36, 0.12, 1.26)
		sand.mesh = sm
		sand.material_override = _mat_sand
		sand.position = Vector3(0.0, y_mid + 0.24, 0.0)
		sand.rotation.y = yaw_off
		g.add_child(sand)

	# 整体堆垛碰撞箱
	var total_h: float = float(tiers) * 0.56
	var body := StaticBody3D.new()
	body.name = "FlaskStackCol"
	body.position = Vector3(0.0, total_h * 0.5, 0.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.60, total_h, 1.50)
	col.shape = shape
	body.add_child(col)
	g.add_child(body)


# ==============================================================================
# 3. E2(+8m) 双侧全长牛腿轨道检修廊 (宽 1.4m, X=4.6..6.0 与 X=18.0..19.4, Z in [1..47])
# ==============================================================================
func _build_e2_corbel_crane_galleries(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E2CorbelCraneGalleries"
	parent.add_child(g)

	# 西侧全长牛腿检修廊 (X in [4.6..6.0], center=5.3, width=1.4m, Z in [1.0..47.0]) — walkable
	_add_walkable_deck(g, "E2WestCraneGallery",
		Vector3(5.30, 8.0, 24.0), Vector3(1.40, 0.24, 46.0), _mat_steel, _mat_curb)
	# 东侧全长牛腿检修廊 (X in [18.0..19.4], center=18.7, width=1.4m, Z in [1.0..47.0]) — walkable
	_add_walkable_deck(g, "E2EastCraneGallery",
		Vector3(18.70, 8.0, 24.0), Vector3(1.40, 0.24, 46.0), _mat_steel, _mat_curb)

	# 行车大梁泛白钢轨顶沿 (紧贴内缘 X=5.90 与 X=18.10，供 SA-04 行车端梁支承视觉对齐)
	_add_box(g, "WestCraneRunwayGirder", Vector3(5.76, 7.62, 24.0), Vector3(0.46, 0.64, 46.2), _mat_steel, true, false)
	_add_box(g, "EastCraneRunwayGirder", Vector3(18.24, 7.62, 24.0), Vector3(0.46, 0.64, 46.2), _mat_steel, true, false)
	_add_box(g, "WestCranePaleRail", Vector3(5.86, 8.16, 24.0), Vector3(0.18, 0.14, 46.0), _mat_curb, false, false)
	_add_box(g, "EastCranePaleRail", Vector3(18.14, 8.16, 24.0), Vector3(0.18, 0.14, 46.0), _mat_curb, false, false)

	# 沿 Z = 4, 8, ..., 44 的重型铸钢牛腿托架 (corbels)
	var corbel_zs: Array[float] = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0]
	for cz: float in corbel_zs:
		_add_strut(g, "WestCorbel_%.0f" % cz, Vector3(4.85, 6.25, cz), Vector3(5.90, 7.82, cz), 0.24, _mat_steel)
		_add_strut(g, "EastCorbel_%.0f" % cz, Vector3(19.15, 6.25, cz), Vector3(18.10, 7.82, cz), 0.24, _mat_steel)

	# E2 护栏：外缘通长护栏 + 内缘按 Z=12.0, 24.0, 36.0 精确留出 1.3m 跨小车缺口！
	# 缺口区间：[11.35..12.65], [23.35..24.65], [35.35..36.65]
	var rail_spans: Array[Vector2] = [
		Vector2(1.2, 11.35),
		Vector2(12.65, 23.35),
		Vector2(24.65, 35.35),
		Vector2(36.65, 46.8),
	]
	for idx: int in range(rail_spans.size()):
		var span: Vector2 = rail_spans[idx]
		_add_railing(g, "E2WestInnerRail_%d" % idx, Vector3(5.94, 8.12, span.x), Vector3(5.94, 8.12, span.y), 1.05)
		_add_railing(g, "E2EastInnerRail_%d" % idx, Vector3(18.06, 8.12, span.x), Vector3(18.06, 8.12, span.y), 1.05)

	# 跨小车 1.3m 缺口黄铜立柱与泛白登车踏槛
	var gap_zs: Array[float] = [12.0, 24.0, 36.0]
	for gz: float in gap_zs:
		for sx: float in [5.94, 18.06]:
			for dz: float in [-0.65, 0.65]:
				_add_cylinder(g, "TrolleyGapPost_%.1f_%.1f" % [sx, gz + dz],
					Vector3(sx, 8.68, gz + dz), 0.055, 1.12, _mat_brass, Vector3.ZERO, true)
			_add_box(g, "TrolleyGapSill_%.1f_%.0f" % [sx, gz],
				Vector3(sx + (-0.14 if sx < 12.0 else 0.14), 8.14, gz),
				Vector3(0.28, 0.04, 1.30), _mat_curb, false, false)

	# E2 南北端封堵护栏与外缘安全栏杆 (避开楼梯口 Z=35..43)
	_add_railing(g, "E2WestOuterRailN", Vector3(4.64, 8.12, 1.2), Vector3(4.64, 8.12, 34.8), 1.05)
	_add_railing(g, "E2EastOuterRailN", Vector3(19.36, 8.12, 1.2), Vector3(19.36, 8.12, 34.8), 1.05)
	_add_railing(g, "E2WestEndN", Vector3(4.64, 8.12, 1.1), Vector3(5.94, 8.12, 1.1), 1.05)
	_add_railing(g, "E2WestEndS", Vector3(4.64, 8.12, 46.9), Vector3(5.94, 8.12, 46.9), 1.05)
	_add_railing(g, "E2EastEndN", Vector3(18.06, 8.12, 1.1), Vector3(19.36, 8.12, 1.1), 1.05)
	_add_railing(g, "E2EastEndS", Vector3(18.06, 8.12, 46.9), Vector3(19.36, 8.12, 46.9), 1.05)


# ==============================================================================
# 4. 变体专属叠加层 (变体 B 淬火池升腾白汽罩 / 变体 C 震裂气楼与散落耐火砖块)
# ==============================================================================
func _build_variant_overlays(parent: Node3D) -> void:
	if variant_mode == 1:
		# 变体 B (B_QuenchDropX3)：淬火池上方升腾白汽罩 (X in [8.4..15.6], Z in [28.0..38.0], Y = 0.8..11.2)
		var g := Node3D.new()
		g.name = "VariantB_QuenchSteamCanopy"
		parent.add_child(g)

		# 多层升腾白汽柱与顶棚白汽穹罩 (全部关闭阴影，不设实体碰撞)
		var steam_layers: Array[Vector4] = [
			Vector4(12.0, 2.2, 33.0, 3.4),
			Vector4(11.4, 4.8, 32.2, 4.1),
			Vector4(12.6, 7.2, 33.8, 4.8),
			Vector4(12.0, 9.8, 33.0, 5.6),
		]
		for i: int in range(steam_layers.size()):
			var sl: Vector4 = steam_layers[i]
			var mi := MeshInstance3D.new()
			mi.name = "SteamCanopyTier_%d" % i
			var cyl := CylinderMesh.new()
			cyl.top_radius = sl.w * 1.12
			cyl.bottom_radius = sl.w * 0.82
			cyl.height = 2.6
			cyl.radial_segments = 20
			mi.mesh = cyl
			mi.material_override = _mat_quench_water if (i % 2 == 0) else _mat_quartz
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(sl.x, sl.y, sl.z)
			g.add_child(mi)

		# 顶部气楼下方蓄积的白汽云带
		_add_box(g, "UpperSteamCloudBand",
			Vector3(12.0, 11.4, 33.0), Vector3(11.6, 0.85, 11.0), _mat_quartz, false, false, false)

	elif variant_mode == 2:
		# 变体 C (C_BlueFlameBlastJam)：蓝焰爆燃余辉与散落耐火砖块 (分布于 E1/E2/E3)
		var g := Node3D.new()
		g.name = "VariantC_BlastDebrisAndBlueFlame"
		parent.add_child(g)

		# 震裂天窗处垂落的弯曲钢框与蓝焰爆燃弧光
		for fz: float in [20.0, 24.0, 28.0]:
			_add_box(g, "BlueFlameArc_%.0f" % fz,
				Vector3(12.0, 14.3, fz), Vector3(4.6, 0.28, 0.45), _mat_blue_flame, false, false, false)
			_add_strut(g, "BentMonitorBar_%.0f" % fz,
				Vector3(9.6, 15.2, fz), Vector3(11.4, 13.1, fz + 0.8), 0.10, _mat_steel)

		# 冲天炉炉口蓝焰喷涌标记
		_add_box(g, "CupolaBlueFlameJet",
			Vector3(3.15, 5.25, 24.0), Vector3(0.45, 0.95, 1.25), _mat_blue_flame, false, false, false)

		# 散落耐火砖块 (分布在 E1 加料台、E2 东西牛腿廊与 E3 猫道上，不阻塞主通行)
		var debris_pts: Array[Vector3] = [
			Vector3(3.6, 4.22, 22.4), Vector3(4.1, 4.22, 23.8), Vector3(3.4, 4.22, 25.6),
			Vector3(4.3, 4.22, 26.2), Vector3(19.9, 4.22, 23.2), Vector3(20.4, 4.22, 25.0),
			Vector3(5.1, 8.20, 21.6), Vector3(5.5, 8.20, 24.4), Vector3(18.5, 8.20, 22.8),
			Vector3(18.9, 8.20, 26.4), Vector3(11.7, 12.18, 21.0), Vector3(12.3, 12.18, 25.4),
			Vector3(11.8, 12.18, 28.2),
		]
		for idx: int in range(debris_pts.size()):
			var dp: Vector3 = debris_pts[idx]
			var brick := MeshInstance3D.new()
			brick.name = "ScatteredFireBrick_%d" % idx
			var bm := BoxMesh.new()
			bm.size = Vector3(0.32, 0.16, 0.22)
			brick.mesh = bm
			brick.material_override = _mat_brick
			brick.position = dp
			brick.rotation = Vector3(0.1 * float(idx % 3), 0.65 * float(idx), 0.08 * float(idx % 2))
			g.add_child(brick)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _add_brick_wall_with_occluder(parent: Node3D, wall_name: String, center: Vector3, size: Vector3) -> void:
	_add_box(parent, wall_name, center, size, _mat_brick, true, false)

	# 严格遵循要求：OccluderInstance3D 仅锚定于配电室实体砖砌隔墙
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
	# 泛白钢边沿 (左右长边)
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

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_curb)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_steel)
	_add_strut(g, "KickRail", p0 + Vector3(0.0, 0.08, 0.0), p1 + Vector3(0.0, 0.08, 0.0), 0.05, _mat_steel)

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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.12, _mat_steel)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.12, _mat_steel)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.04, _mat_curb)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.04, _mat_curb)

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
		tread.material_override = _mat_curb if (i % 4 == 0) else _mat_steel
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
