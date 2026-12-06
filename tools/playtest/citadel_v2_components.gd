extends SceneTree
## Floor-lattice connected components per zone (physics-true) + portal endpoint snapping report.
const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")
const Reach := preload("res://tools/playtest/CitadelV2Reach.gd")
const ZONES := ["zone_exterior", "zone_cliff_interior", "zone_rotunda_interior", "zone_underworks", "zone_temporal_fold"]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	lv.player.process_mode = Node.PROCESS_MODE_DISABLED
	lv.player.collision_layer = 0
	var zones: Dictionary = lv.build_result["zones"]
	for zid in ZONES:
		lv.build_result["portal_mgr"].activate_zone(zid)
		await physics_frame
		await physics_frame
		var r := Reach.new()
		r.scan(lv.get_world_3d().direct_space_state)
		var comp := PackedInt32Array()
		comp.resize(r.nodes_pos.size())
		comp.fill(-1)
		var comps: Array = []
		for i in range(comp.size()):
			if comp[i] != -1:
				continue
			var id := comps.size()
			var stack := [i]
			comp[i] = id
			var cnt := 0
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := Vector3(-1e9, -1e9, -1e9)
			while not stack.is_empty():
				var u: int = stack.pop_back()
				cnt += 1
				var p := r.nodes_pos[u]
				lo = lo.min(p)
				hi = hi.max(p)
				for e: Array in r.adj[u]:
					if e[2] == 2:
						continue  # one-way drops don't connect components
					if comp[e[0]] == -1:
						comp[e[0]] = id
						stack.append(e[0])
			comps.append({"n": cnt, "lo": lo, "hi": hi})
		var order := range(comps.size())
		order.sort_custom(func(a, b): return comps[a]["n"] > comps[b]["n"])
		print("ZONE %s nodes=%d comps=%d" % [zid, r.nodes_pos.size(), comps.size()])
		for oi in range(min(8, order.size())):
			var c: Dictionary = comps[order[oi]]
			print("  C%d n=%d  x[%.0f,%.0f] y[%.1f,%.1f] z[%.0f,%.0f]" % [order[oi], c["n"], c["lo"].x, c["hi"].x, c["lo"].y, c["hi"].y, c["lo"].z, c["hi"].z])
		for p in lv.build_result["portals"]:
			for side in ["from", "to"]:
				if p[side + "_zone"] != zid:
					continue
				var pos: Vector3 = p[side + "_pos"]
				var nid := r.nearest_node(pos, 3.0, 2.5)
				var near := r.nearest_node(pos, 14.0, 6.0)
				print("  PORTAL %s.%s %s snap3=%s comp=%s | nearest14=%s comp=%s" % [p["id"], side, str(pos), str(r.nodes_pos[nid]) if nid >= 0 else "-", str(comp[nid]) if nid >= 0 else "-", str(r.nodes_pos[near]) if near >= 0 else "-", str(comp[near]) if near >= 0 else "-"])
	quit()

func _collect(n: Node, saved: Array) -> void:
	if n is CollisionObject3D:
		saved.append([n, n.collision_layer])
	for c in n.get_children():
		_collect(c, saved)

func _restore(saved: Array) -> void:
	for e in saved:
		if is_instance_valid(e[0]):
			e[0].collision_layer = e[1]
