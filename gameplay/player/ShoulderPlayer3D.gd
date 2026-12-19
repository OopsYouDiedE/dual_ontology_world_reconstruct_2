extends CharacterBody3D
class_name ShoulderPlayer3D
## 单镜头主角控制器。探索、桌面和物品检视共用 Camera3D。
## 默认手感从 GameFeel.tres 读取，关卡可按角色覆盖移动、镜头和搬运资源。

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
## Emitted when the player throws a two-handed carried prop (quick toss or charged throw).
signal hand_action_requested
signal two_handed_throw_requested(prop: Node3D, impulse_velocity: Vector3, angular_vel: Vector3)
## Emitted when the player mounts or dismounts a duck-typed interactive prop (swing, chair, ladder, handcart).
signal interactive_prop_mounted(prop: Node3D)
signal interactive_prop_dismounted(prop: Node3D, launch_velocity: Vector3)

enum { EXPLORE, TABLE_FOCUS, EXAMINE }
enum { VIEW_SHOULDER, VIEW_FIRST }

# ── out-of-bounds (KillZ) respawn safeguard ──
const OOB_SAFE_MIN_Y := -6.0
const OOB_KILL_Y := -15.0
const OOB_SAFE_RECORD_INTERVAL := 0.25
const OOB_RESPAWN_LIFT := 0.5

const NEAR_EXPLORE := 0.03
const NEAR_FOCUS := 0.03
const FAR_INDOOR := 90.0

# ── lantern ──
## Lantern in the LEFT hand, at the hip; within 0.35 m of a wall it draws 0.18 m in to the chest.
const HAND_REST := Vector3(-0.42, 1.08, -0.18)
const CHEST := Vector3(0.0, 1.05, 0.0)
## Watch in the RIGHT hand, dial turned up and back so the shoulder cam sees it.
const RIGHT_HAND := Vector3(0.36, 0.96, -0.02)
const WATCH_POSE := Vector3(deg_to_rad(18.0), deg_to_rad(-12.0), 0.0)
const LANTERN_RING_GRIP := Transform3D(Basis.IDENTITY, Vector3(0, 0.318, 0))
const BELT_LANTERN_POS := Vector3(-0.24, 0.94, 0.06)
const BELT_LANTERN_ROT := Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(-10.0))

const Tuning := preload("GameFeel.tres")
const PlayerFeelProfile := preload("PlayerFeelProfile.gd")
@export var movement: PlayerFeelProfile = Tuning.movement:
	set(profile):
		movement = profile if profile != null else Tuning.movement
		jump_velocity = movement.jump_velocity
		gravity = movement.gravity
		coyote_time = movement.coyote_time
		jump_buffer_time = movement.jump_buffer_time
		two_speed_mode = movement.two_speed_mode
		two_speed_slow_walk = movement.two_speed_slow_walk
		two_speed_run = movement.two_speed_run
		if _input_buf != null:
			_input_buf.coyote_duration = maxf(0.0, coyote_time)
		if _stair_stepper != null:
			_stair_stepper.configure(movement.stair_max_height, movement.stair_min_depth, movement.stair_max_snap_down, movement.stair_max_snap_speed)
		if _pose_driver != null:
			_pose_driver.movement = movement
const CameraFeelProfile := preload("CameraFeelProfile.gd")
@export var camera_feel: CameraFeelProfile = Tuning.camera:
	set(profile):
		camera_feel = profile if profile != null else Tuning.camera
		use_look_smoothing = camera_feel.use_look_smoothing
		arm = camera_feel.arm
		if _feedback != null:
			_feedback.shake_scale = camera_feel.camera_shake_scale
			_feedback.max_punch_offset = camera_feel.max_punch_offset_m
			_feedback.horizon_roll_half_life = camera_feel.teleport_roll_half_life
const CarryProfile := preload("CarryProfile.gd")
@export var carry_feel: CarryProfile = Tuning.carry:
	set(profile):
		carry_feel = profile if profile != null else Tuning.carry
@export_flags_3d_physics var camera_collision_mask := 15
## whitebox maps to the detective. Other calibrated skins use the same clips.
@export var hero_id := "whitebox"
@export_enum("训练服", "内搭", "出场服") var outfit: int = 2:
	set(value):
		if value < 0 or value >= ProductionCast.COATS.size():
			return
		outfit = value
		if is_instance_valid(visual):
			ProductionCast.set_outfit(visual, outfit)
# Per-actor state may be changed by scenes without mutating the shared resource.
var use_look_smoothing := camera_feel.use_look_smoothing
var jump_velocity := movement.jump_velocity
var gravity := movement.gravity
var coyote_time := movement.coyote_time:
	set(value):
		coyote_time = maxf(0.0, value)
		if _input_buf != null:
			_input_buf.coyote_duration = coyote_time
var jump_buffer_time := movement.jump_buffer_time
var two_speed_mode := movement.two_speed_mode
var two_speed_slow_walk := movement.two_speed_slow_walk
var two_speed_run := movement.two_speed_run

var state: int = EXPLORE
var view: int = VIEW_SHOULDER
var camera: Camera3D
var facing: Node3D
var visual: Node3D
var hand: Node3D
var right_hand: Node3D
var two_hand_socket: Node3D = null
const ToolBelt := preload("res://gameplay/player/ToolBelt.gd")
var belt_mounts: Array[Marker3D] = []
var belt_lantern_socket: Node3D = null
var held_lantern: Node3D
var held_watch: Node3D
var held_two_handed: Node3D = null
var _held_prop_id := 0
var _lantern_belt_mounted := false
var _lantern_in_right_hand := false
var _lantern_hand_grip: Transform3D = LANTERN_RING_GRIP
var controls := true
var ai_input_active := false
var ai_move_world := Vector3.ZERO
var ai_sprint := false
var ai_formal_walk := false
var ai_has_look_yaw := false
var ai_look_yaw := 0.0

## Active hand tool can shape free movement before the normal collision solver.
var field_tool: Node
var water_volume: Node
var jumped_with := 0
var jump_takeoff_y := -INF
var yaw := 0.0
var pitch := deg_to_rad(-8.0)
var body_yaw := 0.0
var shoulder_sign := 1.0
var arm := camera_feel.arm
var tight := 0.0
var lantern_read := 0.0
var sprinting := false

var _shoulder := 1.0
var _side_free_smooth := 1.0
var _direct_free_smooth := 1.0
var _pitch_arm_scale_smooth := 1.0
var _char_anim: CharacterAnimator
var _carry_hands: CarryHands
var _pose_driver: PoseDriver
var _ladder_pose: SkeletonModifier3D
var _restore_ground_ik := false
var _stair_stepper: StairStepper
var _input_buf: InputBuf = InputBuf.new()
var _feedback: Feedback
var _collision_shape: CollisionShape3D
var _capsule_shape: CapsuleShape3D
var _sweep_shape: SphereShape3D
var _sweep_query: PhysicsShapeQueryParameters3D
var _stand_shape: CapsuleShape3D
var _stand_query: PhysicsShapeQueryParameters3D
var _ray_query: PhysicsRayQueryParameters3D
var _ray_result: PhysicsIntersectRayResult3D
var _self_exclude: Array[RID] = []
var _blend_from := Transform3D.IDENTITY
var _blend_from_fov := camera_feel.ots_fov
var _blend_t := 1.0
var _blend_dur := camera_feel.focus_in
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
@export var allow_actor_cycle := true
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
var _climb_dur := movement.climb_duration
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
## Compatibility shims backed by _input_buf (single source of truth for external telemetry/launch surfaces).
var _coyote_timer: float:
	get:
		if _input_buf == null or not _input_buf.can_coyote_jump():
			return 0.0
		return maxf(0.0, _input_buf.coyote_duration - _input_buf.airborne_elapsed)
	set(value):
		if _input_buf != null and value <= 0.0:
			_input_buf.consume_coyote()
var _jump_buffer_timer: float:
	get:
		return _input_buf.get_remaining(&"jump") if _input_buf != null else 0.0
	set(value):
		if _input_buf != null:
			if value <= 0.0:
				_input_buf.clear(&"jump")
			else:
				_input_buf.buffer_action(&"jump", value)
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
var _push_target: RigidBody3D = null
var _push_normal := Vector3.ZERO
var _push_grace_timer := 0.0
var _push_speed := 0.0
var _push_motion_params := PhysicsTestMotionParameters3D.new()
var _push_motion_result := PhysicsTestMotionResult3D.new()
var _push_rb_params := PhysicsTestMotionParameters3D.new()
var _push_rb_result := PhysicsTestMotionResult3D.new()

# Two-handed carry & throw state
const Trajectory := preload("res://framework/interaction/ThrowTrajectory.gd")
const THROW_ARC_STEPS := 28
const THROW_ARC_DT := 0.055
const THROW_RING_SEGMENTS := 20
const THROW_RING_RADIUS := 0.16
var _two_hand_tween: Tween = null
var _throw_held := false
var _surface_throw := false
var _throw_charge_time := 0.0
var _throw_cancelled := false
var _throw_aim_fov_t := 0.0
var _carry_shoulder := 0.0
var _throw_shape := SphereShape3D.new()
var _throw_sweep := PhysicsShapeQueryParameters3D.new()
var _throw_arc_visible := false
var _throw_arc_inst: MeshInstance3D = null
var _throw_arc_mesh: ImmediateMesh = null
var _throw_arc_mat: StandardMaterial3D = null
var _phys_default_gravity := 9.8
var _phys_default_linear_damp := 0.1
var _throw_ray_exclude: Array[RID] = []
var _throw_sol: Dictionary = {
	"origin": Vector3.ZERO,
	"velocity": Vector3.ZERO,
	"angular_velocity": Vector3.ZERO,
	"charge_ratio": 0.0,
	"half_size": 0.20,
}

# Interactive prop mount/drive state (Round 6–8: Swing, SwivelChair, FoldingLadder, Handcart)
var slot_inventory: Variant = null
var mounted_prop: Node3D = null
var _mounted_prop_belt_lantern_auto := false
var _mounted_prop_inv_stowed := false
var _dismounting_interactive_prop := false
var _dismount_jump_lock_timer := 0.0
var _mount_prop_cooldown := 0.0
var _two_hand_pickup_grace := 0.0
var _throw_cancel_grace := 0.0
var _prop_cam_fov_bonus := 0.0
var _prop_cam_arm_bonus := 0.0
var _throw_release_kick := 0.0
var _locomotion_telemetry: Dictionary = {
	"planar_speed": 0.0,
	"vertical_speed": 0.0,
	"on_floor": true,
	"sprinting": false,
	"crouching": false,
	"action_state": &"",
	"carrying_two_handed": false,
	"throw_charging": false,
	"throw_charge_ratio": 0.0,
	"riding_ball": false,
	"mounted_prop": false,
	"mounted_prop_kind": &"",
	"lantern_lit": false,
	"lantern_belt_mounted": false,
}

# Rideable ball state (Task B: 80x80 / 120x120 ball riding & pedaling)
var riding_ball: RigidBody3D = null
var _mount_from := Vector3.ZERO
var _mount_t := 1.0
var _mount_dur := movement.mount_duration
var _ride_balance_offset := Vector3.ZERO
var _ride_balance_vel := Vector3.ZERO
var _ride_steer_dir := Vector3.ZERO
var _ride_prev_ball_vel := Vector3.ZERO
var _ride_lean_pitch := 0.0
var _ride_lean_roll := 0.0
var _ride_cam_height_bonus := 0.0
var _ride_cam_arm_bonus := 0.0
var _dismounted_ball: RigidBody3D = null
var _ride_regrab_cooldown := 0.0
var _ride_motion_params := PhysicsTestMotionParameters3D.new()
var _ride_motion_result := PhysicsTestMotionResult3D.new()
var _ride_ray_exclude: Array[RID] = []


func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"env_tracked_body")
	if collision_layer == 1:
		collision_layer = 2
	if collision_mask == 1:
		collision_mask = 5
	else:
		collision_mask |= 4
	floor_snap_length = movement.floor_snap_default
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(movement.max_slope)
	_phys_default_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_phys_default_linear_damp = float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))

	_stair_stepper = StairStepper.new()
	_stair_stepper.configure(movement.stair_max_height, movement.stair_min_depth, movement.stair_max_snap_down, movement.stair_max_snap_speed)
	if _input_buf == null:
		_input_buf = InputBuf.new(coyote_time)
	else:
		_input_buf.coyote_duration = maxf(0.0, coyote_time)
	_feedback = Feedback.new()
	_feedback.shake_scale = camera_feel.camera_shake_scale
	_feedback.max_punch_offset = camera_feel.max_punch_offset_m
	_feedback.horizon_roll_half_life = camera_feel.teleport_roll_half_life

	_collision_shape = CollisionShape3D.new()
	_capsule_shape = CapsuleShape3D.new()
	_capsule_shape.radius = movement.capsule_radius
	_capsule_shape.height = movement.capsule_height
	_collision_shape.shape = _capsule_shape
	_collision_shape.position.y = movement.capsule_height * 0.5
	add_child(_collision_shape)

	# Reusable physics queries for zero per-frame allocations.
	_sweep_shape = SphereShape3D.new()
	_sweep_shape.radius = camera_feel.arm_probe_radius
	_sweep_query = PhysicsShapeQueryParameters3D.new()
	_sweep_query.shape = _sweep_shape
	# Check only the upper headroom needed to stand up (1.22m..1.76m) so slopes/stairs never block standing.
	_stand_shape = CapsuleShape3D.new()
	_stand_shape.radius = maxf(movement.capsule_radius - 0.04, 0.05)
	_stand_shape.height = maxf(movement.capsule_height - movement.crouch_capsule_height - 0.04, 0.2)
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
	if not ProductionCast.SKINS.has(effective_hero) and WhiteboxRender.is_test_level(self):
		effective_hero = "whitebox"
	if ProductionCast.SKINS.has(effective_hero):
		allow_crouch = true
		allow_controller_actions = true
	if ProductionCast.attach_hero(visual, effective_hero):
		ProductionCast.set_outfit(visual, outfit)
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
	belt_lantern_socket = Node3D.new()
	belt_lantern_socket.name = "BeltLanternSocket"
	belt_lantern_socket.position = BELT_LANTERN_POS
	belt_lantern_socket.rotation = BELT_LANTERN_ROT
	facing.add_child(belt_lantern_socket)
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
			_carry_hands.auto_sleep_when_idle = true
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
		_pose_driver.movement = movement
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
	camera.fov = camera_feel.ots_fov
	add_child(camera)
	camera.make_current()
	body_yaw = yaw
	facing.rotation.y = body_yaw
	camera.global_transform = _explore_target()
	if global_position.y > OOB_SAFE_MIN_Y:
		_last_safe_pos = global_position
		_has_last_safe_pos = true
		_safe_pos_timer = 0.0


func wear_tool_belt(model: ToolBelt) -> void:
	belt_mounts.assign(model.mounts)
	attach_worn_item(model, "ToolBeltSocket", ["mixamorig_Hips", "mixamorig:Hips", "Hips", "pelvis"], Transform3D(Basis.IDENTITY, Vector3.UP * 0.88))


func attach_worn_item(model: Node3D, socket_name: String, bones: Array, offset: Transform3D) -> void:
	var skeleton := visual.get_meta("skeleton", null) as Skeleton3D if visual.has_meta("skeleton") else null
	var socket: Node3D = facing
	if skeleton:
		for bone in bones:
			var idx := skeleton.find_bone(bone)
			if idx < 0:
				continue
			var attachment := BoneAttachment3D.new()
			attachment.name = socket_name
			attachment.bone_idx = idx
			skeleton.add_child(attachment)
			socket = attachment
			# Bind in rest space so the pickup pose never biases the belt.
			var rest := facing.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_rest(idx)
			offset = rest.affine_inverse() * offset
			break
	model.reparent(socket, false)
	model.transform = offset
	if model is GeometryInstance3D:
		_geoms.append(model)
	for part in model.find_children("*", "GeometryInstance3D", true, false):
		_geoms.append(part)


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


## Optional level-owned modifier for the intended planar velocity, before acceleration.
var _level_planar_modifier: Callable


func set_level_planar_modifier(modifier: Callable) -> void:
	_level_planar_modifier = modifier


func clear_ai_input() -> void:
	ai_input_active = false
	ai_move_world = Vector3.ZERO
	ai_sprint = false
	ai_formal_walk = false
	ai_has_look_yaw = false


func set_two_speed_mode(enabled: bool, slow_walk: float = movement.two_speed_slow_walk, run_speed: float = movement.two_speed_run) -> void:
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
	floor_snap_length = movement.floor_snap_default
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
		_input_buf.consume_coyote()
	if _feedback != null:
		_feedback.reset()
	if _char_anim != null and _char_anim.rig() != null:
		_char_anim.rig().reset_springs()
	_cached_tight_target = 0.0
	_cached_side_free_target = 1.0
	_cached_arm_free_frac = 1.0
	_cached_direct_free = 1.0
	_cancel_throw_charge()
	_ride_balance_offset = Vector3.ZERO
	_ride_balance_vel = Vector3.ZERO
	_ride_steer_dir = Vector3.ZERO
	_ride_prev_ball_vel = Vector3.ZERO
	_ride_lean_pitch = 0.0
	_ride_lean_roll = 0.0
	_prop_cam_fov_bonus = 0.0
	_prop_cam_arm_bonus = 0.0
	if is_instance_valid(facing):
		facing.position.y = 0.0
		facing.rotation = Vector3(0.0, body_yaw, 0.0)
	if is_inside_tree():
		reset_physics_interpolation()
	if is_instance_valid(camera):
		_side_free_smooth = 1.0
		_direct_free_smooth = 1.0
		_pitch_arm_scale_smooth = _pitch_arm_scale()
		camera.global_transform = _explore_target()
		_blend_t = 1.0


