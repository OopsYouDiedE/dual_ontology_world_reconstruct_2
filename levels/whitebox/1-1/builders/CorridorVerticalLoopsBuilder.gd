class_name CorridorVerticalLoopsBuilder
extends RefCounted
## Builds 1-1's 3D Folded Maintenance Loops (zero straight-corridor filler, zero coplanar overlap):
## - Visual stair treads are non-colliding; each flight has a smooth invisible ~26-deg ramp collider
##   so CharacterBody3D glides effortlessly up and down from y=-2.0m (South Pit) to y=+4.0m (Clerestory).

const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const MonolithicStairBuilder := preload("res://levels/_shared/MonolithicStairBuilder.gd")


static func build(root: Node3D, helpers: Dictionary = {}) -> void:
	var owner_root: Node = helpers.get("scene", root.owner if root.owner != null else root)
	var add_box: Callable = helpers.get("add_box")
	var make_mat: Callable = helpers.get("make_mat")
	var make_emissive: Callable = helpers.get("make_emissive_mat")

	var grp := Node3D.new()
	grp.name = "VerticalMaintenanceLoops"
	root.add_child(grp)
	grp.owner = owner_root

	var steel_mat: Material = make_mat.call(Color(0.20, 0.24, 0.28), 0.66)
	var deck_mat: Material = make_mat.call(Color(0.26, 0.30, 0.34), 0.74)
	var crate_mat: Material = make_mat.call(Color(0.62, 0.44, 0.22), 0.82)
	var rail_mat: Material = make_mat.call(Color(0.36, 0.40, 0.44), 0.55)
	var amber_glow: Material = make_emissive.call(Color(1.0, 0.78, 0.38), Color(1.0, 0.68, 0.22), 2.2)
	var cyan_glow: Material = make_emissive.call(Color(0.24, 0.90, 0.88), Color(0.18, 0.85, 0.84), 2.0)
	var amber_guide: Material = make_emissive.call(Color(0.96, 0.74, 0.36), Color(0.95, 0.62, 0.20), 1.35)
	var cyan_guide: Material = make_emissive.call(Color(0.34, 0.84, 0.90), Color(0.20, 0.76, 0.84), 1.35)

	# ── 1. SOUTH SUB-ABYSS MAINTENANCE PIT (y = 0.0 -> -2.0m -> 0.0m) ──
	var south := Node3D.new()
	south.name = "L1_SouthPit"
	grp.add_child(south)
	south.owner = owner_root

	# West descent stair (unified monolithic ArrayMesh + smooth ramp collider + merged nose guides)
	MonolithicStairBuilder.build_flight(south, owner_root, "SouthDescStair", Vector3(-13.00, 0.00, 1.88), Vector3(-13.00, -2.00, 5.88), 1.52, 10, deck_mat, amber_guide, true, 1.56)
	_add_omni(south, owner_root, "SouthDesc_GuideLight", Vector3(-13.0, -0.3, 3.8), Color(1.0, 0.76, 0.44), 0.95, 6.5)

	# Lower pit floor deck (x in [-14.20, -5.80], z in [5.92, 8.80], y in [-2.20, -2.00])
	var pit_floor: Node3D = add_box.call(south, "SouthPit_Floor", Vector3(-14.20, -2.20, 5.92), Vector3(-5.80, -2.00, 8.80), deck_mat)
	pit_floor.set_meta("whitebox_preserve", true)

	# Pit safety rails (north & south edges) + soft amber contour trims & corner anchor strips
	var pr_s: Node3D = add_box.call(south, "SouthPit_RailS", Vector3(-14.16, -2.00, 8.68), Vector3(-5.84, -1.08, 8.78), rail_mat)
	pr_s.set_meta("whitebox_preserve", true)
	var pr_n: Node3D = add_box.call(south, "SouthPit_RailN", Vector3(-12.18, -2.00, 5.94), Vector3(-7.62, -1.08, 6.04), rail_mat)
	pr_n.set_meta("whitebox_preserve", true)
	var pr_s_strip: Node3D = add_box.call(south, "SouthPit_RailS_Guide", Vector3(-14.08, -1.06, 8.69), Vector3(-5.92, -1.01, 8.77), amber_guide, false)
	var pr_n_strip: Node3D = add_box.call(south, "SouthPit_RailN_Guide", Vector3(-12.10, -1.06, 5.95), Vector3(-7.70, -1.01, 6.03), amber_guide, false)
	var pr_w_strip: Node3D = add_box.call(south, "SouthPit_WestEdge_Guide", Vector3(-14.14, -1.99, 6.06), Vector3(-14.08, -1.95, 8.60), amber_guide, false)
	var pr_e_strip: Node3D = add_box.call(south, "SouthPit_EastEdge_Guide", Vector3(-5.92, -1.99, 6.06), Vector3(-5.86, -1.95, 8.60), amber_guide, false)
	for gs in [pr_s_strip, pr_n_strip, pr_w_strip, pr_e_strip]:
		gs.set_meta("whitebox_preserve", true)

	# Climbable 3-step transformer/crate obstacle chain in the pit (y: -2.0 -> -1.55 -> -1.10 -> -1.55 -> -2.0)
	var oc1: Node3D = add_box.call(south, "PitCrate_WestStep", Vector3(-11.40, -1.98, 6.45), Vector3(-10.55, -1.55, 8.15), crate_mat)
	var oc2: Node3D = add_box.call(south, "PitCrate_TopBlock", Vector3(-10.50, -1.98, 6.45), Vector3(-9.30, -1.10, 8.15), steel_mat)
	var oc3: Node3D = add_box.call(south, "PitCrate_EastStep", Vector3(-9.25, -1.98, 6.45), Vector3(-8.40, -1.55, 8.15), crate_mat)
	var oc1_cue: Node3D = add_box.call(south, "PitCrate_WestCue", Vector3(-11.34, -1.54, 6.55), Vector3(-11.28, -1.51, 8.05), amber_guide, false)
	var oc2_cue: Node3D = add_box.call(south, "PitCrate_TopCue", Vector3(-10.42, -1.09, 6.55), Vector3(-9.38, -1.06, 6.61), amber_guide, false)
	var oc3_cue: Node3D = add_box.call(south, "PitCrate_EastCue", Vector3(-8.52, -1.54, 6.55), Vector3(-8.46, -1.51, 8.05), amber_guide, false)
	for oc in [oc1, oc2, oc3, oc1_cue, oc2_cue, oc3_cue]:
		oc.set_meta("whitebox_preserve", true)

	# South Pit Relay Capacitor + Amber Beacon + Black Flat Power Cable to Clerestory Light Shaper
	var relay_base: Node3D = add_box.call(south, "Relay_SouthPit_Base", Vector3(-10.20, -1.98, 8.28), Vector3(-9.50, -0.82, 8.62), steel_mat)
	var relay_ind: Node3D = add_box.call(south, "Relay_SouthPit_Glow", Vector3(-10.08, -1.10, 8.20), Vector3(-9.62, -0.92, 8.26), amber_glow, false)
	relay_base.set_meta("whitebox_preserve", true)
	relay_ind.set_meta("whitebox_preserve", true)
	_attach_interactable(relay_base, owner_root, "charge_light_shaper", "光锚储能电容", "启动储能供电", "charge_light_shaper", Vector3(0.0, 0.35, -0.35))
	var flat_cable_mat: Material = make_mat.call(Color(0.08, 0.09, 0.11), 0.72)
	var cable_pit: Node3D = add_box.call(south, "Cable_SouthPitFloor", Vector3(-9.90, -1.995, 6.08), Vector3(-9.80, -1.981, 8.26), flat_cable_mat, false)
	cable_pit.set_meta("whitebox_preserve", true)
	_add_omni(south, owner_root, "SouthPit_LightW", Vector3(-11.8, -0.2, 7.3), Color(1.0, 0.78, 0.46), 1.85, 10.5)
	_add_omni(south, owner_root, "SouthPit_LightMid", Vector3(-9.9, 0.1, 7.3), Color(1.0, 0.78, 0.48), 1.10, 7.5)
	_add_omni(south, owner_root, "SouthPit_LightE", Vector3(-7.6, -0.2, 7.3), Color(1.0, 0.78, 0.46), 1.85, 10.5)

	# East return switchback stair (unified monolithic ArrayMesh + smooth ramp collider)
	MonolithicStairBuilder.build_flight(south, owner_root, "SouthAscStair", Vector3(-6.80, -2.00, 5.88), Vector3(-6.80, 0.00, 1.88), 1.52, 10, deck_mat, amber_guide, true, 1.56)
	_add_omni(south, owner_root, "SouthAsc_GuideLight", Vector3(-6.8, -0.3, 3.8), Color(1.0, 0.76, 0.44), 0.95, 6.5)

	# ── 2. NORTH 3-TIER SWITCHBACK GANTRY & CLERESTORY OVERLOOK (y = 0.0 -> +2.0m -> +4.0m) ──
	var north := Node3D.new()
	north.name = "L1_NorthGantry"
	grp.add_child(north)
	north.owner = owner_root

	# Tier-1 Ascent Stair (unified monolithic ArrayMesh + smooth ramp collider)
	MonolithicStairBuilder.build_flight(north, owner_root, "NorthT1Stair", Vector3(-13.00, 0.00, -1.88), Vector3(-13.00, 2.00, -5.88), 1.52, 10, deck_mat, cyan_guide, true, 1.56)
	_add_omni(north, owner_root, "NorthT1Stair_GuideLight", Vector3(-13.0, 1.9, -3.8), Color(0.50, 0.78, 0.96), 1.05, 6.5)

	# Tier-1 Eastward Gantry Catwalk (x in [-14.20, -5.80], z in [-8.40, -5.92], y in [1.84, 2.00])
	var t1_deck: Node3D = add_box.call(north, "NorthT1_Deck", Vector3(-14.20, 1.84, -8.40), Vector3(-5.80, 2.00, -5.92), deck_mat)
	var t1_rail_n: Node3D = add_box.call(north, "NorthT1_RailN", Vector3(-14.16, 2.02, -8.38), Vector3(-5.84, 2.94, -8.28), rail_mat)
	var t1_strip: Node3D = add_box.call(north, "NorthT1_CyanStrip", Vector3(-13.80, 2.04, -8.24), Vector3(-6.20, 2.12, -8.18), cyan_glow, false)
	var t1_edge_s: Node3D = add_box.call(north, "NorthT1_AbyssEdgeGuide", Vector3(-12.10, 2.01, -6.02), Vector3(-5.90, 2.04, -5.96), cyan_guide, false)
	var t1_edge_w: Node3D = add_box.call(north, "NorthT1_WestEdgeGuide", Vector3(-14.14, 2.01, -8.22), Vector3(-14.08, 2.04, -6.02), cyan_guide, false)
	var t1_post_w: Node3D = add_box.call(north, "NorthT1_CornerBeaconW", Vector3(-14.12, 2.02, -6.12), Vector3(-13.98, 2.52, -5.98), rail_mat, false)
	var t1_cap_w: Node3D = add_box.call(north, "NorthT1_CornerCapW", Vector3(-14.11, 2.54, -6.11), Vector3(-13.99, 2.62, -5.99), cyan_guide, false)
	for tn in [t1_deck, t1_rail_n, t1_strip, t1_edge_s, t1_edge_w, t1_post_w, t1_cap_w]:
		tn.set_meta("whitebox_preserve", true)

	# Vaultable crate/pipe obstacle on Tier-1 Gantry (y: 2.00 -> 2.46m) + warm climb highlight
	var g_obs: Node3D = add_box.call(north, "NorthT1_VaultCrate", Vector3(-10.40, 2.02, -8.00), Vector3(-9.40, 2.46, -6.30), crate_mat)
	var g_obs_cue_w: Node3D = add_box.call(north, "NorthT1_VaultCueW", Vector3(-10.36, 2.47, -7.90), Vector3(-10.30, 2.50, -6.40), amber_guide, false)
	var g_obs_cue_e: Node3D = add_box.call(north, "NorthT1_VaultCueE", Vector3(-9.50, 2.47, -7.90), Vector3(-9.44, 2.50, -6.40), amber_guide, false)
	for gn in [g_obs, g_obs_cue_w, g_obs_cue_e]:
		gn.set_meta("whitebox_preserve", true)

	# Tier-2 Westward Ascent Stair (unified monolithic ArrayMesh + smooth ramp collider)
	MonolithicStairBuilder.build_flight(north, owner_root, "NorthT2Stair", Vector3(-5.88, 2.00, -5.04), Vector3(-9.88, 4.00, -5.04), 1.60, 10, deck_mat, cyan_guide, true, 1.60)
	_add_omni(north, owner_root, "NorthT2Stair_GuideLight", Vector3(-7.9, 4.1, -5.04), Color(0.50, 0.80, 0.96), 1.25, 7.5)

	# Tier-2 East landing pad bridging Tier-1 Deck (z=-5.92) to Tier-2 Stair (z=-5.84..-4.24) & East Clerestory Descent (z=-3.80..-2.20)
	var t2_pad: Node3D = add_box.call(north, "NorthT2_EastLanding", Vector3(-5.84, 1.84, -5.88), Vector3(-4.80, 2.00, -2.20), deck_mat)
	var t2_pad_edge_e: Node3D = add_box.call(north, "NorthT2_EastEdgeGuide", Vector3(-4.90, 2.01, -5.80), Vector3(-4.84, 2.05, -2.28), cyan_guide, false)
	var t2_pad_edge_s: Node3D = add_box.call(north, "NorthT2_SouthEdgeGuide", Vector3(-5.76, 2.01, -2.30), Vector3(-4.92, 2.05, -2.24), cyan_guide, false)
	var t2_post_e: Node3D = add_box.call(north, "NorthT2_CornerBeaconE", Vector3(-4.96, 2.02, -5.82), Vector3(-4.82, 2.52, -5.68), rail_mat, false)
	var t2_cap_e: Node3D = add_box.call(north, "NorthT2_CornerCapE", Vector3(-4.95, 2.54, -5.81), Vector3(-4.83, 2.62, -5.69), cyan_guide, false)
	for tp in [t2_pad, t2_pad_edge_e, t2_pad_edge_s, t2_post_e, t2_cap_e]:
		tp.set_meta("whitebox_preserve", true)
	_add_omni(north, owner_root, "NorthT2_EastTurnLight", Vector3(-5.3, 3.4, -4.1), Color(0.50, 0.80, 0.96), 1.35, 8.0)

	# Tier-2 Top Landing pad (disjoint from NorthT2Step_09 at x=-9.86 and Clerestory_OverlookBridge at z=-4.20)
	var t2_top_pad: Node3D = add_box.call(north, "NorthT2_TopLanding", Vector3(-10.90, 3.84, -5.84), Vector3(-9.90, 4.00, -4.24), deck_mat)
	var t2_top_edge_w: Node3D = add_box.call(north, "NorthT2_TopEdgeW", Vector3(-10.84, 4.01, -5.76), Vector3(-10.78, 4.05, -4.32), cyan_guide, false)
	var t2_top_edge_n: Node3D = add_box.call(north, "NorthT2_TopEdgeN", Vector3(-10.76, 4.01, -5.78), Vector3(-9.98, 4.05, -5.72), cyan_guide, false)
	for tt in [t2_top_pad, t2_top_edge_w, t2_top_edge_n]:
		tt.set_meta("whitebox_preserve", true)
	_add_omni(north, owner_root, "NorthT2_TopLight", Vector3(-10.4, 5.4, -5.0), Color(0.48, 0.84, 0.94), 1.25, 7.5)

	# Clerestory Overlook Bridge (y = +4.0m, directly over UncertainAbyssBridge! x in [-10.90, -8.90], z in [-4.20, +4.20])
	var clere_deck: Node3D = add_box.call(north, "Clerestory_OverlookBridge", Vector3(-10.90, 3.84, -4.20), Vector3(-8.90, 4.00, 4.20), deck_mat)
	var clere_curb_e: Node3D = add_box.call(north, "Clerestory_CurbE", Vector3(-9.02, 4.02, -2.16), Vector3(-8.92, 4.38, 4.16), rail_mat)
	var clere_curb_w: Node3D = add_box.call(north, "Clerestory_CurbW", Vector3(-10.88, 4.02, -4.16), Vector3(-10.78, 4.38, 4.16), rail_mat)
	var clere_glow: Node3D = add_box.call(north, "Clerestory_CyanGuide", Vector3(-9.98, 4.02, -4.00), Vector3(-9.82, 4.06, 4.00), cyan_glow, false)
	var clere_cap_e: Node3D = add_box.call(north, "Clerestory_CurbE_Guide", Vector3(-9.01, 4.40, -2.10), Vector3(-8.93, 4.44, 4.10), cyan_guide, false)
	var clere_cap_w: Node3D = add_box.call(north, "Clerestory_CurbW_Guide", Vector3(-10.87, 4.40, -4.10), Vector3(-10.79, 4.44, 4.10), cyan_guide, false)
	var clere_end_s: Node3D = add_box.call(north, "Clerestory_SouthEndGuide", Vector3(-10.72, 4.01, 4.08), Vector3(-9.08, 4.05, 4.14), cyan_guide, false)
	for cn in [clere_deck, clere_curb_e, clere_curb_w, clere_glow, clere_cap_e, clere_cap_w, clere_end_s]:
		cn.set_meta("whitebox_preserve", true)

	# East Clerestory Descent Stair (unified monolithic ArrayMesh + smooth ramp collider)
	MonolithicStairBuilder.build_flight(north, owner_root, "ClereDescStair", Vector3(-8.86, 4.00, -3.00), Vector3(-6.06, 2.00, -3.00), 1.60, 7, deck_mat, cyan_guide, true, 1.60)
	_add_omni(north, owner_root, "ClereDesc_GuideLight", Vector3(-7.4, 4.2, -3.0), Color(0.48, 0.84, 0.94), 1.20, 7.5)

	# Tier-differentiated slate-blue & cyan lighting for North Gantry & Clerestory
	_add_omni(north, owner_root, "NorthGantry_LightW", Vector3(-12.4, 3.8, -7.1), Color(0.54, 0.78, 0.96), 1.85, 11.5)
	_add_omni(north, owner_root, "NorthGantry_LightE", Vector3(-7.4, 3.8, -7.1), Color(0.54, 0.78, 0.96), 1.85, 11.5)
	_add_omni(north, owner_root, "Clerestory_LightCenter", Vector3(-9.9, 5.8, 0.0), Color(0.45, 0.85, 0.92), 1.95, 12.5)

	# ── 3. CLERESTORY LIGHT-SOLIDIFICATION PROJECTOR (光照定型投射台, y=+4.0m overlooking chasm!) ──
	var shaper := Node3D.new()
	shaper.name = "Clerestory_LightShaper"
	shaper.position = Vector3(-9.80, 4.00, 0.0)
	north.add_child(shaper)
	shaper.owner = owner_root
	var sh_base: Node3D = add_box.call(shaper, "Shaper_Pedestal", Vector3(-0.34, 0.07, -0.34), Vector3(0.34, 0.98, 0.34), steel_mat)
	var sh_lens: Node3D = add_box.call(shaper, "Shaper_Lens", Vector3(-0.24, 1.00, -0.24), Vector3(0.24, 1.14, 0.24), amber_glow, false)
	sh_base.set_meta("whitebox_preserve", true)
	sh_lens.set_meta("whitebox_preserve", true)
	_attach_interactable(sh_base, owner_root, "engage_light_shaper", "光照定型投射台", "启动光照定型（固化深渊桥）", "engage_light_shaper", Vector3(0.0, 0.55, 0.0))

	# Downward solidification light cone (hidden until engaged)
	var sh_cone := MeshInstance3D.new()
	sh_cone.name = "LightShaper_Cone"
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.28
	cmesh.bottom_radius = 1.65
	cmesh.height = 3.92
	cmesh.radial_segments = 24
	cmesh.cap_top = false
	cmesh.cap_bottom = false
	sh_cone.mesh = cmesh
	var cmat := StandardMaterial3D.new()
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.albedo_color = Color(1.0, 0.86, 0.42, 0.24)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.82, 0.34)
	cmat.emission_energy_multiplier = 1.65
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sh_cone.material_override = cmat
	sh_cone.position = Vector3(0.0, -2.02, 0.0)
	sh_cone.visible = false
	sh_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh_cone.set_meta("whitebox_preserve", true)
	shaper.add_child(sh_cone)
	sh_cone.owner = owner_root

	var sh_spot := SpotLight3D.new()
	sh_spot.name = "LightShaper_Spot"
	sh_spot.position = Vector3(0.0, -0.18, 0.0)
	sh_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sh_spot.light_color = Color(1.0, 0.86, 0.46)
	sh_spot.light_energy = 5.5
	sh_spot.spot_range = 6.5
	sh_spot.spot_angle = 32.0
	sh_spot.visible = false
	shaper.add_child(sh_spot)
	sh_spot.owner = owner_root

	# ── 4. EXIT COUNTERWEIGHT LATCH (far-west landing, unlocked after crossing solidified bridge) ──
	var cw_base: Node3D = add_box.call(grp, "ExitCounterweightLatch", Vector3(-13.85, 0.02, 0.92), Vector3(-13.35, 1.18, 1.42), steel_mat)
	var cw_ind: Node3D = add_box.call(grp, "ExitCounterweight_Glow", Vector3(-13.75, 0.96, 0.86), Vector3(-13.45, 1.12, 0.91), amber_glow, false)
	cw_base.set_meta("whitebox_preserve", true)
	cw_ind.set_meta("whitebox_preserve", true)
	_attach_interactable(cw_base, owner_root, "activate_exit_counterweight", "出口配重闸门", "释放配重解锁出口", "activate_exit_counterweight", Vector3(0.0, 0.45, -0.35))


