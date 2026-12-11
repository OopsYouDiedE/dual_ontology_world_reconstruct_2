class_name CorridorQuantumBuilder
extends RefCounted
## Whitebox builder for the corridor quantum light-anchor puzzle, memory-debris abyss bridge,
## diegetic conduit/misaligned-door visual cues, Level 2 (9x9 Center Hub) blueprint props,
## and the post-exit-door reveal alcove (`ExitRevealAlcove`).
##
## Strictly adheres to zero same-normal coplanar overlap and `whitebox_preserve = true`.

const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const InteractableScript := preload("res://framework/interaction/AcademyInteractable.gd")

const PEEK_SLIT_CENTER := Vector3(-7.92, 1.32, -0.78)
const WALL_TARGET := Vector3(-8.16, 1.45, 0.0)
const BRIDGE_MIDPOINT := Vector3(-9.80, 0.35, 0.0)
const WORK_LIGHT_BASE_POS := Vector3(-6.28, 0.0, -1.82)
const WORK_LIGHT_HEAD_POS := Vector3(-6.28, 2.18, -1.52)
const WORK_LIGHT_AIM_HOTSPOT_POS := Vector3(-6.28, 1.28, -1.60)


static func build(root: Node3D, helpers: Dictionary = {}) -> Dictionary:
	assert(root != null, "CorridorQuantumBuilder.build requires a valid root Node3D")
	var owner_root: Node = helpers.get("scene", root.owner if root.owner != null else root)
	var dyn_parent: Node = _resolve_group(root, helpers, "dyn", "DynamicState")
	var corr_parent: Node = _resolve_group(root, helpers, "corr", "SuspendedCorridor")
	var light_parent: Node = _resolve_group(root, helpers, "lighting", "Lighting")
	var mats := _resolve_materials(helpers)

	var bridge_refs := _build_memory_debris_bridge(dyn_parent, owner_root, helpers, mats)
	var work_light_refs := _build_work_light_anchor(light_parent, owner_root, helpers, mats)
	var conduit_root := _build_corridor_conduit(corr_parent, owner_root, helpers, mats)
	var wall_fracture_root := _build_wall_fracture_remnant(corr_parent, owner_root, helpers, mats)
	var blueprint_refs := _build_hub_blueprint_prop(corr_parent, owner_root, helpers, mats)
	var alcove_refs := _build_exit_reveal_alcove(corr_parent, owner_root, helpers, mats)
	var exit_tar_motes := _build_exit_corner_tar_motes(corr_parent, owner_root)

	return {
		"uncertain_bridge": bridge_refs["uncertain_bridge"],
		"bridge_walk_collider": bridge_refs["bridge_walk_collider"],
		"work_light_anchor": work_light_refs["work_light_anchor"],
		"work_light_head": work_light_refs["work_light_head"],
		"work_light_spot": work_light_refs["work_light_spot"],
		"work_light_beam": work_light_refs["work_light_beam"],
		"work_light_beam_core": work_light_refs["work_light_beam_core"],
		"work_light_halo": work_light_refs["work_light_halo"],
		"work_light_interactable": work_light_refs["work_light_interactable"],
		"corridor_conduit_root": conduit_root,
		"wall_fracture_remnant": wall_fracture_root,
		"hub_blueprint_prop": blueprint_refs["hub_blueprint_prop"],
		"blueprint_t_hall": blueprint_refs["blueprint_t_hall"],
		"blueprint_i_corr": blueprint_refs["blueprint_i_corr"],
		"blueprint_grid_9x9": blueprint_refs["blueprint_grid_9x9"],
		"exit_reveal_alcove": alcove_refs["exit_reveal_alcove"],
		"exit_reveal_light": alcove_refs["exit_reveal_light"],
		"alcove_hub_console": alcove_refs["alcove_hub_console"],
		"alcove_floating_grid": alcove_refs["alcove_floating_grid"],
		"exit_corner_tar_motes": exit_tar_motes,
	}


# ── 1. Memory-Debris Bridge (UncertainAbyssBridge) ───────────────────────────

