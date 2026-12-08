class_name RotationComposer3D
extends CameraAimComponent3D
## Cinemachine 3.x RotationComposer equivalent for Godot 4.7.
## Aims the camera at a target with screen-space framing offset, DeadZone,
## SoftZone hard-clamping, velocity lookahead, and independent horizontal/vertical damping.

const DEFAULT_ASPECT: float = 16.0 / 9.0
const DEFAULT_FOV_DEG: float = 60.0
const EPSILON: float = 0.0001

## Target screen-space composition point in [-0.5, 0.5] (0, 0 = screen center; +X right, +Y down).
@export var screen_position: Vector2 = Vector2.ZERO
## World-space (or target-local when a Node3D target is available) offset added to the aim target.
@export var target_offset: Vector3 = Vector3.ZERO

@export_group("Composition Zones")
## Enables the DeadZone where the camera does not rotate if the target stays inside.
@export var dead_zone_enabled: bool = true
## Normalized full width/height of the DeadZone in [0.0, 1.0].
@export var dead_zone_size: Vector2 = Vector2(0.1, 0.1)
## Enables the SoftZone hard limit so the target is clamped and never lost off-screen.
@export var soft_zone_enabled: bool = true
## Normalized full width/height of the SoftZone in [0.0, 1.0].
@export var soft_zone_size: Vector2 = Vector2(0.8, 0.8)

@export_group("Damping")
## Independent angular damping times (seconds): X = horizontal (yaw), Y = vertical (pitch).
@export var damping: Vector2 = Vector2(0.5, 0.5)

@export_group("Lookahead")
## Seconds to project target velocity forward along its movement direction.
@export_range(0.0, 2.0, 0.01) var lookahead_time: float = 0.0
## Smoothing time (seconds) applied to the estimated target velocity.
@export_range(0.0, 2.0, 0.01) var lookahead_smoothing: float = 0.15
## When true, vertical (Y) target velocity is ignored during lookahead calculation.
@export var lookahead_ignore_y: bool = false

var _has_prev_target: bool = false
var _prev_target_pos: Vector3 = Vector3.ZERO
var _smoothed_velocity: Vector3 = Vector3.ZERO
var _has_prev_orientation: bool = false
var _last_orientation: Quaternion = Quaternion.IDENTITY


