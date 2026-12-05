@tool
class_name F29InsulatedVaultAndIceChamberComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F29 · 地下氨冷库与亚稳态冰窖腔室（S06-08，24×16×28m）
## SA-02：林德 1.2m 复合绝热外墙与 0.6m 密肋砖拱顶板（WWR=0%）、中央双层通高 7.2m 深冰窖主腔、
##        E-2 融水集水沟与盐水盘管迷宫、南北 1.8m 双重软木隔热气闸套与除霜踏板复合结构。
## 统一坐标系：
##   - X in [0..24m]（西软木隔热夹层与结霜廊 0..6、中央 12m 深冰窖主腔 6..18、东盐水管廊与氨压机房 18..24）
##   - Y in [-8..+8m]（E-2=-8 融水沟与底部盘管、E-1=-4 盐水管廊、E0=0 软木主廊、E1=+4 冰柱林栈道、E2=+8 天车梁）
##   - Z in [0..28m]（7×4m 铸铁柱网）
## 精确留空：中央冰窖空腔留给 SA-04 动态亚稳态冰面 ab_metastable_ice，
##           Z=6.0m 处精确留空给 SA-04 重型隔热滑门 InsulatedAirlockDoorBody！
## 约束：全部材质使用 F29Materials，零占位；OccluderInstance3D 仅锚定厚绝热混凝土墙；
##       半透明冰壁、青焰、壁灯罩与贴片严格 SHADOW_CASTING_SETTING_OFF 且零遮挡。

const F29Materials := preload("res://levels/liminal_64/batch_04/f29/F29Materials.gd")

const FOOTPRINT_X: float = 24.0
const FOOTPRINT_Z: float = 28.0
const BASE_Y: float = -8.0
const TOP_Y: float = 8.0

@export_enum("A_Canonical", "B_FlashFreezeW3P3", "C_BlueFlameShatter") var variant_mode: int = 0:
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
	root.name = "F29AmmoniaVaultRoot"
	_mark_generated(root)
	add_child(root)

	_build_linde_insulated_shell_and_roof(root)
	_build_airlock_vestibules_and_defrost_treads(root)
	_build_side_aisles_and_compressors(root)
	_build_em2_meltwater_and_coil_labyrinth(root)
	_build_e1_icicle_catwalk_and_hoist(root)
	_build_variant_features(root)
	_build_evaporator_fins_multimesh(root)
	_build_insulated_wall_occluders(root)


