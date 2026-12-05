@tool
class_name F34SaltCavernAndCribbingTowersComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F34 · 地下盐矿大教堂与木构排架（S08-07，维利奇卡盐矿大教堂，28×20×44m）
## SA-02：天然灰黑岩盐拱顶洞室（围护岩壳 >=2.0m、中殿净宽 16m、净高 17.0m、WWR=0%）、
##        贴墙原生岩盐巨柱（H6 安全点）、两侧 4 组 4×4m 井字叠木承重塔（纵距 8.0m，0.50m 整体碰撞防卡缝，
##        每层错位外扩 1.5m 防坠平台）与底层盐岩广场/0.35m 浅卤水池防滑原木格栅。
## 统一坐标系：X in [0..28m]，Y in [-16..+4m]（E-4=-16m 至 E1=+4m），Z in [0..44m]。
## 7 个预留端口：F34_N_E0, F34_S_E0, F34_E_E1, F34_W_E1, F34_W_E2, F34_E_Em1, F34_UP_E3。
## 约束：全部材质使用 F34Mats，零占位；卤水池、盐晶吊灯与矿灯严格 SHADOW_CASTING_SETTING_OFF；
##       OccluderInstance3D 仅锚定外围实心厚盐岩壁。

const F34Mats = preload("res://levels/liminal_64/batch_05/f34/F34Materials.gd")

const FOOTPRINT_X: float = 28.0
const FOOTPRINT_Z: float = 44.0
const BASE_Y: float = -16.0
const TOP_Y: float = 4.0

@export_enum("A_CanonicalSaltCathedral", "B_OpticPressureLiftS3", "C_ClockCounterStepCLK4") var variant_mode: int = 0:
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
	root.name = "F34SaltCathedralRoot"
	_mark_generated(root)
	add_child(root)

	_build_salt_cavern_shell_and_ports(root)
	_build_native_salt_pillars_and_chandeliers(root)
	_build_four_timber_cribbing_towers(root)
	_build_plaza_and_shallow_brine_pool(root)
	_build_variant_features(root)
	_build_cribbing_logs_multimesh(root)
	_build_salt_wall_occluders(root)


