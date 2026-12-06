extends RefCounted
class_name CitadelV2Builder
## Citadel V2 Master Assembler (1900 Stormveil/Leyndell-grade Vertical District).
## Orchestrates the 6-module V2 pipeline in order:
##   1. CitadelV2Graph            -> Macro topology (6 buildings, 29 nodes, 59 edges, B1 pipes)
##   2. CitadelV2ExteriorDistrict -> Terrain, rail chasm, 6 building shells, cutaway roofs & rooftop ridge network
##   3. CitadelV2CurveKit         -> Diagonal cliff ramps, curved viaducts, jump gaps, fallen pillars & spiral tower stairs
##   4. CitadelV2ShortcutKit      -> 4 unlockable shortcut archetypes (iron gate, drawbridge, kick-down ladder, call-lift)
##   5. CitadelV2HollowPipeKit    -> Underground dual-mode hollow pipe labyrinth (interior crawl + exterior catwalk)
##   6. CitadelV2InteriorDress    -> Rotunda Foucault pendulum, Gare d'Orsay clock & 1900 building interiors

const MODULE_DIR := "res://levels/opening_15m_citadel_v2/"
const PATH_GRAPH := MODULE_DIR + "CitadelV2Graph.gd"
const PATH_EXTERIOR := MODULE_DIR + "CitadelV2ExteriorDistrict.gd"
const PATH_CURVE_KIT := MODULE_DIR + "CitadelV2CurveKit.gd"
const PATH_SHORTCUT_KIT := MODULE_DIR + "CitadelV2ShortcutKit.gd"
const PATH_HOLLOW_PIPE_KIT := MODULE_DIR + "CitadelV2HollowPipeKit.gd"
const PATH_INTERIOR_DRESS := MODULE_DIR + "CitadelV2InteriorDress.gd"


