extends RefCounted
class_name CitadelV2Builder
## Citadel V2 Master Zone Assembler (5 Independent Compositional Zones + Portal Streaming).
## Replaces monolithic fake building shells with 5 dedicated, streamable spatial zones
## managed by CitadelV2ZonePortal:
##   1. "zone_exterior"         -> Pure exterior precinct (CitadelV2ExteriorDistrict.build_pure_exterior_precinct)
##                                 + curved viaducts, diagonal cliff ramps, broken jump bridges,
##                                 fallen stone pillars, drawbridges, kick-down ladders & iron gates
##                                 (CitadelV2CurveKit & CitadelV2ShortcutKit)
##   2. "zone_cliff_interior"   -> Dedicated Cliff Wing interior (CitadelV2InteriorCliff.build_cliff_interior)
##   3. "zone_rotunda_interior" -> Dedicated Orsay Rotunda interior & Foucault pendulum
##                                 (CitadelV2InteriorRotunda.build_rotunda_interior)
##   4. "zone_underworks"       -> Underground dual-mode hollow pipe labyrinth
##                                 (CitadelV2HollowPipeKit.build_underworks_labyrinth)
##   5. "zone_temporal_fold"    -> 1900 Non-Euclidean temporal-fold corridor
##                                 (CitadelV2TemporalFold.build_temporal_fold)

const MODULE_DIR := "res://levels/opening_15m_citadel_v2/"
const PATH_GRAPH := MODULE_DIR + "CitadelV2Graph.gd"
const PATH_ZONE_PORTAL := MODULE_DIR + "CitadelV2ZonePortal.gd"
const PATH_EXTERIOR := MODULE_DIR + "CitadelV2ExteriorDistrict.gd"
const PATH_INTERIOR_CLIFF := MODULE_DIR + "CitadelV2InteriorCliff.gd"
const PATH_INTERIOR_ROTUNDA := MODULE_DIR + "CitadelV2InteriorRotunda.gd"
const PATH_HOLLOW_PIPE_KIT := MODULE_DIR + "CitadelV2HollowPipeKit.gd"
const PATH_TEMPORAL_FOLD := MODULE_DIR + "CitadelV2TemporalFold.gd"
const PATH_CURVE_KIT := MODULE_DIR + "CitadelV2CurveKit.gd"
const PATH_SHORTCUT_KIT := MODULE_DIR + "CitadelV2ShortcutKit.gd"

const ZONE_EXTERIOR := "zone_exterior"
const ZONE_CLIFF_INTERIOR := "zone_cliff_interior"
const ZONE_ROTUNDA_INTERIOR := "zone_rotunda_interior"
const ZONE_UNDERWORKS := "zone_underworks"
const ZONE_TEMPORAL_FOLD := "zone_temporal_fold"


