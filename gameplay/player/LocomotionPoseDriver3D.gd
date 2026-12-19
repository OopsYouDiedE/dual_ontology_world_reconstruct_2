class_name LocomotionPoseDriver3D
extends Node
## Non-invasive ALS-Refactored style procedural locomotion pose driver.
## Connects to Skeleton3D.skeleton_updated without adding any SkeletonModifier3D child,
## preserving CharacterRig._order()'s 8-modifier stack and foot_ik_grounding_test.gd.
##
## Drives:
## - Spine / Spine1 / Spine2 banking & forward/back leaning (25% / 35% / 40% split, half_life = 0.18s)
## - Landing hips vertical compression with spring rebound
## - Crouch posture (hips drop + subtle forward spine hunch)
## - Stride cadence phase tracking with left/right footstep(side, speed) signal

signal footstep(side: int, speed: float)

const SPINE_WEIGHTS: Array[float] = [0.25, 0.35, 0.40]
const LN2 := 0.6931471805599453
const Profile := preload("PlayerFeelProfile.gd")
var movement: Profile = preload("GameFeel.tres").movement

var _skeleton: Skeleton3D
var _body: Node3D
var _hips_idx: int = -1
var _spine_indices: Array[int] = [-1, -1, -1]

var _lean_pitch: float = 0.0
var _bank_roll: float = 0.0
var _crouch_t: float = 0.0
var _body_yaw: float = 0.0

var _land_offset: float = 0.0
var _land_vel: float = 0.0

var _prev_planar_vel: Vector3 = Vector3.ZERO
var _prev_body_yaw: float = 0.0
var _has_prev_motion: bool = false

var _stride_phase: float = 0.0
var _next_foot_side: int = 0
var _last_stance := -1
var _footstep_cooldown: float = 0.0


func configure(skeleton: Skeleton3D, body: Node3D) -> void:
	_disconnect_skeleton()
	_skeleton = skeleton
	_body = body
	_resolve_bones()
	if is_instance_valid(_skeleton) and not _skeleton.skeleton_updated.is_connected(_on_skeleton_updated):
		_skeleton.skeleton_updated.connect(_on_skeleton_updated)


func _exit_tree() -> void:
	_disconnect_skeleton()


func _disconnect_skeleton() -> void:
	if _skeleton != null and is_instance_valid(_skeleton):
		if _skeleton.skeleton_updated.is_connected(_on_skeleton_updated):
			_skeleton.skeleton_updated.disconnect(_on_skeleton_updated)


func reset() -> void:
	_lean_pitch = 0.0
	_bank_roll = 0.0
	_crouch_t = 0.0
	_land_offset = 0.0
	_land_vel = 0.0
	_prev_planar_vel = Vector3.ZERO
	_has_prev_motion = false
	_stride_phase = 0.0
	_next_foot_side = 0
	_last_stance = -1
	_footstep_cooldown = 0.0


func trigger_landing(impact_speed: float) -> void:
	var speed := maxf(0.0, impact_speed)
	if speed < 1.2:
		return
	var impulse := clampf((speed - 1.0) * 0.22, 0.18, 1.45)
	_land_vel -= impulse