static func build_citadel_v2(parent: Node3D, seed_val: int = 1900) -> Dictionary:
	var t_start := Time.get_ticks_msec()

	# Clean hierarchical scene tree
	var root := Node3D.new()
	root.name = "CitadelV2World3D"
	if parent != null:
		parent.add_child(root)

	var exterior_root := Node3D.new()
	exterior_root.name = "ExteriorDistrict"
	root.add_child(exterior_root)

	var buildings_root := Node3D.new()
	buildings_root.name = "Buildings1900"
	exterior_root.add_child(buildings_root)

	var rooftop_root := Node3D.new()
	rooftop_root.name = "RooftopRidgeNetwork"
	exterior_root.add_child(rooftop_root)

	var cutaway_roofs := Node3D.new()
	cutaway_roofs.name = "CutawayRoofs"
	root.add_child(cutaway_roofs)

	var cutaway_ground := Node3D.new()
	cutaway_ground.name = "CutawayGround"
	root.add_child(cutaway_ground)

	var curves_root := Node3D.new()
	curves_root.name = "CurveTraversal"
	root.add_child(curves_root)

	var shortcuts_root := Node3D.new()
	shortcuts_root.name = "UnlockableShortcuts"
	root.add_child(shortcuts_root)

	var pipes_root := Node3D.new()
	pipes_root.name = "UndergroundHollowPipes"
	root.add_child(pipes_root)

	var interior_root := Node3D.new()
	interior_root.name = "InteriorDress"
	root.add_child(interior_root)

	var lights_root := Node3D.new()
	lights_root.name = "PolarityLights"
	root.add_child(lights_root)

	# Load sibling V2 modules dynamically (loose coupling)
	var loaded_modules: Array[String] = []
	var missing_modules: Array[String] = []

	var graph_mod: Script = _load_module(PATH_GRAPH, "CitadelV2Graph", loaded_modules, missing_modules)
	var exterior_mod: Script = _load_module(PATH_EXTERIOR, "CitadelV2ExteriorDistrict", loaded_modules, missing_modules)
	var curve_mod: Script = _load_module(PATH_CURVE_KIT, "CitadelV2CurveKit", loaded_modules, missing_modules)
	var shortcut_mod: Script = _load_module(PATH_SHORTCUT_KIT, "CitadelV2ShortcutKit", loaded_modules, missing_modules)
	var pipe_mod: Script = _load_module(PATH_HOLLOW_PIPE_KIT, "CitadelV2HollowPipeKit", loaded_modules, missing_modules)
	var interior_mod: Script = _load_module(PATH_INTERIOR_DRESS, "CitadelV2InteriorDress", loaded_modules, missing_modules)

	var cutaway_nodes: Array[Node3D] = []
	_register_cutaway(cutaway_nodes, cutaway_roofs)
	_register_cutaway(cutaway_nodes, cutaway_ground)

	var shortcuts: Array[Dictionary] = []
	var pendulum: Dictionary = {}

	var metrics: Dictionary = {
		"seed": seed_val,
		"buildings_count": 0,
		"building_shells_built": 0,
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
		"interior_furniture_count": 0,
		"cutaway_nodes_count": 0,
		"lights_count": 0,
		"loaded_modules": loaded_modules,
		"missing_modules": missing_modules,
		"build_time_msec": 0,
	}

	# ------------------------------------------------------------------
	# Stage 1: Macro Graph (CitadelV2Graph)
	# ------------------------------------------------------------------
	var graph: Dictionary = {}
	if graph_mod != null:
		var graph_res: Variant = _call_first_matching(
			graph_mod,
			["generate", "build_graph"],
			[[seed_val], []]
		)
		if graph_res is Dictionary:
			graph = graph_res

	var buildings_arr: Array = _as_array(graph.get("buildings", []))
	var nodes_arr: Array = _as_array(graph.get("nodes", []))
	var edges: Array = _as_array(graph.get("edges", []))

	metrics["buildings_count"] = buildings_arr.size()
	metrics["nodes_count"] = nodes_arr.size()
	metrics["edges_count"] = edges.size()
	if graph.has("metrics") and graph["metrics"] is Dictionary:
		metrics["graph_metrics"] = graph["metrics"]

	# ------------------------------------------------------------------
	# Stage 2: Exterior District — Terrain, Trench, 6 Buildings, Rooftops
	# ------------------------------------------------------------------
	if exterior_mod != null:
		# 2a. Exterior courtyard, cliff escarpment & sunken rail trench
		var terrain_out: Variant = _call_first_matching(
			exterior_mod,
			["build_exterior_terrain_and_trench", "build_district", "build_exterior_district"],
			[
				[cutaway_ground, lights_root],
				[exterior_root, graph],
			]
		)
		if terrain_out is Dictionary:
			_collect_cutaways_from_dict(cutaway_nodes, terrain_out as Dictionary)
		elif terrain_out is Node3D:
			# Terrain sits inside cutaway_ground so Bird's-Eye Cutaway lifts ground slabs to reveal B1 hollow pipes
			_scan_named_cutaways(terrain_out as Node3D, cutaway_nodes)

		# 2b. Above-ground 1900 building shells with roofs routed to cutaway_roofs
		var shells_built := 0
		for b_raw in buildings_arr:
			if not (b_raw is Dictionary):
				continue
			var b: Dictionary = b_raw
			if bool(b.get("is_subterranean", false)):
				continue
			var shell_spec: Dictionary = _normalize_building_shell_spec(b)
			var shell_out: Variant = _call_first_matching(
				exterior_mod,
				["build_1900_building_shell"],
				[[buildings_root, cutaway_roofs, shell_spec]]
			)
			if shell_out != null:
				shells_built += 1
		metrics["building_shells_built"] = shells_built

		# 2c. Rooftop Mansard ridge catwalk network (also cutaway-visible with roofs)
		_call_first_matching(
			exterior_mod,
			["build_rooftop_ridge_network"],
			[[cutaway_roofs, lights_root], [rooftop_root, lights_root]]
		)

	_scan_named_cutaways(exterior_root, cutaway_nodes)

	# ------------------------------------------------------------------
	# Stage 3 & 4: Graph Edges Dispatch (CurveKit + ShortcutKit)
	# ------------------------------------------------------------------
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
					_build_diagonal_ramp(curve_mod, curves_root, edge, p_from, p_to, width)
					metrics["diagonal_ramps"] = int(metrics["diagonal_ramps"]) + 1

			"curved_viaduct":
				if curve_mod != null:
					_build_curved_viaduct(curve_mod, curves_root, edge, p_from, p_to, width)
					metrics["curved_viaducts"] = int(metrics["curved_viaducts"]) + 1

			"jump_gap":
				if curve_mod != null:
					if jump_gap_idx % 2 == 1 and _has_any_method(curve_mod, ["build_fallen_pillar_ramp"]):
						_build_fallen_pillar_ramp(curve_mod, curves_root, edge, p_from, p_to, width)
						metrics["fallen_pillars"] = int(metrics["fallen_pillars"]) + 1
					else:
						_build_broken_jump_bridge(curve_mod, curves_root, edge, p_from, p_to, width)
						metrics["jump_gaps"] = int(metrics["jump_gaps"]) + 1
				jump_gap_idx += 1

			"unlockable_shortcut":
				if shortcut_mod != null:
					var sc_entry: Dictionary = _build_shortcut_edge(shortcut_mod, shortcuts_root, edge, p_from, p_to, i)
					if not sc_entry.is_empty():
						shortcuts.append(sc_entry)
						var sk: String = str(sc_entry.get("shortcut_kind", edge.get("shortcut_kind", "unknown")))
						var sk_counts: Dictionary = metrics["shortcut_kinds"]
						sk_counts[sk] = int(sk_counts.get(sk, 0)) + 1

	# Spiral tower stairs built into Clock Tower (钟楼) and Cliff Tower (悬崖塔)
	if curve_mod != null:
		var tower_specs: Array[Dictionary] = _collect_spiral_tower_specs(graph)
		for spec: Dictionary in tower_specs:
			var built: Variant = _build_spiral_tower_stair(curve_mod, curves_root, spec)
			if built != null:
				metrics["spiral_stairs"] = int(metrics["spiral_stairs"]) + 1

	metrics["shortcuts_count"] = shortcuts.size()

	# ------------------------------------------------------------------
	# Stage 5: Underground Dual-Mode Hollow Pipe Labyrinth
	# ------------------------------------------------------------------
	if pipe_mod != null:
		var pipe_res: Dictionary = _build_hollow_pipe_network(pipe_mod, pipes_root, graph, lights_root, seed_val)
		_collect_cutaways_from_dict(cutaway_nodes, pipe_res)
		if pipe_res.has("pipe_count"):
			metrics["hollow_pipes_count"] = int(pipe_res["pipe_count"])
		else:
			metrics["hollow_pipes_count"] = _extract_pipe_list(graph).size()
	_scan_named_cutaways(pipes_root, cutaway_nodes)

	# ------------------------------------------------------------------
	# Stage 6: Rotunda Landmark (Pendulum + Clock) & Interior Dressing
	# ------------------------------------------------------------------
	if interior_mod != null:
		var rotunda_center: Vector3 = _find_building_center(buildings_arr, "rotunda", Vector3.ZERO)
		var rotunda_out: Variant = _call_first_matching(
			interior_mod,
			["build_rotunda_atrium_landmark"],
			[[interior_root, lights_root, rotunda_center]]
		)
		if rotunda_out is Dictionary:
			pendulum = rotunda_out as Dictionary

		var dress_out: Variant = _call_first_matching(
			interior_mod,
			["dress_all_buildings", "dress_interiors", "build_interiors"],
			[
				[interior_root, lights_root, buildings_arr],
				[interior_root, graph, lights_root],
				[interior_root, graph],
			]
		)
		if dress_out is int:
			metrics["interior_furniture_count"] = int(dress_out)
		elif dress_out is Dictionary:
			var dress_dict: Dictionary = dress_out
			_collect_cutaways_from_dict(cutaway_nodes, dress_dict)
			if dress_dict.has("pendulum") and dress_dict["pendulum"] is Dictionary and pendulum.is_empty():
				pendulum = dress_dict["pendulum"]
			if dress_dict.has("furniture_count"):
				metrics["interior_furniture_count"] = int(dress_dict["furniture_count"])
	_scan_named_cutaways(interior_root, cutaway_nodes)

	# Final metrics aggregation
	metrics["cutaway_nodes_count"] = cutaway_nodes.size()
	metrics["lights_count"] = _count_lights(root)
	metrics["build_time_msec"] = Time.get_ticks_msec() - t_start

	return {
		"root": root,
		"graph": graph,
		"pendulum": pendulum,
		"shortcuts": shortcuts,
		"cutaway_nodes": cutaway_nodes,
		"lights_root": lights_root,
		"metrics": metrics,
	}


