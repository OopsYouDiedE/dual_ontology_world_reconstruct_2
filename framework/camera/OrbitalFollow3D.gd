class_name OrbitalFollow3D
extends CameraBodyComponent3D
## Spherical orbital camera in Godot right-handed space (-Z forward, +X right, +Y up)
## with asymmetric look input accel/decel damping and automatic Recenter state machine.

enum RecenterState {
	IDLE = 0,
	WAITING = 1,
	RECENTERING = 2,
}

@export var target_offset: Vector3 = Vector3(0.0, 1.5, 0.0)
@export_range(0.1, 100.0, 0.1) var radius: float = 5.0
## Horizontal orbit angle around +Y in degrees.
@export var yaw_deg: float = 0.0
## Vertical pitch in degrees (negative pitches camera nose down from above target).
@export var pitch_deg: float = -15.0
@export_range(-89.0, 89.0, 0.5) var min_pitch_deg: float = -75.0
@export_range(-89.0, 89.0, 0.5) var max_pitch_deg: float = 65.0
@export var wrap_yaw: bool = true
@export var follow_damping: Vector3 = Vector3(0.1, 0.1, 0.1)

@export_group("Input Damping")
## Fast damping time while actively receiving look input.
@export_range(0.0, 5.0, 0.01) var input_accel_time: float = 0.05
## Smooth coast/settle damping time after look input stops.
@export_range(0.0, 5.0, 0.01) var input_decel_time: float = 0.18

@export_group("Auto Recenter")
@export var recenter_enabled: bool = true
@export_range(0.0, 30.0, 0.1) var recenter_wait_time: float = 2.0
@export_range(0.05, 10.0, 0.05) var recenter_time: float = 0.8
@export_range(-89.0, 89.0, 0.5) var recenter_pitch_deg: float = -15.0
@export var recenter_to_target_heading: bool = true

var _initialized: bool = false
var _damped_pivot: Vector3 = Vector3.ZERO
var _target_yaw_deg: float = 0.0
var _target_pitch_deg: float = -15.0
var _has_target_angles: bool = false
var _had_input_this_frame: bool = false
var _recenter_state: RecenterState = RecenterState.IDLE
var _idle_timer: float = 0.0


## Applies incremental look input in degrees (yaw around +Y, pitch around local +X).
func apply_look_input(delta_yaw_deg: float, delta_pitch_deg: float) -> void:
	if not _has_target_angles:
		_target_yaw_deg = yaw_deg
		_target_pitch_deg = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)
		_has_target_angles = true
	if absf(delta_yaw_deg) <= 1e-6 and absf(delta_pitch_deg) <= 1e-6:
		return

	_target_yaw_deg += delta_yaw_deg
	if wrap_yaw:
		_target_yaw_deg = _wrap_angle_deg(_target_yaw_deg)
	_target_pitch_deg = clampf(_target_pitch_deg + delta_pitch_deg, min_pitch_deg, max_pitch_deg)
	_had_input_this_frame = true
	_idle_timer = 0.0
	_recenter_state = RecenterState.WAITING if recenter_enabled else RecenterState.IDLE


## Cancels any active or pending auto-recentering and holds current orbit angles.
func cancel_recentering() -> void:
	_recenter_state = RecenterState.IDLE
	_idle_timer = 0.0
	_target_yaw_deg = yaw_deg
	_target_pitch_deg = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)
	_has_target_angles = true


## Immediately begins recentering toward the target heading and recenter_pitch_deg.
func recenter_now() -> void:
	_had_input_this_frame = false
	_idle_timer = recenter_wait_time
	_recenter_state = RecenterState.RECENTERING


## Returns the current RecenterState enum value.
func get_recenter_state() -> RecenterState:
	return _recenter_state


