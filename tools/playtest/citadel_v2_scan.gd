extends SceneTree
## Headless physics scan of Citadel V2. Output: .runtime/citadel_v2_eval/scan.json
## godot --headless --path . -s res://tools/playtest/citadel_v2_scan.gd -- [--seed=1900]

const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")
const Reach := preload("res://tools/playtest/CitadelV2Reach.gd")
const ZONES := ["zone_exterior", "zone_cliff_interior", "zone_rotunda_interior", "zone_underworks", "zone_temporal_fold"]
const UNLOCKS := ["kick_down_ladder", "one_way_iron_gate", "counterweight_drawbridge", "call_lift_lever"]
const GOAL := Vector3(44.0, 0.0, -26.0)

var lv

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var seed_v := 1900
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	lv = LevelScript.new()
	lv.run_seed = seed_v
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	var space: PhysicsDirectSpaceState3D = lv.get_world_3d().direct_space_state
	var br: Dictionary = lv.build_result
	var zones: Dictionary = br["zones"]
	var portals: Array = br["portals"]
	var spawn: Vector3 = lv.player.global_position
	lv.player.process_mode = Node.PROCESS_MODE_DISABLED
	lv.player.collision_layer = 0
	lv.player.collision_mask = 0
	var out := {"seed": seed_v, "spawn": _v(spawn), "goal": _v(GOAL), "modes": {}}
	for mode in ["locked", "unlocked"]:
		if mode == "unlocked":
			for sid in UNLOCKS:
				lv.unlock_shortcut_by_id(sid)
			for i in range(3):
				await physics_frame
		var mres := {}
		for zid in ZONES:
			lv.build_result["portal_mgr"].activate_zone(zid)
			await physics_frame
			await physics_frame
			space = lv.get_world_3d().direct_space_state
			var t0 := Time.get_ticks_msec()
			var r := Reach.new()
			r.scan(space)
			var eps := _endpoints(zid, portals, spawn)
			var zres := {"stats": r.stats, "scan_ms": Time.get_ticks_msec() - t0, "endpoints": [], "pairs": []}
			var ids: Array = []
			for ep in eps:
				var nid := r.nearest_node(ep["pos"])
				ids.append(nid)
				zres["endpoints"].append({"name": ep["name"], "pos": _v(ep["pos"]), "snap": (null if nid < 0 else _v(r.nodes_pos[nid]))})
			for ai in range(eps.size()):
				if ids[ai] < 0:
					continue
				var res := r.dijkstra(ids[ai])
				for bi in range(eps.size()):
					if bi == ai or ids[bi] < 0 or is_inf(res["dist"][ids[bi]]):
						continue
					var path := r.path_to(res, ids[bi])
					var len_m := 0.0
					var jumps := 0
					var drops := 0
					var climb := 0.0
					for k in range(1, path.size()):
						var a: Vector3 = path[k - 1]["pos"]
						var b: Vector3 = path[k]["pos"]
						len_m += a.distance_to(b)
						climb += maxf(0.0, b.y - a.y)
						if path[k]["kind"] == 1:
							jumps += 1
						elif path[k]["kind"] == 2:
							drops += 1
					var item := {"a": eps[ai]["name"], "b": eps[bi]["name"], "len": snappedf(len_m, 0.1), "jumps": jumps, "drops": drops, "climb": snappedf(climb, 0.1)}
					zres["pairs"].append(item)
					if mode == "unlocked" or true:
						# keep decimated polyline for later driving
						var poly: Array = []
						for k in range(0, path.size(), 2):
							poly.append([snappedf(path[k]["pos"].x, 0.01), snappedf(path[k]["pos"].y, 0.01), snappedf(path[k]["pos"].z, 0.01), path[k]["kind"]])
						var last: Dictionary = path[path.size() - 1]
						poly.append([last["pos"].x, last["pos"].y, last["pos"].z, last["kind"]])
						item["poly"] = poly
			mres[zid] = zres
			print("SCAN %s %s nodes=%d ms=%d endpoints=%d pairs=%d" % [mode, zid, r.stats["nodes"], zres["scan_ms"], eps.size(), zres["pairs"].size()])
		out["modes"][mode] = mres
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.runtime/citadel_v2_eval"))
	var f := FileAccess.open("res://.runtime/citadel_v2_eval/scan.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("SCAN_DONE")
	quit()

func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

func _endpoints(zid: String, portals: Array, spawn: Vector3) -> Array:
	var eps: Array = []
	if zid == "zone_exterior":
		eps.append({"name": "SPAWN", "pos": spawn})
		eps.append({"name": "GOAL", "pos": GOAL})
	for p in portals:
		if p["from_zone"] == zid:
			eps.append({"name": p["id"] + "@from", "pos": p["from_pos"]})
		if p["to_zone"] == zid:
			eps.append({"name": p["id"] + "@to", "pos": p["to_pos"]})
	return eps

func _mask_to(zones: Dictionary, active: String) -> Array:
	var saved: Array = []
	for zid in zones.keys():
		if zid == active:
			continue
		_collect(zones[zid], saved)
	for e in saved:
		e[0].collision_layer = 0
	return saved

func _collect(n: Node, saved: Array) -> void:
	if n is CollisionObject3D:
		saved.append([n, n.collision_layer])
	for c in n.get_children():
		_collect(c, saved)

func _restore(saved: Array) -> void:
	for e in saved:
		if is_instance_valid(e[0]):
			e[0].collision_layer = e[1]
