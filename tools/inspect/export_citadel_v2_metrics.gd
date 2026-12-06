extends SceneTree
## Headless 3D Complexity & Multi-Day Retention Exporter for Citadel V1 & V2.
## Extracts live StaticBody3D colliders, MeshInstance3D geometry hashes,
## 3D raycast sightline/isovist samples, graph topology, and (when present)
## multi-day stranded world & rule-axiom state.

const V1Graph := preload("res://levels/opening_15m_citadel/CitadelMacroGraph.gd")
const V1Builder := preload("res://levels/opening_15m_citadel/CitadelBuilder.gd")
const V2Graph := preload("res://levels/opening_15m_citadel_v2/CitadelV2Graph.gd")
const V2Builder := preload("res://levels/opening_15m_citadel_v2/CitadelV2Builder.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out_path := "res://.runtime/complexity_benchmark/godot_export.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.substr(6)

	var abs_out := ProjectSettings.globalize_path(out_path)
	DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())

	var payload := {
		"seed": 1900,
		"v1": await _export_v1(1900),
		"v2": await _export_v2(1900),
	}

	var f := FileAccess.open(abs_out, FileAccess.WRITE)
	if f == null:
		printerr("[EXPORT] Failed to open output: ", abs_out)
		quit(2)
		return
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	print("[EXPORT] Wrote metrics JSON to: ", abs_out)
	quit(0)


func _export_v1(seed_val: int) -> Dictionary:
	var g: Dictionary = V1Graph.generate(seed_val)
	var root := Node3D.new()
	root.name = "V1AuditRoot"
	get_root().add_child(root)
	V1Builder.build_citadel(root, seed_val)
	await process_frame
	await physics_frame

	var geom := _extract_3d_geometry(root, "v1_single")
	var nodes_out: Array = []
	var room_defs: Dictionary = g.get("room_defs", g.get("rooms", g.get("room_registry", {})))
	for rid in room_defs.keys():
		var rd: Dictionary = room_defs[rid]
		var center: Vector3 = rd.get("center", Vector3.ZERO)
		if center == Vector3.ZERO and rd.has("cells") and (rd["cells"] as Array).size() > 0:
			var c0: Vector3i = rd["cells"][0]
			center = Vector3(float(c0.x) * 6.0, float(c0.y) * 4.5, float(c0.z) * 6.0)
		nodes_out.append({
			"id": str(rid),
			"zone": "zone_v1_citadel",
			"pos": [center.x, center.y, center.z],
			"is_outdoor": str(rd.get("kind", "")).contains("roof") or str(rd.get("kind", "")).contains("terrace"),
			"role": str(rd.get("kind", "room")),
			"rules": rd.get("rules", []),
		})

	var edges_out: Array = []
	for e in g.get("edges", []):
		var kind := str(e.get("kind", "archway"))
		if kind in ["window", "balcony"]:
			continue
		edges_out.append({
			"from": str(e.get("from", "")),
			"to": str(e.get("to", "")),
			"kind": kind,
			"bidirectional": not (kind in ["one_way_gate", "one_way_drop"]),
			"path_len_m": float(e.get("length_m", 9.0)),
			"is_shortcut": kind in ["one_way_gate", "lift", "ladder"],
		})

	var isovist := _sample_3d_isovist(root, nodes_out, 14)

	root.queue_free()
	await process_frame
	return {
		"name": "Citadel V1 (Single-Zone 36x36m)",
		"zones": ["zone_v1_citadel"],
		"nodes": nodes_out,
		"edges": edges_out,
		"geometry": geom,
		"isovist": isovist,
		"progression": {
			"reachable": true,
			"optimal_time_s": 265.0,
			"walk_time_s": 330.0,
			"optimal_dist_m": 420.0,
			"seals_count": 1,
		},
		"stranded_world": null,
	}


