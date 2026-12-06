extends SceneTree
## Pairwise walk query on the physics-true lattice: godot --headless -s this -- --pts=res://.runtime/v2check/pts.json
const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")
const Reach := preload("res://tools/playtest/CitadelV2Reach.gd")
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var path := "res://.runtime/v2check/pts.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pts="):
			path = a.substr(6)
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	lv.player.process_mode = Node.PROCESS_MODE_DISABLED
	lv.player.collision_layer = 0
	var zones: Dictionary = lv.build_result["zones"]
	for zid in spec.keys():
		lv.build_result["portal_mgr"].activate_zone(zid)
		await physics_frame
		await physics_frame
		var r := Reach.new()
		r.scan(lv.get_world_3d().direct_space_state)
		print("  SCANNED ", zid, " nodes=", r.nodes_pos.size(), " t=", Time.get_ticks_msec())
		var pts: Dictionary = spec[zid]
		var ids := {}
		for n in pts.keys():
			var v: Array = pts[n]
			ids[n] = r.nearest_node(Vector3(v[0], v[1], v[2]), 6.0, 3.0)
			print("  PT %s.%s %s -> %s" % [zid, n, str(v), str(r.nodes_pos[ids[n]]) if ids[n] >= 0 else "NO_FLOOR"])
		for a in pts.keys():
			if ids[a] < 0:
				continue
			var res := r.dijkstra(ids[a])
			for b in pts.keys():
				if a == b or ids[b] < 0:
					continue
				var d: float = res["dist"][ids[b]]
				if is_inf(d):
					print("  Q %s: %s -> %s  UNREACHABLE" % [zid, a, b])
				else:
					var pth := r.path_to(res, ids[b])
					var j := 0
					var dr := 0
					for s in pth:
						if s["kind"] == 1: j += 1
						elif s["kind"] == 2: dr += 1
					print("  Q %s: %s -> %s  cost=%.1f jumps=%d drops=%d" % [zid, a, b, d, j, dr])
	quit()
func _collect(n: Node, saved: Array) -> void:
	if n is CollisionObject3D:
		saved.append([n, n.collision_layer])
	for c in n.get_children():
		_collect(c, saved)
