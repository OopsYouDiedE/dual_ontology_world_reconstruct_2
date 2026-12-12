extends CharacterBody3D
class_name ShoulderPlayer3D
## The detective in third person: tight over-the-shoulder exploring, with ONE Camera3D whose
## target moves between states (route C of levels/sandbox/test_controller_showcase/test_controller_showcase.tscn §2):
##   EXPLORE       Explore_OTS: tight shoulder cam (pivot 1.54 m, +0.32 m, arm 1.35 m, vFOV 66°,
##                 near 0.03 m); tighter still in narrow halls (0.26 m / 1.05 m when side clearance
##                 < 1.8 m); F4 = 1P compare (eye 1.62 m, vFOV 68°); hold RMB with the lantern =
##                 "raise and read" (push 0.6 m). Carrying (Explore_Carry): lantern in the LEFT hand,
##                 watch in the RIGHT; both arrive by a 0.22 s cubic-out re-parent, never a respawn.
##   TABLE_FOCUS   Table_Focus_1P: 1P over the desk (42° down, vFOV 50°, near 0.03 m), parallax
##   EXAMINE       Item_Examine_1P: the eye holds; mouse turns the held prop, wheel nearer/farther
## Every hand-over is a 0.20–0.28 s eased blend of the same camera — never a cut, never a second
## camera. The body hides (shadow only) in 1P states. Spring arm: sphere probe r 0.18 m, margin
## 0.08 m, fast-in (λ 22) / slow-out (λ 5.5); below 0.65 m the body dithers out to 15 %.

const ProductionCast := preload("res://gameplay/crossing/ProductionCast.gd")
const Feel := preload("res://framework/level/FeelProfile.gd")
const InputBuf := preload("res://framework/level/ActionInputBuffer.gd")
const Feedback := preload("res://framework/level/MotionFeedbackController.gd")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const CarryHands := preload("CarryHandPose3D.gd")
const StairStepper := preload("StairStepper3D.gd")
const PoseDriver := preload("LocomotionPoseDriver3D.gd")

signal state_changed(state: int)
## Mouse travel while examining (the level turns the held prop).
signal examine_turn(relative: Vector2)
signal examine_zoom(steps: float)
## Survival tool signals (lantern toggle R, pocket watch peek T, lowered gaze X, crouch C/Ctrl).
signal lantern_toggled(lit: bool)
signal watch_inspected()
signal gaze_lowered_changed(lowered: bool)
## Procedural locomotion stride cadence signal (0 = left foot, 1 = right foot).
signal footstep(side: int, speed: float)
## Emitted only when a physical ledge climb actually begins.
signal ledge_climb_started()

enum { EXPLORE, TABLE_FOCUS, EXAMINE }
enum { VIEW_SHOULDER, VIEW_FIRST }

# ── body (1.76 m detective, 6.5 heads) ──
const CAPSULE_RADIUS := 0.28
const CAPSULE_HEIGHT := 1.76
const CROUCH_CAPSULE_HEIGHT := 1.18
const WALK_SPEED := 1.85
const SPRINT_SPEED := 3.4
const CROUCH_SPEED_MULT := 0.62
## 0.12 s to full pace and to a stop: short inertia for precise stops at door frames.
const START_STOP_TIME := 0.12
const TURN_RATE := deg_to_rad(480.0)

# ── stairs & jump ──
const STAIR_MAX_HEIGHT := 0.38
const STAIR_MIN_DEPTH := 0.08
const STAIR_MAX_SNAP_DOWN := 0.45
const STAIR_MAX_SNAP_SPEED := 5.0
const FLOOR_SNAP_DEFAULT := 0.25

# ── out-of-bounds (KillZ) respawn safeguard ──
const OOB_SAFE_MIN_Y := -6.0
const OOB_KILL_Y := -15.0
const OOB_SAFE_RECORD_INTERVAL := 0.25
const OOB_RESPAWN_LIFT := 0.5

# ── shoulder camera ──
const PIVOT_HEIGHT := 1.54
const SHOULDER_X := 0.32
const ARM_LENGTH := 1.35
const OTS_FOV := 66.0
const SPRINT_FOV_BOOST := 3.5
const TIGHT_SHOULDER_X := 0.22
const TIGHT_ARM := 0.92
const TIGHT_CLEARANCE := 1.8
const ARM_PROBE_RADIUS := 0.24
const ARM_MARGIN := 0.14
const ARM_MIN_SAFE := 0.38
const ARM_RECOVER_MAX_SPEED := 1.45
const SIDE_RECOVER_SPEED := 2.4
const DIRECT_RECOVER_SPEED := 1.8
const LAMBDA_IN := 22.0
const LAMBDA_OUT := 3.2
const DITHER_START := 0.52
const DITHER_END := 0.28
const DITHER_MIN_ALPHA := 0.22
const NEAR_HIDE_ENTER := 0.30
const NEAR_HIDE_EXIT := 0.36
const SHOULDER_SWAP_TIME := 0.25
const OTS_PITCH_MIN := deg_to_rad(-65.0)
const OTS_PITCH_MAX := deg_to_rad(55.0)

# ── first person (compare / focus) ──
const EYE_HEIGHT := 1.62
const FP_FOV := 68.0
const NEAR_EXPLORE := 0.03
const NEAR_FOCUS := 0.03
const FAR_INDOOR := 90.0

# ── focus / examine ──
const FOCUS_IN := 0.26
const FOCUS_OUT := 0.22
const EXAMINE_BLEND := 0.20
const TABLE_FOV := 50.0
## 52°: a 240 mm sheet at 0.34 m fills ≈ 72 % of the screen height (spec 68–75 %).
const EXAMINE_FOV := 52.0
const PARALLAX_YAW := deg_to_rad(26.0)
const PARALLAX_PITCH := deg_to_rad(16.0)
const STAND_IN := 0.25

# ── lantern ──
const LANTERN_READ_PUSH := 0.6
const LANTERN_READ_FOV := 42.0
## Lantern in the LEFT hand, at the hip; within 0.35 m of a wall it draws 0.18 m in to the chest.
const HAND_REST := Vector3(-0.42, 1.08, -0.18)
const HAND_PROBE := 0.35
const HAND_RETRACT := 0.18
const CHEST := Vector3(0.0, 1.05, 0.0)
## Watch in the RIGHT hand, dial turned up and back so the shoulder cam sees it.
const RIGHT_HAND := Vector3(0.36, 0.96, -0.02)
const WATCH_POSE := Vector3(deg_to_rad(18.0), deg_to_rad(-12.0), 0.0)
const LANTERN_RING_GRIP := Transform3D(Basis.IDENTITY, Vector3(0, 0.318, 0))
const HAND_OVER := 0.22

@export_flags_3d_physics var camera_collision_mask := 15
@export var hero_id := "whitebox"
## Opt-in AcademyStage.look_step smoothing (false keeps 1:1 raw mouse response).
@export var use_look_smoothing := false
@export var jump_velocity: float = 4.4
@export var gravity: float = 16.5
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@export var two_speed_mode: bool = false
@export var two_speed_slow_walk: float = 1.18
@export var two_speed_run: float = 3.20

var state: int = EXPLORE
var view: int = VIEW_SHOULDER
var camera: Camera3D
var facing: Node3D
var visual: Node3D
var hand: Node3D
var right_hand: Node3D
var two_hand_socket: Node3D = null
var held_lantern: Node3D
var held_watch: Node3D
var held_two_handed: Node3D = null
var controls := true
var ai_input_active := false
var ai_move_world := Vector3.ZERO
var ai_sprint := false
var ai_formal_walk := false
var ai_has_look_yaw := false
var ai_look_yaw := 0.0

var yaw := 0.0
var pitch := deg_to_rad(-8.0)
var body_yaw := 0.0
var shoulder_sign := 1.0
var arm := ARM_LENGTH
var tight := 0.0
var lantern_read := 0.0
var sprinting := false

var _shoulder := 1.0
var _side_free_smooth := 1.0
var _direct_free_smooth := 1.0
var _char_anim: CharacterAnimator
var _carry_hands: CarryHands
var _pose_driver: PoseDriver
var _stair_stepper: StairStepper
var _input_buf: InputBuf
var _feedback: Feedback
var _collision_shape: CollisionShape3D
var _capsule_shape: CapsuleShape3D
var _sweep_shape: SphereShape3D
var _sweep_query: PhysicsShapeQueryParameters3D
var _stand_shape: CapsuleShape3D
var _stand_query: PhysicsShapeQueryParameters3D
var _ray_query: PhysicsRayQueryParameters3D
var _ray_result: PhysicsIntersectRayResult3D
var _blend_from := Transform3D.IDENTITY
var _blend_from_fov := OTS_FOV
var _blend_t := 1.0
var _blend_dur := FOCUS_IN
var _focus_xform := Transform3D.IDENTITY
var _read_from_explore := false
var _examine_xform := Transform3D.IDENTITY
var _has_examine_xform := false
var pivot_height_override := -1.0
var shoulder_x_override := -1.0
var arm_length_override := -1.0
var ots_fov_override := -1.0
## Opt-in survival tool bindings (enabled progressively in WakeRoom and on in expeditions).
var allow_lamp_toggle := false
var allow_watch_peek := false
var allow_gaze_lower := false
var allow_crouch := false
var allow_controller_actions := false
## Opt-in debug action hotkeys (1..9, Z, G, etc.); disabled by default so whitebox never hijacks keys.
@export var allow_debug_action_hotkeys := false
var _cached_tight_target := 0.0
var _cached_side_free_target := 1.0
var _cached_arm_free_frac := 1.0
var _cached_direct_free := 1.0
var lantern_lit := true
var _formal_walk := false
var _action_state: StringName = &""  # "", "sliding", "rolling", "sitting", "pushing", "repairing", "talking", "downed"
var _action_timer := 0.0
var _slide_dir := Vector3.ZERO
var _roll_dir := Vector3.ZERO
var _prev_idle_yaw := 0.0
var _turn_accum := 0.0
var _turn_cooldown := 0.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_t := 1.0
var _climb_dur := 0.62
var _climb_end_crouch := false
var _left_hand_attach: BoneAttachment3D
var gaze_lowered := false
var crouching := false
var _crouch_desired := false
var _auto_crouch := false
var _was_under_low_ceiling := false
var _crouch_t := 0.0
var _airborne_time := 0.0
var _watch_peek_left := 0.0
var _parallax := Vector2.ZERO
var _focus_parallax_enabled := true
var _look_pending := Vector2.ZERO
var _window_focused := true
var _stand_from := Vector3.ZERO
var _stand_to := Vector3.ZERO
var _stand_yaw := 0.0
var _stand_t := 1.0
var _hand_tuck := 0.0
var _sway := Vector2.ZERO
var _last_velocity := Vector3.ZERO
var _real_planar_speed := 0.0
var _was_on_floor := true
var _pre_land_vy := 0.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _jump_key_was_down := false
var _sprint_fov_t := 0.0
var _breath_phase := 0.0
var _breath_intensity: float = 1.0
var _mouse_look_idle_time := 0.0
var _geoms: Array[GeometryInstance3D] = []
var _fade := 1.0
var _last_safe_pos := Vector3.ZERO
var _has_last_safe_pos := false
var _safe_pos_timer := 0.0

# Predictive push-coupling state (Task A)
const PUSH_GRACE_TIME := 0.08
var _push_target: RigidBody3D = null
var _push_normal := Vector3.ZERO
var _push_grace_timer := 0.0
var _push_speed := 0.0
var _push_motion_params := PhysicsTestMotionParameters3D.new()
var _push_motion_result := PhysicsTestMotionResult3D.new()
var _push_rb_params := PhysicsTestMotionParameters3D.new()
var _push_rb_result := PhysicsTestMotionResult3D.new()

# Rideable ball state (Task B: 80x80 / 120x120 ball riding & pedaling)
const RIDE_REGRAB_COOLDOWN := 0.35
const RIDE_FOOT_CLEARANCE := 0.015
var riding_ball: RigidBody3D = null
var _mount_from := Vector3.ZERO
var _mount_t := 1.0
var _mount_dur := 0.28
var _ride_balance_offset := Vector3.ZERO
var _ride_cam_height_bonus := 0.0
var _ride_cam_arm_bonus := 0.0
var _dismounted_ball: RigidBody3D = null
var _ride_regrab_cooldown := 0.0
var _ride_motion_params := PhysicsTestMotionParameters3D.new()
var _ride_motion_result := PhysicsTestMotionResult3D.new()