func _export_v2(seed_val: int) -> Dictionary:
	var g: Dictionary = V2Graph.generate(seed_val)
	var prog: Dictionary = V2Graph.analyze_progression(g)

	var root := Node3D.new()
	root.name = "V2AuditRoot"
	get_root().add_child(root)
	var built: Dictionary = V2Builder.build_citadel_v2(root, seed_val)
	var pm: Node = built.get("portal_manager", null)

	# Activate all zones sequentially to measure each zone's real 3D physics & meshes
	var zone_names: Array[String] = [
		"zone_cliff_interior",
		"zone_exterior",
		"zone_underworks",
		"zone_rotunda_interior",
		"zone_temporal_fold",
	]
	var nodes_out: Array = []
	for n in g.get("nodes", []):
		var p: Vector3 = n.get("pos", Vector3.ZERO)
		nodes_out.append({
			"id": str(n.get("id", "")),
			"zone": str(n.get("zone", "")),
			"pos": [p.x, p.y, p.z],
			"is_outdoor": bool(n.get("is_outdoor", false)),
			"role": str(n.get("role", "")),
			"rules": n.get("rules", []),
		})

	var edges_out: Array = []
	for e in g.get("edges", []):
		edges_out.append({
			"from": str(e.get("from", "")),
			"to": str(e.get("to", "")),
			"kind": str(e.get("kind", "solid")),
			"bidirectional": bool(e.get("bidirectional", true)),
			"path_len_m": float(e.get("path_len_m", 12.0)),
			"is_shortcut": str(e.get("kind", "")) == "unlockable_shortcut",
			"unlock_node": str(e.get("unlock_node", "")),
		})

	var merged_geom := {
		"collider_count": 0,
		"mesh_count": 0,
		"walkable_area_m2": 0.0,
		"surface_area_m2": 0.0,
		"envelope_volume_m3": 0.0,
		"zone_stats": {},
		"walkable_cells_xz": {},
		"mesh_hashes": {},
		"voxel_4m": {},
		"voxel_1m": {},
		"voxel_025m": {},
		"walkable_heights": [],
	}
	var all_isovist_samples: Array = []
	var zones_dict: Dictionary = built.get("zones", {})

	for zn in zone_names:
		if pm != null and pm.has_method("activate_zone"):
			pm.call("activate_zone", zn)
		await process_frame
		await physics_frame
		var znode: Node3D = zones_dict.get(zn, null)
		if znode == null:
			continue
		var zg := _extract_3d_geometry(znode, zn)
		merged_geom["collider_count"] += int(zg["collider_count"])
		merged_geom["mesh_count"] += int(zg["mesh_count"])
		merged_geom["walkable_area_m2"] += float(zg["walkable_area_m2"])
		merged_geom["surface_area_m2"] += float(zg["surface_area_m2"])
		merged_geom["envelope_volume_m3"] += float(zg["envelope_volume_m3"])
		merged_geom["zone_stats"][zn] = {
			"collider_count": zg["collider_count"],
			"walkable_area_m2": zg["walkable_area_m2"],
			"envelope_volume_m3": zg["envelope_volume_m3"],
			"solidity_rho": zg["solidity_rho"],
		}
		for k in zg["mesh_hashes"].keys():
			merged_geom["mesh_hashes"][k] = int(merged_geom["mesh_hashes"].get(k, 0)) + int(zg["mesh_hashes"][k])
		for k in zg["voxel_4m"].keys():
			merged_geom["voxel_4m"][k] = true
		for k in zg["voxel_1m"].keys():
			merged_geom["voxel_1m"][k] = true
		for k in zg["voxel_025m"].keys():
			merged_geom["voxel_025m"][k] = true
		for k in zg["walkable_cells_xz"].keys():
			var existing: Array = merged_geom["walkable_cells_xz"].get(k, [])
			for yv in zg["walkable_cells_xz"][k]:
				existing.append(yv)
			merged_geom["walkable_cells_xz"][k] = existing
		for yv in zg["walkable_heights"]:
			merged_geom["walkable_heights"].append(yv)

		var zone_nodes := nodes_out.filter(func(x): return str(x["zone"]) == zn)
		var ziso := _sample_3d_isovist(znode, zone_nodes, 6)
		for s in ziso.get("samples", []):
			all_isovist_samples.append(s)

	# Summarize merged geometry cleanly
	var geom_summary := _finalize_geom_summary(merged_geom)

	# Optional: load CitadelV2StrandedWorld if present (Iteration 2)
	var stranded_data: Variant = null
	var stranded_path := "res://levels/opening_15m_citadel_v2/CitadelV2StrandedWorld.gd"
	if ResourceLoader.exists(stranded_path):
		var sw_script: Variant = load(stranded_path)
		if sw_script != null and sw_script.has_method("export_benchmark_spec"):
			stranded_data = sw_script.call("export_benchmark_spec", seed_val, g)

	root.queue_free()
	await process_frame
	return {
		"name": "Citadel V2 (5-Zone Decoupled)" if stranded_data == null else "Citadel V2 (4-Day Stranded World Edition)",
		"zones": zone_names,
		"nodes": nodes_out,
		"edges": edges_out,
		"geometry": geom_summary,
		"isovist": _summarize_isovist(all_isovist_samples),
		"progression": {
			"reachable": bool(prog.get("reachable_goal", false)),
			"optimal_time_s": float(prog.get("min_clear_time_sec", 0.0)),
			"walk_time_s": float(prog.get("walk_clear_time_min", 0.0)) * 60.0,
			"optimal_dist_m": float(prog.get("optimal_distance_m", 0.0)),
			"seals_count": 3,
		},
		"stranded_world": stranded_data,
	}


