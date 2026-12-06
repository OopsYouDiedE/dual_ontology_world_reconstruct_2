@tool
class_name F13TrestleShellAndTrackComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F13 · 木构过山车排架空腔（S02-07，48×20×24m）博览会围护基墙、重木排架主骨架与轨道承重梁复合构件：
## 1) 0.6m 博览会围护基墙 + 条形混凝土靴座 + 铸铁剪刀撑端框，精准留出 5 个开放端口：
##    W,E/E0 AP_Chasm(24×12)、N/E1 AP_Gallery(6×4)、S/E2 AP_Gallery(6×4)、N/E-1 AP_Nave(12×8)、UP/E3 AP_Shaft(24×12)
## 2) 4×4m 严密重木排架主骨架（0.5×0.5m 沥青深褐方木立柱 + MultiMeshInstance3D 批量立柱与 X 剪刀撑，
##    外围细木剪刀撑强制 CAST_SHADOW_OFF，人行净高 0–2.5m 严禁低斜撑）
## 3) 起伏过山车双轨重木承重梁（>=0.5m 实心截面，西端 E0 沿 24° 提升坡至中段 E3(+12m) 制动台，再弯道下俯至东端 E1(+4m)，配黑铁钢轨与枕木）
## 4) OccluderInstance3D 仅锚定实心地基挡土墙与检修站房（镂空排架禁遮挡）

const F13Mats := preload("res://levels/liminal_64/batch_02/f13/F13Materials.gd")

@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Trestle Envelope")
@export var hall_length: float = 48.0:
	set(v):
		hall_length = maxf(32.0, v)
		shape_changed()