static func build_citadel_v2(parent: Node3D, seed_val: int = 1900) -> Dictionary:
	var t_start := Time.get_ticks_msec()

	# Root container
	var root := Node3D.new()
	root.name = "CitadelV2World3D"
	if parent != null:
		parent.add_child(root)

	var lights_root := Node3D.new()
	lights_root.name = "PolarityLights"
	root.add_child(lights_root)

	# 5 Independent Compositional Zone Containers (each owns its local ZoneLights)
	var zone_exterior := _create_zone_container(root, "ZoneExterior", ZONE_EXTERIOR)
	var zone_cliff_interior := _create_zone_container(root, "ZoneCliffInterior", ZONE_CLIFF_INTERIOR)
	var zone_rotunda_interior := _create_zone_container(root, "ZoneRotundaInterior", ZONE_ROTUNDA_INTERIOR)
	var zone_underworks := _create_zone_container(root, "ZoneUnderworks", ZONE_UNDERWORKS)
	var zone_temporal_fold := _create_zone_container(root, "ZoneTemporalFold", ZONE_TEMPORAL_FOLD)

	var zones: Dictionary = {
		ZONE_EXTERIOR: zone_exterior,
		ZONE_CLIFF_INTERIOR: zone_cliff_interior,
		ZONE_ROTUNDA_INTERIOR: zone_rotunda_interior,
		ZONE_UNDERWORKS: zone_underworks,
		ZONE_TEMPORAL_FOLD: zone_temporal_fold,
	}

	var zone_exterior_lights: Node3D = _get_zone_lights(zone_exterior)
	var zone_cliff_lights: Node3D = _get_zone_lights(zone_cliff_interior)
	var zone_rotunda_lights: Node3D = _get_zone_lights(zone_rotunda_interior)
	var zone_underworks_lights: Node3D = _get_zone_lights(zone_underworks)
	var zone_temporal_lights: Node3D = _get_zone_lights(zone_temporal_fold)

	# Load V2 modules dynamically (parallel-safe, zero hard parse dependency on sibling files)
	var loaded_modules: Array[String] = []
	var missing_modules: Array[String] = []

	var graph_mod: Script = _load_module(PATH_GRAPH, "CitadelV2Graph", loaded_modules, missing_modules)
	var portal_mod: Script = _load_module(PATH_ZONE_PORTAL, "CitadelV2ZonePortal", loaded_modules, missing_modules)
	var exterior_mod: Script = _load_module(PATH_EXTERIOR, "CitadelV2ExteriorDistrict", loaded_modules, missing_modules)
	var cliff_mod: Script = _load_module(PATH_INTERIOR_CLIFF, "CitadelV2InteriorCliff", loaded_modules, missing_modules)
	var rotunda_mod: Script = _load_module(PATH_INTERIOR_ROTUNDA, "CitadelV2InteriorRotunda", loaded_modules, missing_modules)
	var pipe_mod: Script = _load_module(PATH_HOLLOW_PIPE_KIT, "CitadelV2HollowPipeKit", loaded_modules, missing_modules)
	var temporal_mod: Script = _load_module(PATH_TEMPORAL_FOLD, "CitadelV2TemporalFold", loaded_modules, missing_modules)
	var curve_mod: Script = _load_module(PATH_CURVE_KIT, "CitadelV2CurveKit", loaded_modules, missing_modules)
	var shortcut_mod: Script = _load_module(PATH_SHORTCUT_KIT, "CitadelV2ShortcutKit", loaded_modules, missing_modules)

	# Instantiate CitadelV2ZonePortal streaming manager
	var portal_mgr: Variant = null
	if portal_mod != null:
		portal_mgr = portal_mod.new()
		if portal_mgr is Node:
			var pm_node: Node = portal_mgr as Node
			pm_node.name = "CitadelV2ZonePortalMgr"
			root.add_child(pm_node)

	# Register all 5 independent zones in portal_mgr
	_register_zone_in_portal_mgr(portal_mgr, ZONE_EXTERIOR, zone_exterior, {
		"title": "1900 外景大都会高架与悬崖广场",
		"is_exterior": true,
		"default_spawn": Vector3(0.0, 0.2, 46.0),
	})
	_register_zone_in_portal_mgr(portal_mgr, ZONE_CLIFF_INTERIOR, zone_cliff_interior, {
		"title": "悬崖暗楼内部（302 暖砖套房 / 304 青焰室）",
		"is_exterior": false,
		"default_spawn": Vector3(0.0, 0.2, 10.0),
	})
	_register_zone_in_portal_mgr(portal_mgr, ZONE_ROTUNDA_INTERIOR, zone_rotunda_interior, {
		"title": "奥赛穹顶中庭内部（11m 傅科摆与金钟）",
		"is_exterior": false,
		"default_spawn": Vector3(0.0, 0.2, 16.0),
	})
	_register_zone_in_portal_mgr(portal_mgr, ZONE_UNDERWORKS, zone_underworks, {
		"title": "地下双层空心管网迷宫（-6m / -11.5m）",
		"is_exterior": false,
		"default_spawn": Vector3(-15.5, -6.0, 0.0),
	})
	_register_zone_in_portal_mgr(portal_mgr, ZONE_TEMPORAL_FOLD, zone_temporal_fold, {
		"title": "1900 时空重叠回廊（非欧几何折跃）",
		"is_exterior": false,
		"default_spawn": Vector3(0.0, 0.2, 14.0),
	})

	var shortcuts: Array[Dictionary] = []
	var cutaway_nodes: Array[Node3D] = []
	var pendulum: Dictionary = {}
	var zone_results: Dictionary = {}

	var metrics: Dictionary = {
		"seed": seed_val,
		"architecture": "5_zone_portal_streaming",
		"zones_count": zones.size(),
		"active_zone": ZONE_EXTERIOR,
		"portal_connections_count": 0,
		"portal_connections_registered": 0,
		"nodes_count": 0,
		"edges_count": 0,
		"diagonal_ramps": 0,
		"curved_viaducts": 0,
		"jump_gaps": 0,
		"fallen_pillars": 0,
		"spiral_stairs": 0,
		"shortcuts_count": 0,
		"shortcut_kinds": {},
		"hollow_pipes_count": 0,
		"lights_count": 0,
		"loaded_modules": loaded_modules,
		"missing_modules": missing_modules,
		"build_time_msec": 0,
	}

	# ------------------------------------------------------------------
	# Stage 1: Macro Spatial Graph (CitadelV2Graph)
	# ------------------------------------------------------------------
	var graph: Dictionary = {}
	if graph_mod != null:
		var graph_res: Variant = _call_first_matching(
			graph_mod,
			["generate", "build_graph"],
			[[seed_val], []]
		)
		if graph_res is Dictionary:
			graph = graph_res as Dictionary

	var nodes_arr: Array = _as_array(graph.get("nodes", []))
	var edges: Array = _as_array(graph.get("edges", []))
	metrics["nodes_count"] = nodes_arr.size()
	metrics["edges_count"] = edges.size()
	if graph.has("metrics") and graph["metrics"] is Dictionary:
		metrics["graph_metrics"] = graph["metrics"]

	# ------------------------------------------------------------------
	# Stage 2: Zone 1 — "zone_exterior"
	#   Pure exterior precinct (NO fake building shells!) + CurveKit & ShortcutKit
	# ------------------------------------------------------------------
	if exterior_mod != null:
		var ext_out: Variant = _call_first_matching(
			exterior_mod,
			["build_pure_exterior_precinct"],
			[
				[zone_exterior, zone_exterior_lights, seed_val],
				[zone_exterior, zone_exterior_lights],
				[zone_exterior, graph, zone_exterior_lights],
				[zone_exterior, seed_val],
				[zone_exterior],
			]
		)
		# Graceful fallback if parallel module upgrade is still in flight
		if ext_out == null:
			ext_out = _call_first_matching(
				exterior_mod,
				["build_exterior_terrain_and_trench"],
				[[zone_exterior, zone_exterior_lights], [zone_exterior]]
			)
		if ext_out is Dictionary:
			zone_results[ZONE_EXTERIOR] = ext_out
			_collect_cutaways_from_dict(cutaway_nodes, ext_out as Dictionary)

	var exterior_curves := Node3D.new()
	exterior_curves.name = "ExteriorCurves"
	zone_exterior.add_child(exterior_curves)

	var exterior_shortcuts := Node3D.new()
	exterior_shortcuts.name = "ExteriorShortcuts"
	zone_exterior.add_child(exterior_shortcuts)

	var jump_gap_idx := 0
	for i in edges.size():
		var edge_raw: Variant = edges[i]
		if not (edge_raw is Dictionary):
			continue
		var edge: Dictionary = edge_raw
		var kind: String = str(edge.get("kind", "")).to_lower().strip_edges()
		var ep: Dictionary = _resolve_edge_endpoints(edge, graph)
		var p_from: Vector3 = ep["from"]
		var p_to: Vector3 = ep["to"]
		var width: float = float(edge.get("width", 2.6))

		match kind:
			"diagonal_ramp":
				if curve_mod != null:
					_build_diagonal_ramp(curve_mod, exterior_curves, edge, p_from, p_to, width)
					metrics["diagonal_ramps"] = int(metrics["diagonal_ramps"]) + 1

			"curved_viaduct":
				if curve_mod != null:
					_build_curved_viaduct(curve_mod, exterior_curves, edge, p_from, p_to, width)
					metrics["curved_viaducts"] = int(metrics["curved_viaducts"]) + 1

			"jump_gap":
				if curve_mod != null:
					if jump_gap_idx % 2 == 1 and _has_any_method(curve_mod, ["build_fallen_pillar_ramp"]):
						_build_fallen_pillar_ramp(curve_mod, exterior_curves, edge, p_from, p_to, width)
						metrics["fallen_pillars"] = int(metrics["fallen_pillars"]) + 1
					else:
						_build_broken_jump_bridge(curve_mod, exterior_curves, edge, p_from, p_to, width)
						metrics["jump_gaps"] = int(metrics["jump_gaps"]) + 1
				jump_gap_idx += 1

			"unlockable_shortcut":
				if shortcut_mod != null:
					var sc_entry: Dictionary = _build_shortcut_edge(
						shortcut_mod, exterior_shortcuts, edge, p_from, p_to, i
					)
					if not sc_entry.is_empty():
						sc_entry["zone_id"] = ZONE_EXTERIOR
						shortcuts.append(sc_entry)
						var sk: String = str(sc_entry.get("shortcut_kind", edge.get("shortcut_kind", "unknown")))
						var sk_counts: Dictionary = metrics["shortcut_kinds"]
						sk_counts[sk] = int(sk_counts.get(sk, 0)) + 1

	# Exterior spiral tower stairs (Clock Tower & Cliff Tower)
	if curve_mod != null:
		var tower_specs: Array[Dictionary] = _collect_spiral_tower_specs(graph)
		for spec: Dictionary in tower_specs:
			var built: Variant = _build_spiral_tower_stair(curve_mod, exterior_curves, spec)
			if built != null:
				metrics["spiral_stairs"] = int(metrics["spiral_stairs"]) + 1

	metrics["shortcuts_count"] = shortcuts.size()

	# ------------------------------------------------------------------
	# Stage 3: Zone 2 — "zone_cliff_interior" (CitadelV2InteriorCliff)
	# ------------------------------------------------------------------
	if cliff_mod != null:
		var cliff_out: Variant = _call_first_matching(
			cliff_mod,
			["build_cliff_interior"],
			[
				[zone_cliff_interior, zone_cliff_lights, seed_val],
				[zone_cliff_interior, zone_cliff_lights],
				[zone_cliff_interior, graph, zone_cliff_lights],
				[zone_cliff_interior, seed_val],
				[zone_cliff_interior],
			]
		)
		if cliff_out is Dictionary:
			var cliff_dict: Dictionary = cliff_out as Dictionary
			zone_results[ZONE_CLIFF_INTERIOR] = cliff_dict
			_collect_shortcuts_from_dict(shortcuts, cliff_dict, ZONE_CLIFF_INTERIOR)

	# ------------------------------------------------------------------
	# Stage 4: Zone 3 — "zone_rotunda_interior" (CitadelV2InteriorRotunda)
	# ------------------------------------------------------------------
	if rotunda_mod != null:
		var rotunda_out: Variant = _call_first_matching(
			rotunda_mod,
			["build_rotunda_interior"],
			[
				[zone_rotunda_interior, zone_rotunda_lights, seed_val],
				[zone_rotunda_interior, zone_rotunda_lights],
				[zone_rotunda_interior, zone_rotunda_lights, Vector3.ZERO],
				[zone_rotunda_interior, graph, zone_rotunda_lights],
				[zone_rotunda_interior, seed_val],
				[zone_rotunda_interior],
			]
		)
		if rotunda_out is Dictionary:
			var rotunda_dict: Dictionary = rotunda_out as Dictionary
			zone_results[ZONE_ROTUNDA_INTERIOR] = rotunda_dict
			pendulum = _extract_pendulum_from_dict(rotunda_dict)
			_collect_shortcuts_from_dict(shortcuts, rotunda_dict, ZONE_ROTUNDA_INTERIOR)

	if pendulum.is_empty():
		var found_pivot: Node = zone_rotunda_interior.find_child("FoucaultPendulumPivot", true, false)
		if found_pivot is Node3D:
			pendulum = {"pivot": found_pivot as Node3D}

	# ------------------------------------------------------------------
	# Stage 5: Zone 4 — "zone_underworks" (CitadelV2HollowPipeKit)
	# ------------------------------------------------------------------
	if pipe_mod != null:
		var pipe_res: Dictionary = _build_hollow_pipe_network(
			pipe_mod, zone_underworks, graph, zone_underworks_lights, seed_val
		)
		zone_results[ZONE_UNDERWORKS] = pipe_res
		_collect_cutaways_from_dict(cutaway_nodes, pipe_res)
		_collect_shortcuts_from_dict(shortcuts, pipe_res, ZONE_UNDERWORKS)
		if pipe_res.has("pipe_count"):
			metrics["hollow_pipes_count"] = int(pipe_res["pipe_count"])
		else:
			metrics["hollow_pipes_count"] = _extract_pipe_list(graph).size()

	# ------------------------------------------------------------------
	# Stage 6: Zone 5 — "zone_temporal_fold" (CitadelV2TemporalFold)
	# ------------------------------------------------------------------
	if temporal_mod != null:
		var fold_out: Variant = _call_first_matching(
			temporal_mod,
			["build_temporal_fold"],
			[
				[zone_temporal_fold, zone_temporal_lights, seed_val],
				[zone_temporal_fold, zone_temporal_lights],
				[zone_temporal_fold, graph, zone_temporal_lights],
				[zone_temporal_fold, seed_val],
				[zone_temporal_fold],
			]
		)
		if fold_out is Dictionary:
			var fold_dict: Dictionary = fold_out as Dictionary
			zone_results[ZONE_TEMPORAL_FOLD] = fold_dict
			_collect_shortcuts_from_dict(shortcuts, fold_dict, ZONE_TEMPORAL_FOLD)

	# ------------------------------------------------------------------
	# Stage 7: Register Cross-Zone & Temporal-Fold Portals (10 connections >= 8)
	#          and Activate Default Starting Zone ("zone_exterior")
	# ------------------------------------------------------------------
	var portal_specs: Array[Dictionary] = _build_portal_definitions()
	var registered_portals := 0
	for pspec: Dictionary in portal_specs:
		if _register_portal_in_portal_mgr(portal_mgr, pspec):
			registered_portals += 1

	metrics["portal_connections_count"] = portal_specs.size()
	metrics["portal_connections_registered"] = registered_portals

	var activated: bool = _activate_zone_in_portal_mgr(portal_mgr, ZONE_CLIFF_INTERIOR)
	if not activated:
		_apply_fallback_zone_visibility(zones, ZONE_EXTERIOR)

	# Final metrics aggregation
	metrics["shortcuts_count"] = shortcuts.size()
	metrics["lights_count"] = _count_lights(root)
	metrics["build_time_msec"] = Time.get_ticks_msec() - t_start

	return {
		"root": root,
		"graph": graph,
		"portal_mgr": portal_mgr,
		"zones": zones,
		"portals": portal_specs,
		"pendulum": pendulum,
		"shortcuts": shortcuts,
		"cutaway_nodes": cutaway_nodes,
		"lights_root": lights_root,
		"metrics": metrics,
	}


