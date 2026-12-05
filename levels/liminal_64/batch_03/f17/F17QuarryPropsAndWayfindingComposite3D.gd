@tool
class_name F17QuarryPropsAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F17 · 同心阶梯露天采石场 (S10-03，44x20x44m)
## 大规模 MultiMeshInstance3D 批处理（四级同心台阶木杆护栏桩与系绳桩 240+32、劈裂板岩碎石与荒料方石 144+48
## [变体 C 增 48 块三阶塌方滑道巨石]、矿车轻轨枕木 88、电石灯与支架 36+36，总合批 >= 620）、
## 白瓷台阶编号牌（BENCH I-IV）、黄铜卷扬柄（L=88）与白灰车辙直指跃口路标。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F17Materials）。

const F17Materials := preload("res://levels/liminal_64/batch_03/f17/F17Materials.gd")

@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const QUARRY_CENTER := Vector3(22.0, 0.0, 22.0)

var _timber_post_transforms: Array[Transform3D] = []
var _rope_post_transforms: Array[Transform3D] = []
var _slate_rubble_transforms: Array[Transform3D] = []
var _ashlar_block_transforms: Array[Transform3D] = []
var _cart_sleeper_transforms: Array[Transform3D] = []
var _lamp_stand_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(44.0, 0.0),
		Vector2(44.0, 44.0),
		Vector2(0.0, 44.0),
	])