func mutate_state(vcam: VirtualCamera3D, state: CameraState3D, delta: float) -> void:
	var cam_state: CameraState3D = state
	if cam_state == null:
		return

	var target_info: Dictionary = _resolve_target_position(vcam, cam_state)
	if not bool(target_info.get("valid", false)):
		return

	var raw_target_pos: Vector3 = target_info.get("position", Vector3.ZERO) as Vector3
	var tracked_pos: Vector3 = _apply_lookahead(raw_target_pos, delta)

	var cam_pos: Vector3 = cam_state.raw_position
	var to_target: Vector3 = tracked_pos - cam_pos
	if to_target.length_squared() < EPSILON * EPSILON:
		return

	var ref_up: Vector3 = cam_state.reference_up
	if ref_up.length_squared() < EPSILON * EPSILON:
		ref_up = Vector3.UP
	else:
		ref_up = ref_up.normalized()

	var cur_orient: Quaternion = _last_orientation if _has_prev_orientation else cam_state.raw_orientation
	if cur_orient.length_squared() < EPSILON:
		cur_orient = _safe_look_at_quat(to_target.normalized(), ref_up)
	else:
		cur_orient = cur_orient.normalized()

	var fov_deg: float = _get_fov_deg(cam_state)
	var aspect: float = _get_aspect(vcam)
	var v_fov: float = deg_to_rad(clampf(fov_deg, 1.0, 179.0))
	var tan_half_v: float = tan(v_fov * 0.5)
	var tan_half_h: float = tan_half_v * maxf(aspect, 0.01)

	var clamped_screen_pos: Vector2 = Vector2(
		clampf(screen_position.x, -0.5, 0.5),
		clampf(screen_position.y, -0.5, 0.5)
	)
	var half_dead: Vector2 = (dead_zone_size * 0.5).clamp(Vector2.ZERO, Vector2(0.5, 0.5)) if dead_zone_enabled else Vector2.ZERO
	var half_soft: Vector2 = (soft_zone_size * 0.5).clamp(half_dead, Vector2(0.5, 0.5))

	# Transform target direction into current camera local space (-Z forward, +X right, +Y up).
	var local_dir: Vector3 = cur_orient.inverse() * to_target
	var z_depth: float = -local_dir.z
	var horiz_dist: float = sqrt(local_dir.x * local_dir.x + local_dir.z * local_dir.z)

	# Target angles relative to camera forward (-Z):
	# ang_x > 0 => target is to the right (+X); ang_y > 0 => target is below center (-Y).
	var ang_x: float = atan2(local_dir.x, z_depth)
	var ang_y: float = atan2(-local_dir.y, maxf(horiz_dist, EPSILON))

	var is_behind: bool = z_depth <= EPSILON
	var cur_screen_x: float = 0.0
	var cur_screen_y: float = 0.0
	if not is_behind:
		cur_screen_x = (local_dir.x / z_depth) / (2.0 * tan_half_h)
		cur_screen_y = (-local_dir.y / z_depth) / (2.0 * tan_half_v)

	var step_x: float = _compute_axis_step(
		ang_x,
		cur_screen_x,
		clamped_screen_pos.x,
		half_dead.x,
		half_soft.x,
		tan_half_h,
		damping.x,
		delta,
		is_behind
	)
	var step_y: float = _compute_axis_step(
		ang_y,
		cur_screen_y,
		clamped_screen_pos.y,
		half_dead.y,
		half_soft.y,
		tan_half_v,
		damping.y,
		delta,
		is_behind
	)

	# Apply yaw around reference_up (negative rotates -Z toward +X / right),
	# then pitch around the rotated local right axis (negative pitches -Z toward -Y / down).
	var yaw_quat: Quaternion = Quaternion(ref_up, -step_x)
	var yawed_orient: Quaternion = (yaw_quat * cur_orient).normalized()
	var local_right: Vector3 = (yawed_orient * Vector3.RIGHT).normalized()
	var pitch_quat: Quaternion = Quaternion(local_right, -step_y)
	var new_orient: Quaternion = (pitch_quat * yawed_orient).normalized()

	# Re-orthogonalize forward against reference_up to prevent roll drift.
	var new_forward: Vector3 = (new_orient * Vector3.FORWARD).normalized()
	new_orient = _safe_look_at_quat(new_forward, ref_up)

	_last_orientation = new_orient
	_has_prev_orientation = true
	cam_state.raw_orientation = new_orient


func on_target_warped(delta_pos: Vector3) -> void:
	if _has_prev_target:
		_prev_target_pos += delta_pos


func reset_camera_state() -> void:
	_has_prev_target = false
	_prev_target_pos = Vector3.ZERO
	_smoothed_velocity = Vector3.ZERO
	_has_prev_orientation = false
	_last_orientation = Quaternion.IDENTITY


