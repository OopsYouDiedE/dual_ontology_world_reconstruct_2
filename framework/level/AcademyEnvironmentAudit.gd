extends RefCounted
class_name AcademyEnvironmentAudit
## Fairness and generation constraints of the environment field (rules document §6, F1–F8 and
## P5), checked on a live level scene. Duck-typed: the framework never names world/ classes.
##   env.climate  one EnvClimate3D when the level has any field source
##   F1           a door with a latch (rule 07) is never a room's only way out
##   F2           neighbouring rooms differ in their furnishing signature, except inside a loop corridor
##   F3           every point of the custodian's route has an ever-burning lamp within reach
##   F4           every stopped-clock room reaches a running, anchored room without crossing an
##                unanchored zone
##   F5           every anchor zone has small / medium / large replacements at hand
##   F6           rule-mistake wind-ups ≥ 3.0 s (teammates and authored beats)
##   F7           where the custodian walks, glass reflects through its own camera
##   F8           time_rate never drives actors (structural: actors do not read it) — listed only
##   P5           floor tide rises 0.8 → 1.55 m in no less than 15 s (rate ≤ 0.05 m/s)

const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const MAX_LAMP_GAP := 8.0
const REPLACEMENT_REACH := 4.0

static func _kind(n: Node) -> String:
	return n.env_kind() if n.has_method("env_kind") else ""

