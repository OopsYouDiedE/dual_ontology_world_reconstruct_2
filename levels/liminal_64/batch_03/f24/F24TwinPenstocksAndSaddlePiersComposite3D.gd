@tool
class_name F24TwinPenstocksAndSaddlePiersComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F24 · 峡谷铁索吊桥与输水压力管 (S10-05) — SA-03 双列 2.0m 铆接钢压力管、马鞍镇墩、泄压表盘站与高压侧喷水幕
## 统一坐标系：X in [0..16m], Y in [-8..+16m], Z in [0..48m]
## 严格规范：全线禁用圆柱碰撞 (CylinderShape3D)，所有管顶与马道均采用平顶 BoxShape3D 碰撞 (宽 >= 1.20m) 入 &"walkable" 组。
## OccluderInstance3D 仅锚定于每 8m 一座的大型混凝土马鞍镇墩实体墩身。

const F24Materials = preload("res://levels/liminal_64/batch_03/f24/F24Materials.gd")

@export_enum("A_Canonical", "B_PressurizedH1C3", "C_RupturedWaterCurtain")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_pipe: StandardMaterial3D
var _mat_cliff: StandardMaterial3D
var _mat_pier: StandardMaterial3D
var _mat_tread: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_bronze_ring: StandardMaterial3D
var _mat_verdigris: StandardMaterial3D
var _mat_water_jet: StandardMaterial3D
var _mat_gaslamp: StandardMaterial3D


func plan_kind() -> String:
	return "f24_twin_penstocks_and_saddle_piers"