func _compute_axis_step(
	target_angle: float,
	cur_screen: float,
	desired_screen: float,
	half_dead: float,
	half_soft: float,
	tan_half_fov: float,
	axis_damping: float,
	delta: float,
	is_behind: bool
) -> float:
	var desired_angle: float = atan(2.0 * desired_screen * tan_half_fov)
	var raw_err: float = target_angle - desired_angle

	# If target is behind camera, skip dead zone and rotate strongly toward desired angle.
	if is_behind:
		if not _has_prev_orientation or delta <= 0.0 or soft_zone_enabled:
			var soft_edge_behind: float = desired_screen + (half_soft if raw_err >= 0.0 else -half_soft)
			var soft_angle_behind: float = atan(2.0 * clampf(soft_edge_behind, -0.5, 0.5) * tan_half_fov)
			var alpha_behind: float = 1.0 if (not _has_prev_orientation or delta <= 0.0) else CameraDamper3D.damp_alpha(axis_damping, delta)
			var damped_behind: float = raw_err * alpha_behind
			if soft_zone_enabled:
				var hard_step: float = target_angle - soft_angle_behind
				if absf(damped_behind) < absf(hard_step):
					return hard_step
			return damped_behind
		var alpha_only: float = CameraDamper3D.damp_alpha(axis_damping, delta)
		return raw_err * alpha_only

	var screen_err: float = cur_screen - desired_screen

	# DeadZone: inside dead zone -> zero rotation.
	if dead_zone_enabled and absf(screen_err) <= half_dead:
		return 0.0

	var dir_sign: float = 1.0 if screen_err >= 0.0 else -1.0
	var dead_edge: float = clampf(desired_screen + dir_sign * half_dead, -0.5, 0.5)
	var dead_edge_angle: float = atan(2.0 * dead_edge * tan_half_fov)
	var angle_err: float = target_angle - dead_edge_angle

	var alpha: float = 1.0 if (not _has_prev_orientation or delta <= 0.0) else CameraDamper3D.damp_alpha(axis_damping, delta)
	var step: float = angle_err * alpha

	# SoftZone: hard-clamp so the target never leaves the soft zone boundary.
	if soft_zone_enabled and absf(screen_err) > half_soft:
		var soft_edge: float = clampf(desired_screen + dir_sign * half_soft, -0.5, 0.5)
		var soft_edge_angle: float = atan(2.0 * soft_edge * tan_half_fov)
		var min_required_step: float = target_angle - soft_edge_angle
		if dir_sign > 0.0 and step < min_required_step:
			step = min_required_step
		elif dir_sign < 0.0 and step > min_required_step:
			step = min_required_step

	return step


func _apply_lookahead(target_pos: Vector3, delta: float) -> Vector3:
	if lookahead_time <= 0.0:
		_prev_target_pos = target_pos
		_has_prev_target = true
		_smoothed_velocity = Vector3.ZERO
		return target_pos

	if not _has_prev_target or delta <= 0.0:
		_prev_target_pos = target_pos
		_has_prev_target = true
		_smoothed_velocity = Vector3.ZERO
		return target_pos

	var raw_vel: Vector3 = (target_pos - _prev_target_pos) / delta
	if lookahead_ignore_y:
		raw_vel.y = 0.0
	_prev_target_pos = target_pos

	if lookahead_smoothing > 0.0:
		var smooth_vec: Vector3 = Vector3(lookahead_smoothing, lookahead_smoothing, lookahead_smoothing)
		_smoothed_velocity = CameraDamper3D.damp_vec3(_smoothed_velocity, raw_vel, smooth_vec, delta)
	else:
		_smoothed_velocity = raw_vel

	return target_pos + _smoothed_velocity * lookahead_time


func _resolve_target_position(vcam: Node, cam_state: CameraState3D) -> Dictionary:
	var target_node: Node3D = _get_look_at_node(vcam)
	if target_node != null:
		var base_pos: Vector3 = target_node.global_position if target_node.is_inside_tree() else target_node.position
		var offset_world: Vector3 = (target_node.global_basis * target_offset) if target_node.is_inside_tree() else (target_node.basis * target_offset)
		return {"valid": true, "position": base_pos + offset_world}

	if cam_state.has_look_at:
		return {"valid": true, "position": cam_state.reference_look_at + target_offset}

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


func _get_fov_deg(cam_state: CameraState3D) -> float:
	if cam_state.lens != null:
		var fov_val: Variant = cam_state.lens.get("fov")
		if fov_val is float or fov_val is int:
			return float(fov_val)
	return DEFAULT_FOV_DEG


func _get_aspect(vcam: Node) -> float:
	if vcam != null and vcam.is_inside_tree():
		var vp: Viewport = vcam.get_viewport()
		if vp != null:
			var sz: Vector2 = vp.get_visible_rect().size
			if sz.y > 0.0:
				return sz.x / sz.y
	return DEFAULT_ASPECT


func _safe_look_at_quat(forward: Vector3, ref_up: Vector3) -> Quaternion:
	var dir: Vector3 = forward.normalized()
	var up: Vector3 = ref_up.normalized()
	if absf(dir.dot(up)) > 0.999:
		up = Vector3.FORWARD if absf(dir.dot(Vector3.FORWARD)) < 0.999 else Vector3.RIGHT
	return Basis.looking_at(dir, up).get_rotation_quaternion().normalized()