static func _build_memory_debris_bridge(parent: Node, owner_root: Node, _helpers: Dictionary, mats: Dictionary) -> Dictionary:
	var bridge := _make_node3d(parent, "UncertainAbyssBridge", Vector3.ZERO, owner_root)

	# Smooth, invisible walkable floor collider across x in [-11.30, -8.30], y in [-0.12, 0.00], width 1.65m
	var walk_body := StaticBody3D.new()
	walk_body.name = "Bridge_WalkCollider"
	walk_body.position = Vector3(-9.80, -0.06, 0.0)
	var walk_col := CollisionShape3D.new()
	walk_col.name = "Col"
	var walk_shape := BoxShape3D.new()
	walk_shape.size = Vector3(3.00, 0.12, 1.65)
	walk_col.shape = walk_shape
	walk_body.add_child(walk_col)
	bridge.add_child(walk_body)
	_own_recursive(walk_body, owner_root)

	var warm_wood: Material = mats["warm_wood"]
	var deep_wood: Material = mats["deep_wood"]
	var crate_wood: Material = mats["crate"]
	var glass_mat: Material = mats["glass"]
	var frame_mat: Material = mats["frame_dark"]
	var brass_mat: Material = mats["brass"]
	var cyan_seam: Material = mats["cyan_seam"]

	# 1a. Vanished Bedroom Door Leaf (near-east landing, tilted ~3 deg, with brass handle)
	var door_slab := _make_node3d(bridge, "Debris_BedroomDoorLeaf", Vector3(-8.96, -0.064, -0.14), owner_root)
	door_slab.rotation_degrees = Vector3(2.4, -4.5, 3.1)
	_visual_box(door_slab, "DoorSlab_Body", Vector3(1.22, 0.068, 0.84), Vector3.ZERO, deep_wood, owner_root)
	_visual_box(door_slab, "DoorSlab_InsetPanel", Vector3(0.76, 0.018, 0.52), Vector3(-0.04, 0.044, 0.0), warm_wood, owner_root)
	_visual_box(door_slab, "DoorSlab_HandleStub", Vector3(0.11, 0.042, 0.06), Vector3(0.42, 0.068, 0.28), brass_mat, owner_root)

	# 1b. Vanished Dark-Corner Desk Top + Broken Legs (center-north span)
	var desk_frag := _make_node3d(bridge, "Debris_BedroomDesk", Vector3(-9.84, -0.072, -0.34), owner_root)
	desk_frag.rotation_degrees = Vector3(-3.4, 3.2, -2.6)
	_visual_box(desk_frag, "DeskTop_Main", Vector3(1.16, 0.072, 0.74), Vector3.ZERO, deep_wood, owner_root)
	_visual_box(desk_frag, "DeskLeg_FrontL", Vector3(0.072, 0.44, 0.072), Vector3(-0.46, -0.260, 0.26), frame_mat, owner_root)
	_visual_box(desk_frag, "DeskLeg_BackR", Vector3(0.072, 0.36, 0.072), Vector3(0.44, -0.220, -0.24), frame_mat, owner_root)

	# 1c. Vanished North Window Frame + Translucent Glass Pane (center-south span, chasm visible through glass!)
	var win_frag := _make_node3d(bridge, "Debris_BedroomWindow", Vector3(-9.94, -0.046, 0.37), owner_root)
	win_frag.rotation_degrees = Vector3(2.8, -2.2, 3.6)
	_visual_box(win_frag, "WinFrame_RailN", Vector3(1.10, 0.064, 0.075), Vector3(0.0, 0.0, -0.31), frame_mat, owner_root)
	_visual_box(win_frag, "WinFrame_RailS", Vector3(1.10, 0.064, 0.075), Vector3(0.0, 0.0, 0.31), frame_mat, owner_root)
	_visual_box(win_frag, "WinFrame_StileW", Vector3(0.075, 0.060, 0.545), Vector3(-0.512, 0.002, 0.0), frame_mat, owner_root)
	_visual_box(win_frag, "WinFrame_StileE", Vector3(0.075, 0.060, 0.545), Vector3(0.512, 0.002, 0.0), frame_mat, owner_root)
	_visual_box(win_frag, "WinFrame_Mullion", Vector3(0.052, 0.042, 0.545), Vector3(0.02, 0.004, 0.0), frame_mat, owner_root)
	_visual_box(win_frag, "WinPane_GlassW", Vector3(0.45, 0.018, 0.52), Vector3(-0.24, 0.024, 0.0), glass_mat, owner_root, false)
	_visual_box(win_frag, "WinPane_GlassE", Vector3(0.42, 0.018, 0.52), Vector3(0.26, 0.024, 0.0), glass_mat, owner_root, false)

	# 1d. Vanished Bedroom Chair Frame (west-north flank, unmistakable silhouette)
	var chair_frag := _make_node3d(bridge, "Debris_BedroomChair", Vector3(-10.82, -0.066, -0.36), owner_root)
	chair_frag.rotation_degrees = Vector3(-3.8, 12.0, 4.4)
	_visual_box(chair_frag, "Chair_SeatSlab", Vector3(0.54, 0.058, 0.50), Vector3.ZERO, warm_wood, owner_root)
	_visual_box(chair_frag, "Chair_BackRail", Vector3(0.056, 0.36, 0.48), Vector3(-0.24, 0.194, 0.0), frame_mat, owner_root)
	_visual_box(chair_frag, "Chair_LegA", Vector3(0.052, 0.34, 0.052), Vector3(0.20, -0.202, 0.18), frame_mat, owner_root)
	_visual_box(chair_frag, "Chair_LegB", Vector3(0.052, 0.30, 0.052), Vector3(-0.18, -0.182, -0.18), frame_mat, owner_root)

	# 1e. Vanished Crate & Parcel Planks (far-west landing + near-south corner splice)
	var crate_w := _make_node3d(bridge, "Debris_CrateWest", Vector3(-10.88, -0.024, 0.27), owner_root)
	crate_w.rotation_degrees = Vector3(3.2, -5.0, -2.9)
	_visual_box(crate_w, "CrateW_Deck", Vector3(0.84, 0.066, 0.66), Vector3.ZERO, crate_wood, owner_root)
	_visual_box(crate_w, "CrateW_BattenA", Vector3(0.78, 0.024, 0.08), Vector3(-0.02, -0.048, -0.22), deep_wood, owner_root)
	_visual_box(crate_w, "CrateW_BattenB", Vector3(0.78, 0.024, 0.08), Vector3(-0.02, -0.048, 0.22), deep_wood, owner_root)

	var crate_e := _make_node3d(bridge, "Debris_CrateEastSplice", Vector3(-8.86, -0.068, 0.52), owner_root)
	crate_e.rotation_degrees = Vector3(-2.5, 6.5, 2.7)
	_visual_box(crate_e, "CrateE_Plank", Vector3(0.92, 0.056, 0.44), Vector3.ZERO, crate_wood, owner_root)

	# 1f. Quantum Cyan Energy-Rift Seam Strips stitching the floating fragments together
	var seam_specs := [
		["Bridge_CyanSeam_1", Vector3(-9.36, -0.145, -0.08), Vector3(0.045, 0.018, 1.32), Vector3(2.2, 8.0, -2.5)],
		["Bridge_CyanSeam_2", Vector3(-10.31, -0.160, 0.06), Vector3(0.045, 0.018, 1.24), Vector3(-2.6, -7.0, 3.0)],
		["Bridge_CyanSeam_3", Vector3(-9.82, -0.205, 0.02), Vector3(2.42, 0.016, 0.042), Vector3(1.8, -3.5, 2.2)],
	]
	for sp in seam_specs:
		var seam := _visual_box(bridge, sp[0], sp[2], sp[1], cyan_seam, owner_root, false)
		seam.rotation_degrees = sp[3]

	return {
		"uncertain_bridge": bridge,
		"bridge_walk_collider": walk_body,
	}


# ── 2. Localized Quantum Work Light Anchor (WorkLightAnchor) ─────────────────

