@tool
class_name F33BuriedTenementsAndVaultCapComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F33 · 玛丽金街被埋地下旧街（S07-02，爱丁堡玛丽金街，20×16×36m）
## SA-02：上层 1.20m 巨型承重砖石筒拱基础（WWR=0%，明敷赭石色包箍蒸汽管直指 F37）、
##        被埋中央 <=21° 花岗岩陡巷旧街（南 Y=-10m 缓升至北 Y=-6m）、
##        东西两侧三层被埋暗褐砂岩排屋（0.60m 墙 + 1.00m 外挡土墙、室内净高 3.40m、假外窗与破壁门洞）。
## 统一坐标系：X in [0..20m]，Y in [-12..+4m]（E-3=-12m 至 E1=+4m），Z in [0..36m]。
## 5 个预留端口：F33_N_Em1, F33_S_E1, F33_E_E0, F33_W_E0, F33_UP_E2。
## 约束：全部材质使用 F33Mats，零占位；渗水与壁灯严格 SHADOW_CASTING_SETTING_OFF；
##       OccluderInstance3D 仅锚定实心外挡土墙、实心石屋核与封顶筒拱腹。

const F33Mats = preload("res://levels/liminal_64/batch_05/f33/F33Materials.gd")

const FOOTPRINT_X: float = 20.0
const FOOTPRINT_Z: float = 36.0
const BASE_Y: float = -12.0
const TOP_Y: float = 4.0

@export_enum("A_CanonicalBuriedClose", "B_PneumaticCellarOpenP2", "C_FloodedShopBridgeW3") var variant_mode: int = 0:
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
	root.name = "F33MaryKingsCloseRoot"
	_mark_generated(root)
	add_child(root)

	_build_upper_barrel_vault_cap_and_pipes(root)
	_build_buried_central_steep_street(root)
	_build_outer_retaining_and_end_walls(root)
	_build_buried_tenements_three_floors(root)
	_build_variant_features(root)
	_build_sconces_and_numbers_multimesh(root)
	_build_tenement_and_vault_occluders(root)