# ==============================================================================
# Public Shortcut Unlock Controller (Preserved API)
# ==============================================================================

static func unlock_shortcut_by_id(build_res: Dictionary, shortcut_id: String) -> bool:
	if build_res.is_empty() or shortcut_id.is_empty():
		return false

	var shortcuts_var: Variant = build_res.get("shortcuts", [])
	var target_entry: Dictionary = _find_shortcut_entry(shortcuts_var, shortcut_id)
	if target_entry.is_empty():
		return false

	if bool(target_entry.get("unlocked", false)):
		return true

	# Prefer delegating to CitadelV2ShortcutKit.unlock_shortcut(entry)
	var loaded_tmp: Array[String] = []
	var missing_tmp: Array[String] = []
	var shortcut_mod: Script = _load_module(PATH_SHORTCUT_KIT, "CitadelV2ShortcutKit", loaded_tmp, missing_tmp)
	if shortcut_mod != null:
		_call_first_matching(shortcut_mod, ["unlock_shortcut"], [[target_entry]])
		if bool(target_entry.get("unlocked", false)):
			return true

	# Fallback mechanical unlock if ShortcutKit did not flip the flag
	var blocker: Variant = target_entry.get("blocker", null)
	if blocker is StaticBody3D:
		var sb: StaticBody3D = blocker as StaticBody3D
		sb.collision_layer = 0
		sb.collision_mask = 0
		sb.visible = false
	var moving_part: Variant = target_entry.get("moving_part", null)
	if moving_part is Node3D:
		var mp: Node3D = moving_part as Node3D
		var kind_str: String = str(target_entry.get("kind", target_entry.get("shortcut_kind", ""))).to_lower()
		if kind_str.contains("gate"):
			mp.rotation_degrees.y = 95.0
		elif kind_str.contains("drawbridge"):
			mp.rotation_degrees.x = 0.0
	var walkable: Variant = target_entry.get("walkable_body", null)
	if walkable is StaticBody3D:
		var wb: StaticBody3D = walkable as StaticBody3D
		wb.collision_layer = 1
		wb.collision_mask = 1
		wb.visible = true

	target_entry["unlocked"] = true
	return true