static func _build_work_light_anchor(parent: Node, owner_root: Node, helpers: Dictionary, mats: Dictionary) -> Dictionary:
	# Stand footprint sits cleanly at x in [-6.475, -6.385], z in [-1.585, -1.495]:
	# - Clear of Wall_Corr_Near_N (z = -1.60) by 0.015m
	# - Clear of MovCrate_Side BEFORE (x in [-6.92,-6.48], z in [-1.48,-0.96]) in both X and Z
	# - Clear of MovCrate_Bottom/Top AFTER +1.28m X slide (x in [-6.36,-5.68]) by >= 0.025m
	# - Cantilever head at (-6.44, 1.92, -1.32) starts aimed at WALL_TARGET (-8.16, 1.45, 0.0)
	#   and can be interactively cycled across WALL / BRIDGE / OFF via `aim_work_light`.
	var anchor := _make_node3d(parent, "WorkLightAnchor", Vector3.ZERO, owner_root)
	anchor.set_meta("anchor_role", "corridor_work_light")
	anchor.set_meta("slit_point", PEEK_SLIT_CENTER)
	anchor.set_meta("wall_target", WALL_TARGET)
	anchor.set_meta("bridge_target", BRIDGE_MIDPOINT)
	anchor.set_meta("target_point", WALL_TARGET)
	anchor.set_meta("initial_aim_mode", "WALL")

	var steel_mat: Material = mats["heavy_steel"]
	var brass_mat: Material = mats["brass"]
	var gold_halo_mat: Material = mats["warm_gold_halo"]
	var beam_outer_mat: Material = mats["warm_beam_outer"]
	var beam_core_mat: Material = mats["warm_beam_core"]

	# Grounded heavy base plate + vertical mast + top cantilever arm (all zero-coplanar, tucked high at y=2.18 above camera)
	_visual_box(anchor, "WorkStand_Base", Vector3(0.090, 0.056, 0.090), Vector3(-6.280, 0.028, -1.820), steel_mat, owner_root)
	_visual_box(anchor, "WorkStand_Pole", Vector3(0.038, 2.160, 0.038), Vector3(-6.280, 1.136, -1.820), steel_mat, owner_root)
	_visual_box(anchor, "WorkStand_Collar", Vector3(0.062, 0.054, 0.062), Vector3(-6.280, 2.200, -1.820), brass_mat, owner_root)
	_visual_box(anchor, "WorkStand_Arm", Vector3(0.034, 0.034, 0.240), Vector3(-6.280, 2.216, -1.680), steel_mat, owner_root)

	# Aimed directional lamp head (initially aimed at WALL_TARGET; player switches WALL / BRIDGE / OFF)
	var head := _make_node3d(anchor, "WorkLightHead", WORK_LIGHT_HEAD_POS, owner_root)
	var aim_dir := (WALL_TARGET - WORK_LIGHT_HEAD_POS).normalized()
	head.basis = Basis.looking_at(aim_dir, Vector3.UP)

	# Lamp housing (cylindrical spotlight barrel + rear cooling cap)
	var barrel := MeshInstance3D.new()
	barrel.name = "WorkLight_Housing"
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.044
	barrel_mesh.bottom_radius = 0.060
	barrel_mesh.height = 0.15
	barrel_mesh.radial_segments = 16
	barrel.mesh = barrel_mesh
	barrel.material_override = steel_mat
	barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	barrel.position = Vector3(0.0, 0.0, 0.02)
	barrel.set_meta("whitebox_preserve", true)
	head.add_child(barrel)
	barrel.owner = owner_root

	# Warm golden halo bezel ring around the lens
	var halo := MeshInstance3D.new()
	halo.name = "WorkLightHalo"
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 0.042
	halo_mesh.outer_radius = 0.062
	halo_mesh.rings = 16
	halo_mesh.ring_segments = 12
	halo.mesh = halo_mesh
	halo.material_override = gold_halo_mat
	halo.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	halo.position = Vector3(0.0, 0.0, -0.060)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.set_meta("whitebox_preserve", true)
	head.add_child(halo)
	halo.owner = owner_root

	# Glowing inner lens disc
	var lens := MeshInstance3D.new()
	lens.name = "WorkLight_Lens"
	var lens_mesh := CylinderMesh.new()
	lens_mesh.top_radius = 0.040
	lens_mesh.bottom_radius = 0.040
	lens_mesh.height = 0.012
	lens_mesh.radial_segments = 16
	lens.mesh = lens_mesh
	lens.material_override = gold_halo_mat
	lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lens.position = Vector3(0.0, 0.0, -0.058)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.set_meta("whitebox_preserve", true)
	head.add_child(lens)
	lens.owner = owner_root

	# Directional SpotLight3D aimed through peek slit at BRIDGE_MIDPOINT (-9.80, 0.25, 0.0)
	var spot := SpotLight3D.new()
	spot.name = "WorkLightSpot"
	spot.position = Vector3(0.0, 0.0, -0.11)
	spot.spot_angle = 22.0
	spot.spot_range = 12.0
	spot.spot_attenuation = 0.32
	spot.spot_angle_attenuation = 0.42
	spot.light_color = Color(1.0, 0.87, 0.56)
	spot.light_energy = 6.5
	spot.shadow_enabled = true
	spot.shadow_blur = 1.4
	spot.shadow_bias = 0.04
	spot.shadow_normal_bias = 1.2
	head.add_child(spot)
	spot.owner = owner_root

	# Translucent tapered light-beam indicator mesh (clearly visible volumetric cone, no collision, no shadows)
	var beam_len := WORK_LIGHT_HEAD_POS.distance_to(BRIDGE_MIDPOINT) - 0.12
	var beam := MeshInstance3D.new()
	beam.name = "WorkLightBeam"
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.055
	beam_mesh.bottom_radius = 0.72
	beam_mesh.height = beam_len
	beam_mesh.radial_segments = 24
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	beam.mesh = beam_mesh
	beam.material_override = beam_outer_mat
	beam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	beam.position = Vector3(0.0, 0.0, -(0.11 + beam_len * 0.5))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.set_meta("whitebox_preserve", true)
	head.add_child(beam)
	beam.owner = owner_root

	var beam_core := MeshInstance3D.new()
	beam_core.name = "WorkLightBeamCore"
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.022
	core_mesh.bottom_radius = 0.24
	core_mesh.height = beam_len
	core_mesh.radial_segments = 16
	core_mesh.cap_top = false
	core_mesh.cap_bottom = false
	beam_core.mesh = core_mesh
	beam_core.material_override = beam_core_mat
	beam_core.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	beam_core.position = Vector3(0.0, 0.0, -(0.11 + beam_len * 0.5))
	beam_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_core.set_meta("whitebox_preserve", true)
	head.add_child(beam_core)
	beam_core.owner = owner_root

	# Soft radial warm-gold ground/target spotlight pool (positioned dynamically at raycast hit / bridge)
	var ground_pool := MeshInstance3D.new()
	ground_pool.name = "WorkLightGroundPool"
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(1.75, 1.75)
	ground_pool.mesh = pool_mesh
	ground_pool.material_override = mats["warm_ground_pool"]
	ground_pool.position = BRIDGE_MIDPOINT + Vector3(0.0, -0.32, 0.0)
	ground_pool.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ground_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_pool.set_meta("whitebox_preserve", true)
	anchor.add_child(ground_pool)
	ground_pool.owner = owner_root

	# Interactive aim hotspot on the stand (chest height, 0.89m clear of CorrSwitch)
	var aim_hotspot := _make_node3d(anchor, "WorkLightAimHotspot", WORK_LIGHT_AIM_HOTSPOT_POS, owner_root)
	var aim_interactable: Node = null
	var inter_fn: Variant = helpers.get("interactable", null)
	if inter_fn is Callable:
		aim_interactable = (inter_fn as Callable).call(
			aim_hotspot,
			"aim_work_light",
			"工作灯朝向",
			"Work Light Aim",
			"调整工作灯朝向",
			"Aim Work Light",
			"aim_work_light",
			Vector3.ZERO,
			"Interactable"
		)
	else:
		var it := InteractableScript.new()
		it.name = "Interactable"
		it.interactable_id = "aim_work_light"
		it.title_zh = "工作灯朝向"
		it.title_en = "Work Light Aim"
		it.verb_zh = "调整工作灯朝向"
		it.verb_en = "Aim Work Light"
		it.action_id = "aim_work_light"
		it.anchor_offset = Vector3.ZERO
		it.dist_selected = 1.4
		it.dist_activatable = 2.0
		it.dist_potential = 3.2
		aim_hotspot.add_child(it)
		it.owner = owner_root
		aim_interactable = it

	return {
		"work_light_anchor": anchor,
		"work_light_head": head,
		"work_light_spot": spot,
		"work_light_beam": beam,
		"work_light_beam_core": beam_core,
		"work_light_halo": halo,
		"work_light_interactable": aim_interactable,
	}


