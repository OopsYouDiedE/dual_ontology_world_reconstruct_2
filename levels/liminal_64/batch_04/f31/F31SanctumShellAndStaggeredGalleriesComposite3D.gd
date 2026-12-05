@tool
class_name F31SanctumShellAndStaggeredGalleriesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F31 · 多层交错地下圣堂与重力井（S04-07，24×24×24m+穹顶）
## SA-02：外包络 1.00m 方石挡土外墙与 4×4m 罗马风直径 1.00m 石柱网、
##        东西/南北 2.0m 半层错位交错楼板（厚 0.60m，临井 0.60m 矮石栏留 1.3m 跃口）、
##        E-4 井底 0.80m 星盘石坪与 E2(+8m) 交叉筒拱穹顶（正中 4×4m 铁栅天窗 WWR=2%）。
## 统一坐标系：X in [0..24m]，Y in [-16..+8m]（E-4=-16m 至 E2=+8m，穹顶拱起至 +11.6m），Z in [0..24m]。
## 精确留空：中央 8×8m 重力井（X in [8..16], Z in [8..16]）自井底至天窗全净空，严禁放置遮挡器！
## 8 个预留端口：F31_N_E0, F31_S_E0, F31_E_E1, F31_W_E1, F31_N_E2, F31_E_Em1, F31_UP_E3, F31_DN_Em1。

const F31Mats = preload("res://levels/liminal_64/batch_04/f31/F31Materials.gd")

const FOOTPRINT_X: float = 24.0
const FOOTPRINT_Z: float = 24.0
const BASE_Y: float = -16.0
const TOP_Y: float = 8.0
const WELL_MIN: float = 8.0
const WELL_MAX: float = 16.0

@export_enum("A_CanonicalGravitySanctum", "B_OpticWaterStepV3", "C_FrozenPressureLockV1") var variant_mode: int = 0:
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
	root.name = "F31GravitySanctumRoot"
	_mark_generated(root)
	add_child(root)

	_build_outer_retaining_walls_with_ports(root)
	_build_romanesque_column_grid(root)
	_build_staggered_galleries_and_balustrades(root)
	_build_em4_astrolabe_well_floor(root)
	_build_e2_cross_barrel_vault_and_oculus(root)
	_build_variant_details(root)
	_build_candle_niches_multimesh(root)
	_build_outer_wall_occluders(root)


