extends RefCounted
class_name CitadelV2InteriorCliff
## Citadel V2 — Zone 2 (`zone_cliff_interior`): Non-Euclidean High-Density Cliffside Dark Manor.
##
## Unconstrained by exterior building footprints ("bigger on the inside"), this module
## constructs a Stormveil-grade 1900 Belle Epoque & Gothic interior diorama featuring:
##   - 4 staggered floor elevations: Y = 0.0m (F1), 2.2m (F1.5 Mezzanine), 4.5m (F2), 7.5m (F3 Attic)
##   - 16 truly interlocking rooms bound by single-pass shared walls & perforated doorways/windows
##   - F2 Room 302 Warm Brick Hearth Suite (hearth alcove, desk, bed, dual sconces, burgundy rug)
##   - F2 Room 304 Cyan-Flame Observatory (6.5-head Hale via Roster.gd, exposed copper gas pipe &
##     red wheel valve, cyan sconce vs warm oak floor, true see-through glazed window over the hall)
##   - Stormveil-style Charcoal Dark Switchback Stairwell Tower (34 deg L-shaped two-flight stair,
##     top 3200K warm SpotLight3D pouring through upper doorway, vaulted hidden under-stair chamber)
##   - Indoor Secondary Micro-Paths:
##       1) Walkable crisscrossing dark-walnut High Rafters at Y = 6.8m over the 8.5m double-height
##          Wine Cellar / Grafted Hall, featuring a 1.7m jumpable gap & one-way drop to the F1.5
##          Mezzanine Balcony to unlock a one-way wrought-iron shortcut gate.
##       2) Real 3.4m x 3.2m L-Gap floor drop well at Y = 7.5m Attic (beveled brass curb + offset
##          wing wall) overlooking the warm-lit F2 archive landing 3.0m below.
##
## Strictly reuses AcademyFurnitureCatalog, CitadelDetailKit, CitadelV2ShortcutKit, and Roster.gd.
## Zero fake window patches; solid Layer-1 StaticBody3D colliders on all walkable & blocking surfaces.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const DetailKit := preload("res://levels/opening_15m_citadel/CitadelDetailKit.gd")
const ShortcutKit := preload("res://levels/opening_15m_citadel_v2/CitadelV2ShortcutKit.gd")
const Roster := preload("res://gameplay/crossing/Roster.gd")

const ZONE_ID := "zone_cliff_interior"

const Y_F1: float = 0.0
const Y_F15: float = 2.2
const Y_F2: float = 4.5
const Y_RAFTER: float = 6.8
const Y_F3: float = 7.5
const Y_HALL_CEIL: float = 8.5
const Y_ATTIC_CEIL: float = 10.5

const SLAB_THICKNESS: float = 0.20
const RAFTER_GAP_LEN: float = 1.70
const LGAP_WELL_W: float = 3.40
const LGAP_WELL_D: float = 3.20

static var _mat_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Public Entry Point
# ---------------------------------------------------------------------------

static func build_cliff_interior(parent: Node3D, lights_root: Node3D) -> Dictionary:
	var zone_root := Node3D.new()
	zone_root.name = "ZoneCliffInterior"
	if parent != null:
		parent.add_child(zone_root)

	var arch_root := Node3D.new()
	arch_root.name = "Architecture"
	zone_root.add_child(arch_root)

	var stairs_root := Node3D.new()
	stairs_root.name = "StairsAndVertical"
	zone_root.add_child(stairs_root)

	var micro_root := Node3D.new()
	micro_root.name = "MicroPaths"
	zone_root.add_child(micro_root)

	var dress_root := Node3D.new()
	dress_root.name = "InteriorDressing"
	zone_root.add_child(dress_root)

	var shortcuts_root := Node3D.new()
	shortcuts_root.name = "Shortcuts"
	zone_root.add_child(shortcuts_root)

	var cutaway_ceilings := Node3D.new()
	cutaway_ceilings.name = "CutawayCeilings"
	zone_root.add_child(cutaway_ceilings)

	var local_lights: Node3D = lights_root
	if local_lights == null:
		local_lights = Node3D.new()
		local_lights.name = "CliffInteriorLights"
		zone_root.add_child(local_lights)

	var rooms: Array[Dictionary] = _define_16_rooms()
	var shortcuts: Array[Dictionary] = []
	var counts: Dictionary = {"furniture": 0, "lights": 0}

	# 1. Floor slabs, intermediate ceilings & cutaway roof ceilings (with true open L-Gap well)
	_build_floors_and_ceilings(arch_root, cutaway_ceilings)

	# 2. Single-pass perimeter & shared interlocking walls with true perforated openings
	_build_perimeter_walls(arch_root)
	_build_shared_walls(arch_root)

	# 3. Stormveil dark switchback stairwell tower (34 deg) + under-stair hidden vaulted chamber
	_build_dark_switchback_stairwell(stairs_root, local_lights, counts)
	_build_connecting_stairs(stairs_root)

	# 4. Indoor secondary micro-paths:
	#    a) Y = 6.8m crisscrossing dark-walnut High Rafters (1.7m jump gap) + one-way drop to F1.5
	#    b) Y = 7.5m Attic 3.4m x 3.2m L-Gap drop well overlooking F2 warm archive landing
	var micro_paths: Dictionary = _build_indoor_micro_paths(micro_root, local_lights, counts)

	# 5. One-way wrought-iron shortcut gate on F1.5 East Mezzanine Balcony (Z = 0.0, X = 9.0, Y = 2.2)
	var balcony_gate: Dictionary = ShortcutKit.build_one_way_iron_gate(
		shortcuts_root,
		Vector3(9.0, Y_F15, 0.0),
		180.0,
		"cliff_f15_balcony_one_way_gate"
	)
	shortcuts.append(balcony_gate)

	# 6. High-density 1900 room dressing across all 16 rooms + 6.5-head Hale in Room 304
	var hale_node: Node3D = _dress_all_16_rooms(dress_root, local_lights, counts)

	return {
		"zone_id": ZONE_ID,
		"root": zone_root,
		"cutaway_ceilings": cutaway_ceilings,
		"rooms": rooms,
		"room_count": rooms.size(),
		"levels": [Y_F1, Y_F15, Y_F2, Y_F3],
		"shortcuts": shortcuts,
		"micro_paths": micro_paths,
		"hale_node": hale_node,
		"furniture_count": counts["furniture"],
		"lights_count": counts["lights"],
		"spawn_points": {
			"cliff_entry": Vector3(-9.0, Y_F1, 4.4),
			"room_302_hearth": Vector3(-9.0, Y_F2, 3.0),
			"room_304_observatory": Vector3(-3.0, Y_F2, -9.0),
			"dark_stairwell_base": Vector3(-10.6, Y_F1, -0.6),
			"under_stair_hidden": Vector3(-9.0, Y_F1, -9.0),
			"grafted_hall_center": Vector3(0.0, Y_F1, 0.0),
			"f15_balcony_shortcut": Vector3(9.0, Y_F15, 3.0),
			"rafters_entry": Vector3(4.5, Y_RAFTER, -5.2),
			"attic_lgap_overlook": Vector3(4.2, Y_F3, -9.6),
		},
	}


# ---------------------------------------------------------------------------
# 16-Room Spatial Registry (4 Staggered Floors, Zero Volume Overlap)
# ---------------------------------------------------------------------------

static func _define_16_rooms() -> Array[Dictionary]:
	return [
		# --- F1 (Y = 0.0m) ---
		_room_def("r01_cliff_vestibule", "悬崖入口玄关", Y_F1, Y_F2, Vector2(-12.0, 0.0), Vector2(-6.0, 6.0), "warm"),
		_room_def("r02_dark_stairwell", "暗黑折跑楼梯塔", Y_F1, Y_F3, Vector2(-12.0, -6.0), Vector2(-6.0, 0.0), "dark_stairwell"),
		_room_def("r03_under_stair_vault", "楼梯下方隐藏暗室", Y_F1, Y_F15, Vector2(-12.0, -12.0), Vector2(-6.0, -6.0), "dark_stairwell"),
		_room_def("r04_grafted_cellar_hall", "双层酒窖与接肢大厅", Y_F1, Y_HALL_CEIL, Vector2(-6.0, -6.0), Vector2(6.0, 6.0), "industrial"),
		_room_def("r05_boiler_undercroft", "地下锅炉暗室", Y_F1, Y_F15, Vector2(6.0, 0.0), Vector2(12.0, 6.0), "industrial"),
		_room_def("r06_cellar_wine_vault", "东侧陈年酒窖", Y_F1, Y_F15, Vector2(6.0, -6.0), Vector2(12.0, 0.0), "industrial"),
		# --- F1.5 Staggered Mezzanine (Y = 2.2m) ---
		_room_def("r07_mezz_west_gallery", "F1.5 西侧夹层廊", Y_F15, Y_F2, Vector2(-12.0, -12.0), Vector2(-6.0, -6.0), "neutral"),
		_room_def("r08_mezz_east_balcony", "F1.5 东侧捷径阳台", Y_F15, Y_F2, Vector2(6.0, 0.0), Vector2(12.0, 6.0), "warm"),
		_room_def("r09_mezz_butler_pantry", "F1.5 东侧配膳夹层", Y_F15, Y_F2, Vector2(6.0, -6.0), Vector2(12.0, 0.0), "warm"),
		# --- F2 (Y = 4.5m) ---
		_room_def("r10_room_302_hearth", "Room 302 暖砖壁炉套房", Y_F2, Y_F3, Vector2(-12.0, 0.0), Vector2(-6.0, 6.0), "warm"),
		_room_def("r11_f2_linen_corridor", "F2 布草转角廊", Y_F2, Y_F3, Vector2(-12.0, -12.0), Vector2(-6.0, -6.0), "neutral"),
		_room_def("r12_room_304_cyan_obs", "Room 304 青焰观测室", Y_F2, Y_F3, Vector2(-6.0, -12.0), Vector2(0.0, -6.0), "cyan"),
		_room_def("r13_f2_archive_landing", "F2 档案室与跌落落点厅", Y_F2, Y_F3, Vector2(0.0, -12.0), Vector2(6.0, -6.0), "warm"),
		_room_def("r14_f2_east_study_stair", "F2 东侧书房与阁楼梯间", Y_F2, Y_F3, Vector2(6.0, -12.0), Vector2(12.0, -6.0), "warm"),
		# --- F3 Attic (Y = 7.5m) ---
		_room_def("r15_f3_attic_lgap_well", "F3 阁楼 L-Gap 跌落井厅", Y_F3, Y_ATTIC_CEIL, Vector2(0.0, -12.0), Vector2(6.0, -6.0), "warm"),
		_room_def("r16_f3_rafter_belfry", "F3 横梁阁楼与悬空钟廊", Y_F3, Y_ATTIC_CEIL, Vector2(6.0, -12.0), Vector2(12.0, -6.0), "neutral"),
	]


