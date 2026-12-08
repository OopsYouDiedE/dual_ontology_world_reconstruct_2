class_name VirtualCamera3D
extends Node3D
## Virtual camera node executing the 4-stage Cinemachine pipeline (BODY -> AIM -> NOISE -> FINALIZE).

const VCAM_GROUP: StringName = &"cinemachine_vcams"

enum Stage {
	BODY = 0,
	AIM = 1,
	NOISE = 2,
	FINALIZE = 3,
}

static var _next_activation_seq: int = 0

@export var priority: int = 10
@export var vcam_active: bool = true:
	set(value):
		var was_active: bool = vcam_active
		vcam_active = value
		if vcam_active and not was_active:
			bump_activation_seq()
@export var follow_target: Node3D = null
@export var look_at_target: Node3D = null
@export var lens: CameraLens3D = null
@export var body: CameraBodyComponent3D = null
@export var aim: CameraAimComponent3D = null
## Duck-typed noise component; invokes mutate_state(vcam, state, delta) if present.
@export var noise: Resource = null
@export var extensions: Array[CameraExtension3D] = []

## Monotonic activation order used to break equal-priority ties in CinemachineBrain3D.
var activation_seq: int = 0

var _state: CameraState3D = CameraState3D.new()


func _init() -> void:
	if lens == null:
		lens = CameraLens3D.new()
	bump_activation_seq()


func _enter_tree() -> void:
	if not is_in_group(VCAM_GROUP):
		add_to_group(VCAM_GROUP)
	if vcam_active:
		bump_activation_seq()


## Advances this virtual camera's activation sequence to the latest timestamp.
func bump_activation_seq() -> void:
	_next_activation_seq += 1
	activation_seq = _next_activation_seq


## Returns true if this virtual camera is eligible for brain arbitration.
func is_vcam_live() -> bool:
	if not vcam_active:
		return false
	if is_inside_tree():
		return is_visible_in_tree()
	return visible


## Returns the most recently evaluated CameraState3D.
func get_camera_state() -> CameraState3D:
	return _state


## Safely retrieves interpolated global transform when inside SceneTree, else global_transform.
func get_safe_global_transform(target: Node3D = self) -> Transform3D:
	if target == null:
		return Transform3D.IDENTITY
	if target.is_inside_tree():
		return target.get_global_transform_interpolated()
	return target.global_transform


## Executes the full 4-stage Cinemachine pipeline and returns the updated CameraState3D.
func update_camera_state(world_up: Vector3, delta: float) -> CameraState3D:
	var up: Vector3 = world_up.normalized() if world_up.length_squared() > 1e-8 else Vector3.UP
	var self_xform: Transform3D = get_safe_global_transform(self)

	_state.raw_position = self_xform.origin
	_state.raw_orientation = self_xform.basis.orthonormalized().get_rotation_quaternion().normalized()
	_state.position_correction = Vector3.ZERO
	_state.orientation_correction = Quaternion.IDENTITY
	_state.reference_up = up
	_state.shot_quality = 1.0

	if look_at_target != null:
		_state.reference_look_at = get_safe_global_transform(look_at_target).origin
		_state.has_look_at = true
	else:
		_state.reference_look_at = Vector3.ZERO
		_state.has_look_at = false

	_state.lens = lens.duplicate_lens() if lens != null else CameraLens3D.new()

	# Pre-pipeline extensions
	for ext: CameraExtension3D in extensions:
		if ext != null and ext.enabled:
			ext.pre_pipeline_mutate(self, _state, delta)

	# Stage 0: BODY
	if body != null:
		body.mutate_state(self, _state, delta)
	_invoke_post_stage(Stage.BODY, delta)

	# Stage 1: AIM
	if aim != null:
		aim.mutate_state(self, _state, delta)
	_invoke_post_stage(Stage.AIM, delta)

	# Stage 2: NOISE (duck-typed to avoid circular dependencies with parallel modules)
	if noise != null and noise.has_method(&"mutate_state"):
		noise.call(&"mutate_state", self, _state, delta)
	_invoke_post_stage(Stage.NOISE, delta)

	# Stage 3: FINALIZE
	_invoke_post_stage(Stage.FINALIZE, delta)

	return _state


## Notifies Body component that this camera is taking over from a previous state.
func on_transition_from(from_state: CameraState3D, delta: float) -> void:
	if body != null:
		body.on_transition_from(self, from_state, delta)


## Notifies relevant pipeline components that a tracked target teleported by delta_pos.
func on_target_warped(target: Node3D, delta_pos: Vector3) -> void:
	var affects_follow: bool = target == null or target == follow_target
	var affects_look_at: bool = target == null or target == look_at_target

	if affects_follow and body != null:
		body.on_target_warped(delta_pos)
	if affects_look_at and aim != null:
		aim.on_target_warped(delta_pos)
	if affects_follow or affects_look_at:
		if noise != null and noise.has_method(&"on_target_warped"):
			noise.call(&"on_target_warped", delta_pos)
		for ext: CameraExtension3D in extensions:
			if ext != null and ext.enabled:
				ext.on_target_warped(delta_pos)


## Immediately snaps the virtual camera and resets all component damping states.
func force_camera_position(pos: Vector3, rot: Quaternion) -> void:
	var q: Quaternion = rot.normalized() if rot.length_squared() > 1e-12 else Quaternion.IDENTITY
	global_transform = Transform3D(Basis(q), pos)
	_state.raw_position = pos
	_state.raw_orientation = q
	_state.position_correction = Vector3.ZERO
	_state.orientation_correction = Quaternion.IDENTITY

	if body != null:
		body.reset_camera_state()
	if aim != null:
		aim.reset_camera_state()
	if noise != null and noise.has_method(&"reset_camera_state"):
		noise.call(&"reset_camera_state")
	for ext: CameraExtension3D in extensions:
		if ext != null:
			ext.reset_camera_state()


func _invoke_post_stage(stage: int, delta: float) -> void:
	for ext: CameraExtension3D in extensions:
		if ext != null and ext.enabled:
			ext.post_pipeline_stage(self, stage, _state, delta)
