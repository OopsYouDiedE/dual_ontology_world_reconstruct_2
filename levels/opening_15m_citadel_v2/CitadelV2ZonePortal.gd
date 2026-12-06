extends RefCounted
class_name CitadelV2ZonePortal
## Citadel V2 — Zone Streaming & Non-Euclidean / Temporal-Fold Portal Manager.
##
## Separates exterior and interior world-building into 5 independent 3D zone
## root nodes so only the active zone is rendered at runtime (zero hollow
## false-window shells, zero full-map overdraw), while supporting non-Euclidean
## interior volume expansion and same-coordinate temporal-fold overlaps.
##
## Canonical Zones:
##   - "zone_exterior"         : Exterior cliff stairs, rail chasm, curved viaduct,
##                               flying buttresses & true arched portal entrances.
##   - "zone_cliff_interior"   : West cliff dark-house 16-room interlocking split-level
##                               labyrinth (non-Euclidean interior > exterior footprint).
##   - "zone_rotunda_interior" : Central 18m Orsay octagonal domed rotunda, 14m Foucault
##                               pendulum, grand clock, tiered dining hall & iron catwalks.
##   - "zone_underworks"       : Subterranean Ø2.2m dual-mode hollow pipe maze & deep
##                               well boiler room.
##   - "zone_temporal_fold"    : Temporal-overlap space sharing world coordinates with the
##                               rotunda / 302 corridor — 1900 hotel corridor intersecting
##                               a 22° canted inverted mirror gallery & cyan-flame conduits.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const ZONE_EXTERIOR := "zone_exterior"
const ZONE_CLIFF_INTERIOR := "zone_cliff_interior"
const ZONE_ROTUNDA_INTERIOR := "zone_rotunda_interior"
const ZONE_UNDERWORKS := "zone_underworks"
const ZONE_TEMPORAL_FOLD := "zone_temporal_fold"
const ZONE_ALL := "all"

const CANONICAL_ZONES: Array[String] = [
	ZONE_EXTERIOR,
	ZONE_CLIFF_INTERIOR,
	ZONE_ROTUNDA_INTERIOR,
	ZONE_UNDERWORKS,
	ZONE_TEMPORAL_FOLD,
]

const ZONE_DESCRIPTIONS: Dictionary = {
	ZONE_EXTERIOR: "纯粹室外悬崖阶梯、铁轨沟壑、弯曲高架桥、飞扶壁与真拱门入口（零空心假窗壳子）",
	ZONE_CLIFF_INTERIOR: "西侧悬崖暗楼 16 间真实咬合错层室内迷宫（内部体量大于外部入口，非欧扩展）",
	ZONE_ROTUNDA_INTERIOR: "中央 18m 高奥赛八角穹顶中庭、14m 傅科摆、大钟、阶梯餐厅与高空铁栈道",
	ZONE_UNDERWORKS: "地下 Ø2.2m 内外双模态空心粗管迷宫与深井锅炉房",
	ZONE_TEMPORAL_FOLD: "时空重叠空间：与中庭/302 走廊共用同一世界坐标，1900 旅馆走廊与 22° 偏转倒置镜像回廊及巨型青焰管道发生空间折叠穿插",
}

const COLOR_WARM_GOLD := Color("ffca6b")
const COLOR_COLD_CYAN := Color("7be0f5")
const COLOR_FOLD_CYAN := Color("42ecff")
const COLOR_FOLD_VIOLET := Color("9e5cff")
const COLOR_VOID_DEEP := Color("07080d")
const COLOR_VOID_FOLD := Color("090b1a")
const COLOR_ASHLAR_STONE := Color("7e786e")
const COLOR_ASHLAR_DARK := Color("55524d")
const COLOR_FOLD_STONE := Color("4f5364")

static var _mat_cache: Dictionary = {}

## Maps zone_id (String) -> root Node3D.
var zones: Dictionary = {}
## Registered portal records (each entry is a Dictionary).
var portals: Array[Dictionary] = []
## Currently visible zone_id, or "all" when every registered zone is visible.
var active_zone_id: String = ""


# ---------------------------------------------------------------------------
# Zone & Portal Registry
# ---------------------------------------------------------------------------