# ==============================================================================
# 1. 林德 1.2m 复合绝热外墙（WWR=0%）、0.6m 密肋砖拱重型顶板与 1.2/2.4/4.0m 冻结线
# ==============================================================================
func _build_linde_insulated_shell_and_roof(parent: Node3D) -> void:
	var g := _make_group(parent, "LindeInsulatedShellAndRoof")
	var mat_frost := F29Materials.frosted_plaster_wall()
	var mat_cork := F29Materials.cork_insulation_panel()
	var mat_iron := F29Materials.ammonia_compressor_iron()
	var mat_edge := F29Materials.white_frost_ice_edge()

	# 东西 1.2m 厚复合绝热盲墙（WWR=0%：X=0.6 与 X=23.4，Y in [-8..8], Z in [0..28]）
	_add_box(g, "InsulatedWall_W_1p2m", Vector3(0.6, 0.0, 14.0), Vector3(1.2, 16.0, 28.0), mat_frost, true, false)
	# 东墙在 E-1(-4m) Z in [12.8..15.2] 留出盐水管廊检修门洞
	_add_box(g, "InsulatedWall_E_Top", Vector3(23.4, 4.0, 14.0), Vector3(1.2, 8.0, 28.0), mat_frost, true, false)
	_add_box(g, "InsulatedWall_E_Sub", Vector3(23.4, -6.0, 14.0), Vector3(1.2, 4.0, 28.0), mat_frost, true, false)
	_add_box(g, "InsulatedWall_E_Em1N", Vector3(23.4, -2.0, 6.4), Vector3(1.2, 4.0, 12.8), mat_frost, true, false)
	_add_box(g, "InsulatedWall_E_Em1S", Vector3(23.4, -2.0, 21.6), Vector3(1.2, 4.0, 12.8), mat_frost, true, false)

	# 内贴软木沥青绝热夹层腰板（显露三层复合绝热构造）
	_add_box(g, "CorkLiner_W", Vector3(1.24, 0.8, 14.0), Vector3(0.08, 1.6, 25.6), mat_cork, false, false)
	_add_box(g, "CorkLiner_E", Vector3(22.76, 0.8, 14.0), Vector3(0.08, 1.6, 25.6), mat_cork, false, false)

	# 南北 1.2m 厚绝热端墙（Z=0.6 与 Z=27.4），留出中央 E0 气闸主门洞 X in [9.5..14.5], Y in [0..3.6]
	for end_idx: int in range(2):
		var ez: float = 0.6 if end_idx == 0 else 27.4
		var etag: String = "N" if end_idx == 0 else "S"
		_add_box(g, "EndWall_%s_W" % etag, Vector3(4.75, 0.0, ez), Vector3(9.5, 16.0, 1.2), mat_frost, true, false)
		_add_box(g, "EndWall_%s_E" % etag, Vector3(19.25, 0.0, ez), Vector3(9.5, 16.0, 1.2), mat_frost, true, false)
		_add_box(g, "EndWall_%s_Sub" % etag, Vector3(12.0, -4.0, ez), Vector3(5.0, 8.0, 1.2), mat_frost, true, false)
		_add_box(g, "EndWall_%s_Top" % etag, Vector3(12.0, 5.8, ez), Vector3(5.0, 4.4, 1.2), mat_frost, true, false)

	# 0.6m 厚密肋砖拱重型顶板（Y in [7.7..8.3]，WWR=0% 全封闭）
	_add_box(g, "HeavyRoofSlab_0p6m", Vector3(12.0, 8.0, 14.0), Vector3(24.0, 0.6, 28.0), mat_frost, true, false)
	# 7×4m 密肋拱顶纵横肋梁
	for i: int in range(8):
		var rz: float = float(i) * 4.0
		_add_box(g, "RoofRib_%02d" % i, Vector3(12.0, 7.52, rz), Vector3(21.6, 0.36, 0.34), mat_iron, false, false)

	# 四壁 1.2m / 2.4m / 4.0m 水平冻结刻度线（严格不投阴影）
	for fy: float in [1.2, 2.4, 4.0]:
		var fl_w := _add_box_mesh(g, "FreezeLineW_%.1f" % fy, Vector3(1.26, fy, 14.0), Vector3(0.04, 0.08, 25.2), mat_edge)
		fl_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fl_e := _add_box_mesh(g, "FreezeLineE_%.1f" % fy, Vector3(22.74, fy, 14.0), Vector3(0.04, 0.08, 25.2), mat_edge)
		fl_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 2. 南北 1.8m 纵深双重软木隔热气闸缓冲套 + 锯齿铸铁除霜踏板（Z=0..4 & Z=24..28）