# ==============================================================================
# 1. 外包络 1.00m 方石挡土外墙（精确预留 6 处侧向拼接端口净口）
# ==============================================================================
func _build_outer_retaining_walls_with_ports(parent: Node3D) -> void:
	var g := _make_group(parent, "OuterRetainingWalls_1m")
	var mat_stone := F31Mats.damp_limestone_pier()
	var mat_edge := F31Mats.pale_limestone_well_edge()

	# --- 北墙 Z=0.5（Y in [-16..+11.6]）：留出 F31_N_E0 (X in [9..15], Y in [0..4]) 与 F31_N_E2 (X in [10.5..13.5], Y in [8..11.2]) ---
	_add_box(g, "WallN_W", Vector3(4.5, -2.2, 0.5), Vector3(9.0, 27.6, 1.0), mat_stone, true, false)
	_add_box(g, "WallN_E", Vector3(19.5, -2.2, 0.5), Vector3(9.0, 27.6, 1.0), mat_stone, true, false)
	_add_box(g, "WallN_Sub", Vector3(12.0, -8.0, 0.5), Vector3(6.0, 16.0, 1.0), mat_stone, true, false)
	_add_box(g, "WallN_Mid", Vector3(12.0, 6.0, 0.5), Vector3(6.0, 4.0, 1.0), mat_stone, true, false)
	_add_box(g, "WallN_E2_L", Vector3(9.75, 9.8, 0.5), Vector3(1.5, 3.6, 1.0), mat_stone, true, false)
	_add_box(g, "WallN_E2_R", Vector3(14.25, 9.8, 0.5), Vector3(1.5, 3.6, 1.0), mat_stone, true, false)
	_add_box(g, "PortalTrim_N_E0", Vector3(12.0, 4.12, 0.55), Vector3(6.4, 0.24, 1.12), mat_edge, false, false)

	# --- 南墙 Z=23.5（Y in [-16..+11.6]）：留出 F31_S_E0 (X in [9..15], Y in [0..4]) ---
	_add_box(g, "WallS_W", Vector3(4.5, -2.2, 23.5), Vector3(9.0, 27.6, 1.0), mat_stone, true, false)
	_add_box(g, "WallS_E", Vector3(19.5, -2.2, 23.5), Vector3(9.0, 27.6, 1.0), mat_stone, true, false)
	_add_box(g, "WallS_Sub", Vector3(12.0, -8.0, 23.5), Vector3(6.0, 16.0, 1.0), mat_stone, true, false)
	_add_box(g, "WallS_Top", Vector3(12.0, 7.8, 23.5), Vector3(6.0, 7.6, 1.0), mat_stone, true, false)
	_add_box(g, "PortalTrim_S_E0", Vector3(12.0, 4.12, 23.45), Vector3(6.4, 0.24, 1.12), mat_edge, false, false)

	# --- 西墙 X=0.5（Y in [-16..+11.6]）：留出 F31_W_E1 (Z in [9..15], Y in [4..8]) ---
	_add_box(g, "WallW_N", Vector3(0.5, -2.2, 4.5), Vector3(1.0, 27.6, 9.0), mat_stone, true, false)
	_add_box(g, "WallW_S", Vector3(0.5, -2.2, 19.5), Vector3(1.0, 27.6, 9.0), mat_stone, true, false)
	_add_box(g, "WallW_Sub", Vector3(0.5, -6.0, 12.0), Vector3(1.0, 20.0, 6.0), mat_stone, true, false)
	_add_box(g, "WallW_Top", Vector3(0.5, 9.8, 12.0), Vector3(1.0, 3.6, 6.0), mat_stone, true, false)
	_add_box(g, "PortalTrim_W_E1", Vector3(0.55, 8.12, 12.0), Vector3(1.12, 0.24, 6.4), mat_edge, false, false)

	# --- 东墙 X=23.5（Y in [-16..+11.6]）：留出 F31_E_Em1 (Z in [9..15], Y in [-4..0]) 与 F31_E_E1 (Z in [9..15], Y in [4..8]) ---
	_add_box(g, "WallE_N", Vector3(23.5, -2.2, 4.5), Vector3(1.0, 27.6, 9.0), mat_stone, true, false)
	_add_box(g, "WallE_S", Vector3(23.5, -2.2, 19.5), Vector3(1.0, 27.6, 9.0), mat_stone, true, false)
	_add_box(g, "WallE_DeepSub", Vector3(23.5, -10.0, 12.0), Vector3(1.0, 12.0, 6.0), mat_stone, true, false)
	_add_box(g, "WallE_MidBand", Vector3(23.5, 2.0, 12.0), Vector3(1.0, 4.0, 6.0), mat_stone, true, false)
	_add_box(g, "WallE_Top", Vector3(23.5, 9.8, 12.0), Vector3(1.0, 3.6, 6.0), mat_stone, true, false)
	_add_box(g, "PortalTrim_E_Em1", Vector3(23.45, 0.12, 12.0), Vector3(1.12, 0.24, 6.4), mat_edge, false, false)
	_add_box(g, "PortalTrim_E_E1", Vector3(23.45, 8.12, 12.0), Vector3(1.12, 0.24, 6.4), mat_edge, false, false)