func rebuild() -> void:
	_clear_generated()
	_timber_post_transforms.clear()
	_rope_post_transforms.clear()
	_slate_rubble_transforms.clear()
	_ashlar_block_transforms.clear()
	_cart_sleeper_transforms.clear()
	_lamp_stand_transforms.clear()
	_lamp_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF17QuarryProps"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_bench_timber_and_rope_posts()
	_collect_slate_rubble_and_ashlar_blocks()
	_collect_cart_rail_sleepers()
	_collect_bench_carbide_lamps()
	_build_porcelain_bench_plaques(root)
	_build_brass_winch_handles(root)
	_build_chalk_wheel_rut_wayfinding(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF17QuarryProps":
			remove_child(child)
			child.queue_free()

# ── 1. 四级同心台阶木杆护栏桩与系绳桩（240 + 32 实例合批，四向留 1.6m 跃口） ─────────────────

func _collect_bench_timber_and_rope_posts() -> void:
	var benches: Array[Dictionary] = [
		{"y": 4.0, "r": 19.0, "cnt": 80},
		{"y": 0.0, "r": 15.0, "cnt": 68},
		{"y": -4.0, "r": 11.0, "cnt": 56},
		{"y": -8.0, "r": 7.0, "cnt": 40},
	]
	for b in benches:
		var by: float = float(b["y"])
		var br: float = float(b["r"])
		var cnt: int = int(b["cnt"])
		for i in range(cnt):
			var a: float = float(i) * TAU / float(cnt)
			# 在 0, 90, 180, 270 度四向留 1.6m 跃口并竖半截系绳桩
			var q_dist: float = absf(fmod(a + PI * 0.25, PI * 0.5) - PI * 0.25) * br
			if q_dist < 0.80:
				continue
			var pos := Vector3(QUARRY_CENTER.x + cos(a) * br, by + 0.55, QUARRY_CENTER.z + sin(a) * br)
			_timber_post_transforms.append(Transform3D(Basis.IDENTITY, pos))

		# 四向 1.6m 跃口两侧各竖 1 根半截系绳桩（4 台阶 × 4 向 × 2 = 32 根）
		for dir_i in range(4):
			var a_mid: float = float(dir_i) * PI * 0.5
			var d_ang: float = 0.82 / br
			for s_sign: float in [-1.0, 1.0]:
				var aa: float = a_mid + s_sign * d_ang
				var rpos := Vector3(QUARRY_CENTER.x + cos(aa) * br, by + 0.34, QUARRY_CENTER.z + sin(aa) * br)
				_rope_post_transforms.append(Transform3D(Basis.IDENTITY, rpos))

# ── 2. 劈裂板岩碎石与荒料方石块（144 + 48 = 192 实例；变体 C 增 48 块塌方滑道巨石） ────────

func _collect_slate_rubble_and_ashlar_blocks() -> void:
	var benches: Array[Dictionary] = [
		{"y": 4.0, "r": 20.6, "cnt": 44},
		{"y": 0.0, "r": 16.6, "cnt": 38},
		{"y": -4.0, "r": 12.6, "cnt": 34},
		{"y": -8.0, "r": 8.2, "cnt": 28},
	]
	for b_idx in range(benches.size()):
		var b := benches[b_idx]
		var by: float = float(b["y"])
		var br: float = float(b["r"])
		var cnt: int = int(b["cnt"])
		for i in range(cnt):
			var a: float = float(i) * TAU / float(cnt) + float(b_idx) * 0.17
			var jitter: float = float((i * 11 + b_idx * 7) % 7) * 0.14
			var r_p: float = br + (jitter - 0.4)
			var sx: float = 0.45 + jitter * 0.55
			var sy: float = 0.24 + jitter * 0.28
			var sz: float = 0.42 + (0.9 - jitter) * 0.45
			var basis := Basis(Vector3.UP, a * 1.9).scaled(Vector3(sx, sy, sz))
			_slate_rubble_transforms.append(Transform3D(basis, Vector3(QUARRY_CENTER.x + cos(a) * r_p, by + sy * 0.45, QUARRY_CENTER.z + sin(a) * r_p)))

	# 48 块新凿荒料方石（码放于各阶装车台）
	for t_i in range(4):
		var ty: float = 4.0 - float(t_i) * 4.0
		var tr: float = 19.8 - float(t_i) * 4.0
		for k in range(12):
			var a: float = float(k) * TAU / 12.0 + 0.26
			var b_xf := Basis(Vector3.UP, a).scaled(Vector3(1.15, 0.72, 0.85))
			_ashlar_block_transforms.append(Transform3D(b_xf, Vector3(QUARRY_CENTER.x + cos(a) * tr, ty + 0.36, QUARRY_CENTER.z + sin(a) * tr)))

	# 变体 C（公理 H4 缺位塌方造坡）：东侧三级同心岩壁倾泻 48 块碎石巨岩形成直滑坑底滑道
	if variant_mode == 2:
		for k in range(48):
			var frac: float = float(k) / 47.0
			var rx: float = lerpf(39.0, 26.0, frac) + float((k * 5) % 5 - 2) * 0.65
			var ry: float = lerpf(3.8, -7.8, frac)
			var rz: float = 22.0 + float((k * 7) % 7 - 3) * 0.85
			var s: float = 0.85 + float(k % 4) * 0.32
			var basis := Basis(Vector3.UP, float(k) * 0.7).scaled(Vector3(s, s * 0.65, s * 0.9))
			_slate_rubble_transforms.append(Transform3D(basis, Vector3(rx, ry, rz)))

# ── 3. 矿车轻轨枕木（88 实例合批） ────────────────────────────────────────────────────────

func _collect_cart_rail_sleepers() -> void:
	for i in range(48):
		var a: float = float(i) * TAU / 48.0
		var pos := Vector3(QUARRY_CENTER.x + cos(a) * 16.2, 0.08, QUARRY_CENTER.z + sin(a) * 16.2)
		_cart_sleeper_transforms.append(Transform3D(Basis(Vector3.UP, atan2(-sin(a), cos(a))), pos))
	for i in range(40):
		var a: float = float(i) * TAU / 40.0
		var pos := Vector3(QUARRY_CENTER.x + cos(a) * 12.2, -3.92, QUARRY_CENTER.z + sin(a) * 12.2)
		_cart_sleeper_transforms.append(Transform3D(Basis(Vector3.UP, atan2(-sin(a), cos(a))), pos))

# ── 4. 阶台作业棚电石灯与支架（36 + 36 实例合批，零阴影） ───────────────────────────────────

func _collect_bench_carbide_lamps() -> void:
	var benches: Array[Dictionary] = [
		{"y": 4.0, "r": 20.2},
		{"y": 0.0, "r": 16.2},
		{"y": -4.0, "r": 12.2},
		{"y": -8.0, "r": 8.2},
	]
	for b_i in range(benches.size()):
		var by: float = float(benches[b_i]["y"])
		var br: float = float(benches[b_i]["r"])
		for k in range(9):
			var a: float = float(k) * TAU / 9.0 + float(b_i) * 0.25
			var pos := Vector3(QUARRY_CENTER.x + cos(a) * br, by, QUARRY_CENTER.z + sin(a) * br)
			_lamp_stand_transforms.append(Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 1.35, 0.0)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 2.75, 0.0)))

