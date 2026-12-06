class_name CitadelV2Graph
extends RefCounted

## Citadel V2 Macro-Topology Graph ("opening_15m_citadel_v2")
##
## Multi-building, non-orthogonal, indoor-outdoor interwoven 1900 Grand Hotel &
## Metropolitan Transit Citadel spanning 120m x 120m x 34m:
##   X, Z in [-60.0, +60.0], Y in [-12.0, +22.0]
##
## 6 independent rotated/offset 1900 architectural volumes separated by outdoor
## courtyards, sunken rail trenches, and cliff ravines:
##   - bldg_a_gatehouse     : (0, 0, 34),     size (28, 9, 16),  yaw 0.0
##   - bldg_b_cliff_wing    : (-34, 2.5, 6),  size (18, 12, 24), yaw 18.0
##   - bldg_c_rotunda       : (0, 0, 0),      size (22, 12, 22), yaw 0.0
##   - bldg_d_dining_terrace: (-28, 1.5, -30),size (22, 9, 16),  yaw -14.0
##   - bldg_e_clocktower    : (34, 0, -8),    size (18, 18, 22), yaw 0.0
##   - bldg_f_underworks    : (6, -6.0, 4),   size (56, 6, 48),  yaw 0.0

const WORLD_MIN_XZ: float = -60.0
const WORLD_MAX_XZ: float = 60.0
const WORLD_MIN_Y: float = -12.0
const WORLD_MAX_Y: float = 22.0

const JUMP_GAP_MIN_LEN: float = 1.4
const JUMP_GAP_MAX_LEN: float = 2.6
const JUMP_GAP_MAX_DY: float = 0.7

const SAFE_DROP_MIN_DY: float = -6.0
const SAFE_DROP_MAX_DY: float = -2.0

const DIAGONAL_RAMP_MIN_DEG: float = 18.0
const DIAGONAL_RAMP_MAX_DEG: float = 38.0

const MAX_RULES_PER_NODE: int = 3

const VALID_POLARITIES: Array[String] = ["warm", "neutral", "cyan"]
const VALID_EDGE_KINDS: Array[String] = [
	"solid",
	"diagonal_ramp",
	"curved_viaduct",
	"jump_gap",
	"safe_drop",
	"unlockable_shortcut",
]
const VALID_SHORTCUT_KINDS: Array[String] = [
	"one_way_iron_gate",
	"counterweight_drawbridge",
	"kick_down_ladder",
	"call_lift_lever",
]
const VALID_PIPE_KINDS: Array[String] = ["I", "L", "T", "S", "H"]
const REQUIRED_BUILDING_IDS: Array[String] = [
	"bldg_a_gatehouse",
	"bldg_b_cliff_wing",
	"bldg_c_rotunda",
	"bldg_d_dining_terrace",
	"bldg_e_clocktower",
	"bldg_f_underworks",
]


## Generates the deterministic Citadel V2 macro topology graph.
## Returns Dictionary with keys: buildings, nodes, edges, pipes, metrics.
static func generate(seed_val: int = 1900) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var buildings: Array[Dictionary] = _build_buildings()
	var nodes: Array[Dictionary] = _build_nodes()
	var node_map: Dictionary = {}
	for n: Dictionary in nodes:
		var nid: String = str(n.get("id", ""))
		node_map[nid] = n

	var edges: Array[Dictionary] = _build_edges(node_map)
	var pipes: Array[Dictionary] = _build_pipes(rng)
	var metrics: Dictionary = _compute_metrics(buildings, nodes, edges, pipes, seed_val)

	return {
		"seed": seed_val,
		"buildings": buildings,
		"nodes": nodes,
		"edges": edges,
		"pipes": pipes,
		"metrics": metrics,
	}