func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"env_tracked_body")
	if collision_layer == 1:
		collision_layer = 2
	if collision_mask == 1:
		collision_mask = 5
	else:
		collision_mask |= 4
	floor_snap_length = FLOOR_SNAP_DEFAULT
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(50.0)

	_stair_stepper = StairStepper.new()
	_stair_stepper.configure(STAIR_MAX_HEIGHT, STAIR_MIN_DEPTH, STAIR_MAX_SNAP_DOWN, STAIR_MAX_SNAP_SPEED)
	_input_buf = InputBuf.new(coyote_time)
	_feedback = Feedback.new()

	_collision_shape = CollisionShape3D.new()
	_capsule_shape = CapsuleShape3D.new()
	_capsule_shape.radius = CAPSULE_RADIUS
	_capsule_shape.height = CAPSULE_HEIGHT
	_collision_shape.shape = _capsule_shape
	_collision_shape.position.y = CAPSULE_HEIGHT * 0.5
	add_child(_collision_shape)

	# Reusable physics queries for zero per-frame allocations.
	_sweep_shape = SphereShape3D.new()
	_sweep_shape.radius = ARM_PROBE_RADIUS
	_sweep_query = PhysicsShapeQueryParameters3D.new()
	_sweep_query.shape = _sweep_shape
	# Check only the upper headroom needed to stand up (1.22m..1.76m) so slopes/stairs never block standing.
	_stand_shape = CapsuleShape3D.new()
	_stand_shape.radius = maxf(CAPSULE_RADIUS - 0.04, 0.05)
	_stand_shape.height = maxf(CAPSULE_HEIGHT - CROUCH_CAPSULE_HEIGHT - 0.04, 0.2)
	_stand_query = PhysicsShapeQueryParameters3D.new()
	_stand_query.shape = _stand_shape
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_result = PhysicsIntersectRayResult3D.new()

	facing = Node3D.new()
	facing.name = "Facing"
	add_child(facing)
	visual = Node3D.new()
	visual.name = "Visual"
	visual.rotation.y = PI
	facing.add_child(visual)
	var effective_hero := hero_id
	if effective_hero != "whitebox" and WhiteboxRender.is_test_level(self):
		effective_hero = "whitebox"
	if effective_hero == "whitebox":
		allow_crouch = true
		allow_controller_actions = true
	if ProductionCast.attach_hero(visual, effective_hero):
		_char_anim = visual.get_meta("character_animator", null) as CharacterAnimator
	_collect_geoms()
	hand = Node3D.new()
	hand.name = "LanternHand"
	hand.position = HAND_REST
	facing.add_child(hand)
	right_hand = Node3D.new()
	right_hand.name = "WatchHand"
	right_hand.position = RIGHT_HAND
	right_hand.rotation = WATCH_POSE
	facing.add_child(right_hand)
	two_hand_socket = Node3D.new()
	two_hand_socket.name = "TwoHandSocket"
	two_hand_socket.position = Vector3(0.0, 1.02, -0.52)
	facing.add_child(two_hand_socket)
	var skeleton := visual.get_meta("skeleton", null) as Skeleton3D if visual.has_meta("skeleton") else null
	var uses_native_carry := _char_anim != null and _char_anim.has_clip(&"idle_lantern") and _char_anim.has_clip(&"walk_carry")
	if skeleton != null:
		if uses_native_carry:
			for bn in ["mixamorig_LeftHand", "mixamorig:LeftHand", "LeftHand"]:
				if skeleton.find_bone(bn) >= 0:
					_left_hand_attach = BoneAttachment3D.new()
					_left_hand_attach.name = "LeftHandSocket"
					_left_hand_attach.bone_name = bn
					skeleton.add_child(_left_hand_attach)
					break
		_carry_hands = CarryHands.new()
		_carry_hands.name = "CarryHandPose"
		if uses_native_carry:
			_carry_hands.active = false
		_carry_hands.configure(skeleton, facing, hand, right_hand)
		skeleton.add_child(_carry_hands)
		# Place CarryHandPose before TwistDisperser / SpringBones / SpringGuard / Correctives
		# so downstream twist dispersion and corrective shapes evaluate the carried-arm pose.
		var insert_idx := skeleton.get_child_count() - 1
		for mod_name in ["TwistDisperser", "SpringBones", "SpringGuard", "Correctives"]:
			var mod_node := skeleton.get_node_or_null(mod_name)
			if mod_node != null:
				insert_idx = mini(insert_idx, mod_node.get_index())
		skeleton.move_child(_carry_hands, insert_idx)
		_pose_driver = PoseDriver.new()
		_pose_driver.name = "LocomotionPoseDriver"
		add_child(_pose_driver)
		_pose_driver.configure(skeleton, visual)
		_pose_driver.footstep.connect(_on_pose_footstep)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = NEAR_EXPLORE
	camera.far = FAR_INDOOR
	camera.fov = OTS_FOV
	add_child(camera)
	camera.make_current()
	body_yaw = yaw
	facing.rotation.y = body_yaw
	camera.global_transform = _explore_target()
	if global_position.y > OOB_SAFE_MIN_Y:
		_last_safe_pos = global_position
		_has_last_safe_pos = true
		_safe_pos_timer = 0.0


func _collect_geoms() -> void:
	_geoms.clear()
	for n in visual.find_children("*", "GeometryInstance3D", true, false):
		_geoms.append(n as GeometryInstance3D)


func _on_pose_footstep(side: int, speed: float) -> void:
	footstep.emit(side, speed)


# ── public API ───────────────────────────────────────────────────────────────

func set_ai_input(move_world: Vector3, look_yaw := INF, sprint := false, formal_walk := false) -> void:
	ai_input_active = true
	ai_move_world = Vector3(move_world.x, 0.0, move_world.z)
	ai_sprint = sprint
	ai_formal_walk = formal_walk
	ai_has_look_yaw = is_finite(look_yaw)
	if ai_has_look_yaw:
		ai_look_yaw = look_yaw


func clear_ai_input() -> void:
	ai_input_active = false
	ai_move_world = Vector3.ZERO
	ai_sprint = false
	ai_formal_walk = false
	ai_has_look_yaw = false


func set_two_speed_mode(enabled: bool, slow_walk: float = 1.18, run_speed: float = 3.20) -> void:
	two_speed_mode = enabled
	two_speed_slow_walk = maxf(0.2, slow_walk)
	two_speed_run = maxf(two_speed_slow_walk, run_speed)


func is_gesture_active() -> bool:
	if _char_anim == null:
		return false
	return _char_anim._gesture_left > 0.05 or _char_anim._pose_blend > 0.18


func spawn_at(feet: Vector3, look_yaw: float) -> void:
	global_position = feet
	if feet.y > OOB_SAFE_MIN_Y:
		_last_safe_pos = feet
		_has_last_safe_pos = true
		_safe_pos_timer = 0.0
	yaw = look_yaw
	body_yaw = look_yaw
	ai_look_yaw = look_yaw
	ai_has_look_yaw = false
	velocity = Vector3.ZERO
	_last_velocity = Vector3.ZERO
	_real_planar_speed = 0.0
	_look_pending = Vector2.ZERO
	_was_on_floor = true
	_pre_land_vy = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_key_was_down = false
	floor_snap_length = FLOOR_SNAP_DEFAULT
	_sprint_fov_t = 0.0
	_breath_phase = 0.0
	_mouse_look_idle_time = 0.0
	_climb_end_crouch = false
	_auto_crouch = false
	_was_under_low_ceiling = false
	_airborne_time = 0.0
	crouching = false
	_crouch_desired = false
	if _stair_stepper != null:
		_stair_stepper.reset(true)
	if _pose_driver != null:
		_pose_driver.reset()
	if _input_buf != null:
		_input_buf.clear()
	if _feedback != null:
		_feedback.reset()
	if _char_anim != null and _char_anim.rig() != null:
		_char_anim.rig().reset_springs()
	_cached_tight_target = 0.0
	_cached_side_free_target = 1.0
	_cached_arm_free_frac = 1.0
	_cached_direct_free = 1.0
	if is_instance_valid(facing):
		facing.position.y = 0.0
		facing.rotation.y = body_yaw
	if is_inside_tree():
		reset_physics_interpolation()
	if is_instance_valid(camera):
		_side_free_smooth = 1.0
		_direct_free_smooth = 1.0
		camera.global_transform = _explore_target()
		_blend_t = 1.0

## Carry the player through a seam (PortalPort3D, the spin rule): `xf` maps the world behind one
## port onto the world in front of its partner. Speed, view and stride carry over; only the place
## and the heading turn with the seam, so walking through reads as walking on.
func teleport_by(xf: Transform3D) -> void:
	var turn := xf.basis.get_euler().y
	global_position = xf * global_position
	yaw += turn
	body_yaw += turn
	velocity = xf.basis * velocity
	_last_velocity = xf.basis * _last_velocity
	_stand_from = xf * _stand_from
	_stand_to = xf * _stand_to
	_stand_yaw += turn
	if _has_last_safe_pos:
		_last_safe_pos = xf * _last_safe_pos
	if global_position.y > OOB_SAFE_MIN_Y:
		_last_safe_pos = global_position
		_has_last_safe_pos = true
		_safe_pos_timer = 0.0
	if _char_anim != null and _char_anim.rig() != null:
		_char_anim.rig().reset_springs()
	if is_instance_valid(facing):
		facing.rotation.y = body_yaw
	if is_instance_valid(camera):
		camera.global_transform = xf * camera.global_transform
		_blend_from = xf * _blend_from
	if is_inside_tree():
		reset_physics_interpolation()
		if is_instance_valid(camera):
			camera.reset_physics_interpolation()


func set_view(v: int) -> void:
	if v == view or state != EXPLORE:
		return
	_begin_blend(0.30)
	view = v
	_apply_body_visibility()


func toggle_view() -> void:
	set_view(VIEW_FIRST if view == VIEW_SHOULDER else VIEW_SHOULDER)


func swap_shoulder() -> void:
	shoulder_sign = -shoulder_sign


## Fly into the desk: the body steps to `stand_feet` facing `stand_yaw` (0.25 s) while the one
## camera eases (0.28 s cubic out) into `eye` (its basis looks at the desk).
func enter_table_focus(eye: Transform3D, stand_feet: Vector3, stand_yaw: float, enable_parallax: bool = true) -> void:
	_focus_xform = eye
	_focus_parallax_enabled = enable_parallax
	_parallax = Vector2.ZERO
	_look_pending = Vector2.ZERO
	_stand_from = global_position
	_stand_to = stand_feet
	_stand_yaw = stand_yaw
	_stand_t = 0.0
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	floor_snap_length = FLOOR_SNAP_DEFAULT
	_begin_blend(FOCUS_IN)
	_set_state(TABLE_FOCUS)


## Smoothly retarget the TABLE_FOCUS camera (e.g. when opening inventory or resizing a worktable).
func set_table_focus_target(eye: Transform3D, blend_duration: float = FOCUS_IN) -> void:
	if state != TABLE_FOCUS:
		return
	_focus_xform = eye
	if blend_duration <= 0.0:
		_blend_t = 1.0
		if is_instance_valid(camera):
			camera.global_transform = _focus_with_parallax()
	else:
		_begin_blend(blend_duration)


func enter_examine(eye: Transform3D = Transform3D.IDENTITY, use_eye := false) -> void:
	if state == TABLE_FOCUS:
		_examine_xform = eye
		_has_examine_xform = use_eye
		_look_pending = Vector2.ZERO
		_begin_blend(EXAMINE_BLEND)
		_set_state(EXAMINE)


## Inspect from the current physical eye without the table-focus foot snap.
func enter_first_person_examine(eye: Transform3D) -> void:
	if state != EXPLORE:
		return
	_read_from_explore = true
	_focus_xform = eye
	_look_pending = Vector2.ZERO
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	floor_snap_length = FLOOR_SNAP_DEFAULT
	_begin_blend(EXAMINE_BLEND)
	_set_state(EXAMINE)


func leave_examine() -> void:
	if state == EXAMINE:
		_begin_blend(0.22)
		var resume := EXPLORE if _read_from_explore else TABLE_FOCUS
		_read_from_explore = false
		_set_state(resume)


func leave_focus() -> void:
	if state == EXPLORE:
		return
	# Back behind the shoulder, looking where the desk eye looked.
	yaw = body_yaw
	pitch = deg_to_rad(-14.0)
	_look_pending = Vector2.ZERO
	_begin_blend(FOCUS_OUT)
	_set_state(EXPLORE)


## The eye in table focus / examine: where to hold an examined prop.
func eye_transform() -> Transform3D:
	return camera.global_transform


## Both methods take a live prop and return the existing 0.22 s reparent tween.
## `prop_grip` is the contact frame in prop-local space: it will align with the hand socket.
## The default matches DeskLantern3D's ring; a revised prop can pass its own grip marker transform.
func hold_lantern(lantern: Node3D, prop_grip: Transform3D = LANTERN_RING_GRIP) -> Tween:
	held_lantern = lantern
	if _left_hand_attach != null:
		var grip := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, 0.04))
		return _hand_over(lantern, _left_hand_attach, grip)
	if _carry_hands != null:
		_carry_hands.set_item(0, lantern)
	return _hand_over(lantern, hand, prop_grip.affine_inverse())


## The default supports a dial-up watch with XII along the prop's local -Z.
func hold_watch(watch: Node3D, prop_grip: Transform3D = Transform3D.IDENTITY) -> Tween:
	held_watch = watch
	if _carry_hands != null:
		_carry_hands.set_item(1, watch)
	return _hand_over(watch, right_hand, prop_grip.affine_inverse())


func hold_two_handed(prop: Node3D) -> void:
	if not is_instance_valid(prop) or not is_instance_valid(two_hand_socket):
		return
	held_two_handed = prop
	if prop is RigidBody3D:
		var rb := prop as RigidBody3D
		rb.freeze = true
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
	if prop.get_parent() == null:
		two_hand_socket.add_child(prop)
	elif prop.get_parent() != two_hand_socket:
		prop.reparent(two_hand_socket, true)
	prop.transform = Transform3D.IDENTITY


func release_two_handed() -> Node3D:
	var prop := held_two_handed
	held_two_handed = null
	if not is_instance_valid(prop):
		return null
	return prop


func is_carrying_two_handed() -> bool:
	return is_instance_valid(held_two_handed)


