extends SceneTree
## Reachability diagnosis of one liminal_64 structure scene (tools only).
##   Godot --headless --path . -s res://tools/playtest/liminal_reach.gd -- --scene=res://levels/liminal_64/batch_01/f02/f02_var_a_canonical.tscn [--walk]
## For every anchor: navmesh reachability from spawn_entry; for unreachable ones the frontier (the
## navmesh point reachable from spawn that lies closest to the anchor) and the gap left. With --walk
## the real RoguePlayer is also driven along each navmesh path to see whether physics agrees.
## Prints one REACH line per anchor and a final REACH_DONE line.

const Walker := preload("res://tools/playtest/LiminalWalker.gd")

func _initialize() -> void:
	run.call_deferred()

func _fmt(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]

func run() -> void:
	var scene := ""
	var walk := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.get_slice("=", 1)
		elif a == "--walk":
			walk = true
	var inst: Node3D = (load(scene) as PackedScene).instantiate()
	root.add_child(inst)
	for i in 3:
		await physics_frame
	var w := Walker.new()
	w.setup(inst, "tourist", 1, 10.0, scene.get_file().get_basename())
	root.add_child(w)
	await w.start()
	w.running = false
	var map: RID = w.nav_map
	var from := NavigationServer3D.map_get_closest_point(map, w.spawn_pos)
	for id in w.anchors:
		var a: Vector3 = w.anchors[id]
		var to := NavigationServer3D.map_get_closest_point(map, a)
		var path := NavigationServer3D.map_get_path(map, from, to, true)
		var ok := bool(w.reach.get(id, false))
		var line := "REACH %s %s anchor=%s navpt=%s" % [scene.get_file().get_basename(), id, _fmt(a), _fmt(to)]
		if ok:
			line += " OK path_pts=%d" % path.size()
		else:
			var end: Vector3 = path[path.size() - 1] if path.size() > 0 else from
			line += " UNREACHABLE frontier=%s gap=%.1f dy=%.1f" % [_fmt(end), end.distance_to(a), a.y - end.y]
		if walk and path.size() > 1:
			var got := await _walk(w, path)
			line += " physics_end=%s miss=%.1f" % [_fmt(got), got.distance_to(path[path.size() - 1])]
		print(line)
	print("REACH_DONE ", scene.get_file().get_basename())
	quit()

## Drive the player along a navmesh path (no replanning); return where it ends up.
func _walk(w, path: PackedVector3Array) -> Vector3:
	w.player.spawn_at(w.spawn_pos, 0.0)
	await physics_frame
	var wp := 1
	var idle := 0.0
	var last: Vector3 = w.player.global_position
	for i in 60 * 120:
		await physics_frame
		var p: Vector3 = w.player.global_position
		while wp < path.size() - 1 and Vector2(path[wp].x - p.x, path[wp].z - p.z).length() < 0.45:
			wp += 1
		if wp >= path.size() - 1 and Vector2(path[wp].x - p.x, path[wp].z - p.z).length() < 0.6:
			break
		w._walk_dir(path[wp] - p, false)
		if p.distance_to(last) < 0.01:
			idle += 1.0 / 60.0
			if idle > 2.5:
				break
		else:
			idle = 0.0
			last = p
	w._release()
	return w.player.global_position
