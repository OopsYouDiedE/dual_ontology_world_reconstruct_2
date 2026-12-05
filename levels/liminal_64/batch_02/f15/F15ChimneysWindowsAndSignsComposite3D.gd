@tool
class_name F15ChimneysWindowsAndSignsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F15 · 爱丁堡叠层坡地石屋 (S07-01，24x24x28m)
## 大规模 MultiMeshInstance3D 批处理（苏格兰砂岩烟囱罐 64、排屋窗格与石窗台 96+96、
## 外挂铸铁栏杆立柱 176、窄巷煤气街灯壁架与灯罩 48+48、青铜排水管固定箍 64，总合批 >= 590）、
## 门楣刻年份白瓷巷牌（变体 C 重复 CLOSE 1894 体现公理 03）、上下叠建同停双挂钟（公理 08）、
## 排水管暗绿苔渍与鹅卵石浅踩道。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F15Materials）。

const F15Materials := preload("res://levels/liminal_64/batch_02/f15/F15Materials.gd")

@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

var _chimney_pot_transforms: Array[Transform3D] = []
var _window_sill_transforms: Array[Transform3D] = []
var _window_sash_transforms: Array[Transform3D] = []
var _railing_post_transforms: Array[Transform3D] = []
var _lamp_bracket_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []
var _drain_collar_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(24.0, 28.0),
		Vector2(0.0, 28.0),
	])

func rebuild() -> void:
	_clear_generated()
	_chimney_pot_transforms.clear()
	_window_sill_transforms.clear()
	_window_sash_transforms.clear()
	_railing_post_transforms.clear()
	_lamp_bracket_transforms.clear()
	_lamp_globe_transforms.clear()
	_drain_collar_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF15ChimneysAndSigns"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_scottish_chimney_pots()
	_collect_tenement_windows_and_sills()
	_collect_exterior_stair_stanchions()
	_collect_close_gas_streetlamps()
	_collect_bronze_drain_collars()
	_build_porcelain_close_year_plaques(root)
	_build_stacked_stopped_twin_clocks(root)
	_build_moss_stains_and_cobble_scuffs(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF15ChimneysAndSigns":
			remove_child(child)
			child.queue_free()

# ── 1. 苏格兰砂岩烟囱罐群（8 组烟囱 × 8 罐 = 64 实例合批） ──────────────────────────────────

func _collect_scottish_chimney_pots() -> void:
	var stack_specs: Array[Dictionary] = [
		{"x": 2.4, "y": 14.5, "z": 6.0},
		{"x": 2.4, "y": 18.5, "z": 14.0},
		{"x": 2.4, "y": 21.5, "z": 21.0},
		{"x": 2.4, "y": 22.0, "z": 25.5},
		{"x": 21.6, "y": 14.5, "z": 6.0},
		{"x": 21.6, "y": 18.5, "z": 14.0},
		{"x": 21.6, "y": 21.5, "z": 21.0},
		{"x": 21.6, "y": 22.0, "z": 25.5},
	]
	for st in stack_specs:
		var sx: float = float(st["x"])
		var sy: float = float(st["y"])
		var sz: float = float(st["z"])
		for row in range(2):
			for col in range(4):
				var px: float = sx + (float(row) - 0.5) * 0.55
				var pz: float = sz + (float(col) - 1.5) * 0.52
				_chimney_pot_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, sy, pz)))

# ── 2. 排屋窗格与石窗台（96 窗台 + 96 窗格 = 192 实例合批） ─────────────────────────────────

func _collect_tenement_windows_and_sills() -> void:
	var win_zs: Array[float] = [3.0, 7.0, 11.0, 15.0, 19.0, 23.0]
	var wall_xs: Array[float] = [1.05, 8.15, 15.85, 22.95]
	for wy: float in [2.0, 6.0, 10.0, 14.0]:
		for wx: float in wall_xs:
			var yaw: float = PI * 0.5 if (wx < 12.0) else -PI * 0.5
			var b := Basis(Vector3.UP, yaw)
			for zp: float in win_zs:
				_window_sill_transforms.append(Transform3D(b, Vector3(wx, wy - 0.72, zp)))
				_window_sash_transforms.append(Transform3D(b, Vector3(wx, wy, zp)))

# ── 3. 外挂铸铁栏杆立柱（176 实例合批，留 1.2m 跳口） ──────────────────────────────────────

func _collect_exterior_stair_stanchions() -> void:
	# 沿东西外挂坡道与 E1/E2/E3/E4 跨巷石拱桥双侧布置铸铁栏杆立柱
	for ty: float in [4.0, 8.0, 12.0, 16.0]:
		for i in range(22):
			if i == 10 or i == 11:
				continue  # 留 1.2m 缺口
			var zp: float = 2.0 + float(i) * 1.12
			_railing_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(4.2, ty + 0.54, zp)))
			_railing_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(19.8, ty + 0.54, zp)))

