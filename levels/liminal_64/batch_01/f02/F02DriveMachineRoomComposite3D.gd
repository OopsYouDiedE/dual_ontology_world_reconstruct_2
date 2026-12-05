@tool
class_name F02DriveMachineRoomComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒（S10-08）— 顶层 +22..+26m 铸铁蜗轮驱动机房、
## 底部 E-1(-4m) 换向底坑张紧轮与集油槽、以及双井道贯通双铁链（MultiMesh >= 160 节）与 4m 白瓷标距牌。

const F02Mat := preload("res://levels/liminal_64/batch_01/f02/F02Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_ClockLockedStair", "C_ReversedLiminal") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		mesh_changed()

@export_group("Core Layout")
@export var left_shaft_x: float = 4.0:
	set(v):
		left_shaft_x = v
		shape_changed()
@export var right_shaft_x: float = 8.0:
	set(v):
		right_shaft_x = v
		shape_changed()
@export var shaft_z: float = 6.0:
	set(v):
		shaft_z = v
		shape_changed()
@export var machine_floor_y: float = 22.0:
	set(v):
		machine_floor_y = v
		shape_changed()
@export var pit_floor_y: float = -4.0:
	set(v):
		pit_floor_y = v
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode, left_shaft_x, right_shaft_x, shaft_z, machine_floor_y, pit_floor_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.6, 0.0, 3.4)),
		to_plan(Vector3(11.4, 0.0, 3.4)),
		to_plan(Vector3(11.4, 0.0, 8.6)),
		to_plan(Vector3(0.6, 0.0, 8.6)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F02Mat.shaft_cast_iron(),
		"steel": F02Mat.steel_grating(),
		"brass": F02Mat.brushed_brass(),
		"porcelain": F02Mat.porcelain_plaque(),
		"terrazzo": F02Mat.dark_terrazzo(),
		"amber": F02Mat.indicator_amber(),
		"oil": F02Mat.liminal_mud_wood(),
	}

	_build_top_machine_room(mats)
	_build_bottom_turnaround_pit(mats)
	_build_dual_shaft_chains_and_markers(mats)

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

func _build_spoked_sprocket(parent: Node3D, node_name: String, pos: Vector3, radius: float, tooth_count: int, mats: Dictionary) -> Node3D:
	var wh := _make_group(node_name, parent)
	wh.position = pos
	# Wheel rotates around Z axis (chain hangs vertically in XY plane at front/back Z)
	_add_torus(wh, "Rim", radius - 0.14, radius, Vector3.ZERO, mats["iron"], Vector3(90.0, 0.0, 0.0))
	_add_cyl(wh, "Hub", 0.24, 0.24, 0.34, Vector3.ZERO, mats["iron"], Vector3(90.0, 0.0, 0.0), 16)
	_add_cyl(wh, "BrassCap", 0.12, 0.12, 0.42, Vector3.ZERO, mats["brass"], Vector3(90.0, 0.0, 0.0), 12, false)

	# 8 radial cast-iron spokes
	for s in range(8):
		var deg := float(s) * 45.0
		_add_box(wh, "Spoke_%d" % s, Vector3(radius * 1.82, 0.11, 0.12), Vector3.ZERO, mats["iron"], Vector3(0.0, 0.0, deg))

	# Perimeter sprocket teeth
	for t in range(tooth_count):
		var a := TAU * float(t) / float(tooth_count)
		var tr := radius + 0.05
		_add_box(wh, "Tooth_%02d" % t, Vector3(0.14, 0.14, 0.16),
			Vector3(cos(a) * tr, sin(a) * tr, 0.0), mats["steel"], Vector3(0.0, 0.0, rad_to_deg(a)), false)

	return wh

# ── 1. Top +22..+26m Cast-Iron Worm-Gear Drive Machine Room ──────────────────