func compute_drop_transform(distance: float = 0.85, half_height: float = 0.2) -> Transform3D:
	var fwd := Vector3(-sin(body_yaw), 0.0, -cos(body_yaw)).normalized()
	var drop_dist := maxf(distance, 0.2)
	var origin_chest := global_position + Vector3.UP * maxf(half_height + 0.35, 0.55)
	var target_xz := global_position + fwd * drop_dist
	var drop_y := global_position.y + half_height

	if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var space := get_world_3d().direct_space_state
		var exclude_rids: Array[RID] = [get_rid()]
		if is_instance_valid(held_two_handed) and held_two_handed is CollisionObject3D:
			exclude_rids.append((held_two_handed as CollisionObject3D).get_rid())
		_ray_query.from = origin_chest
		_ray_query.to = origin_chest + fwd * (drop_dist + half_height)
		_ray_query.collision_mask = 1
		_ray_query.exclude = exclude_rids
		if space.intersect_ray_into(_ray_query, _ray_result):
			var wall_dist := maxf(origin_chest.distance_to(_ray_result.position) - half_height - 0.08, 0.32)
			target_xz = global_position + fwd * minf(drop_dist, wall_dist)

		_ray_query.from = Vector3(target_xz.x, global_position.y + 1.2, target_xz.z)
		_ray_query.to = Vector3(target_xz.x, global_position.y - 3.0, target_xz.z)
		_ray_query.collision_mask = 1
		_ray_query.exclude = exclude_rids
		if space.intersect_ray_into(_ray_query, _ray_result):
			drop_y = _ray_result.position.y + half_height + 0.01

	return Transform3D(Basis(Vector3.UP, body_yaw), Vector3(target_xz.x, drop_y, target_xz.z))


func _hand_over(n: Node3D, socket: Node3D, grip: Transform3D) -> Tween:
	if n.get_parent() == null:
		socket.add_child(n)
	elif n.get_parent() != socket:
		n.reparent(socket, true)
	var tw := create_tween().bind_node(n).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "transform", grip, HAND_OVER)
	return tw


func set_lantern_lit(lit: bool) -> void:
	if not is_instance_valid(held_lantern):
		return
	lantern_lit = lit
	if "lit" in held_lantern:
		held_lantern.lit = lit
	lantern_toggled.emit(lit)


func toggle_lantern() -> bool:
	if not _lantern_is_carried():
		return lantern_lit
	set_lantern_lit(not lantern_lit)
	return lantern_lit


func peek_watch(duration := 1.2) -> bool:
	if not is_instance_valid(held_watch):
		return false
	_watch_peek_left = maxf(_watch_peek_left, duration)
	watch_inspected.emit()
	return true


func set_gaze_lowered(lowered: bool) -> void:
	if gaze_lowered == lowered:
		return
	gaze_lowered = lowered
	if lowered:
		pitch = minf(pitch, deg_to_rad(-28.0))
	elif _char_anim != null:
		_char_anim.clear_look_target()
	gaze_lowered_changed.emit(lowered)


func set_crouching(down: bool) -> void:
	_crouch_desired = down
	if down:
		crouching = true
		_auto_crouch = false
	elif _can_stand_up():
		crouching = false
		_auto_crouch = false
		_was_under_low_ceiling = false
		if _char_anim != null and _char_anim.current_pose() in [&"crouch_idle", &"crouch_walk"]:
			_char_anim.clear_pose()


func add_camera_trauma(amount: float) -> void:
	if _feedback != null:
		_feedback.add_trauma(amount)


func kick_fov(delta_deg: float) -> void:
	if _feedback != null:
		_feedback.trigger_fov_kick(delta_deg)


func trigger_hitstop(duration: float) -> void:
	if _feedback != null:
		_feedback.trigger_local_hitstop(duration)


func set_breath_intensity(mult: float) -> void:
	_breath_intensity = maxf(0.0, mult)


func request_jump() -> void:
	if not controls or state != EXPLORE:
		return
	_jump_buffer_timer = jump_buffer_time
	if _input_buf != null:
		_input_buf.buffer_action(&"jump", jump_buffer_time)


func is_first_person() -> bool:
	return state != EXPLORE or view == VIEW_FIRST


func snapshot() -> Dictionary:
	return {
		"state": ["explore", "table_focus", "examine"][state],
		"view": "first" if view == VIEW_FIRST else "shoulder",
		"fov": camera.fov, "near": camera.near, "far": camera.far,
		"arm": arm, "tight": tight, "shoulder": _shoulder, "lantern_read": lantern_read,
		"lantern_lit": lantern_lit, "gaze_lowered": gaze_lowered, "crouching": crouching,
		"blend": _blend_t, "fade": _fade, "position": global_position,
		"camera": camera.global_position, "hand_tuck": _hand_tuck,
	}


# ── input ────────────────────────────────────────────────────────────────────

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_window_focused = false
			_look_pending = Vector2.ZERO
			if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_window_focused = true


func _is_window_focused() -> bool:
	if not _window_focused:
		return false
	if DisplayServer.get_name().to_lower() == "headless":
		return true
	return DisplayServer.window_is_focused()


func _has_active_modal() -> bool:
	if not is_inside_tree():
		return false
	var guard := get_tree().root.get_node_or_null("WindowFocusMouseGuard")
	return guard != null and bool(guard.call("has_modal"))


func _unhandled_input(event: InputEvent) -> void:
	if not controls or _has_active_modal():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _is_window_focused():
			look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		var allow_capture := state == EXPLORE or (state == TABLE_FOCUS and _focus_parallax_enabled) or state == EXAMINE
		if allow_capture and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			var vp := get_viewport()
			if not _has_active_modal() and _is_window_focused() and (vp == null or vp.gui_get_hovered_control() == null):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif state == EXAMINE and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			examine_zoom.emit(1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
	elif state == EXPLORE and (event.is_action_pressed("ui_accept", false) or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_SPACE)):
		request_jump()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if state == EXPLORE:
			if k == KEY_R and allow_lamp_toggle and _lantern_is_carried():
				toggle_lantern()
				get_viewport().set_input_as_handled()
			elif k == KEY_T and allow_watch_peek and is_instance_valid(held_watch):
				peek_watch()
				get_viewport().set_input_as_handled()
			elif k == KEY_X and allow_gaze_lower:
				set_gaze_lowered(not gaze_lowered)
				get_viewport().set_input_as_handled()
			elif (k == KEY_C or k == KEY_CTRL) and allow_crouch:
				if allow_controller_actions and sprinting and is_on_floor() and _action_state == &"" and _char_anim != null and _char_anim.has_clip(&"slide_start"):
					trigger_controller_action(&"slide")
				else:
					set_crouching(not _crouch_desired)
				get_viewport().set_input_as_handled()
			elif allow_controller_actions and allow_debug_action_hotkeys and _handle_controller_action_key(k):
				get_viewport().set_input_as_handled()
			elif allow_controller_actions and k == KEY_E:
				# Play interact gesture alongside normal interaction HUD without consuming E
				trigger_controller_action(&"interact")
		elif _input_buf != null:
			# Buffer survival tool actions during brief focus/examine transitions.
			if k == KEY_R and allow_lamp_toggle:
				_input_buf.buffer_action(&"toggle_lantern")
			elif k == KEY_T and allow_watch_peek:
				_input_buf.buffer_action(&"peek_watch")
			elif k == KEY_C and allow_crouch:
				_input_buf.buffer_action(&"toggle_crouch")


## Raw 1:1 look by default; optional AcademyStage.look_step smoothing when enabled.
func look(relative: Vector2) -> void:
	if state == EXAMINE:
		examine_turn.emit(relative)
		return
	if relative.length_squared() > 0.0001:
		_mouse_look_idle_time = 0.0
	var delta_ang := Vector2(-relative.x * Stage.LOOK_SENSITIVITY, -relative.y * Stage.LOOK_SENSITIVITY)
	if use_look_smoothing:
		_look_pending += delta_ang
		return
	_apply_look_delta(delta_ang)


func _apply_look_delta(step: Vector2) -> void:
	match state:
		EXPLORE:
			yaw = wrapf(yaw + step.x, -PI, PI)
			var lo := -Stage.PITCH_LIMIT if view == VIEW_FIRST else OTS_PITCH_MIN
			var hi := Stage.PITCH_LIMIT if view == VIEW_FIRST else OTS_PITCH_MAX
			if gaze_lowered:
				hi = minf(hi, deg_to_rad(-22.0))
			pitch = clampf(pitch + step.y, lo, hi)
		TABLE_FOCUS:
			if _focus_parallax_enabled:
				_parallax.x = clampf(_parallax.x + step.x, -PARALLAX_YAW, PARALLAX_YAW)
				_parallax.y = clampf(_parallax.y + step.y, -PARALLAX_PITCH, PARALLAX_PITCH)
			else:
				_parallax = Vector2.ZERO


func _drain_look_smoothing(delta: float) -> void:
	if _look_pending == Vector2.ZERO:
		return
	var step := Stage.look_step(_look_pending, delta)
	_look_pending -= step
	_apply_look_delta(step)