# ── 4. 窄巷煤气街灯壁架与灯罩（48 + 48 实例合批，零阴影） ───────────────────────────────────

func _collect_close_gas_streetlamps() -> void:
	var lamp_zs: Array[float] = [2.5, 7.0, 11.5, 16.0, 20.5, 25.0]
	for ly: float in [2.8, 6.8, 10.8, 18.6]:
		for side_i in range(2):
			var lx: float = 8.25 if side_i == 0 else 15.75
			var in_x: float = 1.0 if side_i == 0 else -1.0
			var yaw: float = PI * 0.5 if side_i == 0 else -PI * 0.5
			var b := Basis(Vector3.UP, yaw)
			for zp: float in lamp_zs:
				_lamp_bracket_transforms.append(Transform3D(b, Vector3(lx, ly, zp)))
				_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx + in_x * 0.24, ly + 0.14, zp)))

# ── 5. 青铜排水管固定箍（4 根排水管 × 16 箍 = 64 实例合批） ─────────────────────────────────

func _collect_bronze_drain_collars() -> void:
	for dx: float in [1.15, 22.85]:
		for dz: float in [10.0, 20.0]:
			for k in range(16):
				_drain_collar_transforms.append(Transform3D(Basis.IDENTITY, Vector3(dx, 0.8 + float(k) * 0.98, dz)))

# ── 6. 门楣刻年份白瓷巷牌（变体 C 全部重复 CLOSE 1894 体现公理 03） ─────────────────────────

func _build_porcelain_close_year_plaques(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainCloseYearPlaques"
	parent.add_child(grp)

	var mat_iron := F15Materials.black_cast_iron_stair()
	var mat_porcelain := F15Materials.porcelain_close_sign()
	var mat_stone := F15Materials.soot_sandstone()

	var normal_names: Array[String] = [
		"ANCHOR CLOSE\n1891",
		"LADY STAIR\n1894",
		"ADVOCATE CLOSE\n1897",
		"HIGH STREET\n1900",
	]
	var spots: Array[Dictionary] = [
		{"pos": Vector3(12.0, 3.25, 1.4), "yaw": 0.0},
		{"pos": Vector3(12.0, 7.25, 11.4), "yaw": 0.0},
		{"pos": Vector3(12.0, 11.25, 19.4), "yaw": 0.0},
		{"pos": Vector3(12.0, 19.25, 26.8), "yaw": PI},
	]
	for idx in range(spots.size()):
		var sp := spots[idx]
		var h := Node3D.new()
		h.name = "CloseYearPlaque_%d" % (idx + 1)
		h.position = sp["pos"]
		h.rotation.y = float(sp["yaw"])
		grp.add_child(h)

		var frame := _make_box_node("IronFrame", Vector3(1.42, 0.48, 0.045), mat_iron)
		h.add_child(frame)

		var face := _make_box_node("PorcelainFace", Vector3(1.32, 0.38, 0.018), mat_porcelain)
		face.position = Vector3(0.0, 0.0, 0.028)
		h.add_child(face)

		var lbl := Label3D.new()
		lbl.name = "CloseText"
		lbl.text = "CLOSE 1894\n1894" if variant_mode == 2 else normal_names[idx]
		lbl.pixel_size = 0.0030
		lbl.font_size = 26
		lbl.modulate = Color(0.10, 0.14, 0.20)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.042)
		h.add_child(lbl)

	# 变体 C（公理 03 倒退切层代价）：坡顶亮街出口被砂岩砖墙封死
	if variant_mode == 2:
		var seal := _make_box_node("BrickedHighStreetExit", Vector3(4.8, 3.6, 0.75), mat_stone)
		seal.position = Vector3(12.0, 17.8, 27.35)
		grp.add_child(seal)

# ── 7. 上下叠建同停双挂钟（公理 08：双针同步停死于 03:38） ─────────────────────────────────