#    （精确留空 Z=6.0m 给 SA-04 重型隔热滑门 InsulatedAirlockDoorBody！）
# ==============================================================================
func _build_airlock_vestibules_and_defrost_treads(parent: Node3D) -> void:
	var g := _make_group(parent, "AirlockVestibulesAndDefrostTreads")
	var mat_cork := F29Materials.cork_insulation_panel()
	var mat_iron := F29Materials.ammonia_compressor_iron()
	var mat_basalt := F29Materials.wet_cold_basalt_floor()
	var mat_edge := F29Materials.white_frost_ice_edge()
	var mat_sconce := F29Materials.explosion_proof_sconce_glow()

	# 北气闸缓冲套 (Z in [1.2..5.2]) 与 南气闸缓冲套 (Z in [22.8..26.8])
	for idx: int in range(2):
		var cz: float = 3.2 if idx == 0 else 24.8
		var tag: String = "North" if idx == 0 else "South"
		# 气闸地坪（可走）+ 锯齿铸铁除霜踏板
		_add_box(g, "AirlockFloor_%s" % tag, Vector3(12.0, -0.35, cz), Vector3(12.0, 0.7, 4.4), mat_basalt, true, true)
		_add_box(g, "DefrostTread_%s" % tag, Vector3(12.0, 0.03, cz), Vector3(4.6, 0.06, 2.2), mat_iron, false, false)
		# 1.8m 纵深双重软木隔热气闸缓冲套壁（夹护中央 X in [9.5..14.5] 通道）
		_add_box(g, "CorkSleeveW_%s" % tag, Vector3(8.6, 2.0, cz), Vector3(1.8, 4.0, 3.6), mat_cork, true, false)
		_add_box(g, "CorkSleeveE_%s" % tag, Vector3(15.4, 2.0, cz), Vector3(1.8, 4.0, 3.6), mat_cork, true, false)
		_add_box(g, "CorkSleeveTop_%s" % tag, Vector3(12.0, 4.2, cz), Vector3(8.6, 0.8, 3.6), mat_cork, true, false)
		_add_box(g, "AirlockFrostTrim_%s" % tag, Vector3(12.0, 3.78, cz), Vector3(5.0, 0.10, 3.68), mat_edge, false, false)
		# 2250K 防爆煤气壁灯（零阴影）
		var sconce := _add_box_mesh(g, "AirlockSconce_%s" % tag, Vector3(9.6, 2.9, cz), Vector3(0.18, 0.30, 0.20), mat_sconce)
		sconce.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Z=6.0m 隔热滑门槽底止水防霜门槛（上方 X in [9..15], Y in [0..3.8] 精确留空给 SA-04 InsulatedAirlockDoorBody！）
	_add_box(g, "AirlockSlotSill_Z6", Vector3(12.0, 0.02, 6.0), Vector3(6.2, 0.06, 0.42), mat_edge, false, false)