static func _attach_interactable(parent: Node, owner_root: Node, iid: String, label_zh: String, verb_zh: String, action_id: String, offset: Vector3) -> void:
	var script_res := load("res://framework/interaction/AcademyInteractable.gd")
	if script_res == null:
		return
	var inter: Node3D = (script_res as Script).new()
	inter.name = "Interactable"
	inter.position = offset
	inter.set("interactable_id", iid)
	inter.set("title_zh", label_zh)
	inter.set("title_en", label_zh)
	inter.set("verb_zh", verb_zh)
	inter.set("verb_en", verb_zh)
	inter.set("action_id", action_id)
	inter.set("dist_selected", 2.8)
	inter.set("dist_activatable", 3.6)
	parent.add_child(inter)
	inter.owner = owner_root


static func _add_ramp_collider(parent: Node, owner_root: Node, nm: String, p_start: Vector3, p_end: Vector3, width: float) -> void:
	var body := StaticBody3D.new()
	body.name = nm
	var diff := p_end - p_start
	var length := diff.length()
	var mid := (p_start + p_end) * 0.5
	var forward := diff.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	if right.length() < 0.01:
		right = Vector3.RIGHT
	var up := right.cross(forward).normalized()
	var basis := Basis(right, up, -forward)
	# Offset downward by half thickness (0.08m) so top surface lies cleanly on p_start..p_end
	body.transform = Transform3D(basis, mid - up * 0.08)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.16, length + 0.18)
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	cs.owner = owner_root
	body.owner = owner_root


static func _add_omni(parent: Node, owner_root: Node, nm: String, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.name = nm
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 0.65
	l.shadow_enabled = false
	parent.add_child(l)
	l.owner = owner_root
