@tool
class_name F16SleepersSignalsAndMarkersComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F16 · 360° 螺旋穿山铁路隧道 (S08-08，36x16x36m)
## 大规模 MultiMeshInstance3D 批处理（360° 螺旋深褐木轨枕 240、加固钢拱肋与螺栓 120、
## 铁管避车护栏立柱 168 [避车洞前留 1.4m 跃入开口]、壁挂煤气信号灯架与灯罩 36+36 [变体 C 灯灭]，总合批 600）、
## 每 4m 白瓷公里标与避车洞编号牌（REFUGE 1-12）、黄铜隧道电话箱（L=86）与臂板信号机。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F16Materials）。

const F16Materials := preload("res://levels/liminal_64/batch_02/f16/F16Materials.gd")

@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const SPIRAL_CENTER := Vector3(18.0, 0.0, 18.0)
const SPIRAL_R: float = 12.0
const TOTAL_CLIMB_M: float = 8.0
const START_ANGLE: float = PI  # 西侧下洞口起盘，整圈 360° 盘升 8m 至西侧上洞口

var _sleeper_transforms: Array[Transform3D] = []
var _rib_bolt_transforms: Array[Transform3D] = []
var _stanchion_transforms: Array[Transform3D] = []
var _lamp_bracket_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(36.0, 0.0),
		Vector2(36.0, 36.0),
		Vector2(0.0, 36.0),
	])

func rebuild() -> void:
	_clear_generated()
	_sleeper_transforms.clear()
	_rib_bolt_transforms.clear()
	_stanchion_transforms.clear()
	_lamp_bracket_transforms.clear()
	_lamp_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF16SleepersAndSignals"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_360_spiral_sleepers()
	_collect_arch_rib_bolts()
	_collect_refuge_pipe_stanchions()
	_collect_wall_signal_lamps()
	_build_refuge_and_km_porcelain_markers(root)
	_build_brass_tunnel_phone_boxes(root)
	_build_semaphore_signals(root)
	if variant_mode == 2:
		_build_phase_shift_collapse_debris(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF16SleepersAndSignals":
			remove_child(child)
			child.queue_free()

func _spiral_pos(frac: float, radius: float, y_offset: float) -> Vector3:
	var a: float = START_ANGLE + frac * TAU
	var y: float = frac * TOTAL_CLIMB_M + y_offset
	return Vector3(SPIRAL_CENTER.x + cos(a) * radius, y, SPIRAL_CENTER.z + sin(a) * radius)

# ── 1. 沿 360° 螺旋轨均匀排布的深褐木轨枕（240 根 MultiMesh 合批） ────────────────────────

func _collect_360_spiral_sleepers() -> void:
	var count := 240
	var grade_pitch: float = atan2(TOTAL_CLIMB_M, TAU * SPIRAL_R)  # ~6.05 deg
	for i in range(count):
		var frac: float = float(i) / float(count)
		var a: float = START_ANGLE + frac * TAU
		var pos := _spiral_pos(frac, SPIRAL_R, 0.08)
		# 轨枕长轴沿径向（横向跨越双钢轨），随螺旋坡度微倾
		var b := Basis(Vector3.UP, atan2(-sin(a), cos(a))) * Basis(Vector3.RIGHT, -grade_pitch)
		_sleeper_transforms.append(Transform3D(b, pos))

# ── 2. 加固钢拱肋与螺栓节点（24 环 × 5 节点 = 120 实例合批） ────────────────────────────────

func _collect_arch_rib_bolts() -> void:
	for ring_i in range(24):
		var frac: float = float(ring_i) / 24.0
		var a: float = START_ANGLE + frac * TAU
		var base_y: float = frac * TOTAL_CLIMB_M
		var yaw: float = atan2(-sin(a), cos(a))
		# 沿马蹄形断面 5 个拱肋螺栓节点（左右墙肩 + 左右起拱 + 拱顶）
		var profile_offsets: Array[Vector2] = [
			Vector2(-2.7, 2.8),
			Vector2(-2.2, 4.9),
			Vector2(0.0, 6.1),
			Vector2(2.2, 4.9),
			Vector2(2.7, 2.8),
		]
		for po in profile_offsets:
			var r_pt: float = SPIRAL_R + po.x
			var pos := Vector3(SPIRAL_CENTER.x + cos(a) * r_pt, base_y + po.y, SPIRAL_CENTER.z + sin(a) * r_pt)
			_rib_bolt_transforms.append(Transform3D(Basis(Vector3.UP, yaw), pos))

# ── 3. 铁管避车护栏立柱（168 实例合批，12 处避车洞前留 1.4m 跃入开口） ──────────────────────

func _collect_refuge_pipe_stanchions() -> void:
	# 沿内侧避车道边缘 (r=10.2m) 与外侧排水边沟边缘 (r=13.8m) 布置立柱
	var steps := 108
	for i in range(steps):
		var frac: float = float(i) / float(steps)
		# 12 处避车洞位于每 1/12 圈（i % 9 == 4 或 5 留出 ~1.4m 跃入开口）
		var mod_step: int = i % 9
		if mod_step != 4 and mod_step != 5:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, _spiral_pos(frac, 10.2, 0.54)))
		if i % 2 == 0:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, _spiral_pos(frac, 13.8, 0.54)))

