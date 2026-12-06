@tool
class_name F01GalleryAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F01 · 叶凯士整层液压升降大厅 (S10-07) — 16 边形圆厅环廊护栏、无闪烁花岗岩压顶、
## 8 处 1900 铸铁煤气壁灯、白瓷/阴文黄铜铭牌与变体 C 低位水渍盐霜带。
## 纯建筑细部与无黄漆 1900 视觉路标（零白盒占位、零共面闪烁、零剧情交互逻辑）。

@export_enum("A_Canonical", "B_Elevated", "C_Flooded") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

const HALL_CENTER := Vector3(14.0, 0.0, 14.0)
const POLY_SIDES: int = 16
const ANGLE_OFFSET: float = -PI / 16.0  # 使第 0/4/8/12 边中点严格正对 E/S/W/N 四向主轴
const GALLERY_INNER_RADIUS: float = 9.65
const DISC_RIM_RADIUS: float = 8.15
const DRUM_WALL_INNER_RADIUS: float = 12.80
const COPING_END_INSET: float = 0.04  # 每段花岗岩压顶两端各内缩 0.04m，彻底消除共面 z-fighting

var _mat_cast_iron: StandardMaterial3D
var _mat_dark_chain: StandardMaterial3D
var _mat_granite_coping: StandardMaterial3D
var _mat_porcelain_white: StandardMaterial3D
var _mat_porcelain_navy: StandardMaterial3D
var _mat_brass_intaglio: StandardMaterial3D
var _mat_lamp_glass: StandardMaterial3D
var _mat_lamp_wick: StandardMaterial3D
var _mat_oil_stain: StandardMaterial3D
var _mat_scuff_trail: StandardMaterial3D
var _mat_water_stain: StandardMaterial3D
var _mat_salt_crust: StandardMaterial3D
var _mat_temp_plank: StandardMaterial3D

var _stanchion_transforms: Array[Transform3D] = []
var _chain_link_transforms: Array[Transform3D] = []
var _clamp_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(POLY_SIDES):
		var p := _poly_vertex(DRUM_WALL_INNER_RADIUS, i, 0.0)
		pts.append(Vector2(p.x, p.z))
	return pts

