@tool
class_name F23GiantTreesAndRootHollowsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F23 · 林下干涸峡谷与巨树倒木独木桥 (S09-09) — SA-03 两岸巨树盘根墙、E2 倾斜倒木、空心树洞密道与南段水轮拉索塔
## 统一坐标系：X in [0..28m], Y in [-8..+12m], Z in [0..40m]
## 树干与盘根带真实碰撞，所有林冠树叶零碰撞、零遮挡、关闭投射阴影，顶留林冠透光裂隙。
## 中央峡谷主河槽 (X in [9.5..18.5]) 留空给 SA-04 动态主倒木桥与山洪水体。

const F23Materials = preload("res://levels/liminal_64/batch_03/f23/F23Materials.gd")

@export_enum("A_Canonical", "B_FlashFloodM2", "C_SnappedLogHollow")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_rock: StandardMaterial3D
var _mat_bark: StandardMaterial3D
var _mat_needle: StandardMaterial3D
var _mat_cobble: StandardMaterial3D
var _mat_ridge: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_moss: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_lantern: StandardMaterial3D


func plan_kind() -> String:
	return "f23_giant_trees_and_root_hollows"


func shape_key() -> Array:
	return ["f23_giant_trees_roots", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.5, 0.5),
		Vector2(27.5, 0.5),
		Vector2(27.5, 39.5),
		Vector2(0.5, 39.5),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F23GiantTreesAndRootHollows"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_giant_trees_and_buttress_walls(root)
	_build_e2_inclined_log_and_fork_platform(root)
	_build_east_hollow_root_tunnel(root)
	_build_south_waterwheel_base_and_cable_tower(root)


func _init_materials() -> void:
	_mat_rock = F23Materials.wet_canyon_rock()
	_mat_bark = F23Materials.dark_giant_bark()
	_mat_needle = F23Materials.pine_canopy_needle()
	_mat_cobble = F23Materials.cobble_riverbed()
	_mat_ridge = F23Materials.debarked_pale_ridge()
	_mat_brass = F23Materials.brass_survey_stake()
	_mat_stone = F23Materials.porcelain_boundary_stone()
	_mat_moss = F23Materials.wet_green_moss()
	_mat_iron = F23Materials.cast_iron_slot()
	_mat_water = F23Materials.torrent_water()
	_mat_lantern = F23Materials.storm_lantern_glow()