## Validates all Citadel V2 structural, traversal, connectivity, and rule invariants.
## Returns Dictionary containing ok, errors, metrics, and top-level metric fields.
static func validate(graph: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	var buildings_raw: Array = graph.get("buildings", []) as Array
	var nodes_raw: Array = graph.get("nodes", []) as Array
	var edges_raw: Array = graph.get("edges", []) as Array
	var pipes_raw: Array = graph.get("pipes", []) as Array

	var buildings: Array[Dictionary] = []
	for item: Variant in buildings_raw:
		if item is Dictionary:
			buildings.append(item as Dictionary)

	var nodes: Array[Dictionary] = []
	for item: Variant in nodes_raw:
		if item is Dictionary:
			nodes.append(item as Dictionary)

	var edges: Array[Dictionary] = []
	for item: Variant in edges_raw:
		if item is Dictionary:
			edges.append(item as Dictionary)

	var pipes: Array[Dictionary] = []
	for item: Variant in pipes_raw:
		if item is Dictionary:
			pipes.append(item as Dictionary)

	# 1. Validate 6 required buildings
	var seen_buildings: Dictionary = {}
	for b: Dictionary in buildings:
		var bid: String = str(b.get("id", ""))
		if bid.is_empty():
			errors.append("Building missing id")
			continue
		if seen_buildings.has(bid):
			errors.append("Duplicate building id: %s" % bid)
		seen_buildings[bid] = b

	for req_bid: String in REQUIRED_BUILDING_IDS:
		if not seen_buildings.has(req_bid):
			errors.append("Missing required building: %s" % req_bid)

	# 2. Validate nodes (>= 28, bounds, schema, polarity, rules <= 3)
	if nodes.size() < 28:
		errors.append("Node count < 28: %d" % nodes.size())

	var node_map: Dictionary = {}
	var max_rules_per_room: int = 0
	for n: Dictionary in nodes:
		var nid: String = str(n.get("id", ""))
		if nid.is_empty():
			errors.append("Node missing id")
			continue
		if node_map.has(nid):
			errors.append("Duplicate node id: %s" % nid)
		node_map[nid] = n

		var bldg_id: String = str(n.get("bldg_id", ""))
		if bldg_id != "outdoor" and not seen_buildings.has(bldg_id):
			errors.append("Node %s references unknown bldg_id: %s" % [nid, bldg_id])

		var pos_v: Variant = n.get("pos", Vector3.ZERO)
		if not (pos_v is Vector3):
			errors.append("Node %s pos is not Vector3" % nid)
		else:
			var pos: Vector3 = pos_v as Vector3
			if pos.x < WORLD_MIN_XZ or pos.x > WORLD_MAX_XZ or pos.z < WORLD_MIN_XZ or pos.z > WORLD_MAX_XZ:
				errors.append("Node %s XZ out of bounds [-60, 60]: %s" % [nid, str(pos)])
			if pos.y < WORLD_MIN_Y or pos.y > WORLD_MAX_Y:
				errors.append("Node %s Y out of bounds [-12, 22]: %s" % [nid, str(pos)])

		var pol: String = str(n.get("polarity", ""))
		if not VALID_POLARITIES.has(pol):
			errors.append("Node %s invalid polarity: %s" % [nid, pol])

		var rules_arr: Array = n.get("rules", []) as Array
		if rules_arr.size() > MAX_RULES_PER_NODE:
			errors.append("Node %s exceeds max 3 rules: %d" % [nid, rules_arr.size()])
		if rules_arr.size() > max_rules_per_room:
			max_rules_per_room = rules_arr.size()

		if not n.has("is_outdoor") or not (n.get("is_outdoor") is bool):
			errors.append("Node %s missing bool is_outdoor" % nid)

	# 3. Validate edges (>= 42, traversal primitive invariants, counts)
	if edges.size() < 42:
		errors.append("Edge count < 42: %d" % edges.size())

	var jump_gap_count: int = 0
	var safe_drop_count: int = 0
	var shortcut_count: int = 0
	var non_orthogonal_count: int = 0
	var seen_shortcut_kinds: Dictionary = {}

	for i: int in range(edges.size()):
		var e: Dictionary = edges[i]
		var u: String = str(e.get("from", ""))
		var v: String = str(e.get("to", ""))
		var k: String = str(e.get("kind", ""))

		if not node_map.has(u) or not node_map.has(v):
			errors.append("Edge %d references unknown node: %s -> %s" % [i, u, v])
			continue
		if u == v:
			errors.append("Edge %d is a self-loop on %s" % [i, u])
			continue
		if not VALID_EDGE_KINDS.has(k):
			errors.append("Edge %d invalid kind: %s" % [i, k])
			continue

		var u_node: Dictionary = node_map[u] as Dictionary
		var v_node: Dictionary = node_map[v] as Dictionary
		var u_pos: Vector3 = u_node.get("pos", Vector3.ZERO) as Vector3
		var v_pos: Vector3 = v_node.get("pos", Vector3.ZERO) as Vector3
		var dy: float = v_pos.y - u_pos.y

		if k == "diagonal_ramp":
			non_orthogonal_count += 1
			var angle_deg: float = float(e.get("angle_deg", 0.0))
			if angle_deg < DIAGONAL_RAMP_MIN_DEG or angle_deg > DIAGONAL_RAMP_MAX_DEG:
				errors.append("diagonal_ramp %s->%s angle_deg %.2f outside [18, 38]" % [u, v, angle_deg])
		elif k == "curved_viaduct":
			non_orthogonal_count += 1
		elif bool(e.get("non_orthogonal", false)):
			non_orthogonal_count += 1

		if k == "jump_gap":
			jump_gap_count += 1
			var gap_len: float = float(e.get("gap_len", 0.0))
			if gap_len < JUMP_GAP_MIN_LEN or gap_len > JUMP_GAP_MAX_LEN:
				errors.append("jump_gap %s->%s gap_len %.2f outside [1.4, 2.6]" % [u, v, gap_len])
			if absf(dy) > JUMP_GAP_MAX_DY + 0.001:
				errors.append("jump_gap %s->%s |dy| %.2f > 0.7" % [u, v, absf(dy)])
		elif k == "safe_drop":
			safe_drop_count += 1
			if dy < SAFE_DROP_MIN_DY - 0.001 or dy > SAFE_DROP_MAX_DY + 0.001:
				errors.append("safe_drop %s->%s dy %.2f outside [-6.0, -2.0]" % [u, v, dy])
			if bool(e.get("bidirectional", true)):
				errors.append("safe_drop %s->%s must be one-way (bidirectional = false)" % [u, v])
		elif k == "unlockable_shortcut":
			shortcut_count += 1
			var sk: String = str(e.get("shortcut_kind", ""))
			if not VALID_SHORTCUT_KINDS.has(sk):
				errors.append("unlockable_shortcut %s->%s invalid shortcut_kind: %s" % [u, v, sk])
			else:
				seen_shortcut_kinds[sk] = true

	# 4. Compute connectivity & cyclomatic loops (including jump_gap, safe_drop, unlocked shortcuts)
	var metrics: Dictionary = _compute_metrics(buildings, nodes, edges, pipes, int(graph.get("seed", 1900)))
	var components: int = int(metrics.get("connected_components", 0))
	var cyclomatic_loops: int = int(metrics.get("cyclomatic_loops", 0))

	if components != 1:
		errors.append("connected_components != 1: %d" % components)
	if cyclomatic_loops < 16:
		errors.append("cyclomatic_loops < 16: %d" % cyclomatic_loops)
	if non_orthogonal_count < 10:
		errors.append("non_orthogonal_count < 10: %d" % non_orthogonal_count)
	if jump_gap_count < 5:
		errors.append("jump_gap_count < 5: %d" % jump_gap_count)
	if safe_drop_count < 5:
		errors.append("safe_drop_count < 5: %d" % safe_drop_count)
	if shortcut_count < 6:
		errors.append("shortcut_count < 6: %d" % shortcut_count)
	if max_rules_per_room > MAX_RULES_PER_NODE:
		errors.append("max_rules_per_room > 3: %d" % max_rules_per_room)

	for req_sk: String in VALID_SHORTCUT_KINDS:
		if not seen_shortcut_kinds.has(req_sk):
			errors.append("Missing required shortcut_kind: %s" % req_sk)

	# 5. Validate dual-layer subterranean pipes (all 5 primitives present)
	var seen_pipe_kinds: Dictionary = {}
	var has_upper_pipe: bool = false
	var has_lower_pipe: bool = false
	for p: Dictionary in pipes:
		var pk: String = str(p.get("kind", ""))
		if not VALID_PIPE_KINDS.has(pk):
			errors.append("Invalid pipe kind: %s" % pk)
		else:
			seen_pipe_kinds[pk] = true
		var p_pos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
		if p_pos.y >= -8.0:
			has_upper_pipe = true
		else:
			has_lower_pipe = true

	for req_pk: String in VALID_PIPE_KINDS:
		if not seen_pipe_kinds.has(req_pk):
			errors.append("Missing required pipe primitive: %s" % req_pk)
	if not has_upper_pipe or not has_lower_pipe:
		errors.append("Underworks pipes must span both -6.0m and -12.0m layers")

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"connected_components": components,
		"cyclomatic_loops": cyclomatic_loops,
		"non_orthogonal_count": non_orthogonal_count,
		"jump_gap_count": jump_gap_count,
		"safe_drop_count": safe_drop_count,
		"shortcut_count": shortcut_count,
		"max_rules_per_room": max_rules_per_room,
		"metrics": metrics,
	}


