@tool
class_name F04TrimAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F04 · 涡流跌水竖井 (S05-05，16x28x16m)
## 螺旋检修道防潮铁管护栏 MultiMesh 合批（1.3m 锈断缺口）、28mm 45° 倒角浅灰花岗岩跳沿（端头内缩零 z-fighting）、
## W0-W3 白瓷水尺与青铜水位环、6 处防潮煤气壁灯、干湿水渍/绿铜锈路标；变体 C 露出干涸池底锈锁暗门框。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F04Materials）。

const F04Materials := preload("res://levels/liminal_64/batch_01/f04/F04Materials.gd")

@export_enum("A_Canonical", "B_HighWaterW3", "C_DrainedSumpW0") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

const SHAFT_CENTER := Vector3(8.0, 0.0, 8.0)
const SPIRAL_SIDES: int = 16
const SPIRAL_INNER_R: float = 4.35
const OUTER_WALL_R: float = 6.95
const RISE_PER_TURN: float = 4.0
const TOTAL_SEGMENTS: int = 88  # 5.5 圈连续螺旋（y=-3.4m 至 +18.6m）
const RUST_GAP_WIDTH: float = 1.30
const COPING_END_INSET: float = 0.04

var _stanchion_transforms: Array[Transform3D] = []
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
	_clamp_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF04Trim"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_spiral_pipe_railings_and_28mm_coping(root)
	_build_porcelain_water_gauge(root)
	_build_six_dampproof_gas_lanterns(root)
	_build_wet_dry_and_verdigris_wayfinding(root)
	if variant_mode == 2:
		_build_drained_sump_rusted_hatch(root)

	_finalize_stanchion_multimesh(root)
	_finalize_clamp_multimesh(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF04Trim":
			remove_child(child)
			child.queue_free()

func _spiral_point(step_index: int, radius: float, base_y: float) -> Vector3:
	var angle: float = float(step_index) * TAU / float(SPIRAL_SIDES)
	var y: float = base_y + (float(step_index) / float(SPIRAL_SIDES)) * RISE_PER_TURN
	return Vector3(SHAFT_CENTER.x + cos(angle) * radius, y, SHAFT_CENTER.z + sin(angle) * radius)

# ── 1. 螺旋防潮铁管护栏（MultiMesh >= 150 立柱 + 1.3m 锈断缺口）+ 28mm 倒角花岗岩跳沿 ─────

func _build_spiral_pipe_railings_and_28mm_coping(parent: Node3D) -> void:
	var rail_grp := Node3D.new()
	rail_grp.name = "SpiralPipeRailings"
	parent.add_child(rail_grp)

	var coping_grp := Node3D.new()
	coping_grp.name = "Beveled28mmGraniteCoping"
	parent.add_child(coping_grp)

	var mat_iron := F04Materials.verdigris_iron()
	var mat_brass := F04Materials.polished_brass()
	var mat_granite := F04Materials.light_granite_edge()

	# 在 6 个标高跳点处留出 1.3m 锈断缺口（每圈 1 处）
	var gap_steps: Dictionary = {
		6: true,
		22: true,
		38: true,
		54: true,
		70: true,
		82: true,
	}

	var base_y: float = -3.4
	for i in range(TOTAL_SEGMENTS):
		var p0 := _spiral_point(i, SPIRAL_INNER_R, base_y)
		var p1 := _spiral_point(i + 1, SPIRAL_INNER_R, base_y)
		var delta := p1 - p0
		var seg_len := delta.length()
		if seg_len < 0.25:
			continue
		var dir := delta / seg_len
		var horiz_dir := Vector3(dir.x, 0.0, dir.z).normalized()
		var yaw := atan2(horiz_dir.x, horiz_dir.z)
		var pitch := -asin(clampf(dir.y, -0.95, 0.95))

		# 1a. 28mm 顶部 45° 倒角磨白浅灰花岗岩跳沿（两端各内缩 0.04m 彻底零 z-fighting）
		var c0 := p0 + dir * COPING_END_INSET + Vector3(0.0, 0.004, 0.0)
		var c1 := p1 - dir * COPING_END_INSET + Vector3(0.0, 0.004, 0.0)
		var c_len := (c1 - c0).length()
		var coping := MeshInstance3D.new()
		coping.name = "SpiralCoping_%02d" % i
		coping.mesh = _build_beveled_coping_mesh(c_len, 0.28, 0.09, 0.028)
		coping.material_override = mat_granite
		coping.position = (c0 + c1) * 0.5
		coping.rotation = Vector3(pitch, yaw, 0.0)
		coping.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		coping_grp.add_child(coping)

		# 节点处铜绿铸铁接缝卡箍（覆盖 0.08m 净缝，零共面重叠）
		var radial := Vector3(p0.x - SHAFT_CENTER.x, 0.0, p0.z - SHAFT_CENTER.z).normalized()
		var clamp_basis := Basis(Vector3.UP, atan2(radial.x, radial.z)).scaled(Vector3(0.11, 0.102, 0.305))
		_clamp_transforms.append(Transform3D(clamp_basis, p0 + Vector3(0.0, 0.055, 0.0)))

		# 1b. 防潮铁管护栏（跳点留 1.3m 锈断缺口 + 断管残桩与黄铜抓环；非跳点合批立柱 + 双道斜铁管）
		if gap_steps.has(i):
			var g_half: float = minf(RUST_GAP_WIDTH * 0.5, seg_len * 0.42)
			var mid_pt := (p0 + p1) * 0.5
			var g0 := mid_pt - dir * g_half
			var g1 := mid_pt + dir * g_half
			for side_i: int in [0, 1]:
				var gp := g0 if side_i == 0 else g1
				# 锈断残桩（略低且微倾，直观呈现 1.3m 锈断缺口）
				var stub := _make_cyl_node("RustGapStub_%02d_%d" % [i, side_i], 0.036, 0.78, mat_iron)
				stub.position = gp + Vector3(0.0, 0.39, 0.0)
				stub.rotation.z = 0.08 if side_i == 0 else -0.07
				rail_grp.add_child(stub)

				var ring := _make_cyl_node("GapBrassCollar_%02d_%d" % [i, side_i], 0.044, 0.07, mat_brass)
				ring.position = gp + Vector3(0.0, 0.76, 0.0)
				rail_grp.add_child(ring)
		else:
			# 每段采集 2 根立柱到 MultiMesh（82 非缺口段 × 2 = 164 根立柱 >= 150）
			for s_t: float in [0.18, 0.82]:
				var sp := p0.lerp(p1, s_t)
				_stanchion_transforms.append(Transform3D(Basis.IDENTITY, sp + Vector3(0.0, 0.54, 0.0)))

			# 双道防潮铁管扶手（两端内缩 0.03m 零重叠）
			var r_len := maxf(0.2, seg_len - 0.06)
			var mid_r := (p0 + p1) * 0.5
			var top_pipe := _make_cyl_node("PipeTop_%02d" % i, 0.026, r_len, mat_iron)
			top_pipe.position = mid_r + Vector3(0.0, 1.06, 0.0)
			top_pipe.rotation = Vector3(pitch + PI * 0.5, yaw, 0.0)
			rail_grp.add_child(top_pipe)

			var mid_pipe := _make_cyl_node("PipeMid_%02d" % i, 0.020, r_len, mat_iron)
			mid_pipe.position = mid_r + Vector3(0.0, 0.56, 0.0)
			mid_pipe.rotation = Vector3(pitch + PI * 0.5, yaw, 0.0)
			rail_grp.add_child(mid_pipe)

	# 补充 E-1 消力池干环道内沿护栏立柱（再增 16 根，总立柱 >= 180 根）
	for k in range(SPIRAL_SIDES):
		var a: float = float(k) * TAU / float(SPIRAL_SIDES)
		var pt := Vector3(SHAFT_CENTER.x + cos(a) * 5.2, -3.4, SHAFT_CENTER.z + sin(a) * 5.2)
		_stanchion_transforms.append(Transform3D(Basis.IDENTITY, pt + Vector3(0.0, 0.54, 0.0)))

func _finalize_stanchion_multimesh(parent: Node3D) -> void:
	if _stanchion_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _stanchion_transforms.size()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.024
	cyl.bottom_radius = 0.030
	cyl.height = 1.06
	cyl.radial_segments = 8
	cyl.rings = 1
	mm.mesh = cyl
	for i in range(_stanchion_transforms.size()):
		mm.set_instance_transform(i, _stanchion_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SpiralPipeStanchions_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F04Materials.verdigris_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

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
	mmi.name = "CopingJointClamps_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F04Materials.verdigris_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 2. 白瓷水尺（W0 / W1 / W2 / W3）与青铜水位标线 ─────────────────────────────────────

func _build_porcelain_water_gauge(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainWaterGauge_W0_W3"
	parent.add_child(grp)

	var mat_iron := F04Materials.verdigris_iron()
	var mat_porcelain := F04Materials.porcelain_gauge()
	var mat_brass := F04Materials.polished_brass()

	# 沿北侧井壁（x=8.0, z=4.05, 朝向 +Z 面对竖井中心）竖立 8m 标尺柱
	var backing := _make_box_node("GaugeIronBack", Vector3(0.62, 8.2, 0.05), mat_iron)
	backing.position = Vector3(8.0, 0.6, 4.05)
	grp.add_child(backing)

	var gauge_specs: Array[Dictionary] = [
		{"tag": "W0", "y": -3.0, "text": "W0  0.0m\nSUMP DRY"},
		{"tag": "W1", "y": -1.2, "text": "W1  1.2m\nLOW WEIR"},
		{"tag": "W2", "y": 0.6, "text": "W2  2.4m\nMID FLOOD"},
		{"tag": "W3", "y": 2.8, "text": "W3  4.0m\nHIGH VORTEX"},
	]
	for gs in gauge_specs:
		var ty: float = float(gs["y"])
		var plate := _make_box_node("PorcelainPlate_" + str(gs["tag"]), Vector3(0.52, 0.44, 0.02), mat_porcelain)
		plate.position = Vector3(8.0, ty, 4.09)
		grp.add_child(plate)

		var lbl := Label3D.new()
		lbl.name = "Label_" + str(gs["tag"])
		lbl.text = str(gs["text"])
		lbl.pixel_size = 0.0026
		lbl.font_size = 26
		lbl.modulate = Color(0.08, 0.16, 0.22)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(8.0, ty, 4.106)
		grp.add_child(lbl)

		# 对应标高的青铜水位线横条
		var tick := _make_box_node("BronzeTick_" + str(gs["tag"]), Vector3(0.74, 0.04, 0.04), mat_brass)
		tick.position = Vector3(8.0, ty - 0.25, 4.09)
		grp.add_child(tick)

	# 随变体切换的黄铜液位指示浮标（A=W2, B=W3, C=W0）
	var ind_y: float = 0.6 if variant_mode == 0 else (2.8 if variant_mode == 1 else -3.0)
	var float_ptr := _make_box_node("WaterLevelBrassPointer", Vector3(0.84, 0.075, 0.10), mat_brass)
	float_ptr.position = Vector3(8.0, ind_y, 4.12)
	grp.add_child(float_ptr)

# ── 3. 6 处防潮煤气灯铸铁壁架灯笼（错层螺旋排布，零阴影） ────────────────────────────────

func _build_six_dampproof_gas_lanterns(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "DampProofGasLanterns_6x"
	parent.add_child(grp)

	var mat_iron := F04Materials.verdigris_iron()
	var mat_brass := F04Materials.polished_brass()
	var mat_glass := F04Materials.gas_lamp_lens()

	for i in range(6):
		var angle: float = float(i) * (TAU / 6.0) + 0.35
		var ly: float = -1.2 + float(i) * 3.8
		var pos := Vector3(
			SHAFT_CENTER.x + cos(angle) * (OUTER_WALL_R - 0.36),
			ly,
			SHAFT_CENTER.z + sin(angle) * (OUTER_WALL_R - 0.36)
		)
		var inward := Vector3(-cos(angle), 0.0, -sin(angle)).normalized()
		var yaw := atan2(inward.x, inward.z)

		var fx := Node3D.new()
		fx.name = "DampLantern_%02d" % (i + 1)
		fx.position = pos
		fx.rotation.y = yaw
		grp.add_child(fx)

		var plate := _make_cyl_node("WallPlate", 0.13, 0.04, mat_iron)
		plate.rotation.x = PI * 0.5
		plate.position = Vector3(0.0, 0.0, -0.32)
		fx.add_child(plate)

		var arm := _make_box_node("BracketArm", Vector3(0.038, 0.04, 0.34), mat_iron)
		arm.position = Vector3(0.0, 0.16, -0.15)
		fx.add_child(arm)

		var strut := _make_box_node("BracketStrut", Vector3(0.028, 0.028, 0.28), mat_iron)
		strut.position = Vector3(0.0, 0.04, -0.21)
		strut.rotation.x = -0.60
		fx.add_child(strut)

		# 防潮伞形防水铁罩（保护下方玻璃灯笼不被跌水水汽直淋）
		var rain_hood := _make_cyl_node("DampProofHood", 0.17, 0.07, mat_iron)
		rain_hood.position = Vector3(0.0, 0.14, 0.0)
		fx.add_child(rain_hood)

		var brass_seal := _make_cyl_node("BrassSealRing", 0.11, 0.04, mat_brass)
		brass_seal.position = Vector3(0.0, 0.09, 0.0)
		fx.add_child(brass_seal)

		var globe := _make_cyl_node("WarmStormGlass", 0.10, 0.23, mat_glass)
		globe.position = Vector3(0.0, -0.04, 0.0)
		fx.add_child(globe)

		var bottom_cap := _make_cyl_node("IronCageBase", 0.095, 0.05, mat_iron)
		bottom_cap.position = Vector3(0.0, -0.18, 0.0)
		fx.add_child(bottom_cap)

# ── 4. 干湿水渍分界路标与绿铜锈指示（0.5 秒无黄漆引导） ────────────────────────────────

func _build_wet_dry_and_verdigris_wayfinding(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WetDryAndVerdigrisWayfinding"
	parent.add_child(grp)

	var mat_wet := F04Materials.wet_blue_granite()
	var mat_dry := F04Materials.dry_bush_stone()
	var mat_verdigris := F04Materials.verdigris_iron()

	# 在各跳点缺口外侧铺设干爽斩假石落脚垫（深色湿岩自然避让干爽落脚面）
	var landing_steps: Array[int] = [6, 22, 38, 54, 70]
	for st_i: int in landing_steps:
		var pt := _spiral_point(st_i, SPIRAL_INNER_R + 0.95, -3.4)
		var a: float = float(st_i) * TAU / float(SPIRAL_SIDES)
		var dry_pad := _make_box_node("DryLandingPad_%02d" % st_i, Vector3(1.15, 0.014, 1.35), mat_dry)
		dry_pad.position = pt + Vector3(0.0, 0.008, 0.0)
		dry_pad.rotation.y = atan2(-cos(a), -sin(a))
		grp.add_child(dry_pad)

		# 两侧深湿水渍带反衬干爽落脚区
		var wet_band := _make_box_node("WetSplashMargin_%02d" % st_i, Vector3(1.65, 0.008, 0.42), mat_wet)
		wet_band.position = pt + Vector3(0.0, 0.005, 0.0) + Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.72)
		wet_band.rotation.y = atan2(-cos(a), -sin(a))
		grp.add_child(wet_band)

	# 沿外墙闸阀管位垂落的绿铜锈指示带（引向手轮与闸门）
	for v_idx in range(4):
		var va: float = float(v_idx) * (PI * 0.5) + 0.4
		var vy: float = -0.5 + float(v_idx) * 4.0
		var vpos := Vector3(SHAFT_CENTER.x + cos(va) * (OUTER_WALL_R - 0.05), vy, SHAFT_CENTER.z + sin(va) * (OUTER_WALL_R - 0.05))
		var patina := _make_box_node("VerdigrisValveTrail_%d" % v_idx, Vector3(0.42, 2.2, 0.025), mat_verdigris)
		patina.position = vpos
		patina.rotation.y = atan2(-cos(va), -sin(va))
		grp.add_child(patina)

# ── 5. 变体 C（C_DrainedSumpW0）专属：干涸池底露出的锈锁暗门框 ───────────────────────────

func _build_drained_sump_rusted_hatch(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "DrainedSumpRustedHatch"
	parent.add_child(grp)

	var mat_iron := F04Materials.verdigris_iron()
	var mat_stone := F04Materials.wet_blue_granite()
	var mat_brass := F04Materials.polished_brass()
	var mat_dry := F04Materials.dry_bush_stone()

	var hatch := Node3D.new()
	hatch.name = "SubterraneanRustedSecretDoor"
	hatch.position = Vector3(8.0, -3.5, 11.90)
	hatch.rotation.y = PI  # 朝向 -Z 面对干涸池底中心
	grp.add_child(hatch)

	# 厚花岗岩暗门框过梁与侧垛
	var jamb_l := _make_box_node("StoneJamb_L", Vector3(0.45, 2.6, 0.55), mat_stone)
	jamb_l.position = Vector3(-1.15, 1.3, 0.0)
	hatch.add_child(jamb_l)

	var jamb_r := _make_box_node("StoneJamb_R", Vector3(0.45, 2.6, 0.55), mat_stone)
	jamb_r.position = Vector3(1.15, 1.3, 0.0)
	hatch.add_child(jamb_r)

	var lintel := _make_box_node("StoneLintel", Vector3(2.85, 0.42, 0.60), mat_stone)
	lintel.position = Vector3(0.0, 2.75, 0.0)
	hatch.add_child(lintel)

	# 锈蚀双开厚铁门板与斜向加强筋
	var door_panel := _make_box_node("RustedIronDoorLeaf", Vector3(1.86, 2.48, 0.14), mat_iron)
	door_panel.position = Vector3(0.0, 1.24, -0.05)
	hatch.add_child(door_panel)

	var cross_bar := _make_box_node("RustedCrossBrace", Vector3(1.94, 0.16, 0.08), mat_iron)
	cross_bar.position = Vector3(0.0, 1.28, 0.06)
	hatch.add_child(cross_bar)

	# 巨型锈蚀黄铜挂锁与插销座（公理 P-04 定向震爆目标物理表象）
	var padlock := _make_box_node("CorrodedBrassPadlock", Vector3(0.24, 0.30, 0.12), mat_brass)
	padlock.position = Vector3(0.0, 1.18, 0.14)
	hatch.add_child(padlock)

	var shackle := _make_cyl_node("PadlockShackle", 0.09, 0.06, mat_iron)
	shackle.rotation.x = PI * 0.5
	shackle.position = Vector3(0.0, 1.36, 0.14)
	hatch.add_child(shackle)

	# 池底干涸后露出的防滑踏石引导至锈锁暗门
	for step_i in range(3):
		var stone := _make_box_node("DrainedSteppingStone_%d" % step_i, Vector3(1.3, 0.14, 0.75), mat_dry)
		stone.position = Vector3(8.0, -3.88, 9.2 + float(step_i) * 0.95)
		grp.add_child(stone)

# ── 程序化 28mm 45° 倒角跳沿与基础几何辅助 ────────────────────────────────────────────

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