# ── 3a. Non-UI Visual Guidance: Ceiling-to-Switch Metal Conduit ──────────────

static func _build_corridor_conduit(parent: Node, owner_root: Node, _helpers: Dictionary, mats: Dictionary) -> Node3D:
	# Routes a surface-mounted dark metal conduit from CorrLamp_Mount (x in [-6.95,-6.55], y in [3.14,3.20])
	# along the ceiling (y = 3.20) to the north wall (z = -1.60), then straight down into CorrSwitchPlate
	# (x in [-7.42,-7.22], y in [1.14,1.36], z in [-1.60,-1.55]). Every surface keeps >= 0.006m gap.
	var root_node := _make_node3d(parent, "CorridorConduitRoot", Vector3.ZERO, owner_root)
	var conduit_mat: Material = mats["conduit_steel"]
	var clamp_mat: Material = mats["heavy_steel"]

	# Horizontal ceiling leg from CorrLamp_Mount west edge (-6.958) to switch X (-7.298)
	_box_bounds_visual(root_node, "Conduit_CeilRunX", Vector3(-7.298, 3.156, -0.022), Vector3(-6.958, 3.192, 0.022), conduit_mat, owner_root)
	# Ceiling 90-degree junction elbow above switch X
	_box_bounds_visual(root_node, "Conduit_CeilElbow", Vector3(-7.344, 3.150, -0.030), Vector3(-7.298, 3.194, 0.030), clamp_mat, owner_root)
	# Horizontal ceiling leg northward toward north wall (z = -1.836)
	_box_bounds_visual(root_node, "Conduit_CeilRunZ", Vector3(-7.338, 3.156, -1.836), Vector3(-7.302, 3.192, -0.030), conduit_mat, owner_root)
	# Wall-ceiling corner elbow box (leaves 0.008m from wall z=-1.88 and 0.006m from ceiling y=3.20)
	_box_bounds_visual(root_node, "Conduit_WallCorner", Vector3(-7.346, 3.142, -1.872), Vector3(-7.294, 3.194, -1.836), clamp_mat, owner_root)
	# Vertical drop down north wall (z in [-1.868, -1.840], 0.012m clear of wall z=-1.88)
	_box_bounds_visual(root_node, "Conduit_WallDropY", Vector3(-7.336, 1.374, -1.868), Vector3(-7.304, 3.142, -1.840), conduit_mat, owner_root)
	# Conduit entry gland seated directly above CorrSwitchPlate (y = 1.360, opposite normal)
	_box_bounds_visual(root_node, "Conduit_SwitchGland", Vector3(-7.348, 1.360, -1.874), Vector3(-7.292, 1.374, -1.836), clamp_mat, owner_root)
	# Two wall saddle clamps along the vertical drop (z_min=-1.874 vs drop z_min=-1.868 -> 0.006m clear)
	_box_bounds_visual(root_node, "Conduit_WallClampTop", Vector3(-7.358, 2.580, -1.874), Vector3(-7.282, 2.616, -1.832), clamp_mat, owner_root)
	_box_bounds_visual(root_node, "Conduit_WallClampMid", Vector3(-7.358, 1.920, -1.874), Vector3(-7.282, 1.956, -1.832), clamp_mat, owner_root)

	return root_node


# ── 3b. Architectural Anomaly: Non-Door Wall Fracture Remnant ────────────────