# ── simulation ───────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	var effective_controls := controls and not _has_active_modal()
	if _input_buf != null:
		_input_buf.tick(delta)
		if state == EXPLORE and effective_controls:
			_consume_buffered_actions()

	# Auto stand-up when leaving low ducts/vents once overhead clearance opens,
	# while preserving explicit manual crouch (_crouch_desired == true).
	if crouching:
		var can_stand := _can_stand_up()
		if not can_stand:
			_was_under_low_ceiling = true
		elif not _crouch_desired:
			crouching = false
			_auto_crouch = false
			_was_under_low_ceiling = false
			if _char_anim != null and _char_anim.current_pose() in [&"crouch_idle", &"crouch_walk"]:
				_char_anim.clear_pose()
		elif _was_under_low_ceiling:
			_was_under_low_ceiling = false
	_update_crouch_capsule(delta)

	var wish := Vector3.ZERO
	sprinting = false
	_formal_walk = false
	if ai_input_active and state == EXPLORE:
		wish = Vector3(ai_move_world.x, 0.0, ai_move_world.z)
		if wish.length() > 1.0:
			wish = wish.normalized()
		if not wish.is_zero_approx() and _action_state in [&"sitting", &"pushing", &"repairing", &"talking", &"downed"]:
			_exit_controller_action_state()
		_formal_walk = (not two_speed_mode) and ai_formal_walk and not wish.is_zero_approx() and not crouching
		sprinting = ai_sprint and not wish.is_zero_approx() and not crouching and not _formal_walk
		if ai_has_look_yaw:
			yaw = lerp_angle(yaw, ai_look_yaw, minf(1.0, delta * 3.5))
	elif effective_controls and state == EXPLORE:
		var axes := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		wish = Vector3(axes.x, 0.0, axes.y).rotated(Vector3.UP, yaw)
		if not wish.is_zero_approx() and _action_state in [&"sitting", &"pushing", &"repairing", &"talking", &"downed"]:
			_exit_controller_action_state()
		var shift_held := Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SHIFT) or Input.is_action_pressed("rogue_sprint")
		if shift_held and not wish.is_zero_approx() and crouching and _action_state != &"sliding" and _can_stand_up():
			set_crouching(false)
		_formal_walk = (not two_speed_mode) and (Input.is_physical_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_ALT)) and not wish.is_zero_approx() and not crouching
		sprinting = shift_held and not wish.is_zero_approx() and not crouching and not _formal_walk
	if not wish.is_zero_approx() and _action_state == &"" and _char_anim != null and _char_anim._gesture_clip in [&"interact", &"pickup", &"chest_open"]:
		_char_anim._gesture_left = 0.0
		_char_anim._gesture_clip = &""
		_char_anim.clear_pose()
	_tick_controller_action_state(delta)
	var speed := 0.0
	if two_speed_mode:
		if sprinting:
			speed = two_speed_run
		elif crouching:
			speed = two_speed_slow_walk * 0.72
		else:
			speed = two_speed_slow_walk
	else:
		speed = SPRINT_SPEED if sprinting else (WALK_SPEED * CROUCH_SPEED_MULT if crouching else (WALK_SPEED * 0.60 if _formal_walk else WALK_SPEED))
	if _action_state == &"sliding":
		wish = _slide_dir
		speed = SPRINT_SPEED * 1.05
	elif _action_state == &"rolling":
		wish = _roll_dir
		speed = SPRINT_SPEED * 0.92
	elif _action_state in [&"sitting", &"downed"]:
		wish = Vector3.ZERO
		speed = 0.0
	var top_speed := two_speed_run if two_speed_mode else SPRINT_SPEED
	var accel := top_speed / START_STOP_TIME
	var planar := Feel.step_planar_velocity(
		Vector2(velocity.x, velocity.z),
		Vector2(wish.x, wish.z) * speed,
		delta,
		is_on_floor(),
		accel,
		accel * 1.4,
		accel,
		Feel.AIR_CONTROL,
		crouching
	)
	_tick_dismount_exception(delta)
	if state != EXPLORE:
		planar = Vector2.ZERO
	if _action_state != &"mounting_ball" and _action_state != &"riding_ball":
		velocity.x = planar.x
		velocity.z = planar.y
	var on_floor_pre := is_on_floor()
	if on_floor_pre:
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_pre_land_vy = velocity.y

	var jump_key_now := Input.is_action_pressed("ui_accept") or Input.is_physical_key_pressed(KEY_SPACE)
	if effective_controls and state == EXPLORE:
		if Input.is_action_just_pressed("ui_accept") or (jump_key_now and not _jump_key_was_down):
			request_jump()
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	else:
		_jump_buffer_timer = 0.0
		if _input_buf != null:
			_input_buf.clear(&"jump")
	_jump_key_was_down = jump_key_now

	if _action_state == &"mounting_ball" or _action_state == &"riding_ball":
		pass
	elif on_floor_pre and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	var dismounted_this_frame := false
	if _action_state == &"riding_ball" and effective_controls and state == EXPLORE and _jump_buffer_timer > 0.0:
		dismount_ball(wish)
		dismounted_this_frame = true
		if _input_buf != null:
			_input_buf.consume_action(&"jump")
			_input_buf.consume_coyote()

	var can_jump := (not dismounted_this_frame) and effective_controls and state == EXPLORE and _stand_t >= 1.0 and _action_state != &"climbing" and _action_state != &"mounting_ball" and _action_state != &"riding_ball" and (on_floor_pre or _coyote_timer > 0.0)
	if can_jump and _jump_buffer_timer > 0.0:
		if try_mount_ball():
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			if _input_buf != null:
				_input_buf.consume_action(&"jump")
				_input_buf.consume_coyote()
			can_jump = false
		elif allow_controller_actions and _try_start_ledge_climb(false):
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			if _input_buf != null:
				_input_buf.consume_action(&"jump")
				_input_buf.consume_coyote()
			can_jump = false
	# Mid-air ledge mantle: only when pressing/holding Jump (Space) during a jump, never when walking off an edge
	if effective_controls and state == EXPLORE and allow_controller_actions and _stand_t >= 1.0 and _action_state == &"" and not on_floor_pre:
		var wants_air_mantle := _jump_buffer_timer > 0.0 or (jump_key_now and velocity.y < jump_velocity * 0.72 and velocity.y > -2.5)
		if wants_air_mantle and _try_start_ledge_climb(true):
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			if _input_buf != null:
				_input_buf.consume_action(&"jump")
				_input_buf.consume_coyote()
			can_jump = false
	if can_jump and _jump_buffer_timer > 0.0:
		var blocked_overhead := crouching and not _can_stand_up()
		if not blocked_overhead:
			if crouching:
				set_crouching(false)
			velocity.y = jump_velocity
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			floor_snap_length = 0.0
			if _stair_stepper != null:
				_stair_stepper.reset(false)
			if _input_buf != null:
				_input_buf.consume_action(&"jump")
				_input_buf.consume_coyote()
			if _char_anim != null and _char_anim.has_clip(&"jump_start"):
				_char_anim.play_gesture(&"jump_start", 0.24, 1.15)

	if velocity.y > 0.05:
		floor_snap_length = 0.0

	var pre_pos := global_position
	var real_planar_v := Vector3.ZERO
	if _action_state == &"mounting_ball":
		if not is_instance_valid(riding_ball) or riding_ball.freeze:
			_clear_ball_ride_if_invalid()
		else:
			_mount_t = minf(_mount_t + delta / maxf(_mount_dur, 0.05), 1.0)
			var br := _get_ball_radius(riding_ball)
			var target_top := riding_ball.global_position + Vector3.UP * (br + RIDE_FOOT_CLEARANCE)
			var txz := smoothstep(0.0, 1.0, _mount_t)
			var arc_h := sin(_mount_t * PI) * maxf(0.32, br * 0.55)
			global_position = _mount_from.lerp(target_top, txz) + Vector3.UP * arc_h
			velocity = Vector3.ZERO
			var to_ball := Vector2(target_top.x - _mount_from.x, target_top.z - _mount_from.z)
			if to_ball.length_squared() > 0.001:
				body_yaw = _turn_toward(body_yaw, atan2(-to_ball.x, -to_ball.y), TURN_RATE * delta)
			var disp := (global_position - pre_pos) / maxf(delta, 1e-4)
			real_planar_v = Vector3(disp.x, 0.0, disp.z)
			if _mount_t >= 1.0:
				_action_state = &"riding_ball"
				global_position = target_top
				velocity = Vector3(riding_ball.linear_velocity.x, 0.0, riding_ball.linear_velocity.z)
	elif _action_state == &"riding_ball":
		if not is_instance_valid(riding_ball) or riding_ball.freeze or state != EXPLORE:
			dismount_ball(Vector3.ZERO)
		else:
			if riding_ball.has_method("apply_pedal_drive"):
				riding_ball.call("apply_pedal_drive", wish, sprinting, delta)
			var br := _get_ball_radius(riding_ball)
			var ball_v := Vector3(riding_ball.linear_velocity.x, 0.0, riding_ball.linear_velocity.z)
			var want_bal := Vector3(wish.x, 0.0, wish.z) * (0.05 * br)
			_ride_balance_offset = _ride_balance_offset.lerp(want_bal, Feel.exp_damp(10.0, delta))
			var max_bal := 0.08 * br
			if _ride_balance_offset.length() > max_bal:
				_ride_balance_offset = _ride_balance_offset.normalized() * max_bal
			var target_pos := riding_ball.global_position + Vector3.UP * (br + RIDE_FOOT_CLEARANCE) + _ride_balance_offset
			_ride_motion_params.from = global_transform
			_ride_motion_params.motion = target_pos - global_position
			_ride_motion_params.margin = 0.005
			_ride_motion_params.max_collisions = 4
			_ride_motion_params.exclude_bodies = [riding_ball.get_rid()]
			_ride_motion_params.recovery_as_collision = false
			if PhysicsServer3D.body_test_motion(get_rid(), _ride_motion_params, _ride_motion_result):
				global_position += _ride_motion_result.get_travel()
				if global_position.distance_to(target_pos) > br + 0.35:
					dismount_ball(Vector3.ZERO)
			else:
				global_position = target_pos
			if is_instance_valid(riding_ball):
				velocity = Vector3(ball_v.x, riding_ball.linear_velocity.y, ball_v.z)
				real_planar_v = ball_v
	elif _action_state == &"climbing":
		_climb_t = minf(_climb_t + delta / maxf(_climb_dur, 0.1), 1.0)
		# Two-phase mantle arc: lift vertically first, then pull forward onto the ledge
		var ty := smoothstep(0.0, 0.68, _climb_t)
		var txz := smoothstep(0.32, 1.0, _climb_t)
		global_position = Vector3(
			lerpf(_climb_from.x, _climb_to.x, txz),
			lerpf(_climb_from.y, _climb_to.y, ty),
			lerpf(_climb_from.z, _climb_to.z, txz)
		)
		velocity = Vector3.ZERO
		if _climb_t >= 1.0:
			_action_state = &""
			if _climb_end_crouch:
				crouching = true
				_crouch_desired = false
				_auto_crouch = true
				_was_under_low_ceiling = true
				_climb_end_crouch = false
			floor_snap_length = FLOOR_SNAP_DEFAULT
			apply_floor_snap()
	elif _stand_t < 1.0:
		_stand_t = minf(_stand_t + delta / STAND_IN, 1.0)
		var k := 1.0 - pow(1.0 - _stand_t, 3.0)
		global_position = _stand_from.lerp(_stand_to, k)
		body_yaw = lerp_angle(body_yaw, _stand_yaw, k)
		var disp := (global_position - pre_pos) / maxf(delta, 1e-4)
		real_planar_v = Vector3(disp.x, 0.0, disp.z)
	else:
		if not dismounted_this_frame:
			_probe_push_target(wish, speed, delta)
			_apply_coupled_push(wish, speed, delta)
		_stair_stepper.move_with_stairs(self, delta, Vector3(velocity.x, 0.0, velocity.z))
		var rv := get_real_velocity()
		real_planar_v = Vector3(rv.x, 0.0, rv.z)
		if state == EXPLORE and _action_state == &"" and not is_on_floor() and velocity.y <= 0.2:
			_try_airborne_mount_ball()

	var grounded_now := is_on_floor() or _action_state == &"riding_ball"
	if grounded_now:
		_airborne_time = 0.0
	else:
		_airborne_time += delta
	if grounded_now and velocity.y <= 0.05:
		floor_snap_length = FLOOR_SNAP_DEFAULT
	if _input_buf != null:
		_input_buf.update_grounded(grounded_now, delta)
	if grounded_now and not _was_on_floor and _pre_land_vy < -1.0:
		if _feedback != null:
			_feedback.trigger_landing(_pre_land_vy)
		if _pose_driver != null:
			_pose_driver.trigger_landing(-_pre_land_vy)
		if _char_anim != null and _pre_land_vy < -1.6 and _char_anim.has_clip(&"land"):
			_char_anim.play_gesture(&"land", 0.26, 1.3)
	_was_on_floor = grounded_now
	if grounded_now:
		_pre_land_vy = 0.0
		if global_position.y > OOB_SAFE_MIN_Y:
			_safe_pos_timer += delta
			if not _has_last_safe_pos or _safe_pos_timer >= OOB_SAFE_RECORD_INTERVAL:
				_last_safe_pos = global_position
				_has_last_safe_pos = true
				_safe_pos_timer = 0.0

	if global_position.y < OOB_KILL_Y:
		var fallback_pos := _last_safe_pos if _has_last_safe_pos else Vector3(0.0, 0.5, 0.0)
		var respawn_pos := fallback_pos + Vector3(0.0, OOB_RESPAWN_LIFT, 0.0)
		push_warning("[PLAYER_OOB_RESPAWN] Player fell below KillZ (y=%.2f < %.1f); respawning to %s" % [global_position.y, OOB_KILL_Y, str(respawn_pos)])
		global_position = respawn_pos
		velocity = Vector3.ZERO
		_last_velocity = Vector3.ZERO
		_pre_land_vy = 0.0
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		if _stair_stepper != null:
			_stair_stepper.reset(true)
		if _char_anim != null and _char_anim.rig() != null:
			_char_anim.rig().reset_springs()
		if is_inside_tree():
			reset_physics_interpolation()

	var real_moving := Vector2(real_planar_v.x, real_planar_v.z)
	var raw_planar_speed := real_moving.length()
	_real_planar_speed = lerpf(_real_planar_speed, raw_planar_speed, Feel.exp_damp(18.0, delta))
	if raw_planar_speed < 0.01 and _real_planar_speed < 0.01:
		_real_planar_speed = 0.0
	var wish_input := Vector2(wish.x, wish.z)
	var vel_planar := Vector2(velocity.x, velocity.z)
	# Turn toward desired input `wish` (not post-collision velocity), so hugging a wall never locks turning.
	if _action_state != &"climbing" and _action_state != &"mounting_ball" and state == EXPLORE:
		if wish_input.length() > 0.05:
			var want := atan2(-wish_input.x, -wish_input.y)
			body_yaw = _turn_toward(body_yaw, want, TURN_RATE * delta)
		elif vel_planar.length() > 0.15:
			var want := atan2(-vel_planar.x, -vel_planar.y)
			body_yaw = _turn_toward(body_yaw, want, TURN_RATE * delta)
		elif lantern_read > 0.5 or view == VIEW_FIRST:
			body_yaw = _turn_toward(body_yaw, yaw, TURN_RATE * delta)
	facing.rotation.y = body_yaw

	if _char_anim != null:
		var anim_speed := _real_planar_speed
		if _action_state == &"riding_ball" and is_instance_valid(riding_ball):
			var ride_prof := _get_ball_ride_profile(riding_ball)
			anim_speed = minf(_real_planar_speed * float(ride_prof.get("pedal_anim_scale", 1.0)), SPRINT_SPEED * 1.15)
		_char_anim.drive_locomotion(anim_speed, delta)
		_drive_controller_action_poses(grounded_now)
		if gaze_lowered and state == EXPLORE:
			var fwd := Vector3(-sin(body_yaw), 0.0, -cos(body_yaw))
			_char_anim.set_look_target(global_position + fwd * 2.2 + Vector3.UP * 0.15)
	if _pose_driver != null:
		_pose_driver.update_motion(real_planar_v, body_yaw, grounded_now, _crouch_t, delta)

	_update_hand(delta)
	_last_velocity = velocity
	_update_camera_physics_probes()


## Complete list of all 31 animations bound on the whitebox 3D controller rig.
const CONTROLLER_ALL_CLIPS: PackedStringArray = [
	"idle", "walk", "walk_formal", "walk_carry", "run", "sprint",
	"crouch_idle", "crouch_walk", "jump_start", "jump_loop", "land",
	"slide_start", "slide_loop", "slide_exit", "turn_left", "turn_right",
	"roll", "climb_up", "interact", "pickup", "chest_open",
	"push", "repair", "idle_lantern", "sit_enter", "sit", "sit_exit",
	"stand_up", "talk", "hit_react", "death",
]


func get_bound_controller_clips() -> PackedStringArray:
	if _char_anim == null:
		return PackedStringArray()
	var bound := PackedStringArray()
	for clip in CONTROLLER_ALL_CLIPS:
		if _char_anim.has_clip(StringName(clip)):
			bound.append(clip)
	return bound


func _handle_controller_action_key(k: int) -> bool:
	match k:
		KEY_Z:
			return trigger_controller_action(&"roll")
		KEY_G:
			return trigger_controller_action(&"climb_up")
		KEY_1:
			return trigger_controller_action(&"pickup")
		KEY_2:
			return trigger_controller_action(&"chest_open")
		KEY_3:
			return trigger_controller_action(&"push")
		KEY_4:
			return trigger_controller_action(&"repair")
		KEY_5:
			return trigger_controller_action(&"sit")
		KEY_6:
			return trigger_controller_action(&"talk")
		KEY_7:
			return trigger_controller_action(&"hit_react")
		KEY_8:
			return trigger_controller_action(&"death")
		KEY_9:
			return trigger_controller_action(&"stand_up")
	return false


