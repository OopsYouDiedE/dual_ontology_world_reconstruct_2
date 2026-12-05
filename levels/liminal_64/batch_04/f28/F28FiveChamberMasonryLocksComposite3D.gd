@tool
class_name F28FiveChamberMasonryLocksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F28 · 五级阶梯船闸（S05-09，宾利/米迪式五级连闸，20×20×48m）
## SA-02：1.5m 厚块石重力阶梯闸墙、内嵌 2×3m 砖拱连通器暗涵与 24° 逃生斜槽、
##        11.3° 连续挽马纤道、6 道花岗岩闸首墩与 0.8m 石门槛（闸槽中央精确留空给 SA-04 ab_lock_gate_bridge）、
##        5 号底闸锈死暗涵铁门与上游引水台复合结构。
## 统一坐标系：
##   - X in [0..20m]（西阶梯闸墙与纤道 0..7、中央 6m 船闸槽 7..13、东阶梯闸墙与纤道 13..20）
##   - Y in [-4..+16m]
##   - Z in [0..48m]（南端 Z=48 为低端 E-1(-4)/E0(0)，北端 Z=0 为高端 E2(+8)/E3(+12)）
## 5 级闸室（每级 8m 长、抬升 2.0m）：
##   - Chamber 5 (Z=36..44): 底 y=-4.0, 顶 y=0.0
##   - Chamber 4 (Z=28..36): 底 y=-2.0, 顶 y=2.0
##   - Chamber 3 (Z=20..28): 底 y= 0.0, 顶 y=4.0 (T-01 时滞闸)
##   - Chamber 2 (Z=12..20): 底 y= 2.0, 顶 y=6.0
##   - Chamber 1 (Z= 4..12): 底 y= 4.0, 顶 y=8.0
## 约束：全部材质使用 F28Materials，零占位；OccluderInstance3D 仅锚定实心侧墙与挡土墩；
##       水面、水渍贴片、信号灯与煤气灯严格 SHADOW_CASTING_SETTING_OFF。

const F28Materials := preload("res://levels/liminal_64/batch_04/f28/F28Materials.gd")

const FOOTPRINT_X: float = 20.0
const FOOTPRINT_Z: float = 48.0
const BASE_Y: float = -4.0
const TOP_Y: float = 16.0
const TOWPATH_SLOPE_RAD: float = 0.19739556 # atan(8/40) = 11.31 deg
const ESCAPE_CHUTE_RAD: float = 0.41887902 # 24.0 deg

@export_enum("A_Canonical", "B_WavefrontSurgeLK4", "C_WaterHammerBreach") var variant_mode: int = 0:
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
	root.name = "F28FiveChamberLocksRoot"
	_mark_generated(root)
	add_child(root)

	_build_five_stepped_chambers_and_walls(root)
	_build_six_miter_gate_heads_and_sills(root)
	_build_continuous_towpaths_and_aprons(root)
	_build_culverts_and_chamber5_iron_door(root)
	_build_chamber_water_and_variants(root)
	_build_coping_bollards_multimesh(root)
	_build_masonry_occluders(root)