func register_zone(zone_id: String, node: Node3D) -> void:
	if zone_id.is_empty():
		push_warning("CitadelV2ZonePortal.register_zone: zone_id is empty.")
		return
	if node == null or not is_instance_valid(node):
		push_warning("CitadelV2ZonePortal.register_zone: invalid Node3D for '%s'." % zone_id)
		return
	zones[zone_id] = node
	if not active_zone_id.is_empty():
		if active_zone_id == ZONE_ALL:
			node.visible = true
			set_zone_collision(node, true)
		else:
			node.visible = (zone_id == active_zone_id)
			set_zone_collision(node, zone_id == active_zone_id)


func register_portal(
	id: String,
	from_zone: String,
	to_zone: String,
	entry_pos: Vector3,
	exit_pos: Vector3,
	is_non_euclidean: bool,
	overlap_desc: String
) -> void:
	if id.is_empty():
		push_warning("CitadelV2ZonePortal.register_portal: portal id is empty.")
		return
	var record: Dictionary = {
		"id": id,
		"from_zone": from_zone,
		"to_zone": to_zone,
		"entry_pos": entry_pos,
		"exit_pos": exit_pos,
		"is_non_euclidean": is_non_euclidean,
		"overlap_desc": overlap_desc,
	}
	for i: int in range(portals.size()):
		var existing: Dictionary = portals[i]
		if str(existing.get("id", "")) == id:
			portals[i] = record
			return
	portals.append(record)


func activate_zone(zone_id: String) -> void:
	if zone_id == ZONE_ALL:
		for key_variant: Variant in zones.keys():
			var node: Node3D = zones[key_variant] as Node3D
			if node != null and is_instance_valid(node):
				node.visible = true
				set_zone_collision(node, true)
		active_zone_id = ZONE_ALL
		return

	if not zones.has(zone_id):
		push_warning("CitadelV2ZonePortal.activate_zone: unregistered zone_id '%s'." % zone_id)
		return

	for key_variant: Variant in zones.keys():
		var key: String = str(key_variant)
		var node: Node3D = zones[key_variant] as Node3D
		if node != null and is_instance_valid(node):
			node.visible = (key == zone_id)
			set_zone_collision(node, key == zone_id)
	active_zone_id = zone_id


## Hidden zones share world coordinates with the visible one (temporal fold overlaps the
## rotunda / 302 corridor), so their colliders must stop existing while they are hidden:
## otherwise invisible walls block the player. The original layer/mask is kept in meta.
static func set_zone_collision(node: Node, enabled: bool) -> void:
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		if not co.has_meta("zone_layer"):
			co.set_meta("zone_layer", co.collision_layer)
			co.set_meta("zone_mask", co.collision_mask)
		if enabled:
			co.collision_layer = int(co.get_meta("zone_layer"))
			co.collision_mask = int(co.get_meta("zone_mask"))
		else:
			co.collision_layer = 0
			co.collision_mask = 0
	for child: Node in node.get_children():
		set_zone_collision(child, enabled)


func has_zone(zone_id: String) -> bool:
	return zones.has(zone_id) and is_instance_valid(zones[zone_id])


func get_zone(zone_id: String) -> Node3D:
	if not zones.has(zone_id):
		return null
	var node: Node3D = zones[zone_id] as Node3D
	if node == null or not is_instance_valid(node):
		return null
	return node


func create_and_register_all_zones(parent: Node3D) -> Dictionary:
	for zone_id: String in CANONICAL_ZONES:
		var root := Node3D.new()
		root.name = zone_id
		if parent != null and is_instance_valid(parent):
			parent.add_child(root)
		register_zone(zone_id, root)
	return zones


func find_portal(portal_id: String) -> Dictionary:
	for record: Dictionary in portals:
		if str(record.get("id", "")) == portal_id:
			return record
	return {}