## A chosen destination ends the current activity, but keeps the inventory and view mode.
func fast_travel_to(feet: Vector3, look_yaw: float, look_pitch: float) -> void:
	if is_mounted_on_prop():
		dismount_interactive_prop()
	_clear_ball_ride()
	if is_instance_valid(_dismounted_ball):
		remove_collision_exception_with(_dismounted_ball)
	_dismounted_ball = null
	_ride_regrab_cooldown = 0.0
	_mount_prop_cooldown = 0.0
	_dismount_jump_lock_timer = 0.0
	if is_instance_valid(water_volume):
		water_volume.depart(self)
		water_volume = null
	if is_instance_valid(field_tool):
		field_tool.on_fast_travel()
	jumped_with = 0
	_stand_t = 1.0
	_climb_t = 1.0
	_action_state = &""
	_action_timer = 0.0
	_push_target = null
	_push_grace_timer = 0.0
	_cancel_gesture()
	pitch = look_pitch
	spawn_at(feet, look_yaw)
	# CharacterBody retains the previous platform until the next slide. Sampling a
	# turning barrel's angular velocity at the new location can launch the player.
	var floors := platform_floor_layers
	var walls := platform_wall_layers
	platform_floor_layers = 0
	platform_wall_layers = 0
	move_and_slide()
	platform_floor_layers = floors
	platform_wall_layers = walls
	apply_floor_snap()


func _cancel_gesture() -> void:
	if _char_anim != null:
		_char_anim._gesture_left = 0.0
		_char_anim._gesture_clip = &""
		_char_anim.clear_pose()


## Carry the player through a seam (PortalPort3D, the spin rule): `xf` maps the world behind one
## port onto the world in front of its partner. Speed, view and stride carry over; only the place
## and the heading turn with the seam, so walking through reads as walking on.
func teleport_by(xf: Transform3D) -> void:
	jumped_with = 0
	if is_instance_valid(water_volume):
		water_volume.depart(self)
		water_volume = null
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


## Smooth anti-disorientation teleport: relocates the player cleanly, resets physics
## interpolation, and applies a brief FOV pulse + horizon roll recovery so large yaw
## turns or portal transitions never cause sudden visual snap or motion disorientation.
func teleport_with_transition(
	target_pos: Vector3,
	target_yaw: float,
	target_pitch: float = NAN,
	opts: Dictionary = {}
) -> void:
	var prev_yaw := yaw
	var preserve_vel := bool(opts.get("preserve_velocity", false))
	var saved_vel := velocity
	var yaw_delta := wrapf(target_yaw - prev_yaw, -PI, PI)

	var final_pitch := pitch if is_nan(target_pitch) else target_pitch
	fast_travel_to(target_pos, target_yaw, final_pitch)
	if preserve_vel:
		velocity = saved_vel.rotated(Vector3.UP, yaw_delta)
		_last_velocity = velocity

	if _feedback != null:
		var fov_pulse := float(opts.get("fov_pulse_deg", camera_feel.teleport_fov_pulse_deg))
		if absf(fov_pulse) > 0.001:
			_feedback.trigger_fov_kick(clampf(fov_pulse, -camera_feel.max_fov_impulse_deg, camera_feel.max_fov_impulse_deg))
		var roll_rad := float(opts.get("roll_rad", clampf(yaw_delta * 0.045, -0.09, 0.09)))
		if absf(roll_rad) > 0.0005:
			_feedback.trigger_horizon_roll(roll_rad)
		var trauma := float(opts.get("trauma", 0.06))
		if trauma > 0.0:
			_feedback.add_trauma(trauma)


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
	_clear_jump_state()
	floor_snap_length = movement.floor_snap_default
	_begin_blend(camera_feel.focus_in)
	_set_state(TABLE_FOCUS)


## Smoothly retarget the TABLE_FOCUS camera (e.g. when opening inventory or resizing a worktable).
func set_table_focus_target(eye: Transform3D, blend_duration: float = camera_feel.focus_in) -> void:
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
		_begin_blend(camera_feel.examine_blend)
		_set_state(EXAMINE)


## Inspect from the current physical eye without the table-focus foot snap.
func enter_first_person_examine(eye: Transform3D) -> void:
	if state != EXPLORE:
		return
	_read_from_explore = true
	_focus_xform = eye
	_look_pending = Vector2.ZERO
	velocity = Vector3.ZERO
	_clear_jump_state()
	floor_snap_length = movement.floor_snap_default
	_begin_blend(camera_feel.examine_blend)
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
	_stand_t = 1.0
	_begin_blend(camera_feel.focus_out)
	_set_state(EXPLORE)


## The eye in table focus / examine: where to hold an examined prop.
func eye_transform() -> Transform3D:
	return camera.global_transform


## Both methods take a live prop and return the existing 0.22 s reparent tween.
## `prop_grip` is the contact frame in prop-local space: it will align with the hand socket.
## The default matches DeskLantern3D's ring; a revised prop can pass its own grip marker transform.
func hold_lantern(lantern: Node3D, prop_grip: Transform3D = LANTERN_RING_GRIP, in_right_hand := false, on_belt := false, mount_index := 0) -> Tween:
	held_lantern = lantern
	_lantern_hand_grip = prop_grip
	_lantern_in_right_hand = in_right_hand
	if on_belt:
		return mount_lantern_to_belt(mount_index)
	_lantern_belt_mounted = false
	if is_instance_valid(lantern) and lantern.has_method("set_belt_mounted"):
		lantern.call("set_belt_mounted", false)
	if in_right_hand:
		if _carry_hands != null:
			_carry_hands.set_item(1, lantern)
		return _hand_over(lantern, right_hand, prop_grip.affine_inverse())
	if _left_hand_attach != null:
		var grip := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, 0.04))
		return _hand_over(lantern, _left_hand_attach, grip)
	if _carry_hands != null:
		_carry_hands.set_item(0, lantern)
	return _hand_over(lantern, hand, prop_grip.affine_inverse())


func mount_lantern_to_belt(index := 0) -> Tween:
	if not is_instance_valid(held_lantern) or not is_instance_valid(belt_lantern_socket):
		return null
	_lantern_belt_mounted = true
	if _carry_hands != null:
		_carry_hands.set_item(1 if _lantern_in_right_hand else 0, null)
	if held_lantern.has_method("set_belt_mounted"):
		held_lantern.call("set_belt_mounted", true)
	var grip := Transform3D.IDENTITY
	if index >= 0 and index < belt_mounts.size():
		if belt_lantern_socket.get_parent() != belt_mounts[index]:
			belt_lantern_socket.reparent(belt_mounts[index], false)
		belt_lantern_socket.transform = Transform3D.IDENTITY
		grip = _lantern_hand_grip.affine_inverse()
	return _hand_over(held_lantern, belt_lantern_socket, grip)


func restore_lantern_from_belt() -> Tween:
	if not is_instance_valid(held_lantern):
		_lantern_belt_mounted = false
		return null
	_lantern_belt_mounted = false
	if held_lantern.has_method("set_belt_mounted"):
		held_lantern.call("set_belt_mounted", false)
	return hold_lantern(held_lantern, _lantern_hand_grip, _lantern_in_right_hand)


func is_lantern_belt_mounted() -> bool:
	return _lantern_belt_mounted and is_instance_valid(held_lantern) and is_instance_valid(belt_lantern_socket) and held_lantern.get_parent() == belt_lantern_socket


## The default supports a dial-up watch with XII along the prop's local -Z.
func hold_watch(watch: Node3D, prop_grip: Transform3D = Transform3D.IDENTITY) -> Tween:
	held_watch = watch
	if _carry_hands != null:
		_carry_hands.set_item(1, watch)
	return _hand_over(watch, right_hand, prop_grip.affine_inverse())


func hold_two_handed(prop: Node3D) -> Tween:
	if not is_instance_valid(prop) or not is_instance_valid(two_hand_socket) or is_carrying_two_handed():
		return null
	if prop == self or is_ancestor_of(prop) or _dismounting_interactive_prop:
		return null
	if is_mounted_on_prop() or is_riding_ball():
		return null
	_cancel_throw_charge()
	_two_hand_pickup_grace = carry_feel.two_hand_pickup_grace
	if _two_hand_tween != null and _two_hand_tween.is_valid():
		_two_hand_tween.kill()
		_two_hand_tween = null
	held_two_handed = prop
	_held_prop_id = prop.get_instance_id()
	var half_size := _get_two_handed_half_size(prop)
	two_hand_socket.position = _compute_two_hand_socket_offset(prop, half_size)
	two_hand_socket.basis = Basis.IDENTITY
	if prop.has_method("get_folded_length"):
		# Rails run fore-aft, with the folded panels upright beside the head.
		two_hand_socket.basis = Basis(Vector3.RIGHT, deg_to_rad(carry_feel.ladder_pitch)) * Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)
		if _carry_hands:
			_carry_hands.shoulder_offset = carry_feel.ladder_shoulder
	if prop is RigidBody3D:
		var rb := prop as RigidBody3D
		rb.freeze = true
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
	var had_parent := prop.get_parent() != null
	if not had_parent:
		two_hand_socket.add_child(prop)
	elif prop.get_parent() != two_hand_socket:
		prop.reparent(two_hand_socket, true)
	if _carry_hands != null:
		_carry_hands.active = true
		_carry_hands.set_two_handed_item(prop, half_size)
	if had_parent and is_inside_tree():
		_two_hand_tween = create_tween().bind_node(prop).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_two_hand_tween.tween_property(prop, "transform", Transform3D.IDENTITY, carry_feel.hand_over)
		return _two_hand_tween
	prop.transform = Transform3D.IDENTITY
	return null


func release_two_handed() -> Node3D:
	jumped_with = 0
	_cancel_throw_charge()
	if _two_hand_tween != null and _two_hand_tween.is_valid():
		_two_hand_tween.kill()
		_two_hand_tween = null
	var prop := held_two_handed
	_held_prop_id = 0
	held_two_handed = null
	if _carry_hands != null:
		_carry_hands.set_two_handed_item(null)
	if not is_instance_valid(prop):
		return null
	return prop


func is_carrying_two_handed() -> bool:
	return is_instance_valid(held_two_handed) and held_two_handed.is_inside_tree()


func _get_two_handed_half_size(prop: Node3D) -> float:
	if not is_instance_valid(prop):
		return 0.20
	if prop.has_method("get_radius"):
		return clampf(float(prop.call("get_radius")), 0.08, 0.45)
	if prop.has_method("get_crate_dimension"):
		return clampf(float(prop.call("get_crate_dimension")) * 0.5, 0.08, 0.45)
	if prop.has_method("get_half_height"):
		return clampf(float(prop.call("get_half_height")), 0.08, 0.45)
	return 0.20


func _compute_two_hand_socket_offset(prop: Node3D, half_size: float) -> Vector3:
	if prop.has_method("get_folded_length"):
		return Vector3(0.26, 1.68, prop.get_folded_length() * 0.5)
	var z_off := -(0.32 + half_size)
	var center_y := clampf(1.04 - (half_size - 0.20) * 0.35, 0.88, 1.12)
	var is_bottom_pivot := is_instance_valid(prop) and (prop.has_method("get_crate_dimension") or prop.has_method("get_half_height"))
	var y_off := center_y - half_size if is_bottom_pivot else center_y
	return Vector3(0.0, y_off, z_off)


func is_hand_item_locked() -> bool:
	var inv := _get_valid_inventory()
	return inv is SlotInventory and inv.is_active_hand_item_locked()


func _is_prop_throwable(prop: Node3D) -> bool:
	if not is_instance_valid(prop) or (prop == held_two_handed and is_hand_item_locked()):
		return false
	if prop.has_method("is_throwable") and bool(prop.call("is_throwable")):
		return true
	return prop.is_in_group(&"throwable")


func _cancel_throw_charge() -> void:
	_surface_throw = false
	_throw_held = false
	_throw_charge_time = 0.0
	_throw_cancelled = false
	_hide_throw_arc()


func _compute_throw_solution(prop: Node3D, charge_time: float) -> Dictionary:
	var half_size := _get_two_handed_half_size(prop)
	var throw_prof: Dictionary = prop.call("get_throw_profile") as Dictionary if (is_instance_valid(prop) and prop.has_method("get_throw_profile")) else {}
	var min_spd := float(throw_prof.get("min_speed", carry_feel.throw_min_charge_speed))
	var max_spd := float(throw_prof.get("max_speed", carry_feel.throw_max_charge_speed))
	var quick_spd := float(throw_prof.get("min_speed", carry_feel.throw_quick_speed))
	var pitch_boost_deg := float(throw_prof.get("pitch_boost_deg", rad_to_deg(atan(carry_feel.throw_up_bias))))
	var up_bias := tan(deg_to_rad(clampf(pitch_boost_deg, 0.0, 35.0)))

	var cam_fwd := -camera.global_basis.z if is_instance_valid(camera) else (Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD)
	cam_fwd = cam_fwd.normalized()
	var up_scale := clampf(1.0 + cam_fwd.y, 0.15, 1.0)
	var aim_dir := (cam_fwd + Vector3.UP * (up_bias * up_scale)).normalized()
	var charge_ratio := 0.0
	var throw_speed := quick_spd
	if charge_time >= carry_feel.throw_quick_threshold:
		var raw_charge := clampf((charge_time - carry_feel.throw_quick_threshold) / maxf(carry_feel.full_charge - carry_feel.throw_quick_threshold, 0.01), 0.0, 1.0)
		# Smooth ease-out curve: responsive early control, decisive full-charge power feel.
		charge_ratio = 1.0 - pow(1.0 - raw_charge, 2.2)
		throw_speed = lerpf(min_spd, max_spd, charge_ratio)
	var across_water : bool = _surface_throw and is_instance_valid(water_volume) and water_volume.floating_with_cargo(self)
	if across_water and prop.has_method("get_radius") and pitch < -0.07:
		# Skim the surface from a low arm slot instead of throwing through it.
		aim_dir = (cam_fwd.slide(Vector3.UP).normalized() + Vector3.DOWN*0.12).normalized()
	var swinging := _swing_throw()
	var inherited: Vector3 = mounted_prop.get_seat_tangential_velocity() if swinging else velocity.slide(Vector3.UP) * 0.25
	var impulse_vel := aim_dir * throw_speed + inherited
	if not swinging:
		impulse_vel = impulse_vel.limit_length(movement.max_prop_launch_speed)
	var right_axis := aim_dir.cross(Vector3.UP)
	if right_axis.length_squared() < 0.0001:
		right_axis = facing.global_basis.x if is_instance_valid(facing) else Vector3.RIGHT
	else:
		right_axis = right_axis.normalized()
	var spin_mag := throw_speed * 0.45 if prop.has_method("get_radius") else (2.6 + charge_ratio * 2.2)
	var ang_vel := right_axis * (-spin_mag)

	# Chest-to-release raycast clip + tight-wall/ceiling normal pushback so props never embed in walls or player capsule.
	var chest_origin := global_position + Vector3.UP * (0.58 if swinging else 1.12 - 0.35 * _crouch_t)
	if across_water:
		chest_origin.y = maxf(chest_origin.y, water_volume.global_position.y + half_size + 0.34)
	var desired_dist := carry_feel.throw_release_dist + half_size * 0.5
	var release_pos := chest_origin + aim_dir * desired_dist
	if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var space := get_world_3d().direct_space_state
		_throw_ray_exclude.clear()
		_throw_ray_exclude.append(get_rid())
		if prop is CollisionObject3D:
			_throw_ray_exclude.append((prop as CollisionObject3D).get_rid())
		_ray_query.from = chest_origin
		_ray_query.to = chest_origin + aim_dir * (desired_dist + half_size + 0.06)
		_ray_query.collision_mask = 5 if swinging else collision_mask
		_ray_query.exclude = _throw_ray_exclude
		if space.intersect_ray_into(_ray_query, _ray_result):
			var hit_pos := _ray_result.position
			var hit_n := _ray_result.normal.normalized()
			var raw_safe_dist := chest_origin.distance_to(hit_pos) - half_size - 0.06
			if raw_safe_dist >= movement.capsule_radius * 0.65:
				release_pos = chest_origin + aim_dir * minf(desired_dist, raw_safe_dist)
			else:
				# Nose-to-wall / low-ceiling squeeze: seat cleanly off the surface normal instead of penetrating wall.
				release_pos = hit_pos + hit_n * (half_size + 0.06)
				# Secondary ceiling check so pushed-back release never clips an overhang.
				_ray_query.from = chest_origin
				_ray_query.to = release_pos
				if space.intersect_ray_into(_ray_query, _ray_result):
					release_pos = chest_origin.lerp(_ray_result.position, 0.5)

	_throw_sol["origin"] = release_pos
	_throw_sol["velocity"] = impulse_vel
	_throw_sol["angular_velocity"] = ang_vel
	_throw_sol["charge_ratio"] = charge_ratio
	_throw_sol["half_size"] = half_size
	Trajectory.configure(_throw_sol, prop, _phys_default_gravity, _phys_default_linear_damp)
	return _throw_sol


