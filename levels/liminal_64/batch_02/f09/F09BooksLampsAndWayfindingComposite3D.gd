@tool
class_name F09BooksLampsAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F09 · 穹顶同心环阅览厅 (S03-02，36x36x24m)
## 大规模 MultiMeshInstance3D 批处理（三层精装藏书块 384、1900 绿罩煤气台灯座与灯罩 56+56、
## 铸铁环廊立柱与托架 192+64、黄铜气动传书管固定箍环 72，总合批 >= 800，全部台灯严格零阴影）、
## 移动式轮轨胡桃木书梯、白瓷索书号扇区牌（SECTEUR I-VIII）、黄铜传书筒收发盖与目录卡片柜。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F09Materials）。

const F09Materials := preload("res://levels/liminal_64/batch_02/f09/F09Materials.gd")

@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_CENTER := Vector3(18.0, 0.0, 18.0)
const POLY_SIDES: int = 16
const GALLERY_INNER_R: float = 12.6
const BOOKSHELF_RING_R: float = 15.55

var _book_transforms: Array[Transform3D] = []
var _lamp_base_transforms: Array[Transform3D] = []
var _lamp_shade_lit_transforms: Array[Transform3D] = []
var _lamp_shade_dark_transforms: Array[Transform3D] = []
var _stanchion_transforms: Array[Transform3D] = []
var _bracket_transforms: Array[Transform3D] = []
var _collar_transforms: Array[Transform3D] = []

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
	_book_transforms.clear()
	_lamp_base_transforms.clear()
	_lamp_shade_lit_transforms.clear()
	_lamp_shade_dark_transforms.clear()
	_stanchion_transforms.clear()
	_bracket_transforms.clear()
	_collar_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF09BooksAndLamps"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_leather_book_blocks()
	_collect_green_desk_lamps()
	_build_concentric_gallery_railings(root)
	_collect_pneumatic_tube_collars()
	_build_rolling_walnut_book_ladders(root)
	_build_porcelain_sector_plaques(root)
	_build_pneumatic_receivers_and_card_catalogs(root)
	if variant_mode == 2:
		_build_shattered_glass_debris(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF09BooksAndLamps":
			remove_child(child)
			child.queue_free()

# ── 1. 三层同心书架精装皮面藏书块（3 × 16 × 2 × 4 = 384 组 MultiMesh 合批） ─────────────

func _collect_leather_book_blocks() -> void:
	var tier_ys: Array[float] = [0.0, 4.0, 8.0]
	var row_offsets: Array[float] = [0.62, 1.32, 2.02, 2.72]
	for t_idx in range(tier_ys.size()):
		var ty: float = tier_ys[t_idx]
		for sec_i in range(POLY_SIDES):
			var a_mid: float = (float(sec_i) + 0.5) * TAU / float(POLY_SIDES)
			var tangent := Vector3(-sin(a_mid), 0.0, cos(a_mid))
			var yaw: float = atan2(-cos(a_mid), -sin(a_mid))
			for bay_sign: float in [-1.0, 1.0]:
				var bay_center := Vector3(
					HALL_CENTER.x + cos(a_mid) * BOOKSHELF_RING_R,
					ty,
					HALL_CENTER.z + sin(a_mid) * BOOKSHELF_RING_R
				) + tangent * (bay_sign * 1.15)
				for r_idx in range(row_offsets.size()):
					var seed_f: float = float((t_idx * 37 + sec_i * 13 + r_idx * 7) % 11) / 11.0
					var sx: float = 1.65 + seed_f * 0.25
					var sy: float = 0.34 + seed_f * 0.08
					var sz: float = 0.28 + (1.0 - seed_f) * 0.06
					var b := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sz))
					_book_transforms.append(Transform3D(b, bay_center + Vector3(0.0, row_offsets[r_idx], 0.0)))

# ── 2. 放射状阅览桌 1900 绿罩煤气台灯（56 盏 MultiMesh 合批，零阴影，变体 C 部分暗灭） ────