# ==============================================================================
# 1. 上层 1.20m 厚巨型承重砖石筒拱基础（Y=+2.8..+4.0m，WWR=0%，仅留 F33_UP_E2 格栅口）
#    + 每 4m 承重肋拱与明敷赭石色包箍蒸汽管直指 F37
# ==============================================================================
func _build_upper_barrel_vault_cap_and_pipes(parent: Node3D) -> void:
	var g := _make_group(parent, "UpperVaultCapAndSteamPipes")
	var mat_stone := F33Mats.damp_dark_sandstone_wall()
	var mat_ochre := F33Mats.ochre_steam_pipe()
	var mat_tar := F33Mats.tar_black_timber_brace()
	var mat_brass := F33Mats.brass_wall_lamp_valve()

	# 1.20m 厚巨型承重封顶基础板（Y in [+2.8..+4.0m]），仅中央 Z in [16.5..19.5], X in [8.5..11.5] 留 F33_UP_E2 通风井格栅口
	_add_box(g, "VaultCap_N", Vector3(10.0, 3.4, 8.25), Vector3(20.0, 1.20, 16.5), mat_stone, true, true)
	_add_box(g, "VaultCap_S", Vector3(10.0, 3.4, 27.75), Vector3(20.0, 1.20, 16.5), mat_stone, true, true)
	_add_box(g, "VaultCap_MidW", Vector3(4.25, 3.4, 18.0), Vector3(8.5, 1.20, 3.0), mat_stone, true, true)
	_add_box(g, "VaultCap_MidE", Vector3(15.75, 3.4, 18.0), Vector3(8.5, 1.20, 3.0), mat_stone, true, true)

	# F33_UP_E2 3×3m 通风井铸铁格栅口（零阴影）
	for b: int in range(4):
		var off: float = -1.1 + float(b) * 0.74
		var gx := _add_box_mesh(g, "VentGrilleX_%d" % b, Vector3(10.0 + off, 3.85, 18.0), Vector3(0.08, 0.14, 3.0), mat_tar)
		gx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gz := _add_box_mesh(g, "VentGrilleZ_%d" % b, Vector3(10.0, 3.85, 18.0 + off), Vector3(3.0, 0.14, 0.08), mat_tar)
		gz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 沿 Z 每 4.0m 一道巨型承重砖石拱肋（削平旧屋屋顶，拱腹位于 Y=+1.6..+2.8m）
	for i: int in range(10):
		var rz: float = float(i) * 4.0
		_add_box(g, "VaultRibMain_%02d" % i, Vector3(10.0, 2.45, rz), Vector3(18.0, 0.72, 0.52), mat_stone, true, false)
		_add_box(g, "VaultHaunchW_%02d" % i, Vector3(7.4, 1.95, rz), Vector3(1.4, 1.0, 0.52), mat_stone, false, false)
		_add_box(g, "VaultHaunchE_%02d" % i, Vector3(12.6, 1.95, rz), Vector3(1.4, 1.0, 0.52), mat_stone, false, false)

	# 拱顶明敷双列赭石色包箍蒸汽管直指 F37（X=8.45 与 X=11.55, Y=+2.05m, 全长 Z in [0..36]）
	for px: float in [8.45, 11.55]:
		_add_cylinder(g, "OchreSteamPipe_%.2f" % px, Vector3(px, 2.05, 18.0), 0.22, 36.0, mat_ochre, Vector3(PI * 0.5, 0.0, 0.0))
		for c_idx: int in range(9):
			var cz: float = 2.0 + float(c_idx) * 4.0
			_add_cylinder(g, "PipeHoop_%.0f_%d" % [px * 10.0, c_idx], Vector3(px, 2.05, cz), 0.26, 0.14, mat_tar, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cylinder(g, "SteamValve_%.0f" % (px * 10.0), Vector3(px, 1.72, 18.0), 0.18, 0.12, mat_brass, Vector3.ZERO)


# ==============================================================================
# 2. 被埋中央旧街（X in [8..12], Z in [0..36]，平滑 <=21° 花岗岩陡巷路面）
#    南低端 Z=36 (Y=-10.0m，通高 10.8m+) 缓升至北高端 Z=0 (Y=-6.0m，通高 6.8m+)
# ==============================================================================
func _build_buried_central_steep_street(parent: Node3D) -> void:
	var g := _make_group(parent, "BuriedCentralCloseStreet")
	var mat_cobble := F33Mats.worn_granite_steep_cobble()
	var mat_sill := F33Mats.pale_sandstone_windowsill()
	var mat_tar := F33Mats.tar_black_timber_brace()
	var mat_stone := F33Mats.damp_dark_sandstone_wall()

	# 连续平滑花岗岩陡巷路面（总长 36m 爬升 4.0m -> 倾角 atan(4/36)=6.34° <= 21°，分 4 段无缝衔接）
	var slope_rad: float = atan2(4.0, 36.0)
	var seg_len: float = sqrt(9.0 * 9.0 + 1.0 * 1.0)
	for s: int in range(4):
		var z_center: float = 31.5 - float(s) * 9.0
		var y_center: float = -9.5 + float(s) * 1.0
		var seg := Node3D.new()
		seg.name = "SteepStreetSeg_%d" % s
		seg.position = Vector3(10.0, y_center, z_center)
		seg.rotation = Vector3(slope_rad, 0.0, 0.0)
		g.add_child(seg)
		_add_box(seg, "GraniteCobble", Vector3(0.0, -0.35, 0.0), Vector3(4.2, 0.70, seg_len + 0.12), mat_cobble, true, true)
		# 两侧磨白砂岩路缘石阶带
		_add_box(seg, "CurbW", Vector3(-1.95, 0.05, 0.0), Vector3(0.26, 0.14, seg_len + 0.10), mat_sill, false, false)
		_add_box(seg, "CurbE", Vector3(1.95, 0.05, 0.0), Vector3(0.26, 0.14, seg_len + 0.10), mat_sill, false, false)

		# 陡巷下方实心填土基座（防下方透空）
		var fill_h: float = (y_center - 0.5) - BASE_Y
		if fill_h > 0.2:
			_add_box(g, "StreetSubFill_%d" % s, Vector3(10.0, BASE_Y + fill_h * 0.5, z_center), Vector3(4.2, fill_h, 9.0), mat_stone, false, false)

	# 跨巷焦油黑木支撑横梁（顶住东西倾斜砂岩排屋立面，Y=-2.6m 与 Y=+0.9m）
	for bz: float in [6.0, 14.0, 22.0, 30.0]:
		_add_box(g, "StreetTimberBraceLow_%.0f" % bz, Vector3(10.0, -2.6, bz), Vector3(4.4, 0.34, 0.34), mat_tar, true, true)
		_add_box(g, "StreetTimberBraceHigh_%.0f" % bz, Vector3(10.0, 0.9, bz), Vector3(4.4, 0.34, 0.34), mat_tar, true, true)


# ==============================================================================
# 3. 外围 1.00m 挡土墙与南北端墙（精确预留 F33_N_Em1, F33_S_E1, F33_E_E0, F33_W_E0）
# ==============================================================================
func _build_outer_retaining_and_end_walls(parent: Node3D) -> void:
	var g := _make_group(parent, "OuterRetainingAndEndWalls")
	var mat_stone := F33Mats.damp_dark_sandstone_wall()
	var mat_sill := F33Mats.pale_sandstone_windowsill()

	# 东西 1.00m 厚外挡土墙（X=0.5 与 X=19.5，Y in [-12..+2.8]），在 Z in [16..20], Y in [0..2.8] 留出 F33_W_E0 / F33_E_E0
	for side_idx: int in range(2):
		var wx: float = 0.5 if side_idx == 0 else 19.5
		var stag: String = "W" if side_idx == 0 else "E"
		_add_box(g, "RetainWall_%s_N" % stag, Vector3(wx, -4.6, 8.0), Vector3(1.0, 14.8, 16.0), mat_stone, true, false)
		_add_box(g, "RetainWall_%s_S" % stag, Vector3(wx, -4.6, 28.0), Vector3(1.0, 14.8, 16.0), mat_stone, true, false)
		_add_box(g, "RetainWall_%s_Sub" % stag, Vector3(wx, -6.0, 18.0), Vector3(1.0, 12.0, 4.0), mat_stone, true, false)
		_add_box(g, "PortSill_%s_E0" % stag, Vector3(wx, 0.04, 18.0), Vector3(1.10, 0.12, 4.2), mat_sill, false, false)

	# 北端墙（Z=0.5）：精确留出 F33_N_Em1 (X in [8..12], Y in [-6.0..-2.0])
	_add_box(g, "EndWallN_W", Vector3(4.0, -4.6, 0.5), Vector3(8.0, 14.8, 1.0), mat_stone, true, false)
	_add_box(g, "EndWallN_E", Vector3(16.0, -4.6, 0.5), Vector3(8.0, 14.8, 1.0), mat_stone, true, false)
	_add_box(g, "EndWallN_Sub", Vector3(10.0, -9.0, 0.5), Vector3(4.0, 6.0, 1.0), mat_stone, true, false)
	_add_box(g, "EndWallN_Top", Vector3(10.0, 0.4, 0.5), Vector3(4.0, 4.8, 1.0), mat_stone, true, false)

	# 南端墙（Z=35.5）：精确留出 F33_S_E1 (X in [7..13], Y in [-10.0..+2.8] 贯通街口)
	_add_box(g, "EndWallS_W", Vector3(3.5, -4.6, 35.5), Vector3(7.0, 14.8, 1.0), mat_stone, true, false)
	_add_box(g, "EndWallS_E", Vector3(16.5, -4.6, 35.5), Vector3(7.0, 14.8, 1.0), mat_stone, true, false)
	_add_box(g, "EndWallS_Sub", Vector3(10.0, -11.0, 35.5), Vector3(6.0, 2.0, 1.0), mat_stone, true, false)


# ==============================================================================
# 4. 东西被埋暗褐砂岩排屋（西 X in [1..8], 东 X in [12..19]）
#    三层 0.60m 厚实心旧木楼板（室内净高 3.40m）+ 面向暗街假外窗与破壁门洞
# ==============================================================================
func _build_buried_tenements_three_floors(parent: Node3D) -> void:
	var g := _make_group(parent, "BuriedSandstoneTenements")
	var mat_stone := F33Mats.damp_dark_sandstone_wall()
	var mat_oak := F33Mats.aged_oak_tenement_floor()
	var mat_sill := F33Mats.pale_sandstone_windowsill()
	var mat_tar := F33Mats.tar_black_timber_brace()

	for side_idx: int in range(2):
		var floor_cx: float = 4.5 if side_idx == 0 else 15.5
		var facade_x: float = 7.7 if side_idx == 0 else 12.3 # 0.60m 临街外墙
		var inward: float = 1.0 if side_idx == 0 else -1.0
		var stag: String = "W" if side_idx == 0 else "E"

		# 三层 0.60m 厚实心旧木楼板（Y = -8.0, -4.0, 0.0m，层高 4.0m -> 室内净高 3.40m，全可走）
		for lvl_idx: int in range(3):
			var ly: float = -8.0 + float(lvl_idx) * 4.0
			_add_box(g, "TenementFloor_%s_L%d" % [stag, lvl_idx], Vector3(floor_cx, ly - 0.30, 18.0), Vector3(6.4, 0.60, 34.0), mat_oak, true, true)

		# 6 开间（每开间 6m）临街 0.60m 砂岩立面：假外窗（带磨白砂岩窗台）与破壁门洞（Z=9, 18, 27）
		for bay: int in range(6):
			var z0: float = float(bay) * 6.0
			var z1: float = z0 + 6.0
			var zm: float = (z0 + z1) * 0.5
			var is_breach_bay: bool = (bay == 1 or bay == 2 or bay == 4)

			# 分户隔墙（Z=z0 处，留室内穿行门洞 X in [3.2..5.2] / [14.8..16.8]）
			if bay > 0:
				_add_box(g, "PartyWall_%s_%d_Out" % [stag, bay], Vector3((2.1 if side_idx == 0 else 17.9), -4.0, z0), Vector3(2.2, 12.0, 0.50), mat_stone, true, false)
				_add_box(g, "PartyWall_%s_%d_In" % [stag, bay], Vector3((6.3 if side_idx == 0 else 13.7), -4.0, z0), Vector3(2.2, 12.0, 0.50), mat_stone, true, false)

			# 临街立面下段（Y in [-10..-4]）：破壁门洞 bay 留 2.2×3.0m 门洞，其余实心砂岩墙+假外窗
			if is_breach_bay:
				_add_box(g, "FacadeLow_%s_%d_N" % [stag, bay], Vector3(facade_x, -7.0, z0 + 0.95), Vector3(0.60, 6.0, 1.9), mat_stone, true, false)
				_add_box(g, "FacadeLow_%s_%d_S" % [stag, bay], Vector3(facade_x, -7.0, z1 - 0.95), Vector3(0.60, 6.0, 1.9), mat_stone, true, false)
				_add_box(g, "FacadeLow_%s_%d_Top" % [stag, bay], Vector3(facade_x, -4.8, zm), Vector3(0.60, 1.6, 2.2), mat_stone, true, false)
			else:
				_add_box(g, "FacadeLow_%s_%d" % [stag, bay], Vector3(facade_x, -7.0, zm), Vector3(0.60, 6.0, 6.0), mat_stone, true, false)

			# 临街立面中上段（Y in [-4..+2.8]）：留面向暗街的假外窗窗洞（1.6×2.0m）与磨白砂岩窗台
			_add_box(g, "FacadeMid_%s_%d_N" % [stag, bay], Vector3(facade_x, -0.6, z0 + 1.1), Vector3(0.60, 6.8, 2.2), mat_stone, true, false)
			_add_box(g, "FacadeMid_%s_%d_S" % [stag, bay], Vector3(facade_x, -0.6, z1 - 1.1), Vector3(0.60, 6.8, 2.2), mat_stone, true, false)
			_add_box(g, "FacadeMid_%s_%d_Band0" % [stag, bay], Vector3(facade_x, -3.5, zm), Vector3(0.60, 1.0, 1.6), mat_stone, true, false)
			_add_box(g, "FacadeMid_%s_%d_Band1" % [stag, bay], Vector3(facade_x, -0.3, zm), Vector3(0.60, 1.4, 1.6), mat_stone, true, false)
			_add_box(g, "FacadeMid_%s_%d_Top" % [stag, bay], Vector3(facade_x, 2.4, zm), Vector3(0.60, 0.8, 1.6), mat_stone, true, false)
			# 磨白砂岩假外窗台与黑木窗框
			for wy: float in [-3.0, 0.4]:
				_add_box(g, "FakeWinSill_%s_%d_%.0f" % [stag, bay, wy], Vector3(facade_x + inward * 0.22, wy, zm), Vector3(0.36, 0.16, 1.85), mat_sill, false, false)
				_add_box(g, "FakeWinMull_%s_%d_%.0f" % [stag, bay, wy], Vector3(facade_x, wy + 1.0, zm), Vector3(0.14, 1.9, 0.12), mat_tar, false, false)

		# 排屋内部 24° 旧木斜梯（连通 -8 -> -4 -> 0m 三层楼板防软锁）
		var stair_x: float = 2.6 if side_idx == 0 else 17.4
		for st: int in range(2):
			var sy: float = -6.0 + float(st) * 4.0
			var sz: float = 12.0 if st == 0 else 24.0
			var sn := Node3D.new()
			sn.name = "TenementStair_%s_%d" % [stag, st]
			sn.position = Vector3(stair_x, sy, sz)
			sn.rotation = Vector3(0.41, 0.0, 0.0)
			g.add_child(sn)
			_add_box(sn, "Deck", Vector3(0.0, -0.20, 0.0), Vector3(1.6, 0.40, 9.8), mat_oak, true, true)


# ==============================================================================
# 5. 三态变体特征（A: 暗沟浅渗水；B: 气动地窖门开启；C: 淹没街底+二层跨巷商铺木桥）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_water := F33Mats.dark_seepage_water()
	var mat_oak := F33Mats.aged_oak_tenement_floor()
	var mat_sill := F33Mats.pale_sandstone_windowsill()
	var mat_tar := F33Mats.tar_black_timber_brace()
	var mat_brass := F33Mats.brass_wall_lamp_valve()

	if variant_mode == 0:
		# A_CanonicalBuriedClose：南低端暗沟浅渗水（Y=-9.75m，零阴影）
		var seep := _add_box_mesh(g, "StreetGutterSeepage", Vector3(10.0, -9.75, 31.0), Vector3(3.8, 0.05, 10.0), mat_water)
		seep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 西/东地窖气动铁木门关闭
		_add_box(g, "CellarDoorClosed_W", Vector3(7.95, -6.5, 18.0), Vector3(0.20, 3.0, 2.2), mat_tar, true, false)
	elif variant_mode == 1:
		# B_PneumaticCellarOpenP2：气动地窖门向街内敞开 + 黄铜高压气阀外显
		var open_d := Node3D.new()
		open_d.name = "PneumaticCellarDoorOpen_W"
		open_d.position = Vector3(8.7, -6.5, 16.9)
		open_d.rotation = Vector3(0.0, 1.25, 0.0)
		g.add_child(open_d)
		_add_box(open_d, "DoorLeaf", Vector3.ZERO, Vector3(0.20, 3.0, 2.2), mat_tar, true, false)
		_add_cylinder(g, "PneumaticBrassValve_W", Vector3(8.15, -5.2, 16.5), 0.24, 0.14, mat_brass, Vector3(0.0, 0.0, PI * 0.5))
	elif variant_mode == 2:
		# C_FloodedShopBridgeW3：深暗地下水淹没旧街至 Y=-5.4m（零阴影），二层窗口架设 3 座跨巷商铺木桥（可走）
		var flood := _add_box_mesh(g, "FloodedCloseWater_W3", Vector3(10.0, -5.4, 24.0), Vector3(4.1, 0.08, 24.0), mat_water)
		flood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for bz: float in [9.0, 18.0, 27.0]:
			_add_box(g, "ShopWindowBridge_%.0f" % bz, Vector3(10.0, -4.15, bz), Vector3(4.6, 0.30, 1.8), mat_oak, true, true)
			_add_box(g, "ShopBridgeEdge_%.0f" % bz, Vector3(10.0, -3.98, bz - 0.85), Vector3(4.6, 0.08, 0.12), mat_sill, false, false)


# ==============================================================================
# 6. 2300K 石墙煤气壁灯与白瓷旧门牌 MultiMeshInstance3D 合批
# ==============================================================================
func _build_sconces_and_numbers_multimesh(parent: Node3D) -> void:
	var lamp_xforms: Array[Transform3D] = []
	var plate_xforms: Array[Transform3D] = []
	for bay: int in range(6):
		var bz: float = float(bay) * 6.0 + 3.0
		var sy: float = -9.5 + float(5 - bay) * 0.65
		lamp_xforms.append(Transform3D(Basis.IDENTITY, Vector3(8.12, sy + 2.8, bz)))
		lamp_xforms.append(Transform3D(Basis.IDENTITY, Vector3(11.88, sy + 2.8, bz)))
		plate_xforms.append(Transform3D(Basis.IDENTITY, Vector3(8.05, sy + 2.1, bz + 1.4)))
		plate_xforms.append(Transform3D(Basis.IDENTITY, Vector3(11.95, sy + 2.1, bz - 1.4)))

	var mm_l := MultiMesh.new()
	mm_l.transform_format = MultiMesh.TRANSFORM_3D
	var bm_l := BoxMesh.new()
	bm_l.size = Vector3(0.22, 0.36, 0.22)
	mm_l.mesh = bm_l
	mm_l.instance_count = lamp_xforms.size()
	for i: int in range(lamp_xforms.size()):
		mm_l.set_instance_transform(i, lamp_xforms[i])
	var mmi_l := MultiMeshInstance3D.new()
	mmi_l.name = "StreetGasSconces_MM"
	mmi_l.multimesh = mm_l
	mmi_l.material_override = F33Mats.warm_gas_sconce_glass()
	mmi_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_l)

	var mm_p := MultiMesh.new()
	mm_p.transform_format = MultiMesh.TRANSFORM_3D
	var bm_p := BoxMesh.new()
	bm_p.size = Vector3(0.06, 0.28, 0.42)
	mm_p.mesh = bm_p
	mm_p.instance_count = plate_xforms.size()
	for i: int in range(plate_xforms.size()):
		mm_p.set_instance_transform(i, plate_xforms[i])
	var mmi_p := MultiMeshInstance3D.new()
	mmi_p.name = "HouseNumberPlates_MM"
	mmi_p.multimesh = mm_p
	mmi_p.material_override = F33Mats.white_porcelain_house_number()
	mmi_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_p)