func is_diving() -> bool:
	return is_instance_valid(water_volume) and water_volume.diving(self)


func water_release_ready() -> bool:
	return is_instance_valid(water_volume) and state == EXPLORE and not is_mounted_on_prop() and not is_riding_ball() and not is_hand_item_locked() and water_volume.ready_to_release(self)


func release_on_jet() -> bool:
	if not water_release_ready() or _has_active_modal():
		return false
	var plan: Dictionary = water_volume.plan_release(self)
	if plan.is_empty():
		return false
	_execute_two_handed_throw(0.0, plan)
	return true


func _execute_two_handed_throw(charge_time: float, water_plan := {}) -> void:
	var prop := held_two_handed
	if not _is_prop_throwable(prop):
		_cancel_throw_charge()
		return
	var sol := _compute_throw_solution(prop, charge_time) if water_plan.is_empty() else water_plan
	var release_pos: Vector3 = sol["origin"]
	var impulse_vel: Vector3 = sol["velocity"]
	var ang_vel: Vector3 = sol["angular_velocity"]
	var half_size: float = float(sol["half_size"])
	var charge_ratio: float = float(sol["charge_ratio"])
	if not release_pos.is_finite():
		release_pos = global_position + Vector3.UP * 1.1
	if not impulse_vel.is_finite():
		impulse_vel = Vector3.ZERO
	if not ang_vel.is_finite():
		ang_vel = Vector3.ZERO

	release_two_handed()
	var kick_strength := clampf(0.45 + charge_ratio * 0.55, 0.45, 1.0)
	_throw_release_kick = kick_strength
	if _carry_hands != null:
		_carry_hands.trigger_two_handed_throw_release(kick_strength)
	var world_parent: Node = get_parent()
	if world_parent == null and is_inside_tree():
		world_parent = get_tree().current_scene
	if world_parent != null and prop.get_parent() == two_hand_socket:
		prop.reparent(world_parent, true)
	var place_pos := release_pos
	if prop.has_method("get_half_height"):
		place_pos.y -= float(prop.call("get_half_height"))
	elif prop.has_method("get_crate_dimension"):
		place_pos.y -= half_size
	prop.global_position = place_pos
	if not water_plan.is_empty():
		prop.global_basis = Basis(Vector3.UP, yaw)
		water_plan.water.released(prop, water_plan)
	if prop.has_method("set_carried_state"):
		prop.call("set_carried_state", false)
	elif prop is RigidBody3D:
		var rb_unfreeze := prop as RigidBody3D
		rb_unfreeze.freeze = false
		rb_unfreeze.sleeping = false

	if prop.has_method("apply_throw_impulse"):
		prop.call("apply_throw_impulse", impulse_vel, ang_vel, get_rid())
	elif prop is RigidBody3D:
		var rb := prop as RigidBody3D
		var my_rid := get_rid()
		var rb_rid := rb.get_rid()
		if my_rid.is_valid() and rb_rid.is_valid():
			PhysicsServer3D.body_add_collision_exception(rb_rid, my_rid)
			if is_inside_tree():
				get_tree().create_timer(0.15).timeout.connect(func() -> void:
					if rb_rid.is_valid() and my_rid.is_valid():
						PhysicsServer3D.body_remove_collision_exception(rb_rid, my_rid)
				)
		rb.freeze = false
		rb.sleeping = false
		rb.linear_velocity = impulse_vel
		rb.angular_velocity = ang_vel

	if _char_anim != null and _char_anim.has_clip(&"interact"):
		_char_anim.play_gesture(&"interact", 0.22, 1.35)
	two_handed_throw_requested.emit(prop, impulse_vel, ang_vel)


func _ensure_throw_arc_mesh() -> void:
	if is_instance_valid(_throw_arc_inst):
		return
	_throw_arc_mesh = ImmediateMesh.new()
	_throw_arc_mat = StandardMaterial3D.new()
	_throw_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_throw_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_throw_arc_mat.vertex_color_use_as_albedo = true
	_throw_arc_mat.no_depth_test = true
	_throw_arc_mat.render_priority = 5
	_throw_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_throw_arc_inst = MeshInstance3D.new()
	_throw_arc_inst.name = "ThrowArcPreview"
	_throw_arc_inst.top_level = true
	_throw_arc_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_throw_arc_inst.mesh = _throw_arc_mesh
	_throw_arc_inst.material_override = _throw_arc_mat
	_throw_arc_inst.visible = false
	add_child(_throw_arc_inst)


func _hide_throw_arc() -> void:
	if not _throw_arc_visible:
		return
	_throw_arc_visible = false
	if is_instance_valid(_throw_arc_inst):
		_throw_arc_inst.visible = false
	if _throw_arc_mesh != null:
		_throw_arc_mesh.clear_surfaces()


func _arc_strip(a: Vector3, b: Vector3, normal: Vector3, half_width: float, color: Color) -> void:
	var side := (b - a).cross(normal).normalized() * half_width
	_throw_arc_mesh.surface_set_color(color)
	for vertex in [a-side, b-side, a+side, a+side, b-side, b+side]:
		_throw_arc_mesh.surface_add_vertex(vertex)


