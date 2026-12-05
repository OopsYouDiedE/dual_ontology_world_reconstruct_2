@tool
class_name F03TrimAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室 (S06-10，16x32x16m)
## 角铁护栏与钢桥铆钉 MultiMesh 合批、1.2m 跳点断口与黄铜折返抓手、25mm 45° 倒角亮钢/浅石压边、
## 重锤 E0-E3 白瓷刻度标尺、6 处煤气提灯灯座、轴承油滴痕与靴磨白带；变体 C 含停针挂钟与遮光铁帘。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F03Materials）。

const F03Materials := preload("res://levels/liminal_64/batch_01/f03/F03Materials.gd")

@export_enum("A_Canonical", "B_HourlyShiftOpen", "C_StalledClockLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

const CATWALK_LEVELS: Array[float] = [0.0, 4.0, 8.0, 12.0, 16.0, 20.0]
const INNER_MIN: float = 3.5
const INNER_MAX: float = 12.5
const JUMP_GAP_WIDTH: float = 1.20
const COPING_END_INSET: float = 0.04  # 每段压边两端内缩 0.04m，彻底消除拐角 z-fighting

var _stanchion_transforms: Array[Transform3D] = []
var _rivet_transforms: Array[Transform3D] = []
var _clamp_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(16.0, 0.0),
		Vector2(16.0, 16.0),
		Vector2(0.0, 16.0),
	])