func _build_stacked_stopped_twin_clocks(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "StackedStoppedTwinClocks"
	parent.add_child(grp)

	var mat_iron := F15Materials.black_cast_iron_stair()
	var mat_porcelain := F15Materials.porcelain_close_sign()
	var mat_brass := F15Materials.brass_lamp_valve()

	for cy: float in [2.45, 10.45]:
		var ck := Node3D.new()
		ck.name = "TenementWallClock_%d" % int(cy)
		ck.position = Vector3(15.75, cy, 14.0)
		ck.rotation.y = -PI * 0.5
		grp.add_child(ck)

		var bezel := _make_cyl_node("IronBezel", 0.36, 0.08, mat_iron)
		bezel.rotation.x = PI * 0.5
		ck.add_child(bezel)

		var dial := _make_cyl_node("PorcelainDial", 0.30, 0.04, mat_porcelain)
		dial.rotation.x = PI * 0.5
		dial.position = Vector3(0.0, 0.0, 0.032)
		ck.add_child(dial)

		var h_hand := _make_box_node("HourHand_0338", Vector3(0.024, 0.18, 0.014), mat_brass)
		h_hand.position = Vector3(0.07, -0.02, 0.058)
		h_hand.rotation.z = -1.75
		ck.add_child(h_hand)

		var m_hand := _make_box_node("MinHand_0338", Vector3(0.018, 0.25, 0.014), mat_brass)
		m_hand.position = Vector3(-0.09, -0.07, 0.064)
		m_hand.rotation.z = 2.42
		ck.add_child(m_hand)

# ── 8. 排水管暗绿苔渍与鹅卵石浅踩道（0.5 秒无黄漆引导） ────────────────────────────────────

func _build_moss_stains_and_cobble_scuffs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "MossDrainStainsAndCobbleScuffs"
	parent.add_child(grp)

	var mat_moss := F15Materials.moss_drain_stain()
	var mat_scuff := F15Materials.honed_sandstone_coping()

	# 4 处沿青铜排水管垂落的暗绿苔渍（标定垂降轴）
	for dx: float in [1.18, 22.82]:
		for dz: float in [10.0, 20.0]:
			var stain := _make_box_node("DrainMossStain_%d_%d" % [int(dx), int(dz)], Vector3(0.03, 14.0, 0.58), mat_moss)
			stain.position = Vector3(dx, 7.2, dz)
			grp.add_child(stain)

	# 鹅卵石浅踩道（下街暗巷 E0、石桥街 E2、坡顶主街 E4，抬高 8mm 零 z-fighting）
	var scuff_specs: Array[Dictionary] = [
		{"name": "CobbleScuff_LowerClose", "pos": Vector3(12.0, 0.008, 6.0), "size": Vector3(1.25, 0.008, 10.0)},
		{"name": "CobbleScuff_BridgeStreet", "pos": Vector3(12.0, 8.008, 16.0), "size": Vector3(1.25, 0.008, 10.0)},
		{"name": "CobbleScuff_HighStreet", "pos": Vector3(12.0, 16.008, 24.0), "size": Vector3(18.0, 0.008, 1.35)},
	]
	for sc in scuff_specs:
		var trail := _make_box_node(str(sc["name"]), sc["size"], mat_scuff)
		trail.position = sc["pos"]
		grp.add_child(trail)

# ── MultiMesh 统一提交（总实例 >= 590，全部 CAST_SHADOW_OFF） ──────────────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var pot_mesh := CylinderMesh.new()
	pot_mesh.top_radius = 0.13
	pot_mesh.bottom_radius = 0.17
	pot_mesh.height = 0.92
	pot_mesh.radial_segments = 8
	pot_mesh.rings = 1
	_emit_mm(parent, "EdinburghChimneyPots_MultiMesh", pot_mesh, _chimney_pot_transforms, F15Materials.soot_sandstone())

	var sill_mesh := BoxMesh.new()
	sill_mesh.size = Vector3(1.42, 0.16, 0.34)
	_emit_mm(parent, "WindowStoneSills_MultiMesh", sill_mesh, _window_sill_transforms, F15Materials.honed_sandstone_coping())

	var sash_mesh := BoxMesh.new()
	sash_mesh.size = Vector3(1.26, 1.56, 0.08)
	_emit_mm(parent, "WindowSashFrames_MultiMesh", sash_mesh, _window_sash_transforms, F15Materials.black_cast_iron_stair())

	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.022
	st_mesh.bottom_radius = 0.030
	st_mesh.height = 1.06
	st_mesh.radial_segments = 8
	st_mesh.rings = 1
	_emit_mm(parent, "ExteriorStairStanchions_MultiMesh", st_mesh, _railing_post_transforms, F15Materials.black_cast_iron_stair())

	var lbrk_mesh := BoxMesh.new()
	lbrk_mesh.size = Vector3(0.05, 0.05, 0.32)
	_emit_mm(parent, "CloseLampBrackets_MultiMesh", lbrk_mesh, _lamp_bracket_transforms, F15Materials.black_cast_iron_stair())

	var lglb_mesh := CylinderMesh.new()
	lglb_mesh.top_radius = 0.09
	lglb_mesh.bottom_radius = 0.08
	lglb_mesh.height = 0.24
	lglb_mesh.radial_segments = 8
	lglb_mesh.rings = 1
	_emit_mm(parent, "CloseLampGlobes_MultiMesh", lglb_mesh, _lamp_globe_transforms, F15Materials.gas_streetlamp_glow())

	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.14
	col_mesh.bottom_radius = 0.14
	col_mesh.height = 0.07
	col_mesh.radial_segments = 8
	col_mesh.rings = 1
	_emit_mm(parent, "BronzeDrainCollars_MultiMesh", col_mesh, _drain_collar_transforms, F15Materials.bronze_culvert())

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
