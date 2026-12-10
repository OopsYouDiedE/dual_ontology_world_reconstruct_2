class_name BedroomVentBuilder
extends RefCounted
## Spatial narrative & compression-release builder for the opening bedroom,
## entry hallway, north night window well, and west maintenance vent duct.
##
## Strictly follows the testbed's zero-coplanar-overlap rule and preserves
## existing traversal clearances (hallway z=0 path, vent crouch clearance).

const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")


static func build(root: Node3D, helpers: Dictionary = {}) -> Dictionary:
	assert(root != null, "BedroomVentBuilder.build requires a valid root Node3D")

	var arch_grp := _get_or_create_group(root, "Architecture")
	var night_well_grp := _get_or_create_group(root, "NightWindowWell")
	var vent_grp := _get_or_create_group(root, "VentDuct")
	var dyn_grp := _get_or_create_group(root, "DynamicState")
	var props_grp := _get_or_create_group(root, "Props")
	var lighting_grp := _get_or_create_group(root, "Lighting")
	var env_vols_grp := _get_or_create_group(root, "EnvironmentVolumes")

	var heavy_steel_mat: Material = _resolve_mat(
		helpers,
		"heavy_steel_mat",
		_make_matte_mat(helpers, Color(0.18, 0.22, 0.25), 0.68)
	)
	var door_mat: Material = _resolve_mat(
		helpers,
		"door_mat",
		WhiteboxRender.get_material("door")
	)

	# 1. Hallway Compression (x in [3.24, 7.60], wall ribs + shallow flush ceiling trim)
	_build_hallway_compression(root, arch_grp, helpers)

	# 2. Night Window Well Deep Props & Diagonal Moonlight Spot
	var moon_spot := _build_night_well_deep_props(root, night_well_grp, lighting_grp, helpers)

	# 3. Post-Wake Dropped Vent Grille + 2 Loose Bolts (mutually exclusive with VentPreSleepGrille)
	var vent_dropped_grille := _build_vent_dropped_grille(root, dyn_grp, helpers, heavy_steel_mat, door_mat)

	# 4. Vent Duct Compression Ribs, Bent Entrance Slat & Dedicated Local Environment Volume
	_build_vent_compression(root, vent_grp, helpers, heavy_steel_mat, door_mat)
	var env_vol_vent := _build_env_vol_vent(root, env_vols_grp)

	# 5. Bedside Night Rule Card on Nightstand
	var bedside_card := _build_bedside_rule_card(root, props_grp, helpers)

	return {
		"vent_dropped_grille": vent_dropped_grille,
		"env_vol_vent": env_vol_vent,
		"moon_spot": moon_spot,
		"bedside_card": bedside_card,
	}


# ── 1. Hallway Compression (Narrow -> Wide Release into 3.80m Bedroom) ──