func _update_throw_arc_visual() -> void:
	var jet_preview := water_release_ready() and not _has_active_modal()
	if not jet_preview and ((not _surface_throw and is_instance_valid(water_volume) and water_volume.floating_with_cargo(self)) or not _throw_held or _throw_charge_time < carry_feel.throw_quick_threshold or _throw_cancelled or state != EXPLORE or not _throw_state_allowed() or not is_carrying_two_handed() or not _is_prop_throwable(held_two_handed)):
		if _throw_arc_visible:
			_hide_throw_arc()
		return
	if not is_inside_tree() or get_world_3d() == null or get_world_3d().direct_space_state == null:
		if _throw_arc_visible:
			_hide_throw_arc()
		return
	_ensure_throw_arc_mesh()
	var prop := held_two_handed
	var sol: Dictionary = water_volume.plan_release(self) if jet_preview else _compute_throw_solution(prop, _throw_charge_time)
	var p: Vector3 = sol["origin"]
	var charge_ratio: float = float(sol["charge_ratio"])
	var space := get_world_3d().direct_space_state
	_throw_ray_exclude.clear()
	_throw_ray_exclude.append(get_rid())
	if prop is CollisionObject3D:
		_throw_ray_exclude.append((prop as CollisionObject3D).get_rid())

	var base_col := Color(0.05, 0.94, 0.97, 0.98).lerp(Color(1.0, 0.60, 0.10, 1.0), charge_ratio)
	_throw_arc_mesh.clear_surfaces()
	_throw_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var hit_found := false
	var hit_pos := Vector3.ZERO
	var hit_normal := Vector3.UP
	var prev := p

	_throw_shape.radius = sol.half_size
	_throw_sweep.shape = _throw_shape
	_throw_sweep.collision_mask = 5 if _swing_throw() else collision_mask
	_throw_sweep.exclude = _throw_ray_exclude
	var steps := 76 if jet_preview else THROW_ARC_STEPS
	var interval := 0.1 if jet_preview else THROW_ARC_DT
	for i in steps:
		var ticks := maxi(i+1, roundi((i+1)*interval*Engine.physics_ticks_per_second))
		var next := Trajectory.path_at(sol, ticks)
		_throw_sweep.transform = Transform3D(Basis.IDENTITY, prev)
		_throw_sweep.motion = next - prev
		var sweep := space.cast_motion(_throw_sweep)
		var seg_end := next
		if sweep.size() == 2 and sweep[0] < 1.0:
			seg_end = prev.lerp(next, sweep[0])
			_throw_sweep.transform.origin = prev.lerp(next, sweep[1])
			_throw_sweep.motion = Vector3.ZERO
			var rest := space.get_rest_info(_throw_sweep)
			hit_normal = rest.get("normal", Vector3.UP)
			hit_pos = rest.get("point", seg_end - hit_normal * _throw_shape.radius)
			hit_found = true
		if is_instance_valid(water_volume) and not hit_found and next.y < prev.y and next.y <= water_volume.global_position.y + sol.half_size and water_volume.margin(next)>0:
			hit_found = true
			hit_pos = Vector3(next.x, water_volume.global_position.y, next.z)
		var fade := clampf(float(i + 1) / 3.0, 0.25, 1.0) * (1.0 - 0.45 * float(i) / float(steps))
		var dash_end := prev.lerp(seg_end, 0.62)
		var col := Color(base_col.r, base_col.g, base_col.b, base_col.a * fade)
		var width := clampf(camera.global_position.distance_to(prev) * 0.0038, 0.014, 0.048)
		_arc_strip(prev, dash_end, camera.global_position - prev, width * 1.6, Color(0.03, 0.12, 0.16, 0.82))
		_arc_strip(prev, dash_end, camera.global_position - prev, width, col)
		prev = next
		if hit_found:
			break

	if hit_found:
		var ref_up := Vector3.UP if absf(hit_normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var tangent := hit_normal.cross(ref_up).normalized()
		var bitangent := hit_normal.cross(tangent).normalized()
		var ring_center := hit_pos + hit_normal * 0.015
		var ring_r := lerpf(THROW_RING_RADIUS * 1.15, THROW_RING_RADIUS * 0.85, charge_ratio)
		var ring_col := Color(base_col.r, base_col.g, base_col.b, minf(base_col.a + 0.12, 0.95))
		for s in THROW_RING_SEGMENTS:
			var a0 := TAU * float(s) / float(THROW_RING_SEGMENTS)
			var a1 := TAU * float(s + 1) / float(THROW_RING_SEGMENTS)
			var r0 := ring_center + (tangent * cos(a0) + bitangent * sin(a0)) * ring_r
			var r1 := ring_center + (tangent * cos(a1) + bitangent * sin(a1)) * ring_r
			_arc_strip(r0, r1, hit_normal, 0.030, Color(0.03, 0.12, 0.16, 0.86))
			_arc_strip(r0, r1, hit_normal, 0.018, ring_col)

	_throw_arc_mesh.surface_end()
	_throw_arc_inst.global_transform = Transform3D.IDENTITY
	_throw_arc_inst.visible = true
	_throw_arc_visible = true


func compute_drop_transform(distance: float = 0.85, half_height: float = 0.2) -> Transform3D:
	var inv := _get_valid_inventory()
	if inv != null and inv.get("pending_world_drop") is Transform3D:
		var surface: Transform3D = inv.get("pending_world_drop")
		return surface.translated_local(Vector3.UP * half_height)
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
	# A drop, swap or table placement can reparent the prop before the grip settles.
	# The old socket's local coordinates must never be applied to its new parent.
	n.tree_exiting.connect(tw.kill, CONNECT_ONE_SHOT)
	tw.tween_property(n, "transform", grip, carry_feel.hand_over)
	return tw


func set_lantern_lit(lit: bool) -> void:
	if not is_instance_valid(held_lantern):
		return
	lantern_lit = lit
	if held_lantern.has_method("set_lamp_on"):
		held_lantern.call("set_lamp_on", lit)
	elif "lit" in held_lantern:
		held_lantern.lit = lit
	elif held_lantern.has_method("set_lit"):
		held_lantern.call("set_lit", lit)
	elif "is_on" in held_lantern:
		held_lantern.set("is_on", lit)
	lantern_toggled.emit(lit)


func toggle_lantern() -> bool:
	if not _lantern_is_carried():
		return lantern_lit
	set_lantern_lit(not lantern_lit)
	return lantern_lit


func peek_watch(duration := carry_feel.watch_duration) -> bool:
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


func punch_camera(world_dir: Vector3, strength: float = 0.03) -> void:
	if _feedback == null or not world_dir.is_finite() or world_dir.is_zero_approx():
		return
	var mag := clampf(strength, 0.0, camera_feel.max_punch_offset_m)
	if mag <= 0.0001:
		return
	var look_basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var local_dir := look_basis.inverse() * world_dir.normalized()
	_feedback.trigger_punch(local_dir * mag)


func grant_coyote_grace(duration: float = -1.0) -> void:
	if _input_buf == null:
		return
	var dur := movement.dismount_coyote_time if duration < 0.0 else duration
	_input_buf.grant_coyote_grace(dur)


func buffer_prop_action(action: StringName, window_sec: float = -1.0) -> void:
	if _input_buf == null or action == &"":
		return
	var win := movement.prop_action_buffer_time if window_sec < 0.0 else window_sec
	_input_buf.buffer_action(action, win)


func consume_prop_action(action: StringName) -> bool:
	if _input_buf == null or action == &"":
		return false
	return _input_buf.consume_action(action)


func set_breath_intensity(mult: float) -> void:
	_breath_intensity = maxf(0.0, mult)


func request_jump() -> void:
	if not controls or state != EXPLORE or _dismount_jump_lock_timer > 0.0:
		return
	if _input_buf != null:
		_input_buf.buffer_action(&"jump", jump_buffer_time)


func _clear_jump_state() -> void:
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0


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
			_cancel_throw_charge()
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


func cancel_pending_throw() -> bool:
	var pending := _throw_held or _throw_cancelled
	_cancel_throw_charge()
	return pending


const InputRouter := preload("res://framework/ui/player/PlayerInputRouter.gd")


func _unhandled_input(event: InputEvent) -> void:
	InputRouter.route(self, event)


func cancel_throw_with_place() -> bool:
	var jet_ready := water_release_ready()
	if not _throw_held and not _throw_cancelled and not jet_ready:
		return false
	if jet_ready:
		water_volume.cancel()
	# Swallow further place presses until the throw button comes back up.
	var wait_for_release := _throw_held or _throw_cancelled
	_cancel_throw_charge()
	_throw_cancelled = wait_for_release
	_throw_cancel_grace = carry_feel.rmb_throw_cancel_grace
	return true


func _swing_throw() -> bool:
	return is_mounted_on_prop() and mounted_prop.has_method("get_seat_tangential_velocity") and mounted_prop.has_method("allows_held_cargo") and mounted_prop.allows_held_cargo()


func _throw_state_allowed() -> bool:
	return _action_state == &"" or _swing_throw()


func handle_pointer_action(mb: InputEventMouseButton) -> void:
	if state == EXAMINE and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		examine_zoom.emit(1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		return
	if mb.button_index == Tuning.throw_button and not mb.pressed:
		if not (_throw_held or _throw_cancelled):
			return
		get_viewport().set_input_as_handled()
		var charge := _throw_charge_time
		var can_release := _throw_held and state == EXPLORE and _throw_state_allowed() and is_carrying_two_handed() and _is_prop_throwable(held_two_handed)
		if can_release and not release_on_jet():
			# A short press uses the existing quick throw. A missed jet window keeps the item.
			if _surface_throw or not (is_instance_valid(water_volume) and water_volume.floating_with_cargo(self)):
				_execute_two_handed_throw(charge)
		_cancel_throw_charge()
		return
	if not mb.pressed or state != EXPLORE or (is_mounted_on_prop() and not _swing_throw()) or is_riding_ball():
		return
	if mb.button_index == Tuning.place_button:
		if cancel_throw_with_place():
			get_viewport().set_input_as_handled()
		elif not is_hand_item_locked() and not is_diving() and _action_state == &"":
			hand_action_requested.emit()
		return
	if mb.button_index == Tuning.throw_button and _throw_state_allowed() and is_carrying_two_handed() and _is_prop_throwable(held_two_handed):
		if not _throw_cancelled and _two_hand_pickup_grace <= 0.0 and not Input.is_mouse_button_pressed(Tuning.place_button as MouseButton):
			_throw_held = true
			_surface_throw = is_instance_valid(water_volume) and water_volume.floating_with_cargo(self) and not water_release_ready()
			_throw_charge_time = 0.0
			get_viewport().set_input_as_handled()


func handle_player_key(k: Key) -> void:
	if state == EXPLORE:
		if k == Tuning.key_actor and allow_actor_cycle and visual.has_meta("scholar_layers"):
			var next_id := ProductionCast.cycle_actor(visual)
			if not next_id.is_empty():
				hero_id = next_id
				get_viewport().set_input_as_handled()
		elif k == Tuning.key_outfit and visual.has_meta("scholar_layers"):
			outfit = (outfit + 1) % ProductionCast.COATS.size()
			get_viewport().set_input_as_handled()
		elif k == Tuning.key_lamp and allow_lamp_toggle and _lantern_is_carried():
			toggle_lantern()
			get_viewport().set_input_as_handled()
		elif k == Tuning.key_watch and allow_watch_peek and is_instance_valid(held_watch) and not is_carrying_two_handed() and not is_mounted_on_prop():
			peek_watch()
			get_viewport().set_input_as_handled()
		elif k == Tuning.key_gaze and allow_gaze_lower:
			set_gaze_lowered(not gaze_lowered)
			get_viewport().set_input_as_handled()
		elif (k == Tuning.key_crouch or k == Tuning.key_crouch_alt) and allow_crouch and not is_mounted_on_prop() and not is_riding_ball():
			if allow_controller_actions and sprinting and is_on_floor() and _action_state == &"" and not is_carrying_two_handed() and _char_anim != null and _char_anim.has_clip(&"slide_start"):
				trigger_controller_action(&"slide")
			else:
				set_crouching(not _crouch_desired)
			get_viewport().set_input_as_handled()
		elif allow_controller_actions and allow_debug_action_hotkeys and not is_mounted_on_prop() and _handle_controller_action_key(k):
			get_viewport().set_input_as_handled()
		elif allow_controller_actions and k == Tuning.key_interact and not is_mounted_on_prop() and not is_riding_ball() and not _throw_held:
			# Play interact gesture alongside normal interaction HUD without consuming E
			trigger_controller_action(&"interact")
	elif _input_buf != null:
		# Buffer survival tool actions during brief focus/examine transitions.
		if k == Tuning.key_lamp and allow_lamp_toggle:
			_input_buf.buffer_action(&"toggle_lantern", movement.action_buffer)
		elif k == Tuning.key_watch and allow_watch_peek:
			_input_buf.buffer_action(&"peek_watch", movement.action_buffer)
		elif k == Tuning.key_crouch and allow_crouch:
			_input_buf.buffer_action(&"toggle_crouch", movement.action_buffer)



## Raw 1:1 look by default; optional AcademyStage.look_step smoothing when enabled.
func look(relative: Vector2) -> void:
	if state == EXAMINE:
		examine_turn.emit(relative)
		return
	if relative.length_squared() > 0.0001:
		_mouse_look_idle_time = 0.0
	var delta_ang := Vector2(-relative.x * camera_feel.look_sensitivity, -relative.y * camera_feel.look_sensitivity)
	if use_look_smoothing:
		_look_pending += delta_ang
		return
	_apply_look_delta(delta_ang)


func _apply_look_delta(step: Vector2) -> void:
	match state:
		EXPLORE:
			yaw = wrapf(yaw + step.x, -PI, PI)
			var lo := -camera_feel.first_pitch_limit if view == VIEW_FIRST else deg_to_rad(camera_feel.ots_pitch_min)
			var hi := camera_feel.first_pitch_limit if view == VIEW_FIRST else deg_to_rad(camera_feel.ots_pitch_max)
			if gaze_lowered:
				hi = minf(hi, deg_to_rad(-22.0))
			pitch = clampf(pitch + step.y, lo, hi)
		TABLE_FOCUS:
			if _focus_parallax_enabled:
				_parallax.x = clampf(_parallax.x + step.x, -deg_to_rad(camera_feel.parallax_yaw), deg_to_rad(camera_feel.parallax_yaw))
				_parallax.y = clampf(_parallax.y + step.y, -deg_to_rad(camera_feel.parallax_pitch), deg_to_rad(camera_feel.parallax_pitch))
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
	var effective_controls := controls and _is_window_focused() and not _has_active_modal()
	if effective_controls and state == EXPLORE:
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		var strength := clampf((stick.length() - camera_feel.stick_deadzone) / (1.0 - camera_feel.stick_deadzone), 0.0, 1.0)
		if strength > 0.0:
			_mouse_look_idle_time = 0.0
			var turn := stick.normalized() * strength * strength * deg_to_rad(camera_feel.stick_speed) * delta
			yaw -= turn.x
			pitch = clampf(pitch - turn.y, deg_to_rad(camera_feel.ots_pitch_min), deg_to_rad(camera_feel.ots_pitch_max))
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
	var raw_move_axes := Vector2.ZERO
	var raw_shift_held := false
	sprinting = false
	_formal_walk = false
	if _two_hand_pickup_grace > 0.0:
		_two_hand_pickup_grace = maxf(0.0, _two_hand_pickup_grace - delta)
	if _throw_cancel_grace > 0.0:
		_throw_cancel_grace = maxf(0.0, _throw_cancel_grace - delta)
	if _dismount_jump_lock_timer > 0.0:
		_dismount_jump_lock_timer = maxf(0.0, _dismount_jump_lock_timer - delta)
	if _mount_prop_cooldown > 0.0:
		_mount_prop_cooldown = maxf(0.0, _mount_prop_cooldown - delta)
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
		raw_move_axes = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		wish = Vector3(raw_move_axes.x, 0.0, raw_move_axes.y).rotated(Vector3.UP, yaw)
		if not wish.is_zero_approx() and _action_state in [&"sitting", &"pushing", &"repairing", &"talking", &"downed"]:
			_exit_controller_action_state()
		raw_shift_held = Input.is_physical_key_pressed(Tuning.key_rogue_sprint as Key) or Input.is_key_pressed(Tuning.key_rogue_sprint as Key) or Input.is_action_pressed("rogue_sprint")
		if raw_shift_held and not wish.is_zero_approx() and crouching and _action_state != &"sliding" and _action_state != &"mounted_prop" and _can_stand_up():
			set_crouching(false)
		_formal_walk = (not two_speed_mode) and (Input.is_physical_key_pressed(Tuning.key_formal as Key) or Input.is_key_pressed(Tuning.key_formal as Key)) and not wish.is_zero_approx() and not crouching
		sprinting = raw_shift_held and not wish.is_zero_approx() and not crouching and not _formal_walk and _action_state != &"mounted_prop"
	# Auto-clean dangling or out-of-tree references if carried prop, lantern, riding ball, or mounted prop was freed/removed mid-frame.
	if mounted_prop != null and (not is_instance_valid(mounted_prop) or not mounted_prop.is_inside_tree()):
		dismount_interactive_prop(Vector3.ZERO)
	if riding_ball != null and (not is_instance_valid(riding_ball) or not riding_ball.is_inside_tree()):
		_clear_ball_ride()
	if _held_prop_id != 0 and not is_carrying_two_handed():
		var lost_id := _held_prop_id
		release_two_handed()
		var inv := _get_valid_inventory()
		if inv != null and inv.has_method("get_item"):
			for hand_id in [&"right_hand", &"left_hand"]:
				var item: Dictionary = inv.get_item(hand_id)
				if item.get("prop_instance_id", 0) == lost_id:
					inv.remove_item(hand_id)
					inv.restore_stowed_hands()
					break
	if held_lantern != null and not is_instance_valid(held_lantern):
		held_lantern = null
		_lantern_belt_mounted = false
		if _carry_hands != null:
			_carry_hands.set_item(0, null)

	var carrying_two := is_carrying_two_handed()
	if carrying_two and _throw_held:
		sprinting = false
	if _throw_held:
		if not effective_controls or state != EXPLORE or not _throw_state_allowed() or not carrying_two or not _is_prop_throwable(held_two_handed):
			_cancel_throw_charge()
		else:
			_throw_charge_time = minf(_throw_charge_time + delta, carry_feel.full_charge)

	if not wish.is_zero_approx() and _action_state == &"" and _char_anim != null and _char_anim._gesture_clip in [&"interact", &"pickup", &"chest_open"]:
		_cancel_gesture()
	_tick_controller_action_state(delta)
	var speed := 0.0
	if two_speed_mode:
		if sprinting:
			speed = two_speed_run
		elif crouching:
			speed = two_speed_slow_walk * movement.slow_crouch_multiplier
		else:
			speed = two_speed_slow_walk
	else:
		speed = movement.sprint_speed if sprinting else movement.walk_speed * (movement.crouch_multiplier if crouching else (movement.formal_multiplier if _formal_walk else 1.0))
	if carrying_two:
		var mass_kg := (held_two_handed as RigidBody3D).mass if held_two_handed is RigidBody3D else 4.0
		speed *= lerpf(carry_feel.light_speed, carry_feel.heavy_speed, clampf(mass_kg / carry_feel.heavy_mass, 0.0, 1.0))
	if _action_state == &"sliding":
		wish = _slide_dir
		speed = movement.sprint_speed * movement.slide_multiplier
	elif _action_state == &"rolling":
		wish = _roll_dir
		speed = movement.sprint_speed * movement.roll_multiplier
	elif _action_state in [&"sitting", &"downed"]:
		wish = Vector3.ZERO
		speed = 0.0
	var target_planar := Vector2(wish.x, wish.z) * speed
	if state == EXPLORE and _action_state == &"" and _level_planar_modifier.is_valid():
		target_planar = _level_planar_modifier.call(self, target_planar)
	var top_speed := two_speed_run if two_speed_mode else movement.sprint_speed
	var accel := top_speed / movement.acceleration_time
	var planar := Feel.step_planar_velocity(
		Vector2(velocity.x, velocity.z),
		target_planar,
		delta,
		is_on_floor(),
		accel,
		accel * movement.reverse_gain,
		top_speed / movement.braking_time,
		movement.air_control,
		crouching
	)
	_tick_dismount_exception(delta)
	if state != EXPLORE:
		planar = Vector2.ZERO
	if _action_state != &"mounting_ball" and _action_state != &"riding_ball" and _action_state != &"mounted_prop":
		velocity.x = planar.x
		velocity.z = planar.y
	var on_floor_pre := is_on_floor()
	if not on_floor_pre:
		_pre_land_vy = velocity.y

	var jump_key_now := Input.is_action_pressed("jump")
	if not (effective_controls and state == EXPLORE):
		if _input_buf != null:
			_input_buf.clear(&"jump")

	if _action_state == &"mounting_ball" or _action_state == &"riding_ball" or _action_state == &"mounted_prop":
		pass
	elif on_floor_pre and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		var grav_scale := InputBuf.compute_jump_gravity_scale(
			velocity.y,
			jump_key_now,
			movement.jump_rise_gravity_mult,
			movement.jump_fall_gravity_mult,
			movement.jump_low_gravity_mult
		)
		velocity.y -= gravity * grav_scale * delta

	var jump_buffered := _input_buf != null and _input_buf.has_buffered(&"jump")
	var coyote_ready := _input_buf != null and _input_buf.can_coyote_jump()
	var dismounted_this_frame := false
	var mounted_jump_pressed := false
	var stepped := false
	if _action_state == &"mounted_prop" and effective_controls and state == EXPLORE and jump_buffered:
		mounted_jump_pressed = true
		_clear_jump_state()
		jump_buffered = false
	elif _action_state == &"riding_ball" and effective_controls and state == EXPLORE and jump_buffered:
		dismount_ball(wish, true)
		dismounted_this_frame = true
		_clear_jump_state()
		jump_buffered = false

	var swimming: bool = is_instance_valid(water_volume) and water_volume.can_jump(self)
	var can_jump := (not dismounted_this_frame) and _dismount_jump_lock_timer <= 0.0 and effective_controls and state == EXPLORE and _stand_t >= 1.0 and _action_state != &"climbing" and _action_state != &"mounting_ball" and _action_state != &"riding_ball" and _action_state != &"mounted_prop" and (on_floor_pre or swimming or coyote_ready)
	if can_jump and not swimming and jump_buffered:
		if try_mount_ball():
			_clear_jump_state()
			jump_buffered = false
			can_jump = false
		elif allow_controller_actions and _try_start_ledge_climb(false):
			_clear_jump_state()
			jump_buffered = false
			can_jump = false
	# Mid-air ledge mantle: only when pressing/holding Jump (Space) during a jump, never when walking off an edge
	if effective_controls and state == EXPLORE and allow_controller_actions and _stand_t >= 1.0 and _action_state == &"" and not on_floor_pre and not swimming:
		var wants_air_mantle := jump_buffered or (jump_key_now and velocity.y < jump_velocity * 0.72 and velocity.y > -2.5)
		if wants_air_mantle and _try_start_ledge_climb(true):
			_clear_jump_state()
			jump_buffered = false
			can_jump = false
	if can_jump and jump_buffered:
		var blocked_overhead := crouching and not _can_stand_up()
		if not blocked_overhead:
			if crouching:
				set_crouching(false)
			velocity.y = jump_velocity
			jumped_with = _held_prop_id
			jump_takeoff_y = global_position.y
			if is_instance_valid(water_volume):
				water_volume.takeoff(self, wish)
			floor_snap_length = 0.0
			if _stair_stepper != null:
				_stair_stepper.reset(false)
			_clear_jump_state()
			if _char_anim != null and _char_anim.has_clip(&"jump_start"):
				_char_anim.play_gesture(&"jump_start", 0.24, 1.15)

	if is_instance_valid(field_tool) and effective_controls and state == EXPLORE and _action_state == &"":
		field_tool.assist_motion(wish, delta)
	if velocity.y > 0.05:
		floor_snap_length = 0.0

	var pre_pos := global_position
	var real_planar_v := Vector3.ZERO
	if _action_state == &"mounted_prop":
		real_planar_v = _tick_mounted_interactive_prop(raw_move_axes, mounted_jump_pressed, raw_shift_held, delta, pre_pos)
	elif _action_state == &"mounting_ball":
		if not is_instance_valid(riding_ball) or riding_ball.freeze:
			_clear_ball_ride()
		else:
			_mount_t = minf(_mount_t + delta / maxf(_mount_dur, 0.05), 1.0)
			var br := _get_ball_radius(riding_ball)
			var target_top := riding_ball.global_position + Vector3.UP * (br + movement.ride_foot_clearance)
			var txz := smoothstep(0.0, 1.0, _mount_t)
			var arc_h := sin(_mount_t * PI) * maxf(0.32, br * 0.55)
			global_position = _mount_from.lerp(target_top, txz) + Vector3.UP * arc_h
			velocity = Vector3.ZERO
			var to_ball := Vector2(target_top.x - _mount_from.x, target_top.z - _mount_from.z)
			if to_ball.length_squared() > 0.001:
				body_yaw = _turn_toward(body_yaw, atan2(-to_ball.x, -to_ball.y), deg_to_rad(movement.turn_rate) * delta)
			var disp := (global_position - pre_pos) / maxf(delta, 1e-4)
			real_planar_v = Vector3(disp.x, 0.0, disp.z)
			if _mount_t >= 1.0:
				_action_state = &"riding_ball"
				global_position = target_top
				var init_bv := Vector3(riding_ball.linear_velocity.x, 0.0, riding_ball.linear_velocity.z)
				velocity = init_bv
				_ride_prev_ball_vel = init_bv
				_ride_balance_vel = Vector3.ZERO
				_ride_steer_dir = init_bv.normalized() if init_bv.length_squared() > 0.01 else Vector3(-sin(body_yaw), 0.0, -cos(body_yaw))
	elif _action_state == &"riding_ball":
		if not is_instance_valid(riding_ball) or riding_ball.freeze or state != EXPLORE:
			dismount_ball(Vector3.ZERO)
		else:
			var br := _get_ball_radius(riding_ball)
			var ride_prof := _get_ball_ride_profile(riding_ball)
			var is_single_axis := bool(ride_prof.get("single_axis", false))
			var ref_max_speed := maxf(float(ride_prof.get("sprint_speed", 5.8)), 1.0)
			var pre_ball_v := Vector3(riding_ball.linear_velocity.x, 0.0, riding_ball.linear_velocity.z)
			var pre_speed := pre_ball_v.length()
			var speed_ratio := clampf(pre_speed / ref_max_speed, 0.0, 1.0)
			var wish_horiz := Vector3(wish.x, 0.0, wish.z)
			var effective_wish := wish_horiz
			if not is_single_axis:
				if wish_horiz.length_squared() > 0.0001:
					var wish_n := wish_horiz.normalized()
					if _ride_steer_dir.length_squared() < 0.0001:
						_ride_steer_dir = pre_ball_v.normalized() if pre_speed > 0.35 else wish_n
					# Wider turning radius at higher speeds for authentic momentum carving while staying easy to control.
					var steer_rate := lerpf(movement.ride_steer_rate_low, movement.ride_steer_rate_high, speed_ratio * speed_ratio)
					var cur_yaw := atan2(-_ride_steer_dir.x, -_ride_steer_dir.z)
					var want_yaw := atan2(-wish_n.x, -wish_n.z)
					var next_yaw := _turn_toward(cur_yaw, want_yaw, steer_rate * delta)
					_ride_steer_dir = Vector3(-sin(next_yaw), 0.0, -cos(next_yaw))
					effective_wish = _ride_steer_dir * minf(wish_horiz.length(), 1.0)
				else:
					_ride_steer_dir = pre_ball_v.normalized() if pre_speed > 0.25 else Vector3.ZERO
			if riding_ball.has_method("apply_pedal_drive"):
				riding_ball.call("apply_pedal_drive", effective_wish, sprinting, delta)
			var ball_v := Vector3(riding_ball.linear_velocity.x, 0.0, riding_ball.linear_velocity.z)
			# Mild high-speed lateral drift retention (omni-balls only) + angular velocity sync to match drift trajectory.
			var safe_r := maxf(br, 0.05)
			if not is_single_axis and effective_wish.length_squared() > 0.0001 and speed_ratio > 0.25:
				var ew_n := effective_wish.normalized()
				var pre_lat := pre_ball_v - ew_n * pre_ball_v.dot(ew_n)
				var post_lat := ball_v - ew_n * ball_v.dot(ew_n)
				var drift_blend := movement.ride_drift_retain * speed_ratio
				var blended_lat := post_lat.lerp(pre_lat, drift_blend)
				ball_v = ew_n * ball_v.dot(ew_n) + blended_lat
				riding_ball.linear_velocity = Vector3(ball_v.x, riding_ball.linear_velocity.y, ball_v.z)
				var omega_drift := Vector3(ball_v.z / safe_r, riding_ball.angular_velocity.y, -ball_v.x / safe_r)
				riding_ball.angular_velocity = riding_ball.angular_velocity.lerp(omega_drift, Feel.exp_damp(14.0, delta))
			# Slope gravity feedforward: brisk downhill momentum & tactile uphill resistance (reuses _ray_query, zero alloc).
			var slope_pitch_bias := 0.0
			if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
				_ride_ray_exclude.clear()
				_ride_ray_exclude.append(get_rid())
				_ride_ray_exclude.append(riding_ball.get_rid())
				_ray_query.from = riding_ball.global_position
				_ray_query.to = riding_ball.global_position + Vector3.DOWN * (br + 0.18)
				_ray_query.collision_mask = collision_mask
				_ray_query.exclude = _ride_ray_exclude
				if get_world_3d().direct_space_state.intersect_ray_into(_ray_query, _ray_result):
					var floor_n := _ray_result.normal.normalized()
					if floor_n.y > 0.55 and floor_n.y < 0.996:
						var slope_g := Vector3.DOWN - floor_n * Vector3.DOWN.dot(floor_n)
						var slope_horiz := Vector3(slope_g.x, 0.0, slope_g.z)
						if slope_horiz.length_squared() > 0.0016:
							var feed_gain := movement.ride_slope_gravity_feed * (0.68 if is_single_axis else 1.0)
							ball_v += slope_horiz * (feed_gain * delta)
							var slope_cap := ref_max_speed * 1.18
							if ball_v.length() > slope_cap:
								ball_v = ball_v.normalized() * slope_cap
							riding_ball.linear_velocity = Vector3(ball_v.x, riding_ball.linear_velocity.y, ball_v.z)
							if not is_single_axis:
								var omega_slope := Vector3(ball_v.z / safe_r, riding_ball.angular_velocity.y, -ball_v.x / safe_r)
								riding_ball.angular_velocity = riding_ball.angular_velocity.lerp(omega_slope, Feel.exp_damp(12.0, delta))
							var body_fwd := Vector3(-sin(body_yaw), 0.0, -cos(body_yaw))
							slope_pitch_bias = clampf(slope_horiz.dot(body_fwd) * 0.14, -0.045, 0.045)
			# Hard-brake lean-back detection when opposing current ball travel direction at speed.
			var brake_intensity := 0.0
			if pre_speed > 1.2 and wish_horiz.length_squared() > 0.04:
				var brake_dot := pre_ball_v.normalized().dot(wish_horiz.normalized())
				if brake_dot < -0.35:
					brake_intensity = clampf((-brake_dot - 0.35) / 0.65, 0.0, 1.0) * speed_ratio
			# Center-of-gravity inertia + auto-stabilizing spring offset (always self-centers, never throws player off).
			var raw_accel := (ball_v - _ride_prev_ball_vel) / maxf(delta, 1e-4)
			_ride_prev_ball_vel = ball_v
			var clamped_accel := raw_accel.limit_length(16.0)
			var bal_wish_scale := 0.032 if is_single_axis else 0.055
			var bal_accel_scale := 0.0038 if is_single_axis else 0.0065
			var want_bal := effective_wish * (bal_wish_scale * br) - clamped_accel * (bal_accel_scale * br)
			var max_bal := (0.075 if is_single_axis else 0.13) * br
			if want_bal.length() > max_bal:
				want_bal = want_bal.normalized() * max_bal
			var spring_a := (want_bal - _ride_balance_offset) * movement.ride_balance_stiffness - _ride_balance_vel * movement.ride_balance_damping
			_ride_balance_vel += spring_a * delta
			_ride_balance_offset += _ride_balance_vel * delta
			if _ride_balance_offset.length() > max_bal:
				_ride_balance_offset = _ride_balance_offset.normalized() * max_bal
				_ride_balance_vel *= 0.4
			# Compute subtle body pitch/roll lean in facing-local space (includes slope & hard-brake lean-back).
			var inv_body := Basis(Vector3.UP, body_yaw).inverse()
			var local_accel := inv_body * clamped_accel
			var local_wish := inv_body * effective_wish
			var max_pitch := deg_to_rad(movement.ride_lean_max_pitch) * (0.64 if is_single_axis else 1.0)
			var max_roll := deg_to_rad(movement.ride_lean_max_roll) * (0.44 if is_single_axis else 1.0)
			var brake_pitch := deg_to_rad(movement.ride_brake_lean_pitch) * brake_intensity * (0.7 if is_single_axis else 1.0)
			var target_pitch := clampf(-local_wish.z * 0.065 + local_accel.z * 0.012 + brake_pitch + slope_pitch_bias, -max_pitch, max_pitch)
			var target_roll := clampf((-local_accel.x * 0.018 - local_wish.x * 0.055) * (0.5 if is_single_axis else 1.0), -max_roll, max_roll)
			var lean_k := Feel.exp_damp(9.0, delta)
			_ride_lean_pitch = lerpf(_ride_lean_pitch, target_pitch, lean_k)
			_ride_lean_roll = lerpf(_ride_lean_roll, target_roll, lean_k)

			var target_pos := riding_ball.global_position + Vector3.UP * (br + movement.ride_foot_clearance) + _ride_balance_offset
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
			floor_snap_length = movement.floor_snap_default
			apply_floor_snap()
	elif _stand_t < 1.0:
		_stand_t = minf(_stand_t + delta / movement.stand_in, 1.0)
		var k := 1.0 - pow(1.0 - _stand_t, 3.0)
		global_position = _stand_from.lerp(_stand_to, k)
		body_yaw = lerp_angle(body_yaw, _stand_yaw, k)
		var disp := (global_position - pre_pos) / maxf(delta, 1e-4)
		real_planar_v = Vector3(disp.x, 0.0, disp.z)
	else:
		if not dismounted_this_frame:
			_probe_push_target(wish, speed, delta)
			_apply_coupled_push(wish, speed, delta)
		var stair := _stair_stepper.move_with_stairs(self, delta, Vector3(velocity.x, 0.0, velocity.z))
		stepped = stair.stepped_up or stair.stepped_down
		var rv := get_real_velocity()
		real_planar_v = Vector3(rv.x, 0.0, rv.z)
		if stepped:
			# move_and_slide reports the blocked wall speed before the step correction.
			real_planar_v = (global_position - pre_pos).slide(Vector3.UP) / maxf(delta, 0.0001)
		if state == EXPLORE and _action_state == &"" and not stepped and not is_on_floor() and velocity.y <= 0.2:
			_try_airborne_mount_ball()

	if is_instance_valid(water_volume):
		water_volume.after_motion(self, wish, delta)
	var grounded_now := stepped or is_on_floor() or _action_state == &"riding_ball"
	if grounded_now:
		jumped_with = 0
		jump_takeoff_y = global_position.y
		_airborne_time = 0.0
	else:
		_airborne_time += delta
	if grounded_now and velocity.y <= 0.05:
		floor_snap_length = movement.floor_snap_default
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
		_clear_jump_state()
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
	if _action_state != &"climbing" and _action_state != &"mounting_ball" and _action_state != &"mounted_prop" and state == EXPLORE:
		if water_release_ready() or (_throw_held and _throw_charge_time >= carry_feel.throw_quick_threshold):
			body_yaw = _turn_toward(body_yaw, yaw, deg_to_rad(movement.turn_rate) * delta)
		elif wish_input.length() > 0.05:
			var want := atan2(-wish_input.x, -wish_input.y)
			body_yaw = _turn_toward(body_yaw, want, deg_to_rad(movement.turn_rate) * delta)
		elif vel_planar.length() > 0.15:
			var want := atan2(-vel_planar.x, -vel_planar.y)
			body_yaw = _turn_toward(body_yaw, want, deg_to_rad(movement.turn_rate) * delta)
		elif lantern_read > 0.5 or view == VIEW_FIRST or is_instance_valid(field_tool):
			body_yaw = _turn_toward(body_yaw, yaw, deg_to_rad(movement.turn_rate) * delta)
	if _action_state != &"riding_ball":
		var reset_k := Feel.exp_damp(12.0, delta)
		_ride_lean_pitch = lerpf(_ride_lean_pitch, 0.0, reset_k)
		_ride_lean_roll = lerpf(_ride_lean_roll, 0.0, reset_k)
		if absf(_ride_lean_pitch) < 0.0005:
			_ride_lean_pitch = 0.0
		if absf(_ride_lean_roll) < 0.0005:
			_ride_lean_roll = 0.0
	facing.rotation = Vector3(_ride_lean_pitch, body_yaw, _ride_lean_roll)
	if is_diving():
		facing.rotation.x = -water_volume.dive_lean(self) * (0.24 if is_carrying_two_handed() else 0.39)

	var gliding: bool = (not grounded_now and not swimming and state == EXPLORE and _action_state == &""
		and is_instance_valid(field_tool) and field_tool.has_method("is_gliding") and field_tool.is_gliding())
	var immersed: bool = is_instance_valid(water_volume) and water_volume.swimming(self)
	if _carry_hands != null:
		_carry_hands.gliding = gliding
		if is_instance_valid(field_tool) and field_tool.has_method("unfurl_pose"):
			var turn: float = field_tool.unfurl_pose()
			facing.rotation.y += turn*0.38
			facing.rotation.z -= turn*0.105
		_carry_hands.swim(immersed, _real_planar_speed, delta)
	if immersed and not is_instance_valid(field_tool) and not is_carrying_two_handed():
		facing.rotation.x = -smoothstep(0.0, 3.8, _real_planar_speed) * 0.32
	if _char_anim != null:
		var anim_speed := 0.0 if gliding or immersed or is_mounted_on_prop() else _real_planar_speed
		if _action_state == &"riding_ball" and is_instance_valid(riding_ball):
			var ride_prof := _get_ball_ride_profile(riding_ball)
			anim_speed = minf(_real_planar_speed * float(ride_prof.get("pedal_anim_scale", 1.0)), movement.sprint_speed * 1.15)
		_char_anim.drive_locomotion(anim_speed, delta)
		_drive_controller_action_poses(grounded_now or swimming or gliding)
		if gaze_lowered and state == EXPLORE:
			var fwd := Vector3(-sin(body_yaw), 0.0, -cos(body_yaw))
			_char_anim.set_look_target(global_position + fwd * 2.2 + Vector3.UP * 0.15)
	if _pose_driver != null:
		var gait_phase := _char_anim.stride_phase() if _char_anim != null else -1.0
		_pose_driver.update_motion(Vector3.ZERO if gliding else real_planar_v, body_yaw, grounded_now, _crouch_t, delta, gait_phase)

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
			_cancel_throw_charge()
			_action_state = &"sliding"
			_action_timer = movement.slide_duration
			_slide_dir = fwd
			crouching = true
			_crouch_desired = false
			_char_anim.play_gesture(&"slide_start", 0.22, 1.15)
			return true
		&"roll":
			if not _char_anim.has_clip(&"roll"):
				return false
			_cancel_throw_charge()
			_action_state = &"rolling"
			_action_timer = movement.roll_duration
			_roll_dir = fwd
			_char_anim.play_gesture(&"roll", movement.roll_duration, 1.15)
			return true
		&"climb_up":
			if _try_start_ledge_climb(not is_on_floor()):
				return true
			if not _char_anim.has_clip(&"climb_up"):
				return false
			_cancel_throw_charge()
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
				_cancel_throw_charge()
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
				_cancel_throw_charge()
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
	if is_mounted_on_prop():
		var pose := &"sit"
		if mounted_prop.has_method("begin_climb"):
			# The rung solver controls limbs. A one-shot mantle would freeze at its last frame.
			_char_anim.clear_pose()
			return
		elif mounted_prop.has_method("is_being_pushed"):
			pose = &"push" if mounted_prop.is_being_pushed() else &"idle"
		if _char_anim.has_clip(pose):
			var pace := clampf(_real_planar_speed / 1.55, 0.0, 1.55) if pose == &"push" else 1.0
			_char_anim.set_pose(pose, pace)
		return
	# Active controller state machine loops (slide_loop, sit, push, repair, talk, death)
	if _action_state == &"" and _push_grace_timer > 0.0 and is_instance_valid(_push_target) and grounded_now and not is_carrying_two_handed():
		if _char_anim.has_clip(&"push"):
			_char_anim.set_pose(&"push", clampf(_real_planar_speed, 0.65, 1.3))
			return
	elif cur_pose == &"push" and _action_state == &"":
		_char_anim.clear_pose()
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
	# Lantern / carry locomotion overrides (allow sprint to use BlendSpace1D; belt-mounted lantern frees hands)
	if state == EXPLORE and ((_lantern_is_carried() and not is_lantern_belt_mounted()) or is_instance_valid(held_two_handed)) and not sprinting:
		if _real_planar_speed > 0.15 and _char_anim.has_clip(&"walk_carry"):
			var walk_ref := two_speed_slow_walk if two_speed_mode else movement.walk_speed
			_char_anim.set_pose(&"walk_carry", clampf(_real_planar_speed / maxf(walk_ref, 0.2), 0.75, 1.35))
			return
		elif _real_planar_speed <= 0.15 and _char_anim.has_clip(&"idle_lantern"):
			_char_anim.set_pose(&"idle_lantern")
			return
	# Formal slow walk (Alt + WASD)
	# The detective's slow walk is already a synchronized locomotion point.
	if _formal_walk and not _char_anim.has_stride_curve() and state == EXPLORE and _real_planar_speed > 0.12 and _char_anim.has_clip(&"walk_formal"):
		_char_anim.set_pose(&"walk_formal", clampf(_real_planar_speed / (movement.walk_speed * 0.65), 0.7, 1.25))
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
		and not is_lantern_belt_mounted() and not is_carrying_two_handed() and not is_mounted_on_prop()
		and not is_instance_valid(field_tool) and _throw_cancel_grace <= 0.0 and controls and not _has_active_modal() and InputRouter.lantern_inspect_pressed()) else 0.0
	lantern_read = move_toward(lantern_read, read_target, delta / 0.25)
	_crouch_t = move_toward(_crouch_t, 1.0 if (crouching and state == EXPLORE) else 0.0, delta / movement.crouch_blend)
	var ride_h_target := 0.0
	var ride_arm_target := 0.0
	if state == EXPLORE and is_instance_valid(riding_ball) and (_action_state == &"riding_ball" or _action_state == &"mounting_ball"):
		var rprof := _get_ball_ride_profile(riding_ball)
		ride_h_target = float(rprof.get("cam_height_bonus", 0.0))
		ride_arm_target = float(rprof.get("cam_arm_bonus", 0.0))
	var ride_k := Feel.exp_damp(8.0, delta)
	_ride_cam_height_bonus = lerpf(_ride_cam_height_bonus, ride_h_target, ride_k)
	_ride_cam_arm_bonus = lerpf(_ride_cam_arm_bonus, ride_arm_target, ride_k)
	var prop_fov_target := 0.0
	var prop_arm_target := carry_feel.camera_pullback if is_carrying_two_handed() else 0.0
	if state == EXPLORE and is_mounted_on_prop():
		if mounted_prop.has_method("get_seat_tangential_velocity"):
			var seat_v: Variant = mounted_prop.call("get_seat_tangential_velocity")
			if seat_v is Vector3 and (seat_v as Vector3).is_finite():
				var swing_f := clampf(((seat_v as Vector3).length() - 1.5) / 6.5, 0.0, 1.0)
				prop_fov_target = 4.5 * swing_f
				prop_arm_target = 0.6 + 0.28 * swing_f
		elif mounted_prop.has_method("begin_climb"):
			prop_arm_target = 0.72
		elif mounted_prop.has_method("get_seat_angular_velocity"):
			var spin_raw := float(mounted_prop.call("get_seat_angular_velocity"))
			if is_finite(spin_raw):
				var spin_f := clampf((absf(spin_raw) - 1.5) / 7.0, 0.0, 1.0)
				prop_fov_target = 2.2 * spin_f
				prop_arm_target = 0.85 + 0.18 * spin_f
		elif mounted_prop is RigidBody3D:
			var cart_v := (mounted_prop as RigidBody3D).linear_velocity
			if cart_v.is_finite():
				var cart_f := clampf((cart_v.length() - 1.0) / 5.5, 0.0, 1.0)
				prop_fov_target = 2.6 * cart_f
				prop_arm_target = 0.22 * cart_f
				if mounted_prop.has_method("is_being_pushed") and mounted_prop.is_being_pushed():
					prop_arm_target += 1.10
	elif _carry_hands != null and _carry_hands.gliding:
		prop_arm_target = 1.65
	elif is_diving():
		prop_arm_target += 1.15
		prop_fov_target = 2.5 + 4.0 * smoothstep(1.0, 10.0, -velocity.y)
	elif is_instance_valid(water_volume) and water_volume.floating_with_cargo(self):
		prop_arm_target += 0.48
	var prop_cam_k := Feel.exp_damp(7.5, delta)
	_prop_cam_fov_bonus = lerpf(_prop_cam_fov_bonus, prop_fov_target, prop_cam_k)
	_prop_cam_arm_bonus = lerpf(_prop_cam_arm_bonus, prop_arm_target, prop_cam_k)
	if prop_fov_target <= 0.0 and absf(_prop_cam_fov_bonus) < 0.005:
		_prop_cam_fov_bonus = 0.0
	if prop_arm_target <= 0.0 and absf(_prop_cam_arm_bonus) < 0.002:
		_prop_cam_arm_bonus = 0.0
	if _throw_release_kick > 0.0:
		_throw_release_kick = lerpf(_throw_release_kick, 0.0, Feel.exp_damp(14.0, delta))
		if _throw_release_kick < 0.005:
			_throw_release_kick = 0.0
	var sprint_fov_target := 1.0 if (sprinting and state == EXPLORE) else 0.0
	_sprint_fov_t = lerpf(_sprint_fov_t, sprint_fov_target, Feel.exp_damp(9.0, delta))
	if sprint_fov_target <= 0.0 and _sprint_fov_t < 0.001:
		_sprint_fov_t = 0.0
	var throw_fov_target := 0.0
	if _throw_held and not _throw_cancelled and _throw_charge_time >= carry_feel.throw_quick_threshold and state == EXPLORE and _throw_state_allowed():
		throw_fov_target = clampf((_throw_charge_time - carry_feel.throw_quick_threshold) / maxf(carry_feel.full_charge - carry_feel.throw_quick_threshold, 0.01), 0.0, 1.0)
	_throw_aim_fov_t = lerpf(_throw_aim_fov_t, throw_fov_target, Feel.exp_damp(10.0 if throw_fov_target > _throw_aim_fov_t else 12.0, delta))
	if throw_fov_target <= 0.0 and _throw_aim_fov_t < 0.001:
		_throw_aim_fov_t = 0.0
	if _carry_hands != null and is_carrying_two_handed():
		_carry_hands.set_two_handed_throw_feedback(_throw_aim_fov_t, _real_planar_speed)

	if _stair_stepper != null:
		facing.position = Vector3.UP * _stair_stepper.decay_visual_offset(delta, movement.stair_decay)
		if is_diving():
			# Pitch at the pelvis so leaning does not fling the rigidly held cargo.
			var pivot := Vector3.UP * 0.88
			facing.position += pivot - facing.basis * pivot
		if is_mounted_on_prop() and mounted_prop.has_method("begin_climb"):
			facing.rotation.x = mounted_prop.get_climb_tilt_rad() - PI * 0.5
			facing.position += facing.basis * Vector3(0, -0.14, -0.035)
		if is_mounted_on_prop() and (mounted_prop.has_method("get_rider_forward") or mounted_prop.has_method("apply_sit_scoot_input")):
			# Whitebox sit clip is authored at the feet. Align its pelvis to the seat.
			facing.position += facing.basis * Vector3(0, -0.44, -0.26)

	_mouse_look_idle_time += delta
	if _feedback != null:
		_feedback.step(delta)
	if state == EXPLORE and is_on_floor():
		if _real_planar_speed > 0.15:
			var base_walk := two_speed_slow_walk if two_speed_mode else movement.walk_speed
			var base_run := two_speed_run if two_speed_mode else movement.sprint_speed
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
	var carrying_ladder := is_carrying_two_handed() and held_two_handed.has_method("get_folded_length")
	var camera_side := -shoulder_sign if carrying_ladder or (is_instance_valid(field_tool) and field_tool.wrist_mounted) else shoulder_sign
	_shoulder = move_toward(_shoulder, camera_side, delta * 2.0 / camera_feel.shoulder_swap_time)
	var carrying := is_carrying_two_handed() and not is_mounted_on_prop()
	_carry_shoulder = lerpf(_carry_shoulder, 0.34 if carrying else 0.0, Feel.exp_damp(8.0, delta))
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
	_update_throw_arc_visual()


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
			return camera_feel.table_fov
		EXAMINE:
			return camera_feel.examine_fov
	var sprint_kick := camera_feel.sprint_fov_boost * _sprint_fov_t
	var throw_aim_fov := carry_feel.throw_aim_fov_delta * _throw_aim_fov_t + _throw_release_kick * 2.2
	var vent_fov_boost := 8.0 * _crouch_t * tight
	var fb_fov := _feedback.fov_offset if _feedback != null else 0.0
	if view == VIEW_FIRST:
		return camera_feel.fp_fov + sprint_kick + throw_aim_fov + _prop_cam_fov_bonus + vent_fov_boost + fb_fov
	var base_ots := ots_fov_override if ots_fov_override > 0.0 else camera_feel.ots_fov
	return lerpf(base_ots + sprint_kick + throw_aim_fov + _prop_cam_fov_bonus + vent_fov_boost + fb_fov, camera_feel.lantern_read_fov, _ease(lantern_read))


func _focus_with_parallax() -> Transform3D:
	var b := _focus_xform.basis
	b = Basis(Vector3.UP, _parallax.x) * b
	b = b * Basis(Vector3.RIGHT, _parallax.y)
	return Transform3D(b.orthonormalized(), _focus_xform.origin)


# Use the same shoulder and pivot offsets for collision probes and rendering.
func _mounted_camera_offset(side: float) -> Vector2:
	if is_mounted_on_prop():
		if mounted_prop.has_method("get_rider_forward"):
			return Vector2(0.0, -0.55)
		if mounted_prop.has_method("apply_sit_scoot_input"):
			return Vector2(side * 0.65, -0.84)
		if mounted_prop.has_method("begin_climb"):
			return Vector2(side * 0.3, -0.55)
		if mounted_prop.has_method("is_being_pushed") and mounted_prop.is_being_pushed():
			return Vector2(side + 0.32 * _shoulder, 0.46)
	return Vector2(side, 0.0)


## Run shoulder-camera physics ray/sphere probes safely inside _physics_process() and cache
## normalized clearance fractions for _explore_target() during _process().
func _update_camera_physics_probes() -> void:
	if not is_inside_tree() or state != EXPLORE or view == VIEW_FIRST:
		return
	var anchor := global_position
	var stair_y := _stair_stepper.visual_y_offset if _stair_stepper != null else 0.0
	var land_dip := -_feedback.landing_dip if _feedback != null else 0.0
	var shake_rot := _feedback.shake_rotation_rad if _feedback != null else Vector3.ZERO
	var shake_off := (_feedback.shake_offset + _feedback.punch_offset) if _feedback != null else Vector3.ZERO
	var roll_off := _feedback.horizon_roll_rad if _feedback != null else 0.0
	var stride_bob := _get_stride_camera_breath()
	var look_basis := Basis.from_euler(Vector3(pitch + shake_rot.x, yaw + shake_rot.y, shake_rot.z + roll_off))
	var ph := (pivot_height_override if pivot_height_override > 0.0 else camera_feel.pivot_height) - 0.50 * _crouch_t + _ride_cam_height_bonus
	var pivot := anchor + Vector3.UP * (ph + stair_y + land_dip + stride_bob)
	_cached_tight_target = _tight_target(pivot)
	var sx := shoulder_x_override if shoulder_x_override >= 0.0 else camera_feel.shoulder + _carry_shoulder
	var side := lerpf(sx, minf(sx, camera_feel.tight_shoulder), tight) * _shoulder * lerpf(1.0, 0.55, _crouch_t)
	var offset := _mounted_camera_offset(side)
	side = offset.x
	pivot.y += offset.y
	var al := (arm_length_override if arm_length_override > 0.0 else camera_feel.arm) + _ride_cam_arm_bonus + _prop_cam_arm_bonus - _throw_release_kick * 0.08
	var want_arm := lerpf(al, minf(al, camera_feel.tight_arm), tight)
	if _crouch_t > 0.15:
		want_arm = lerpf(want_arm, minf(want_arm, 0.76), _crouch_t)
	want_arm = maxf(want_arm * _pitch_arm_scale_smooth, minf(want_arm, camera_feel.arm_min_safe))
	var right := look_basis.x
	var back := look_basis.z
	var raw_shoulder := pivot + right * side
	var side_free_target := _sweep(pivot, raw_shoulder)
	if side_free_target < 0.99:
		side_free_target = maxf(0.0, side_free_target - 0.18)
	var probe_shoulder := pivot + (raw_shoulder - pivot) * side_free_target
	var offset_free := _sweep(probe_shoulder, probe_shoulder + back * want_arm) * want_arm
	if offset_free < camera_feel.arm_min_safe and side_free_target > 0.15:
		var center_free := _sweep(pivot, pivot + back * want_arm) * want_arm
		if center_free > offset_free + 0.12:
			var tuck_ratio := clampf((center_free - offset_free) / 0.35, 0.0, 1.0)
			side_free_target *= (1.0 - 0.85 * tuck_ratio)
	_cached_side_free_target = side_free_target
	var shoulder := pivot + (raw_shoulder - pivot) * minf(_side_free_smooth, side_free_target)
	_cached_arm_free_frac = _sweep(shoulder, shoulder + back * want_arm)
	var free := _cached_arm_free_frac * want_arm
	var tight_margin := lerpf(0.02, camera_feel.arm_margin, clampf((free - 0.35) / 0.50, 0.0, 1.0))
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
	var shake_off := (_feedback.shake_offset + _feedback.punch_offset) if _feedback != null else Vector3.ZERO
	var roll_off := _feedback.horizon_roll_rad if _feedback != null else 0.0
	var stride_bob := _get_stride_camera_breath()
	var look_basis := Basis.from_euler(Vector3(pitch + shake_rot.x, yaw + shake_rot.y, shake_rot.z + roll_off))
	if view == VIEW_FIRST:
		return Transform3D(
			look_basis,
			anchor + Vector3.UP * (camera_feel.eye_height - 0.42 * _crouch_t + stair_y + land_dip + stride_bob) + look_basis * shake_off
		)
	var ph := (pivot_height_override if pivot_height_override > 0.0 else camera_feel.pivot_height) - 0.50 * _crouch_t + _ride_cam_height_bonus
	var pivot := anchor + Vector3.UP * (ph + stair_y + land_dip + stride_bob)
	var in_physics := Engine.is_in_physics_frame()
	var tight_want := _tight_target(pivot) if in_physics else _cached_tight_target
	tight = lerpf(tight, tight_want, Feel.exp_damp(6.0, delta)) if delta > 0.0 else tight_want
	var sx := shoulder_x_override if shoulder_x_override >= 0.0 else camera_feel.shoulder + _carry_shoulder
	var side := lerpf(sx, minf(sx, camera_feel.tight_shoulder), tight) * _shoulder * lerpf(1.0, 0.55, _crouch_t)
	var offset := _mounted_camera_offset(side)
	side = offset.x
	pivot.y += offset.y
	var pitch_scale_target := _pitch_arm_scale()
	_pitch_arm_scale_smooth = lerpf(_pitch_arm_scale_smooth, pitch_scale_target, Feel.exp_damp(10.0, delta)) if delta > 0.0 else pitch_scale_target
	var al := (arm_length_override if arm_length_override > 0.0 else camera_feel.arm) + _ride_cam_arm_bonus + _prop_cam_arm_bonus - _throw_release_kick * 0.08
	var want_arm := lerpf(al, minf(al, camera_feel.tight_arm), tight)
	if _crouch_t > 0.15:
		want_arm = lerpf(want_arm, minf(want_arm, 0.76), _crouch_t)
	want_arm = maxf(want_arm * _pitch_arm_scale_smooth, minf(want_arm, camera_feel.arm_min_safe))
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
		if offset_free < camera_feel.arm_min_safe and side_free_target > 0.15:
			var center_free := _sweep(pivot, pivot + back * want_arm) * want_arm
			if center_free > offset_free + 0.12:
				var tuck_ratio := clampf((center_free - offset_free) / 0.35, 0.0, 1.0)
				side_free_target *= (1.0 - 0.85 * tuck_ratio)
	if delta <= 0.0:
		_side_free_smooth = side_free_target
	elif side_free_target < _side_free_smooth:
		_side_free_smooth = minf(lerpf(_side_free_smooth, side_free_target, Feel.exp_damp(camera_feel.lambda_in, delta)), side_free_target)
	else:
		var side_exp := lerpf(_side_free_smooth, side_free_target, Feel.exp_damp(camera_feel.recovery, delta))
		_side_free_smooth = move_toward(_side_free_smooth, side_exp, camera_feel.side_recover_speed * delta)
	var shoulder := pivot + (raw_shoulder - pivot) * _side_free_smooth
	# In tight corridors when moving, gently assist camera yaw toward travel heading only after 0.8s of no mouse input.
	if state == EXPLORE and view == VIEW_SHOULDER and arm < 0.92 and pitch <= deg_to_rad(18.0) and _real_planar_speed > 0.55 and delta > 0.0 and _mouse_look_idle_time >= camera_feel.auto_turn_delay:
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
	# Keep full camera_feel.arm_margin in open/medium spaces and taper smoothly in tight spaces while strictly <= free
	# so 1-2/1-3 anti-yellow-wall clipping is never compromised.
	var tight_margin := lerpf(0.02, camera_feel.arm_margin, clampf((free - 0.35) / 0.50, 0.0, 1.0))
	var safe := maxf(free - tight_margin, minf(free, 0.14))
	if delta <= 0.0:
		arm = safe
	elif safe < arm:
		# Fast in, strictly clamped <= safe: zero wall/ceiling clipping during rapid turns.
		arm = minf(lerpf(arm, safe, Feel.exp_damp(camera_feel.lambda_in, delta)), safe)
	else:
		# Smooth ease-out + linear speed cap when exiting tight spaces to eliminate snap/hard-cut feel.
		var exp_next := lerpf(arm, safe, Feel.exp_damp(camera_feel.recovery, delta))
		arm = move_toward(arm, exp_next, camera_feel.arm_recover_max_speed * delta)
	var cam_pos := shoulder + back * arm + look_basis * shake_off
	# Final direct-line sphere sweep from pivot -> cam_pos: instant compression on obstruction,
	# smooth interpolated recovery when clearing corners/doorframes.
	var direct_free := _sweep(pivot, cam_pos) if in_physics else _cached_direct_free
	var direct_target := maxf(direct_free - 0.04, 0.06) if direct_free < 0.995 else 1.0
	if delta <= 0.0:
		_direct_free_smooth = direct_target
	elif direct_target < _direct_free_smooth:
		if direct_target > 0.72:
			_direct_free_smooth = lerpf(_direct_free_smooth, direct_target, Feel.exp_damp(camera_feel.lambda_in, delta))
		else:
			_direct_free_smooth = direct_target
	else:
		var direct_exp := lerpf(_direct_free_smooth, direct_target, Feel.exp_damp(camera_feel.recovery, delta))
		_direct_free_smooth = move_toward(_direct_free_smooth, direct_exp, camera_feel.direct_recover_speed * delta)
	if _direct_free_smooth < 0.999:
		cam_pos = pivot.lerp(cam_pos, _direct_free_smooth)
	return Transform3D(look_basis, cam_pos)


## Subtle pitch-based arm length compensation to avoid sudden floor/ceiling snaps in tight vertical corridors.
func _pitch_arm_scale() -> float:
	var dz := deg_to_rad(camera_feel.pitch_arm_deadzone_deg)
	if pitch > dz:
		var max_up := maxf(deg_to_rad(camera_feel.ots_pitch_max), dz + 0.05)
		var t := clampf((pitch - dz) / (max_up - dz), 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		return 1.0 - camera_feel.pitch_up_arm_shorten * s
	if pitch < -dz:
		var max_down := maxf(absf(deg_to_rad(camera_feel.ots_pitch_min)), dz + 0.05)
		var t := clampf((-pitch - dz) / (max_down - dz), 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		return 1.0 - camera_feel.pitch_down_arm_shorten * s
	return 1.0


func _lantern_read_target(from: Transform3D) -> Transform3D:
	var flame: Vector3 = held_lantern.focus_point() if held_lantern.has_method("focus_point") else held_lantern.global_position
	var dir := (flame - from.origin)
	var dist := dir.length()
	var eye := from.origin + dir.normalized() * minf(camera_feel.lantern_read_push, maxf(dist - 0.35, 0.0))
	var b := Basis.looking_at(flame - eye, Vector3.UP)
	return Transform3D(b, eye)


## Fraction (0–1) of the segment a→b the camera probe can travel (zero per-frame allocation).
func _sweep(a: Vector3, b: Vector3) -> float:
	if not is_inside_tree() or a.is_equal_approx(b):
		return 1.0
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return 1.0
	_sweep_query.transform = Transform3D(Basis.IDENTITY, a)
	_sweep_query.motion = b - a
	_sweep_query.collision_mask = camera_collision_mask
	_self_exclude.clear()
	_self_exclude.append(get_rid())
	if is_instance_valid(riding_ball):
		_self_exclude.append(riding_ball.get_rid())
	_sweep_query.exclude = _self_exclude
	var hit := world.direct_space_state.cast_motion(_sweep_query)
	return hit[0] if not hit.is_empty() else 1.0


## 1 when the hall is narrower than 1.8 m beside the pivot, 0 in rooms.
func _tight_target(pivot: Vector3) -> float:
	if not is_inside_tree():
		return 0.0
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return 0.0
	var space := world.direct_space_state
	var right := Basis(Vector3.UP, yaw).x
	var total := 0.0
	_ray_query.collision_mask = camera_collision_mask
	_self_exclude.clear()
	_self_exclude.append(get_rid())
	if is_instance_valid(riding_ball):
		_self_exclude.append(riding_ball.get_rid())
	_ray_query.exclude = _self_exclude
	for s in [1.0, -1.0]:
		_ray_query.from = pivot
		_ray_query.to = pivot + right * s * camera_feel.tight_clearance
		total += pivot.distance_to(_ray_result.position) if space.intersect_ray_into(_ray_query, _ray_result) else camera_feel.tight_clearance
	var ceil_probe := camera_feel.tight_clearance * 0.72
	_ray_query.from = pivot
	_ray_query.to = pivot + Vector3.UP * ceil_probe
	var low_ceiling := space.intersect_ray_into(_ray_query, _ray_result)
	return 1.0 if (total < camera_feel.tight_clearance or low_ceiling) else 0.0


func _update_crouch_capsule(delta: float) -> void:
	if _capsule_shape == null or _collision_shape == null:
		return
	var target_h := movement.crouch_capsule_height if (crouching and state == EXPLORE) else movement.capsule_height
	var next_h := move_toward(_capsule_shape.height, target_h, delta * 3.2)
	if not is_equal_approx(next_h, _capsule_shape.height):
		_capsule_shape.height = next_h
		_collision_shape.position.y = next_h * 0.5


func _try_start_ledge_climb(airborne: bool = false) -> bool:
	if not is_inside_tree() or is_carrying_two_handed():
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
	var best_support: RigidBody3D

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
				if wall_col is RigidBody3D:
					if wall_col is Crate and wall_col == _push_target and not airborne:
						var push := -Vector3(_push_normal.x, 0, _push_normal.z).normalized() * _push_speed
						if not wall_col.can_mantle(push):
							continue
					elif not wall_col.has_method("can_mantle") or not wall_col.can_mantle():
						continue
				found_wall = true
				break
		if not found_wall:
			continue
		var support := _ray_result.collider as RigidBody3D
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
		var probe_xz := Vector3(wall_pos.x, global_position.y, wall_pos.z) + into_wall * (movement.capsule_radius + 0.14)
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
			if support != null and support != _ray_result.collider:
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
		best_support = support
		best_into = into_wall
		best_needs_crouch = (matched_clearance == 2)

	if best_dist == INF:
		return false

	# Brake only after the landing and headroom tests succeed.
	if best_support is Crate and best_support == _push_target:
		best_support.linear_velocity = Vector3.UP * best_support.linear_velocity.y
		_push_target = null
		_push_speed = 0.0
		_push_grace_timer = 0.0

	# Smoothly align body toward the ledge face and start 2-phase physical mantle
	_cancel_throw_charge()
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
	_climb_dur = movement.climb_duration
	velocity = Vector3.ZERO
	floor_snap_length = 0.0
	if _char_anim != null and _char_anim.has_clip(&"climb_up"):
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
	var headroom_center_y := movement.crouch_capsule_height + (movement.capsule_height - movement.crouch_capsule_height) * 0.5 + 0.02
	_stand_query.transform = Transform3D(Basis.IDENTITY, feet_pos + Vector3.UP * headroom_center_y)
	_self_exclude.clear()
	_self_exclude.append(get_rid())
	_stand_query.collision_mask = collision_mask
	_stand_query.exclude = _self_exclude
	if not space.intersect_shape(_stand_query, 1).is_empty():
		return false
	# Secondary upward raycast so thin overhead duct ceilings never get missed
	_ray_query.from = feet_pos + Vector3.UP * 0.90
	_ray_query.to = feet_pos + Vector3.UP * (movement.capsule_height + 0.06)
	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = _self_exclude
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
	full_cap.radius = movement.capsule_radius - 0.03
	full_cap.height = movement.capsule_height - 0.08
	q.shape = full_cap
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	# 1. Check standing body first; if blocked by a low ceiling (e.g. 1.32m vent), fall back to crouch clearance (>= 1.15m).
	var clearance_mode := 1
	q.transform = Transform3D(Basis.IDENTITY, target_pos + Vector3.UP * (movement.capsule_height * 0.5 + 0.04))
	if not space.intersect_shape(q, 1).is_empty():
		var crouch_cap := CapsuleShape3D.new()
		crouch_cap.radius = movement.capsule_radius - 0.03
		crouch_cap.height = movement.crouch_capsule_height - 0.11
		q.shape = crouch_cap
		q.transform = Transform3D(Basis.IDENTITY, target_pos + Vector3.UP * ((movement.crouch_capsule_height - 0.03) * 0.5 + 0.01))
		if not space.intersect_shape(q, 1).is_empty():
			return 0
		clearance_mode = 2
	# 2. Verify vertical headroom above current position so an overhang doesn't block lifting up
	var lift_cap := CapsuleShape3D.new()
	lift_cap.radius = movement.capsule_radius - 0.04
	lift_cap.height = maxf(target_pos.y - from_pos.y, 0.5)
	q.shape = lift_cap
	var body_h := movement.crouch_capsule_height - 0.03 if clearance_mode == 2 else movement.capsule_height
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
		return sin(_breath_phase) * camera_feel.idle_bob * _breath_intensity
	var amp := camera_feel.run_bob if sprinting else camera_feel.walk_bob
	var base_walk := two_speed_slow_walk if two_speed_mode else movement.walk_speed
	return sin(_breath_phase) * amp * clampf(_real_planar_speed / maxf(base_walk, 0.2), 0.0, 1.0) * _breath_intensity


func _lantern_is_carried() -> bool:
	if not is_instance_valid(held_lantern):
		return false
	var p := held_lantern.get_parent()
	return p == hand or p == right_hand or (_left_hand_attach != null and p == _left_hand_attach) or (is_instance_valid(belt_lantern_socket) and p == belt_lantern_socket)


## The lantern hand draws 0.18 m in toward the chest when a wall is within 0.35 m of the hand
## (the flame never enters a wall, its light never leaks through).
func _update_hand(delta: float) -> void:
	if not _lantern_is_carried() or is_lantern_belt_mounted():
		return
	var tuck := 0.0
	if is_inside_tree():
		var b := Basis(Vector3.UP, body_yaw)
		var from := global_position + b * Vector3(HAND_REST.x * 0.5, CHEST.y, 0.0)
		var fwd := -b.z
		var side := -b.x
		var world := get_world_3d()
		var space := world.direct_space_state if world != null else null
		if space != null:
			_self_exclude.clear()
			_self_exclude.append(get_rid())
			_ray_query.collision_mask = camera_collision_mask
			_ray_query.exclude = _self_exclude
			var reach := carry_feel.hand_probe + absf(HAND_REST.x) * 0.5
			var diag := (fwd + side).normalized()
			for i in 3:
				var dir := fwd if i == 0 else (diag if i == 1 else side)
				_ray_query.from = from
				_ray_query.to = from + dir * reach
				if space.intersect_ray_into(_ray_query, _ray_result):
					var gap := from.distance_to(_ray_result.position) - absf(HAND_REST.x) * 0.5
					tuck = maxf(tuck, 1.0 - smoothstep(carry_feel.hand_probe - 0.12, carry_feel.hand_probe, gap))
	_hand_tuck = lerpf(_hand_tuck, tuck, Feel.exp_damp(14.0, delta))
	hand.position = HAND_REST + (CHEST - HAND_REST).normalized() * carry_feel.hand_retract * _hand_tuck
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
		a = lerpf(camera_feel.dither_min_alpha, 1.0, clampf((eff_arm - camera_feel.dither_end) / maxf(camera_feel.dither_start - camera_feel.dither_end, 0.001), 0.0, 1.0))
		hide_near = (eff_arm < camera_feel.near_hide_enter) or (_near_hidden and eff_arm < camera_feel.near_hide_exit)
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
	if s != EXPLORE:
		_cancel_throw_charge()
		if is_mounted_on_prop():
			dismount_interactive_prop(Vector3.ZERO)
		if _char_anim != null and gaze_lowered:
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
			_push_grace_timer = movement.push_grace_time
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
	# Approaching a stack with both hands full should not shove its base away.
	var stacking: bool = rb is Crate and held_two_handed is Crate and rb.get_crate_dimension() >= held_two_handed.get_crate_dimension()
	if stacking or rb == held_two_handed or rb == riding_ball or rb.freeze:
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
	return is_instance_valid(riding_ball) and riding_ball.is_inside_tree() and _action_state in [&"mounting_ball", &"riding_ball"]


func get_riding_ball() -> RigidBody3D:
	return riding_ball if is_riding_ball() else null


func try_mount_ball(target_ball: RigidBody3D = null) -> bool:
	if not is_inside_tree() or state != EXPLORE:
		return false
	if is_instance_valid(held_two_handed) or is_mounted_on_prop():
		return false
	if _action_state in [&"climbing", &"mounting_ball", &"riding_ball", &"mounted_prop", &"downed", &"sitting"]:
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
	var ball_top := ball.global_position + Vector3.UP * (br + movement.ride_foot_clearance)
	if not _has_ride_headroom_at(ball_top, ball):
		return false
	if crouching:
		set_crouching(false)
	var prof := _get_ball_ride_profile(ball)
	riding_ball = ball
	_mount_from = global_position
	_mount_t = 0.0
	_mount_dur = float(prof.get("mount_time", movement.mount_duration))
	_action_state = &"mounting_ball"
	_ride_balance_offset = Vector3.ZERO
	_ride_balance_vel = Vector3.ZERO
	_ride_steer_dir = Vector3.ZERO
	_ride_prev_ball_vel = Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z)
	_ride_lean_pitch = 0.0
	_ride_lean_roll = 0.0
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


func dismount_ball(wish_dir: Vector3 = Vector3.ZERO, jump_off := false) -> void:
	if not is_instance_valid(riding_ball) and _action_state != &"riding_ball" and _action_state != &"mounting_ball":
		return
	var ball := riding_ball
	var ball_v := Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z) if is_instance_valid(ball) else Vector3.ZERO
	var w := Vector3(wish_dir.x, 0.0, wish_dir.z)
	if w.length_squared() > 0.0001:
		w = w.normalized()
	var v_horiz := ball_v * 0.65 + w * 1.5
	if jump_off and w.is_zero_approx() and is_instance_valid(ball):
		# A vertical hop lands back on the same prop. Step clear in the view direction,
		# trying the sides and rear as well when the ball is parked against a wall.
		var start := global_position + Vector3.UP * 0.48
		var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw)
		_ray_query.from = start
		_ray_query.exclude = [get_rid(), ball.get_rid()]
		_ray_query.collision_mask = collision_mask
		for angle in [0.0, PI * 0.5, -PI * 0.5, PI]:
			var direction := forward.rotated(Vector3.UP, angle)
			_ray_query.to = start + direction * 1.4
			if not get_world_3d().direct_space_state.intersect_ray_into(_ray_query, _ray_result):
				v_horiz += direction * 3.8
				break
	velocity = Vector3(v_horiz.x, jump_velocity * 1.05, v_horiz.z)
	_dismounted_ball = ball
	_ride_regrab_cooldown = movement.ride_regrab_cooldown
	riding_ball = null
	_mount_t = 1.0
	_ride_balance_offset = Vector3.ZERO
	_ride_balance_vel = Vector3.ZERO
	_ride_steer_dir = Vector3.ZERO
	_ride_prev_ball_vel = Vector3.ZERO
	_action_state = &""
	floor_snap_length = 0.0
	_clear_jump_state()
	_dismount_jump_lock_timer = movement.dismount_jump_lock
	if _stair_stepper != null:
		_stair_stepper.reset(false)
	if _char_anim != null and _char_anim.has_clip(&"jump_start"):
		_char_anim.play_gesture(&"jump_start", 0.24, 1.15)