func mutate_state(vcam: VirtualCamera3D, state: CameraState3D, delta: float) -> void:
	if vcam == null or vcam.follow_target == null or state == null:
		return

	var target_xform: Transform3D = get_safe_target_transform(vcam.follow_target)
	var desired_pivot: Vector3 = target_xform.origin + target_offset

	if not _initialized:
		_damped_pivot = desired_pivot
		pitch_deg = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)
		if wrap_yaw:
			yaw_deg = _wrap_angle_deg(yaw_deg)
		if not _has_target_angles:
			_target_yaw_deg = yaw_deg
			_target_pitch_deg = pitch_deg
			_has_target_angles = true
		_initialized = true
	else:
		_damped_pivot = CameraDamper3D.damp_vec3(_damped_pivot, desired_pivot, follow_damping, delta)

	if _had_input_this_frame:
		_had_input_this_frame = false
		_idle_timer = 0.0
		_recenter_state = RecenterState.WAITING if recenter_enabled else RecenterState.IDLE
		yaw_deg = CameraDamper3D.damp_angle_deg(yaw_deg, _target_yaw_deg, input_accel_time, delta)
		pitch_deg = CameraDamper3D.damp_float(pitch_deg, _target_pitch_deg, input_accel_time, delta)
	else:
		if _recenter_state == RecenterState.RECENTERING:
			var goal_yaw: float = _compute_target_heading_yaw_deg(target_xform.basis) if recenter_to_target_heading else 0.0
			var goal_pitch: float = clampf(recenter_pitch_deg, min_pitch_deg, max_pitch_deg)
			yaw_deg = CameraDamper3D.damp_angle_deg(yaw_deg, goal_yaw, recenter_time, delta)
			pitch_deg = CameraDamper3D.damp_float(pitch_deg, goal_pitch, recenter_time, delta)
			_target_yaw_deg = yaw_deg
			_target_pitch_deg = pitch_deg

			var yaw_err: float = absf(rad_to_deg(angle_difference(deg_to_rad(yaw_deg), deg_to_rad(goal_yaw))))
			var pitch_err: float = absf(pitch_deg - goal_pitch)
			if yaw_err < 0.1 and pitch_err < 0.1:
				yaw_deg = goal_yaw
				pitch_deg = goal_pitch
				_target_yaw_deg = yaw_deg
				_target_pitch_deg = pitch_deg
				_recenter_state = RecenterState.IDLE
		else:
			yaw_deg = CameraDamper3D.damp_angle_deg(yaw_deg, _target_yaw_deg, input_decel_time, delta)
			pitch_deg = CameraDamper3D.damp_float(pitch_deg, _target_pitch_deg, input_decel_time, delta)
			if recenter_enabled and _recenter_state == RecenterState.WAITING:
				_idle_timer += maxf(delta, 0.0)
				if _idle_timer >= recenter_wait_time:
					_recenter_state = RecenterState.RECENTERING

	if wrap_yaw:
		yaw_deg = _wrap_angle_deg(yaw_deg)
	pitch_deg = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)

	var orbit_basis: Basis = Basis.from_euler(
		Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0),
		EULER_ORDER_YXZ
	)
	state.raw_position = _damped_pivot + orbit_basis * Vector3(0.0, 0.0, radius)
	state.raw_orientation = orbit_basis.get_rotation_quaternion().normalized()


func on_transition_from(_vcam: VirtualCamera3D, _from_state: CameraState3D, _delta: float) -> void:
	reset_camera_state()


func on_target_warped(delta_pos: Vector3) -> void:
	if _initialized:
		_damped_pivot += delta_pos


func reset_camera_state() -> void:
	_initialized = false
	_has_target_angles = false
	_had_input_this_frame = false
	_idle_timer = 0.0
	_recenter_state = RecenterState.IDLE
	_target_yaw_deg = yaw_deg
	_target_pitch_deg = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)


func _compute_target_heading_yaw_deg(target_basis: Basis) -> float:
	var forward: Vector3 = -target_basis.z
	forward.y = 0.0
	if forward.length_squared() < 1e-8:
		return yaw_deg
	forward = forward.normalized()
	return rad_to_deg(atan2(-forward.x, -forward.z))


func _wrap_angle_deg(angle_deg: float) -> float:
	var wrapped: float = fposmod(angle_deg + 180.0, 360.0) - 180.0
	return wrapped