func rebuild() -> void:
	_clear_generated()
	_ensure_materials()
	_stanchion_transforms.clear()
	_chain_link_transforms.clear()
	_clamp_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedWayfinding"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_16gon_gallery_railings(root)
	_build_16gon_granite_coping(root)
	_build_eight_gas_wall_sconces(root)
	_build_porcelain_and_brass_signage(root)
	_build_oil_stains_and_scuffs(root)
	if variant_mode == 2:
		_build_flooded_drum_stains_and_planks(root)

	_finalize_stanchion_multimesh(root)
	_finalize_chain_multimesh(root)
	_finalize_coping_clamp_multimesh(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedWayfinding":
			remove_child(child)
			child.queue_free()

func _poly_vertex(radius: float, index: int, y: float) -> Vector3:
	var a := ANGLE_OFFSET + float(index % POLY_SIDES) * TAU / float(POLY_SIDES)
	return Vector3(HALL_CENTER.x + cos(a) * radius, y, HALL_CENTER.z + sin(a) * radius)

func _poly_edge_mid_angle(edge_index: int) -> float:
	return ANGLE_OFFSET + (float(edge_index % POLY_SIDES) + 0.5) * TAU / float(POLY_SIDES)

func _ensure_materials() -> void:
	if _mat_cast_iron != null:
		return

	# F01 第 7 节 1900 无黄漆材质色板：黑铸铁 [0.06, 0.11]
	_mat_cast_iron = StandardMaterial3D.new()
	_mat_cast_iron.albedo_color = Color(0.092, 0.106, 0.122)
	_mat_cast_iron.metallic = 0.74
	_mat_cast_iron.roughness = 0.44

	_mat_dark_chain = StandardMaterial3D.new()
	_mat_dark_chain.albedo_color = Color(0.074, 0.084, 0.098)
	_mat_dark_chain.metallic = 0.78
	_mat_dark_chain.roughness = 0.48

	# 浅灰花岗岩压顶 [0.54, 0.66]，明度 L≈74
	_mat_granite_coping = StandardMaterial3D.new()
	_mat_granite_coping.albedo_color = Color(0.615, 0.630, 0.650)
	_mat_granite_coping.metallic = 0.04
	_mat_granite_coping.roughness = 0.64

	# 1900 白瓷铭牌与普鲁士蓝包边
	_mat_porcelain_white = StandardMaterial3D.new()
	_mat_porcelain_white.albedo_color = Color(0.89, 0.88, 0.84)
	_mat_porcelain_white.roughness = 0.22
	_mat_porcelain_white.clearcoat_enabled = true
	_mat_porcelain_white.clearcoat = 0.45

	_mat_porcelain_navy = StandardMaterial3D.new()
	_mat_porcelain_navy.albedo_color = Color(0.11, 0.17, 0.24)
	_mat_porcelain_navy.roughness = 0.28

	# 抛光黄铜阴文牌与灯具旋塞 [0.64, 0.78]
	_mat_brass_intaglio = StandardMaterial3D.new()
	_mat_brass_intaglio.albedo_color = Color(0.76, 0.66, 0.43)
	_mat_brass_intaglio.metallic = 0.84
	_mat_brass_intaglio.roughness = 0.28

	# 1900 吹制玻璃灯笼罩
	_mat_lamp_glass = StandardMaterial3D.new()
	_mat_lamp_glass.albedo_color = Color(0.96, 0.88, 0.74, 0.42)
	_mat_lamp_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_lamp_glass.roughness = 0.14
	_mat_lamp_glass.metallic = 0.05

	# 2400K 暖发光煤气灯芯
	_mat_lamp_wick = StandardMaterial3D.new()
	_mat_lamp_wick.albedo_color = Color(1.0, 0.84, 0.58)
	_mat_lamp_wick.emission_enabled = true
	_mat_lamp_wick.emission = Color(1.0, 0.72, 0.36)
	_mat_lamp_wick.emission_energy_multiplier = 3.2
	_mat_lamp_wick.roughness = 0.2

	# 活塞暗油渍与地板浅色踩痕
	_mat_oil_stain = StandardMaterial3D.new()
	_mat_oil_stain.albedo_color = Color(0.06, 0.055, 0.05, 0.82)
	_mat_oil_stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_oil_stain.roughness = 0.18
	_mat_oil_stain.metallic = 0.12

	_mat_scuff_trail = StandardMaterial3D.new()
	_mat_scuff_trail.albedo_color = Color(0.68, 0.65, 0.59, 0.50)
	_mat_scuff_trail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_scuff_trail.roughness = 0.88

	# 变体 C：低位圆筒壁暗湿水渍带、盐霜结晶带与临时橡木检修跳板
	_mat_water_stain = StandardMaterial3D.new()
	_mat_water_stain.albedo_color = Color(0.09, 0.12, 0.13, 0.76)
	_mat_water_stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_water_stain.roughness = 0.28

	_mat_salt_crust = StandardMaterial3D.new()
	_mat_salt_crust.albedo_color = Color(0.76, 0.79, 0.76, 0.72)
	_mat_salt_crust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_salt_crust.roughness = 0.92

	_mat_temp_plank = StandardMaterial3D.new()
	_mat_temp_plank.albedo_color = Color(0.46, 0.38, 0.29)
	_mat_temp_plank.roughness = 0.82

# ── 1. 16 边形圆厅环廊铸铁护栏（r=9.65m，MultiMesh >= 120 根立柱 + 双道弧形横扶手 + 1.4m 铰链破口） ─

func _build_16gon_gallery_railings(parent: Node3D) -> void:
	var rail_grp := Node3D.new()
	rail_grp.name = "CastIron16GonRailings"
	parent.add_child(rail_grp)

	# 5 个标高环廊（均严格贴合 r=9.65m 的 16 边形圆厅内缘）：
	# 边索引映射：0=正东(E), 4=正南(S), 8=正西(W), 12=正北(N)
	var levels: Array[Dictionary] = [
		{
			"tag": "Em1",
			"y": -4.0,
			"gap_edges": {8: true, 0: variant_mode == 2},  # 底坑西泵口与东检修口
		},
		{
			"tag": "E0",
			"y": 0.0,
			"gap_edges": {12: true, 4: true},  # E0 南北跳向液压圆盘 1.4m 铰链破口
		},
		{
			"tag": "E1",
			"y": 4.0,
			"gap_edges": {8: true, 0: true, 4: true},  # E1 东西南换层口 1.4m 铰链破口
		},
		{
			"tag": "E2",
			"y": 8.0,
			"gap_edges": {0: variant_mode == 1, 12: true},  # E2 东向高台对接口与北换层口
		},
		{
			"tag": "E3",
			"y": 12.0,
			"gap_edges": {12: true},  # E3 穹顶旋转轨北检修口
		},
	]

	for lvl in levels:
		var lvl_node := Node3D.new()
		lvl_node.name = "RailingRing_" + str(lvl["tag"])
		rail_grp.add_child(lvl_node)
		var y: float = float(lvl["y"])
		var gap_edges: Dictionary = lvl["gap_edges"]

		for i in range(POLY_SIDES):
			var p0 := _poly_vertex(GALLERY_INNER_RADIUS, i, y)
			var p1 := _poly_vertex(GALLERY_INNER_RADIUS, i + 1, y)
			var seg_tag := "%s_Edge%02d" % [lvl["tag"], i]
			if gap_edges.has(i):
				var is_open: bool = bool(gap_edges[i])
				_add_railing_edge_with_gap(lvl_node, seg_tag, p0, p1, 1.4, is_open)
			else:
				_add_railing_edge_solid(lvl_node, seg_tag, p0, p1)

func _add_railing_edge_solid(parent: Node3D, tag: String, p0: Vector3, p1: Vector3) -> void:
	var delta := p1 - p0
	var edge_len := delta.length()
	if edge_len < 0.2:
		return
	var dir := delta / edge_len
	# 两端各内缩 0.025m 避免与邻边横杆在拐角处共面重叠
	var a := p0 + dir * 0.025
	var b := p1 - dir * 0.025
	_emit_railing_bars_and_stanchions(parent, tag, a, b, true)

func _add_railing_edge_with_gap(parent: Node3D, tag: String, p0: Vector3, p1: Vector3, gap_width: float, chain_open: bool) -> void:
	var delta := p1 - p0
	var edge_len := delta.length()
	if edge_len < gap_width + 0.4:
		return
	var dir := delta / edge_len
	var mid := edge_len * 0.5
	var g0_dist := mid - gap_width * 0.5
	var g1_dist := mid + gap_width * 0.5

	var a0 := p0 + dir * 0.025
	var g0 := p0 + dir * g0_dist
	var g1 := p0 + dir * g1_dist
	var b1 := p1 - dir * 0.025

	_emit_railing_bars_and_stanchions(parent, tag + "_L", a0, g0, false)
	_emit_railing_bars_and_stanchions(parent, tag + "_R", g1, b1, false)
	_add_hinged_gap_assembly(parent, tag + "_Gap", g0, g1, chain_open)

func _emit_railing_bars_and_stanchions(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, include_corner_post: bool) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.12:
		return
	var dir := delta / length
	var yaw := atan2(dir.x, dir.z)
	var mid := (a + b) * 0.5

	# 收集立柱到 MultiMesh（每段 >= 2~4 根，5 层 16 边形合计约 240+ 根立柱）
	var count := maxi(2, int(ceil(length / 1.15)) + 1)
	for i in range(count):
		if not include_corner_post and (i == 0 or i == count - 1):
			continue
		var t := float(i) / float(count - 1)
		var p := a.lerp(b, t)
		_stanchion_transforms.append(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.54, 0.0)))

	# 双道弧形/折线铸铁横扶手（上主扶手 + 中横扶手）+ 踢脚护板
	var top_rail := _make_box_mesh_node(seg_name + "_TopRail", Vector3(0.062, 0.048, length), _mat_cast_iron, false)
	top_rail.position = mid + Vector3(0.0, 1.06, 0.0)
	top_rail.rotation.y = yaw
	parent.add_child(top_rail)

	var mid_rail := _make_box_mesh_node(seg_name + "_MidRail", Vector3(0.038, 0.036, length), _mat_cast_iron, false)
	mid_rail.position = mid + Vector3(0.0, 0.58, 0.0)
	mid_rail.rotation.y = yaw
	parent.add_child(mid_rail)

	var kick := _make_box_mesh_node(seg_name + "_KickPlate", Vector3(0.028, 0.13, length), _mat_cast_iron, false)
	kick.position = mid + Vector3(0.0, 0.115, 0.0)
	kick.rotation.y = yaw
	parent.add_child(kick)