static func _find_shortcut_entry(shortcuts_var: Variant, shortcut_id: String) -> Dictionary:
	var needle: String = shortcut_id.to_lower().strip_edges()
	var list: Array = []
	if shortcuts_var is Dictionary:
		var sd: Dictionary = shortcuts_var as Dictionary
		if sd.has(shortcut_id) and sd[shortcut_id] is Dictionary:
			return sd[shortcut_id] as Dictionary
		for k in sd:
			if sd[k] is Dictionary:
				list.append(sd[k])
	elif shortcuts_var is Array:
		list = shortcuts_var as Array

	# Pass 1: exact ID match
	for item in list:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		if str(d.get("id", "")).to_lower() == needle:
			return d

	# Pass 2: exact shortcut_kind / kind / alias match (e.g. "counterweight_drawbridge", "one_way_iron_gate")
	for item in list:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var sk: String = str(d.get("shortcut_kind", d.get("kind", ""))).to_lower()
		if sk == needle and not bool(d.get("unlocked", false)):
			return d

	# Pass 3: substring match (e.g. "rooftop_kick_ladder" -> "kick_down_ladder")
	for item in list:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var sk: String = str(d.get("shortcut_kind", d.get("kind", ""))).to_lower()
		var lbl: String = str(d.get("label", "")).to_lower()
		if (needle.contains("ladder") and sk.contains("ladder")) \
			or (needle.contains("drawbridge") and sk.contains("drawbridge")) \
			or (needle.contains("gate") and sk.contains("gate")) \
			or (needle.contains("lift") and sk.contains("lift")) \
			or lbl.contains(needle):
			if not bool(d.get("unlocked", false)):
				return d

	return {}


# ==============================================================================
# Zone Containers & Portal Definitions (10 Cross-Zone / Temporal-Fold Portals)
# ==============================================================================

static func _create_zone_container(parent: Node3D, node_name: String, zone_id: String) -> Node3D:
	var zone_node := Node3D.new()
	zone_node.name = node_name
	zone_node.set_meta("zone_id", zone_id)
	parent.add_child(zone_node)

	var z_lights := Node3D.new()
	z_lights.name = "ZoneLights"
	zone_node.add_child(z_lights)
	return zone_node


static func _get_zone_lights(zone_node: Node3D) -> Node3D:
	var existing: Node = zone_node.get_node_or_null("ZoneLights")
	if existing is Node3D:
		return existing as Node3D
	return zone_node


## Endpoint coordinates are snapped onto real walkable floor of each destination zone (verified
## with the physics lattice in tools/playtest/citadel_v2_query.gd); do not move them without re-running it.
static func _build_portal_definitions() -> Array[Dictionary]:
	return [
		# 1. Exterior Cliff Gate -> Cliff Interior Lobby
		{
			"id": "portal_ext_to_cliff_main",
			"from_zone": ZONE_EXTERIOR,
			"to_zone": ZONE_CLIFF_INTERIOR,
			"from_pos": Vector3(-34.0, 5.5, 14.4),
			"to_pos": Vector3(0.0, 0.0, 5.2),
			"from_yaw": 18.0,
			"to_yaw": 0.0,
			"bidirectional": true,
			"kind": "doorway",
			"is_temporal_fold": false,
			"label": "室外悬崖门 → 悬崖暗楼大堂",
		},
		# 2. Exterior Grand Viaduct Portal -> Orsay Rotunda Main Hall
		{
			"id": "portal_ext_to_rotunda_grand",
			"from_zone": ZONE_EXTERIOR,
			"to_zone": ZONE_ROTUNDA_INTERIOR,
			"from_pos": Vector3(0.0, 0.08, 14.0),
			"to_pos": Vector3(0.0, 0.0, 12.8),
			"from_yaw": 0.0,
			"to_yaw": 0.0,
			"bidirectional": true,
			"kind": "doorway",
			"is_temporal_fold": false,
			"label": "高架石桥正门 → 奥赛穹顶中庭一层",
		},
		# 3. Exterior West Rail Trench Culvert -> Underworks West Trunk
		{
			"id": "portal_ext_trench_to_underworks",
			"from_zone": ZONE_EXTERIOR,
			"to_zone": ZONE_UNDERWORKS,
			"from_pos": Vector3(-16.0, 0.0, 22.0),
			"to_pos": Vector3(-15.6, -7.04, 0.0),
			"from_yaw": 0.0,
			"to_yaw": 90.0,
			"bidirectional": true,
			"kind": "hatch",
			"is_temporal_fold": false,
			"label": "西侧铁轨深沟泄洪铁栅 → 地下空心管网西干管",
		},
		# 4. Cliff Interior F2 Gallery -> Orsay Rotunda F2 Mezzanine
		{
			"id": "portal_cliff_f2_to_rotunda_mezz",
			"from_zone": ZONE_CLIFF_INTERIOR,
			"to_zone": ZONE_ROTUNDA_INTERIOR,
			"from_pos": Vector3(8.8, 5.82, 0.0),
			"to_pos": Vector3(-11.2, 2.0, 0.0),
			"from_yaw": -90.0,
			"to_yaw": -90.0,
			"bidirectional": true,
			"kind": "doorway",
			"is_temporal_fold": false,
			"label": "悬崖暗楼二层挑廊门 → 奥赛穹顶中庭二层回廊",
		},
		# 5. Cliff Room 302 Secret Door -> Temporal Fold Corridor
		{
			"id": "portal_cliff_302_to_temporal_fold",
			"from_zone": ZONE_CLIFF_INTERIOR,
			"to_zone": ZONE_TEMPORAL_FOLD,
			"from_pos": Vector3(-6.8, 3.07, -3.6),
			"to_pos": Vector3(0.0, 0.0, 14.0),
			"from_yaw": 180.0,
			"to_yaw": 0.0,
			"bidirectional": true,
			"kind": "temporal_fold",
			"is_temporal_fold": true,
			"label": "302 暖砖套房暗门 → 1900 时空重叠回廊",
		},
		# 6. Cliff Interior Roof Access -> Exterior Cliff Tower Terrace
		{
			"id": "portal_cliff_roof_to_ext_promenade",
			"from_zone": ZONE_CLIFF_INTERIOR,
			"to_zone": ZONE_EXTERIOR,
			"from_pos": Vector3(0.0, 10.78, -8.4),
			"to_pos": Vector3(-34.0, 15.06, 4.0),
			"from_yaw": 0.0,
			"to_yaw": 18.0,
			"bidirectional": true,
			"kind": "doorway",
			"is_temporal_fold": false,
			"label": "悬崖暗楼天台铁门 → 室外悬崖塔楼屋顶平台",
		},
		# 7. Orsay Rotunda East Lift Shaft -> Underworks East Trunk
		{
			"id": "portal_rotunda_lift_to_underworks",
			"from_zone": ZONE_ROTUNDA_INTERIOR,
			"to_zone": ZONE_UNDERWORKS,
			"from_pos": Vector3(10.8, 0.0, -4.0),
			"to_pos": Vector3(10.8, -7.04, 0.0),
			"from_yaw": 90.0,
			"to_yaw": -90.0,
			"bidirectional": true,
			"kind": "lift_shaft",
			"is_temporal_fold": false,
			"label": "奥赛中庭电梯井 → 地下空心管网东干管",
		},
		# 8. Orsay Rotunda Foucault Pendulum Pit -> Underworks Central T-Junction
		{
			"id": "portal_rotunda_pendulum_pit_to_underworks",
			"from_zone": ZONE_ROTUNDA_INTERIOR,
			"to_zone": ZONE_UNDERWORKS,
			"from_pos": Vector3(0.0, 0.06, -2.4),
			"to_pos": Vector3(0.0, -7.04, 1.6),
			"from_yaw": 180.0,
			"to_yaw": 0.0,
			"bidirectional": true,
			"kind": "hatch",
			"is_temporal_fold": false,
			"label": "傅科摆地坑检修盖板 → 地下管网中央三通井",
		},
		# 9. Underworks Deep Sump Rift -> Temporal Fold Inverted Belfry
		{
			"id": "portal_underworks_to_temporal_fold",
			"from_zone": ZONE_UNDERWORKS,
			"to_zone": ZONE_TEMPORAL_FOLD,
			"from_pos": Vector3(0.0, -12.54, -11.2),
			"to_pos": Vector3(3.6, 0.0, -12.0),  # beside the corridor line: the dome door (0, -16.4) must not walk through this trigger
			"from_yaw": 180.0,
			"to_yaw": 0.0,
			"bidirectional": true,
			"kind": "temporal_fold",
			"is_temporal_fold": true,
			"label": "地下二层蓄水暗渠裂隙 → 时空重叠倒悬钟室",
		},
		# 10. Temporal Fold End Clock Door -> Orsay Rotunda High Clerestory Catwalk
		{
			"id": "portal_temporal_fold_to_rotunda_dome",
			"from_zone": ZONE_TEMPORAL_FOLD,
			"to_zone": ZONE_ROTUNDA_INTERIOR,
			"from_pos": Vector3(0.0, 0.12, -16.4),
			"to_pos": Vector3(0.0, 13.5, -10.0),
			"from_yaw": 0.0,
			"to_yaw": 180.0,
			"bidirectional": true,
			"kind": "temporal_fold",
			"is_temporal_fold": true,
			"label": "时空重叠回廊尽头金钟门 → 奥赛穹顶高层天桥",
		},
	]