# ==============================================================================
# 1. 两岸 10 株巨树树干、盘根墙与林冠层 (均距 8.0m，自然形成 S 形视域折弯)
# ==============================================================================
func _build_giant_trees_and_buttress_walls(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "GiantTreesAndButtressWalls"
	parent.add_child(g)

	# 10 株巨树配置：[x, base_y, z, radius] (直径 1.8..2.6m => 半径 0.90..1.30m)
	# 东西两岸交错内凸，自然形成 S 形视域折弯；树顶均升至 E3(+12m) 林冠层
	var trees: Array[Vector4] = [
		# 西岸 5 株 (Z = 4, 12, 20, 28, 36)
		Vector4(4.2, 0.0, 4.0, 1.15),
		Vector4(6.4, -2.2, 12.0, 1.00),
		Vector4(7.6, -2.4, 20.0, 1.25),
		Vector4(5.0, 0.0, 28.0, 0.95),
		Vector4(3.8, 0.0, 36.0, 1.20),
		# 东岸 5 株 (Z = 4, 12, 20, 28, 36)
		Vector4(23.6, 0.0, 4.0, 1.20),
		Vector4(21.2, -2.0, 12.0, 1.05),
		Vector4(23.8, 0.0, 20.0, 1.30),
		Vector4(20.4, -2.2, 28.0, 0.92),
		Vector4(23.4, 0.0, 36.0, 1.15),
	]

	var is_flood: bool = (variant_mode == 1)

	for i: int in range(trees.size()):
		var td: Vector4 = trees[i]
		var tx: float = td.x
		var base_y: float = td.y
		var tz: float = td.z
		var rad: float = td.w
		var is_west: bool = (tx < 14.0)
		var top_y: float = 12.0
		var trunk_h: float = top_y - base_y

		var tree_node := Node3D.new()
		tree_node.name = "GiantTree_%02d" % (i + 1)
		g.add_child(tree_node)

		# 巨树主干 (略向上收分，带真实圆柱碰撞)
		var mi := MeshInstance3D.new()
		mi.name = "Trunk"
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = rad
		cyl.top_radius = rad * 0.78
		cyl.height = trunk_h
		cyl.radial_segments = 16
		mi.mesh = cyl
		mi.material_override = _mat_bark
		mi.position = Vector3(tx, base_y + trunk_h * 0.5, tz)
		tree_node.add_child(mi)

		var col_body := StaticBody3D.new()
		col_body.name = "Trunk_Col"
		col_body.position = Vector3(tx, base_y + trunk_h * 0.5, tz)
		var col_shape := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = rad * 0.92
		cs.height = trunk_h
		col_shape.shape = cs
		col_body.add_child(col_shape)
		tree_node.add_child(col_body)

		# 盘根墙 (每株 4 道高大板根翼墙，带碰撞，覆青苔顶脊)
		var root_angles: Array[float] = [0.35, 1.85, 3.45, 5.05]
		for r_idx: int in range(root_angles.size()):
			var ang: float = root_angles[r_idx] + float(i) * 0.42
			var r_len: float = rad * 2.15
			var r_h: float = 2.6 + float(r_idx % 2) * 0.9
			var dir_x: float = cos(ang)
			var dir_z: float = sin(ang)
			var root_pos := Vector3(tx + dir_x * (rad * 0.95), base_y + r_h * 0.35, tz + dir_z * (rad * 0.95))

			var root_wall := MeshInstance3D.new()
			root_wall.name = "ButtressRoot_%d" % r_idx
			var rbox := BoxMesh.new()
			rbox.size = Vector3(0.48, r_h, r_len)
			root_wall.mesh = rbox
			root_wall.material_override = _mat_bark
			root_wall.position = root_pos
			root_wall.rotation = Vector3(0.22, atan2(dir_x, dir_z), 0.0)
			tree_node.add_child(root_wall)

			# 板根青苔覆顶 (视觉细节)
			var moss_cap := MeshInstance3D.new()
			moss_cap.name = "RootMoss_%d" % r_idx
			var mbox := BoxMesh.new()
			mbox.size = Vector3(0.54, 0.14, r_len * 0.85)
			moss_cap.mesh = mbox
			moss_cap.material_override = _mat_moss
			moss_cap.position = root_pos + Vector3(0.0, r_h * 0.46, 0.0)
			moss_cap.rotation = Vector3(0.22, atan2(dir_x, dir_z), 0.0)
			tree_node.add_child(moss_cap)

			# 板根碰撞体
			var rb := StaticBody3D.new()
			rb.name = "ButtressRootCol_%d" % r_idx
			rb.position = root_pos
			rb.rotation = Vector3(0.22, atan2(dir_x, dir_z), 0.0)
			var rc := CollisionShape3D.new()
			var rcs := BoxShape3D.new()
			rcs.size = Vector3(0.48, r_h, r_len)
			rc.shape = rcs
			rb.add_child(rc)
			tree_node.add_child(rb)

		# 高位粗枝与林冠针叶层 (Y = 10.2 .. 12.0m)：
		# 严格零碰撞、零遮挡、关闭投射阴影！并向两岸外侧偏置，在中央峡谷 X in [10.5..17.5] 留出林冠透光裂隙！
		var canopy_offset_x: float = -1.6 if is_west else 1.6
		var canopy_tiers: Array[Vector3] = [
			Vector3(tx + canopy_offset_x * 0.5, 10.6, tz),
			Vector3(tx + canopy_offset_x * 1.1, 11.4, tz - 1.5),
			Vector3(tx + canopy_offset_x * 0.9, 11.7, tz + 1.6),
		]
		for c_idx: int in range(canopy_tiers.size()):
			var cp: Vector3 = canopy_tiers[c_idx]
			# 钳制林冠不遮死中央透光裂隙 (X in [10.5..17.5])
			if is_west:
				cp.x = minf(cp.x, 7.6)
			else:
				cp.x = maxf(cp.x, 20.4)
			var foliage := MeshInstance3D.new()
			foliage.name = "CanopyNeedle_%d" % c_idx
			var cone := CylinderMesh.new()
			cone.top_radius = 0.65
			cone.bottom_radius = 2.85 + float(c_idx % 2) * 0.65
			cone.height = 1.85
			cone.radial_segments = 10
			foliage.mesh = cone
			foliage.material_override = _mat_needle
			foliage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			foliage.position = cp
			tree_node.add_child(foliage)

		# 变体 B (B_FlashFloodM2)：下级阶地巨树根部添加山洪激流冲刷水沫环 (关闭阴影)
		if is_flood and base_y < -1.0:
			var surge := MeshInstance3D.new()
			surge.name = "RootFloodSurge"
			var scyl := CylinderMesh.new()
			scyl.top_radius = rad * 1.55
			scyl.bottom_radius = rad * 1.85
			scyl.height = 0.45
			surge.mesh = scyl
			surge.material_override = _mat_water
			surge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			surge.position = Vector3(tx, -1.65, tz)
			tree_node.add_child(surge)

	# 沿两岸盘根点缀 1900 测绘黄铜标桩与白瓷界碑
	for sz: float in [6.0, 22.0, 34.0]:
		_add_cylinder(g, "WestBrassSurveyStake_%.0f" % sz,
			Vector3(6.8, 0.55, sz), 0.06, 1.10, _mat_brass, Vector3.ZERO, false)
		_add_box(g, "EastPorcelainBoundary_%.0f" % sz,
			Vector3(21.4, 0.45, sz + 2.0), Vector3(0.32, 0.90, 0.24), _mat_stone, true, false)


# ==============================================================================
# 2. E2(+8m) 错位二级倾斜倒木 (北段 Z=8..14m) 与树杈观测台
# ==============================================================================
func _build_e2_inclined_log_and_fork_platform(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E2InclinedLogAndForkPlatform"
	parent.add_child(g)

	var is_snapped_c: bool = (variant_mode == 2)

	# 北段高一级倾斜静态倒木：从西崖高位 (5.4, 6.2, 8.6) 斜跨至东崖树杈观测台 (20.4, 8.0, 13.0)
	var p0 := Vector3(5.4, 6.2, 8.6)
	var p1 := Vector3(20.4, 8.0, 13.0)
	var diff: Vector3 = p1 - p0
	var log_len: float = diff.length()
	var mid: Vector3 = (p0 + p1) * 0.5
	var dir: Vector3 = diff / log_len
	var log_basis: Basis = Basis.looking_at(dir, Vector3.UP)

	# 视觉圆柱巨木主干 (半径 0.88m)
	var log_mesh := MeshInstance3D.new()
	log_mesh.name = "E2InclinedFallenLogVisual"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.80
	cyl.bottom_radius = 0.96
	cyl.height = log_len + 1.4
	cyl.radial_segments = 18
	log_mesh.mesh = cyl
	log_mesh.material_override = _mat_bark
	log_mesh.position = mid - Vector3(0.0, 0.62, 0.0)
	# CylinderMesh 沿 Y 轴延伸，旋转至沿局部 -Z (dir) 方向
	log_mesh.basis = log_basis * Basis(Vector3.RIGHT, PI * 0.5)
	g.add_child(log_mesh)

	# 倒木顶面去皮泛白通行脊 (debarked_pale_ridge) — 清晰引导玩家路线
	var ridge_mesh := MeshInstance3D.new()
	ridge_mesh.name = "E2LogPaleWalkRidge"
	var rbox := BoxMesh.new()
	rbox.size = Vector3(1.26, 0.10, log_len + 0.4)
	ridge_mesh.mesh = rbox
	ridge_mesh.material_override = _mat_ridge
	ridge_mesh.position = mid + Vector3(0.0, 0.04, 0.0)
	ridge_mesh.basis = log_basis
	g.add_child(ridge_mesh)

	# 平顶 BoxShape3D 碰撞体 (宽 1.36m >= 1.2m，入 &"walkable" 组，完全防滚落防卡脚)
	var log_body := StaticBody3D.new()
	log_body.name = "E2InclinedLogWalkableCol"
	log_body.add_to_group(&"walkable")
	log_body.position = mid - Vector3(0.0, 0.16, 0.0)
	log_body.basis = log_basis
	var log_col := CollisionShape3D.new()
	var log_shape := BoxShape3D.new()
	log_shape.size = Vector3(1.36, 0.42, log_len + 0.6)
	log_col.shape = log_shape
	log_body.add_child(log_col)
	g.add_child(log_body)

	# 西崖接入端石木踏台 (Y=6.2m, X in [3.2..5.8], Z in [7.4..9.8]) — walkable
	_add_walkable_deck(g, "WestLogApproachPad",
		Vector3(4.5, 6.2, 8.6), Vector3(2.6, 0.36, 2.4), _mat_rock, _mat_ridge)

	# 东崖树杈观测台 (E2 = +8.0m, 依托东岸 Z=12m 巨树树杈，X in [19.8..23.2], Z in [11.6..14.6])
	_add_walkable_deck(g, "EastTreeForkObservationPlatform",
		Vector3(21.5, 8.0, 13.1), Vector3(3.4, 0.28, 3.0), _mat_ridge, _mat_bark)
	# 托举观测台的粗壮双斜树杈 (视觉 + 碰撞)
	_add_strut(g, "ForkBranchSupportN", Vector3(21.2, 5.2, 12.0), Vector3(20.0, 7.85, 12.0), 0.46, _mat_bark)
	_add_strut(g, "ForkBranchSupportS", Vector3(21.2, 5.2, 12.0), Vector3(22.8, 7.85, 14.2), 0.46, _mat_bark)
	# 观测台木枝围栏、黄铜测绘仪桩与防风提灯
	_add_railing(g, "ForkObsRailN", Vector3(19.9, 8.14, 11.7), Vector3(23.1, 8.14, 11.7), 1.05)
	_add_railing(g, "ForkObsRailE", Vector3(23.1, 8.14, 11.7), Vector3(23.1, 8.14, 14.5), 1.05)
	_add_cylinder(g, "ForkSurveyPost", Vector3(20.3, 8.65, 11.95), 0.06, 1.05, _mat_brass, Vector3.ZERO, false)
	_build_storm_lantern_post(g, "ForkObservationLantern", Vector3(22.85, 8.14, 12.0))

	# 变体 C (C_SnappedLogHollow)：倒木中侧与观测台旁增设折断木茬与崩裂碎木刺
	if is_snapped_c:
		var stub := MeshInstance3D.new()
		stub.name = "SnappedLogStub"
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.36
		scyl.bottom_radius = 0.58
		scyl.height = 3.2
		stub.mesh = scyl
		stub.material_override = _mat_bark
		stub.position = Vector3(18.6, 6.9, 14.6)
		stub.rotation = Vector3(0.35, 0.25, 1.15)
		g.add_child(stub)

		for s_idx: int in range(5):
			var splinter := MeshInstance3D.new()
			splinter.name = "SnappedWoodSplinter_%d" % s_idx
			var spbox := BoxMesh.new()
			spbox.size = Vector3(0.16, 0.14, 1.05 + float(s_idx % 2) * 0.45)
			splinter.mesh = spbox
			splinter.material_override = _mat_ridge
			splinter.position = Vector3(
				17.5 + float(s_idx) * 0.22,
				6.45 + float(s_idx % 3) * 0.18,
				14.2 + float(s_idx % 2) * 0.35
			)
			splinter.rotation = Vector3(0.25 * float(s_idx - 2), 0.4 * float(s_idx), 0.3)
			g.add_child(splinter)


# ==============================================================================
# 3. 东崖 Z=16m 空心树洞密道入口 (壁厚 >= 0.5m，变体 C 暴露高位树根洞切出口)
# ==============================================================================
func _build_east_hollow_root_tunnel(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "EastHollowRootTunnel"
	parent.add_child(g)

	var is_exit_exposed: bool = (variant_mode == 2)

	# 空心树洞主体位于东崖 Z = 16.0m, X in [20.0..25.6], 入口底面 Y = 4.0m
	# 严格保证所有护壁厚度 = 0.62m (>= 0.5m)！
	var wall_t: float = 0.62
	# 密道底板 (walkable)
	_add_walkable_deck(g, "HollowTunnelFloor",
		Vector3(22.8, 4.0, 16.0), Vector3(5.6, wall_t, 3.6), _mat_bark, _mat_ridge)
	# 北侧厚树壁 (Z = 14.48, 厚 0.62m)
	_add_box(g, "HollowTunnelNorthWall",
		Vector3(22.8, 5.55, 14.48), Vector3(5.6, 2.50, wall_t), _mat_bark, true, false)
	# 南侧厚树壁 (Z = 17.52, 厚 0.62m)
	_add_box(g, "HollowTunnelSouthWall",
		Vector3(22.8, 5.55, 17.52), Vector3(5.6, 2.50, wall_t), _mat_bark, true, false)
	# 顶部厚树洞拱盖 (Y = 7.08, 厚 0.62m；变体 C 在东端留出高位切出口)
	if not is_exit_exposed:
		_add_box(g, "HollowTunnelRoofFull",
			Vector3(22.8, 7.08, 16.0), Vector3(5.6, wall_t, 3.66), _mat_bark, true, false)
		# 变体 A/B：东端树根闭锁封堵墙
		_add_box(g, "HollowEastBlockedRootWall",
			Vector3(25.35, 5.55, 16.0), Vector3(wall_t, 2.50, 2.60), _mat_bark, true, false)
	else:
		# 变体 C (C_SnappedLogHollow)：顶盖前半段保留，后半段切开暴露东崖高位树根洞切出口！
		_add_box(g, "HollowTunnelRoofFront",
			Vector3(21.4, 7.08, 16.0), Vector3(2.8, wall_t, 3.66), _mat_bark, true, false)
		# 内部缓坡上行树根道 (从 Y=4.3 爬升至高位切出口 Y=7.9，直通 E2 东崖脊与树杈台)
		_build_root_ramp(g, "HollowHighExitRamp",
			Vector3(21.2, 4.25, 16.0), Vector3(25.4, 7.90, 16.0), 1.80)
		# 高位切出口边缘折断木茬与发光提灯指示
		_add_walkable_deck(g, "HollowHighExitLedge",
			Vector3(25.4, 7.95, 15.2), Vector3(2.4, 0.34, 2.6), _mat_ridge, _mat_moss)
		for k: int in range(4):
			var jag := MeshInstance3D.new()
			jag.name = "HollowCutoutSplinter_%d" % k
			var jbox := BoxMesh.new()
			jbox.size = Vector3(0.22, 0.95, 0.22)
			jag.mesh = jbox
			jag.material_override = _mat_ridge
			jag.position = Vector3(23.1 + float(k % 2) * 0.4, 7.45, 14.6 + float(k) * 0.85)
			jag.rotation = Vector3(0.32 * float(k - 1), 0.2, -0.45)
			g.add_child(jag)
		_build_storm_lantern_post(g, "HollowHighExitLantern", Vector3(24.5, 8.12, 14.3))

	# 洞口青苔拱眉与界碑标记
	_add_box(g, "HollowMouthMossArch", Vector3(20.05, 7.42, 16.0), Vector3(0.55, 0.24, 3.8), _mat_moss, false, false)
	_add_box(g, "HollowMouthBoundaryStone", Vector3(19.9, 4.72, 14.2), Vector3(0.34, 0.95, 0.28), _mat_stone, true, false)


# ==============================================================================
# 4. 南段水轮棘爪机房基座与外露铁拉索塔 (X = 21.5, Z = 28..34m，连 F24 铁索拉线)
# ==============================================================================
func _build_south_waterwheel_base_and_cable_tower(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "SouthWaterwheelBaseAndCableTower"
	parent.add_child(g)

	var is_flood: bool = (variant_mode == 1)

	# 峡谷崖壁深基础岩砌机座 (Y = -4.0 .. +4.0, X in [19.4..24.0], Z in [28.0..34.2])
	_add_box(g, "WaterwheelRockFoundation",
		Vector3(21.7, 0.0, 31.1), Vector3(4.6, 8.0, 6.2), _mat_rock, true, false)

	# 机房基座顶面操作平台 (E1 = +4.0m) — walkable
	_add_walkable_deck(g, "WaterwheelMachineBaseDeck",
		Vector3(21.7, 4.0, 31.1), Vector3(4.8, 0.30, 6.4), _mat_cobble, _mat_iron)
	_add_railing(g, "MachineBaseRailN", Vector3(19.4, 4.15, 28.0), Vector3(24.0, 4.15, 28.0), 1.05)
	_add_railing(g, "MachineBaseRailW", Vector3(19.4, 4.15, 28.0), Vector3(19.4, 4.15, 30.0), 1.05)

	# 铸铁棘爪地槽、黄铜棘轮与立式过水轮 (悬于峡谷侧 X = 19.25, Z = 31.0)
	_add_box(g, "CastIronRatchetSlot", Vector3(20.9, 4.18, 31.0), Vector3(2.4, 0.14, 1.35), _mat_iron, false, false)
	_add_cylinder(g, "WaterwheelMainShaft",
		Vector3(20.4, 4.95, 31.0), 0.16, 3.0, _mat_iron, Vector3(0.0, 0.0, PI * 0.5), true)
	# 棘轮盘与制动棘爪
	_add_cylinder(g, "BrassRatchetGear",
		Vector3(21.4, 4.95, 31.0), 0.72, 0.24, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), true)
	_add_strut(g, "RatchetPawlArm", Vector3(21.4, 5.75, 31.65), Vector3(21.4, 5.55, 30.85), 0.14, _mat_iron)

	# 悬空大型水轮轮框与木叶片 (X = 19.15, Y = 4.95, Z = 31.0, 直径 3.6m)
	_add_torus(g, "WaterwheelRimOuter", Vector3(19.15, 4.95, 31.0), 1.55, 1.80, _mat_iron, Vector3(0.0, 0.0, PI * 0.5))
	for k: int in range(8):
		var ang: float = float(k) * PI * 0.25
		var paddle := MeshInstance3D.new()
		paddle.name = "WaterwheelPaddle_%d" % k
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.68, 0.12, 3.45)
		paddle.mesh = pbox
		paddle.material_override = _mat_bark if (k % 2 == 0) else _mat_iron
		paddle.position = Vector3(19.15, 4.95, 31.0)
		paddle.rotation = Vector3(ang, 0.0, 0.0)
		g.add_child(paddle)

	# 变体 B：山洪冲刷水轮的激流引水槽水体 (禁用阴影)
	if is_flood:
		_add_box(g, "WaterwheelTorrentFlume",
			Vector3(19.15, 6.95, 31.0), Vector3(0.75, 0.35, 4.2), _mat_water, false, false, false)
		_add_cylinder(g, "WaterwheelSplashColumn",
			Vector3(19.15, 3.1, 31.0), 0.55, 5.2, _mat_water, Vector3.ZERO, false, false)

	# --------------------------------------------------------------------------
	# 外露铁拉索塔 (X = 21.5, Z = 33.1, Y = 4.15 .. 11.4m) — 连接 F24 铁索拉线
	# --------------------------------------------------------------------------
	var tower_x: float = 21.5
	var tower_z: float = 33.1
	var tower_top_y: float = 11.2

	# 4 根铸铁斜角塔腿与横撑
	var leg_offsets: Array[Vector2] = [
		Vector2(-0.95, -0.75), Vector2(0.95, -0.75),
		Vector2(-0.95, 0.75), Vector2(0.95, 0.75),
	]
	for li: int in range(leg_offsets.size()):
		var lo: Vector2 = leg_offsets[li]
		var b_pt := Vector3(tower_x + lo.x, 4.15, tower_z + lo.y)
		var t_pt := Vector3(tower_x + lo.x * 0.38, tower_top_y, tower_z + lo.y * 0.38)
		_add_strut(g, "CableTowerLeg_%d" % li, b_pt, t_pt, 0.18, _mat_iron)
	# 塔身三层横向箍框
	for hy: float in [6.2, 8.6, 11.1]:
		var scale_f: float = lerpf(1.0, 0.38, (hy - 4.15) / (tower_top_y - 4.15))
		_add_box(g, "CableTowerCollar_%.1f" % hy,
			Vector3(tower_x, hy, tower_z), Vector3(1.9 * scale_f, 0.18, 1.5 * scale_f), _mat_iron, true, false)

	# 塔顶黄铜滑轮鞍座与防风警示灯
	_add_torus(g, "TowerTopCableSheaveW",
		Vector3(tower_x - 0.32, tower_top_y + 0.35, tower_z), 0.24, 0.38, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))
	_add_torus(g, "TowerTopCableSheaveE",
		Vector3(tower_x + 0.32, tower_top_y + 0.35, tower_z), 0.24, 0.38, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))
	_build_storm_lantern_post(g, "CableTowerBeacon", Vector3(tower_x, tower_top_y + 0.1, tower_z))

	# 向南延伸至 F24 边界 (Z = 40.0m) 的双股粗铁拉索与斜向锚定背索
	_add_strut(g, "F24TensionCableW",
		Vector3(tower_x - 0.32, tower_top_y + 0.35, tower_z),
		Vector3(tower_x - 0.32, 9.6, 40.0), 0.06, _mat_iron)
	_add_strut(g, "F24TensionCableE",
		Vector3(tower_x + 0.32, tower_top_y + 0.35, tower_z),
		Vector3(tower_x + 0.32, 9.6, 40.0), 0.06, _mat_iron)
	# 向北连往水轮棘爪的传动张紧拉索
	_add_strut(g, "RatchetAnchorCable",
		Vector3(tower_x - 0.32, tower_top_y + 0.35, tower_z),
		Vector3(21.4, 5.2, 31.0), 0.055, _mat_iron)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _build_root_ramp(parent: Node3D, ramp_name: String, p0: Vector3, p1: Vector3, width: float) -> void:
	var diff: Vector3 = p1 - p0
	var horiz_len: float = Vector2(diff.x, diff.z).length()
	var total_len: float = diff.length()
	if total_len < 0.1:
		return
	var yaw: float = atan2(diff.x, diff.z)
	var pitch: float = atan2(diff.y, horiz_len)
	var center: Vector3 = (p0 + p1) * 0.5

	var mi := MeshInstance3D.new()
	mi.name = ramp_name
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.24, total_len)
	mi.mesh = bm
	mi.material_override = _mat_ridge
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
	shape.size = Vector3(width, 0.24, total_len)
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _add_walkable_deck(
	parent: Node3D,
	deck_name: String,
	center: Vector3,
	size: Vector3,
	main_mat: Material,
	edge_mat: Material
) -> void:
	_add_box(parent, deck_name, center, size, main_mat, true, true)
	_add_box(parent, deck_name + "_Trim",
		Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z),
		Vector3(size.x - 0.18, 0.024, size.z - 0.18), edge_mat, false, false)


func _add_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.07, _mat_ridge)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.05, _mat_bark)

	var posts: int = maxi(2, int(ceil(length / 1.8)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.08, height, 0.08), _mat_bark, false, false)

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


func _build_storm_lantern_post(parent: Node3D, lamp_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lamp_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "Post", Vector3(0.0, 0.85, 0.0), 0.05, 1.70, _mat_iron, Vector3.ZERO, false)
	var glow := MeshInstance3D.new()
	glow.name = "StormLanternGlow"
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	glow.mesh = sm
	glow.material_override = _mat_lantern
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
	mesh.radial_segments = 16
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