## Public trigger for all 3D controller actions & multi-stage state machines
## (slide, roll, climb_up, interact, pickup, chest_open, push, repair, sit, talk, hit_react, death, stand_up).
func trigger_controller_action(action: StringName) -> bool:
	if _char_anim == null or state != EXPLORE:
		return false
	var fwd := Vector3(-sin(body_yaw), 0.0, -cos(body_yaw)).normalized()
	match action:
		&"slide":
			if not _char_anim.has_clip(&"slide_start"):
				return false
			_action_state = &"sliding"
			_action_timer = 0.65
			_slide_dir = fwd
			crouching = true
			_crouch_desired = false
			_char_anim.play_gesture(&"slide_start", 0.22, 1.15)
			return true
		&"roll":
			if not _char_anim.has_clip(&"roll"):
				return false
			_action_state = &"rolling"
			_action_timer = 0.55
			_roll_dir = fwd
			_char_anim.play_gesture(&"roll", 0.55, 1.15)
			return true
		&"climb_up":
			if _try_start_ledge_climb(not is_on_floor()):
				return true
			if not _char_anim.has_clip(&"climb_up"):
				return false
			_action_state = &""
			_char_anim.play_gesture(&"climb_up", -1.0, 1.0)
			return true
		&"interact", &"pickup", &"chest_open", &"hit_react":
			if not _char_anim.has_clip(action):
				return false
			_action_state = &""
			_char_anim.play_gesture(action, -1.0, 1.0)
			return true
		&"stand_up":
			if not _char_anim.has_clip(&"stand_up"):
				return false
			_action_state = &""
			_char_anim.pause_pose(false)
			_char_anim.play_gesture(&"stand_up", -1.0, 1.0)
			return true
		&"push":
			if not _char_anim.has_clip(&"push"):
				return false
			if _action_state == &"pushing":
				_exit_controller_action_state()
			else:
				_action_state = &"pushing"
				_char_anim.set_pose(&"push")
			return true
		&"repair":
			if not _char_anim.has_clip(&"repair"):
				return false
			if _action_state == &"repairing":
				_exit_controller_action_state()
			else:
				_action_state = &"repairing"
				_char_anim.set_pose(&"repair")
			return true
		&"talk":
			if not _char_anim.has_clip(&"talk"):
				return false
			if _action_state == &"talking":
				_exit_controller_action_state()
			else:
				_action_state = &"talking"
				_char_anim.set_pose(&"talk")
			return true
		&"sit":
			if not _char_anim.has_clip(&"sit"):
				return false
			if _action_state == &"sitting":
				_exit_controller_action_state()
			else:
				_action_state = &"sitting"
				if _char_anim.has_clip(&"sit_enter"):
					_char_anim.play_gesture(&"sit_enter", 0.38, 1.1)
				else:
					_char_anim.set_pose(&"sit")
			return true
		&"death":
			if not _char_anim.has_clip(&"death"):
				return false
			if _action_state == &"downed":
				_exit_controller_action_state()
			else:
				_action_state = &"downed"
				_char_anim.set_pose(&"death", 1.0, true)
			return true
	return false


func _exit_controller_action_state() -> void:
	var prev := _action_state
	_action_state = &""
	_action_timer = 0.0
	if _char_anim == null:
		return
	_char_anim.pause_pose(false)
	if prev == &"sitting" and _char_anim.has_clip(&"sit_exit"):
		_char_anim.play_gesture(&"sit_exit", 0.36, 1.15)
	elif prev == &"downed" and _char_anim.has_clip(&"stand_up"):
		_char_anim.play_gesture(&"stand_up", -1.0, 1.0)
	else:
		_char_anim.clear_pose()


func _tick_controller_action_state(delta: float) -> void:
	if _turn_cooldown > 0.0:
		_turn_cooldown = maxf(0.0, _turn_cooldown - delta)
	if _action_state == &"sliding":
		_action_timer -= delta
		if _action_timer <= 0.0:
			_action_state = &""
			if _can_stand_up():
				crouching = false
			if _char_anim != null and _char_anim.has_clip(&"slide_exit"):
				_char_anim.play_gesture(&"slide_exit", 0.28, 1.2)
	elif _action_state == &"rolling":
		_action_timer -= delta
		if _action_timer <= 0.0:
			_action_state = &""


func _drive_controller_action_poses(grounded_now: bool) -> void:
	if _char_anim == null or _char_anim.is_gesture_active():
		return
	var cur_pose := _char_anim.current_pose()
	# Active controller state machine loops (slide_loop, sit, push, repair, talk, death)
	if _action_state == &"sliding":
		if _char_anim.has_clip(&"slide_loop"):
			_char_anim.set_pose(&"slide_loop")
		return
	if _action_state == &"sitting":
		if _char_anim.has_clip(&"sit"):
			_char_anim.set_pose(&"sit")
		return
	if _action_state in [&"pushing", &"repairing", &"talking", &"downed"]:
		return
	# Airborne pose: avoid stiff outstretched-arm T-pose during short hops; only engage jump_loop on sustained falls
	if not grounded_now and state == EXPLORE:
		if _airborne_time > 0.38 and velocity.y < -2.4 and _char_anim.has_clip(&"jump_loop"):
			_char_anim.set_pose(&"jump_loop", 0.85)
		return
	# Crouch idle / crouch walk
	if crouching and state == EXPLORE:
		if _real_planar_speed > 0.15 and _char_anim.has_clip(&"crouch_walk"):
			_char_anim.set_pose(&"crouch_walk", clampf(_real_planar_speed / 1.1, 0.7, 1.35))
		elif _char_anim.has_clip(&"crouch_idle"):
			_char_anim.set_pose(&"crouch_idle")
		return
	# Lantern / carry locomotion overrides (allow sprint to use BlendSpace1D)
	if state == EXPLORE and (_lantern_is_carried() or is_instance_valid(held_two_handed)) and not sprinting:
		if _real_planar_speed > 0.15 and _char_anim.has_clip(&"walk_carry"):
			var walk_ref := two_speed_slow_walk if two_speed_mode else WALK_SPEED
			_char_anim.set_pose(&"walk_carry", clampf(_real_planar_speed / maxf(walk_ref, 0.2), 0.75, 1.35))
			return
		elif _real_planar_speed <= 0.15 and _char_anim.has_clip(&"idle_lantern"):
			_char_anim.set_pose(&"idle_lantern")
			return
	# Formal slow walk (Alt + WASD)
	if _formal_walk and state == EXPLORE and _real_planar_speed > 0.12 and _char_anim.has_clip(&"walk_formal"):
		_char_anim.set_pose(&"walk_formal", clampf(_real_planar_speed / (WALK_SPEED * 0.65), 0.7, 1.25))
		return
	# Turn-in-place when rotating camera sharply while idle
	if allow_controller_actions and state == EXPLORE and _real_planar_speed < 0.08:
		var dyaw := angle_difference(_prev_idle_yaw, yaw)
		_prev_idle_yaw = yaw
		_turn_accum += dyaw
		if _turn_cooldown <= 0.0 and absf(_turn_accum) > deg_to_rad(55.0):
			var turn_clip: StringName = &"turn_left" if _turn_accum > 0.0 else &"turn_right"
			_turn_accum = 0.0
			_turn_cooldown = 0.45
			if _char_anim.has_clip(turn_clip):
				_char_anim.play_gesture(turn_clip, 0.32, 1.25)
				return
	else:
		_prev_idle_yaw = yaw
		_turn_accum = 0.0
	if cur_pose in [&"jump_loop", &"crouch_idle", &"crouch_walk", &"slide_loop", &"walk_carry", &"idle_lantern", &"walk_formal"]:
		_char_anim.clear_pose()


func _process(delta: float) -> void:
	_drain_look_smoothing(delta)
	var read_target := 1.0 if (state == EXPLORE and view == VIEW_SHOULDER and _lantern_is_carried()
		and controls and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) else 0.0
	lantern_read = move_toward(lantern_read, read_target, delta / 0.25)
	_crouch_t = move_toward(_crouch_t, 1.0 if (crouching and state == EXPLORE) else 0.0, delta / 0.22)
	var ride_h_target := 0.0
	var ride_arm_target := 0.0
	if state == EXPLORE and is_instance_valid(riding_ball) and (_action_state == &"riding_ball" or _action_state == &"mounting_ball"):
		var rprof := _get_ball_ride_profile(riding_ball)
		ride_h_target = float(rprof.get("cam_height_bonus", 0.0))
		ride_arm_target = float(rprof.get("cam_arm_bonus", 0.0))
	var ride_k := Feel.exp_damp(8.0, delta)
	_ride_cam_height_bonus = lerpf(_ride_cam_height_bonus, ride_h_target, ride_k)
	_ride_cam_arm_bonus = lerpf(_ride_cam_arm_bonus, ride_arm_target, ride_k)
	var sprint_fov_target := 1.0 if (sprinting and state == EXPLORE) else 0.0
	_sprint_fov_t = lerpf(_sprint_fov_t, sprint_fov_target, Feel.exp_damp(9.0, delta))
	if sprint_fov_target <= 0.0 and _sprint_fov_t < 0.001:
		_sprint_fov_t = 0.0

	if _stair_stepper != null:
		facing.position.y = _stair_stepper.decay_visual_offset(delta, 18.0)

	_mouse_look_idle_time += delta
	if _feedback != null:
		_feedback.step(delta)
	if state == EXPLORE and is_on_floor():
		if _real_planar_speed > 0.15:
			var base_walk := two_speed_slow_walk if two_speed_mode else WALK_SPEED
			var base_run := two_speed_run if two_speed_mode else SPRINT_SPEED
			var stride_freq := lerpf(
				1.45 if two_speed_mode else 1.75,
				2.55,
				clampf((_real_planar_speed - base_walk) / maxf(0.01, base_run - base_walk), 0.0, 1.0)
			)
			_breath_phase = fposmod(_breath_phase + delta * stride_freq * TAU, TAU)
		else:
			_breath_phase = fposmod(_breath_phase + delta * 0.25 * TAU, TAU)
	else:
		_breath_phase = 0.0

	if _watch_peek_left > 0.0:
		_watch_peek_left = maxf(0.0, _watch_peek_left - delta)
		right_hand.position = right_hand.position.lerp(Vector3(0.24, 1.24, -0.26), minf(1.0, delta * 12.0))
	else:
		right_hand.position = right_hand.position.lerp(RIGHT_HAND, minf(1.0, delta * 10.0))
	if _carry_hands != null:
		_carry_hands.read_amount = lantern_read
	_shoulder = move_toward(_shoulder, shoulder_sign, delta * 2.0 / SHOULDER_SWAP_TIME)
	var target := _state_target(delta)
	var target_fov := _state_fov()
	if _blend_t < 1.0:
		_blend_t = minf(_blend_t + delta / _blend_dur, 1.0)
		var k := 1.0 - pow(1.0 - _blend_t, 3.0)
		camera.global_transform = _blend_from.interpolate_with(target, k)
		camera.fov = lerpf(_blend_from_fov, target_fov, k)
	else:
		camera.global_transform = target
		camera.fov = target_fov
	camera.near = NEAR_EXPLORE if state == EXPLORE else NEAR_FOCUS
	_update_fade()


func _state_target(delta: float) -> Transform3D:
	match state:
		TABLE_FOCUS:
			return _focus_with_parallax()
		EXAMINE:
			return _examine_xform if _has_examine_xform and not _read_from_explore else _focus_xform
	var t := _explore_target(delta)
	if lantern_read > 0.001 and _lantern_is_carried():
		t = t.interpolate_with(_lantern_read_target(t), _ease(lantern_read))
	return t


func _state_fov() -> float:
	match state:
		TABLE_FOCUS:
			return TABLE_FOV
		EXAMINE:
			return EXAMINE_FOV
	var sprint_kick := SPRINT_FOV_BOOST * _sprint_fov_t
	var vent_fov_boost := 8.0 * _crouch_t * tight
	var fb_fov := _feedback.fov_offset if _feedback != null else 0.0
	if view == VIEW_FIRST:
		return FP_FOV + sprint_kick + vent_fov_boost + fb_fov
	var base_ots := ots_fov_override if ots_fov_override > 0.0 else OTS_FOV
	return lerpf(base_ots + sprint_kick + vent_fov_boost + fb_fov, LANTERN_READ_FOV, _ease(lantern_read))


func _focus_with_parallax() -> Transform3D:
	var b := _focus_xform.basis
	b = Basis(Vector3.UP, _parallax.x) * b
	b = b * Basis(Vector3.RIGHT, _parallax.y)
	return Transform3D(b.orthonormalized(), _focus_xform.origin)