# ==============================================================================
# 2. 4×4m 罗马风直径 1.00m 石柱网（严格环绕中央 8×8m 重力井，不入井腔）
# ==============================================================================
func _build_romanesque_column_grid(parent: Node3D) -> void:
	var g := _make_group(parent, "RomanesqueColumnGrid")
	var mat_stone := F31Mats.damp_limestone_pier()
	var mat_edge := F31Mats.pale_limestone_well_edge()

	# 8 根围井主圆柱 + 4 根外角柱（直径 1.00m -> R = 0.50m，通高 Y in [-16..+8m]）
	var col_pts: Array[Vector2] = [
		Vector2(8.0, 8.0), Vector2(12.0, 8.0), Vector2(16.0, 8.0),
		Vector2(8.0, 12.0), Vector2(16.0, 12.0),
		Vector2(8.0, 16.0), Vector2(12.0, 16.0), Vector2(16.0, 16.0),
		Vector2(4.0, 4.0), Vector2(20.0, 4.0), Vector2(4.0, 20.0), Vector2(20.0, 20.0),
	]
	for idx: int in range(col_pts.size()):
		var pt: Vector2 = col_pts[idx]
		# 中央井缘 4 根中点柱 (12,8)/(12,16)/(8,12)/(16,12) 避开 1.3m 跃口微退 0.5m 至 7.5/16.5，确保跃口畅通
		var cx: float = pt.x
		var cz: float = pt.y
		if absf(cx - 12.0) < 0.1 and absf(cz - 8.0) < 0.1:
			cz = 7.2
		elif absf(cx - 12.0) < 0.1 and absf(cz - 16.0) < 0.1:
			cz = 16.8
		elif absf(cz - 12.0) < 0.1 and absf(cx - 8.0) < 0.1:
			cx = 7.2
		elif absf(cz - 12.0) < 0.1 and absf(cx - 16.0) < 0.1:
			cx = 16.8

		_add_cylinder_with_col(g, "RomanesqueCol_%02d" % idx, Vector3(cx, -4.0, cz), 0.50, 24.0, mat_stone, false)
		# 每 4m 标高一圈罗马风浅石灰岩柱箍线脚
		for tier_y: float in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0]:
			_add_cylinder(g, "ColBand_%02d_%.0f" % [idx, tier_y], Vector3(cx, tier_y - 0.15, cz), 0.58, 0.24, mat_edge, Vector3.ZERO)


