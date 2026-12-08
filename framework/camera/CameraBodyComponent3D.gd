class_name CameraBodyComponent3D
extends Resource
## Base class for VirtualCamera3D Body stage components (positions the camera).


## Mutates the camera state during Stage.BODY.
func mutate_state(_vcam: VirtualCamera3D, _state: CameraState3D, _delta: float) -> void:
	pass


## Called when this virtual camera becomes live transitioning from another state.
func on_transition_from(_vcam: VirtualCamera3D, _from_state: CameraState3D, _delta: float) -> void:
	pass


## Notifies the component that the follow target teleported by delta_pos.
func on_target_warped(_delta_pos: Vector3) -> void:
	pass


## Resets internal damping and tracking state.
func reset_camera_state() -> void:
	pass


## Safely retrieves a Node3D's interpolated global transform with fallback outside SceneTree.
static func get_safe_target_transform(target: Node3D) -> Transform3D:
	if target == null:
		return Transform3D.IDENTITY
	if target.is_inside_tree():
		return target.get_global_transform_interpolated()
	return target.global_transform


## Builds a heading-only orthonormal basis aligned with world_up from a target basis.
static func compute_heading_basis(target_basis: Basis, world_up: Vector3) -> Basis:
	var up: Vector3 = world_up.normalized() if world_up.length_squared() > 1e-8 else Vector3.UP
	var raw_forward: Vector3 = -target_basis.z
	var flat_forward: Vector3 = raw_forward - up * raw_forward.dot(up)
	if flat_forward.length_squared() < 1e-8:
		var fallback_right: Vector3 = target_basis.x - up * target_basis.x.dot(up)
		if fallback_right.length_squared() >= 1e-8:
			flat_forward = up.cross(fallback_right).normalized()
		else:
			var ref_axis: Vector3 = Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
			flat_forward = (ref_axis - up * ref_axis.dot(up)).normalized()
	else:
		flat_forward = flat_forward.normalized()
	return Basis.looking_at(flat_forward, up)