# ==============================================================================
# 1. 五级阶梯闸室（1.5m 厚块石重力闸墙 + 24° 防滑石砌逃生斜槽）
# ==============================================================================
func _build_five_stepped_chambers_and_walls(parent: Node3D) -> void:
	var g := _make_group(parent, "FiveSteppedLockChambers")
	var mat_wall := F28Materials.wet_dark_masonry_wall()
	var mat_tow := F28Materials.granite_towpath()
	var mat_coping := F28Materials.pale_coping_and_footbridge()
	var mat_alkali := F28Materials.alkali_waterline_band()

	# 5 级闸室：idx 0 = Chamber 5 (最南最低 Z=36..44, floor=-4, top=0) ... idx 4 = Chamber 1 (最北最高 Z=4..12, floor=4, top=8)
	for idx: int in range(5):
		var chamber_num: int = 5 - idx
		var z0: float = 36.0 - float(idx) * 8.0
		var z1: float = z0 + 8.0
		var zm: float = (z0 + z1) * 0.5
		var floor_y: float = -4.0 + float(idx) * 2.0
		var top_y: float = floor_y + 4.0

		# 闸室底板（X in [7..13], 宽 6m, 厚 0.8m，可走）
		_add_box(g, "Chamber%d_Floor" % chamber_num, Vector3(10.0, floor_y - 0.4, zm), Vector3(6.0, 0.8, 8.0), mat_tow, true, true)
		# 闸室底板下方实心砌体填基（确保高闸室底板下不悬空漏光）
		var sub_h: float = (floor_y - 0.8) - BASE_Y
		if sub_h > 0.1:
			_add_box(g, "Chamber%d_SubFill" % chamber_num, Vector3(10.0, BASE_Y + sub_h * 0.5, zm), Vector3(6.0, sub_h, 8.0), mat_wall, false, false)

		# 左右 1.5m 厚块石重力闸墙（西 X in [5.5..7.0]，东 X in [13.0..14.5]），高度从 BASE_Y 至 top_y
		var wall_h: float = top_y - BASE_Y
		var wall_cy: float = BASE_Y + wall_h * 0.5
		if chamber_num == 5:
			# 5 号底闸西墙在 Z in [39.0..41.0], Y in [-4.0..-1.4] 留出 2×3m 连通器暗涵铁门洞口
			_add_box(g, "Chamber5_WallW_N", Vector3(6.25, wall_cy, 37.5), Vector3(1.5, wall_h, 3.0), mat_wall, true, false)
			_add_box(g, "Chamber5_WallW_S", Vector3(6.25, wall_cy, 42.5), Vector3(1.5, wall_h, 3.0), mat_wall, true, false)
			_add_box(g, "Chamber5_WallW_Top", Vector3(6.25, -0.7, 40.0), Vector3(1.5, 1.4, 2.0), mat_wall, true, false)
		else:
			_add_box(g, "Chamber%d_WallW_1p5m" % chamber_num, Vector3(6.25, wall_cy, zm), Vector3(1.5, wall_h, 8.0), mat_wall, true, false)

		_add_box(g, "Chamber%d_WallE_1p5m" % chamber_num, Vector3(13.75, wall_cy, zm), Vector3(1.5, wall_h, 8.0), mat_wall, true, false)

		# 闸墙顶面泛白压顶石（可走）与内壁白碱水线带（零阴影）
		_add_box(g, "Chamber%d_CopingW" % chamber_num, Vector3(6.25, top_y + 0.05, zm), Vector3(1.56, 0.12, 8.0), mat_coping, true, true)
		_add_box(g, "Chamber%d_CopingE" % chamber_num, Vector3(13.75, top_y + 0.05, zm), Vector3(1.56, 0.12, 8.0), mat_coping, true, true)

		var alk_w := _add_box_mesh(g, "Chamber%d_AlkaliW" % chamber_num, Vector3(7.02, top_y - 0.85, zm), Vector3(0.05, 0.36, 7.6), mat_alkali)
		alk_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var alk_e := _add_box_mesh(g, "Chamber%d_AlkaliE" % chamber_num, Vector3(12.98, top_y - 0.85, zm), Vector3(0.05, 0.36, 7.6), mat_alkali)
		alk_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 每级东侧内壁嵌 24° 防滑石砌逃生斜槽直回闸顶防软锁（X=12.45, 宽 1.0m, 避开两端闸门区）
		var chute := Node3D.new()
		chute.name = "Chamber%d_EscapeChute_24deg" % chamber_num
		chute.position = Vector3(12.45, floor_y + 2.0, zm)
		chute.rotation = Vector3(-ESCAPE_CHUTE_RAD, 0.0, 0.0)
		g.add_child(chute)
		_add_box(chute, "ChuteDeck", Vector3(0.0, -0.22, 0.0), Vector3(1.05, 0.44, 6.2), mat_tow, true, true)
		_add_box(chute, "ChuteEdge", Vector3(-0.48, 0.04, 0.0), Vector3(0.10, 0.08, 6.2), mat_coping, false, false)