## Helper: returns a node dictionary by id, or an empty dictionary if missing.
static func get_node_by_id(graph: Dictionary, node_id: String) -> Dictionary:
	var nodes_raw: Array = graph.get("nodes", []) as Array
	for item: Variant in nodes_raw:
		if item is Dictionary:
			var d: Dictionary = item as Dictionary
			if str(d.get("id", "")) == node_id:
				return d
	return {}


## Helper: returns a building dictionary by id, or an empty dictionary if missing.
static func get_building_by_id(graph: Dictionary, bldg_id: String) -> Dictionary:
	var bldgs_raw: Array = graph.get("buildings", []) as Array
	for item: Variant in bldgs_raw:
		if item is Dictionary:
			var d: Dictionary = item as Dictionary
			if str(d.get("id", "")) == bldg_id:
				return d
	return {}


# =============================================================================
# INTERNAL BUILDERS
# =============================================================================

static func _build_buildings() -> Array[Dictionary]:
	return [
		{
			"id": "bldg_a_gatehouse",
			"name": "South Gatehouse & Grand Concourse",
			"center": Vector3(0.0, 0.0, 34.0),
			"size": Vector3(28.0, 9.0, 16.0),
			"yaw_deg": 0.0,
			"is_subterranean": false,
			"floors": [0.0, 4.5, 9.0],
		},
		{
			"id": "bldg_b_cliff_wing",
			"name": "West Cliff Rotated Guest Wing & Turret (302/304)",
			"center": Vector3(-34.0, 2.5, 6.0),
			"size": Vector3(18.0, 12.0, 24.0),
			"yaw_deg": 18.0,
			"is_subterranean": false,
			"floors": [2.5, 7.0, 14.5],
		},
		{
			"id": "bldg_c_rotunda",
			"name": "Central Orsay Vaulted Rotunda & Foucault Pendulum",
			"center": Vector3(0.0, 0.0, 0.0),
			"size": Vector3(22.0, 12.0, 22.0),
			"yaw_deg": 0.0,
			"is_subterranean": false,
			"floors": [0.0, 6.0, 12.0],
		},
		{
			"id": "bldg_d_dining_terrace",
			"name": "North-West Terraced Rotated Dining Salon",
			"center": Vector3(-28.0, 1.5, -30.0),
			"size": Vector3(22.0, 9.0, 16.0),
			"yaw_deg": -14.0,
			"is_subterranean": false,
			"floors": [1.5, 6.0, 10.5],
		},
		{
			"id": "bldg_e_clocktower",
			"name": "East Lift Safe Hub & Clocktower Archive Spire",
			"center": Vector3(34.0, 0.0, -8.0),
			"size": Vector3(18.0, 18.0, 22.0),
			"yaw_deg": 0.0,
			"is_subterranean": false,
			"floors": [-6.0, 0.0, 6.0, 12.0, 18.0],
		},
		{
			"id": "bldg_f_underworks",
			"name": "Dual-Layer Hollow Gas-Pipe Underworks (-6m / -12m)",
			"center": Vector3(6.0, -6.0, 4.0),
			"size": Vector3(56.0, 6.0, 48.0),
			"yaw_deg": 0.0,
			"is_subterranean": true,
			"floors": [-6.0, -12.0],
		},
	]