## Run shoulder-camera physics ray/sphere probes safely inside _physics_process() and cache
## normalized clearance fractions for _explore_target() during _process().
func _update_camera_physics_probes() -> void:
	if not is_inside_tree() or state != EXPLORE or view == VIEW_FIRST:
		return
	var anchor := global_position
	var stair_y := _stair_stepper.visual_y_offset if _stair_stepper != null else 0.0
	var land_dip := -_feedback.landing_dip if _feedback != null else 0.0
	var shake_rot := _feedback.shake_rotation_rad if _feedback != null else Vector3.ZERO
	var shake_off := _feedback.shake_offset if _feedback != null else Vector3.ZERO
	var stride_bob := _get_stride_camera_breath()
	var look_basis := Basis.from_euler(Vector3(pitch + shake_rot.x, yaw + shake_rot.y, shake_rot.z))
	var ph := (pivot_height_override if pivot_height_override > 0.0 else PIVOT_HEIGHT) - 0.50 * _crouch_t + _ride_cam_height_bonus
	var pivot := anchor + Vector3.UP * (ph + stair_y + land_dip + stride_bob)
	_cached_tight_target = _tight_target(pivot)
	var sx := shoulder_x_override if shoulder_x_override >= 0.0 else SHOULDER_X
	var side := lerpf(sx, TIGHT_SHOULDER_X, tight) * _shoulder * lerpf(1.0, 0.55, _crouch_t)
	var al := (arm_length_override if arm_length_override > 0.0 else ARM_LENGTH) + _ride_cam_arm_bonus
	var want_arm := lerpf(al, TIGHT_ARM, tight)
	if _crouch_t > 0.15:
		want_arm = lerpf(want_arm, minf(want_arm, 0.76), _crouch_t)
	var right := look_basis.x
	var back := look_basis.z
	var raw_shoulder := pivot + right * side
	var side_free_target := _sweep(pivot, raw_shoulder)
	if side_free_target < 0.99:
		side_free_target = maxf(0.0, side_free_target - 0.18)
	var probe_shoulder := pivot + (raw_shoulder - pivot) * side_free_target
	var offset_free := _sweep(probe_shoulder, probe_shoulder + back * want_arm) * want_arm
	if offset_free < ARM_MIN_SAFE and side_free_target > 0.15:
		var center_free := _sweep(pivot, pivot + back * want_arm) * want_arm
		if center_free > offset_free + 0.12:
			var tuck_ratio := clampf((center_free - offset_free) / 0.35, 0.0, 1.0)
			side_free_target *= (1.0 - 0.85 * tuck_ratio)
	_cached_side_free_target = side_free_target
	var shoulder := pivot + (raw_shoulder - pivot) * minf(_side_free_smooth, side_free_target)
	_cached_arm_free_frac = _sweep(shoulder, shoulder + back * want_arm)
	var free := _cached_arm_free_frac * want_arm
	var tight_margin := lerpf(0.02, ARM_MARGIN, clampf((free - 0.35) / 0.50, 0.0, 1.0))
	var safe := maxf(free - tight_margin, minf(free, 0.14))
	var probe_arm := minf(arm, safe) if safe < arm else arm
	var cam_pos := shoulder + back * probe_arm + look_basis * shake_off
	_cached_direct_free = _sweep(pivot, cam_pos)


## Shoulder (or first-person) camera for this frame, with spring-arm collision.
func _explore_target(delta := 0.0) -> Transform3D:
	var anchor := get_global_transform_interpolated().origin if is_inside_tree() else global_position
	var stair_y := _stair_stepper.visual_y_offset if _stair_stepper != null else 0.0
	var land_dip := -_feedback.landing_dip if _feedback != null else 0.0
	var shake_rot := _feedback.shake_rotation_rad if _feedback != null else Vector3.ZERO
	var shake_off := _feedback.shake_offset if _feedback != null else Vector3.ZERO
	var stride_bob := _get_stride_camera_breath()
	var look_basis := Basis.from_euler(Vector3(pitch + shake_rot.x, yaw + shake_rot.y, shake_rot.z))
	if view == VIEW_FIRST:
		return Transform3D(
			look_basis,
			anchor + Vector3.UP * (EYE_HEIGHT - 0.42 * _crouch_t + stair_y + land_dip + stride_bob) + look_basis * shake_off
		)
	var ph := (pivot_height_override if pivot_height_override > 0.0 else PIVOT_HEIGHT) - 0.50 * _crouch_t + _ride_cam_height_bonus
	var pivot := anchor + Vector3.UP * (ph + stair_y + land_dip + stride_bob)
	var in_physics := Engine.is_in_physics_frame()
	var tight_want := _tight_target(pivot) if in_physics else _cached_tight_target
	tight = lerpf(tight, tight_want, Feel.exp_damp(6.0, delta)) if delta > 0.0 else tight_want
	var sx := shoulder_x_override if shoulder_x_override >= 0.0 else SHOULDER_X
	var side := lerpf(sx, TIGHT_SHOULDER_X, tight) * _shoulder * lerpf(1.0, 0.55, _crouch_t)
	var al := (arm_length_override if arm_length_override > 0.0 else ARM_LENGTH) + _ride_cam_arm_bonus
	var want_arm := lerpf(al, TIGHT_ARM, tight)
	if _crouch_t > 0.15:
		want_arm = lerpf(want_arm, minf(want_arm, 0.76), _crouch_t)
	var right := look_basis.x
	var back := look_basis.z
	# The shoulder offset itself is swept first so it never pushes the eye into a pillar.
	var raw_shoulder := pivot + right * side
	var side_free_target := _cached_side_free_target
	if in_physics:
		side_free_target = _sweep(pivot, raw_shoulder)
		if side_free_target < 0.99:
			side_free_target = maxf(0.0, side_free_target - 0.18)
		# If the offset shoulder is pinned close to a doorway/corner while center-back has clearance,
		# pull the lateral offset inward so the arm doesn't get crushed below 0.35m unnecessarily.
		var probe_shoulder := pivot + (raw_shoulder - pivot) * side_free_target
		var offset_free := _sweep(probe_shoulder, probe_shoulder + back * want_arm) * want_arm
		if offset_free < ARM_MIN_SAFE and side_free_target > 0.15:
			var center_free := _sweep(pivot, pivot + back * want_arm) * want_arm
			if center_free > offset_free + 0.12:
				var tuck_ratio := clampf((center_free - offset_free) / 0.35, 0.0, 1.0)
				side_free_target *= (1.0 - 0.85 * tuck_ratio)
	if delta <= 0.0:
		_side_free_smooth = side_free_target
	elif side_free_target < _side_free_smooth:
		_side_free_smooth = minf(lerpf(_side_free_smooth, side_free_target, Feel.exp_damp(LAMBDA_IN, delta)), side_free_target)
	else:
		var side_exp := lerpf(_side_free_smooth, side_free_target, Feel.exp_damp(LAMBDA_OUT, delta))
		_side_free_smooth = move_toward(_side_free_smooth, side_exp, SIDE_RECOVER_SPEED * delta)
	var shoulder := pivot + (raw_shoulder - pivot) * _side_free_smooth
	# In tight corridors when moving, gently assist camera yaw toward travel heading only after 0.8s of no mouse input.
	if state == EXPLORE and view == VIEW_SHOULDER and arm < 0.92 and _real_planar_speed > 0.55 and delta > 0.0 and _mouse_look_idle_time >= 0.8:
		var mv := Vector2(_last_velocity.x, _last_velocity.z)
		if mv.length() > 0.5:
			var move_yaw := atan2(-mv.x, -mv.y)
			yaw = lerp_angle(yaw, move_yaw, clampf(delta * 1.2, 0.0, 1.0))
			look_basis = Basis.from_euler(Vector3(pitch + shake_rot.x, yaw + shake_rot.y, shake_rot.z))
			right = look_basis.x
			back = look_basis.z
			raw_shoulder = pivot + right * side
			if in_physics:
				var yaw_side_free := _sweep(pivot, raw_shoulder)
				if yaw_side_free < 0.99:
					yaw_side_free = maxf(0.0, yaw_side_free - 0.18)
				_side_free_smooth = minf(_side_free_smooth, yaw_side_free)
			shoulder = pivot + (raw_shoulder - pivot) * _side_free_smooth
	var free := (_sweep(shoulder, shoulder + back * want_arm) if in_physics else _cached_arm_free_frac) * want_arm
	# Keep full ARM_MARGIN in open/medium spaces and taper smoothly in tight spaces while strictly <= free
	# so 1-2/1-3 anti-yellow-wall clipping is never compromised.
	var tight_margin := lerpf(0.02, ARM_MARGIN, clampf((free - 0.35) / 0.50, 0.0, 1.0))
	var safe := maxf(free - tight_margin, minf(free, 0.14))
	if delta <= 0.0:
		arm = safe
	elif safe < arm:
		# Fast in, strictly clamped <= safe: zero wall/ceiling clipping during rapid turns.
		arm = minf(lerpf(arm, safe, Feel.exp_damp(LAMBDA_IN, delta)), safe)
	else:
		# Smooth ease-out + linear speed cap when exiting tight spaces to eliminate snap/hard-cut feel.
		var exp_next := lerpf(arm, safe, Feel.exp_damp(LAMBDA_OUT, delta))
		arm = move_toward(arm, exp_next, ARM_RECOVER_MAX_SPEED * delta)
	var cam_pos := shoulder + back * arm + look_basis * shake_off
	# Final direct-line sphere sweep from pivot -> cam_pos: instant compression on obstruction,
	# smooth interpolated recovery when clearing corners/doorframes.
	var direct_free := _sweep(pivot, cam_pos) if in_physics else _cached_direct_free
	var direct_target := maxf(direct_free - 0.04, 0.06) if direct_free < 0.995 else 1.0
	if delta <= 0.0:
		_direct_free_smooth = direct_target
	elif direct_target < _direct_free_smooth:
		_direct_free_smooth = direct_target
	else:
		var direct_exp := lerpf(_direct_free_smooth, direct_target, Feel.exp_damp(LAMBDA_OUT, delta))
		_direct_free_smooth = move_toward(_direct_free_smooth, direct_exp, DIRECT_RECOVER_SPEED * delta)
	if _direct_free_smooth < 0.999:
		cam_pos = pivot.lerp(cam_pos, _direct_free_smooth)
	return Transform3D(look_basis, cam_pos)


func _lantern_read_target(from: Transform3D) -> Transform3D:
	var flame: Vector3 = held_lantern.focus_point() if held_lantern.has_method("focus_point") else held_lantern.global_position
	var dir := (flame - from.origin)
	var dist := dir.length()
	var eye := from.origin + dir.normalized() * minf(LANTERN_READ_PUSH, maxf(dist - 0.35, 0.0))
	var b := Basis.looking_at(flame - eye, Vector3.UP)
	return Transform3D(b, eye)


## Fraction (0–1) of the segment a→b the camera probe can travel (zero per-frame allocation).
func _sweep(a: Vector3, b: Vector3) -> float:
	if not is_inside_tree() or a.is_equal_approx(b):
		return 1.0
	_sweep_query.transform = Transform3D(Basis.IDENTITY, a)
	_sweep_query.motion = b - a
	_sweep_query.collision_mask = camera_collision_mask
	var excl: Array[RID] = [get_rid()]
	if is_instance_valid(riding_ball):
		excl.append(riding_ball.get_rid())
	_sweep_query.exclude = excl
	var hit := get_world_3d().direct_space_state.cast_motion(_sweep_query)
	return hit[0] if not hit.is_empty() else 1.0


## 1 when the hall is narrower than 1.8 m beside the pivot, 0 in rooms.
func _tight_target(pivot: Vector3) -> float:
	if not is_inside_tree():
		return 0.0
	var space := get_world_3d().direct_space_state
	var right := Basis(Vector3.UP, yaw).x
	var total := 0.0
	_ray_query.collision_mask = camera_collision_mask
	var excl: Array[RID] = [get_rid()]
	if is_instance_valid(riding_ball):
		excl.append(riding_ball.get_rid())
	_ray_query.exclude = excl
	for s in [1.0, -1.0]:
		_ray_query.from = pivot
		_ray_query.to = pivot + right * s * TIGHT_CLEARANCE
		total += pivot.distance_to(_ray_result.position) if space.intersect_ray_into(_ray_query, _ray_result) else TIGHT_CLEARANCE
	return 1.0 if total < TIGHT_CLEARANCE else 0.0


func _update_crouch_capsule(delta: float) -> void:
	if _capsule_shape == null or _collision_shape == null:
		return
	var target_h := CROUCH_CAPSULE_HEIGHT if (crouching and state == EXPLORE) else CAPSULE_HEIGHT
	var next_h := move_toward(_capsule_shape.height, target_h, delta * 3.2)
	if not is_equal_approx(next_h, _capsule_shape.height):
		_capsule_shape.height = next_h
		_collision_shape.position.y = next_h * 0.5