func shape_key() -> Array:
	return ["f24_twin_penstocks", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(9.2, 0.0),
		Vector2(14.8, 0.0),
		Vector2(14.8, 48.0),
		Vector2(9.2, 48.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F24TwinPenstocksAndSaddlePiers"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_twin_penstocks_and_grating_catwalk(root)
	_build_concrete_saddle_anchor_piers(root)
	_build_relief_valve_and_gauge_stations(root)
	_build_variant_c_ruptured_water_curtain(root)


func _init_materials() -> void:
	_mat_pipe = F24Materials.black_steel_cable_and_pipe()
	_mat_cliff = F24Materials.deep_blue_granite_cliff()
	_mat_pier = F24Materials.grey_plank_and_pier()
	_mat_tread = F24Materials.brushed_steel_tread()
	_mat_brass = F24Materials.brass_relief_valve()
	_mat_bronze_ring = F24Materials.bronze_copper_flow_ring()
	_mat_verdigris = F24Materials.verdigris_alkali_stain()
	_mat_water_jet = F24Materials.high_pressure_water_jet()
	_mat_gaslamp = F24Materials.anchor_gaslamp_glow()


# ==============================================================================
# 1. 并行双列 2.0m 径铆接钢压力管 (x=10.8m, x=13.2m, y=6.8m) 与 Y=8.0m 亮钢格栅马道
# ==============================================================================
func _build_twin_penstocks_and_grating_catwalk(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "TwinPenstocksAndCatwalk"
	parent.add_child(g)

	var pipe_xs: Array[float] = [10.8, 13.2]
	var pipe_y: float = 6.8
	var pipe_r: float = 1.0 # 直径 2.0m

	for px: float in pipe_xs:
		# 视觉铆接钢压力管主筒 (纯视觉 CylinderMesh，绝不使用圆柱碰撞！)
		_add_visual_cylinder(g, "PenstockPipeVisual_%.1f" % px,
			Vector3(px, pipe_y, 24.0), pipe_r, 48.0, _mat_pipe, Vector3(PI * 0.5, 0.0, 0.0))

		# 平顶 BoxShape3D 碰撞体 (宽 1.85m >= 1.20m，彻底禁止圆柱碰撞防打滑滚落！)
		_add_box_collider_only(g, "PenstockFlatBoxCol_%.1f" % px,
			Vector3(px, pipe_y, 24.0), Vector3(1.85, 1.94, 48.0), true)

		# 每 4.0m 一道铆接法兰环 (bolt flange) 与双色青铜/红铜流向环
		for seg_i: int in range(1, 12):
			var fz: float = float(seg_i) * 4.0
			# 铆接钢法兰盘
			_add_visual_cylinder(g, "PipeFlange_%.1f_%.0f" % [px, fz],
				Vector3(px, pipe_y, fz), pipe_r + 0.09, 0.16, _mat_pipe, Vector3(PI * 0.5, 0.0, 0.0))
			# 铜绿碱渍流挂痕
			_add_box(g, "FlangeVerdigris_%.1f_%.0f" % [px, fz],
				Vector3(px, pipe_y - pipe_r - 0.02, fz), Vector3(0.45, 0.08, 0.28), _mat_verdigris, false, false)

		# 青铜 / 红铜双色流向环 (间距 8m 错位，强化水压流向视觉指引)
		var ring_zs: Array[float] = [4.0, 12.0, 20.0, 28.0, 36.0, 44.0]
		for rz: float in ring_zs:
			_add_visual_cylinder(g, "BronzeFlowRing_%.1f_%.0f" % [px, rz],
				Vector3(px, pipe_y, rz - 0.24), pipe_r + 0.045, 0.22, _mat_bronze_ring, Vector3(PI * 0.5, 0.0, 0.0))
			_add_visual_cylinder(g, "BrassFlowRing_%.1f_%.0f" % [px, rz],
				Vector3(px, pipe_y, rz + 0.24), pipe_r + 0.045, 0.22, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# 双管间缝防卡死封堵钢梁 (封死 X in [11.75..12.25] 间缝)
	_add_box(g, "InterPipeGapSealBaffle",
		Vector3(12.0, 7.45, 24.0), Vector3(0.56, 0.55, 48.0), _mat_pier, true, true)

	# 顶面 1.6m 宽防滑亮钢格栅马道 (X = 12.0, Y = 8.0m 与吊桥 H1 齐平，BoxShape3D 宽 1.60m >= 1.20m)
	_add_box(g, "PenstockTopGratingCatwalk",
		Vector3(12.0, 7.92, 24.0), Vector3(1.60, 0.16, 48.0), _mat_tread, true, true)
	# 马道两侧钢边角与横托架 (每 2.0m 一道托在双管顶弧上)
	_add_box(g, "CatwalkCurbW", Vector3(11.24, 8.02, 24.0), Vector3(0.08, 0.06, 48.0), _mat_pipe, false, false)
	_add_box(g, "CatwalkCurbE", Vector3(12.76, 8.02, 24.0), Vector3(0.08, 0.06, 48.0), _mat_pipe, false, false)
	for bi: int in range(25):
		var bz: float = float(bi) * 2.0
		_add_box(g, "CatwalkBracket_%d" % bi,
			Vector3(12.0, 7.78, bz), Vector3(2.40, 0.12, 0.14), _mat_pipe, false, false)

	# 东侧临深谷全长护栏 (X = 12.78)
	_add_railing(g, "CatwalkEastFullRail", Vector3(12.78, 8.0, 0.2), Vector3(12.78, 8.0, 47.8), 1.05)

	# 西侧临吊桥分段护栏 (在 Z=16, 24, 32 表盘站及 Z=8, 40 联络口留出 2.0m 跨越缺口)
	var west_spans: Array[Vector2] = [
		Vector2(0.4, 7.0),
		Vector2(9.0, 15.0),
		Vector2(17.0, 23.0),
		Vector2(25.0, 31.0),
		Vector2(33.0, 39.0),
		Vector2(41.0, 47.6),
	]
	for idx: int in range(west_spans.size()):
		var sp: Vector2 = west_spans[idx]
		_add_railing(g, "CatwalkWestRail_%d" % idx,
			Vector3(11.22, 8.0, sp.x), Vector3(11.22, 8.0, sp.y), 1.05)


# ==============================================================================
# 2. 0.5m 实心混凝土马鞍镇墩 (每 8m 一座，封死双管间缝 + OccluderInstance3D)
# ==============================================================================
func _build_concrete_saddle_anchor_piers(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "ConcreteSaddleAnchorPiers"
	parent.add_child(g)

	# 每 8m 一座大型混凝土马鞍镇墩 (Z = 0.25, 8, 16, 24, 32, 40, 47.75)
	var pier_zs: Array[float] = [0.25, 8.0, 16.0, 24.0, 32.0, 40.0, 47.75]
	for pz: float in pier_zs:
		var pier_node := Node3D.new()
		pier_node.name = "SaddleAnchorPier_Z%.2f" % pz
		g.add_child(pier_node)

		# 实心混凝土主镇墩 (Z 厚 0.50m, 跨 X in [9.4..14.6], Y = -8.0 .. +6.35m)
		# 严格遵循要求：OccluderInstance3D 仅锚定于此处大型混凝土镇墩！
		var main_size := Vector3(5.20, 14.35, 0.50)
		var main_pos := Vector3(12.0, -0.825, pz)
		_add_box(pier_node, "ConcretePierShaft", main_pos, main_size, _mat_pier, true, false)

		var occ := OccluderInstance3D.new()
		occ.name = "ConcretePierOccluder"
		var box_occ := BoxOccluder3D.new()
		box_occ.size = main_size
		occ.occluder = box_occ
		occ.position = main_pos
		pier_node.add_child(occ)

		# 镇墩底部深蓝花岗岩扩大基础底座 (Y = -8.0 .. -5.2m)
		_add_box(pier_node, "GraniteFooting",
			Vector3(12.0, -6.6, pz), Vector3(5.90, 2.80, 0.96), _mat_cliff, true, false)

		# 上部马鞍托块：左翼 (X=9.65)、中央实心封缝鞍墩 (X=12.0，完全封死双管间缝)、右翼 (X=14.35)
		_add_box(pier_node, "SaddleWingWest",
			Vector3(9.68, 6.85, pz), Vector3(0.56, 1.25, 0.50), _mat_pier, true, false)
		_add_box(pier_node, "SaddleCenterSeal",
			Vector3(12.00, 7.05, pz), Vector3(0.72, 1.55, 0.50), _mat_pier, true, false)
		_add_box(pier_node, "SaddleWingEast",
			Vector3(14.32, 6.85, pz), Vector3(0.56, 1.25, 0.50), _mat_pier, true, false)

		# 绕管钢箍拉带 (将压力管牢牢锁紧在混凝土马鞍上)
		for px: float in [10.8, 13.2]:
			_add_visual_cylinder(pier_node, "AnchorClampStrap_%.1f" % px,
				Vector3(px, 6.8, pz), 1.055, 0.14, _mat_pipe, Vector3(PI * 0.5, 0.0, 0.0))

		# 镇墩水渍碱斑装饰
		_add_box(pier_node, "PierVerdigrisStain",
			Vector3(12.0, 5.2, pz - 0.26), Vector3(4.6, 1.4, 0.04), _mat_verdigris, false, false)


# ==============================================================================
# 3. 管壁黄铜泄压阀与白瓷压力表盘站 (Z = 16 / 24 / 32m)
# ==============================================================================
func _build_relief_valve_and_gauge_stations(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "ReliefValveAndGaugeStations"
	parent.add_child(g)

	var station_zs: Array[float] = [16.0, 24.0, 32.0]
	var is_pressurized: bool = (variant_mode == 1)
	var is_ruptured: bool = (variant_mode == 2)

	for sz: float in station_zs:
		var st := Node3D.new()
		st.name = "ValveGaugeStation_Z%.0f" % sz
		g.add_child(st)

		# 悬挑检修踏台 (X in [9.5..11.2], 宽 1.70m >= 1.20m，平顶 BoxShape3D 入 &"walkable")
		_add_box(st, "StationWalkDeck",
			Vector3(10.35, 7.92, sz), Vector3(1.70, 0.16, 2.00), _mat_tread, true, true)
		_add_strut(st, "StationBraceN", Vector3(9.65, 6.55, sz - 0.85), Vector3(9.65, 7.86, sz - 0.85), 0.10, _mat_pipe)
		_add_strut(st, "StationBraceS", Vector3(9.65, 6.55, sz + 0.85), Vector3(9.65, 7.86, sz + 0.85), 0.10, _mat_pipe)

		# 管壁黄铜泄压阀主体 (垂直立于西压力管 X=10.05 侧肩)
		var valve_lift: float = 0.22 if is_pressurized else 0.0
		_add_visual_cylinder(st, "BrassReliefValveBody",
			Vector3(10.02, 8.38, sz - 0.45), 0.18, 0.72, _mat_brass, Vector3.ZERO)
		_add_visual_cylinder(st, "BrassReliefSpindle",
			Vector3(10.02, 8.85 + valve_lift, sz - 0.45), 0.06, 0.45, _mat_brass, Vector3.ZERO)
		_add_torus(st, "BrassValveHandwheel",
			Vector3(10.02, 9.08 + valve_lift, sz - 0.45), 0.20, 0.26, _mat_brass, Vector3.ZERO)

		# 泄压表盘立架与巨型白瓷/亮钢圆形压力表盘 (直径 0.96m，面向 +X 格栅马道)
		_add_visual_cylinder(st, "GaugeStandpipe",
			Vector3(9.88, 8.70, sz + 0.48), 0.05, 1.40, _mat_bronze_ring, Vector3.ZERO)
		_add_visual_cylinder(st, "GaugeHousing",
			Vector3(9.88, 9.25, sz + 0.48), 0.48, 0.16, _mat_pipe, Vector3(0.0, 0.0, PI * 0.5))
		_add_torus(st, "GaugeBrassBezel",
			Vector3(9.97, 9.25, sz + 0.48), 0.42, 0.50, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))
		_add_visual_cylinder(st, "GaugePorcelainDial",
			Vector3(9.96, 9.25, sz + 0.48), 0.42, 0.04, _mat_tread, Vector3(0.0, 0.0, PI * 0.5))

		# 压力表指针 (A=常压 0.2 rad；B=高压红区 1.85 rad；C 且 Z=24 爆管=零压骤降 -1.75 rad)
		var needle_ang: float = 0.20
		if is_pressurized:
			needle_ang = 1.85
		elif is_ruptured and is_equal_approx(sz, 24.0):
			needle_ang = -1.75

		var needle := MeshInstance3D.new()
		needle.name = "PressureNeedle"
		var nbox := BoxMesh.new()
		nbox.size = Vector3(0.025, 0.34, 0.04)
		needle.mesh = nbox
		needle.material_override = _mat_brass
		needle.position = Vector3(10.01, 9.25, sz + 0.48)
		needle.rotation = Vector3(-needle_ang, 0.0, 0.0)
		st.add_child(needle)

		# 站点锚定煤气警示灯
		_add_visual_cylinder(st, "StationLampPost",
			Vector3(9.62, 8.95, sz - 0.85), 0.045, 1.90, _mat_pipe, Vector3.ZERO)
		var lamp_glow := MeshInstance3D.new()
		lamp_glow.name = "StationLampGlow"
		var sm := SphereMesh.new()
		sm.radius = 0.16 if not is_pressurized else 0.22
		sm.height = sm.radius * 2.0
		lamp_glow.mesh = sm
		lamp_glow.material_override = _mat_gaslamp
		lamp_glow.position = Vector3(9.62, 10.0, sz - 0.85)
		st.add_child(lamp_glow)

		# 变体 B (B_PressurizedH1C3)：高压泄压阀向上喷出白色泄压水雾柱 (禁阴影、零碰撞)
		if is_pressurized:
			_add_visual_cylinder(st, "HighPressureReliefPlume",
				Vector3(10.02, 10.55, sz - 0.45), 0.26, 2.70, _mat_water_jet, Vector3.ZERO, false)


# ==============================================================================
# 4. 变体 C 专属：Z=24m 法兰胶垫冲毁与横扫峡谷的高压侧喷水幕
# ==============================================================================
func _build_variant_c_ruptured_water_curtain(parent: Node3D) -> void:
	if variant_mode != 2:
		return

	var g := Node3D.new()
	g.name = "VariantC_RupturedWaterCurtain"
	parent.add_child(g)

	# Z = 24.0m 西压力管法兰撕裂缺口与崩飞的青铜螺栓残片
	for k: int in range(4):
		var shard := MeshInstance3D.new()
		shard.name = "BlownFlangeShard_%d" % k
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.28, 0.14)
		shard.mesh = bm
		shard.material_override = _mat_bronze_ring
		shard.position = Vector3(9.65, 6.45 + float(k) * 0.26, 23.7 + float(k % 2) * 0.6)
		shard.rotation = Vector3(0.35 * float(k), 0.5, -0.45)
		g.add_child(shard)

	# 核心高压侧喷主水柱 (从 X=9.8 横扫峡谷至 X=0.4，全部禁阴影、零实体碰撞)
	var core_jet := MeshInstance3D.new()
	core_jet.name = "MainHorizontalWaterJet"
	var jcyl := CylinderMesh.new()
	jcyl.top_radius = 1.65
	jcyl.bottom_radius = 0.22
	jcyl.height = 9.6
	jcyl.radial_segments = 20
	core_jet.mesh = jcyl
	core_jet.material_override = _mat_water_jet
	core_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core_jet.position = Vector3(5.0, 6.95, 24.0)
	# 沿 -X 方向向峡谷西侧喷射扩散
	core_jet.rotation = Vector3(0.0, 0.0, PI * 0.5)
	g.add_child(core_jet)

	# 扇形横扫水幕薄片 (覆盖 Z in [21.6..26.4], Y in [4.6..9.4]，穿过吊桥区域制造强烈视觉阻隔)
	var curtain_angles: Array[float] = [-0.22, -0.10, 0.0, 0.10, 0.22]
	for idx: int in range(curtain_angles.size()):
		var ang: float = curtain_angles[idx]
		var sheet := MeshInstance3D.new()
		sheet.name = "WaterCurtainFan_%d" % idx
		var sbox := BoxMesh.new()
		sbox.size = Vector3(9.4, 3.6 + float(idx % 2) * 1.1, 0.28)
		sheet.mesh = sbox
		sheet.material_override = _mat_water_jet
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.position = Vector3(5.1, 6.8 + sin(ang) * 1.2, 24.0 + ang * 9.0)
		sheet.rotation = Vector3(0.0, ang, -0.06)
		g.add_child(sheet)

	# 峡谷下坠飞瀑水雾柱 (从吊桥下方倾泻至谷底)
	for drop_x: float in [2.6, 5.2, 7.6]:
		_add_visual_cylinder(g, "CurtainDownwash_%.1f" % drop_x,
			Vector3(drop_x, 1.5, 24.0), 1.15, 10.5, _mat_water_jet, Vector3.ZERO, false)


# ==============================================================================
# 通用构建辅助方法 (严格禁止 CylinderShape3D，全用 BoxShape3D 碰撞)
# ==============================================================================
func _add_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_tread)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_pipe)

	var posts: int = maxi(2, int(ceil(length / 2.0)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_pipe, false, false)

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


func _add_box_collider_only(
	parent: Node3D,
	col_name: String,
	center: Vector3,
	size: Vector3,
	is_walkable: bool
) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.position = center
	if is_walkable:
		body.add_to_group(&"walkable")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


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
		_add_box_collider_only(parent, node_name + "_Col", center, size, is_walkable)


func _add_visual_cylinder(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot: Vector3,
	cast_shadows: bool = true
) -> void:
	# 仅用于纯视觉柱体，严格不挂 CylinderShape3D
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation = rot
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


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
