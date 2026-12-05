@tool
class_name F31ZeroSoftLockSpiralRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F31 · 多层交错地下圣堂与重力井（S04-07，24×24×24m）SA-05 全高螺旋缓坡与防软锁短接坡复合体：
## 1. 井外石壁常驻全高 19° 螺旋缓坡（18.43°）：沿外圈步廊（中心线 4.8 / 19.2）盘旋贯通 E-4(-16m)→E-3→E-2→E-1→E0→E1→E2(+8m)，实心底部封堵；
## 2. 交错半层 25° 短接石坡（24.94°）：连接东西/南北 2.0m 半层错位楼板与各层跨井石桥入口，带磨白石灰岩防滑缘；
## 3. 西北角忏悔室返底暗梯折返道（25.46°，X∈[0.8..3.4]）：形成独立垂直闭环；
## 4. 三变体（A_CanonicalGravitySanctum / B_OpticWaterStepV3 / C_FrozenPressureLockV1），全量 F31Mats，真实碰撞（walkable 组）。

const F31Mats = preload("res://levels/liminal_64/batch_04/f31/F31Materials.gd")

@export_enum("A_CanonicalGravitySanctum", "B_OpticWaterStepV3", "C_FrozenPressureLockV1")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 24.0
const AREA_L := 24.0
const E_M4 := -16.0
const E_M3 := -12.0
const E_M2 := -8.0
const E_M1 := -4.0
const E0 := 0.0
const E1 := 4.0
const E2 := 8.0

const RING_LO := 4.8
const RING_HI := 19.2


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
	root.name = "F31ZeroSoftLockSpiralRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_well_bottom_floor_and_full_height_spiral_ramps(root)
	_build_staggered_half_level_25deg_connector_ramps(root)
	_build_nw_confessional_hidden_return_stair(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F31Mats，可走面入 walkable 组，实心底部封堵）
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


func _add_iron_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.05
) -> void:
	var iron := F31Mats.dark_wrought_iron_grille()
	var brass := F31Mats.brass_lock_wheel()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.8)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.065, height, 0.065), iron, false)
	_add_segment_cyl(parent, node_name + "_BrassRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.032, brass)
	_add_segment_cyl(parent, node_name + "_MidBar", p0 + Vector3(0.0, height * 0.50, 0.0), p1 + Vector3(0.0, height * 0.50, 0.0), 0.022, iron)


func _add_stone_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	soffit_depth: float = 0.72
) -> void:
	## 磨光暖灰石板平台（walkable）+ 磨白石灰岩防滑缘 + 实心罗马风石灰岩底部封堵
	var flag := F31Mats.polished_warm_gray_flagstone()
	var edge := F31Mats.pale_limestone_well_edge()
	var pier := F31Mats.damp_limestone_pier()
	var thick := 0.26

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), flag, true)
	_add_box(parent, node_name + "_PaleEdge", Vector3(center_top.x, center_top.y - 0.014, center_top.z), Vector3(size_xz.x + 0.04, 0.028, size_xz.y + 0.04), edge, false)
	if soffit_depth > 0.05:
		_add_box(parent, node_name + "_SolidSoffit", Vector3(center_top.x, center_top.y - thick - soffit_depth * 0.5, center_top.z), Vector3(size_xz.x - 0.08, soffit_depth, size_xz.y - 0.08), pier, false)


func _add_stone_ramp_x(
	parent: Node3D,
	node_name: String,
	z_center: float,
	width_z: float,
	x_start: float,
	y_start: float,
	x_end: float,
	y_end: float,
	rail_north: bool = true,
	rail_south: bool = true,
	soffit_depth: float = 0.78
) -> void:
	var flag := F31Mats.polished_warm_gray_flagstone()
	var edge := F31Mats.pale_limestone_well_edge()
	var pier := F31Mats.damp_limestone_pier()

	var dx := x_end - x_start
	var dy := y_end - y_start
	var run := absf(dx)
	var slope_len := sqrt(run * run + dy * dy)
	var roll_rad := atan2(dy, dx)
	var roll_deg := rad_to_deg(roll_rad)
	var mid := Vector3((x_start + x_end) * 0.5, (y_start + y_end) * 0.5, z_center)
	var thick := 0.26
	var normal_down := Vector3(sin(roll_rad), -cos(roll_rad), 0.0)

	# 主石板坡面（walkable 平滑 Clip）
	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(slope_len, thick, width_z), flag, true, true, Vector3(0.0, 0.0, roll_deg))
	# 实心石拱腹底部封堵（杜绝悬空薄片）
	_add_box(parent, node_name + "_SolidSoffit", mid + normal_down * (thick + soffit_depth * 0.5), Vector3(slope_len, soffit_depth, width_z - 0.12), pier, false, true, Vector3(0.0, 0.0, roll_deg))
	# 磨白浅石灰岩防滑边沿
	for sz: float in [-1.0, 1.0]:
		_add_box(parent, "%s_PaleEdge_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.06)) - normal_down * 0.014, Vector3(slope_len, 0.028, 0.12), edge, false, true, Vector3(0.0, 0.0, roll_deg))

	if rail_north:
		_add_iron_railing(parent, node_name + "_RailN", Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.07), Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.07))
	if rail_south:
		_add_iron_railing(parent, node_name + "_RailS", Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.07), Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.07))


