@tool
class_name F02TrimAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒 (S10-08，12x28x12m)
## 5 层拉丝黄铜深门套框、18mm 45° 倒角浅橡木/黄铜平层门槛、门楣琥珀前兆指示灯盒、
## MultiMesh 护栏立柱与门框铆钉、白瓷/倒序错乱铜楼层牌、6 处煤气壁灯与井口扇形踩痕。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F02Materials）。

const F02Materials := preload("res://levels/liminal_64/batch_01/f02/F02Materials.gd")

@export_enum("A_Canonical", "B_ClockLockedStair", "C_ReversedLiminal") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

const FLOOR_ELEVATIONS: Array[float] = [0.0, 4.0, 8.0, 12.0, 16.0]
const ALL_LEVEL_ELEVATIONS: Array[float] = [-4.0, 0.0, 4.0, 8.0, 12.0, 16.0]
const SHAFT_CENTERS_X: Array[float] = [4.0, 8.0]  # 左上行井道 x=4.0，右下行井道 x=8.0
const SHAFT_NORTH_Z: float = 3.72
const SHAFT_SOUTH_Z: float = 8.28
const DOOR_WIDTH: float = 2.0
const DOOR_HEIGHT: float = 2.55
const GAP_WIDTH: float = 1.10  # 井口对称 1.1m 破口

var _stanchion_transforms: Array[Transform3D] = []
var _rivet_transforms: Array[Transform3D] = []
var _cached_threshold_mesh: ArrayMesh
var _cached_fan_scuff_mesh: ArrayMesh

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(12.0, 0.0),
		Vector2(12.0, 12.0),
		Vector2(0.0, 12.0),
	])

