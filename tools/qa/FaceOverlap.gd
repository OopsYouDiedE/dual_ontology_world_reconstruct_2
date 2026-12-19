extends RefCounted
## Coplanar triangle pairs. Use spatial cells rather than plane rounding: a
## rotated kit can straddle a quantization boundary. Only the first shared cell
## owns a pair. Opposing faces are reported separately as potential butt joints.
const CELL := 0.6
const EPS := 0.00015
const MIN_AREA := 0.00001
var vertices: PackedVector3Array
var normals := PackedVector3Array()
var bounds: Array[AABB] = []
var groups := {}
var sampled_pairs := 0
var sampled_mixed := 0
var contacts := 0
var overlaps := 0

static func _flat(v: Vector3, axis: int) -> Vector2:
	return Vector2(v[(axis + 1) % 3], v[(axis + 2) % 3])


static func area(a: Vector3, b: Vector3, c: Vector3, d: Vector3, e: Vector3, f: Vector3) -> float:
	var normal := (b - a).cross(c - a).normalized()
	if normal.is_zero_approx():
		return 0.0
	if absf(normal.dot(d - a)) > EPS or absf(normal.dot(e - a)) > EPS or absf(normal.dot(f - a)) > EPS:
		return 0.0
	var axis := normal.abs().max_axis_index()
	var left := PackedVector2Array([Vector2.ZERO, _flat(b-a, axis), _flat(c-a, axis)])
	var right := PackedVector2Array([_flat(d-a, axis), _flat(e-a, axis), _flat(f-a, axis)])
	var polygons := Geometry2D.intersect_polygons(left, right)
	if polygons.is_empty():
		return 0.0
	var poly := polygons[0]
	var twice := 0.0
	for i in poly.size():
		twice += poly[i-1].cross(poly[i])
	return absf(twice) * 0.5 / absf(normal[axis])


func _sample(city, i: int, j: int) -> Variant:
	if not city.first_hits.has(i):
		return null
	var axis := normals[j].abs().max_axis_index()
	var origin := vertices[j * 3]
	var b := _flat(vertices[j * 3 + 1] - origin, axis)
	var c := _flat(vertices[j * 3 + 2] - origin, axis)
	for point: Vector3 in city.first_hits[i]:
		if Geometry2D.point_is_inside_triangle(_flat(point - origin, axis), Vector2.ZERO, b, c):
			return point
	return null


func _compare(city, i: int, j: int) -> void:
	var dot := normals[i].dot(normals[j])
	if absf(dot) < 0.999999:
		return
	var a := i * 3
	var b := j * 3
	if absf(normals[i].dot(vertices[b] - vertices[a])) > EPS:
		return
	var size := area(vertices[a], vertices[a+1], vertices[a+2], vertices[b], vertices[b+1], vertices[b+2])
	if size < MIN_AREA:
		return
	if dot < 0.0:
		contacts += 1
		return
	overlaps += 1
	var key := "%s | %s" % [city.owner_of(j), city.owner_of(i)]
	if not groups.has(key):
		groups[key] = {"pairs": 0, "max_m2": 0.0}
	var group: Dictionary = groups[key]
	group.pairs += 1
	var observed: Variant = _sample(city, i, j)
	if observed == null:
		observed = _sample(city, j, i)
	if observed != null:
		sampled_pairs += 1
		if not group.has("sampled"):
			group.sampled = []
		var first: String = city.finish_of(j)
		var second: String = city.finish_of(i)
		if first != second:
			sampled_mixed += 1
		group.sampled.append([j, i, str(observed), size, first, second])
	if size > group.max_m2:
		group.max_m2 = size
		group.faces = [j, i]
		group.location = str(bounds[i].intersection(bounds[j]).get_center())


func scan(city) -> Dictionary:
	groups = {}
	overlaps = 0
	contacts = 0
	sampled_pairs = 0
	sampled_mixed = 0
	vertices = city.vertices
	var grid := {}
	var count := vertices.size() / 3
	bounds.resize(count)
	normals.resize(count)
	for i in count:
		var a := vertices[i*3]
		var b := vertices[i*3+1]
		var c := vertices[i*3+2]
		var cross := (b-a).cross(c-a)
		if cross.length_squared() < 4.0 * MIN_AREA * MIN_AREA:
			continue
		normals[i] = cross.normalized()
		var box := AABB(a, Vector3.ZERO).expand(b).expand(c).grow(EPS)
		bounds[i] = box
		var lo := Vector3i((box.position / CELL).floor())
		var hi := Vector3i((box.end / CELL).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var cell := Vector3i(x, y, z)
					if not grid.has(cell):
						grid[cell] = []
					var bucket: Array = grid[cell]
					for j: int in bucket:
						if not box.intersects(bounds[j]):
							continue
						var first := box.position.max(bounds[j].position)
						if Vector3i((first / CELL).floor()) == cell:
							_compare(city, i, j)
					bucket.append(i)
	return {"triangles": count, "overlaps": overlaps, "contacts": contacts, "sampled_pairs": sampled_pairs, "sampled_mixed": sampled_mixed, "groups": groups}