# ==============================================================================
# 3. 东西/南北按 2.0m 半层错位交错楼板（厚 0.60m）+ 临井 0.60m 矮石栏（跃点留 1.3m 缺口）
# ==============================================================================
func _build_staggered_galleries_and_balustrades(parent: Node3D) -> void:
	var g := _make_group(parent, "StaggeredGalleries")
	var mat_floor := F31Mats.polished_warm_gray_flagstone()
	var mat_stone := F31Mats.damp_limestone_pier()
	var mat_edge := F31Mats.pale_limestone_well_edge()
	var mat_dial := F31Mats.white_porcelain_dial()

	# --- A. 东西两翼整层环井步廊（Y = -16, -12, -8, -4, 0, +4, +8m，厚 0.60m） ---
	var ew_levels: Array[float] = [-16.0, -12.0, -8.0, -4.0, 0.0, 4.0, 8.0]
	for idx: int in range(ew_levels.size()):
		var ly: float = ew_levels[idx]
		# 西翼 X in [1..8], Z in [1..23]
		_add_box(g, "GalleryW_L%d" % idx, Vector3(4.5, ly - 0.30, 12.0), Vector3(7.0, 0.60, 22.0), mat_floor, true, true)
		# 东翼 X in [16..23], Z in [1..23]
		_add_box(g, "GalleryE_L%d" % idx, Vector3(19.5, ly - 0.30, 12.0), Vector3(7.0, 0.60, 22.0), mat_floor, true, true)

		# 临井 0.60m 实心矮石栏（沿 X=7.8 与 X=16.2，中段 Z in [11.35..12.65] 凿平留 1.30m 跃口！）
		if ly > -15.5:
			_add_well_parapet_z(g, "ParapetW_L%d" % idx, 7.82, ly, 8.0, 16.0, mat_stone, mat_edge)
			_add_well_parapet_z(g, "ParapetE_L%d" % idx, 16.18, ly, 8.0, 16.0, mat_stone, mat_edge)
			# 井壁白瓷 V0-V3 标高刻盘
			_add_box(g, "LevelDialW_L%d" % idx, Vector3(7.96, ly + 0.35, 10.6), Vector3(0.08, 0.42, 0.42), mat_dial, false, false)

	# --- B. 南北两翼按 +2.0m 半层错位交错楼板（Y = -14, -10, -6, -2, +2, +6m，厚 0.60m） ---
	var ns_levels: Array[float] = [-14.0, -10.0, -6.0, -2.0, 2.0, 6.0]
	for idx: int in range(ns_levels.size()):
		var ly: float = ns_levels[idx]
		# 北翼 X in [8..16], Z in [1..8]
		_add_box(g, "GalleryN_Half%d" % idx, Vector3(12.0, ly - 0.30, 4.5), Vector3(8.0, 0.60, 7.0), mat_floor, true, true)
		# 南翼 X in [8..16], Z in [16..23]
		_add_box(g, "GalleryS_Half%d" % idx, Vector3(12.0, ly - 0.30, 19.5), Vector3(8.0, 0.60, 7.0), mat_floor, true, true)

		# 临井 0.60m 实心矮石栏（沿 Z=7.8 与 Z=16.2，中段 X in [11.35..12.65] 凿平留 1.30m 跃口！）
		_add_well_parapet_x(g, "ParapetN_Half%d" % idx, 7.82, ly, 8.0, 16.0, mat_stone, mat_edge)
		_add_well_parapet_x(g, "ParapetS_Half%d" % idx, 16.18, ly, 8.0, 16.0, mat_stone, mat_edge)

		# 四角 22° 错层衔接短坡道（连起东西整层与南北 +2.0m 半层，全可走防软锁）
		_add_half_level_step_ramp(g, "CornerRamp_NW_%d" % idx, Vector3(7.6, ly - 1.0, 4.5), true, 1.0, mat_floor, mat_edge)
		_add_half_level_step_ramp(g, "CornerRamp_SE_%d" % idx, Vector3(16.4, ly - 1.0, 19.5), true, -1.0, mat_floor, mat_edge)

	# --- C. 端口平接过渡台（保证 F31_N_E0 / F31_S_E0 / F31_N_E2 门洞底面与外端口无缝平接） ---
	_add_box(g, "PortLanding_N_E0", Vector3(12.0, -0.30, 2.2), Vector3(6.4, 0.60, 2.4), mat_floor, true, true)
	_add_box(g, "PortLanding_S_E0", Vector3(12.0, -0.30, 21.8), Vector3(6.4, 0.60, 2.4), mat_floor, true, true)
	_add_box(g, "PortLanding_N_E2", Vector3(12.0, 7.70, 2.2), Vector3(6.4, 0.60, 2.4), mat_floor, true, true)
	# E-4(-16m) 底层十字回廊南北翼
	_add_box(g, "BaseCloister_N_Em4", Vector3(12.0, -16.30, 4.5), Vector3(8.0, 0.60, 7.0), mat_floor, true, true)
	_add_box(g, "BaseCloister_S_Em4", Vector3(12.0, -16.30, 19.5), Vector3(8.0, 0.60, 7.0), mat_floor, true, true)


func _add_well_parapet_z(parent: Node3D, pname: String, cx: float, floor_y: float, z0: float, z1: float, mat_wall: Material, mat_edge: Material) -> void:
	# 在中央 Z in [11.35..12.65] 凿平留出 1.30m 跃口缺口
	var gap0: float = 11.35
	var gap1: float = 12.65
	_add_box(parent, pname + "_N", Vector3(cx, floor_y + 0.30, (z0 + gap0) * 0.5), Vector3(0.36, 0.60, gap0 - z0), mat_wall, true, false)
	_add_box(parent, pname + "_S", Vector3(cx, floor_y + 0.30, (gap1 + z1) * 0.5), Vector3(0.36, 0.60, z1 - gap1), mat_wall, true, false)
	# 1.30m 跃口平齐泛白倒角跳沿
	_add_box(parent, pname + "_JumpLip", Vector3(cx, floor_y + 0.03, 12.0), Vector3(0.40, 0.08, 1.30), mat_edge, false, false)


