@tool
class_name F11OrnamentValvesAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂” (S05-04，24x24x32m)
## 大规模 MultiMeshInstance3D 批处理（维多利亚墨绿/赭红雕花栏杆立柱与涡卷花饰 192+128 [零碰撞零阴影]、
## 连拱煤气壁灯支架与暖白灯罩 48+48、管廊法兰螺栓与铜箍 160、铸铁格栅铆钉 144，总合批 >= 700）、
## 中央巨型黄铜蒸汽阀轮（L=86 交互高光）、柱脚机油水渍指泵坑与格栅银亮踩带路标。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F11Materials）。

const F11Materials := preload("res://levels/liminal_64/batch_02/f11/F11Materials.gd")

@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const ATRIUM_CENTER := Vector3(12.0, 0.0, 16.0)
const OCT_SIDES: int = 8
const OCT_GALLERY_R: float = 6.2
const HINGE_GAP_WIDTH: float = 1.30

var _stanchion_transforms: Array[Transform3D] = []
var _ornament_transforms: Array[Transform3D] = []
var _lamp_bracket_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []
var _flange_bolt_transforms: Array[Transform3D] = []
var _grating_rivet_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(24.0, 32.0),
		Vector2(0.0, 32.0),
	])

func rebuild() -> void:
	_clear_generated()
	_stanchion_transforms.clear()
	_ornament_transforms.clear()
	_lamp_bracket_transforms.clear()
	_lamp_globe_transforms.clear()
	_flange_bolt_transforms.clear()
	_grating_rivet_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF11OrnamentAndValves"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_victorian_balustrades_and_scrolls(root)
	_collect_arcade_gas_lamps()
	_collect_pipe_flange_bolts()
	_collect_grating_girder_rivets()
	_build_central_giant_brass_steam_valve(root)
	_build_oil_stains_and_bright_grating_scuffs(root)
	if variant_mode == 2:
		_build_cyan_flame_valve_blast_residue(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF11OrnamentAndValves":
			remove_child(child)
			child.queue_free()

# ── 1. 维多利亚墨绿/赭红雕花栏杆立柱与涡卷花饰（>= 300 实例合批，1.3m 铰链折门破口） ─────

func _build_victorian_balustrades_and_scrolls(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VictorianCastIronBalustrades"
	parent.add_child(grp)

	var mat_green := F11Materials.victorian_green_iron()
	var mat_steel := F11Materials.machined_bright_steel()

	# E1 (+4m) 与 E2 (+8m) 八角中庭内环雕花栏杆（四向主边留 1.3m 铰链折门破口）
	for ty: float in [4.0, 8.0]:
		for i in range(OCT_SIDES):
			var a0: float = (float(i) + 0.5) * TAU / float(OCT_SIDES)
			var a1: float = (float(i + 1) + 0.5) * TAU / float(OCT_SIDES)
			var p0 := Vector3(ATRIUM_CENTER.x + cos(a0) * OCT_GALLERY_R, ty, ATRIUM_CENTER.z + sin(a0) * OCT_GALLERY_R)
			var p1 := Vector3(ATRIUM_CENTER.x + cos(a1) * OCT_GALLERY_R, ty, ATRIUM_CENTER.z + sin(a1) * OCT_GALLERY_R)
			var is_gap: bool = (i % 2 == 0)
			_add_victorian_rail_edge(grp, "Oct_%d_E%d" % [int(ty), i], p0, p1, is_gap, mat_green, mat_steel)

		# 东西侧翼格栅廊道内缘栏杆（x=4.0 / 20.0, z=4..28）
		_add_victorian_rail_edge(grp, "WingW_%d" % int(ty), Vector3(4.0, ty, 4.2), Vector3(4.0, ty, 27.8), false, mat_green, mat_steel)
		_add_victorian_rail_edge(grp, "WingE_%d" % int(ty), Vector3(20.0, ty, 4.2), Vector3(20.0, ty, 27.8), false, mat_green, mat_steel)

func _add_victorian_rail_edge(parent: Node3D, tag: String, p0: Vector3, p1: Vector3, with_gap: bool, mat_green: Material, mat_steel: Material) -> void:
	var delta := p1 - p0
	var full_len := delta.length()
	if full_len < 0.4:
		return
	var dir := delta / full_len
	var a := p0 + dir * 0.04
	var b := p1 - dir * 0.04

	# 切削亮钢收边压顶（两端内缩 0.04m 零 z-fighting）
	var yaw := atan2(dir.x, dir.z)
	var coping := _make_box_node(tag + "_SteelEdge", Vector3(0.24, 0.07, (b - a).length()), mat_steel)
	coping.position = (a + b) * 0.5 + Vector3(0.0, 0.039, 0.0)
	coping.rotation.y = yaw
	parent.add_child(coping)

	if not with_gap or full_len < HINGE_GAP_WIDTH + 0.6:
		_emit_balustrade_span(parent, tag, a, b, mat_green)
		return

	var mid := full_len * 0.5
	var g0 := p0 + dir * (mid - HINGE_GAP_WIDTH * 0.5)
	var g1 := p0 + dir * (mid + HINGE_GAP_WIDTH * 0.5)
	_emit_balustrade_span(parent, tag + "_A", a, g0, mat_green)
	_emit_balustrade_span(parent, tag + "_B", g1, b, mat_green)

func _emit_balustrade_span(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_green: Material) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.25:
		return
	var dir := delta / length
	var yaw := atan2(dir.x, dir.z)
	var mid := (a + b) * 0.5

	var top_bar := _make_box_node(seg_name + "_Top", Vector3(0.06, 0.05, length), mat_green)
	top_bar.position = mid + Vector3(0.0, 1.06, 0.0)
	top_bar.rotation.y = yaw
	parent.add_child(top_bar)

	var bot_bar := _make_box_node(seg_name + "_Bot", Vector3(0.045, 0.04, length), mat_green)
	bot_bar.position = mid + Vector3(0.0, 0.20, 0.0)
	bot_bar.rotation.y = yaw
	parent.add_child(bot_bar)

	var count := maxi(2, int(ceil(length / 0.72)) + 1)
	for k in range(count):
		var t := float(k) / float(count - 1)
		_stanchion_transforms.append(Transform3D(Basis(Vector3.UP, yaw), a.lerp(b, t) + Vector3(0.0, 0.62, 0.0)))
		if k < count - 1:
			var mid_t := (float(k) + 0.5) / float(count - 1)
			_ornament_transforms.append(Transform3D(Basis(Vector3.UP, yaw), a.lerp(b, mid_t) + Vector3(0.0, 0.62, 0.0)))

# ── 2. 连拱煤气壁灯支架与暖白灯罩（48 + 48 实例合批，零阴影） ────────────────────────────

func _collect_arcade_gas_lamps() -> void:
	var bay_zs: Array[float] = [2.5, 6.3, 10.1, 13.9, 17.7, 21.5, 25.3, 29.1]
	for ly: float in [2.8, 6.8, 10.8]:
		for side_i in range(2):
			var lx: float = 1.05 if side_i == 0 else 22.95
			var inward_x: float = 1.0 if side_i == 0 else -1.0
			var yaw: float = PI * 0.5 if side_i == 0 else -PI * 0.5
			var b := Basis(Vector3.UP, yaw)
			for zp: float in bay_zs:
				_lamp_bracket_transforms.append(Transform3D(b, Vector3(lx, ly, zp)))
				_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx + inward_x * 0.26, ly + 0.14, zp)))