static func _build_wall_fracture_remnant(parent: Node, owner_root: Node, _helpers: Dictionary, mats: Dictionary) -> Node3D:
	# Pure structural masonry shear scar on Wall_Corr_Far_N_W (no door leaf, no handle, no misleading doorway).
	var scar_root := _make_node3d(parent, "WallFractureRemnant", Vector3.ZERO, owner_root)
	var steel_mat: Material = mats["heavy_steel"]
	var fissure_mat: Material = mats["blueprint_slate"]

	_box_bounds_visual(scar_root, "WallFracture_Fissure", Vector3(-14.62, 0.28, -1.592), Vector3(-13.98, 1.56, -1.576), fissure_mat, owner_root)
	var upper_ledge := _visual_box(scar_root, "WallFracture_UpperShelf", Vector3(0.76, 0.072, 0.052), Vector3(-14.30, 1.48, -1.552), steel_mat, owner_root)
	upper_ledge.rotation_degrees = Vector3(0.0, 0.0, -7.5)
	var lower_ledge := _visual_box(scar_root, "WallFracture_LowerShelf", Vector3(0.62, 0.056, 0.044), Vector3(-14.24, 0.42, -1.556), steel_mat, owner_root)
	lower_ledge.rotation_degrees = Vector3(0.0, 0.0, 4.2)

	return scar_root


# ── 4a. Level 2 Blueprint Evidence Prop (HubBlueprintProp) ───────────────────

static func _build_hub_blueprint_prop(parent: Node, owner_root: Node, _helpers: Dictionary, mats: Dictionary) -> Dictionary:
	# Placed on the south-west side of the far platform beside ExitDoor_Leaf (x in [-14.55, -13.15], z in [0.76, 1.54])
	var bp_root := _make_node3d(parent, "HubBlueprintProp", Vector3.ZERO, owner_root)
	var steel_mat: Material = mats["heavy_steel"]
	var deep_wood: Material = mats["deep_wood"]
	var copper_mat: Material = mats["copper_frame"]
	var slate_mat: Material = mats["blueprint_slate"]
	var bp_glow: Material = mats["blueprint_cyan"]
	var bp_bright: Material = mats["blueprint_white_cyan"]

	# Tipped maintenance workbench
	var bench := _make_node3d(bp_root, "Blueprint_TippedBench", Vector3(-13.94, 0.32, 1.26), owner_root)
	bench.rotation_degrees = Vector3(16.0, -14.0, -18.0)
	_visual_box(bench, "Bench_Top", Vector3(0.96, 0.064, 0.52), Vector3(0.0, 0.24, 0.0), deep_wood, owner_root)
	_visual_box(bench, "Bench_LegFL", Vector3(0.052, 0.48, 0.052), Vector3(-0.42, -0.032, 0.20), steel_mat, owner_root)
	_visual_box(bench, "Bench_LegFR", Vector3(0.052, 0.48, 0.052), Vector3(0.42, -0.032, 0.20), steel_mat, owner_root)
	_visual_box(bench, "Bench_LegBL", Vector3(0.052, 0.48, 0.052), Vector3(-0.42, -0.032, -0.20), steel_mat, owner_root)
	_visual_box(bench, "Bench_LegBR", Vector3(0.052, 0.48, 0.052), Vector3(0.42, -0.032, -0.20), steel_mat, owner_root)

	# Copper-framed Blueprint Board A: T_Hall (three-way junction)
	var t_board := _make_node3d(bp_root, "Blueprint_THallBoard", Vector3(-14.42, 0.36, 0.88), owner_root)
	t_board.rotation_degrees = Vector3(-18.0, 24.0, 0.0)
	_build_copper_board_shell(t_board, "THall", 0.44, 0.34, copper_mat, slate_mat, owner_root)
	# Glowing T_Hall diagram rendered via QuadMesh decals on the board face (crisp & zero BoxMesh AABB overlap)
	_visual_quad(t_board, "THall_Crossbar", Vector2(0.30, 0.056), Vector3(0.0, 0.058, 0.018), bp_glow, owner_root)
	_visual_quad(t_board, "THall_Stem", Vector2(0.062, 0.140), Vector3(0.0, -0.044, 0.020), bp_glow, owner_root)
	_visual_quad(t_board, "THall_HubNode", Vector2(0.078, 0.078), Vector3(0.0, 0.058, 0.023), bp_bright, owner_root)

	# Copper-framed Blueprint Board B: I_Corr (straight gallery corridor)
	var i_board := _make_node3d(bp_root, "Blueprint_ICorrBoard", Vector3(-13.28, 0.14, 0.96), owner_root)
	i_board.rotation_degrees = Vector3(-68.0, -16.0, 0.0)
	_build_copper_board_shell(i_board, "ICorr", 0.44, 0.30, copper_mat, slate_mat, owner_root)
	_visual_quad(i_board, "ICorr_Gallery", Vector2(0.32, 0.054), Vector3(0.0, 0.0, 0.018), bp_glow, owner_root)
	_visual_quad(i_board, "ICorr_PortW", Vector2(0.038, 0.108), Vector3(-0.155, 0.0, 0.021), bp_bright, owner_root)
	_visual_quad(i_board, "ICorr_PortE", Vector2(0.038, 0.108), Vector3(0.155, 0.0, 0.021), bp_bright, owner_root)

	# Incomplete 9x9 Grid Plan Board (HubBlueprintProp centerpiece)
	var grid_plate := _make_node3d(bp_root, "Blueprint_Grid9x9Plate", Vector3(-13.86, 0.27, 0.80), owner_root)
	grid_plate.rotation_degrees = Vector3(-32.0, -8.0, 0.0)
	_build_copper_board_shell(grid_plate, "Grid9x9", 0.56, 0.56, copper_mat, slate_mat, owner_root)

	# 10 horizontal + 10 vertical glowing grid lines (fractured upper-right corner = incomplete 9x9 plan)
	var span := 0.45
	var half := span * 0.5
	var step := span / 9.0
	for i in range(10):
		var offset := -half + float(i) * step
		var h_len := span * 0.68 if i >= 8 else span
		var h_x := -span * 0.16 if i >= 8 else 0.0
		_visual_quad(grid_plate, "GridH_%d" % i, Vector2(h_len, 0.006), Vector3(h_x, offset, 0.018), bp_glow, owner_root)
		var v_len := span * 0.68 if i >= 8 else span
		var v_y := -span * 0.16 if i >= 8 else 0.0
		_visual_quad(grid_plate, "GridV_%d" % i, Vector2(0.006, v_len), Vector3(offset, v_y, 0.021), bp_glow, owner_root)

	# Highlighted Center Hub cell (4,4) + cardinal anchor cells
	var cell_size := step * 0.72
	_visual_quad(grid_plate, "GridCell_Center", Vector2(cell_size, cell_size), Vector3(0.0, 0.0, 0.024), bp_bright, owner_root)
	_visual_quad(grid_plate, "GridCell_North", Vector2(cell_size, cell_size), Vector3(0.0, step, 0.024), bp_glow, owner_root)
	_visual_quad(grid_plate, "GridCell_East", Vector2(cell_size, cell_size), Vector3(step, 0.0, 0.024), bp_glow, owner_root)
	_visual_quad(grid_plate, "GridCell_West", Vector2(cell_size, cell_size), Vector3(-step, 0.0, 0.024), bp_glow, owner_root)

	return {
		"hub_blueprint_prop": bp_root,
		"blueprint_t_hall": t_board,
		"blueprint_i_corr": i_board,
		"blueprint_grid_9x9": grid_plate,
	}