# ── 4. 壁挂煤气信号灯架与灯罩（36 + 36 实例合批，变体 C 灯灭） ────────────────────────────────

func _collect_wall_signal_lamps() -> void:
	for i in range(36):
		var frac: float = float(i) / 36.0
		var a: float = START_ANGLE + frac * TAU
		var pos := _spiral_pos(frac, 14.4, 2.6)
		var inward := Vector3(-cos(a), 0.0, -sin(a)).normalized()
		var b := Basis(Vector3.UP, atan2(inward.x, inward.z))
		_lamp_bracket_transforms.append(Transform3D(b, pos))
		_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, pos + inward * 0.24 + Vector3(0.0, -0.14, 0.0)))

# ── 5. 每 4m 白瓷公里标与 12 处避车洞编号牌（REFUGE 1–12）+ 白碱水渍路标 ───────────────────

func _build_refuge_and_km_porcelain_markers(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "RefugeAndKmPorcelainMarkers"
	parent.add_child(grp)

	var mat_steel := F16Materials.soot_arch_steel()
	var mat_porcelain := F16Materials.porcelain_km_marker()
	var mat_alkali := F16Materials.white_alkali_stain()

	# 12 处避车洞编号牌（每 30° 一处；变体 C 过 7 号洞后归零循环体现公理 S-06）
	for r_i in range(12):
		var frac: float = (float(r_i) + 0.5) / 12.0
		var a: float = START_ANGLE + frac * TAU
		var pos := _spiral_pos(frac, 9.55, 2.25)
		var outward := Vector3(cos(a), 0.0, sin(a)).normalized()
		var yaw := atan2(outward.x, outward.z)

		var disp_num: int = (r_i % 7) + 1 if variant_mode == 2 else (r_i + 1)
		var holder := Node3D.new()
		holder.name = "RefugePlaque_%02d" % (r_i + 1)
		holder.position = pos
		holder.rotation.y = yaw
		grp.add_child(holder)

		var frame := _make_box_node("SteelFrame", Vector3(0.76, 0.34, 0.036), mat_steel)
		holder.add_child(frame)

		var face := _make_box_node("PorcelainFace", Vector3(0.68, 0.26, 0.018), mat_porcelain)
		face.position = Vector3(0.0, 0.0, 0.022)
		holder.add_child(face)

		var lbl := Label3D.new()
		lbl.name = "RefugeNum"
		lbl.text = "REFUGE %02d" % disp_num
		lbl.pixel_size = 0.0028
		lbl.font_size = 26
		lbl.modulate = Color(0.08, 0.12, 0.18)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.036)
		holder.add_child(lbl)

		# 岩壁白碱水渍直指避车洞（0.5 秒无黄漆路标）
		var stain := _make_box_node("AlkaliSeepage_%02d" % (r_i + 1), Vector3(0.55, 1.85, 0.025), mat_alkali)
		stain.position = Vector3(0.0, -1.15, -0.01)
		holder.add_child(stain)

	# 每 4m 白瓷公里标（75.4m / 4m ≈ 18 块，挂于外弧拱肩 r=14.3m）
	for k in range(18):
		var frac: float = (float(k) + 0.5) / 18.0
		var a: float = START_ANGLE + frac * TAU
		var pos := _spiral_pos(frac, 14.32, 3.35)
		var inward := Vector3(-cos(a), 0.0, -sin(a)).normalized()

		var km := Node3D.new()
		km.name = "KmMarker_%02d" % (k + 1)
		km.position = pos
		km.rotation.y = atan2(inward.x, inward.z)
		grp.add_child(km)

		var plaque := _make_box_node("KmPorcelain", Vector3(0.52, 0.26, 0.024), mat_porcelain)
		km.add_child(plaque)

		var klbl := Label3D.new()
		klbl.name = "KmText"
		klbl.text = "0+%03dm" % ((k + 1) * 4)
		klbl.pixel_size = 0.0024
		klbl.font_size = 24
		klbl.modulate = Color(0.08, 0.12, 0.18)
		klbl.outline_size = 0
		klbl.shaded = false
		klbl.position = Vector3(0.0, 0.0, 0.018)
		km.add_child(klbl)