# ==============================================================================
# CitadelV2ZonePortal Reflection-Safe Integration Helpers
# ==============================================================================

static func _register_zone_in_portal_mgr(
	portal_mgr: Variant,
	zone_id: String,
	zone_node: Node3D,
	meta: Dictionary
) -> bool:
	if portal_mgr == null or not (portal_mgr is Object):
		return false
	var obj: Object = portal_mgr as Object
	return _call_instance_first_matching(
		obj,
		["register_zone", "add_zone", "set_zone"],
		[
			[zone_id, zone_node, meta],
			[zone_id, zone_node],
		]
	) != null


static func _register_portal_in_portal_mgr(portal_mgr: Variant, spec: Dictionary) -> bool:
	if portal_mgr == null or not (portal_mgr is Object):
		return false
	var obj: Object = portal_mgr as Object
	var pid: String = str(spec.get("id", "portal"))
	var from_zone: String = str(spec.get("from_zone", ""))
	var to_zone: String = str(spec.get("to_zone", ""))
	var from_pos: Vector3 = spec.get("from_pos", Vector3.ZERO) as Vector3
	var to_pos: Vector3 = spec.get("to_pos", Vector3.ZERO) as Vector3
	var to_yaw: float = float(spec.get("to_yaw", 0.0))
	var bidir: bool = bool(spec.get("bidirectional", true))
	var label: String = str(spec.get("label", pid))

	var method_names: Array[String] = ["register_portal", "add_portal", "connect_zones", "add_connection"]
	var m_info: Dictionary = _find_instance_method(obj, method_names)
	if m_info.is_empty():
		return false

	var mname: String = str(m_info.get("name", ""))
	var params: Array = m_info.get("args", [])
	var defaults: Array = m_info.get("default_args", [])
	var max_arity: int = params.size()
	var min_arity: int = maxi(0, max_arity - defaults.size())

	# Case A: single Dictionary spec signature — e.g. register_portal(spec: Dictionary)
	if max_arity == 1:
		var p0_type: int = int((params[0] as Dictionary).get("type", TYPE_NIL))
		if p0_type == TYPE_DICTIONARY or p0_type == TYPE_NIL:
			obj.call(mname, spec)
			return true

	# Case B: parameter-name-guided positional argument assembly
	var built_args: Array = []
	for idx in max_arity:
		var pinfo: Dictionary = params[idx] as Dictionary
		var pname: String = str(pinfo.get("name", "")).to_lower()
		var ptype: int = int(pinfo.get("type", TYPE_NIL))
		if ptype == TYPE_DICTIONARY:
			built_args.append(spec)
		elif ptype == TYPE_VECTOR3:
			if pname.contains("to") or pname.contains("dst") or pname.contains("dest") or pname.contains("target") or pname.contains("spawn") or pname.contains("exit"):
				built_args.append(to_pos)
			else:
				built_args.append(from_pos)
		elif ptype == TYPE_BOOL:
			if pname.contains("temporal") or pname.contains("fold") or pname.contains("euclid"):
				built_args.append(bool(spec.get("is_temporal_fold", false)))
			else:
				built_args.append(bidir)
		elif ptype == TYPE_FLOAT or ptype == TYPE_INT:
			if pname.contains("from") or pname.contains("src"):
				built_args.append(float(spec.get("from_yaw", 0.0)))
			else:
				built_args.append(to_yaw)
		else:
			# String or Variant
			if pname == "id" or pname.contains("portal_id") or pname.contains("name"):
				built_args.append(pid)
			elif pname.contains("from") or pname.contains("src") or pname.contains("source"):
				built_args.append(from_zone)
			elif pname.contains("to") or pname.contains("dst") or pname.contains("dest") or pname.contains("target"):
				built_args.append(to_zone)
			elif pname.contains("label") or pname.contains("title") or pname.contains("desc"):
				built_args.append(label)
			elif pname.contains("kind") or pname.contains("type"):
				built_args.append(str(spec.get("kind", "doorway")))
			else:
				built_args.append(pid)

	if built_args.size() >= min_arity and built_args.size() <= max_arity and _args_match_param_types(built_args, params):
		obj.callv(mname, built_args)
		return true

	# Case C: ordered fallback candidates
	var fallback_cands: Array = [
		[spec],
		[pid, from_zone, from_pos, to_zone, to_pos, to_yaw, bidir, label],
		[pid, from_zone, from_pos, to_zone, to_pos, to_yaw, bidir],
		[pid, from_zone, from_pos, to_zone, to_pos, label],
		[pid, from_zone, from_pos, to_zone, to_pos],
		[from_zone, to_zone, from_pos, to_pos, pid],
		[from_zone, to_zone, from_pos, to_pos],
	]
	for cand_raw in fallback_cands:
		var cand: Array = cand_raw as Array
		if cand.size() >= min_arity and cand.size() <= max_arity and _args_match_param_types(cand, params):
			obj.callv(mname, cand)
			return true

	return false


static func _activate_zone_in_portal_mgr(portal_mgr: Variant, zone_id: String) -> bool:
	if portal_mgr == null or not (portal_mgr is Object):
		return false
	var obj: Object = portal_mgr as Object
	var m_info: Dictionary = _find_instance_method(
		obj,
		["activate_zone", "set_active_zone", "switch_zone", "enter_zone", "show_zone"]
	)
	if m_info.is_empty():
		return false
	var mname: String = str(m_info.get("name", ""))
	var params: Array = m_info.get("args", [])
	var defaults: Array = m_info.get("default_args", [])
	var max_arity: int = params.size()
	var min_arity: int = maxi(0, max_arity - defaults.size())
	for cand_raw in [[zone_id], [zone_id, true]]:
		var cand: Array = cand_raw as Array
		if cand.size() >= min_arity and cand.size() <= max_arity and _args_match_param_types(cand, params):
			obj.callv(mname, cand)
			return true
	return false