func rebuild() -> void:
	_clear_generated()
	_stanchion_transforms.clear()
	_rivet_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF02Trim"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_five_floor_brass_portals_and_thresholds(root)
	_build_shaft_railings_and_corner_guards(root)
	_build_porcelain_floor_plaques(root)
	_build_six_lobby_gas_wall_sconces(root)
	_build_landing_fan_scuffs(root)

	_finalize_stanchion_multimesh(root)
	_finalize_rivet_multimesh(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF02Trim":
			remove_child(child)
			child.queue_free()

# ── 1. 5 层拉丝黄铜深门套框 + 18mm 45° 倒角浅橡木/黄铜平层门槛 + 门楣琥珀前兆灯盒 ─────────

func _build_five_floor_brass_portals_and_thresholds(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BrassDoorPortalsAndThresholds"
	parent.add_child(grp)

	var mat_brass := F02Materials.brushed_brass()
	var mat_iron := F02Materials.shaft_cast_iron()
	var mat_oak := F02Materials.light_oak()
	var mat_amber := F02Materials.indicator_amber()
	if _cached_threshold_mesh == null:
		_cached_threshold_mesh = _build_beveled_threshold_mesh(DOOR_WIDTH + 0.08, 0.28, 0.044, 0.018)

	for floor_idx in range(FLOOR_ELEVATIONS.size()):
		var y := FLOOR_ELEVATIONS[floor_idx]
		for face_idx in [0, 1]:
			var is_north: bool = (face_idx == 0)
			var face_z: float = SHAFT_NORTH_Z if is_north else SHAFT_SOUTH_Z
			var outward_sign: float = -1.0 if is_north else 1.0  # 朝向候梯厅方向
			var face_tag := "N" if is_north else "S"

			for shaft_idx in range(SHAFT_CENTERS_X.size()):
				var cx := SHAFT_CENTERS_X[shaft_idx]
				var shaft_tag := "Up" if shaft_idx == 0 else "Dn"
				var portal := Node3D.new()
				portal.name = "Portal_E%d_%s_%s" % [floor_idx, face_tag, shaft_tag]
				portal.position = Vector3(cx, y, face_z)
				grp.add_child(portal)

				# 1a. 深拉丝黄铜门套框（左右立框 + 顶过梁，纵深 0.34m，顶梁两端内缩 0.005m 零 z-fighting）
				var jamb_w := 0.13
				var jamb_d := 0.34
				var half_open := DOOR_WIDTH * 0.5
				var left_jamb := _make_box_node("BrassJamb_L", Vector3(jamb_w, DOOR_HEIGHT, jamb_d), mat_brass)
				left_jamb.position = Vector3(-(half_open + jamb_w * 0.5), DOOR_HEIGHT * 0.5, 0.0)
				portal.add_child(left_jamb)

				var right_jamb := _make_box_node("BrassJamb_R", Vector3(jamb_w, DOOR_HEIGHT, jamb_d), mat_brass)
				right_jamb.position = Vector3(half_open + jamb_w * 0.5, DOOR_HEIGHT * 0.5, 0.0)
				portal.add_child(right_jamb)

				var header_w := DOOR_WIDTH + jamb_w * 2.0 + 0.06
				var header := _make_box_node("BrassHeader", Vector3(header_w, 0.16, jamb_d + 0.02), mat_brass)
				header.position = Vector3(0.0, DOOR_HEIGHT + 0.082, 0.0)
				portal.add_child(header)

				# 内侧铸铁防夹深套内衬（避让 0.008m 绝不共面）
				var inner_lintel := _make_box_node("IronRevealTop", Vector3(DOOR_WIDTH - 0.01, 0.05, jamb_d - 0.04), mat_iron)
				inner_lintel.position = Vector3(0.0, DOOR_HEIGHT - 0.028, 0.0)
				portal.add_child(inner_lintel)

				# 1b. 18mm 45° 倒角浅橡木门槛 + 临井拉丝黄铜亮线踏缘（抬高 4mm 脱离地板共面）
				var thresh_oak := MeshInstance3D.new()
				thresh_oak.name = "BeveledOakThreshold"
				thresh_oak.mesh = _cached_threshold_mesh
				thresh_oak.material_override = mat_oak
				thresh_oak.position = Vector3(0.0, 0.004, outward_sign * 0.06)
				thresh_oak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				portal.add_child(thresh_oak)

				var brass_nosing := _make_box_node("BrassLevelingLip", Vector3(DOOR_WIDTH + 0.04, 0.032, 0.045), mat_brass)
				brass_nosing.position = Vector3(0.0, 0.022, -outward_sign * 0.115)
				portal.add_child(brass_nosing)

				# 1c. 门楣琥珀前兆指示灯盒（0.45s 步进前频闪提示）
				var ind_z := outward_sign * (jamb_d * 0.5 + 0.055)
				var ind_box := _make_box_node("TelegraphHousing", Vector3(0.42, 0.14, 0.10), mat_iron)
				ind_box.position = Vector3(0.0, DOOR_HEIGHT + 0.25, ind_z)
				portal.add_child(ind_box)

				var ind_bezel := _make_box_node("TelegraphBezel", Vector3(0.36, 0.10, 0.03), mat_brass)
				ind_bezel.position = Vector3(0.0, DOOR_HEIGHT + 0.25, ind_z + outward_sign * 0.045)
				portal.add_child(ind_bezel)

				var ind_lens := _make_box_node("AmberTelegraphLens", Vector3(0.28, 0.065, 0.025), mat_amber)
				ind_lens.position = Vector3(0.0, DOOR_HEIGHT + 0.25, ind_z + outward_sign * 0.062)
				portal.add_child(ind_lens)

				# 变体 B（CLK_LOCK 锁死态）：门楣加装铸铁机械平层锁栓横杆
				if variant_mode == 1:
					var lock_bar := _make_box_node("ClockLockBolt", Vector3(0.68, 0.045, 0.045), mat_iron)
					lock_bar.position = Vector3(0.0, DOOR_HEIGHT + 0.16, ind_z + outward_sign * 0.02)
					portal.add_child(lock_bar)

				# 收集门框黄铜铆钉到 MultiMesh（每扇门 12 颗 × 20 扇门 = 240 颗铆钉）
				var rivet_z := face_z + outward_sign * (jamb_d * 0.5 + 0.014)
				for ry: float in [0.45, 1.05, 1.65, 2.25]:
					_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(cx - (half_open + jamb_w * 0.5), y + ry, rivet_z)))
					_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(cx + (half_open + jamb_w * 0.5), y + ry, rivet_z)))
				for rx: float in [-0.85, -0.28, 0.28, 0.85]:
					_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(cx + rx, y + DOOR_HEIGHT + 0.082, rivet_z + outward_sign * 0.01)))