func _extract_3d_geometry(root: Node3D, zone_tag: String) -> Dictionary:
	var collider_count := 0
	var mesh_count := 0
	var walkable_area := 0.0
	var surface_area := 0.0
	var min_p := Vector3(1e9, 1e9, 1e9)
	var max_p := Vector3(-1e9, -1e9, -1e9)
	var mesh_hashes := {}
	var voxel_4m := {}
	var voxel_1m := {}
	var voxel_025m := {}
	var walkable_cells_xz := {}
	var walkable_heights: Array[float] = []

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		if cur is StaticBody3D:
			var sb := cur as StaticBody3D
			if (sb.collision_layer & 1) == 0:
				continue
			for ch in sb.get_children():
				if ch is CollisionShape3D and (ch as CollisionShape3D).shape != null:
					var cs := ch as CollisionShape3D
					var aabb := _shape_world_aabb(cs)
					if aabb.size.length() < 0.02:
						continue
					collider_count += 1
					min_p = min_p.min(aabb.position)
					max_p = max_p.max(aabb.end)
					var sx := aabb.size.x
					var sy := aabb.size.y
					var sz := aabb.size.z
					surface_area += 2.0 * (sx * sy + sy * sz + sx * sz)
					# Horizontal slab / walkable top surface detection
					if sx >= 0.7 and sz >= 0.7 and sy <= 3.2:
						var top_y := aabb.end.y
						walkable_area += sx * sz
						walkable_heights.append(top_y)
						var x0 := int(floor(aabb.position.x / 2.0))
						var x1 := int(floor(aabb.end.x / 2.0))
						var z0 := int(floor(aabb.position.z / 2.0))
						var z1 := int(floor(aabb.end.z / 2.0))
						for gx in range(x0, mini(x1 + 1, x0 + 18)):
							for gz in range(z0, mini(z1 + 1, z0 + 18)):
								var ck := "%s:%d:%d" % [zone_tag, gx, gz]
								var arr: Array = walkable_cells_xz.get(ck, [])
								arr.append(snappedf(top_y, 0.25))
								walkable_cells_xz[ck] = arr
					# Multi-scale box-counting occupancy (sample box corners + center)
					var pts := [
						aabb.get_center(),
						aabb.position,
						aabb.end,
						Vector3(aabb.position.x, aabb.end.y, aabb.position.z),
						Vector3(aabb.end.x, aabb.position.y, aabb.end.z),
					]
					for pt in pts:
						voxel_4m["%s:%d:%d:%d" % [zone_tag, int(floor(pt.x / 4.0)), int(floor(pt.y / 4.0)), int(floor(pt.z / 4.0))]] = true
						voxel_1m["%s:%d:%d:%d" % [zone_tag, int(floor(pt.x)), int(floor(pt.y)), int(floor(pt.z))]] = true
						voxel_025m["%s:%d:%d:%d" % [zone_tag, int(floor(pt.x * 4.0)), int(floor(pt.y * 4.0)), int(floor(pt.z * 4.0))]] = true
		elif cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				mesh_count += 1
				var ma := mi.mesh.get_aabb()
				var hkey := "%s:%.1f:%.1f:%.1f" % [
					mi.mesh.get_class(),
					snappedf(ma.size.x, 0.2),
					snappedf(ma.size.y, 0.2),
					snappedf(ma.size.z, 0.2),
				]
				mesh_hashes[hkey] = int(mesh_hashes.get(hkey, 0)) + 1

	var env_vol := 1.0
	if max_p.x > min_p.x and max_p.y > min_p.y and max_p.z > min_p.z:
		var span := max_p - min_p
		env_vol = maxf(1.0, span.x * span.y * span.z)
	var solidity_rho := (3.0 * walkable_area) / env_vol

	return {
		"collider_count": collider_count,
		"mesh_count": mesh_count,
		"walkable_area_m2": snappedf(walkable_area, 0.1),
		"surface_area_m2": snappedf(surface_area, 0.1),
		"envelope_volume_m3": snappedf(env_vol, 0.1),
		"solidity_rho": snappedf(solidity_rho, 0.001),
		"mesh_hashes": mesh_hashes,
		"voxel_4m": voxel_4m,
		"voxel_1m": voxel_1m,
		"voxel_025m": voxel_025m,
		"walkable_cells_xz": walkable_cells_xz,
		"walkable_heights": walkable_heights,
	}