static func _room_def(
	id: String,
	title: String,
	floor_y: float,
	ceil_y: float,
	min_xz: Vector2,
	max_xz: Vector2,
	polarity: String
) -> Dictionary:
	return {
		"id": id,
		"name": title,
		"floor_y": floor_y,
		"ceil_y": ceil_y,
		"bounds_min": Vector3(min_xz.x, floor_y, min_xz.y),
		"bounds_max": Vector3(max_xz.x, ceil_y, max_xz.y),
		"center": Vector3((min_xz.x + max_xz.x) * 0.5, floor_y, (min_xz.y + max_xz.y) * 0.5),
		"polarity": polarity,
	}


# ---------------------------------------------------------------------------
# Material & Primitive Helpers (100% AcademyFurnitureCatalog derived)
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return FurnitureCatalog.material(preset)


static func _mat_tinted(
	key: String,
	base_preset: String,
	col: Color,
	rough: float = -1.0,
	metallic: float = -1.0
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = _mat(base_preset).duplicate() as StandardMaterial3D
	m.albedo_color = col
	if rough >= 0.0:
		m.roughness = rough
	if metallic >= 0.0:
		m.metallic = metallic
	_mat_cache[key] = m
	return m


static func _mat_emissive(key: String, col: Color, energy: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = _mat("beeswax_candle").duplicate() as StandardMaterial3D
	m.albedo_color = col
	m.roughness = 0.24
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


static func _mat_charcoal_stone() -> StandardMaterial3D:
	return _mat_tinted("cliff_charcoal_stone", "slate_honed", Color("15181e"), 0.88, 0.04)


static func _mat_cellar_flagstone() -> StandardMaterial3D:
	return _mat_tinted("cliff_cellar_flagstone", "slate_honed", Color("2b2f36"), 0.80, 0.04)


static func _mat_warm_brick() -> StandardMaterial3D:
	return _mat_tinted("cliff_warm_brick", "leather_oxblood", Color("6e3b2e"), 0.86, 0.02)


static func _mat_dark_rafter() -> StandardMaterial3D:
	return _mat_tinted("cliff_dark_rafter", "walnut_varnish", Color("3b2418"), 0.56, 0.03)


static func _mat_copper_pipe() -> StandardMaterial3D:
	return _mat_tinted("cliff_copper_pipe", "brass_antique", Color("c96a42"), 0.28, 0.88)


static func _mat_red_valve() -> StandardMaterial3D:
	return _mat_tinted("cliff_red_valve", "leather_oxblood", Color("b82924"), 0.36, 0.32)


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
	radial_segments: int = 14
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
	mesh.rings = 20
	mesh.ring_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_collider(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	node_name: String = "Col",
	rot: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	sb.rotation = rot
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func _add_solid_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	node_name: String = "SolidBox",
	rot: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	_add_box(parent, size, pos, mat, node_name, rot)
	return _add_collider(parent, size, pos, "%s_Col" % node_name, rot)


static func _add_floor_slab(
	parent: Node3D,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	top_y: float,
	mat: Material,
	node_name: String
) -> void:
	var sx: float = x1 - x0
	var sz: float = z1 - z0
	var center := Vector3((x0 + x1) * 0.5, top_y - SLAB_THICKNESS * 0.5, (z0 + z1) * 0.5)
	_add_solid_box(parent, Vector3(sx, SLAB_THICKNESS, sz), center, mat, node_name)


static func _add_omni(
	lights_root: Node3D,
	pos: Vector3,
	col: Color,
	energy: float,
	range_m: float,
	node_name: String,
	counts: Dictionary
) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = col
	light.light_energy = energy
	light.omni_range = range_m
	light.omni_attenuation = 1.55
	lights_root.add_child(light)
	counts["lights"] = int(counts["lights"]) + 1
	return light


static func _spawn_furn(
	parent: Node3D,
	kind: String,
	cid: String,
	pos: Vector3,
	yaw: float,
	col_sz: Vector3,
	counts: Dictionary
) -> void:
	var inst: Node3D = null
	if kind == "glb":
		inst = FurnitureCatalog.spawn_glb(parent, cid, pos, yaw)
	else:
		inst = FurnitureCatalog.spawn_recipe(parent, cid, pos, yaw)
	if inst != null:
		if col_sz.x > 0.05 and col_sz.y > 0.05 and col_sz.z > 0.05:
			_add_collider(
				parent,
				col_sz,
				pos + Vector3(0.0, col_sz.y * 0.5, 0.0),
				"%s_Col" % cid,
				Vector3(0.0, yaw, 0.0)
			)
		counts["furniture"] = int(counts["furniture"]) + 1


# ---------------------------------------------------------------------------
# 1. Floors, Ceilings & Cutaway Roofs (4 Staggered Elevations)
# ---------------------------------------------------------------------------

static func _build_floors_and_ceilings(arch_root: Node3D, cutaway_ceilings: Node3D) -> void:
	var mat_flagstone: StandardMaterial3D = _mat_cellar_flagstone()
	var mat_charcoal: StandardMaterial3D = _mat_charcoal_stone()
	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_walnut: StandardMaterial3D = _mat("walnut_varnish")
	var mat_slate: StandardMaterial3D = _mat("slate_honed")

	# --- F1 Floor Slabs (Y = 0.0m) ---
	_add_floor_slab(arch_root, -12.0, -6.0, 0.0, 6.0, Y_F1, mat_flagstone, "Floor_R01_Vestibule")
	_add_floor_slab(arch_root, -12.0, -6.0, -6.0, 0.0, Y_F1, mat_charcoal, "Floor_R02_Stairwell")
	_add_floor_slab(arch_root, -12.0, -6.0, -12.0, -6.0, Y_F1, mat_charcoal, "Floor_R03_UnderStair")
	_add_floor_slab(arch_root, -6.0, 6.0, -6.0, 6.0, Y_F1, mat_flagstone, "Floor_R04_GraftedHall")
	_add_floor_slab(arch_root, 6.0, 12.0, 0.0, 6.0, Y_F1, mat_flagstone, "Floor_R05_Boiler")
	_add_floor_slab(arch_root, 6.0, 12.0, -6.0, 0.0, Y_F1, mat_flagstone, "Floor_R06_WineVault")

	# Solid cliffside bedrock plinth underneath north F2 rooms (X: -6..12, Z: -12..-6, Y: 0..4.3)
	_add_solid_box(
		arch_root,
		Vector3(18.0, 4.3, 6.0),
		Vector3(3.0, 2.15, -9.0),
		mat_slate,
		"CliffBedrockFoundation"
	)

	# --- F1.5 Staggered Mezzanine Slabs (Y = 2.2m) ---
	_add_floor_slab(arch_root, -12.0, -6.0, -12.0, -6.0, Y_F15, mat_oak, "Floor_R07_WestMezz")
	_add_floor_slab(arch_root, 6.0, 12.0, 0.0, 6.0, Y_F15, mat_oak, "Floor_R08_EastBalcony")
	# R09 Butler Pantry floor leaves a 1.6m x 2.6m stair notch on SW edge for stair down to R06/R04
	_add_floor_slab(arch_root, 7.6, 12.0, -6.0, 0.0, Y_F15, mat_oak, "Floor_R09_PantryMain")
	_add_floor_slab(arch_root, 6.0, 7.6, -6.0, -3.2, Y_F15, mat_oak, "Floor_R09_PantryNorth")

	# --- F2 Floor Slabs (Y = 4.5m) ---
	_add_floor_slab(arch_root, -12.0, -6.0, 0.0, 6.0, Y_F2, mat_oak, "Floor_R10_Room302")
	_add_floor_slab(arch_root, -12.0, -6.0, -12.0, -6.0, Y_F2, mat_oak, "Floor_R11_LinenCorr")
	_add_floor_slab(arch_root, -6.0, 0.0, -12.0, -6.0, Y_F2, mat_oak, "Floor_R12_Room304")
	_add_floor_slab(arch_root, 0.0, 6.0, -12.0, -6.0, Y_F2, mat_oak, "Floor_R13_ArchiveLanding")
	# R14 East Study leaves a 1.6m x 3.0m stairwell opening along east wall (X: 10.2..11.8) for attic stair
	_add_floor_slab(arch_root, 6.0, 12.0, -12.0, -6.0, Y_F2, mat_oak, "Floor_R14_EastStudy")

	# --- F3 Attic Floor Slabs (Y = 7.5m) ---
	# R15 Attic L-Gap Well floor is built in _build_attic_lgap_drop_well with a REAL 3.4m x 3.2m opening!
	# R16 Rafter Belfry leaves stair entry opening along east wall (X: 10.2..11.8, Z: -11.5..-8.2)
	_add_floor_slab(arch_root, 6.0, 10.2, -12.0, -6.0, Y_F3, mat_walnut, "Floor_R16_BelfryWest")
	_add_floor_slab(arch_root, 10.2, 12.0, -8.2, -6.0, Y_F3, mat_walnut, "Floor_R16_BelfrySouth")

	# --- Coffered & Vaulted Intermediate Ceilings ---
	DetailKit.build_coffered_ceiling(arch_root, Vector3(-9.0, 0.0, 3.0), Vector2(6.0, 6.0), Y_F2 - SLAB_THICKNESS)
	DetailKit.build_b1_vault_ceiling(arch_root, Vector3(-9.0, Y_F15 - SLAB_THICKNESS, -9.0), Vector2(6.0, 6.0))
	DetailKit.build_b1_vault_ceiling(arch_root, Vector3(9.0, Y_F15 - SLAB_THICKNESS, 3.0), Vector2(6.0, 6.0))
	DetailKit.build_b1_vault_ceiling(arch_root, Vector3(9.0, Y_F15 - SLAB_THICKNESS, -3.0), Vector2(6.0, 6.0))

	# --- Cutaway Top Ceilings (for clean orthographic/axonometric inspection) ---
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(-9.0, 0.0, 3.0), Vector2(6.0, 6.0), Y_F3)
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(-9.0, 0.0, -3.0), Vector2(6.0, 6.0), Y_F3)
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(-9.0, 0.0, -9.0), Vector2(6.0, 6.0), Y_F3)
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(-3.0, 0.0, -9.0), Vector2(6.0, 6.0), Y_F3)
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(9.0, 0.0, 3.0), Vector2(6.0, 6.0), Y_F2)
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(9.0, 0.0, -3.0), Vector2(6.0, 6.0), Y_F2)
	DetailKit.build_orsay_skylight_ceiling(cutaway_ceilings, Vector3(0.0, Y_HALL_CEIL, 0.0), Vector2(12.0, 12.0), true)
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(3.0, 0.0, -9.0), Vector2(6.0, 6.0), Y_ATTIC_CEIL)
	DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(9.0, 0.0, -9.0), Vector2(6.0, 6.0), Y_ATTIC_CEIL)