# ==============================================================================
# 2. 6 道人字闸门花岗岩闸首墩与 0.8m 石门槛（Z=4, 12, 20, 28, 36, 44m）
#    （中央 X in [7..13] 精确留空给 SA-04 动态人字门与联动天桥 ab_lock_gate_bridge！）
# ==============================================================================
func _build_six_miter_gate_heads_and_sills(parent: Node3D) -> void:
	var g := _make_group(parent, "SixMiterGateHeadsAndSills")
	var mat_wall := F28Materials.wet_dark_masonry_wall()
	var mat_coping := F28Materials.pale_coping_and_footbridge()
	var mat_brass := F28Materials.brass_crank_and_plate()
	var mat_green := F28Materials.gate_beacon_green()
	var mat_red := F28Materials.gate_beacon_red()
	var mat_lamp := F28Materials.capstan_gaslamp_glow()

	# 6 道闸首站位（idx 0 = Z=44 最南低闸首 ... idx 5 = Z=4 最北高闸首）
	for i: int in range(6):
		var gz: float = 44.0 - float(i) * 8.0
		var sill_y: float = -4.0 + minf(float(i), 4.0) * 2.0
		var head_top_y: float = float(minf(float(i), 4.0)) * 2.0
		if i == 5:
			head_top_y = 8.0

		# 0.8m 厚花岗岩石门槛（贴闸室底面，上方全净空给 SA-04 ab_lock_gate_bridge！）
		_add_box(g, "GateSill_%d_0p8m" % i, Vector3(10.0, sill_y + 0.18, gz), Vector3(6.0, 0.36, 0.80), mat_coping, true, true)

		# 东西闸首加强花岗岩门墩 + 黄铜绞盘摇柄 + 白瓷级牌 + 红/绿闭开信号灯（零阴影）
		var is_open_state: bool = (variant_mode == 1 and i >= 2) or (variant_mode == 2 and i == 0)
		var mat_beacon: Material = mat_red if is_open_state else mat_green

		for side_idx: int in range(2):
			var px: float = 5.9 if side_idx == 0 else 14.1
			var stag: String = "W" if side_idx == 0 else "E"
			_add_box(g, "LockHeadPier_%d_%s" % [i, stag], Vector3(px, head_top_y + 0.25, gz), Vector3(1.8, 0.50, 1.8), mat_wall, true, true)
			# 黄铜启闭绞盘与摇柄
			_add_cylinder(g, "BrassCapstan_%d_%s" % [i, stag], Vector3(px, head_top_y + 0.95, gz), 0.22, 0.95, mat_brass, Vector3.ZERO)
			# 门顶信号灯柱（绿闭/红开，严格不投阴影）
			var beacon := _add_box_mesh(g, "GateBeacon_%d_%s" % [i, stag], Vector3(px, head_top_y + 1.65, gz), Vector3(0.24, 0.28, 0.24), mat_beacon)
			beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if side_idx == 0 and i % 2 == 0:
				var lamp := _add_box_mesh(g, "CapstanLamp_%d" % i, Vector3(px - 0.85, head_top_y + 2.1, gz), Vector3(0.26, 0.36, 0.26), mat_lamp)
				lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 3. 11.3° 连续挽马纤道（Z=4..44）、上游引水台（Z=0..4）与下游尾水台（Z=44..48）
