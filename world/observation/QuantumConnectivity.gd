extends RefCounted
class_name QuantumConnectivity
## The quantum rule's no-stranding proof, run at design time (editor badge, node warnings, the
## host's audit, tests) — docs/design/world-rules-quantum-spin.md §2.
##
## The graph: every PortalPort3D joins its `zone` to `leads_to` (both ways unless `one_way`); a
## seam (`link`) joins its zone to the linked port's zone. A port inside a sector's variant exists
## only while that variant is the sector's shape; a port inside a FactSwitch3D counts as passable
## (its facts — a phase, a winding — can be reached by walking). A zone is safe when a safe-exit
## port leads into it.
##
## The checks:
##   safe     a safe-exit port is never part of a cyclic subject, nor of the subject that lists it
##   every    in every combination of the cyclic subjects' states (with each one-shot subject in
##            each of its shapes), every place you could be can still reach a safe zone
##   once     a one-shot collapse leaves its room a way to a safe zone and tears no two places
##            apart that were joined before

const MAX_COMBOS := 729

## Problems in `scope` (only the ones about `only`, an ObservedSector3D, when given).
static func audit(scope: Node, only: Node = null) -> PackedStringArray:
	var out := PackedStringArray()
	if scope == null:
		return out
	var model := _collect(scope)
	var subjects: Array = model.subjects
	if subjects.is_empty():
		return out
	var ports: Array = model.ports
	var issues := []   # [{text, about: [sector ids]}]
	var safe_ports := ports.filter(func(p): return p.safe)
	if safe_ports.is_empty():
		issues.append({"text": "No safe exit in the level: mark a PortalPort3D with safe_exit.", "about": subjects.map(func(s): return s.id)})

	# safe: never part of a cyclic subject / of the subject that lists it.
	for p in safe_ports:
		for m in p.member:
			var s = model.by_id.get(m[0])
			if s != null and not s.one_shot:
				issues.append({"text": "Safe exit '%s' lies in cycling quantum subject '%s' (variant %s): a quantum change may never touch the way out." % [p.id, s.id, s.variants[m[1]]], "about": [s.id]})
	for s in subjects:
		for node in s.safe_list:
			var rec = _port_of(ports, node)
			if rec == null:
				issues.append({"text": "Quantum subject '%s' lists %s as a safe exit, but it is not a PortalPort3D." % [s.id, node.name], "about": [s.id]})
			elif rec.member.any(func(m): return m[0] == s.id):
				issues.append({"text": "Quantum subject '%s' contains its own safe exit '%s'." % [s.id, rec.id], "about": [s.id]})

	# every: each one-shot fixed in each of its shapes, the cyclic ones over all their states.
	var one_shots := subjects.filter(func(s): return s.one_shot)
	var cyclic := subjects.filter(func(s): return not s.one_shot)
	var scenarios := _product(one_shots.map(func(s): return s.states))
	var combos := _product(cyclic.map(func(s): return range(s.variants.size())))
	if scenarios.size() * combos.size() > MAX_COMBOS:
		issues.append({"text": "Too many quantum states to check (%d); split the room." % (scenarios.size() * combos.size()), "about": []})
	else:
		var reported := {}
		for sc in scenarios:
			var state := {}
			for i in one_shots.size():
				state[one_shots[i].id] = sc[i]
			var present := {}
			for c in combos:
				for i in cyclic.size():
					state[cyclic[i].id] = c[i]
				for z in _zones(ports, state):
					present[z] = true
			for c in combos:
				for i in cyclic.size():
					state[cyclic[i].id] = c[i]
				var g := _graph(ports, state)
				var safe := _safe_zones(ports, state, [])
				for z in present:
					if reported.has(z) or safe.has(z) or _reaches(g, z, safe):
						continue
					reported[z] = true
					issues.append({"text": "In state %s the '%s' area has no way to a safe exit." % [_state_text(state, model), z],
						"about": subjects.filter(func(s): return _touches(ports, s.id, z)).map(func(s): return s.id)})

	# once: the collapse keeps its room a way out and tears nothing apart.
	for s in one_shots:
		if s.collapse < 0:
			issues.append({"text": "One-shot subject '%s': collapse variant is not one of its variants." % s.id, "about": [s.id]})
			continue
		var base := {}
		for o in subjects:
			base[o.id] = o.authored
		var post := base.duplicate()
		post[s.id] = s.collapse
		var gpost := _graph(ports, post)
		var safe_post := _safe_zones(ports, post, s.safe_list)
		var zone: String = s.zone if s.zone != "" else _guess_zone(ports, s.id)
		if zone == "":
			issues.append({"text": "One-shot subject '%s': set its QuantumSubject zone (the room it stands in)." % s.id, "about": [s.id]})
		elif not safe_post.has(zone) and not _reaches(gpost, zone, safe_post):
			issues.append({"text": "Collapsing '%s' into '%s' would leave '%s' with no way to a safe exit." % [s.id, s.variants[s.collapse], zone], "about": [s.id]})
		var zones_post := _zones(ports, post)
		for v in range(s.variants.size()):
			if v == s.collapse:
				continue
			var pre := base.duplicate()
			pre[s.id] = v
			var gpre := _graph(ports, pre)
			var zones_pre := _zones(ports, pre)
			var both := zones_pre.filter(func(z): return zones_post.has(z))
			for a in both:
				for b in both:
					if a >= b:
						continue
					if _mutual(gpre, a, b) and not _mutual(gpost, a, b):
						issues.append({"text": "Collapsing '%s' would tear '%s' and '%s' apart (they were joined)." % [s.id, a, b], "about": [s.id]})

	var only_id := ""
	if only != null and only.has_method(&"fact_id"):
		only_id = str(only.fact_id())
	for it in issues:
		if only_id == "" or (it.about as Array).has(only_id) or (it.about as Array).is_empty():
			if not out.has(it.text):
				out.append(it.text)
	return out

