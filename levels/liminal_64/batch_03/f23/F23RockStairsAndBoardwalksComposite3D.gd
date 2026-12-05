@tool
class_name F23RockStairsAndBoardwalksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F23 · 林下干涸峡谷与巨树倒木独木桥（S09-09，28×40×16m）SA-05 组合构件：
## 1. 上下游天然 18° 之字岩阶与碎石斜槽（北段 Z∈[2..10] 与南段 Z∈[30..38]，从 E-1=-4m 河床盘升至 E1=+4m / E2=+8m 崖顶林缘）；
## 2. 东崖高崖木栈道（Z=24..34, Y=4.0m 对接 M2）与西崖树根贴壁小径（倒木断口零跳跃迂回保底路径）；
## 3. 林业原木护栏（两端留 1.2m 缺口）、黄铜经纬仪基桩、白瓷界碑（M0–M2）与桥头 2250K 煤气风灯柱；
## 4. 三变体（A_Canonical / B_FlashFloodM2 / C_SnappedLogHollow），全量 F23Materials，真实碰撞（walkable 组）。

const F23MaterialsScript = preload("res://levels/liminal_64/batch_03/f23/F23Materials.gd")

@export_enum("A_Canonical", "B_FlashFloodM2", "C_SnappedLogHollow")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 28.0
const AREA_L := 40.0
const E_BED := -8.0
const E_RIVER := -4.0
const E0 := 0.0
const E1 := 4.0
const E2 := 8.0


func shape_key() -> Array:
	return [variant_mode]


func plan_kind() -> String:
	return "assembly"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(AREA_W, 0.0),
		Vector2(AREA_W, AREA_L),
		Vector2(0.0, AREA_L),
	])


func rebuild() -> void:
	_clear_generated_children()
	var root := Node3D.new()
	root.name = "F23RockStairsAndBoardwalksRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_north_and_south_zigzag_rock_stairs(root)
	_build_east_cliff_high_boardwalk(root)
	_build_west_cliff_root_trail(root)
	_build_survey_stakes_boundary_stones_and_lanterns(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F23Materials，可走面入 walkable 组）
# =============================================================================

func _add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	walkable: bool = false,
	cast_shadow: bool = true,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)

	if walkable:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.position = pos
		if rot_deg != Vector3.ZERO:
			body.rotation_degrees = rot_deg
		body.add_to_group("walkable")
		body.set_meta(GENERATED_META, true)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		parent.add_child(body)
	return mi


func _add_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)
	return mi


func _add_segment_cyl(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	radius: float,
	mat: Material
) -> void:
	var delta := p1 - p0
	var length := delta.length()
	if length < 0.05:
		return
	var mid := (p0 + p1) * 0.5
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = mid
	var up := delta.normalized()
	var basis := Basis.IDENTITY
	if absf(up.dot(Vector3.UP)) > 0.999:
		basis = Basis.IDENTITY if up.y > 0.0 else Basis(Vector3.RIGHT, PI)
	else:
		var axis := Vector3.UP.cross(up).normalized()
		var angle := acos(clampf(Vector3.UP.dot(up), -1.0, 1.0))
		basis = Basis(axis, angle)
	mi.basis = basis
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)