# ==============================================================================
func _build_continuous_towpaths_and_aprons(parent: Node3D) -> void:
	var g := _make_group(parent, "ContinuousTowpathsAndAprons")
	var mat_tow := F28Materials.granite_towpath()
	var mat_wall := F28Materials.wet_dark_masonry_wall()
	var mat_coping := F28Materials.pale_coping_and_footbridge()

	# 11.31° 连续斜坡挽马纤道（水平 40m 爬升 8.0m -> 斜长 sqrt(40^2 + 8^2) = 40.792m）
	var slope_len: float = sqrt(40.0 * 40.0 + 8.0 * 8.0)
	for side_idx: int in range(2):
		var tx: float = 2.95 if side_idx == 0 else 17.05
		var curb_x: float = 0.35 if side_idx == 0 else 19.65
		var stag: String = "W" if side_idx == 0 else "E"

		var slope_n := Node3D.new()
		slope_n.name = "TowpathSlope11deg_%s" % stag
		slope_n.position = Vector3(tx, 4.0, 24.0)
		slope_n.rotation = Vector3(TOWPATH_SLOPE_RAD, 0.0, 0.0)
		g.add_child(slope_n)
		_add_box(slope_n, "Deck", Vector3(0.0, -0.35, 0.0), Vector3(5.1, 0.70, slope_len), mat_tow, true, true)
		_add_box(slope_n, "OuterParapet", Vector3(curb_x - tx, 0.45, 0.0), Vector3(0.70, 0.90, slope_len), mat_wall, true, false)

		# 纤道下方分段实心挡土墩基（避免斜板下方悬空）
		for seg: int in range(5):
			var sz: float = 40.0 - float(seg) * 8.0
			var sh: float = 4.0 + float(seg) * 2.0
			_add_box(g, "TowpathSubBase_%s_%d" % [stag, seg], Vector3(tx, BASE_Y + sh * 0.5, sz), Vector3(5.2, sh, 8.0), mat_wall, true, false)

	# 北端上游引水台（Z in [0..4]：闸槽底 y=4.0, 东西引水操作台 y=8.0）
	_add_box(g, "UpstreamIntakeFloor", Vector3(10.0, 3.6, 2.0), Vector3(6.0, 0.8, 4.0), mat_tow, true, true)
	_add_box(g, "UpstreamSubFill", Vector3(10.0, -0.4, 2.0), Vector3(6.0, 7.2, 4.0), mat_wall, false, false)
	_add_box(g, "UpstreamApron_W", Vector3(3.5, 7.6, 2.0), Vector3(7.0, 0.8, 4.0), mat_tow, true, true)
	_add_box(g, "UpstreamApron_E", Vector3(16.5, 7.6, 2.0), Vector3(7.0, 0.8, 4.0), mat_tow, true, true)
	_add_box(g, "UpstreamSubWall_W", Vector3(3.5, 1.6, 2.0), Vector3(7.0, 11.2, 4.0), mat_wall, true, false)
	_add_box(g, "UpstreamSubWall_E", Vector3(16.5, 1.6, 2.0), Vector3(7.0, 11.2, 4.0), mat_wall, true, false)
	_add_box(g, "UpstreamCoping_W", Vector3(6.92, 8.04, 2.0), Vector3(0.20, 0.10, 4.0), mat_coping, false, false)
	_add_box(g, "UpstreamCoping_E", Vector3(13.08, 8.04, 2.0), Vector3(0.20, 0.10, 4.0), mat_coping, false, false)

	# 南端下游尾水台（Z in [44..48]：尾水底 y=-4.0, 东西码头坪 y=0.0）
	_add_box(g, "DownstreamTailFloor", Vector3(10.0, -4.4, 46.0), Vector3(6.0, 0.8, 4.0), mat_tow, true, true)
	_add_box(g, "DownstreamApron_W", Vector3(3.5, -0.4, 46.0), Vector3(7.0, 0.8, 4.0), mat_tow, true, true)
	_add_box(g, "DownstreamApron_E", Vector3(16.5, -0.4, 46.0), Vector3(7.0, 0.8, 4.0), mat_tow, true, true)
	_add_box(g, "DownstreamSubWall_W", Vector3(3.5, -2.4, 46.0), Vector3(7.0, 3.2, 4.0), mat_wall, true, false)
	_add_box(g, "DownstreamSubWall_E", Vector3(16.5, -2.4, 46.0), Vector3(7.0, 3.2, 4.0), mat_wall, true, false)


# ==============================================================================
# 4. 内嵌 2×3m 砖拱连通器暗涵与 5 号底闸锈死暗涵铁门（变体 C 冲击波顶开）
# ==============================================================================
func _build_culverts_and_chamber5_iron_door(parent: Node3D) -> void:
	var g := _make_group(parent, "CommunicatingCulvertsAndDoor")
	var mat_gate := F28Materials.black_oak_miter_gate()
	var mat_wall := F28Materials.wet_dark_masonry_wall()
	var mat_brass := F28Materials.brass_crank_and_plate()

	# 各级闸室西壁内嵌连通器进水铁栅（Z=8, 16, 24, 32）
	for i: int in range(4):
		var cz: float = 8.0 + float(i) * 8.0
		var cy: float = 4.9 - float(i) * 2.0
		_add_box(g, "CulvertGrate_%d" % i, Vector3(7.04, cy, cz), Vector3(0.12, 1.8, 1.4), mat_gate, false, false)

	# 5 号底闸西壁 2×3m 砖拱暗涵洞框（Z=40.0, Y=-4.0..-1.4）
	_add_box(g, "Chamber5_CulvertArchFrame", Vector3(6.95, -1.35, 40.0), Vector3(0.35, 0.35, 2.3), mat_wall, false, false)

	if variant_mode != 2:
		# A/B：5 号底闸锈死暗涵铁门紧闭封死
		_add_box(g, "Chamber5_RustedIronDoorClosed", Vector3(7.04, -2.7, 40.0), Vector3(0.18, 2.5, 1.95), mat_gate, true, false)
		_add_cylinder(g, "RustedDoorLockWheel", Vector3(7.18, -2.6, 40.0), 0.24, 0.12, mat_brass, Vector3(0.0, 0.0, PI * 0.5))
	else:
		# C_WaterHammerBreach：双倍水头冲击波将锈死铁门向闸室内侧猛烈顶开扭曲！
		var blown := Node3D.new()
		blown.name = "Chamber5_IronDoorBlownOpen"
		blown.position = Vector3(8.1, -2.65, 39.2)
		blown.rotation = Vector3(0.14, -1.12, -0.18)
		g.add_child(blown)
		_add_box(blown, "IronLeaf", Vector3.ZERO, Vector3(0.18, 2.5, 1.95), mat_gate, true, false)