# ---------------------------------------------------------------------------
# 2. Single-Pass Perimeter & Interlocking Shared Walls (Zero Double Walls)
# ---------------------------------------------------------------------------

static func _build_perimeter_walls(arch_root: Node3D) -> void:
	# West outer wall (X = -12.0)
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, 6.0), Vector3(-12.0, 0.0, 0.0), Y_F1, Y_F2, "solid", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, 6.0), Vector3(-12.0, 0.0, 0.0), Y_F2, Y_F3, "solid", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, 0.0), Vector3(-12.0, 0.0, -6.0), Y_F1, Y_F3, "solid", "dark_stairwell")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -6.0), Vector3(-12.0, 0.0, -12.0), Y_F1, Y_F15, "solid", "dark_stairwell")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -6.0), Vector3(-12.0, 0.0, -12.0), Y_F15, Y_F2, "solid", "neutral")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -6.0), Vector3(-12.0, 0.0, -12.0), Y_F2, Y_F3, "window", "neutral")

	# North outer wall (Z = -12.0)
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -12.0), Vector3(-6.0, 0.0, -12.0), Y_F1, Y_F15, "solid", "dark_stairwell")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -12.0), Vector3(-6.0, 0.0, -12.0), Y_F15, Y_F2, "solid", "neutral")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -12.0), Vector3(-6.0, 0.0, -12.0), Y_F2, Y_F3, "solid", "neutral")
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -12.0), Vector3(0.0, 0.0, -12.0), Y_F2, Y_F3, "solid", "cyan")
	DetailKit.build_detailed_wall(arch_root, Vector3(0.0, 0.0, -12.0), Vector3(6.0, 0.0, -12.0), Y_F2, Y_F3, "solid", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(0.0, 0.0, -12.0), Vector3(6.0, 0.0, -12.0), Y_F3, Y_ATTIC_CEIL, "window", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -12.0), Vector3(12.0, 0.0, -12.0), Y_F2, Y_F3, "solid", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -12.0), Vector3(12.0, 0.0, -12.0), Y_F3, Y_ATTIC_CEIL, "solid", "neutral")

	# East outer wall (X = +12.0)
	DetailKit.build_detailed_wall(arch_root, Vector3(12.0, 0.0, -12.0), Vector3(12.0, 0.0, -6.0), Y_F2, Y_F3, "solid", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(12.0, 0.0, -12.0), Vector3(12.0, 0.0, -6.0), Y_F3, Y_ATTIC_CEIL, "solid", "neutral")
	DetailKit.build_detailed_wall(arch_root, Vector3(12.0, 0.0, -6.0), Vector3(12.0, 0.0, 0.0), Y_F1, Y_F15, "solid", "industrial")
	DetailKit.build_detailed_wall(arch_root, Vector3(12.0, 0.0, -6.0), Vector3(12.0, 0.0, 0.0), Y_F15, Y_F2, "solid", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(12.0, 0.0, 0.0), Vector3(12.0, 0.0, 6.0), Y_F1, Y_F15, "solid", "industrial")
	DetailKit.build_detailed_wall(arch_root, Vector3(12.0, 0.0, 0.0), Vector3(12.0, 0.0, 6.0), Y_F15, Y_F2, "window", "warm")

	# South outer wall (Z = +6.0)
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, 6.0), Vector3(-6.0, 0.0, 6.0), Y_F1, Y_F2, "archway", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, 6.0), Vector3(-6.0, 0.0, 6.0), Y_F2, Y_F3, "window", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, 6.0), Vector3(0.0, 0.0, 6.0), Y_F1, Y_HALL_CEIL, "solid", "industrial")
	DetailKit.build_detailed_wall(arch_root, Vector3(0.0, 0.0, 6.0), Vector3(6.0, 0.0, 6.0), Y_F1, Y_HALL_CEIL, "solid", "industrial")
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, 6.0), Vector3(12.0, 0.0, 6.0), Y_F1, Y_F15, "solid", "industrial")
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, 6.0), Vector3(12.0, 0.0, 6.0), Y_F15, Y_F2, "solid", "warm")


static func _build_shared_walls(arch_root: Node3D) -> void:
	# --- Shared Walls along X = -6.0 ---
	# R01 <-> R04 (F1 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, 0.0), Vector3(-6.0, 0.0, 6.0), Y_F1, Y_F2, "archway", "warm")
	# R10 Room 302 <-> R04 Grafted Hall (F2 true glazed window overlooking double-height hall!)
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, 0.0), Vector3(-6.0, 0.0, 6.0), Y_F2, Y_F3, "window", "warm")
	# Upper spandrel above R10/R02 (Y = 7.5..8.5) closing R04 west clerestory
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -6.0), Vector3(-6.0, 0.0, 6.0), Y_F3, Y_HALL_CEIL, "solid", "industrial")
	# R02 Dark Stairwell <-> R04 Grafted Hall (charcoal solid wall with mid-height iron viewing window)
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -6.0), Vector3(-6.0, 0.0, 0.0), Y_F1, Y_F2, "solid", "dark_stairwell")
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -6.0), Vector3(-6.0, 0.0, 0.0), Y_F2, Y_F3, "window", "dark_stairwell")
	# R03 / R07 <-> Cliff foundation (solid masonry)
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -12.0), Vector3(-6.0, 0.0, -6.0), Y_F1, Y_F2, "solid", "dark_stairwell")
	# R11 F2 Linen Corridor <-> R12 Room 304 Cyan Observatory (F2 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -12.0), Vector3(-6.0, 0.0, -6.0), Y_F2, Y_F3, "archway", "cyan")

	# --- Shared Walls along X = 0.0 ---
	# R12 Room 304 <-> R13 F2 Archive Landing (F2 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(0.0, 0.0, -12.0), Vector3(0.0, 0.0, -6.0), Y_F2, Y_F3, "archway", "warm")
	# R15 Attic west wall (solid enclosure for Attic L-Gap room)
	DetailKit.build_detailed_wall(arch_root, Vector3(0.0, 0.0, -12.0), Vector3(0.0, 0.0, -6.0), Y_F3, Y_ATTIC_CEIL, "solid", "warm")

	# --- Shared Walls along X = +6.0 ---
	# R04 Grafted Hall <-> R05 Boiler Undercroft (F1 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, 0.0), Vector3(6.0, 0.0, 6.0), Y_F1, Y_F15, "archway", "industrial")
	# R04 Grafted Hall <-> R08 F1.5 East Mezzanine Balcony (OPEN wrought-iron balcony rail!)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, 0.0), Vector3(6.0, 0.0, 6.0), Y_F15, Y_F2, "balcony_rail", "warm")
	# Upper east wall of R04 above R08/R09 (Y = 4.5..8.5)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -6.0), Vector3(6.0, 0.0, 6.0), Y_F2, Y_HALL_CEIL, "solid", "industrial")
	# R04 Grafted Hall <-> R06 Wine Vault (F1 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -6.0), Vector3(6.0, 0.0, 0.0), Y_F1, Y_F15, "archway", "industrial")
	# R04 Grafted Hall <-> R09 F1.5 Butler Pantry (balcony rail overlooking hall!)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -6.0), Vector3(6.0, 0.0, 0.0), Y_F15, Y_F2, "balcony_rail", "warm")
	# R13 F2 Archive <-> R14 F2 East Study (F2 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -12.0), Vector3(6.0, 0.0, -6.0), Y_F2, Y_F3, "archway", "warm")
	# R15 Attic L-Gap <-> R16 F3 Rafter Belfry (F3 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -12.0), Vector3(6.0, 0.0, -6.0), Y_F3, Y_ATTIC_CEIL, "archway", "warm")

	# --- Shared Walls along Z = 0.0 ---
	# R01 Cliff Vestibule <-> R02 Dark Stairwell (F1 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, 0.0), Vector3(-6.0, 0.0, 0.0), Y_F1, Y_F2, "archway", "dark_stairwell")
	# R10 Room 302 <-> R02 Dark Stairwell F2 Landing (F2 archway — 3200K SpotLight spills here!)
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, 0.0), Vector3(-6.0, 0.0, 0.0), Y_F2, Y_F3, "archway", "warm")
	# R05 Boiler <-> R06 Wine Vault (F1 archway)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, 0.0), Vector3(12.0, 0.0, 0.0), Y_F1, Y_F15, "archway", "industrial")
	# R08 F1.5 East Balcony <-> R09 F1.5 Pantry (archway framing the One-Way Wrought-Iron Shortcut Gate!)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, 0.0), Vector3(12.0, 0.0, 0.0), Y_F15, Y_F2, "archway", "warm")

	# --- Shared Walls along Z = -6.0 ---
	# R02 Dark Stairwell <-> R03 Under-Stair Hidden Chamber:
	# Custom low stone arch carved beneath the stairwell mid-landing (X: -8.2..-6.6, Y: 0.0..1.95)
	_build_under_stair_arch_wall(arch_root)
	# R02 Dark Stairwell Mid-Landing <-> R07 F1.5 West Gallery (archway at Y = 2.2..4.5)
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -6.0), Vector3(-6.0, 0.0, -6.0), Y_F15, Y_F2, "archway", "dark_stairwell")
	# R02 Dark Stairwell F2 Bridge <-> R11 F2 Linen Corridor (archway at Y = 4.5..7.5)
	DetailKit.build_detailed_wall(arch_root, Vector3(-12.0, 0.0, -6.0), Vector3(-6.0, 0.0, -6.0), Y_F2, Y_F3, "archway", "neutral")

	# R12 Room 304 Cyan Observatory <-> R04 Double-Height Grafted Hall:
	# TRUE SEE-THROUGH GLAZED GRILLE WINDOW overlooking the entire lower hall!
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -6.0), Vector3(0.0, 0.0, -6.0), Y_F2, Y_F3, "window", "cyan")
	# Upper spandrel above R12 (Y = 7.5..8.5)
	DetailKit.build_detailed_wall(arch_root, Vector3(-6.0, 0.0, -6.0), Vector3(0.0, 0.0, -6.0), Y_F3, Y_HALL_CEIL, "solid", "industrial")

	# R13 F2 Archive Landing <-> R04 Grafted Hall: true glazed observation window
	DetailKit.build_detailed_wall(arch_root, Vector3(0.0, 0.0, -6.0), Vector3(6.0, 0.0, -6.0), Y_F2, Y_F3, "window", "warm")

	# R15 F3 Attic L-Gap <-> R04 High Rafters (Y = 7.5..10.5):
	# Perforated loft archway on the east arm (X: 3.4..6.0) leading onto the Y = 6.8m High Rafters!
	DetailKit.build_detailed_wall(arch_root, Vector3(0.0, 0.0, -6.0), Vector3(3.2, 0.0, -6.0), Y_F3, Y_ATTIC_CEIL, "window", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(3.2, 0.0, -6.0), Vector3(6.0, 0.0, -6.0), Y_F3, Y_ATTIC_CEIL, "archway", "warm")

	# R14 F2 East Study <-> R09 F1.5 Pantry (connecting stair shaft wall at Z = -6.0, X: 6..12)
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -6.0), Vector3(12.0, 0.0, -6.0), Y_F2, Y_F3, "archway", "warm")
	DetailKit.build_detailed_wall(arch_root, Vector3(6.0, 0.0, -6.0), Vector3(12.0, 0.0, -6.0), Y_F3, Y_ATTIC_CEIL, "solid", "neutral")