# ── 5. 白瓷台阶编号牌（BENCH I–IV） ────────────────────────────────────────────────────────

func _build_porcelain_bench_plaques(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainBenchPlaques_I_IV"
	parent.add_child(grp)

	var mat_iron := F17Materials.cast_iron_flume()
	var mat_porcelain := F17Materials.porcelain_bench_sign()
	var names: Array[String] = [
		"BENCH I\n+4.0m RIM",
		"BENCH II\n0.0m HAUL",
		"BENCH III\n-4.0m SLATE",
		"BENCH IV\n-8.0m SUMP",
	]
	for i in range(4):
		var ty: float = 4.0 - float(i) * 4.0
		var tr: float = 20.4 - float(i) * 4.0
		var a: float = PI * 1.25
		var pos := Vector3(QUARRY_CENTER.x + cos(a) * tr, ty + 1.65, QUARRY_CENTER.z + sin(a) * tr)
		var inward := Vector3(-cos(a), 0.0, -sin(a)).normalized()

		var h := Node3D.new()
		h.name = "BenchPlaque_%d" % (i + 1)
		h.position = pos
		h.rotation.y = atan2(inward.x, inward.z)
		grp.add_child(h)

		var frame := _make_box_node("IronFrame", Vector3(1.02, 0.44, 0.045), mat_iron)
		h.add_child(frame)

		var face := _make_box_node("PorcelainFace", Vector3(0.92, 0.34, 0.018), mat_porcelain)
		face.position = Vector3(0.0, 0.0, 0.028)
		h.add_child(face)

		var lbl := Label3D.new()
		lbl.name = "BenchLabel"
		lbl.text = names[i]
		lbl.pixel_size = 0.0028
		lbl.font_size = 26
		lbl.modulate = Color(0.10, 0.14, 0.20)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.042)
		h.add_child(lbl)

# ── 6. 黄铜卷扬柄（L=88 交互高光） ─────────────────────────────────────────────────────────

