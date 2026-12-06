extends RefCounted
class_name CitadelV2TemporalFold
## Citadel V2 — Zone 5 (`zone_temporal_fold`): Non-Euclidean Temporal Fold Gallery.
##
## Independently stages the signature "interior/exterior separation + temporal overlap"
## spectacle of the 1900 liminal world (overlapping world coordinates around (0, 0, 0),
## Y = 0.0..12.0m):
##   1. Dual-Era Intersecting Main Corridor (Y = 0.0..12.0m):
##      - Lower Belle Epoque hotel hall: walnut wainscoting, oxblood bordered carpet,
##        warm-gold brass wall sconces, arched vintage doorframes, 1900 furniture.
##      - Spatial Fold Spectacle: a 22-degree rotated, +2.8m elevated anomalous hotel
##        corridor slicing diagonally straight through the main hall, plus 3 massive
##        Ø2.2m riveted cyan-glow basement boiler pipes smashing through the walls and
##        serving as walkable diagonal aerial bridges between levels.
##   2. Inverted Mirror Dome (Y = 9.5m) & Floating Fractured Stepping Stones:
##      - Complete upside-down 1900 hotel corridor mirror suspended at Y = 9.5m
##        (inverted carpet, dining tables, chairs, chandeliers, wrought-iron railings)
##        washed in deep violet-indigo rim light.
##      - Central temporal chasm with 3 staggered floating stepping-stone platforms
##        (1.8m jumpable gaps) leading to a stabilized 3200K warm-gold brass anchor
##        hearth altar, with a right-side unlockable one-way wrought-iron shortcut gate
##        looping back to the lower entrance.
##   3. High-Saturation Tri-Polarity Lighting (target luminance 0.20-0.36):
##      - Warm Gold (#ffb35c) | Anomalous Cyan (#38e2ff) | Deep Violet-Indigo (#58429e).
##
## 100% AcademyFurnitureCatalog 1900 materials & props; Layer-1 colliders on all
## walkable surfaces; ZERO Label3D nodes.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const ShortcutKit := preload("res://levels/opening_15m_citadel_v2/CitadelV2ShortcutKit.gd")

# High-saturation tri-polarity palette
const COLOR_WARM_GOLD := Color("ffb35c")
const COLOR_HEARTH_3200K := Color("ffb35c")
const COLOR_ANOMALY_CYAN := Color("38e2ff")
const COLOR_INVERTED_VIOLET := Color("58429e")
const COLOR_INVERTED_VIOLET_BRIGHT := Color("7e63d6")
const COLOR_VALVE_RED := Color("b83228")

# Macro corridor envelope
const CORRIDOR_HALF_W: float = 5.0
const CORRIDOR_Z_SOUTH: float = 16.0
const CORRIDOR_Z_NORTH: float = -18.0
const CORRIDOR_HEIGHT: float = 12.0
const INVERTED_DECK_Y: float = 9.5
const ANOMALY_ELEV_Y: float = 2.8
const ANOMALY_YAW_DEG: float = 22.0
const PIPE_DIAMETER: float = 2.2
const PIPE_RADIUS: float = 1.1
const JUMP_GAP_LEN: float = 1.8

static var _mat_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Public Entry Point
# ---------------------------------------------------------------------------

