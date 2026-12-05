@tool
class_name F12DomeTrimSaltAndInstrumentsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶 (S10-06，28x24x28m)
## 大规模 MultiMeshInstance3D 批处理（浮槽外圈栏杆立柱与暗铜链节 160+80、加尼叶方石檐口齿饰与柱头 96+32、
## 浮槽自然白色盐碱结晶簇 128 [变体 C 扩至 224]、浮槽壁煤气灯架与灯罩 48+48、手摇驱动齿轮齿块 64，总合批 >= 650）、
## 手摇驱动绞盘（L=88 交互高光）、天文星图立柜、2.4m 红色浮起线与环轨踩痕路标。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F12Materials）。

const F12Materials := preload("res://levels/liminal_64/batch_02/f12/F12Materials.gd")

@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_CENTER := Vector3(14.0, 0.0, 14.0)
const POLY_SIDES: int = 16
const TROUGH_OUTER_R: float = 11.4
const TROUGH_INNER_R: float = 9.8
const CHAIN_GAP_WIDTH: float = 1.40

var _stanchion_transforms: Array[Transform3D] = []
var _chain_transforms: Array[Transform3D] = []
var _dentil_transforms: Array[Transform3D] = []
var _capital_transforms: Array[Transform3D] = []
var _salt_rime_transforms: Array[Transform3D] = []
var _lamp_bracket_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []
var _gear_tooth_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(28.0, 0.0),
		Vector2(28.0, 28.0),
		Vector2(0.0, 28.0),
	])

