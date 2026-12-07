extends RefCounted
class_name ObservationStateGraph
## Offline check that an observation room cannot lock itself: its sectors, pins and lamps as a
## finite state graph, searched exhaustively. A room passes when every state the player can reach
## still has a way to the goal (no absorbing dead end), and — reported separately — a way back to
## the room as it started.
##
## The model is deliberately the player's strongest hand: any unheld sector may drift alone (turn
## your back on just that one) or all of them at once (close your eyes), pins move one at a
## time, switchable lamps toggle. Lamp reach is range and beam only (no occlusion, no mirrors),
## and the "nobody stands in the doorway" refusal is ignored: both only ever remove moves the
## search does not need.

const Optics := preload("res://world/observation/ObservationOptics.gd")

## Model of a live, bound ObservationDirector.
static func model_of(director: Node) -> Dictionary:
	var model := {"sectors": [], "sockets": [], "lamps": [], "carried": director.carried.duplicate()}
	var index := {}
	for s in director.sectors:
		index[s] = model.sectors.size()
		var next := PackedInt32Array()
		for v in s.variant_count():
			next.append(s.next_variant(v))
		model.sectors.append({"id": s.resolved_id(), "names": s.variant_names, "next": next, "start": s.variant})
	for k in director.sockets:
		var owner_sector: Node = k.sector()
		var variant := -1
		if owner_sector != null:
			var nodes: Array = owner_sector.variant_nodes()
			for i in nodes.size():
				if nodes[i] == k or nodes[i].is_ancestor_of(k):
					variant = i
		model.sockets.append({"id": k.resolved_id(), "sector": int(index.get(owner_sector, -1)), "variant": variant, "start": k.pin_kind})
	for l in director.lamps:
		var holds := PackedInt32Array()
		if l.is_inside_tree():
			var from: Vector3 = l.origin()
			var was: bool = l.lit
			l.set_block_signals(true)
			l.lit = true
			for s in director.sectors:
				if not s.is_inside_tree():
					continue
				for p in s.sample_points():
					if l.grade(p, from.distance_to(p)) == Optics.GRADE_HOLD:
						holds.append(index[s])
						break
			l.lit = was
			l.set_block_signals(false)
		model.lamps.append({"id": l.resolved_id(), "switchable": l.switchable, "start": l.lit, "holds": holds})
	return model

## `goal`: Callable(state: Dictionary) -> bool over {variants: {sector_id: variant name},
## pins: {socket_id: kind}, lamps: {lamp_id: lit}, carried: Array}.
## Returns {ok, states, goals, dead: Array (up to 5 decoded dead-end states), can_return,
## longest_escape (most moves any reachable state needs to the goal), truncated}.
static func analyse(model: Dictionary, goal: Callable, limit := 200000) -> Dictionary:
	var start := _start_state(model)
	var keys := {_key(start): 0}
	var states := [start]
	var back: Array = [[]]   # state index -> indices that reach it in one move
	var queue := [0]
	var truncated := false
	while not queue.is_empty():
		var at: int = queue.pop_front()
		for next in _moves(model, states[at]):
			var k := _key(next)
			if not keys.has(k):
				if states.size() >= limit:
					truncated = true
					continue
				keys[k] = states.size()
				states.append(next)
				back.append([])
				queue.append(states.size() - 1)
			back[keys[k]].append(at)
	var goals := []
	for i in states.size():
		if goal.call(decode(model, states[i])):
			goals.append(i)
	var escape := _distances(back, goals)
	var home := _distances(back, [0])
	var dead := []
	var longest := 0
	for i in states.size():
		if not escape.has(i):
			if dead.size() < 5:
				dead.append(decode(model, states[i]))
		else:
			longest = maxi(longest, int(escape[i]))
	return {
		"ok": not truncated and not goals.is_empty() and escape.size() == states.size(),
		"states": states.size(), "goals": goals.size(), "dead": dead,
		"dead_count": states.size() - escape.size(),
		"can_return": home.size() == states.size(),
		"longest_escape": longest, "truncated": truncated,
	}

static func decode(model: Dictionary, state: Array) -> Dictionary:
	var out := {"variants": {}, "pins": {}, "lamps": {}, "carried": (state[3] as Array).duplicate()}
	for i in model.sectors.size():
		out.variants[model.sectors[i].id] = model.sectors[i].names[state[0][i]]
	for j in model.sockets.size():
		out.pins[model.sockets[j].id] = state[1][j]
	for k in model.lamps.size():
		out.lamps[model.lamps[k].id] = bool(state[2][k])
	return out

# state = [variants: Array[int], pins: Array[String] per socket, lamps: Array[int], carried: sorted Array[String]]

static func _start_state(model: Dictionary) -> Array:
	var carried: Array = (model.carried as Array).duplicate()
	carried.sort()
	return [
		model.sectors.map(func(s): return int(s.start)),
		model.sockets.map(func(k): return str(k.start)),
		model.lamps.map(func(l): return 1 if l.start else 0),
		carried,
	]

static func _key(state: Array) -> String:
	return "%s|%s|%s|%s" % [str(state[0]), ",".join(PackedStringArray(state[1])), str(state[2]), ",".join(PackedStringArray(state[3]))]

static func _present(model: Dictionary, state: Array, socket_index: int) -> bool:
	var k: Dictionary = model.sockets[socket_index]
	return int(k.sector) < 0 or int(k.variant) < 0 or int(state[0][k.sector]) == int(k.variant)

static func _held(model: Dictionary, state: Array, sector_index: int) -> bool:
	for j in model.sockets.size():
		if int(model.sockets[j].sector) == sector_index and state[1][j] != "" and _present(model, state, j):
			return true
	for k in model.lamps.size():
		if state[2][k] == 1 and (model.lamps[k].holds as PackedInt32Array).has(sector_index):
			return true
	return false

static func _moves(model: Dictionary, state: Array) -> Array:
	var out := []
	for k in model.lamps.size():
		if model.lamps[k].switchable:
			var s := state.duplicate(true)
			s[2][k] = 1 - int(s[2][k])
			out.append(s)
	for j in model.sockets.size():
		if not _present(model, state, j):
			continue
		if state[1][j] != "":
			var s := state.duplicate(true)
			(s[3] as Array).append(s[1][j])
			(s[3] as Array).sort()
			s[1][j] = ""
			out.append(s)
		else:
			var kinds := {}
			for kind in state[3]:
				if kinds.has(kind):
					continue
				kinds[kind] = true
				var s := state.duplicate(true)
				(s[3] as Array).erase(kind)
				s[1][j] = kind
				out.append(s)
	var loose := []
	for i in model.sectors.size():
		var to := int(model.sectors[i].next[state[0][i]])
		if to != int(state[0][i]) and not _held(model, state, i):
			loose.append(i)
			var s := state.duplicate(true)
			s[0][i] = to
			out.append(s)
	if loose.size() > 1:
		var all := state.duplicate(true)
		for i in loose:
			all[0][i] = int(model.sectors[i].next[state[0][i]])
		out.append(all)
	return out

## Fewest moves from each state to any of `targets`, walking the moves backwards.
static func _distances(back: Array, targets: Array) -> Dictionary:
	var dist := {}
	var queue := []
	for t in targets:
		dist[t] = 0
		queue.append(t)
	while not queue.is_empty():
		var at: int = queue.pop_front()
		for from in back[at]:
			if not dist.has(from):
				dist[from] = int(dist[at]) + 1
				queue.append(from)
	return dist
