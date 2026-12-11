class_name ThirdPersonFollow3D
extends CameraBodyComponent3D
## Three-pivot over-the-shoulder follow rig (Origin -> Shoulder -> Hand -> Camera)
## with heading-local 3-axis damping, smooth shoulder swap, and sphere-cast anti-clipping.

@export var shoulder_offset: Vector3 = Vector3(0.5, 0.4, 0.0)
@export var vertical_arm_length: float = 0.4
## 1.0 = right shoulder (+X), 0.0 = left shoulder (-X).
@export_range(0.0, 1.0, 0.01) var camera_side: float = 1.0
@export_range(0.0, 5.0, 0.01) var side_switch_damp_time: float = 0.25
## Distance behind Hand along local +Z (camera looks along -Z).
@export_range(0.0, 50.0, 0.05) var camera_distance: float = 4.0
## Heading-local exponential damp times: X = lateral, Y = vertical, Z = forward/back.
@export var damping: Vector3 = Vector3(0.1, 0.5, 0.3)

@export_group("Obstacle Avoidance")
@export var avoid_obstacles: bool = true
@export_flags_3d_physics var collision_mask: int = 1
@export_range(0.05, 2.0, 0.01) var camera_radius: float = 0.2
## Fast pull-in damp time when entering obstruction (0 = instant).
@export_range(0.0, 5.0, 0.01) var damping_into_collision: float = 0.0
## Slow recovery damp time when obstruction clears.
@export_range(0.0, 5.0, 0.01) var damping_from_collision: float = 0.5
@export var ignore_follow_target_collider: bool = true

var _initialized: bool = false
var _damped_follow_pos: Vector3 = Vector3.ZERO
var _current_side: float = 1.0
var _current_collision_distance: float = -1.0
var _last_rig: Dictionary = {
	"origin": Vector3.ZERO,
	"shoulder": Vector3.ZERO,
	"hand": Vector3.ZERO,
	"camera": Vector3.ZERO,
}

var _sphere_shape: SphereShape3D = null
var _shape_query: PhysicsShapeQueryParameters3D = null
var _cached_obstacle_fraction: float = 1.0
var _probe_pending: bool = false
var _probe_vcam: VirtualCamera3D = null
var _probe_hand_pos: Vector3 = Vector3.ZERO
var _probe_desired_cam_pos: Vector3 = Vector3.ZERO


func _physics_process(_delta: float) -> void:
	if not avoid_obstacles or not _probe_pending:
		return
	if _probe_vcam == null or not is_instance_valid(_probe_vcam):
		_probe_pending = false
		return
	_cached_obstacle_fraction = _cast_obstacle_fraction(_probe_vcam, _probe_hand_pos, _probe_desired_cam_pos)


## Toggles between right shoulder (1.0) and left shoulder (0.0).
func swap_shoulder() -> void:
	camera_side = 0.0 if camera_side >= 0.5 else 1.0


## Returns the 4 world-space rig pivot positions: origin, shoulder, hand, camera.
func get_rig_positions(vcam: VirtualCamera3D) -> Dictionary:
	if vcam == null or vcam.follow_target == null:
		return _last_rig.duplicate()
	var target_xform: Transform3D = get_safe_target_transform(vcam.follow_target)
	var up: Vector3 = Vector3.UP
	if vcam.get_camera_state() != null and vcam.get_camera_state().reference_up.length_squared() > 1e-8:
		up = vcam.get_camera_state().reference_up.normalized()
	var origin: Vector3 = _damped_follow_pos if _initialized else target_xform.origin
	var side_val: float = _current_side if _initialized else clampf(camera_side, 0.0, 1.0)
	var dist_val: float = _current_collision_distance if _current_collision_distance >= 0.0 else camera_distance
	return _compute_rig_geometry(origin, target_xform.basis, up, side_val, dist_val)


