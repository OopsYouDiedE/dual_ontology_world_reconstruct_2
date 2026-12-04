extends CharacterBody3D
## Feet-origin actor. Add to the lot's SubViewport (not to rebuildable geometry).

const Visual := preload("res://gameplay/crossing/Roster.gd")
const Feel := preload("res://framework/level/FeelProfile.gd")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const DEFAULT_YAW := 0.65
const DEFAULT_PITCH := 1.25
const DEFAULT_DISTANCE := 9.5
const CAMERA_HEIGHT := 1.05
## Indoor pace: a steady walk that does not rush past the props, a sprint for crossing the nave.
const WALK_SPEED := 2.4
const SPRINT_SPEED := 3.9
## Situational pace (just woken, talking, timing the pendulum): soft cap, sprint off.
const CAREFUL_SPEED := 1.5
## Sideways lean of the eye while strafing (radians at full sprint).
const STRAFE_ROLL := 0.007
## First person shares the expedition eye: same FOV, eye height, sensitivity and pitch range.
const FP_BASE_FOV := Stage.BASE_FOV

const FLOOR_SNAP_DEFAULT := 0.25

@export_flags_3d_physics var camera_collision_mask := 1
@export var jump_velocity: float = 4.8
@export var gravity: float = 11.5
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@onready var _visual: Node3D = $Visual
@onready var _camera: Camera3D = $Camera3D

var first_person := false
var first_person_fov := FP_BASE_FOV
var _animation: AnimationPlayer
var _char_anim: CharacterAnimator
var _controls := true
var _yaw := DEFAULT_YAW
var _pitch := DEFAULT_PITCH
var _distance := DEFAULT_DISTANCE
var _distance_smooth := DEFAULT_DISTANCE
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _jump_key_was_down := false
var _camera_shape := SphereShape3D.new()
var _camera_range := DEFAULT_DISTANCE
var _action: StringName = &""
var _pending_spawn := Vector3.ZERO
var _has_pending_spawn := false
var _stride := 0.0
var _bob_amp := 0.0
var _roll := 0.0
var _sprinting := false
## Mouse look not yet applied (radians: x = yaw, y = pitch); eased in by _apply_look.
var _look_pending := Vector2.ZERO
## Host-set pace cap (m/s, INF = none): set_pace_limit(); sprint is off while capped.
var _pace_limit := INF
## Host-set gaze pull-in (degrees of FOV narrowed while the eye settles on a small prop).
var _focus_pull := 0.0

func _ready() -> void:
	floor_snap_length = FLOOR_SNAP_DEFAULT
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(50.0)
	_camera_shape.radius = 0.20
	_visual.visible = not first_person
	if not first_person and Visual.attach(_visual, "detective"):
		_animation = _visual.get_meta("animation_player", null) as AnimationPlayer
		_char_anim = _visual.get_meta("character_animator", null) as CharacterAnimator
		if _animation != null:
			_animation.animation_finished.connect(_on_animation_finished)
	if _animation == null and not first_person:
		push_error("RoguePlayer could not load the 6.5-head rig and animation library")
	if _has_pending_spawn:
		global_position = _pending_spawn
	_visual.rotation.y = _yaw + PI
	_camera.make_current()
	_distance_smooth = _distance
	_update_camera(0.0)

func spawn_at(world_feet: Vector3, yaw: float = NAN, pitch: float = NAN) -> void:
	_look_pending = Vector2.ZERO
	if is_finite(yaw):
		_yaw = yaw
	if is_finite(pitch):
		_pitch = clampf(pitch, -Stage.PITCH_LIMIT, Stage.PITCH_LIMIT) if first_person else _pitch
	if not is_node_ready():
		_pending_spawn = world_feet
		_has_pending_spawn = true
		return
	global_position = world_feet
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_key_was_down = false
	floor_snap_length = FLOOR_SNAP_DEFAULT
	_visual.rotation.y = _yaw + PI
	_action = &""
	if _char_anim != null:
		_char_anim.clear_pose()
		_char_anim.drive_locomotion(0.0, 0.016)
	reset_physics_interpolation()
	_distance_smooth = _distance
	_camera_range = _distance
	_stride = 0.0
	_bob_amp = 0.0
	_roll = 0.0
	_update_camera(0.0)