func _build_top_machine_room(mats: Dictionary) -> void:
	var room := _make_group("TopDriveMachineRoom")
	var mid_x := (left_shaft_x + right_shaft_x) * 0.5
	var y_beam := machine_floor_y + 0.30
	var y_axle := machine_floor_y + 1.85
	var chain_dz := 0.85

	# 1a. Two heavy I-beam primary load-bearing cross girders (spanning X = 0.6..11.4)
	for side_i in range(2):
		var bz := shaft_z + (-1.35 if side_i == 0 else 1.35)
		var g_name := "MainIBeam_%s" % ("N" if side_i == 0 else "S")
		var bg := _make_group(g_name, room)
		bg.position = Vector3(mid_x, y_beam, bz)
		_add_box(bg, "Web", Vector3(10.8, 0.52, 0.14), Vector3.ZERO, mats["iron"])
		_add_box(bg, "TopFlange", Vector3(10.8, 0.10, 0.42), Vector3(0.0, 0.28, 0.0), mats["iron"])
		_add_box(bg, "BotFlange", Vector3(10.8, 0.10, 0.42), Vector3(0.0, -0.28, 0.0), mats["iron"])
		# Wall bearing shoes at both ends
		_add_box(bg, "WallShoe_W", Vector3(0.50, 0.68, 0.56), Vector3(-5.15, -0.02, 0.0), mats["terrazzo"])
		_add_box(bg, "WallShoe_E", Vector3(0.50, 0.68, 0.56), Vector3(5.15, -0.02, 0.0), mats["terrazzo"])

	# 1b. Cast-iron gantry support frame astride the I-beams
	var gantry := _make_group("CastIronGantryFrame", room)
	var col_xs: Array[float] = [left_shaft_x - 1.55, mid_x, right_shaft_x + 1.55]
	for ci in range(col_xs.size()):
		var cx: float = col_xs[ci]
		for sz_sign: float in [-1.0, 1.0]:
			var cz := shaft_z + sz_sign * 1.35
			_add_box(gantry, "GantryPost_%d_%d" % [ci, int(sz_sign)], Vector3(0.32, 3.20, 0.32),
				Vector3(cx, y_beam + 1.85, cz), mats["iron"])
			_add_box(gantry, "PostFoot_%d_%d" % [ci, int(sz_sign)], Vector3(0.52, 0.14, 0.52),
				Vector3(cx, y_beam + 0.36, cz), mats["steel"])
		# Cross tie at top of each gantry bent (y = +25.4m)
		_add_box(gantry, "BentTie_%d" % ci, Vector3(0.28, 0.30, 3.05),
			Vector3(cx, y_beam + 3.45, shaft_z), mats["iron"])
	# Longitudinal gantry top beams (N & S)
	_add_box(gantry, "GantryTopBeam_N", Vector3(7.6, 0.34, 0.30), Vector3(mid_x, y_beam + 3.45, shaft_z - 1.35), mats["iron"])
	_add_box(gantry, "GantryTopBeam_S", Vector3(7.6, 0.34, 0.30), Vector3(mid_x, y_beam + 3.45, shaft_z + 1.35), mats["iron"])

	# 1c. Dual 2.4m-diameter spoked cast-iron drive sprockets (Left & Right shafts, front & rear chains)
	var sprockets := _make_group("DriveSprockets", room)
	for sx_idx in range(2):
		var sx := left_shaft_x if sx_idx == 0 else right_shaft_x
		var tag := "L" if sx_idx == 0 else "R"
		# Through-shaft spanning front & rear sprockets + bearing pillow blocks
		_add_cyl(sprockets, "DriveAxle_%s" % tag, 0.15, 0.15, 3.10,
			Vector3(sx, y_axle, shaft_z), mats["steel"], Vector3(90.0, 0.0, 0.0), 16)
		for sz_sign: float in [-1.0, 1.0]:
			var sz := shaft_z + sz_sign * chain_dz
			var ztag := "N" if sz_sign < 0.0 else "S"
			_build_spoked_sprocket(sprockets, "DriveSprocket_%s_%s" % [tag, ztag],
				Vector3(sx, y_axle, sz), 1.20, 16, mats)
			# Pillow-block bearing pedestal on I-beam
			var bz := shaft_z + sz_sign * 1.35
			_add_box(sprockets, "PillowPedestal_%s_%s" % [tag, ztag], Vector3(0.46, 1.45, 0.42),
				Vector3(sx, y_beam + 0.95, bz), mats["iron"])
			_add_cyl(sprockets, "BearingCap_%s_%s" % [tag, ztag], 0.22, 0.22, 0.46,
				Vector3(sx, y_axle, bz), mats["brass"], Vector3(90.0, 0.0, 0.0), 14)

	# 1d. Heavy Central Worm-Gear Reducer Gearbox + Cross Drive Shaft + Mechanical Brake
	var gear := _make_group("WormGearReducer", room)
	gear.position = Vector3(mid_x, y_beam + 0.95, shaft_z)
	# Cast-iron gearbox lower housing + cooling fins + upper worm-wheel dome
	_add_box(gear, "GearboxBase", Vector3(1.85, 0.92, 1.65), Vector3(0.0, 0.0, 0.0), mats["iron"])
	_add_cyl(gear, "WormWheelCasing", 0.72, 0.72, 0.76, Vector3(0.0, 0.62, 0.0), mats["iron"], Vector3(90.0, 0.0, 0.0), 20)
	_add_cyl(gear, "WormScrewHousing", 0.30, 0.30, 2.25, Vector3(0.0, 0.05, 0.0), mats["steel"], Vector3(0.0, 0.0, 90.0), 16)
	for f_i in range(6):
		var fx := -0.75 + float(f_i) * 0.30
		_add_box(gear, "CoolingFin_%d" % f_i, Vector3(0.06, 0.80, 1.76), Vector3(fx, 0.0, 0.0), mats["iron"], Vector3.ZERO, false)
	# Brass oil cup & porcelain nameplate
	_add_cyl(gear, "BrassOilCup", 0.08, 0.06, 0.22, Vector3(0.0, 1.42, 0.0), mats["brass"], Vector3.ZERO, 10)
	_add_box(gear, "GearboxPlaque", Vector3(0.56, 0.24, 0.04), Vector3(0.0, 0.15, -0.84), mats["porcelain"], Vector3.ZERO, false)
	# Horizontal drive coupling shafts linking reducer to left & right sprocket shafts
	_add_cyl(gear, "CrossDriveShaft", 0.12, 0.12, 4.20, Vector3(0.0, 0.85, 0.0), mats["steel"], Vector3(0.0, 0.0, 90.0), 14)

	# Mechanical Brake Drum & Clamping Shoes (clamped shut in Variant B_ClockLockedStair)
	var is_locked := (variant_mode == 1)
	var shoe_gap := 0.02 if is_locked else 0.16
	_add_cyl(gear, "BrakeDrum", 0.56, 0.56, 0.32, Vector3(0.0, 0.85, 0.95), mats["steel"], Vector3(90.0, 0.0, 0.0), 20)
	_add_box(gear, "BrakeShoe_L", Vector3(0.16, 0.68, 0.36), Vector3(-0.56 - shoe_gap, 0.85, 0.95), mats["iron"])
	_add_box(gear, "BrakeShoe_R", Vector3(0.16, 0.68, 0.36), Vector3(0.56 + shoe_gap, 0.85, 0.95), mats["iron"])
	_add_box(gear, "BrakeLockPin", Vector3(0.12, 0.45, 0.12),
		Vector3(0.0, 1.45 if is_locked else 1.72, 0.95), mats["amber"] if is_locked else mats["brass"])

	# 1e. Exposed Brass Direction Indicator Arrow Plaques (N & S faces of gantry)
	for side_i in range(2):
		var z_sign := -1.0 if side_i == 0 else 1.0
		var plaque_z := shaft_z + z_sign * 1.56
		var face_grp := _make_group("DirectionIndicator_%s" % ("N" if side_i == 0 else "S"), room)
		face_grp.position = Vector3(mid_x, y_beam + 3.45, plaque_z)

		# Porcelain backing & brass frame
		_add_box(face_grp, "BackBoard", Vector3(5.6, 0.86, 0.08), Vector3.ZERO, mats["porcelain"])
		_add_box(face_grp, "BrassFrameTop", Vector3(5.76, 0.09, 0.12), Vector3(0.0, 0.44, 0.0), mats["brass"])
		_add_box(face_grp, "BrassFrameBot", Vector3(5.76, 0.09, 0.12), Vector3(0.0, -0.44, 0.0), mats["brass"])
		# Status lamp in center (lit amber on locked/reversed)
		_add_cyl(face_grp, "StatusBeacon", 0.14, 0.14, 0.12, Vector3(0.0, 0.0, z_sign * 0.06),
			mats["amber"] if variant_mode != 0 else mats["brass"], Vector3(90.0, 0.0, 0.0), 14, false)

		# Left shaft arrow & Right shaft arrow:
		# A_Canonical: Left UP (0 deg), Right DOWN (180 deg)
		# B_ClockLockedStair: Both horizontal LOCKED (90 deg / -90 deg)
		# C_ReversedLiminal: Left DOWN (180 deg), Right UP (0 deg)
		var left_rot := 0.0
		var right_rot := 180.0
		if variant_mode == 1:
			left_rot = 90.0
			right_rot = -90.0
		elif variant_mode == 2:
			left_rot = 180.0
			right_rot = 0.0

		_build_brass_arrow(face_grp, "Arrow_LeftShaft", Vector3(-1.85, 0.0, z_sign * 0.08), left_rot, mats["brass"])
		_build_brass_arrow(face_grp, "Arrow_RightShaft", Vector3(1.85, 0.0, z_sign * 0.08), right_rot, mats["brass"])