static func _build_copper_board_shell(parent: Node3D, prefix: String, w: float, h: float, copper_mat: Material, slate_mat: Material, owner_root: Node) -> void:
	# Staggered rim depths (Top/Bot depth 0.032 vs Left/Right depth 0.024 vs Slate depth 0.014)
	# guarantee zero same-normal AABB overlap under any 3D tilt angle.
	var rim := 0.024
	_visual_box(parent, "%s_Slate" % prefix, Vector3(w - rim * 2.2, h - rim * 2.2, 0.014), Vector3(0.0, 0.0, 0.004), slate_mat, owner_root)
	_visual_box(parent, "%s_RimTop" % prefix, Vector3(w + 0.012, rim, 0.032), Vector3(0.0, h * 0.5 - rim * 0.5, 0.004), copper_mat, owner_root)
	_visual_box(parent, "%s_RimBot" % prefix, Vector3(w + 0.012, rim, 0.032), Vector3(0.0, -h * 0.5 + rim * 0.5, 0.004), copper_mat, owner_root)
	_visual_box(parent, "%s_RimL" % prefix, Vector3(rim, h - rim * 2.1, 0.024), Vector3(-w * 0.5 + rim * 0.5, 0.0, 0.004), copper_mat, owner_root)
	_visual_box(parent, "%s_RimR" % prefix, Vector3(rim, h - rim * 2.1, 0.024), Vector3(w * 0.5 - rim * 0.5, 0.0, 0.004), copper_mat, owner_root)


# ── 4b. Post-Exit-Door Reveal Alcove (ExitRevealAlcove) ──────────────────────