func set_controls_enabled(enabled: bool) -> void:
	_controls = enabled
	if not enabled:
		_look_pending = Vector2.ZERO
		_jump_buffer_timer = 0.0
		velocity.x = 0.0
		velocity.z = 0.0

func request_jump() -> void:
	if _controls and _action == &"":
		_jump_buffer_timer = jump_buffer_time

func _unhandled_input(event: InputEvent) -> void:
	if not _controls or _action != &"":
		return
	if event.is_action_pressed("ui_accept", false) or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_SPACE):
		request_jump()

## Soft pace cap for story beats (just woken, a conversation, the pendulum timing); INF lifts it.
func set_pace_limit(speed: float) -> void:
	_pace_limit = speed if speed > 0.0 else INF

func pace_limit() -> float:
	return _pace_limit

## Narrow the first-person FOV a little while a gaze charges on a small prop (0 = none).
func set_focus_pull(degrees: float) -> void:
	_focus_pull = clampf(degrees, 0.0, 8.0)

func set_first_person_framing(vertical_fov: float, pitch: float) -> void:
	first_person_fov = vertical_fov
	_look_pending = Vector2.ZERO
	_pitch = pitch

func orbit_by(relative: Vector2) -> void:
	if not _controls:
		return
	var dyaw := -relative.x * (Stage.LOOK_SENSITIVITY if first_person else 0.008)
	var dpitch := -relative.y * Stage.LOOK_SENSITIVITY if first_person else relative.y * 0.006
	_look_pending += Vector2(dyaw, dpitch)

func _apply_look(delta: float) -> void:
	if _look_pending == Vector2.ZERO:
		return
	var step := Stage.look_step(_look_pending, delta)
	_look_pending -= step
	_yaw = wrapf(_yaw + step.x, -PI, PI)
	var lo := -Stage.PITCH_LIMIT if first_person else 0.18
	var hi := Stage.PITCH_LIMIT if first_person else 1.45
	_pitch = clampf(_pitch + step.y, lo, hi)
	if (_pitch <= lo and _look_pending.y < 0.0) or (_pitch >= hi and _look_pending.y > 0.0):
		_look_pending.y = 0.0

func zoom_by(steps: float) -> void:
	if _controls and not first_person:
		_distance = clampf(_distance * pow(0.92, steps), 3.0, 14.0)

func camera() -> Camera3D:
	return _camera

## Run/View choose when an interaction succeeds; this only plays its visual clip.
func play_action(clip: StringName = &"interact") -> bool:
	if _animation == null or not _animation.has_animation(clip):
		return false
	if _animation.get_animation(clip).loop_mode != Animation.LOOP_NONE:
		return false
	_action = clip
	if _char_anim != null:
		_char_anim.play_gesture(clip)
	else:
		_animation.stop(true)
		_animation.play(clip, 0.10)
	return true

func snapshot() -> Dictionary:
	var cur_anim := ""
	if _char_anim != null:
		cur_anim = str(_char_anim.current_clip())
	elif _animation != null:
		cur_anim = _animation.current_animation
	return {
		"position": global_position, "velocity": velocity, "grounded": is_on_floor(),
		"yaw": _yaw, "pitch": _pitch, "camera_distance": 0.0 if first_person else _camera_range,
		"animation": cur_anim,
		"rig": _visual.get_meta("model_source", ""), "controls": _controls,
	}