func _build_brass_arrow(parent: Node3D, node_name: String, pos: Vector3, rot_z_deg: float, mat: Material) -> void:
	var ar := _make_group(node_name, parent)
	ar.position = pos
	ar.rotation_degrees = Vector3(0.0, 0.0, rot_z_deg)
	_add_box(ar, "Shaft", Vector3(0.14, 0.44, 0.07), Vector3(0.0, -0.10, 0.0), mat, Vector3.ZERO, false)
	_add_cyl(ar, "Head", 0.01, 0.22, 0.28, Vector3(0.0, 0.22, 0.0), mat, Vector3.ZERO, 4, false)

# ── 2. Bottom E-1(-4m) Turnaround Pit ────────────────────────────────────────

func _build_bottom_turnaround_pit(mats: Dictionary) -> void:
	var pit := _make_group("BottomTurnaroundPit")
	var mid_x := (left_shaft_x + right_shaft_x) * 0.5
	var y_wheel := pit_floor_y + 1.35
	var chain_dz := 0.85

	# 2a. Dual lower tensioning turnaround sprockets + screw tensioner blocks
	for sx_idx in range(2):
		var sx := left_shaft_x if sx_idx == 0 else right_shaft_x
		var tag := "L" if sx_idx == 0 else "R"
		_add_cyl(pit, "LowerAxle_%s" % tag, 0.13, 0.13, 2.85,
			Vector3(sx, y_wheel, shaft_z), mats["steel"], Vector3(90.0, 0.0, 0.0), 16)
		for sz_sign: float in [-1.0, 1.0]:
			var sz := shaft_z + sz_sign * chain_dz
			var ztag := "N" if sz_sign < 0.0 else "S"
			_build_spoked_sprocket(pit, "TensionSprocket_%s_%s" % [tag, ztag],
				Vector3(sx, y_wheel, sz), 1.00, 14, mats)
			# Screw tensioning slide carriage on pit floor
			var tz := shaft_z + sz_sign * 1.32
			_add_box(pit, "TensionFrame_%s_%s" % [tag, ztag], Vector3(0.42, 1.65, 0.34),
				Vector3(sx, pit_floor_y + 0.85, tz), mats["iron"])
			_add_cyl(pit, "TensionScrew_%s_%s" % [tag, ztag], 0.05, 0.05, 1.45,
				Vector3(sx, pit_floor_y + 0.90, tz + sz_sign * 0.18), mats["brass"], Vector3.ZERO, 10)

	# 2b. Cast-iron guide rail shoes (4 vertical T-rail anchor shoes flanking both shafts)
	var rail_xs: Array[float] = [left_shaft_x - 1.25, left_shaft_x + 1.25, right_shaft_x - 1.25, right_shaft_x + 1.25]
	for ri in range(rail_xs.size()):
		var rx: float = rail_xs[ri]
		_add_box(pit, "GuideRailShoe_%d" % ri, Vector3(0.24, 2.40, 0.36),
			Vector3(rx, pit_floor_y + 1.20, shaft_z), mats["iron"])
		_add_box(pit, "GuideRailFoot_%d" % ri, Vector3(0.46, 0.16, 0.56),
			Vector3(rx, pit_floor_y + 0.08, shaft_z), mats["steel"])
		# Spring buffer stop at pit base
		_add_cyl(pit, "BufferSpring_%d" % ri, 0.12, 0.12, 0.42,
			Vector3(rx, pit_floor_y + 0.28, shaft_z - 0.38), mats["brass"], Vector3.ZERO, 10)

	# 2c. Lubrication oil sump trough & dark oil surface beneath both turnaround wheels
	_add_box(pit, "OilTroughWall_N", Vector3(6.8, 0.24, 0.16), Vector3(mid_x, pit_floor_y + 0.12, shaft_z - 1.55), mats["iron"])
	_add_box(pit, "OilTroughWall_S", Vector3(6.8, 0.24, 0.16), Vector3(mid_x, pit_floor_y + 0.12, shaft_z + 1.55), mats["iron"])
	_add_box(pit, "OilTroughWall_W", Vector3(0.16, 0.24, 3.26), Vector3(mid_x - 3.35, pit_floor_y + 0.12, shaft_z), mats["iron"])
	_add_box(pit, "OilTroughWall_E", Vector3(0.16, 0.24, 3.26), Vector3(mid_x + 3.35, pit_floor_y + 0.12, shaft_z), mats["iron"])
	_add_box(pit, "OilPoolSurface", Vector3(6.55, 0.04, 2.95), Vector3(mid_x, pit_floor_y + 0.14, shaft_z), mats["oil"], Vector3.ZERO, false)
	# Manual brass oil pump canister on East edge of trough
	_add_cyl(pit, "BrassOilPump", 0.16, 0.18, 0.65, Vector3(mid_x + 3.75, pit_floor_y + 0.34, shaft_z - 0.8), mats["brass"], Vector3.ZERO, 14)

	# 2d. One-way spring-release safety warning guardrails (N & S of turnaround shear zone)
	for side_i in range(2):
		var gz := shaft_z + (-2.25 if side_i == 0 else 2.25)
		var g_grp := _make_group("WarningGuardrail_%s" % ("N" if side_i == 0 else "S"), pit)
		g_grp.position = Vector3(mid_x, pit_floor_y, gz)
		for post_i in range(5):
			var px := -3.6 + float(post_i) * 1.8
			_add_cyl(g_grp, "Post_%d" % post_i, 0.04, 0.04, 1.15, Vector3(px, 0.575, 0.0), mats["iron"], Vector3.ZERO, 10)
		_add_box(g_grp, "TopRail", Vector3(7.3, 0.06, 0.06), Vector3(0.0, 1.10, 0.0), mats["steel"])
		_add_box(g_grp, "MidRail", Vector3(7.3, 0.05, 0.05), Vector3(0.0, 0.62, 0.0), mats["iron"])
		# Hinged spring-release gate leaf in center bay with porcelain warning sign
		_add_box(g_grp, "SpringGateFrame", Vector3(1.65, 0.85, 0.05), Vector3(0.0, 0.62, 0.06), mats["brass"], Vector3(0.0, 12.0, 0.0))
		_add_box(g_grp, "WarningPlaque", Vector3(0.68, 0.28, 0.03), Vector3(0.0, 0.78, 0.10), mats["porcelain"], Vector3(0.0, 12.0, 0.0), false)