func _add_well_parapet_x(parent: Node3D, pname: String, cz: float, floor_y: float, x0: float, x1: float, mat_wall: Material, mat_edge: Material) -> void:
	var gap0: float = 11.35
	var gap1: float = 12.65
	_add_box(parent, pname + "_W", Vector3((x0 + gap0) * 0.5, floor_y + 0.30, cz), Vector3(gap0 - x0, 0.60, 0.36), mat_wall, true, false)
	_add_box(parent, pname + "_E", Vector3((gap1 + x1) * 0.5, floor_y + 0.30, cz), Vector3(x1 - gap1, 0.60, 0.36), mat_wall, true, false)
	_add_box(parent, pname + "_JumpLip", Vector3(12.0, floor_y + 0.03, cz), Vector3(1.30, 0.08, 0.40), mat_edge, false, false)


func _add_half_level_step_ramp(parent: Node3D, rname: String, pos: Vector3, along_x: bool, dir_sign: float, mat_f: Material, mat_e: Material) -> void:
	var rn := Node3D.new()
	rn.name = rname
	rn.position = pos
	if along_x:
		rn.rotation = Vector3(0.0, 0.0, 0.38 * dir_sign) # ~22 deg, dy=2.0m over ~5.0m
	parent.add_child(rn)
	_add_box(rn, "StepDeck", Vector3(0.0, -0.18, 0.0), Vector3(5.2, 0.36, 1.8), mat_f, true, true)
	_add_box(rn, "StepEdge", Vector3(0.0, 0.03, 0.85), Vector3(5.2, 0.06, 0.12), mat_e, false, false)


