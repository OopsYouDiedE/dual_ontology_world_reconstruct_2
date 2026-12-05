@tool
class_name F10NaveFloorCryptAndOrganComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道（S04-01，36×24×20m）—
## 1) E0(0m) 中殿主道与南北侧廊深灰石板地面（浅色踩道路标）、东端圣坛橡木栅栏与 <=28° 台阶斜坡、变体 C 崩落石棂碎石堆
## 2) E-1(-4m) 肋拱地穴与墓室边廊（16 座束柱厚重基座 + 矮石拱 + 西端衔接 F10_W_Em1 开放通道）
## 3) 沿束柱明敷锡铅管风琴风管群、风箱室歧管与悬垂铜香炉

const F10Mat := preload("res://levels/liminal_64/batch_02/f10/F10Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 20.0)),
		to_plan(Vector3(0.0, 0.0, 20.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F10Mat.forged_iron_rod(),
		"flagstone": F10Mat.dark_flagstone(),
		"limestone": F10Mat.warm_gray_limestone(),
		"coping": F10Mat.honed_white_coping(),
		"brass": F10Mat.brass_bell_winch(),
		"copper": F10Mat.red_copper_weight(),
		"pewter": F10Mat.pewter_organ_pipe(),
		"oak": F10Mat.aged_oak_tiebeam(),
		"amber": F10Mat.lantern_amber_glow(),
	}

	_build_e0_nave_floor_and_altar(mats)
	_build_em1_ribbed_crypt(mats)
	_build_organ_pipes_bellows_and_censers(mats)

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

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 16, cast_shadow: bool = true) -> MeshInstance3D:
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

func _add_walkable_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.add_to_group(&"walkable")
	parent.add_child(sb)
	_add_box(sb, "Mesh", size, Vector3.ZERO, mat)
	var col := CollisionShape3D.new()
	col.name = "Col"
	var bx := BoxShape3D.new()
	bx.size = size
	col.shape = bx
	sb.add_child(col)
	return sb

# ── 1. E0(0m) Nave Flagstone Floor, East Oak Altar Rail & Variant C Rubble ───

func _build_e0_nave_floor_and_altar(mats: Dictionary) -> void:
	var grp := _make_group("E0_NaveFloorAndAltar")

	# Main 36x20m dark flagstone nave & side-aisle floor (walkable)
	_add_walkable_box(grp, "E0_FlagstoneMainSlab", Vector3(36.0, 0.56, 20.0), Vector3(18.0, -0.28, 10.0), mats["flagstone"])

	# Pale honed-stone tread path markers (no yellow paint: central nave axis + N & S side-aisle paths)
	var tread_xforms: Array[Transform3D] = []
	for i in range(16):
		var tx := 1.4 + float(i) * 1.85
		tread_xforms.append(Transform3D(Basis.IDENTITY, Vector3(tx, 0.012, 10.0)))
		tread_xforms.append(Transform3D(Basis.IDENTITY, Vector3(tx, 0.012, 2.6)))
		tread_xforms.append(Transform3D(Basis.IDENTITY, Vector3(tx, 0.012, 17.4)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var t_mesh := BoxMesh.new()
	t_mesh.size = Vector3(1.35, 0.02, 1.15)
	mm.mesh = t_mesh
	mm.instance_count = tread_xforms.size()
	for idx in range(tread_xforms.size()):
		mm.set_instance_transform(idx, tread_xforms[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PaleStoneTreadPathsMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mats["coping"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi)

	# East Altar Dais (x = 31.3..35.4, z = 5.8..14.2, y = +0.60m) + 3 visual steps + <=28 deg ramp clip
	_add_walkable_box(grp, "EastAltarDais", Vector3(4.1, 0.60, 8.4), Vector3(33.35, 0.30, 10.0), mats["limestone"])
	_add_box(grp, "AltarStep_1", Vector3(0.60, 0.20, 8.4), Vector3(29.80, 0.10, 10.0), mats["coping"])
	_add_box(grp, "AltarStep_2", Vector3(0.60, 0.40, 8.4), Vector3(30.40, 0.20, 10.0), mats["limestone"])
	_add_box(grp, "AltarStep_3", Vector3(0.60, 0.60, 8.4), Vector3(31.00, 0.30, 10.0), mats["coping"])

	# Smooth 18.4-deg walkable ramp clip over the 3 altar steps (rise 0.60m / run 1.80m -> 18.43 deg <= 28 deg)
	var ramp_sb := StaticBody3D.new()
	ramp_sb.name = "AltarStepsRampClip"
	ramp_sb.position = Vector3(30.40, 0.24, 10.0)
	ramp_sb.rotation_degrees = Vector3(0.0, 0.0, 18.43)
	ramp_sb.add_to_group(&"walkable")
	grp.add_child(ramp_sb)
	var rcol := CollisionShape3D.new()
	rcol.name = "ColRamp"
	var rbox := BoxShape3D.new()
	rbox.size = Vector3(1.90, 0.14, 8.4)
	rcol.shape = rbox
	ramp_sb.add_child(rcol)

	# Stone high altar table atop East dais
	_add_box(grp, "HighAltarBase", Vector3(1.4, 1.05, 3.6), Vector3(33.8, 1.125, 10.0), mats["limestone"])
	_add_box(grp, "HighAltarMensa", Vector3(1.65, 0.16, 3.9), Vector3(33.8, 1.72, 10.0), mats["coping"])

	# East Sanctuary Aged Oak Screen / Communion Rail (x = 29.35, N & S wings with 2.4m central opening)
	for side_z: float in [-1.0, 1.0]:
		var wz := 10.0 + side_z * 2.85
		var tag := "N" if side_z < 0.0 else "S"
		var rail := _make_group("AltarOakRail_%s" % tag, grp)
		rail.position = Vector3(29.35, 0.0, wz)
		_add_box(rail, "OakBasePlinth", Vector3(0.24, 0.22, 3.1), Vector3(0.0, 0.11, 0.0), mats["oak"])
		_add_box(rail, "OakTopRail", Vector3(0.26, 0.14, 3.1), Vector3(0.0, 1.15, 0.0), mats["oak"])
		_add_box(rail, "BrassGateLatch", Vector3(0.10, 0.16, 0.14), Vector3(0.0, 0.96, -side_z * 1.56), mats["brass"], Vector3.ZERO, false)
		for bi in range(6):
			var bz := -1.35 + float(bi) * 0.54
			_add_box(rail, "OakBaluster_%d" % bi, Vector3(0.12, 0.92, 0.12), Vector3(0.0, 0.64, bz), mats["oak"])

	# Variant C (C_HourlyTraceryRift): Fallen Gothic window tracery & stone rubble partially blocking nave center
	# Side aisles (z < 5.0 and z > 15.0) remain completely unobstructed for bypass traversal.
	if variant_mode == 2:
		var rub := _make_group("VariantC_CollapsedTraceryRubble", grp)
		rub.position = Vector3(19.0, 0.0, 10.0)
		var chunks: Array[Dictionary] = [
			{"s": Vector3(2.8, 1.35, 2.2), "p": Vector3(0.0, 0.65, 0.0), "r": Vector3(6.0, 18.0, -8.0), "m": "limestone"},
			{"s": Vector3(1.9, 1.10, 1.8), "p": Vector3(-1.4, 0.52, -1.1), "r": Vector3(-12.0, 35.0, 10.0), "m": "limestone"},
			{"s": Vector3(2.1, 0.95, 1.6), "p": Vector3(1.3, 0.46, 1.2), "r": Vector3(14.0, -24.0, 7.0), "m": "coping"},
			{"s": Vector3(0.45, 3.6, 0.45), "p": Vector3(-0.3, 0.92, 1.5), "r": Vector3(72.0, 22.0, 15.0), "m": "coping"},
			{"s": Vector3(0.42, 3.2, 0.42), "p": Vector3(0.9, 0.85, -1.4), "r": Vector3(-68.0, -30.0, -12.0), "m": "limestone"},
			{"s": Vector3(1.2, 0.62, 1.1), "p": Vector3(-2.1, 0.30, 0.9), "r": Vector3(5.0, 42.0, -4.0), "m": "limestone"},
			{"s": Vector3(1.1, 0.58, 1.2), "p": Vector3(2.2, 0.28, -0.8), "r": Vector3(-6.0, -48.0, 9.0), "m": "coping"},
		]
		for ci in range(chunks.size()):
			var c: Dictionary = chunks[ci]
			_add_box(rub, "RubbleChunk_%02d" % ci, c["s"], c["p"], mats[c["m"]], c["r"])
		var rsb := StaticBody3D.new()
		rsb.name = "RubbleBlockCollider"
		rub.add_child(rsb)
		var rcol_b := CollisionShape3D.new()
		rcol_b.name = "ColRubble"
		var rbx := BoxShape3D.new()
		rbx.size = Vector3(4.8, 1.45, 4.6)
		rcol_b.shape = rbx
		rcol_b.position = Vector3(0.0, 0.72, 0.0)
		rsb.add_child(rcol_b)

# ── 2. E-1(-4m) Rib-Vaulted Crypt & Tomb Side Corridors ──────────────────────

func _build_em1_ribbed_crypt(mats: Dictionary) -> void:
	var grp := _make_group("Em1_RibbedCryptAndTombs")

	# Full 36x20m crypt flagstone floor (walkable, west end connects cleanly to F10_W_Em1 AP_Gallery 6x4)
	_add_walkable_box(grp, "Em1_CryptFloorSlab", Vector3(36.0, 0.60, 20.0), Vector3(18.0, -4.30, 10.0), mats["flagstone"])
	# West port F10_W_Em1 threshold stone sill (x = 0..2, z = 7..13)
	_add_box(grp, "WestCryptPortThreshold", Vector3(1.4, 0.06, 6.2), Vector3(0.7, -3.98, 10.0), mats["coping"], Vector3.ZERO, false)

	# 16 Heavy Clustered-Pier Foundation Plinths (2 rows z=5.5 & 14.5, 8 bays x=4..32) + Low Crypt Stone Arches
	for bay in range(1, 9):
		var px := float(bay) * 4.0
		for z_pos: float in [5.5, 14.5]:
			var tag := "N" if z_pos < 10.0 else "S"
			var pier := _make_group("CryptPier_%02d_%s" % [bay, tag], grp)
			pier.position = Vector3(px, -4.0, z_pos)
			_add_box(pier, "BasePlinth", Vector3(2.15, 0.65, 2.15), Vector3(0.0, 0.325, 0.0), mats["limestone"])
			_add_box(pier, "ShaftBlock", Vector3(1.65, 2.85, 1.65), Vector3(0.0, 2.075, 0.0), mats["limestone"])
			_add_box(pier, "CapitalBlock", Vector3(2.05, 0.45, 2.05), Vector3(0.0, 3.72, 0.0), mats["coping"])

			var sb := StaticBody3D.new()
			sb.name = "PierCol"
			pier.add_child(sb)
			var col := CollisionShape3D.new()
			col.name = "Col"
			var bx := BoxShape3D.new()
			bx.size = Vector3(1.85, 3.95, 1.85)
			col.shape = bx
			col.position = Vector3(0.0, 1.98, 0.0)
			sb.add_child(col)

		# Transverse low stone crypt rib arch spanning central nave (z = 5.5 .. 14.5) at y = -0.55m
		_add_box(grp, "CryptTransverseRib_%02d" % bay, Vector3(0.62, 0.58, 9.0),
			Vector3(px, -0.55, 10.0), mats["limestone"])
		# Longitudinal side-aisle crypt arch ribs linking adjacent piers
		if bay < 8:
			_add_box(grp, "CryptLongRib_N_%02d" % bay, Vector3(4.0, 0.52, 0.56), Vector3(px + 2.0, -0.58, 5.5), mats["limestone"])
			_add_box(grp, "CryptLongRib_S_%02d" % bay, Vector3(4.0, 0.52, 0.56), Vector3(px + 2.0, -0.58, 14.5), mats["limestone"])

	# 6 Stone Tomb Sarcophagi tucked along the outer N & S crypt walls (leaving West port & walkways clear)
	for ti in range(3):
		var tx := 10.0 + float(ti) * 8.0
		for z_wall: float in [1.45, 18.55]:
			var st := "N" if z_wall < 10.0 else "S"
			_add_box(grp, "CryptTomb_%d_%s" % [ti, st], Vector3(2.4, 0.92, 1.15), Vector3(tx, -3.54, z_wall), mats["limestone"])
			_add_box(grp, "CryptTombLid_%d_%s" % [ti, st], Vector3(2.58, 0.18, 1.28), Vector3(tx, -2.99, z_wall), mats["coping"])

# ── 3. Exposed Pewter Organ Pipes, Bellows Manifold & Hanging Brass Censers ──

func _build_organ_pipes_bellows_and_censers(mats: Dictionary) -> void:
	var grp := _make_group("OrganPipesBellowsAndCensers")
	var is_var_b := (variant_mode == 1)

	# 3a. Exposed pewter organ windpipe clusters strapped along 6 pairs of nave piers (x = 8..28)
	for bay in range(2, 8):
		var px := float(bay) * 4.0
		for side_z: float in [-1.0, 1.0]:
			var pz := 10.0 + side_z * 4.15
			var tag := "N" if side_z < 0.0 else "S"
			var cluster := _make_group("OrganPipeCluster_%02d_%s" % [bay, tag], grp)
			cluster.position = Vector3(px, 1.2, pz)

			# Windchest manifold box at base of pipe cluster
			_add_box(cluster, "Windchest", Vector3(1.65, 0.46, 0.44), Vector3(0.0, 0.23, 0.0), mats["oak"])
			# 5 graduated pewter organ pipes (tallest in center, stepped down to sides)
			for pi in range(5):
				var ox := -0.64 + float(pi) * 0.32
				var pipe_h := 10.6 - absf(float(pi - 2)) * 1.45
				var pipe_r := 0.13 - absf(float(pi - 2)) * 0.015
				_add_cyl(cluster, "PewterPipe_%d" % pi, pipe_r, pipe_r, pipe_h,
					Vector3(ox, 0.55 + pipe_h * 0.5, 0.0), mats["pewter"], Vector3.ZERO, 12)
				# Tapered pipe foot & brass labium lip
				_add_cyl(cluster, "PipeFoot_%d" % pi, pipe_r, 0.04, 0.45,
					Vector3(ox, 0.45, 0.0), mats["brass"], Vector3.ZERO, 10, false)
			# Forged-iron retaining bands strapping pipes to pier
			_add_box(cluster, "PipeBand_Low", Vector3(1.75, 0.10, 0.36), Vector3(0.0, 3.6, 0.0), mats["iron"], Vector3.ZERO, false)
			_add_box(cluster, "PipeBand_High", Vector3(1.75, 0.10, 0.36), Vector3(0.0, 7.2, 0.0), mats["iron"], Vector3.ZERO, false)

	# 3b. Organ Bellows Chamber & Horizontal Pewter Distribution Manifold (North side aisle, z = 1.65)
	var bellows := _make_group("OrganBellowsManifold", grp)
	bellows.position = Vector3(18.0, 0.0, 1.65)
	# Long horizontal pewter feeder trunk spanning x = 6..30 (local -12..+12)
	_add_cyl(bellows, "MainWindTrunk", 0.24, 0.24, 24.0, Vector3(0.0, 3.25, 0.0), mats["pewter"], Vector3(0.0, 0.0, 90.0), 16)
	var lift_b := 0.48 if is_var_b else 0.08
	for bi in range(3):
		var bx := -5.0 + float(bi) * 5.0
		_add_box(bellows, "BellowsFrame_%d" % bi, Vector3(3.2, 0.85, 1.65), Vector3(bx, 0.425, 0.0), mats["oak"])
		_add_box(bellows, "BellowsTopLeaf_%d" % bi, Vector3(3.1, 0.32, 1.55),
			Vector3(bx, 1.05 + lift_b, 0.0), mats["oak"], Vector3(0.0, 0.0, -6.0 if is_var_b else 2.0))
		# Heavy red-copper pressure counterweight sphere atop each bellows leaf
		_add_cyl(bellows, "CopperWeight_%d" % bi, 0.34, 0.34, 0.42,
			Vector3(bx, 1.48 + lift_b, 0.0), mats["copper"], Vector3.ZERO, 16)
		# Vertical riser feeding into main horizontal wind trunk
		_add_cyl(bellows, "BellowsRiser_%d" % bi, 0.15, 0.15, 2.2, Vector3(bx, 2.2, 0.0), mats["pewter"], Vector3.ZERO, 12)
	if is_var_b:
		_add_cyl(bellows, "PressureActiveIndicator", 0.16, 0.16, 0.22, Vector3(0.0, 3.62, 0.26), mats["amber"], Vector3(90.0, 0.0, 0.0), 12, false)

	# 3c. Three Hanging Brass Gothic Censers suspended along nave centerline (z = 10.0)
	for ci in range(3):
		var cx := 10.0 + float(ci) * 8.0
		var censer := _make_group("HangingBrassCenser_%d" % ci, grp)
		censer.position = Vector3(cx, 3.4, 10.0)
		# Forged-iron suspension chain rising 14.4m to the vault boss
		_add_cyl(censer, "SuspensionChain", 0.028, 0.028, 14.4, Vector3(0.0, 7.6, 0.0), mats["iron"], Vector3.ZERO, 8, false)
		# Ornate tiered brass censer bowl + pierced conical lid + glowing ember core
		_add_cyl(censer, "CenserBaseCone", 0.36, 0.06, 0.36, Vector3(0.0, -0.34, 0.0), mats["brass"], Vector3.ZERO, 16)
		_add_cyl(censer, "CenserBowl", 0.44, 0.36, 0.34, Vector3(0.0, 0.0, 0.0), mats["brass"], Vector3.ZERO, 18)
		_add_cyl(censer, "CenserEmberGlow", 0.28, 0.28, 0.16, Vector3(0.0, 0.22, 0.0), mats["amber"], Vector3.ZERO, 12, false)
		_add_cyl(censer, "CenserSpireLid", 0.08, 0.42, 0.52, Vector3(0.0, 0.52, 0.0), mats["brass"], Vector3.ZERO, 16)
		for ch_i in range(3):
			var a := TAU * float(ch_i) / 3.0
			_add_cyl(censer, "BrassChain_%d" % ch_i, 0.015, 0.015, 0.88,
				Vector3(cos(a) * 0.26, 0.42, sin(a) * 0.26), mats["brass"], Vector3.ZERO, 6, false)
