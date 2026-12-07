extends RefCounted
class_name ObservationOptics
## Geometry of the observation-hold mechanic, on the CPU (no pixels are read back): light grades,
## view cones, the one-bounce fold over a mirror, and line-of-sight rays through the physics space.

const GRADE_NONE := 0
## Enough light to see by: a thing here keeps still only while somebody watches it.
const GRADE_GLOW := 1
## Enough light to hold a thing in place by itself.
const GRADE_HOLD := 2

## A ray counts as arriving when it stops this close to its target (the target sits on a surface).
const ARRIVE := 0.06

static func mirror_point(p: Vector3, plane_origin: Vector3, plane_normal: Vector3) -> Vector3:
	return p - 2.0 * (p - plane_origin).dot(plane_normal) * plane_normal

## One bounce source → glass → target. `glass` is centred on the pane and faces its local +Z;
## `half_size` is half the pane's width and height. Returns {} when the pane does not carry the
## path (either end behind the glass, or the bounce falls outside the frame), else
## {point: where it meets the glass, length: the folded path length}.
static func fold_point(source: Vector3, target: Vector3, glass: Transform3D, half_size: Vector2) -> Dictionary:
	var n := glass.basis.z.normalized()
	var ds := (source - glass.origin).dot(n)
	var dt := (target - glass.origin).dot(n)
	if ds <= 0.001 or dt <= 0.001:
		return {}
	var image := source - 2.0 * ds * n
	var hit := image.lerp(target, ds / (ds + dt))
	var rel := hit - glass.origin
	if absf(rel.dot(glass.basis.x.normalized())) > half_size.x or absf(rel.dot(glass.basis.y.normalized())) > half_size.y:
		return {}
	return {"point": hit, "length": source.distance_to(hit) + hit.distance_to(target)}

static func in_cone(origin: Vector3, forward: Vector3, point: Vector3, half_angle_deg: float) -> bool:
	var to := point - origin
	if to.length_squared() < 0.0001:
		return true
	return forward.normalized().dot(to.normalized()) >= cos(deg_to_rad(half_angle_deg))

## Nothing solid between `a` and `b`. Colliders under any node of `pass_through` (the watcher's
## own body, the lamp, the thing being looked at) are stepped over.
static func segment_clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, pass_through: Array = [], mask := 1) -> bool:
	if space == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(a, b, mask)
	var exclude: Array[RID] = []
	for i in 8:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return true
		if (hit.position as Vector3).distance_to(b) <= ARRIVE:
			return true
		if not _under_any(hit.collider as Node, pass_through):
			return false
		exclude.append(hit.rid)
	return false

static func _under_any(node: Node, roots: Array) -> bool:
	while node != null:
		if roots.has(node):
			return true
		node = node.get_parent()
	return false