func _add_stone_ramp_z(
	parent: Node3D,
	node_name: String,
	x_center: float,
	width_x: float,
	z_start: float,
	y_start: float,
	z_end: float,
	y_end: float,
	rail_west: bool = true,
	rail_east: bool = true,
	soffit_depth: float = 0.78
) -> void:
	var flag := F31Mats.polished_warm_gray_flagstone()
	var edge := F31Mats.pale_limestone_well_edge()
	var pier := F31Mats.damp_limestone_pier()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)
	var thick := 0.26
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(width_x, thick, slope_len), flag, true, true, Vector3(pitch_deg, 0.0, 0.0))
	_add_box(parent, node_name + "_SolidSoffit", mid + normal_down * (thick + soffit_depth * 0.5), Vector3(width_x - 0.12, soffit_depth, slope_len), pier, false, true, Vector3(pitch_deg, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, "%s_PaleEdge_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.06), mid.y, mid.z) - normal_down * 0.014, Vector3(0.12, 0.028, slope_len), edge, false, true, Vector3(pitch_deg, 0.0, 0.0))

	if rail_west:
		_add_iron_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.07, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.07, y_end, z_end))
	if rail_east:
		_add_iron_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.07, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.07, y_end, z_end))


func _add_sanctum_candle_and_dial(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var iron := F31Mats.dark_wrought_iron_grille()
	var brass := F31Mats.brass_lock_wheel()
	var dial := F31Mats.white_porcelain_dial()
	var candle := F31Mats.warm_gas_candle_glass()

	_add_cyl(parent, node_name + "_Stand", pos + Vector3(0.0, 0.95, 0.0), 0.065, 1.9, iron)
	_add_box(parent, node_name + "_Candle", pos + Vector3(0.0, 2.04, 0.0), Vector3(0.20, 0.28, 0.20), candle, false, false)
	_add_cyl(parent, node_name + "_DialRim", pos + Vector3(0.0, 1.42, 0.10), 0.18, 0.05, brass, Vector3(90.0, 0.0, 0.0))
	_add_cyl(parent, node_name + "_DialFace", pos + Vector3(0.0, 1.42, 0.12), 0.14, 0.04, dial, Vector3(90.0, 0.0, 0.0))


# =============================================================================
# 1. 井底圣坛实心底板 + 井外石壁常驻全高 19° 螺旋缓坡（E-4 → E2）
# =============================================================================

func _build_well_bottom_floor_and_full_height_spiral_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FullHeightSpiralRamps_19Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var pier := F31Mats.damp_limestone_pier()
	var copper := F31Mats.red_copper_pressure_pipe()

	# 1) E-4(-16.0m) 井底圣坛实心石板底坪（walkable，任何坠井玩家均可直接步出至西南起坡台）
	_add_stone_deck(grp, "GravityWellBottomFloor_Em4", Vector3(12.0, E_M4, 12.0), Vector2(16.8, 16.8), 1.0)
	# 井底红铜高压气管环
	for side: float in [-1.0, 1.0]:
		_add_cyl(grp, "BottomCopperPipe_X_%s" % ("S" if side > 0.0 else "N"), Vector3(12.0, E_M4 + 0.45, 12.0 + side * 4.4), 0.18, 8.8, copper, Vector3(0.0, 0.0, 90.0))
		_add_cyl(grp, "BottomCopperPipe_Z_%s" % ("E" if side > 0.0 else "W"), Vector3(12.0 + side * 4.4, E_M4 + 0.45, 12.0), 0.18, 8.8, copper, Vector3(90.0, 0.0, 0.0))

	# 2) 外圈四角通高罗马风石灰岩承重角柱（锚固全高螺旋缓坡）
	for cx: float in [RING_LO, RING_HI]:
		for cz: float in [RING_LO, RING_HI]:
			var off_x: float = -1.45 if cx < 12.0 else 1.45
			var off_z: float = -1.45 if cz < 12.0 else 1.45
			_add_box(grp, "SpiralCornerPier_%d_%d" % [int(cx), int(cz)], Vector3(cx + off_x, -4.0, cz + off_z), Vector3(0.75, 24.4, 0.75), pier, false)

	# 3) 6 段连续 18.43°（~19° <= 28°）螺旋缓坡（run = 12.0m, dy = 4.0m，绕中央重力井 1.5 周直达 E2=+8m）：
	# 起点 SW(4.8, -16, 19.2) -> SE(19.2, -12, 19.2) -> NE(19.2, -8, 4.8) -> NW(4.8, -4, 4.8)
	# -> SW(4.8, 0, 19.2) -> SE(19.2, +4, 19.2) -> NE(19.2, +8, 4.8)
	_add_stone_deck(grp, "SpiralCorner_SW_Em4", Vector3(RING_LO, E_M4, RING_HI), Vector2(3.2, 3.2), 0.8)
	_add_stone_ramp_x(grp, "SpiralLeg0_South_Em4_Em3", RING_HI, 2.4, 6.0, E_M4, 18.0, E_M3, true, false)

	_add_stone_deck(grp, "SpiralCorner_SE_Em3", Vector3(RING_HI, E_M3, RING_HI), Vector2(3.2, 3.2), 0.8)
	_add_sanctum_candle_and_dial(grp, "SpiralMarker_Em3", Vector3(20.3, E_M3, 20.3))
	_add_stone_ramp_z(grp, "SpiralLeg1_East_Em3_Em2", RING_HI, 2.4, 18.0, E_M3, 6.0, E_M2, true, false)

	_add_stone_deck(grp, "SpiralCorner_NE_Em2", Vector3(RING_HI, E_M2, RING_LO), Vector2(3.2, 3.2), 0.8)
	_add_sanctum_candle_and_dial(grp, "SpiralMarker_Em2", Vector3(20.3, E_M2, 3.7))
	_add_stone_ramp_x(grp, "SpiralLeg2_North_Em2_Em1", RING_LO, 2.4, 18.0, E_M2, 6.0, E_M1, false, true)

	_add_stone_deck(grp, "SpiralCorner_NW_Em1", Vector3(RING_LO, E_M1, RING_LO), Vector2(3.2, 3.2), 0.8)
	_add_sanctum_candle_and_dial(grp, "SpiralMarker_Em1", Vector3(3.7, E_M1, 3.7))
	_add_stone_ramp_z(grp, "SpiralLeg3_West_Em1_E0", RING_LO, 2.4, 6.0, E_M1, 18.0, E0, false, true)

	_add_stone_deck(grp, "SpiralCorner_SW_E0", Vector3(RING_LO, E0, RING_HI), Vector2(3.2, 3.2), 0.8)
	_add_sanctum_candle_and_dial(grp, "SpiralMarker_E0", Vector3(3.7, E0, 20.3))
	_add_stone_ramp_x(grp, "SpiralLeg4_South_E0_E1", RING_HI, 2.4, 6.0, E0, 18.0, E1, true, false)

	_add_stone_deck(grp, "SpiralCorner_SE_E1", Vector3(RING_HI, E1, RING_HI), Vector2(3.2, 3.2), 0.8)
	_add_sanctum_candle_and_dial(grp, "SpiralMarker_E1", Vector3(20.3, E1, 20.3))
	_add_stone_ramp_z(grp, "SpiralLeg5_East_E1_E2", RING_HI, 2.4, 18.0, E1, 6.0, E2, true, false)

	# E2(+8.0m) 顶层全周环廊（闭合顶层四向步廊与天眼井沿）
	_add_stone_deck(grp, "TopRing_North_E2", Vector3(12.0, E2, RING_LO), Vector2(17.6, 2.6), 0.72)
	_add_stone_deck(grp, "TopRing_West_E2", Vector3(RING_LO, E2, 12.0), Vector2(2.6, 17.6), 0.72)
	_add_stone_deck(grp, "TopRing_South_E2", Vector3(12.0, E2, RING_HI), Vector2(17.6, 2.6), 0.72)
	_add_iron_railing(grp, "TopRing_WellRail_N", Vector3(6.2, E2, 6.1), Vector3(17.8, E2, 6.1))
	_add_iron_railing(grp, "TopRing_WellRail_W", Vector3(6.1, E2, 6.2), Vector3(6.1, E2, 17.8))
	_add_iron_railing(grp, "TopRing_WellRail_S", Vector3(6.2, E2, 17.9), Vector3(17.8, E2, 17.9))
	_add_sanctum_candle_and_dial(grp, "SpiralMarker_E2", Vector3(20.3, E2, 3.7))


# =============================================================================
# 2. 交错半层 25° 短接石坡（连接东西/南北 2.0m 错位楼板与跨井石桥入口）
# =============================================================================

func _build_staggered_half_level_25deg_connector_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "StaggeredHalfLevel25DegConnectors"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	# dy = 2.0m, run = 4.30m => atan(2.0 / 4.30) = 24.94° (严格 <= 25° <= 28°)
	# 在 E-3(-12), E-2(-8), E-1(-4), E0(0), E1(+4) 五个交错主层，构建井口桥头台与 2.0m 半层短接石坡
	var levels: Array[float] = [E_M3, E_M2, E_M1, E0, E1]
	for idx: int in range(levels.size()):
		var y_base: float = levels[idx]
		var y_half: float = y_base + 2.0
		var ltag := "L%d" % idx

		# 西侧主层井口桥头台（X: 6.0..8.1, Z: 10.2..13.8, y_base）
		_add_stone_deck(grp, "BridgeHead_W_%s" % ltag, Vector3(7.05, y_base, 12.0), Vector2(2.2, 3.6), 0.65)
		# 东侧主层井口桥头台（X: 15.9..18.0, Z: 10.2..13.8, y_base）
		_add_stone_deck(grp, "BridgeHead_E_%s" % ltag, Vector3(16.95, y_base, 12.0), Vector2(2.2, 3.6), 0.65)
		# 北侧半层错位井口桥头台（X: 10.2..13.8, Z: 6.0..8.1, y_half = y_base + 2.0m）
		_add_stone_deck(grp, "BridgeHead_N_Half_%s" % ltag, Vector3(12.0, y_half, 7.05), Vector2(3.6, 2.2), 0.65)
		# 南侧半层错位井口桥头台（X: 10.2..13.8, Z: 15.9..18.0, y_half = y_base + 2.0m）
		_add_stone_deck(grp, "BridgeHead_S_Half_%s" % ltag, Vector3(12.0, y_half, 16.95), Vector2(3.6, 2.2), 0.65)

		# 24.94° 短接石坡：西侧主层(z=10.2, y_base) -> 北西转角(z=5.9, y_half)（run = 4.30m）
		_add_stone_ramp_z(grp, "HalfConnector_WN_%s" % ltag, 7.05, 1.75, 10.2, y_base, 5.9, y_half, false, true, 0.62)
		_add_stone_deck(grp, "HalfTurn_NW_%s" % ltag, Vector3(8.6, y_half, 6.8), Vector2(3.4, 2.0), 0.60)

		# 24.94° 短接石坡：东侧主层(z=13.8, y_base) -> 南东转角(z=18.1, y_half)（run = 4.30m）
		_add_stone_ramp_z(grp, "HalfConnector_ES_%s" % ltag, 16.95, 1.75, 13.8, y_base, 18.1, y_half, true, false, 0.62)
		_add_stone_deck(grp, "HalfTurn_SE_%s" % ltag, Vector3(15.4, y_half, 17.2), Vector2(3.4, 2.0), 0.60)


# =============================================================================
# 3. 西北角忏悔室返底暗梯折返道（X∈[0.8..3.4]，独立全高垂直闭环）
# =============================================================================

func _build_nw_confessional_hidden_return_stair(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "NWConfessionalHiddenReturnStair"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var iron := F31Mats.dark_wrought_iron_grille()
	var pier := F31Mats.damp_limestone_pier()

	# 位于西北角石壁夹层 X in [0.8..3.4]（外跑 x=1.45，内跑 x=2.75，宽 1.15m），Z in [1.2..12.6]
	# 每段 run = 8.4m (Z: 2.8 <-> 11.2), dy = 4.0m => atan(4.0 / 8.4) = 25.46° <= 28°
	# 6 段连续折返贯通 E-4(-16m) -> E2(+8m)，完全独立于井外螺旋缓坡
	var z_n := 2.8
	var z_s := 11.2
	for fi: int in range(6):
		var y0 := E_M4 + float(fi) * 4.0
		var y1 := y0 + 4.0
		var going_south := (fi % 2 == 0)
		var x_lane: float = 1.45 if going_south else 2.75
		var z0: float = z_n if going_south else z_s
		var z1: float = z_s if going_south else z_n

		# 底层与折返平台
		var land_z: float = 1.8 if going_south else 12.2
		_add_stone_deck(grp, "ConfessLanding_%d" % fi, Vector3(2.1, y0, land_z), Vector2(2.6, 2.0), 0.55)
		_add_stone_ramp_z(grp, "ConfessFlight_%d" % fi, x_lane, 1.15, z0, y0, z1, y1, false, true, 0.52)

	# 顶层 E2(+8m) 忏悔室出口台（直接对接 E2 顶层西环廊）
	_add_stone_deck(grp, "ConfessLanding_TopE2", Vector3(2.1, E2, 1.8), Vector2(2.6, 2.0), 0.55)
	# 忏悔室锻铁格栅隔屏与石砌壁龛
	_add_box(grp, "ConfessGrilleScreen", Vector3(3.45, -4.0, 7.0), Vector3(0.08, 24.0, 8.2), iron, false)
	_add_box(grp, "ConfessOuterWall", Vector3(0.65, -4.0, 7.0), Vector3(0.45, 24.4, 12.4), pier, false)


# =============================================================================
# 4. 三变体专属构筑（A_CanonicalGravitySanctum / B_OpticWaterStepV3 / C_FrozenPressureLockV1）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var oculus := F31Mats.cold_oculus_shaft_glow()
	var brass := F31Mats.brass_lock_wheel()
	var iron := F31Mats.dark_wrought_iron_grille()
	var copper := F31Mats.red_copper_pressure_pipe()

	# 7000K 穹顶天眼冷光尘雾柱（贯穿中央重力井，cast_shadow=false）
	_add_cyl(grp, "OculusDustShaft", Vector3(12.0, -4.0, 12.0), 2.8 if variant_mode != 1 else 3.6, 24.0, oculus, Vector3.ZERO, false)

	if variant_mode == 0:
		# A_CanonicalGravitySanctum：E0(0.0m) 东西跨井主石桥 + 青铜圣坛星盘
		_add_stone_deck(grp, "CanonicalCrossBridge_E0", Vector3(12.0, E0, 12.0), Vector2(8.4, 2.2), 0.68)
		_add_iron_railing(grp, "CanonicalCrossBridge_RailN", Vector3(8.0, E0, 10.95), Vector3(16.0, E0, 10.95))
		_add_iron_railing(grp, "CanonicalCrossBridge_RailS", Vector3(8.0, E0, 13.05), Vector3(16.0, E0, 13.05))
		_add_cyl(grp, "BottomSanctumAstrolabe", Vector3(12.0, E_M4 + 0.25, 12.0), 1.8, 0.32, brass)

	elif variant_mode == 1:
		# B_OpticWaterStepV3：V3 光学水阶——E-2(-8m) 南北跨井桥 + E1(+4m) 东西跨井桥 + 黄铜锁轮台
		_add_stone_deck(grp, "OpticStepBridge_Em2_NS", Vector3(12.0, E_M2 + 2.0, 12.0), Vector2(2.2, 8.4), 0.64)
		_add_stone_deck(grp, "OpticStepBridge_E1_EW", Vector3(12.0, E1, 12.0), Vector2(8.4, 2.2), 0.64)
		_add_cyl(grp, "OpticLockWheel_E1", Vector3(12.0, E1 + 0.95, 12.0), 0.42, 0.08, brass)

	elif variant_mode == 2:
		# C_FrozenPressureLockV1：V1 冻结压锁——井角悬垂锻铁配重块与铁链 + E-1(-4m) 应急跨井桥 + 高压红铜跨管
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var wx := 12.0 + sx * 3.4
				var wz := 12.0 + sz * 3.4
				_add_box(grp, "Counterweight_%s_%s" % ["E" if sx > 0.0 else "W", "S" if sz > 0.0 else "N"], Vector3(wx, E_M2, wz), Vector3(0.85, 2.2, 0.85), iron, false)
				_add_cyl(grp, "CounterweightChain_%s_%s" % ["E" if sx > 0.0 else "W", "S" if sz > 0.0 else "N"], Vector3(wx, 0.0, wz), 0.045, 16.0, iron)
		_add_stone_deck(grp, "FrozenLockBridge_Em1", Vector3(12.0, E_M1, 12.0), Vector2(8.4, 2.2), 0.68)
		_add_cyl(grp, "FrozenLockCopperPipe_Em3", Vector3(12.0, E_M3 + 1.2, 12.0), 0.24, 9.2, copper, Vector3(0.0, 0.0, 90.0))
