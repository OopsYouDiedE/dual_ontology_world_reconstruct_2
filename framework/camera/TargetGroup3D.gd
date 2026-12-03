class_name TargetGroup3D
extends Node3D
## Cinemachine 3.x CinemachineTargetGroup equivalent for Godot 4.7.
## Maintains a weighted list of 3D targets, computing weighted centroid, bounding sphere radius,
## AABB bounding box, and framing distance for multi-target / dialogue / interaction composition.


class Member extends RefCounted:
	var node: Node3D = null
	var weight: float = 1.0
	var radius: float = 0.5


## Automatically calls refresh() every frame in _process when inside the SceneTree.
@export var auto_refresh: bool = true

## Latest computed weighted centroid (also mirrored to global_position / position).
var centroid: Vector3 = Vector3.ZERO
## Latest computed bounding sphere radius enclosing all active members and their radii.
var bounding_radius: float = 0.0
## Latest computed world-space AABB enclosing all active members and their radii.
var bounding_box: AABB = AABB()

var _members: Array[Member] = []


func _process(_delta: float) -> void:
	if auto_refresh:
		refresh()


func add_member(node: Node3D, weight: float = 1.0, radius: float = 0.5) -> void:
	if node == null or not is_instance_valid(node):
		return
	for m: Member in _members:
		if m.node == node:
			m.weight = maxf(weight, 0.0)
			m.radius = maxf(radius, 0.0)
			return
	var entry: Member = Member.new()
	entry.node = node
	entry.weight = maxf(weight, 0.0)
	entry.radius = maxf(radius, 0.0)
	_members.append(entry)


func remove_member(node: Node3D) -> void:
	var i: int = _members.size() - 1
	while i >= 0:
		if _members[i].node == node or not is_instance_valid(_members[i].node):
			_members.remove_at(i)
		i -= 1


func set_member_weight(node: Node3D, weight: float) -> void:
	var clamped_weight: float = maxf(weight, 0.0)
	for m: Member in _members:
		if m.node == node:
			m.weight = clamped_weight
			return


func set_member_radius(node: Node3D, radius: float) -> void:
	var clamped_radius: float = maxf(radius, 0.0)
	for m: Member in _members:
		if m.node == node:
			m.radius = clamped_radius
			return


func clear_members() -> void:
	_members.clear()
	bounding_radius = 0.0
	bounding_box = AABB()


func get_member_count() -> int:
	return _members.size()


func get_members() -> Array[Member]:
	return _members.duplicate()


func refresh() -> void:
	var total_weight: float = 0.0
	var weighted_sum: Vector3 = Vector3.ZERO
	var valid_positions: Array[Vector3] = []
	var valid_radii: Array[float] = []

	var i: int = _members.size() - 1
	while i >= 0:
		var m: Member = _members[i]
		if m.node == null or not is_instance_valid(m.node):
			_members.remove_at(i)
			i -= 1
			continue
		if m.weight > 0.0:
			var pos: Vector3 = m.node.global_position if m.node.is_inside_tree() else m.node.position
			weighted_sum += pos * m.weight
			total_weight += m.weight
			valid_positions.append(pos)
			valid_radii.append(m.radius)
		i -= 1

	if total_weight <= 0.0 or valid_positions.is_empty():
		bounding_radius = 0.0
		bounding_box = AABB(centroid, Vector3.ZERO)
		return

	centroid = weighted_sum / total_weight
	if is_inside_tree():
		global_position = centroid
	else:
		position = centroid

	var max_rad: float = 0.0
	var has_box: bool = false
	var box: AABB = AABB()

	for idx: int in range(valid_positions.size()):
		var p: Vector3 = valid_positions[idx]
		var r: float = valid_radii[idx]
		var dist_with_rad: float = centroid.distance_to(p) + r
		if dist_with_rad > max_rad:
			max_rad = dist_with_rad

		var r_vec: Vector3 = Vector3(r, r, r)
		var member_box: AABB = AABB(p - r_vec, r_vec * 2.0)
		if not has_box:
			box = member_box
			has_box = true
		else:
			box = box.merge(member_box)

	bounding_radius = max_rad
	bounding_box = box


func compute_framing_distance(fov_deg: float, aspect: float, padding: float = 1.15) -> float:
	var clamped_fov: float = clampf(fov_deg, 1.0, 179.0)
	var half_v_fov: float = deg_to_rad(clamped_fov) * 0.5
	var half_h_fov: float = atan(tan(half_v_fov) * maxf(aspect, 0.01))
	var limiting_half_fov: float = minf(half_v_fov, half_h_fov)
	var sin_half: float = maxf(sin(limiting_half_fov), 0.001)
	var padded_radius: float = maxf(bounding_radius, 0.01) * maxf(padding, 1.0)
	return padded_radius / sin_half