func rebuild() -> void:
	_clear_generated()
	_stanchion_transforms.clear()
	_chain_transforms.clear()
	_dentil_transforms.clear()
	_capital_transforms.clear()
	_salt_rime_transforms.clear()
	_lamp_bracket_transforms.clear()
	_lamp_globe_transforms.clear()
	_gear_tooth_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF12DomeTrimAndSalt"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_trough_railings_and_chains(root)
	_collect_garnier_cornice_dentils_and_capitals()
	_collect_salt_rime_clusters()
	_collect_trough_gas_lamps()
	_collect_azimuth_gear_teeth()
	_build_hand_crank_drive_winches(root)
	_build_star_chart_cabinets(root)
	_build_ring_scuffs_and_float_lines(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF12DomeTrimAndSalt":
			remove_child(child)
			child.queue_free()

# ── 1. 浮槽外圈铸铁栏杆立柱与暗铜链节（160+ 立柱 + 80 链节，四向留 1.4m 跨槽缺口） ────────

func _build_trough_railings_and_chains(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "TroughOuterRailings"
	parent.add_child(grp)

	var mat_steel := F12Materials.dark_steel_blue_dome()
	var mat_coping := F12Materials.pale_granite_coping()

	for ty: float in [4.0, 8.0]:
		for i in range(POLY_SIDES):
			var a0: float = (float(i) - 0.5) * TAU / float(POLY_SIDES)
			var a1: float = (float(i) + 0.5) * TAU / float(POLY_SIDES)
			var p0 := Vector3(HALL_CENTER.x + cos(a0) * TROUGH_OUTER_R, ty, HALL_CENTER.z + sin(a0) * TROUGH_OUTER_R)
			var p1 := Vector3(HALL_CENTER.x + cos(a1) * TROUGH_OUTER_R, ty, HALL_CENTER.z + sin(a1) * TROUGH_OUTER_R)
			var delta := p1 - p0
			var full_len := delta.length()
			var dir := delta / full_len
			var yaw := atan2(dir.x, dir.z)
			var pa := p0 + dir * 0.04
			var pb := p1 - dir * 0.04

			# 浅白花岗岩槽压顶（两端内缩 0.04m 零 z-fighting）
			var cop := _make_box_node("TroughCoping_%d_%02d" % [int(ty), i], Vector3(0.30, 0.09, (pb - pa).length()), mat_coping)
			cop.position = (pa + pb) * 0.5 + Vector3(0.0, 0.049, 0.0)
			cop.rotation.y = yaw
			grp.add_child(cop)

			# 四向主轴（i=0,4,8,12）留 1.4m 跨槽缺口并挂暗铜链节
			var is_gap: bool = (i % 4 == 0)
			if is_gap:
				var g0 := p0 + dir * (full_len * 0.5 - CHAIN_GAP_WIDTH * 0.5)
				var g1 := p0 + dir * (full_len * 0.5 + CHAIN_GAP_WIDTH * 0.5)
				_emit_trough_rail_seg(grp, "TRail_%d_%02d_A" % [int(ty), i], pa, g0, mat_steel)
				_emit_trough_rail_seg(grp, "TRail_%d_%02d_B" % [int(ty), i], g1, pb, mat_steel)

				# 10 节悬垂暗铜链（8 处缺口 × 10 = 80 链节）
				var c_start := g0 + Vector3(0.0, 0.92, 0.0)
				var c_end := g1 + Vector3(0.0, 0.92, 0.0)
				for lk in range(10):
					var t := (float(lk) + 0.5) / 10.0
					var lpos := c_start.lerp(c_end, t)
					lpos.y -= sin(t * PI) * 0.24
					var lb := Basis(Vector3.UP, yaw + (PI * 0.5 if lk % 2 == 1 else 0.0))
					_chain_transforms.append(Transform3D(lb, lpos))
			else:
				_emit_trough_rail_seg(grp, "TRail_%d_%02d" % [int(ty), i], pa, pb, mat_steel)

func _emit_trough_rail_seg(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_steel: Material) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.2:
		return
	var dir := delta / length
	var yaw := atan2(dir.x, dir.z)
	var mid := (a + b) * 0.5

	var count := maxi(2, int(ceil(length / 0.85)) + 1)
	for k in range(count):
		var t := float(k) / float(count - 1)
		_stanchion_transforms.append(Transform3D(Basis(Vector3.UP, yaw), a.lerp(b, t) + Vector3(0.0, 0.54, 0.0)))

	var top_r := _make_box_node(seg_name + "_Top", Vector3(0.056, 0.044, length), mat_steel)
	top_r.position = mid + Vector3(0.0, 1.06, 0.0)
	top_r.rotation.y = yaw
	parent.add_child(top_r)

	var mid_r := _make_box_node(seg_name + "_Mid", Vector3(0.036, 0.034, length), mat_steel)
	mid_r.position = mid + Vector3(0.0, 0.56, 0.0)
	mid_r.rotation.y = yaw
	parent.add_child(mid_r)

# ── 2. 加尼叶方石基座檐口齿饰与壁柱柱头（96 + 32 = 128 实例合批） ────────────────────────

func _collect_garnier_cornice_dentils_and_capitals() -> void:
	# 28x28m 方石基座四面内檐口齿饰（每面 24 块 × 4 面 = 96 块）
	for i in range(24):
		var c: float = 2.0 + float(i) * 1.04
		_dentil_transforms.append(Transform3D(Basis.IDENTITY, Vector3(c, 7.65, 1.25)))
		_dentil_transforms.append(Transform3D(Basis.IDENTITY, Vector3(c, 7.65, 26.75)))
		_dentil_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.25, 7.65, c)))
		_dentil_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(26.75, 7.65, c)))

	# 4m 柱距壁柱柱头（每面 8 处 × 4 面 = 32 处）
	for i in range(8):
		var p: float = 2.0 + float(i) * 3.42
		_capital_transforms.append(Transform3D(Basis.IDENTITY, Vector3(p, 3.72, 1.22)))
		_capital_transforms.append(Transform3D(Basis.IDENTITY, Vector3(p, 3.72, 26.78)))
		_capital_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.22, 3.72, p)))
		_capital_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(26.78, 3.72, p)))

# ── 3. 浮槽边缘自然白色盐碱结晶簇（128 实例；变体 C 扩至 224 实例覆盖环道与干槽） ─────────