# ==============================================================================
# 1. 维利奇卡天然灰黑岩盐拱顶洞室（围护岩壳 >=2.0m、中殿净宽 16m、净高 17.0m、WWR=0%）
#    预留全部 7 个拼接端口：N_E0, S_E0, E_E1, W_E1, W_E2, E_Em1, UP_E3
# ==============================================================================
func _build_salt_cavern_shell_and_ports(parent: Node3D) -> void:
	var g := _make_group(parent, "SaltCavernShell_2mPlus")
	var mat_salt := F34Mats.pale_chiseled_rock_salt_wall()
	var mat_crust := F34Mats.pure_white_salt_crust_edge()
	var mat_copper := F34Mats.red_copper_air_pipe()

	# --- 西侧 2.4m 厚实心岩盐外墙（X=1.2, 宽 2.4m），留出 F34_W_E2 (Z in [9..15], Y in [0.4..3.8]) 与 F34_W_E1 (Z in [19..25], Y in [0.4..3.8]) ---
	_add_box(g, "SaltWallW_Sub", Vector3(1.2, -7.8, 22.0), Vector3(2.4, 16.4, 44.0), mat_salt, true, false)
	_add_box(g, "SaltWallW_TopN", Vector3(1.2, 2.2, 4.5), Vector3(2.4, 3.6, 9.0), mat_salt, true, false)
	_add_box(g, "SaltWallW_TopMid", Vector3(1.2, 2.2, 17.0), Vector3(2.4, 3.6, 4.0), mat_salt, true, false)
	_add_box(g, "SaltWallW_TopS", Vector3(1.2, 2.2, 34.5), Vector3(2.4, 3.6, 19.0), mat_salt, true, false)

	# --- 东侧 2.4m 厚实心岩盐外墙（X=26.8, 宽 2.4m），留出 F34_E_Em1 (Z in [19..25], Y in [-4..0]) 与 F34_E_E1 (Z in [19..25], Y in [0.4..3.8]) ---
	_add_box(g, "SaltWallE_N", Vector3(26.8, -6.0, 9.5), Vector3(2.4, 20.0, 19.0), mat_salt, true, false)
	_add_box(g, "SaltWallE_S", Vector3(26.8, -6.0, 34.5), Vector3(2.4, 20.0, 19.0), mat_salt, true, false)
	_add_box(g, "SaltWallE_MidSub", Vector3(26.8, -10.0, 22.0), Vector3(2.4, 12.0, 6.0), mat_salt, true, false)

	# --- 南北 2.4m 厚实心岩盐端墙（Z=1.2 与 Z=42.8），留出 F34_N_E0 / F34_S_E0 (X in [11..17], Y in [0..3.6]) ---
	for end_idx: int in range(2):
		var ez: float = 1.2 if end_idx == 0 else 42.8
		var etag: String = "N" if end_idx == 0 else "S"
		_add_box(g, "SaltEndWall_%s_W" % etag, Vector3(5.5, -6.0, ez), Vector3(11.0, 20.0, 2.4), mat_salt, true, false)
		_add_box(g, "SaltEndWall_%s_E" % etag, Vector3(22.5, -6.0, ez), Vector3(11.0, 20.0, 2.4), mat_salt, true, false)
		_add_box(g, "SaltEndWall_%s_Sub" % etag, Vector3(14.0, -8.0, ez), Vector3(6.0, 16.0, 2.4), mat_salt, true, false)
		_add_box(g, "PortCrust_%s_E0" % etag, Vector3(14.0, 0.04, ez), Vector3(6.2, 0.12, 2.5), mat_crust, false, false)

	# --- 岩盐拱顶实心厚顶盖（厚 3.0m >= 2.0m，底面 Y=+1.0m -> 中殿净高 17.0m！），中央留 F34_UP_E3 (X in [12..16], Z in [20..24]) 竖井口 ---
	_add_box(g, "SaltRoofCap_N", Vector3(14.0, 2.5, 10.0), Vector3(28.0, 3.0, 20.0), mat_salt, true, false)
	_add_box(g, "SaltRoofCap_S", Vector3(14.0, 2.5, 34.0), Vector3(28.0, 3.0, 20.0), mat_salt, true, false)
	_add_box(g, "SaltRoofCap_MidW", Vector3(6.0, 2.5, 22.0), Vector3(12.0, 3.0, 4.0), mat_salt, true, false)
	_add_box(g, "SaltRoofCap_MidE", Vector3(22.0, 2.5, 22.0), Vector3(12.0, 3.0, 4.0), mat_salt, true, false)
	# 洞室两侧斜角天然岩盐拱肩
	for side_idx: int in range(2):
		var sx: float = 4.2 if side_idx == 0 else 23.8
		var rot_z: float = 0.62 if side_idx == 0 else -0.62
		var haunch := Node3D.new()
		haunch.name = "CavernSaltHaunch_%d" % side_idx
		haunch.position = Vector3(sx, -0.2, 22.0)
		haunch.rotation = Vector3(0.0, 0.0, rot_z)
		g.add_child(haunch)
		_add_box(haunch, "RockSalt", Vector3.ZERO, Vector3(4.2, 2.4, 39.2), mat_salt, true, false)

	# 东壁明敷红铜高压气管通向 F35（X=25.2, Y=-2.2m, Z in [2.4..41.6]）
	_add_cylinder(g, "CopperAirPipeToF35", Vector3(25.2, -2.2, 22.0), 0.22, 39.2, mat_copper, Vector3(PI * 0.5, 0.0, 0.0))


# ==============================================================================
# 2. 两侧纹丝不动的原生岩盐巨柱（H6 贴墙安全点）与 2450K 盐晶吊灯
# ==============================================================================
func _build_native_salt_pillars_and_chandeliers(parent: Node3D) -> void:
	var g := _make_group(parent, "NativeSaltPillarsAndChandeliers")
	var mat_salt := F34Mats.pale_chiseled_rock_salt_wall()
	var mat_crust := F34Mats.pure_white_salt_crust_edge()
	var mat_chandelier := F34Mats.salt_crystal_chandelier_glass()
	var mat_brass := F34Mats.brass_winch_and_porcelain_sign()

	# 6 根原生岩盐贴墙巨柱（X=3.6 与 X=24.4，Z=7, 22, 37），留出中殿 16m 净宽与 H6 贴墙避险安全凹位
	for pz: float in [7.0, 22.0, 37.0]:
		for px: float in [3.6, 24.4]:
			_add_box(g, "NativeSaltPillar_H6_%.0f_%.0f" % [px, pz], Vector3(px, -7.5, pz), Vector3(2.4, 17.0, 2.4), mat_salt, true, false)
			_add_box(g, "PillarSaltBand_%.0f_%.0f" % [px, pz], Vector3(px, -14.8, pz), Vector3(2.6, 0.45, 2.6), mat_crust, false, false)

	# 3 盏巨型维利奇卡 2450K 盐晶吊灯（悬垂于中殿轴线 X=14.0，严格零阴影）
	for cz: float in [11.0, 22.0, 33.0]:
		_add_cylinder(g, "ChandelierChain_%.0f" % cz, Vector3(14.0, -1.2, cz), 0.08, 4.4, mat_brass, Vector3.ZERO)
		var tier_top := _add_cylinder(g, "SaltChandelierTop_%.0f" % cz, Vector3(14.0, -3.5, cz), 1.65, 0.55, mat_chandelier, Vector3.ZERO)
		tier_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tier_bot := _add_cylinder(g, "SaltChandelierBot_%.0f" % cz, Vector3(14.0, -4.3, cz), 1.05, 0.65, mat_chandelier, Vector3.ZERO)
		tier_bot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 3. 两侧 4 组 4×4m 井字叠木承重塔（Timber Cribbing，纵距 8.0m）