# ── model ────────────────────────────────────────────────────────────────────

static func _collect(scope: Node) -> Dictionary:
	var model := {"subjects": [], "ports": [], "by_id": {}}
	_walk(scope, [], model)
	return model

static func _walk(node: Node, member: Array, model: Dictionary) -> void:
	if node is ObservedSector3D:
		var sec := node as ObservedSector3D
		var q := sec.quantum()
		var variants := sec.variant_names
		var rec := {
			"id": sec.fact_id(), "variants": variants, "one_shot": q != null and q.is_one_shot(),
			"collapse": q.collapse_index() if q != null else -1, "authored": sec.variant,
			"zone": q.zone if q != null else "", "safe_list": q.safe_ports() if q != null else [],
		}
		if rec.one_shot:
			rec["states"] = range(variants.size()) if q.superposed else ([sec.variant] if sec.variant == rec.collapse else [sec.variant, rec.collapse])
		model.subjects.append(rec)
		model.by_id[rec.id] = rec
		var shapes := _shapes(sec, variants)
		for i in shapes.size():
			if shapes[i] != null:
				_walk(shapes[i], member + [[rec.id, i]], model)
		for c in sec.get_children():
			if not shapes.has(c):
				_walk(c, member, model)
		return
	if node is PortalPort3D:
		var p := node as PortalPort3D
		var linked := p.linked()
		model.ports.append({"node": p, "id": p.resolved_id(), "zone": p.zone, "to": p.leads_to, "one_way": p.one_way,
			"safe": p.safe_exit, "link_zone": linked.zone if linked != null else "", "member": member})
	if node is FactSwitch3D:
		var fs := node as FactSwitch3D
		for v in fs.variant_nodes():
			if v.get_parent() != fs:
				_walk(v, member, model)
	for c in node.get_children():
		_walk(c, member, model)

static func _shapes(sec: ObservedSector3D, variants: PackedStringArray) -> Array:
	var nodes := sec.variant_nodes()
	var out := []
	if nodes.size() == variants.size():
		out.assign(nodes)
		return out
	for vn in variants:
		out.append(sec.get_node_or_null(NodePath(vn)))
	return out

static func _port_of(ports: Array, node: Node):
	for p in ports:
		if p.node == node:
			return p
	return null

static func _present(p: Dictionary, state: Dictionary) -> bool:
	for m in p.member:
		if state.has(m[0]) and int(state[m[0]]) != int(m[1]):
			return false
	return true

static func _zones(ports: Array, state: Dictionary) -> Array:
	var out := []
	for p in ports:
		if not _present(p, state):
			continue
		for z in [p.zone, p.to, p.link_zone]:
			if z != "" and not out.has(z):
				out.append(z)
	return out

static func _graph(ports: Array, state: Dictionary) -> Dictionary:
	var g := {}
	for p in ports:
		if not _present(p, state) or p.zone == "":
			continue
		if p.to != "":
			_edge(g, p.zone, p.to)
			if not p.one_way:
				_edge(g, p.to, p.zone)
		if p.link_zone != "":
			_edge(g, p.zone, p.link_zone)
	return g

static func _edge(g: Dictionary, a: String, b: String) -> void:
	if not g.has(a):
		g[a] = []
	if not (g[a] as Array).has(b):
		g[a].append(b)

static func _safe_zones(ports: Array, state: Dictionary, listed: Array) -> Dictionary:
	var out := {}
	for p in ports:
		if not p.safe or not _present(p, state):
			continue
		if not listed.is_empty() and not listed.has(p.node):
			continue
		if p.to != "":
			out[p.to] = true
	return out

static func _reaches(g: Dictionary, from: String, targets: Dictionary) -> bool:
	if targets.has(from):
		return true
	var seen := {from: true}
	var queue := [from]
	while not queue.is_empty():
		var z = queue.pop_front()
		for n in g.get(z, []):
			if targets.has(n):
				return true
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return false

static func _mutual(g: Dictionary, a: String, b: String) -> bool:
	return _reaches(g, a, {b: true}) and _reaches(g, b, {a: true})

static func _guess_zone(ports: Array, sector_id: String) -> String:
	for p in ports:
		if p.member.any(func(m): return m[0] == sector_id) and p.zone != "":
			return p.zone
	return ""

static func _touches(ports: Array, sector_id: String, zone: String) -> bool:
	for p in ports:
		if p.member.any(func(m): return m[0] == sector_id) and (p.zone == zone or p.to == zone):
			return true
	return false

static func _product(lists: Array) -> Array:
	var out := [[]]
	for l in lists:
		var next := []
		for prefix in out:
			for v in l:
				next.append(prefix + [v])
		out = next
	return out

static func _state_text(state: Dictionary, model: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in state:
		var s = model.by_id.get(id)
		parts.append("%s=%s" % [id, s.variants[int(state[id])] if s != null else str(state[id])])
	return "{" + ", ".join(parts) + "}"