func _clear_ball_ride() -> void:
	if is_instance_valid(riding_ball):
		remove_collision_exception_with(riding_ball)
	riding_ball = null
	_mount_t = 1.0
	_ride_balance_offset = Vector3.ZERO
	_ride_balance_vel = Vector3.ZERO
	_ride_steer_dir = Vector3.ZERO
	_ride_prev_ball_vel = Vector3.ZERO
	_ride_lean_pitch = 0.0
	_ride_lean_roll = 0.0
	if _action_state == &"mounting_ball" or _action_state == &"riding_ball":
		_action_state = &""


func _find_nearby_rideable_ball() -> RigidBody3D:
	if not is_inside_tree():
		return null
	var best: RigidBody3D = null
	var best_score := INF
	var axes := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var heading := Vector3(axes.x, 0, axes.y).normalized() if not axes.is_zero_approx() else Vector3.FORWARD
	heading = heading.rotated(Vector3.UP, yaw)
	for node in get_tree().get_nodes_in_group(&"rideable_ball"):
		if node.has_method("begin_ride"):
			continue
		if not (node is RigidBody3D):
			continue
		var rb := node as RigidBody3D
		if rb.freeze or rb == held_two_handed:
			continue
		if rb == _dismounted_ball and _ride_regrab_cooldown > 0.0:
			continue
		var br := _get_ball_radius(rb)
		var d_xz := Vector2(rb.global_position.x - global_position.x, rb.global_position.z - global_position.z).length()
		var max_reach := br + movement.capsule_radius + 0.65
		if d_xz > max_reach:
			continue
		if absf(rb.global_position.y - (global_position.y + br)) > 0.85:
			continue
		var alignment := heading.dot((rb.global_position - global_position).slide(Vector3.UP).normalized())
		if d_xz > br * 0.8 and alignment < 0.1:
			continue
		_ray_query.from = global_position + Vector3.UP * 0.85
		_ray_query.to = rb.global_position
		_ray_query.exclude = [get_rid(), rb.get_rid()]
		_ray_query.collision_mask = collision_mask
		if get_world_3d().direct_space_state.intersect_ray_into(_ray_query, _ray_result):
			continue
		var score := d_xz - alignment * 0.45
		if score < best_score:
			best_score = score
			best = rb
	return best