#    0.50m 整体 BoxShape3D 封闭防卡缝 + 每层错位外扩 1.5m 防坠平台
# ==============================================================================
func _build_four_timber_cribbing_towers(parent: Node3D) -> void:
	var g := _make_group(parent, "FourTimberCribbingTowers")
	var mat_spruce := F34Mats.brine_soaked_spruce_cribbing()
	var mat_crust := F34Mats.pure_white_salt_crust_edge()
	var mat_brass := F34Mats.brass_winch_and_porcelain_sign()
	var mat_lamp := F34Mats.warm_mine_lamp_glass()

	# 4 组 4×4m 承重塔：西侧 (6.4, y, 18.0) & (6.4, y, 26.0)，东侧 (21.6, y, 18.0) & (21.6, y, 26.0)（纵距 8.0m）
	var tower_pts: Array[Vector2] = [
		Vector2(6.4, 18.0), Vector2(6.4, 26.0),
		Vector2(21.6, 18.0), Vector2(21.6, 26.0),
	]
	for t_idx: int in range(tower_pts.size()):
		var tx: float = tower_pts[t_idx].x
		var tz: float = tower_pts[t_idx].y
		var inward: float = 1.0 if tx < 14.0 else -1.0

		# 整体封闭防卡缝刚体碰撞柱核（4.0×17.0×4.0m，视觉由 MultiMesh 井字叠木圆木包覆）
		_add_invisible_collision(g, "CribbingCoreCol_%d" % t_idx, Vector3(tx, -7.5, tz), Vector3(3.8, 17.0, 3.8), false)

		# 4 层错位外扩 1.5m 的 0.50m 厚防坠平台（Y = -12, -8, -4, 0m，全部入 walkable 组）
		for tier: int in range(4):
			var ly: float = -12.0 + float(tier) * 4.0
			var shift_x: float = inward * (0.75 if (tier % 2 == 0) else 0.0)
			var shift_z: float = (0.75 if (tier % 2 == 1) else -0.75) * (1.0 if (t_idx % 2 == 0) else -1.0)
			# 0.50m 厚整体防坠平台（向中殿外扩 1.5m，宽 5.5×5.5m）
			_add_box(g, "CribbingCatchDeck_T%d_L%d" % [t_idx, tier], Vector3(tx + shift_x, ly - 0.25, tz + shift_z), Vector3(5.5, 0.50, 5.5), mat_spruce, true, true)
			# 纯白盐霜析出可跳边沿
			_add_box(g, "CatchDeckCrust_T%d_L%d" % [t_idx, tier], Vector3(tx + shift_x + inward * 2.68, ly + 0.04, tz + shift_z), Vector3(0.16, 0.08, 5.5), mat_crust, false, false)

		# 塔顶黄铜矿井绞盘与 2450K 矿灯（零阴影）
		_add_cylinder(g, "TowerBrassWinch_%d" % t_idx, Vector3(tx + inward * 1.4, 0.55, tz), 0.26, 0.90, mat_brass, Vector3.ZERO)
		var lamp := _add_box_mesh(g, "TowerMineLamp_%d" % t_idx, Vector3(tx + inward * 2.1, -3.2, tz), Vector3(0.24, 0.34, 0.24), mat_lamp)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 西/东两翼塔间 24° 爬升斜坡木栈桥（串联 Y=-16 -> -12 -> -8 -> -4 -> 0m 防软锁）
	for side_idx: int in range(2):
		var rx: float = 6.4 if side_idx == 0 else 21.6
		var stag: String = "W" if side_idx == 0 else "E"
		for step: int in range(4):
			var sy: float = -14.0 + float(step) * 4.0
			var dir_z: float = 1.0 if (step % 2 == 0) else -1.0
			var rn := Node3D.new()
			rn.name = "CribbingClimbRamp_%s_%d" % [stag, step]
			rn.position = Vector3(rx, sy, 22.0)
			rn.rotation = Vector3(0.42 * dir_z, 0.0, 0.0)
			g.add_child(rn)
			_add_box(rn, "Deck", Vector3(0.0, -0.22, 0.0), Vector3(1.8, 0.44, 9.6), mat_spruce, true, true)


