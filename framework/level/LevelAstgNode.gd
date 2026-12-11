class_name LevelAstgNode
extends RefCounted
## Unified IInteractableNode & Abstract State Transition Graph (ASTG) Metadata Contract.
## Exposes preconditions, state mutations, forced execution duration, cognitive/signposting metrics,
## and 3D spatial archetype tags for automated Softlock, Difficulty, and Sequence-Break validation.

static func make_region(
	region_id: String,
	label: String,
	centroid: Vector3,
	elevation_m: float,
	archetype: String = "hub",
	landing_margin_ratio: float = 4.0
) -> Dictionary:
	return {
		"id": region_id,
		"label": label,
		"centroid": [centroid.x, centroid.y, centroid.z],
		"elevation_m": elevation_m,
		"archetype": archetype,
		"landing_margin_ratio": landing_margin_ratio,
	}


static func make_interactable(
	node_id: String,
	label: String,
	region_id: String,
	preconditions: Dictionary,
	state_effects: Dictionary,
	exec_duration_s: float,
	opts: Dictionary = {}
) -> Dictionary:
	return {
		"id": node_id,
		"label": label,
		"region_id": region_id,
		"preconditions": preconditions,
		"state_effects": state_effects,
		"exec_duration_s": exec_duration_s,
		"is_critical": bool(opts.get("is_critical", true)),
		"is_distractor": bool(opts.get("is_distractor", false)),
		"causal_target_region": str(opts.get("causal_target_region", region_id)),
		"has_visual_conduit": bool(opts.get("has_visual_conduit", true)),
		"sightline_occluded": bool(opts.get("sightline_occluded", false)),
		"timing_window_s": float(opts.get("timing_window_s", 99.0)),
		"spatial_margin_ratio": float(opts.get("spatial_margin_ratio", 3.5)),
		"input_freq_hz": float(opts.get("input_freq_hz", 0.5)),
		"can_reset": bool(opts.get("can_reset", false)),
		"mechanism_type": str(opts.get("mechanism_type", "switch")),
	}


static func make_edge(
	from_region: String,
	to_region: String,
	distance_m: float,
	preconditions: Dictionary = {},
	opts: Dictionary = {}
) -> Dictionary:
	return {
		"from": from_region,
		"to": to_region,
		"distance_m": distance_m,
		"preconditions": preconditions,
		"bidirectional": bool(opts.get("bidirectional", true)),
		"vertical_delta_m": float(opts.get("vertical_delta_m", 0.0)),
		"gap_m": float(opts.get("gap_m", 0.0)),
		"has_movable_crate_nearby": bool(opts.get("has_movable_crate_nearby", false)),
		"forced_traversal_s": float(opts.get("forced_traversal_s", 0.0)),
		"is_shortcut": bool(opts.get("is_shortcut", false)),
		"archetype": str(opts.get("archetype", "corridor")),
	}


static func export_graph_json(graph: Dictionary, output_path: String) -> Error:
	var dir_path := output_path.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var f := FileAccess.open(output_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(graph, "\t"))
	f.close()
	return OK