func _try_airborne_mount_ball() -> bool:
	if not is_inside_tree() or is_instance_valid(held_two_handed):
		return false
	for node in get_tree().get_nodes_in_group(&"rideable_ball"):
		if node.has_method("begin_ride"):
			continue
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
			var ball_top := rb.global_position + Vector3.UP * (br + movement.ride_foot_clearance)
			if not _has_ride_headroom_at(ball_top, rb):
				continue
			if crouching:
				set_crouching(false)
			riding_ball = rb
			_action_state = &"riding_ball"
			_mount_t = 1.0
			_ride_balance_offset = Vector3.ZERO
			_ride_balance_vel = Vector3.ZERO
			var init_air_bv := Vector3(rb.linear_velocity.x, 0.0, rb.linear_velocity.z)
			_ride_prev_ball_vel = init_air_bv
			_ride_steer_dir = init_air_bv.normalized() if init_air_bv.length_squared() > 0.01 else Vector3(-sin(body_yaw), 0.0, -cos(body_yaw))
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
	var cap_bot := global_position + Vector3.UP * movement.capsule_radius
	var cap_top := global_position + Vector3.UP * (movement.capsule_height - movement.capsule_radius)
	var closest_y := clampf(bpos.y, cap_bot.y, cap_top.y)
	var closest_pt := Vector3(global_position.x, closest_y, global_position.z)
	if closest_pt.distance_to(bpos) > br + movement.capsule_radius + 0.06:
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
		"mount_time": movement.mount_duration,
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
	var headroom_center_y := movement.crouch_capsule_height + (movement.capsule_height - movement.crouch_capsule_height) * 0.5 + 0.02
	_stand_query.transform = Transform3D(Basis.IDENTITY, feet_pos + Vector3.UP * headroom_center_y)
	_stand_query.collision_mask = collision_mask
	_stand_query.exclude = excl
	if not space.intersect_shape(_stand_query, 1).is_empty():
		return false
	_ray_query.from = feet_pos + Vector3.UP * 0.90
	_ray_query.to = feet_pos + Vector3.UP * (movement.capsule_height + 0.06)
	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = excl
	return not space.intersect_ray_into(_ray_query, _ray_result)


