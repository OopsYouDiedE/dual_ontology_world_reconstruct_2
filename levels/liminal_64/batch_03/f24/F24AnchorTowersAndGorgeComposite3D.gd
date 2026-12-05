@tool
class_name F24AnchorTowersAndGorgeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F24 · 峡谷铁索吊桥与输水压力管（S10-05，16×24×48m）
## SA-02：东西两端 8m 重力方石桥塔与岩体锚碇室、E-2 峡谷尾水渠与 E-1 混凝土镇墩、
##        吊桥两端固定进桥段（中跨 Z in [18..30] 精确留空给 SA-04 SuspensionMidDeckBody）、
##        主悬索抛物线钢缆与 E0 下层副索桥保底回环复合结构。
## 统一坐标系：
##   - X in [0..16m]（北侧 X=3.5 铁索吊桥、中央 X=5.5..9.5 4m 深渊、南侧 X=10.8/13.2 双列压力管）
##   - Y in [-8..+16m]（E-2=-8 尾水渠、E-1=-4 镇墩、E0=0 锚碇与副索桥、E1=+4 吊桥低位、
##                      E2=+8 管顶与高位吊桥、E3=+12 塔顶鞍座、E4=+16 塔尖）
##   - Z in [0..48m]（西桥塔 0..8、中央 32m 峡谷跨 8..40、东桥塔 40..48）
## 约束：全部材质使用 F24Materials，零占位；OccluderInstance3D 仅锚定两岸实心岩体与大型混凝土镇墩；
##       细拉杆、吊索、水幕、急流与灯罩严格 SHADOW_CASTING_SETTING_OFF。

const F24Materials := preload("res://levels/liminal_64/batch_03/f24/F24Materials.gd")

const FOOTPRINT_X: float = 16.0
const FOOTPRINT_Z: float = 48.0
const BASE_Y: float = -8.0
const TOP_Y: float = 16.0
const BRIDGE_X: float = 3.5
const CABLE_X_N: float = 2.0
const CABLE_X_S: float = 5.0

@export_enum("A_Canonical", "B_PressurizedH1C3", "C_RupturedWaterCurtain") var variant_mode: int = 0:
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
	root.name = "F24AnchorTowersRoot"
	_mark_generated(root)
	add_child(root)

	_build_anchor_towers(root)
	_build_gorge_tailrace_and_thrust_piers(root)
	_build_suspension_approaches_and_lower_bridge(root)
	_build_parabolic_cables_and_suspenders(root)
	_build_variant_features(root)
	_build_truss_posts_multimesh(root)
	_build_cliff_and_pier_occluders(root)


func _cable_y(z_pos: float) -> float:
	var u: float = (z_pos - 24.0) / 16.8
	return 8.4 + 3.8 * u * u


# ==============================================================================
# 1. 东西两端 8m 重力方石桥塔（1.2m 壁、6.4m 拱门）、岩体锚碇室与前池进水闸
# ==============================================================================
func _build_anchor_towers(parent: Node3D) -> void:
	var g := _make_group(parent, "GravityAnchorTowers")
	_build_single_tower(g, "WestAnchorTower", 0.0, 8.0, true)
	_build_single_tower(g, "EastAnchorTower", 40.0, 48.0, false)