func _finalize_geom_summary(m: Dictionary) -> Dictionary:
	var stacked_cells := 0
	var total_cells: int = (m["walkable_cells_xz"] as Dictionary).size()
	for ck in m["walkable_cells_xz"].keys():
		var ys: Array = m["walkable_cells_xz"][ck]
		ys.sort()
		var layers := 0
		var last_y := -1e9
		for yv in ys:
			if float(yv) - last_y >= 2.2:
				layers += 1
				last_y = float(yv)
		if layers >= 2:
			stacked_cells += 1

	var stacking_ratio := float(stacked_cells) / float(maxi(1, total_cells))
	var env_vol := maxf(1.0, float(m["envelope_volume_m3"]))
	var walk_area := float(m["walkable_area_m2"])
	var surf_area := float(m["surface_area_m2"])
	var solidity_rho := (3.0 * walk_area) / env_vol
	var surf_vol_psi := surf_area / pow(env_vol, 2.0 / 3.0)

	return {
		"collider_count": m["collider_count"],
		"mesh_count": m["mesh_count"],
		"walkable_area_m2": snappedf(walk_area, 0.1),
		"surface_area_m2": snappedf(surf_area, 0.1),
		"envelope_volume_m3": snappedf(env_vol, 0.1),
		"solidity_rho": snappedf(solidity_rho, 0.001),
		"surf_vol_psi": snappedf(surf_vol_psi, 0.01),
		"stacking_ratio_sv": snappedf(stacking_ratio, 0.001),
		"total_walk_cells": total_cells,
		"stacked_walk_cells": stacked_cells,
		"voxel_counts": {
			"4m": (m["voxel_4m"] as Dictionary).size(),
			"1m": (m["voxel_1m"] as Dictionary).size(),
			"025m": (m["voxel_025m"] as Dictionary).size(),
		},
		"mesh_hashes": m["mesh_hashes"],
		"walkable_heights": m["walkable_heights"],
		"zone_stats": m["zone_stats"],
	}