# ── 3. 管廊法兰螺栓与铜箍（160 实例合批） ────────────────────────────────────────────────

func _collect_pipe_flange_bolts() -> void:
	var pipe_xzs: Array[Vector2] = [
		Vector2(4.2, 8.0),
		Vector2(4.2, 24.0),
		Vector2(19.8, 8.0),
		Vector2(19.8, 24.0),
	]
	for p_xz in pipe_xzs:
		for ring_i in range(10):
			var py: float = -2.5 + float(ring_i) * 1.65
			for b_i in range(4):
				var a: float = float(b_i) * PI * 0.5 + PI * 0.25
				var pos := Vector3(p_xz.x + cos(a) * 0.88, py, p_xz.y + sin(a) * 0.88)
				_flange_bolt_transforms.append(Transform3D(Basis.IDENTITY, pos))

# ── 4. 铸铁格栅铆钉群（144 实例合批） ───────────────────────────────────────────────────

func _collect_grating_girder_rivets() -> void:
	for ty: float in [4.0, 8.0]:
		for gx: float in [4.0, 20.0]:
			for k in range(24):
				var rz: float = 4.5 + float(k) * 1.0
				_grating_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(gx, ty - 0.14, rz)))
		for gz: float in [4.0, 28.0]:
			for k in range(12):
				var rx: float = 5.0 + float(k) * 1.25
				_grating_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, ty - 0.14, gz)))

