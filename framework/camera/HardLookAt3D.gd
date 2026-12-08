class_name HardLookAt3D
extends CameraAimComponent3D
## Cinemachine 3.x HardLookAt equivalent for Godot 4.7.
## Aims the camera directly at look_at_target + offset with zero latency and collinearity protection.

const EPSILON: float = 0.0001

## Offset added to the look-at target position (target-local if Node3D target is available, else world space).
@export var offset: Vector3 = Vector3.ZERO


func mutate_state(vcam: VirtualCamera3D, state: CameraState3D, _delta: float) -> void:
	var cam_state: CameraState3D = state
	if cam_state == null:
		return

	var target_info: Dictionary = _resolve_target_position(vcam, cam_state)
	if not bool(target_info.get("valid", false)):
		return

	var target_pos: Vector3 = target_info.get("position", Vector3.ZERO) as Vector3
	var to_target: Vector3 = target_pos - cam_state.raw_position
	if to_target.length_squared() < EPSILON * EPSILON:
		return

	var forward: Vector3 = to_target.normalized()
	var up: Vector3 = cam_state.reference_up
	if up.length_squared() < EPSILON * EPSILON:
		up = Vector3.UP
	else:
		up = up.normalized()

	# Collinearity guard: switch to a perpendicular fallback up vector if forward is nearly parallel to up.
	if absf(forward.dot(up)) > 0.999:
		up = Vector3.FORWARD if absf(forward.dot(Vector3.FORWARD)) < 0.999 else Vector3.RIGHT

	cam_state.raw_orientation = Basis.looking_at(forward, up).get_rotation_quaternion().normalized()


func on_target_warped(_delta_pos: Vector3) -> void:
	pass


func reset_camera_state() -> void:
	pass


func _resolve_target_position(vcam: Node, cam_state: CameraState3D) -> Dictionary:
	var target_node: Node3D = _get_look_at_node(vcam)
	if target_node != null:
		var base_pos: Vector3 = target_node.global_position if target_node.is_inside_tree() else target_node.position
		var offset_world: Vector3 = (target_node.global_basis * offset) if target_node.is_inside_tree() else (target_node.basis * offset)
		return {"valid": true, "position": base_pos + offset_world}

	if cam_state.has_look_at:
		return {"valid": true, "position": cam_state.reference_look_at + offset}

	return {"valid": false, "position": Vector3.ZERO}


func _get_look_at_node(vcam: Node) -> Node3D:
	if vcam == null:
		return null
	var candidate: Variant = vcam.get("look_at_target")
	if candidate is Node3D and is_instance_valid(candidate):
		return candidate as Node3D
	candidate = vcam.get("look_at")
	if candidate is Node3D and is_instance_valid(candidate):
		return candidate as Node3D
	return null