## {ok, errors: Array[String], warnings: Array[String], checked: PackedStringArray}
static func validate(root: Node) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var checked := PackedStringArray()
	if root == null or not root.is_inside_tree():
		return {"ok": true, "errors": errors, "warnings": warnings, "checked": checked}
	var all := root.find_children("*", "Node", true, false)
	var sources := all.filter(func(n): return _kind(n) != "")
	if sources.is_empty():
		return {"ok": true, "errors": errors, "warnings": warnings, "checked": checked}
	var sys := EnvSystem.of(root)
	sys.refresh()
	var graph = sys.graph
	# env.climate
	checked.append("env.climate")
	var climates := sources.filter(func(n): return _kind(n) == "climate")
	if climates.size() != 1:
		errors.append("env.climate: a level with field sources needs exactly one EnvClimate3D (found %d)" % climates.size())
	# F1
	checked.append("F1")
	for latch in all.filter(func(n): return n.is_in_group(&"env_latch")):
		var room := graph.room_at(latch.global_position + Vector3(0, 0.3, 0))
		var exits := graph.portals_of(room).filter(func(p): return not p.window)
		var latched := exits.filter(func(p): return p.mover != null and p.mover.is_ancestor_of(latch))
		if room >= 0 and exits.size() - latched.size() < 1:
			errors.append("F1: room '%s' has its only exit behind the latched door %s (rule 07 would leave no way round)" % [graph.room_id(room), latch.get_path()])
	# F2
	checked.append("F2")
	var loops := sources.filter(func(n): return _kind(n) == "loop")
	var sig := {}
	for i in graph.rooms.size():
		sig[i] = _signature(all, graph.rooms[i].poly, graph.rooms[i].y)
	for p in graph.portals:
		if p.b < 0 or p.window:
			continue
		if sig[p.a] == sig[p.b] and not (sig[p.a] as String).is_empty():
			var in_loop := loops.any(func(l): return l.inside(p.centre + Vector3(0, 0.3, 0)))
			if not in_loop:
				errors.append("F2: neighbouring rooms '%s' and '%s' look identical (%s); only a loop corridor may repeat" % [graph.room_id(p.a), graph.room_id(p.b), sig[p.a]])
	# F3
	checked.append("F3")
	var lamps := all.filter(func(n): return n is OmniLight3D and "kind" in n and str(n.get("kind")) == "lamp")
	for c in sources.filter(func(n): return _kind(n) == "presence"):
		for local: Vector3 in c.path:
			var w: Vector3 = c.global_transform * local
			var near := lamps.any(func(l): return (l as Node3D).global_position.distance_to(w) <= MAX_LAMP_GAP)
			if not near:
				errors.append("F3: custodian route point %s has no ever-burning lamp within %.0f m (rule 05 needs a lamp to walk to)" % [str(w.snapped(Vector3.ONE * 0.1)), MAX_LAMP_GAP])
				break
	# F4
	checked.append("F4")
	var unanchored := func(i: int) -> bool:
		var r: Dictionary = graph.rooms[i]
		var c := Vector3.ZERO
		for q: Vector2 in r.poly:
			c += Vector3(q.x, 0, q.y)
		c /= maxf(1.0, float(r.poly.size()))
		c.y = float(r.y) + 0.5
		return not sys.sample(c).anchored
	var rate := func(i: int) -> float:
		var r: Dictionary = graph.rooms[i]
		var c := Vector3.ZERO
		for q: Vector2 in r.poly:
			c += Vector3(q.x, 0, q.y)
		c /= maxf(1.0, float(r.poly.size()))
		c.y = float(r.y) + 1.5
		return sys.sample(c).time_rate
	for i in graph.rooms.size():
		if rate.call(i) >= 0.02:
			continue
		var seen := {i: true}
		var frontier := [i]
		var ok := false
		while not frontier.is_empty() and not ok:
			var nxt := []
			for r in frontier:
				for p in graph.portals_of(r):
					if p.b < 0 or p.window:
						continue
					var o: int = p.b if p.a == r else p.a
					if seen.has(o) or unanchored.call(o):
						continue
					seen[o] = true
					if rate.call(o) > 0.9:
						ok = true
						break
					nxt.append(o)
			frontier = nxt
		if not ok:
			errors.append("F4: stopped-clock room '%s' cannot reach a running, anchored room without crossing an unanchored zone" % graph.room_id(i))
	# F5: spare replacements must exist OUTSIDE the unanchored zone within reach (not just slotted items inside it).
	checked.append("F5")
	var tags := all.filter(func(n): return n.is_in_group(&"env_volume_item"))
	for z in sources.filter(func(n): return _kind(n) == "anchor"):
		for cls in ["small", "medium", "large"]:
			var have := tags.any(func(t): return t.volume_class == cls and not z.contains_world(t.global_position, 0.15) and _near_zone(z, t.global_position))
			if not have:
				errors.append("F5: anchor zone %s has no external '%s' replacement within %.0f m (H4 must stay solvable)" % [z.name, cls, REPLACEMENT_REACH])
	# F6: teammate wind-ups >= 3.0 s AND boundary pulse telegraph in [1.5, 2.0] s.
	checked.append("F6")
	for n in all:
		if n.has_method("start_mistake") and "foreshadow" in n and float(n.foreshadow) < 3.0:
			errors.append("F6: teammate %s wind-up %.1f s < 3.0 s" % [n.name, float(n.foreshadow)])
		if n.has_method("manifest_entry") and "is_rule_mistake" in n and n.is_rule_mistake and float(n.foreshadow_sec) < 3.0:
			errors.append("F6: route beat %s is a rule mistake with a %.1f s wind-up (< 3.0 s)" % [n.get_path(), float(n.foreshadow_sec)])
	for b in sources.filter(func(n): return _kind(n) == "boundary"):
		if "telegraph_seconds" in b and (float(b.telegraph_seconds) < 1.5 or float(b.telegraph_seconds) > 2.0):
			errors.append("F6: boundary %s telegraph %.2f s outside fair 1.5-2.0 s window" % [b.name, float(b.telegraph_seconds)])
	# F7
	checked.append("F7")
	if sources.any(func(n): return _kind(n) == "presence"):
		var panes := all.filter(func(n): return n.has_method("watched_by"))
		if panes.any(func(p): return not bool(p.reflect)):
			warnings.append("F7: some glass panes do not reflect; the custodian only shows in reflecting glass")
	checked.append("F8")
	# P5
	checked.append("P5")
	for t in sources.filter(func(n): return _kind(n) == "tide"):
		if float(t.rise_rate) > 0.05:
			errors.append("P5: floor tide %s rises %.3f m/s; 0.8 → 1.55 m must take ≥ 15 s (≤ 0.05 m/s)" % [t.name, float(t.rise_rate)])
	return {"ok": errors.is_empty(), "errors": errors, "warnings": warnings, "checked": checked}

static func _near_zone(z: Node, p: Vector3) -> bool:
	var local: Vector3 = z.global_transform.affine_inverse() * p
	var q := Vector2(local.x, local.z)
	var poly: PackedVector2Array = z.polygon
	for i in poly.size():
		var c := Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()])
		if c.distance_to(q) <= REPLACEMENT_REACH:
			return true
	return false

## Furnishing signature of a room: the sorted kinds of authored items standing in it.
static func _signature(all: Array, poly: PackedVector2Array, y: float) -> String:
	var kinds := PackedStringArray()
	for n in all:
		if not (n is Node3D) or n.owner == null or n.has_meta(&"_structure_generated"):
			continue
		if "polygon" in n or "start_point" in n or n.has_method("env_kind") or n is Light3D:
			continue
		var s = n.get_script()
		if s == null and not (n is MeshInstance3D):
			continue
		var p: Vector3 = (n as Node3D).global_position
		if absf(p.y - y) > 3.0 or not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly):
			continue
		var k: String = (s as Script).resource_path.get_file().get_basename() if s != null else str(n.name).rstrip("0123456789_")
		kinds.append(k)
	kinds.sort()
	return ",".join(kinds)