static func _build_under_stair_arch_wall(parent: Node3D) -> void:
	# Shared wall at Z = -6.0, X: [-12.0, -6.0], Y: [0.0, 2.2]
	# Solid charcoal stone on X: [-12.0, -8.2], true low arched secret doorway on X: [-8.2, -6.6],
	# solid pier on X: [-6.6, -6.0].
	var mat_charcoal: StandardMaterial3D = _mat_charcoal_stone()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")

	var wall_t: float = 0.34
	# Left solid wall segment (under Flight 1)
	_add_solid_box(parent, Vector3(3.8, 2.2, wall_t), Vector3(-10.1, 1.1, -6.0), mat_charcoal, "UnderStairWallW")
	# Right solid pier
	_add_solid_box(parent, Vector3(0.6, 2.2, wall_t), Vector3(-6.3, 1.1, -6.0), mat_charcoal, "UnderStairWallE")
	# Low arched header above opening (Y: 1.92..2.20)
	_add_solid_box(parent, Vector3(1.6, 0.28, wall_t), Vector3(-7.4, 2.06, -6.0), mat_charcoal, "UnderStairArchHeader")
	# Stone jambs & beveled arch lintel framing the secret opening
	for jx: float in [-8.2, -6.6]:
		_add_box(parent, Vector3(0.16, 1.92, wall_t + 0.12), Vector3(jx, 0.96, -6.0), mat_iron, "UnderStairJamb")
	_add_box(parent, Vector3(1.86, 0.14, wall_t + 0.14), Vector3(-7.4, 1.92, -6.0), mat_iron, "UnderStairArchLintel")
	_add_box(parent, Vector3(0.22, 0.22, wall_t + 0.18), Vector3(-7.4, 1.94, -6.0), mat_brass, "UnderStairKeystone")


# ---------------------------------------------------------------------------
# 3. Stormveil Dark Switchback Stairwell Tower (34 deg) + Connecting Stairs
# ---------------------------------------------------------------------------

static func _build_dark_switchback_stairwell(
	parent: Node3D,
	lights_root: Node3D,
	counts: Dictionary
) -> void:
	var tower := Node3D.new()
	tower.name = "StormveilDarkSwitchbackStairwell"
	parent.add_child(tower)

	var mat_charcoal: StandardMaterial3D = _mat_charcoal_stone()
	var mat_walnut: StandardMaterial3D = _mat("walnut_varnish")
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")

	# Flight 1 (Lower flight): rises North from Z = -1.20 (Y = 0.0) to Z = -4.54 (Y = 2.25m)
	# Slope = atan(2.25 / 3.34) = 33.96 deg (~34 deg), 11 steps, width = 2.0m (X: -11.6..-9.6)
	var steps_per_flight: int = 11
	var flight_run: float = 3.34
	var flight_rise: float = 2.25
	var step_run: float = flight_run / float(steps_per_flight)
	var step_rise: float = flight_rise / float(steps_per_flight)

	for i: int in range(steps_per_flight):
		var y_top: float = float(i + 1) * step_rise
		var z_center: float = -1.20 - (float(i) + 0.5) * step_run
		# Solid stone step riser down to floor on Flight 1
		_add_solid_box(
			tower,
			Vector3(2.0, y_top, step_run + 0.03),
			Vector3(-10.6, y_top * 0.5, z_center),
			mat_charcoal,
			"F1_Step_%d" % i
		)
		# Brass nosing edge on each dark stone tread for Stormveil readability
		_add_box(
			tower,
			Vector3(1.96, 0.025, 0.045),
			Vector3(-10.6, y_top + 0.008, z_center + step_run * 0.48),
			mat_brass,
			"F1_Nosing_%d" % i
		)

	# Mid-Landing at Y = 2.25m (X: -11.8..-6.2, Z: -5.85..-4.54)
	# Underneath X: -8.6..-6.2 is HOLLOW (open headroom into R03 Under-Stair Hidden Chamber!)
	_add_solid_box(
		tower,
		Vector3(5.6, 0.22, 1.32),
		Vector3(-9.0, 2.14, -5.20),
		mat_charcoal,
		"MidLandingDeck"
	)
	# Support pier on west side only (leaving east under-stair archway clear!)
	_add_solid_box(tower, Vector3(0.45, 2.04, 1.24), Vector3(-11.45, 1.02, -5.20), mat_charcoal, "MidLandingPierW")
	_add_solid_box(tower, Vector3(0.36, 2.04, 0.36), Vector3(-8.85, 1.02, -4.75), mat_iron, "MidLandingNewelCol")

	# Flight 2 (Upper switchback flight): turns 180 deg, rises South from Z = -4.54 (Y = 2.25m) to Z = -1.20 (Y = 4.50m)
	# Width = 2.0m (X: -8.4..-6.4), open-soffit stepped beam so space underneath stays accessible!
	for i: int in range(steps_per_flight):
		var y_top: float = flight_rise + float(i + 1) * step_rise
		var z_center: float = -4.54 + (float(i) + 0.5) * step_run
		_add_solid_box(
			tower,
			Vector3(2.0, 0.24, step_run + 0.05),
			Vector3(-7.4, y_top - 0.12, z_center),
			mat_charcoal,
			"F2_Step_%d" % i
		)
		_add_box(
			tower,
			Vector3(1.96, 0.025, 0.045),
			Vector3(-7.4, y_top + 0.008, z_center - step_run * 0.48),
			mat_brass,
			"F2_Nosing_%d" % i
		)

	# Sloped iron stringer beams carrying Flight 2 cleanly over the hidden under-stair space
	var pitch_rad: float = atan2(flight_rise, flight_run)
	var diag_len: float = sqrt(flight_run * flight_run + flight_rise * flight_rise)
	for sx: float in [-8.36, -6.44]:
		_add_box(
			tower,
			Vector3(0.12, 0.28, diag_len),
			Vector3(sx, flight_rise + flight_rise * 0.5 - 0.18, -2.87),
			mat_iron,
			"F2_Stringer",
			Vector3(-pitch_rad, 0.0, 0.0)
		)

	# Upper F2 Landing Deck (Y = 4.50m, X: -11.8..-6.2, Z: -1.20..0.0) -> opens south into Room 302!
	_add_solid_box(tower, Vector3(5.6, 0.20, 1.24), Vector3(-9.0, 4.40, -0.60), mat_walnut, "F2LandingDeck")
	# Cantilevered F2 West Gallery Bridge (X: -11.8..-9.9, Z: -6.0..-1.2, Y = 4.50m) -> opens north into R11!
	_add_solid_box(tower, Vector3(1.9, 0.20, 4.80), Vector3(-10.85, 4.40, -3.60), mat_walnut, "F2WestBridge")
	# Wrought-iron balustrade along the inner edge of the F2 West Bridge
	_add_box(tower, Vector3(0.08, 0.08, 4.75), Vector3(-9.94, 5.42, -3.60), mat_brass, "F2BridgeHandrail")
	for bi: int in range(6):
		var bz: float = -5.75 + float(bi) * 0.88
		_add_box(tower, Vector3(0.06, 0.96, 0.06), Vector3(-9.94, 4.94, bz), mat_iron, "F2BridgePost_%d" % bi)

	# Central wrought-iron & brass balustrade between Flight 1 and Flight 2
	_add_box(tower, Vector3(0.10, 0.08, diag_len), Vector3(-9.55, flight_rise * 0.5 + 0.96, -2.87), mat_brass, "F1_Handrail", Vector3(pitch_rad, 0.0, 0.0))
	_add_box(tower, Vector3(0.10, 0.08, diag_len), Vector3(-8.45, flight_rise + flight_rise * 0.5 + 0.96, -2.87), mat_brass, "F2_Handrail", Vector3(-pitch_rad, 0.0, 0.0))
	for px: float in [-9.55, -8.45]:
		_add_box(tower, Vector3(0.12, 4.6, 0.12), Vector3(px, 2.3, -1.20), mat_iron, "StairNewelS")
		_add_box(tower, Vector3(0.12, 3.6, 0.12), Vector3(px, 1.8, -4.54), mat_iron, "StairNewelN")

	# Top 3200K Warm SpotLight3D pouring diagonally down through the upper F2 doorway!
	var spot := SpotLight3D.new()
	spot.name = "DarkStairwellTopWarmSpot3200K"
	spot.position = Vector3(-8.6, 6.95, -0.30)
	spot.rotation_degrees = Vector3(-56.0, 12.0, 0.0)
	spot.light_color = Color("ffd194")
	spot.light_energy = 4.4
	spot.spot_range = 14.5
	spot.spot_angle = 44.0
	spot.spot_attenuation = 1.25
	lights_root.add_child(spot)
	counts["lights"] = int(counts["lights"]) + 1

	# Dim moody rim fill at mid-landing so charcoal masonry relief reads clearly
	_add_omni(lights_root, Vector3(-8.8, 3.65, -4.8), Color("88a2c4"), 0.55, 7.0, "StairwellCoolFill", counts)