func update_motion(
	planar_velocity: Vector3,
	body_yaw: float,
	grounded: bool,
	crouch_t: float,
	delta: float,
	gait_phase: float = -1.0
) -> void:
	if delta <= 0.0:
		return
	var dt := maxf(delta, 0.0001)
	_body_yaw = body_yaw
	_crouch_t = clampf(crouch_t, 0.0, 1.0)

	var flat_vel := Vector3(planar_velocity.x, 0.0, planar_velocity.z)
	var speed := flat_vel.length()

	var fwd := Vector3(-sin(body_yaw), 0.0, -cos(body_yaw))
	var right := Vector3(cos(body_yaw), 0.0, -sin(body_yaw))

	var target_pitch := 0.0
	var target_roll := 0.0
	if _has_prev_motion:
		var accel := (flat_vel - _prev_planar_vel) / dt
		var fwd_acc := accel.dot(fwd)
		var lat_acc := accel.dot(right)
		var yaw_rate := wrapf(body_yaw - _prev_body_yaw, -PI, PI) / dt
		# Forward acceleration + steady run speed lean forward; abrupt braking leans slightly back.
		var speed_lean := clampf(speed / maxf(movement.sprint_speed, 0.01), 0.0, 1.0) * deg_to_rad(5.0)
		var acc_lean := clampf(fwd_acc * 0.022, -deg_to_rad(movement.max_backward_lean_deg), deg_to_rad(movement.max_forward_lean_deg))
		target_pitch = clampf(
			speed_lean + acc_lean,
			-deg_to_rad(movement.max_backward_lean_deg),
			deg_to_rad(movement.max_forward_lean_deg)
		)
		# Centripetal + lateral acceleration banking into turns.
		var centripetal := -yaw_rate * speed * 0.032
		var lat_lean := lat_acc * 0.018
		target_roll = clampf(
			centripetal + lat_lean,
			-deg_to_rad(movement.max_bank_roll_deg),
			deg_to_rad(movement.max_bank_roll_deg)
		)
	else:
		_has_prev_motion = true

	_prev_planar_vel = flat_vel
	_prev_body_yaw = body_yaw

	if not grounded:
		target_pitch *= 0.35
		target_roll *= 0.35

	# Exact half-life exponential damping (half_life = 0.18s).
	var damp_alpha := 1.0 - exp(-LN2 * dt / maxf(movement.lean_half_life, 0.001))
	_lean_pitch = lerpf(_lean_pitch, target_pitch, damp_alpha)
	_bank_roll = lerpf(_bank_roll, target_roll, damp_alpha)
	if absf(_lean_pitch) < 0.0002 and absf(target_pitch) < 0.0002:
		_lean_pitch = 0.0
	if absf(_bank_roll) < 0.0002 and absf(target_roll) < 0.0002:
		_bank_roll = 0.0

	# Damped harmonic spring for landing hips compression & elastic rebound.
	if absf(_land_offset) > 0.0002 or absf(_land_vel) > 0.0002:
		var spring_acc := -movement.landing_stiffness * _land_offset - movement.landing_damping * _land_vel
		_land_vel += spring_acc * dt
		_land_offset = clampf(_land_offset + _land_vel * dt, -movement.max_landing_drop, 0.04)
		if absf(_land_offset) < 0.0003 and absf(_land_vel) < 0.002:
			_land_offset = 0.0
			_land_vel = 0.0

	# Stride cadence & alternating left/right footstep events.
	_footstep_cooldown = maxf(0.0, _footstep_cooldown - dt)
	# On synchronized cycles, heel strikes occur at 0 and 0.5. Keep the
	# distance-based fallback for other characters and contextual actions.
	if grounded and speed > 0.22 and gait_phase >= 0.0:
		var stance := int(fposmod(gait_phase, 1.0) * 2.0)
		if _last_stance >= 0 and stance != _last_stance and _footstep_cooldown <= 0.0:
			_footstep_cooldown = movement.min_footstep_interval
			footstep.emit(stance, speed)
		_last_stance = stance
		_next_foot_side = 1 - stance
		_stride_phase = 0.0
		return
	_last_stance = -1
	if grounded and speed > 0.22:
		var run_t := clampf((speed - movement.walk_speed) / maxf(0.01, movement.sprint_speed - movement.walk_speed), 0.0, 1.0)
		var stride_len := lerpf(movement.walk_stride_length, movement.run_stride_length, run_t)
		var step_dist := maxf(stride_len * 0.5, 0.25)
		_stride_phase += (speed * dt) / step_dist
		if _stride_phase >= 1.0:
			_stride_phase = fposmod(_stride_phase, 1.0)
			if _footstep_cooldown <= 0.0:
				_footstep_cooldown = movement.min_footstep_interval
				footstep.emit(_next_foot_side, speed)
				_next_foot_side = 1 - _next_foot_side
	else:
		_stride_phase = move_toward(_stride_phase, 0.0, dt * 3.0)