static func _apply_fallback_zone_visibility(zones: Dictionary, active_zone_id: String) -> void:
	for zid_raw in zones:
		var zid: String = str(zid_raw)
		var znode: Variant = zones[zid_raw]
		if znode is Node3D:
			var n3: Node3D = znode as Node3D
			var is_active: bool = (zid == active_zone_id)
			n3.visible = is_active
			n3.process_mode = Node.PROCESS_MODE_INHERIT if is_active else Node.PROCESS_MODE_DISABLED


# ==============================================================================
# CurveKit Dispatch Helpers (Exterior Non-Orthogonal Traversal)
# ==============================================================================

static func _build_diagonal_ramp(curve_mod: Script, parent: Node3D, edge: Dictionary, p_from: Vector3, p_to: Vector3, width: float) -> Variant:
	var ramp_w: float = float(edge.get("width", clampf(width, 2.2, 3.2)))
	return _call_first_matching(
		curve_mod,
		["build_diagonal_cliff_ramp"],
		[
			[parent, p_from, p_to, ramp_w],
			[parent, p_from, p_to],
			[parent, edge],
		]
	)


static func _build_curved_viaduct(curve_mod: Script, parent: Node3D, edge: Dictionary, p_from: Vector3, p_to: Vector3, width: float) -> Variant:
	var chord_len: float = p_from.distance_to(p_to)
	var arc_height: float = float(edge.get("arc_height", clampf(chord_len * 0.08, 1.2, 3.2)))
	var bend_offset: float = float(edge.get("bend_offset", clampf(chord_len * 0.16, 2.2, 6.5)))
	var segments: int = int(edge.get("segments", clampi(int(round(chord_len / 2.6)), 8, 18)))
	return _call_first_matching(
		curve_mod,
		["build_curved_arc_bridge"],
		[
			[parent, p_from, p_to, arc_height, bend_offset, width, segments],
			[parent, p_from, p_to, arc_height, bend_offset, width],
			[parent, p_from, p_to, width],
			[parent, p_from, p_to],
			[parent, edge],
		]
	)


static func _build_broken_jump_bridge(curve_mod: Script, parent: Node3D, edge: Dictionary, p_from: Vector3, p_to: Vector3, width: float) -> Variant:
	var gap_len: float = float(edge.get("gap_len", edge.get("gap_length", 2.0)))
	var bridge_w: float = float(edge.get("width", clampf(width, 2.2, 3.0)))
	return _call_first_matching(
		curve_mod,
		["build_broken_jump_bridge"],
		[
			[parent, p_from, p_to, gap_len, bridge_w],
			[parent, p_from, p_to, gap_len],
			[parent, p_from, p_to],
			[parent, edge],
		]
	)


static func _build_fallen_pillar_ramp(curve_mod: Script, parent: Node3D, edge: Dictionary, p_from: Vector3, p_to: Vector3, _width: float) -> Variant:
	var radius: float = float(edge.get("radius", 0.72))
	return _call_first_matching(
		curve_mod,
		["build_fallen_pillar_ramp"],
		[
			[parent, p_from, p_to, radius],
			[parent, p_from, p_to],
			[parent, edge],
		]
	)


static func _build_spiral_tower_stair(curve_mod: Script, parent: Node3D, spec: Dictionary) -> Variant:
	var center: Vector3 = spec.get("center", Vector3.ZERO) as Vector3
	var y_bot: float = float(spec.get("y_bot", spec.get("y_bottom", center.y)))
	var y_top: float = float(spec.get("y_top", y_bot + float(spec.get("height", 12.0))))
	var radius: float = float(spec.get("radius", 2.6))
	var turns: float = float(spec.get("turns", 1.75))
	return _call_first_matching(
		curve_mod,
		["build_spiral_tower_stair"],
		[
			[parent, center, y_bot, y_top, radius, turns],
			[parent, center, y_bot, y_top, radius],
			[parent, center, y_bot, y_top],
			[parent, spec],
		]
	)


# ==============================================================================
# ShortcutKit Dispatch Helpers (4 Unlockable Shortcut Archetypes)
# ==============================================================================

static func _build_shortcut_edge(
	shortcut_mod: Script,
	parent: Node3D,
	edge: Dictionary,
	p_from: Vector3,
	p_to: Vector3,
	edge_index: int
) -> Dictionary:
	var sk: String = str(edge.get("shortcut_kind", edge.get("subtype", "one_way_iron_gate"))).to_lower().strip_edges()
	var sc_id: String = str(edge.get("id", "sc_%02d_%s" % [edge_index, sk]))
	var mid_pos: Vector3 = (p_from + p_to) * 0.5
	var dir_xz := Vector3(p_to.x - p_from.x, 0.0, p_to.z - p_from.z)
	var yaw_deg: float = rad_to_deg(atan2(dir_xz.x, dir_xz.z)) if dir_xz.length_squared() > 0.001 else float(edge.get("yaw_deg", 0.0))
	var width: float = float(edge.get("width", 2.6))

	var method_candidates: Array[String] = []
	var arg_candidates: Array = []

	if sk.contains("gate") or sk.contains("door") or sk.contains("iron"):
		method_candidates = ["build_one_way_iron_gate", "build_one_way_gate"]
		arg_candidates = [
			[parent, mid_pos, yaw_deg, sc_id],
			[parent, mid_pos, yaw_deg],
			[parent, edge],
		]
	elif sk.contains("drawbridge") or sk.contains("bridge") or sk.contains("counterweight"):
		var span_len: float = clampf(dir_xz.length(), 4.0, 14.0)
		method_candidates = ["build_counterweight_drawbridge", "build_drawbridge"]
		arg_candidates = [
			[parent, p_from, yaw_deg, span_len, width, sc_id],
			[parent, p_from, yaw_deg, span_len, width],
			[parent, p_from, p_to, width, sc_id],
			[parent, edge],
		]
	elif sk.contains("ladder") or sk.contains("kick") or sk.contains("fold"):
		var top_pos: Vector3 = p_from if p_from.y >= p_to.y else p_to
		var bot_pos: Vector3 = p_to if p_from.y >= p_to.y else p_from
		var drop_h: float = maxf(2.5, top_pos.y - bot_pos.y)
		method_candidates = ["build_kick_down_ladder", "build_kick_ladder"]
		arg_candidates = [
			[parent, top_pos, yaw_deg, drop_h, sc_id],
			[parent, top_pos, yaw_deg, drop_h],
			[parent, top_pos, bot_pos, sc_id],
			[parent, edge],
		]
	elif sk.contains("lift") or sk.contains("elevator") or sk.contains("hoist"):
		var y_min: float = minf(p_from.y, p_to.y)
		var y_max: float = maxf(p_from.y, p_to.y)
		var shaft_pos := Vector3(mid_pos.x, 0.0, mid_pos.z)
		method_candidates = ["build_shortcut_lift_call", "build_vertical_lift", "build_lift_shortcut"]
		arg_candidates = [
			[parent, shaft_pos, y_min, y_max, sc_id],
			[parent, shaft_pos, y_min, y_max],
			[parent, p_from, p_to, sc_id],
			[parent, edge],
		]
	else:
		method_candidates = ["build_one_way_iron_gate", "build_shortcut"]
		arg_candidates = [
			[parent, mid_pos, yaw_deg, sc_id],
			[parent, edge],
		]

	var res: Variant = _call_first_matching(shortcut_mod, method_candidates, arg_candidates)
	if res is Dictionary:
		var out_dict: Dictionary = (res as Dictionary).duplicate()
		if not out_dict.has("id"):
			out_dict["id"] = sc_id
		if not out_dict.has("shortcut_kind"):
			out_dict["shortcut_kind"] = sk
		out_dict["from"] = p_from
		out_dict["to"] = p_to
		if edge.has("unlock_from"):
			out_dict["unlock_from"] = str(edge["unlock_from"])
		if edge.has("label"):
			out_dict["label"] = str(edge["label"])
		return out_dict
	elif res is Node3D:
		return {
			"id": sc_id,
			"shortcut_kind": sk,
			"node": res,
			"from": p_from,
			"to": p_to,
			"unlocked": false,
		}

	return {}