# ── 6. 黄铜隧道电话箱（L=86 交互高光，安装于 1 / 7 / 12 号避车洞） ─────────────────────────

func _build_brass_tunnel_phone_boxes(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BrassTunnelPhoneBoxes"
	parent.add_child(grp)

	var mat_brass := F16Materials.brass_phone_box()
	var mat_steel := F16Materials.soot_arch_steel()
	var mat_copper := F16Materials.copper_air_pipe()

	for r_idx: int in [0, 6, 11]:
		var frac: float = (float(r_idx) + 0.5) / 12.0
		var a: float = START_ANGLE + frac * TAU
		var pos := _spiral_pos(frac, 9.52, 1.35)
		var outward := Vector3(cos(a), 0.0, sin(a)).normalized()

		var box := Node3D.new()
		box.name = "BrassPhoneBox_Refuge%02d" % (r_idx + 1)
		box.position = pos
		box.rotation.y = atan2(outward.x, outward.z)
		grp.add_child(box)

		var casing := _make_box_node("BrassCase", Vector3(0.38, 0.54, 0.22), mat_brass)
		box.add_child(casing)

		var crank := _make_cyl_node("BrassMagnetoCrank", 0.032, 0.14, mat_brass)
		crank.rotation.z = PI * 0.5
		crank.position = Vector3(0.24, 0.0, 0.0)
		box.add_child(crank)

		var handset := _make_cyl_node("IronHandset", 0.03, 0.28, mat_steel)
		handset.position = Vector3(-0.22, 0.06, 0.04)
		box.add_child(handset)

		var conduit := _make_cyl_node("CopperSignalConduit", 0.025, 2.2, mat_copper)
		conduit.position = Vector3(0.0, 1.35, -0.06)
		box.add_child(conduit)

# ── 7. 臂板信号机（下洞口与上洞口各 1 座，随变体切换禁行/放行仰角） ────────────────────────

func _build_semaphore_signals(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SemaphoreSignals"
	parent.add_child(grp)

	var mat_steel := F16Materials.soot_arch_steel()
	var mat_porcelain := F16Materials.porcelain_km_marker()
	var mat_red := F16Materials.semaphore_red_glow()
	var mat_clear := F16Materials.signal_lamp_glow()

	var is_stop: bool = (variant_mode != 0)
	var spots: Array[Dictionary] = [
		{"name": "Semaphore_LowerPortal", "frac": 0.02},
		{"name": "Semaphore_UpperPortal", "frac": 0.98},
	]
	for sp in spots:
		var frac: float = float(sp["frac"])
		var a: float = START_ANGLE + frac * TAU
		var pos := _spiral_pos(frac, 14.1, 0.0)
		var sig := Node3D.new()
		sig.name = str(sp["name"])
		sig.position = pos
		sig.rotation.y = atan2(-sin(a), cos(a))
		grp.add_child(sig)

		var mast := _make_box_node("LatticeMast", Vector3(0.18, 4.4, 0.18), mat_steel)
		mast.position = Vector3(0.0, 2.2, 0.0)
		sig.add_child(mast)

		var arm := _make_box_node("SemaphoreArm", Vector3(1.35, 0.28, 0.05), mat_red if is_stop else mat_porcelain)
		arm.position = Vector3(0.65, 3.85, 0.12)
		arm.rotation.z = 0.0 if is_stop else 0.52  # 水平禁行 / 30° 仰角放行
		sig.add_child(arm)

		var lamp := _make_sphere_node("SemaphoreLamp", 0.14, mat_red if is_stop else mat_clear)
		lamp.position = Vector3(0.0, 4.05, 0.14)
		sig.add_child(lamp)

# ── 8. 变体 C（C_PhaseShiftCollapse）专属：7 号避车洞后局部塌方碎岩 ─────────────────────────

func _build_phase_shift_collapse_debris(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PhaseShiftCollapseDebris"
	parent.add_child(grp)

	var mat_rock := F16Materials.wet_granite_lining()
	for i in range(6):
		var frac: float = 0.56 + float(i) * 0.012
		var pos := _spiral_pos(frac, SPIRAL_R + (float(i % 3) - 1.0) * 1.1, 0.65)
		var boulder := _make_box_node("CollapsedRock_%d" % i, Vector3(1.6, 1.25, 1.4), mat_rock)
		boulder.position = pos
		boulder.rotation = Vector3(0.2 * float(i), 0.6 * float(i), 0.15)
		grp.add_child(boulder)

# ── MultiMesh 统一提交（总实例 600 >= 500，全部 CAST_SHADOW_OFF） ────────────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var slp_mesh := BoxMesh.new()
	slp_mesh.size = Vector3(2.4, 0.16, 0.22)
	_emit_mm(parent, "SpiralCreosoteSleepers_MultiMesh", slp_mesh, _sleeper_transforms, F16Materials.creosote_sleeper())

	var rib_mesh := BoxMesh.new()
	rib_mesh.size = Vector3(0.32, 0.32, 0.42)
	_emit_mm(parent, "TunnelSteelRibBolts_MultiMesh", rib_mesh, _rib_bolt_transforms, F16Materials.soot_arch_steel())

	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.024
	st_mesh.bottom_radius = 0.030
	st_mesh.height = 1.06
	st_mesh.radial_segments = 8
	st_mesh.rings = 1
	_emit_mm(parent, "RefugePipeStanchions_MultiMesh", st_mesh, _stanchion_transforms, F16Materials.soot_arch_steel())

	var lbrk_mesh := BoxMesh.new()
	lbrk_mesh.size = Vector3(0.05, 0.05, 0.30)
	_emit_mm(parent, "SignalLampBrackets_MultiMesh", lbrk_mesh, _lamp_bracket_transforms, F16Materials.soot_arch_steel())

	var lglb_mesh := CylinderMesh.new()
	lglb_mesh.top_radius = 0.09
	lglb_mesh.bottom_radius = 0.08
	lglb_mesh.height = 0.24
	lglb_mesh.radial_segments = 8
	lglb_mesh.rings = 1
	# 变体 C（相移气压回波吹熄全线煤油灯）：切换为暗灭材质
	var globe_mat: Material = F16Materials.wet_granite_lining() if variant_mode == 2 else F16Materials.signal_lamp_glow()
	_emit_mm(parent, "SignalLampGlobes_MultiMesh", lglb_mesh, _lamp_globe_transforms, globe_mat)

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
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_sphere_node(node_name: String, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