static func _build_exit_reveal_alcove(parent: Node, owner_root: Node, _helpers: Dictionary, mats: Dictionary) -> Dictionary:
	# Cool-blue bathed Level 2 (9x9 Center Hub) vestibule behind ExitDoor_Leaf (x in [-22.50, -14.88]).
	# Every boundary offset >= 0.006m from Wall_Corr_West (x=-15.04/-14.80), Ceil_Corr_Far (y=3.20/3.40),
	# Floor_Corr_Far (y=-0.20/0.00), and Abyss_West (x=-16.20/-16.00).
	var alcove := _make_node3d(parent, "ExitRevealAlcove", Vector3.ZERO, owner_root)
	var shell_mat: Material = mats["alcove_shell"]
	var floor_mat: Material = mats["alcove_floor"]
	var console_mat: Material = mats["heavy_steel"]
	var blue_glow: Material = mats["alcove_blue_glow"]
	var blue_bright: Material = mats["alcove_blue_bright"]

	# Walkable alcove floor slab (top at -0.006m, zero coplanar with Floor_Corr_Far y=0.00)
	_box_bounds_solid(alcove, "Alcove_Floor", Vector3(-22.50, -0.226, -2.80), Vector3(-14.88, -0.006, 2.80), floor_mat, owner_root)
	# Enclosure ceiling & walls (all zero-coplanar with corridor & abyss enclosure)
	_box_bounds_visual(alcove, "Alcove_Ceiling", Vector3(-22.50, 3.48, -3.04), Vector3(-15.08, 3.72, 3.04), shell_mat, owner_root)
	_box_bounds_visual(alcove, "Alcove_WallN", Vector3(-22.50, -0.006, -3.04), Vector3(-15.08, 3.48, -2.80), shell_mat, owner_root)
	_box_bounds_visual(alcove, "Alcove_WallS", Vector3(-22.50, -0.006, 2.80), Vector3(-15.08, 3.48, 3.04), shell_mat, owner_root)
	_box_bounds_visual(alcove, "Alcove_WallW", Vector3(-22.74, -0.006, -2.80), Vector3(-22.50, 3.48, 2.80), shell_mat, owner_root)
	# East vestibule return walls framing the corridor exit portal
	_box_bounds_visual(alcove, "Alcove_ReturnN", Vector3(-15.08, -0.006, -2.80), Vector3(-14.92, 3.48, -1.88), shell_mat, owner_root)
	_box_bounds_visual(alcove, "Alcove_ReturnS", Vector3(-15.08, -0.006, 1.88), Vector3(-14.92, 3.48, 2.80), shell_mat, owner_root)

	# Structural vestibule ribs
	for rx in [-16.60, -18.50, -20.40]:
		_box_bounds_visual(alcove, "Alcove_RibN_%d" % int(abs(rx) * 10), Vector3(rx - 0.08, 0.01, -2.79), Vector3(rx + 0.08, 3.46, -2.62), console_mat, owner_root)
		_box_bounds_visual(alcove, "Alcove_RibS_%d" % int(abs(rx) * 10), Vector3(rx - 0.08, 0.01, 2.62), Vector3(rx + 0.08, 3.46, 2.79), console_mat, owner_root)

	# Cool-blue ExitRevealLight (OmniLight3D)
	var reveal_light := OmniLight3D.new()
	reveal_light.name = "ExitRevealLight"
	reveal_light.position = Vector3(-18.60, 2.55, 0.0)
	reveal_light.light_color = Color(0.74, 0.90, 1.0)
	reveal_light.light_energy = 1.8
	reveal_light.omni_range = 11.0
	reveal_light.omni_attenuation = 0.72
	reveal_light.shadow_enabled = false
	alcove.add_child(reveal_light)
	reveal_light.owner = owner_root

	# Distant 9x9 Center Hub Console Silhouette
	var hub_console := _make_node3d(alcove, "Alcove_HubConsole", Vector3.ZERO, owner_root)
	_box_bounds_visual(hub_console, "HubConsole_Dais", Vector3(-21.60, 0.004, -1.26), Vector3(-19.60, 0.22, 1.26), console_mat, owner_root)
	_box_bounds_visual(hub_console, "HubConsole_Pedestal", Vector3(-21.18, 0.22, -0.78), Vector3(-20.02, 1.04, 0.78), console_mat, owner_root)
	_box_bounds_visual(hub_console, "HubConsole_DeckGlow", Vector3(-21.10, 1.04, -0.70), Vector3(-20.10, 1.10, 0.70), blue_glow, owner_root, false)
	# Twin monumental framing pylons behind the console
	_box_bounds_visual(hub_console, "HubConsole_PylonN", Vector3(-21.96, 0.004, -1.72), Vector3(-21.66, 3.24, -1.36), console_mat, owner_root)
	_box_bounds_visual(hub_console, "HubConsole_PylonS", Vector3(-21.96, 0.004, 1.36), Vector3(-21.66, 3.24, 1.72), console_mat, owner_root)
	_box_bounds_visual(hub_console, "HubConsole_PylonGlowN", Vector3(-21.66, 0.28, -1.58), Vector3(-21.62, 3.06, -1.50), blue_bright, owner_root, false)
	_box_bounds_visual(hub_console, "HubConsole_PylonGlowS", Vector3(-21.66, 0.28, 1.50), Vector3(-21.62, 3.06, 1.58), blue_bright, owner_root, false)

	# Floating Luminous 9x9 Grid Shimmer hovering above the central console (facing +X toward exit door)
	var grid_root := _make_node3d(alcove, "Alcove_FloatingGrid", Vector3(-20.56, 2.06, 0.0), owner_root)
	var grid_span := 1.80
	var grid_half := grid_span * 0.5
	var grid_step := grid_span / 9.0
	for i in range(10):
		var pos_off := -grid_half + float(i) * grid_step
		# Horizontal bars at local x = 0.00, vertical bars at local x = +0.028 (zero coplanar!)
		_visual_box(grid_root, "FloatGrid_H_%d" % i, Vector3(0.014, 0.016, grid_span), Vector3(0.0, pos_off, 0.0), blue_glow, owner_root, false)
		_visual_box(grid_root, "FloatGrid_V_%d" % i, Vector3(0.014, grid_span, 0.016), Vector3(0.028, 0.0, pos_off), blue_glow, owner_root, false)

	# Glowing floating polyomino-style hub tiles inside the 9x9 hologram (local x = -0.026)
	var tile_sz := grid_step * 0.70
	var highlight_cells := [
		["Tile_Center", 0, 0, true],
		["Tile_N1", 0, 1, false],
		["Tile_S1", 0, -1, false],
		["Tile_E1", 1, 0, false],
		["Tile_W1", -1, 0, false],
		["Tile_W2", -2, 0, false],
		["Tile_N2", 1, 1, false],
	]
	for hc in highlight_cells:
		var cell_mat: Material = blue_bright if hc[3] else blue_glow
		_visual_box(
			grid_root,
			hc[0],
			Vector3(0.014, tile_sz, tile_sz),
			Vector3(-0.026, float(hc[2]) * grid_step, float(hc[1]) * grid_step),
			cell_mat,
			owner_root,
			false
		)

	return {
		"exit_reveal_alcove": alcove,
		"exit_reveal_light": reveal_light,
		"alcove_hub_console": hub_console,
		"alcove_floating_grid": grid_root,
	}


# ── 4c. Exit Corridor Right-Corner Black Oil Seepage Suspended Micro-Motes ──

static func _build_exit_corner_tar_motes(parent: Node, owner_root: Node) -> GPUParticles3D:
	# Sparse suspended micro-particles 0.20–0.60m above SeepPatch_1_1_ExitCornerN (-13.6, 0.012, -1.56).
	# Strictly zero aerial strands/tendrils — only tiny glossy tar droplets slowly drifting upward.
	var motes := GPUParticles3D.new()
	motes.name = "ExitCornerTarMotes"
	motes.position = Vector3(-13.60, 0.40, -1.42)
	motes.amount = 14
	motes.lifetime = 4.2
	motes.preprocess = 2.0
	motes.randomness = 0.45
	motes.emitting = true
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.visibility_aabb = AABB(Vector3(-0.7, -0.4, -0.4), Vector3(1.4, 0.9, 0.8))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(0.45, 0.20, 0.18)
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 24.0
	pmat.gravity = Vector3(0.0, 0.008, 0.0)
	pmat.initial_velocity_min = 0.020
	pmat.initial_velocity_max = 0.045
	pmat.scale_min = 0.65
	pmat.scale_max = 1.15
	motes.process_material = pmat

	var sphere := SphereMesh.new()
	sphere.radius = 0.014
	sphere.height = 0.028
	sphere.radial_segments = 8
	sphere.rings = 4
	var droplet_mat := StandardMaterial3D.new()
	droplet_mat.albedo_color = Color(0.03, 0.04, 0.055, 0.92)
	droplet_mat.roughness = 0.14
	droplet_mat.metallic = 0.35
	droplet_mat.rim_enabled = true
	droplet_mat.rim = 0.42
	droplet_mat.rim_tint = 0.55
	droplet_mat.emission_enabled = true
	droplet_mat.emission = Color(0.05, 0.14, 0.16)
	droplet_mat.emission_energy_multiplier = 0.28
	sphere.material = droplet_mat
	motes.draw_pass_1 = sphere

	motes.set_meta("whitebox_preserve", true)
	parent.add_child(motes)
	motes.owner = owner_root
	return motes


# ── Internal Helpers & Material Resolution ───────────────────────────────────

static func _resolve_group(root: Node3D, helpers: Dictionary, helper_key: String, child_name: String) -> Node:
	if helpers.has(helper_key) and helpers[helper_key] is Node:
		return helpers[helper_key] as Node
	var existing := root.get_node_or_null(child_name)
	if existing != null:
		return existing
	return root


