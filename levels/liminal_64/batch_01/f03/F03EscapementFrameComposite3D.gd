@tool
class_name F03EscapementFrameComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室（S06-10，16×32×16m）核心机械骨架复合体：
## 1) 4 根 14m 铆接工字钢大梁 + 丹尼森双三脚重力擒纵 A 字机床架 + 红白螺旋条纹外露万向传动轴
## 2) 顶部 +24m 鸣钟铜钟架（巨型青铜塔钟钟体 + 击锤拉杆连杆）
## 3) 巨型齿轮外包独立静态安全笼护栏 + MultiMesh 铆钉与次级齿轮齿牙 (>= 150 实例)
## 4) 底部 E-1(-4m)..+12m 巨型长摆锤（黄铜圆饼 + 钢摆杆 + 摆杆护笼 + 摆坑白瓷刻度弧板）

const F03Mat := preload("res://levels/liminal_64/batch_01/f03/F03Materials.gd")

@export_group("Clockwork State")
@export_range(-12.0, 12.0, 0.5) var pendulum_angle_deg: float = 4.5:
	set(v):
		pendulum_angle_deg = clampf(v, -12.0, 12.0)
		mesh_changed()

@export var tower_center_xz: Vector2 = Vector2(8.0, 8.0):
	set(v):
		tower_center_xz = v
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [tower_center_xz, pendulum_angle_deg]