# ── interactive prop mounting / driving / dismounting (Round 6–8) ────────────

func set_slot_inventory(inv: Variant) -> void:
	slot_inventory = inv if (inv != null and (not (inv is Object) or is_instance_valid(inv))) else null
	if slot_inventory == null:
		_mounted_prop_inv_stowed = false


func _get_valid_inventory() -> Object:
	if slot_inventory is Object and is_instance_valid(slot_inventory):
		return slot_inventory as Object
	if slot_inventory != null:
		slot_inventory = null
		_mounted_prop_inv_stowed = false
	return null


func is_mounted_on_prop() -> bool:
	return _action_state == &"mounted_prop" and is_instance_valid(mounted_prop) and mounted_prop.is_inside_tree()


func get_mounted_prop() -> Node3D:
	return mounted_prop if is_mounted_on_prop() else null


func mount_interactive_prop(prop: Node3D) -> bool:
	if not is_inside_tree() or state != EXPLORE or not is_instance_valid(prop) or not prop.is_inside_tree():
		return false
	if prop == self or is_ancestor_of(prop) or _dismounting_interactive_prop or _mount_prop_cooldown > 0.0:
		return false
	var keep_hands := prop.has_method("allows_held_cargo") and bool(prop.allows_held_cargo())
	if (is_carrying_two_handed() and not keep_hands) or is_riding_ball() or is_mounted_on_prop():
		return false
	if _action_state in [&"climbing", &"mounting_ball", &"riding_ball", &"mounted_prop", &"downed", &"sitting"]:
		return false
	var cart := prop.has_method("get_ride_anchor_world_position")
	if cart and not prop.is_being_pushed() and not _can_board_cart(prop):
		return false
	_cancel_throw_charge()
	if crouching:
		set_crouching(false)

	var inv := _get_valid_inventory()
	var stowed_inv := false
	if inv != null and not keep_hands:
		var activity_id: StringName = prop.call("get_prop_kind") if prop.has_method("get_prop_kind") else &"interactive_prop"
		if inv.has_method("prepare_hands_for_activity"):
			var prep: Variant = inv.call("prepare_hands_for_activity", activity_id, false)
			if prep is Dictionary and not bool((prep as Dictionary).get("ok", true)):
				return false
			stowed_inv = true
		elif inv.has_method("prepare_hands_for_two_handed"):
			var prep2: Variant = inv.call("prepare_hands_for_two_handed", false)
			if prep2 is Dictionary and not bool((prep2 as Dictionary).get("ok", true)):
				return false
			stowed_inv = true

	var auto_belt := false
	if _lantern_is_carried() and lantern_lit and not is_lantern_belt_mounted():
		mount_lantern_to_belt()
		auto_belt = true
		if inv != null and inv.has_method("register_belt_light_source"):
			inv.call("register_belt_light_source", held_lantern)

	var mount_ok := false
	if prop.has_method("is_being_pushed") and prop.is_being_pushed():
		mount_ok = prop.get_push_operator() == self
	elif prop.has_method("mount_player"):
		var already_mounted: bool = prop.has_method("is_mounted") and bool(prop.call("is_mounted")) and prop.has_method("get_mounted_player") and prop.call("get_mounted_player") == self
		mount_ok = already_mounted or bool(prop.call("mount_player", self))
		if mount_ok:
			# Keep ShoulderPlayer3D._physics_process alive so input routing, camera probes & telemetry remain unified.
			set_physics_process(true)
			if prop.has_signal("player_dismounted"):
				var cb := Callable(self, "_on_mounted_prop_signal_dismounted")
				if not prop.is_connected("player_dismounted", cb):
					prop.connect("player_dismounted", cb)
	elif prop.has_method("enter_sit_and_scoot"):
		var already_seated: bool = prop.has_method("is_occupied") and bool(prop.call("is_occupied")) and prop.has_method("get_rider") and prop.call("get_rider") == self
		mount_ok = already_seated or bool(prop.call("enter_sit_and_scoot", self))
	elif prop.has_method("begin_climb"):
		var already_climbing: bool = prop.has_method("is_climbing") and bool(prop.call("is_climbing")) and prop.has_method("get_active_climber") and prop.call("get_active_climber") == self
		mount_ok = already_climbing
		if not already_climbing:
			var climb_res: Variant = prop.call("begin_climb", self)
			mount_ok = bool((climb_res as Dictionary).get("ok", true)) if climb_res is Dictionary else bool(climb_res)
	elif prop.has_method("begin_ride"):
		var already_riding: bool = prop.has_method("is_being_ridden") and bool(prop.call("is_being_ridden")) and prop.has_method("get_rider") and prop.call("get_rider") == self
		mount_ok = already_riding or bool(prop.call("begin_ride", self))

	if not mount_ok:
		var rollback_inv := _get_valid_inventory()
		if auto_belt:
			if rollback_inv != null and rollback_inv.has_method("clear_belt_light_source"):
				rollback_inv.call("clear_belt_light_source", held_lantern)
			restore_lantern_from_belt()
		if stowed_inv and rollback_inv != null and rollback_inv.has_method("restore_stowed_hands"):
			rollback_inv.call("restore_stowed_hands")
		return false

	mounted_prop = prop
	if cart:
		body_yaw = atan2(prop.global_basis.z.x, prop.global_basis.z.z)
		yaw = body_yaw
		if prop.is_being_pushed() and _carry_hands != null:
			_carry_hands.push_cart = prop
			_carry_hands.active = true
		pitch = deg_to_rad(-19 if prop.is_being_pushed() else -13)
		_look_pending = Vector2.ZERO
		_begin_blend(0.2)
	if _char_anim != null and (prop.has_method("begin_climb") or prop.has_method("get_rider_forward") or prop.has_method("apply_sit_scoot_input")):
		_restore_ground_ik = _char_anim.is_feature_enabled(&"foot_ik")
		if _restore_ground_ik:
			_char_anim.set_feature_enabled(&"foot_ik", false)
		if prop.has_method("begin_climb"):
			if not is_instance_valid(_ladder_pose):
				_ladder_pose = preload("res://gameplay/player/LadderPose3D.gd").new()
				_ladder_pose.configure(_char_anim.rig())
				_char_anim.rig().skeleton.add_child(_ladder_pose)
			_ladder_pose.ladder = prop
			_ladder_pose.active = true
		elif _char_anim.has_clip(&"sit"):
			# An unfinished pickup gesture must not keep the rider standing.
			_char_anim.set_pose(&"sit", 1.0, true)
	if prop.has_method("get_rider_forward"):
		if is_carrying_two_handed():
			# The seated pelvis is 26 cm behind the rig origin. Keep cargo over the lap.
			two_hand_socket.position.z += 0.26
			two_hand_socket.position.y -= 0.10
		var front: Vector3 = prop.get_rider_forward()
		yaw = atan2(-front.x, -front.z)
		body_yaw = yaw
		pitch = deg_to_rad(-10.0)
		_look_pending = Vector2.ZERO
		facing.rotation.y = yaw
		_begin_blend(0.18)
	_mounted_prop_belt_lantern_auto = auto_belt
	_mounted_prop_inv_stowed = stowed_inv
	_action_state = &"mounted_prop"
	velocity = Vector3.ZERO
	floor_snap_length = 0.0
	_clear_jump_state()
	if _stair_stepper != null:
		_stair_stepper.reset(false)
	interactive_prop_mounted.emit(prop)
	return true


