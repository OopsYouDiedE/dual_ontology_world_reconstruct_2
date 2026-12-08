class_name CameraConfiner3D
extends CameraExtension3D
## Cinemachine 3.x CinemachineConfiner3D equivalent for Godot 4.7.
## Runs after the FINALIZE stage (stage == 3) to clamp the final camera position
## inside an exported world-space AABB with optional inner margin and damping.

const STAGE_FINALIZE: int = 3

## World-space bounding volume that confines the camera position.
@export var bounds: AABB = AABB(Vector3(-10.0, 0.0, -10.0), Vector3(20.0, 10.0, 20.0))
## Inner padding margin (meters) kept between the camera and the bounds walls.
@export_range(0.0, 10.0, 0.01) var margin: float = 0.2
## Smoothing time (seconds) applied to the confinement displacement (0 = instant hard clamp).
@export_range(0.0, 2.0, 0.01) var damping: float = 0.0

var _prev_displacement: Vector3 = Vector3.ZERO


func pre_pipeline_mutate(_vcam: VirtualCamera3D, _state: CameraState3D, _delta: float) -> void:
	pass


func post_pipeline_stage(_vcam: VirtualCamera3D, stage: int, state: CameraState3D, delta: float) -> void:
	if not enabled or stage != STAGE_FINALIZE:
		return
	var cam_state: CameraState3D = state
	if cam_state == null:
		return

	var final_pos: Vector3 = cam_state.raw_position + cam_state.position_correction
	var clamped_pos: Vector3 = _clamp_to_bounds(final_pos)
	var target_displacement: Vector3 = clamped_pos - final_pos

	if damping > 0.0 and delta > 0.0:
		var damp_vec: Vector3 = Vector3(damping, damping, damping)
		_prev_displacement = CameraDamper3D.damp_vec3(_prev_displacement, target_displacement, damp_vec, delta)
	else:
		_prev_displacement = target_displacement

	cam_state.position_correction += _prev_displacement


func reset_camera_state() -> void:
	_prev_displacement = Vector3.ZERO


func _clamp_to_bounds(pos: Vector3) -> Vector3:
	var min_corner: Vector3 = bounds.position
	var max_corner: Vector3 = bounds.end
	var pad: float = maxf(margin, 0.0)

	var min_x: float = min_corner.x + pad
	var max_x: float = max_corner.x - pad
	if min_x > max_x:
		var mid_x: float = (min_corner.x + max_corner.x) * 0.5
		min_x = mid_x
		max_x = mid_x

	var min_y: float = min_corner.y + pad
	var max_y: float = max_corner.y - pad
	if min_y > max_y:
		var mid_y: float = (min_corner.y + max_corner.y) * 0.5
		min_y = mid_y
		max_y = mid_y

	var min_z: float = min_corner.z + pad
	var max_z: float = max_corner.z - pad
	if min_z > max_z:
		var mid_z: float = (min_corner.z + max_corner.z) * 0.5
		min_z = mid_z
		max_z = mid_z

	return Vector3(
		clampf(pos.x, min_x, max_x),
		clampf(pos.y, min_y, max_y),
		clampf(pos.z, min_z, max_z)
	)