# ==============================================================================
# 4. 底层采空区盐岩广场与 0.35m 浅卤水池（Y=-16.0m，池底铺防滑原木格栅可直接走回）
# ==============================================================================
func _build_plaza_and_shallow_brine_pool(parent: Node3D) -> void:
	var g := _make_group(parent, "SaltPlazaAndBrinePool")
	var mat_floor := F34Mats.dark_brown_salt_floor()
	var mat_crust := F34Mats.pure_white_salt_crust_edge()
	var mat_spruce := F34Mats.brine_soaked_spruce_cribbing()
	var mat_brine := F34Mats.shallow_brine_pool()

	# 底层盐岩广场环周地坪（Y=-16.0m，绕开中央浅卤水池 X in [9.5..18.5], Z in [12..32]，全可走）
	_add_box(g, "PlazaFloor_N", Vector3(14.0, -16.4, 6.0), Vector3(24.0, 0.8, 12.0), mat_floor, true, true)
	_add_box(g, "PlazaFloor_S", Vector3(14.0, -16.4, 38.0), Vector3(24.0, 0.8, 12.0), mat_floor, true, true)
	_add_box(g, "PlazaFloor_W", Vector3(5.95, -16.4, 22.0), Vector3(7.1, 0.8, 20.0), mat_floor, true, true)
	_add_box(g, "PlazaFloor_E", Vector3(22.05, -16.4, 22.0), Vector3(7.1, 0.8, 20.0), mat_floor, true, true)

	# 0.35m 深浅卤水池底板（Y=-16.35m，可走）+ 池底防滑原木格栅十字步道（可直接走回，入 walkable 组）
	_add_box(g, "BrinePoolFloor", Vector3(14.0, -16.75, 22.0), Vector3(9.4, 0.8, 20.4), mat_floor, true, true)
	_add_box(g, "PoolLogGrate_NS", Vector3(14.0, -16.18, 22.0), Vector3(2.4, 0.28, 20.0), mat_spruce, true, true)
	_add_box(g, "PoolLogGrate_EW", Vector3(14.0, -16.18, 22.0), Vector3(9.0, 0.28, 2.4), mat_spruce, true, true)
	# 卤水池白盐霜池沿
	_add_box(g, "BrineRim_W", Vector3(9.45, -15.96, 22.0), Vector3(0.24, 0.12, 20.4), mat_crust, false, false)
	_add_box(g, "BrineRim_E", Vector3(18.55, -15.96, 22.0), Vector3(0.24, 0.12, 20.4), mat_crust, false, false)
	# 高反射浅卤水面（Y=-16.06m，严格零阴影）
	var brine := _add_box_mesh(g, "ShallowBrineSurface", Vector3(14.0, -16.06, 22.0), Vector3(8.9, 0.04, 19.9), mat_brine)
	brine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 5. 三态变体特征（B: S3 光学气压吊笼台升至 E-1；C: CLK4 跨殿交错木桥）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_spruce := F34Mats.brine_soaked_spruce_cribbing()
	var mat_crust := F34Mats.pure_white_salt_crust_edge()
	var mat_brass := F34Mats.brass_winch_and_porcelain_sign()

	if variant_mode == 1:
		# B_OpticPressureLiftS3：中央矿井高压吊笼台升至 E-1 (-4.0m) 贯通中殿
		_add_box(g, "HoistCageDeck_S3", Vector3(14.0, -4.2, 22.0), Vector3(4.6, 0.40, 4.6), mat_spruce, true, true)
		_add_box(g, "HoistCageRim_S3", Vector3(14.0, -3.96, 22.0), Vector3(4.7, 0.08, 4.7), mat_crust, false, false)
		for cx: float in [11.9, 16.1]:
			for cz: float in [19.9, 24.1]:
				_add_cylinder(g, "HoistCable_%.0f_%.0f" % [cx, cz], Vector3(cx, -1.0, cz), 0.06, 6.4, mat_brass, Vector3.ZERO)
	elif variant_mode == 2:
		# C_ClockCounterStepCLK4：东西排架塔间伸出两座交错高度的跨殿云杉木桥（Y=-8m 与 Y=-4m，可走）
		_add_box(g, "CounterStepBridge_Low", Vector3(14.0, -8.25, 18.0), Vector3(11.6, 0.50, 2.2), mat_spruce, true, true)
		_add_box(g, "CounterStepCrust_Low", Vector3(14.0, -7.96, 18.0), Vector3(11.6, 0.08, 2.3), mat_crust, false, false)
		_add_box(g, "CounterStepBridge_High", Vector3(14.0, -4.25, 26.0), Vector3(11.6, 0.50, 2.2), mat_spruce, true, true)
		_add_box(g, "CounterStepCrust_High", Vector3(14.0, -3.96, 26.0), Vector3(11.6, 0.08, 2.3), mat_crust, false, false)