# ==============================================================================
# 3. 东西侧跨（7×4m 铸铁柱网、E0 软木主廊与氨压机房、E-1 盐水管廊）
# ==============================================================================
func _build_side_aisles_and_compressors(parent: Node3D) -> void:
	var g := _make_group(parent, "SideAislesAndCompressors")
	var mat_basalt := F29Materials.wet_cold_basalt_floor()
	var mat_iron := F29Materials.ammonia_compressor_iron()
	var mat_brass := F29Materials.brass_cutoff_valve()
	var mat_verdigris := F29Materials.verdigris_valve_marker()
	var mat_edge := F29Materials.white_frost_ice_edge()

	# E0 (0.0m) 西侧软木主廊与防滑冰砖台（X in [1.2..6.0], Z in [1.2..26.8]，可走）
	_add_box(g, "WestCorkCorridor_E0", Vector3(3.6, -0.35, 14.0), Vector3(4.8, 0.7, 25.6), mat_basalt, true, true)
	_add_box(g, "WestChamberCurb_E0", Vector3(5.92, 0.16, 14.0), Vector3(0.24, 0.32, 16.0), mat_edge, true, false)

	# E0 (0.0m) 东侧氨压机房地坪（X in [18.0..22.8], Z in [1.2..26.8]，可走）
	_add_box(g, "EastCompressorFloor_E0", Vector3(20.4, -0.35, 14.0), Vector3(4.8, 0.7, 25.6), mat_basalt, true, true)
	_add_box(g, "EastChamberCurb_E0", Vector3(18.08, 0.16, 14.0), Vector3(0.24, 0.32, 16.0), mat_edge, true, false)

	# E-1 (-4.0m) 东西盐水管廊（X in [1.2..6.0] 与 [18.0..22.8]，可走）
	_add_box(g, "WestBrineGallery_Em1", Vector3(3.6, -4.35, 14.0), Vector3(4.8, 0.7, 25.6), mat_basalt, true, true)
	_add_box(g, "EastBrineGallery_Em1", Vector3(20.4, -4.35, 14.0), Vector3(4.8, 0.7, 25.6), mat_basalt, true, true)
	# 东盐水管廊双列冷盐水主管与黄铜截止阀
	for py: float in [-2.8, -1.8]:
		_add_cylinder(g, "BrineMainPipe_%.1f" % py, Vector3(21.8, py, 14.0), 0.24, 24.0, mat_iron, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cylinder(g, "BrineValve_%.1f" % py, Vector3(21.4, py, 14.0), 0.20, 0.12, mat_brass, Vector3(0.0, 0.0, PI * 0.5))

	# 7×4m 铸铁柱网（X=6.0 与 X=18.0，Z=4, 8, 12, 16, 20, 24，通高 E-2..E2）
	for i: int in range(6):
		var cz: float = 4.0 + float(i) * 4.0
		_add_box(g, "CastIronColW_%d" % i, Vector3(6.0, 0.0, cz), Vector3(0.42, 15.6, 0.42), mat_iron, true, false)
		_add_box(g, "CastIronColE_%d" % i, Vector3(18.0, 0.0, cz), Vector3(0.42, 15.6, 0.42), mat_iron, true, false)

	# 东侧 2 座大型林德卧式氨压缩机（X=20.6, Z=10.0 与 Z=18.0, Y=0.0m）
	for c_idx: int in range(2):
		var cz: float = 10.0 if c_idx == 0 else 18.0
		_add_box(g, "AmmoniaCompBase_%d" % c_idx, Vector3(20.6, 0.45, cz), Vector3(2.2, 0.9, 3.2), mat_iron, true, false)
		_add_cylinder(g, "AmmoniaCompCyl_%d" % c_idx, Vector3(20.6, 1.35, cz), 0.58, 2.8, mat_iron, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cylinder(g, "AmmoniaFlywheel_%d" % c_idx, Vector3(19.3, 1.35, cz), 0.92, 0.18, mat_verdigris, Vector3(0.0, 0.0, PI * 0.5))
		_add_cylinder(g, "AmmoniaGauge_%d" % c_idx, Vector3(19.4, 2.2, cz + 1.1), 0.20, 0.10, mat_brass, Vector3(0.0, 0.0, PI * 0.5))


# ==============================================================================
# 4. 中央冰窖主腔底部 E-2(-8m) 融水集水沟防滑钢格栅道与盐水盘管迷宫
#    （中央 E-1..E1 空腔精确留空给 SA-04 动态亚稳态冰面 ab_metastable_ice！）
# ==============================================================================
func _build_em2_meltwater_and_coil_labyrinth(parent: Node3D) -> void:
	var g := _make_group(parent, "Em2MeltwaterAndCoilLabyrinth")
	var mat_basalt := F29Materials.wet_cold_basalt_floor()
	var mat_iron := F29Materials.ammonia_compressor_iron()
	var mat_edge := F29Materials.white_frost_ice_edge()

	# E-2(-8.0m) 冰窖底部全底板（X in [1.2..22.8], Z in [1.2..26.8]，可走）
	_add_box(g, "VaultBottomFloor_Em2", Vector3(12.0, -8.35, 14.0), Vector3(21.6, 0.7, 25.6), mat_basalt, true, true)
	# 中央融水集水沟防滑钢格栅道（X=12.0, Z in [6..22]，可走）
	_add_box(g, "MeltwaterGrateWalk", Vector3(12.0, -7.94, 14.0), Vector3(2.2, 0.12, 16.0), mat_iron, true, true)

	# 底部盐水盘管迷宫（5 组纵横覆霜铸铁冷盘管，留出 1.6m 检修通行道）
	for row: int in range(5):
		var cz: float = 8.0 + float(row) * 3.0
		var shift_x: float = -1.8 if (row % 2 == 0) else 1.8
		_add_box(g, "BrineCoilBank_%d" % row, Vector3(12.0 + shift_x, -7.15, cz), Vector3(5.8, 1.5, 0.45), mat_iron, true, false)
		_add_box(g, "BrineCoilFrost_%d" % row, Vector3(12.0 + shift_x, -6.36, cz), Vector3(5.8, 0.12, 0.50), mat_edge, false, false)

	# 西侧 E-2 -> E-1 24° 防滑钢梯坡（防落入冰窖底软锁，可走）
	var ramp := Node3D.new()
	ramp.name = "VaultEscapeRamp_Em2_Em1"
	ramp.position = Vector3(3.6, -6.0, 14.0)
	ramp.rotation = Vector3(0.42, 0.0, 0.0)
	g.add_child(ramp)
	_add_box(ramp, "Deck", Vector3(0.0, -0.22, 0.0), Vector3(1.8, 0.44, 9.8), mat_iron, true, true)


# ==============================================================================
# 5. E1(+4m) 冰柱林架空木格栅栈道与 E2(+8m) 蒸发排管猫道/吊冰天车梁
# ==============================================================================
func _build_e1_icicle_catwalk_and_hoist(parent: Node3D) -> void:
	var g := _make_group(parent, "E1IcicleCatwalkAndHoist")
	var mat_cork := F29Materials.cork_insulation_panel()
	var mat_iron := F29Materials.ammonia_compressor_iron()
	var mat_ice := F29Materials.solid_metastable_ice()
	var mat_edge := F29Materials.white_frost_ice_edge()

	# E1(+4.0m) 环绕中央冰窖主腔的架空木格栅栈道（避开中央 8×14m 冰窖空腔）
	_add_box(g, "E1_Catwalk_W", Vector3(6.6, 3.85, 14.0), Vector3(1.4, 0.28, 16.0), mat_cork, true, true)
	_add_box(g, "E1_Catwalk_E", Vector3(17.4, 3.85, 14.0), Vector3(1.4, 0.28, 16.0), mat_cork, true, true)
	_add_box(g, "E1_Catwalk_S", Vector3(12.0, 3.85, 22.4), Vector3(12.2, 0.28, 1.6), mat_cork, true, true)
	_add_box(g, "E1_CatwalkEdge_W", Vector3(7.28, 4.02, 14.0), Vector3(0.12, 0.08, 16.0), mat_edge, false, false)
	_add_box(g, "E1_CatwalkEdge_E", Vector3(16.72, 4.02, 14.0), Vector3(0.12, 0.08, 16.0), mat_edge, false, false)

	# E2 顶置吊冰天车双工字钢大梁（X=7.2 与 X=16.8, Y=7.1m）
	_add_box(g, "IceHoistBeam_W", Vector3(7.2, 7.1, 14.0), Vector3(0.36, 0.50, 24.0), mat_iron, false, false)
	_add_box(g, "IceHoistBeam_E", Vector3(16.8, 7.1, 14.0), Vector3(0.36, 0.50, 24.0), mat_iron, false, false)

	# 冰柱林半透明悬冰柱（沿东西主腔边缘垂挂，严格零阴影、无遮挡器）
	for k: int in range(6):
		var iz: float = 8.0 + float(k) * 2.4
		for ix: float in [6.9, 17.1]:
			var icicle := _add_cylinder(g, "Icicle_%.0f_%d" % [ix, k], Vector3(ix, 5.8, iz), 0.14, 2.6 + float(k % 2) * 0.8, mat_ice, Vector3.ZERO)
			icicle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 三态变体特征（B: 极寒闪冻冰幔；C: 震裂氨管、散落冰粉堆与青焰泄漏区）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_ice := F29Materials.solid_metastable_ice()
	var mat_frost := F29Materials.white_frost_ice_edge()
	var mat_iron := F29Materials.ammonia_compressor_iron()
	var mat_blue := F29Materials.blue_flame_ammonia_glow()

	if variant_mode == 1:
		# B_FlashFreezeW3P3：主腔东西边缘垂落厚重半透明闪冻冰幔（严格零阴影、无遮挡器）
		var ic_w := _add_box_mesh(g, "FlashFreezeCurtain_W", Vector3(6.45, 1.8, 14.0), Vector3(0.35, 3.6, 14.0), mat_ice)
		ic_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ic_e := _add_box_mesh(g, "FlashFreezeCurtain_E", Vector3(17.55, 1.8, 14.0), Vector3(0.35, 3.6, 14.0), mat_ice)
		ic_e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif variant_mode == 2:
		# C_BlueFlameShatter：东侧震裂氨管 + 散落冰粉堆 + 冷青氨气泄漏青焰区（严格零阴影）
		var broken_pipe := Node3D.new()
		broken_pipe.name = "ShatteredAmmoniaPipe"
		broken_pipe.position = Vector3(18.6, 1.7, 14.0)
		broken_pipe.rotation = Vector3(0.24, 0.35, -0.45)
		g.add_child(broken_pipe)
		_add_cylinder(broken_pipe, "PipeSeg", Vector3.ZERO, 0.22, 3.6, mat_iron, Vector3(PI * 0.5, 0.0, 0.0))

		# 散落冰粉堆（可走）
		_add_box(g, "IcePowderMound_1", Vector3(19.2, 0.28, 12.6), Vector3(2.4, 0.56, 2.2), mat_frost, true, true)
		_add_box(g, "IcePowderMound_2", Vector3(18.8, 0.24, 15.8), Vector3(2.0, 0.48, 2.6), mat_frost, true, true)

		# 3 簇冷青液氨泄漏青焰区（严格不投阴影）
		for k: int in range(3):
			var fz: float = 11.8 + float(k) * 2.2
			var flame := _add_box_mesh(g, "AmmoniaBlueFlame_%d" % k, Vector3(18.5, 1.45, fz), Vector3(2.2, 1.4, 1.2), mat_blue)
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 7. E2 顶部蒸发翅片排管 MultiMeshInstance3D 合批
# ==============================================================================
func _build_evaporator_fins_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for i: int in range(18):
		var fz: float = 5.5 + float(i) * 1.0
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(8.5, 7.15, fz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(15.5, 7.15, fz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 0.32, 0.08)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "EvaporatorCoilFins_MM"
	mmi.multimesh = mm
	mmi.material_override = F29Materials.ammonia_compressor_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 8. 厚绝热混凝土外墙 OccluderInstance3D（半透明冰壁严禁遮挡！）
# ==============================================================================
func _build_insulated_wall_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "InsulatedWallOccluders")
	# 西 1.2m 厚绝热外墙
	_add_occluder_box(g, "Occ_InsulWall_W", Vector3(0.6, 0.0, 14.0), Vector3(0.8, 15.2, 26.8))
	# 东 1.2m 厚绝热外墙（避开 E-1 检修门 Z in [12.8..15.2]）
	_add_occluder_box(g, "Occ_InsulWall_E_Top", Vector3(23.4, 4.0, 14.0), Vector3(0.8, 7.4, 26.8))
	_add_occluder_box(g, "Occ_InsulWall_E_Sub", Vector3(23.4, -6.0, 14.0), Vector3(0.8, 3.4, 26.8))
	# 南北 1.2m 厚绝热端墙两侧实心段（避开中央 E0 气闸主口）
	_add_occluder_box(g, "Occ_EndWall_NW", Vector3(4.75, 0.0, 0.6), Vector3(8.6, 15.2, 0.8))
	_add_occluder_box(g, "Occ_EndWall_NE", Vector3(19.25, 0.0, 0.6), Vector3(8.6, 15.2, 0.8))
	_add_occluder_box(g, "Occ_EndWall_SW", Vector3(4.75, 0.0, 27.4), Vector3(8.6, 15.2, 0.8))
	_add_occluder_box(g, "Occ_EndWall_SE", Vector3(19.25, 0.0, 27.4), Vector3(8.6, 15.2, 0.8))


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
