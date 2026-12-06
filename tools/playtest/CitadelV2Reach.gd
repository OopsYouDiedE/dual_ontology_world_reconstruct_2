extends RefCounted
class_name CitadelV2Reach
## Physics-true walkability scan for the Citadel V2 level (no white-box cheating of the
## macro graph): samples real colliders with downward rays + player-capsule queries,
## then runs Dijkstra on the resulting floor lattice. Used by the player-evaluation tools.

const STEP := 0.4
const MIN_XZ := -72.0
const MAX_XZ := 72.0
const TOP_Y := 34.0
const BOT_Y := -18.0
const MAX_STEP_UP := 0.45  # step-assist climbs risers up to ~0.34 m; 0.4 m lattice samples stairs every ~1.5 treads
const JUMP_UP := 0.8
const JUMP_REACH := 2.3  # sprint jump: 4.8 m/s launch ~ 1.0 s air time
const DROP_MAX := 6.0
const CAPSULE_R := 0.29
const CAPSULE_H := 1.38
const FLOOR_NY := 0.64

var space: PhysicsDirectSpaceState3D
var shape := CapsuleShape3D.new()
var cols := 0
var nodes_pos: PackedVector3Array = PackedVector3Array()
var col_nodes: Dictionary = {}  # Vector2i -> Array[int]
var adj: Array = []  # per node: Array of [to, cost, kind] ; kind 0 walk,1 jump,2 drop
var stats := {}
var rim := PackedByteArray()  # 1 = node hugs a wall/edge (open neighbours < 8); planner keeps to lane centres
var ox := 0.0   # lattice origin offset (x, z) -- the fold is scanned around its own origin
var oz := 0.0
var blocked := {}  # node id -> true; learned from the real controller getting stuck

func _init() -> void:
	shape.radius = CAPSULE_R
	shape.height = CAPSULE_H

func scan(p_space: PhysicsDirectSpaceState3D, p_ox: float = 0.0, p_oz: float = 0.0) -> void:
	space = p_space
	ox = p_ox
	oz = p_oz
	nodes_pos = PackedVector3Array()
	col_nodes.clear()
	adj.clear()
	cols = int((MAX_XZ - MIN_XZ) / STEP) + 1
	for ix in range(cols):
		for iz in range(cols):
			var x := ox + MIN_XZ + ix * STEP
			var z := oz + MIN_XZ + iz * STEP
			var y := TOP_Y
			var list: Array = []
			var guard := 0
			while y > BOT_Y and guard < 10:
				guard += 1
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, BOT_Y, z), 1)
				var hit := space.intersect_ray(q)
				if hit.is_empty():
					break
				var hp: Vector3 = hit["position"]
				var n: Vector3 = hit["normal"]
				if n.y >= FLOOR_NY and _clear_at(hp):
					list.append(nodes_pos.size())
					nodes_pos.append(hp)
				y = hp.y - 0.12
			if not list.is_empty():
				col_nodes[Vector2i(ix, iz)] = list
	rim.resize(nodes_pos.size())
	rim.fill(0)
	adj.resize(nodes_pos.size())
	for i in range(adj.size()):
		adj[i] = []
	_link()
	stats = {"nodes": nodes_pos.size(), "columns": col_nodes.size()}

func _clear_at(foot: Vector3) -> bool:
	var qp := PhysicsShapeQueryParameters3D.new()
	qp.shape = shape
	qp.collision_mask = 1
	qp.transform = Transform3D(Basis.IDENTITY, foot + Vector3(0, CAPSULE_H * 0.5 + 0.34, 0))
	qp.margin = 0.0
	return space.intersect_shape(qp, 1).is_empty()

var _sweep := SphereShape3D.new()

## Sweep a low sphere (catches kerbs/lips a body-height ray would miss) along p->q.
func _sweep_blocked(p: Vector3, q: Vector3) -> bool:
	_sweep.radius = 0.2
	var qp := PhysicsShapeQueryParameters3D.new()
	qp.shape = _sweep
	qp.collision_mask = 1
	qp.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.55, 0))
	qp.motion = q - p
	var r := space.cast_motion(qp)
	return r.size() >= 2 and r[0] < 0.999