# ==============================================================================
# 6. 4 组 4×4m 井字叠木圆木排架 MultiMeshInstance3D 批量合批
# ==============================================================================
func _build_cribbing_logs_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	var tower_pts: Array[Vector2] = [
		Vector2(6.4, 18.0), Vector2(6.4, 26.0),
		Vector2(21.6, 18.0), Vector2(21.6, 26.0),
	]
	var rot_x_90 := Basis(Vector3.RIGHT, PI * 0.5)
	var rot_z_90 := Basis(Vector3.FORWARD, PI * 0.5)

	for t_idx: int in range(tower_pts.size()):
		var tx: float = tower_pts[t_idx].x
		var tz: float = tower_pts[t_idx].y
		# 每塔 14 层交错井字叠木（X 向双圆木与 Z 向双圆木交替）
		for layer: int in range(14):
			var ly: float = -15.4 + float(layer) * 1.15
			if layer % 2 == 0:
				# 沿 Z 方向平放的双圆木
				transforms.append(Transform3D(rot_x_90, Vector3(tx - 1.55, ly, tz)))
				transforms.append(Transform3D(rot_x_90, Vector3(tx + 1.55, ly, tz)))
			else:
				# 沿 X 方向平放的双圆木
				transforms.append(Transform3D(rot_z_90, Vector3(tx, ly, tz - 1.55)))
				transforms.append(Transform3D(rot_z_90, Vector3(tx, ly, tz + 1.55)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.26
	cm.bottom_radius = 0.28
	cm.height = 4.2
	cm.radial_segments = 10
	mm.mesh = cm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TimberCribbingLogs_MM"
	mmi.multimesh = mm
	mmi.material_override = F34Mats.brine_soaked_spruce_cribbing()
	parent.add_child(mmi)


# ==============================================================================
# 7. 外围实心厚盐岩壁 OccluderInstance3D（避开全部 7 处端口）
# ==============================================================================
func _build_salt_wall_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "SaltWallOccluders")
	_add_occluder_box(g, "Occ_SaltWallW_Sub", Vector3(1.2, -7.8, 22.0), Vector3(1.8, 15.6, 42.8))
	_add_occluder_box(g, "Occ_SaltWallE_N", Vector3(26.8, -6.0, 9.5), Vector3(1.8, 19.0, 18.0))
	_add_occluder_box(g, "Occ_SaltWallE_S", Vector3(26.8, -6.0, 34.5), Vector3(1.8, 19.0, 18.0))
	_add_occluder_box(g, "Occ_SaltEndN_W", Vector3(5.5, -6.0, 1.2), Vector3(10.0, 19.0, 1.8))
	_add_occluder_box(g, "Occ_SaltEndN_E", Vector3(22.5, -6.0, 1.2), Vector3(10.0, 19.0, 1.8))
	_add_occluder_box(g, "Occ_SaltEndS_W", Vector3(5.5, -6.0, 42.8), Vector3(10.0, 19.0, 1.8))
	_add_occluder_box(g, "Occ_SaltEndS_E", Vector3(22.5, -6.0, 42.8), Vector3(10.0, 19.0, 1.8))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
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