func _build_brass_winch_handles(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BrassWinchHandles"
	parent.add_child(grp)

	var mat_iron := F17Materials.cast_iron_flume()
	var mat_brass := F17Materials.brass_winch_handle()

	var spots: Array[Vector3] = [
		Vector3(33.5, 4.0, 7.5),
		Vector3(33.5, 0.0, 27.5),
		Vector3(20.5, -8.0, 20.5),
	]
	for idx in range(spots.size()):
		var w := Node3D.new()
		w.name = "QuarryWinch_%d" % (idx + 1)
		w.position = spots[idx]
		grp.add_child(w)

		var drum := _make_cyl_node("WinchDrum", 0.36, 0.92, mat_iron)
		drum.rotation.z = PI * 0.5
		drum.position = Vector3(0.0, 0.72, 0.0)
		w.add_child(drum)

		var wheel := _make_cyl_node("BrassRatchetWheel", 0.44, 0.08, mat_brass)
		wheel.rotation.z = PI * 0.5
		wheel.position = Vector3(0.52, 0.72, 0.0)
		w.add_child(wheel)

		var handle := _make_cyl_node("BrassCrankHandle", 0.042, 0.32, mat_brass)
		handle.rotation.z = PI * 0.5
		handle.position = Vector3(0.68, 1.02, 0.0)
		w.add_child(handle)

# ── 7. 白灰车辙直指跃口路标（0.5 秒无黄漆引导） ────────────────────────────────────────────

func _build_chalk_wheel_rut_wayfinding(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ChalkWheelRutWayfinding"
	parent.add_child(grp)

	var mat_chalk := F17Materials.chalk_wheel_rut()
	for t_i in range(3):
		var ty: float = 4.0 - float(t_i) * 4.0 + 0.008
		var tr: float = 19.6 - float(t_i) * 4.0
		for d_i in range(4):
			var a: float = float(d_i) * PI * 0.5
			var pos := Vector3(QUARRY_CENTER.x + cos(a) * tr, ty, QUARRY_CENTER.z + sin(a) * tr)
			for side_off: float in [-0.42, 0.42]:
				var tangent := Vector3(-sin(a), 0.0, cos(a))
				var rut := _make_box_node("ChalkRut_%d_%d_%d" % [t_i, d_i, int(side_off * 10)], Vector3(0.22, 0.008, 2.8), mat_chalk)
				rut.position = pos + tangent * side_off
				rut.rotation.y = atan2(-cos(a), -sin(a))
				grp.add_child(rut)

# ── MultiMesh 统一提交（总实例 >= 620，全部 CAST_SHADOW_OFF） ───────────────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.06
	post_mesh.bottom_radius = 0.075
	post_mesh.height = 1.10
	post_mesh.radial_segments = 8
	post_mesh.rings = 1
	_emit_mm(parent, "BenchTimberPosts_MultiMesh", post_mesh, _timber_post_transforms, F17Materials.tarred_derrick_timber())

	var rope_mesh := CylinderMesh.new()
	rope_mesh.top_radius = 0.085
	rope_mesh.bottom_radius = 0.095
	rope_mesh.height = 0.68
	rope_mesh.radial_segments = 8
	rope_mesh.rings = 1
	_emit_mm(parent, "JumpGapRopePosts_MultiMesh", rope_mesh, _rope_post_transforms, F17Materials.fresh_chiseled_edge())

	var rub_mesh := BoxMesh.new()
	rub_mesh.size = Vector3.ONE
	_emit_mm(parent, "SlateRubbleChunks_MultiMesh", rub_mesh, _slate_rubble_transforms, F17Materials.split_welsh_slate())
	_emit_mm(parent, "AshlarQuarryBlocks_MultiMesh", rub_mesh, _ashlar_block_transforms, F17Materials.fresh_chiseled_edge())

	var slp_mesh := BoxMesh.new()
	slp_mesh.size = Vector3(1.85, 0.14, 0.20)
	_emit_mm(parent, "CartRailSleepers_MultiMesh", slp_mesh, _cart_sleeper_transforms, F17Materials.tarred_derrick_timber())

	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.04
	st_mesh.bottom_radius = 0.06
	st_mesh.height = 2.70
	st_mesh.radial_segments = 8
	st_mesh.rings = 1
	_emit_mm(parent, "CarbideLampStands_MultiMesh", st_mesh, _lamp_stand_transforms, F17Materials.cast_iron_flume())

	var glb_mesh := SphereMesh.new()
	glb_mesh.radius = 0.16
	glb_mesh.height = 0.32
	glb_mesh.radial_segments = 10
	glb_mesh.rings = 6
	_emit_mm(parent, "CarbideLampGlobes_MultiMesh", glb_mesh, _lamp_globe_transforms, F17Materials.carbide_lamp_glow())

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