static func _make_node(
	id: String,
	bldg_id: String,
	pos: Vector3,
	yaw_deg: float,
	kind: String,
	polarity: String,
	rules: Array[String],
	is_outdoor: bool
) -> Dictionary:
	var clamped_rules: Array[String] = []
	for i: int in range(mini(rules.size(), MAX_RULES_PER_NODE)):
		clamped_rules.append(rules[i])
	return {
		"id": id,
		"bldg_id": bldg_id,
		"pos": pos,
		"yaw_deg": yaw_deg,
		"kind": kind,
		"polarity": polarity,
		"rules": clamped_rules,
		"is_outdoor": is_outdoor,
	}


static func _build_nodes() -> Array[Dictionary]:
	return [
		# --- Building A: South Gatehouse & Approach (4 nodes) ---
		_make_node("a_south_forecourt", "outdoor", Vector3(0.0, 0.0, 48.0), 0.0, "forecourt_plaza", "warm", ["P-02"], true),
		_make_node("a_gatehouse_hall", "bldg_a_gatehouse", Vector3(0.0, 0.0, 34.0), 0.0, "gatehouse_hall", "warm", ["P-02", "S-01"], false),
		_make_node("a_gatehouse_gallery", "bldg_a_gatehouse", Vector3(-9.0, 4.5, 34.0), 0.0, "gatehouse_mezzanine", "neutral", ["S-01"], false),
		_make_node("a_gatehouse_roof", "bldg_a_gatehouse", Vector3(6.0, 9.0, 32.0), 0.0, "rooftop_parapet", "cyan", ["P-02", "S-04"], true),

		# --- Outdoor Sunken Rail Trench & West Cliff Promenade (4 nodes) ---
		_make_node("out_rail_trench_west", "outdoor", Vector3(-16.0, -3.0, 18.0), 12.0, "sunken_rail_trench", "neutral", ["S-03", "U-02"], true),
		_make_node("out_rail_trench_east", "outdoor", Vector3(16.0, -3.0, 18.0), -10.0, "sunken_rail_trench", "cyan", ["T-02", "D-03"], true),
		_make_node("out_south_viaduct_pier", "outdoor", Vector3(0.0, 0.0, 19.0), 0.0, "viaduct_bridge_deck", "warm", ["P-02"], true),
		_make_node("out_cliff_promenade", "outdoor", Vector3(-46.0, 2.5, 16.0), 22.0, "cliff_platform", "warm", ["S-02"], true),

		# --- Building B: West Cliff Rotated Guest Wing (4 nodes) ---
		_make_node("b_cliff_lobby", "bldg_b_cliff_wing", Vector3(-34.0, 2.5, 12.0), 18.0, "cliff_wing_lobby", "warm", ["S-02", "I-04"], false),
		_make_node("b_wake_room_302", "bldg_b_cliff_wing", Vector3(-37.0, 7.0, 9.0), 18.0, "guest_room_302", "warm", ["B-01", "P-04"], false),
		_make_node("b_charred_room_304", "bldg_b_cliff_wing", Vector3(-31.0, 7.0, 1.0), 18.0, "guest_room_304", "cyan", ["C-01", "I-05"], false),
		_make_node("b_cliff_tower_roof", "bldg_b_cliff_wing", Vector3(-34.0, 14.5, 4.0), 18.0, "tower_roof_terrace", "cyan", ["S-04", "I-04"], true),

		# --- Building C: Central Orsay Vaulted Rotunda (3 nodes) ---
		_make_node("c_rotunda_floor", "bldg_c_rotunda", Vector3(0.0, 0.0, 0.0), 0.0, "atrium_pendulum_floor", "warm", ["T-01", "P-04", "C-01"], false),
		_make_node("c_rotunda_mezzanine", "bldg_c_rotunda", Vector3(-7.5, 6.0, 0.0), 0.0, "atrium_mezzanine", "warm", ["T-01", "C-03"], false),
		_make_node("c_rotunda_dome_walk", "bldg_c_rotunda", Vector3(0.0, 12.0, -5.0), 0.0, "clerestory_catwalk", "cyan", ["T-01", "S-04"], true),

		# --- Outdoor Inter-Building Courtyards & Ravine Ledge (3 nodes) ---
		_make_node("out_west_ravine_ledge", "outdoor", Vector3(-24.0, 6.5, -14.0), -24.0, "cliff_gap_ledge", "neutral", ["S-02"], true),
		_make_node("out_north_courtyard", "outdoor", Vector3(-4.0, 0.0, -24.0), 0.0, "courtyard_garden", "warm", ["C-03", "S-05"], true),
		_make_node("out_east_courtyard", "outdoor", Vector3(20.0, 0.0, 4.0), -16.0, "courtyard_plaza", "neutral", ["T-02"], true),

		# --- Building D: North-West Terraced Dining Wing (3 nodes) ---
		_make_node("d_dining_lower", "bldg_d_dining_terrace", Vector3(-24.0, 1.5, -28.0), -14.0, "dining_salon_lower", "warm", ["S-05", "C-01"], false),
		_make_node("d_dining_upper", "bldg_d_dining_terrace", Vector3(-32.0, 6.0, -32.0), -14.0, "dining_terrace_upper", "warm", ["S-05", "C-03"], true),
		_make_node("d_terrace_roof", "bldg_d_dining_terrace", Vector3(-28.0, 10.5, -30.0), -14.0, "mansard_roof_deck", "cyan", ["I-05", "S-04"], true),

		# --- Building E: East Clocktower Safe Hub & Exit Platform (5 nodes) ---
		_make_node("e_clocktower_safe_hub", "bldg_e_clocktower", Vector3(34.0, 0.0, -4.0), 0.0, "lift_safe_hub", "warm", ["B-01", "T-02"], false),
		_make_node("e_archive_vault", "bldg_e_clocktower", Vector3(34.0, 6.0, -10.0), 0.0, "sealed_archive_vault", "cyan", ["I-04", "I-05", "U-02"], false),
		_make_node("e_belfry_clockroom", "bldg_e_clocktower", Vector3(34.0, 12.0, -8.0), 0.0, "clockwork_belfry", "cyan", ["T-01", "T-02", "D-03"], false),
		_make_node("e_spire_overlook", "bldg_e_clocktower", Vector3(34.0, 18.0, -8.0), 0.0, "spire_observatory", "cyan", ["T-01", "D-03"], true),
		_make_node("e_platform_exit_north", "outdoor", Vector3(44.0, 0.0, -26.0), 0.0, "platform_exit_gate", "cyan", ["P-02", "D-03"], true),

		# --- Building F: Dual-Layer Underworks (-6.0m & -12.0m) (6 nodes) ---
		_make_node("f_upper_boiler_west", "bldg_f_underworks", Vector3(-12.0, -6.0, 10.0), 0.0, "underworks_boiler", "neutral", ["S-03", "U-02"], false),
		_make_node("f_upper_pipe_hub", "bldg_f_underworks", Vector3(4.0, -6.0, 2.0), 0.0, "underworks_manifold", "neutral", ["S-03", "C-01"], false),
		_make_node("f_upper_lift_pit", "bldg_f_underworks", Vector3(28.0, -6.0, -6.0), 0.0, "underworks_lift_pit", "cyan", ["T-02", "U-02"], false),
		_make_node("f_upper_north_culvert", "bldg_f_underworks", Vector3(2.0, -6.0, -16.0), 0.0, "underworks_culvert", "neutral", ["S-03"], false),
		_make_node("f_sump_west", "bldg_f_underworks", Vector3(-6.0, -12.0, 6.0), 0.0, "underworks_sump", "cyan", ["U-02", "D-03"], false),
		_make_node("f_sump_east", "bldg_f_underworks", Vector3(18.0, -12.0, -2.0), 0.0, "underworks_sump", "cyan", ["U-02", "T-02"], false),
	]