static func _resolve_materials(helpers: Dictionary) -> Dictionary:
	var h_mats: Dictionary = helpers.get("materials", {}) if helpers.get("materials") is Dictionary else {}
	return {
		"warm_wood": _pick_mat(helpers, h_mats, "warm_wood_mat", _make_matte(Color(0.54, 0.36, 0.22), 0.78)),
		"deep_wood": _pick_mat(helpers, h_mats, "wood_mat", _make_matte(Color(0.36, 0.23, 0.15), 0.80)),
		"crate": _pick_mat(helpers, h_mats, "crate_mat", _make_matte(Color(0.66, 0.46, 0.24), 0.84)),
		"glass": _pick_mat(helpers, h_mats, "glass_mat", _make_glass()),
		"frame_dark": _pick_mat(helpers, h_mats, "door_mat", WhiteboxRender.get_material("door")),
		"heavy_steel": _pick_mat(helpers, h_mats, "heavy_steel_mat", _make_matte(Color(0.18, 0.22, 0.25), 0.64, 0.28)),
		"conduit_steel": _make_matte(Color(0.13, 0.16, 0.19), 0.56, 0.38),
		"brass": _make_matte(Color(0.76, 0.60, 0.30), 0.42, 0.55),
		"copper_frame": _make_matte(Color(0.72, 0.45, 0.24), 0.40, 0.58),
		"blueprint_slate": _make_matte(Color(0.06, 0.12, 0.18), 0.62, 0.12),
		"cyan_seam": _make_emissive(Color(0.24, 0.90, 0.88), Color(0.20, 0.88, 0.86), 1.85),
		"warm_gold_halo": _make_emissive(Color(1.0, 0.90, 0.62), Color(1.0, 0.82, 0.44), 2.6),
		"warm_beam_outer": _make_beam_mat(Color(1.0, 0.88, 0.56, 0.36)),
		"warm_beam_core": _make_beam_mat(Color(1.0, 0.95, 0.72, 0.56)),
		"warm_ground_pool": _make_ground_pool_mat(Color(1.0, 0.88, 0.56, 0.52)),
		"blueprint_cyan": _make_emissive(Color(0.34, 0.86, 1.0), Color(0.28, 0.82, 1.0), 1.75),
		"blueprint_white_cyan": _make_emissive(Color(0.78, 0.96, 1.0), Color(0.68, 0.94, 1.0), 2.35),
		"alcove_shell": _make_matte(Color(0.09, 0.14, 0.20), 0.86, 0.08),
		"alcove_floor": _make_matte(Color(0.11, 0.17, 0.24), 0.72, 0.14),
		"alcove_blue_glow": _make_emissive(Color(0.56, 0.84, 1.0), Color(0.46, 0.80, 1.0), 1.65),
		"alcove_blue_bright": _make_emissive(Color(0.80, 0.94, 1.0), Color(0.70, 0.92, 1.0), 2.40),
	}


static func _pick_mat(helpers: Dictionary, h_mats: Dictionary, key: String, fallback: Material) -> Material:
	if helpers.has(key) and helpers[key] is Material:
		return helpers[key] as Material
	if h_mats.has(key) and h_mats[key] is Material:
		return h_mats[key] as Material
	return fallback


static func _make_matte(albedo: Color, rough := 0.82, metal := 0.04) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	return m


static func _make_emissive(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.42
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


static func _make_glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.74, 0.90, 0.26)
	m.roughness = 0.08
	m.metallic = 0.12
	return m


static func _make_beam_mat(albedo: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 beam_color : source_color = vec4(1.0, 0.88, 0.56, 0.36);
void fragment() {
	float cam_fade = smoothstep(0.25, 0.95, -VERTEX.z);
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.35);
	float axial = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y) * 0.45);
	ALBEDO = beam_color.rgb;
	ALPHA = beam_color.a * cam_fade * edge * axial;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("beam_color", albedo)
	return m


static func _make_ground_pool_mat(albedo: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 pool_color : source_color = vec4(1.0, 0.88, 0.56, 0.52);
void fragment() {
	vec2 d = UV * 2.0 - vec2(1.0);
	float r = length(d);
	float core = smoothstep(1.0, 0.15, r);
	float hot = smoothstep(0.45, 0.0, r) * 0.45;
	ALBEDO = pool_color.rgb;
	ALPHA = pool_color.a * (core * core + hot);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("pool_color", albedo)
	return m


static func _make_node3d(parent: Node, node_name: String, pos: Vector3, owner_root: Node) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	n.owner = owner_root
	return n


static func _visual_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material, owner_root: Node, cast_shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("whitebox_preserve", true)
	parent.add_child(mi)
	mi.owner = owner_root
	return mi


static func _visual_quad(parent: Node, node_name: String, size: Vector2, pos: Vector3, mat: Material, owner_root: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("whitebox_preserve", true)
	parent.add_child(mi)
	mi.owner = owner_root
	return mi


static func _box_bounds_visual(parent: Node, node_name: String, bmin: Vector3, bmax: Vector3, mat: Material, owner_root: Node, cast_shadows := true) -> MeshInstance3D:
	var size := bmax - bmin
	assert(size.x > 0.001 and size.y > 0.001 and size.z > 0.001, "Invalid box bounds for %s" % node_name)
	var center := (bmin + bmax) * 0.5
	return _visual_box(parent, node_name, size, center, mat, owner_root, cast_shadows)


static func _box_bounds_solid(parent: Node, node_name: String, bmin: Vector3, bmax: Vector3, mat: Material, owner_root: Node) -> StaticBody3D:
	var size := bmax - bmin
	assert(size.x > 0.001 and size.y > 0.001 and size.z > 0.001, "Invalid solid box bounds for %s" % node_name)
	var center := (bmin + bmax) * 0.5
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = center
	body.set_meta("whitebox_preserve", true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.set_meta("whitebox_preserve", true)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	_own_recursive(body, owner_root)
	return body


static func _own_recursive(node: Node, owner_root: Node) -> void:
	node.owner = owner_root
	for c in node.get_children():
		_own_recursive(c, owner_root)