func _try_start_ledge_climb(airborne: bool = false) -> bool:
	if not is_inside_tree() or _char_anim == null or not _char_anim.has_clip(&"climb_up"):
		return false
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var space := world.direct_space_state
	# Build prioritized forward search directions (movement input -> camera -> body)
	# with a moderate ±50° fan so oblique approaches work without ever grabbing walls behind you.
	var cam_fwd := Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
	var body_fwd := Vector3(-sin(body_yaw), 0.0, -cos(body_yaw)).normalized()
	var has_move_input := false
	var move_dir := Vector3.ZERO
	var primary := body_fwd
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec.length_squared() > 0.04:
		move_dir = Vector3(input_vec.x, 0.0, input_vec.y).rotated(Vector3.UP, yaw).normalized()
		if move_dir.length_squared() > 0.01:
			has_move_input = true
			primary = move_dir
	elif view == VIEW_FIRST or absf(angle_difference(body_yaw, yaw)) < deg_to_rad(65.0):
		primary = cam_fwd
	var dirs: Array[Vector3] = [primary]
	if not has_move_input:
		dirs.append(cam_fwd)
		dirs.append(body_fwd)
	for deg in [25.0, -25.0, 50.0, -50.0]:
		dirs.append(primary.rotated(Vector3.UP, deg_to_rad(deg)).normalized())

	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = [get_rid()]
	var best_dist := INF
	var best_target := Vector3.ZERO
	var best_into := Vector3.ZERO
	var best_needs_crouch := false

	for dir in dirs:
		if dir.length_squared() < 0.01:
			continue
		var found_wall := false
		var ray_heights := [1.05, 0.65, 0.30] if airborne else [0.85, 0.48, 0.28]
		for h in ray_heights:
			_ray_query.from = global_position + Vector3.UP * h
			_ray_query.to = _ray_query.from + dir * 1.05
			if space.intersect_ray_into(_ray_query, _ray_result):
				var wall_col := _ray_result.collider
				if wall_col is RigidBody3D or (wall_col is Node and (wall_col as Node).is_in_group(&"rideable_ball")):
					continue
				found_wall = true
				break
		if not found_wall:
			continue
		var wall_pos: Vector3 = _ray_result.position
		var wall_n: Vector3 = _ray_result.normal
		if absf(wall_n.y) > 0.45:
			continue
		# Probe perpendicular INTO the wall face (never skimming parallel at oblique angles)
		var into_wall := Vector3(-wall_n.x, 0.0, -wall_n.z)
		if into_wall.length_squared() < 0.01:
			continue
		into_wall = into_wall.normalized()
		# Must actually face / move toward the wall (prevents climbing back onto a platform you walked off)
		if into_wall.dot(primary) < 0.35:
			continue
		if has_move_input and into_wall.dot(move_dir) < 0.25:
			continue
		var dist := Vector2(wall_pos.x - global_position.x, wall_pos.z - global_position.z).length()
		if dist >= best_dist:
			continue
		# Max climbable height = shoulder height (~1.54m above current feet); min_h allows 0.38m crate->vent lips.
		var probe_top := 1.66 if airborne else 1.62
		var probe_bot := 0.20 if airborne else 0.24
		var min_h := 0.25 if airborne else 0.34
		var max_h := 1.54
		var probe_xz := Vector3(wall_pos.x, global_position.y, wall_pos.z) + into_wall * (CAPSULE_RADIUS + 0.14)
		var probe_tops: Array[float] = [probe_top]
		var low_vent_top := maxf(wall_pos.y - global_position.y + 0.65, 1.05)
		if low_vent_top < probe_top - 0.15:
			probe_tops.append(low_vent_top)
		var matched_target := Vector3.ZERO
		var matched_clearance := 0
		for pt in probe_tops:
			_ray_query.from = probe_xz + Vector3.UP * pt
			_ray_query.to = probe_xz + Vector3.UP * probe_bot
			if not space.intersect_ray_into(_ray_query, _ray_result):
				continue
			var top_pos: Vector3 = _ray_result.position
			var top_n: Vector3 = _ray_result.normal
			var ledge_h := top_pos.y - global_position.y
			if top_n.y < 0.7 or ledge_h < min_h or ledge_h > max_h:
				continue
			var target_pos := Vector3(top_pos.x, top_pos.y + 0.02, top_pos.z)
			var clearance := _check_climb_clearance(global_position, target_pos)
			if clearance > 0:
				matched_target = target_pos
				matched_clearance = clearance
				break
		if matched_clearance == 0:
			continue
		best_dist = dist
		best_target = matched_target
		best_into = into_wall
		best_needs_crouch = (matched_clearance == 2)

	if best_dist == INF:
		return false

	# Smoothly align body toward the ledge face and start 2-phase physical mantle
	body_yaw = atan2(-best_into.x, -best_into.z)
	_climb_end_crouch = best_needs_crouch
	crouching = best_needs_crouch
	_crouch_desired = false
	_auto_crouch = best_needs_crouch
	_was_under_low_ceiling = best_needs_crouch
	_action_state = &"climbing"
	_climb_from = global_position
	_climb_to = best_target
	_climb_t = 0.0
	_climb_dur = 0.62
	velocity = Vector3.ZERO
	floor_snap_length = 0.0
	_char_anim.play_gesture(&"climb_up", _climb_dur, 1.05)
	ledge_climb_started.emit()
	return true


func _has_headroom_at(feet_pos: Vector3) -> bool:
	if not is_inside_tree() or _stand_query == null:
		return true
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	var space := world.direct_space_state
	var headroom_center_y := CROUCH_CAPSULE_HEIGHT + (CAPSULE_HEIGHT - CROUCH_CAPSULE_HEIGHT) * 0.5 + 0.02
	_stand_query.transform = Transform3D(Basis.IDENTITY, feet_pos + Vector3.UP * headroom_center_y)
	_stand_query.collision_mask = collision_mask
	_stand_query.exclude = [get_rid()]
	if not space.intersect_shape(_stand_query, 1).is_empty():
		return false
	# Secondary upward raycast so thin overhead duct ceilings never get missed
	_ray_query.from = feet_pos + Vector3.UP * 0.90
	_ray_query.to = feet_pos + Vector3.UP * (CAPSULE_HEIGHT + 0.06)
	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = [get_rid()]
	return not space.intersect_ray_into(_ray_query, _ray_result)


## Returns 0 if blocked, 1 if full standing clearance fits, 2 if crouch clearance (>= 1.15m) fits.
func _check_climb_clearance(from_pos: Vector3, target_pos: Vector3) -> int:
	if not is_inside_tree():
		return 1
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return 1
	var space := world.direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var full_cap := CapsuleShape3D.new()
	full_cap.radius = CAPSULE_RADIUS - 0.03
	full_cap.height = CAPSULE_HEIGHT - 0.08
	q.shape = full_cap
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	# 1. Check standing body first; if blocked by a low ceiling (e.g. 1.32m vent), fall back to crouch clearance (>= 1.15m).
	var clearance_mode := 1
	q.transform = Transform3D(Basis.IDENTITY, target_pos + Vector3.UP * (CAPSULE_HEIGHT * 0.5 + 0.04))
	if not space.intersect_shape(q, 1).is_empty():
		var crouch_cap := CapsuleShape3D.new()
		crouch_cap.radius = CAPSULE_RADIUS - 0.03
		crouch_cap.height = 1.07
		q.shape = crouch_cap
		q.transform = Transform3D(Basis.IDENTITY, target_pos + Vector3.UP * (1.15 * 0.5 + 0.01))
		if not space.intersect_shape(q, 1).is_empty():
			return 0
		clearance_mode = 2
	# 2. Verify vertical headroom above current position so an overhang doesn't block lifting up
	var lift_cap := CapsuleShape3D.new()
	lift_cap.radius = CAPSULE_RADIUS - 0.04
	lift_cap.height = maxf(target_pos.y - from_pos.y, 0.5)
	q.shape = lift_cap
	var body_h := 1.15 if clearance_mode == 2 else CAPSULE_HEIGHT
	var lift_center_y := from_pos.y + body_h * 0.5 + (target_pos.y - from_pos.y) * 0.5
	q.transform = Transform3D(Basis.IDENTITY, Vector3(from_pos.x, lift_center_y, from_pos.z))
	if not space.intersect_shape(q, 1).is_empty():
		return 0
	return clearance_mode


func _has_climb_clearance(from_pos: Vector3, target_pos: Vector3) -> bool:
	return _check_climb_clearance(from_pos, target_pos) > 0


func _can_stand_up() -> bool:
	return _has_headroom_at(global_position)


func _consume_buffered_actions() -> void:
	if allow_lamp_toggle and _lantern_is_carried() and _input_buf.consume_action(&"toggle_lantern"):
		toggle_lantern()
	if allow_watch_peek and is_instance_valid(held_watch) and _input_buf.consume_action(&"peek_watch"):
		peek_watch()
	if allow_crouch and _input_buf.consume_action(&"toggle_crouch"):
		set_crouching(not _crouch_desired)


func _get_stride_camera_breath() -> float:
	if state != EXPLORE or not is_on_floor():
		return 0.0
	if _real_planar_speed <= 0.15:
		return sin(_breath_phase) * 0.004 * _breath_intensity
	var amp := 0.011 if sprinting else 0.006
	var base_walk := two_speed_slow_walk if two_speed_mode else WALK_SPEED
	return sin(_breath_phase) * amp * clampf(_real_planar_speed / maxf(base_walk, 0.2), 0.0, 1.0) * _breath_intensity


func _lantern_is_carried() -> bool:
	return is_instance_valid(held_lantern) and (held_lantern.get_parent() == hand or (_left_hand_attach != null and held_lantern.get_parent() == _left_hand_attach))


## The lantern hand draws 0.18 m in toward the chest when a wall is within 0.35 m of the hand
## (the flame never enters a wall, its light never leaks through).
func _update_hand(delta: float) -> void:
	if not _lantern_is_carried():
		return
	var tuck := 0.0
	if is_inside_tree():
		var b := Basis(Vector3.UP, body_yaw)
		var from := global_position + b * Vector3(HAND_REST.x * 0.5, CHEST.y, 0.0)
		var fwd := -b.z
		var side := -b.x
		var space := get_world_3d().direct_space_state
		_ray_query.collision_mask = camera_collision_mask
		_ray_query.exclude = [get_rid()]
		for dir in [fwd, (fwd + side).normalized(), side]:
			var reach := HAND_PROBE + absf(HAND_REST.x) * 0.5
			_ray_query.from = from
			_ray_query.to = from + dir * reach
			var hit := space.intersect_ray(_ray_query)
			if not hit.is_empty():
				var gap := from.distance_to(hit["position"] as Vector3) - absf(HAND_REST.x) * 0.5
				tuck = maxf(tuck, 1.0 - smoothstep(HAND_PROBE - 0.12, HAND_PROBE, gap))
	_hand_tuck = lerpf(_hand_tuck, tuck, Feel.exp_damp(14.0, delta))
	hand.position = HAND_REST + (CHEST - HAND_REST).normalized() * HAND_RETRACT * _hand_tuck
	# A short pendulum sway from acceleration (body-local), damped.
	var acc := (velocity - _last_velocity) / maxf(delta, 1e-4)
	var local_acc := Basis(Vector3.UP, body_yaw).inverse() * acc
	_sway = _sway.lerp(Vector2(local_acc.z, -local_acc.x) * 0.012, Feel.exp_damp(5.0, delta))
	hand.rotation = Vector3(clampf(_sway.x, -0.25, 0.25), 0.0, clampf(_sway.y, -0.25, 0.25))


## Below 0.65 m of arm the body dithers out (15 % at 0.35 m); 1P states keep only its shadow.
var _near_hidden := false

func _update_fade() -> void:
	var a := 1.0
	var hide_near := false
	if state == EXPLORE and view == VIEW_SHOULDER:
		var eff_arm := arm * _direct_free_smooth
		a = lerpf(DITHER_MIN_ALPHA, 1.0, clampf((eff_arm - DITHER_END) / (DITHER_START - DITHER_END), 0.0, 1.0))
		hide_near = (eff_arm < NEAR_HIDE_ENTER) or (_near_hidden and eff_arm < NEAR_HIDE_EXIT)
	if hide_near != _near_hidden:
		_near_hidden = hide_near
		var should_hide := is_first_person() or hide_near
		var cs := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if should_hide else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for g in _geoms:
			if is_instance_valid(g):
				g.cast_shadow = cs
	if absf(a - _fade) < 0.002:
		return
	_fade = a
	for g in _geoms:
		if is_instance_valid(g):
			g.transparency = 1.0 - a


func _apply_body_visibility() -> void:
	var shadow_only := is_first_person()
	for g in _geoms:
		if is_instance_valid(g):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _set_state(s: int) -> void:
	state = s
	if s != EXPLORE and _char_anim != null and gaze_lowered:
		_char_anim.clear_look_target()
	_apply_body_visibility()
	state_changed.emit(s)


func _begin_blend(duration: float) -> void:
	_blend_from = camera.global_transform
	_blend_from_fov = camera.fov
	_blend_dur = duration
	_blend_t = 0.0


static func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0


static func _turn_toward(from: float, to: float, max_step: float) -> float:
	var d := wrapf(to - from, -PI, PI)
	return from + clampf(d, -max_step, max_step)


# ── predictive push-coupling (Task A) ────────────────────────────────────────

func _get_push_profile(rb: RigidBody3D) -> Dictionary:
	if rb != null and rb.has_method("get_push_profile"):
		return rb.call("get_push_profile") as Dictionary
	var m := maxf(rb.mass if rb != null else 10.0, 1.0)
	return {
		"max_push_speed": clampf(2.6 - 0.03 * m, 0.9, 2.5),
		"sprint_speed_mult": 1.10,
		"push_accel": clampf(16.0 - 0.2 * m, 4.5, 16.0),
		"push_mass": m,
		"rollable": false,
	}


func _probe_push_target(wish_dir: Vector3, desired_speed: float, delta: float) -> void:
	if not is_inside_tree() or state != EXPLORE or wish_dir.length_squared() < 0.0001 or desired_speed <= 0.05:
		_push_grace_timer = maxf(0.0, _push_grace_timer - delta)
		if _push_grace_timer <= 0.0:
			_push_target = null
		return
	var w := wish_dir.normalized()
	var probe_dist := maxf(desired_speed * delta + 0.08, 0.14)
	_push_motion_params.from = global_transform
	_push_motion_params.motion = w * probe_dist
	_push_motion_params.margin = 0.008
	_push_motion_params.max_collisions = 4
	_push_motion_params.recovery_as_collision = true
	if PhysicsServer3D.body_test_motion(get_rid(), _push_motion_params, _push_motion_result):
		for i in _push_motion_result.get_collision_count():
			var col_obj := _push_motion_result.get_collider(i)
			if not (col_obj is RigidBody3D):
				continue
			var rb := col_obj as RigidBody3D
			if rb == held_two_handed or rb == riding_ball or rb.freeze or not rb.is_in_group(&"pushable"):
				continue
			var n := _push_motion_result.get_collision_normal(i)
			if n.y > 0.5:
				continue
			var push_dir := Vector3(-n.x, 0.0, -n.z)
			if push_dir.length_squared() < 0.001:
				continue
			push_dir = push_dir.normalized()
			if w.dot(push_dir) <= 0.20:
				continue
			if _push_target != rb:
				_push_speed = maxf(rb.linear_velocity.dot(push_dir), 0.0)
			_push_target = rb
			_push_normal = n
			_push_grace_timer = PUSH_GRACE_TIME
			return
	_push_grace_timer = maxf(0.0, _push_grace_timer - delta)
	if _push_grace_timer <= 0.0 or not is_instance_valid(_push_target) or _push_target == held_two_handed or _push_target == riding_ball or _push_target.freeze:
		_push_target = null
		_push_grace_timer = 0.0
		_push_speed = 0.0
	else:
		var pd := Vector3(-_push_normal.x, 0.0, -_push_normal.z)
		if pd.length_squared() < 0.001 or w.dot(pd.normalized()) <= 0.20:
			_push_target = null
			_push_grace_timer = 0.0
			_push_speed = 0.0