func _collect_salt_rime_clusters() -> void:
	# 浮槽内外两圈自然盐碱结晶勾起跳边（64 × 2 = 128 簇）
	for ring_r: float in [TROUGH_OUTER_R - 0.14, TROUGH_INNER_R + 0.14]:
		for i in range(64):
			var a: float = float(i) * TAU / 64.0
			var scale_v: float = 0.75 + float((i * 7) % 5) * 0.14
			var b := Basis(Vector3.UP, a * 1.3).scaled(Vector3(0.32 * scale_v, 0.10 * scale_v, 0.24 * scale_v))
			_salt_rime_transforms.append(Transform3D(b, Vector3(HALL_CENTER.x + cos(a) * ring_r, 4.08, HALL_CENTER.z + sin(a) * ring_r)))

	# 变体 C（C_DrySumpSaltRime）：盐卤泼溅与干槽结晶，额外新增 96 簇盐霜覆盖 E1 环道与齿轮槽
	if variant_mode == 2:
		for i in range(48):
			var a: float = float(i) * TAU / 48.0 + 0.05
			var r_sp: float = 11.8 + float(i % 3) * 0.45
			var b := Basis(Vector3.UP, a).scaled(Vector3(0.55, 0.14, 0.42))
			_salt_rime_transforms.append(Transform3D(b, Vector3(HALL_CENTER.x + cos(a) * r_sp, 4.06, HALL_CENTER.z + sin(a) * r_sp)))
		for i in range(48):
			var a: float = float(i) * TAU / 48.0
			var b := Basis(Vector3.UP, a).scaled(Vector3(0.48, 0.18, 0.48))
			_salt_rime_transforms.append(Transform3D(b, Vector3(HALL_CENTER.x + cos(a) * 10.6, 8.15, HALL_CENTER.z + sin(a) * 10.6)))

# ── 4. 浮槽壁煤气灯架与灯罩（48 + 48 实例合批，零阴影） ────────────────────────────────────

func _collect_trough_gas_lamps() -> void:
	for ly: float in [2.8, 6.6, 10.4]:
		for i in range(POLY_SIDES):
			var a: float = float(i) * TAU / float(POLY_SIDES)
			var pos := Vector3(HALL_CENTER.x + cos(a) * 12.6, ly, HALL_CENTER.z + sin(a) * 12.6)
			var inward := Vector3(-cos(a), 0.0, -sin(a)).normalized()
			var b := Basis(Vector3.UP, atan2(inward.x, inward.z))
			_lamp_bracket_transforms.append(Transform3D(b, pos))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, pos + inward * 0.22 + Vector3(0.0, 0.15, 0.0)))

# ── 5. 手摇驱动齿轮齿块（64 实例合批，随变体 B 转位对齐） ──────────────────────────────────

func _collect_azimuth_gear_teeth() -> void:
	var phase_shift: float = (PI / 8.0) if variant_mode == 1 else 0.0
	for i in range(64):
		var a: float = phase_shift + float(i) * TAU / 64.0
		var pos := Vector3(HALL_CENTER.x + cos(a) * 10.6, 8.35, HALL_CENTER.z + sin(a) * 10.6)
		var b := Basis(Vector3.UP, atan2(cos(a), sin(a)))
		_gear_tooth_transforms.append(Transform3D(b, pos))

# ── 6. 手摇驱动绞盘（L=88 交互高光） ────────────────────────────────────────────────────

