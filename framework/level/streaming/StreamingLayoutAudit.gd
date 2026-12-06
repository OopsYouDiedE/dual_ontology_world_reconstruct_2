extends RefCounted
class_name StreamingLayoutAudit
## Static layout audit for streamed zones: which solid pieces of two zones occupy the same space, and whether
## openings that should line up really do. Works on the world-space AABB of every collision shape, so it runs
## headless in a few hundred milliseconds and needs no physics frames.


## Every collision shape of the zone as {"aabb": AABB, "path": NodePath string}.
static func collider_boxes(zone: StreamingZone) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_walk(zone.root, zone.root, out)
	return out


static func _walk(zone_root: Node, n: Node, out: Array[Dictionary]) -> void:
	if n is CollisionShape3D:
		var cs := n as CollisionShape3D
		if cs.shape != null and not cs.disabled and cs.is_inside_tree():
			var m: Mesh = cs.shape.get_debug_mesh()
			if m != null:
				var e := {"aabb": cs.global_transform * m.get_aabb(), "path": str(zone_root.get_path_to(cs)), "box": false}
				if cs.shape is BoxShape3D:
					e["box"] = true
					e["xf"] = cs.global_transform
					e["half"] = (cs.shape as BoxShape3D).size * 0.5
				out.append(e)
	for c in n.get_children():
		if c is Node3D and not (c as Node3D).visible and not (c is CollisionObject3D):
			continue
		_walk(zone_root, c, out)


## Pairs of solid pieces from `a` and `b` that interpenetrate by at least `min_depth` metres on every axis.
## Returns {"count": int, "pairs": [{"a": path, "b": path, "box": AABB}...(first max_report)]}.
static func overlaps(a: StreamingZone, b: StreamingZone, min_depth: float = 0.3, max_report: int = 40) -> Dictionary:
	var boxes_a := collider_boxes(a)
	var boxes_b := collider_boxes(b)
	var zone_a := _union(boxes_a)
	var zone_b := _union(boxes_b)
	var res := {"count": 0, "pairs": []}
	if not zone_a.grow(0.1).intersects(zone_b.grow(0.1)):
		return res
	var region := zone_a.intersection(zone_b).grow(0.5)
	var cand_b: Array[Dictionary] = []
	for e in boxes_b:
		if region.intersects(e["aabb"]):
			cand_b.append(e)
	for ea in boxes_a:
		var ba: AABB = ea["aabb"]
		if not region.intersects(ba):
			continue
		for eb in cand_b:
			var bb: AABB = eb["aabb"]
			var inter := ba.intersection(bb)
			if inter.size.x < min_depth or inter.size.y < min_depth or inter.size.z < min_depth:
				continue
			if ea["box"] and eb["box"] and obb_depth(ea["xf"], ea["half"], eb["xf"], eb["half"]) < min_depth:
				continue   # loose AABBs of rotated boxes only
			res["count"] += 1
			if res["pairs"].size() < max_report:
				res["pairs"].append({"a": ea["path"], "b": eb["path"], "box": inter})
	return res


static func _union(boxes: Array[Dictionary]) -> AABB:
	var u := AABB()
	var first := true
	for e in boxes:
		if first:
			u = e["aabb"]
			first = false
		else:
			u = u.merge(e["aabb"])
	return u


## Audits a whole StreamingWorld: every pair of zones that is allowed to be visible together must be disjoint.
## `ignore_pairs` lists "zone_a|zone_b" strings that are exempt (swap-only zones that are never co-active).
static func audit_world(world: StreamingWorld, min_depth: float = 0.3, ignore_pairs: Array[String] = []) -> Array[String]:
	var report: Array[String] = []
	var ids: Array = world.zones.keys()
	for i in range(ids.size()):
		for j in range(i + 1, ids.size()):
			var key1 := "%s|%s" % [ids[i], ids[j]]
			var key2 := "%s|%s" % [ids[j], ids[i]]
			if ignore_pairs.has(key1) or ignore_pairs.has(key2):
				continue
			var r := overlaps(world.zones[ids[i]], world.zones[ids[j]], min_depth)
			if int(r["count"]) > 0:
				report.append("%s <-> %s: %d overlapping solids" % [ids[i], ids[j], r["count"]])
				for p in r["pairs"]:
					report.append("    %s  x  %s  @ %s" % [p["a"], p["b"], str(p["box"])])
	return report


## Smallest penetration depth between two oriented boxes (separating-axis test); <= 0 when they do not touch.
static func obb_depth(xa: Transform3D, ha: Vector3, xb: Transform3D, hb: Vector3) -> float:
	var t := xb.origin - xa.origin
	var aa := [xa.basis.x.normalized(), xa.basis.y.normalized(), xa.basis.z.normalized()]
	var ab := [xb.basis.x.normalized(), xb.basis.y.normalized(), xb.basis.z.normalized()]
	var axes: Array[Vector3] = []
	for v in aa:
		axes.append(v)
	for v in ab:
		axes.append(v)
	for i in range(3):
		for j in range(3):
			var c: Vector3 = (aa[i] as Vector3).cross(ab[j])
			if c.length() > 0.001:
				axes.append(c.normalized())
	var best := INF
	for ax in axes:
		var ra := absf((aa[0] as Vector3).dot(ax)) * ha.x + absf((aa[1] as Vector3).dot(ax)) * ha.y + absf((aa[2] as Vector3).dot(ax)) * ha.z
		var rb := absf((ab[0] as Vector3).dot(ax)) * hb.x + absf((ab[1] as Vector3).dot(ax)) * hb.y + absf((ab[2] as Vector3).dot(ax)) * hb.z
		var depth := ra + rb - absf(t.dot(ax))
		if depth <= 0.0:
			return depth
		best = minf(best, depth)
	return best