func rebuild() -> void:
	_clear_generated()
	_stanchion_transforms.clear()
	_rivet_transforms.clear()
	_clamp_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF03Trim"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_angle_iron_railings_and_grab_handles(root)
	_build_steel_bridge_rivets(root)
	_build_beveled_25mm_coping(root)
	_build_gravity_weight_porcelain_scale(root)
	_build_six_wall_gas_lanterns(root)
	_build_oil_drips_and_boot_scuffs(root)
	if variant_mode == 2:
		_build_stalled_clock_and_blackout_curtains(root)

	_finalize_stanchion_multimesh(root)
	_finalize_rivet_multimesh(root)
	_finalize_clamp_multimesh(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF03Trim":
			remove_child(child)
			child.queue_free()

# ── 1. MultiMesh 角铁护栏立柱 + 1.2m 跳点断口与黄铜折返抓手 ──────────────────────────────

func _build_angle_iron_railings_and_grab_handles(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "AngleIronRailings"
	parent.add_child(grp)

	var mat_iron := F03Materials.wrought_iron()
	var mat_brass := F03Materials.polished_brass()

	# 6 层内环栈道护栏（x=3.5..12.5, z=3.5..12.5），每层在关键跨齿跳点留 1.2m 断口 + 折返抓手
	for idx in range(CATWALK_LEVELS.size()):
		var y: float = CATWALK_LEVELS[idx]
		var tag := "E%d" % idx
		var lvl := Node3D.new()
		lvl.name = "Railing_" + tag
		grp.add_child(lvl)

		var has_n_gap: bool = (idx == 0 or idx == 2 or idx == 3 or idx == 5)
		var has_s_gap: bool = (idx == 0 or idx == 3 or idx == 4)
		var has_w_gap: bool = (idx == 1 or idx == 3)
		var has_e_gap: bool = (idx == 1 or idx == 2 or idx == 3)

		_add_railing_run(lvl, tag + "_N", Vector3(INNER_MIN, y, INNER_MIN), Vector3(INNER_MAX, y, INNER_MIN), Vector3(0.0, 0.0, -1.0), has_n_gap, mat_iron, mat_brass)
		_add_railing_run(lvl, tag + "_S", Vector3(INNER_MIN, y, INNER_MAX), Vector3(INNER_MAX, y, INNER_MAX), Vector3(0.0, 0.0, 1.0), has_s_gap, mat_iron, mat_brass)
		_add_railing_run(lvl, tag + "_W", Vector3(INNER_MIN, y, INNER_MIN), Vector3(INNER_MIN, y, INNER_MAX), Vector3(-1.0, 0.0, 0.0), has_w_gap, mat_iron, mat_brass)
		_add_railing_run(lvl, tag + "_E", Vector3(INNER_MAX, y, INNER_MIN), Vector3(INNER_MAX, y, INNER_MAX), Vector3(1.0, 0.0, 0.0), has_e_gap, mat_iron, mat_brass)

func _add_railing_run(parent: Node3D, tag: String, a: Vector3, b: Vector3, walk_inward: Vector3, with_gap: bool, mat_iron: Material, mat_brass: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	if full_len < 1.0:
		return
	var dir := delta / full_len
	var p0 := a + dir * 0.04
	var p1 := b - dir * 0.04

	if not with_gap:
		_emit_railing_span(parent, tag, p0, p1, mat_iron)
		return

	var mid := full_len * 0.5
	var g0 := a + dir * (mid - JUMP_GAP_WIDTH * 0.5)
	var g1 := a + dir * (mid + JUMP_GAP_WIDTH * 0.5)
	_emit_railing_span(parent, tag + "_A", p0, g0, mat_iron)
	_emit_railing_span(parent, tag + "_B", g1, p1, mat_iron)

	# 1.2m 跳点断口两侧加装加粗角铁端柱 + 黄铜折返抓手（向栈道侧回折 0.26m，0.5 秒无黄漆路标）
	for side_i: int in [0, 1]:
		var gp := g0 if side_i == 0 else g1
		var post := _make_box_node("%s_GapPost_%d" % [tag, side_i], Vector3(0.075, 1.12, 0.075), mat_iron)
		post.position = gp + Vector3(0.0, 0.56, 0.0)
		parent.add_child(post)

		# 折返抓手：两根水平短臂 + 一根垂直拉丝黄铜抓杆
		var grip_center := gp + walk_inward * 0.24
		var arm_top := _make_box_node("%s_GrabArmT_%d" % [tag, side_i], Vector3(0.036, 0.036, 0.26), mat_brass)
		arm_top.position = gp + walk_inward * 0.13 + Vector3(0.0, 1.02, 0.0)
		arm_top.rotation.y = atan2(walk_inward.x, walk_inward.z)
		parent.add_child(arm_top)

		var arm_bot := _make_box_node("%s_GrabArmB_%d" % [tag, side_i], Vector3(0.036, 0.036, 0.26), mat_brass)
		arm_bot.position = gp + walk_inward * 0.13 + Vector3(0.0, 0.54, 0.0)
		arm_bot.rotation.y = atan2(walk_inward.x, walk_inward.z)
		parent.add_child(arm_bot)

		var grip_bar := _make_cyl_node("%s_GrabBar_%d" % [tag, side_i], 0.024, 0.52, mat_brass)
		grip_bar.position = grip_center + Vector3(0.0, 0.78, 0.0)
		parent.add_child(grip_bar)

func _emit_railing_span(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_iron: Material) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.2:
		return
	var dir := delta / length
	var yaw := atan2(dir.x, dir.z)
	var mid := (a + b) * 0.5

	# 角铁立柱批量合批到 MultiMesh（间距 ~1.1m，6 层合计约 220+ 根立柱）
	var count := maxi(2, int(ceil(length / 1.10)) + 1)
	for i in range(count):
		var t := float(i) / float(count - 1)
		var pt := a.lerp(b, t)
		_stanchion_transforms.append(Transform3D(Basis(Vector3.UP, yaw), pt + Vector3(0.0, 0.54, 0.0)))

	var top_bar := _make_box_node(seg_name + "_Top", Vector3(0.056, 0.046, length), mat_iron)
	top_bar.position = mid + Vector3(0.0, 1.06, 0.0)
	top_bar.rotation.y = yaw
	parent.add_child(top_bar)

	var mid_bar := _make_box_node(seg_name + "_Mid", Vector3(0.038, 0.036, length), mat_iron)
	mid_bar.position = mid + Vector3(0.0, 0.56, 0.0)
	mid_bar.rotation.y = yaw
	parent.add_child(mid_bar)

	var kick := _make_box_node(seg_name + "_Kick", Vector3(0.030, 0.14, length), mat_iron)
	kick.position = mid + Vector3(0.0, 0.075, 0.0)
	kick.rotation.y = yaw
	parent.add_child(kick)

# ── 2. 整点重排钢桥铆钉（MultiMeshInstance3D 合批） ────────────────────────────────────

func _build_steel_bridge_rivets(_parent: Node3D) -> void:
	# 4 条 8x2m 整点重排钢桥（E3=12m 与 E4=16m），变体 B 时钢桥沿 4m 齿条横移至中轴接通位
	var shift_z: float = 2.0 if variant_mode == 1 else 0.0
	var bridge_ys: Array[float] = [12.0, 16.0]
	for by: float in bridge_ys:
		for bz_base: float in [4.5 + shift_z, 11.5 - shift_z]:
			for side_z: float in [-0.95, 0.95]:
				for i in range(11):
					var rx: float = 4.2 + float(i) * 0.76
					_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, by - 0.18, bz_base + side_z)))

