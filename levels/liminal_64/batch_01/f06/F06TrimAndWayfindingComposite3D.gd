@tool
class_name F06TrimAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋 (S08-06，16x36x16m，1881 阿尔芒)
## 内外双螺旋盐蚀铸铁护栏 MultiMesh 合批（互跨窗洞 1.1m 断口+内弯黄铜扶手）、20mm 45° 倒角盐渍石灰岩窗台与挑沿、
## 自然海盐白霜勾边、双梯独立门楣徽章、6 处白釉壁灯与海靴磨带；变体 C 在石缝析出大面积白盐霜并胶死底层石门框。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F06Materials）。

const F06Materials := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

@export_enum("A_Canonical", "B_ShutterTideW3", "C_FogHornLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

const TOWER_CENTER := Vector3(8.0, 0.0, 8.0)
const SPIRAL_SIDES: int = 16
const INNER_SPIRAL_R: float = 2.65
const OUTER_SPIRAL_R: float = 5.45
const LANTERN_GALLERY_R: float = 4.85
const RISE_PER_TURN: float = 4.0
const CROSSOVER_GAP_WIDTH: float = 1.10
const COPING_END_INSET: float = 0.04

var _stanchion_transforms: Array[Transform3D] = []
var _clamp_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(SPIRAL_SIDES):
		var a: float = float(i) * TAU / float(SPIRAL_SIDES)
		pts.append(Vector2(TOWER_CENTER.x + cos(a) * 6.4, TOWER_CENTER.z + sin(a) * 6.4))
	return pts

func rebuild() -> void:
	_clear_generated()
	_stanchion_transforms.clear()
	_clamp_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF06Trim"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_twin_spiral_railings_and_20mm_sills(root)
	_build_twin_stair_lintel_crests(root)
	_build_six_porcelain_wall_lanterns(root)
	_build_salt_edge_and_boot_wear_cues(root)
	if variant_mode == 2:
		_build_foghorn_lock_salt_seal(root)

	_finalize_stanchion_multimesh(root)
	_finalize_clamp_multimesh(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF06Trim":
			remove_child(child)
			child.queue_free()

func _helix_pt(step_i: int, radius: float, base_y: float, phase_rad: float) -> Vector3:
	var a: float = phase_rad + float(step_i) * TAU / float(SPIRAL_SIDES)
	var y: float = base_y + (float(step_i) / float(SPIRAL_SIDES)) * RISE_PER_TURN
	return Vector3(TOWER_CENTER.x + cos(a) * radius, y, TOWER_CENTER.z + sin(a) * radius)

# ── 1. 内外双螺旋盐蚀铸铁护栏（MultiMesh >= 150 立柱 + 1.1m 互跨断口内弯黄铜扶手）+ 20mm 倒角挑沿 ─

func _build_twin_spiral_railings_and_20mm_sills(parent: Node3D) -> void:
	var rail_grp := Node3D.new()
	rail_grp.name = "TwinSpiralSaltIronRailings"
	parent.add_child(rail_grp)

	var sill_grp := Node3D.new()
	sill_grp.name = "Beveled20mmLimestoneSills"
	parent.add_child(sill_grp)

	var mat_iron := F06Materials.salt_cast_iron()
	var mat_brass := F06Materials.brass_lens_gear()
	var mat_sill := F06Materials.salt_limestone_sill()

	# 1a. 外螺旋悬挑步道（r=5.45m，5.5 圈共 88 段，y=0..22m；每 180° 互跨窗洞留 1.1m 断口）
	var outer_gaps: Dictionary = {24: true, 40: true, 56: true, 72: true}
	_build_helical_railing_and_coping(rail_grp, sill_grp, "OuterSpiral", 88, OUTER_SPIRAL_R, 0.0, 0.0, outer_gaps, mat_iron, mat_brass, mat_sill, true)

	# 1b. 内螺旋石坡护栏（r=2.65m，4 圈共 64 段，相差 180° 错位盘升，y=0..16m）
	var inner_gaps: Dictionary = {24: true, 40: true, 56: true}
	_build_helical_railing_and_coping(rail_grp, sill_grp, "InnerSpiral", 64, INNER_SPIRAL_R, 0.0, PI, inner_gaps, mat_iron, mat_brass, mat_sill, false)

	# 1c. 互跨拱窗 20mm 倒角盐渍石灰岩窗台（y=8m, 12m, 16m, 20m，位于内外双筒间 r=4.05m）
	for wy: float in [8.0, 12.0, 16.0, 20.0]:
		var wa: float = 0.0 if int(wy) % 8 == 0 else PI
		var wpos := Vector3(TOWER_CENTER.x + cos(wa) * 4.05, wy + 0.004, TOWER_CENTER.z + sin(wa) * 4.05)
		var sill := MeshInstance3D.new()
		sill.name = "CrossoverWindowSill_%d" % int(wy)
		sill.mesh = _build_beveled_coping_mesh(1.36, 0.42, 0.09, 0.020)
		sill.material_override = mat_sill
		sill.position = wpos
		sill.rotation.y = atan2(-sin(wa), cos(wa))
		sill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sill_grp.add_child(sill)

	# 1d. 顶层灯室环廊护栏（y=24.0m, r=4.85m, 16 边形闭合）
	for i in range(SPIRAL_SIDES):
		var a0: float = float(i) * TAU / float(SPIRAL_SIDES)
		var a1: float = float(i + 1) * TAU / float(SPIRAL_SIDES)
		var p0 := Vector3(TOWER_CENTER.x + cos(a0) * LANTERN_GALLERY_R, 24.0, TOWER_CENTER.z + sin(a0) * LANTERN_GALLERY_R)
		var p1 := Vector3(TOWER_CENTER.x + cos(a1) * LANTERN_GALLERY_R, 24.0, TOWER_CENTER.z + sin(a1) * LANTERN_GALLERY_R)
		var delta := p1 - p0
		var seg_len := delta.length()
		var dir := delta / seg_len
		var yaw := atan2(dir.x, dir.z)

		_stanchion_transforms.append(Transform3D(Basis.IDENTITY, p0 + Vector3(0.0, 0.54, 0.0)))
		var rail := _make_box_node("LanternGalRail_%02d" % i, Vector3(0.05, 0.045, maxf(0.2, seg_len - 0.06)), mat_iron)
		rail.position = (p0 + p1) * 0.5 + Vector3(0.0, 1.06, 0.0)
		rail.rotation.y = yaw
		rail_grp.add_child(rail)

		# 灯室环廊 20mm 倒角挑沿（两端内缩 0.04m 零 z-fighting）
		var c_len := maxf(0.2, seg_len - COPING_END_INSET * 2.0)
		var cop := MeshInstance3D.new()
		cop.name = "LanternCoping_%02d" % i
		cop.mesh = _build_beveled_coping_mesh(c_len, 0.26, 0.085, 0.020)
		cop.material_override = mat_sill
		cop.position = (p0 + p1) * 0.5 + Vector3(0.0, 0.004, 0.0)
		cop.rotation.y = yaw
		cop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sill_grp.add_child(cop)

func _build_helical_railing_and_coping(
	rail_grp: Node3D,
	sill_grp: Node3D,
	tag: String,
	seg_count: int,
	radius: float,
	base_y: float,
	phase_rad: float,
	gap_steps: Dictionary,
	mat_iron: Material,
	mat_brass: Material,
	mat_sill: Material,
	emit_coping: bool
) -> void:
	for i in range(seg_count):
		var p0 := _helix_pt(i, radius, base_y, phase_rad)
		var p1 := _helix_pt(i + 1, radius, base_y, phase_rad)
		var delta := p1 - p0
		var seg_len := delta.length()
		if seg_len < 0.25:
			continue
		var dir := delta / seg_len
		var horiz := Vector3(dir.x, 0.0, dir.z).normalized()
		var yaw := atan2(horiz.x, horiz.z)
		var pitch := -asin(clampf(dir.y, -0.95, 0.95))

		if emit_coping:
			var c_len := maxf(0.2, seg_len - COPING_END_INSET * 2.0)
			var cop := MeshInstance3D.new()
			cop.name = "%s_Coping_%02d" % [tag, i]
			cop.mesh = _build_beveled_coping_mesh(c_len, 0.26, 0.085, 0.020)
			cop.material_override = mat_sill
			cop.position = (p0 + p1) * 0.5 + Vector3(0.0, 0.004, 0.0)
			cop.rotation = Vector3(pitch, yaw, 0.0)
			cop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sill_grp.add_child(cop)

			var rad := Vector3(p0.x - TOWER_CENTER.x, 0.0, p0.z - TOWER_CENTER.z).normalized()
			var clamp_b := Basis(Vector3.UP, atan2(rad.x, rad.z)).scaled(Vector3(0.10, 0.096, 0.285))
			_clamp_transforms.append(Transform3D(clamp_b, p0 + Vector3(0.0, 0.052, 0.0)))

		if gap_steps.has(i):
			# 1.1m 互跨窗洞断口 + 内弯黄铜扶手
			var g_half: float = minf(CROSSOVER_GAP_WIDTH * 0.5, seg_len * 0.42)
			var mid_pt := (p0 + p1) * 0.5
			var inward := Vector3(TOWER_CENTER.x - mid_pt.x, 0.0, TOWER_CENTER.z - mid_pt.z).normalized()
			var in_yaw := atan2(inward.x, inward.z)
			for side_i: int in [0, 1]:
				var gp := mid_pt - dir * g_half if side_i == 0 else mid_pt + dir * g_half
				var post := _make_cyl_node("%s_GapPost_%02d_%d" % [tag, i, side_i], 0.044, 1.10, mat_iron)
				post.position = gp + Vector3(0.0, 0.55, 0.0)
				rail_grp.add_child(post)

				# 内弯黄铜扶手（向塔心/窗洞侧弯折 0.24m）
				var bend_arm := _make_box_node("%s_BrassBend_%02d_%d" % [tag, i, side_i], Vector3(0.036, 0.036, 0.24), mat_brass)
				bend_arm.position = gp + inward * 0.12 + Vector3(0.0, 1.00, 0.0)
				bend_arm.rotation.y = in_yaw
				rail_grp.add_child(bend_arm)

				var grip := _make_cyl_node("%s_BrassGrip_%02d_%d" % [tag, i, side_i], 0.024, 0.48, mat_brass)
				grip.position = gp + inward * 0.24 + Vector3(0.0, 0.78, 0.0)
				rail_grp.add_child(grip)
		else:
			# 每段 2 根立柱合批至 MultiMesh（外 84×2 + 内 61×1 + 顶 16 ≈ 245 根 >= 150）
			if emit_coping:
				for t_val: float in [0.20, 0.80]:
					_stanchion_transforms.append(Transform3D(Basis.IDENTITY, p0.lerp(p1, t_val) + Vector3(0.0, 0.54, 0.0)))
			else:
				_stanchion_transforms.append(Transform3D(Basis.IDENTITY, p0.lerp(p1, 0.50) + Vector3(0.0, 0.54, 0.0)))

			var r_len := maxf(0.18, seg_len - 0.06)
			var mid_r := (p0 + p1) * 0.5
			var top_bar := _make_box_node("%s_Top_%02d" % [tag, i], Vector3(0.046, 0.042, r_len), mat_iron)
			top_bar.position = mid_r + Vector3(0.0, 1.05, 0.0)
			top_bar.rotation = Vector3(pitch, yaw, 0.0)
			rail_grp.add_child(top_bar)

			var mid_bar := _make_box_node("%s_Mid_%02d" % [tag, i], Vector3(0.032, 0.032, r_len), mat_iron)
			mid_bar.position = mid_r + Vector3(0.0, 0.55, 0.0)
			mid_bar.rotation = Vector3(pitch, yaw, 0.0)
			rail_grp.add_child(mid_bar)

func _finalize_stanchion_multimesh(parent: Node3D) -> void:
	if _stanchion_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _stanchion_transforms.size()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.022
	cyl.bottom_radius = 0.030
	cyl.height = 1.06
	cyl.radial_segments = 8
	cyl.rings = 1
	mm.mesh = cyl
	for i in range(_stanchion_transforms.size()):
		mm.set_instance_transform(i, _stanchion_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TwinSpiralStanchions_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F06Materials.salt_cast_iron()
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
	mmi.material_override = F06Materials.salt_cast_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 2. 双梯独立门楣徽章（北门内螺旋勤务梯 / 南门外螺旋防浪梯） ───────────────────────────

func _build_twin_stair_lintel_crests(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "TwinStairLintelCrests"
	parent.add_child(grp)

	var mat_iron := F06Materials.salt_cast_iron()
	var mat_brass := F06Materials.brass_lens_gear()
	var mat_porcelain := F06Materials.porcelain_lantern()

	var crests: Array[Dictionary] = [
		{"name": "Crest_InnerSpiral_N", "pos": Vector3(8.0, 3.48, 1.92), "yaw": PI, "text": "INNER SPIRAL\nSERVICE STAIR"},
		{"name": "Crest_OuterSpiral_S", "pos": Vector3(8.0, 3.48, 14.08), "yaw": 0.0, "text": "OUTER SPIRAL\nSEA GALLERY"},
	]
	for cr in crests:
		var h := Node3D.new()
		h.name = str(cr["name"])
		h.position = cr["pos"]
		h.rotation.y = float(cr["yaw"])
		grp.add_child(h)

		var ring := _make_cyl_node("BrassCrestRing", 0.42, 0.05, mat_brass)
		ring.rotation.x = PI * 0.5
		h.add_child(ring)

		var disc := _make_cyl_node("PorcelainCrestFace", 0.36, 0.03, mat_porcelain)
		disc.rotation.x = PI * 0.5
		disc.position = Vector3(0.0, 0.0, 0.02)
		h.add_child(disc)

		var bar := _make_box_node("IronMountBar", Vector3(1.10, 0.10, 0.04), mat_iron)
		bar.position = Vector3(0.0, 0.0, -0.02)
		h.add_child(bar)

		var lbl := Label3D.new()
		lbl.name = "CrestLabel"
		lbl.text = str(cr["text"])
		lbl.pixel_size = 0.0024
		lbl.font_size = 24
		lbl.modulate = Color(0.10, 0.15, 0.22)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.042)
		h.add_child(lbl)

# ── 3. 6 处白釉壁灯灯座（内外双螺旋错层排布，零阴影） ───────────────────────────────────

func _build_six_porcelain_wall_lanterns(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainWallLanterns_6x"
	parent.add_child(grp)

	var mat_iron := F06Materials.salt_cast_iron()
	var mat_brass := F06Materials.brass_lens_gear()
	var mat_porcelain := F06Materials.porcelain_lantern()
	var mat_glass := F06Materials.fresnel_glass()

	for i in range(6):
		var a: float = float(i) * (TAU / 6.0) + 0.52
		var ly: float = 2.4 + float(i) * 4.0
		var r_wall: float = 4.25 if (i % 2 == 0) else 5.85
		var pos := Vector3(TOWER_CENTER.x + cos(a) * r_wall, ly, TOWER_CENTER.z + sin(a) * r_wall)
		var inward := Vector3(-cos(a), 0.0, -sin(a)).normalized()

		var fx := Node3D.new()
		fx.name = "PorcelainLantern_%02d" % (i + 1)
		fx.position = pos
		fx.rotation.y = atan2(inward.x, inward.z)
		grp.add_child(fx)

		var plate := _make_cyl_node("SaltIronPlate", 0.12, 0.04, mat_iron)
		plate.rotation.x = PI * 0.5
		plate.position = Vector3(0.0, 0.0, -0.26)
		fx.add_child(plate)

		var arm := _make_box_node("BracketArm", Vector3(0.036, 0.036, 0.28), mat_iron)
		arm.position = Vector3(0.0, 0.12, -0.12)
		fx.add_child(arm)

		var shade := _make_cyl_node("WhitePorcelainShade", 0.16, 0.06, mat_porcelain)
		shade.position = Vector3(0.0, 0.12, 0.0)
		fx.add_child(shade)

		var globe := _make_cyl_node("FresnelGlobe", 0.095, 0.22, mat_glass)
		globe.position = Vector3(0.0, -0.02, 0.0)
		fx.add_child(globe)

		var cup := _make_cyl_node("BrassSocket", 0.08, 0.05, mat_brass)
		cup.position = Vector3(0.0, -0.15, 0.0)
		fx.add_child(cup)

# ── 4. 自然海盐白霜勾边与海靴磨带（0.5 秒无黄漆路标） ──────────────────────────────────

func _build_salt_edge_and_boot_wear_cues(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SeaSaltFrostAndBootWear"
	parent.add_child(grp)

	var mat_salt := F06Materials.sea_salt_crust()
	var mat_wear := F06Materials.salt_limestone_sill()

	# 沿外螺旋 4 处互跨跃点铺设自然海盐白霜勾边与海靴磨白踩带
	for step_i: int in [24, 40, 56, 72]:
		var pt := _helix_pt(step_i, OUTER_SPIRAL_R - 0.55, 0.0, 0.0)
		var a: float = float(step_i) * TAU / float(SPIRAL_SIDES)
		var wear := _make_box_node("BootWear_%02d" % step_i, Vector3(0.75, 0.008, 1.35), mat_wear)
		wear.position = pt + Vector3(0.0, 0.008, 0.0)
		wear.rotation.y = atan2(-cos(a), -sin(a))
		grp.add_child(wear)

		var salt_trim := _make_box_node("SaltFrostTrim_%02d" % step_i, Vector3(0.14, 0.014, 1.25), mat_salt)
		salt_trim.position = _helix_pt(step_i, OUTER_SPIRAL_R - 0.18, 0.0, 0.0) + Vector3(0.0, 0.012, 0.0)
		salt_trim.rotation.y = atan2(-sin(a), cos(a))
		grp.add_child(salt_trim)

# ── 5. 变体 C（C_FogHornLock）专属：石缝大面积湿咸白盐霜析出并封堵底层石门框 ──────────────

func _build_foghorn_lock_salt_seal(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FogHornLockSaltCrustSeal"
	parent.add_child(grp)

	var mat_salt := F06Materials.sea_salt_crust()
	var mat_stone := F06Materials.wet_granite_step()

	# 沿外筒 16 边形低中位石缝（y=1.2m / 4.8m / 8.4m）大面积析出湿咸白盐霜带（端头内缩零 z-fighting）
	for band_y: float in [1.2, 4.8, 8.4]:
		for i in range(SPIRAL_SIDES):
			var a0: float = float(i) * TAU / float(SPIRAL_SIDES)
			var a1: float = float(i + 1) * TAU / float(SPIRAL_SIDES)
			var r_s: float = 5.98
			var p0 := Vector3(TOWER_CENTER.x + cos(a0) * r_s, band_y, TOWER_CENTER.z + sin(a0) * r_s)
			var p1 := Vector3(TOWER_CENTER.x + cos(a1) * r_s, band_y, TOWER_CENTER.z + sin(a1) * r_s)
			var delta := p1 - p0
			var seg_len := maxf(0.2, delta.length() - COPING_END_INSET * 2.0)
			var dir := delta.normalized()
			var frost := _make_box_node("SeamSaltFrost_%d_%02d" % [int(band_y), i], Vector3(0.05, 0.55, seg_len), mat_salt)
			frost.position = (p0 + p1) * 0.5
			frost.rotation.y = atan2(dir.x, dir.z)
			grp.add_child(frost)

	# 底层南北两处 E0 石门框被厚白盐霜结块完全封堵胶死（公理 S-06 / H5 邪道代价物理表象）
	for door_z: float in [2.05, 13.95]:
		var dtag := "North" if door_z < 8.0 else "South"
		var seal_core := _make_box_node("SaltSealedDoor_" + dtag, Vector3(2.35, 3.15, 0.32), mat_salt)
		seal_core.position = Vector3(8.0, 1.58, door_z)
		grp.add_child(seal_core)

		var crust_lip := _make_box_node("SaltCrustJam_" + dtag, Vector3(2.65, 0.55, 0.44), mat_stone)
		crust_lip.position = Vector3(8.0, 0.28, door_z)
		grp.add_child(crust_lip)

# ── 程序化 20mm 45° 倒角挑沿与几何辅助 ────────────────────────────────────────────────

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