static func build_temporal_fold(parent: Node3D, lights_root: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "zone_temporal_fold"
	if parent != null:
		parent.add_child(root)

	var lroot := Node3D.new()
	lroot.name = "TemporalFoldLights"
	if lights_root != null:
		lights_root.add_child(lroot)
	else:
		root.add_child(lroot)

	var stats := {
		"pipes": 0,
		"stepping_stones": 0,
		"lights": 0,
		"colliders": 0,
		"props": 0,
	}
	var lights: Array = []

	# 1. Main 1900 Hotel Corridor Shell (South Vestibule, North Sanctuary, Walls, Vault)
	_build_main_corridor_shell(root, lroot, lights, stats)

	# 2. Central Temporal Chasm & 3 Floating Stepping-Stone Jump Platforms (1.8m gaps)
	_build_chasm_and_stepping_stones(root, lroot, lights, stats)

	# 3. 22-Degree Rotated + 2.8m Elevated Anomalous Hotel Corridor
	_build_elevated_anomalous_corridor(root, lroot, lights, stats)

	# 4. Three Ø2.2m Cyan-Glow Riveted Boiler Pipes as Diagonal Aerial Bridges
	_build_boiler_pipe_bridges(root, lroot, lights, stats)

	# 5. Upside-Down Mirror Corridor Dome at Y = 9.5m
	_build_inverted_mirror_dome(root, lroot, lights, stats)

	# 6. Stabilized 3200K Warm-Gold Brass Anchor Hearth Altar (North End)
	var anchor_hearth: Node3D = _build_anchor_hearth_altar(root, lroot, lights, stats)

	# 7. Right-Side Return Gallery & Unlockable One-Way Wrought-Iron Shortcut Gate
	var shortcut_entry: Dictionary = _build_right_shortcut_gallery(root, lroot, lights, stats)

	# 8. Tri-Polarity Ambient Fill & Rim Balance (keeps camera brightness 0.20-0.36)
	_build_tri_polarity_lighting_rig(lroot, lights, stats)

	return {
		"root": root,
		"zone_id": "zone_temporal_fold",
		"lights": lights,
		"shortcuts": [shortcut_entry],
		"anchor_hearth": anchor_hearth,
		"spawn_point": Vector3(0.0, 0.25, 13.5),
		"camera_bookmarks": {
			"entry_vista": {
				"pos": Vector3(0.0, 2.2, 13.8),
				"target": Vector3(0.0, 4.2, -4.0),
			},
			"pipe_bridge": {
				"pos": Vector3(-3.8, 3.6, 8.2),
				"target": Vector3(1.2, 3.2, -2.5),
			},
			"inverted_mirror": {
				"pos": Vector3(-2.6, 3.8, 7.5),
				"target": Vector3(0.4, 8.6, -3.5),
			},
			"fracture_jumps": {
				"pos": Vector3(2.8, 2.4, 6.2),
				"target": Vector3(-0.6, 0.6, -5.5),
			},
			"hearth_altar": {
				"pos": Vector3(0.0, 2.0, -9.2),
				"target": Vector3(0.0, 2.2, -16.8),
			},
		},
		"stats": stats,
	}


# ---------------------------------------------------------------------------
# Material Helpers (100% derived from AcademyFurnitureCatalog)
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return FurnitureCatalog.material(preset)


static func _mat_tinted(key: String, base_preset: String, tint: Color, roughness_override: float = -1.0, metallic_override: float = -1.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := _mat(base_preset).duplicate() as StandardMaterial3D
	m.albedo_color = tint
	if roughness_override >= 0.0:
		m.roughness = roughness_override
	if metallic_override >= 0.0:
		m.metallic = metallic_override
	_mat_cache[key] = m
	return m


static func _mat_emissive(key: String, base_preset: String, color: Color, energy: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := _mat(base_preset).duplicate() as StandardMaterial3D
	m.albedo_color = color
	m.roughness = 0.22
	m.metallic = 0.05
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


static func _mat_boiler_iron() -> StandardMaterial3D:
	return _mat_tinted("tf_boiler_iron", "iron_wrought", Color("21303a"), 0.42, 0.78)


static func _mat_boiler_flange() -> StandardMaterial3D:
	return _mat_tinted("tf_boiler_flange", "iron_wrought", Color("324552"), 0.36, 0.84)


static func _mat_plaster_warm() -> StandardMaterial3D:
	return _mat_tinted("tf_plaster_warm", "linen_cream", Color("d8ccb6"), 0.88, 0.0)


static func _mat_plaster_inverted() -> StandardMaterial3D:
	return _mat_tinted("tf_plaster_inverted", "linen_cream", Color("8f84ab"), 0.86, 0.0)


static func _mat_vault_indigo() -> StandardMaterial3D:
	return _mat_tinted("tf_vault_indigo", "slate_honed", Color("221e38"), 0.72, 0.14)


static func _mat_carpet_oxblood() -> StandardMaterial3D:
	return _mat_tinted("tf_carpet_oxblood", "leather_oxblood", Color("6b1f22"), 0.78, 0.02)


static func _mat_carpet_inverted() -> StandardMaterial3D:
	return _mat_tinted("tf_carpet_inverted", "leather_oxblood", Color("50214a"), 0.76, 0.04)


static func _mat_valve_red() -> StandardMaterial3D:
	return _mat_tinted("tf_valve_red", "brass_antique", COLOR_VALVE_RED, 0.36, 0.68)


static func _mat_glow_gold() -> StandardMaterial3D:
	return _mat_emissive("tf_glow_gold", "beeswax_candle", COLOR_WARM_GOLD, 2.6)


static func _mat_glow_hearth() -> StandardMaterial3D:
	return _mat_emissive("tf_glow_hearth", "beeswax_candle", Color("ff9d3d"), 3.4)


static func _mat_glow_cyan() -> StandardMaterial3D:
	return _mat_emissive("tf_glow_cyan", "beeswax_candle", COLOR_ANOMALY_CYAN, 2.8)


static func _mat_glow_violet() -> StandardMaterial3D:
	return _mat_emissive("tf_glow_violet", "beeswax_candle", COLOR_INVERTED_VIOLET_BRIGHT, 2.4)


# ---------------------------------------------------------------------------
# Geometry, Collider (Layer-1) & Light Primitives
# ---------------------------------------------------------------------------

static func _add_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	node_name: String = "Box",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cyl(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Cyl",
	rot: Vector3 = Vector3.ZERO,
	radial_segments: int = 20
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = radial_segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_torus(
	parent: Node3D,
	inner_r: float,
	outer_r: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Torus",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 24
	mesh.ring_segments = 14
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Sphere"
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_box_collider(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	node_name: String,
	stats: Dictionary,
	rot: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.collision_layer = 1
	sb.collision_mask = 1
	sb.position = pos
	sb.rotation = rot
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	parent.add_child(sb)
	stats["colliders"] = int(stats["colliders"]) + 1
	return sb


static func _add_solid_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	node_name: String,
	stats: Dictionary,
	rot: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	_add_box(parent, size, pos, mat, node_name + "_Mesh", rot)
	return _add_box_collider(parent, size, pos, node_name + "_Col", stats, rot)


static func _add_omni_light(
	lights_parent: Node3D,
	pos: Vector3,
	color: Color,
	energy: float,
	omni_range: float,
	node_name: String,
	lights: Array,
	stats: Dictionary,
	attenuation: float = 1.22,
	cast_shadow: bool = false
) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = omni_range
	l.omni_attenuation = attenuation
	l.shadow_enabled = cast_shadow
	lights_parent.add_child(l)
	lights.append(l)
	stats["lights"] = int(stats["lights"]) + 1
	return l


static func _spawn_prop(
	parent: Node3D,
	kind: String,
	id: String,
	pos: Vector3,
	yaw_rad: float,
	stats: Dictionary,
	uniform_scale: float = 1.0,
	preset_override: String = ""
) -> Node3D:
	var n: Node3D = null
	if kind == "glb":
		n = FurnitureCatalog.spawn_glb(parent, id, pos, yaw_rad, uniform_scale, preset_override)
	else:
		n = FurnitureCatalog.spawn_recipe(parent, id, pos, yaw_rad, {}, preset_override)
	if n != null:
		stats["props"] = int(stats["props"]) + 1
	return n


# ---------------------------------------------------------------------------
# Architectural Detail Helpers (Wainscoting, Vintage Doorframes, Brass Sconces)
# ---------------------------------------------------------------------------

static func _build_vintage_doorframe(
	parent: Node3D,
	pos: Vector3,
	yaw_deg: float,
	node_name: String,
	mat_walnut: Material,
	mat_brass: Material,
	mat_oak: Material
) -> Node3D:
	var df := Node3D.new()
	df.name = node_name
	df.position = pos
	df.rotation_degrees.y = yaw_deg
	parent.add_child(df)

	# Recessed walnut door leaf (width 1.4m, height 2.55m)
	_add_box(df, Vector3(1.42, 2.55, 0.12), Vector3(0.0, 1.275, -0.06), mat_oak, "DoorLeaf")
	# Upper & lower inset beveled panels
	_add_box(df, Vector3(1.06, 0.92, 0.05), Vector3(0.0, 1.82, 0.01), mat_walnut, "UpperPanel")
	_add_box(df, Vector3(1.06, 0.82, 0.05), Vector3(0.0, 0.68, 0.01), mat_walnut, "LowerPanel")
	# Brass doorknob + escutcheon plate
	_add_box(df, Vector3(0.07, 0.24, 0.03), Vector3(0.54, 1.08, 0.02), mat_brass, "Escutcheon")
	_add_sphere(df, 0.055, Vector3(0.54, 1.06, 0.08), mat_brass, "Knob")

	# Fluted walnut pilasters (left & right jambs)
	for sx: float in [-0.82, 0.82]:
		var tag := "L" if sx < 0.0 else "R"
		_add_box(df, Vector3(0.22, 2.72, 0.22), Vector3(sx, 1.36, 0.04), mat_walnut, "Jamb_" + tag)
		_add_box(df, Vector3(0.28, 0.20, 0.28), Vector3(sx, 0.10, 0.05), mat_walnut, "Plinth_" + tag)
		_add_box(df, Vector3(0.26, 0.12, 0.26), Vector3(sx, 2.74, 0.05), mat_brass, "Capital_" + tag)

	# Entablature lintel + Belle Epoque brass transom grille + cornice pediment
	_add_box(df, Vector3(2.04, 0.18, 0.28), Vector3(0.0, 2.86, 0.06), mat_walnut, "Lintel")
	_add_box(df, Vector3(2.18, 0.10, 0.34), Vector3(0.0, 3.00, 0.09), mat_brass, "CorniceTrim")
	_add_box(df, Vector3(1.48, 0.44, 0.10), Vector3(0.0, 3.24, 0.01), mat_walnut, "TransomFrame")
	for bx: float in [-0.45, 0.0, 0.45]:
		_add_cyl(df, 0.022, 0.40, Vector3(bx, 3.24, 0.06), mat_brass, "TransomBar_%d" % int(roundf(bx * 10.0)))
	_add_box(df, Vector3(2.26, 0.14, 0.36), Vector3(0.0, 3.50, 0.10), mat_walnut, "PedimentCap")
	return df


static func _build_brass_wall_sconce(
	parent: Node3D,
	lights_parent: Node3D,
	pos: Vector3,
	facing_yaw_deg: float,
	node_name: String,
	lights: Array,
	stats: Dictionary,
	add_light: bool = true,
	light_color: Color = COLOR_WARM_GOLD,
	energy: float = 2.4,
	omni_range: float = 15.0
) -> Node3D:
	var sc := Node3D.new()
	sc.name = node_name
	sc.position = pos
	sc.rotation_degrees.y = facing_yaw_deg
	parent.add_child(sc)

	var mat_brass := _mat("brass_antique")
	var mat_glow := _mat_glow_gold() if light_color == COLOR_WARM_GOLD else _mat_glow_cyan()

	# Ornate brass backplate, curved swan-neck arm, bobeche cup & warm glass globe
	_add_box(sc, Vector3(0.18, 0.38, 0.05), Vector3(0.0, 0.0, 0.025), mat_brass, "Backplate")
	_add_cyl(sc, 0.025, 0.28, Vector3(0.0, -0.02, 0.16), mat_brass, "Arm", Vector3(PI * 0.5, 0.0, 0.0), 10)
	_add_cyl(sc, 0.09, 0.05, Vector3(0.0, 0.06, 0.28), mat_brass, "Cup", Vector3.ZERO, 12)
	_add_sphere(sc, 0.13, Vector3(0.0, 0.18, 0.28), mat_glow, "Globe")

	if add_light and lights_parent != null:
		var world_offset := Vector3(0.0, 0.18, 0.55).rotated(Vector3.UP, deg_to_rad(facing_yaw_deg))
		_add_omni_light(
			lights_parent,
			pos + world_offset,
			light_color,
			energy,
			omni_range,
			node_name + "_Light",
			lights,
			stats,
			1.20,
			false
		)
	return sc


static func _build_chandelier(
	parent: Node3D,
	lights_parent: Node3D,
	pos: Vector3,
	node_name: String,
	lights: Array,
	stats: Dictionary,
	light_color: Color = COLOR_WARM_GOLD,
	energy: float = 2.8,
	omni_range: float = 18.0,
	add_light: bool = true
) -> Node3D:
	var ch := Node3D.new()
	ch.name = node_name
	ch.position = pos
	parent.add_child(ch)

	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_glow := _mat_glow_gold() if light_color == COLOR_WARM_GOLD else _mat_glow_violet()

	# Vertical chain rod & twin concentric brass rings
	_add_cyl(ch, 0.035, 1.35, Vector3(0.0, 0.675, 0.0), mat_iron, "Stem", Vector3.ZERO, 10)
	_add_torus(ch, 0.72, 0.80, Vector3(0.0, 0.0, 0.0), mat_brass, "OuterRing")
	_add_torus(ch, 0.34, 0.40, Vector3(0.0, -0.22, 0.0), mat_brass, "InnerRing")
	_add_sphere(ch, 0.16, Vector3(0.0, -0.35, 0.0), mat_brass, "Finial")

	# 6 perimeter candle globes
	for i: int in range(6):
		var ang: float = float(i) * (TAU / 6.0)
		var gx: float = cos(ang) * 0.76
		var gz: float = sin(ang) * 0.76
		_add_cyl(ch, 0.04, 0.16, Vector3(gx, 0.10, gz), mat_brass, "Socket_%d" % i, Vector3.ZERO, 10)
		_add_sphere(ch, 0.095, Vector3(gx, 0.24, gz), mat_glow, "Bulb_%d" % i)

	if add_light and lights_parent != null:
		_add_omni_light(lights_parent, pos + Vector3(0.0, -0.25, 0.0), light_color, energy, omni_range, node_name + "_Light", lights, stats, 1.18, false)
	return ch


# ---------------------------------------------------------------------------
# 1. Main 1900 Hotel Corridor Shell (Y = 0.0..12.0m)
# ---------------------------------------------------------------------------

static func _build_main_corridor_shell(
	root: Node3D,
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> void:
	var shell := Node3D.new()
	shell.name = "MainHotelCorridorShell"
	root.add_child(shell)

	var mat_slate := _mat("slate_honed")
	var mat_walnut := _mat("walnut_varnish")
	var mat_oak := _mat("oak_aged")
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_plaster := _mat_plaster_warm()
	var mat_carpet := _mat_carpet_oxblood()

	# --- South Entry Vestibule Floor (Z = +5.5 .. +16.0, length 10.5m) ---
	_add_solid_box(shell, Vector3(CORRIDOR_HALF_W * 2.0 + 0.8, 0.40, 10.5), Vector3(0.0, -0.20, 10.75), mat_slate, "SouthVestibuleFloor", stats)
	# Wine-red bordered runner carpet + antique brass trim strips
	_add_box(shell, Vector3(3.4, 0.03, 9.8), Vector3(0.0, 0.015, 10.6), mat_carpet, "SouthCarpetRunner")
	for sx: float in [-1.76, 1.76]:
		_add_box(shell, Vector3(0.12, 0.035, 9.8), Vector3(sx, 0.018, 10.6), mat_brass, "SouthCarpetTrim_%d" % int(signf(sx)))
	# Fractured jagged lip at Z = +5.5 overlooking the temporal chasm
	_add_box(shell, Vector3(3.6, 0.09, 0.22), Vector3(0.0, -0.02, 5.45), _mat_glow_cyan(), "SouthChasmRiftEdge")

	# --- North Sanctuary Floor (Z = -18.0 .. -8.3, length 9.7m) ---
	_add_solid_box(shell, Vector3(CORRIDOR_HALF_W * 2.0 + 0.8, 0.40, 9.7), Vector3(0.0, -0.20, -13.15), mat_slate, "NorthSanctuaryFloor", stats)
	_add_box(shell, Vector3(3.4, 0.03, 4.2), Vector3(0.0, 0.015, -10.5), mat_carpet, "NorthCarpetApproach")
	for sx: float in [-1.76, 1.76]:
		_add_box(shell, Vector3(0.12, 0.035, 4.2), Vector3(sx, 0.018, -10.5), mat_brass, "NorthCarpetTrim_%d" % int(signf(sx)))
	_add_box(shell, Vector3(3.6, 0.09, 0.22), Vector3(0.0, -0.02, -8.25), _mat_glow_cyan(), "NorthChasmRiftEdge")

	# --- West Full-Height Wall (X = -5.2, Z = -18.0 .. +16.0, length 34.0m) ---
	_add_solid_box(shell, Vector3(0.45, CORRIDOR_HEIGHT, 34.0), Vector3(-CORRIDOR_HALF_W - 0.225, CORRIDOR_HEIGHT * 0.5, -1.0), mat_plaster, "WestMainWall", stats)
	# Lower walnut wainscoting + brass dado rail + baseboard
	_add_box(shell, Vector3(0.12, 1.65, 33.8), Vector3(-CORRIDOR_HALF_W + 0.06, 0.825, -1.0), mat_walnut, "WestWainscot")
	_add_box(shell, Vector3(0.18, 0.10, 33.8), Vector3(-CORRIDOR_HALF_W + 0.09, 1.68, -1.0), mat_brass, "WestDadoRail")
	_add_box(shell, Vector3(0.18, 0.18, 33.8), Vector3(-CORRIDOR_HALF_W + 0.09, 0.09, -1.0), mat_walnut, "WestBaseboard")
	_add_box(shell, Vector3(0.22, 0.24, 33.8), Vector3(-CORRIDOR_HALF_W + 0.11, 4.55, -1.0), mat_walnut, "WestMidCornice")

	# --- East Wall (X = +5.2) with two doorways to Right-Side Shortcut Return Gallery ---
	# Doorway South at Z = +9.5..+12.1 (width 2.6m, height 3.2m); Doorway North at Z = -12.1..-9.5 (width 2.6m, height 3.2m)
	# Segment 1: South corner Z = +12.1 .. +16.0 (len 3.9m)
	_add_solid_box(shell, Vector3(0.45, CORRIDOR_HEIGHT, 3.9), Vector3(CORRIDOR_HALF_W + 0.225, CORRIDOR_HEIGHT * 0.5, 14.05), mat_plaster, "EastWall_S", stats)
	# Segment 2: Middle wall Z = -9.5 .. +9.5 (len 19.0m)
	_add_solid_box(shell, Vector3(0.45, CORRIDOR_HEIGHT, 19.0), Vector3(CORRIDOR_HALF_W + 0.225, CORRIDOR_HEIGHT * 0.5, 0.0), mat_plaster, "EastWall_Mid", stats)
	# Segment 3: North corner Z = -18.0 .. -12.1 (len 5.9m)
	_add_solid_box(shell, Vector3(0.45, CORRIDOR_HEIGHT, 5.9), Vector3(CORRIDOR_HALF_W + 0.225, CORRIDOR_HEIGHT * 0.5, -15.05), mat_plaster, "EastWall_N", stats)
	# Upper wall headers over the two East shortcut doorways (Y = 3.2 .. 12.0, height 8.8m)
	_add_solid_box(shell, Vector3(0.45, 8.8, 2.6), Vector3(CORRIDOR_HALF_W + 0.225, 7.6, 10.8), mat_plaster, "EastWall_DoorHeader_S", stats)
	_add_solid_box(shell, Vector3(0.45, 8.8, 2.6), Vector3(CORRIDOR_HALF_W + 0.225, 7.6, -10.8), mat_plaster, "EastWall_DoorHeader_N", stats)
	# East wainscoting on solid segments
	_add_box(shell, Vector3(0.12, 1.65, 18.8), Vector3(CORRIDOR_HALF_W - 0.06, 0.825, 0.0), mat_walnut, "EastWainscot_Mid")
	_add_box(shell, Vector3(0.18, 0.10, 18.8), Vector3(CORRIDOR_HALF_W - 0.09, 1.68, 0.0), mat_brass, "EastDadoRail_Mid")
	_add_box(shell, Vector3(0.12, 1.65, 5.7), Vector3(CORRIDOR_HALF_W - 0.06, 0.825, -15.05), mat_walnut, "EastWainscot_N")
	_add_box(shell, Vector3(0.18, 0.10, 5.7), Vector3(CORRIDOR_HALF_W - 0.09, 1.68, -15.05), mat_brass, "EastDadoRail_N")
	_add_box(shell, Vector3(0.22, 0.24, 33.8), Vector3(CORRIDOR_HALF_W - 0.11, 4.55, -1.0), mat_walnut, "EastMidCornice")

	# Ornate brass archway trim around the two East shortcut openings
	for arch_z: float in [10.8, -10.8]:
		var tag := "S" if arch_z > 0.0 else "N"
		_add_box(shell, Vector3(0.56, 3.25, 0.22), Vector3(CORRIDOR_HALF_W + 0.15, 1.625, arch_z - 1.32), mat_walnut, "EastArchJambA_" + tag)
		_add_box(shell, Vector3(0.56, 3.25, 0.22), Vector3(CORRIDOR_HALF_W + 0.15, 1.625, arch_z + 1.32), mat_walnut, "EastArchJambB_" + tag)
		_add_box(shell, Vector3(0.62, 0.22, 2.94), Vector3(CORRIDOR_HALF_W + 0.15, 3.22, arch_z), mat_brass, "EastArchLintel_" + tag)

	# --- South Entry Back Wall (Z = +16.2) & North Hearth Back Wall (Z = -18.2) ---
	_add_solid_box(shell, Vector3(CORRIDOR_HALF_W * 2.0 + 0.9, CORRIDOR_HEIGHT, 0.45), Vector3(0.0, CORRIDOR_HEIGHT * 0.5, CORRIDOR_Z_SOUTH + 0.225), mat_plaster, "SouthEndWall", stats)
	_add_box(shell, Vector3(CORRIDOR_HALF_W * 2.0, 1.65, 0.12), Vector3(0.0, 0.825, CORRIDOR_Z_SOUTH - 0.06), mat_walnut, "SouthEndWainscot")
	_build_vintage_doorframe(shell, Vector3(0.0, 0.0, CORRIDOR_Z_SOUTH - 0.14), 180.0, "SouthGrandEntryDoor", mat_walnut, mat_brass, mat_oak)

	_add_solid_box(shell, Vector3(CORRIDOR_HALF_W * 2.0 + 0.9, CORRIDOR_HEIGHT, 0.45), Vector3(0.0, CORRIDOR_HEIGHT * 0.5, CORRIDOR_Z_NORTH - 0.225), mat_plaster, "NorthEndWall", stats)
	_add_box(shell, Vector3(CORRIDOR_HALF_W * 2.0, 1.65, 0.12), Vector3(0.0, 0.825, CORRIDOR_Z_NORTH + 0.06), mat_walnut, "NorthEndWainscot")

	# --- Periodic Walnut Pilasters, Upper Cast-Iron Ribs & Brass Wall Sconces ---
	var bay_zs: Array = [14.0, 9.2, 4.4, -0.4, -5.2, -10.0, -14.8]
	for idx: int in range(bay_zs.size()):
		var bz: float = float(bay_zs[idx])
		for sx: float in [-1.0, 1.0]:
			var px: float = sx * (CORRIDOR_HALF_W - 0.16)
			var tag := "W_%d" % idx if sx < 0.0 else "E_%d" % idx
			# Lower walnut pilaster + brass capital
			if not (sx > 0.0 and (absf(bz - 10.8) < 1.6 or absf(bz + 10.8) < 1.6)):
				_add_box(shell, Vector3(0.32, 4.5, 0.36), Vector3(px, 2.25, bz), mat_walnut, "Pilaster_" + tag)
				_add_box(shell, Vector3(0.40, 0.16, 0.44), Vector3(px, 4.48, bz), mat_brass, "PilasterCap_" + tag)
			# Upper cast-iron structural column reaching Y = 9.5m dome cornice
			_add_box(shell, Vector3(0.28, 5.0, 0.28), Vector3(px, 7.05, bz), mat_iron, "UpperIronPier_" + tag)

	# Warm-gold brass sconces lining both walls
	var sconce_zs: Array = [12.6, 7.2, 2.0, -3.0, -7.8, -13.2]
	for s_idx: int in range(sconce_zs.size()):
		var sz: float = float(sconce_zs[s_idx])
		var add_l_w: bool = (s_idx % 2 == 0)
		var add_l_e: bool = (s_idx % 2 == 1)
		_build_brass_wall_sconce(shell, lroot, Vector3(-CORRIDOR_HALF_W + 0.14, 2.35, sz), 90.0, "SconceW_%d" % s_idx, lights, stats, add_l_w, COLOR_WARM_GOLD, 2.3, 15.5)
		_build_brass_wall_sconce(shell, lroot, Vector3(CORRIDOR_HALF_W - 0.14, 2.35, sz), -90.0, "SconceE_%d" % s_idx, lights, stats, add_l_e, COLOR_WARM_GOLD, 2.3, 15.5)

	# Vintage 1900 hotel doorframes along West & East walls
	_build_vintage_doorframe(shell, Vector3(-CORRIDOR_HALF_W + 0.12, 0.0, 11.6), 90.0, "DoorW_301", mat_walnut, mat_brass, mat_oak)
	_build_vintage_doorframe(shell, Vector3(-CORRIDOR_HALF_W + 0.12, 0.0, 6.8), 90.0, "DoorW_302", mat_walnut, mat_brass, mat_oak)
	_build_vintage_doorframe(shell, Vector3(-CORRIDOR_HALF_W + 0.12, 0.0, -12.6), 90.0, "DoorW_304", mat_walnut, mat_brass, mat_oak)
	_build_vintage_doorframe(shell, Vector3(CORRIDOR_HALF_W - 0.12, 0.0, 6.8), -90.0, "DoorE_303", mat_walnut, mat_brass, mat_oak)
	_build_vintage_doorframe(shell, Vector3(CORRIDOR_HALF_W - 0.12, 0.0, -14.8), -90.0, "DoorE_305", mat_walnut, mat_brass, mat_oak)

	# 1900 Belle Epoque entry vestibule furniture (AcademyFurnitureCatalog)
	_spawn_prop(shell, "recipe", "bookshelf", Vector3(-4.35, 0.0, 14.3), PI * 0.5, stats)
	_spawn_prop(shell, "recipe", "bench", Vector3(4.15, 0.0, 13.8), -PI * 0.5, stats)
	_spawn_prop(shell, "recipe", "floor_lamp", Vector3(-3.9, 0.0, 8.6), 0.0, stats)
	_spawn_prop(shell, "recipe", "floor_lamp", Vector3(3.9, 0.0, 8.6), 0.0, stats)
	_spawn_prop(shell, "glb", "manor_table_long", Vector3(3.7, 0.0, 14.8), 0.0, stats, 0.85)
	_spawn_prop(shell, "glb", "brass_candle_triple", Vector3(3.7, 0.78, 14.8), 0.0, stats, 1.0)
	_spawn_prop(shell, "recipe", "potted_plant", Vector3(-3.6, 0.0, 15.0), 0.0, stats)
	_spawn_prop(shell, "recipe", "potted_plant", Vector3(3.6, 0.0, 15.0), 0.0, stats)

	# Entry chandelier hanging from the lower vestibule bay (Y = 5.4m)
	_build_chandelier(shell, lroot, Vector3(0.0, 5.4, 11.2), "SouthEntryChandelier", lights, stats, COLOR_WARM_GOLD, 2.8, 18.0, true)


# ---------------------------------------------------------------------------
# 2. Central Temporal Chasm & 3 Floating Stepping-Stone Jump Platforms (1.8m gaps)
# ---------------------------------------------------------------------------

static func _build_chasm_and_stepping_stones(
	root: Node3D,
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> void:
	var chasm := Node3D.new()
	chasm.name = "TemporalFractureChasm"
	root.add_child(chasm)

	var mat_slate := _mat("slate_honed")
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_oak := _mat("oak_aged")
	var mat_cyan := _mat_glow_cyan()
	var mat_carpet := _mat_carpet_oxblood()

	# Deep rift pit walls (Y = -4.0 .. 0.0) & safety catch floor at Y = -3.8m
	_add_solid_box(chasm, Vector3(CORRIDOR_HALF_W * 2.0 + 0.6, 0.40, 14.4), Vector3(0.0, -4.0, -1.4), mat_slate, "ChasmAbyssFloor", stats)
	_add_solid_box(chasm, Vector3(CORRIDOR_HALF_W * 2.0, 4.0, 0.40), Vector3(0.0, -2.0, 5.7), mat_slate, "ChasmSouthDropWall", stats)
	_add_solid_box(chasm, Vector3(CORRIDOR_HALF_W * 2.0, 4.0, 0.40), Vector3(0.0, -2.0, -8.5), mat_slate, "ChasmNorthDropWall", stats)

	# Glowing cyan temporal fissure ribs across the chasm floor
	for rz: float in [3.6, 0.6, -2.4, -5.6]:
		_add_box(chasm, Vector3(9.2, 0.08, 0.24), Vector3(0.0, -3.76, rz), mat_cyan, "RiftFloorSeam_%d" % int(roundf(rz)))

	# Safety recovery iron stairs along the West chasm wall (so falling in never soft-locks)
	var recovery_steps: int = 12
	for i: int in range(recovery_steps):
		var t: float = float(i) / float(recovery_steps - 1)
		var sy: float = lerpf(-3.55, -0.15, t)
		var sz: float = lerpf(-3.2, 5.0, t)
		_add_solid_box(chasm, Vector3(1.15, 0.16, 0.72), Vector3(-4.35, sy, sz), mat_iron, "RecoveryStep_%d" % i, stats)

	# 3 staggered floating stepping stones with exact 1.8m jump gaps:
	#   South lip Z = +5.5 (Y = 0.0)
	#   Gap 1 = 1.8m -> Stone 1 Z in [+1.5, +3.7] (center +2.6, X = -1.1, top Y = +0.25)
	#   Gap 2 = 1.8m -> Stone 2 Z in [-2.5, -0.3] (center -1.4, X = +1.1, top Y = +0.60)
	#   Gap 3 = 1.8m -> Stone 3 Z in [-6.5, -4.3] (center -5.4, X = -0.9, top Y = +0.35)
	#   Gap 4 = 1.8m -> North Landing Z = -8.3 (Y = 0.0)
	var stones: Array = [
		{"name": "FloatingStone_1", "pos": Vector3(-1.1, 0.25, 2.6), "size": Vector3(2.6, 0.42, 2.2)},
		{"name": "FloatingStone_2", "pos": Vector3(1.1, 0.60, -1.4), "size": Vector3(2.6, 0.42, 2.2)},
		{"name": "FloatingStone_3", "pos": Vector3(-0.9, 0.35, -5.4), "size": Vector3(2.6, 0.42, 2.2)},
	]

	for idx: int in range(stones.size()):
		var cfg: Dictionary = stones[idx]
		var top_pos: Vector3 = cfg["pos"] as Vector3
		var sz: Vector3 = cfg["size"] as Vector3
		var stone_node := Node3D.new()
		stone_node.name = str(cfg["name"])
		stone_node.position = top_pos
		chasm.add_child(stone_node)

		# Walkable honed-slate stone slab (top surface sits at local Y = 0.0)
		_add_solid_box(stone_node, sz, Vector3(0.0, -sz.y * 0.5, 0.0), mat_slate, "Slab", stats)
		# Torn oxblood carpet remnant + antique brass edge trim
		_add_box(stone_node, Vector3(sz.x - 0.55, 0.03, sz.z - 0.45), Vector3(0.0, 0.015, 0.0), mat_carpet, "CarpetFragment")
		_add_box(stone_node, Vector3(sz.x + 0.08, 0.09, sz.z + 0.08), Vector3(0.0, -0.05, 0.0), mat_brass, "BrassRim")
		# Glowing cyan temporal levitation keel underneath
		_add_box(stone_node, Vector3(sz.x * 0.72, 0.14, sz.z * 0.72), Vector3(0.0, -sz.y - 0.08, 0.0), mat_cyan, "RiftKeelGlow")
		# Suspended fractured under-rubble shards hovering below each stepping stone
		_add_box(stone_node, Vector3(0.55, 0.32, 0.48), Vector3(-0.62, -0.88, 0.42), mat_slate, "ShardA", Vector3(0.22, 0.40, -0.18))
		_add_box(stone_node, Vector3(0.42, 0.26, 0.52), Vector3(0.58, -1.12, -0.36), mat_oak, "ShardB", Vector3(-0.18, -0.55, 0.25))
		_add_box(stone_node, Vector3(0.36, 0.22, 0.36), Vector3(0.05, -1.45, 0.12), mat_slate, "ShardC", Vector3(0.35, 0.20, 0.30))

		# Cyan under-glow light so every jump landing reads crisply against the chasm
		_add_omni_light(
			lroot,
			top_pos + Vector3(0.0, -0.65, 0.0),
			COLOR_ANOMALY_CYAN,
			2.1,
			11.5,
			"StoneRiftGlow_%d" % (idx + 1),
			lights,
			stats,
			1.28,
			false
		)
		stats["stepping_stones"] = int(stats["stepping_stones"]) + 1


# ---------------------------------------------------------------------------
# 3. 22-Degree Rotated & +2.8m Elevated Anomalous Hotel Corridor
# ---------------------------------------------------------------------------

static func _build_elevated_anomalous_corridor(
	root: Node3D,
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> void:
	var anom := Node3D.new()
	anom.name = "AnomalousFoldCorridor_22deg"
	anom.position = Vector3(0.0, ANOMALY_ELEV_Y, -0.5)
	anom.rotation_degrees = Vector3(0.0, ANOMALY_YAW_DEG, 0.0)
	root.add_child(anom)

	var mat_walnut := _mat("walnut_varnish")
	var mat_oak := _mat("oak_aged")
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_plaster := _mat_plaster_warm()
	var mat_carpet := _mat_carpet_oxblood()
	var mat_cyan := _mat_glow_cyan()

	var len_z: float = 13.6
	var half_w: float = 1.85
	var wall_h: float = 3.5

	# Walkable elevated deck (Layer-1 collider in anom's rotated local frame)
	_add_solid_box(anom, Vector3(half_w * 2.0, 0.32, len_z), Vector3(0.0, -0.16, 0.0), mat_oak, "AnomalyFloor", stats)
	_add_box(anom, Vector3(2.2, 0.03, len_z - 0.6), Vector3(0.0, 0.015, 0.0), mat_carpet, "AnomalyCarpet")
	for sx: float in [-1.16, 1.16]:
		_add_box(anom, Vector3(0.09, 0.035, len_z - 0.6), Vector3(sx, 0.018, 0.0), mat_brass, "AnomalyCarpetTrim_%d" % int(signf(sx)))

	# Glowing cyan shear frame underneath the floating skewed corridor
	_add_box(anom, Vector3(half_w * 2.0 + 0.14, 0.10, len_z + 0.12), Vector3(0.0, -0.35, 0.0), mat_cyan, "AnomalyShearRim")

	# Cutaway walnut-wainscoted side parapets + open colonnade frames (lets both corridors read together)
	for sx: float in [-1.0, 1.0]:
		var px: float = sx * (half_w - 0.10)
		var tag := "W" if sx < 0.0 else "E"
		# Low walnut parapet (walkable safety curb with collider)
		_add_solid_box(anom, Vector3(0.20, 1.05, len_z), Vector3(px, 0.525, 0.0), mat_walnut, "AnomalyParapet_" + tag, stats)
		_add_box(anom, Vector3(0.26, 0.08, len_z), Vector3(px, 1.07, 0.0), mat_brass, "AnomalyRailCap_" + tag)
		# Overhead walnut frieze beam
		_add_box(anom, Vector3(0.24, 0.42, len_z), Vector3(px, wall_h - 0.21, 0.0), mat_walnut, "AnomalyTopBeam_" + tag)
		_add_box(anom, Vector3(0.28, 0.08, len_z), Vector3(px, wall_h - 0.44, 0.0), mat_brass, "AnomalyTopBrass_" + tag)
		# Structural walnut mullions framing open temporal cutaway bays
		for mz: float in [-5.8, -2.9, 0.0, 2.9, 5.8]:
			_add_box(anom, Vector3(0.22, wall_h, 0.22), Vector3(px, wall_h * 0.5, mz), mat_walnut, "Mullion_%s_%d" % [tag, int(roundf(mz))])
		# Partial cream-plaster hotel wall bay in the middle with a skewed vintage doorframe
		_add_box(anom, Vector3(0.16, 2.1, 2.7), Vector3(px, 2.08, -1.45), mat_plaster, "MidWallPanel_" + tag)

	# Skewed vintage doorframes embedded inside the 22-degree anomalous corridor
	_build_vintage_doorframe(anom, Vector3(-half_w + 0.16, 0.0, -1.45), 90.0, "AnomalyDoor_W", mat_walnut, mat_brass, mat_oak)
	_build_vintage_doorframe(anom, Vector3(half_w - 0.16, 0.0, -1.45), -90.0, "AnomalyDoor_E", mat_walnut, mat_brass, mat_oak)

	# Glowing cyan spatial-fold portal collars at both ends (where the 22-deg corridor slices reality)
	for ez: float in [-len_z * 0.5, len_z * 0.5]:
		var etag := "N" if ez < 0.0 else "S"
		_add_box(anom, Vector3(half_w * 2.0 + 0.36, 0.14, 0.14), Vector3(0.0, wall_h + 0.06, ez), mat_cyan, "FoldPortalTop_" + etag)
		_add_box(anom, Vector3(0.14, wall_h + 0.24, 0.14), Vector3(-half_w - 0.12, wall_h * 0.5, ez), mat_cyan, "FoldPortalL_" + etag)
		_add_box(anom, Vector3(0.14, wall_h + 0.24, 0.14), Vector3(half_w + 0.12, wall_h * 0.5, ez), mat_cyan, "FoldPortalR_" + etag)

	# Skewed open ceiling beams (so the inverted Y = 9.5m dome remains visible right overhead!)
	for cz: float in [-5.8, -2.9, 0.0, 2.9, 5.8]:
		_add_box(anom, Vector3(half_w * 2.0, 0.20, 0.20), Vector3(0.0, wall_h - 0.10, cz), mat_iron, "AnomalyCrossBeam_%d" % int(roundf(cz)))

	# 1900 props inside the skewed corridor
	_spawn_prop(anom, "recipe", "pedestal_desk", Vector3(-1.12, 0.0, 1.45), PI * 0.5, stats)
	_spawn_prop(anom, "recipe", "banker_lamp", Vector3(-1.05, 0.78, 1.45), PI * 0.5, stats)
	_spawn_prop(anom, "recipe", "pocket_watch", Vector3(-0.98, 0.78, 1.15), 0.3, stats)
	_spawn_prop(anom, "glb", "manor_chair", Vector3(-0.45, 0.0, 1.45), -PI * 0.45, stats, 0.95)
	_spawn_prop(anom, "recipe", "bookshelf", Vector3(1.22, 0.0, 1.55), -PI * 0.5, stats)
	_spawn_prop(anom, "recipe", "bench", Vector3(1.15, 0.0, -4.35), -PI * 0.5, stats)

	# Dual-polarity sconces along the anomalous corridor (Warm Gold inside + Cyan rift accent)
	var rot_rad: float = deg_to_rad(ANOMALY_YAW_DEG)
	for local_p: Vector3 in [Vector3(0.0, 2.6, 3.5), Vector3(0.0, 2.6, -3.5)]:
		var world_p: Vector3 = anom.position + local_p.rotated(Vector3.UP, rot_rad)
		_add_omni_light(lroot, world_p, COLOR_WARM_GOLD, 2.5, 14.5, "AnomalyWarmLight_%d" % int(roundf(local_p.z)), lights, stats, 1.22, false)
	var mid_world: Vector3 = anom.position + Vector3(0.0, -0.55, 0.0)
	_add_omni_light(lroot, mid_world, COLOR_ANOMALY_CYAN, 2.6, 15.0, "AnomalyShearCyanLight", lights, stats, 1.22, false)


# ---------------------------------------------------------------------------
# 4. Three Ø2.2m Cyan-Glow Riveted Boiler Pipes as Diagonal Aerial Bridges
# ---------------------------------------------------------------------------

static func _build_boiler_pipe_bridges(
	root: Node3D,
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> void:
	var pipes_root := Node3D.new()
	pipes_root.name = "RivetedBoilerPipeBridges"
	root.add_child(pipes_root)

	# Pipe 1 (SW Ascent Bridge): connects Lower South Vestibule (Y=0.0) up to 22-deg Elevated Corridor (Y=2.8m)
	# Centerline sits 1.1m below the walkable catwalk crown (radius = 1.1m -> diameter = 2.2m)
	_build_single_boiler_pipe(
		pipes_root,
		lroot,
		Vector3(-5.2, -1.05, 11.4),
		Vector3(-2.1, 1.72, 4.6),
		"BoilerPipe_A_SouthAscent",
		true,
		lights,
		stats
	)
	# Boarding landing deck connecting South Vestibule floor (Y = 0.0) smoothly onto Pipe A's top catwalk
	_add_solid_box(pipes_root, Vector3(1.65, 0.24, 1.85), Vector3(-4.15, 0.06, 10.6), _mat("oak_aged"), "PipeA_BoardingDeck", stats, Vector3(0.0, deg_to_rad(-24.0), 0.0))

	# Pipe 2 (NE Descent Bridge): connects North end of 22-deg Elevated Corridor (Y=2.8m) down to North Hearth Sanctuary (Y=0.0)
	_build_single_boiler_pipe(
		pipes_root,
		lroot,
		Vector3(2.2, 1.72, -5.6),
		Vector3(4.9, -1.05, -11.4),
		"BoilerPipe_B_NorthDescent",
		true,
		lights,
		stats
	)
	# Exit landing deck connecting Pipe B's bottom crown onto North Sanctuary floor (Y = 0.0)
	_add_solid_box(pipes_root, Vector3(1.65, 0.24, 1.85), Vector3(4.1, 0.06, -10.8), _mat("oak_aged"), "PipeB_ExitDeck", stats, Vector3(0.0, deg_to_rad(-25.0), 0.0))

	# Pipe 3 (High Diagonal Cross-Vault Conduit): smashes across the upper mid-space (Y = 4.6m..6.6m)
	_build_single_boiler_pipe(
		pipes_root,
		lroot,
		Vector3(5.6, 4.55, 6.2),
		Vector3(-5.6, 6.55, -6.2),
		"BoilerPipe_C_HighCrossVault",
		true,
		lights,
		stats
	)


static func _build_single_boiler_pipe(
	parent: Node3D,
	lroot: Node3D,
	p_start: Vector3,
	p_end: Vector3,
	node_name: String,
	add_top_catwalk: bool,
	lights: Array,
	stats: Dictionary
) -> Node3D:
	var pipe := Node3D.new()
	pipe.name = node_name
	var delta: Vector3 = p_end - p_start
	var seg_len: float = delta.length()
	var mid: Vector3 = (p_start + p_end) * 0.5
	var fwd: Vector3 = delta.normalized()

	# Build orthonormal basis where local -Z points along fwd and local +Y stays upright
	var right: Vector3 = fwd.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()
	var up_vec: Vector3 = right.cross(fwd).normalized()
	pipe.transform = Transform3D(Basis(right, up_vec, -fwd), mid)
	parent.add_child(pipe)

	var mat_iron := _mat_boiler_iron()
	var mat_flange := _mat_boiler_flange()
	var mat_brass := _mat("brass_antique")
	var mat_oak := _mat("oak_aged")
	var mat_slate := _mat("slate_honed")
	var mat_cyan := _mat_glow_cyan()
	var mat_valve := _mat_valve_red()

	# Main Ø2.2m riveted cast-iron cylinder (CylinderMesh axis is local Y -> rotate X by 90 deg)
	_add_cyl(pipe, PIPE_RADIUS, seg_len, Vector3.ZERO, mat_iron, "Barrel_220cm", Vector3(PI * 0.5, 0.0, 0.0), 24)

	# Heavy bolted flange rings + circumferential rivets + cyan cold-glow pressure seams every 2.4m
	var ring_count: int = maxi(3, int(floorf(seg_len / 2.4)))
	for i: int in range(ring_count):
		var t: float = (float(i) + 0.5) / float(ring_count)
		var lz: float = lerpf(-seg_len * 0.45, seg_len * 0.45, t)
		_add_torus(pipe, PIPE_RADIUS - 0.04, PIPE_RADIUS + 0.14, Vector3(0.0, 0.0, lz), mat_flange, "Flange_%d" % i, Vector3(PI * 0.5, 0.0, 0.0))
		# Cyan cold-glow pressure ring nestled alongside every flange
		_add_torus(pipe, PIPE_RADIUS - 0.02, PIPE_RADIUS + 0.055, Vector3(0.0, 0.0, lz + 0.16), mat_cyan, "CyanSeam_%d" % i, Vector3(PI * 0.5, 0.0, 0.0))
		# 8 brass rivet bolts around each flange
		for r_i: int in range(8):
			var ang: float = float(r_i) * (TAU / 8.0)
			var rx: float = cos(ang) * (PIPE_RADIUS + 0.10)
			var ry: float = sin(ang) * (PIPE_RADIUS + 0.10)
			_add_cyl(pipe, 0.045, 0.18, Vector3(rx, ry, lz), mat_brass, "Rivet_%d_%d" % [i, r_i], Vector3(PI * 0.5, 0.0, 0.0), 8)

	# Jagged masonry breach collars at both wall-entry ends
	for ez: float in [-seg_len * 0.48, seg_len * 0.48]:
		var etag := "Start" if ez < 0.0 else "End"
		_add_torus(pipe, PIPE_RADIUS + 0.02, PIPE_RADIUS + 0.34, Vector3(0.0, 0.0, ez), mat_slate, "BreachCollar_" + etag, Vector3(PI * 0.5, 0.0, 0.0))

	# Red cast-iron boiler valve wheel mounted on the side of the pipe
	var valve_pos := Vector3(PIPE_RADIUS + 0.18, 0.15, 0.0)
	_add_cyl(pipe, 0.06, 0.30, valve_pos - Vector3(0.12, 0.0, 0.0), mat_brass, "ValveStem", Vector3(0.0, 0.0, PI * 0.5), 10)
	_add_torus(pipe, 0.24, 0.32, valve_pos, mat_valve, "ValveWheel", Vector3(0.0, 0.0, PI * 0.5))

	# Walkable top catwalk bridge + continuous Layer-1 ramp collider along the crown of the Ø2.2m pipe
	if add_top_catwalk:
		var deck_y: float = PIPE_RADIUS + 0.06
		_add_solid_box(pipe, Vector3(1.18, 0.12, seg_len), Vector3(0.0, deck_y, 0.0), mat_oak, "TopCatwalkDeck", stats)
		# Brass anti-slip side runners & safety handrails
		for sx: float in [-0.58, 0.58]:
			var stag := "L" if sx < 0.0 else "R"
			_add_box(pipe, Vector3(0.07, 0.08, seg_len), Vector3(sx, deck_y + 0.08, 0.0), mat_brass, "CatwalkCurb_" + stag)
			_add_box(pipe, Vector3(0.05, 0.05, seg_len), Vector3(sx, deck_y + 0.96, 0.0), mat_brass, "Handrail_" + stag)
		# Stanchion posts every 1.8m
		var post_count: int = maxi(3, int(floorf(seg_len / 1.8)))
		for p_i: int in range(post_count):
			var pz: float = lerpf(-seg_len * 0.44, seg_len * 0.44, float(p_i) / float(post_count - 1))
			for sx: float in [-0.58, 0.58]:
				_add_cyl(pipe, 0.028, 0.94, Vector3(sx, deck_y + 0.48, pz), mat_iron, "Post_%d_%d" % [p_i, int(signf(sx))], Vector3.ZERO, 8)
	else:
		# Still add solid pipe body collider
		_add_box_collider(pipe, Vector3(PIPE_DIAMETER, PIPE_DIAMETER, seg_len), Vector3.ZERO, "PipeBodyCol", stats)

	# Cyan-blue anomaly lights along the pipe (ensures unmistakable cold industrial contrast)
	_add_omni_light(lroot, mid + Vector3(0.0, -0.35, 0.0), COLOR_ANOMALY_CYAN, 2.7, 15.5, node_name + "_CyanMid", lights, stats, 1.22, false)
	_add_omni_light(lroot, p_start.lerp(p_end, 0.22) + Vector3(0.0, 1.35, 0.0), COLOR_ANOMALY_CYAN, 1.8, 12.0, node_name + "_CyanStart", lights, stats, 1.25, false)

	stats["pipes"] = int(stats["pipes"]) + 1
	return pipe


# ---------------------------------------------------------------------------
# 5. Upside-Down Mirror Corridor Dome at Y = 9.5m
# ---------------------------------------------------------------------------

static func _build_inverted_mirror_dome(
	root: Node3D,
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> void:
	var vault := Node3D.new()
	vault.name = "InvertedMirrorDomeVault"
	root.add_child(vault)

	var mat_vault := _mat_vault_indigo()
	var mat_iron := _mat("iron_wrought")
	var mat_walnut := _mat("walnut_varnish")
	var mat_oak := _mat("oak_aged")
	var mat_brass := _mat("brass_antique")
	var mat_plaster_inv := _mat_plaster_inverted()
	var mat_carpet_inv := _mat_carpet_inverted()
	var mat_violet_glow := _mat_glow_violet()

	# Upper vault roof cap at Y = 12.0m (closes the 12m cathedral envelope)
	_add_solid_box(vault, Vector3(CORRIDOR_HALF_W * 2.0 + 1.0, 0.45, 34.4), Vector3(0.0, CORRIDOR_HEIGHT + 0.225, -1.0), mat_vault, "DomeVaultCap", stats)

	# Vaulted cast-iron arch ribs spanning Y = 9.5m..12.0m with violet-indigo luminous coves
	for rz: float in [13.5, 8.5, 3.5, -1.5, -6.5, -11.5, -16.0]:
		_add_box(vault, Vector3(CORRIDOR_HALF_W * 2.0, 0.24, 0.28), Vector3(0.0, 11.75, rz), mat_iron, "VaultRibTop_%d" % int(roundf(rz)))
		for sx: float in [-1.0, 1.0]:
			_add_box(vault, Vector3(0.24, 2.5, 0.28), Vector3(sx * (CORRIDOR_HALF_W - 0.2), 10.65, rz), mat_iron, "VaultRibSide_%d_%d" % [int(roundf(rz)), int(sx)])
			_add_box(vault, Vector3(0.14, 0.14, 4.6), Vector3(sx * (CORRIDOR_HALF_W - 0.42), 9.62, rz), mat_violet_glow, "VioletCoveStrip_%d_%d" % [int(roundf(rz)), int(sx)])

	# --- TRUE UPSIDE-DOWN 1900 HOTEL CORRIDOR MIRROR AT Y = 9.5m ---
	# Rotated 180 deg around Z so local +Y points straight DOWN into the main hall!
	var inv := Node3D.new()
	inv.name = "InvertedHotelCorridor_Y95"
	inv.position = Vector3(0.0, INVERTED_DECK_Y, -1.0)
	inv.rotation_degrees = Vector3(0.0, 0.0, 180.0)
	vault.add_child(inv)

	# Inverted floor slab (ceiling deck at world Y = 9.5m) with central recessed mirror gallery
	_add_box(inv, Vector3(CORRIDOR_HALF_W * 2.0, 0.28, 33.4), Vector3(0.0, -0.14, 0.0), mat_vault, "InvertedDeckSlab")
	# Upside-down oxblood/plum hotel carpet runner & brass trim strips
	_add_box(inv, Vector3(3.6, 0.04, 30.0), Vector3(0.0, 0.02, 0.0), mat_carpet_inv, "InvertedCarpetRunner")
	for sx: float in [-1.86, 1.86]:
		_add_box(inv, Vector3(0.12, 0.05, 30.0), Vector3(sx, 0.025, 0.0), mat_brass, "InvertedCarpetTrim_%d" % int(signf(sx)))

	# Upside-down walnut wainscoting & hanging hotel pilasters along both upper walls
	for sx: float in [-1.0, 1.0]:
		var wx: float = sx * (CORRIDOR_HALF_W - 0.14)
		var tag := "L" if sx < 0.0 else "R"
		_add_box(inv, Vector3(0.16, 1.55, 31.0), Vector3(wx, 0.775, 0.0), mat_walnut, "InvWainscot_" + tag)
		_add_box(inv, Vector3(0.22, 0.10, 31.0), Vector3(wx, 1.58, 0.0), mat_brass, "InvDadoRail_" + tag)
		_add_box(inv, Vector3(0.12, 0.95, 31.0), Vector3(wx, 2.08, 0.0), mat_plaster_inv, "InvUpperWall_" + tag)

	# Upside-down wrought-iron gallery balustrades flanking the inverted runner
	for sx: float in [-2.35, 2.35]:
		var tag := "L" if sx < 0.0 else "R"
		_add_box(inv, Vector3(0.08, 0.08, 28.0), Vector3(sx, 1.04, 0.0), mat_brass, "InvBalustradeTopRail_" + tag)
		_add_box(inv, Vector3(0.10, 0.08, 28.0), Vector3(sx, 0.06, 0.0), mat_iron, "InvBalustradeCurb_" + tag)
		for bz_i: int in range(15):
			var bz: float = lerpf(-13.5, 13.5, float(bz_i) / 14.0)
			_add_cyl(inv, 0.025, 0.98, Vector3(sx, 0.54, bz), mat_iron, "InvBaluster_%s_%d" % [tag, bz_i], Vector3.ZERO, 8)

	# Upside-down vintage doorframes suspended from Y = 9.5m
	for dz: float in [-9.5, -1.5, 6.5]:
		_build_vintage_doorframe(inv, Vector3(-CORRIDOR_HALF_W + 0.20, 0.0, dz), 90.0, "InvDoorL_%d" % int(roundf(dz)), mat_walnut, mat_brass, mat_oak)
		_build_vintage_doorframe(inv, Vector3(CORRIDOR_HALF_W - 0.20, 0.0, dz), -90.0, "InvDoorR_%d" % int(roundf(dz)), mat_walnut, mat_brass, mat_oak)

	# Upside-down 1900 banquet tables, chairs, benches & brass candelabras (AcademyFurnitureCatalog)
	for tz: float in [-8.0, 0.0, 8.0]:
		_spawn_prop(inv, "glb", "manor_table_long", Vector3(0.0, 0.0, tz), 0.0, stats, 1.05)
		_spawn_prop(inv, "glb", "brass_candle_triple", Vector3(0.0, 0.82, tz), 0.0, stats, 1.15)
		_spawn_prop(inv, "glb", "manor_chair", Vector3(-1.15, 0.0, tz - 0.55), PI * 0.5, stats, 1.0)
		_spawn_prop(inv, "glb", "manor_chair", Vector3(1.15, 0.0, tz + 0.55), -PI * 0.5, stats, 1.0)
	_spawn_prop(inv, "recipe", "bookshelf", Vector3(-3.8, 0.0, 3.2), PI * 0.5, stats)
	_spawn_prop(inv, "recipe", "bookshelf", Vector3(3.8, 0.0, -4.5), -PI * 0.5, stats)
	_spawn_prop(inv, "recipe", "bench", Vector3(-3.6, 0.0, -6.0), PI * 0.5, stats)

	# Upside-down warm-gold chandeliers hanging down from the inverted corridor into the void
	for cz: float in [-10.5, -2.5, 5.5]:
		# In world coordinates, Y = 9.5 - 2.3 = 7.2m
		_build_chandelier(inv, null, Vector3(0.0, 2.3, cz), "InvChandelier_%d" % int(roundf(cz)), lights, stats, COLOR_WARM_GOLD, 2.2, 16.0, false)
		_add_omni_light(lroot, Vector3(0.0, INVERTED_DECK_Y - 1.9, cz - 1.0), COLOR_WARM_GOLD, 2.2, 15.5, "InvChandelierWarm_%d" % int(roundf(cz)), lights, stats, 1.24, false)

	# Deep violet-indigo (#58429e) rim lights bathing the inverted mirror architecture
	for vz: float in [10.0, 2.0, -6.0, -13.0]:
		_add_omni_light(lroot, Vector3(-3.2, INVERTED_DECK_Y - 1.0, vz), COLOR_INVERTED_VIOLET, 3.2, 18.0, "InvVioletRimL_%d" % int(roundf(vz)), lights, stats, 1.15, false)
		_add_omni_light(lroot, Vector3(3.2, INVERTED_DECK_Y - 1.0, vz), COLOR_INVERTED_VIOLET, 3.2, 18.0, "InvVioletRimR_%d" % int(roundf(vz)), lights, stats, 1.15, false)


# ---------------------------------------------------------------------------
# 6. Stabilized 3200K Warm-Gold Brass Anchor Hearth Altar (North End)
# ---------------------------------------------------------------------------

static func _build_anchor_hearth_altar(
	root: Node3D,
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> Node3D:
	var altar := Node3D.new()
	altar.name = "BrassAnchorHearthAltar"
	altar.position = Vector3(0.0, 0.0, -15.6)
	root.add_child(altar)

	var mat_slate := _mat("slate_honed")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_carpet := _mat_carpet_oxblood()
	var mat_hearth := _mat_glow_hearth()
	var mat_gold := _mat_glow_gold()

	# Two-tier raised sanctuary dais (Y = 0.0 -> 0.12 -> 0.24m) with Layer-1 colliders
	_add_solid_box(altar, Vector3(7.6, 0.12, 5.2), Vector3(0.0, 0.06, 0.6), mat_slate, "HearthDaisStep1", stats)
	_add_solid_box(altar, Vector3(6.6, 0.12, 4.2), Vector3(0.0, 0.18, 0.2), mat_slate, "HearthDaisStep2", stats)
	_add_box(altar, Vector3(5.4, 0.03, 3.4), Vector3(0.0, 0.255, 0.2), mat_carpet, "HearthSanctuaryRug")
	_add_box(altar, Vector3(5.6, 0.035, 3.6), Vector3(0.0, 0.250, 0.2), mat_brass, "HearthRugBrassTrim")

	# Monumental 1900 Fireplace Chimney Breast & Walnut-Brass Mantelpiece (at local Z = -1.6m)
	_add_solid_box(altar, Vector3(3.8, 4.8, 1.15), Vector3(0.0, 2.64, -1.75), mat_slate, "ChimneyBreast", stats)
	_add_box(altar, Vector3(4.15, 0.26, 1.38), Vector3(0.0, 2.52, -1.68), mat_walnut, "MantelShelf")
	_add_box(altar, Vector3(4.25, 0.09, 1.44), Vector3(0.0, 2.68, -1.66), mat_brass, "MantelBrassEdge")

	# Fluted antique-brass columns framing the hearth opening
	for sx: float in [-1.32, 1.32]:
		var tag := "L" if sx < 0.0 else "R"
		_add_cyl(altar, 0.16, 2.25, Vector3(sx, 1.36, -1.16), mat_brass, "HearthColumn_" + tag, Vector3.ZERO, 16)
		_add_box(altar, Vector3(0.42, 0.20, 0.42), Vector3(sx, 0.34, -1.16), mat_slate, "HearthColBase_" + tag)
		_add_box(altar, Vector3(0.42, 0.16, 0.42), Vector3(sx, 2.46, -1.16), mat_brass, "HearthColCap_" + tag)

	# Arched brass firebox hood, wrought-iron grate & 3200K warm glowing ember core
	_add_torus(altar, 0.86, 1.02, Vector3(0.0, 1.42, -1.16), mat_brass, "HearthArchRing", Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(altar, Vector3(1.65, 0.16, 0.72), Vector3(0.0, 0.32, -1.26), mat_iron, "FireboxGrateBase")
	for gx: float in [-0.60, -0.30, 0.0, 0.30, 0.60]:
		_add_cyl(altar, 0.025, 0.55, Vector3(gx, 0.58, -1.02), mat_iron, "GrateBar_%d" % int(roundf(gx * 10.0)), Vector3.ZERO, 8)
	# Layered warm 3200K ember bed & glowing anchor flame core
	_add_box(altar, Vector3(1.42, 0.24, 0.58), Vector3(0.0, 0.48, -1.28), mat_hearth, "EmberBedCore")
	_add_sphere(altar, 0.34, Vector3(0.0, 0.86, -1.28), mat_gold, "AnchorFlameCore")
	_add_sphere(altar, 0.22, Vector3(-0.34, 0.72, -1.25), mat_hearth, "FlameLobeL")
	_add_sphere(altar, 0.22, Vector3(0.34, 0.72, -1.25), mat_hearth, "FlameLobeR")

	# Interlocking Brass Temporal-Anchor Astrolabe Halo mounted above the mantelpiece
	var halo_pos := Vector3(0.0, 4.05, -1.05)
	_add_torus(altar, 1.08, 1.20, halo_pos, mat_brass, "AnchorAstrolabeOuter", Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(altar, 0.72, 0.80, halo_pos, mat_brass, "AnchorAstrolabeMid", Vector3(PI * 0.5, 0.38, 0.28))
	_add_torus(altar, 0.36, 0.42, halo_pos, mat_gold, "AnchorAstrolabeCoreRing", Vector3(PI * 0.5, -0.35, 0.42))
	_add_sphere(altar, 0.18, halo_pos, mat_gold, "AnchorChronoOrb")

	# Altar furniture & ritual props (AcademyFurnitureCatalog)
	_spawn_prop(altar, "glb", "brass_candle_triple", Vector3(-1.45, 2.74, -1.48), 0.0, stats, 1.15)
	_spawn_prop(altar, "glb", "brass_candle_triple", Vector3(1.45, 2.74, -1.48), 0.0, stats, 1.15)
	_spawn_prop(altar, "recipe", "pedestal_desk", Vector3(-2.65, 0.24, 0.55), PI * 0.35, stats)
	_spawn_prop(altar, "recipe", "rules_booklet", Vector3(-2.55, 1.02, 0.55), 0.25, stats)
	_spawn_prop(altar, "recipe", "pocket_watch", Vector3(-2.45, 1.02, 0.82), -0.4, stats)
	_spawn_prop(altar, "recipe", "banker_lamp", Vector3(-2.72, 1.02, 0.28), PI * 0.35, stats)
	_spawn_prop(altar, "recipe", "high_back_chair", Vector3(-1.85, 0.24, 0.85), -PI * 0.65, stats)
	_spawn_prop(altar, "recipe", "floor_lamp", Vector3(2.85, 0.24, -0.65), 0.0, stats)

	# 3200K warm-gold sanctuary hearth hero lights (high warmth & crisp readability)
	_add_omni_light(lroot, altar.position + Vector3(0.0, 1.15, -0.55), COLOR_HEARTH_3200K, 3.8, 22.0, "HearthAltarCore3200K", lights, stats, 1.15, false)
	_add_omni_light(lroot, altar.position + Vector3(0.0, 4.10, -0.25), COLOR_WARM_GOLD, 2.8, 17.5, "HearthAstrolabeGlow", lights, stats, 1.20, false)

	return altar


# ---------------------------------------------------------------------------
# 7. Right-Side Return Gallery & Unlockable One-Way Wrought-Iron Shortcut Gate
# ---------------------------------------------------------------------------

static func _build_right_shortcut_gallery(
	root: Node3D,
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> Dictionary:
	var gal := Node3D.new()
	gal.name = "EastShortcutReturnGallery"
	root.add_child(gal)

	var mat_slate := _mat("slate_honed")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")
	var mat_plaster := _mat_plaster_warm()
	var mat_carpet := _mat_carpet_oxblood()

	# Gallery spans X = +5.2 .. +8.4 (center X = +6.8, width 3.2m), Z = -12.6 .. +12.6 (length 25.2m), height 3.8m
	_add_solid_box(gal, Vector3(3.6, 0.40, 25.6), Vector3(6.8, -0.20, 0.0), mat_slate, "ShortcutGalleryFloor", stats)
	_add_solid_box(gal, Vector3(3.6, 0.32, 25.6), Vector3(6.8, 3.96, 0.0), mat_slate, "ShortcutGalleryCeiling", stats)
	_add_solid_box(gal, Vector3(0.45, 4.2, 25.6), Vector3(8.625, 2.1, 0.0), mat_plaster, "ShortcutGalleryOuterWall", stats)
	_add_solid_box(gal, Vector3(3.6, 4.2, 0.45), Vector3(6.8, 2.1, 12.825), mat_plaster, "ShortcutGallerySouthCap", stats)
	_add_solid_box(gal, Vector3(3.6, 4.2, 0.45), Vector3(6.8, 2.1, -12.825), mat_plaster, "ShortcutGalleryNorthCap", stats)

	# Wainscoting & narrow oxblood runner carpet
	_add_box(gal, Vector3(0.12, 1.55, 25.0), Vector3(8.34, 0.775, 0.0), mat_walnut, "ShortcutOuterWainscot")
	_add_box(gal, Vector3(0.16, 0.09, 25.0), Vector3(8.32, 1.58, 0.0), mat_brass, "ShortcutOuterDado")
	_add_box(gal, Vector3(1.55, 0.03, 23.6), Vector3(6.8, 0.015, 0.0), mat_carpet, "ShortcutRunnerCarpet")

	# Unlockable one-way wrought-iron shortcut gate (unlocked from North Hearth side -> loops back to South Vestibule)
	var shortcut_entry: Dictionary = ShortcutKit.build_one_way_iron_gate(
		gal,
		Vector3(6.8, 0.0, -7.2),
		0.0,
		"temporal_fold_hearth_return"
	)
	stats["colliders"] = int(stats["colliders"]) + 3

	# Warm brass sconces lighting the return gallery
	for gz: float in [8.5, 1.5, -5.0, -10.2]:
		_build_brass_wall_sconce(gal, lroot, Vector3(8.26, 2.25, gz), -90.0, "ShortcutSconce_%d" % int(roundf(gz)), lights, stats, true, COLOR_WARM_GOLD, 2.1, 13.0)

	return shortcut_entry


# ---------------------------------------------------------------------------
# 8. Tri-Polarity Ambient Fill & Rim Balance (Target Luminance 0.20-0.36)
# ---------------------------------------------------------------------------

static func _build_tri_polarity_lighting_rig(
	lroot: Node3D,
	lights: Array,
	stats: Dictionary
) -> void:
	# Balanced mid-air fill lights ensuring high-saturation readability across all 3 poles
	# Warm Gold lower-corridor spine
	_add_omni_light(lroot, Vector3(0.0, 3.2, 10.5), COLOR_WARM_GOLD, 2.4, 18.0, "TriPole_WarmSouth", lights, stats, 1.15, false)
	_add_omni_light(lroot, Vector3(0.0, 3.2, -11.5), COLOR_WARM_GOLD, 2.6, 18.0, "TriPole_WarmNorth", lights, stats, 1.15, false)

	# Anomalous Cyan chasm & pipe-network core
	_add_omni_light(lroot, Vector3(0.0, 0.8, 0.0), COLOR_ANOMALY_CYAN, 2.8, 18.0, "TriPole_CyanChasmCore", lights, stats, 1.18, false)
	_add_omni_light(lroot, Vector3(-2.4, 4.4, 2.2), COLOR_ANOMALY_CYAN, 2.2, 16.0, "TriPole_CyanPipeWashW", lights, stats, 1.20, false)
	_add_omni_light(lroot, Vector3(2.4, 4.4, -3.2), COLOR_ANOMALY_CYAN, 2.2, 16.0, "TriPole_CyanPipeWashE", lights, stats, 1.20, false)

	# Deep Violet-Indigo inverted mirror vault key
	_add_omni_light(lroot, Vector3(0.0, 8.2, 0.0), COLOR_INVERTED_VIOLET, 3.4, 22.0, "TriPole_VioletDomeCenter", lights, stats, 1.12, false)
	_add_omni_light(lroot, Vector3(0.0, 8.2, -9.5), COLOR_INVERTED_VIOLET, 3.0, 20.0, "TriPole_VioletDomeNorth", lights, stats, 1.14, false)
	_add_omni_light(lroot, Vector3(0.0, 8.2, 9.5), COLOR_INVERTED_VIOLET, 3.0, 20.0, "TriPole_VioletDomeSouth", lights, stats, 1.14, false)