func _build_hand_crank_drive_winches(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "HandCrankDriveWinches"
	parent.add_child(grp)

	var mat_steel := F12Materials.dark_steel_blue_dome()
	var mat_brass := F12Materials.brass_equatorial()
	var mat_porcelain := F12Materials.porcelain_azimuth()

	var winch_specs: Array[Dictionary] = [
		{"name": "DomeCrankWinch_South", "pos": Vector3(14.0, 4.0, 26.0), "yaw": PI},
		{"name": "DomeCrankWinch_East", "pos": Vector3(26.0, 4.0, 14.0), "yaw": -PI * 0.5},
	]
	for ws in winch_specs:
		var w := Node3D.new()
		w.name = str(ws["name"])
		w.position = ws["pos"]
		w.rotation.y = float(ws["yaw"])
		grp.add_child(w)

		var housing := _make_box_node("CastGearHousing", Vector3(0.75, 1.05, 0.62), mat_steel)
		housing.position = Vector3(0.0, 0.525, 0.0)
		w.add_child(housing)

		var flywheel := _make_cyl_node("BrassCrankFlywheel", 0.44, 0.08, mat_brass)
		flywheel.rotation.x = PI * 0.5
		flywheel.position = Vector3(0.0, 0.92, 0.36)
		w.add_child(flywheel)

		var handle := _make_cyl_node("BrassCrankHandle", 0.036, 0.26, mat_brass)
		handle.rotation.x = PI * 0.5
		handle.position = Vector3(0.32, 0.92, 0.50)
		w.add_child(handle)

		# 白瓷方位角刻度盘（A0-A7）
		var dial := _make_cyl_node("PorcelainAzimuthDial", 0.28, 0.04, mat_porcelain)
		dial.position = Vector3(0.0, 1.08, 0.0)
		w.add_child(dial)

# ── 7. 天文星图立柜（E0 方石基座四角仪器室；变体 C 蒙帆布罩隔绝公理 06） ───────────────────

func _build_star_chart_cabinets(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "AstronomicalStarChartCabinets"
	parent.add_child(grp)

	var mat_steel := F12Materials.dark_steel_blue_dome()
	var mat_porcelain := F12Materials.porcelain_azimuth()
	var mat_brass := F12Materials.brass_equatorial()
	var mat_canvas := F12Materials.canvas_shroud()

	var corners: Array[Vector3] = [
		Vector3(4.2, 0.0, 4.2),
		Vector3(23.8, 0.0, 4.2),
		Vector3(4.2, 0.0, 23.8),
		Vector3(23.8, 0.0, 23.8),
	]
	for idx in range(corners.size()):
		var pt := corners[idx]
		var inward := Vector3(HALL_CENTER.x - pt.x, 0.0, HALL_CENTER.z - pt.z).normalized()
		var cab := Node3D.new()
		cab.name = "StarChartCabinet_%d" % (idx + 1)
		cab.position = pt
		cab.rotation.y = atan2(inward.x, inward.z)
		grp.add_child(cab)

		var body := _make_box_node("CabinetBody", Vector3(1.45, 2.05, 0.65), mat_steel)
		body.position = Vector3(0.0, 1.025, 0.0)
		cab.add_child(body)

		var chart := _make_box_node("CelestialChartPlate", Vector3(1.22, 1.15, 0.03), mat_porcelain)
		chart.position = Vector3(0.0, 1.32, 0.34)
		cab.add_child(chart)

		var roller := _make_cyl_node("BrassChartRoller", 0.05, 1.32, mat_brass)
		roller.rotation.z = PI * 0.5
		roller.position = Vector3(0.0, 1.92, 0.36)
		cab.add_child(roller)

		# 变体 C：厚帆布罩遮蔽玻璃镜柜防公理 06 倒影
		if variant_mode == 2:
			var shroud := _make_box_node("CanvasShroud", Vector3(1.36, 1.32, 0.08), mat_canvas)
			shroud.position = Vector3(0.0, 1.30, 0.39)
			cab.add_child(shroud)

# ── 8. 环轨踩痕路标与 2.4m 红色浮起标线 ────────────────────────────────────────────────

func _build_ring_scuffs_and_float_lines(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "RingScuffsAndFloatLines"
	parent.add_child(grp)

	var mat_scuff := F12Materials.pale_granite_coping()
	var mat_red := F12Materials.red_float_line()

	# 沿 E1 环廊指向四向 1.4m 跨槽缺口的浅色踩痕（抬高 8mm 零 z-fighting）
	for k in range(4):
		var a: float = float(k) * PI * 0.5
		var pos := Vector3(HALL_CENTER.x + cos(a) * 12.15, 4.008, HALL_CENTER.z + sin(a) * 12.15)
		var scuff := _make_box_node("RingTrackScuff_%d" % k, Vector3(1.25, 0.008, 1.65), mat_scuff)
		scuff.position = pos
		scuff.rotation.y = a
		grp.add_child(scuff)

	# 浮槽内壁 2.4m 浮起红标线（16 边形每段内缩 0.04m 零 z-fighting）
	for i in range(POLY_SIDES):
		var a0: float = float(i) * TAU / float(POLY_SIDES)
		var a1: float = float(i + 1) * TAU / float(POLY_SIDES)
		var r_f: float = 11.15
		var p0 := Vector3(HALL_CENTER.x + cos(a0) * r_f, 4.42, HALL_CENTER.z + sin(a0) * r_f)
		var p1 := Vector3(HALL_CENTER.x + cos(a1) * r_f, 4.42, HALL_CENTER.z + sin(a1) * r_f)
		var delta := p1 - p0
		var seg_len := maxf(0.2, delta.length() - 0.08)
		var dir := delta.normalized()
		var mark := _make_box_node("RedFloatLine_%02d" % i, Vector3(0.03, 0.09, seg_len), mat_red)
		mark.position = (p0 + p1) * 0.5
		mark.rotation.y = atan2(dir.x, dir.z)
		grp.add_child(mark)

# ── MultiMesh 统一提交（总实例 >= 650，全部 CAST_SHADOW_OFF） ──────────────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.022
	st_mesh.bottom_radius = 0.030
	st_mesh.height = 1.06
	st_mesh.radial_segments = 8
	st_mesh.rings = 1
	_emit_mm(parent, "TroughRailingStanchions_MultiMesh", st_mesh, _stanchion_transforms, F12Materials.dark_steel_blue_dome())

	var ch_mesh := TorusMesh.new()
	ch_mesh.inner_radius = 0.020
	ch_mesh.outer_radius = 0.040
	ch_mesh.rings = 8
	ch_mesh.ring_segments = 6
	_emit_mm(parent, "TroughChainLinks_MultiMesh", ch_mesh, _chain_transforms, F12Materials.brass_equatorial())

	var den_mesh := BoxMesh.new()
	den_mesh.size = Vector3(0.26, 0.24, 0.22)
	_emit_mm(parent, "GarnierCorniceDentils_MultiMesh", den_mesh, _dentil_transforms, F12Materials.garnier_limestone())

	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.62, 0.36, 0.44)
	_emit_mm(parent, "GarnierPilasterCapitals_MultiMesh", cap_mesh, _capital_transforms, F12Materials.pale_granite_coping())

	var salt_mesh := BoxMesh.new()
	salt_mesh.size = Vector3.ONE
	_emit_mm(parent, "SaltRimeClusters_MultiMesh", salt_mesh, _salt_rime_transforms, F12Materials.salt_rime_crust())

	var lbrk_mesh := BoxMesh.new()
	lbrk_mesh.size = Vector3(0.05, 0.05, 0.30)
	_emit_mm(parent, "TroughLampBrackets_MultiMesh", lbrk_mesh, _lamp_bracket_transforms, F12Materials.dark_steel_blue_dome())

	var lglb_mesh := SphereMesh.new()
	lglb_mesh.radius = 0.14
	lglb_mesh.height = 0.28
	lglb_mesh.radial_segments = 10
	lglb_mesh.rings = 6
	_emit_mm(parent, "TroughLampGlobes_MultiMesh", lglb_mesh, _lamp_globe_transforms, F12Materials.gaslight_trough_glow())

	var gear_mesh := BoxMesh.new()
	gear_mesh.size = Vector3(0.24, 0.26, 0.34)
	_emit_mm(parent, "AzimuthGearTeeth_MultiMesh", gear_mesh, _gear_tooth_transforms, F12Materials.brass_equatorial())

func _emit_mm(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D], mat: Material) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = mesh
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 基础几何辅助 ────────────────────────────────────────────────────────────────────────

func _make_box_node(node_name: String, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_cyl_node(node_name: String, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