func _on_skeleton_updated() -> void:
	if not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree():
		return

	var hips_drop := _land_offset - movement.crouch_hips_drop * _crouch_t
	var total_pitch := _lean_pitch + deg_to_rad(movement.crouch_spine_pitch_deg) * _crouch_t
	var total_roll := _bank_roll

	# Early out with zero perturbation when completely neutral (keeps static/IK tests untouched).
	if absf(hips_drop) < 0.0003 and absf(total_pitch) < 0.0005 and absf(total_roll) < 0.0005:
		return

	var skel_basis := _skeleton.global_transform.basis.orthonormalized()

	# Apply landing compression + crouch drop on Hips in world Y -> Hips parent local space.
	if _hips_idx >= 0 and absf(hips_drop) >= 0.0003:
		var shift_s := skel_basis.inverse() * Vector3(0.0, hips_drop, 0.0)
		var hips_parent := _skeleton.get_bone_parent(_hips_idx)
		if hips_parent >= 0:
			shift_s = _skeleton.get_bone_global_pose(hips_parent).basis.orthonormalized().inverse() * shift_s
		_skeleton.set_bone_pose_position(_hips_idx, _skeleton.get_bone_pose_position(_hips_idx) + shift_s)

	# Distribute lean pitch + bank roll across Spine (25%), Spine1 (35%), Spine2 (40%).
	if absf(total_pitch) >= 0.0005 or absf(total_roll) >= 0.0005:
		var fwd := Vector3(-sin(_body_yaw), 0.0, -cos(_body_yaw))
		var right := Vector3(cos(_body_yaw), 0.0, -sin(_body_yaw))
		for i in 3:
			var bone_idx := _spine_indices[i]
			if bone_idx < 0:
				continue
			var w := SPINE_WEIGHTS[i]
			_apply_world_spine_delta(bone_idx, skel_basis, fwd, right, total_pitch * w, total_roll * w)


func _apply_world_spine_delta(
	bone_idx: int,
	skel_basis: Basis,
	fwd: Vector3,
	right: Vector3,
	pitch_rad: float,
	roll_rad: float
) -> void:
	if absf(pitch_rad) < 0.0002 and absf(roll_rad) < 0.0002:
		return
	# Positive pitch_rad leans forward (+fwd -> negative angle around right).
	# Positive roll_rad banks right (+right -> positive angle around fwd).
	var delta_w := Quaternion(fwd, roll_rad) * Quaternion(right, -pitch_rad)
	var parent_idx := _skeleton.get_bone_parent(bone_idx)
	var parent_w_basis := skel_basis
	if parent_idx >= 0:
		parent_w_basis = skel_basis * _skeleton.get_bone_global_pose(parent_idx).basis.orthonormalized()
	var bone_w_basis := skel_basis * _skeleton.get_bone_global_pose(bone_idx).basis.orthonormalized()
	var new_bone_w_q := delta_w * bone_w_basis.get_rotation_quaternion()
	var new_local_q := parent_w_basis.get_rotation_quaternion().inverse() * new_bone_w_q
	_skeleton.set_bone_pose_rotation(bone_idx, new_local_q.normalized())


func _resolve_bones() -> void:
	_hips_idx = -1
	_spine_indices = [-1, -1, -1]
	if _skeleton == null:
		return
	_hips_idx = _find_bone_variants(["Hips", "hips", "pelvis", "Pelvis"])
	_spine_indices[0] = _find_bone_variants(["Spine", "spine", "spine_01"])
	_spine_indices[1] = _find_bone_variants(["Spine1", "spine1", "spine_02"])
	_spine_indices[2] = _find_bone_variants(["Spine2", "spine2", "spine_03", "Chest", "chest"])


func _find_bone_variants(short_names: Array[String]) -> int:
	if _skeleton == null:
		return -1
	for short in short_names:
		for candidate in ["mixamorig_" + short, "mixamorig:" + short, short]:
			var idx := _skeleton.find_bone(candidate)
			if idx >= 0:
				return idx
	return -1
