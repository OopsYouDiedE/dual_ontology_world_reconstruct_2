extends SceneTree
## Layer 2: Physics Constraint Probe Agent & ASTG Exporter.
## Loads levels 1-1, 1-2, 1-3, exports their ASTG JSON graphs, and runs 3D physics raycast
## sequence-break probes (capsule jump/slope/crate-stack limits) against all locked transitions.

const AstgHelper := preload("res://framework/level/LevelAstgNode.gd")

const LEVEL_SCENES := {
	"1-1": "res://levels/whitebox/1-1/1-1.tscn",
	"1-2": "res://levels/whitebox/1-2/1-2.tscn",
	"1-3": "res://levels/whitebox/1-3/1-3.tscn",
}

const MAX_JUMP_HEIGHT_M := 1.15
const MAX_JUMP_DIST_M := 2.40
const MAX_GATE_PROBE_DIST_M := 16.0
const CRATE_BOOST_M := 0.90
const AUDIT_DIR := "res://.runtime/level_audit"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(AUDIT_DIR))
	var phys_report := {"levels": {}}

	for lid in ["1-1", "1-2", "1-3"]:
		var scene_path: String = LEVEL_SCENES[lid]
		if not ResourceLoader.exists(scene_path):
			print("PROBE_SKIP missing scene: %s" % scene_path)
			continue
		var ps := load(scene_path) as PackedScene
		if ps == null:
			print("PROBE_ERR failed load: %s" % scene_path)
			continue
		var inst := ps.instantiate()
		root.add_child(inst)
		await process_frame
		await physics_frame
		await physics_frame

		var level_node := _find_level_node(inst)
		var astg: Dictionary = {}
		if level_node != null and level_node.has_method("get_astg_definition"):
			astg = level_node.call("get_astg_definition")
			AstgHelper.export_graph_json(astg, "%s/%s_astg.json" % [AUDIT_DIR, lid])
			print("ASTG_EXPORTED %s (%d regions, %d interactables, %d edges)" % [
				lid,
				(astg.get("regions", []) as Array).size(),
				(astg.get("interactables", []) as Array).size(),
				(astg.get("edges", []) as Array).size(),
			])
		else:
			print("PROBE_WARN %s missing get_astg_definition()" % lid)

		var breaks := _probe_scene_physics(inst, astg)
		phys_report["levels"][lid] = {
			"scene": scene_path,
			"sequence_breaks": breaks,
			"probe_params": {
				"max_jump_h_m": MAX_JUMP_HEIGHT_M,
				"max_jump_dist_m": MAX_JUMP_DIST_M,
				"max_gate_probe_dist_m": MAX_GATE_PROBE_DIST_M,
				"crate_boost_m": CRATE_BOOST_M,
			},
		}
		print("PHYSICS_PROBE %s: sequence_breaks=%d" % [lid, breaks.size()])

		inst.queue_free()
		await process_frame

	AstgHelper.export_graph_json(phys_report, "%s/physics_probe_report.json" % AUDIT_DIR)
	print("PHYSICS_PROBE_DONE")
	quit(0)


func _find_level_node(node: Node) -> Node:
	if node.has_method("get_astg_definition"):
		return node
	for c in node.get_children():
		var found := _find_level_node(c)
		if found != null:
			return found
	return null


func _probe_scene_physics(scene_root: Node, astg: Dictionary) -> Array[Dictionary]:
	var breaks: Array[Dictionary] = []
	if astg.is_empty():
		return breaks
	var w3d := scene_root.get_viewport().world_3d if scene_root.get_viewport() != null else null
	var space := w3d.direct_space_state if w3d != null else null
	if space == null:
		return breaks

	var regions: Dictionary = {}
	for r in astg.get("regions", []):
		regions[str(r["id"])] = r

	# Probe every gated edge in initial locked state: cast chest-height & jump-apex rays
	for e in astg.get("edges", []):
		var pre: Dictionary = e.get("preconditions", {})
		if pre.is_empty():
			continue
		var r_from: Dictionary = regions.get(str(e["from"]), {})
		var r_to: Dictionary = regions.get(str(e["to"]), {})
		if r_from.is_empty() or r_to.is_empty():
			continue
		var p_from := Vector3(r_from["centroid"][0], r_from["centroid"][1], r_from["centroid"][2])
		var p_to := Vector3(r_to["centroid"][0], r_to["centroid"][1], r_to["centroid"][2])
		var horiz_dist := Vector2(p_to.x - p_from.x, p_to.z - p_from.z).length()
		var vert_delta := p_to.y - p_from.y
		var crate_boost := CRATE_BOOST_M if bool(e.get("has_movable_crate_nearby", false)) else 0.0
		var gap_m := float(e.get("gap_m", 0.0))

		# Check if direct jump/crate could physically cross the gap/height
		if gap_m > MAX_JUMP_DIST_M:
			continue
		if vert_delta > (MAX_JUMP_HEIGHT_M + crate_boost):
			continue

		# Cast ray from p_from (at chest height + jump apex) to p_to to verify solid barrier blocks it
		var ray_from := p_from + Vector3(0.0, 1.05 + crate_boost * 0.5, 0.0)
		var ray_to := p_to + Vector3(0.0, 1.05, 0.0)
		var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit := space.intersect_ray(q)
		if hit.is_empty() and horiz_dist <= MAX_GATE_PROBE_DIST_M and bool(e.get("requires_physical_barrier", true)):
			breaks.append({
				"edge": "%s->%s" % [e["from"], e["to"]],
				"horiz_dist_m": snappedf(horiz_dist, 0.01),
				"ray_from": [ray_from.x, ray_from.y, ray_from.z],
				"ray_to": [ray_to.x, ray_to.y, ray_to.z],
				"reason": "Unobstructed capsule/jump raycast bypassed locked precondition %s" % str(pre),
			})
	return breaks