func _finalize_stanchion_multimesh(parent: Node3D) -> void:
	if _stanchion_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _stanchion_transforms.size()
	var post := BoxMesh.new()
	post.size = Vector3(0.052, 1.06, 0.052)
	mm.mesh = post
	for i in range(_stanchion_transforms.size()):
		mm.set_instance_transform(i, _stanchion_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "AngleIronStanchions_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F03Materials.wrought_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _finalize_rivet_multimesh(parent: Node3D) -> void:
	if _rivet_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _rivet_transforms.size()
	var sph := SphereMesh.new()
	sph.radius = 0.026
	sph.height = 0.036
	sph.radial_segments = 6
	sph.rings = 4
	mm.mesh = sph
	for i in range(_rivet_transforms.size()):
		mm.set_instance_transform(i, _rivet_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SteelBridgeRivets_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F03Materials.machined_steel()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 3. 25mm 顶部 45° 倒角切削亮钢 / 浅石压边（端头内缩 0.04m 彻底零 z-fighting） ─────────

func _build_beveled_25mm_coping(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Beveled25mmCoping"
	parent.add_child(grp)

	var mat_steel := F03Materials.machined_steel()
	var mat_stone := F03Materials.limestone_ashlar()

	for idx in range(CATWALK_LEVELS.size()):
		var y: float = CATWALK_LEVELS[idx] + 0.004  # 抬高 4mm 脱离地板共面
		var mat_edge: Material = mat_stone if idx == 0 else mat_steel
		var corners: Array[Vector3] = [
			Vector3(INNER_MIN, y, INNER_MIN),
			Vector3(INNER_MAX, y, INNER_MIN),
			Vector3(INNER_MAX, y, INNER_MAX),
			Vector3(INNER_MIN, y, INNER_MAX),
		]
		for c_i in range(4):
			var p0 := corners[c_i]
			var p1 := corners[(c_i + 1) % 4]
			var delta := p1 - p0
			var full_len := delta.length()
			var dir := delta / full_len
			# 两端各严格内缩 0.04m，拐角绝不共面重叠
			var a := p0 + dir * COPING_END_INSET
			var b := p1 - dir * COPING_END_INSET
			var seg_len := (b - a).length()

			var mi := MeshInstance3D.new()
			mi.name = "Coping_E%d_Side%d" % [idx, c_i]
			mi.mesh = _build_beveled_coping_mesh(seg_len, 0.28, 0.085, 0.025)
			mi.material_override = mat_edge
			mi.position = (a + b) * 0.5
			mi.rotation.y = atan2(dir.x, dir.z)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grp.add_child(mi)

			# 拐角处加装熟铁包角卡箍（略高 8mm 完整包覆 0.08m 净缝）
			var clamp_basis := Basis.IDENTITY.scaled(Vector3(0.32, 0.095, 0.32))
			_clamp_transforms.append(Transform3D(clamp_basis, p0 + Vector3(0.0, 0.048, 0.0)))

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
	mmi.name = "CopingCornerClamps_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F03Materials.wrought_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 4. 重锤 E0–E3 白瓷刻度标尺牌（附随变体切换的黄铜蓄能指针） ───────────────────────────

func _build_gravity_weight_porcelain_scale(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "GravityWeightPorcelainScale"
	parent.add_child(grp)

	var mat_iron := F03Materials.wrought_iron()
	var mat_porcelain := F03Materials.porcelain_scale()
	var mat_brass := F03Materials.polished_brass()

	# 沿西侧重锤井壁（x=1.08, z=8.0, 朝向 +X）通高竖立白瓷标尺导槽
	var spine := _make_box_node("ScaleIronSpine", Vector3(0.04, 14.4, 0.62), mat_iron)
	spine.position = Vector3(1.08, 7.2, 8.0)
	grp.add_child(spine)

	var tier_labels: Array[String] = ["E0\nLOCKED", "E1\n+4.0m", "E2\n+8.0m", "E3\nFULL WIND"]
	for i in range(4):
		var ty: float = float(i) * 4.0 + 1.2
		var holder := Node3D.new()
		holder.name = "WeightScalePlate_E%d" % i
		holder.position = Vector3(1.12, ty, 8.0)
		holder.rotation.y = PI * 0.5
		grp.add_child(holder)

		var plate := _make_box_node("PorcelainFace", Vector3(0.52, 0.42, 0.02), mat_porcelain)
		holder.add_child(plate)

		var lbl := Label3D.new()
		lbl.name = "ScaleText"
		lbl.text = tier_labels[i]
		lbl.pixel_size = 0.0028
		lbl.font_size = 28
		lbl.modulate = Color(0.10, 0.14, 0.20)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.015)
		holder.add_child(lbl)

	# 随变体切换的重锤黄铜游标指针（A=E3满弦, B=E2整点步进, C=E0落底自锁）
	var pointer_y: float = 13.2 if variant_mode == 0 else (9.2 if variant_mode == 1 else 1.2)
	var pointer := _make_box_node("BrassWeightPointer", Vector3(0.18, 0.08, 0.72), mat_brass)
	pointer.position = Vector3(1.18, pointer_y, 8.0)
	grp.add_child(pointer)

# ── 5. 6 处贴壁煤气提灯灯座与暖玻璃罩（零阴影） ─────────────────────────────────────────

func _build_six_wall_gas_lanterns(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WallGasLanterns_6x"
	parent.add_child(grp)

	var mat_iron := F03Materials.wrought_iron()
	var mat_brass := F03Materials.polished_brass()
	var mat_glass := F03Materials.gas_lantern_lens()

	var specs: Array[Dictionary] = [
		{"name": "Lantern_E0_NW", "pos": Vector3(1.12, 2.4, 2.6), "yaw": PI * 0.5},
		{"name": "Lantern_E1_SE", "pos": Vector3(14.88, 6.4, 13.4), "yaw": -PI * 0.5},
		{"name": "Lantern_E2_SW", "pos": Vector3(1.12, 10.4, 13.4), "yaw": PI * 0.5},
		{"name": "Lantern_E3_NE", "pos": Vector3(14.88, 14.4, 2.6), "yaw": -PI * 0.5},
		{"name": "Lantern_E4_NW", "pos": Vector3(1.12, 18.4, 2.6), "yaw": PI * 0.5},
		{"name": "Lantern_E5_NE", "pos": Vector3(14.88, 22.4, 2.6), "yaw": -PI * 0.5},
	]

	for sp in specs:
		var fx := Node3D.new()
		fx.name = str(sp["name"])
		fx.position = sp["pos"]
		fx.rotation.y = float(sp["yaw"])
		grp.add_child(fx)

		var plate := _make_cyl_node("WallPlate", 0.13, 0.04, mat_iron)
		plate.rotation.x = PI * 0.5
		plate.position = Vector3(0.0, 0.0, -0.32)
		fx.add_child(plate)

		var hook := _make_box_node("LanternHookArm", Vector3(0.036, 0.038, 0.34), mat_iron)
		hook.position = Vector3(0.0, 0.18, -0.15)
		fx.add_child(hook)

		var strut := _make_box_node("BracketStrut", Vector3(0.028, 0.028, 0.28), mat_iron)
		strut.position = Vector3(0.0, 0.06, -0.21)
		strut.rotation.x = -0.62
		fx.add_child(strut)

		var cap := _make_cyl_node("BrassCap", 0.11, 0.06, mat_brass)
		cap.position = Vector3(0.0, 0.13, 0.0)
		fx.add_child(cap)

		var globe := _make_cyl_node("WarmGlassLantern", 0.10, 0.24, mat_glass)
		globe.position = Vector3(0.0, -0.02, 0.0)
		fx.add_child(globe)

		var base_cup := _make_cyl_node("BrassBaseCup", 0.095, 0.055, mat_brass)
		base_cup.position = Vector3(0.0, -0.16, 0.0)
		fx.add_child(base_cup)

# ── 6. 轴承油滴痕与横梁靴磨白带路标（0.5 秒无黄漆视觉引导） ────────────────────────────

func _build_oil_drips_and_boot_scuffs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "OilDripsAndBootScuffs"
	parent.add_child(grp)

	var mat_oil := F03Materials.weight_lead()
	var mat_scuff := F03Materials.porcelain_scale()

	# 轴承油滴痕（指向下方跳板与主轴落点）
	var oil_spots: Array[Dictionary] = [
		{"name": "OilDrip_E0_ArborN", "pos": Vector3(8.0, 0.012, 2.4), "size": Vector3(1.1, 0.008, 1.4)},
		{"name": "OilDrip_E0_ArborS", "pos": Vector3(8.0, 0.012, 13.6), "size": Vector3(1.2, 0.008, 1.3)},
		{"name": "OilDrip_E3_EscapementW", "pos": Vector3(2.4, 12.012, 8.0), "size": Vector3(1.3, 0.008, 1.1)},
		{"name": "OilDrip_E3_EscapementE", "pos": Vector3(13.6, 12.012, 8.0), "size": Vector3(1.3, 0.008, 1.1)},
	]
	for o in oil_spots:
		var patch := _make_box_node(str(o["name"]), o["size"], mat_oil)
		patch.position = o["pos"]
		grp.add_child(patch)

	# 横梁靴磨白带（直指各层 1.2m 跳点断口）
	var scuffs: Array[Dictionary] = [
		{"name": "BootScuff_E0_N", "pos": Vector3(8.0, 0.010, 2.2), "size": Vector3(0.95, 0.006, 2.2)},
		{"name": "BootScuff_E1_W", "pos": Vector3(2.2, 4.010, 8.0), "size": Vector3(2.2, 0.006, 0.95)},
		{"name": "BootScuff_E2_E", "pos": Vector3(13.8, 8.010, 8.0), "size": Vector3(2.2, 0.006, 0.95)},
		{"name": "BootScuff_E3_N", "pos": Vector3(8.0, 12.010, 2.2), "size": Vector3(0.95, 0.006, 2.2)},
		{"name": "BootScuff_E3_S", "pos": Vector3(8.0, 12.010, 13.8), "size": Vector3(0.95, 0.006, 2.2)},
	]
	for sc in scuffs:
		var strip := _make_box_node(str(sc["name"]), sc["size"], mat_scuff)
		strip.position = sc["pos"]
		grp.add_child(strip)

# ── 7. 变体 C（C_StalledClockLock）专属：停针校准挂钟 + 降下的钟面遮光铁帘 ────────────────

func _build_stalled_clock_and_blackout_curtains(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "StalledClockAndBlackoutCurtains"
	parent.add_child(grp)

	var mat_iron := F03Materials.wrought_iron()
	var mat_porcelain := F03Materials.porcelain_scale()
	var mat_brass := F03Materials.polished_brass()

	# 7a. E0 入口北墙校准挂钟（公理 08：双针同停于 03:38，静态垂摆）
	var clock := Node3D.new()
	clock.name = "CalibrationWallClock_Stopped"
	clock.position = Vector3(2.6, 2.35, 1.08)
	grp.add_child(clock)

	var bezel := _make_cyl_node("IronBezel", 0.44, 0.09, mat_iron)
	bezel.rotation.x = PI * 0.5
	clock.add_child(bezel)

	var dial := _make_cyl_node("PorcelainDial", 0.38, 0.04, mat_porcelain)
	dial.rotation.x = PI * 0.5
	dial.position = Vector3(0.0, 0.0, 0.036)
	clock.add_child(dial)

	# 时针与分针停死于 03:38
	var hour_hand := _make_box_node("HourHand_Frozen", Vector3(0.028, 0.22, 0.015), mat_brass)
	hour_hand.position = Vector3(0.09, -0.02, 0.064)
	hour_hand.rotation.z = -1.75
	clock.add_child(hour_hand)

	var min_hand := _make_box_node("MinuteHand_Frozen", Vector3(0.020, 0.31, 0.015), mat_brass)
	min_hand.position = Vector3(-0.11, -0.09, 0.072)
	min_hand.rotation.z = 2.42
	clock.add_child(min_hand)

	var pend_rod := _make_box_node("StoppedPendulumRod", Vector3(0.022, 0.72, 0.022), mat_brass)
	pend_rod.position = Vector3(0.0, -0.76, 0.02)
	clock.add_child(pend_rod)

	var pend_bob := _make_cyl_node("StoppedPendulumBob", 0.11, 0.04, mat_brass)
	pend_bob.rotation.x = PI * 0.5
	pend_bob.position = Vector3(0.0, -1.14, 0.02)
	clock.add_child(pend_bob)

	# 7b. 降下的三面 6m 钟面遮光铁帘（阻断公理 H2 声振看窗：西/东/南三面）
	var curtain_specs: Array[Dictionary] = [
		{"name": "BlackoutCurtain_West", "pos": Vector3(1.10, 20.0, 8.0), "yaw": PI * 0.5},
		{"name": "BlackoutCurtain_East", "pos": Vector3(14.90, 20.0, 8.0), "yaw": -PI * 0.5},
		{"name": "BlackoutCurtain_South", "pos": Vector3(8.0, 20.0, 14.90), "yaw": PI},
	]
	for cs in curtain_specs:
		var holder := Node3D.new()
		holder.name = str(cs["name"])
		holder.position = cs["pos"]
		holder.rotation.y = float(cs["yaw"])
		grp.add_child(holder)

		# 顶部卷帘铁箱
		var roller := _make_cyl_node("ShutterRollerBox", 0.24, 6.4, mat_iron)
		roller.rotation.z = PI * 0.5
		roller.position = Vector3(0.0, 3.25, 0.06)
		holder.add_child(roller)

		# 8 片水平错叠遮光铁板（每片微倾 0.06 rad，真实百叶叠片无共面闪烁）
		for slat_i in range(8):
			var sy: float = 2.65 - float(slat_i) * 0.76
			var slat := _make_box_node("IronSlat_%d" % slat_i, Vector3(6.2, 0.72, 0.05), mat_iron)
			slat.position = Vector3(0.0, sy, 0.0)
			slat.rotation.x = 0.06
			holder.add_child(slat)

		# 底部配重黄铜拉杆
		var bottom_bar := _make_box_node("BrassBottomBar", Vector3(6.3, 0.12, 0.10), mat_brass)
		bottom_bar.position = Vector3(0.0, -3.12, 0.02)
		holder.add_child(bottom_bar)

# ── 程序化 25mm 45° 倒角压边与几何体辅助 ──────────────────────────────────────────────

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