# ==============================================================================
# CurveKit Dispatch Helpers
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
	var center: Vector3 = spec.get("center", Vector3.ZERO)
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
	# 1. Primary whole-labyrinth builder (CitadelV2HollowPipeKit.build_underworks_labyrinth)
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

	# 2. Fallback: iterate individual pipe segments from graph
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
# Graph & Geometry Resolution Helpers
# ==============================================================================

static func _normalize_building_shell_spec(b: Dictionary) -> Dictionary:
	var bid: String = str(b.get("id", "bldg_1900"))
	var floor_count := 3
	var raw_floors: Variant = b.get("floors", 3)
	if raw_floors is Array:
		floor_count = maxi(1, (raw_floors as Array).size() - 1)
	elif raw_floors is int or raw_floors is float:
		floor_count = maxi(1, int(raw_floors))

	var polarity: String = str(b.get("polarity", ""))
	if polarity.is_empty():
		var lid := bid.to_lower()
		if lid.contains("cliff") or lid.contains("underworks"):
			polarity = "cyan"
		else:
			polarity = "warm"

	return {
		"id": bid,
		"name": str(b.get("name", bid)),
		"center": _vec3_from_any(b.get("center", Vector3.ZERO)),
		"size": _vec3_from_any(b.get("size", Vector3(18.0, 12.0, 16.0))),
		"yaw_deg": float(b.get("yaw_deg", 0.0)),
		"floors": floor_count,
		"has_walkable_roof": bool(b.get("has_walkable_roof", true)),
		"polarity": polarity,
	}


static func _find_building_center(buildings: Array, substr: String, fallback: Vector3) -> Vector3:
	for b_raw in buildings:
		if not (b_raw is Dictionary):
			continue
		var b: Dictionary = b_raw
		var key: String = (str(b.get("id", "")) + " " + str(b.get("name", ""))).to_lower()
		if key.contains(substr):
			return _extract_pos_from_record(b)
	return fallback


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

	# Ensure both Clock Tower and Cliff Tower always receive spiral stairs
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
# Cutaway Collection & Reflection-Safe Module Invocation
# ==============================================================================

static func _register_cutaway(cutaway_nodes: Array[Node3D], node: Variant) -> void:
	if node is Node3D:
		var n3: Node3D = node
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


static func _scan_named_cutaways(branch: Node3D, cutaway_nodes: Array[Node3D]) -> void:
	for child in branch.get_children():
		if child is Node3D:
			var lname := child.name.to_lower()
			if lname.contains("cutaway") or lname.contains("roof_cap") or lname.contains("ground_lid"):
				_register_cutaway(cutaway_nodes, child)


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
