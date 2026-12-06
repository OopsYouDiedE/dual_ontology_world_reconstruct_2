extends SceneTree
## Measures the real world-space footprint of every Citadel V2 zone (collider AABBs, not builder
## constants) and lists which exterior components intrude into each interior zone's volume.
## godot --headless --path . -s res://tools/playtest/citadel_v2_layout/citadel_v2_footprint.gd
## Output: .runtime/citadel_v2_eval/footprint.json

const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")
const ZONES := ["zone_exterior", "zone_cliff_interior", "zone_rotunda_interior", "zone_underworks", "zone_temporal_fold"]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	var build_ms := Time.get_ticks_msec() - t0
	var zones: Dictionary = lv.build_result["zones"]
	var out := {"build_ms": build_ms, "zones": {}, "intrusions": {}}
	var boxes := {}  # zone -> Array of {path, aabb}
	for zid in ZONES:
		var node: Node = zones[zid]
		var list: Array = []
		var meshes := 0
		var nodes := 0
		_collect(node, node, list)
		for n in node.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
		nodes = node.find_children("*", "Node", true, false).size()
		boxes[zid] = list
		var u := AABB()
		var first := true
		for e in list:
			if first:
				u = e["aabb"]
				first = false
			else:
				u = u.merge(e["aabb"])
		out["zones"][zid] = {"colliders": list.size(), "meshes": meshes, "nodes": nodes, "aabb_min": _v(u.position), "aabb_max": _v(u.end)}
	# which exterior components lie inside each interior zone's volume
	for zid in ZONES:
		if zid == "zone_exterior":
			continue
		var zb: Dictionary = out["zones"][zid]
		var zaabb := AABB(Vector3(zb["aabb_min"][0], zb["aabb_min"][1], zb["aabb_min"][2]), Vector3(zb["aabb_max"][0] - zb["aabb_min"][0], zb["aabb_max"][1] - zb["aabb_min"][1], zb["aabb_max"][2] - zb["aabb_min"][2])).grow(0.5)
		var hits := {}
		for e in boxes["zone_exterior"]:
			if zaabb.intersects(e["aabb"]):
				var key: String = e["group"]
				if not hits.has(key):
					hits[key] = {"count": 0, "min": e["aabb"].position, "max": e["aabb"].end}
				hits[key]["count"] += 1
				hits[key]["min"] = Vector3(minf(hits[key]["min"].x, e["aabb"].position.x), minf(hits[key]["min"].y, e["aabb"].position.y), minf(hits[key]["min"].z, e["aabb"].position.z))
				hits[key]["max"] = Vector3(maxf(hits[key]["max"].x, e["aabb"].end.x), maxf(hits[key]["max"].y, e["aabb"].end.y), maxf(hits[key]["max"].z, e["aabb"].end.z))
		var rows := []
		for k in hits.keys():
			rows.append({"component": k, "count": hits[k]["count"], "min": _v(hits[k]["min"]), "max": _v(hits[k]["max"])})
		rows.sort_custom(func(a, b): return a["count"] > b["count"])
		out["intrusions"][zid] = rows
	var dump := {}
	for zid in ZONES:
		var rows2 := []
		for e in boxes[zid]:
			var bb: AABB = e["aabb"]
			rows2.append([e["group"], snappedf(bb.position.x, 0.1), snappedf(bb.position.y, 0.1), snappedf(bb.position.z, 0.1), snappedf(bb.end.x, 0.1), snappedf(bb.end.y, 0.1), snappedf(bb.end.z, 0.1)])
		dump[zid] = rows2
	var fd := FileAccess.open("res://.runtime/citadel_v2_eval/colliders.json", FileAccess.WRITE)
	fd.store_string(JSON.stringify(dump))
	fd.close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.runtime/citadel_v2_eval"))
	var f := FileAccess.open("res://.runtime/citadel_v2_eval/footprint.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	print("FOOTPRINT_DONE build_ms=%d" % build_ms)
	quit()

func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)]

## Collects every collision shape as a world AABB; "group" is the top-level exterior component name.
func _collect(zone_root: Node, n: Node, list: Array) -> void:
	if n is CollisionShape3D and (n as CollisionShape3D).shape != null:
		var cs := n as CollisionShape3D
		var mesh: Mesh = cs.shape.get_debug_mesh()
		if mesh != null:
			var bb: AABB = cs.global_transform * mesh.get_aabb()
			list.append({"aabb": bb, "group": _group(zone_root, cs), "path": str(zone_root.get_path_to(cs))})
	for c in n.get_children():
		_collect(zone_root, c, list)

func _group(zone_root: Node, n: Node) -> String:
	var p := str(zone_root.get_path_to(n)).split("/")
	return "/".join(p.slice(0, mini(2, p.size())))