static func _build_connecting_stairs(parent: Node3D) -> void:
	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_walnut: StandardMaterial3D = _mat("walnut_varnish")
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")

	# 1) F1 R06 Wine Vault (Y = 0.0) -> F1.5 R09 Butler Pantry (Y = 2.2m)
	#    Runs North along X: 6.2..7.6, Z: -0.4 -> -3.2 (8 steps, 2.2m rise / 2.8m run)
	var n1: int = 8
	for i: int in range(n1):
		var y_top: float = float(i + 1) * (Y_F15 / float(n1))
		var zc: float = -0.40 - (float(i) + 0.5) * (2.80 / float(n1))
		_add_solid_box(parent, Vector3(1.36, 0.22, 0.38), Vector3(6.88, y_top - 0.11, zc), mat_oak, "EastF1ToF15Step_%d" % i)

	# 2) F1.5 R09 Pantry (Y = 2.2m) -> F2 R14 East Study (Y = 4.5m)
	#    Runs North along X: 8.2..9.8, Z: -3.2 -> -6.4 (9 steps, 2.3m rise / 3.2m run)
	var n2: int = 9
	for i: int in range(n2):
		var y_top: float = Y_F15 + float(i + 1) * ((Y_F2 - Y_F15) / float(n2))
		var zc: float = -3.20 - (float(i) + 0.5) * (3.20 / float(n2))
		_add_solid_box(parent, Vector3(1.56, 0.22, 0.39), Vector3(9.0, y_top - 0.11, zc), mat_oak, "EastF15ToF2Step_%d" % i)

	# 3) F2 R14 East Study (Y = 4.5m) -> F3 R16 Rafter Belfry (Y = 7.5m)
	#    Runs South along East wall X: 10.3..11.7, Z: -11.4 -> -8.2 (12 steps, 3.0m rise / 3.2m run)
	var n3: int = 12
	for i: int in range(n3):
		var y_top: float = Y_F2 + float(i + 1) * ((Y_F3 - Y_F2) / float(n3))
		var zc: float = -11.40 + (float(i) + 0.5) * (3.20 / float(n3))
		_add_solid_box(parent, Vector3(1.42, 0.20, 0.30), Vector3(11.0, y_top - 0.10, zc), mat_walnut, "AtticStairStep_%d" % i)
		_add_box(parent, Vector3(1.38, 0.02, 0.04), Vector3(11.0, y_top + 0.008, zc - 0.13), mat_brass, "AtticStairNos_%d" % i)
	# Attic stair safety handrail on west side (X = 10.25)
	_add_box(parent, Vector3(0.08, 0.08, 4.4), Vector3(10.25, 6.95, -9.8), mat_iron, "AtticStairRail", Vector3(-0.75, 0.0, 0.0))


# ---------------------------------------------------------------------------
# 4. Indoor Secondary Micro-Paths (High Rafters + Attic 3.4m x 3.2m L-Gap)
# ---------------------------------------------------------------------------

static func _build_indoor_micro_paths(
	parent: Node3D,
	lights_root: Node3D,
	counts: Dictionary
) -> Dictionary:
	var rafters_root := Node3D.new()
	rafters_root.name = "HighRaftersNetwork_Y68"
	parent.add_child(rafters_root)

	var mat_rafter: StandardMaterial3D = _mat_dark_rafter()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_oak: StandardMaterial3D = _mat("oak_aged")

	# Entry step-down from R15 Attic loft doorway (Y = 7.5m, Z = -6.0, X = 4.5) to Y = 6.8m rafters
	for si: int in range(3):
		var sy: float = Y_F3 - float(si + 1) * ((Y_F3 - Y_RAFTER) / 3.0)
		var sz: float = -5.85 + float(si) * 0.34
		_add_solid_box(rafters_root, Vector3(1.10, 0.16, 0.36), Vector3(4.5, sy - 0.08, sz), mat_rafter, "RafterEntryStep_%d" % si)

	# --- Crisscrossing 1900 Walkable Dark-Walnut High Rafters at Y = 6.8m ---
	# Beam A (East N-S Spine, North half): X = 4.5, Z: -5.80 .. -0.85
	_build_walkable_rafter_beam(rafters_root, Vector3(4.5, Y_RAFTER, -5.80), Vector3(4.5, Y_RAFTER, -0.85), 0.82, mat_rafter, mat_iron, mat_brass, "Rafter_EastSpine_N")
	# *** 1.70m JUMPABLE GAP between Z = -0.85 and Z = +0.85! ***
	# Beam B (East N-S Spine, South half): X = 4.5, Z: +0.85 .. +4.80
	_build_walkable_rafter_beam(rafters_root, Vector3(4.5, Y_RAFTER, 0.85), Vector3(4.5, Y_RAFTER, 4.80), 0.82, mat_rafter, mat_iron, mat_brass, "Rafter_EastSpine_S")

	# Beam C (North E-W Crossbeam): Z = -3.0, X: -5.7 .. +5.7 (passes right in front of Room 304 window!)
	_build_walkable_rafter_beam(rafters_root, Vector3(-5.7, Y_RAFTER, -3.0), Vector3(5.7, Y_RAFTER, -3.0), 0.78, mat_rafter, mat_iron, mat_brass, "Rafter_NorthCross_EW")
	# Beam D (South E-W Crossbeam): Z = +3.0, X: -5.7 .. +5.7
	_build_walkable_rafter_beam(rafters_root, Vector3(-5.7, Y_RAFTER, 3.0), Vector3(5.7, Y_RAFTER, 3.0), 0.78, mat_rafter, mat_iron, mat_brass, "Rafter_SouthCross_EW")
	# Beam E (West N-S Spine): X = -3.0, Z: -5.7 .. +5.7 (full high-altitude overlook loop)
	_build_walkable_rafter_beam(rafters_root, Vector3(-3.0, Y_RAFTER, -5.7), Vector3(-3.0, Y_RAFTER, 5.7), 0.78, mat_rafter, mat_iron, mat_brass, "Rafter_WestSpine_NS")

	# Sheared timber jump-cue plates flanking the 1.7m gap + hanging warm beacon lantern
	for gz: float in [-0.85, 0.85]:
		_add_box(rafters_root, Vector3(0.88, 0.06, 0.14), Vector3(4.5, Y_RAFTER + 0.02, gz), mat_brass, "RafterJumpEdgeCue")
	var gap_lantern: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(4.5, Y_HALL_CEIL - 0.12, 0.0), "warm", true)
	if gap_lantern != null:
		gap_lantern.light_energy = 1.6
		gap_lantern.omni_range = 8.5
		counts["lights"] = int(counts["lights"]) + 1

	# One-way drop staging hoist platform at X = 5.2, Z = 3.0, Y = 4.5m:
	# Breaks the 4.6m drop (6.8m -> 2.2m) into two safe 2.3m one-way drops directly onto R08 F1.5 Balcony!
	var hoist := Node3D.new()
	hoist.name = "RafterOneWayDropHoist_Y45"
	hoist.position = Vector3(5.2, Y_F2, 3.0)
	rafters_root.add_child(hoist)
	_add_solid_box(hoist, Vector3(1.55, 0.18, 2.0), Vector3(0.0, -0.09, 0.0), mat_oak, "HoistDeck")
	_add_box(hoist, Vector3(1.62, 0.06, 2.06), Vector3(0.0, 0.01, 0.0), mat_brass, "HoistBrassRim")
	for cz: float in [-0.88, 0.88]:
		_add_cyl(hoist, 0.03, 3.9, Vector3(-0.68, 1.95, cz), mat_iron, "HoistChain", Vector3.ZERO, 8)
		_add_cyl(hoist, 0.03, 3.9, Vector3(0.68, 1.95, cz), mat_iron, "HoistChainR", Vector3.ZERO, 8)

	# --- Attic Y = 7.5m Real 3.4m x 3.2m L-Gap Floor Drop Well (R15) ---
	_build_attic_lgap_drop_well(parent, Vector2(0.0, -12.0), Y_F3)

	return {
		"rafters_y": Y_RAFTER,
		"rafter_jump_gap_m": RAFTER_GAP_LEN,
		"rafter_jump_center": Vector3(4.5, Y_RAFTER, 0.0),
		"rafter_drop_hoist": Vector3(5.2, Y_F2, 3.0),
		"rafter_drop_target_balcony": Vector3(7.4, Y_F15, 3.0),
		"attic_lgap_y": Y_F3,
		"attic_lgap_size_xz": Vector2(LGAP_WELL_W, LGAP_WELL_D),
		"attic_lgap_well_center": Vector3(1.7, Y_F3, -7.6),
		"attic_lgap_landing_y": Y_F2,
		"attic_lgap_drop_height_m": Y_F3 - Y_F2,
	}