static func _make_edge(
	node_map: Dictionary,
	from_id: String,
	to_id: String,
	kind: String,
	bidirectional: bool,
	label: String,
	extra: Dictionary = {}
) -> Dictionary:
	var u_node: Dictionary = node_map.get(from_id, {}) as Dictionary
	var v_node: Dictionary = node_map.get(to_id, {}) as Dictionary
	var u_pos: Vector3 = u_node.get("pos", Vector3.ZERO) as Vector3
	var v_pos: Vector3 = v_node.get("pos", Vector3.ZERO) as Vector3
	var delta: Vector3 = v_pos - u_pos
	var edge: Dictionary = {
		"from": from_id,
		"to": to_id,
		"kind": kind,
		"bidirectional": bidirectional,
		"label": label,
		"distance_m": snappedf(delta.length(), 0.01),
		"dy": snappedf(delta.y, 0.01),
		"non_orthogonal": (kind == "diagonal_ramp" or kind == "curved_viaduct"),
	}
	for k: Variant in extra.keys():
		edge[k] = extra[k]
	return edge


static func _build_edges(node_map: Dictionary) -> Array[Dictionary]:
	var edges: Array[Dictionary] = [
		# =====================================================================
		# 1. SOLID CORRIDORS, ARCHWAYS, STAIRS & LADDERS (24 edges)
		# =====================================================================
		_make_edge(node_map, "a_south_forecourt", "a_gatehouse_hall", "solid", true, "South Gatehouse Grand Entry Arch"),
		_make_edge(node_map, "a_gatehouse_hall", "out_south_viaduct_pier", "solid", true, "Gatehouse North Arch onto Viaduct"),
		_make_edge(node_map, "out_south_viaduct_pier", "c_rotunda_floor", "solid", true, "Main Stone Bridge into Orsay Rotunda"),
		_make_edge(node_map, "a_gatehouse_hall", "a_gatehouse_gallery", "solid", true, "Gatehouse West Interior Stair"),
		_make_edge(node_map, "a_gatehouse_gallery", "a_gatehouse_roof", "solid", true, "Gatehouse Signal Turret Stair"),
		_make_edge(node_map, "out_cliff_promenade", "b_cliff_lobby", "solid", true, "West Cliff Promenade Arch into Wing B"),
		_make_edge(node_map, "b_wake_room_302", "b_charred_room_304", "solid", true, "Upper Guest Corridor 302 <-> 304"),
		_make_edge(node_map, "c_rotunda_floor", "out_north_courtyard", "solid", true, "Rotunda North Colonnade Arch"),
		_make_edge(node_map, "c_rotunda_mezzanine", "c_rotunda_dome_walk", "solid", true, "Clerestory Iron Stair to Dome Catwalk"),
		_make_edge(node_map, "d_dining_lower", "d_dining_upper", "solid", true, "Terraced Dining Interior Stair"),
		_make_edge(node_map, "d_dining_upper", "d_terrace_roof", "solid", true, "Mansard Skylight Access Stair"),
		_make_edge(node_map, "out_east_courtyard", "e_clocktower_safe_hub", "solid", true, "Clocktower Base Archway to Safe Hub"),
		_make_edge(node_map, "e_clocktower_safe_hub", "e_archive_vault", "solid", true, "Clocktower Iron Archive Stair"),
		_make_edge(node_map, "e_clocktower_safe_hub", "e_platform_exit_north", "solid", true, "East Transit Concourse to Exit Gate"),
		_make_edge(node_map, "out_rail_trench_west", "f_upper_boiler_west", "solid", true, "Storm-Grate Culvert into West Boiler"),
		_make_edge(node_map, "out_rail_trench_east", "out_east_courtyard", "solid", true, "East Trench Service Stair to Courtyard"),
		_make_edge(node_map, "out_rail_trench_east", "f_upper_lift_pit", "solid", true, "East Trench Maintenance Tunnel to Lift Pit"),
		_make_edge(node_map, "f_upper_pipe_hub", "f_upper_lift_pit", "solid", true, "Riveted East Gas-Pipe Gallery (-6m)"),
		_make_edge(node_map, "f_upper_pipe_hub", "f_upper_north_culvert", "solid", true, "North Drainage Pipe Gallery (-6m)"),
		_make_edge(node_map, "f_upper_boiler_west", "f_upper_north_culvert", "solid", true, "West-North Subterranean Service Pipe (-6m)"),
		_make_edge(node_map, "f_sump_west", "f_sump_east", "solid", true, "Deep Flooded Sump Conduit (-12m)"),
		_make_edge(node_map, "f_sump_east", "f_upper_lift_pit", "solid", true, "East Sump Drainage Ladder (-12m -> -6m)"),
		_make_edge(node_map, "f_sump_west", "f_upper_boiler_west", "solid", true, "West Sump Inspection Ladder (-12m -> -6m)"),
		_make_edge(node_map, "c_rotunda_floor", "f_upper_pipe_hub", "solid", true, "Pendulum Pit Inspection Hatch Ladder"),

		# =====================================================================
		# 2. DIAGONAL RAMPS & OBLIQUE CLIFF BRIDGES (7 edges, 18 deg - 38 deg)
		# =====================================================================
		_make_edge(node_map, "a_gatehouse_hall", "out_cliff_promenade", "diagonal_ramp", true, "SW Cliffside Diagonal Buttress Ramp", {"angle_deg": 21.4}),
		_make_edge(node_map, "a_gatehouse_gallery", "b_cliff_lobby", "diagonal_ramp", true, "Collapsed Oblique Stone Ramp over SW Ravine", {"angle_deg": 32.0}),
		_make_edge(node_map, "b_cliff_lobby", "c_rotunda_floor", "diagonal_ramp", true, "Rotated West Colonnade Ramp into Rotunda", {"angle_deg": 19.4}),
		_make_edge(node_map, "b_cliff_tower_roof", "c_rotunda_dome_walk", "diagonal_ramp", true, "High Diagonal Flying-Buttress Skywalk", {"angle_deg": 24.5}),
		_make_edge(node_map, "d_dining_lower", "out_north_courtyard", "diagonal_ramp", true, "Skewed Terraced Garden Ramp (-14 deg Wing)", {"angle_deg": 22.0}),
		_make_edge(node_map, "d_terrace_roof", "c_rotunda_dome_walk", "diagonal_ramp", true, "Diagonal Mansard Roof Catwalk to Dome", {"angle_deg": 36.0}),
		_make_edge(node_map, "out_east_courtyard", "e_archive_vault", "diagonal_ramp", true, "Exterior Diagonal Iron Ramp up Clocktower Flank", {"angle_deg": 28.0}),

		# =====================================================================
		# 3. CURVED VIADUCTS & SPIRAL TURRET STAIRS (7 edges)
		# =====================================================================
		_make_edge(node_map, "a_gatehouse_roof", "e_archive_vault", "curved_viaduct", true, "Sweeping East Wrought-Iron Curved Viaduct", {"curve_radius": 28.0}),
		_make_edge(node_map, "b_cliff_lobby", "b_wake_room_302", "curved_viaduct", true, "Cliff Wing Lower Spiral Turret Stair", {"curve_radius": 3.2}),
		_make_edge(node_map, "b_charred_room_304", "b_cliff_tower_roof", "curved_viaduct", true, "Cliff Wing Upper Spiral Turret Stair", {"curve_radius": 3.2}),
		_make_edge(node_map, "c_rotunda_floor", "c_rotunda_mezzanine", "curved_viaduct", true, "Curved Belle Epoque Rotunda Drum Stair", {"curve_radius": 9.5}),
		_make_edge(node_map, "e_archive_vault", "e_belfry_clockroom", "curved_viaduct", true, "Clocktower Internal Spiral Belfry Stair", {"curve_radius": 4.0}),
		_make_edge(node_map, "e_belfry_clockroom", "e_spire_overlook", "curved_viaduct", true, "Clocktower Upper Spiral Spire Stair", {"curve_radius": 3.5}),
		_make_edge(node_map, "out_north_courtyard", "e_platform_exit_north", "curved_viaduct", true, "Curved Northern Rail Viaduct Arcade", {"curve_radius": 34.0}),

		# =====================================================================
		# 4. JUMP GAPS (6 edges, gap_len in [1.4, 2.6], |dy| <= 0.7)
		# =====================================================================
		_make_edge(node_map, "c_rotunda_mezzanine", "out_west_ravine_ledge", "jump_gap", true, "Broken Archway Jump across West Chasm", {"gap_len": 2.1}),
		_make_edge(node_map, "b_charred_room_304", "out_west_ravine_ledge", "jump_gap", true, "Charred Timber Beam Jump over Cliff Ravine", {"gap_len": 1.9}),
		_make_edge(node_map, "out_west_ravine_ledge", "d_dining_upper", "jump_gap", true, "Shattered Balustrade Jump to NW Veranda", {"gap_len": 2.3}),
		_make_edge(node_map, "c_rotunda_dome_walk", "e_belfry_clockroom", "jump_gap", true, "High Flying-Buttress Leap to Belfry", {"gap_len": 2.4}),
		_make_edge(node_map, "out_rail_trench_west", "out_rail_trench_east", "jump_gap", true, "Broken Rail Trestle Jump across Sunken Trench", {"gap_len": 2.0}),
		_make_edge(node_map, "f_upper_boiler_west", "f_upper_pipe_hub", "jump_gap", true, "Ruptured Riveted Gas-Pipe Catwalk Jump", {"gap_len": 1.7}),

		# =====================================================================
		# 5. SAFE ONE-WAY DROPS (7 edges, dy in [-6.0, -2.0], bidirectional=false)
		# =====================================================================
		_make_edge(node_map, "a_gatehouse_gallery", "out_south_viaduct_pier", "safe_drop", false, "Gallery Overlook Drop onto Viaduct Apron"),
		_make_edge(node_map, "b_wake_room_302", "out_cliff_promenade", "safe_drop", false, "Room 302 Window Ledge Drop to Cliff Promenade"),
		_make_edge(node_map, "c_rotunda_mezzanine", "out_north_courtyard", "safe_drop", false, "Mezzanine Balcony Drop to North Courtyard"),
		_make_edge(node_map, "d_dining_upper", "out_north_courtyard", "safe_drop", false, "Upper Veranda Drop to Cloister Fountain"),
		_make_edge(node_map, "out_south_viaduct_pier", "out_rail_trench_west", "safe_drop", false, "Viaduct Parapet Drop into Sunken Rail Trench"),
		_make_edge(node_map, "f_upper_pipe_hub", "f_sump_west", "safe_drop", false, "H-Pipe Drop-Hole into Deep West Sump (-12m)"),
		_make_edge(node_map, "f_upper_north_culvert", "f_sump_east", "safe_drop", false, "North Culvert H-Drop-Hole into East Sump (-12m)"),

		# =====================================================================
		# 6. UNLOCKABLE LONG-DISTANCE LOOP-BACK SHORTCUTS (8 edges, all 4 kinds)
		# =====================================================================
		_make_edge(node_map, "c_rotunda_floor", "out_east_courtyard", "unlockable_shortcut", true, "East Wrought-Iron Courtyard Gate", {"shortcut_kind": "one_way_iron_gate", "unlock_from": "out_east_courtyard"}),
		_make_edge(node_map, "a_gatehouse_roof", "c_rotunda_mezzanine", "unlockable_shortcut", true, "Counterweight Drawbridge over Rail Trench", {"shortcut_kind": "counterweight_drawbridge", "unlock_from": "c_rotunda_mezzanine"}),
		_make_edge(node_map, "b_cliff_tower_roof", "out_cliff_promenade", "unlockable_shortcut", true, "Cliff Tower Exterior Kick-Down Ladder", {"shortcut_kind": "kick_down_ladder", "unlock_from": "b_cliff_tower_roof"}),
		_make_edge(node_map, "d_terrace_roof", "d_dining_lower", "unlockable_shortcut", true, "Mansard Roof Kick-Down Service Ladder", {"shortcut_kind": "kick_down_ladder", "unlock_from": "d_terrace_roof"}),
		_make_edge(node_map, "e_clocktower_safe_hub", "e_belfry_clockroom", "unlockable_shortcut", true, "Express Brass Cage Lift (Safe Hub <-> Belfry)", {"shortcut_kind": "call_lift_lever", "unlock_from": "e_belfry_clockroom"}),
		_make_edge(node_map, "e_clocktower_safe_hub", "f_upper_lift_pit", "unlockable_shortcut", true, "Underworks Freight Lift (Safe Hub <-> Lift Pit)", {"shortcut_kind": "call_lift_lever", "unlock_from": "f_upper_lift_pit"}),
		_make_edge(node_map, "out_north_courtyard", "f_upper_north_culvert", "unlockable_shortcut", true, "North Culvert Back-Latched Iron Gate", {"shortcut_kind": "one_way_iron_gate", "unlock_from": "f_upper_north_culvert"}),
		_make_edge(node_map, "e_archive_vault", "e_platform_exit_north", "unlockable_shortcut", true, "Archive Signal-Gantry Drawbridge to Exit", {"shortcut_kind": "counterweight_drawbridge", "unlock_from": "e_archive_vault"}),
	]
	return edges