# ==============================================================================
# 7. 实心石屋核、外挡土墙与封顶筒拱腹 OccluderInstance3D（避开所有 5 端口）
# ==============================================================================
func _build_tenement_and_vault_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "TenementAndVaultOccluders")
	# 东西 1.00m 实心外挡土墙南北段（避开中央 Z in [16..20] E0 端口）
	_add_occluder_box(g, "Occ_RetainW_N", Vector3(0.5, -4.6, 8.0), Vector3(0.6, 14.0, 15.2))
	_add_occluder_box(g, "Occ_RetainW_S", Vector3(0.5, -4.6, 28.0), Vector3(0.6, 14.0, 15.2))
	_add_occluder_box(g, "Occ_RetainE_N", Vector3(19.5, -4.6, 8.0), Vector3(0.6, 14.0, 15.2))
	_add_occluder_box(g, "Occ_RetainE_S", Vector3(19.5, -4.6, 28.0), Vector3(0.6, 14.0, 15.2))
	# 上层 1.20m 实心砖石封顶基础南北段（避开中央 F33_UP_E2 格栅口）
	_add_occluder_box(g, "Occ_VaultCap_N", Vector3(10.0, 3.4, 8.0), Vector3(18.8, 0.8, 15.4))
	_add_occluder_box(g, "Occ_VaultCap_S", Vector3(10.0, 3.4, 28.0), Vector3(18.8, 0.8, 15.4))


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