func get_portals_from_zone(from_zone: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for record: Dictionary in portals:
		if str(record.get("from_zone", "")) == from_zone:
			result.append(record)
	return result


func find_nearest_portal(world_pos: Vector3, from_zone: String = "", max_distance: float = 2.4) -> Dictionary:
	var best: Dictionary = {}
	var best_dist_sq: float = max_distance * max_distance
	for record: Dictionary in portals:
		if not from_zone.is_empty() and str(record.get("from_zone", "")) != from_zone:
			continue
		var entry_pos: Vector3 = record.get("entry_pos", Vector3.ZERO) as Vector3
		var dist_sq: float = world_pos.distance_squared_to(entry_pos)
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best = record
	return best


func traverse_portal(portal_id: String, traveler: Node3D = null) -> Dictionary:
	var record: Dictionary = find_portal(portal_id)
	if record.is_empty():
		push_warning("CitadelV2ZonePortal.traverse_portal: unknown portal '%s'." % portal_id)
		return {}
	var to_zone: String = str(record.get("to_zone", ""))
	if not to_zone.is_empty() and zones.has(to_zone):
		activate_zone(to_zone)
	if traveler != null and is_instance_valid(traveler):
		var exit_pos: Vector3 = record.get("exit_pos", Vector3.ZERO) as Vector3
		traveler.global_position = exit_pos
	return record


func get_zone_summary() -> Dictionary:
	var registered: Array[String] = []
	var visible_zones: Array[String] = []
	for key_variant: Variant in zones.keys():
		var key: String = str(key_variant)
		var node: Node3D = zones[key_variant] as Node3D
		if node != null and is_instance_valid(node):
			registered.append(key)
			if node.visible:
				visible_zones.append(key)
	return {
		"active_zone_id": active_zone_id,
		"registered_zones": registered,
		"visible_zones": visible_zones,
		"portal_count": portals.size(),
	}


# ---------------------------------------------------------------------------
# Material Helpers (100% derived from AcademyFurnitureCatalog.material)
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return FurnitureCatalog.material(preset)


static func _mat_stone(key: String, tint: Color, roughness: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := _mat("slate_honed").duplicate() as StandardMaterial3D
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = 0.02
	m.metallic_specular = 0.28
	_mat_cache[key] = m
	return m


static func _mat_portal_void(is_temporal_fold: bool) -> StandardMaterial3D:
	var key: String = "portal_void_fold" if is_temporal_fold else "portal_void_deep"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := _mat("slate_honed").duplicate() as StandardMaterial3D
	m.albedo_color = COLOR_VOID_FOLD if is_temporal_fold else COLOR_VOID_DEEP
	m.roughness = 0.22 if is_temporal_fold else 0.92
	m.metallic = 0.12 if is_temporal_fold else 0.0
	m.metallic_specular = 0.35 if is_temporal_fold else 0.05
	if is_temporal_fold:
		m.emission_enabled = true
		m.emission = Color("131838")
		m.emission_energy_multiplier = 0.85
	_mat_cache[key] = m
	return m


static func _mat_emissive(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := _mat("beeswax_candle").duplicate() as StandardMaterial3D
	m.albedo_color = color
	m.roughness = 0.20
	m.metallic = 0.0
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------

static func _add_box(
	parent: Node3D,
	part_name: String,
	size: Vector3,
	local_pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = local_pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_cylinder(
	parent: Node3D,
	part_name: String,
	radius: float,
	height: float,
	local_pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	radial_segments: int = 12
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = radial_segments
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = local_pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------------------
# Portal Threshold Builder (1900 Stone / Walnut Frame + Deep Void + Light Band)
# ---------------------------------------------------------------------------

static func build_portal_threshold(
	parent: Node3D,
	pos: Vector3,
	yaw_deg: float,
	polarity: String = "warm",
	is_temporal_fold: bool = false
) -> Node3D:
	var root := Node3D.new()
	var tag: String = "TemporalFold" if is_temporal_fold else polarity
	root.name = "PortalThreshold_%s" % tag
	root.position = pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	if parent != null and is_instance_valid(parent):
		parent.add_child(root)

	var mat_stone: StandardMaterial3D = _mat_stone(
		"fold_stone" if is_temporal_fold else "ashlar_stone",
		COLOR_FOLD_STONE if is_temporal_fold else COLOR_ASHLAR_STONE,
		0.84
	)
	var mat_stone_dark: StandardMaterial3D = _mat_stone("ashlar_dark", COLOR_ASHLAR_DARK, 0.88)
	var mat_walnut: StandardMaterial3D = _mat("walnut_varnish")
	var mat_walnut_matte: StandardMaterial3D = _mat("walnut_matte")
	var mat_brass: StandardMaterial3D = _mat("brass_antique")
	var mat_iron: StandardMaterial3D = _mat("iron_wrought")
	var mat_void: StandardMaterial3D = _mat_portal_void(is_temporal_fold)

	# Clear doorway opening dimensions (1900 Belle Epoque grand threshold)
	var open_w: float = 1.68
	var open_h: float = 2.72
	var half_w: float = open_w * 0.5
	var jamb_w: float = 0.28
	var jamb_d: float = 0.48
	var jamb_x: float = half_w + jamb_w * 0.5

	# 1. Stone threshold sill & brass nosing
	_add_box(
		root,
		"ThresholdSill",
		Vector3(open_w + jamb_w * 2.0 + 0.16, 0.08, jamb_d + 0.18),
		Vector3(0.0, 0.04, 0.02),
		mat_stone_dark
	)
	_add_box(
		root,
		"ThresholdBrassStrip",
		Vector3(open_w + 0.06, 0.025, 0.05),
		Vector3(0.0, 0.085, jamb_d * 0.5 + 0.06),
		mat_brass
	)

	# 2. Twin 1900 stone masonry pilaster jambs (plinth + shaft + capital)
	for side: int in [-1, 1]:
		var sx: float = float(side) * jamb_x
		var suffix: String = "L" if side < 0 else "R"

		# Plinth base
		_add_box(
			root,
			"StonePlinth_%s" % suffix,
			Vector3(jamb_w + 0.08, 0.34, jamb_d + 0.08),
			Vector3(sx, 0.21, 0.0),
			mat_stone_dark
		)
		# Main masonry pier
		_add_box(
			root,
			"StoneJamb_%s" % suffix,
			Vector3(jamb_w, open_h - 0.16, jamb_d),
			Vector3(sx, open_h * 0.5 + 0.10, 0.0),
			mat_stone
		)
		# Moulded capital block
		_add_box(
			root,
			"StoneCapital_%s" % suffix,
			Vector3(jamb_w + 0.10, 0.18, jamb_d + 0.10),
			Vector3(sx, open_h + 0.04, 0.0),
			mat_stone_dark
		)
		# Inner walnut wood casing liner
		var inner_x: float = float(side) * (half_w + 0.035)
		_add_box(
			root,
			"WalnutJamb_%s" % suffix,
			Vector3(0.07, open_h - 0.04, jamb_d - 0.08),
			Vector3(inner_x, open_h * 0.5 + 0.04, -0.02),
			mat_walnut
		)
		# Recessed inner walnut reveal bead
		var bead_x: float = float(side) * (half_w - 0.015)
		_add_box(
			root,
			"WalnutBead_%s" % suffix,
			Vector3(0.03, open_h - 0.08, 0.12),
			Vector3(bead_x, open_h * 0.5 + 0.04, -0.10),
			mat_walnut_matte
		)
		# Wrought-iron structural strap & brass sconce finial
		_add_box(
			root,
			"IronStrap_%s" % suffix,
			Vector3(jamb_w + 0.03, 0.06, 0.05),
			Vector3(sx, open_h * 0.72, jamb_d * 0.5 + 0.015),
			mat_iron
		)
		_add_cylinder(
			root,
			"BrassFinial_%s" % suffix,
			0.038,
			0.14,
			Vector3(sx, open_h * 0.72 + 0.09, jamb_d * 0.5 + 0.055),
			mat_brass,
			Vector3.ZERO,
			10
		)

	# 3. Walnut transom header + stone architrave lintel, cornice & keystone
	_add_box(
		root,
		"WalnutTransom",
		Vector3(open_w + 0.14, 0.10, jamb_d - 0.06),
		Vector3(0.0, open_h - 0.01, -0.02),
		mat_walnut
	)
	_add_box(
		root,
		"StoneLintel",
		Vector3(open_w + jamb_w * 2.0 + 0.12, 0.28, jamb_d + 0.06),
		Vector3(0.0, open_h + 0.22, 0.0),
		mat_stone
	)
	_add_box(
		root,
		"StoneCornice",
		Vector3(open_w + jamb_w * 2.0 + 0.30, 0.14, jamb_d + 0.22),
		Vector3(0.0, open_h + 0.41, 0.03),
		mat_stone_dark
	)
	_add_box(
		root,
		"StoneKeystone",
		Vector3(0.28, 0.36, jamb_d + 0.14),
		Vector3(0.0, open_h + 0.24, 0.03),
		mat_stone_dark
	)
	_add_cylinder(
		root,
		"KeystoneBrassBoss",
		0.055,
		0.04,
		Vector3(0.0, open_h + 0.24, jamb_d * 0.5 + 0.09),
		mat_brass,
		Vector3(90.0, 0.0, 0.0),
		12
	)

	# 4. Deep recessed portal backing panel (eliminates hollow see-through cutouts)
	_add_box(
		root,
		"PortalDeepBackplate",
		Vector3(open_w + 0.04, open_h - 0.02, 0.06),
		Vector3(0.0, open_h * 0.5 + 0.03, -jamb_d * 0.5 + 0.05),
		mat_void
	)
	_add_box(
		root,
		"PortalBackShadowFrameTop",
		Vector3(open_w - 0.08, 0.06, 0.08),
		Vector3(0.0, open_h - 0.09, -jamb_d * 0.5 + 0.11),
		mat_iron
	)

	# 5. Top emissive light band (warm gold / cold cyan / temporal-fold cyan-violet)
	_add_box(
		root,
		"LightBandCowl",
		Vector3(open_w + 0.04, 0.06, 0.14),
		Vector3(0.0, open_h + 0.06, jamb_d * 0.5 + 0.02),
		mat_brass
	)

	if is_temporal_fold:
		var mat_fold_cyan: StandardMaterial3D = _mat_emissive("portal_fold_cyan", COLOR_FOLD_CYAN, 2.7)
		var mat_fold_violet: StandardMaterial3D = _mat_emissive("portal_fold_violet", COLOR_FOLD_VIOLET, 2.5)
		# Dual-layer cyan + violet energy band under lintel
		_add_box(
			root,
			"TemporalFoldBandCyan",
			Vector3(open_w - 0.06, 0.055, 0.06),
			Vector3(0.0, open_h - 0.04, jamb_d * 0.5 + 0.03),
			mat_fold_cyan
		)
		_add_box(
			root,
			"TemporalFoldBandViolet",
			Vector3(open_w - 0.14, 0.045, 0.05),
			Vector3(0.0, open_h + 0.015, jamb_d * 0.5 + 0.045),
			mat_fold_violet
		)
		# Subtle 22-degree canted phase accent echoing the 22° inverted mirror fold
		_add_box(
			root,
			"TemporalFoldPhaseBarL",
			Vector3(0.46, 0.035, 0.04),
			Vector3(-0.46, open_h + 0.25, jamb_d * 0.5 + 0.07),
			mat_fold_cyan,
			Vector3(0.0, 0.0, 22.0)
		)
		_add_box(
			root,
			"TemporalFoldPhaseBarR",
			Vector3(0.46, 0.035, 0.04),
			Vector3(0.46, open_h + 0.25, jamb_d * 0.5 + 0.07),
			mat_fold_violet,
			Vector3(0.0, 0.0, -22.0)
		)
		# Deep void inner cyan-violet hairline border
		_add_box(
			root,
			"TemporalFoldVoidHaloTop",
			Vector3(open_w - 0.12, 0.03, 0.025),
			Vector3(0.0, open_h - 0.12, -jamb_d * 0.5 + 0.09),
			mat_fold_cyan
		)
	else:
		var is_cold: bool = (polarity.to_lower() == "cold")
		var band_key: String = "portal_band_cold" if is_cold else "portal_band_warm"
		var band_color: Color = COLOR_COLD_CYAN if is_cold else COLOR_WARM_GOLD
		var band_energy: float = 2.1 if is_cold else 2.35
		var mat_band: StandardMaterial3D = _mat_emissive(band_key, band_color, band_energy)
		_add_box(
			root,
			"PortalLightBand",
			Vector3(open_w - 0.06, 0.06, 0.065),
			Vector3(0.0, open_h - 0.025, jamb_d * 0.5 + 0.03),
			mat_band
		)
		# Subtle warm/cold inner soffit glow strip
		_add_box(
			root,
			"PortalSoffitGlow",
			Vector3(open_w - 0.22, 0.028, 0.04),
			Vector3(0.0, open_h - 0.07, 0.0),
			mat_band
		)

	return root