# ==============================================================================
# Underground Dual-Mode Hollow Pipe Network Helper
# ==============================================================================

static func _build_hollow_pipe_network(
	pipe_mod: Script,
	pipes_root: Node3D,
	graph: Dictionary,
	lights_root: Node3D,
	seed_val: int
) -> Dictionary:
	var net_out: Variant = _call_first_matching(
		pipe_mod,
		["build_underworks_labyrinth", "build_hollow_pipe_network", "build_pipe_network", "build"],
		[
			[pipes_root, lights_root, seed_val],
			[pipes_root, lights_root],
			[pipes_root, graph, lights_root],
			[pipes_root, graph],
			[pipes_root],
		]
	)
	if net_out is Dictionary:
		return net_out as Dictionary

	var pipe_list: Array = _extract_pipe_list(graph)
	var built_count := 0
	for p_raw in pipe_list:
		if not (p_raw is Dictionary):
			continue
		var p: Dictionary = p_raw
		var p0: Vector3 = _vec3_from_any(p.get("from", p.get("start", Vector3.ZERO)))
		var p1: Vector3 = _vec3_from_any(p.get("to", p.get("end", Vector3.ZERO)))
		var radius: float = float(p.get("radius", 1.15))
		var with_catwalk: bool = bool(p.get("with_catwalk", true))
		var open_hatch: bool = bool(p.get("open_top_hatch", false))
		var seg_out: Variant = _call_first_matching(
			pipe_mod,
			["build_hollow_pipe_segment", "build_hollow_pipe"],
			[
				[pipes_root, p0, p1, radius, with_catwalk, open_hatch],
				[pipes_root, p0, p1, radius],
				[pipes_root, p0, p1],
			]
		)
		if seg_out != null:
			built_count += 1

	return {"pipe_count": built_count}


# ==============================================================================
# Graph, Pendulum & Shortcut Extraction Helpers
# ==============================================================================

static func _extract_pendulum_from_dict(res: Dictionary) -> Dictionary:
	if res.has("pendulum"):
		var pv: Variant = res["pendulum"]
		if pv is Dictionary:
			return pv as Dictionary
		if pv is Node3D:
			return {"pivot": pv as Node3D}
	for k: String in ["pendulum_pivot", "pivot", "bob_pivot", "arm_pivot"]:
		if res.has(k) and res[k] is Node3D:
			return {"pivot": res[k] as Node3D}
	return {}


static func _collect_shortcuts_from_dict(shortcuts: Array[Dictionary], res: Dictionary, zone_id: String) -> void:
	if not res.has("shortcuts"):
		return
	var sv: Variant = res["shortcuts"]
	if sv is Array:
		for item in (sv as Array):
			if item is Dictionary:
				var d: Dictionary = (item as Dictionary).duplicate()
				if not d.has("zone_id"):
					d["zone_id"] = zone_id
				shortcuts.append(d)
	elif sv is Dictionary:
		var sd: Dictionary = sv as Dictionary
		for k in sd:
			if sd[k] is Dictionary:
				var d: Dictionary = (sd[k] as Dictionary).duplicate()
				if not d.has("id"):
					d["id"] = str(k)
				if not d.has("zone_id"):
					d["zone_id"] = zone_id
				shortcuts.append(d)


static func _resolve_edge_endpoints(edge: Dictionary, graph: Dictionary) -> Dictionary:
	var p_from: Vector3 = Vector3.ZERO
	var p_to: Vector3 = Vector3.ZERO

	if edge.has("from_pos"):
		p_from = _vec3_from_any(edge["from_pos"])
	elif edge.has("start_pos"):
		p_from = _vec3_from_any(edge["start_pos"])
	elif edge.has("start"):
		p_from = _resolve_node_or_vec3(edge["start"], graph)
	elif edge.has("from"):
		p_from = _resolve_node_or_vec3(edge["from"], graph)

	if edge.has("to_pos"):
		p_to = _vec3_from_any(edge["to_pos"])
	elif edge.has("end_pos"):
		p_to = _vec3_from_any(edge["end_pos"])
	elif edge.has("end"):
		p_to = _resolve_node_or_vec3(edge["end"], graph)
	elif edge.has("to"):
		p_to = _resolve_node_or_vec3(edge["to"], graph)

	return {"from": p_from, "to": p_to}


static func _resolve_node_or_vec3(val: Variant, graph: Dictionary) -> Vector3:
	if val is Vector3:
		return val
	if val is Array and (val as Array).size() >= 3:
		var a: Array = val
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if val is Dictionary:
		var d: Dictionary = val
		return _vec3_from_any(d.get("pos", d.get("world_pos", d.get("center", Vector3.ZERO))))

	var key_str := str(val)
	var nodes_val: Variant = graph.get("nodes", [])
	if nodes_val is Dictionary:
		var nd: Dictionary = nodes_val
		if nd.has(val):
			return _extract_pos_from_record(nd[val])
		if nd.has(key_str):
			return _extract_pos_from_record(nd[key_str])
	elif nodes_val is Array:
		for item in (nodes_val as Array):
			if item is Dictionary and str((item as Dictionary).get("id", "")) == key_str:
				return _extract_pos_from_record(item)

	var bld_val: Variant = graph.get("buildings", [])
	if bld_val is Dictionary:
		var bd: Dictionary = bld_val
		if bd.has(key_str):
			return _extract_pos_from_record(bd[key_str])
	elif bld_val is Array:
		for item in (bld_val as Array):
			if item is Dictionary and str((item as Dictionary).get("id", "")) == key_str:
				return _extract_pos_from_record(item)

	return Vector3.ZERO


static func _extract_pos_from_record(rec: Variant) -> Vector3:
	if rec is Vector3:
		return rec
	if rec is Dictionary:
		var d: Dictionary = rec
		for k: String in ["pos", "world_pos", "center", "origin", "position"]:
			if d.has(k):
				return _vec3_from_any(d[k])
	return Vector3.ZERO


static func _vec3_from_any(val: Variant) -> Vector3:
	if val is Vector3:
		return val
	if val is Array and (val as Array).size() >= 3:
		var a: Array = val
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if val is Dictionary:
		var d: Dictionary = val
		return Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	return Vector3.ZERO


static func _as_array(val: Variant) -> Array:
	if val is Array:
		return val as Array
	if val is Dictionary:
		var out: Array = []
		var d: Dictionary = val
		for k in d:
			var item: Variant = d[k]
			if item is Dictionary:
				var copy: Dictionary = (item as Dictionary).duplicate()
				if not copy.has("id"):
					copy["id"] = str(k)
				out.append(copy)
		return out
	return []