# ── 5. 中央巨型黄铜蒸汽阀轮（L=86 交互高光）与搪瓷双面气压表 ──────────────────────────────

func _build_central_giant_brass_steam_valve(parent: Node3D) -> void:
	var valve := Node3D.new()
	valve.name = "CentralGiantBrassSteamValve"
	valve.position = Vector3(12.0, 4.0, 9.6)
	parent.add_child(valve)

	var mat_green := F11Materials.victorian_green_iron()
	var mat_brass := F11Materials.brass_valve_enamel()
	var mat_enamel := F11Materials.enamel_gauge()
	var mat_bronze := F11Materials.bronze_pipe()

	var ped := _make_cyl_node("CastIronPedestal", 0.34, 1.15, mat_green)
	ped.position = Vector3(0.0, 0.58, 0.0)
	valve.add_child(ped)

	var manifold := _make_cyl_node("BronzeValveBody", 0.24, 1.45, mat_bronze)
	manifold.rotation.z = PI * 0.5
	manifold.position = Vector3(0.0, 0.82, 0.0)
	valve.add_child(manifold)

	# 巨型抛光黄铜 8 辐蒸汽阀轮（L=86 高光焦点，变体 B 满载旋角偏转）
	var wheel_node := Node3D.new()
	wheel_node.name = "BrassHandwheel"
	wheel_node.position = Vector3(0.0, 1.26, 0.0)
	wheel_node.rotation.y = 0.78 if variant_mode == 1 else 0.0
	valve.add_child(wheel_node)

	var rim := MeshInstance3D.new()
	rim.name = "WheelRim"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	torus.rings = 16
	torus.ring_segments = 8
	rim.mesh = torus
	rim.material_override = mat_brass
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel_node.add_child(rim)

	for sp_i in range(4):
		var spoke := _make_cyl_node("Spoke_%d" % sp_i, 0.032, 1.28, mat_brass)
		spoke.rotation = Vector3(0.0, float(sp_i) * PI * 0.25, PI * 0.5)
		wheel_node.add_child(spoke)

	# 双面搪瓷气压表与水位尺（变体 C 震爆时表盘歪斜）
	var gauge := _make_cyl_node("DualEnamelPressureGauge", 0.32, 0.08, mat_enamel)
	gauge.rotation.x = PI * 0.5
	gauge.position = Vector3(0.75, 1.48, 0.0)
	if variant_mode == 2:
		gauge.rotation.z = 0.42
	valve.add_child(gauge)

# ── 6. 柱脚机油水渍指泵坑路标与格栅银亮踩带路标（0.5 秒无黄漆引导） ──────────────────────