static func _build_walkable_rafter_beam(
	parent: Node3D,
	a: Vector3,
	b: Vector3,
	width: float,
	mat_rafter: StandardMaterial3D,
	mat_iron: StandardMaterial3D,
	mat_brass: StandardMaterial3D,
	node_name: String
) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.2:
		return
	var mid: Vector3 = (a + b) * 0.5
	var yaw: float = atan2(diff.x, diff.z)

	var beam := Node3D.new()
	beam.name = node_name
	beam.position = mid
	beam.rotation.y = yaw
	parent.add_child(beam)

	# Main heavy dark-walnut timber rafter + Layer-1 walkable collider (top flush at a.y)
	_add_solid_box(beam, Vector3(width, 0.36, length), Vector3(0.0, -0.18, 0.0), mat_rafter, "TimberBody")
	# Riveted iron side flange plates & brass tie-bolts every 2.4m
	var straps: int = maxi(2, int(floor(length / 2.4)))
	for si: int in range(straps):
		var sz: float = -length * 0.42 + (length * 0.84) * (float(si) / float(maxi(1, straps - 1)))
		_add_box(beam, Vector3(width + 0.06, 0.40, 0.14), Vector3(0.0, -0.18, sz), mat_iron, "IronStrap_%d" % si)
		_add_box(beam, Vector3(width + 0.10, 0.08, 0.08), Vector3(0.0, -0.18, sz), mat_brass, "BrassBolt_%d" % si)


static func _build_attic_lgap_drop_well(parent: Node3D, origin_xz: Vector2, floor_y: float) -> void:
	# Exact 6.0m x 6.0m attic bay (X: 0..6, Z: -12..-6) with a REAL 3.4m x 3.2m open L-Gap well
	# in the SW quadrant (local x: 0.0..3.4, z: 2.8..6.0) overlooking R13 Archive 3.0m below!
	var root := Node3D.new()
	root.name = "AtticLGapDropWell_34x32"
	root.position = Vector3(origin_xz.x, floor_y, origin_xz.y)
	parent.add_child(root)

	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_slate: StandardMaterial3D = _mat("slate_honed")
	var mat_walnut: StandardMaterial3D = _mat("walnut_varnish")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")

	var north_depth: float = 6.0 - LGAP_WELL_D # 2.8m
	var east_width: float = 6.0 - LGAP_WELL_W  # 2.6m

	# North walkable L-arm (x: 0.0..6.0, z: 0.0..2.8)
	_add_solid_box(root, Vector3(6.0, SLAB_THICKNESS, north_depth), Vector3(3.0, -SLAB_THICKNESS * 0.5, north_depth * 0.5), mat_oak, "LGapNorthWalkArm")
	# East walkable L-arm (x: 3.4..6.0, z: 2.8..6.0) -> leaves SW 3.4m x 3.2m OPEN DROP WELL!
	_add_solid_box(root, Vector3(east_width, SLAB_THICKNESS, LGAP_WELL_D), Vector3(LGAP_WELL_W + east_width * 0.5, -SLAB_THICKNESS * 0.5, north_depth + LGAP_WELL_D * 0.5), mat_oak, "LGapEastWalkArm")

	# Low honed-slate curb (0.35m) + beveled antique brass top rim framing the 3.4m x 3.2m drop well
	var curb_h: float = 0.35
	_add_box(root, Vector3(LGAP_WELL_W, curb_h, 0.22), Vector3(LGAP_WELL_W * 0.5, curb_h * 0.5, north_depth), mat_slate, "CurbNorth")
	_add_box(root, Vector3(LGAP_WELL_W + 0.06, 0.055, 0.27), Vector3(LGAP_WELL_W * 0.5, curb_h + 0.028, north_depth), mat_brass, "CurbBrassNorth")
	_add_box(root, Vector3(0.22, curb_h, LGAP_WELL_D), Vector3(LGAP_WELL_W, curb_h * 0.5, north_depth + LGAP_WELL_D * 0.5), mat_slate, "CurbEast")
	_add_box(root, Vector3(0.27, 0.055, LGAP_WELL_D + 0.06), Vector3(LGAP_WELL_W, curb_h + 0.028, north_depth + LGAP_WELL_D * 0.5), mat_brass, "CurbBrassEast")

	# Offset walnut & brass wing wall (west-shifted at x = 0.55 so downward sightline stays wide open)
	_add_box(root, Vector3(0.76, 1.12, 0.28), Vector3(0.55, 0.56, north_depth), mat_walnut, "OffsetWingWainscot")
	_add_box(root, Vector3(0.80, 0.06, 0.32), Vector3(0.55, 1.15, north_depth), mat_brass, "OffsetWingBelt")
	_add_box(root, Vector3(0.76, 0.74, 0.24), Vector3(0.55, 1.55, north_depth), mat_slate, "OffsetWingUpper")
	_add_box(root, Vector3(0.82, 0.08, 0.32), Vector3(0.55, 1.96, north_depth), mat_brass, "OffsetWingCap")
	_add_collider(root, Vector3(0.76, 2.00, 0.28), Vector3(0.55, 1.00, north_depth), "OffsetWingCol")


# ---------------------------------------------------------------------------
# 5. High-Density 1900 Interior Dressing Across All 16 Rooms + 6.5-Head Hale
# ---------------------------------------------------------------------------

static func _dress_all_16_rooms(
	dress_root: Node3D,
	lights_root: Node3D,
	counts: Dictionary
) -> Node3D:
	# R01 Cliff Entry Vestibule
	_dress_r01_vestibule(dress_root, lights_root, counts)
	# R03 Under-Stair Hidden Chamber
	_dress_r03_under_stair_vault(dress_root, lights_root, counts)
	# R04 Double-Height Wine Cellar & Grafted Hall
	_dress_r04_grafted_cellar_hall(dress_root, lights_root, counts)
	# R05 Boiler Undercroft & R06 Aged Wine Vault
	_dress_r05_r06_east_undercroft(dress_root, lights_root, counts)
	# R07, R08, R09 F1.5 Staggered Mezzanine Rooms
	_dress_f15_mezzanine_rooms(dress_root, lights_root, counts)
	# R10 Room 302 Warm Brick Hearth Suite (Feature 1A)
	_dress_r10_room_302_hearth(dress_root, lights_root, counts)
	# R11 F2 Linen Corridor
	_dress_r11_linen_corridor(dress_root, lights_root, counts)
	# R12 Room 304 Cyan-Flame Observatory + 6.5-head Hale (Feature 1B)
	var hale_node: Node3D = _dress_r12_room_304_cyan_obs(dress_root, lights_root, counts)
	# R13 F2 Archive & Drop-Well Landing + R14 East Study
	_dress_r13_r14_f2_east(dress_root, lights_root, counts)
	# R15 F3 Attic L-Gap Hall + R16 F3 Rafter Belfry
	_dress_r15_r16_f3_attic(dress_root, lights_root, counts)

	return hale_node


static func _dress_r01_vestibule(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	DetailKit.build_bordered_rug(parent, Vector3(-9.0, Y_F1, 3.0), Vector2(3.8, 3.8))
	DetailKit.build_luggage_trolley(parent, Vector3(-10.8, Y_F1, 4.4), 0.35)
	_spawn_furn(parent, "recipe", "reception_desk", Vector3(-10.8, Y_F1, 1.4), PI * 0.5, Vector3(0.85, 1.05, 1.8), counts)
	_spawn_furn(parent, "recipe", "banker_lamp", Vector3(-10.8, Y_F1 + 1.06, 1.4), 0.0, Vector3(0.28, 0.38, 0.28), counts)
	_spawn_furn(parent, "recipe", "bench", Vector3(-7.4, Y_F1, 4.8), PI, Vector3(1.6, 0.55, 0.55), counts)
	var l1: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(-9.0, Y_F2 - 0.22, 3.0), "warm", true)
	if l1 != null:
		l1.light_energy = 1.65
		counts["lights"] = int(counts["lights"]) + 1


