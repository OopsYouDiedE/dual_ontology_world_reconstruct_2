class_name AbyssVistaBuilder
extends RefCounted
## Builds the expanded pitch-black abyss enclosure, broken chasm canopy,
## deep shaft perspective piers/braces/light, and distant impossible megastructures
## + Level 2 (test_room_puzzle_hub) 9x9 floating room matrix foreshadowing.


static func build(root: Node3D, helpers: Dictionary) -> Dictionary:
	var add_box: Callable = helpers["add_box"]
	var make_mat: Callable = helpers["make_mat"]
	var make_emissive_mat: Callable = helpers["make_emissive_mat"]
	var scene_owner: Node = helpers.get("owner", root.owner if root.owner != null else root)

	var vista_root := Node3D.new()
	vista_root.name = "AbyssVistaRoot"
	root.add_child(vista_root)
	vista_root.owner = scene_owner

	var void_mat := _make_void_mat()
	var beam_mat: Material = make_mat.call(Color(0.24, 0.27, 0.30), 0.84)
	var cable_mat: Material = make_mat.call(Color(0.08, 0.10, 0.12), 0.72)
	var pier_mat: Material = make_mat.call(Color(0.20, 0.24, 0.27), 0.86)
	var brace_mat: Material = make_mat.call(Color(0.14, 0.19, 0.22), 0.66)
	var col_mat: Material = make_mat.call(Color(0.13, 0.17, 0.20), 0.88)
	var arch_mat: Material = make_mat.call(Color(0.16, 0.20, 0.24), 0.86)
	var room_mat: Material = make_mat.call(Color(0.14, 0.16, 0.20), 0.84)
	var grid_mat: Material = make_mat.call(Color(0.10, 0.15, 0.18), 0.72)

	var slit_warm_mat: Material = make_emissive_mat.call(
		Color(0.98, 0.84, 0.48), Color(1.0, 0.78, 0.36), 1.80
	)
	var slit_cyan_mat: Material = make_emissive_mat.call(
		Color(0.76, 0.96, 0.98), Color(0.52, 0.92, 0.96), 1.60
	)
	var room_amber_mat: Material = make_emissive_mat.call(
		Color(0.74, 0.48, 0.18), Color(0.96, 0.58, 0.16), 1.15
	)
	var emerald_beacon_mat: Material = make_emissive_mat.call(
		Color(0.18, 0.92, 0.56), Color(0.12, 0.96, 0.52), 2.60
	)

	# ── 1. Expanded PitchBlackAbyss Enclosure ──
	# Interior volume: x in [-48.0, 2.0], y in [-42.0, 34.0], z in [-36.0, 36.0]
	# East wall (x in [2.0, 2.20]) carves out bedroom/vent exclusion:
	# y in [-0.30, 4.20], z in [-16.0, 4.0] so bedroom/hallway/NightWell/vent are never occluded.
	var abyss_grp := _make_group(vista_root, "PitchBlackAbyss", scene_owner)
	var abyss_slabs: Array[Node3D] = [
		add_box.call(abyss_grp, "Abyss_Bottom", Vector3(-48.0, -42.20, -36.0), Vector3(2.0, -42.0, 36.0), void_mat, false),
		add_box.call(abyss_grp, "Abyss_Top", Vector3(-48.0, 34.0, -36.0), Vector3(2.0, 34.20, 36.0), void_mat, false),
		add_box.call(abyss_grp, "Abyss_North", Vector3(-48.0, -42.0, -36.20), Vector3(2.0, 34.0, -36.0), void_mat, false),
		add_box.call(abyss_grp, "Abyss_South", Vector3(-48.0, -42.0, 36.0), Vector3(2.0, 34.0, 36.20), void_mat, false),
		add_box.call(abyss_grp, "Abyss_West", Vector3(-48.20, -42.0, -36.0), Vector3(-48.0, 34.0, 36.0), void_mat, false),
		add_box.call(abyss_grp, "Abyss_East_Below", Vector3(2.0, -42.0, -36.0), Vector3(2.20, -0.30, 36.0), void_mat, false),
		add_box.call(abyss_grp, "Abyss_East_Above", Vector3(2.0, 4.20, -36.0), Vector3(2.20, 34.0, 36.0), void_mat, false),
		add_box.call(abyss_grp, "Abyss_East_North", Vector3(2.0, -0.30, -36.0), Vector3(2.20, 4.20, -16.0), void_mat, false),
		add_box.call(abyss_grp, "Abyss_East_South", Vector3(2.0, -0.30, 4.0), Vector3(2.20, 4.20, 36.0), void_mat, false),
	]
	for slab in abyss_slabs:
		slab.set_meta("whitebox_preserve", true)

	# ── 2. Broken Chasm Canopy (Vertical Weightlessness) ──
	# Replaces flat ceiling over x in [-11.30, -8.30] with 2 broken cantilevered beams + 1 angled severed cable,
	# opening the overhead void directly up to y = +34.0m.
	var canopy_grp := _make_group(vista_root, "ChasmBrokenCanopy", scene_owner)
	var beam_near: Node3D = add_box.call(
		canopy_grp, "ChasmCanopyBeam_Near",
		Vector3(-8.85, 3.20, -1.76), Vector3(-8.30, 3.42, 1.76), beam_mat, false
	)
	var beam_far: Node3D = add_box.call(
		canopy_grp, "ChasmCanopyBeam_Far",
		Vector3(-11.30, 3.20, -1.76), Vector3(-10.85, 3.42, 1.76), beam_mat, false
	)
	var cable: Node3D = add_box.call(
		canopy_grp, "ChasmSeveredCable",
		Vector3(-9.825, 1.65, 0.115), Vector3(-9.775, 3.20, 0.165), cable_mat, false
	)
	cable.rotation_degrees = Vector3(4.5, 0.0, -8.5)
	for n in [beam_near, beam_far, cable]:
		n.set_meta("whitebox_preserve", true)

	# ── 3. Deep Shaft Perspective Scale (Piers + 5-Tier Braces + Cold Shaft Light) ──
	var shaft_grp := _make_group(vista_root, "AbyssDeepShaft", scene_owner)
	var piers: Array[Node3D] = [
		add_box.call(shaft_grp, "AbyssPier_NearN", Vector3(-8.30, -34.0, -1.54), Vector3(-7.96, -0.58, -1.22), pier_mat, false),
		add_box.call(shaft_grp, "AbyssPier_NearS", Vector3(-8.30, -34.0, 1.22), Vector3(-7.96, -0.58, 1.54), pier_mat, false),
		add_box.call(shaft_grp, "AbyssPier_FarN", Vector3(-11.64, -34.0, -1.54), Vector3(-11.30, -0.58, -1.22), pier_mat, false),
		add_box.call(shaft_grp, "AbyssPier_FarS", Vector3(-11.64, -34.0, 1.22), Vector3(-11.30, -0.58, 1.54), pier_mat, false),
	]
	for p in piers:
		p.set_meta("whitebox_preserve", true)

	# 5 tiers of horizontal steel braces with >= 0.01m clearance from pier faces (zero coplanar overlap)
	var brace_tiers: Array[float] = [-2.8, -6.2, -10.5, -15.8, -22.0]
	for idx in range(brace_tiers.size()):
		var ty: float = brace_tiers[idx]
		var tag := "T%d" % (idx + 1)
		var tier_nodes: Array[Node3D] = [
			# Longitudinal braces along X (between Far x=-11.30 and Near x=-8.30, 0.01m gap each end)
			add_box.call(shaft_grp, "ShaftBrace_%s_LongN" % tag, Vector3(-11.29, ty - 0.08, -1.45), Vector3(-8.31, ty + 0.08, -1.31), brace_mat, false),
			add_box.call(shaft_grp, "ShaftBrace_%s_LongS" % tag, Vector3(-11.29, ty - 0.08, 1.31), Vector3(-8.31, ty + 0.08, 1.45), brace_mat, false),
			# Transverse braces along Z (between North z=-1.22 and South z=1.22, 0.01m gap each end; Y offset 0.02m)
			add_box.call(shaft_grp, "ShaftBrace_%s_CrossNear" % tag, Vector3(-8.20, ty - 0.06, -1.21), Vector3(-8.06, ty + 0.06, 1.21), brace_mat, false),
			add_box.call(shaft_grp, "ShaftBrace_%s_CrossFar" % tag, Vector3(-11.54, ty - 0.06, -1.21), Vector3(-11.40, ty + 0.06, 1.21), brace_mat, false),
		]
		for bn in tier_nodes:
			bn.set_meta("whitebox_preserve", true)

	var abyss_deep_light := OmniLight3D.new()
	abyss_deep_light.name = "AbyssDeepShaftLight"
	abyss_deep_light.position = Vector3(-9.80, -9.50, 0.0)
	abyss_deep_light.light_color = Color(0.08, 0.32, 0.38)
	abyss_deep_light.light_energy = 0.55
	abyss_deep_light.omni_range = 16.0
	abyss_deep_light.omni_attenuation = 1.35
	abyss_deep_light.shadow_enabled = false
	shaft_grp.add_child(abyss_deep_light)
	abyss_deep_light.owner = scene_owner

	# ── 4a. Distant Megastructure Columns (z = +-10.5, y in [-36, 28]) ──
	var mega_grp := _make_group(vista_root, "DistantMegastructures", scene_owner)
	var dist_cols: Array[Node3D] = [
		add_box.call(mega_grp, "AbyssDistantCol_N", Vector3(-10.50, -36.0, -11.20), Vector3(-9.10, 28.0, -9.80), col_mat, false),
		add_box.call(mega_grp, "AbyssDistantCol_S", Vector3(-10.50, -36.0, 9.80), Vector3(-9.10, 28.0, 11.20), col_mat, false),
		add_box.call(mega_grp, "AbyssDistantCol_FarN", Vector3(-20.10, -36.0, -11.10), Vector3(-18.90, 28.0, -9.90), col_mat, false),
		add_box.call(mega_grp, "AbyssDistantCol_FarS", Vector3(-20.10, -36.0, 9.90), Vector3(-18.90, 28.0, 11.10), col_mat, false),
	]
	for dc in dist_cols:
		dc.set_meta("whitebox_preserve", true)

	# ── 4b. North Abyss Half-Suspended Inverted Arch / Spire Silhouette ──
	# Region: x in [-28, -16], z in [-24, -17]; 7 BoxMesh structural blocks + 3 emissive slit windows
	var arch_grp := _make_group(mega_grp, "NorthInvertedArch", scene_owner)
	var arch_blocks: Array[Node3D] = [
		add_box.call(arch_grp, "VistaArch_UpperCrown", Vector3(-27.80, 14.50, -22.20), Vector3(-16.20, 17.80, -18.80), arch_mat, false),
		add_box.call(arch_grp, "VistaArch_WestPier", Vector3(-27.60, 1.20, -22.00), Vector3(-24.80, 14.50, -19.00), arch_mat, false),
		add_box.call(arch_grp, "VistaArch_EastPier", Vector3(-19.20, -0.80, -22.00), Vector3(-16.40, 14.50, -19.00), arch_mat, false),
		add_box.call(arch_grp, "VistaArch_InvertedKeystone", Vector3(-24.60, 4.20, -21.60), Vector3(-19.40, 6.80, -19.40), arch_mat, false),
		add_box.call(arch_grp, "VistaArch_SpireShaft", Vector3(-23.10, -7.50, -21.20), Vector3(-20.90, 4.20, -19.80), arch_mat, false),
		add_box.call(arch_grp, "VistaArch_SpireTip", Vector3(-22.55, -15.80, -20.85), Vector3(-21.45, -7.50, -20.15), arch_mat, false),
		add_box.call(arch_grp, "VistaArch_UpperPinnacle", Vector3(-23.40, 17.80, -21.40), Vector3(-20.60, 26.50, -19.60), arch_mat, false),
	]
	for ab in arch_blocks:
		ab.set_meta("whitebox_preserve", true)

	var arch_slits: Array[Node3D] = [
		add_box.call(arch_grp, "VistaArch_SlitWin_Warm1", Vector3(-26.35, 8.20, -18.98), Vector3(-26.05, 10.60, -18.88), slit_warm_mat, false),
		add_box.call(arch_grp, "VistaArch_SlitWin_Cyan", Vector3(-22.14, -2.40, -19.78), Vector3(-21.86, 0.60, -19.68), slit_cyan_mat, false),
		add_box.call(arch_grp, "VistaArch_SlitWin_Warm2", Vector3(-17.95, 5.40, -18.98), Vector3(-17.65, 7.60, -18.88), slit_warm_mat, false),
	]
	for sw in arch_slits:
		sw.set_meta("whitebox_preserve", true)

	# ── 4c. Level 2 Foreshadowing: 4 Floating Isolated Rooms + 9x9 Grid Beams + Emerald Beacon ──
	# South abyss: x in [-32, -15], z in [11, 24]
	# West abyss:  x in [-38, -22], z in [-10, 10]
	var hub_grp := _make_group(mega_grp, "Level2HubForeshadow", scene_owner)

	var floating_rooms: Array[Node3D] = [
		# Room 1 (South-Near-High)
		add_box.call(hub_grp, "FloatingRoom_S1_Shell", Vector3(-21.20, 4.40, 15.20), Vector3(-18.00, 7.00, 18.40), room_mat, false),
		add_box.call(hub_grp, "FloatingRoom_S1_Amber", Vector3(-20.10, 5.10, 15.08), Vector3(-19.10, 6.20, 15.18), room_amber_mat, false),
		# Room 2 (South-Far-Low)
		add_box.call(hub_grp, "FloatingRoom_S2_Shell", Vector3(-30.40, -5.80, 19.00), Vector3(-27.00, -3.00, 22.40), room_mat, false),
		add_box.call(hub_grp, "FloatingRoom_S2_Amber", Vector3(-29.20, -5.00, 18.88), Vector3(-28.10, -3.90, 18.98), room_amber_mat, false),
		# Room 3 (West-North-Mid)
		add_box.call(hub_grp, "FloatingRoom_W1_Shell", Vector3(-30.80, 1.60, -7.80), Vector3(-27.40, 4.30, -4.40), room_mat, false),
		add_box.call(hub_grp, "FloatingRoom_W1_Amber", Vector3(-27.38, 2.35, -6.65), Vector3(-27.28, 3.45, -5.55), room_amber_mat, false),
		# Room 4 (West-South-Deep)
		add_box.call(hub_grp, "FloatingRoom_W2_Shell", Vector3(-36.20, -8.20, 3.40), Vector3(-32.80, -5.40, 6.80), room_mat, false),
		add_box.call(hub_grp, "FloatingRoom_W2_Amber", Vector3(-32.78, -7.40, 4.55), Vector3(-32.68, -6.30, 5.65), room_amber_mat, false),
	]
	for fr in floating_rooms:
		fr.set_meta("whitebox_preserve", true)

	# Ultra-thin 9x9 distant grid lattice (9 X-beams on upper plane y in [-12.06, -12.00],
	# 9 Z-beams on lower plane y in [-12.14, -12.08] -> 0.02m Y separation, zero coplanar overlap)
	var grid_grp := _make_group(hub_grp, "Grid9x9Lattice", scene_owner)
	for i in range(9):
		var zc: float = -8.0 + float(i) * 2.0
		var bx: Node3D = add_box.call(
			grid_grp, "Grid9x9_XBeam_%d" % i,
			Vector3(-37.20, -12.06, zc - 0.03), Vector3(-22.80, -12.00, zc + 0.03), grid_mat, false
		)
		bx.set_meta("whitebox_preserve", true)
	for j in range(9):
		var xc: float = -37.20 + float(j) * 1.80
		var bz: Node3D = add_box.call(
			grid_grp, "Grid9x9_ZBeam_%d" % j,
			Vector3(xc - 0.03, -12.14, -8.00), Vector3(xc + 0.03, -12.08, 8.00), grid_mat, false
		)
		bz.set_meta("whitebox_preserve", true)

	# Distant emerald-green glimmer foreshadowing Level 2 ExitBeacon (unobstructed SW sightline)
	var exit_beacon: Node3D = add_box.call(
		hub_grp, "VistaExitBeacon_Emerald",
		Vector3(-26.78, -2.40, 22.52), Vector3(-26.22, -1.84, 23.08), emerald_beacon_mat, false
	)
	exit_beacon.set_meta("whitebox_preserve", true)

	return {
		"abyss_deep_light": abyss_deep_light,
		"vista_root": vista_root,
	}


static func _make_group(parent: Node, group_name: String, scene_owner: Node) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	parent.add_child(g)
	g.owner = scene_owner
	return g


static func _make_void_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.0, 0.0, 0.0)
	return m