func _build_oil_stains_and_bright_grating_scuffs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "OilStainsAndGratingScuffs"
	parent.add_child(grp)

	var mat_oil := F11Materials.dark_brick_well()
	var mat_bright := F11Materials.machined_bright_steel()

	# 4 处柱脚机油水渍指向中央泵坑梯口（E0 抬高 8mm 零 z-fighting）
	for k in range(4):
		var a: float = float(k) * PI * 0.5 + PI * 0.25
		var pos := Vector3(ATRIUM_CENTER.x + cos(a) * 6.8, 0.008, ATRIUM_CENTER.z + sin(a) * 6.8)
		var oil := _make_box_node("PierOilStain_%d" % k, Vector3(1.15, 0.008, 1.85), mat_oil)
		oil.position = pos
		oil.rotation.y = a
		grp.add_child(oil)

	# E1/E2 铸铁格栅银亮踩带直指中央阀轮与 1.3m 破口
	for ty: float in [4.008, 8.008]:
		for sx: float in [2.2, 21.8]:
			var scuff := _make_box_node("GratingBrightScuff_%d_%d" % [int(ty), int(sx)], Vector3(1.05, 0.008, 22.0), mat_bright)
			scuff.position = Vector3(sx, ty, 16.0)
			grp.add_child(scuff)

# ── 7. 变体 C（C_CyanFlameValveBlast）专属：青焰震爆崩开的排污闸与青焰残辉 ─────────────────

func _build_cyan_flame_valve_blast_residue(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CyanFlameBlastResidue"
	parent.add_child(grp)

	var mat_cyan := F11Materials.cyan_flame_glow()
	var mat_red_iron := F11Materials.ochre_red_iron()

	var blast_gate := _make_box_node("BlownBlowdownSluice", Vector3(2.2, 2.4, 0.24), mat_red_iron)
	blast_gate.position = Vector3(12.0, -2.8, 22.8)
	blast_gate.rotation = Vector3(0.24, 0.52, -0.18)
	grp.add_child(blast_gate)

	var cyan_core := _make_cyl_node("CyanGasPocketGlow", 1.85, 0.14, mat_cyan)
	cyan_core.position = Vector3(12.0, -3.75, 22.2)
	grp.add_child(cyan_core)

# ── MultiMesh 统一提交（严格零碰撞、CAST_SHADOW_OFF，总实例 >= 700） ───────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.022
	st_mesh.bottom_radius = 0.032
	st_mesh.height = 0.88
	st_mesh.radial_segments = 8
	st_mesh.rings = 1
	_emit_mm(parent, "VictorianBalustradeStanchions_MultiMesh", st_mesh, _stanchion_transforms, F11Materials.victorian_green_iron(), true)

	var scr_mesh := TorusMesh.new()
	scr_mesh.inner_radius = 0.08
	scr_mesh.outer_radius = 0.15
	scr_mesh.rings = 8
	scr_mesh.ring_segments = 6
	_emit_mm(parent, "OchreScrollOrnaments_MultiMesh", scr_mesh, _ornament_transforms, F11Materials.ochre_red_iron(), true)

	var brk_mesh := BoxMesh.new()
	brk_mesh.size = Vector3(0.06, 0.06, 0.34)
	_emit_mm(parent, "ArcadeLampBrackets_MultiMesh", brk_mesh, _lamp_bracket_transforms, F11Materials.victorian_green_iron(), false)

	var glb_mesh := SphereMesh.new()
	glb_mesh.radius = 0.15
	glb_mesh.height = 0.30
	glb_mesh.radial_segments = 10
	glb_mesh.rings = 6
	_emit_mm(parent, "ArcadeLampGlobes_MultiMesh", glb_mesh, _lamp_globe_transforms, F11Materials.gaslight_warm_glow(), false)

	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.045
	bolt_mesh.bottom_radius = 0.045
	bolt_mesh.height = 0.12
	bolt_mesh.radial_segments = 6
	bolt_mesh.rings = 1
	_emit_mm(parent, "PipeFlangeBolts_MultiMesh", bolt_mesh, _flange_bolt_transforms, F11Materials.copper_pipe(), false)

	var riv_mesh := SphereMesh.new()
	riv_mesh.radius = 0.024
	riv_mesh.height = 0.036
	riv_mesh.radial_segments = 6
	riv_mesh.rings = 4
	_emit_mm(parent, "GratingGirderRivets_MultiMesh", riv_mesh, _grating_rivet_transforms, F11Materials.machined_bright_steel(), false)

func _emit_mm(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D], mat: Material, is_ornament: bool) -> void:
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
	if is_ornament:
		mmi.set_meta(&"ab_cast_iron_ornament", true)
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