func _build_single_tower(parent: Node3D, tower_name: String, z0: float, z1: float, is_west: bool) -> void:
	var tg := _make_group(parent, tower_name)
	var mat_granite := F24Materials.deep_blue_granite_cliff()
	var mat_pier := F24Materials.grey_plank_and_pier()
	var mat_steel := F24Materials.black_steel_cable_and_pipe()
	var mat_tread := F24Materials.brushed_steel_tread()
	var mat_brass := F24Materials.brass_relief_valve()
	var mat_bronze := F24Materials.bronze_copper_flow_ring()
	var mat_lamp := F24Materials.anchor_gaslamp_glow()

	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0 # 8.0m
	var inner_z: float = z1 - 0.6 if is_west else z0 + 0.6 # 7.4 or 40.6 (1.2m 壁厚)
	var outer_z: float = z0 + 0.6 if is_west else z1 - 0.6 # 0.6 or 47.4

	# E-2(-8m) .. E0(0m) 两岸实心花岗岩绝壁基座（全宽 16m，锚定 OccluderInstance3D）
	_add_box(tg, "CliffRockBase", Vector3(8.0, -4.0, cz), Vector3(16.0, 8.0, d), mat_granite, true, false)

	# E0(0.0m) 岩体锚碇室底板（连通南北双通道，全可走）
	_add_box(tg, "AnchorChamberFloor_E0", Vector3(8.0, -0.35, cz), Vector3(16.0, 0.7, d), mat_pier, true, true)
	# E1(+4.0m) 吊桥进桥层与前池进水闸平台（全可走）
	_add_box(tg, "BridgeDeckFloor_E1", Vector3(8.0, 3.65, cz), Vector3(16.0, 0.7, d), mat_pier, true, true)
	# E2(+8.0m) 塔中层管顶互通平台（全可走）
	_add_box(tg, "MidGalleryFloor_E2", Vector3(8.0, 7.65, cz), Vector3(16.0, 0.7, d), mat_pier, true, true)
	# E3(+12.0m) 塔顶鞍座台（全可走）
	_add_box(tg, "SaddleDeck_E3", Vector3(8.0, 11.65, cz), Vector3(16.0, 0.7, d), mat_pier, true, true)

	# 重力方石桥塔主墙（1.2m 壁厚，面向峡谷的内立面 inner_z 留出 6.4m 净高拱门：
	#   - 北侧吊桥拱门 X in [1.4..5.6], Y in [4.0..10.4] (6.4m 高!)
	#   - 北侧下层副索桥门洞 X in [2.0..5.0], Y in [0.0..3.6]
	#   - 南侧压力管穿墙圆箍孔与管顶门洞 X in [9.8..14.6], Y in [4.0..10.4]）
	# 三道纵贯 1.2m 厚方石塔柱墩（X=0.6 北外墩、X=7.6 中隔墩、X=15.4 南外墩，Y in [0..14.0]）
	_add_box(tg, "TowerWall_North", Vector3(0.6, 7.0, cz), Vector3(1.2, 14.0, d), mat_granite, true, false)
	_add_box(tg, "TowerWall_MidPier", Vector3(7.6, 7.0, inner_z), Vector3(2.4, 14.0, 1.2), mat_granite, true, false)
	_add_box(tg, "TowerWall_South", Vector3(15.4, 7.0, cz), Vector3(1.2, 14.0, d), mat_granite, true, false)
	# 面向峡谷侧 6.4m 拱门上横过梁（Y in [10.4..12.4]，形成经典双拱门塔立面）
	_add_box(tg, "ArchLintel_Inner", Vector3(8.0, 11.4, inner_z), Vector3(16.0, 2.0, 1.2), mat_granite, true, false)
	_add_box(tg, "ArchLintel_Trim", Vector3(8.0, 10.45, inner_z), Vector3(15.2, 0.24, 1.36), mat_tread, false, false)

	# 塔顶鞍座（E3 = +12.0m）铸铁索鞍与黄铜轴承销（X=2.0 与 X=5.0）
	for cx: float in [CABLE_X_N, CABLE_X_S]:
		_add_box(tg, "CableSaddle_%.0f" % cx, Vector3(cx, 12.25, inner_z), Vector3(0.75, 0.65, 1.6), mat_steel, true, false)
		_add_cylinder(tg, "SaddlePin_%.0f" % cx, Vector3(cx, 12.35, inner_z), 0.16, 1.0, mat_brass, Vector3(0.0, 0.0, PI * 0.5))

	# E4 (+16.0m) 桥塔双尖塔冠（位于北外墩 X=1.2 与南外墩 X=14.8）
	for sx: float in [1.2, 14.8]:
		_add_box(tg, "TowerCrown_%.0f" % sx, Vector3(sx, 14.6, inner_z), Vector3(2.0, 2.8, 2.0), mat_granite, true, false)
		_add_box(tg, "TowerSpire_%.0f" % sx, Vector3(sx, 16.2, inner_z), Vector3(1.1, 0.8, 1.1), mat_tread, false, false)

	# E0 锚碇室重型铸铁主缆锚碇墩（outer_z 处，X=2.0 / 5.0）
	for ax: float in [CABLE_X_N, CABLE_X_S]:
		_add_box(tg, "AnchorBlock_%.0f" % ax, Vector3(ax, 0.75, outer_z), Vector3(1.1, 1.5, 1.4), mat_steel, true, false)

	# 南侧前池进水闸（X in [10.0..14.0], Y=4.0..8.0）与双列压力管穿墙青铜箍套
	for px: float in [10.8, 13.2]:
		_add_cylinder(tg, "PenstockCollar_%.1f" % px, Vector3(px, 6.2, inner_z), 1.12, 1.35, mat_bronze, Vector3(PI * 0.5, 0.0, 0.0))
		_add_box(tg, "ForebaySluiceFrame_%.1f" % px, Vector3(px, 6.8, cz), Vector3(1.8, 3.2, 0.45), mat_steel, false, false)
		_add_cylinder(tg, "ForebayBrassValve_%.1f" % px, Vector3(px, 8.8, cz), 0.28, 0.14, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# 锚碇室与阀门站 2400K 煤气灯（零阴影）
	for ly: float in [2.6, 6.6]:
		var lamp := _add_box_mesh(tg, "TowerLamp_%.0f" % ly, Vector3(7.6, ly, cz), Vector3(0.28, 0.40, 0.28), mat_lamp)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 2. E-2(-8m) 峡谷尾水渠与急流泄洪槽 + E-1(-4m) 混凝土镇墩基座与环廊
# ==============================================================================
func _build_gorge_tailrace_and_thrust_piers(parent: Node3D) -> void:
	var g := _make_group(parent, "GorgeTailraceAndThrustPiers")
	var mat_granite := F24Materials.deep_blue_granite_cliff()
	var mat_pier := F24Materials.grey_plank_and_pier()
	var mat_steel := F24Materials.black_steel_cable_and_pipe()
	var mat_tread := F24Materials.brushed_steel_tread()
	var mat_water := F24Materials.high_pressure_water_jet()
	var mat_stain := F24Materials.verdigris_alkali_stain()

	# E-2 (-8.0m) 峡谷绝壁底板与尾水渠（Z in [8..40]）
	_add_box(g, "TailraceFloor_Em2", Vector3(8.0, -8.4, 24.0), Vector3(16.0, 0.8, 32.0), mat_granite, true, true)
	# 尾水渠两侧干道护堤（X in [0..4.5] 与 [11.5..16.0]，顶面 y=-7.2m，可走）
	_add_box(g, "TailraceWalk_N", Vector3(2.25, -7.6, 24.0), Vector3(4.5, 0.8, 32.0), mat_pier, true, true)
	_add_box(g, "TailraceWalk_S", Vector3(13.75, -7.6, 24.0), Vector3(4.5, 0.8, 32.0), mat_pier, true, true)

	# 峡谷中央泄洪急流水面（X in [4.5..11.5], y=-7.2m，严格不投阴影）
	var tail_water := _add_box_mesh(g, "TailraceRapidsWater", Vector3(8.0, -7.25, 24.0), Vector3(7.0, 0.08, 32.0), mat_water)
	tail_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 南侧压力管带大型混凝土镇墩基座（Z=14, 24, 34，X in [9.6..15.2]，从 E-2=-8m 升至 E-1=-4m 支墩顶 + 鞍座）
	var pier_zs: Array[float] = [14.0, 24.0, 34.0]
	for idx: int in range(pier_zs.size()):
		var pz: float = pier_zs[idx]
		# 实心混凝土大镇墩（锚定 OccluderInstance3D）
		_add_box(g, "ThrustPier_%d" % idx, Vector3(12.2, -5.6, pz), Vector3(5.2, 4.8, 3.6), mat_pier, true, true)
		# 镇墩顶双列压力管钢鞍座托架（延伸至 y=5.2m 承托双列压力管）
		_add_box(g, "PipeCradleFrame_%d" % idx, Vector3(12.0, 1.0, pz), Vector3(4.4, 8.4, 1.4), mat_steel, true, false)
		# 铜锈白碱水渍标定可踩管墩
		var st := _add_box_mesh(g, "PierStain_%d" % idx, Vector3(9.58, -4.6, pz), Vector3(0.06, 2.2, 3.0), mat_stain)
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# E-1 (-4.0m) 镇墩基座贯通检修环廊（沿 X=9.4 连接 3 座镇墩并接东西崖壁，可走）
	_add_box(g, "ThrustPierCatwalk_Em1", Vector3(9.4, -4.15, 24.0), Vector3(1.6, 0.30, 32.0), mat_tread, true, true)


# ==============================================================================
# 3. 吊桥两端固定进桥段（Z in [8..18] & [30..40], X=3.5, Y=4.0m，中跨 18..30 留空给 SA-04）
#    + E0(0m) 下层副索桥保底回环
# ==============================================================================
func _build_suspension_approaches_and_lower_bridge(parent: Node3D) -> void:
	var g := _make_group(parent, "SuspensionApproachesAndLowerBridge")
	var mat_pier := F24Materials.grey_plank_and_pier()
	var mat_steel := F24Materials.black_steel_cable_and_pipe()
	var mat_tread := F24Materials.brushed_steel_tread()

	# 两端固定 3.0m 宽加劲桁架进桥段（X in [2.0..5.0], Y=4.0m）：
	# 西段 Z in [8..18]，东段 Z in [30..40]；中跨 Z in [18..30] 精确留空给 SA-04 SuspensionMidDeckBody！
	var spans: Array[Vector2] = [Vector2(8.0, 18.0), Vector2(30.0, 40.0)]
	for s_idx: int in range(spans.size()):
		var z0: float = spans[s_idx].x
		var z1: float = spans[s_idx].y
		var zm: float = (z0 + z1) * 0.5
		var slen: float = z1 - z0
		var stag: String = "West" if s_idx == 0 else "East"

		# 3.0m 宽木桥板与底钢梁（可走，入 walkable 组）
		_add_box(g, "ApproachDeck_%s" % stag, Vector3(BRIDGE_X, 3.82, zm), Vector3(3.0, 0.36, slen), mat_pier, true, true)
		_add_box(g, "ApproachEdgeN_%s" % stag, Vector3(2.08, 4.02, zm), Vector3(0.16, 0.06, slen), mat_tread, false, false)
		_add_box(g, "ApproachEdgeS_%s" % stag, Vector3(4.92, 4.02, zm), Vector3(0.16, 0.06, slen), mat_tread, false, false)

		# 两侧 1.2m 高加劲钢桁架上下弦杆（斜腹杆零阴影）
		for tx: float in [CABLE_X_N, CABLE_X_S]:
			_add_box(g, "TrussTopChord_%s_%.0f" % [stag, tx], Vector3(tx, 5.15, zm), Vector3(0.16, 0.16, slen), mat_steel, true, false)
			for b: int in range(5):
				var bz0: float = z0 + float(b) * 2.0
				var bz1: float = bz0 + 2.0
				_add_strut_no_shadow(g, "TrussDiag_%s_%.0f_%d" % [stag, tx, b], Vector3(tx, 4.0, bz0), Vector3(tx, 5.15, bz1), 0.09, mat_steel)

	# E0 (0.0m) 下层副索桥保底回环（全长 Z in [8..40], X=3.5m, 宽 2.0m，可走防软锁）
	_add_box(g, "LowerAuxBridgeDeck_E0", Vector3(BRIDGE_X, -0.15, 24.0), Vector3(2.0, 0.30, 32.0), mat_tread, true, true)
	for ax: float in [2.52, 4.48]:
		_add_box(g, "LowerAuxHandrail_%.1f" % ax, Vector3(ax, 0.95, 24.0), Vector3(0.08, 0.08, 32.0), mat_steel, false, false)


# ==============================================================================
# 4. 主悬索抛物线钢缆与固定段竖向吊索（细缆索严格零阴影 CAST_SHADOW_OFF）
# ==============================================================================
func _build_parabolic_cables_and_suspenders(parent: Node3D) -> void:
	var g := _make_group(parent, "ParabolicSuspensionCables")
	var mat_steel := F24Materials.black_steel_cable_and_pipe()

	var segs: int = 16 # Z in [7.2..40.8]
	var z_start: float = 7.2
	var z_end: float = 40.8
	var dz: float = (z_end - z_start) / float(segs)

	for cx: float in [CABLE_X_N, CABLE_X_S]:
		# 两端锚碇拉索（塔顶鞍座 -> E0 锚碇墩）
		_add_strut_no_shadow(g, "BackstayW_%.0f" % cx, Vector3(cx, 1.2, 0.8), Vector3(cx, 12.2, z_start), 0.16, mat_steel)
		_add_strut_no_shadow(g, "BackstayE_%.0f" % cx, Vector3(cx, 12.2, z_end), Vector3(cx, 1.2, 47.2), 0.16, mat_steel)

		# 跨谷抛物线主悬索
		for i: int in range(segs):
			var za: float = z_start + float(i) * dz
			var zb: float = za + dz
			var ya: float = _cable_y(za)
			var yb: float = _cable_y(zb)
			_add_strut_no_shadow(g, "MainCable_%.0f_%02d" % [cx, i], Vector3(cx, ya, za), Vector3(cx, yb, zb), 0.18, mat_steel)

		# 固定进桥段竖向细吊索（避开中跨 Z in [18..30] 升降区，严格零阴影）
		for sz: float in [10.0, 12.0, 14.0, 16.0, 32.0, 34.0, 36.0, 38.0]:
			var cy: float = _cable_y(sz)
			_add_strut_no_shadow(g, "Suspender_%.0f_%.0f" % [cx, sz], Vector3(cx, 5.15, sz), Vector3(cx, cy, sz), 0.08, mat_steel)


# ==============================================================================
# 5. 三态变体特征（B: 加压 H1/C3 高位渡桥；C: 压力管爆裂高压侧喷水幕）
# ==============================================================================
func _build_variant_features(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantFeatures")
	var mat_tread := F24Materials.brushed_steel_tread()
	var mat_brass := F24Materials.brass_relief_valve()
	var mat_water := F24Materials.high_pressure_water_jet()
	var mat_stain := F24Materials.verdigris_alkali_stain()

	if variant_mode == 1:
		# B_PressurizedH1C3：E2(+8m) 东塔口展开高位水平渡桥连接吊桥高位与南侧管顶栈道（可走）
		_add_box(g, "HighTransferGangway_E2", Vector3(7.6, 7.85, 38.8), Vector3(5.6, 0.30, 2.2), mat_tread, true, true)
		_add_box(g, "TransferRailN", Vector3(7.6, 8.45, 37.75), Vector3(5.6, 0.90, 0.10), mat_brass, false, false)
		_add_box(g, "TransferRailS", Vector3(7.6, 8.45, 39.85), Vector3(5.6, 0.90, 0.10), mat_brass, false, false)
	elif variant_mode == 2:
		# C_RupturedWaterCurtain：南侧压力管中段爆裂，横穿 4m 峡谷深渊射出高压侧喷水幕（严格零阴影）
		var horiz_jet := _add_box_mesh(g, "RupturedHorizontalJet", Vector3(7.0, 6.4, 24.0), Vector3(7.2, 1.35, 3.8), mat_water)
		horiz_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var falling_curtain := _add_box_mesh(g, "RupturedFallingCurtain", Vector3(5.2, -0.4, 24.0), Vector3(1.4, 13.6, 4.4), mat_water)
		falling_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var spray_stain := _add_box_mesh(g, "MidSpanSplashStain", Vector3(BRIDGE_X, 0.02, 24.0), Vector3(1.9, 0.03, 7.6), mat_stain)
		spray_stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 加劲桁架立柱与副索桥吊柱 MultiMeshInstance3D 合批
# ==============================================================================
func _build_truss_posts_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	# 固定进桥段立柱
	for sz: float in [8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 30.0, 32.0, 34.0, 36.0, 38.0, 40.0]:
		for tx: float in [CABLE_X_N, CABLE_X_S]:
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(tx, 4.58, sz)))
	# E0 下层副索桥护栏立柱
	for iz: int in range(15):
		var pz: float = 10.0 + float(iz) * 2.0
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(2.52, 0.48, pz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(4.48, 0.48, pz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 1.15, 0.12)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BridgeTrussPosts_MM"
	mmi.multimesh = mm
	mmi.material_override = F24Materials.black_steel_cable_and_pipe()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 7. 两岸实心岩体与大型混凝土镇墩 OccluderInstance3D（严禁放在铁索/桁架上）
# ==============================================================================
func _build_cliff_and_pier_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "CliffAndPierOccluders")
	# 东西两岸实心花岗岩绝壁基座（y in [-7.6..-0.6]）
	_add_occluder_box(g, "Occ_WestCliffBase", Vector3(8.0, -4.1, 4.0), Vector3(14.8, 6.8, 7.2))
	_add_occluder_box(g, "Occ_EastCliffBase", Vector3(8.0, -4.1, 44.0), Vector3(14.8, 6.8, 7.2))
	# 东西重力方石桥塔南北外墙（X=0.6 与 X=15.4）
	_add_occluder_box(g, "Occ_WestTowerWallN", Vector3(0.6, 6.8, 4.0), Vector3(0.8, 12.8, 7.0))
	_add_occluder_box(g, "Occ_WestTowerWallS", Vector3(15.4, 6.8, 4.0), Vector3(0.8, 12.8, 7.0))
	_add_occluder_box(g, "Occ_EastTowerWallN", Vector3(0.6, 6.8, 44.0), Vector3(0.8, 12.8, 7.0))
	_add_occluder_box(g, "Occ_EastTowerWallS", Vector3(15.4, 6.8, 44.0), Vector3(0.8, 12.8, 7.0))
	# 3 座大型混凝土镇墩内核
	_add_occluder_box(g, "Occ_ThrustPier_0", Vector3(12.2, -5.6, 14.0), Vector3(4.4, 4.0, 2.8))
	_add_occluder_box(g, "Occ_ThrustPier_1", Vector3(12.2, -5.6, 24.0), Vector3(4.4, 4.0, 2.8))
	_add_occluder_box(g, "Occ_ThrustPier_2", Vector3(12.2, -5.6, 34.0), Vector3(4.4, 4.0, 2.8))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
func _add_strut_no_shadow(parent: Node3D, node_name: String, a: Vector3, b: Vector3, thickness: float, mat: Material) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(thickness, length, thickness)
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = (a + b) * 0.5
	var up_dir: Vector3 = diff.normalized()
	var ref_axis: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_axis: Vector3 = ref_axis.cross(up_dir).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	mi.basis = Basis(x_axis, up_dir, z_axis)
	parent.add_child(mi)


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