func _add_forestry_log_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.02,
	end_gap: float = 1.20
) -> void:
	## 林业原木护栏：两端各留 1.2m 缺口（便于自然进出与零卡阻转折）
	var bark := F23MaterialsScript.dark_giant_bark()
	var iron := F23MaterialsScript.cast_iron_slot()
	var delta := p1 - p0
	var total_len := delta.length()
	if total_len < end_gap * 2.0 + 0.6:
		# 较短段仅保留居中段
		if total_len < 0.8:
			return
		end_gap = minf(end_gap, total_len * 0.22)

	var dir := delta.normalized()
	var s0 := p0 + dir * end_gap
	var s1 := p1 - dir * end_gap
	var seg_len := (s1 - s0).length()
	if seg_len < 0.3:
		return

	var posts := maxi(2, int(ceil(seg_len / 2.0)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := s0.lerp(s1, t)
		_add_cyl(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), 0.068, height + 0.08, bark)
		_add_cyl(parent, "%s_IronBand_%d" % [node_name, i], pt + Vector3(0.0, height - 0.08, 0.0), 0.074, 0.06, iron)

	_add_segment_cyl(parent, node_name + "_TopLog", s0 + Vector3(0.0, height, 0.0), s1 + Vector3(0.0, height, 0.0), 0.056, bark)
	_add_segment_cyl(parent, node_name + "_MidLog", s0 + Vector3(0.0, height * 0.52, 0.0), s1 + Vector3(0.0, height * 0.52, 0.0), 0.044, bark)


func _add_rock_terrace(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	base_y: float = E_BED
) -> void:
	## 实心岩台平台（干砌毛石底座落地至 base_y，顶面砾石 walkable + 深绿湿苔边 + 去皮泛白踩痕）
	var rock := F23MaterialsScript.wet_canyon_rock()
	var cobble := F23MaterialsScript.cobble_riverbed()
	var pale := F23MaterialsScript.debarked_pale_ridge()
	var moss := F23MaterialsScript.wet_green_moss()

	var top_thick := 0.24
	_add_box(
		parent,
		node_name + "_Top",
		Vector3(center_top.x, center_top.y - top_thick * 0.5, center_top.z),
		Vector3(size_xz.x, top_thick, size_xz.y),
		cobble,
		true
	)
	var rock_h := maxf(0.5, center_top.y - top_thick - base_y)
	_add_box(
		parent,
		node_name + "_RockBase",
		Vector3(center_top.x, base_y + rock_h * 0.5, center_top.z),
		Vector3(size_xz.x - 0.06, rock_h, size_xz.y - 0.06),
		rock,
		false
	)
	# 28mm 泛白鹅卵石/去皮木压边与湿苔衬边
	_add_box(
		parent,
		node_name + "_PaleBorder",
		Vector3(center_top.x, center_top.y - 0.014, center_top.z),
		Vector3(size_xz.x + 0.04, 0.028, size_xz.y + 0.04),
		pale,
		false
	)
	_add_box(
		parent,
		node_name + "_MossTrim",
		Vector3(center_top.x, center_top.y - 0.14, center_top.z),
		Vector3(size_xz.x + 0.08, 0.18, size_xz.y + 0.08),
		moss,
		false
	)


func _add_rock_ramp_x(
	parent: Node3D,
	node_name: String,
	z_center: float,
	width_z: float,
	x_start: float,
	y_start: float,
	x_end: float,
	y_end: float,
	with_gravel_chute: bool = false,
	rail_north: bool = false,
	rail_south: bool = false
) -> void:
	## 沿 X 轴盘升的 18° 天然岩阶斜坡（平滑 walkable Clip + 视觉岩阶横纹 + 实心湿岩挡土基座）
	var rock := F23MaterialsScript.wet_canyon_rock()
	var cobble := F23MaterialsScript.cobble_riverbed()
	var pale := F23MaterialsScript.debarked_pale_ridge()
	var moss := F23MaterialsScript.wet_green_moss()

	var dx := x_end - x_start
	var dy := y_end - y_start
	var run := absf(dx)
	var slope_len := sqrt(run * run + dy * dy)
	# 绕 Z 轴旋转：dx > 0 时 dy > 0 需正 roll（+X 端抬升）；dx < 0 时 dy > 0 需负 roll（-X 端抬升）
	var roll_rad := atan2(dy, dx)
	var roll_deg := rad_to_deg(roll_rad)
	var mid := Vector3((x_start + x_end) * 0.5, (y_start + y_end) * 0.5, z_center)
	var thick := 0.28
	var normal_down := Vector3(sin(roll_rad), -cos(roll_rad), 0.0)

	# 主平滑斜坡（walkable）
	_add_box(
		parent,
		node_name + "_Slab",
		mid + normal_down * (thick * 0.5),
		Vector3(slope_len, thick, width_z),
		cobble,
		true,
		true,
		Vector3(0.0, 0.0, roll_deg)
	)
	# 中央浅白鹅卵石冲刷踩痕带
	_add_box(
		parent,
		node_name + "_PaleTrail",
		mid - normal_down * 0.012,
		Vector3(slope_len - 0.2, 0.024, 0.42),
		pale,
		false,
		true,
		Vector3(0.0, 0.0, roll_deg)
	)
	# 两侧深绿湿苔护边
	for sz: float in [-1.0, 1.0]:
		_add_box(
			parent,
			"%s_MossEdge_%s" % [node_name, "S" if sz > 0.0 else "N"],
			Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.10)) - normal_down * 0.014,
			Vector3(slope_len, 0.04, 0.18),
			moss,
			false,
			true,
			Vector3(0.0, 0.0, roll_deg)
		)

	# 视觉石阶横槛（不破坏平滑碰撞）
	var step_count := int(floor(slope_len / 0.85))
	for i: int in range(1, step_count):
		var t := float(i) / float(step_count)
		var sp := Vector3(lerpf(x_start, x_end, t), lerpf(y_start, y_end, t), z_center)
		_add_box(
			parent,
			"%s_RockStep_%d" % [node_name, i],
			sp + Vector3(0.0, 0.012, 0.0),
			Vector3(0.14, 0.024, width_z - 0.24),
			pale if (i % 4 == 0) else rock,
			false
		)

	# 实心阶梯状湿岩挡土墙基座（落地至 E_BED=-8m，杜绝悬空）
	var segs := 6
	var seg_w := run / float(segs)
	for i: int in range(segs):
		var t_mid := (float(i) + 0.5) / float(segs)
		var top_y := lerpf(y_start, y_end, t_mid) - 0.28
		var h := maxf(0.4, top_y - E_BED)
		_add_box(
			parent,
			"%s_RetainingWall_%d" % [node_name, i],
			Vector3(lerpf(x_start, x_end, t_mid), E_BED + h * 0.5, z_center),
			Vector3(seg_w + 0.08, h, width_z - 0.06),
			rock,
			false
		)

	# 伴随碎石斜槽（天然崩积砾石坡，视觉延伸）
	if with_gravel_chute:
		var chute_z := z_center + (1.15 if z_center < 20.0 else -1.15)
		_add_box(
			parent,
			node_name + "_GravelChute",
			Vector3(mid.x, mid.y - 0.30, chute_z),
			Vector3(slope_len * 0.92, 0.48, 1.05),
			cobble,
			false,
			true,
			Vector3(0.0, 0.0, roll_deg)
		)

	# 原木护栏（两端留 1.2m 缺口）
	if rail_north:
		_add_forestry_log_railing(
			parent,
			node_name + "_RailN",
			Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.08),
			Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.08),
			1.02,
			1.20
		)
	if rail_south:
		_add_forestry_log_railing(
			parent,
			node_name + "_RailS",
			Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.08),
			Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.08),
			1.02,
			1.20
		)