func plan_outline() -> PackedVector2Array:
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y
	return PackedVector2Array([
		to_plan(Vector3(cx - 7.0, 0.0, cz - 7.0)),
		to_plan(Vector3(cx + 7.0, 0.0, cz - 7.0)),
		to_plan(Vector3(cx + 7.0, 0.0, cz + 7.0)),
		to_plan(Vector3(cx - 7.0, 0.0, cz + 7.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F03Mat.wrought_iron(),
		"steel": F03Mat.machined_steel(),
		"brass": F03Mat.polished_brass(),
		"stone": F03Mat.limestone_ashlar(),
		"lead": F03Mat.weight_lead(),
		"porcelain": F03Mat.porcelain_scale(),
		"stripe_red": F03Mat.gas_lantern_lens(),
	}

	_build_main_ibeam_girders(mats)
	_build_denison_escapement_frame(mats)
	_build_spiral_drive_shafts(mats)
	_build_top_belfry_chime(mats)
	_build_gear_safety_cage(mats)
	_build_rivets_and_secondary_teeth_multimesh(mats)
	_build_pendulum_and_pit_scale(mats)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(node_name: String, parent: Node3D = null) -> Node3D:
	var g := Node3D.new()
	g.name = node_name
	if parent == null:
		g.set_meta(GENERATED_META, true)
		add_child(g)
	else:
		parent.add_child(g)
	return g

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 18, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = radial_segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_torus(parent: Node3D, node_name: String, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 24
	tm.ring_segments = 10
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

# ── 1. Four 14m Riveted Wrought-Iron I-Beam Primary Girders ──────────────────

func _build_main_ibeam_girders(mats: Dictionary) -> void:
	var grp := _make_group("PrimaryIBeamGirders")
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y

	# Two 14m E-W girders at y = +8.4m (z = cz - 2.8, cz + 2.8)
	for side_i in range(2):
		var gz := cz + (-2.8 if side_i == 0 else 2.8)
		var b := _make_group("Girder_EW_%s" % ("N" if side_i == 0 else "S"), grp)
		b.position = Vector3(cx, 8.4, gz)
		_add_box(b, "Web", Vector3(14.0, 0.64, 0.16), Vector3.ZERO, mats["iron"])
		_add_box(b, "TopFlange", Vector3(14.0, 0.12, 0.48), Vector3(0.0, 0.34, 0.0), mats["iron"])
		_add_box(b, "BotFlange", Vector3(14.0, 0.12, 0.48), Vector3(0.0, -0.34, 0.0), mats["iron"])
		for st_i in range(7):
			var sx := -6.0 + float(st_i) * 2.0
			_add_box(b, "Stiffener_%d" % st_i, Vector3(0.10, 0.60, 0.44), Vector3(sx, 0.0, 0.0), mats["iron"], Vector3.ZERO, false)
		# Limestone ashlar wall pockets anchoring girder into 1.0m stone tower wall
		_add_box(b, "WallShoe_W", Vector3(0.70, 0.96, 0.72), Vector3(-6.85, 0.0, 0.0), mats["stone"])
		_add_box(b, "WallShoe_E", Vector3(0.70, 0.96, 0.72), Vector3(6.85, 0.0, 0.0), mats["stone"])

	# Two 14m N-S girders at y = +12.4m (x = cx - 2.8, cx + 2.8)
	for side_i in range(2):
		var gx := cx + (-2.8 if side_i == 0 else 2.8)
		var b := _make_group("Girder_NS_%s" % ("W" if side_i == 0 else "E"), grp)
		b.position = Vector3(gx, 12.4, cz)
		_add_box(b, "Web", Vector3(0.16, 0.64, 14.0), Vector3.ZERO, mats["iron"])
		_add_box(b, "TopFlange", Vector3(0.48, 0.12, 14.0), Vector3(0.0, 0.34, 0.0), mats["iron"])
		_add_box(b, "BotFlange", Vector3(0.48, 0.12, 14.0), Vector3(0.0, -0.34, 0.0), mats["iron"])
		for st_i in range(7):
			var sz := -6.0 + float(st_i) * 2.0
			_add_box(b, "Stiffener_%d" % st_i, Vector3(0.44, 0.60, 0.10), Vector3(0.0, 0.0, sz), mats["iron"], Vector3.ZERO, false)
		_add_box(b, "WallShoe_N", Vector3(0.72, 0.96, 0.70), Vector3(0.0, 0.0, -6.85), mats["stone"])
		_add_box(b, "WallShoe_S", Vector3(0.72, 0.96, 0.70), Vector3(0.0, 0.0, 6.85), mats["stone"])

# ── 2. Denison Double Three-Legged Gravity Escapement A-Frame (+8..+20m) ────

func _build_denison_escapement_frame(mats: Dictionary) -> void:
	var grp := _make_group("DenisonEscapementFrame")
	grp.position = Vector3(tower_center_xz.x, 8.8, tower_center_xz.y)

	# Heavy cast-iron A-frame legs (N & S pairs rising from y=8.8 to y=18.2, local 0.0..9.4)
	for z_sign: float in [-1.0, 1.0]:
		var fz := z_sign * 2.65
		var tag := "N" if z_sign < 0.0 else "S"
		_add_box(grp, "AFrameLeg_%s_W" % tag, Vector3(0.36, 9.6, 0.38),
			Vector3(-1.85, 4.7, fz), mats["iron"], Vector3(0.0, 0.0, -9.5))
		_add_box(grp, "AFrameLeg_%s_E" % tag, Vector3(0.36, 9.6, 0.38),
			Vector3(1.85, 4.7, fz), mats["iron"], Vector3(0.0, 0.0, 9.5))
		# Horizontal bedplate, mid-tie, and crown beam of the A-frame
		_add_box(grp, "Bedplate_%s" % tag, Vector3(5.6, 0.34, 0.56), Vector3(0.0, 0.17, fz), mats["iron"])
		_add_box(grp, "MidTie_%s" % tag, Vector3(4.1, 0.30, 0.40), Vector3(0.0, 4.9, fz), mats["iron"])
		_add_box(grp, "CrownBeam_%s" % tag, Vector3(2.8, 0.36, 0.46), Vector3(0.0, 9.3, fz), mats["iron"])

		# Central main arbor pillow-block bearing housing at local y = 5.2m (world y = 14.0m)
		_add_box(grp, "MainBearingPedestal_%s" % tag, Vector3(0.92, 0.72, 0.62), Vector3(0.0, 5.2, fz), mats["iron"])
		_add_cyl(grp, "MainBearingCap_%s" % tag, 0.34, 0.34, 0.70, Vector3(0.0, 5.35, fz), mats["brass"], Vector3(90.0, 0.0, 0.0), 18)

	# Cross tie beams joining N & S A-frames
	_add_box(grp, "CrossTie_Top_W", Vector3(0.30, 0.32, 5.6), Vector3(-1.15, 9.3, 0.0), mats["iron"])
	_add_box(grp, "CrossTie_Top_E", Vector3(0.30, 0.32, 5.6), Vector3(1.15, 9.3, 0.0), mats["iron"])

	# Central Main Horizontal Arbor Shaft (world y = 14.0m, local y = 5.2m)
	_add_cyl(grp, "MainArborShaft", 0.20, 0.20, 6.4, Vector3(0.0, 5.2, 0.0), mats["steel"], Vector3(90.0, 0.0, 0.0), 20)
	_add_cyl(grp, "MainArborHub", 0.54, 0.54, 0.85, Vector3(0.0, 5.2, 0.0), mats["iron"], Vector3(90.0, 0.0, 0.0), 20)

	# Denison Double Three-Legged Brass Star Wheels (offset 60 deg)
	for w_idx in range(2):
		var wz := -0.55 if w_idx == 0 else 0.55
		var base_deg := 0.0 if w_idx == 0 else 60.0
		var star := _make_group("DenisonStarWheel_%d" % w_idx, grp)
		star.position = Vector3(0.0, 5.2, wz)
		_add_cyl(star, "Hub", 0.28, 0.28, 0.22, Vector3.ZERO, mats["brass"], Vector3(90.0, 0.0, 0.0), 16)
		for leg in range(3):
			var deg := base_deg + float(leg) * 120.0
			var rad := deg_to_rad(deg)
			_add_box(star, "StarLeg_%d" % leg, Vector3(0.18, 2.15, 0.10),
				Vector3(cos(rad) * 1.05, sin(rad) * 1.05, 0.0), mats["brass"], Vector3(0.0, 0.0, deg - 90.0))

	# Twin Gravity Impulse Arms (left & right brass arms resting on star-wheel lifting pins)
	_add_box(grp, "GravityArm_L", Vector3(0.14, 3.4, 0.14), Vector3(-1.35, 6.3, 0.0), mats["brass"], Vector3(0.0, 0.0, -14.0))
	_add_box(grp, "GravityArm_R", Vector3(0.14, 3.4, 0.14), Vector3(1.35, 6.3, 0.0), mats["brass"], Vector3(0.0, 0.0, 14.0))
	# Air-brake regulator fly fan at top of escapement (local y = 8.4m)
	_add_cyl(grp, "FlyFanSpindle", 0.08, 0.08, 2.2, Vector3(0.0, 8.2, 0.0), mats["steel"], Vector3(90.0, 0.0, 0.0), 12)
	_add_box(grp, "FlyFanVane_A", Vector3(2.4, 0.48, 0.05), Vector3(0.0, 8.2, 0.0), mats["brass"], Vector3(0.0, 0.0, 22.0), false)
	_add_box(grp, "FlyFanVane_B", Vector3(2.4, 0.48, 0.05), Vector3(0.0, 8.2, 0.0), mats["brass"], Vector3(0.0, 0.0, 112.0), false)

# ── 3. Exposed Red-White Spiral-Striped Universal Drive Shafts (-> F02/F08) ──

func _build_spiral_drive_shafts(mats: Dictionary) -> void:
	var grp := _make_group("UniversalDriveShafts")
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y
	var y_shaft := 12.95

	# West branch (toward F03_W_E1 / F02) & East branch (toward F03_E_E2 / F08)
	for side_i in range(2):
		var dir_x := -1.0 if side_i == 0 else 1.0
		var tag := "W_to_F02" if side_i == 0 else "E_to_F08"
		var branch := _make_group("DriveShaft_%s" % tag, grp)
		var x_start := cx + dir_x * 1.4
		var x_end := cx + dir_x * 7.2
		var seg_count := 16
		var seg_len := absf(x_end - x_start) / float(seg_count)

		# Core machined steel shaft
		_add_cyl(branch, "SteelCore", 0.10, 0.10, absf(x_end - x_start),
			Vector3((x_start + x_end) * 0.5, y_shaft, cz), mats["steel"], Vector3(0.0, 0.0, 90.0), 14)

		# Alternating red-amber & white-porcelain helical stripe collars along the shaft
		for si in range(seg_count):
			var sx := lerpf(x_start, x_end, (float(si) + 0.5) / float(seg_count))
			var stripe_mat: Material = mats["stripe_red"] if (si % 2 == 0) else mats["porcelain"]
			_add_cyl(branch, "SpiralBand_%02d" % si, 0.135, 0.135, seg_len * 0.86,
				Vector3(sx, y_shaft, cz), stripe_mat, Vector3(0.0, 0.0, 90.0), 12, false)

		# Universal joint couplings at inner & outer ends
		_add_box(branch, "UJoint_Inner", Vector3(0.32, 0.34, 0.34), Vector3(x_start, y_shaft, cz), mats["iron"])
		_add_box(branch, "UJoint_Outer", Vector3(0.36, 0.38, 0.38), Vector3(x_end, y_shaft, cz), mats["brass"])

# ── 4. Top +24m Belfry Chime Bell Frame, Bronze Bell & Striker Linkage ───────

func _build_top_belfry_chime(mats: Dictionary) -> void:
	var grp := _make_group("TopBelfryChimeFrame")
	grp.position = Vector3(tower_center_xz.x, 24.0, tower_center_xz.y)

	# Heavy wrought-iron belfry frame (y = 24.0 .. 27.6m)
	for sx: float in [-2.6, 2.6]:
		for sz: float in [-2.6, 2.6]:
			_add_box(grp, "BellPost_%d_%d" % [int(sx), int(sz)], Vector3(0.34, 3.6, 0.34),
				Vector3(sx, 1.8, sz), mats["iron"])
	_add_box(grp, "BellTopBeam_N", Vector3(5.6, 0.38, 0.38), Vector3(0.0, 3.55, -2.6), mats["iron"])
	_add_box(grp, "BellTopBeam_S", Vector3(5.6, 0.38, 0.38), Vector3(0.0, 3.55, 2.6), mats["iron"])
	_add_box(grp, "BellTopBeam_W", Vector3(0.38, 0.38, 5.6), Vector3(-2.6, 3.55, 0.0), mats["iron"])
	_add_box(grp, "BellTopBeam_E", Vector3(0.38, 0.38, 5.6), Vector3(2.6, 3.55, 0.0), mats["iron"])
	# Central heavy bell headstock beam
	_add_box(grp, "BellHeadstock", Vector3(5.4, 0.46, 0.56), Vector3(0.0, 3.45, 0.0), mats["iron"])

	# Giant Bronze Tower Bell (multi-tiered flared profile, height 2.6m, mouth diameter 2.6m)
	var bell := _make_group("GiantBronzeBell", grp)
	bell.position = Vector3(0.0, 1.95, 0.0)
	_add_cyl(bell, "BellCrown", 0.42, 0.62, 0.42, Vector3(0.0, 1.15, 0.0), mats["brass"], Vector3.ZERO, 24)
	_add_cyl(bell, "BellShoulder", 0.62, 0.88, 0.72, Vector3(0.0, 0.62, 0.0), mats["brass"], Vector3.ZERO, 24)
	_add_cyl(bell, "BellWaist", 0.88, 1.08, 0.86, Vector3(0.0, -0.14, 0.0), mats["brass"], Vector3.ZERO, 24)
	_add_cyl(bell, "BellSoundBow", 1.08, 1.32, 0.54, Vector3(0.0, -0.82, 0.0), mats["brass"], Vector3.ZERO, 28)
	_add_torus(bell, "BellLipRim", 1.18, 1.36, Vector3(0.0, -1.06, 0.0), mats["brass"])
	# Internal clapper
	_add_cyl(bell, "ClapperRod", 0.06, 0.06, 1.95, Vector3(0.0, -0.25, 0.0), mats["iron"], Vector3.ZERO, 10)
	_add_cyl(bell, "ClapperBall", 0.24, 0.24, 0.36, Vector3(0.0, -1.02, 0.0), mats["lead"], Vector3.ZERO, 14)

	# External Striker Hammer Lever & Vertical Pull-Rod Linkage down to +16m cam
	_add_box(grp, "StrikerPivotBracket", Vector3(0.45, 0.65, 0.45), Vector3(2.25, 0.85, 0.0), mats["iron"])
	_add_box(grp, "StrikerArm", Vector3(1.15, 0.14, 0.16), Vector3(1.75, 1.05, 0.0), mats["steel"], Vector3(0.0, 0.0, 18.0))
	_add_cyl(grp, "StrikerHammerHead", 0.26, 0.26, 0.42, Vector3(1.42, 1.18, 0.0), mats["lead"], Vector3(90.0, 0.0, 0.0), 14)
	# Vertical pull-rod descending 8.5m to the striking cam below
	_add_cyl(grp, "StrikerPullRod", 0.045, 0.045, 8.6, Vector3(2.35, -3.45, 0.0), mats["steel"], Vector3.ZERO, 10)

# ── 5. Independent Static Gear Safety Cage Guardrail (+11.8..+16.4m) ────────

func _build_gear_safety_cage(mats: Dictionary) -> void:
	var grp := _make_group("GearSafetyCage")
	grp.position = Vector3(tower_center_xz.x, 12.0, tower_center_xz.y)

	var cage_half := 4.4
	var cage_h := 3.6
	for side_i in range(4):
		var rot_y := float(side_i) * 90.0
		var panel := _make_group("CageSide_%d" % side_i, grp)
		panel.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		# Horizontal safety rails (bottom, mid, top)
		_add_box(panel, "RailBot", Vector3(cage_half * 2.0, 0.08, 0.08), Vector3(0.0, 0.25, -cage_half), mats["iron"])
		_add_box(panel, "RailMid", Vector3(cage_half * 2.0, 0.08, 0.08), Vector3(0.0, 1.85, -cage_half), mats["iron"])
		_add_box(panel, "RailTop", Vector3(cage_half * 2.0, 0.10, 0.10), Vector3(0.0, cage_h, -cage_half), mats["steel"])
		# Vertical stanchion bars
		for bi in range(7):
			var bx := -cage_half + float(bi) * (cage_half * 2.0 / 6.0)
			_add_box(panel, "Bar_%d" % bi, Vector3(0.07, cage_h, 0.07),
				Vector3(bx, cage_h * 0.5, -cage_half), mats["iron"], Vector3.ZERO, false)

	# Simplified static perimeter collision barrier around gear hazard zone
	var sb := StaticBody3D.new()
	sb.name = "SafetyCageCollider"
	grp.add_child(sb)
	for side_i in range(4):
		var a := float(side_i) * PI * 0.5
		var col := CollisionShape3D.new()
		col.name = "ColSide_%d" % side_i
		var bx := BoxShape3D.new()
		bx.size = Vector3(cage_half * 2.0, cage_h, 0.24)
		col.shape = bx
		col.position = Vector3(sin(a) * cage_half, cage_h * 0.5, -cos(a) * cage_half)
		col.rotation.y = a
		sb.add_child(col)

# ── 6. MultiMeshInstance3D: Rivets + Secondary Gear Teeth (>= 150 instances) ─

func _build_rivets_and_secondary_teeth_multimesh(mats: Dictionary) -> void:
	var grp := _make_group("TrussRivetsAndGearTeeth")
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y

	# 6a. 160 structural rivets along the 4 main 14m I-beams & A-frame flanges
	var rivet_xforms: Array[Transform3D] = []
	for side_i in range(2):
		var gz := cz + (-2.8 if side_i == 0 else 2.8)
		for i in range(28):
			var rx := cx - 6.6 + float(i) * (13.2 / 27.0)
			rivet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, 8.76, gz - 0.18)))
			rivet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, 8.76, gz + 0.18)))
	for side_i in range(2):
		var gx := cx + (-2.8 if side_i == 0 else 2.8)
		for i in range(24):
			var rz := cz - 6.4 + float(i) * (12.8 / 23.0)
			rivet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(gx - 0.18, 12.76, rz)))
			rivet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(gx + 0.18, 12.76, rz)))

	var mm_rivets := MultiMesh.new()
	mm_rivets.transform_format = MultiMesh.TRANSFORM_3D
	var r_mesh := SphereMesh.new()
	r_mesh.radius = 0.045
	r_mesh.height = 0.09
	r_mesh.radial_segments = 8
	r_mesh.rings = 4
	mm_rivets.mesh = r_mesh
	mm_rivets.instance_count = rivet_xforms.size() # 208 rivets
	for idx in range(rivet_xforms.size()):
		mm_rivets.set_instance_transform(idx, rivet_xforms[idx])

	var mmi_rivets := MultiMeshInstance3D.new()
	mmi_rivets.name = "TrussRivetsMultiMesh"
	mmi_rivets.multimesh = mm_rivets
	mmi_rivets.material_override = mats["iron"]
	mmi_rivets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_rivets)

	# 6b. 48 secondary gear teeth on two auxiliary train wheels (at y = 14.0m, z = cz +- 1.65)
	var tooth_xforms: Array[Transform3D] = []
	var gear_r := 1.55
	for g_idx in range(2):
		var gz := cz + (-1.65 if g_idx == 0 else 1.65)
		_add_torus(grp, "SecondaryGearRim_%d" % g_idx, gear_r - 0.18, gear_r,
			Vector3(cx, 14.0, gz), mats["iron"], Vector3(90.0, 0.0, 0.0))
		for ti in range(24):
			var a := TAU * float(ti) / 24.0
			var pos := Vector3(cx + cos(a) * (gear_r + 0.07), 14.0 + sin(a) * (gear_r + 0.07), gz)
			var b := Basis(Vector3.BACK, a)
			tooth_xforms.append(Transform3D(b, pos))

	var mm_teeth := MultiMesh.new()
	mm_teeth.transform_format = MultiMesh.TRANSFORM_3D
	var t_mesh := BoxMesh.new()
	t_mesh.size = Vector3(0.18, 0.14, 0.20)
	mm_teeth.mesh = t_mesh
	mm_teeth.instance_count = tooth_xforms.size() # 48 teeth
	for idx in range(tooth_xforms.size()):
		mm_teeth.set_instance_transform(idx, tooth_xforms[idx])

	var mmi_teeth := MultiMeshInstance3D.new()
	mmi_teeth.name = "SecondaryGearTeethMultiMesh"
	mmi_teeth.multimesh = mm_teeth
	mmi_teeth.material_override = mats["steel"]
	mmi_teeth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_teeth)