@export var hall_width: float = 24.0:
	set(v):
		hall_width = maxf(16.0, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [hall_length, hall_width, base_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(hall_length, 0.0, 0.0)),
		to_plan(Vector3(hall_length, 0.0, hall_width)),
		to_plan(Vector3(0.0, 0.0, hall_width)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_conc := F13Mats.concrete_boot_wall()
	var m_gravel := F13Mats.gravel_trench_bed()
	var m_pine := F13Mats.asphalt_dark_pine()
	var m_catwalk := F13Mats.gray_pine_catwalk()
	var m_edge := F13Mats.bleached_hardwood_edge()
	var m_iron := F13Mats.black_iron_bolt()
	var m_brass := F13Mats.brass_brake_lever()
	var m_plaque := F13Mats.porcelain_zone_plaque()
	var m_car := F13Mats.redwood_coaster_car()

	var root := _make_group("F13TrestleShellAndTrackRoot")
	_build_base_walls_and_boots(root, m_conc, m_gravel, m_iron, m_plaque)
	_build_4x4_timber_trestle_multimesh(root, m_pine, m_iron)
	_build_coaster_track_girders(root, m_pine, m_catwalk, m_edge, m_iron, m_brass, m_car)

# ── 1. 0.6m Fairground Retaining Walls, Concrete Boots & Maintenance Station ──

func _build_base_walls_and_boots(
	root: Node3D,
	m_conc: StandardMaterial3D,
	m_gravel: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_plaque: StandardMaterial3D
) -> void:
	var bg := Node3D.new()
	bg.name = "FairgroundBaseWallsAndBoots"
	root.add_child(bg)

	var l := hall_length  # 48.0m
	var w := hall_width   # 24.0m
	var wt := 0.6

	# E-1 (-4.0m) gravel maintenance trench bed
	_add_solid_box(bg, "GravelTrenchFloor", Vector3(l * 0.5, base_y - 0.30, w * 0.5), Vector3(l, 0.60, w), m_gravel)

	# North retaining base wall (z=0.3, y=-4..4m): leaves N/E-1 AP_Nave(12x8) open at x in [18..30]!
	# Also leaves N/E1 AP_Gallery(6x4) open above y=4m at x in [21..27].
	_add_solid_box(bg, "NorthWall_West", Vector3(9.0, 0.0, wt * 0.5), Vector3(18.0, 8.0, wt), m_conc)
	_add_solid_box(bg, "NorthWall_East", Vector3(39.0, 0.0, wt * 0.5), Vector3(18.0, 8.0, wt), m_conc)
	_add_occluder(bg, "NorthRetainOcc_W", Vector3(9.0, 0.0, wt * 0.5), Vector3(17.4, 7.6, 0.52))
	_add_occluder(bg, "NorthRetainOcc_E", Vector3(39.0, 0.0, wt * 0.5), Vector3(17.4, 7.6, 0.52))

	# South retaining base wall (z=23.7, y=-4..4m, solid; S/E2 AP_Gallery(6x4) at y=8..12 is open above!)
	_add_solid_box(bg, "SouthWall_Retain", Vector3(l * 0.5, 0.0, w - wt * 0.5), Vector3(l, 8.0, wt), m_conc)
	_add_occluder(bg, "SouthRetainOcc", Vector3(l * 0.5, 0.0, w - wt * 0.5), Vector3(l - 1.0, 7.6, 0.52))

	# West (x=0.3) & East (x=47.7): W,E/E0 AP_Chasm(24x12) 100% open at y=0..12m!
	# Only sub-grade curb (-4..0m) + overhead cast-iron end-frame portal header at y=12.6..14.4m
	for ecfg in [{"tag": "West", "xc": wt * 0.5}, {"tag": "East", "xc": l - wt * 0.5}]:
		var tag: String = ecfg["tag"]
		var xc: float = ecfg["xc"]
		_add_solid_box(bg, "EndSubCurb_%s" % tag, Vector3(xc, -2.0, w * 0.5), Vector3(wt, 4.0, w - wt * 2.0), m_conc)
		_add_mesh_box(bg, "EndFramePostN_%s" % tag, Vector3(xc, 7.0, 0.8), Vector3(0.55, 14.0, 0.55), Vector3.ZERO, m_iron)
		_add_mesh_box(bg, "EndFramePostS_%s" % tag, Vector3(xc, 7.0, w - 0.8), Vector3(0.55, 14.0, 0.55), Vector3.ZERO, m_iron)
		_add_mesh_box(bg, "EndFrameHeader_%s" % tag, Vector3(xc, 13.4, w * 0.5), Vector3(0.55, 0.75, w - 1.2), Vector3.ZERO, m_iron)

	# 6 Longitudinal Strip Concrete Footing Boots at z = 2, 6, 10, 14, 18, 22 (y = -4.0..0.0m)
	for bz: float in [2.0, 6.0, 10.0, 14.0, 18.0, 22.0]:
		_add_solid_box(bg, "StripBoot_Z%d" % int(bz), Vector3(l * 0.5, -3.55, bz), Vector3(l - 2.0, 0.90, 0.90), m_conc)

	# West Maintenance Station House (x: 1.0..6.6, z: 18.0..23.2, y: 0..4m) with OccluderInstance3D
	_add_solid_box(bg, "StationHouse_N", Vector3(3.8, 2.0, 18.3), Vector3(5.6, 4.0, 0.6), m_conc)
	_add_solid_box(bg, "StationHouse_E", Vector3(6.3, 2.0, 20.8), Vector3(0.6, 4.0, 4.4), m_conc)
	_add_solid_box(bg, "StationHouse_Roof", Vector3(3.8, 4.2, 20.6), Vector3(6.0, 0.5, 5.4), m_conc)
	_add_occluder(bg, "StationHouseOcc", Vector3(3.8, 2.0, 20.6), Vector3(5.2, 3.8, 4.6))
	_add_mesh_box(bg, "StationPlaque", Vector3(3.8, 3.2, 17.95), Vector3(1.4, 0.45, 0.06), Vector3.ZERO, m_plaque)

# ── 2. Strict 4x4m Heavy Timber Trestle Main Skeleton (MultiMeshInstance3D) ───

func _build_4x4_timber_trestle_multimesh(
	root: Node3D,
	m_pine: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var tr := Node3D.new()
	tr.name = "TimberTrestleSkeleton_4x4"
	root.add_child(tr)

	var xs: Array[float] = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0]
	var zs: Array[float] = [2.0, 6.0, 10.0, 14.0, 18.0, 22.0]

	# Collect transforms for 0.5x0.5m main timber columns (each 4.0m vertical bent module)
	var col_xforms: Array[Transform3D] = []
	var brace_xforms: Array[Transform3D] = []
	var bolt_xforms: Array[Transform3D] = []

	for xi in xs.size():
		var px: float = xs[xi]
		var peak_y := _track_y_at_x(px)
		var max_story := clampi(int(ceil((peak_y + 1.5) / 4.0)), 1, 4)

		for zi in zs.size():
			var pz: float = zs[zi]
			# Keep central E0 walkthrough aisle (z=10,14) unobstructed on y=0..4m where track is high
			for st in range(-1, max_story):
				var y0 := float(st) * 4.0
				if st == 0 and (zi == 2 or zi == 3) and px > 10.0:
					continue
				# Keep UP/E3 AP_Shaft(24x12) open in central upper zone
				if st >= 3 and px > 14.0 and px < 34.0 and (zi == 2 or zi == 3):
					continue
				col_xforms.append(Transform3D(Basis.IDENTITY, Vector3(px, y0 + 2.0, pz)))
				bolt_xforms.append(Transform3D(Basis.IDENTITY, Vector3(px, y0 + 3.9, pz)))

			# StaticBody3D collision on outer structural bent rows (z = 2, 6, 18, 22)
			if zi == 0 or zi == 1 or zi == 4 or zi == 5:
				var col_h := float(max_story + 1) * 4.0
				var sb := StaticBody3D.new()
				sb.name = "ColBody_%d_%d" % [xi, zi]
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(0.54, col_h, 0.54)
				cs.shape = bs
				cs.position = Vector3(px, base_y + col_h * 0.5, pz)
				sb.add_child(cs)
				tr.add_child(sb)

		# X-Diagonal Cross-Bracing ONLY at upper tiers (st >= 1 -> y >= 4.0m; ZERO low braces in 0–2.5m!)
		for st in range(1, max_story):
			var y0 := float(st) * 4.0
			for zi in [0, 4]:  # outer North (z:2..6) and South (z:18..22) bents
				var z0: float = zs[zi]
				var z1: float = zs[zi + 1]
				var diag_a := _beam_xform(Vector3(px, y0 + 0.2, z0), Vector3(px, y0 + 3.8, z1))
				var diag_b := _beam_xform(Vector3(px, y0 + 0.2, z1), Vector3(px, y0 + 3.8, z0))
				brace_xforms.append(diag_a)
				brace_xforms.append(diag_b)

	# 1) MultiMeshInstance3D for 0.5x0.5x4.0m main heavy timber columns
	var col_mmi := MultiMeshInstance3D.new()
	col_mmi.name = "TrestleColumnsMM"
	col_mmi.material_override = m_pine
	var col_mesh := BoxMesh.new()
	col_mesh.size = Vector3(0.50, 4.0, 0.50)
	var mm_col := MultiMesh.new()
	mm_col.transform_format = MultiMesh.TRANSFORM_3D
	mm_col.mesh = col_mesh
	mm_col.instance_count = col_xforms.size()
	for i in col_xforms.size():
		mm_col.set_instance_transform(i, col_xforms[i])
	col_mmi.multimesh = mm_col
	tr.add_child(col_mmi)

	# 2) MultiMeshInstance3D for peripheral thin X-diagonal braces (STRICTLY CAST_SHADOW_OFF!)
	var br_mmi := MultiMeshInstance3D.new()
	br_mmi.name = "TrestleXBracesMM"
	br_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	br_mmi.material_override = m_pine
	var br_mesh := BoxMesh.new()
	br_mesh.size = Vector3(0.16, 0.20, 5.40)
	var mm_br := MultiMesh.new()
	mm_br.transform_format = MultiMesh.TRANSFORM_3D
	mm_br.mesh = br_mesh
	mm_br.instance_count = brace_xforms.size()
	for i in brace_xforms.size():
		mm_br.set_instance_transform(i, brace_xforms[i])
	br_mmi.multimesh = mm_br
	tr.add_child(br_mmi)

	# 3) MultiMeshInstance3D for black-iron gusset bolt collars (CAST_SHADOW_OFF)
	var bl_mmi := MultiMeshInstance3D.new()
	bl_mmi.name = "TrestleIronCollarsMM"
	bl_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bl_mmi.material_override = m_iron
	var bl_mesh := BoxMesh.new()
	bl_mesh.size = Vector3(0.58, 0.22, 0.58)
	var mm_bl := MultiMesh.new()
	mm_bl.transform_format = MultiMesh.TRANSFORM_3D
	mm_bl.mesh = bl_mesh
	mm_bl.instance_count = bolt_xforms.size()
	for i in bolt_xforms.size():
		mm_bl.set_instance_transform(i, bolt_xforms[i])
	bl_mmi.multimesh = mm_bl
	tr.add_child(bl_mmi)

# ── 3. Undulating Twin-Rail Heavy Timber Coaster Girders (>=0.5m) + Iron Rails

func _build_coaster_track_girders(
	root: Node3D,
	m_pine: StandardMaterial3D,
	m_catwalk: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_car: StandardMaterial3D
) -> void:
	var tk := Node3D.new()
	tk.name = "CoasterTrackGirders"
	root.add_child(tk)

	# 24 track segments from x=1.0 (E0 0.4m) -> 24° lift hill -> peak brake deck x=27..31 (E3 +12m) -> curved drop -> East E1 (+4m)
	var segs := 24
	for s in segs:
		var t0 := float(s) / float(segs)
		var t1 := float(s + 1) / float(segs)
		var x0 := lerpf(1.0, hall_length - 1.0, t0)
		var x1 := lerpf(1.0, hall_length - 1.0, t1)
		var p0 := Vector3(x0, _track_y_at_x(x0), _track_z_at_x(x0))
		var p1 := Vector3(x1, _track_y_at_x(x1), _track_z_at_x(x1))
		var delta := p1 - p0
		var slen := delta.length() + 0.08
		var mid := (p0 + p1) * 0.5
		var xf := _beam_xform(p0, p1)

		# Heavy solid timber track girder (>= 0.55m x 0.55m solid section with StaticBody3D)
		_add_solid_xform_box(tk, "TrackGirder_%02d" % s, xf, Vector3(2.20, 0.56, slen), m_pine)
		# Twin black-iron steel running rails atop the solid timber girder
		var right := xf.basis.x.normalized()
		var up := xf.basis.y.normalized()
		_add_xform_box(tk, "SteelRailL_%02d" % s, Transform3D(xf.basis, mid - right * 0.72 + up * 0.34), Vector3(0.12, 0.14, slen), m_iron)
		_add_xform_box(tk, "SteelRailR_%02d" % s, Transform3D(xf.basis, mid + right * 0.72 + up * 0.34), Vector3(0.12, 0.14, slen), m_iron)
		# Timber sleeper cross-ties + brass lift-hill ratchet teeth on ascent (x < 27m)
		_add_xform_box(tk, "TrackSleeper_%02d" % s, Transform3D(xf.basis, mid + up * 0.29), Vector3(2.45, 0.10, 0.32), m_catwalk)
		if mid.x < 27.0:
			_add_xform_box(tk, "RatchetRack_%02d" % s, Transform3D(xf.basis, mid + up * 0.33), Vector3(0.28, 0.12, slen * 0.92), m_brass)

	# Variant B: Ratchet cart brake-clamps & brass stop-dogs deployed at E3 (+12m) peak brake station (x=29m)
	if variant_mode == 1:
		_add_solid_box(tk, "T4_BrakeClamp_VarB", Vector3(29.0, 12.55, 12.0), Vector3(3.4, 0.55, 2.6), m_brass)
		_add_mesh_box(tk, "T4_RedwoodBuffer_VarB", Vector3(30.8, 12.85, 12.0), Vector3(0.45, 0.85, 2.4), Vector3.ZERO, m_car)
	# Variant C: Jammed cart timber balks & broken catwalk splinters on E2 descent curve (x=37m)
	elif variant_mode == 2:
		_add_mesh_box(tk, "JammedBalk_VarC", Vector3(37.0, 8.9, 15.2), Vector3(2.8, 0.42, 0.42), Vector3(0.22, 0.45, -0.32), m_edge)
		_add_mesh_box(tk, "BrokenSplinter_VarC", Vector3(37.6, 8.5, 16.4), Vector3(2.2, 0.24, 1.1), Vector3(-0.35, 0.20, 0.28), m_edge)

func _track_y_at_x(x: float) -> float:
	# West E0 lift-hill foot is raised to 1.4m (not 0.4m) so the solid girder leaves >=1.5m walking headroom over spawn_entry (3,0,12)
	# West E0(1.4m) -> ~22° lift hill (x=1..27 -> y=1.4..12.0) -> peak plateau (x=27..31 -> y=12.0) -> descent to East E1(4.0m)
	if x <= 27.0:
		var t := clampf((x - 1.0) / 26.0, 0.0, 1.0)
		return lerpf(1.4, 12.0, t)
	elif x <= 31.0:
		return 12.0
	else:
		var t := clampf((x - 31.0) / 16.0, 0.0, 1.0)
		return lerpf(12.0, 4.0, t)

func _track_z_at_x(x: float) -> float:
	# Straight lift hill along z=12.0, then gentle spiral curve toward z=16.2 on the eastern descent back to z=12.0
	if x <= 31.0:
		return 12.0
	var t := clampf((x - 31.0) / 16.0, 0.0, 1.0)
	return 12.0 + sin(t * PI) * 4.2

# ── Helpers ───────────────────────────────────────────────────────────────────

func _beam_xform(p0: Vector3, p1: Vector3) -> Transform3D:
	var delta := p1 - p0
	var length := maxf(0.001, delta.length())
	var dir := delta / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	return Transform3D(Basis.looking_at(dir, up), (p0 + p1) * 0.5)

func _add_occluder(parent: Node3D, occ_name: String, pos: Vector3, sz: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	occ.name = occ_name
	var bo := BoxOccluder3D.new()
	bo.size = sz
	occ.occluder = bo
	occ.position = pos
	parent.add_child(occ)

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> Node3D:
	return _add_solid_xform_box(parent, node_name, Transform3D(Basis.IDENTITY, pos), sz, mat_res)

func _add_solid_xform_box(parent: Node3D, node_name: String, xf: Transform3D, sz: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_xform_box(parent, node_name, xf, sz, mat_res)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	mi.add_child(sb)
	return mi

func _add_xform_box(parent: Node3D, node_name: String, xf: Transform3D, sz: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.transform = xf
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _add_mesh_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi
