class_name FollowTransposer3D
extends CameraBodyComponent3D
## Offset-based follow body component supporting 3 Cinemachine BindingModes,
## local-space 3-axis independent damping, and reference basis rotational damping.

enum BindingMode {
	WORLD_SPACE = 0,
	LOCK_TO_TARGET_WITH_WORLD_UP = 1,
	LOCK_TO_TARGET = 2,
}

@export var binding_mode: BindingMode = BindingMode.LOCK_TO_TARGET_WITH_WORLD_UP
## Offset from follow_target in the active binding reference frame (+Z is behind target).
@export var follow_offset: Vector3 = Vector3(0.0, 2.5, 6.0)
## Local-space independent exponential damp times on X, Y, Z.
@export var position_damping: Vector3 = Vector3(0.3, 0.3, 0.3)
## Exponential damp time for reference basis rotation (used in target-locked modes).
@export_range(0.0, 20.0, 0.01) var angular_damping: float = 0.3

var _initialized: bool = false
var _damped_camera_pos: Vector3 = Vector3.ZERO
var _damped_ref_quat: Quaternion = Quaternion.IDENTITY


func mutate_state(vcam: VirtualCamera3D, state: CameraState3D, delta: float) -> void:
	if vcam == null or vcam.follow_target == null or state == null:
		return

	var target_xform: Transform3D = get_safe_target_transform(vcam.follow_target)
	var target_pos: Vector3 = target_xform.origin
	var up: Vector3 = state.reference_up.normalized() if state.reference_up.length_squared() > 1e-8 else Vector3.UP
	var target_ref_basis: Basis = _compute_reference_basis(target_xform.basis, up)
	var target_ref_quat: Quaternion = target_ref_basis.get_rotation_quaternion().normalized()

	if not _initialized:
		_damped_ref_quat = target_ref_quat
		_damped_camera_pos = target_pos + Basis(_damped_ref_quat) * follow_offset
		_initialized = true
	else:
		if binding_mode == BindingMode.WORLD_SPACE:
			_damped_ref_quat = target_ref_quat
		else:
			_damped_ref_quat = CameraDamper3D.damp_quat(_damped_ref_quat, target_ref_quat, angular_damping, delta)

		var ref_basis: Basis = Basis(_damped_ref_quat)
		var desired_pos: Vector3 = target_pos + ref_basis * follow_offset
		var world_err: Vector3 = desired_pos - _damped_camera_pos
		var local_err: Vector3 = ref_basis.inverse() * world_err
		var damped_local_step: Vector3 = CameraDamper3D.damp_vec3(Vector3.ZERO, local_err, position_damping, delta)
		_damped_camera_pos += ref_basis * damped_local_step

	state.raw_position = _damped_camera_pos
	if binding_mode != BindingMode.WORLD_SPACE:
		state.raw_orientation = _damped_ref_quat


func on_transition_from(_vcam: VirtualCamera3D, _from_state: CameraState3D, _delta: float) -> void:
	reset_camera_state()


func on_target_warped(delta_pos: Vector3) -> void:
	if _initialized:
		_damped_camera_pos += delta_pos


func reset_camera_state() -> void:
	_initialized = false
	_damped_ref_quat = Quaternion.IDENTITY


func _compute_reference_basis(target_basis: Basis, world_up: Vector3) -> Basis:
	match binding_mode:
		BindingMode.WORLD_SPACE:
			return Basis.IDENTITY
		BindingMode.LOCK_TO_TARGET_WITH_WORLD_UP:
			return compute_heading_basis(target_basis.orthonormalized(), world_up)
		BindingMode.LOCK_TO_TARGET:
			return target_basis.orthonormalized()
		_:
			return Basis.IDENTITY