# ── 2. 井道护栏（MultiMesh 立柱合批 + 井口对称 1.1m 破口 + 磨亮黄铜/铸铁护角） ──────────

func _build_shaft_railings_and_corner_guards(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ShaftRailingsAndCornerGuards"
	parent.add_child(grp)

	var mat_iron := F02Materials.shaft_cast_iron()
	var mat_brass := F02Materials.brushed_brass()

	for lvl_idx in range(ALL_LEVEL_ELEVATIONS.size()):
		var y := ALL_LEVEL_ELEVATIONS[lvl_idx]
		var tag := "Em1" if lvl_idx == 0 else "E%d" % (lvl_idx - 1)
		var lvl_node := Node3D.new()
		lvl_node.name = "Railing_" + tag
		grp.add_child(lvl_node)

		# 东西侧井道护栏（整段封闭，保护侧廊）
		_add_railing_seg(lvl_node, tag + "_W", Vector3(2.68, y, 3.55), Vector3(2.68, y, 8.45), mat_iron)
		_add_railing_seg(lvl_node, tag + "_E", Vector3(9.32, y, 3.55), Vector3(9.32, y, 8.45), mat_iron)

		# 南北井口护栏：在 x=4.0 与 x=8.0 处严格对称留出 1.1m 破口（[3.45..4.55] 与 [7.45..8.55]）
		for face_z: float in [3.50, 8.50]:
			var ftag := "N" if face_z < 6.0 else "S"
			var half_gap := GAP_WIDTH * 0.5  # 0.55m
			# 左侧护栏段 x=2.72 .. 3.45
			_add_railing_seg(lvl_node, "%s_%s_L" % [tag, ftag], Vector3(2.72, y, face_z), Vector3(4.0 - half_gap, y, face_z), mat_iron)
			# 中隔护栏段 x=4.55 .. 7.45（护住中央 6.0m 中隔墙）
			_add_railing_seg(lvl_node, "%s_%s_M" % [tag, ftag], Vector3(4.0 + half_gap, y, face_z), Vector3(8.0 - half_gap, y, face_z), mat_iron)
			# 右侧护栏段 x=8.55 .. 9.28
			_add_railing_seg(lvl_node, "%s_%s_R" % [tag, ftag], Vector3(8.0 + half_gap, y, face_z), Vector3(9.28, y, face_z), mat_iron)

			# 1.1m 破口两侧加装铸铁护角立柱 + 磨亮黄铜防撞护角（0.5 秒无黄漆路标）
			for cx in SHAFT_CENTERS_X:
				for side: float in [-1.0, 1.0]:
					var gx: float = cx + side * half_gap
					var guard := _make_cyl_node("%s_%s_Guard_%d_%d" % [tag, ftag, int(cx), int(side + 1)], 0.052, 1.12, mat_iron)
					guard.position = Vector3(gx, y + 0.56, face_z)
					lvl_node.add_child(guard)

					var brass_cap := _make_cyl_node("%s_%s_BrassCap_%d_%d" % [tag, ftag, int(cx), int(side + 1)], 0.058, 0.16, mat_brass)
					brass_cap.position = Vector3(gx, y + 1.04, face_z)
					lvl_node.add_child(brass_cap)

func _add_railing_seg(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_iron: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	if full_len < 0.2:
		return
	var dir := delta / full_len
	var p0 := a + dir * 0.02
	var p1 := b - dir * 0.02
	var length := (p1 - p0).length()
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(dir.x, dir.z)

	# 收集立柱到 MultiMesh（间隔 <= 0.85m，全 6 层共约 150+ 根立柱）
	var count := maxi(2, int(ceil(length / 0.85)) + 1)
	for i in range(count):
		var t := float(i) / float(count - 1)
		var pt := p0.lerp(p1, t)
		_stanchion_transforms.append(Transform3D(Basis.IDENTITY, pt + Vector3(0.0, 0.52, 0.0)))

	var top_rail := _make_box_node(seg_name + "_Top", Vector3(0.054, 0.044, length), mat_iron)
	top_rail.position = mid + Vector3(0.0, 1.04, 0.0)
	top_rail.rotation.y = yaw
	parent.add_child(top_rail)

	var mid_rail := _make_box_node(seg_name + "_Mid", Vector3(0.034, 0.034, length), mat_iron)
	mid_rail.position = mid + Vector3(0.0, 0.56, 0.0)
	mid_rail.rotation.y = yaw
	parent.add_child(mid_rail)

	var kick := _make_box_node(seg_name + "_Kick", Vector3(0.026, 0.12, length), mat_iron)
	kick.position = mid + Vector3(0.0, 0.064, 0.0)
	kick.rotation.y = yaw
	parent.add_child(kick)

func _finalize_stanchion_multimesh(parent: Node3D) -> void:
	if _stanchion_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _stanchion_transforms.size()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.024
	cyl.bottom_radius = 0.032
	cyl.height = 1.04
	cyl.radial_segments = 8
	cyl.rings = 1
	mm.mesh = cyl
	for i in range(_stanchion_transforms.size()):
		mm.set_instance_transform(i, _stanchion_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ShaftRailingStanchions_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F02Materials.shaft_cast_iron()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _finalize_rivet_multimesh(parent: Node3D) -> void:
	if _rivet_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _rivet_transforms.size()
	var sph := SphereMesh.new()
	sph.radius = 0.016
	sph.height = 0.024
	sph.radial_segments = 6
	sph.rings = 4
	mm.mesh = sph
	for i in range(_rivet_transforms.size()):
		mm.set_instance_transform(i, _rivet_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "DoorFrameRivets_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F02Materials.brushed_brass()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 3. 1900 白瓷楼层编号牌（E-1 / 0 / I / II / III / IV，变体 C 倒序错乱铜牌） ────────────

func _build_porcelain_floor_plaques(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FloorNumberPlaques"
	parent.add_child(grp)

	var normal_labels: Array[String] = ["E-1", "0", "I", "II", "III", "IV"]
	var reversed_labels: Array[String] = ["IV", "III", "II", "I", "0", "E-1"]
	var is_reversed: bool = (variant_mode == 2)

	var mat_frame := F02Materials.shaft_cast_iron()
	var mat_face := F02Materials.brushed_brass() if is_reversed else F02Materials.porcelain_plaque()
	var text_color := Color(0.14, 0.10, 0.06) if is_reversed else Color(0.09, 0.15, 0.22)

	for i in range(ALL_LEVEL_ELEVATIONS.size()):
		var y := ALL_LEVEL_ELEVATIONS[i]
		var num_text := reversed_labels[i] if is_reversed else normal_labels[i]
		var sub_text := "REVERSED" if is_reversed else ("PIT" if i == 0 else "FLOOR")

		# 每层在中央井壁南北两面各装 1 块楼层编号牌（x=6.0, z=3.58 / 8.42）
		for face_idx in [0, 1]:
			var is_north: bool = (face_idx == 0)
			var pos := Vector3(6.0, y + 2.15, 3.58 if is_north else 8.42)
			var yaw := PI if is_north else 0.0

			var holder := Node3D.new()
			holder.name = "FloorPlaque_%d_%s" % [i, "N" if is_north else "S"]
			holder.position = pos
			holder.rotation.y = yaw
			if is_reversed:
				holder.rotation.z = 0.06 if (i % 2 == 0) else -0.05  # 变体 C 轻微歪斜的错乱铜牌
			grp.add_child(holder)

			var frame := _make_box_node("Frame", Vector3(0.56, 0.42, 0.028), mat_frame)
			holder.add_child(frame)

			var face := _make_box_node("PlateFace", Vector3(0.48, 0.34, 0.018), mat_face)
			face.position = Vector3(0.0, 0.0, 0.016)
			holder.add_child(face)

			var lbl := Label3D.new()
			lbl.name = "NumLabel"
			lbl.text = "%s\n%s" % [num_text, sub_text]
			lbl.pixel_size = 0.0032
			lbl.font_size = 34
			lbl.modulate = text_color
			lbl.outline_size = 0
			lbl.shaded = false
			lbl.position = Vector3(0.0, 0.0, 0.029)
			holder.add_child(lbl)

# ── 4. 6 处候梯厅煤气壁灯铸铁灯座与暖玻璃罩（每层 1 处，零阴影） ────────────────────────

func _build_six_lobby_gas_wall_sconces(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "LobbyGasWallSconces_6x"
	parent.add_child(grp)

	var mat_iron := F02Materials.shaft_cast_iron()
	var mat_brass := F02Materials.brushed_brass()
	var mat_glass := F02Materials.gas_lamp_lens()
	var mat_wick := F02Materials.indicator_amber()

	var lamp_specs: Array[Dictionary] = [
		{"name": "Sconce_Em1_W", "pos": Vector3(0.75, -1.35, 2.0), "yaw": PI * 0.5},
		{"name": "Sconce_E0_N", "pos": Vector3(11.25, 2.65, 2.0), "yaw": -PI * 0.5},
		{"name": "Sconce_E1_S", "pos": Vector3(0.75, 6.65, 10.0), "yaw": PI * 0.5},
		{"name": "Sconce_E2_N", "pos": Vector3(11.25, 10.65, 2.0), "yaw": -PI * 0.5},
		{"name": "Sconce_E3_S", "pos": Vector3(0.75, 14.65, 10.0), "yaw": PI * 0.5},
		{"name": "Sconce_E4_N", "pos": Vector3(11.25, 18.65, 2.0), "yaw": -PI * 0.5},
	]

	for sp in lamp_specs:
		var fixture := Node3D.new()
		fixture.name = str(sp["name"])
		fixture.position = sp["pos"]
		fixture.rotation.y = float(sp["yaw"])
		grp.add_child(fixture)

		var plate := _make_cyl_node("WallPlate", 0.13, 0.04, mat_iron)
		plate.rotation.x = PI * 0.5
		plate.position = Vector3(0.0, -0.06, -0.34)
		fixture.add_child(plate)

		var arm := _make_box_node("BracketArm", Vector3(0.038, 0.042, 0.36), mat_iron)
		arm.position = Vector3(0.0, -0.06, -0.15)
		fixture.add_child(arm)

		var strut := _make_box_node("BracketStrut", Vector3(0.028, 0.028, 0.30), mat_iron)
		strut.position = Vector3(0.0, -0.18, -0.22)
		strut.rotation.x = -0.58
		fixture.add_child(strut)

		var cup := _make_cyl_node("BrassCup", 0.085, 0.055, mat_brass)
		cup.position = Vector3(0.0, -0.04, 0.0)
		fixture.add_child(cup)

		var globe := _make_cyl_node("WarmGlassGlobe", 0.105, 0.25, mat_glass)
		globe.position = Vector3(0.0, 0.11, 0.0)
		fixture.add_child(globe)

		var wick := _make_cyl_node("GasWick", 0.036, 0.095, mat_wick)
		wick.position = Vector3(0.0, 0.10, 0.0)
		fixture.add_child(wick)

		var hood := _make_cyl_node("IronHood", 0.14, 0.055, mat_iron)
		hood.position = Vector3(0.0, 0.27, 0.0)
		fixture.add_child(hood)

		var finial := _make_cyl_node("BrassFinial", 0.028, 0.075, mat_brass)
		finial.position = Vector3(0.0, 0.33, 0.0)
		fixture.add_child(finial)

# ── 5. 井口扇形磨损踩痕（无黄漆自然踏痕，变体 C 叠加泥木湿痕） ─────────────────────────

func _build_landing_fan_scuffs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "LandingFanScuffs"
	parent.add_child(grp)

	if _cached_fan_scuff_mesh == null:
		_cached_fan_scuff_mesh = _build_fan_scuff_mesh(0.65, 1.35, 10)

	var mat_scuff := F02Materials.liminal_mud_wood() if variant_mode == 2 else F02Materials.light_oak()
	for floor_idx in range(FLOOR_ELEVATIONS.size()):
		var y := FLOOR_ELEVATIONS[floor_idx]
		for face_idx in [0, 1]:
			var is_north: bool = (face_idx == 0)
			var z_base := 3.35 if is_north else 8.65
			var yaw := PI if is_north else 0.0
			for shaft_idx in range(SHAFT_CENTERS_X.size()):
				var cx := SHAFT_CENTERS_X[shaft_idx]
				var fan := MeshInstance3D.new()
				fan.name = "FanScuff_E%d_%s_%d" % [floor_idx, "N" if is_north else "S", shaft_idx]
				fan.mesh = _cached_fan_scuff_mesh
				fan.material_override = mat_scuff
				fan.position = Vector3(cx, y + 0.008, z_base)
				fan.rotation.y = yaw
				fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				grp.add_child(fan)

# ── 程序化倒角与扇形几何体生成 ──────────────────────────────────────────────────────

func _build_beveled_threshold_mesh(length: float, depth: float, height: float, bevel: float) -> ArrayMesh:
	var hl := length * 0.5
	var hd := depth * 0.5
	var b := minf(bevel, minf(hd * 0.45, height * 0.65))
	# 截面位于 YZ 平面，沿 X 轴挤出（门洞宽度沿 X 轴）
	var profile: Array[Vector2] = [
		Vector2(-hd, 0.0),
		Vector2(hd, 0.0),
		Vector2(hd, height - b),
		Vector2(hd - b, height),
		Vector2(-hd + b, height),
		Vector2(-hd, height - b),
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for i in range(n):
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n]
		var v0 := Vector3(-hl, p0.y, p0.x)
		var v1 := Vector3(-hl, p1.y, p1.x)
		var v2 := Vector3(hl, p1.y, p1.x)
		var v3 := Vector3(hl, p0.y, p0.x)
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(v2)
		st.add_vertex(v0)
		st.add_vertex(v2)
		st.add_vertex(v3)

	var c_l := Vector3(-hl, height * 0.5, 0.0)
	var c_r := Vector3(hl, height * 0.5, 0.0)
	for i in range(n):
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n]
		st.add_vertex(c_r)
		st.add_vertex(Vector3(hl, p1.y, p1.x))
		st.add_vertex(Vector3(hl, p0.y, p0.x))
		st.add_vertex(c_l)
		st.add_vertex(Vector3(-hl, p0.y, p0.x))
		st.add_vertex(Vector3(-hl, p1.y, p1.x))

	st.generate_normals()
	return st.commit()

func _build_fan_scuff_mesh(inner_r: float, outer_r: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := PI * 0.68
	var a_start := -span * 0.5
	for i in range(segs):
		var a0 := a_start + span * (float(i) / float(segs))
		var a1 := a_start + span * (float(i + 1) / float(segs))
		var p0 := Vector3(sin(a0) * inner_r, 0.0, cos(a0) * inner_r)
		var p1 := Vector3(sin(a1) * inner_r, 0.0, cos(a1) * inner_r)
		var p2 := Vector3(sin(a1) * outer_r, 0.0, cos(a1) * outer_r)
		var p3 := Vector3(sin(a0) * outer_r, 0.0, cos(a0) * outer_r)
		st.add_vertex(p0)
		st.add_vertex(p2)
		st.add_vertex(p1)
		st.add_vertex(p0)
		st.add_vertex(p3)
		st.add_vertex(p2)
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