func _apply_coupled_push(wish_dir: Vector3, desired_speed: float, delta: float) -> void:
	if not is_instance_valid(_push_target) or _push_grace_timer <= 0.0 or wish_dir.length_squared() < 0.0001:
		return
	var rb := _push_target
	if rb == held_two_handed or rb == riding_ball or rb.freeze:
		_push_target = null
		_push_grace_timer = 0.0
		_push_speed = 0.0
		return
	var push_dir := Vector3(-_push_normal.x, 0.0, -_push_normal.z)
	if push_dir.length_squared() < 0.001:
		return
	push_dir = push_dir.normalized()
	var w := wish_dir.normalized()
	var intent := w.dot(push_dir)
	if intent <= 0.20:
		return
	var prof := _get_push_profile(rb)
	var max_push_speed := float(prof.get("max_push_speed", 1.8))
	var sprint_mult := float(prof.get("sprint_speed_mult", 1.1))
	var push_accel := float(prof.get("push_accel", 10.0))
	var rollable := bool(prof.get("rollable", false))
	var cap_speed := max_push_speed * (sprint_mult if sprinting else 1.0)
	var target_speed := minf(desired_speed * intent, cap_speed)

	# Short wall-pin pre-check on the rigid body (lifted 1cm to avoid floor micro-contact)
	var pinned := false
	_push_rb_params.from = rb.global_transform.translated(Vector3.UP * 0.01)
	_push_rb_params.motion = push_dir * 0.06
	_push_rb_params.margin = 0.005
	_push_rb_params.max_collisions = 4
	_push_rb_params.exclude_bodies = [get_rid()]
	_push_rb_params.recovery_as_collision = false
	if PhysicsServer3D.body_test_motion(rb.get_rid(), _push_rb_params, _push_rb_result):
		for i in _push_rb_result.get_collision_count():
			var bn := _push_rb_result.get_collision_normal(i)
			if absf(bn.y) < 0.5 and bn.dot(push_dir) < -0.5:
				pinned = true
				break

	if pinned:
		_push_speed = 0.0
		var p_along_pin := velocity.dot(push_dir)
		if p_along_pin > 0.0:
			velocity -= push_dir * p_along_pin
		var rb_along_pin := rb.linear_velocity.dot(push_dir)
		if rb_along_pin > 0.0:
			rb.linear_velocity -= push_dir * rb_along_pin
		return

	rb.sleeping = false
	_push_speed = move_toward(_push_speed, target_speed, push_accel * delta)
	var next_speed := _push_speed
	var rb_cmd_speed := next_speed
	if not rollable:
		# Compensate single-step floor friction and linear damping so sliding crates integrate at next_speed
		var mu := rb.physics_material_override.friction if rb.physics_material_override != null else 0.65
		rb_cmd_speed = next_speed * (1.0 + maxf(rb.linear_damp, 0.0) * delta) + mu * gravity * delta
	var rb_v := rb.linear_velocity
	var rb_horiz := Vector3(rb_v.x, 0.0, rb_v.z)
	var rb_perp := rb_horiz - push_dir * rb_horiz.dot(push_dir)
	var new_rb_horiz := push_dir * rb_cmd_speed + rb_perp * (1.0 - minf(delta * 4.0, 0.3))
	rb.linear_velocity = Vector3(new_rb_horiz.x, rb_v.y, new_rb_horiz.z)
	if rollable and rb.has_method("get_radius"):
		var r := maxf(float(rb.call("get_radius")), 0.05)
		var omega_target := Vector3(new_rb_horiz.z / r, 0.0, -new_rb_horiz.x / r)
		rb.angular_velocity = rb.angular_velocity.lerp(omega_target, 1.0 - exp(-12.0 * delta))

	# Pre-clamp player push-direction velocity to next_speed * 0.98 to eliminate move_and_slide sawtooth
	var p_along := velocity.dot(push_dir)
	var max_p_along := next_speed * 0.98
	if p_along > max_p_along:
		velocity -= push_dir * (p_along - max_p_along)


# ── ball riding / pedaling (Task B) ──────────────────────────────────────────

func is_riding_ball() -> bool:
	return is_instance_valid(riding_ball) and _action_state == &"riding_ball"


func get_riding_ball() -> RigidBody3D:
	return riding_ball if is_riding_ball() else null


func try_mount_ball(target_ball: RigidBody3D = null) -> bool:
	if not is_inside_tree() or state != EXPLORE:
		return false
	if is_instance_valid(held_two_handed):
		return false
	if _action_state in [&"climbing", &"mounting_ball", &"riding_ball", &"downed", &"sitting"]:
		return false
	var ball := target_ball if target_ball != null else _find_nearby_rideable_ball()
	if not is_instance_valid(ball) or not (ball is RigidBody3D):
		return false
	if ball.freeze or ball == held_two_handed or not ball.is_in_group(&"rideable_ball"):
		return false
	if ball.has_method("is_rideable") and not bool(ball.call("is_rideable")):
		return false
	if ball == _dismounted_ball and _ride_regrab_cooldown > 0.0:
		return false
	var br := _get_ball_radius(ball)
	var ball_top := ball.global_position + Vector3.UP * (br + RIDE_FOOT_CLEARANCE)
	if not _has_ride_headroom_at(ball_top, ball):
		return false
	if crouching:
		set_crouching(false)
	var prof := _get_ball_ride_profile(ball)
	riding_ball = ball
	_mount_from = global_position
	_mount_t = 0.0
	_mount_dur = float(prof.get("mount_time", 0.28))
	_action_state = &"mounting_ball"
	_ride_balance_offset = Vector3.ZERO
	_push_target = null
	_push_grace_timer = 0.0
	velocity = Vector3.ZERO
	floor_snap_length = 0.0
	if _stair_stepper != null:
		_stair_stepper.reset(false)
	add_collision_exception_with(ball)
	if _char_anim != null and _char_anim.has_clip(&"jump_start"):
		_char_anim.play_gesture(&"jump_start", _mount_dur, 1.15)
	return true


func dismount_ball(wish_dir: Vector3 = Vector3.ZERO) -> void:
	if not is_instance_valid(riding_ball) and _action_state != &"riding_ball" and _action_state != &"mounting_ball":
		return
	var ball := riding_ball
	var ball_v := Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z) if is_instance_valid(ball) else Vector3.ZERO
	var w := Vector3(wish_dir.x, 0.0, wish_dir.z)
	if w.length_squared() > 0.0001:
		w = w.normalized()
	var v_horiz := ball_v * 0.65 + w * 1.5
	velocity = Vector3(v_horiz.x, jump_velocity * 1.05, v_horiz.z)
	_dismounted_ball = ball
	_ride_regrab_cooldown = RIDE_REGRAB_COOLDOWN
	riding_ball = null
	_mount_t = 1.0
	_ride_balance_offset = Vector3.ZERO
	_action_state = &""
	floor_snap_length = 0.0
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	if _stair_stepper != null:
		_stair_stepper.reset(false)
	if _char_anim != null and _char_anim.has_clip(&"jump_start"):
		_char_anim.play_gesture(&"jump_start", 0.24, 1.15)


func _clear_ball_ride_if_invalid() -> void:
	if is_instance_valid(riding_ball):
		remove_collision_exception_with(riding_ball)
	riding_ball = null
	_mount_t = 1.0
	_ride_balance_offset = Vector3.ZERO
	if _action_state == &"mounting_ball" or _action_state == &"riding_ball":
		_action_state = &""


func _find_nearby_rideable_ball() -> RigidBody3D:
	if not is_inside_tree():
		return null
	var best: RigidBody3D = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(&"rideable_ball"):
		if not (node is RigidBody3D):
			continue
		var rb := node as RigidBody3D
		if rb.freeze or rb == held_two_handed:
			continue
		if rb == _dismounted_ball and _ride_regrab_cooldown > 0.0:
			continue
		var br := _get_ball_radius(rb)
		var d_xz := Vector2(rb.global_position.x - global_position.x, rb.global_position.z - global_position.z).length()
		var max_reach := br + CAPSULE_RADIUS + 0.65
		if d_xz > max_reach:
			continue
		if absf(rb.global_position.y - (global_position.y + br)) > 0.85:
			continue
		if d_xz < best_score:
			best_score = d_xz
			best = rb
	return best


func _try_airborne_mount_ball() -> bool:
	if not is_inside_tree() or is_instance_valid(held_two_handed):
		return false
	for node in get_tree().get_nodes_in_group(&"rideable_ball"):
		if not (node is RigidBody3D):
			continue
		var rb := node as RigidBody3D
		if rb.freeze or rb == held_two_handed:
			continue
		if rb == _dismounted_ball and _ride_regrab_cooldown > 0.0:
			continue
		var br := _get_ball_radius(rb)
		var d_xz := Vector2(global_position.x - rb.global_position.x, global_position.z - rb.global_position.z).length()
		var dy := global_position.y - rb.global_position.y
		if d_xz <= br * 0.78 and dy >= br * 0.65 and dy <= br + 0.28:
			var ball_top := rb.global_position + Vector3.UP * (br + RIDE_FOOT_CLEARANCE)
			if not _has_ride_headroom_at(ball_top, rb):
				continue
			if crouching:
				set_crouching(false)
			riding_ball = rb
			_action_state = &"riding_ball"
			_mount_t = 1.0
			_ride_balance_offset = Vector3.ZERO
			_push_target = null
			_push_grace_timer = 0.0
			add_collision_exception_with(rb)
			global_position = ball_top
			velocity = Vector3(rb.linear_velocity.x, 0.0, rb.linear_velocity.z)
			return true
	return false


func _tick_dismount_exception(delta: float) -> void:
	if _ride_regrab_cooldown > 0.0:
		_ride_regrab_cooldown = maxf(0.0, _ride_regrab_cooldown - delta)
	if _dismounted_ball == null:
		return
	if not is_instance_valid(_dismounted_ball):
		_dismounted_ball = null
		return
	if _ride_regrab_cooldown > 0.0:
		return
	# Only restore collision once the player capsule has fully cleared the ball envelope
	var br := _get_ball_radius(_dismounted_ball)
	var bpos := _dismounted_ball.global_position
	var cap_bot := global_position + Vector3.UP * CAPSULE_RADIUS
	var cap_top := global_position + Vector3.UP * (CAPSULE_HEIGHT - CAPSULE_RADIUS)
	var closest_y := clampf(bpos.y, cap_bot.y, cap_top.y)
	var closest_pt := Vector3(global_position.x, closest_y, global_position.z)
	if closest_pt.distance_to(bpos) > br + CAPSULE_RADIUS + 0.06:
		remove_collision_exception_with(_dismounted_ball)
		_dismounted_ball = null


func _get_ball_radius(ball: RigidBody3D) -> float:
	if is_instance_valid(ball) and ball.has_method("get_radius"):
		return maxf(float(ball.call("get_radius")), 0.1)
	return 0.40


func _get_ball_ride_profile(ball: RigidBody3D) -> Dictionary:
	if is_instance_valid(ball) and ball.has_method("get_ride_profile"):
		return ball.call("get_ride_profile") as Dictionary
	return {
		"max_speed": 4.6,
		"sprint_speed": 5.8,
		"accel": 9.5,
		"brake": 12.0,
		"turn_accel": 14.0,
		"coast_damp": 0.85,
		"mount_time": 0.28,
		"cam_height_bonus": 0.15,
		"cam_arm_bonus": 0.25,
		"pedal_anim_scale": 1.15,
	}


func _has_ride_headroom_at(feet_pos: Vector3, ball: RigidBody3D) -> bool:
	if not is_inside_tree() or _stand_query == null:
		return true
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	var space := world.direct_space_state
	var excl: Array[RID] = [get_rid()]
	if is_instance_valid(ball):
		excl.append(ball.get_rid())
	var headroom_center_y := CROUCH_CAPSULE_HEIGHT + (CAPSULE_HEIGHT - CROUCH_CAPSULE_HEIGHT) * 0.5 + 0.02
	_stand_query.transform = Transform3D(Basis.IDENTITY, feet_pos + Vector3.UP * headroom_center_y)
	_stand_query.collision_mask = collision_mask
	_stand_query.exclude = excl
	if not space.intersect_shape(_stand_query, 1).is_empty():
		return false
	_ray_query.from = feet_pos + Vector3.UP * 0.90
	_ray_query.to = feet_pos + Vector3.UP * (CAPSULE_HEIGHT + 0.06)
	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = excl
	return not space.intersect_ray_into(_ray_query, _ray_result)
