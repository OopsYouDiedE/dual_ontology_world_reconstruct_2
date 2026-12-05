@tool
class_name F07TrimAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽 (S01-01，巴黎奥赛，32x24x48m)
## 天桥与站台铸铁护栏 MultiMesh 合批（尽头 1.6m 检修破口）、35mm/50mm 45° 倒角浅白花岗岩站台缘石（零 z-fighting）、
## 8 盏悬吊 1900 煤气球灯与壁架、站台行李拖磨亮带、白瓷站牌（QUAI I / QUAI II）与轨壁水渍路标；
## 变体 C 在 B1 处展开检修扶梯与光电信号旗。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F07Materials）。

const F07Materials := preload("res://levels/liminal_64/batch_01/f07/F07Materials.gd")

@export_enum("A_Canonical", "B_FloodedTroughBarge", "C_OpticLockMaintenance") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

const MAINTENANCE_GAP_WIDTH: float = 1.60
const CURB_END_INSET: float = 0.04

var _stanchion_transforms: Array[Transform3D] = []
var _clamp_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(32.0, 0.0),
		Vector2(32.0, 48.0),
		Vector2(0.0, 48.0),
	])

func rebuild() -> void:
	_clear_generated()
	_stanchion_transforms.clear()
	_clamp_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF07Trim"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_platform_and_footbridge_railings(root)
	_build_beveled_granite_platform_curbs(root)
	_build_eight_suspended_gas_globe_lamps(root)
	_build_porcelain_quai_signs(root)
	_build_luggage_wear_and_trough_water_stains(root)
	if variant_mode == 2:
		_build_b1_maintenance_ladder_and_optic_flag(root)

	_finalize_stanchion_multimesh(root)
	_finalize_clamp_multimesh(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF07Trim":
			remove_child(child)
			child.queue_free()

# ── 1. MultiMesh 天桥与站台铸铁护栏（>= 180 立柱 + 尽头 1.6m 检修破口） ─────────────────────

func _build_platform_and_footbridge_railings(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PlatformAndBridgeRailings"
	parent.add_child(grp)

	var mat_iron := F07Materials.smoked_arch_iron()
	var mat_brass := F07Materials.brass_lever_clock()

	# E1 (+4m) 跨轨铸铁人行天桥南北双侧护栏（x=1..31，z=20.0 / 26.0，中央 B1 处留 1.6m 检修破口）
	_add_railing_with_gap(grp, "Footbridge_E1_N", Vector3(1.0, 4.0, 20.0), Vector3(31.0, 4.0, 20.0), 15.0, MAINTENANCE_GAP_WIDTH, mat_iron, mat_brass)
	_add_railing_with_gap(grp, "Footbridge_E1_S", Vector3(1.0, 4.0, 26.0), Vector3(31.0, 4.0, 26.0), 15.0, MAINTENANCE_GAP_WIDTH, mat_iron, mat_brass)

	# E0 (0m) 北端大厅眺台护栏（z=6.0, x=7..25，中央留 1.6m 破口）
	_add_railing_with_gap(grp, "Concourse_E0_N", Vector3(7.0, 0.0, 6.0), Vector3(25.0, 0.0, 6.0), 9.0, MAINTENANCE_GAP_WIDTH, mat_iron, mat_brass)

	# E0 (0m) 东西站台南尽头栏杆（z=47.0，各自留出 1.6m 尽头检修破口）
	_add_railing_with_gap(grp, "PlatformEnd_W", Vector3(0.8, 0.0, 47.0), Vector3(6.8, 0.0, 47.0), 3.0, MAINTENANCE_GAP_WIDTH, mat_iron, mat_brass)
	_add_railing_with_gap(grp, "PlatformEnd_E", Vector3(25.2, 0.0, 47.0), Vector3(31.2, 0.0, 47.0), 3.0, MAINTENANCE_GAP_WIDTH, mat_iron, mat_brass)

	# E2 (+8m) 起拱线纵向检修马道双侧护栏（x=3.5 & x=28.5, z=4..44，长 40m，提供充足合批立柱）
	_add_railing_span(grp, "Catwalk_E2_W", Vector3(3.5, 8.0, 4.0), Vector3(3.5, 8.0, 44.0), mat_iron)
	_add_railing_span(grp, "Catwalk_E2_E", Vector3(28.5, 8.0, 4.0), Vector3(28.5, 8.0, 44.0), mat_iron)

	# E0 站台外墙侧安全护栏段（中段 z=8..19 与 z=27..45）
	_add_railing_span(grp, "Island_E0_W", Vector3(14.1, 0.0, 12.0), Vector3(14.1, 0.0, 20.0), mat_iron)
	_add_railing_span(grp, "Island_E0_E", Vector3(17.9, 0.0, 12.0), Vector3(17.9, 0.0, 20.0), mat_iron)

func _add_railing_with_gap(parent: Node3D, tag: String, a: Vector3, b: Vector3, gap_center: float, gap_w: float, mat_iron: Material, mat_brass: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	if full_len < gap_w + 0.6:
		return
	var dir := delta / full_len
	var g0_d := clampf(gap_center - gap_w * 0.5, 0.4, full_len - gap_w - 0.4)
	var g1_d := g0_d + gap_w
	var g0 := a + dir * g0_d
	var g1 := a + dir * g1_d

	_add_railing_span(parent, tag + "_A", a, g0, mat_iron)
	_add_railing_span(parent, tag + "_B", g1, b, mat_iron)

	# 1.6m 检修破口两侧加粗铸铁端柱 + 黄铜球冠
	for side_i: int in [0, 1]:
		var gp := g0 if side_i == 0 else g1
		var post := _make_cyl_node("%s_GapNewel_%d" % [tag, side_i], 0.056, 1.14, mat_iron)
		post.position = gp + Vector3(0.0, 0.57, 0.0)
		parent.add_child(post)

		var ball := _make_sphere_node("%s_BrassFinial_%d" % [tag, side_i], 0.068, mat_brass)
		ball.position = gp + Vector3(0.0, 1.18, 0.0)
		parent.add_child(ball)

func _add_railing_span(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_iron: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	if full_len < 0.25:
		return
	var dir := delta / full_len
	var p0 := a + dir * 0.03
	var p1 := b - dir * 0.03
	var length := (p1 - p0).length()
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(dir.x, dir.z)

	# 收集立柱到 MultiMesh（间距 ~0.95m，全站合计约 210+ 根立柱 >= 180）
	var count := maxi(2, int(ceil(length / 0.95)) + 1)
	for i in range(count):
		var t := float(i) / float(count - 1)
		var pt := p0.lerp(p1, t)
		_stanchion_transforms.append(Transform3D(Basis.IDENTITY, pt + Vector3(0.0, 0.54, 0.0)))

	var top_bar := _make_box_node(seg_name + "_Top", Vector3(0.06, 0.048, length), mat_iron)
	top_bar.position = mid + Vector3(0.0, 1.06, 0.0)
	top_bar.rotation.y = yaw
	parent.add_child(top_bar)

	var mid_bar := _make_box_node(seg_name + "_Mid", Vector3(0.038, 0.036, length), mat_iron)
	mid_bar.position = mid + Vector3(0.0, 0.56, 0.0)
	mid_bar.rotation.y = yaw
	parent.add_child(mid_bar)

	var kick := _make_box_node(seg_name + "_Kick", Vector3(0.03, 0.14, length), mat_iron)
	kick.position = mid + Vector3(0.0, 0.075, 0.0)
	kick.rotation.y = yaw
	parent.add_child(kick)

func _finalize_stanchion_multimesh(parent: Node3D) -> void:
	if _stanchion_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _stanchion_transforms.size()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.034
	cyl.height = 1.06
	cyl.radial_segments = 8
	cyl.rings = 1
	mm.mesh = cyl
	for i in range(_stanchion_transforms.size()):
		mm.set_instance_transform(i, _stanchion_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PlatformAndBridgeStanchions_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F07Materials.smoked_arch_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 2. 35mm / 50mm 45° 倒角浅白花岗岩站台缘石（每 4m 分段内缩 0.04m 零 z-fighting） ────────

func _build_beveled_granite_platform_curbs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BeveledGranitePlatformCurbs"
	parent.add_child(grp)

	var mat_curb := F07Materials.pale_granite_curb()

	# 主轨缘 50mm 大倒角浅白花岗岩缘石（西站台 x=7.0，东站台 x=25.0，z=6..46，每 4m 分段）
	_add_segmented_curb(grp, "Curb_QuaiI_Main", Vector3(7.0, 0.004, 6.0), Vector3(7.0, 0.004, 46.0), 10, 0.42, 0.12, 0.050, mat_curb)
	_add_segmented_curb(grp, "Curb_QuaiII_Main", Vector3(25.0, 0.004, 6.0), Vector3(25.0, 0.004, 46.0), 10, 0.42, 0.12, 0.050, mat_curb)

	# 中央岛台 50mm 倒角缘石（x=14.0 & 18.0, z=12..44）
	_add_segmented_curb(grp, "Curb_Island_W", Vector3(14.0, 0.004, 12.0), Vector3(14.0, 0.004, 44.0), 8, 0.36, 0.11, 0.050, mat_curb)
	_add_segmented_curb(grp, "Curb_Island_E", Vector3(18.0, 0.004, 12.0), Vector3(18.0, 0.004, 44.0), 8, 0.36, 0.11, 0.050, mat_curb)

	# 北端大厅与 E1 天桥 35mm 倒角缘石
	_add_segmented_curb(grp, "Curb_Concourse_N", Vector3(7.0, 0.004, 6.0), Vector3(25.0, 0.004, 6.0), 4, 0.34, 0.10, 0.035, mat_curb)
	_add_segmented_curb(grp, "Curb_Footbridge_N", Vector3(1.0, 4.004, 20.0), Vector3(31.0, 4.004, 20.0), 6, 0.30, 0.095, 0.035, mat_curb)
	_add_segmented_curb(grp, "Curb_Footbridge_S", Vector3(1.0, 4.004, 26.0), Vector3(31.0, 4.004, 26.0), 6, 0.30, 0.095, 0.035, mat_curb)

func _add_segmented_curb(parent: Node3D, tag: String, a: Vector3, b: Vector3, segs: int, width: float, height: float, bevel: float, mat_curb: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	var dir := delta / full_len
	var yaw := atan2(dir.x, dir.z)
	var step := full_len / float(segs)

	for i in range(segs):
		var s0 := a + dir * (float(i) * step + CURB_END_INSET)
		var s1 := a + dir * (float(i + 1) * step - CURB_END_INSET)
		var seg_len := (s1 - s0).length()
		var mi := MeshInstance3D.new()
		mi.name = "%s_%02d" % [tag, i]
		mi.mesh = _build_beveled_coping_mesh(seg_len, width, height, bevel)
		mi.material_override = mat_curb
		mi.position = (s0 + s1) * 0.5
		mi.rotation.y = yaw
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

		# 分段伸缩缝铸铁卡箍（覆盖 0.08m 缝，彻底零 z-fighting）
		if i > 0:
			var jp := a + dir * (float(i) * step)
			var cb := Basis(Vector3.UP, yaw).scaled(Vector3(width + 0.02, height + 0.012, 0.10))
			_clamp_transforms.append(Transform3D(cb, jp + Vector3(0.0, (height + 0.012) * 0.5, 0.0)))

func _finalize_clamp_multimesh(parent: Node3D) -> void:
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
	mmi.name = "CurbExpansionClamps_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F07Materials.smoked_arch_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 3. 8 盏悬吊 1900 煤气球灯灯具与铁艺壁架（东西站台各 4 盏，零阴影） ───────────────────

func _build_eight_suspended_gas_globe_lamps(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SuspendedGasGlobes_8x"
	parent.add_child(grp)

	var mat_iron := F07Materials.smoked_arch_iron()
	var mat_brass := F07Materials.brass_lever_clock()
	var mat_globe := F07Materials.globe_lamp_lens()

	var z_positions: Array[float] = [10.0, 20.0, 30.0, 40.0]
	var lamp_idx := 0
	for side_x: float in [4.2, 27.8]:
		var wall_dir_x: float = -1.0 if side_x < 16.0 else 1.0
		for zp: float in z_positions:
			lamp_idx += 1
			var fx := Node3D.new()
			fx.name = "GasGlobeLamp_%02d" % lamp_idx
			fx.position = Vector3(side_x, 4.6, zp)
			grp.add_child(fx)

			# 贴拱墙铁艺壁架横臂与斜撑
			var arm := _make_box_node("WallBracketArm", Vector3(3.2, 0.08, 0.08), mat_iron)
			arm.position = Vector3(wall_dir_x * 1.6, 0.65, 0.0)
			fx.add_child(arm)

			var brace := _make_box_node("WallBracketBrace", Vector3(2.4, 0.06, 0.06), mat_iron)
			brace.position = Vector3(wall_dir_x * 2.1, 0.15, 0.0)
			brace.rotation.z = wall_dir_x * 0.58
			fx.add_child(brace)

			# 悬吊垂杆与黄铜灯箍
			var rod := _make_cyl_node("DropRod", 0.028, 0.68, mat_iron)
			rod.position = Vector3(0.0, 0.32, 0.0)
			fx.add_child(rod)

			var crown := _make_cyl_node("BrassCrown", 0.18, 0.08, mat_brass)
			crown.position = Vector3(0.0, 0.02, 0.0)
			fx.add_child(crown)

			# 1900 乳白发光煤气球灯罩（零阴影）
			var globe := _make_sphere_node("GasGlobe", 0.28, mat_globe)
			globe.position = Vector3(0.0, -0.24, 0.0)
			fx.add_child(globe)

			var finial := _make_cyl_node("BottomFinial", 0.04, 0.12, mat_brass)
			finial.position = Vector3(0.0, -0.56, 0.0)
			fx.add_child(finial)

# ── 4. 白瓷站牌（QUAI I / QUAI II） ────────────────────────────────────────────────────

func _build_porcelain_quai_signs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainQuaiSigns"
	parent.add_child(grp)

	var mat_iron := F07Materials.smoked_arch_iron()
	var mat_porcelain := F07Materials.porcelain_clock_face()
	var mat_brass := F07Materials.brass_lever_clock()

	var signs: Array[Dictionary] = [
		{"name": "QuaiI_North", "pos": Vector3(5.2, 3.6, 12.0), "text": "QUAI I\nVOIE OUEST"},
		{"name": "QuaiI_South", "pos": Vector3(5.2, 3.6, 36.0), "text": "QUAI I\nVOIE OUEST"},
		{"name": "QuaiII_North", "pos": Vector3(26.8, 3.6, 12.0), "text": "QUAI II\nVOIE EST"},
		{"name": "QuaiII_South", "pos": Vector3(26.8, 3.6, 36.0), "text": "QUAI II\nVOIE EST"},
	]
	for sg in signs:
		var holder := Node3D.new()
		holder.name = str(sg["name"])
		holder.position = sg["pos"]
		grp.add_child(holder)

		var frame := _make_box_node("IronSignFrame", Vector3(1.55, 0.56, 0.06), mat_iron)
		holder.add_child(frame)

		var face_n := _make_box_node("EnamelFace_N", Vector3(1.45, 0.46, 0.018), mat_porcelain)
		face_n.position = Vector3(0.0, 0.0, -0.036)
		holder.add_child(face_n)

		var face_s := _make_box_node("EnamelFace_S", Vector3(1.45, 0.46, 0.018), mat_porcelain)
		face_s.position = Vector3(0.0, 0.0, 0.036)
		holder.add_child(face_s)

		# 顶部双黄铜吊杆
		for rx: float in [-0.55, 0.55]:
			var hrod := _make_cyl_node("HangRod_%d" % int(rx * 10), 0.022, 1.4, mat_brass)
			hrod.position = Vector3(rx, 0.96, 0.0)
			holder.add_child(hrod)

		for fdir: float in [-1.0, 1.0]:
			var lbl := Label3D.new()
			lbl.name = "QuaiText_%d" % int(fdir + 1)
			lbl.text = str(sg["text"])
			lbl.pixel_size = 0.0034
			lbl.font_size = 30
			lbl.modulate = Color(0.09, 0.14, 0.22)
			lbl.outline_size = 0
			lbl.shaded = false
			lbl.position = Vector3(0.0, 0.0, fdir * 0.052)
			if fdir < 0.0:
				lbl.rotation.y = PI
			holder.add_child(lbl)

# ── 5. 站台行李拖磨亮带与轨壁水渍路标（0.5 秒无黄漆引导） ────────────────────────────────

func _build_luggage_wear_and_trough_water_stains(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "LuggageWearAndTroughWaterStains"
	parent.add_child(grp)

	var mat_wear := F07Materials.pale_granite_curb()
	var mat_stain := F07Materials.basalt_platform()

	# 东西站台纵向行李拖磨亮带（y=+0.008m 绝不与地砖共面闪烁）
	var wear_w := _make_box_node("LuggageWear_QuaiI", Vector3(1.4, 0.008, 38.0), mat_wear)
	wear_w.position = Vector3(3.8, 0.008, 26.0)
	grp.add_child(wear_w)

	var wear_e := _make_box_node("LuggageWear_QuaiII", Vector3(1.4, 0.008, 38.0), mat_wear)
	wear_e.position = Vector3(28.2, 0.008, 26.0)
	grp.add_child(wear_e)

	# 轨壁深色水渍带（沿下沉轨槽东西垂壁收束至避车涵洞，变体 B 涨水时抬升水渍线）
	var stain_y: float = -1.2 if variant_mode == 1 else -2.4
	var stain_h: float = 2.2 if variant_mode == 1 else 1.4
	for wx: float in [7.06, 24.94]:
		var wst := _make_box_node("TroughWallWaterStain_%d" % int(wx), Vector3(0.03, stain_h, 38.0), mat_stain)
		wst.position = Vector3(wx, stain_y, 26.0)
		grp.add_child(wst)

# ── 6. 变体 C（C_OpticLockMaintenance）专属：B1 处展开的检修扶梯与光电信号旗 ───────────────

func _build_b1_maintenance_ladder_and_optic_flag(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "B1MaintenanceLadderAndOpticFlag"
	parent.add_child(grp)

	var mat_iron := F07Materials.smoked_arch_iron()
	var mat_wood := F07Materials.carriage_wood()
	var mat_brass := F07Materials.brass_lever_clock()
	var mat_porcelain := F07Materials.porcelain_clock_face()
	var mat_glass := F07Materials.globe_lamp_lens()

	# 6a. B1 渡桥下放的检修扶梯（x=16.0, z=23.0, 连接 E0 岛台与 E-1 下沉轨槽 y=-4..0m）
	var ladder := Node3D.new()
	ladder.name = "B1DeployedMaintenanceLadder"
	ladder.position = Vector3(16.0, 0.0, 20.2)
	grp.add_child(ladder)

	for sx: float in [-0.36, 0.36]:
		var rail := _make_box_node("LadderRail_%d" % int(sx * 10), Vector3(0.055, 4.35, 0.08), mat_iron)
		rail.position = Vector3(sx, -2.0, 0.0)
		rail.rotation.x = 0.22
		ladder.add_child(rail)

	for step_i in range(11):
		var sy: float = -3.7 + float(step_i) * 0.36
		var sz: float = (sy + 2.0) * -0.22
		var rung := _make_box_node("LadderRung_%02d" % step_i, Vector3(0.68, 0.045, 0.14), mat_wood)
		rung.position = Vector3(0.0, sy, sz)
		ladder.add_child(rung)

	# 6b. B1 光电道岔锁定信号旗与臂板（x=16.0, y=4.0..7.6m, z=20.0）
	var sig := Node3D.new()
	sig.name = "B1OpticSemaphoreFlag"
	sig.position = Vector3(16.0, 4.0, 20.0)
	grp.add_child(sig)

	var mast := _make_cyl_node("SemaphoreMast", 0.065, 3.6, mat_iron)
	mast.position = Vector3(0.0, 1.8, 0.0)
	sig.add_child(mast)

	var arm_plate := _make_box_node("OpticSignalFlag", Vector3(1.45, 0.34, 0.04), mat_porcelain)
	arm_plate.position = Vector3(0.72, 3.25, 0.06)
	arm_plate.rotation.z = 0.28  # 锁定放行仰角
	sig.add_child(arm_plate)

	var brass_stripe := _make_box_node("FlagBrassStripe", Vector3(1.42, 0.09, 0.055), mat_brass)
	brass_stripe.position = Vector3(0.72, 3.25, 0.06)
	brass_stripe.rotation.z = 0.28
	sig.add_child(brass_stripe)

	var optic_beacon := _make_sphere_node("OpticLockBeacon", 0.14, mat_glass)
	optic_beacon.position = Vector3(0.0, 3.72, 0.0)
	sig.add_child(optic_beacon)

# ── 程序化倒角缘石与基础几何辅助 ───────────────────────────────────────────────────────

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

	var c_f := Vector3(0.0, height * 0.5, hl)
	var c_b := Vector3(0.0, height * 0.5, -hl)
	for i in range(n):
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n]
		st.add_vertex(c_f)
		st.add_vertex(Vector3(p1.x, p1.y, hl))
		st.add_vertex(Vector3(p0.x, p0.y, hl))
		st.add_vertex(c_b)
		st.add_vertex(Vector3(p0.x, p0.y, -hl))
		st.add_vertex(Vector3(p1.x, p1.y, -hl))

	st.generate_normals()
	return st.commit()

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
	sm.radial_segments = 12
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
