extends RefCounted
class_name EnvRoomGraph
## Rooms and the openings between them, read from the authored structure pieces (duck-typed so
## the framework never depends on world/): floor zones are rooms, wall openings are portals,
## movers (doors, gates, shutters) sitting in an opening scale its conductance by how open they
## are. A closed door or a dropped gate conducts nothing (axiom II).

## room: {id: String, poly: PackedVector2Array (world XZ), y: float, node: Node3D}
var rooms: Array = []
## portal: {a: int, b: int (-1 = outside), centre: Vector3, normal: Vector3 (a -> b), width: float,
##          window: bool, mover: Node3D or null, base: float, authored_open: bool}
var portals: Array = []

const DOOR_CONDUCTANCE := 1.0
const WINDOW_CONDUCTANCE := 0.35
## Plan distance probed on either side of an opening to find its two rooms.
const SIDE_PROBE := 0.45

static func _poly_area(poly: PackedVector2Array) -> float:
	var n := poly.size()
	if n < 3:
		return 0.0
	var s := 0.0
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5

## Native setting-list SkeletonModifier3D nodes (TwoBoneIK3D, SpringBoneSimulator3D, ...) answer
## `in` for any property name, so they are excluded from duck typing explicitly.
static func is_floor(n: Node) -> bool:
	return not (n is SkeletonModifier3D) and "polygon" in n and "floor_thickness" in n and _poly_area(n.polygon) >= 1.0

static func is_wall(n: Node) -> bool:
	return not (n is SkeletonModifier3D) and "start_point" in n and "end_point" in n and "openings" in n and "wall_height" in n

static func is_mover(n: Node) -> bool:
	return n.has_method("plan_open_outline") and "is_open" in n

func build(root: Node) -> void:
	rooms.clear()
	portals.clear()
	if root == null:
		return
	var walls: Array = []
	var movers: Array = []
	for n in root.find_children("*", "Node3D", true, false):
		if not (n as Node3D).is_inside_tree():
			continue
		if is_floor(n):
			var xf: Transform3D = n.global_transform
			var poly := PackedVector2Array()
			for p: Vector2 in n.polygon:
				var w := xf * Vector3(p.x, 0, p.y)
				poly.append(Vector2(w.x, w.z))
			var rid := str(n.get("room_id")) if str(n.get("room_id")) != "" else str(n.name)
			rooms.append({"id": rid, "poly": poly, "y": xf.origin.y, "node": n})
		elif is_wall(n):
			walls.append(n)
		elif is_mover(n):
			movers.append(n)
	for wall in walls:
		var xf: Transform3D = wall.global_transform
		var a: Vector3 = xf * wall.start_point
		var b: Vector3 = xf * wall.end_point
		var along := b - a
		along.y = 0.0
		if along.length() < 0.01:
			continue
		var dir := along.normalized()
		var normal := Vector3(-dir.z, 0, dir.x)
		for op: Dictionary in wall.openings:
			var from := float(op.get("from", 0.0))
			var to := float(op.get("to", 0.0))
			var bottom := float(op.get("bottom", 0.0))
			var centre := a + dir * ((from + to) * 0.5)
			centre.y = a.y + bottom
			var window := bottom > 0.3
			var ra := room_at(centre + normal * SIDE_PROBE + Vector3(0, 0.3 - bottom, 0), 1.5)
			var rb := room_at(centre - normal * SIDE_PROBE + Vector3(0, 0.3 - bottom, 0), 1.5)
			if ra < 0 and rb < 0:
				continue
			var n_ab := -normal
			if ra < 0:
				ra = rb
				rb = -1
				n_ab = normal
			var portal := {"a": ra, "b": rb, "centre": centre, "normal": n_ab, "width": absf(to - from),
				"window": window, "mover": null, "base": WINDOW_CONDUCTANCE if window else DOOR_CONDUCTANCE,
				"authored_open": bool(op.get("open", not window))}
			portal.mover = _mover_for(movers, centre, absf(to - from))
			portals.append(portal)

func _mover_for(movers: Array, centre: Vector3, width: float) -> Node3D:
	var best: Node3D = null
	var best_d := maxf(0.9, width * 0.75)
	for m: Node3D in movers:
		var p := m.global_position
		var d := Vector2(p.x - centre.x, p.z - centre.z).length()
		if d < best_d:
			best_d = d
			best = m
	return best

## 0..1: how open a portal is right now (mover pose, else its authored state).
static func openness(portal: Dictionary) -> float:
	var m = portal.get("mover")
	if m != null and is_instance_valid(m):
		if "_t" in m:
			return clampf(float(m.get("_t")), 0.0, 1.0)
		return 1.0 if bool(m.get("is_open")) else 0.0
	return 1.0 if bool(portal.get("authored_open", true)) else 0.0

static func conductance(portal: Dictionary) -> float:
	return float(portal.base) * openness(portal)

## Index of the room containing `p` (plan polygon + within `reach` above its floor), else -1.
func room_at(p: Vector3, reach := 4.0) -> int:
	var best := -1
	var best_dy := INF
	var q := Vector2(p.x, p.z)
	for i in rooms.size():
		var r: Dictionary = rooms[i]
		var dy := p.y - float(r.y)
		if dy < -0.6 or dy > reach:
			continue
		if Geometry2D.is_point_in_polygon(q, r.poly) and absf(dy) < best_dy:
			best_dy = absf(dy)
			best = i
	return best

func room_id(index: int) -> String:
	return str(rooms[index].id) if index >= 0 and index < rooms.size() else ""

func floor_y(index: int, fallback: float) -> float:
	return float(rooms[index].y) if index >= 0 and index < rooms.size() else fallback

## Strongest path factor from `src` to every room: product of conductances × hop decay.
func reach_from(src: int, hop_decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(rooms.size())
	if src < 0 or src >= rooms.size():
		return out
	out[src] = 1.0
	var frontier: Array = [src]
	var rounds := 0
	while not frontier.is_empty() and rounds < 32:
		rounds += 1
		var next: Array = []
		for r in frontier:
			for p: Dictionary in portals:
				if p.b < 0:
					continue
				var other := -1
				if p.a == r:
					other = p.b
				elif p.b == r:
					other = p.a
				if other < 0:
					continue
				var v: float = out[r] * conductance(p) * hop_decay
				if v > out[other] + 0.0001:
					out[other] = v
					next.append(other)
		frontier = next
	return out

## Portals touching room `index`.
func portals_of(index: int) -> Array:
	return portals.filter(func(p): return p.a == index or p.b == index)