func _add_hinged_gap_assembly(parent: Node3D, tag: String, g0: Vector3, g1: Vector3, is_open: bool) -> void:
	var dir := (g1 - g0).normalized()
	var yaw := atan2(dir.x, dir.z)

	# 1.4m 破口两侧加粗铸铁铰链端柱 + 黄铜铰链销
	for idx in [0, 1]:
		var p := g0 if idx == 0 else g1
		var post := _make_cylinder_mesh_node("%s_Newel_%d" % [tag, idx], 0.056, 1.14, _mat_cast_iron, false)
		post.position = p + Vector3(0.0, 0.57, 0.0)
		parent.add_child(post)

		var cap := _make_cylinder_mesh_node("%s_BrassPin_%d" % [tag, idx], 0.064, 0.06, _mat_brass_intaglio, false)
		cap.position = p + Vector3(0.0, 1.15, 0.0)
		parent.add_child(cap)

	# 悬垂暗铁链（MultiMesh 链节合批）
	var link_count := 10
	var p_start := g0 + Vector3(0.0, 0.94, 0.0)
	var p_end := (g0 + Vector3(0.0, 0.28, 0.0) + dir * 0.22) if is_open else (g1 + Vector3(0.0, 0.94, 0.0))
	for i in range(link_count):
		var t := (float(i) + 0.5) / float(link_count)
		var pos := p_start.lerp(p_end, t)
		pos.y -= sin(t * PI) * (0.14 if is_open else 0.24)
		var b := Basis(Vector3.UP, yaw + (PI * 0.5 if i % 2 == 1 else 0.0))
		_chain_link_transforms.append(Transform3D(b, pos))