# =============================================================================
# 1. 上下游天然 18° 之字岩阶与碎石斜槽（北段 Z∈[2..10] / 南段 Z∈[30..38]）
# =============================================================================

func _build_north_and_south_zigzag_rock_stairs(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ZigzagRockStairs_18Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	# 单段 run = 12.4m, dy = 4.0m => atan(4.0 / 12.4) = 17.88° (严格 <= 18° <= 28°)
	# ---- A. 北段（上游）Z in [2.0..10.0]：从 E-1(-4m) 盘升至 E1(+4m) 西崖与 E2(+8m) 东崖林缘 ----
	# Leg 1: E-1(-4m) -> E0(0m)，z=8.8，x: 13.8 -> 26.2（配碎石斜槽）
	_add_rock_ramp_x(grp, "NorthZigzag_Leg1_Em1_E0", 8.8, 1.8, 13.8, E_RIVER, 26.2, E0, true, false, true)
	_add_rock_terrace(grp, "NorthZigzag_LandingE0_East", Vector3(26.2, E0, 7.6), Vector2(3.2, 4.2))
	# Leg 2: E0(0m) -> E1(+4m)，z=6.3，x: 24.8 -> 12.4（抵达西崖 E1 平台，对接西崖树根贴壁小径）
	_add_rock_ramp_x(grp, "NorthZigzag_Leg2_E0_E1", 6.3, 1.8, 24.8, E0, 12.4, E1, false, false, true)
	_add_rock_terrace(grp, "NorthZigzag_LandingE1_West", Vector3(9.4, E1, 5.2), Vector2(6.4, 4.2))
	# Leg 3: E1(+4m) -> E2(+8m)，z=3.6，x: 11.4 -> 23.8（盘升至东崖顶 E2=+8m 林缘）
	_add_rock_ramp_x(grp, "NorthZigzag_Leg3_E1_E2", 3.6, 1.7, 11.4, E1, 23.8, E2, false, false, true)
	_add_rock_terrace(grp, "NorthZigzag_RimE2_East", Vector3(25.6, E2, 3.6), Vector2(4.0, 3.6))

	# ---- B. 南段（下游）Z in [30.0..38.0]：从 E-1(-4m) 盘升至 E1(+4m) 东崖栈道与 E2(+8m) 西崖林缘 ----
	# Leg 1: E-1(-4m) -> E0(0m)，z=31.2，x: 14.2 -> 1.8（配碎石斜槽）
	_add_rock_ramp_x(grp, "SouthZigzag_Leg1_Em1_E0", 31.2, 1.8, 14.2, E_RIVER, 1.8, E0, true, true, false)
	_add_rock_terrace(grp, "SouthZigzag_LandingE0_West", Vector3(1.8, E0, 32.4), Vector2(3.2, 4.2))
	# Leg 2: E0(0m) -> E1(+4m)，z=33.7，x: 3.2 -> 15.6（抵达东崖 E1 平台，直连东崖高崖木栈道 Z=24..34）
	_add_rock_ramp_x(grp, "SouthZigzag_Leg2_E0_E1", 33.7, 1.8, 3.2, E0, 15.6, E1, false, true, false)
	_add_rock_terrace(grp, "SouthZigzag_LandingE1_East", Vector3(18.6, E1, 34.4), Vector2(6.4, 3.6))
	# Leg 3: E1(+4m) -> E2(+8m)，z=36.4，x: 16.6 -> 4.2（盘升至西崖顶 E2=+8m 林缘）
	_add_rock_ramp_x(grp, "SouthZigzag_Leg3_E1_E2", 36.4, 1.7, 16.6, E1, 4.2, E2, false, true, false)
	_add_rock_terrace(grp, "SouthZigzag_RimE2_West", Vector3(2.4, E2, 36.4), Vector2(4.0, 3.6))

	# 河床中央干涸鹅卵石步道（E-1=-4.0m，Z in [8.8..31.2]，连接南北两座 18° 岩阶底端）
	_add_box(
		grp,
		"RiverbedCobblePath_Em1",
		Vector3(14.0, E_RIVER - 0.15, 20.0),
		Vector3(6.4, 0.30, 23.6),
		F23MaterialsScript.cobble_riverbed(),
		true
	)


# =============================================================================
# 2. 东崖高崖木栈道（Z=24..34, Y=4.0m 对接 M2，并向北延展衔接 M0/M1）
# =============================================================================

func _build_east_cliff_high_boardwalk(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "EastCliffHighBoardwalk_E1"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var bark := F23MaterialsScript.dark_giant_bark()
	var pale := F23MaterialsScript.debarked_pale_ridge()
	var rock := F23MaterialsScript.wet_canyon_rock()
	var iron := F23MaterialsScript.cast_iron_slot()

	# 主段：Z in [24.0..34.0], Y = 4.0m, X in [19.4..21.8]（宽 2.4m，精准对接 M2(z=28) 与南岩阶 E1）
	# 同时向北延伸至 Z in [12.0..24.0] 贯通 M0(z=14) 与 M1(z=20)
	var sections: Array[Array] = [
		["MainM2Section", 29.0, 10.0],
		["NorthM0M1Extension", 18.0, 12.0],
	]
	for sec: Array in sections:
		var tag: String = sec[0]
		var zc: float = sec[1]
		var zlen: float = sec[2]

		# 主原木栈道板（walkable）
		_add_box(grp, "EastBoardwalk_%s_Deck" % tag, Vector3(20.6, E1 - 0.12, zc), Vector3(2.4, 0.24, zlen), bark, true)
		# 去皮泛白中央踩脊（28mm 倒角亮边）
		_add_box(grp, "EastBoardwalk_%s_PaleRidge" % tag, Vector3(20.6, E1 + 0.014, zc), Vector3(0.68, 0.028, zlen - 0.1), pale, false)
		# 下嵌双纵原木主梁
		for sx: float in [-0.95, 0.95]:
			_add_box(grp, "EastBoardwalk_%s_Beam_%s" % [tag, "E" if sx > 0.0 else "W"], Vector3(20.6 + sx, E1 - 0.42, zc), Vector3(0.24, 0.36, zlen), bark, false)

	# 沿崖壁每 2.8m 设原木斜撑与落地崖柱（锚入东崖湿岩壁，杜绝悬空）
	for iz: int in range(9):
		var pz := 12.6 + float(iz) * 2.65
		_add_cyl(grp, "EastBoardwalk_KneeStrut_%d" % iz, Vector3(20.6, E1 - 1.35, pz), 0.13, 2.8, bark, Vector3(0.0, 0.0, 36.0))
		_add_box(grp, "EastBoardwalk_RockCorbel_%d" % iz, Vector3(21.7, E1 - 2.35, pz), Vector3(0.85, 0.75, 0.65), rock, false)
		_add_cyl(grp, "EastBoardwalk_IronClamp_%d" % iz, Vector3(19.7, E1 - 0.42, pz), 0.15, 0.12, iron)

	# 东崖栈道西侧林业原木护栏：在 M0(14)、M1(20)、M2(28) 及两端留 1.2m 缺口
	_add_forestry_log_railing(grp, "EastBoardwalk_Rail_North", Vector3(19.48, E1, 14.6), Vector3(19.48, E1, 19.4), 1.02, 1.20)
	_add_forestry_log_railing(grp, "EastBoardwalk_Rail_Mid", Vector3(19.48, E1, 20.6), Vector3(19.48, E1, 27.4), 1.02, 1.20)
	_add_forestry_log_railing(grp, "EastBoardwalk_Rail_South", Vector3(19.48, E1, 28.6), Vector3(19.48, E1, 34.0), 1.02, 1.20)


# =============================================================================
# 3. 西崖树根贴壁小径（倒木断口旁零跳跃迂回保底路径，Y=4.0m）
# =============================================================================

func _build_west_cliff_root_trail(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WestCliffRootTrail_E1"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var rock := F23MaterialsScript.wet_canyon_rock()
	var bark := F23MaterialsScript.dark_giant_bark()
	var pale := F23MaterialsScript.debarked_pale_ridge()
	var moss := F23MaterialsScript.wet_green_moss()
	var pine := F23MaterialsScript.pine_canopy_needle()

	# 贯通北岩阶 E1(z=7.0) -> M0(14) -> M1(20) -> M2(28) -> 南岸连接段(z=32.5)，X in [6.2..8.4]
	_add_box(grp, "WestRootTrail_WalkSlab", Vector3(7.3, E1 - 0.14, 19.75), Vector3(2.2, 0.28, 25.5), rock, true)
	# 实心崖壁岩基座落地至河床
	_add_box(grp, "WestRootTrail_RockUnder", Vector3(6.8, E1 - 4.28, 19.75), Vector3(3.1, 8.0, 25.5), rock, false)
	# 中央去皮泛白踩痕与外缘深绿湿苔
	_add_box(grp, "WestRootTrail_PaleStrip", Vector3(7.35, E1 + 0.014, 19.75), Vector3(0.58, 0.028, 25.2), pale, false)
	_add_box(grp, "WestRootTrail_MossLip", Vector3(8.28, E1 + 0.02, 19.75), Vector3(0.24, 0.06, 25.4), moss, false)

	# 贴壁盘结巨树树根拱筋与林缘蕨丛（增强自然林下峡谷辨识度）
	for iz: int in range(10):
		var rz := 8.2 + float(iz) * 2.55
		_add_cyl(grp, "WestCliff_RootRib_%d" % iz, Vector3(6.25, E1 + 0.55, rz), 0.16, 2.2, bark, Vector3(16.0, 0.0, -24.0))
		_add_box(grp, "WestCliff_FernTuft_%d" % iz, Vector3(6.15, E1 + 0.25, rz + 0.8), Vector3(0.55, 0.42, 0.72), pine, false)

	# 西崖小径峡谷侧林业原木护栏（两端及 M0/M1/M2 留 1.2m 缺口）
	_add_forestry_log_railing(grp, "WestRootTrail_Rail_N", Vector3(8.32, E1, 7.2), Vector3(8.32, E1, 13.4), 1.02, 1.20)
	_add_forestry_log_railing(grp, "WestRootTrail_Rail_M1", Vector3(8.32, E1, 14.6), Vector3(8.32, E1, 19.4), 1.02, 1.20)
	_add_forestry_log_railing(grp, "WestRootTrail_Rail_M2", Vector3(8.32, E1, 20.6), Vector3(8.32, E1, 27.4), 1.02, 1.20)
	_add_forestry_log_railing(grp, "WestRootTrail_Rail_S", Vector3(8.32, E1, 28.6), Vector3(8.32, E1, 32.4), 1.02, 1.20)


# =============================================================================
# 4. 黄铜经纬仪基桩、白瓷界碑（M0–M2）与桥头 2250K 煤气风灯柱
# =============================================================================

func _build_survey_stakes_boundary_stones_and_lanterns(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SurveyStakesBoundaryStonesAndLanterns"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var bark := F23MaterialsScript.dark_giant_bark()
	var brass := F23MaterialsScript.brass_survey_stake()
	var porcelain := F23MaterialsScript.porcelain_boundary_stone()
	var iron := F23MaterialsScript.cast_iron_slot()
	var glow := F23MaterialsScript.storm_lantern_glow()

	# M0(Z=14), M1(Z=20), M2(Z=28) 东西桥头白瓷林业界碑 + 桥头煤气风灯柱
	var stations: Array[Array] = [
		["M0", 14.0],
		["M1", 20.0],
		["M2", 28.0],
	]
	for st: Array in stations:
		var m_tag: String = st[0]
		var mz: float = st[1]
		for side: float in [-1.0, 1.0]:
			var s_tag := "W" if side < 0.0 else "E"
			var bx := 8.15 if side < 0.0 else 19.65

			# 白瓷界碑（暗树皮基座 + 白瓷碑身 + 黄铜刻标环）
			_add_box(grp, "BoundaryStone_%s_%s_Base" % [m_tag, s_tag], Vector3(bx, E1 + 0.18, mz - 1.15), Vector3(0.42, 0.36, 0.42), bark, false)
			_add_box(grp, "BoundaryStone_%s_%s_Body" % [m_tag, s_tag], Vector3(bx, E1 + 0.72, mz - 1.15), Vector3(0.30, 0.76, 0.24), porcelain, false)
			_add_box(grp, "BoundaryStone_%s_%s_Band" % [m_tag, s_tag], Vector3(bx, E1 + 0.96, mz - 1.15), Vector3(0.32, 0.08, 0.26), brass, false)

			# 桥头 2250K 煤气风灯柱
			_add_cyl(grp, "LanternPost_%s_%s" % [m_tag, s_tag], Vector3(bx, E1 + 1.15, mz + 1.15), 0.075, 2.3, bark)
			_add_cyl(grp, "LanternCollar_%s_%s" % [m_tag, s_tag], Vector3(bx, E1 + 2.28, mz + 1.15), 0.11, 0.08, iron)
			_add_box(grp, "LanternGlobe_%s_%s" % [m_tag, s_tag], Vector3(bx, E1 + 2.50, mz + 1.15), Vector3(0.24, 0.34, 0.24), glow, false, false)

	# 黄铜经纬仪基桩（布置于 M1 东西崖观测点及南北 E2 崖顶林缘）
	var survey_pts: Array[Vector3] = [
		Vector3(6.65, E1, 20.0),
		Vector3(21.35, E1, 20.0),
		Vector3(24.8, E2, 3.6),
		Vector3(3.2, E2, 36.4),
	]
	for idx: int in range(survey_pts.size()):
		var pt := survey_pts[idx]
		_add_cyl(grp, "SurveyStake_%d_Shaft" % idx, pt + Vector3(0.0, 0.58, 0.0), 0.07, 1.16, bark)
		_add_cyl(grp, "SurveyStake_%d_IronRing" % idx, pt + Vector3(0.0, 1.05, 0.0), 0.085, 0.09, iron)
		_add_cyl(grp, "SurveyStake_%d_BrassHead" % idx, pt + Vector3(0.0, 1.24, 0.0), 0.13, 0.14, brass)
		_add_box(grp, "SurveyStake_%d_Scope" % idx, pt + Vector3(0.0, 1.38, 0.0), Vector3(0.32, 0.09, 0.09), brass, false)


# =============================================================================
# 5. 三变体专属构筑（B_FlashFloodM2 / C_SnappedLogHollow）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var bark := F23MaterialsScript.dark_giant_bark()
	var pale := F23MaterialsScript.debarked_pale_ridge()
	var iron := F23MaterialsScript.cast_iron_slot()
	var glow := F23MaterialsScript.storm_lantern_glow()

	if variant_mode == 1:
		# B_FlashFloodM2：峡谷急流水面（y=-2.4m，cast_shadow=false）+ 避洪高架木鸭板 + M2 洪峰警示风灯
		var water := F23MaterialsScript.torrent_water()
		_add_box(grp, "FlashFloodTorrentWater", Vector3(14.0, -2.4, 20.0), Vector3(10.8, 0.08, 36.0), water, false, false)
		# 急流上方应急避洪木栈桥（y=-1.6m，确保即便落入河谷也能干脚走上南北 18° 岩阶）
		_add_box(grp, "FloodDuckboard_Walk", Vector3(14.0, -1.72, 20.0), Vector3(1.8, 0.22, 22.8), bark, true)
		_add_box(grp, "FloodDuckboard_PaleStrip", Vector3(14.0, -1.60, 20.0), Vector3(0.45, 0.02, 22.4), pale, false)
		for iz: int in range(7):
			var pz := 10.5 + float(iz) * 3.15
			_add_cyl(grp, "FloodDuckboard_Pile_%d" % iz, Vector3(14.0, -4.8, pz), 0.16, 6.2, bark)
		# M2 东崖桥头加高洪峰警示风灯
		_add_cyl(grp, "FlashFloodM2_BeaconPost", Vector3(19.65, E1 + 1.8, 28.0), 0.08, 3.6, iron)
		_add_box(grp, "FlashFloodM2_BeaconGlow", Vector3(19.65, E1 + 3.7, 28.0), Vector3(0.34, 0.42, 0.34), glow, false, false)

	elif variant_mode == 2:
		# C_SnappedLogHollow：断折巨树空心树干应急通道（Z=28.0m M2 处跨谷可走空心树腹 + 外露铁拉索）
		const Z_HOLLOW := 28.0
		# 空心倒木底槽走道（walkable，X: 8.2..19.6，宽 1.7m，Y=E1）
		_add_box(grp, "HollowLog_Floor", Vector3(13.9, E1 - 0.16, Z_HOLLOW), Vector3(11.6, 0.32, 1.75), bark, true)
		_add_box(grp, "HollowLog_PaleFloorRidge", Vector3(13.9, E1 + 0.012, Z_HOLLOW), Vector3(11.4, 0.024, 0.56), pale, false)
		# 空心树干左右弧形树皮侧壁与顶壳（净高 2.2m，玩家可顺畅穿越）
		for sz: float in [-1.0, 1.0]:
			_add_box(grp, "HollowLog_Wall_%s" % ("S" if sz > 0.0 else "N"), Vector3(13.9, E1 + 1.05, Z_HOLLOW + sz * 0.92), Vector3(11.2, 2.1, 0.24), bark, false)
		_add_box(grp, "HollowLog_RoofShell", Vector3(13.9, E1 + 2.18, Z_HOLLOW), Vector3(10.8, 0.28, 2.05), bark, false)
		# 外露铸铁加固拉索与铁箍
		for ix: int in range(4):
			var rx := 9.8 + float(ix) * 2.75
			_add_box(grp, "HollowLog_IronHoop_%d" % ix, Vector3(rx, E1 + 1.05, Z_HOLLOW), Vector3(0.14, 2.55, 2.20), iron, false)
		# 树腹内悬风灯
		_add_box(grp, "HollowLog_InnerLantern", Vector3(13.9, E1 + 1.88, Z_HOLLOW), Vector3(0.24, 0.28, 0.24), glow, false, false)