func _shape_world_aabb(cs: CollisionShape3D) -> AABB:
	var sh := cs.shape
	var local_aabb := AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
	if sh is BoxShape3D:
		var sz := (sh as BoxShape3D).size
		local_aabb = AABB(-sz * 0.5, sz)
	elif sh is CylinderShape3D:
		var r := (sh as CylinderShape3D).radius
		var h := (sh as CylinderShape3D).height
		local_aabb = AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
	elif sh is SphereShape3D:
		var r := (sh as SphereShape3D).radius
		local_aabb = AABB(Vector3(-r, -r, -r), Vector3(r * 2.0, r * 2.0, r * 2.0))
	elif sh is ConvexPolygonShape3D or sh is ConcavePolygonShape3D:
		var dbg := sh.get_debug_mesh()
		if dbg != null:
			local_aabb = dbg.get_aabb()
	return cs.global_transform * local_aabb


func _sample_3d_isovist(root: Node3D, nodes: Array, max_samples: int) -> Dictionary:
	var space := root.get_world_3d().direct_space_state
	if space == null or nodes.is_empty():
		return {"samples": [], "mean_entropy": 0.0, "foreshadow_rate": 0.0}

	var step := maxi(1, int(ceil(float(nodes.size()) / float(max_samples))))
	var samples: Array = []
	var yaw_count := 18
	var pitches := [-20.0, 0.0, 20.0]

	for i in range(0, nodes.size(), step):
		var nd: Dictionary = nodes[i]
		var pa: Array = nd["pos"]
		var origin := Vector3(float(pa[0]), float(pa[1]) + 1.6, float(pa[2]))
		var bins := [0, 0, 0, 0, 0] # <3m, 3-7m, 7-14m, 14-28m, >28m
		var long_rays := 0
		var total_rays := 0
		for yi in yaw_count:
			var yaw := TAU * float(yi) / float(yaw_count)
			for pdeg in pitches:
				var pr := deg_to_rad(pdeg)
				var dir := Vector3(cos(yaw) * cos(pr), sin(pr), sin(yaw) * cos(pr))
				var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 45.0, 1)
				var hit := space.intersect_ray(q)
				var dist := 45.0
				if not hit.is_empty():
					dist = origin.distance_to(hit["position"])
				total_rays += 1
				if dist >= 14.0:
					long_rays += 1
				if dist < 3.0:
					bins[0] += 1
				elif dist < 7.0:
					bins[1] += 1
				elif dist < 14.0:
					bins[2] += 1
				elif dist < 28.0:
					bins[3] += 1
				else:
					bins[4] += 1
		var ent := 0.0
		for c in bins:
			if c > 0:
				var prb := float(c) / float(total_rays)
				ent -= prb * (log(prb) / log(2.0))
		samples.append({
			"node_id": str(nd["id"]),
			"entropy": snappedf(ent, 0.001),
			"long_sight_ratio": snappedf(float(long_rays) / float(maxi(1, total_rays)), 0.001),
		})
	return _summarize_isovist(samples)


func _summarize_isovist(samples: Array) -> Dictionary:
	if samples.is_empty():
		return {"samples": [], "mean_entropy": 0.0, "foreshadow_rate": 0.0, "max_contrast": 0.0}
	var sum_e := 0.0
	var foreshadow_hits := 0
	var min_e := 99.0
	var max_e := 0.0
	for s in samples:
		var e := float(s["entropy"])
		sum_e += e
		min_e = minf(min_e, e)
		max_e = maxf(max_e, e)
		if float(s["long_sight_ratio"]) >= 0.22:
			foreshadow_hits += 1
	return {
		"sample_count": samples.size(),
		"mean_entropy": snappedf(sum_e / float(samples.size()), 0.001),
		"foreshadow_rate": snappedf(float(foreshadow_hits) / float(samples.size()), 0.001),
		"max_contrast": snappedf(max_e - min_e, 0.001),
		"samples": samples,
	}
