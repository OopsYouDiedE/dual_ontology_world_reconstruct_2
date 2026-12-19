extends RefCounted
## Search a corridor around each pair of design gates. A gate specifies the
## intended storey, not the height of each node; those come from layer 1.
const FEEL := preload("res://gameplay/player/GameFeel.tres")
const PITCH := 0.4
const LANES := 4
const LIFT := 0.075
var space: PhysicsDirectSpaceState3D
var query := PhysicsShapeQueryParameters3D.new()
var _ray_query := PhysicsRayQueryParameters3D.new()
var stats := {"no_floor": 0, "occupied": 0, "blocked_edges": 0, "nodes": 0}

func _init(state: PhysicsDirectSpaceState3D) -> void:
	space = state
	var capsule := CapsuleShape3D.new()
	capsule.radius = FEEL.movement.capsule_radius
	capsule.height = FEEL.movement.capsule_height
	query.shape = capsule
	query.collision_mask = 5 # Same world + prop mask as ShoulderPlayer3D
	_ray_query.collision_mask = 1


func _floor_at(point: Vector3) -> Variant:
	var reach := Vector3.UP * 1.6
	_ray_query.from = point + reach
	_ray_query.to = point - reach
	var hit := space.intersect_ray(_ray_query)
	if hit.is_empty() or hit.normal.y < cos(deg_to_rad(FEEL.movement.max_slope)):
		stats.no_floor += 1
		return null
	var foot: Vector3 = hit.position
	query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * (query.shape.height * 0.5 + LIFT))
	query.motion = Vector3.ZERO
	if not space.intersect_shape(query, 1).is_empty():
		stats.occupied += 1
		return null
	return foot


func _clear(a: Vector3, b: Vector3) -> bool:
	if absf(b.y - a.y) > FEEL.movement.stair_max_height:
		return false
	query.transform = Transform3D(Basis.IDENTITY, a + Vector3.UP * (query.shape.height * 0.5 + LIFT))
	query.motion = b - a
	if space.cast_motion(query)[0] < 1.0:
		return false
	# The capsule sweep checks head and sides, not a missing floor.
	var mid := (a + b) * 0.5
	var reach := Vector3.UP * FEEL.movement.stair_max_height
	_ray_query.from = mid + reach
	_ray_query.to = mid - reach
	return not space.intersect_ray(_ray_query).is_empty()


func solve(a: Vector3, b: Vector3) -> PackedVector3Array:
	var graph := AStar3D.new()
	var delta := (b - a) * Vector3(1, 0, 1)
	var steps := maxi(1, ceili(delta.length() / PITCH))
	var dir := delta.normalized() if delta.length_squared() > 1e-6 else Vector3.FORWARD
	var side := dir.cross(Vector3.UP) * PITCH
	var stride := LANES * 2 + 1
	for row in steps + 1:
		for lane in stride:
			var id := row * stride + lane
			var foot: Variant = _floor_at(a.lerp(b, float(row) / steps) + side * (lane - LANES))
			if foot == null:
				continue
			graph.add_point(id, foot)
			stats.nodes += 1
			for neighbor in [id - stride, id - 1]:
				if neighbor < 0 or (neighbor == id - 1 and lane == 0) or not graph.has_point(neighbor):
					continue
				if _clear(graph.get_point_position(neighbor), foot):
					graph.connect_points(id, neighbor)
				else:
					stats.blocked_edges += 1
	var goal := steps * stride + LANES
	if not graph.has_point(LANES) or not graph.has_point(goal):
		return PackedVector3Array()
	return graph.get_point_path(LANES, goal)