func _finalize_stanchion_multimesh(parent: Node3D) -> void:
	if _stanchion_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _stanchion_transforms.size()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.028
	cyl.bottom_radius = 0.036
	cyl.height = 1.06
	cyl.radial_segments = 8
	cyl.rings = 1
	mm.mesh = cyl
	for i in range(_stanchion_transforms.size()):
		mm.set_instance_transform(i, _stanchion_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "RailingStanchions_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = _mat_cast_iron
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _finalize_chain_multimesh(parent: Node3D) -> void:
	if _chain_link_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _chain_link_transforms.size()
	var link := TorusMesh.new()
	link.inner_radius = 0.022
	link.outer_radius = 0.042
	link.rings = 8
	link.ring_segments = 6
	mm.mesh = link
	for i in range(_chain_link_transforms.size()):
		mm.set_instance_transform(i, _chain_link_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GapIronChains_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = _mat_dark_chain
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 2. 16 边形无闪烁花岗岩压顶条（每段两端内缩 0.04m + 铸铁接缝卡箍，彻底零 z-fighting） ─

func _build_16gon_granite_coping(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BeveledGranite16GonCoping"
	parent.add_child(grp)

	var ring_specs: Array[Dictionary] = [
		{"tag": "Em1", "y": -4.0, "r": GALLERY_INNER_RADIUS, "w": 0.28, "h": 0.09, "bevel": 0.026},
		{"tag": "E0", "y": 0.0, "r": GALLERY_INNER_RADIUS, "w": 0.34, "h": 0.105, "bevel": 0.042},
		{"tag": "E1", "y": 4.0, "r": GALLERY_INNER_RADIUS, "w": 0.30, "h": 0.095, "bevel": 0.032},
		{"tag": "E2", "y": 8.0, "r": GALLERY_INNER_RADIUS, "w": 0.32, "h": 0.10, "bevel": 0.036},
		{"tag": "E3", "y": 12.0, "r": GALLERY_INNER_RADIUS, "w": 0.26, "h": 0.09, "bevel": 0.028},
	]
	for spec in ring_specs:
		_add_16gon_coping_ring(
			grp,
			"CopingRing_" + str(spec["tag"]),
			float(spec["r"]),
			float(spec["y"]) + 0.004,  # 抬高 4mm 脱离地板共面
			float(spec["w"]),
			float(spec["h"]),
			float(spec["bevel"])
		)

	# 液压升降圆盘外缘 16 边形压顶（随变体切换：A/C=0.0m，B=+8.0m）
	var disc_y := 8.0 if variant_mode == 1 else 0.0
	_add_16gon_coping_ring(grp, "CopingRing_HydraulicDisc", DISC_RIM_RADIUS, disc_y + 0.004, 0.32, 0.10, 0.042)

func _add_16gon_coping_ring(parent: Node3D, tag: String, radius: float, y: float, width: float, height: float, bevel: float) -> void:
	var ring_node := Node3D.new()
	ring_node.name = tag
	parent.add_child(ring_node)

	for i in range(POLY_SIDES):
		var p0 := _poly_vertex(radius, i, y)
		var p1 := _poly_vertex(radius, i + 1, y)
		var delta := p1 - p0
		var full_len := delta.length()
		if full_len <= COPING_END_INSET * 2.0 + 0.1:
			continue
		var dir := delta / full_len
		# 两端各严格内缩 0.04m，相邻段在顶点处形成 0.08m 净缝，彻底消除 z-fighting
		var a := p0 + dir * COPING_END_INSET
		var b := p1 - dir * COPING_END_INSET
		var seg_len := (b - a).length()

		var mi := MeshInstance3D.new()
		mi.name = "%s_Seg%02d" % [tag, i]
		mi.mesh = _build_beveled_coping_mesh(seg_len, width, height, bevel)
		mi.material_override = _mat_granite_coping
		mi.position = (a + b) * 0.5
		mi.rotation.y = atan2(dir.x, dir.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring_node.add_child(mi)

		# 顶点处加铸铁接缝卡箍（略高于压顶 6mm、宽 16mm，完整包覆 0.08m 净缝）
		var radial := Vector3(p0.x - HALL_CENTER.x, 0.0, p0.z - HALL_CENTER.z).normalized()
		var clamp_yaw := atan2(radial.x, radial.z)
		var clamp_basis := Basis(Vector3.UP, clamp_yaw).scaled(Vector3(0.11, height + 0.012, width + 0.024))
		_clamp_transforms.append(Transform3D(clamp_basis, p0 + Vector3(0.0, (height + 0.012) * 0.5, 0.0)))

func _finalize_coping_clamp_multimesh(parent: Node3D) -> void:
	if _clamp_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _clamp_transforms.size()
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	mm.mesh = bx
	for i in range(_clamp_transforms.size()):
		mm.set_instance_transform(i, _clamp_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CopingJointClamps_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = _mat_cast_iron
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

## 沿 Z 轴挤出带顶部 45° 倒角的花岗岩压顶截面
func _build_beveled_coping_mesh(length: float, width: float, height: float, bevel: float) -> ArrayMesh:
	var hw := width * 0.5
	var hl := length * 0.5
	var b := minf(bevel, minf(hw * 0.45, height * 0.65))
	var profile: Array[Vector2] = [
		Vector2(-hw, 0.0),
		Vector2(hw, 0.0),
		Vector2(hw, height - b),
		Vector2(hw - b, height),
		Vector2(-hw + b, height),
		Vector2(-hw, height - b),
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var n := profile.size()
	for i in range(n):
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n]
		var v0 := Vector3(p0.x, p0.y, -hl)
		var v1 := Vector3(p1.x, p1.y, -hl)
		var v2 := Vector3(p1.x, p1.y, hl)
		var v3 := Vector3(p0.x, p0.y, hl)
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(v2)
		st.add_vertex(v0)
		st.add_vertex(v2)
		st.add_vertex(v3)

	var c_front := Vector3(0.0, height * 0.5, hl)
	var c_back := Vector3(0.0, height * 0.5, -hl)
	for i in range(n):
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n]
		st.add_vertex(c_front)
		st.add_vertex(Vector3(p1.x, p1.y, hl))
		st.add_vertex(Vector3(p0.x, p0.y, hl))
		st.add_vertex(c_back)
		st.add_vertex(Vector3(p0.x, p0.y, -hl))
		st.add_vertex(Vector3(p1.x, p1.y, -hl))

	st.generate_normals()
	return st.commit()

# ── 3. 16 边形鼓筒内壁均匀安装 8 处 1900 铸铁煤气壁灯灯座 ─────────────────────────────

func _build_eight_gas_wall_sconces(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "GasWallSconces_8x"
	parent.add_child(grp)

	# 沿 16 边形鼓筒内壁偶数面（0, 2, 4, 6, 8, 10, 12, 14）均匀安装 8 盏 1900 铸铁煤气壁灯
	var lamp_r := DRUM_WALL_INNER_RADIUS - 0.42
	for idx in range(8):
		var edge_i := idx * 2
		var angle := _poly_edge_mid_angle(edge_i)
		var pos := Vector3(
			HALL_CENTER.x + cos(angle) * lamp_r,
			3.0,
			HALL_CENTER.z + sin(angle) * lamp_r
		)
		var inward := Vector3(-cos(angle), 0.0, -sin(angle)).normalized()
		var yaw := atan2(inward.x, inward.z)

		var fixture := Node3D.new()
		fixture.name = "GasWallSconce_%02d" % (idx + 1)
		fixture.position = pos
		fixture.rotation.y = yaw
		grp.add_child(fixture)

		# 装饰铸铁玫瑰纹壁挂底盘（紧贴鼓筒内壁）
		var plate := _make_cylinder_mesh_node("WallRosette", 0.15, 0.045, _mat_cast_iron, false)
		plate.rotation.x = PI * 0.5
		plate.position = Vector3(0.0, -0.08, -0.39)
		fixture.add_child(plate)

		# 装饰铁艺悬臂支管 + 下弧斜撑 + 涡卷托环
		var arm := _make_box_mesh_node("BracketArm", Vector3(0.042, 0.046, 0.42), _mat_cast_iron, false)
		arm.position = Vector3(0.0, -0.08, -0.18)
		fixture.add_child(arm)

		var strut := _make_box_mesh_node("BracketScrollStrut", Vector3(0.032, 0.032, 0.36), _mat_cast_iron, false)
		strut.position = Vector3(0.0, -0.21, -0.25)
		strut.rotation.x = -0.60
		fixture.add_child(strut)

		# 黄铜燃气旋塞与底托杯
		var cup := _make_cylinder_mesh_node("BrassGasCup", 0.095, 0.065, _mat_brass_intaglio, false)
		cup.position = Vector3(0.0, -0.05, 0.0)
		fixture.add_child(cup)

		# 吹制玻璃灯笼罩（零阴影）
		var globe := _make_cylinder_mesh_node("GlassLanternGlobe", 0.115, 0.28, _mat_lamp_glass, false)
		globe.position = Vector3(0.0, 0.12, 0.0)
		fixture.add_child(globe)

		# 暖发光煤气灯芯（2400K）
		var wick := _make_cylinder_mesh_node("WarmGasWick", 0.04, 0.11, _mat_lamp_wick, false)
		wick.position = Vector3(0.0, 0.11, 0.0)
		fixture.add_child(wick)

		# 铸铁伞形烟帽与黄铜顶饰
		var hood := _make_cylinder_mesh_node("IronSmokeHood", 0.155, 0.065, _mat_cast_iron, false)
		hood.position = Vector3(0.0, 0.295, 0.0)
		fixture.add_child(hood)

		var finial := _make_cylinder_mesh_node("BrassFinial", 0.032, 0.085, _mat_brass_intaglio, false)
		finial.position = Vector3(0.0, 0.365, 0.0)
		fixture.add_child(finial)

# ── 4. E-1/E0/E1/E2 白瓷标高铭牌与阴文黄铜操作牌（贴合 16 边形鼓筒内壁） ────────────────

func _build_porcelain_and_brass_signage(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainAndBrassSignage"
	parent.add_child(grp)

	var wall_r := DRUM_WALL_INNER_RADIUS - 0.04
	# 4 处标高白瓷铭牌（均沿 16 边形鼓筒面法向朝向圆心，零穿模零闪烁）
	var plaques: Array[Dictionary] = [
		{"name": "Plaque_Em1", "edge": 9, "y": -2.2, "text": "E-1  -4.0m\nHYDRAULIC PIT"},
		{"name": "Plaque_E0", "edge": 13, "y": 1.85, "text": "E0   0.0m\nOBSERVATION RING"},
		{"name": "Plaque_E1", "edge": 7, "y": 5.85, "text": "E1  +4.0m\nPULLEY GALLERY"},
		{"name": "Plaque_E2", "edge": 1, "y": 9.85, "text": "E2  +8.0m\nEQUATORIAL DECK"},
	]
	for pl in plaques:
		var a := _poly_edge_mid_angle(int(pl["edge"]))
		var pos := Vector3(HALL_CENTER.x + cos(a) * wall_r, float(pl["y"]), HALL_CENTER.z + sin(a) * wall_r)
		var yaw := atan2(-cos(a), -sin(a))
		_add_porcelain_plaque(grp, str(pl["name"]), pos, yaw, str(pl["text"]))

	# 3 处阴文黄铜操作牌（主液压阀、底坑排水阀、配重锁止离合器）
	var brass_plates: Array[Dictionary] = [
		{"name": "BrassPlate_MainValve", "edge": 11, "y": 1.35, "text": "PRESSURE BUS\nMAIN RAM VALVE"},
		{"name": "BrassPlate_SumpDrain", "edge": 8, "y": -2.55, "text": "SUMP DRAIN\nWATER BUS W0-W2"},
		{"name": "BrassPlate_LockClutch", "edge": 3, "y": 5.45, "text": "COUNTERWEIGHT\nLOCKING CLUTCH"},
	]
	for bp in brass_plates:
		var a := _poly_edge_mid_angle(int(bp["edge"]))
		var pos := Vector3(HALL_CENTER.x + cos(a) * wall_r, float(bp["y"]), HALL_CENTER.z + sin(a) * wall_r)
		var yaw := atan2(-cos(a), -sin(a))
		_add_brass_valve_plate(grp, str(bp["name"]), pos, yaw, str(bp["text"]))

func _add_porcelain_plaque(parent: Node3D, node_name: String, pos: Vector3, yaw: float, text: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)

	var frame := _make_box_mesh_node("NavyFrame", Vector3(0.78, 0.38, 0.024), _mat_porcelain_navy, false)
	holder.add_child(frame)

	var face := _make_box_mesh_node("EnamelFace", Vector3(0.72, 0.32, 0.016), _mat_porcelain_white, false)
	face.position = Vector3(0.0, 0.0, 0.014)
	holder.add_child(face)

	var lbl := Label3D.new()
	lbl.name = "Inscription"
	lbl.text = text
	lbl.pixel_size = 0.0028
	lbl.font_size = 24
	lbl.modulate = Color(0.10, 0.16, 0.24)
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.position = Vector3(0.0, 0.0, 0.026)
	holder.add_child(lbl)

func _add_brass_valve_plate(parent: Node3D, node_name: String, pos: Vector3, yaw: float, text: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)

	var backing := _make_box_mesh_node("IronBacking", Vector3(0.58, 0.29, 0.022), _mat_cast_iron, false)
	holder.add_child(backing)

	var brass := _make_box_mesh_node("BrassFace", Vector3(0.52, 0.23, 0.014), _mat_brass_intaglio, false)
	brass.position = Vector3(0.0, 0.0, 0.013)
	holder.add_child(brass)

	var lbl := Label3D.new()
	lbl.name = "IntaglioText"
	lbl.text = text
	lbl.pixel_size = 0.0022
	lbl.font_size = 22
	lbl.modulate = Color(0.14, 0.11, 0.07)
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.position = Vector3(0.0, 0.0, 0.025)
	holder.add_child(lbl)

# ── 5. 活塞暗油渍与环廊浅色踩痕路标（贴合 16 边形环廊与破口方位） ─────────────────────

func _build_oil_stains_and_scuffs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "OilStainsAndFloorScuffs"
	parent.add_child(grp)

	var oil_spots: Array[Dictionary] = [
		{"name": "Oil_Pit_NW", "pos": Vector3(8.5, -3.98, 8.5), "size": Vector3(2.2, 0.01, 1.5), "yaw": 0.78},
		{"name": "Oil_Pit_NE", "pos": Vector3(19.5, -3.98, 8.5), "size": Vector3(2.0, 0.01, 1.6), "yaw": -0.78},
		{"name": "Oil_Pit_SW", "pos": Vector3(8.5, -3.98, 19.5), "size": Vector3(1.9, 0.01, 1.8), "yaw": 0.42},
		{"name": "Oil_E0_NorthGap", "pos": Vector3(14.0, 0.014, 3.6), "size": Vector3(1.8, 0.01, 1.1), "yaw": 0.0},
	]
	for s in oil_spots:
		var patch := _make_box_mesh_node(str(s["name"]), s["size"], _mat_oil_stain, false)
		patch.position = s["pos"]
		patch.rotation.y = float(s["yaw"])
		grp.add_child(patch)

	# 沿环廊指向 1.4m 破口的浅色踩痕（r=11.0m 径向引导至 r=9.65m 破口）
	var scuff_specs: Array[Dictionary] = [
		{"name": "Scuff_E0_N", "edge": 12, "y": 0.012},
		{"name": "Scuff_E0_S", "edge": 4, "y": 0.012},
		{"name": "Scuff_E1_W", "edge": 8, "y": 4.012},
		{"name": "Scuff_E1_E", "edge": 0, "y": 4.012},
		{"name": "Scuff_E2_E", "edge": 0, "y": 8.012},
	]
	for sc in scuff_specs:
		var a := _poly_edge_mid_angle(int(sc["edge"]))
		var pos := Vector3(HALL_CENTER.x + cos(a) * 11.1, float(sc["y"]), HALL_CENTER.z + sin(a) * 11.1)
		var trail := _make_box_mesh_node(str(sc["name"]), Vector3(1.15, 0.008, 2.4), _mat_scuff_trail, false)
		trail.position = pos
		trail.rotation.y = atan2(-cos(a), -sin(a))
		grp.add_child(trail)

# ── 6. 变体 C（C_Flooded）专属：16 边形低位圆筒壁水渍带、盐霜带与临时检修跳板 ───────────

func _build_flooded_drum_stains_and_planks(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FloodedVariantExtras"
	parent.add_child(grp)

	# 沿 16 边形鼓筒内壁（r=12.74m，每段两端内缩 0.04m 零 z-fighting）敷设水渍带与盐霜结晶带
	var stain_r := DRUM_WALL_INNER_RADIUS - 0.06
	for i in range(POLY_SIDES):
		var p0 := _poly_vertex(stain_r, i, 0.0)
		var p1 := _poly_vertex(stain_r, i + 1, 0.0)
		var delta := p1 - p0
		var full_len := delta.length()
		var dir := delta / full_len
		var seg_len := maxf(0.2, full_len - COPING_END_INSET * 2.0)
		var mid := (p0 + p1) * 0.5
		var yaw := atan2(dir.x, dir.z)

		# 低位暗湿水渍带（y=-3.1m, 高 1.1m）
		var wband := _make_box_mesh_node("DrumWaterStain_%02d" % i, Vector3(0.025, 1.10, seg_len), _mat_water_stain, false)
		wband.position = Vector3(mid.x, -3.10, mid.z)
		wband.rotation.y = yaw
		grp.add_child(wband)

		# 水位线上缘泛白盐霜结晶带（y=-2.42m, 高 0.26m，内偏 0.02m 绝不与水渍带共面）
		var inward := Vector3(HALL_CENTER.x - mid.x, 0.0, HALL_CENTER.z - mid.z).normalized()
		var sband := _make_box_mesh_node("DrumSaltFrost_%02d" % i, Vector3(0.025, 0.26, seg_len), _mat_salt_crust, false)
		sband.position = Vector3(mid.x, -2.42, mid.z) + inward * 0.02
		sband.rotation.y = yaw
		grp.add_child(sband)

	# E0 环廊内缘裙边 16 边形潮湿盐霜带（r=9.60m, y=-0.30m）
	for i in range(POLY_SIDES):
		var p0 := _poly_vertex(GALLERY_INNER_RADIUS - 0.05, i, -0.30)
		var p1 := _poly_vertex(GALLERY_INNER_RADIUS - 0.05, i + 1, -0.30)
		var delta := p1 - p0
		var seg_len := maxf(0.2, delta.length() - COPING_END_INSET * 2.0)
		var dir := delta.normalized()
		var s_e0 := _make_box_mesh_node("E0SkirtSaltFrost_%02d" % i, Vector3(0.025, 0.22, seg_len), _mat_salt_crust, false)
		s_e0.position = (p0 + p1) * 0.5
		s_e0.rotation.y = atan2(dir.x, dir.z)
		grp.add_child(s_e0)

	# 临时橡木检修木跳板（y=-3.2m 架高至蓄水面以上，配真实碰撞体；西侧跳板东移留出 >=1.1m 与鼓壁之间的通道，通往西侧泵房入口）
	var planks: Array[Dictionary] = [
		{"name": "TempPlank_WestWalk", "pos": Vector3(4.3, -3.2, 14.0), "size": Vector3(1.3, 0.14, 9.2), "yaw": 0.0},
		{"name": "TempPlank_NorthBridge", "pos": Vector3(9.2, -3.2, 6.2), "size": Vector3(9.6, 0.14, 1.3), "yaw": 0.22},
		{"name": "TempPlank_CenterSpur", "pos": Vector3(14.0, -3.2, 8.8), "size": Vector3(1.3, 0.14, 4.8), "yaw": 0.0},
	]
	for pk in planks:
		var body := StaticBody3D.new()
		body.name = str(pk["name"])
		body.position = pk["pos"]
		body.rotation.y = float(pk["yaw"])

		var sz: Vector3 = pk["size"]
		var mesh_node := _make_box_mesh_node("Mesh", sz, _mat_temp_plank, false)
		body.add_child(mesh_node)

		var sleeper_a := _make_box_mesh_node("Sleeper_A", Vector3(sz.x * 0.9, 0.65, 0.28), _mat_cast_iron, false)
		sleeper_a.position = Vector3(0.0, -0.38, -sz.z * 0.35)
		body.add_child(sleeper_a)
		var sleeper_b := _make_box_mesh_node("Sleeper_B", Vector3(sz.x * 0.9, 0.65, 0.28), _mat_cast_iron, false)
		sleeper_b.position = Vector3(0.0, -0.38, sz.z * 0.35)
		body.add_child(sleeper_b)

		var col := CollisionShape3D.new()
		col.name = "Collision"
		var shape := BoxShape3D.new()
		shape.size = sz
		col.shape = shape
		body.add_child(col)

		grp.add_child(body)

# ── 基础几何辅助 ─────────────────────────────────────────────────────────────────

func _make_box_mesh_node(node_name: String, size: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_cylinder_mesh_node(node_name: String, radius: float, height: float, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