static func _build_hallway_compression(root: Node3D, arch_grp: Node3D, helpers: Dictionary) -> Node3D:
	var comp := _make_node3d(root, arch_grp, "HallwayCompression")
	var dark_rib_mat := _make_matte_mat(helpers, Color(0.32, 0.34, 0.38), 0.86)
	var ceiling_trim_mat := _make_matte_mat(helpers, Color(0.68, 0.68, 0.70), 0.82)

	# Two wall-hugging arch rib pairs at x = 4.25 and x = 5.85.
	# North/South inner wall faces are at z = -1.80 / +1.80; leave 0.005m gap
	# to prevent same-normal coplanar overlap, protrude 0.24m into corridor.
	# Shallow 0.12m flush light-grey ceiling trim strips (y in [3.66, 3.78], 0.02m below
	# Ceil_Hallway y=3.80) cap the side ribs cleanly without creating a black overhead band.
	for idx in range(2):
		var rx := 4.25 if idx == 0 else 5.85
		var tag := "A" if idx == 0 else "B"

		var col_n := _box_bounds(
			root,
			helpers,
			comp,
			"HallRib_%s_North" % tag,
			Vector3(rx - 0.11, 0.00, -1.795),
			Vector3(rx + 0.11, 3.66, -1.555),
			dark_rib_mat,
			true
		)
		var col_s := _box_bounds(
			root,
			helpers,
			comp,
			"HallRib_%s_South" % tag,
			Vector3(rx - 0.11, 0.00, 1.555),
			Vector3(rx + 0.11, 3.66, 1.795),
			dark_rib_mat,
			true
		)
		var beam := _box_bounds(
			root,
			helpers,
			comp,
			"HallSoffitBeam_%s" % tag,
			Vector3(rx - 0.13, 3.66, -1.795),
			Vector3(rx + 0.13, 3.78, 1.795),
			ceiling_trim_mat,
			false
		)
		if beam is GeometryInstance3D:
			(beam as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for n in [col_n, col_s, beam]:
			n.set_meta("whitebox_preserve", true)

	return comp


# ── 2. Night Window Well Deep Silhouettes & Diagonal Moonlight Spot ──

static func _build_night_well_deep_props(
	root: Node3D,
	night_well_grp: Node3D,
	lighting_grp: Node3D,
	helpers: Dictionary
) -> SpotLight3D:
	var deep := _make_node3d(root, night_well_grp, "NightWellDeepProps")
	var silhouette_mat := _make_matte_mat(helpers, Color(0.03, 0.05, 0.09), 0.94)
	var warm_win_mat := _make_emissive_mat(
		helpers,
		Color(0.95, 0.78, 0.46),
		Color(0.96, 0.72, 0.34),
		0.85
	)

	# Three stepped distant roofline / clocktower tiers framed between
	# NightSilhouette_Left (x <= -0.90) and NightSilhouette_Right (x >= 0.75).
	# All silhouettes disable shadow casting so they never occlude NightWellMoonSpot.
	var silhouette_specs := [
		["NightRidge_Tier1_Base", Vector3(-0.88, 0.01, -5.65), Vector3(0.73, 1.38, -5.35)],
		["NightRidge_Tier1_Gable", Vector3(-0.52, 1.38, -5.60), Vector3(0.24, 1.62, -5.40)],
		["NightRidge_Tier2_Wing", Vector3(-0.86, 0.015, -6.32), Vector3(0.72, 1.94, -5.92)],
		["NightRidge_Tier2_Parapet", Vector3(0.18, 1.94, -6.26), Vector3(0.68, 2.24, -5.98)],
		["NightTower_Tier3_Shaft", Vector3(-0.62, 0.02, -7.18), Vector3(0.22, 2.68, -6.62)],
		["NightTower_Tier3_Belfry", Vector3(-0.48, 2.68, -7.12), Vector3(0.08, 3.16, -6.68)],
		["NightTower_Tier3_Spire", Vector3(-0.32, 3.16, -7.02), Vector3(-0.08, 3.58, -6.78)],
	]
	for spec in silhouette_specs:
		var node := _box_bounds(root, helpers, deep, spec[0], spec[1], spec[2], silhouette_mat, false)
		node.set_meta("whitebox_preserve", true)
		if node is GeometryInstance3D:
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# One faint distant warm-lit window on the Tier-3 clocktower face
	var warm_win := _box_bounds(
		root,
		helpers,
		deep,
		"NightTower_WarmWindow",
		Vector3(-0.28, 2.18, -6.615),
		Vector3(-0.12, 2.42, -6.585),
		warm_win_mat,
		false
	)
	warm_win.set_meta("whitebox_preserve", true)
	if warm_win is GeometryInstance3D:
		(warm_win as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Diagonal moonlight spot projecting window mullions onto bedroom floor & dark desk
	var moon_spot := SpotLight3D.new()
	moon_spot.name = "NightWellMoonSpot"
	var spot_origin := Vector3(0.4, 3.6, -6.5)
	var spot_target := Vector3(0.0, 0.0, -1.2)
	moon_spot.position = spot_origin
	moon_spot.basis = Basis.looking_at((spot_target - spot_origin).normalized(), Vector3.UP)
	moon_spot.light_color = Color(0.52, 0.68, 0.96)
	moon_spot.light_energy = 1.35
	moon_spot.spot_range = 12.5
	moon_spot.spot_angle = 38.0
	moon_spot.spot_attenuation = 0.65
	moon_spot.spot_angle_attenuation = 0.55
	moon_spot.shadow_enabled = true
	moon_spot.shadow_blur = 1.2
	moon_spot.shadow_bias = 0.03
	moon_spot.shadow_normal_bias = 1.2
	lighting_grp.add_child(moon_spot)
	moon_spot.owner = root

	return moon_spot


# ── 3. Post-Wake Dropped Vent Grille & Loose Bolts ──

static func _build_vent_dropped_grille(
	root: Node3D,
	dyn_grp: Node3D,
	helpers: Dictionary,
	heavy_steel_mat: Material,
	door_mat: Material
) -> Node3D:
	var dropped := _make_node3d(root, dyn_grp, "VentDroppedGrille")
	dropped.visible = false

	var bolt_mat := _make_matte_mat(helpers, Color(0.52, 0.55, 0.58), 0.45)

	# Slightly canted metal louver panel on floor south of WestDresser:
	# world AABB stays strictly inside x in [-2.40, -1.75], y in [0.005, 0.065], z in [0.68, 1.16].
	var pivot := _make_node3d(root, dropped, "DroppedGrille_Pivot", Vector3(-2.075, 0.030, 0.92))
	pivot.rotation_degrees = Vector3(2.0, 10.0, -1.5)

	var plate := _box_bounds(
		root,
		helpers,
		pivot,
		"DroppedGrille_Plate",
		Vector3(-0.25, -0.007, -0.17),
		Vector3(0.25, 0.007, 0.17),
		heavy_steel_mat,
		false
	)
	plate.set_meta("whitebox_preserve", true)

	for i in range(3):
		var sz := -0.095 + float(i) * 0.095
		var slat := _box_bounds(
			root,
			helpers,
			pivot,
			"DroppedGrille_Slat_%d" % (i + 1),
			Vector3(-0.21, 0.009, sz - 0.018),
			Vector3(0.21, 0.021, sz + 0.018),
			door_mat,
			false
		)
		slat.set_meta("whitebox_preserve", true)

	# Two 0.04m loose bolts scattered beside the dropped grille
	var bolt1 := _box_bounds(
		root,
		helpers,
		dropped,
		"DroppedGrille_Bolt_1",
		Vector3(-2.395, 0.005, 0.682),
		Vector3(-2.355, 0.045, 0.722),
		bolt_mat,
		false
	)
	var bolt2 := _box_bounds(
		root,
		helpers,
		dropped,
		"DroppedGrille_Bolt_2",
		Vector3(-1.795, 0.005, 1.118),
		Vector3(-1.755, 0.045, 1.158),
		bolt_mat,
		false
	)
	bolt1.set_meta("whitebox_preserve", true)
	bolt2.set_meta("whitebox_preserve", true)

	return dropped


# ── 4. Vent Duct Compression Ribs, Bent Slat & EnvVol_Vent ──

static func _build_vent_compression(
	root: Node3D,
	vent_grp: Node3D,
	helpers: Dictionary,
	heavy_steel_mat: Material,
	door_mat: Material
) -> Node3D:
	var vcomp := _make_node3d(root, vent_grp, "VentCompression")

	# Three 0.04m-thick ring-shaped metal ribs spaced 0.65m apart inside VentDuct
	# (x in [-5.36, -3.24], inner y in [1.80, 3.12], inner z in [-0.45, 0.45]).
	# with_collision=false preserves crouch traversal clearance; 0.005m wall offset
	# guarantees zero coplanar overlap with duct surfaces.
	var rib_xs := [-4.95, -4.30, -3.65]
	for idx in range(rib_xs.size()):
		var rx: float = rib_xs[idx]
		var tag := "VentRib_%d" % (idx + 1)
		var rib_nodes := [
			_box_bounds(
				root,
				helpers,
				vcomp,
				"%s_Top" % tag,
				Vector3(rx - 0.02, 3.08, -0.445),
				Vector3(rx + 0.02, 3.115, 0.445),
				heavy_steel_mat,
				false
			),
			_box_bounds(
				root,
				helpers,
				vcomp,
				"%s_Bot" % tag,
				Vector3(rx - 0.02, 1.805, -0.445),
				Vector3(rx + 0.02, 1.84, 0.445),
				heavy_steel_mat,
				false
			),
			_box_bounds(
				root,
				helpers,
				vcomp,
				"%s_North" % tag,
				Vector3(rx - 0.02, 1.84, -0.445),
				Vector3(rx + 0.02, 3.08, -0.41),
				heavy_steel_mat,
				false
			),
			_box_bounds(
				root,
				helpers,
				vcomp,
				"%s_South" % tag,
				Vector3(rx - 0.02, 1.84, 0.41),
				Vector3(rx + 0.02, 3.08, 0.445),
				heavy_steel_mat,
				false
			),
		]
		for rn in rib_nodes:
			rn.set_meta("whitebox_preserve", true)

	# Tilted broken louver slat at bedroom-side vent entrance to cast distorted
	# teal silhouette shadows from CorridorVentSpillSpot.
	var bent_slat := _box_bounds(
		root,
		helpers,
		vcomp,
		"Vent_Grille_BentSlat",
		Vector3(-0.015, -0.0225, -0.36),
		Vector3(0.015, 0.0225, 0.36),
		door_mat,
		false
	)
	bent_slat.position = Vector3(-3.14, 2.84, -0.06)
	bent_slat.rotation_degrees = Vector3(19.0, 6.0, -8.0)
	bent_slat.set_meta("whitebox_preserve", true)

	return vcomp


static func _build_env_vol_vent(root: Node3D, env_vols_grp: Node3D) -> Node3D:
	var vol := LocalEnvVol.new()
	vol.name = "EnvVol_Vent"
	vol.position = Vector3(-4.30, 2.45, 0.0)
	vol.active = true
	vol.priority = 16
	vol.box_size = Vector3(2.4, 1.6, 1.4)
	vol.blend_distance = 0.35
	vol.blend_speed = 10.0
	vol.ambient_light_color = Color(0.10, 0.24, 0.28)
	vol.ambient_light_energy = 0.04
	vol.background_color = Color(0.0, 0.0, 0.0)
	vol.tonemap_exposure = 0.84
	vol.fog_enabled = true
	vol.fog_light_color = Color(0.01, 0.035, 0.045)
	vol.fog_light_energy = 0.20
	vol.fog_density = 0.095
	vol.whitebox_fresnel_strength = 0.015
	env_vols_grp.add_child(vol)
	vol.owner = root
	return vol


# ── 5. Bedside Night Rule Card ──

static func _build_bedside_rule_card(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Placed on Nightstand top (y=0.62, x in [-0.58, 0.02], z in [2.25, 2.85]),
	# clear of BedsideLamp_Base (z in [2.45, 2.65]), with 0.003m lift above y=0.62.
	var card := _make_node3d(root, props_grp, "BedsideRuleCard", Vector3(-0.42, 0.626, 2.34))
	card.rotation_degrees = Vector3(0.0, -14.0, 0.0)

	var paper_mat := _make_emissive_mat(
		helpers,
		Color(0.96, 0.93, 0.84),
		Color(0.95, 0.88, 0.72),
		0.35
	)
	var ink_mat := _make_matte_mat(helpers, Color(0.16, 0.15, 0.14), 0.85)

	var sheet := _box_bounds(
		root,
		helpers,
		card,
		"RuleCard_Paper",
		Vector3(-0.09, -0.003, -0.06),
		Vector3(0.09, 0.003, 0.06),
		paper_mat,
		false
	)
	sheet.set_meta("whitebox_preserve", true)

	var header := _box_bounds(
		root,
		helpers,
		card,
		"RuleCard_HeaderLine",
		Vector3(-0.065, 0.003, -0.042),
		Vector3(0.065, 0.007, -0.026),
		ink_mat,
		false
	)
	header.set_meta("whitebox_preserve", true)

	return card


# ── Internal Helpers ──

static func _get_or_create_group(root: Node3D, group_name: String) -> Node3D:
	var existing := root.get_node_or_null(group_name) as Node3D
	if existing != null:
		return existing
	return _make_node3d(root, root, group_name)


static func _make_node3d(root: Node3D, parent: Node, node_name: String, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	n.owner = root
	return n


static func _resolve_mat(helpers: Dictionary, key: String, fallback: Material) -> Material:
	if helpers.has(key) and helpers[key] is Material:
		return helpers[key] as Material
	var mats: Variant = helpers.get("mats", null)
	if mats is Dictionary and (mats as Dictionary).has(key) and mats[key] is Material:
		return mats[key] as Material
	return fallback


static func _make_matte_mat(helpers: Dictionary, albedo: Color, rough := 0.82) -> StandardMaterial3D:
	var fn: Variant = helpers.get("make_matte_mat", null)
	if fn is Callable:
		var res: Variant = (fn as Callable).call(albedo, rough)
		if res is StandardMaterial3D:
			return res as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = 0.04
	return m


static func _make_emissive_mat(
	helpers: Dictionary,
	albedo: Color,
	emission: Color,
	energy: float
) -> StandardMaterial3D:
	var fn: Variant = helpers.get("make_emissive_mat", null)
	if fn is Callable:
		var res: Variant = (fn as Callable).call(albedo, emission, energy)
		if res is StandardMaterial3D:
			return res as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.45
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


static func _box_bounds(
	root: Node3D,
	helpers: Dictionary,
	parent: Node,
	node_name: String,
	bmin: Vector3,
	bmax: Vector3,
	mat: Material,
	with_collision := true
) -> Node3D:
	var fn: Variant = helpers.get("box_bounds", null)
	if fn is Callable:
		var res: Variant = (fn as Callable).call(parent, node_name, bmin, bmax, mat, with_collision)
		if res is Node3D:
			return res as Node3D

	var size := bmax - bmin
	assert(size.x > 0.001 and size.y > 0.001 and size.z > 0.001, "Invalid box bounds for %s" % node_name)
	var center := (bmin + bmax) * 0.5
	var bm := BoxMesh.new()
	bm.size = size
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = center
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = bm
		if mat != null:
			mi.material_override = mat
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)
		mi.owner = root
		cs.owner = root
		body.owner = root
		return body

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = center
	mi.mesh = bm
	if mat != null:
		mi.material_override = mat
	parent.add_child(mi)
	mi.owner = root
	return mi