static func _collect_spiral_tower_specs(graph: Dictionary) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []

	for list_key: String in ["spiral_stairs", "towers"]:
		var raw: Variant = graph.get(list_key, null)
		if raw is Array:
			for item in (raw as Array):
				if item is Dictionary:
					specs.append(item)
	if not specs.is_empty():
		return specs

	var bld_list: Array = _as_array(graph.get("buildings", []))
	var found_clock := false
	var found_cliff := false

	for item in bld_list:
		if not (item is Dictionary):
			continue
		var b: Dictionary = item
		var bid: String = (str(b.get("id", "")) + " " + str(b.get("name", ""))).to_lower()
		var center: Vector3 = _extract_pos_from_record(b)
		var size_v: Vector3 = _vec3_from_any(b.get("size", Vector3(18.0, 14.0, 18.0)))
		var y_bot: float = center.y
		var y_top: float = center.y + maxf(9.0, size_v.y)
		var raw_floors: Variant = b.get("floors", null)
		if raw_floors is Array and not (raw_floors as Array).is_empty():
			var fl: Array = raw_floors
			y_bot = maxf(0.0, float(fl[0]))
			y_top = float(fl[fl.size() - 1])
			if y_top <= y_bot + 2.0:
				y_top = y_bot + maxf(9.0, size_v.y)

		if bid.contains("clock") or bid.contains("bell") or bid.contains("belfry") or bid.contains("钟楼"):
			found_clock = true
			specs.append({
				"id": "clock_tower_spiral",
				"center": Vector3(center.x, 0.0, center.z),
				"y_bot": y_bot,
				"y_top": y_top,
				"radius": float(b.get("stair_radius", 3.0)),
				"turns": float(b.get("stair_turns", 2.5)),
			})
		elif bid.contains("cliff") or bid.contains("turret") or bid.contains("spire") or bid.contains("悬崖塔"):
			found_cliff = true
			specs.append({
				"id": "cliff_tower_spiral",
				"center": Vector3(center.x, 0.0, center.z),
				"y_bot": y_bot,
				"y_top": y_top,
				"radius": float(b.get("stair_radius", 2.5)),
				"turns": float(b.get("stair_turns", 2.0)),
			})

	if not found_clock:
		specs.append({
			"id": "clock_tower_spiral",
			"center": Vector3(34.0, 0.0, -8.0),
			"y_bot": 0.0,
			"y_top": 18.0,
			"radius": 3.0,
			"turns": 2.5,
		})
	if not found_cliff:
		specs.append({
			"id": "cliff_tower_spiral",
			"center": Vector3(-34.0, 0.0, 6.0),
			"y_bot": 2.5,
			"y_top": 14.5,
			"radius": 2.5,
			"turns": 2.0,
		})
	return specs


static func _extract_pipe_list(graph: Dictionary) -> Array:
	for k: String in ["hollow_pipes", "b1_pipes", "underground_pipes", "pipes"]:
		var v: Variant = graph.get(k, null)
		if v is Array:
			return v
	return []


# ==============================================================================
# Cutaway Collection, Light Counting & Reflection-Safe Module Invocation
# ==============================================================================

static func _register_cutaway(cutaway_nodes: Array[Node3D], node: Variant) -> void:
	if node is Node3D:
		var n3: Node3D = node as Node3D
		if not cutaway_nodes.has(n3):
			cutaway_nodes.append(n3)


static func _collect_cutaways_from_dict(cutaway_nodes: Array[Node3D], res: Dictionary) -> void:
	for key: String in ["cutaway_nodes", "cutaway_roofs", "cutaway_ground", "cutaway_ceilings", "cutaway_b1_reveal", "cutaways"]:
		if not res.has(key):
			continue
		var v: Variant = res[key]
		if v is Node3D:
			_register_cutaway(cutaway_nodes, v)
		elif v is Array:
			for item in (v as Array):
				_register_cutaway(cutaway_nodes, item)


static func _count_lights(root: Node3D) -> int:
	var count := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Light3D:
			count += 1
		for ch in cur.get_children():
			stack.append(ch)
	return count


static func _load_module(path: String, label: String, loaded: Array[String], missing: Array[String]) -> Script:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Script:
			loaded.append(label)
			return res as Script
	missing.append(label)
	return null


static func _has_any_method(script: Script, method_names: Array[String]) -> bool:
	if script == null:
		return false
	for m: Dictionary in script.get_script_method_list():
		if method_names.has(str(m.get("name", ""))):
			return true
	return false


static func _find_instance_method(obj: Object, method_names: Array[String]) -> Dictionary:
	if obj == null:
		return {}
	var by_name: Dictionary = {}
	var scr: Variant = obj.get_script()
	if scr is Script:
		for m: Dictionary in (scr as Script).get_script_method_list():
			by_name[str(m.get("name", ""))] = m
	for m: Dictionary in obj.get_method_list():
		var mn: String = str(m.get("name", ""))
		if not by_name.has(mn):
			by_name[mn] = m
	for name_cand: String in method_names:
		if by_name.has(name_cand):
			return by_name[name_cand] as Dictionary
	return {}


static func _call_instance_first_matching(obj: Object, method_names: Array[String], arg_candidates: Array) -> Variant:
	if obj == null:
		return null
	var info: Dictionary = _find_instance_method(obj, method_names)
	if info.is_empty():
		return null
	var mname: String = str(info.get("name", ""))
	var params: Array = info.get("args", [])
	var defaults: Array = info.get("default_args", [])
	var max_arity: int = params.size()
	var min_arity: int = maxi(0, max_arity - defaults.size())
	for cand_raw in arg_candidates:
		if not (cand_raw is Array):
			continue
		var cand: Array = cand_raw as Array
		if cand.size() < min_arity or cand.size() > max_arity:
			continue
		if _args_match_param_types(cand, params):
			obj.callv(mname, cand)
			return true
	return null


## Reflection-safe static method dispatcher:
## Matches the first available method name and selects the candidate argument list
## whose arity and parameter types fit the target GDScript signature (including default_args).
static func _call_first_matching(script: Script, method_names: Array[String], arg_candidates: Array) -> Variant:
	if script == null:
		return null

	var method_by_name: Dictionary = {}
	for m: Dictionary in script.get_script_method_list():
		method_by_name[str(m.get("name", ""))] = m

	for mname: String in method_names:
		if not method_by_name.has(mname):
			continue
		var info: Dictionary = method_by_name[mname]
		var params: Array = info.get("args", [])
		var defaults: Array = info.get("default_args", [])
		var max_arity: int = params.size()
		var min_arity: int = maxi(0, max_arity - defaults.size())

		for cand_raw in arg_candidates:
			if not (cand_raw is Array):
				continue
			var cand: Array = cand_raw
			if cand.size() < min_arity or cand.size() > max_arity:
				continue
			if _args_match_param_types(cand, params):
				return script.callv(mname, cand)

	return null


static func _args_match_param_types(args: Array, params: Array) -> bool:
	for idx in args.size():
		if idx >= params.size():
			return false
		var pinfo: Dictionary = params[idx]
		var expected_type: int = int(pinfo.get("type", TYPE_NIL))
		if expected_type == TYPE_NIL:
			continue  # Untyped Variant parameter accepts anything
		var actual_type: int = typeof(args[idx])
		if actual_type == expected_type:
			continue
		if expected_type == TYPE_FLOAT and actual_type == TYPE_INT:
			continue
		if expected_type == TYPE_OBJECT and (actual_type == TYPE_OBJECT or actual_type == TYPE_NIL):
			continue
		return false
	return true