func _physics_process(delta: float) -> void:
	if _action != &"" and _char_anim != null and not _char_anim.is_gesture_active():
		_action = &""
	var direction := Vector3.ZERO
	var sprint := false
	if _controls:
		if not first_person:
			_yaw = wrapf(_yaw + Input.get_axis("rogue_orbit_left", "rogue_orbit_right") * delta * 1.8, -PI, PI)
		if _action == &"":
			var axes := Input.get_vector("move_left", "move_right", "move_up", "move_down")
			direction = Vector3(axes.x, 0.0, axes.y).rotated(Vector3.UP, _yaw)
			sprint = Input.is_action_pressed("rogue_sprint") and not is_finite(_pace_limit)
	_sprinting = sprint and not direction.is_zero_approx()
	var speed := minf(SPRINT_SPEED if sprint else WALK_SPEED, _pace_limit)
	var grounded := is_on_floor()
	var planar := Feel.step_planar_velocity(
		Vector2(velocity.x, velocity.z),
		Vector2(direction.x, direction.z) * speed,
		delta,
		grounded,
		32.0,
		58.0,
		38.0,
		Feel.AIR_CONTROL,
		false
	)
	velocity.x = planar.x
	velocity.z = planar.y
	if grounded:
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	var jump_key_now := Input.is_action_pressed("ui_accept") or Input.is_physical_key_pressed(KEY_SPACE)
	if _controls and _action == &"":
		if Input.is_action_just_pressed("ui_accept") or (jump_key_now and not _jump_key_was_down):
			request_jump()
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	else:
		_jump_buffer_timer = 0.0
	_jump_key_was_down = jump_key_now
	if grounded and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	if _controls and _action == &"" and _jump_buffer_timer > 0.0 and (grounded or _coyote_timer > 0.0):
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		floor_snap_length = 0.0
	if velocity.y > 0.05:
		floor_snap_length = 0.0
	move_and_slide()
	if is_on_floor() and velocity.y <= 0.05:
		floor_snap_length = FLOOR_SNAP_DEFAULT
	var actual := get_real_velocity() * Vector3(1.0, 0.0, 1.0)
	if grounded and actual.length() > 0.2:
		var step_len := Feel.stride_for_stance(Feel.ST_RUN if sprint else Feel.ST_WALK)
		_stride = fmod(_stride + actual.length() * delta / step_len, 1.0)
	if not direction.is_zero_approx():
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(direction.x, direction.z), Feel.exp_damp(14.0, delta))
	if _char_anim != null and not first_person:
		_char_anim.drive_locomotion(actual.length() if _action == &"" else 0.0, delta)
	_update_camera(delta)

func _on_animation_finished(clip: StringName) -> void:
	if clip == _action:
		_action = &""

func _update_camera(delta: float) -> void:
	_apply_look(delta)
	if first_person:
		var planar_speed := Vector2(velocity.x, velocity.z).length()
		var moving := is_on_floor() and planar_speed > 0.35
		_bob_amp = lerpf(_bob_amp, clampf(planar_speed / WALK_SPEED, 0.0, 1.45) if moving else 0.0, Feel.exp_damp(9.0, delta))
		var bob := -cos(TAU * _stride) * 0.014 * _bob_amp
		var local_v := Vector3(velocity.x, 0.0, velocity.z).rotated(Vector3.UP, -_yaw)
		_roll = lerpf(_roll, -clampf(local_v.x / SPRINT_SPEED, -1.0, 1.0) * STRAFE_ROLL, Feel.exp_damp(8.0, delta))
		_camera.global_position = global_position + Vector3.UP * (Stage.EYE_HEIGHT + bob)
		_camera.rotation = Vector3(_pitch, _yaw, _roll)
		var target_fov := first_person_fov + (Stage.SPRINT_FOV_KICK if _sprinting else 0.0) - _focus_pull
		_camera.fov = lerpf(_camera.fov, target_fov, Feel.exp_damp(7.0, delta)) if delta > 0.0 else target_fov
		return
	var target_dist := clampf(_distance + (0.35 if _sprinting else 0.0), 3.0, 14.0)
	_distance_smooth = target_dist if delta <= 0.0 else lerpf(_distance_smooth, target_dist, Feel.exp_damp(10.0, delta))
	var focus := global_position + Vector3.UP * CAMERA_HEIGHT
	var direction := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _camera_shape
	query.transform = Transform3D(Basis.IDENTITY, focus)
	query.motion = direction * _distance_smooth
	query.collision_mask = camera_collision_mask
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.cast_motion(query)
	var safe_range := _distance_smooth
	if not hit.is_empty() and hit[0] < 1.0:
		safe_range = maxf(0.02, _distance_smooth * hit[0] - 0.04)
	if delta <= 0.0 or safe_range < _camera_range:
		_camera_range = safe_range
	else:
		_camera_range = lerpf(_camera_range, safe_range, Feel.exp_damp(8.0, delta))
	_camera.look_at_from_position(focus + direction * _camera_range, focus, Vector3.UP)

## Initial framing preset; movement and subsequent camera input stay unchanged.
func set_room_camera(pitch: float, distance: float) -> void:
	_look_pending = Vector2.ZERO
	_pitch = clampf(pitch,0.18,1.45)
	_distance = clampf(distance,3.0,14.0)
	_distance_smooth = _distance