# ── 7. Giant 16m Long Pendulum (E-1 -4m .. +12m), Rod Cage & Pit Arc Scale ───

func _build_pendulum_and_pit_scale(mats: Dictionary) -> void:
	var grp := _make_group("GiantPendulumAssembly")
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y
	var pivot_y := 12.2

	# Suspension bracket at y = +12.2m
	_add_box(grp, "SuspensionBracket", Vector3(0.85, 0.45, 0.65), Vector3(cx, pivot_y + 0.22, cz), mats["iron"])

	# Pivoting pendulum rod (14.8m long) + giant brass bob disc at bottom (-2.6m)
	var swing := _make_group("PendulumSwingPivot", grp)
	swing.position = Vector3(cx, pivot_y, cz)
	swing.rotation_degrees = Vector3(0.0, 0.0, pendulum_angle_deg)

	# High-tensile steel rod + brass temperature-compensation sleeves
	_add_cyl(swing, "SteelPendulumRod", 0.055, 0.055, 14.6, Vector3(0.0, -7.3, 0.0), mats["steel"], Vector3.ZERO, 12)
	_add_cyl(swing, "CompSleeve_Upper", 0.09, 0.09, 1.4, Vector3(0.0, -4.5, 0.0), mats["brass"], Vector3.ZERO, 14)
	_add_cyl(swing, "CompSleeve_Lower", 0.09, 0.09, 1.4, Vector3(0.0, -10.5, 0.0), mats["brass"], Vector3.ZERO, 14)
	# Giant brass pendulum bob disc (diameter 1.8m, thickness 0.44m) + lead core + rating nut
	_add_cyl(swing, "BrassPendulumBob", 0.90, 0.90, 0.44, Vector3(0.0, -14.7, 0.0), mats["brass"], Vector3(90.0, 0.0, 0.0), 28)
	_add_cyl(swing, "BobLeadCoreRing", 0.56, 0.56, 0.48, Vector3(0.0, -14.7, 0.0), mats["lead"], Vector3(90.0, 0.0, 0.0), 20)
	_add_cyl(swing, "RatingNut", 0.16, 0.12, 0.32, Vector3(0.0, -15.72, 0.0), mats["brass"], Vector3.ZERO, 12)
	_add_cyl(swing, "PointerNeedle", 0.04, 0.01, 0.34, Vector3(0.0, -16.02, 0.0), mats["steel"], Vector3.ZERO, 8, false)

	# Full-height vertical pendulum rod protective cage (-3.8m .. +11.6m)
	var cage := _make_group("PendulumRodCage", grp)
	var cage_h := 15.4
	var cage_mid_y := -3.8 + cage_h * 0.5
	for sx: float in [-1.85, 1.85]:
		for sz: float in [-0.75, 0.75]:
			_add_box(cage, "CageCorner_%d_%d" % [int(sx * 10), int(sz * 10)],
				Vector3(0.09, cage_h, 0.09), Vector3(cx + sx, cage_mid_y, cz + sz), mats["iron"])
	for hoop_i in range(8):
		var hy := -3.2 + float(hoop_i) * 2.0
		_add_box(cage, "HoopN_%d" % hoop_i, Vector3(3.78, 0.07, 0.07), Vector3(cx, hy, cz - 0.75), mats["iron"], Vector3.ZERO, false)
		_add_box(cage, "HoopS_%d" % hoop_i, Vector3(3.78, 0.07, 0.07), Vector3(cx, hy, cz + 0.75), mats["iron"], Vector3.ZERO, false)
		_add_box(cage, "HoopW_%d" % hoop_i, Vector3(0.07, 0.07, 1.56), Vector3(cx - 1.85, hy, cz), mats["iron"], Vector3.ZERO, false)
		_add_box(cage, "HoopE_%d" % hoop_i, Vector3(0.07, 0.07, 1.56), Vector3(cx + 1.85, hy, cz), mats["iron"], Vector3.ZERO, false)

	# Curved white porcelain degree scale arc on pendulum pit floor (y = -3.72m)
	var arc_grp := _make_group("PendulumPitScaleArc", grp)
	var arc_segs := 11
	for ai in range(arc_segs):
		var deg := lerpf(-14.0, 14.0, float(ai) / float(arc_segs - 1))
		var rad := deg_to_rad(deg)
		var r_arc := 16.05
		var ax := cx + sin(rad) * r_arc
		var ay := pivot_y - cos(rad) * r_arc
		_add_box(arc_grp, "ArcPlaque_%02d" % ai, Vector3(0.76, 0.08, 0.56),
			Vector3(ax, ay, cz), mats["porcelain"], Vector3(0.0, 0.0, deg), false)
		var tick_mat: Material = mats["brass"] if (ai == 5) else mats["iron"]
		_add_box(arc_grp, "ArcTick_%02d" % ai, Vector3(0.05, 0.04, 0.48),
			Vector3(ax, ay + 0.05, cz), tick_mat, Vector3(0.0, 0.0, deg), false)