func mutate_state(vcam: VirtualCamera3D, state: CameraState3D, delta: float) -> void:
	if vcam == null or vcam.follow_target == null or state == null:
		return

	var target_xform: Transform3D = get_safe_target_transform(vcam.follow_target)
	var target_pos: Vector3 = target_xform.origin
	var target_basis: Basis = target_xform.basis.orthonormalized()
	var up: Vector3 = state.reference_up.normalized() if state.reference_up.length_squared() > 1e-8 else Vector3.UP
	var heading_basis: Basis = compute_heading_basis(target_basis, up)

	if not _initialized:
		_damped_follow_pos = target_pos
		_current_side = clampf(camera_side, 0.0, 1.0)
		_current_collision_distance = camera_distance
		_initialized = true
	else:
		var world_delta: Vector3 = target_pos - _damped_follow_pos
		var local_delta: Vector3 = heading_basis.inverse() * world_delta
		var damped_local: Vector3 = CameraDamper3D.damp_vec3(Vector3.ZERO, local_delta, damping, delta)
		_damped_follow_pos += heading_basis * damped_local
		_current_side = CameraDamper3D.damp_float(_current_side, clampf(camera_side, 0.0, 1.0), side_switch_damp_time, delta)

	var rig: Dictionary = _compute_rig_geometry(_damped_follow_pos, target_basis, up, _current_side, camera_distance)
	var hand_pos: Vector3 = rig["hand"] as Vector3
	var desired_cam_pos: Vector3 = rig["camera"] as Vector3

	var resolved_distance: float = camera_distance
	if avoid_obstacles and camera_distance > 1e-4:
		var obstacle_dist: float = _resolve_obstacle_distance(vcam, hand_pos, desired_cam_pos)
		if _current_collision_distance < 0.0:
			_current_collision_distance = obstacle_dist
		else:
			var col_damp: float = damping_into_collision if obstacle_dist < _current_collision_distance else damping_from_collision
			_current_collision_distance = CameraDamper3D.damp_float(_current_collision_distance, obstacle_dist, col_damp, delta)
		resolved_distance = _current_collision_distance
	else:
		_current_collision_distance = camera_distance

	var arm_vec: Vector3 = desired_cam_pos - hand_pos
	var final_cam_pos: Vector3 = hand_pos
	if arm_vec.length_squared() > 1e-8:
		final_cam_pos = hand_pos + arm_vec.normalized() * resolved_distance

	rig["camera"] = final_cam_pos
	_last_rig = rig

	state.raw_position = final_cam_pos
	state.raw_orientation = target_basis.get_rotation_quaternion().normalized()


func on_transition_from(_vcam: VirtualCamera3D, _from_state: CameraState3D, _delta: float) -> void:
	reset_camera_state()


func on_target_warped(delta_pos: Vector3) -> void:
	if _initialized:
		_damped_follow_pos += delta_pos


func reset_camera_state() -> void:
	_initialized = false
	_current_side = clampf(camera_side, 0.0, 1.0)
	_current_collision_distance = -1.0
	_cached_obstacle_fraction = 1.0
	_probe_pending = false
	_probe_vcam = null


func _compute_rig_geometry(
	origin: Vector3,
	target_basis: Basis,
	up: Vector3,
	side_val: float,
	distance: float
) -> Dictionary:
	var ortho_basis: Basis = target_basis.orthonormalized()
	var heading_basis: Basis = compute_heading_basis(ortho_basis, up)
	var side_sign: float = lerpf(-1.0, 1.0, clampf(side_val, 0.0, 1.0))

	var shoulder: Vector3 = origin + heading_basis * Vector3(
		shoulder_offset.x * side_sign,
		shoulder_offset.y,
		shoulder_offset.z
	)
	var hand: Vector3 = shoulder + ortho_basis * Vector3(0.0, vertical_arm_length, 0.0)
	var camera_pos: Vector3 = hand + ortho_basis * Vector3(0.0, 0.0, distance)

	return {
		"origin": origin,
		"shoulder": shoulder,
		"hand": hand,
		"camera": camera_pos,
	}


func _resolve_obstacle_distance(vcam: VirtualCamera3D, hand_pos: Vector3, desired_cam_pos: Vector3) -> float:
	var motion: Vector3 = desired_cam_pos - hand_pos
	var full_dist: float = motion.length()
	if full_dist <= 1e-4 or not vcam.is_inside_tree():
		return full_dist

	_probe_vcam = vcam
	_probe_hand_pos = hand_pos
	_probe_desired_cam_pos = desired_cam_pos
	_probe_pending = true

	if Engine.is_in_physics_frame():
		_cached_obstacle_fraction = _cast_obstacle_fraction(vcam, hand_pos, desired_cam_pos)
	return maxf(0.0, _cached_obstacle_fraction * full_dist)


func _cast_obstacle_fraction(vcam: VirtualCamera3D, hand_pos: Vector3, desired_cam_pos: Vector3) -> float:
	var motion: Vector3 = desired_cam_pos - hand_pos
	if motion.length_squared() <= 1e-8 or not vcam.is_inside_tree():
		return 1.0

	var world: World3D = vcam.get_world_3d()
	if world == null:
		return 1.0
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	if space_state == null:
		return 1.0

	if _sphere_shape == null:
		_sphere_shape = SphereShape3D.new()
	if not is_equal_approx(_sphere_shape.radius, camera_radius):
		_sphere_shape.radius = camera_radius

	if _shape_query == null:
		_shape_query = PhysicsShapeQueryParameters3D.new()
		_shape_query.shape = _sphere_shape
		_shape_query.collide_with_areas = false
		_shape_query.collide_with_bodies = true

	_shape_query.collision_mask = collision_mask
	_shape_query.transform = Transform3D(Basis.IDENTITY, hand_pos)
	_shape_query.motion = motion

	var exclude_rids: Array[RID] = []
	if ignore_follow_target_collider and vcam.follow_target is CollisionObject3D:
		exclude_rids.append((vcam.follow_target as CollisionObject3D).get_rid())
	_shape_query.exclude = exclude_rids

	var result: PackedFloat32Array = space_state.cast_motion(_shape_query)
	if result.size() >= 2 and result[0] < 1.0:
		return clampf(result[0], 0.0, 1.0)
	return 1.0