func _collect_green_desk_lamps() -> void:
	var desk_radii: Array[float] = [6.8, 9.0, 11.2]
	var lamp_idx := 0
	for sec_i in range(POLY_SIDES):
		var a: float = float(sec_i) * TAU / float(POLY_SIDES)
		var yaw: float = atan2(-cos(a), -sin(a))
		for r_val: float in desk_radii:
			var pos := Vector3(HALL_CENTER.x + cos(a) * r_val, 0.78, HALL_CENTER.z + sin(a) * r_val)
			_push_desk_lamp(pos, yaw, lamp_idx)
			lamp_idx += 1

	# 中央馆员总台外圈 8 盏绿罩台灯（共 48 + 8 = 56 盏）
	for k in range(8):
		var a: float = float(k) * TAU / 8.0 + PI / 8.0
		var pos := Vector3(HALL_CENTER.x + cos(a) * 3.85, 1.05, HALL_CENTER.z + sin(a) * 3.85)
		_push_desk_lamp(pos, atan2(-cos(a), -sin(a)), lamp_idx)
		lamp_idx += 1

func _push_desk_lamp(pos: Vector3, yaw: float, idx: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	_lamp_base_transforms.append(Transform3D(b, pos + Vector3(0.0, 0.20, 0.0)))
	var shade_xf := Transform3D(b, pos + Vector3(0.0, 0.42, 0.0))
	# 变体 C（回音廊共振碎灯）：奇数编号台灯暗灭，仅留偶数灯微亮
	if variant_mode == 2 and (idx % 2 == 1):
		_lamp_shade_dark_transforms.append(shade_xf)
	else:
		_lamp_shade_lit_transforms.append(shade_xf)

# ── 3. 铸铁环廊栏杆立柱与托架（192 立柱 + 64 托架合批 + 1.2m 活动插销破口） ──────────────

func _build_concentric_gallery_railings(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ConcentricGalleryRailings"
	parent.add_child(grp)

	var mat_iron := F09Materials.black_cast_iron()
	var mat_marble := F09Materials.pale_marble_coping()

	for ty: float in [4.0, 8.0]:
		for i in range(POLY_SIDES):
			var a0: float = float(i) * TAU / float(POLY_SIDES)
			var a1: float = float(i + 1) * TAU / float(POLY_SIDES)
			var p0 := Vector3(HALL_CENTER.x + cos(a0) * GALLERY_INNER_R, ty, HALL_CENTER.z + sin(a0) * GALLERY_INNER_R)
			var p1 := Vector3(HALL_CENTER.x + cos(a1) * GALLERY_INNER_R, ty, HALL_CENTER.z + sin(a1) * GALLERY_INNER_R)
			var delta := p1 - p0
			var full_len := delta.length()
			var dir := delta / full_len
			var yaw := atan2(dir.x, dir.z)
			var pa := p0 + dir * 0.04
			var pb := p1 - dir * 0.04
			var seg_len := (pb - pa).length()

			# 浅灰大理石压顶（两端内缩 0.04m 零 z-fighting）
			var cop := _make_box_node("GalleryCoping_%d_%02d" % [int(ty), i], Vector3(0.28, 0.085, seg_len), mat_marble)
			cop.position = (pa + pb) * 0.5 + Vector3(0.0, 0.046, 0.0)
			cop.rotation.y = yaw
			grp.add_child(cop)

			# 每条边下方布置 2 个铸铁悬挑托架（2 层 × 16 边 × 2 = 64 个托架合批）
			for bt: float in [0.25, 0.75]:
				var bp := p0.lerp(p1, bt)
				var inward := Vector3(HALL_CENTER.x - bp.x, 0.0, HALL_CENTER.z - bp.z).normalized()
				_bracket_transforms.append(Transform3D(Basis(Vector3.UP, atan2(inward.x, inward.z)), bp + Vector3(0.0, -0.35, 0.0)))

			# 四向主轴留 1.2m 活动插销破口
			var is_gap: bool = (i % 4 == 0)
			if is_gap:
				var g0 := p0 + dir * (full_len * 0.5 - 0.60)
				var g1 := p0 + dir * (full_len * 0.5 + 0.60)
				_emit_rail_bars(grp, "GalRail_%d_%02d_A" % [int(ty), i], pa, g0, mat_iron)
				_emit_rail_bars(grp, "GalRail_%d_%02d_B" % [int(ty), i], g1, pb, mat_iron)
			else:
				_emit_rail_bars(grp, "GalRail_%d_%02d" % [int(ty), i], pa, pb, mat_iron)

func _emit_rail_bars(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_iron: Material) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.25:
		return
	var dir := delta / length
	var yaw := atan2(dir.x, dir.z)
	var mid := (a + b) * 0.5

	var count := maxi(2, int(ceil(length / 0.85)) + 1)
	for k in range(count):
		var t := float(k) / float(count - 1)
		_stanchion_transforms.append(Transform3D(Basis(Vector3.UP, yaw), a.lerp(b, t) + Vector3(0.0, 0.54, 0.0)))

	var top_r := _make_box_node(seg_name + "_Top", Vector3(0.056, 0.044, length), mat_iron)
	top_r.position = mid + Vector3(0.0, 1.06, 0.0)
	top_r.rotation.y = yaw
	parent.add_child(top_r)

	var mid_r := _make_box_node(seg_name + "_Mid", Vector3(0.036, 0.034, length), mat_iron)
	mid_r.position = mid + Vector3(0.0, 0.56, 0.0)
	mid_r.rotation.y = yaw
	parent.add_child(mid_r)

# ── 4. 黄铜气动传书管固定箍环（72 实例合批） ────────────────────────────────────────────

func _collect_pneumatic_tube_collars() -> void:
	# 中央馆员总台 4 根垂直黄铜气动传书管（y=-2..14m 每 1.0m 一箍 = 4 × 16 = 64 箍）+ 8 处环廊分管箍 = 72 箍
	for k in range(4):
		var a: float = float(k) * PI * 0.5 + PI * 0.25
		var tx: float = HALL_CENTER.x + cos(a) * 4.25
		var tz: float = HALL_CENTER.z + sin(a) * 4.25
		for step_y in range(16):
			_collar_transforms.append(Transform3D(Basis.IDENTITY, Vector3(tx, -1.5 + float(step_y) * 1.0, tz)))
		for rad_step: float in [7.5, 11.5]:
			_collar_transforms.append(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(HALL_CENTER.x + cos(a) * rad_step, 3.65, HALL_CENTER.z + sin(a) * rad_step)))

# ── 5. 移动式轮轨胡桃木书梯（手磨高光扶手路标） ──────────────────────────────────────────

func _build_rolling_walnut_book_ladders(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "RollingWalnutBookLadders"
	parent.add_child(grp)

	var mat_walnut := F09Materials.walnut_bookshelf()
	var mat_brass := F09Materials.brass_pneumatic()
	var mat_highlight := F09Materials.pale_marble_coping()

	for i in range(4):
		var a: float = float(i) * PI * 0.5 + 0.22
		var ty: float = 0.0 if (i % 2 == 0) else 4.0
		var pos := Vector3(HALL_CENTER.x + cos(a) * (BOOKSHELF_RING_R - 0.65), ty, HALL_CENTER.z + sin(a) * (BOOKSHELF_RING_R - 0.65))
		var inward := Vector3(-cos(a), 0.0, -sin(a)).normalized()

		var ladder := Node3D.new()
		ladder.name = "RollingBookLadder_%d" % (i + 1)
		ladder.position = pos
		ladder.rotation.y = atan2(inward.x, inward.z)
		grp.add_child(ladder)

		for sx: float in [-0.26, 0.26]:
			var stile := _make_box_node("WalnutStile_%d" % int(sx * 10), Vector3(0.055, 3.55, 0.08), mat_walnut)
			stile.position = Vector3(sx, 1.75, 0.0)
			stile.rotation.x = -0.18
			ladder.add_child(stile)

			# 手磨高光扶手条（0.5 秒无黄漆攀爬路标）
			var wear := _make_box_node("HandWornHighlight_%d" % int(sx * 10), Vector3(0.032, 1.65, 0.02), mat_highlight)
			wear.position = Vector3(sx, 1.45, 0.05)
			wear.rotation.x = -0.18
			ladder.add_child(wear)

			var hook := _make_cyl_node("BrassRailRoller_%d" % int(sx * 10), 0.055, 0.04, mat_brass)
			hook.rotation.z = PI * 0.5
			hook.position = Vector3(sx, 3.46, -0.32)
			ladder.add_child(hook)

		for r_i in range(9):
			var ry: float = 0.35 + float(r_i) * 0.34
			var rz: float = (ry - 1.75) * -0.18
			var rung := _make_box_node("LadderRung_%d" % r_i, Vector3(0.50, 0.04, 0.10), mat_walnut)
			rung.position = Vector3(0.0, ry, rz)
			ladder.add_child(rung)

# ── 6. 白瓷索书号扇区牌（SECTEUR I–VIII） ────────────────────────────────────────────────

func _build_porcelain_sector_plaques(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainSectorPlaques_I_VIII"
	parent.add_child(grp)

	var mat_iron := F09Materials.black_cast_iron()
	var mat_porcelain := F09Materials.porcelain_label()
	var numerals: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

	for i in range(8):
		var a: float = float(i) * TAU / 8.0 + PI / 8.0
		var pos := Vector3(HALL_CENTER.x + cos(a) * (GALLERY_INNER_R - 0.12), 4.48, HALL_CENTER.z + sin(a) * (GALLERY_INNER_R - 0.12))
		var inward := Vector3(-cos(a), 0.0, -sin(a)).normalized()

		var h := Node3D.new()
		h.name = "SectorPlaque_" + numerals[i]
		h.position = pos
		h.rotation.y = atan2(inward.x, inward.z)
		grp.add_child(h)

		var frame := _make_box_node("IronFrame", Vector3(1.18, 0.38, 0.036), mat_iron)
		h.add_child(frame)

		var face := _make_box_node("PorcelainFace", Vector3(1.10, 0.30, 0.018), mat_porcelain)
		face.position = Vector3(0.0, 0.0, 0.022)
		h.add_child(face)

		var lbl := Label3D.new()
		lbl.name = "SectorLabel"
		lbl.text = "SECTEUR " + numerals[i]
		lbl.pixel_size = 0.0030
		lbl.font_size = 28
		lbl.modulate = Color(0.09, 0.15, 0.24)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.036)
		h.add_child(lbl)

# ── 7. 黄铜传书筒收发盖与胡桃木目录卡片柜 ────────────────────────────────────────────────

func _build_pneumatic_receivers_and_card_catalogs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PneumaticReceiversAndCatalogs"
	parent.add_child(grp)

	var mat_brass := F09Materials.brass_pneumatic()
	var mat_iron := F09Materials.black_cast_iron()
	var mat_walnut := F09Materials.walnut_bookshelf()
	var mat_leather := F09Materials.emerald_desk_leather()

	# 4 组中央馆员总台黄铜气动传书筒收发站
	for k in range(4):
		var a: float = float(k) * PI * 0.5 + PI * 0.25
		var pos := Vector3(HALL_CENTER.x + cos(a) * 4.25, 0.0, HALL_CENTER.z + sin(a) * 4.25)
		var st := Node3D.new()
		st.name = "PneumaticReceiver_%d" % (k + 1)
		st.position = pos
		grp.add_child(st)

		var tube := _make_cyl_node("BrassDispatchTube", 0.14, 15.5, mat_brass)
		tube.position = Vector3(0.0, 7.75, 0.0)
		st.add_child(tube)

		var cap := _make_cyl_node("HingedBrassCap", 0.18, 0.08, mat_brass)
		cap.position = Vector3(0.0, 1.18, 0.0)
		cap.rotation.z = 0.35 if variant_mode == 1 else 0.0
		st.add_child(cap)

		var bin := _make_box_node("IronCatchBasket", Vector3(0.48, 0.42, 0.48), mat_iron)
		bin.position = Vector3(0.0, 0.90, 0.0)
		st.add_child(bin)

	# 8 座放射状胡桃木目录卡片柜（r=5.2m，环绕中央馆员台）
	for c_i in range(8):
		var a: float = float(c_i) * TAU / 8.0
		var pos := Vector3(HALL_CENTER.x + cos(a) * 5.2, 0.0, HALL_CENTER.z + sin(a) * 5.2)
		var cab := Node3D.new()
		cab.name = "CardCatalogCabinet_%02d" % (c_i + 1)
		cab.position = pos
		cab.rotation.y = atan2(-cos(a), -sin(a))
		grp.add_child(cab)

		var body := _make_box_node("WalnutCabinet", Vector3(1.15, 1.28, 0.56), mat_walnut)
		body.position = Vector3(0.0, 0.64, 0.0)
		cab.add_child(body)

		var blotter := _make_box_node("EmeraldBlotter", Vector3(1.08, 0.02, 0.50), mat_leather)
		blotter.position = Vector3(0.0, 1.29, 0.0)
		cab.add_child(blotter)

		var pull_strip := _make_box_node("BrassDrawerPulls", Vector3(0.95, 0.72, 0.03), mat_brass)
		pull_strip.position = Vector3(0.0, 0.72, 0.29)
		cab.add_child(pull_strip)

# ── 8. 变体 C（C_WhisperingResonanceShatter）专属：共振震碎的采光玻璃与灯罩碎片 ───────────

func _build_shattered_glass_debris(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ResonanceShatteredGlass"
	parent.add_child(grp)

	var mat_glass := F09Materials.oculus_glass()
	for i in range(16):
		var a: float = float(i) * TAU / 16.0 + 0.15
		var r_val: float = 7.5 + float(i % 4) * 1.4
		var shard := _make_box_node("GlassShard_%02d" % i, Vector3(0.55, 0.02, 0.38), mat_glass)
		shard.position = Vector3(HALL_CENTER.x + cos(a) * r_val, 0.015, HALL_CENTER.z + sin(a) * r_val)
		shard.rotation.y = a * 1.7
		grp.add_child(shard)

# ── MultiMesh 统一提交（总实例 >= 800，全部零阴影） ────────────────────────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var book_mesh := BoxMesh.new()
	book_mesh.size = Vector3.ONE
	_emit_mm(parent, "LeatherBookBlocks_MultiMesh", book_mesh, _book_transforms, F09Materials.book_spine_batch())

	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.04
	base_mesh.bottom_radius = 0.095
	base_mesh.height = 0.36
	base_mesh.radial_segments = 8
	base_mesh.rings = 1
	_emit_mm(parent, "DeskLampBases_MultiMesh", base_mesh, _lamp_base_transforms, F09Materials.brass_pneumatic())

	var shade_mesh := BoxMesh.new()
	shade_mesh.size = Vector3(0.28, 0.13, 0.16)
	_emit_mm(parent, "GreenLampShades_Lit_MultiMesh", shade_mesh, _lamp_shade_lit_transforms, F09Materials.green_lamp_glow())
	_emit_mm(parent, "GreenLampShades_Dark_MultiMesh", shade_mesh, _lamp_shade_dark_transforms, F09Materials.emerald_desk_leather())

	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.022
	st_mesh.bottom_radius = 0.030
	st_mesh.height = 1.06
	st_mesh.radial_segments = 8
	st_mesh.rings = 1
	_emit_mm(parent, "GalleryStanchions_MultiMesh", st_mesh, _stanchion_transforms, F09Materials.black_cast_iron())

	var brk_mesh := BoxMesh.new()
	brk_mesh.size = Vector3(0.12, 0.56, 0.42)
	_emit_mm(parent, "GalleryBrackets_MultiMesh", brk_mesh, _bracket_transforms, F09Materials.black_cast_iron())

	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.17
	col_mesh.bottom_radius = 0.17
	col_mesh.height = 0.07
	col_mesh.radial_segments = 10
	col_mesh.rings = 1
	_emit_mm(parent, "PneumaticTubeCollars_MultiMesh", col_mesh, _collar_transforms, F09Materials.brass_pneumatic())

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
