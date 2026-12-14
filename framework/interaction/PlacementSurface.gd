@tool
extends RefCounted
## A support plane in world space. The origin is its centre, cells are possible
## footprint centres (one for a free drop). All surfaces share this query.
const GAP := 0.012
const STACK_LIMIT := 5
const STACK_GAP := 0.002
const BLOCKED := Vector2(-1, 0)
var level_at: Callable
var _levels := {}

var frame: Transform3D
var size: Vector3
var span: Vector2
var pitch: Vector2
var cells: Vector2i
var enabled: bool
var available: Callable
var _space: PhysicsDirectSpaceState3D
var _ray := PhysicsRayQueryParameters3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _box := BoxShape3D.new()


func _init() -> void:
	_query.shape = _box
	_query.collision_mask = 5
	_ray.collision_mask = 5


func setup(actor: Node, dimensions: Vector3) -> void:
	_space = actor.get_world_3d().direct_space_state
	var ignore: Array[RID] = [actor.get_rid()]
	if actor.held_two_handed is CollisionObject3D:
		ignore.append(actor.held_two_handed.get_rid())
	_ray.exclude = ignore
	_query.exclude = ignore
	_ray.from = actor.global_position + Vector3.UP * 1.10
	size = dimensions
	frame = Transform3D.IDENTITY
	span = Vector2.INF
	pitch = Vector2.ONE
	cells = Vector2i.ONE
	enabled = true
	available = Callable()
	level_at = Callable()
	_levels.clear()


func grid(center: Transform3D, bounds: Vector2, spacing: Vector2) -> void:
	frame = center
	span = bounds
	pitch = spacing
	var travel := span - Vector2(size.x, size.z)
	cells = Vector2i((travel / pitch + Vector2.ONE * 0.0001).floor()) + Vector2i.ONE
	cells = cells.max(Vector2i.ONE)


func count() -> int:
	return cells.x * cells.y


func index_of(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= cells.x or cell.y >= cells.y:
		return -1
	return cell.y * cells.x + cell.x


func cell_at(index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(index % cells.x, index / cells.x)


func nearest(target: Vector3) -> int:
	var p := frame.affine_inverse() * target
	var last := cells - Vector2i.ONE
	var at := Vector2(p.x, p.z) / pitch + Vector2(last) * 0.5
	return index_of(Vector2i(roundi(at.x), roundi(at.y)).clamp(Vector2i.ZERO, last))


## x is the zero-based tier, y is its height above the supporting plane.
static func above(base: Dictionary, stackable := true) -> Vector2:
	if base.is_empty():
		return Vector2.ZERO
	var next := int(base.tier) + 1
	if not stackable or not base.stackable or next >= STACK_LIMIT:
		return BLOCKED
	return Vector2(next, float(base.rise) + float(base.height) + STACK_GAP)


func set_level(index: int, value: Vector2) -> void:
	_levels[index] = value


func level(index: int) -> Vector2:
	if not _levels.has(index) and level_at.is_valid():
		set_level(index, level_at.call(cell_at(index)))
	return _levels.get(index, Vector2.ZERO)


func tier(index: int) -> int:
	return int(level(index).x)


static func grid_offset(cell: Vector2i, shape: Vector2i, spacing: Vector2) -> Vector2:
	return (Vector2(cell) - Vector2(shape - Vector2i.ONE) * 0.5) * spacing


func pose(index: int) -> Transform3D:
	var at := grid_offset(cell_at(index), cells, pitch)
	return frame.translated_local(Vector3(at.x, level(index).y, at.y))


func ignore_for_reach(bodies: Array[RigidBody3D]) -> void:
	var exclude := _ray.exclude
	for body in bodies:
		exclude.append(body.get_rid())
	_ray.exclude = exclude


func accepts(index: int) -> bool:
	if not enabled or index < 0 or index >= count() or tier(index) < 0:
		return false
	if available.is_valid() and not available.call(cell_at(index)):
		return false
	var surface := pose(index)
	var offset := frame.basis.inverse() * (surface.origin - frame.origin)
	if absf(offset.x) * 2 + size.x > span.x + 0.0001 or absf(offset.z) * 2 + size.z > span.y + 0.0001:
		return false
	_ray.to = Vector3(surface.origin.x, _ray.from.y, surface.origin.z)
	if not _space.intersect_ray(_ray).is_empty():
		return false
	_box.size = (size - Vector3.ONE * 0.008).max(Vector3.ONE * 0.001)
	_query.transform = surface.translated_local(Vector3.UP * (size.y * 0.5 + GAP))
	return _space.intersect_shape(_query, 1).is_empty()


## First cycle prefers a lower tier, subsequent presses visit all free cells.
func next_free(start: int, prefer_low: bool) -> int:
	var best := -1
	for step in range(1, count()):
		var index := (start + step) % count()
		if not accepts(index):
			continue
		if not prefer_low or tier(index) == 0:
			return index
		if best < 0 or tier(index) < tier(best):
			best = index
	return best


## Negative preferred cell selects the first fit in reading order.
func find_free(preferred := Vector2i(-1, -1)) -> Vector2i:
	var best := Vector2i(-1, -1)
	var distance := INF
	for i in count():
		var cell := cell_at(i)
		var d := cell.distance_squared_to(preferred)
		if d >= distance or not accepts(i):
			continue
		if preferred.x < 0 or d == 0:
			return cell
		distance = d
		best = cell
	return best