static func _make_pipe(
	id: String,
	kind: String,
	layer: String,
	pos: Vector3,
	rot_y: float,
	radius: float,
	has_catwalk_top: bool,
	node_id: String
) -> Dictionary:
	return {
		"id": id,
		"kind": kind,
		"layer": layer,
		"pos": pos,
		"rot_y": rot_y,
		"radius": radius,
		"has_catwalk_top": has_catwalk_top,
		"node_id": node_id,
		"bldg_id": "bldg_f_underworks",
	}


static func _build_pipes(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var alt_catwalk: bool = rng.randi_range(0, 1) == 1
	return [
		# Upper Underworks (-6.0m layer)
		_make_pipe("pipe_u_01", "L", "upper_b1", Vector3(-16.0, -4.8, 12.0), 0.0, 0.95, true, "f_upper_boiler_west"),
		_make_pipe("pipe_u_02", "T", "upper_b1", Vector3(-10.0, -4.8, 8.0), 90.0, 1.00, true, "f_upper_boiler_west"),
		_make_pipe("pipe_u_03", "I", "upper_b1", Vector3(-3.0, -4.8, 5.0), 22.0, 0.90, true, "f_upper_pipe_hub"),
		_make_pipe("pipe_u_04", "H", "upper_b1", Vector3(4.0, -4.8, 2.0), 0.0, 1.05, false, "f_upper_pipe_hub"),
		_make_pipe("pipe_u_05", "T", "upper_b1", Vector3(14.0, -4.8, -1.0), 180.0, 0.95, true, "f_upper_pipe_hub"),
		_make_pipe("pipe_u_06", "S", "upper_b1", Vector3(22.0, -4.4, -4.0), 0.0, 0.90, true, "f_upper_lift_pit"),
		_make_pipe("pipe_u_07", "I", "upper_b1", Vector3(28.0, -4.4, -6.0), 90.0, 0.90, alt_catwalk, "f_upper_lift_pit"),
		_make_pipe("pipe_u_08", "H", "upper_b1", Vector3(2.0, -4.8, -14.0), 270.0, 1.00, false, "f_upper_north_culvert"),
		_make_pipe("pipe_u_09", "L", "upper_b1", Vector3(-8.0, -4.8, -12.0), 180.0, 0.92, true, "f_upper_north_culvert"),
		# Lower Sump (-12.0m layer)
		_make_pipe("pipe_l_01", "S", "lower_b2", Vector3(-8.0, -10.8, 8.0), 0.0, 1.10, true, "f_sump_west"),
		_make_pipe("pipe_l_02", "I", "lower_b2", Vector3(0.0, -10.8, 4.0), 18.0, 1.05, true, "f_sump_west"),
		_make_pipe("pipe_l_03", "T", "lower_b2", Vector3(10.0, -10.8, 0.0), 90.0, 1.10, alt_catwalk, "f_sump_east"),
		_make_pipe("pipe_l_04", "L", "lower_b2", Vector3(18.0, -10.8, -2.0), 270.0, 1.05, true, "f_sump_east"),
	]


static func _compute_metrics(
	buildings: Array[Dictionary],
	nodes: Array[Dictionary],
	edges: Array[Dictionary],
	pipes: Array[Dictionary],
	seed_val: int
) -> Dictionary:
	var adj: Dictionary = {}
	var max_rules_per_room: int = 0
	var outdoor_node_count: int = 0
	var indoor_node_count: int = 0

	for n: Dictionary in nodes:
		var nid: String = str(n.get("id", ""))
		adj[nid] = []
		var r_count: int = (n.get("rules", []) as Array).size()
		if r_count > max_rules_per_room:
			max_rules_per_room = r_count
		if bool(n.get("is_outdoor", false)):
			outdoor_node_count += 1
		else:
			indoor_node_count += 1

	var unique_pairs: Dictionary = {}
	var jump_gap_count: int = 0
	var safe_drop_count: int = 0
	var shortcut_count: int = 0
	var non_orthogonal_count: int = 0

	for e: Dictionary in edges:
		var k: String = str(e.get("kind", ""))
		if k == "jump_gap":
			jump_gap_count += 1
		elif k == "safe_drop":
			safe_drop_count += 1
		elif k == "unlockable_shortcut":
			shortcut_count += 1
		if k == "diagonal_ramp" or k == "curved_viaduct" or bool(e.get("non_orthogonal", false)):
			non_orthogonal_count += 1

		var u: String = str(e.get("from", ""))
		var v: String = str(e.get("to", ""))
		if not adj.has(u) or not adj.has(v) or u == v:
			continue
		var pair_key: String = ("%s|%s" % [u, v]) if u < v else ("%s|%s" % [v, u])
		if not unique_pairs.has(pair_key):
			unique_pairs[pair_key] = true
			(adj[u] as Array).append(v)
			(adj[v] as Array).append(u)

	# Connected components via BFS (counting solid, diagonal_ramp, curved_viaduct, jump_gap, safe_drop, unlocked shortcuts)
	var visited: Dictionary = {}
	var components: int = 0
	for n: Dictionary in nodes:
		var start_id: String = str(n.get("id", ""))
		if visited.has(start_id):
			continue
		components += 1
		var queue: Array[String] = [start_id]
		visited[start_id] = true
		while not queue.is_empty():
			var curr: String = queue.pop_front()
			var neighbors: Array = adj.get(curr, []) as Array
			for nxt_v: Variant in neighbors:
				var nxt: String = str(nxt_v)
				if not visited.has(nxt):
					visited[nxt] = true
					queue.append(nxt)

	var v_count: int = nodes.size()
	var e_unique_count: int = unique_pairs.size()
	var cyclomatic_loops: int = e_unique_count - v_count + components

	return {
		"seed": seed_val,
		"building_count": buildings.size(),
		"node_count": v_count,
		"indoor_node_count": indoor_node_count,
		"outdoor_node_count": outdoor_node_count,
		"edge_count": edges.size(),
		"unique_edge_count": e_unique_count,
		"connected_components": components,
		"cyclomatic_loops": cyclomatic_loops,
		"non_orthogonal_count": non_orthogonal_count,
		"jump_gap_count": jump_gap_count,
		"safe_drop_count": safe_drop_count,
		"shortcut_count": shortcut_count,
		"max_rules_per_room": max_rules_per_room,
		"pipe_count": pipes.size(),
	}