func dismount_interactive_prop(apply_launch_velocity: Vector3 = Vector3.ZERO, already_released := false) -> void:
	if _dismounting_interactive_prop:
		return
	if mounted_prop == null and _action_state != &"mounted_prop":
		return
	_dismounting_interactive_prop = true
	_cancel_throw_charge()
	var prop := mounted_prop
	mounted_prop = null
	if _carry_hands != null:
		_carry_hands.push_cart = null
	if is_carrying_two_handed():
		two_hand_socket.position = _compute_two_hand_socket_offset(held_two_handed, _get_two_handed_half_size(held_two_handed))
	if is_instance_valid(_ladder_pose):
		_ladder_pose.active = false
		_ladder_pose.ladder = null
	if _restore_ground_ik and _char_anim != null:
		_char_anim.set_feature_enabled(&"foot_ik", true)
		_restore_ground_ik = false
	facing.position = Vector3.ZERO
	facing.rotation.x = 0.0
	if _action_state == &"mounted_prop":
		_action_state = &""

	var final_launch := apply_launch_velocity if apply_launch_velocity.is_finite() else Vector3.ZERO
	if is_instance_valid(prop):
		if prop.has_signal("player_dismounted"):
			var cb := Callable(self, "_on_mounted_prop_signal_dismounted")
			if prop.is_connected("player_dismounted", cb):
				prop.disconnect("player_dismounted", cb)
		if not already_released:
			# Each device returns either a landing point OR an impulse. Never mix their units.
			if prop.has_method("dismount_gentle"):
				prop.dismount_gentle()
			elif prop.has_method("end_ride"):
				if prop.is_being_pushed():
					prop.end_push()
				elif prop.is_being_ridden():
					final_launch = prop.end_ride(false).get("launch_velocity", Vector3.ZERO)
			elif prop.has_method("request_rider_dismount"):
				var landing: Variant = prop.request_rider_dismount(self)
				if landing is Vector3 and landing.is_finite():
					global_position = landing
	if _char_anim != null and _char_anim.current_pose() in [&"sit", &"push", &"climb_up"]:
		_char_anim.clear_pose()

	if not final_launch.is_finite():
		final_launch = Vector3.ZERO
	elif final_launch.length_squared() > movement.max_prop_launch_speed * movement.max_prop_launch_speed:
		final_launch = final_launch.normalized() * movement.max_prop_launch_speed

	set_physics_process(true)
	velocity = final_launch
	floor_snap_length = 0.0
	_clear_jump_state()
	_dismount_jump_lock_timer = movement.dismount_jump_lock
	_mount_prop_cooldown = movement.mount_regrab_cooldown
	if _stair_stepper != null:
		_stair_stepper.reset(false)

	var inv := _get_valid_inventory()
	if _mounted_prop_belt_lantern_auto:
		_mounted_prop_belt_lantern_auto = false
		if inv != null and inv.has_method("clear_belt_light_source"):
			inv.call("clear_belt_light_source", held_lantern)
		restore_lantern_from_belt()
	if _mounted_prop_inv_stowed:
		_mounted_prop_inv_stowed = false
		if inv != null and inv.has_method("restore_stowed_hands"):
			inv.call("restore_stowed_hands")

	_dismounting_interactive_prop = false
	interactive_prop_dismounted.emit(prop, final_launch)


func _on_mounted_prop_signal_dismounted(player: Node3D, launch_velocity: Vector3) -> void:
	if player == self and is_mounted_on_prop():
		dismount_interactive_prop(launch_velocity, true)


func _tick_mounted_interactive_prop(
	raw_axes: Vector2,
	jump_pressed: bool,
	sprint_held: bool,
	delta: float,
	pre_pos: Vector3
) -> Vector3:
	if not is_instance_valid(mounted_prop) or not mounted_prop.is_inside_tree() or state != EXPLORE:
		dismount_interactive_prop(Vector3.ZERO)
		return Vector3.ZERO
	var prop := mounted_prop
	if prop.has_method("apply_sit_scoot_input"):
		if jump_pressed:
			prop.hop()
		var spin := 0.0
		if controls and _is_window_focused() and not _has_active_modal():
			spin = float(Input.is_physical_key_pressed(Tuning.key_spin_left as Key)) - float(Input.is_physical_key_pressed(Tuning.key_spin_right as Key))
		yaw = wrapf(yaw + spin * 2.5 * delta, -PI, PI)
		prop.apply_sit_scoot_input(Basis(Vector3.UP, yaw) * Vector3(raw_axes.x, 0, raw_axes.y), 0.0, sprint_held, delta)
		if prop.has_method("steer_seat"):
			prop.steer_seat(yaw, delta)
		var seat: Transform3D = prop.get_seat_world_transform()
		global_position = seat.origin
		body_yaw = atan2(seat.basis.z.x, seat.basis.z.z)
	elif prop.has_method("apply_rider_input"):
		var axes := raw_axes
		if prop.has_method("begin_climb"):
			axes.y *= -1.0
			var forward: Vector3 = prop.get_climb_facing_dir()
			body_yaw = atan2(-forward.x, -forward.z)
		var result: Variant = prop.call("apply_rider_input", axes, jump_pressed, sprint_held, delta)
		if result is Dictionary:
			var data: Dictionary = result
			var point: Variant = data.get("position", data.get("dismount_position"))
			if point is Vector3 and point.is_finite():
				global_position = point
			if data.get("dismounted", false) or not data.get("ok", true):
				var impulse: Variant = data.get("jump_impulse", data.get("launch_velocity", Vector3.ZERO))
				dismount_interactive_prop(impulse if impulse is Vector3 else Vector3.ZERO, true)
			elif prop.has_method("get_handle_world_transform"):
				var heading := atan2(prop.global_basis.z.x, prop.global_basis.z.z)
				# Follow both riding and pushing through turns, preserving free look.
				yaw = wrapf(yaw + angle_difference(body_yaw, heading), -PI, PI)
				if _mouse_look_idle_time > 0.65 and raw_axes.length() > 0.1:
					yaw = lerp_angle(yaw, heading, Feel.exp_damp(3.8, delta))
				body_yaw = heading
				if prop.is_being_pushed():
					_follow_cart_handle(prop, delta)
				else:
					global_position = prop.get_ride_anchor_world_position()
	elif jump_pressed:
		dismount_interactive_prop()

	var disp := (global_position - pre_pos) / maxf(delta, 1e-4)
	return Vector3(disp.x, 0.0, disp.z) if disp.is_finite() else Vector3.ZERO


func _can_board_cart(cart: RigidBody3D) -> bool:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var anchor: Vector3 = cart.get_ride_anchor_world_position()
	var space := world.direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var clearance := CapsuleShape3D.new()
	clearance.radius = movement.capsule_radius
	clearance.height = movement.capsule_height
	query.shape = clearance
	query.transform.origin = anchor + Vector3.UP * (movement.capsule_height * 0.5)
	query.collision_mask = collision_mask
	query.exclude = [get_rid(), cart.get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return false
	_ray_query.from = global_position + Vector3.UP * 0.8
	_ray_query.to = anchor + Vector3.UP * 0.8
	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = query.exclude
	return not space.intersect_ray_into(_ray_query, _ray_result)


func _follow_cart_handle(cart: RigidBody3D, delta: float) -> void:
	var handle: Vector3 = cart.get_handle_world_transform().origin
	var behind := cart.global_basis.z.slide(Vector3.UP).normalized()
	var target := global_position.lerp(handle + behind * 0.45, Feel.exp_damp(23.0, delta))
	# The operator is behind the wheels. Probe at the feet, including at both
	# transitions of a ramp, instead of inheriting the height of the axle.
	_ray_query.from = Vector3(target.x, cart.global_position.y + 0.62, target.z)
	_ray_query.to = _ray_query.from + Vector3.DOWN * 1.32
	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = [get_rid(), cart.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray_into(_ray_query, _ray_result) or _ray_result.normal.y < 0.75:
		dismount_interactive_prop()
		return
	target.y = _ray_result.position.y + movement.capsule_radius * (1.0 / _ray_result.normal.y - 1.0) + 0.001
	if target.y - global_position.y > 0.18:
		_stop_blocked_cart(cart)
		return
	# Do not pull the operator through a wall or a crate while reversing or turning.
	_ride_motion_params.from = global_transform
	_ride_motion_params.from.origin.y = maxf(global_position.y, target.y) + 0.025
	_ride_motion_params.motion = (target - global_position).slide(Vector3.UP)
	_ride_motion_params.margin = 0.005
	_ride_motion_params.exclude_bodies = [cart.get_rid()]
	_ride_motion_params.recovery_as_collision = false
	if PhysicsServer3D.body_test_motion(get_rid(), _ride_motion_params, _ride_motion_result):
		if _ride_motion_result.get_remainder().length() > 0.015:
			_stop_blocked_cart(cart)
		return
	global_position = target


func _stop_blocked_cart(cart: RigidBody3D) -> void:
	# Keep the handle from coasting through the operator after letting go.
	cart.linear_velocity = Vector3.UP * cart.linear_velocity.y
	cart.angular_velocity.y = 0.0
	dismount_interactive_prop()


## Zero-allocation locomotion/activity telemetry snapshot for audio & haptic consumers.
func get_player_locomotion_telemetry() -> Dictionary:
	_locomotion_telemetry["planar_speed"] = _real_planar_speed
	_locomotion_telemetry["vertical_speed"] = velocity.y
	_locomotion_telemetry["on_floor"] = is_on_floor()
	_locomotion_telemetry["sprinting"] = sprinting
	_locomotion_telemetry["crouching"] = crouching
	_locomotion_telemetry["action_state"] = _action_state
	_locomotion_telemetry["carrying_two_handed"] = is_carrying_two_handed()
	var is_charging := _throw_held and not _throw_cancelled
	_locomotion_telemetry["throw_charging"] = is_charging
	_locomotion_telemetry["throw_charge_ratio"] = float(_throw_sol["charge_ratio"]) if is_charging else 0.0
	_locomotion_telemetry["riding_ball"] = is_riding_ball()
	var is_mounted := is_mounted_on_prop()
	_locomotion_telemetry["mounted_prop"] = is_mounted
	if is_mounted:
		_locomotion_telemetry["mounted_prop_kind"] = mounted_prop.call("get_prop_kind") if mounted_prop.has_method("get_prop_kind") else StringName(mounted_prop.get_class())
	else:
		_locomotion_telemetry["mounted_prop_kind"] = &""
	_locomotion_telemetry["lantern_lit"] = lantern_lit and _lantern_is_carried()
	_locomotion_telemetry["lantern_belt_mounted"] = is_lantern_belt_mounted()
	return _locomotion_telemetry