func _ray_blocked(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return not space.intersect_ray(q).is_empty()

func _link() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
	for key: Vector2i in col_nodes.keys():
		for i: int in col_nodes[key]:
			var p := nodes_pos[i]
			var open_dirs := 0
			for d: Vector2i in dirs:
				for sgn in [1, -1]:
					var k2: Vector2i = key + d * sgn
					if col_nodes.has(k2):
						for j: int in col_nodes[k2]:
							if absf(nodes_pos[j].y - p.y) <= MAX_STEP_UP:
								open_dirs += 1
								break
			for d: Vector2i in dirs:
				var k2: Vector2i = key + d
				if not col_nodes.has(k2):
					continue
				for j: int in col_nodes[k2]:
					var q := nodes_pos[j]
					var dy := q.y - p.y
					if absf(dy) > MAX_STEP_UP:
						continue
					var dist := Vector2(p.x - q.x, p.z - q.z).length()
					# body-height sweep to catch thin walls between lattice points
					if i < j and not _ray_blocked(p + Vector3(0, 0.5, 0), q + Vector3(0, 0.5, 0)) and not _sweep_blocked(p, q):
						adj[i].append([j, dist, 0])
						adj[j].append([i, dist, 0])
			if open_dirs < 8:
				rim[i] = 1
				_edge_moves(i, key)

func _edge_moves(i: int, key: Vector2i) -> void:
	var p := nodes_pos[i]
	var r := int(ceil(JUMP_REACH / STEP))
	var best := {}  # (sector*2+kind) -> [hd, j]
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if dx == 0 and dz == 0:
				continue
			var k2 := key + Vector2i(dx, dz)
			if not col_nodes.has(k2):
				continue
			var hd := Vector2(dx, dz).length() * STEP
			if hd > JUMP_REACH:
				continue
			var sector := int(floor((atan2(float(dz), float(dx)) + PI) / (TAU / 12.0))) % 12
			for j: int in col_nodes[k2]:
				var dy := nodes_pos[j].y - p.y
				if dy > JUMP_UP or dy < -DROP_MAX:
					continue
				if hd < 1.1 and absf(dy) <= MAX_STEP_UP:
					continue
				var kind := 1 if dy >= -1.0 else 2
				if kind == 1 and hd < 1.1:
					continue
				if kind == 2 and hd > 1.6:
					continue
				var bk := sector * 2 + (kind - 1)
				if not best.has(bk) or hd < best[bk][0]:
					best[bk] = [hd, j, kind]
	for bk in best.keys():
		var e: Array = best[bk]
		var q := nodes_pos[e[1]]
		if _ray_blocked(p + Vector3(0, 1.1, 0), q + Vector3(0, 1.1, 0)):
			continue
		# a knee/waist-high rail on the take-off side stops a leap or step-off that a head-height ray misses
		if _sweep_blocked(p, Vector3(q.x, p.y, q.z)):
			continue
		# a sane player takes the stairs rather than a long step-off: drops cost extra per metre beyond 2 m
		var fall_pen := maxf(0.0, p.y - q.y - 1.2) * 20.0 if e[2] == 2 else 0.0
		adj[i].append([e[1], e[0] + (0.5 if e[2] == 2 else 0.0) + fall_pen, e[2]])

## A real player that bumps into something invisible to the lattice avoids that spot next time.
func block_around(p: Vector3, radius := 1.3) -> int:
	var n := 0
	for i in range(nodes_pos.size()):
		var q := nodes_pos[i]
		if Vector2(q.x - p.x, q.z - p.z).length() <= radius and absf(q.y - p.y) < 1.6:
			blocked[i] = true
			n += 1
	return n

## A leap the real controller keeps missing is dropped from the plan (the player learns to avoid it).
func ban_edge(a: int, b: int) -> void:
	adj[a] = adj[a].filter(func(e: Array) -> bool: return e[0] != b)

func ban_jumps_near(p: Vector3, radius: float) -> void:
	for i in range(nodes_pos.size()):
		var q := nodes_pos[i]
		if Vector2(q.x - p.x, q.z - p.z).length() <= radius and absf(q.y - p.y) < 1.2:
			adj[i] = adj[i].filter(func(e: Array) -> bool: return e[2] != 1)

func nearest_node(p: Vector3, max_h := 3.0, max_dy := 2.5) -> int:
	var best := -1
	var bd := 1e9
	var ix := int(round((p.x - ox - MIN_XZ) / STEP))
	var iz := int(round((p.z - oz - MIN_XZ) / STEP))
	var r := int(ceil(max_h / STEP))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := Vector2i(ix + dx, iz + dz)
			if not col_nodes.has(k):
				continue
			for j: int in col_nodes[k]:
				var q := nodes_pos[j]
				if absf(q.y - p.y) > max_dy or blocked.has(j):
					continue
				var d := Vector2(q.x - p.x, q.z - p.z).length() + absf(q.y - p.y) * 0.5
				if d < bd and d <= max_h:
					bd = d
					best = j
	return best

## Dijkstra; cost = metres, jump adds 3m, drop adds 1m. Returns {dist, prev, kind_prev}.
func dijkstra(src: int, allow_jump := true, allow_drop := true) -> Dictionary:
	var n := nodes_pos.size()
	var dist := PackedFloat64Array()
	dist.resize(n)
	dist.fill(INF)
	var prev := PackedInt32Array()
	prev.resize(n)
	prev.fill(-1)
	var pk := PackedByteArray()
	pk.resize(n)
	var heap_d: Array[float] = []
	var heap_i: Array[int] = []
	dist[src] = 0.0
	_push(heap_d, heap_i, 0.0, src)
	while not heap_i.is_empty():
		var top := _pop(heap_d, heap_i)
		var u: int = top[1]
		if top[0] > dist[u] + 1e-6:
			continue
		for e: Array in adj[u]:
			var kind: int = e[2]
			if kind == 1 and not allow_jump:
				continue
			if kind == 2 and not allow_drop:
				continue
			var c: float = e[1] + (3.0 if kind == 1 else (1.0 if kind == 2 else 0.0)) + (1.2 if rim[e[0]] == 1 else 0.0)
			var v: int = e[0]
			if blocked.has(v):
				continue
			if dist[u] + c < dist[v]:
				dist[v] = dist[u] + c
				prev[v] = u
				pk[v] = kind
				_push(heap_d, heap_i, dist[v], v)
	return {"dist": dist, "prev": prev, "kind": pk}

func path_to(res: Dictionary, dst: int) -> Array:
	var out: Array = []
	var cur := dst
	var prev: PackedInt32Array = res["prev"]
	var kinds: PackedByteArray = res["kind"]
	while cur != -1:
		out.append({"pos": nodes_pos[cur], "kind": int(kinds[cur]), "id": cur})
		cur = prev[cur]
	out.reverse()
	return out

func _push(hd: Array[float], hi: Array[int], d: float, i: int) -> void:
	hd.append(d)
	hi.append(i)
	var c := hd.size() - 1
	while c > 0:
		var p := (c - 1) >> 1
		if hd[p] <= hd[c]:
			break
		var td := hd[p]; hd[p] = hd[c]; hd[c] = td
		var ti := hi[p]; hi[p] = hi[c]; hi[c] = ti
		c = p

func _pop(hd: Array[float], hi: Array[int]) -> Array:
	var r := [hd[0], hi[0]]
	var ld: float = hd.pop_back()
	var li: int = hi.pop_back()
	if not hd.is_empty():
		hd[0] = ld
		hi[0] = li
		var c := 0
		var n := hd.size()
		while true:
			var l := c * 2 + 1
			var rr := l + 1
			var m := c
			if l < n and hd[l] < hd[m]:
				m = l
			if rr < n and hd[rr] < hd[m]:
				m = rr
			if m == c:
				break
			var td := hd[m]; hd[m] = hd[c]; hd[c] = td
			var ti := hi[m]; hi[m] = hi[c]; hi[c] = ti
			c = m
	return r
