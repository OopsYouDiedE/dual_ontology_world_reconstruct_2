@tool
class_name F06LanternPipesAndFoghornComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋（S08-06，16×36×16m）— 顶灯室水银浮槽与黄铜齿轮底座、
## 雾号露台双喇叭雾笛与压缩空气罐、带牛腿托架的顶层检修外阳台、4 条架空铜质导光管（F03/F07/F08/天顶）、
## 以及 MultiMeshInstance3D 窗棂铆钉/花岗岩榫卯铁抓钉/外廊立柱（>= 160 实例）。

const F06Mat := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

@export_group("Lantern & Foghorn State")
## 菲涅尔透镜象限档位：0=N(F03), 1=E(F08), 2=S(F07), 3=W
@export_range(0, 3, 1) var optic_quadrant: int = 0:
	set(v):
		optic_quadrant = clampi(v, 0, 3)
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
	return [tower_center_xz, optic_quadrant]

func plan_outline() -> PackedVector2Array:
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y
	return PackedVector2Array([
		to_plan(Vector3(cx - 7.5, 0.0, cz - 7.5)),
		to_plan(Vector3(cx + 7.5, 0.0, cz - 7.5)),
		to_plan(Vector3(cx + 7.5, 0.0, cz + 7.5)),
		to_plan(Vector3(cx - 7.5, 0.0, cz + 7.5)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F06Mat.salt_cast_iron(),
		"granite": F06Mat.wet_granite_step(),
		"sill": F06Mat.salt_limestone_sill(),
		"brass": F06Mat.brass_lens_gear(),
		"glass": F06Mat.fresnel_glass(),
		"porcelain": F06Mat.porcelain_lantern(),
		"salt": F06Mat.sea_salt_crust(),
	}

	_build_mercury_trough_and_brass_gear(mats)
	_build_top_corbel_balcony(mats)
	_build_foghorn_terrace_assembly(mats)
	_build_four_copper_optic_pipes(mats)
	_build_multimesh_lighthouse_details(mats)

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

# ── 1. Top Lantern Room (+28m) Mercury Float Trough & Brass Gear Pedestal ────

func _build_mercury_trough_and_brass_gear(mats: Dictionary) -> void:
	var grp := _make_group("LanternMercuryFloatPedestal")
	grp.position = Vector3(tower_center_xz.x, 28.0, tower_center_xz.y)

	# Heavy cast-iron pedestal drum & 4 brass leveling feet
	_add_cyl(grp, "PedestalBaseDrum", 2.05, 2.25, 0.72, Vector3(0.0, 0.36, 0.0), mats["iron"], Vector3.ZERO, 24)
	for fi in range(4):
		var a := float(fi) * PI * 0.5 + PI * 0.25
		_add_cyl(grp, "LevelFoot_%d" % fi, 0.16, 0.22, 0.35, Vector3(cos(a) * 2.15, 0.18, sin(a) * 2.15), mats["brass"], Vector3.ZERO, 10)

	# Cast-iron annular mercury float trough (y = 0.72..1.48)
	_add_cyl(grp, "MercuryBathOuter", 2.32, 2.26, 0.76, Vector3(0.0, 1.10, 0.0), mats["iron"], Vector3.ZERO, 28)
	_add_torus(grp, "MercuryBathLip", 2.08, 2.36, Vector3(0.0, 1.48, 0.0), mats["iron"])
	# Reflective mercury surface ring (shadow off)
	_add_cyl(grp, "MercurySurface", 2.12, 2.12, 0.05, Vector3(0.0, 1.44, 0.0), mats["glass"], Vector3.ZERO, 24, false)

	# Rotating brass ring-gear turntable riding on the mercury bath (rotated by optic_quadrant)
	var gear_ring := _make_group("BrassTurntableGear", grp)
	gear_ring.position = Vector3(0.0, 1.66, 0.0)
	gear_ring.rotation_degrees = Vector3(0.0, float(optic_quadrant) * 90.0, 0.0)
	_add_torus(gear_ring, "BrassGearRim", 1.88, 2.16, Vector3.ZERO, mats["brass"])
	_add_cyl(gear_ring, "InnerFloatHub", 1.25, 1.32, 0.36, Vector3(0.0, 0.12, 0.0), mats["iron"], Vector3.ZERO, 20)
	for ti in range(24):
		var a := TAU * float(ti) / 24.0
		_add_box(gear_ring, "GearTooth_%02d" % ti, Vector3(0.14, 0.16, 0.14),
			Vector3(cos(a) * 2.20, 0.0, sin(a) * 2.20), mats["brass"], Vector3(0.0, -rad_to_deg(a), 0.0), false)

	# Side clockwork drive pinion & vertical drive shaft engaging the brass ring gear
	_add_cyl(grp, "DrivePinionShaft", 0.06, 0.06, 1.75, Vector3(2.42, 0.92, 0.0), mats["brass"], Vector3.ZERO, 12)
	_add_cyl(grp, "DrivePinionGear", 0.24, 0.24, 0.20, Vector3(2.42, 1.66, 0.0), mats["brass"], Vector3.ZERO, 14)
	_add_box(grp, "ClockDriveHousing", Vector3(0.55, 0.65, 0.55), Vector3(2.42, 0.34, 0.0), mats["iron"])

# ── 2. Top Inspection Balcony (+28m) with Cast-Iron Corbel Brackets ──────────

func _build_top_corbel_balcony(mats: Dictionary) -> void:
	var grp := _make_group("TopCorbelBalcony")
	grp.position = Vector3(tower_center_xz.x, 28.0, tower_center_xz.y)

	var segs := 12
	var seg_ang := TAU / float(segs)
	var r_mid := 5.25
	var r_outer := 5.95
	var chord_mid := 2.0 * r_mid * tan(seg_ang * 0.5) + 0.14
	var chord_out := 2.0 * r_outer * tan(seg_ang * 0.5) + 0.10

	for i in range(segs):
		var a := seg_ang * float(i)
		var yaw := -rad_to_deg(a)
		var seg := _make_group("BalconySeg_%02d" % i, grp)
		seg.rotation_degrees = Vector3(0.0, yaw, 0.0)

		# Cantilevered granite balcony slab & salt-limestone outer coping curb
		_add_box(seg, "DeckSlab", Vector3(1.55, 0.32, chord_mid), Vector3(r_mid, -0.16, 0.0), mats["granite"])
		_add_box(seg, "OuterCurb", Vector3(0.28, 0.18, chord_out), Vector3(r_outer - 0.10, 0.06, 0.0), mats["sill"])
		# Top & mid cast-iron handrails
		_add_box(seg, "TopRail", Vector3(0.08, 0.08, chord_out), Vector3(r_outer - 0.05, 1.12, 0.0), mats["iron"])
		_add_box(seg, "MidRail", Vector3(0.06, 0.06, chord_out), Vector3(r_outer - 0.05, 0.58, 0.0), mats["iron"])

		# Ornate cast-iron corbel bracket supporting balcony overhang
		_add_box(seg, "CorbelWallPlate", Vector3(0.14, 1.35, 0.32), Vector3(4.35, -0.95, 0.0), mats["iron"])
		_add_box(seg, "CorbelDiagonalArm", Vector3(1.75, 0.22, 0.22), Vector3(5.05, -0.82, 0.0), mats["iron"], Vector3(0.0, 0.0, 36.0))
		_add_cyl(seg, "CorbelScroll", 0.20, 0.20, 0.24, Vector3(4.72, -1.18, 0.0), mats["iron"], Vector3(90.0, 0.0, 0.0), 12)

# ── 3. Foghorn Terrace (+24m) Twin-Horn Cast-Iron Foghorn & Air Tanks ────────

func _build_foghorn_terrace_assembly(mats: Dictionary) -> void:
	var grp := _make_group("FoghornTerraceAssembly")
	grp.position = Vector3(tower_center_xz.x - 4.2, 24.0, tower_center_xz.y + 3.6)

	# Heavy granite & salt-crusted mounting plinth on E2(+24m) watch terrace
	_add_box(grp, "FoghornPlinth", Vector3(3.2, 0.42, 2.8), Vector3(0.0, 0.21, 0.0), mats["granite"])
	_add_box(grp, "SaltCrustTrim", Vector3(3.26, 0.08, 2.86), Vector3(0.0, 0.06, 0.0), mats["salt"], Vector3.ZERO, false)

	# Central cast-iron diaphone reed soundbox & swivel turret
	var horn_base := _make_group("TwinCastIronFoghorn", grp)
	horn_base.position = Vector3(-0.35, 1.35, 0.25)
	_add_cyl(horn_base, "TurretPedestal", 0.32, 0.42, 0.95, Vector3(0.0, -0.45, 0.0), mats["iron"], Vector3.ZERO, 16)
	_add_cyl(horn_base, "DiaphoneChamber", 0.42, 0.42, 0.72, Vector3.ZERO, mats["iron"], Vector3(0.0, 0.0, 90.0), 18)
	_add_cyl(horn_base, "BrassReedCollar", 0.28, 0.28, 0.16, Vector3(0.0, 0.42, 0.0), mats["brass"], Vector3.ZERO, 14)

	# Twin giant flared cast-iron foghorn trumpets aimed seaward (South-West & West-South-West)
	for hi in range(2):
		var yaw_deg := -15.0 if hi == 0 else -75.0
		var trumpet := _make_group("FoghornTrumpet_%d" % hi, horn_base)
		trumpet.rotation_degrees = Vector3(8.0, yaw_deg, 0.0)
		_add_cyl(trumpet, "Throat", 0.24, 0.18, 0.75, Vector3(0.0, 0.0, 0.55), mats["iron"], Vector3(90.0, 0.0, 0.0), 16)
		_add_cyl(trumpet, "MidCone", 0.44, 0.24, 0.95, Vector3(0.0, 0.0, 1.38), mats["iron"], Vector3(90.0, 0.0, 0.0), 20)
		_add_cyl(trumpet, "FlareBell", 0.72, 0.44, 0.85, Vector3(0.0, 0.0, 2.25), mats["iron"], Vector3(90.0, 0.0, 0.0), 24)
		_add_torus(trumpet, "BellMouthRim", 0.64, 0.76, Vector3(0.0, 0.0, 2.66), mats["brass"], Vector3(90.0, 0.0, 0.0))

	# Twin riveted compressed-air receiver tanks + brass safety valves & pressure dial
	for ti in range(2):
		var tx := 0.85
		var tz := -0.65 + float(ti) * 1.15
		var tank := _make_group("CompressedAirTank_%d" % ti, grp)
		tank.position = Vector3(tx, 1.62, tz)
		_add_cyl(tank, "TankShell", 0.44, 0.44, 2.15, Vector3.ZERO, mats["iron"], Vector3.ZERO, 20)
		_add_cyl(tank, "TopDome", 0.26, 0.44, 0.26, Vector3(0.0, 1.20, 0.0), mats["iron"], Vector3.ZERO, 20)
		_add_cyl(tank, "BotDome", 0.44, 0.26, 0.26, Vector3(0.0, -1.20, 0.0), mats["iron"], Vector3.ZERO, 20)
		_add_torus(tank, "RivetBandTop", 0.42, 0.47, Vector3(0.0, 0.75, 0.0), mats["brass"])
		_add_torus(tank, "RivetBandBot", 0.42, 0.47, Vector3(0.0, -0.75, 0.0), mats["brass"])
		_add_cyl(tank, "BrassSafetyValve", 0.08, 0.08, 0.34, Vector3(0.0, 1.48, 0.0), mats["brass"], Vector3.ZERO, 10)

	# Connecting high-pressure brass manifold + pressure gauge dial & handwheel
	_add_cyl(grp, "AirFeedPipe", 0.09, 0.09, 1.35, Vector3(0.25, 1.35, -0.15), mats["brass"], Vector3(0.0, 0.0, 90.0), 12)
	_add_cyl(grp, "AirPressureGauge", 0.16, 0.16, 0.08, Vector3(0.30, 1.68, -0.15), mats["porcelain"], Vector3(90.0, 0.0, 0.0), 14, false)
	_add_torus(grp, "AirReleaseHandwheel", 0.18, 0.24, Vector3(0.30, 1.05, 0.15), mats["brass"], Vector3(90.0, 0.0, 0.0))

# ── 4. Four Overhead Copper Optical Light-Guide Pipes (F03 / F07 / F08 / UP) ─

func _build_four_copper_optic_pipes(mats: Dictionary) -> void:
	var grp := _make_group("CopperOpticGuidePipes")
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y

	var horiz_specs: Array[Dictionary] = [
		{"name": "OpticPipe_N_to_F03", "dir": Vector3(0.0, 0.0, -1.0), "yaw": 0.0},
		{"name": "OpticPipe_E_to_F08", "dir": Vector3(1.0, 0.0, 0.0), "yaw": -90.0},
		{"name": "OpticPipe_S_to_F07", "dir": Vector3(0.0, 0.0, 1.0), "yaw": 180.0},
	]

	for spec in horiz_specs:
		var p_node := _make_group(spec["name"], grp)
		p_node.position = Vector3(cx, 28.8, cz)
		p_node.rotation_degrees = Vector3(0.0, spec["yaw"], 0.0)

		# Overhead horizontal cantilevered copper light-guide tube extending outward from lantern room
		_add_cyl(p_node, "HorizontalTube", 0.17, 0.17, 5.2, Vector3(0.0, 0.0, -5.2), mats["brass"], Vector3(90.0, 0.0, 0.0), 16)
		# Vertical elbow drop along exterior wall down to E2(+8m) splice level
		_add_cyl(p_node, "VerticalDropTube", 0.17, 0.17, 20.8, Vector3(0.0, -10.4, -6.55), mats["brass"], Vector3.ZERO, 16)
		# Elbow prism box at corner
		_add_box(p_node, "PrismElbowBox", Vector3(0.48, 0.48, 0.48), Vector3(0.0, 0.0, -6.55), mats["iron"])
		# Brass flanges & cantilevered iron wall brackets along drop
		for fi in range(6):
			var fy := -1.8 - float(fi) * 3.5
			_add_cyl(p_node, "Flange_%d" % fi, 0.25, 0.25, 0.10, Vector3(0.0, fy, -6.55), mats["brass"], Vector3.ZERO, 14)
			_add_box(p_node, "WallBracket_%d" % fi, Vector3(0.32, 0.14, 0.72), Vector3(0.0, fy, -6.18), mats["iron"], Vector3.ZERO, false)
		# End optical lens cap & porcelain direction tag
		_add_cyl(p_node, "EndPrismLens", 0.15, 0.15, 0.06, Vector3(0.0, 0.0, -7.82), mats["glass"], Vector3(90.0, 0.0, 0.0), 14, false)
		_add_box(p_node, "DirectionPlaque", Vector3(0.44, 0.22, 0.04), Vector3(0.0, 0.34, -6.55), mats["porcelain"], Vector3.ZERO, false)

	# 4th Pipe: Vertical Zenith Copper Optical Guide rising straight up from lantern roof (y = 30.8..35.2m)
	var zenith := _make_group("OpticPipe_UP_Zenith", grp)
	zenith.position = Vector3(cx, 30.8, cz)
	_add_cyl(zenith, "ZenithTube", 0.20, 0.22, 4.4, Vector3(0.0, 2.2, 0.0), mats["brass"], Vector3.ZERO, 18)
	_add_cyl(zenith, "ZenithFlange_Low", 0.32, 0.32, 0.12, Vector3(0.0, 0.8, 0.0), mats["iron"], Vector3.ZERO, 16)
	_add_cyl(zenith, "ZenithFlange_Mid", 0.30, 0.30, 0.12, Vector3(0.0, 2.4, 0.0), mats["iron"], Vector3.ZERO, 16)
	_add_cyl(zenith, "ZenithLensCrown", 0.26, 0.22, 0.28, Vector3(0.0, 4.45, 0.0), mats["glass"], Vector3.ZERO, 16, false)

# ── 5. MultiMeshInstance3D: Mullion Rivets, Granite Cramps & Balusters (>=160)

func _build_multimesh_lighthouse_details(mats: Dictionary) -> void:
	var grp := _make_group("BatchedLighthouseDetails")
	var cx := tower_center_xz.x
	var cz := tower_center_xz.y

	# 5a. 72 Lantern Room Mullion Rivets (12 mullions x 6 tiers at y = 28.4..31.8m)
	var rivet_xforms: Array[Transform3D] = []
	for mi in range(12):
		var a := TAU * float(mi) / 12.0
		var r_m := 4.12
		for ti in range(6):
			var ry := 28.45 + float(ti) * 0.62
			rivet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(cx + cos(a) * r_m, ry, cz + sin(a) * r_m)))

	var mm_rivets := MultiMesh.new()
	mm_rivets.transform_format = MultiMesh.TRANSFORM_3D
	var r_mesh := SphereMesh.new()
	r_mesh.radius = 0.042
	r_mesh.height = 0.084
	r_mesh.radial_segments = 8
	r_mesh.rings = 4
	mm_rivets.mesh = r_mesh
	mm_rivets.instance_count = rivet_xforms.size() # 72 rivets
	for idx in range(rivet_xforms.size()):
		mm_rivets.set_instance_transform(idx, rivet_xforms[idx])

	var mmi_rivets := MultiMeshInstance3D.new()
	mmi_rivets.name = "LanternMullionRivetsMultiMesh"
	mmi_rivets.multimesh = mm_rivets
	mmi_rivets.material_override = mats["iron"]
	mmi_rivets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_rivets)

	# 5b. 96 Ar-Men Dovetail Granite Iron Cramps (8 vertical masonry courses x 12 cramps around tower)
	var cramp_xforms: Array[Transform3D] = []
	for ci in range(8):
		var cy := 1.0 + float(ci) * 3.15
		var r_course := lerpf(6.05, 4.45, float(ci) / 7.0)
		for si in range(12):
			var a := TAU * float(si) / 12.0 + float(ci % 2) * (PI / 12.0)
			var pos := Vector3(cx + cos(a) * r_course, cy, cz + sin(a) * r_course)
			var b := Basis(Vector3.UP, -a)
			cramp_xforms.append(Transform3D(b, pos))

	var mm_cramps := MultiMesh.new()
	mm_cramps.transform_format = MultiMesh.TRANSFORM_3D
	var c_mesh := BoxMesh.new()
	c_mesh.size = Vector3(0.10, 0.14, 0.42)
	mm_cramps.mesh = c_mesh
	mm_cramps.instance_count = cramp_xforms.size() # 96 cramps
	for idx in range(cramp_xforms.size()):
		mm_cramps.set_instance_transform(idx, cramp_xforms[idx])

	var mmi_cramps := MultiMeshInstance3D.new()
	mmi_cramps.name = "GraniteDovetailCrampsMultiMesh"
	mmi_cramps.multimesh = mm_cramps
	mmi_cramps.material_override = mats["iron"]
	mmi_cramps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_cramps)

	# 5c. 36 Outer Balcony Cast-Iron Baluster Posts (r = 5.90m, y = 28.0..29.12m)
	var bal_xforms: Array[Transform3D] = []
	for bi in range(36):
		var a := TAU * float(bi) / 36.0
		bal_xforms.append(Transform3D(Basis.IDENTITY, Vector3(cx + cos(a) * 5.90, 28.56, cz + sin(a) * 5.90)))

	var mm_bal := MultiMesh.new()
	mm_bal.transform_format = MultiMesh.TRANSFORM_3D
	var b_mesh := CylinderMesh.new()
	b_mesh.top_radius = 0.032
	b_mesh.bottom_radius = 0.036
	b_mesh.height = 1.12
	b_mesh.radial_segments = 8
	mm_bal.mesh = b_mesh
	mm_bal.instance_count = bal_xforms.size() # 36 balusters (total 204 instances >= 160)
	for idx in range(bal_xforms.size()):
		mm_bal.set_instance_transform(idx, bal_xforms[idx])

	var mmi_bal := MultiMeshInstance3D.new()
	mmi_bal.name = "BalconyBalustersMultiMesh"
	mmi_bal.multimesh = mm_bal
	mmi_bal.material_override = mats["iron"]
	mmi_bal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_bal)