# ==============================================================================
# 5. 五级闸室水面与三态水动力特征（所有水面严格 SHADOW_CASTING_SETTING_OFF）
# ==============================================================================
func _build_chamber_water_and_variants(parent: Node3D) -> void:
	var g := _make_group(parent, "LockChamberWater")
	var mat_water := F28Materials.lock_chamber_water()

	# 上游引水台与下游尾水台水面
	var up_w := _add_box_mesh(g, "Water_Upstream", Vector3(10.0, 7.35, 2.0), Vector3(5.9, 0.08, 3.9), mat_water)
	up_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dn_w := _add_box_mesh(g, "Water_Downstream", Vector3(10.0, -1.45, 46.0), Vector3(5.9, 0.08, 3.9), mat_water)
	dn_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 5 级闸室水面标高（idx 0 = Chamber 5 ... idx 4 = Chamber 1）
	for idx: int in range(5):
		var z0: float = 36.0 - float(idx) * 8.0
		var zm: float = z0 + 4.0
		var wy: float = -0.8 + float(idx) * 2.0
		if variant_mode == 1:
			wy += 0.45 # B_WavefrontSurgeLK4 高水位波前溢流
		elif variant_mode == 2 and idx == 0:
			wy = -0.15 # C_WaterHammerBreach 5号底闸暗涵冲破暴涨
		elif variant_mode == 2 and (idx == 1 or idx == 2):
			wy -= 0.90

		var wm := _add_box_mesh(g, "Water_Chamber%d" % (5 - idx), Vector3(10.0, wy, zm), Vector3(5.9, 0.08, 7.2), mat_water)
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if variant_mode == 1:
		# B_WavefrontSurgeLK4：4 道跨槛溢流水帘（零阴影）
		for k: int in range(4):
			var sz: float = 12.0 + float(k) * 8.0
			var sy: float = 6.5 - float(k) * 2.0
			var cascade := _add_box_mesh(g, "SurgeCascade_%d" % k, Vector3(10.0, sy, sz + 0.45), Vector3(5.6, 2.2, 0.16), mat_water)
			cascade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif variant_mode == 2:
		# C_WaterHammerBreach：5 号底闸西壁破门高压喷涌水柱（零阴影）
		var jet := _add_box_mesh(g, "CulvertBreachPlume", Vector3(9.4, -2.5, 40.0), Vector3(4.6, 2.2, 1.9), mat_water)
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 纤道系船桩 MultiMeshInstance3D 合批
# ==============================================================================
func _build_coping_bollards_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for i: int in range(10):
		var bz: float = 6.0 + float(i) * 4.0
		var by: float = clampf((44.0 - bz) * 0.2, 0.0, 8.0) + 0.35
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(5.3, by, bz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(14.7, by, bz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.16
	cm.height = 0.65
	cm.radial_segments = 10
	mm.mesh = cm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LockBollards_MM"
	mmi.multimesh = mm
	mmi.material_override = F28Materials.black_oak_miter_gate()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 7. 实心侧墙与挡土墩 OccluderInstance3D（避开 6 道闸门槽与 5 号暗涵门）
# ==============================================================================
func _build_masonry_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "MasonryWallOccluders")
	# 东西纤道下方阶梯实心挡土墩核（X=2.8 与 X=17.2，避开 6m 中央闸槽与 5 号底闸西暗涵）
	for seg: int in range(5):
		var sz: float = 40.0 - float(seg) * 8.0
		var sh: float = 3.2 + float(seg) * 2.0
		var cy: float = BASE_Y + sh * 0.5 + 0.2
		_add_occluder_box(g, "Occ_EastRetain_%d" % seg, Vector3(17.2, cy, sz), Vector3(4.2, sh, 7.2))
		if seg > 0:
			_add_occluder_box(g, "Occ_WestRetain_%d" % seg, Vector3(2.8, cy, sz), Vector3(4.2, sh, 7.2))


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
	cm.radial_segments = 14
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