# ==============================================================================
# 4. E-4(-16m) 0.80m 厚井底星盘石坪（含 F31_DN_Em1 井底铁栅口与高压红铜气管）
# ==============================================================================
func _build_em4_astrolabe_well_floor(parent: Node3D) -> void:
	var g := _make_group(parent, "Em4AstrolabeWellFloor")
	var mat_floor := F31Mats.polished_warm_gray_flagstone()
	var mat_brass := F31Mats.brass_lock_wheel()
	var mat_copper := F31Mats.red_copper_pressure_pipe()
	var mat_iron := F31Mats.dark_wrought_iron_grille()

	# 0.80m 厚井底星盘石坪（环绕中央 3×3m F31_DN_Em1 锻铁地栅，全可走）
	_add_box(g, "AstrolabeSlab_N", Vector3(12.0, -16.40, 9.25), Vector3(8.0, 0.80, 2.5), mat_floor, true, true)
	_add_box(g, "AstrolabeSlab_S", Vector3(12.0, -16.40, 14.75), Vector3(8.0, 0.80, 2.5), mat_floor, true, true)
	_add_box(g, "AstrolabeSlab_W", Vector3(9.25, -16.40, 12.0), Vector3(2.5, 0.80, 3.0), mat_floor, true, true)
	_add_box(g, "AstrolabeSlab_E", Vector3(14.75, -16.40, 12.0), Vector3(2.5, 0.80, 3.0), mat_floor, true, true)

	# 中央 F31_DN_Em1 3×3m 锻铁墓栅井口（可踩踏铁栅 + 零阴影）
	_add_box(g, "BottomShaftGrille_DN", Vector3(12.0, -16.05, 12.0), Vector3(3.0, 0.16, 3.0), mat_iron, true, true)

	# 同心黄铜星盘镶嵌环与十字高压红铜气管
	_add_cylinder(g, "AstrolabeBrassRing", Vector3(12.0, -15.97, 12.0), 3.4, 0.06, mat_brass, Vector3.ZERO)
	_add_cylinder(g, "CopperPipe_NS", Vector3(12.0, -15.88, 12.0), 0.16, 7.6, mat_copper, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cylinder(g, "CopperPipe_EW", Vector3(12.0, -15.88, 12.0), 0.16, 7.6, mat_copper, Vector3(0.0, 0.0, PI * 0.5))


# ==============================================================================
# 5. E2(+8m) 交叉筒拱穹顶与正中 4×4m 铁栅天窗（X in [10..14], Z in [10..14], WWR=2%）
# ==============================================================================
func _build_e2_cross_barrel_vault_and_oculus(parent: Node3D) -> void:
	var g := _make_group(parent, "E2CrossBarrelVaultAndOculus")
	var mat_stone := F31Mats.damp_limestone_pier()
	var mat_edge := F31Mats.pale_limestone_well_edge()
	var mat_iron := F31Mats.dark_wrought_iron_grille()
	var mat_shaft := F31Mats.cold_oculus_shaft_glow()

	# 四周交叉筒拱屋盖板（Y=11.4m，正中精确留空 4×4m X in [10..14], Z in [10..14] 作为 F31_UP_E3 唯一垂直天光口）
	_add_box(g, "VaultDeck_N", Vector3(12.0, 11.4, 5.0), Vector3(24.0, 0.80, 10.0), mat_stone, true, false)
	_add_box(g, "VaultDeck_S", Vector3(12.0, 11.4, 19.0), Vector3(24.0, 0.80, 10.0), mat_stone, true, false)
	_add_box(g, "VaultDeck_W", Vector3(5.0, 11.4, 12.0), Vector3(10.0, 0.80, 4.0), mat_stone, true, false)
	_add_box(g, "VaultDeck_E", Vector3(19.0, 11.4, 12.0), Vector3(10.0, 0.80, 4.0), mat_stone, true, false)

	# 4 道斜拱交叉石肋（从 E2=+8m 四角柱顶拱起托住 4×4m 天眼方框）
	for side_x: float in [-1.0, 1.0]:
		for side_z: float in [-1.0, 1.0]:
			var rib := Node3D.new()
			rib.name = "VaultDiagonalRib_%.0f_%.0f" % [side_x, side_z]
			rib.position = Vector3(12.0 + side_x * 4.2, 9.6, 12.0 + side_z * 4.2)
			rib.rotation = Vector3(side_z * 0.42, 0.0, -side_x * 0.42)
			g.add_child(rib)
			_add_box(rib, "StoneRib", Vector3.ZERO, Vector3(0.65, 0.65, 6.2), mat_edge, false, false)

	# 正中 4×4m 天眼石框 + 锻铁格栅天窗（WWR=2%，铁栅严格零阴影）
	_add_box(g, "OculusFrame_N", Vector3(12.0, 11.35, 9.85), Vector3(4.6, 0.90, 0.30), mat_edge, false, false)
	_add_box(g, "OculusFrame_S", Vector3(12.0, 11.35, 14.15), Vector3(4.6, 0.90, 0.30), mat_edge, false, false)
	_add_box(g, "OculusFrame_W", Vector3(9.85, 11.35, 12.0), Vector3(0.30, 0.90, 4.0), mat_edge, false, false)
	_add_box(g, "OculusFrame_E", Vector3(14.15, 11.35, 12.0), Vector3(0.30, 0.90, 4.0), mat_edge, false, false)

	for bar_idx: int in range(5):
		var offset: float = -1.6 + float(bar_idx) * 0.8
		var bar_x := _add_box_mesh(g, "OculusGrilleX_%d" % bar_idx, Vector3(12.0 + offset, 11.45, 12.0), Vector3(0.08, 0.12, 4.0), mat_iron)
		bar_x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bar_z := _add_box_mesh(g, "OculusGrilleZ_%d" % bar_idx, Vector3(12.0, 11.45, 12.0 + offset), Vector3(4.0, 0.12, 0.08), mat_iron)
		bar_z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 7000K 穹顶天眼冷光尘雾柱（垂直贯穿重力井中央，严格零阴影、无碰撞、无遮挡器）
	var shaft_h: float = 26.0 if variant_mode == 1 else 18.0
	var shaft_cy: float = 11.2 - shaft_h * 0.5
	var light_shaft := _add_cylinder(g, "ColdOculusLightShaft", Vector3(12.0, shaft_cy, 12.0), 1.75, shaft_h, mat_shaft, Vector3.ZERO)
	light_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 三态变体特征（B: V3 光学水步对准黄铜锁轮；C: V1 压力锁闭铁栓与断铜管）
# ==============================================================================
func _build_variant_details(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantDetails")
	var mat_brass := F31Mats.brass_lock_wheel()
	var mat_iron := F31Mats.dark_wrought_iron_grille()
	var mat_copper := F31Mats.red_copper_pressure_pipe()

	if variant_mode == 1:
		# B_OpticWaterStepV3：E1(+4m) 井角黄铜锁轮啮合就位
		for wx: float in [7.6, 16.4]:
			for wz: float in [7.6, 16.4]:
				_add_cylinder(g, "BrassLockWheel_%.0f_%.0f" % [wx, wz], Vector3(wx, 4.65, wz), 0.34, 0.12, mat_brass, Vector3(0.0, 0.0, PI * 0.5))
	elif variant_mode == 2:
		# C_FrozenPressureLockV1：E0 与 E-1 井缘 1.3m 跃口被重型锻铁压力锁横闩封堵 + 井底震裂红铜管
		for ly: float in [-4.0, 0.0]:
			_add_box(g, "PressureLockBarW_%.0f" % ly, Vector3(7.82, ly + 0.55, 12.0), Vector3(0.22, 0.24, 1.65), mat_iron, true, false)
			_add_box(g, "PressureLockBarE_%.0f" % ly, Vector3(16.18, ly + 0.55, 12.0), Vector3(0.22, 0.24, 1.65), mat_iron, true, false)
		var snapped := Node3D.new()
		snapped.name = "SnappedCopperPipe_Em4"
		snapped.position = Vector3(14.4, -15.4, 10.2)
		snapped.rotation = Vector3(0.32, 0.55, -0.42)
		g.add_child(snapped)
		_add_cylinder(snapped, "Pipe", Vector3.ZERO, 0.16, 2.8, mat_copper, Vector3(PI * 0.5, 0.0, 0.0))


# ==============================================================================
# 7. 2200K 石龛煤气烛灯 MultiMeshInstance3D 合批（严格零阴影）
# ==============================================================================
func _build_candle_niches_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for ly: float in [-12.0, -8.0, -4.0, 0.0, 4.0]:
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(1.18, ly + 2.2, 6.0)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(1.18, ly + 2.2, 18.0)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(22.82, ly + 2.2, 6.0)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(22.82, ly + 2.2, 18.0)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.36, 0.22)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GasCandleSconces_MM"
	mmi.multimesh = mm
	mmi.material_override = F31Mats.warm_gas_candle_glass()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 8. 实心厚外墙与外角粗墩 OccluderInstance3D（中央 8×8m 井腔严禁加遮挡器！）
# ==============================================================================
func _build_outer_wall_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "OuterWallOccluders")
	# 四向 1.00m 外墙四角实心段（严格避开全部 6 处侧向拼接端口与中央井腔）
	_add_occluder_box(g, "Occ_WallN_W", Vector3(4.5, -2.2, 0.5), Vector3(8.2, 26.4, 0.6))
	_add_occluder_box(g, "Occ_WallN_E", Vector3(19.5, -2.2, 0.5), Vector3(8.2, 26.4, 0.6))
	_add_occluder_box(g, "Occ_WallS_W", Vector3(4.5, -2.2, 23.5), Vector3(8.2, 26.4, 0.6))
	_add_occluder_box(g, "Occ_WallS_E", Vector3(19.5, -2.2, 23.5), Vector3(8.2, 26.4, 0.6))
	_add_occluder_box(g, "Occ_WallW_N", Vector3(0.5, -2.2, 4.5), Vector3(0.6, 26.4, 8.2))
	_add_occluder_box(g, "Occ_WallW_S", Vector3(0.5, -2.2, 19.5), Vector3(0.6, 26.4, 8.2))
	_add_occluder_box(g, "Occ_WallE_N", Vector3(23.5, -2.2, 4.5), Vector3(0.6, 26.4, 8.2))
	_add_occluder_box(g, "Occ_WallE_S", Vector3(23.5, -2.2, 19.5), Vector3(0.6, 26.4, 8.2))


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