static func _dress_r03_under_stair_vault(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	# Secret vaulted storage chamber hidden under the dark switchback stairwell (Y = 0.0..2.2m)
	_spawn_furn(parent, "glb", "manor_chest", Vector3(-10.6, Y_F1, -10.8), 0.32, Vector3(1.0, 0.75, 0.70), counts)
	_spawn_furn(parent, "glb", "supply_crates", Vector3(-11.0, Y_F1, -7.8), 0.12, Vector3(1.2, 1.1, 1.0), counts)
	_spawn_furn(parent, "recipe", "work_counter", Vector3(-7.4, Y_F1, -10.8), 0.0, Vector3(1.6, 0.90, 0.75), counts)
	_spawn_furn(parent, "glb", "brass_candle_triple", Vector3(-7.4, Y_F1 + 0.92, -10.8), 0.0, Vector3(0.26, 0.36, 0.26), counts)
	_spawn_furn(parent, "recipe", "schematic", Vector3(-7.0, Y_F1 + 0.92, -10.7), 0.18, Vector3(0.45, 0.05, 0.35), counts)
	_add_omni(lights_root, Vector3(-8.8, Y_F1 + 1.55, -9.6), Color("ff9e42"), 1.35, 6.8, "UnderStairSecretGlow", counts)


static func _dress_r04_grafted_cellar_hall(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	# 4 towering 1900 cast-iron columns carrying the 8.5m double-height Wine Cellar / Grafted Hall
	for cx: float in [-3.0, 3.0]:
		for cz: float in [-3.0, 3.0]:
			DetailKit.build_cast_iron_column(parent, Vector3(cx, Y_F1, cz), Y_HALL_CEIL - 0.18)
			counts["furniture"] = int(counts["furniture"]) + 1

	# Central long walnut grafting/banquet table + burgundy runner + flanking manor chairs
	DetailKit.build_bordered_rug(parent, Vector3(0.0, Y_F1, 0.0), Vector2(4.8, 7.6))
	_spawn_furn(parent, "glb", "manor_table_long", Vector3(0.0, Y_F1, -1.3), 0.0, Vector3(1.4, 0.85, 2.4), counts)
	_spawn_furn(parent, "glb", "manor_table_long", Vector3(0.0, Y_F1, 1.3), 0.0, Vector3(1.4, 0.85, 2.4), counts)
	_spawn_furn(parent, "glb", "brass_candle_triple", Vector3(0.0, Y_F1 + 0.86, -1.2), 0.0, Vector3(0.28, 0.36, 0.28), counts)
	_spawn_furn(parent, "glb", "brass_candle_triple", Vector3(0.0, Y_F1 + 0.86, 1.2), 0.0, Vector3(0.28, 0.36, 0.28), counts)
	for side: float in [-1.0, 1.0]:
		for cz: float in [-1.8, 0.0, 1.8]:
			_spawn_furn(parent, "glb", "manor_chair", Vector3(side * 1.15, Y_F1, cz), -side * PI * 0.5, Vector3(0.6, 0.9, 0.6), counts)

	# Wine barrel racks along south wall (Z = 5.1)
	var mat_oak: StandardMaterial3D = _mat("oak_aged")
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	for bx: float in [-4.2, -2.4, 2.4, 4.2]:
		_add_cyl(parent, 0.42, 0.96, Vector3(bx, Y_F1 + 0.52, 5.1), mat_oak, "WineBarrel", Vector3(PI * 0.5, 0.0, 0.0), 14)
		_add_torus(parent, 0.39, 0.44, Vector3(bx, Y_F1 + 0.52, 4.82), mat_iron, "BarrelHoopA", Vector3(PI * 0.5, 0.0, 0.0))
		_add_torus(parent, 0.39, 0.44, Vector3(bx, Y_F1 + 0.52, 5.38), mat_iron, "BarrelHoopB", Vector3(PI * 0.5, 0.0, 0.0))
		_add_collider(parent, Vector3(0.92, 1.0, 1.02), Vector3(bx, Y_F1 + 0.50, 5.1), "WineBarrelCol")
		counts["furniture"] = int(counts["furniture"]) + 1

	# Dramatic warm suspended chandeliers in the 8.5m hall
	for lz: float in [-2.8, 2.8]:
		var ch: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(0.0, Y_HALL_CEIL - 0.18, lz), "warm", true)
		if ch != null:
			ch.light_energy = 2.4
			ch.omni_range = 14.0
			counts["lights"] = int(counts["lights"]) + 1


static func _dress_r05_r06_east_undercroft(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	# R05 Boiler & Cistern Undercroft (X: 6..12, Z: 0..6, Y = 0.0)
	_spawn_furn(parent, "recipe", "stove", Vector3(10.6, Y_F1, 4.6), -PI * 0.5, Vector3(1.1, 1.4, 1.1), counts)
	_spawn_furn(parent, "glb", "supply_crates", Vector3(10.6, Y_F1, 1.4), 0.25, Vector3(1.2, 1.1, 1.0), counts)
	_add_omni(lights_root, Vector3(9.2, Y_F1 + 1.75, 3.0), Color("ff923b"), 1.45, 7.5, "BoilerEmberLight", counts)

	# R06 East Aged Wine Vault (X: 6..12, Z: -6..0, Y = 0.0)
	_spawn_furn(parent, "glb", "manor_shelf_large", Vector3(11.1, Y_F1, -3.0), -PI * 0.5, Vector3(0.65, 2.0, 2.2), counts)
	_spawn_furn(parent, "recipe", "crates", Vector3(9.4, Y_F1, -4.8), 0.0, Vector3(1.1, 0.9, 0.9), counts)
	_add_omni(lights_root, Vector3(9.2, Y_F1 + 1.75, -3.0), Color("e6a95c"), 1.25, 7.2, "WineVaultLight", counts)


static func _dress_f15_mezzanine_rooms(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	# R07 F1.5 West Mezzanine Gallery (X: -12..-6, Z: -12..-6, Y = 2.2m)
	DetailKit.build_bordered_rug(parent, Vector3(-9.0, Y_F15, -9.0), Vector2(3.6, 3.6))
	_spawn_furn(parent, "recipe", "bookshelf", Vector3(-11.2, Y_F15, -9.0), PI * 0.5, Vector3(0.6, 2.1, 2.0), counts)
	_spawn_furn(parent, "recipe", "bench", Vector3(-9.0, Y_F15, -11.0), 0.0, Vector3(1.6, 0.55, 0.55), counts)
	_add_omni(lights_root, Vector3(-9.0, Y_F15 + 1.9, -9.0), Color("c4d4e8"), 1.2, 7.5, "F15WestMezzLight", counts)

	# R08 F1.5 East Mezzanine Balcony (X: 6..12, Z: 0..6, Y = 2.2m — one-way drop target!)
	DetailKit.build_bordered_rug(parent, Vector3(8.8, Y_F15, 3.0), Vector2(3.6, 3.6))
	_spawn_furn(parent, "glb", "manor_chest", Vector3(10.8, Y_F15, 4.5), -PI * 0.5, Vector3(1.0, 0.75, 0.70), counts)
	_spawn_furn(parent, "recipe", "floor_lamp", Vector3(10.8, Y_F15, 1.4), 0.0, Vector3(0.45, 1.75, 0.45), counts)
	_add_omni(lights_root, Vector3(9.0, Y_F15 + 1.95, 2.8), Color("ffbe68"), 1.65, 8.5, "F15EastBalconyLight", counts)

	# R09 F1.5 East Butler Pantry (X: 6..12, Z: -6..0, Y = 2.2m)
	_spawn_furn(parent, "recipe", "crockery_shelf", Vector3(11.1, Y_F15, -2.6), -PI * 0.5, Vector3(0.6, 2.0, 1.8), counts)
	_spawn_furn(parent, "recipe", "work_counter", Vector3(10.8, Y_F15, -4.8), -PI * 0.5, Vector3(0.8, 0.9, 1.6), counts)
	_add_omni(lights_root, Vector3(9.2, Y_F15 + 1.95, -3.0), Color("ffb966"), 1.4, 7.8, "F15PantryLight", counts)


static func _dress_r10_room_302_hearth(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	# Feature 1A: Room 302 Warm Brick Hearth Suite (X: -12..-6, Z: 0..6, Y = 4.5m)
	var mat_brick: StandardMaterial3D = _mat_warm_brick()
	# Warm brick hearth feature wall lining along West wall (X = -11.78)
	_add_box(parent, Vector3(0.10, 2.90, 5.4), Vector3(-11.76, Y_F2 + 1.45, 3.0), mat_brick, "Room302WarmBrickAccent")

	# True fireplace alcove on West wall facing East (+X -> yaw = PI * 0.5)
	DetailKit.build_hearth_alcove(parent, Vector3(-11.25, Y_F2, 3.0), PI * 0.5)
	counts["furniture"] = int(counts["furniture"]) + 1
	counts["lights"] = int(counts["lights"]) + 1

	# Bordered burgundy/oxblood rug
	DetailKit.build_bordered_rug(parent, Vector3(-8.8, Y_F2, 3.0), Vector2(3.8, 3.8))
	counts["furniture"] = int(counts["furniture"]) + 1

	# Bed + bedside cabinet + pedestal writing desk + banker lamp + chairs + books
	_spawn_furn(parent, "recipe", "bed_turned_down", Vector3(-9.6, Y_F2, 4.75), PI, Vector3(1.6, 0.9, 2.1), counts)
	_spawn_furn(parent, "recipe", "bedside_cabinet", Vector3(-8.1, Y_F2, 5.25), PI, Vector3(0.55, 0.72, 0.50), counts)
	_spawn_furn(parent, "recipe", "pedestal_desk", Vector3(-7.3, Y_F2, 1.55), -PI * 0.5, Vector3(0.85, 0.85, 1.5), counts)
	_spawn_furn(parent, "glb", "manor_chair", Vector3(-8.2, Y_F2, 1.55), PI * 0.5, Vector3(0.6, 0.9, 0.6), counts)
	_spawn_furn(parent, "recipe", "banker_lamp", Vector3(-7.3, Y_F2 + 0.86, 1.35), 0.0, Vector3(0.28, 0.38, 0.28), counts)
	_spawn_furn(parent, "recipe", "book_stack", Vector3(-7.3, Y_F2 + 0.86, 1.85), 0.20, Vector3(0.35, 0.30, 0.35), counts)
	_spawn_furn(parent, "glb", "manor_chair", Vector3(-9.4, Y_F2, 2.3), -PI * 0.35, Vector3(0.6, 0.9, 0.6), counts)
	_spawn_furn(parent, "recipe", "potted_plant", Vector3(-6.8, Y_F2, 5.1), 0.0, Vector3(0.6, 1.2, 0.6), counts)

	# Dual warm wall sconces flanking the fireplace on the West brick wall
	for sz: float in [1.45, 4.55]:
		var sconce_host := Node3D.new()
		sconce_host.name = "Room302SconceMount"
		sconce_host.position = Vector3(-11.68, Y_F2 + 2.05, sz)
		sconce_host.rotation.y = PI * 0.5
		lights_root.add_child(sconce_host)
		var sc: OmniLight3D = DetailKit.build_lighting_fixture(sconce_host, Vector3.ZERO, "warm", false)
		if sc != null:
			sc.light_energy = 1.45
			sc.omni_range = 7.5
			counts["lights"] = int(counts["lights"]) + 1


static func _dress_r11_linen_corridor(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	DetailKit.build_bordered_rug(parent, Vector3(-9.0, Y_F2, -9.0), Vector2(3.6, 3.6))
	_spawn_furn(parent, "recipe", "linen_cabinet", Vector3(-9.2, Y_F2, -11.3), 0.0, Vector3(1.6, 2.1, 0.6), counts)
	_spawn_furn(parent, "recipe", "privacy_screen", Vector3(-11.1, Y_F2, -7.2), 0.45, Vector3(1.4, 1.9, 0.25), counts)
	var l11: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(-9.0, Y_F3 - 0.22, -9.0), "warm", true)
	if l11 != null:
		l11.light_energy = 1.3
		counts["lights"] = int(counts["lights"]) + 1


static func _dress_r12_room_304_cyan_obs(
	parent: Node3D,
	lights_root: Node3D,
	counts: Dictionary
) -> Node3D:
	# Feature 1B: Room 304 Cyan-Flame Observatory (X: -6..0, Z: -12..-6, Y = 4.5m)
	# Warm aged-oak floor + cyan sconce strong contrast, 6.5-head Hale beside exposed copper pipe & red valve,
	# overlooking R04 Double-Height Grafted Hall through the true glazed grille window at Z = -6.0!
	DetailKit.build_bordered_rug(parent, Vector3(-3.0, Y_F2, -8.8), Vector2(3.8, 3.4))
	counts["furniture"] = int(counts["furniture"]) + 1

	_spawn_furn(parent, "recipe", "pedestal_desk", Vector3(-4.3, Y_F2, -8.8), 0.16, Vector3(1.5, 0.85, 0.85), counts)
	_spawn_furn(parent, "recipe", "pocket_watch", Vector3(-4.05, Y_F2 + 0.86, -8.65), 0.0, Vector3(0.20, 0.10, 0.20), counts)
	_spawn_furn(parent, "recipe", "banker_lamp", Vector3(-4.65, Y_F2 + 0.86, -8.95), -0.35, Vector3(0.28, 0.38, 0.28), counts)
	_spawn_furn(parent, "glb", "manor_chair", Vector3(-4.25, Y_F2, -7.85), PI + 0.22, Vector3(0.6, 0.9, 0.6), counts)
	_spawn_furn(parent, "recipe", "chalkboard", Vector3(-4.4, Y_F2, -11.45), 0.0, Vector3(1.6, 2.0, 0.25), counts)
	_spawn_furn(parent, "recipe", "bookshelf", Vector3(-0.9, Y_F2, -11.35), 0.0, Vector3(1.8, 2.2, 0.6), counts)

	# Exposed vertical copper gas manifold pipe + brass pressure gauge + red handwheel valve
	_build_copper_pipe_and_red_valve(parent, Vector3(-2.45, Y_F2, -11.48))
	counts["furniture"] = int(counts["furniture"]) + 1

	# 6.5-head Hale (Roster.attach) standing right beside the copper gas pipe & red valve
	var hale_host := Node3D.new()
	hale_host.name = "CompanionHale304"
	hale_host.position = Vector3(-1.85, Y_F2, -10.62)
	hale_host.rotation.y = -PI * 0.24
	parent.add_child(hale_host)
	if not Roster.attach(hale_host, "hale"):
		_add_box(hale_host, Vector3(0.44, 1.78, 0.32), Vector3(0.0, 0.89, 0.0), _mat("iron_wrought"), "HaleFallbackSilhouette")
	_add_collider(hale_host, Vector3(0.55, 1.80, 0.55), Vector3(0.0, 0.90, 0.0), "HaleCol")
	counts["furniture"] = int(counts["furniture"]) + 1

	# Strong cyan-green wall sconce + cyan ceiling lantern contrasting against the warm aged-oak floor
	var cyan_sconce: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(-1.65, Y_F2 + 2.08, -11.65), "cyan", false)
	if cyan_sconce != null:
		cyan_sconce.light_energy = 2.85
		cyan_sconce.omni_range = 8.8
		counts["lights"] = int(counts["lights"]) + 1
	var cyan_ceil: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(-3.0, Y_F3 - 0.22, -8.8), "cyan", true)
	if cyan_ceil != null:
		cyan_ceil.light_energy = 1.55
		cyan_ceil.omni_range = 9.0
		counts["lights"] = int(counts["lights"]) + 1

	return hale_host


static func _build_copper_pipe_and_red_valve(parent: Node3D, base_pos: Vector3) -> void:
	var p_root := Node3D.new()
	p_root.name = "ExposedCopperGasPipeAndRedValve"
	p_root.position = base_pos
	parent.add_child(p_root)

	var mat_copper: StandardMaterial3D = _mat_copper_pipe()
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_red: StandardMaterial3D = _mat_red_valve()
	var mat_dial: StandardMaterial3D = _mat("linen_cream")

	# Primary vertical copper gas riser + secondary bypass loop
	_add_cyl(p_root, 0.085, 2.95, Vector3(0.0, 1.475, 0.0), mat_copper, "CopperGasRiser", Vector3.ZERO, 16)
	_add_cyl(p_root, 0.042, 2.95, Vector3(-0.24, 1.475, 0.02), mat_copper, "CopperAuxLine", Vector3.ZERO, 12)
	_add_box(p_root, Vector3(0.28, 0.06, 0.06), Vector3(-0.12, 1.82, 0.02), mat_copper, "CopperCrossManifold")
	for cy: float in [0.42, 1.48, 2.48]:
		_add_torus(p_root, 0.08, 0.125, Vector3(0.0, cy, 0.0), mat_iron, "PipeCollar_%d" % int(cy * 10.0))

	# Brass pressure gauge above valve
	_add_cyl(p_root, 0.11, 0.05, Vector3(-0.24, 1.72, 0.08), mat_brass, "GaugeBody", Vector3(PI * 0.5, 0.0, 0.0), 14)
	_add_cyl(p_root, 0.088, 0.055, Vector3(-0.24, 1.72, 0.085), mat_dial, "GaugeDial", Vector3(PI * 0.5, 0.0, 0.0), 14)

	# Red coal-gas wheel valve at chest height (Y = 1.36m)
	var v_pos := Vector3(0.0, 1.36, 0.19)
	_add_cyl(p_root, 0.036, 0.22, Vector3(0.0, 1.36, 0.09), mat_brass, "ValveStem", Vector3(PI * 0.5, 0.0, 0.0), 10)
	_add_torus(p_root, 0.145, 0.205, v_pos, mat_red, "RedGasValveWheel", Vector3(PI * 0.5, 0.0, 0.0))
	for si: int in range(4):
		var ang: float = float(si) * (PI * 0.25)
		_add_box(p_root, Vector3(0.35, 0.032, 0.032), v_pos, mat_red, "ValveSpoke_%d" % si, Vector3(0.0, 0.0, ang))
	_add_collider(p_root, Vector3(0.45, 2.95, 0.35), Vector3(-0.08, 1.475, 0.08), "CopperPipeCol")


static func _dress_r13_r14_f2_east(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	# R13 F2 Archive & Warm-Lit L-Gap Drop Landing (X: 0..6, Z: -12..-6, Y = 4.5m)
	# Warm bordered landing rug placed directly under the 3.4m x 3.2m Attic L-Gap drop well!
	DetailKit.build_bordered_rug(parent, Vector3(1.8, Y_F2, -7.8), Vector2(3.2, 3.0))
	counts["furniture"] = int(counts["furniture"]) + 1
	_spawn_furn(parent, "recipe", "bookshelf", Vector3(2.8, Y_F2, -11.35), 0.0, Vector3(2.0, 2.2, 0.6), counts)
	_spawn_furn(parent, "recipe", "dining_table", Vector3(4.6, Y_F2, -8.8), PI * 0.5, Vector3(0.9, 0.8, 1.8), counts)
	_spawn_furn(parent, "recipe", "banker_lamp", Vector3(4.6, Y_F2 + 0.82, -8.8), 0.0, Vector3(0.28, 0.38, 0.28), counts)
	# Warm 2700K beacon pool on the drop-well landing so players peering down from Y = 7.5m see it immediately
	_add_omni(lights_root, Vector3(1.8, Y_F2 + 1.85, -7.8), Color("ffaa48"), 2.45, 9.5, "LGapWarmLandingPool", counts)

	# R14 F2 East Study & Attic Stair (X: 6..12, Z: -12..-6, Y = 4.5m)
	_spawn_furn(parent, "recipe", "pedestal_desk", Vector3(7.6, Y_F2, -10.6), 0.0, Vector3(1.5, 0.85, 0.85), counts)
	_spawn_furn(parent, "glb", "manor_chair", Vector3(7.6, Y_F2, -9.6), PI, Vector3(0.6, 0.9, 0.6), counts)
	_spawn_furn(parent, "recipe", "rules_booklet", Vector3(7.6, Y_F2 + 0.86, -10.5), 0.14, Vector3(0.30, 0.06, 0.25), counts)
	var l14: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(8.4, Y_F3 - 0.22, -9.0), "warm", true)
	if l14 != null:
		l14.light_energy = 1.45
		counts["lights"] = int(counts["lights"]) + 1


static func _dress_r15_r16_f3_attic(parent: Node3D, lights_root: Node3D, counts: Dictionary) -> void:
	# R15 F3 Attic L-Gap Drop-Well Hall (X: 0..6, Z: -12..-6, Y = 7.5m)
	_spawn_furn(parent, "glb", "manor_chest", Vector3(1.6, Y_F3, -11.0), 0.0, Vector3(1.0, 0.75, 0.70), counts)
	_spawn_furn(parent, "recipe", "floor_lamp", Vector3(4.9, Y_F3, -10.8), 0.0, Vector3(0.45, 1.75, 0.45), counts)
	var l15: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(4.5, Y_ATTIC_CEIL - 0.22, -9.8), "warm", true)
	if l15 != null:
		l15.light_energy = 1.55
		counts["lights"] = int(counts["lights"]) + 1

	# R16 F3 Rafter Belfry & Loft Entry (X: 6..12, Z: -12..-6, Y = 7.5m)
	_spawn_furn(parent, "glb", "supply_crates", Vector3(7.5, Y_F3, -10.9), 0.22, Vector3(1.2, 1.1, 1.0), counts)
	_spawn_furn(parent, "recipe", "work_counter", Vector3(7.6, Y_F3, -7.1), PI, Vector3(1.6, 0.9, 0.75), counts)
	_spawn_furn(parent, "glb", "brass_candle_triple", Vector3(7.6, Y_F3 + 0.92, -7.1), 0.0, Vector3(0.28, 0.36, 0.28), counts)
	var l16: OmniLight3D = DetailKit.build_lighting_fixture(lights_root, Vector3(8.2, Y_ATTIC_CEIL - 0.22, -9.0), "neutral", true)
	if l16 != null:
		l16.light_energy = 1.4
		counts["lights"] = int(counts["lights"]) + 1