# ── 3. Dual-Shaft Continuous Iron Chains (MultiMesh >= 160 links) + 4m Plaques

func _build_dual_shaft_chains_and_markers(mats: Dictionary) -> void:
	var chain_grp := _make_group("DualShaftDriveChains")
	var y_start := -3.5
	var y_end := 23.5
	var chain_dz := 0.85
	var links_per_strand := 54 # 4 vertical strands * 54 = 216 links (>= 160)
	var step_y := (y_end - y_start) / float(links_per_strand)

	var transforms: Array[Transform3D] = []
	var strand_xs: Array[float] = [left_shaft_x, right_shaft_x]
	var strand_zs: Array[float] = [shaft_z - chain_dz, shaft_z + chain_dz]

	for sx in strand_xs:
		for sz in strand_zs:
			for li in range(links_per_strand):
				var ly := y_start + (float(li) + 0.5) * step_y
				# Alternate 90-deg yaw on odd/even links for realistic interlocking heavy roller chain
				var rot_y := 0.0 if (li % 2 == 0) else (PI * 0.5)
				var b := Basis(Vector3.UP, rot_y)
				transforms.append(Transform3D(b, Vector3(sx, ly, sz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var link_mesh := BoxMesh.new()
	link_mesh.size = Vector3(0.16, step_y * 0.92, 0.09)
	mm.mesh = link_mesh
	mm.instance_count = transforms.size()
	for idx in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PaternosterChainsMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mats["iron"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chain_grp.add_child(mmi)

	# White porcelain 4.0m gauge marker plaques embedded along both shafts (-2, +2, +6, +10, +14, +18, +22m)
	var plaque_grp := _make_group("ChainGaugePlaques_4m", chain_grp)
	var marker_ys: Array[float] = [-2.0, 2.0, 6.0, 10.0, 14.0, 18.0, 22.0]
	for mi_idx in range(marker_ys.size()):
		var my: float = marker_ys[mi_idx]
		for sx_idx in range(2):
			var sx: float = strand_xs[sx_idx]
			var s_tag := "L" if sx_idx == 0 else "R"
			for sz_idx in range(2):
				var sz: float = strand_zs[sz_idx]
				var z_dir := -1.0 if sz_idx == 0 else 1.0
				var z_tag := "N" if sz_idx == 0 else "S"
				var p_pos := Vector3(sx, my, sz + z_dir * 0.11)
				_add_box(plaque_grp, "GaugeClip_%s_%s_%d" % [s_tag, z_tag, mi_idx],
					Vector3(0.28, 0.30, 0.08), Vector3(sx, my, sz), mats["iron"], Vector3.ZERO, false)
				_add_box(plaque_grp, "PorcelainGauge_%s_%s_%d" % [s_tag, z_tag, mi_idx],
					Vector3(0.24, 0.24, 0.04), p_pos, mats["porcelain"], Vector3.ZERO, false)
				_add_box(plaque_grp, "BrassIndexBar_%s_%s_%d" % [s_tag, z_tag, mi_idx],
					Vector3(0.22, 0.04, 0.02), p_pos + Vector3(0.0, 0.0, z_dir * 0.025), mats["brass"], Vector3.ZERO, false)
