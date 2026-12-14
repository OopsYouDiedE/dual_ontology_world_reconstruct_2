@tool
class_name SwingProp
extends Node3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s Eastern Empire timber-and-brass courtyard swing driven by a stable damped forced
## pendulum solver (zero Godot joint jitter/explosion) with rhythmic W/S pumping,
## tangential Space launch dismount, and external RigidBody3D / player impact coupling.
##
## Local coordinate convention:
##   - Origin (0, 0, 0) rests on the floor directly beneath the crossbar center.
##   - +X / -X: crossbar axis (left/right A-frame posts).
##   - -Z: forward swing direction (positive swing angle theta > 0 swings forward to -Z).
##   - +Z: backward swing direction (negative swing angle theta < 0 swings backward to +Z).

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_PROPS: int = 4
const LAYER_TRIGGERS: int = 8

const GRAVITY: float = 9.81
const QUADRATIC_DRAG: float = 0.045
const SEAT_MASS_EMPTY: float = 9.0
const RIDER_MASS_DEFAULT: float = 62.0
const IMPACT_RESTITUTION: float = 0.42
const IMPACT_COOLDOWN_SEC: float = 0.22
const REMOUNT_COOLDOWN_SEC: float = 0.35
const INPUT_DEBOUNCE_SEC: float = 0.16
const PHYSICS_SUBSTEPS: int = 2
const SEAT_DEPTH: float = 0.28
const SEAT_THICKNESS: float = 0.042
const CROSSBAR_SECTION: float = 0.12
const LEG_SECTION: float = 0.095
const MIN_GROUND_CLEARANCE: float = 0.35
const MAX_LATERAL_ANGLE_DEG: float = 14.0
const LATERAL_DAMPING: float = 2.6
const LATERAL_RESTORING_SCALE: float = 1.45
const LATERAL_IMPULSE_COUPLING: float = 0.65
const SHACKLE_PULSE_MAX_EMISSION: float = 0.42
const SHACKLE_SWEET_SPOT_EMISSION: float = 0.44
const SEAT_DIP_STIFFNESS: float = 140.0
const SEAT_DIP_DAMPING: float = 19.5
const SEAT_DIP_MAX_OFFSET: float = 0.075
const ROPE_TAUTNESS_MAX_STRETCH: float = 0.014
const MAX_IMPACT_OMEGA: float = 3.8
const MAX_IMPACT_LAT_OMEGA: float = 2.4
const SLEEP_ANGLE_EPS: float = 0.0004
const SLEEP_OMEGA_EPS: float = 0.0012
const SLEEP_LAT_OMEGA_EPS: float = 0.0015

signal player_mounted(player: Node3D)
signal player_dismounted(player: Node3D, launch_velocity: Vector3)
signal swing_impacted(collider: Node, angular_impulse: float)

enum RiderFacing { APPROACH, FORWARD_ONLY, BACKWARD_ONLY }
@export var rider_facing := RiderFacing.APPROACH
var _rider_sign := 1.0

@export_range(2.2, 32.0, 0.05) var frame_height: float = 3.45:
	set(value):
		var clamped := clampf(value, 2.2, 32.0)
		if is_equal_approx(frame_height, clamped) and _built:
			return
		frame_height = clamped
		if is_node_ready():
			_rebuild_swing()

@export_range(1.0, 31.5, 0.05) var rope_length: float = 2.25:
	set(value):
		var clamped := clampf(value, 1.0, 31.5)
		if is_equal_approx(rope_length, clamped) and _built:
			return
		rope_length = clamped
		if is_node_ready():
			_rebuild_swing()

@export_range(0.42, 1.10, 0.02) var seat_width: float = 0.62:
	set(value):
		var clamped := clampf(value, 0.42, 1.10)
		if is_equal_approx(seat_width, clamped) and _built:
			return
		seat_width = clamped
		if is_node_ready():
			_rebuild_swing()

# Normalization for audio, feedback and jump timing only.
const REFERENCE_ARC_DEG := 68.0
const REFERENCE_LENGTH := 2.25

@export_range(4.0, 22.0, 0.5) var max_lateral_angle_deg: float = MAX_LATERAL_ANGLE_DEG:
	set(value):
		max_lateral_angle_deg = clampf(value, 4.0, 22.0)

@export_range(0.5, 16.0, 0.1) var pump_accel: float = 2.5:
	set(value):
		pump_accel = maxf(value, 0.1)

@export_range(0.02, 2.0, 0.01) var damping: float = 0.22:
	set(value):
		damping = clampf(value, 0.01, 5.0)

@export_enum("rope", "chain") var suspension_style: String = "rope":
	set(value):
		var normalized := "chain" if value == "chain" else "rope"
		if suspension_style == normalized and _built:
			return
		suspension_style = normalized
		if is_node_ready():
			_rebuild_swing()

@export_range(0.5, 2.5, 0.05) var launch_momentum_scale: float = 1.35
@export_range(0.5, 6.0, 0.1) var launch_jump_boost: float = 2.6
@export var auto_read_input: bool = true

@export var title_key: String = "[ID:prop_swing_title]":
	set(value):
		title_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_key: String = "[ID:prop_swing_sit]":
	set(value):
		verb_key = value
		if is_node_ready():
			_sync_interactable()

var _built: bool = false
var _is_sleeping: bool = true
var _transitioning_mount: bool = false
var _cached_eff_len: float = 2.25
var _swing_angle: float = 0.0
var _angular_velocity: float = 0.0
var _lateral_angle: float = 0.0
var _lateral_omega: float = 0.0
var _external_pump_input: float = 0.0
var _has_external_pump_override: bool = false
var _rider_sprint_mult: float = 1.0
var _last_pump_resonance: float = 0.0
var _shackle_pulse_level: float = 0.0
var _shackle_sweet_spot_glint: float = 0.0
var _last_applied_shackle_pulse: float = -1.0
var _last_applied_sweet_glint: float = -1.0
var _seat_dip_offset: float = 0.0
var _seat_dip_vel: float = 0.0
var _rope_tautness_stretch: float = 0.0
var _last_haptic_impulse: float = 0.0
var _remount_cooldown: float = 0.0
var _input_debounce_timer: float = 0.0
var _prev_space_pressed: bool = false
var _prev_interact_pressed: bool = false
var _impact_cooldowns: Dictionary = {}
var _expired_cooldown_keys: Array[int] = []
var _overlapping_body_count: int = 0
var _creak_audio_dict: Dictionary = {}
var _telemetry_dict: Dictionary = {}

var _mounted_player: Node3D = null
var _saved_player_collision_layer: int = 0
var _saved_player_collision_mask: int = 0
var _saved_player_had_collision: bool = false
var _saved_player_physics_process: bool = true

var _frame_root: Node3D = null
var _pendulum_pivot: Node3D = null
var _seat_root: Node3D = null
var _seat_mount_anchor: Marker3D = null
var _seat_body: AnimatableBody3D = null
var _impact_area: Area3D = null
var _interactable: Node = null

var _mat_walnut: StandardMaterial3D = null
var _mat_seat_wood: StandardMaterial3D = null
var _mat_brass: StandardMaterial3D = null
var _mat_shackle_brass: StandardMaterial3D = null
var _mat_iron: StandardMaterial3D = null
var _mat_rope: StandardMaterial3D = null


func _enter_tree() -> void:
	if not is_in_group(&"swing_prop"):
		add_to_group(&"swing_prop")


func _ready() -> void:
	set_meta(&"whitebox_preserve", true)
	_init_materials()
	_rebuild_swing()
	set_physics_process(not Engine.is_editor_hint())


func _exit_tree() -> void:
	if _mounted_player != null:
		var p := _mounted_player
		_mounted_player = null
		_disconnect_player_tree_exiting(p)
		if is_instance_valid(p):
			_restore_player_state(p)
		_clear_mount_runtime_flags()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or delta <= 0.0:
		return

	_sanitize_mounted_player()

	# Zero-work sleep fast path when completely stationary, unmounted, and idle.
	if _is_sleeping:
		return

	if _remount_cooldown > 0.0:
		_remount_cooldown = maxf(0.0, _remount_cooldown - delta)
	if _input_debounce_timer > 0.0:
		_input_debounce_timer = maxf(0.0, _input_debounce_timer - delta)

	_tick_impact_cooldowns(delta)

	var pump_input := 0.0
	if is_mounted():
		if _has_external_pump_override:
			pump_input = _external_pump_input
		elif auto_read_input:
			pump_input = _poll_pump_input() * _rider_sign
			var space_now := _is_jump_pressed()
			var interact_now := _is_interact_pressed()
			if _input_debounce_timer <= 0.0:
				if space_now and not _prev_space_pressed:
					_prev_space_pressed = true
					dismount_and_launch()
					pump_input = 0.0
				elif interact_now and not _prev_interact_pressed:
					_prev_interact_pressed = true
					dismount_gentle()
					pump_input = 0.0
			_prev_space_pressed = space_now
			_prev_interact_pressed = interact_now
	else:
		_prev_space_pressed = false
		_prev_interact_pressed = false
		_last_pump_resonance = 0.0

	step_pendulum(delta, pump_input)
	if _overlapping_body_count > 0:
		_poll_overlapping_impacts()
	_evaluate_sleep_state()


## Advances the damped forced pendulum equations by `delta` seconds.
## Public so deterministic headless tests can step physics cleanly.
func step_pendulum(delta: float, pump_input: float = NAN) -> void:
	_sanitize_mounted_player()
	if is_nan(delta) or is_inf(delta) or delta <= 0.0:
		return
	var dt_total := clampf(delta, 0.0, 0.05)
	if _input_debounce_timer > 0.0:
		_input_debounce_timer = maxf(0.0, _input_debounce_timer - dt_total)

	var eff_len := get_effective_rope_length()
	var length_ratio := REFERENCE_LENGTH / eff_len
	var max_lat_rad := deg_to_rad(max_lateral_angle_deg)
	var raw_u := (_external_pump_input if is_mounted() else 0.0) if is_nan(pump_input) else (0.0 if is_inf(pump_input) else pump_input)
	var u := clampf(raw_u, -1.0, 1.0)
	if absf(u) >= 0.01:
		_is_sleeping = false

	var damping_rate := damping * sqrt(length_ratio)
	var dt := dt_total / float(PHYSICS_SUBSTEPS)
	var omega_natural := sqrt(GRAVITY / eff_len)
	var lat_damp := LATERAL_DAMPING * (1.4 if is_mounted() else 1.0)

	for _i in range(PHYSICS_SUBSTEPS):
		var gravity_alpha := -(GRAVITY / eff_len) * sin(_swing_angle)
		var damp_alpha := -damping_rate * _angular_velocity - QUADRATIC_DRAG * absf(_angular_velocity) * _angular_velocity
		# Apply the same tangential effort at every length. Drag and timing
		# set the attainable height, with no braking at a prescribed angle.
		var pump_alpha := _compute_pump_acceleration(u, omega_natural) * length_ratio
		var total_alpha := gravity_alpha + damp_alpha + pump_alpha

		# Symplectic (semi-implicit) Euler: unconditionally stable for damped oscillators at 60-120 Hz.
		_angular_velocity += total_alpha * dt
		_swing_angle = wrapf(_swing_angle + _angular_velocity * dt, -PI, PI)

		# Strongly damped Z-axis secondary lateral sway (independent of main pendulum stability).
		var lat_alpha := -(GRAVITY * LATERAL_RESTORING_SCALE / eff_len) * sin(_lateral_angle) - lat_damp * _lateral_omega
		_lateral_omega += lat_alpha * dt
		_lateral_angle += _lateral_omega * dt
		if absf(_lateral_angle) > max_lat_rad:
			var lsgn := signf(_lateral_angle)
			_lateral_angle = lsgn * max_lat_rad
			if _lateral_omega * lsgn > 0.0:
				_lateral_omega = -_lateral_omega * 0.12

	# Prevent infinite microscopic drift when nearly stationary and unforced.
	if absf(u) < 0.01 and absf(_swing_angle) < SLEEP_ANGLE_EPS and absf(_angular_velocity) < SLEEP_OMEGA_EPS:
		_swing_angle = 0.0
		_angular_velocity = 0.0
	if absf(_lateral_angle) < SLEEP_ANGLE_EPS and absf(_lateral_omega) < SLEEP_LAT_OMEGA_EPS:
		_lateral_angle = 0.0
		_lateral_omega = 0.0

	_update_seat_micro_dip(dt_total)
	_update_rope_tautness(eff_len)
	if _last_haptic_impulse > 0.0:
		_last_haptic_impulse = maxf(0.0, _last_haptic_impulse - dt_total * 4.5)

	_update_shackle_rhythm_pulse(dt_total)
	_apply_pendulum_pose()
	_sync_mounted_player_transform()
	_evaluate_sleep_state()


func _compute_pump_acceleration(u: float, omega_natural: float) -> float:
	if absf(u) < 0.01 or not is_mounted():
		_last_pump_resonance = 0.0
		return 0.0

	var eff_pump := pump_accel * _rider_sprint_mult

	# Kick-off from rest so player can initiate swinging immediately with W or S.
	if absf(_swing_angle) < 0.06 and absf(_angular_velocity) < 0.22:
		_last_pump_resonance = 0.65
		return u * eff_pump * 0.85

	var dir_product := u * _angular_velocity
	var bottom_weight := clampf(cos(_swing_angle), 0.25, 1.0)
	if dir_product > 0.0:
		# In-phase pumping: strongest energy injection near bottom of arc, smoothly tapers near peak.
		var speed_factor := clampf(absf(_angular_velocity) / maxf(omega_natural * 0.8, 0.5), 0.35, 1.0)
		var resonance := clampf(bottom_weight * (0.65 + 0.35 * speed_factor), 0.25, 1.0)
		_last_pump_resonance = resonance
		return u * eff_pump * resonance
	elif absf(_angular_velocity) < 0.14:
		# Turning point assist when player pumps in the direction of the upcoming return swing.
		var toward_center := -signf(_swing_angle)
		if u * toward_center > 0.0:
			_last_pump_resonance = 0.72
			return u * eff_pump * 0.72
		# Forgiving coast if player is still holding the same key right across the apex.
		_last_pump_resonance = 0.0
		return 0.0
	elif u * _swing_angle > 0.0 and absf(_swing_angle) > 0.30 and absf(_angular_velocity) < 0.55:
		# Round 8 apex forgiveness coast window: holding W slightly past the front apex
		# (or S past back apex) coasts smoothly without punishing accidental counter-braking.
		_last_pump_resonance = 0.0
		return 0.0
	else:
		# Deliberate out-of-phase input through the lower arc acts as active braking.
		_last_pump_resonance = 0.0
		return u * eff_pump * 0.75


## Mounts a player node (ShoulderPlayer3D, CharacterBody3D, or Node3D) onto the swing seat.
func allows_held_cargo() -> bool:
	return true


func mount_player(player: Node3D) -> bool:
	_sanitize_mounted_player()
	if _transitioning_mount:
		return false
	if player == null or not is_instance_valid(player) or player.is_queued_for_deletion():
		return false
	if player == self or is_ancestor_of(player):
		return false
	if is_inside_tree() and not player.is_inside_tree():
		return false
	if is_mounted() or _remount_cooldown > 0.0:
		return false

	_transitioning_mount = true
	wake_swing()
	_mounted_player = player
	_rider_sign = 1.0
	if rider_facing == RiderFacing.BACKWARD_ONLY:
		_rider_sign = -1.0
	elif rider_facing == RiderFacing.APPROACH:
		var gaze := -player.global_basis.z
		if "yaw" in player:
			gaze = Vector3.FORWARD.rotated(Vector3.UP, float(player.get("yaw")))
		if gaze.dot(_get_swing_forward_world()) < 0.0:
			_rider_sign = -1.0
	_input_debounce_timer = INPUT_DEBOUNCE_SEC
	_prev_space_pressed = _is_jump_pressed() if not Engine.is_editor_hint() else false
	_prev_interact_pressed = _is_interact_pressed() if not Engine.is_editor_hint() else false
	_rider_sprint_mult = 1.0
	_saved_player_physics_process = player.is_physics_processing()

	var exit_cb := Callable(self, "_on_mounted_player_tree_exiting")
	if not player.tree_exiting.is_connected(exit_cb):
		player.tree_exiting.connect(exit_cb)

	if player is CollisionObject3D:
		var col_obj := player as CollisionObject3D
		_saved_player_had_collision = true
		_saved_player_collision_layer = col_obj.collision_layer
		_saved_player_collision_mask = col_obj.collision_mask
		# Disable seat/prop body fight while seated; keep player non-colliding with swing body.
		col_obj.collision_layer = 0
		col_obj.collision_mask = 0
	else:
		_saved_player_had_collision = false

	# Pause CharacterBody3D's own gravity/movement loop while seated so it never fights the seat.
	if player is CharacterBody3D:
		var cb := player as CharacterBody3D
		# Inject a tiny fraction of the player's horizontal approach speed into the swing!
		var approach_vel := cb.velocity
		if approach_vel.length_squared() > 0.04:
			apply_external_impulse(approach_vel * 18.0)
		cb.velocity = Vector3.ZERO
		cb.set_physics_process(false)

	_trigger_seat_dip(0.055)
	_last_haptic_impulse = maxf(_last_haptic_impulse, 0.25)
	_sync_seat_collision_for_mount_state()
	_sync_mounted_player_transform()
	_sync_interactable()
	_transitioning_mount = false
	player_mounted.emit(player)
	return true


## Smoothly steps the player off the swing (bound to [E] gentle dismount, distinct from [Space] launch).
func dismount_gentle() -> Vector3:
	return _perform_dismount(false)


## Smoothly releases the mounted player with full tangential launch velocity + jump-off arc.
## Applies realistic conservation recoil back onto the empty seat.
## Returns the world-space launch velocity (Vector3.ZERO if nobody is mounted).
func dismount_and_launch() -> Vector3:
	return _perform_dismount(true)


func _perform_dismount(with_launch: bool) -> Vector3:
	if _transitioning_mount:
		return Vector3.ZERO
	_sanitize_mounted_player()
	if not is_mounted():
		return Vector3.ZERO

	_transitioning_mount = true
	wake_swing()
	var player := _mounted_player
	var seat_vel_before := get_seat_tangential_velocity()
	var exit_vel: Vector3 = compute_launch_velocity() if with_launch else (seat_vel_before * 0.28 + Vector3.UP * 0.65)
	var tangent_world := _get_seat_tangent_unit_world()
	var eff_len := get_effective_rope_length()

	_disconnect_player_tree_exiting(player)
	_mounted_player = null
	_restore_player_state(player)
	_clear_mount_runtime_flags()
	_remount_cooldown = REMOUNT_COOLDOWN_SEC
	_input_debounce_timer = INPUT_DEBOUNCE_SEC

	# Offset slightly forward/upward from the seat so the player clears the wooden board cleanly.
	var horizontal_release := Vector3(exit_vel.x, 0.0, exit_vel.z)
	var release_dir := horizontal_release.normalized() if horizontal_release.length_squared() > 0.01 else get_rider_forward()
	if is_instance_valid(_seat_mount_anchor) and is_inside_tree() and player.is_inside_tree():
		var lift := 0.18 if with_launch else 0.10
		var push_out := 0.24 if with_launch else 0.34
		player.global_position = _seat_mount_anchor.global_position + Vector3.UP * lift + release_dir * push_out

	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = exit_vel
	elif "velocity" in player:
		player.set("velocity", exit_vel)

	# Action-reaction conservation recoil: acrobatic launch whips the empty seat sharply backward;
	# gentle dismount applies only a mild settling recoil.
	if with_launch:
		var relative_kick := exit_vel - seat_vel_before
		var kick_tangential := relative_kick.dot(tangent_world)
		var recoil_omega := -clampf((kick_tangential / eff_len) * 0.62, -2.6, 2.6)
		apply_angular_impulse(recoil_omega)
		_last_haptic_impulse = maxf(_last_haptic_impulse, 0.72)
	else:
		apply_angular_impulse(-clampf(_angular_velocity * 0.12, -0.35, 0.35))
		_last_haptic_impulse = maxf(_last_haptic_impulse, 0.18)

	_sync_seat_collision_for_mount_state()
	_sync_interactable()
	_transitioning_mount = false
	player_dismounted.emit(player, exit_vel)
	return exit_vel


## Unified prop protocol: returns prop category identifier.
func get_prop_kind() -> StringName:
	return &"swing"


## Unified cross-prop emergence hook: converts a thrown Ball/Crate impact directly into
## main-axis swing impulse, lateral Z-sway (including off-center lever twist), and tactile seat dip.
func on_thrown_prop_impact(
	thrower: Node,
	thrown_body: Node3D,
	impact_velocity: Vector3,
	impact_point: Vector3,
	mass: float
) -> void:
	if is_nan(mass) or is_inf(mass) or mass <= 0.0:
		return
	if not impact_velocity.is_finite():
		return
	var safe_vel := impact_velocity.limit_length(100.0)
	if safe_vel.length_squared() < 1e-6:
		return
	var clamped_mass := clampf(mass, 0.5, 80.0)
	var delta_omega := _apply_velocity_impact_core(clamped_mass, safe_vel, true, thrown_body)

	# Off-center hit along the seat plank adds a subtle lateral lever twist.
	var seat_center := get_seat_world_position()
	var safe_point := impact_point if impact_point.is_finite() else seat_center
	var lateral_axis := _get_seat_lateral_unit_world()
	var lever_x := clampf((safe_point - seat_center).dot(lateral_axis) / maxf(seat_width * 0.5, 0.15), -1.0, 1.0)
	var forward_speed := safe_vel.dot(_get_seat_tangent_unit_world())
	if absf(lever_x) > 0.12 and absf(forward_speed) > 0.5:
		var twist_lat_omega := clampf(lever_x * signf(forward_speed) * clampf(absf(forward_speed) * 0.12, 0.0, 0.65), -0.65, 0.65)
		apply_lateral_impulse(twist_lat_omega)

	if absf(delta_omega) >= 0.02:
		var collider: Node = thrown_body if thrown_body != null else thrower
		swing_impacted.emit(collider, delta_omega)


## Duck-typed rider input hook compatible with ShoulderPlayer3D.
## `move_vec.y < 0` maps to forward W pumping (+1.0), `move_vec.y > 0` to backward S pumping (-1.0).
func apply_rider_input(move_vec: Vector2, jump_pressed: bool, sprint_held: bool, delta: float) -> void:
	_sanitize_mounted_player()
	if not is_mounted():
		return
	var safe_dt := 0.0 if (is_nan(delta) or is_inf(delta) or delta <= 0.0) else clampf(delta, 0.0, 0.05)
	if _input_debounce_timer > 0.0 and safe_dt > 0.0:
		_input_debounce_timer = maxf(0.0, _input_debounce_timer - safe_dt)
	_rider_sprint_mult = 1.18 if sprint_held else 1.0
	var safe_move := move_vec if move_vec.is_finite() else Vector2.ZERO
	var pump_val := clampf(-safe_move.y, -1.0, 1.0)
	# Holding the pedal pumps the matching half-cycle. Let the pendulum
	# return freely instead of braking it into a one-sided rocking motion.
	var drive := pump_val * _rider_sign
	if drive * _angular_velocity < -0.05:
		drive = 0.0
	set_pump_input(drive)

	if jump_pressed and not _prev_space_pressed and _input_debounce_timer <= 0.0:
		_prev_space_pressed = true
		dismount_and_launch()
		return
	_prev_space_pressed = jump_pressed


## Duck-typed dismount hook compatible with ShoulderPlayer3D.
func request_rider_dismount(player: Node3D, gentle: bool = false) -> Vector3:
	_sanitize_mounted_player()
	if not is_mounted():
		return Vector3.ZERO
	if player != null and player != _mounted_player:
		return Vector3.ZERO
	if _input_debounce_timer > 0.0:
		return Vector3.ZERO
	return dismount_gentle() if gentle else dismount_and_launch()


## Returns true when the swing is inside the pre-apex forward "sweet-spot" launch window.
func is_in_sweet_spot_launch_window() -> bool:
	return _compute_sweet_spot_factor() > 0.15


func _compute_sweet_spot_factor() -> float:
	var angle_deg := rad_to_deg(_swing_angle * _rider_sign)
	var speed := _angular_velocity * _rider_sign
	if angle_deg < 32.0 or speed < -0.25 or speed > 2.8:
		return 0.0
	var ideal_deg := clampf(REFERENCE_ARC_DEG * 0.78, 42.0, REFERENCE_ARC_DEG - 4.0)
	var half_span := maxf(REFERENCE_ARC_DEG - 32.0, 14.0) * 0.55
	var angle_dist := absf(angle_deg - ideal_deg) / maxf(half_span, 1.0)
	var angle_score := clampf(1.0 - angle_dist * angle_dist, 0.0, 1.0)
	# Favor upward/cresting forward motion over already falling backward.
	var vel_score := 1.0 if speed >= 0.0 else clampf(1.0 + speed / 0.25, 0.0, 1.0)
	return clampf(angle_score * vel_score, 0.0, 1.0)


func compute_launch_velocity() -> Vector3:
	var tangent_vel := get_seat_tangential_velocity()
	var launch_vel := tangent_vel * launch_momentum_scale
	var forward_world := get_rider_forward()

	# Add natural leg jump-off impulse upward.
	launch_vel += Vector3.UP * launch_jump_boost

	# Apex forgiveness: jumping near the front or back peak carries cleanly across gaps.
	var max_rad := deg_to_rad(REFERENCE_ARC_DEG)
	var angle_ratio := clampf(absf(_swing_angle) / maxf(max_rad, 0.2), 0.0, 1.0)
	if _swing_angle * _rider_sign > 0.22 and _angular_velocity * _rider_sign > -0.45:
		var apex_forward := 2.4 * angle_ratio
		var apex_up := 1.15 * angle_ratio
		launch_vel += forward_world * apex_forward + Vector3.UP * apex_up
	elif _swing_angle * _rider_sign < -0.22 and _angular_velocity * _rider_sign < 0.45:
		var back_apex := 1.8 * angle_ratio
		launch_vel -= forward_world * back_apex
		launch_vel += Vector3.UP * (0.85 * angle_ratio)

	# Sweet-spot pre-apex launch bonus: extra horizontal carry + slight height forgiveness.
	var sweet_spot := _compute_sweet_spot_factor()
	if sweet_spot > 0.0:
		launch_vel += forward_world * (2.15 * sweet_spot) + Vector3.UP * (0.95 * sweet_spot)

	return launch_vel


## Injects a world-space linear impulse (kg*m/s) into both main tangential swing and lateral sway.
## Returns the resulting main-axis angular velocity delta (rad/s).
func apply_external_impulse(world_impulse: Vector3) -> float:
	if not world_impulse.is_finite() or world_impulse.length_squared() < 1e-6:
		return 0.0
	var eff_len := get_effective_rope_length()
	var effective_mass := SEAT_MASS_EMPTY + (RIDER_MASS_DEFAULT if is_mounted() else 0.0)

	var tangent_world := _get_seat_tangent_unit_world()
	var j_tangential := world_impulse.dot(tangent_world)
	var delta_v := j_tangential / maxf(effective_mass, 1.0)
	var delta_omega := delta_v / eff_len
	apply_angular_impulse(delta_omega)

	# Oblique lateral component injects damped Z-axis sway along crossbar right axis.
	var lateral_world := _get_seat_lateral_unit_world()
	var j_lateral := world_impulse.dot(lateral_world)
	if absf(j_lateral) > 1e-4:
		var delta_v_lat := (j_lateral / maxf(effective_mass, 1.0)) * LATERAL_IMPULSE_COUPLING
		apply_lateral_impulse(delta_v_lat / eff_len)

	return delta_omega


## Directly adds main-axis angular velocity (rad/s) with safe clamping to prevent numerical blow-up.
func apply_angular_impulse(delta_omega: float) -> void:
	if is_nan(delta_omega) or is_inf(delta_omega) or absf(delta_omega) < 1e-6:
		return
	wake_swing()
	_angular_velocity = clampf(_angular_velocity + delta_omega, -7.5, 7.5)


## Directly adds Z-axis secondary lateral angular velocity (rad/s) with safe clamping.
func apply_lateral_impulse(delta_lateral_omega: float) -> void:
	if is_nan(delta_lateral_omega) or is_inf(delta_lateral_omega) or absf(delta_lateral_omega) < 1e-6:
		return
	wake_swing()
	_lateral_omega = clampf(_lateral_omega + delta_lateral_omega, -3.6, 3.6)


func set_pump_input(input_value: float) -> void:
	_external_pump_input = clampf(input_value, -1.0, 1.0)
	_has_external_pump_override = true
	if absf(_external_pump_input) >= 0.01:
		wake_swing()


func clear_pump_input_override() -> void:
	_has_external_pump_override = false
	_external_pump_input = 0.0


func reset_swing() -> void:
	_swing_angle = 0.0
	_angular_velocity = 0.0
	_lateral_angle = 0.0
	_lateral_omega = 0.0
	_last_pump_resonance = 0.0
	_shackle_pulse_level = 0.0
	_shackle_sweet_spot_glint = 0.0
	_seat_dip_offset = 0.0
	_seat_dip_vel = 0.0
	_rope_tautness_stretch = 0.0
	_last_haptic_impulse = 0.0
	_input_debounce_timer = 0.0
	_remount_cooldown = 0.0
	_apply_shackle_pulse_material(0.0, 0.0)
	_apply_pendulum_pose()
	_sync_mounted_player_transform()
	_evaluate_sleep_state()


func is_swing_sleeping() -> bool:
	return _is_sleeping


func wake_swing() -> void:
	_is_sleeping = false


func _evaluate_sleep_state() -> void:
	if is_mounted():
		_is_sleeping = false
		return
	if _remount_cooldown > 0.0 or _input_debounce_timer > 0.0 or not _impact_cooldowns.is_empty() or _overlapping_body_count > 0:
		_is_sleeping = false
		return
	if _shackle_pulse_level > 0.005 or _shackle_sweet_spot_glint > 0.005 or _last_haptic_impulse > 0.005:
		_is_sleeping = false
		return
	if absf(_seat_dip_offset) > 0.0005 or absf(_seat_dip_vel) > 0.002:
		_is_sleeping = false
		return
	var main_still := absf(_swing_angle) < SLEEP_ANGLE_EPS and absf(_angular_velocity) < SLEEP_OMEGA_EPS
	var lat_still := absf(_lateral_angle) < SLEEP_ANGLE_EPS and absf(_lateral_omega) < SLEEP_LAT_OMEGA_EPS
	_is_sleeping = main_still and lat_still


func _clear_mount_runtime_flags() -> void:
	_has_external_pump_override = false
	_external_pump_input = 0.0
	_rider_sprint_mult = 1.0
	_last_pump_resonance = 0.0
	_prev_space_pressed = false
	_prev_interact_pressed = false
	_saved_player_had_collision = false


func _disconnect_player_tree_exiting(player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	var exit_cb := Callable(self, "_on_mounted_player_tree_exiting")
	if player.tree_exiting.is_connected(exit_cb):
		player.tree_exiting.disconnect(exit_cb)


func _on_mounted_player_tree_exiting() -> void:
	if _transitioning_mount or _mounted_player == null:
		return
	var p := _mounted_player
	_mounted_player = null
	_disconnect_player_tree_exiting(p)
	if is_instance_valid(p):
		_restore_player_state(p)
	_clear_mount_runtime_flags()
	wake_swing()
	_sync_seat_collision_for_mount_state()
	_sync_interactable()


func _sanitize_mounted_player() -> void:
	if _mounted_player == null:
		return
	if not is_instance_valid(_mounted_player) or _mounted_player.is_queued_for_deletion() or (is_inside_tree() and not _mounted_player.is_inside_tree()):
		var p := _mounted_player
		_mounted_player = null
		if is_instance_valid(p):
			_disconnect_player_tree_exiting(p)
			if not p.is_queued_for_deletion():
				_restore_player_state(p)
		_clear_mount_runtime_flags()
		wake_swing()
		_sync_seat_collision_for_mount_state()
		_sync_interactable()


func is_mounted() -> bool:
	return _mounted_player != null and is_instance_valid(_mounted_player) and not _mounted_player.is_queued_for_deletion()


func get_mounted_player() -> Node3D:
	return _mounted_player if is_mounted() else null


func get_swing_angle_rad() -> float:
	return _swing_angle


func get_swing_angle_deg() -> float:
	return rad_to_deg(_swing_angle)


func get_angular_velocity() -> float:
	return _angular_velocity


func get_lateral_angle_rad() -> float:
	return _lateral_angle


func get_lateral_angle_deg() -> float:
	return rad_to_deg(_lateral_angle)


func get_lateral_angular_velocity() -> float:
	return _lateral_omega


func get_pump_resonance() -> float:
	return _last_pump_resonance


func get_shackle_pulse_level() -> float:
	return _shackle_pulse_level


func get_shackle_material() -> StandardMaterial3D:
	return _mat_shackle_brass


func get_seat_dip_offset() -> float:
	return _seat_dip_offset


func get_rope_tautness_stretch() -> float:
	return _rope_tautness_stretch


## Returns zero-allocation reused telemetry dictionary for unified cross-prop HUD/audio/haptics.
func get_interaction_telemetry() -> Dictionary:
	var audio := get_creak_audio_params()
	var max_rad := maxf(deg_to_rad(REFERENCE_ARC_DEG), 0.2)
	var angle_norm := clampf(absf(_swing_angle) / max_rad, 0.0, 1.0)
	var speed_norm := clampf(absf(_angular_velocity) / 2.8, 0.0, 1.0)
	var intensity := clampf(maxf(angle_norm, speed_norm), 0.0, 1.0)

	_telemetry_dict["kind"] = &"swing"
	_telemetry_dict["active"] = (not _is_sleeping) or is_mounted()
	_telemetry_dict["intensity"] = intensity
	_telemetry_dict["speed"] = get_seat_tangential_velocity().length()
	_telemetry_dict["audio"] = audio
	_telemetry_dict["haptic_impulse"] = _last_haptic_impulse
	_telemetry_dict["at_launch_sweet_spot"] = is_in_sweet_spot_launch_window()
	return _telemetry_dict


## Returns zero-allocation procedural audio & rhythm-cue parameters for brass shackle creak,
## wind whoosh, and optimal pumping / launch sweet-spot feedback.
func get_creak_audio_params() -> Dictionary:
	var angular_speed := absf(_angular_velocity)
	var lat_speed := absf(_lateral_omega)
	var combined_speed := angular_speed + lat_speed * 0.45
	var max_rad := maxf(deg_to_rad(REFERENCE_ARC_DEG), 0.2)
	var angle_ratio := clampf(absf(_swing_angle) / max_rad, 0.0, 1.0)

	var speed_norm := clampf(combined_speed / 2.8, 0.0, 1.0)
	var creak_linear := clampf(speed_norm * (0.72 + 0.28 * angle_ratio), 0.0, 1.0)
	var creak_db := lerpf(-42.0, -4.0, creak_linear) if creak_linear > 0.005 else -60.0
	var creak_pitch := clampf(0.80 + 0.42 * speed_norm + 0.12 * angle_ratio, 0.78, 1.38)
	var seat_speed := get_seat_tangential_velocity().length()
	var wind_level := clampf((seat_speed - 1.2) / 5.5, 0.0, 1.0)

	var window_strength := _compute_pump_window_strength()
	var recommended_dir := 0.0
	if is_mounted():
		if absf(_angular_velocity) >= 0.06:
			recommended_dir = signf(_angular_velocity)
		elif absf(_swing_angle) >= 0.06:
			recommended_dir = -signf(_swing_angle)
		else:
			recommended_dir = 1.0

	var in_sweet := is_in_sweet_spot_launch_window()
	_creak_audio_dict["creak_volume_db"] = creak_db
	_creak_audio_dict["creak_volume_linear"] = creak_linear
	_creak_audio_dict["creak_pitch_scale"] = creak_pitch
	_creak_audio_dict["wind_whoosh_level"] = wind_level
	_creak_audio_dict["pump_window_strength"] = window_strength
	_creak_audio_dict["pump_resonance"] = _last_pump_resonance
	_creak_audio_dict["recommended_pump_dir"] = recommended_dir
	_creak_audio_dict["in_sweet_spot_launch"] = in_sweet
	_creak_audio_dict["at_launch_sweet_spot"] = in_sweet
	_creak_audio_dict["angular_speed"] = angular_speed
	return _creak_audio_dict


func _trigger_seat_dip(impulse_offset: float) -> void:
	if impulse_offset <= 0.0:
		return
	wake_swing()
	_seat_dip_vel = clampf(_seat_dip_vel + impulse_offset * 14.0, -0.6, 1.4)
	_seat_dip_offset = clampf(_seat_dip_offset + impulse_offset * 0.25, 0.0, SEAT_DIP_MAX_OFFSET)


func _update_seat_micro_dip(delta: float) -> void:
	if absf(_seat_dip_offset) < 0.0002 and absf(_seat_dip_vel) < 0.001:
		_seat_dip_offset = 0.0
		_seat_dip_vel = 0.0
		return
	var acc := -SEAT_DIP_STIFFNESS * _seat_dip_offset - SEAT_DIP_DAMPING * _seat_dip_vel
	_seat_dip_vel += acc * delta
	_seat_dip_offset = clampf(_seat_dip_offset + _seat_dip_vel * delta, -0.012, SEAT_DIP_MAX_OFFSET)


func _update_rope_tautness(eff_len: float) -> void:
	# Centrifugal + gravity radial load stretches rope slightly at bottom and relaxes at weightless apex.
	var radial_load := maxf(0.0, cos(_swing_angle) + (eff_len * _angular_velocity * _angular_velocity) / GRAVITY)
	var load_norm := clampf((radial_load - 0.55) / 1.45, 0.0, 1.0)
	var rider_mult := 1.0 if is_mounted() else 0.35
	_rope_tautness_stretch = load_norm * ROPE_TAUTNESS_MAX_STRETCH * rider_mult


func _compute_pump_window_strength() -> float:
	if not is_mounted():
		return 0.0
	var bottom_window := clampf(cos(_swing_angle), 0.0, 1.0)
	var speed_factor := clampf(absf(_angular_velocity) / 1.4, 0.2, 1.0)
	var base_window := clampf(pow(bottom_window, 1.6) * speed_factor, 0.0, 1.0)
	# Also highlight turning-point kick window when swing pauses near an apex.
	if absf(_angular_velocity) < 0.22 and absf(_swing_angle) > 0.18:
		base_window = maxf(base_window, 0.62)
	return clampf(maxf(base_window, _last_pump_resonance), 0.0, 1.0)


func _update_shackle_rhythm_pulse(delta: float) -> void:
	var target := _compute_pump_window_strength()
	var rate := 10.0 if target > _shackle_pulse_level else 6.0
	_shackle_pulse_level = move_toward(_shackle_pulse_level, target, rate * delta)
	if _shackle_pulse_level < 0.005 and target <= 0.0:
		_shackle_pulse_level = 0.0

	var sweet_target := _compute_sweet_spot_factor() if is_mounted() else 0.0
	var sweet_rate := 14.0 if sweet_target > _shackle_sweet_spot_glint else 8.0
	_shackle_sweet_spot_glint = move_toward(_shackle_sweet_spot_glint, sweet_target, sweet_rate * delta)
	if _shackle_sweet_spot_glint < 0.005 and sweet_target <= 0.0:
		_shackle_sweet_spot_glint = 0.0

	_apply_shackle_pulse_material(_shackle_pulse_level, _shackle_sweet_spot_glint)


func _apply_shackle_pulse_material(pulse: float, sweet_glint: float = 0.0) -> void:
	if _mat_shackle_brass == null:
		return
	var p := clampf(pulse, 0.0, 1.0)
	var g := clampf(sweet_glint, 0.0, 1.0)
	if absf(p - _last_applied_shackle_pulse) < 0.002 and absf(g - _last_applied_sweet_glint) < 0.002:
		return
	_last_applied_shackle_pulse = p
	_last_applied_sweet_glint = g
	var combined := maxf(p, g)
	if combined > 0.01:
		var warm_copper := Color(0.92, 0.64, 0.24, 1.0)
		var sweet_gold := Color(1.0, 0.84, 0.46, 1.0)
		_mat_shackle_brass.emission_enabled = true
		_mat_shackle_brass.emission = warm_copper.lerp(sweet_gold, g)
		_mat_shackle_brass.emission_energy_multiplier = maxf(p * SHACKLE_PULSE_MAX_EMISSION, g * SHACKLE_SWEET_SPOT_EMISSION)
		_mat_shackle_brass.roughness = clampf(0.30 - p * 0.08 - g * 0.06, 0.16, 0.30)
	else:
		_mat_shackle_brass.emission_enabled = false
		_mat_shackle_brass.emission_energy_multiplier = 0.0
		_mat_shackle_brass.roughness = 0.30


func get_effective_rope_length() -> float:
	if _built:
		return _cached_eff_len
	var max_safe_len := maxf(frame_height - CROSSBAR_SECTION * 0.5 - MIN_GROUND_CLEARANCE, 0.65)
	return clampf(rope_length, 0.65, max_safe_len)


func get_pivot_local_height() -> float:
	return frame_height - CROSSBAR_SECTION * 0.5


func get_seat_world_position() -> Vector3:
	if is_instance_valid(_seat_root) and is_inside_tree():
		return _seat_root.global_position
	var eff_len := get_effective_rope_length()
	var local_pos := Vector3(0.0, get_pivot_local_height() - eff_len * cos(_swing_angle), -eff_len * sin(_swing_angle))
	return global_transform * local_pos if is_inside_tree() else position + local_pos


func get_seat_tangential_velocity() -> Vector3:
	var eff_len := get_effective_rope_length()
	# Differentiate the seat position about both pivot axes, including
	# sideways impacts during the throw.
	var along := eff_len * cos(_lateral_angle) * _angular_velocity
	var lateral := eff_len * sin(_lateral_angle) * _lateral_omega
	var local_vel := Vector3(
		eff_len * cos(_lateral_angle) * _lateral_omega,
		sin(_swing_angle) * along + cos(_swing_angle) * lateral,
		-cos(_swing_angle) * along + sin(_swing_angle) * lateral
	)
	if is_inside_tree():
		return global_transform.basis.orthonormalized() * local_vel
	return basis.orthonormalized() * local_vel


func get_interactable() -> Node:
	return _interactable


func get_mount_action_id() -> String:
	return "mount_swing::" + str(get_instance_id())


func resolve_title() -> String:
	var resolved := _resolve_localized_text(title_key)
	if resolved == title_key and title_key == "[ID:prop_swing_title]":
		return "木秋千"
	return resolved


func resolve_verb() -> String:
	var resolved := _resolve_localized_text(verb_key)
	if resolved == verb_key and verb_key == "[ID:prop_swing_sit]":
		return "坐上"
	return resolved


func get_rider_forward() -> Vector3:
	return _get_swing_forward_world() * _rider_sign


func _get_swing_forward_world() -> Vector3:
	var b := global_transform.basis.orthonormalized() if is_inside_tree() else basis.orthonormalized()
	var fwd := -b.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 1e-6 else Vector3.FORWARD


func _get_seat_tangent_unit_world() -> Vector3:
	# Unit tangent along increasing theta (+theta moves toward -Z at bottom, +Y/-Z on upswing).
	var local_t := Vector3(0.0, sin(_swing_angle), -cos(_swing_angle)).normalized()
	var b := global_transform.basis.orthonormalized() if is_inside_tree() else basis.orthonormalized()
	return (b * local_t).normalized()


func _get_seat_lateral_unit_world() -> Vector3:
	# Unit lateral tangent along increasing Z-axis sway (+phi moves seat toward +X).
	var local_lat := Vector3(cos(_lateral_angle), sin(_lateral_angle), 0.0).normalized()
	var b := global_transform.basis.orthonormalized() if is_inside_tree() else basis.orthonormalized()
	return (b * local_lat).normalized()


func _restore_player_state(player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	if _saved_player_had_collision and player is CollisionObject3D:
		var col_obj := player as CollisionObject3D
		col_obj.collision_layer = _saved_player_collision_layer
		col_obj.collision_mask = _saved_player_collision_mask
	if player is CharacterBody3D:
		player.set_physics_process(_saved_player_physics_process)
	_saved_player_had_collision = false


func _sync_mounted_player_transform() -> void:
	if not is_mounted() or not is_instance_valid(_seat_mount_anchor) or not is_inside_tree():
		return
	_mounted_player.global_position = _seat_mount_anchor.global_position
	# Keep player facing the swing's forward direction (-Z) while tilting subtly with the seat.
	var seat_basis := _seat_root.global_transform.basis.orthonormalized()
	var forward_flat := get_rider_forward()
	var yaw_basis := Basis.looking_at(forward_flat, Vector3.UP)
	if "body_yaw" in _mounted_player:
		var target_yaw := atan2(-forward_flat.x, -forward_flat.z)
		_mounted_player.set("body_yaw", target_yaw)
	else:
		# For generic CharacterBody3D/Node3D, blend subtle seat pitch with upright yaw.
		_mounted_player.global_transform.basis = yaw_basis.slerp(seat_basis, 0.35)


func _poll_pump_input() -> float:
	var val := 0.0
	if InputMap.has_action(&"move_up") and Input.is_action_pressed(&"move_up"):
		val += 1.0
	elif Input.is_physical_key_pressed(KEY_W):
		val += 1.0
	if InputMap.has_action(&"move_down") and Input.is_action_pressed(&"move_down"):
		val -= 1.0
	elif Input.is_physical_key_pressed(KEY_S):
		val -= 1.0
	return clampf(val, -1.0, 1.0)


func _is_jump_pressed() -> bool:
	if InputMap.has_action(&"jump") and Input.is_action_pressed(&"jump"):
		return true
	return Input.is_physical_key_pressed(KEY_SPACE)


func _is_interact_pressed() -> bool:
	if InputMap.has_action(&"interact") and Input.is_action_pressed(&"interact"):
		return true
	return Input.is_physical_key_pressed(KEY_E)


func _tick_impact_cooldowns(delta: float) -> void:
	if _impact_cooldowns.is_empty():
		return
	_expired_cooldown_keys.clear()
	for key in _impact_cooldowns:
		var rem: float = float(_impact_cooldowns[key]) - delta
		if rem <= 0.0:
			_expired_cooldown_keys.append(int(key))
		else:
			_impact_cooldowns[key] = rem
	for key in _expired_cooldown_keys:
		_impact_cooldowns.erase(key)


func _on_impact_area_body_entered(body: Node3D) -> void:
	if body == null or body == _seat_body or is_ancestor_of(body):
		return
	_overlapping_body_count += 1
	wake_swing()
	_handle_body_impact(body)


func _on_impact_area_body_exited(body: Node3D) -> void:
	if body == null or body == _seat_body or is_ancestor_of(body):
		return
	_overlapping_body_count = maxi(0, _overlapping_body_count - 1)


func _poll_overlapping_impacts() -> void:
	if _overlapping_body_count <= 0 or not is_instance_valid(_impact_area) or not _impact_area.monitoring:
		return
	for body in _impact_area.get_overlapping_bodies():
		if body is Node3D:
			_handle_body_impact(body as Node3D)


func _handle_body_impact(body: Node3D) -> void:
	if body == null or not is_instance_valid(body):
		return
	if body == _seat_body or body == _mounted_player or is_ancestor_of(body):
		return

	var body_id := body.get_instance_id()
	if _impact_cooldowns.has(body_id):
		return

	var body_vel := Vector3.ZERO
	var body_mass := 10.0
	var is_rigid := false

	if body is RigidBody3D:
		var rb := body as RigidBody3D
		if rb.freeze:
			return
		body_vel = rb.linear_velocity
		body_mass = clampf(rb.mass, 0.5, 80.0)
		is_rigid = true
	elif body is CharacterBody3D:
		var cb := body as CharacterBody3D
		body_vel = cb.velocity
		body_mass = 55.0
	else:
		return

	var delta_omega := _apply_velocity_impact_core(body_mass, body_vel, is_rigid, body)
	if absf(delta_omega) < 0.02 and absf(_lateral_omega) < 0.02:
		return

	_impact_cooldowns[body_id] = IMPACT_COOLDOWN_SEC
	swing_impacted.emit(body, delta_omega)


func _apply_velocity_impact_core(
	body_mass: float,
	body_vel: Vector3,
	is_rigid: bool,
	body_node: Node3D
) -> float:
	var seat_vel := get_seat_tangential_velocity()
	var rel_vel := body_vel - seat_vel
	var tangent_world := _get_seat_tangent_unit_world()
	var lateral_world := _get_seat_lateral_unit_world()
	var v_rel_t := rel_vel.dot(tangent_world)
	var v_rel_lat := rel_vel.dot(lateral_world)
	if absf(v_rel_t) < 0.18 and absf(v_rel_lat) < 0.22:
		return 0.0

	# Mass-differentiated impact profile:
	#   - Light props (<=5kg, e.g., 4kg 40x40 ball): crisp, lively bounce & snappy swing kick.
	#   - Medium props (5-15kg, e.g., 8kg 40x40 crate): solid, weighty push.
	#   - Heavy props (>15kg) / walking player: steady damped transfer.
	var eff_restitution := 0.25
	var coupling_scale := 1.0
	if is_rigid:
		if body_mass <= 5.0:
			eff_restitution = 0.56
			coupling_scale = 1.12
		elif body_mass <= 15.0:
			eff_restitution = 0.34
			coupling_scale = 1.00
		else:
			eff_restitution = 0.22
			coupling_scale = 0.85

	var eff_len := get_effective_rope_length()
	var seat_eff_mass := SEAT_MASS_EMPTY + (RIDER_MASS_DEFAULT if is_mounted() else 0.0)
	var mass_ratio := body_mass / (body_mass + seat_eff_mass)

	var raw_delta_v_seat := (1.0 + eff_restitution) * coupling_scale * mass_ratio * v_rel_t
	var raw_delta_omega := raw_delta_v_seat / eff_len
	# Smooth hyperbolic tangent saturation prevents hyper-velocity bodies from blowing up angular speed.
	var delta_omega := MAX_IMPACT_OMEGA * tanh(raw_delta_omega / MAX_IMPACT_OMEGA)

	var raw_delta_v_lat := (1.0 + eff_restitution) * coupling_scale * mass_ratio * v_rel_lat * LATERAL_IMPULSE_COUPLING
	var raw_delta_lat_omega := raw_delta_v_lat / eff_len
	var delta_lat_omega := MAX_IMPACT_LAT_OMEGA * tanh(raw_delta_lat_omega / MAX_IMPACT_LAT_OMEGA)

	if absf(delta_omega) < 0.02 and absf(delta_lat_omega) < 0.02:
		return 0.0

	if absf(delta_omega) >= 0.02:
		apply_angular_impulse(delta_omega)
	if absf(delta_lat_omega) >= 0.02:
		apply_lateral_impulse(delta_lat_omega)

	var hit_strength := clampf((absf(delta_omega) + absf(delta_lat_omega) * 0.5) / 2.2, 0.15, 1.0)
	_trigger_seat_dip(clampf(hit_strength * 0.042, 0.012, 0.045))
	_last_haptic_impulse = maxf(_last_haptic_impulse, hit_strength)

	# Apply realistic reaction impulse back onto colliding RigidBody3D (e.g. 40x40 ball/crate).
	if is_rigid and body_node is RigidBody3D:
		var rb_hit := body_node as RigidBody3D
		if not rb_hit.freeze:
			rb_hit.sleeping = false
			var clamped_dv_seat := delta_omega * eff_len
			var clamped_dv_lat := delta_lat_omega * eff_len
			var reaction_j := (-tangent_world * clamped_dv_seat - lateral_world * clamped_dv_lat) * (body_mass * 0.55)
			rb_hit.apply_central_impulse(reaction_j)

	return delta_omega


func _init_materials() -> void:
	if _mat_walnut == null:
		_mat_walnut = Finish.wood(Finish.frame)
	if _mat_seat_wood == null:
		_mat_seat_wood = Finish.wood(Finish.board)
	if _mat_brass == null:
		_mat_brass = Finish.hardware()
	if _mat_shackle_brass == null:
		_mat_shackle_brass = _make_mat(Color(0.76, 0.60, 0.28, 1.0), 0.84, 0.30)
	if _mat_iron == null:
		_mat_iron = Finish.finish(Finish.iron, 0.69, 0.46)
	if _mat_rope == null:
		_mat_rope = Finish.finish(Finish.cord, 0.0, 0.86)


func _rebuild_swing() -> void:
	_built = true
	_init_materials()
	var max_safe_len := maxf(frame_height - CROSSBAR_SECTION * 0.5 - MIN_GROUND_CLEARANCE, 0.65)
	_cached_eff_len = clampf(rope_length, 0.65, max_safe_len)

	# Disconnect signal and purge all generated subtrees cleanly (leak-free under repeated @tool edits).
	if is_instance_valid(_impact_area):
		if _impact_area.body_entered.is_connected(_on_impact_area_body_entered):
			_impact_area.body_entered.disconnect(_on_impact_area_body_entered)
		if _impact_area.body_exited.is_connected(_on_impact_area_body_exited):
			_impact_area.body_exited.disconnect(_on_impact_area_body_exited)
	_overlapping_body_count = 0

	var to_remove: Array[Node] = []
	for child in get_children():
		if child.has_meta(&"swing_generated") or child.name == "FrameRoot" or child.name == "PendulumPivot":
			to_remove.append(child)
	for old in to_remove:
		remove_child(old)
		old.queue_free()

	_frame_root = null
	_pendulum_pivot = null
	_seat_root = null
	_seat_mount_anchor = null
	_seat_body = null
	_impact_area = null

	_build_a_frame()
	_build_pendulum_assembly()
	_apply_pendulum_pose()
	_sync_seat_collision_for_mount_state()
	_sync_mounted_player_transform()
	_sync_interactable()
	_evaluate_sleep_state()


func _build_a_frame() -> void:
	_frame_root = Node3D.new()
	_frame_root.name = "FrameRoot"
	_frame_root.set_meta(&"whitebox_preserve", true)
	_frame_root.set_meta(&"swing_generated", true)
	add_child(_frame_root)

	var frame_span := maxf(seat_width + 1.08, frame_height * 0.22)
	var half_span := frame_span * 0.5
	var crossbar_len := frame_span + 0.36
	var post := maxf(LEG_SECTION, frame_height * 0.014)
	var splay_z := frame_height * 0.34
	var pivot_y := get_pivot_local_height()

	# 1. Top dark walnut crossbar (with StaticBody3D collision on World layer)
	_add_static_box(
		_frame_root,
		"TopCrossbar",
		Vector3(crossbar_len, CROSSBAR_SECTION, CROSSBAR_SECTION),
		Vector3(0.0, frame_height, 0.0),
		_mat_walnut
	)

	# 2. Decorative aged-brass crossbar end-caps (strictly proud of crossbar by 0.004m -> zero Z-fighting)
	var cap_w := 0.042
	var cap_sec := CROSSBAR_SECTION + 0.008
	for sx in [-1.0, 1.0]:
		var tag := "R" if sx > 0.0 else "L"
		_add_mesh_box(
			_frame_root,
			"CrossbarBrassCap_%s" % tag,
			Vector3(cap_w, cap_sec, cap_sec),
			Vector3(sx * (crossbar_len * 0.5 - cap_w * 0.35), frame_height, 0.0),
			_mat_brass
		)

	# 3. Four slanted A-frame walnut legs (LEG_SECTION 0.095 < CROSSBAR_SECTION 0.12 -> zero Z-fighting)
	var leg_top_y := pivot_y + 0.015
	var leg_bottom_y := 0.045
	for sx: float in [-1.0, 1.0]:
		var side_tag := "R" if sx > 0.0 else "L"
		var x_pos: float = sx * half_span
		for sz: float in [-1.0, 1.0]:
			var fb_tag := "Back" if sz > 0.0 else "Front"
			var p_top := Vector3(x_pos, leg_top_y, 0.0)
			var p_bot := Vector3(x_pos, leg_bottom_y, sz * splay_z)
			var seg := p_top - p_bot
			var seg_len := seg.length()
			var mid := (p_top + p_bot) * 0.5
			var tilt_x := atan2(-sz * splay_z, leg_top_y - leg_bottom_y)
			_add_static_box(
				_frame_root,
				"Leg_%s_%s" % [side_tag, fb_tag],
				Vector3(post, seg_len, post),
				mid,
				_mat_walnut,
				Vector3(tilt_x, 0.0, 0.0)
			)

			# Forged-iron ground foot shoe (0.13 > LEG_SECTION 0.095 -> zero Z-fighting)
			_add_mesh_box(
				_frame_root,
				"FootShoe_%s_%s" % [side_tag, fb_tag],
				Vector3(post + 0.037, 0.06, post + 0.037),
				Vector3(x_pos, 0.03, sz * splay_z),
				_mat_iron
			)

		# Side horizontal tie-beam (section 0.072 < LEG_SECTION 0.095 -> zero Z-fighting)
		var tie_y := frame_height * 0.36
		var frac := clampf((leg_top_y - tie_y) / maxf(leg_top_y - leg_bottom_y, 0.1), 0.1, 0.9)
		var tie_span_z := 2.0 * splay_z * frac
		_add_static_box(
			_frame_root,
			"SideTieBeam_%s" % side_tag,
			Vector3(0.072, 0.072, tie_span_z),
			Vector3(x_pos, tie_y, 0.0),
			_mat_walnut
		)

		# Apex brass reinforcement collar (0.132 > CROSSBAR_SECTION 0.12 -> zero Z-fighting)
		_add_mesh_box(
			_frame_root,
			"ApexBrassCollar_%s" % side_tag,
			Vector3(0.128, CROSSBAR_SECTION + 0.012, CROSSBAR_SECTION + 0.012),
			Vector3(x_pos, frame_height, 0.0),
			_mat_brass
		)

	# 4. Aged-brass suspension shackles mounted on the crossbar above left/right ropes
	var rope_half_x := seat_width * 0.44
	for sx: float in [-1.0, 1.0]:
		var tag := "R" if sx > 0.0 else "L"
		var rx: float = sx * rope_half_x
		_add_mesh_box(
			_frame_root,
			"PivotCollar_%s" % tag,
			Vector3(0.052, CROSSBAR_SECTION + 0.014, CROSSBAR_SECTION + 0.014),
			Vector3(rx, frame_height, 0.0),
			_mat_brass
		)
		_add_mesh_torus(
			_frame_root,
			"PivotShackle_%s" % tag,
			0.014,
			0.026,
			Vector3(rx, pivot_y - 0.012, 0.0),
			_mat_shackle_brass,
			Vector3(PI * 0.5, PI * 0.5, 0.0)
		)


func _build_pendulum_assembly() -> void:
	var eff_len := get_effective_rope_length()
	var rope_half_x := seat_width * 0.44

	_pendulum_pivot = Node3D.new()
	_pendulum_pivot.name = "PendulumPivot"
	_pendulum_pivot.position = Vector3(0.0, get_pivot_local_height(), 0.0)
	_pendulum_pivot.set_meta(&"whitebox_preserve", true)
	_pendulum_pivot.set_meta(&"swing_generated", true)
	add_child(_pendulum_pivot)

	# 1. Left & right suspension lines (hemp rope or interlocking iron/brass chain)
	for sx: float in [-1.0, 1.0]:
		var tag := "R" if sx > 0.0 else "L"
		var rx: float = sx * rope_half_x
		if suspension_style == "chain":
			_build_chain_line(_pendulum_pivot, "Chain_%s" % tag, rx, eff_len)
		else:
			_build_rope_line(_pendulum_pivot, "Rope_%s" % tag, rx, eff_len)

	# 2. Seat visual & mount root at bottom of ropes
	_seat_root = Node3D.new()
	_seat_root.name = "SeatRoot"
	_seat_root.position = Vector3(0.0, -eff_len, 0.0)
	_seat_root.set_meta(&"whitebox_preserve", true)
	_pendulum_pivot.add_child(_seat_root)

	# Main walnut seat plank
	_add_mesh_box(
		_seat_root,
		"SeatPlank",
		Vector3(seat_width, SEAT_THICKNESS, SEAT_DEPTH),
		Vector3.ZERO,
		_mat_seat_wood
	)

	# Two aged-brass binding straps + eye-bolts (proud by 0.003m -> zero Z-fighting)
	for sx: float in [-1.0, 1.0]:
		var tag := "R" if sx > 0.0 else "L"
		var rx: float = sx * rope_half_x
		_add_mesh_box(
			_seat_root,
			"SeatBrassStrap_%s" % tag,
			Vector3(0.044, SEAT_THICKNESS + 0.006, SEAT_DEPTH + 0.006),
			Vector3(rx, 0.0, 0.0),
			_mat_brass
		)
		_add_mesh_torus(
			_seat_root,
			"SeatEyeBolt_%s" % tag,
			0.011,
			0.021,
			Vector3(rx, SEAT_THICKNESS * 0.5 + 0.016, 0.0),
			_mat_brass,
			Vector3(PI * 0.5, 0.0, 0.0)
		)

	# Rider mount anchor positioned cleanly on top of the seat board
	_seat_mount_anchor = Marker3D.new()
	_seat_mount_anchor.name = "SeatMountAnchor"
	_seat_mount_anchor.position = Vector3(0.0, SEAT_THICKNESS * 0.5 + 0.02, 0.0)
	_seat_root.add_child(_seat_mount_anchor)

	# 3. Physics seat collider (AnimatableBody3D synced in _apply_pendulum_pose)
	_seat_body = AnimatableBody3D.new()
	_seat_body.name = "SeatBody"
	_seat_body.sync_to_physics = false
	_seat_body.set_meta(&"whitebox_preserve", true)
	var seat_col := CollisionShape3D.new()
	seat_col.name = "SeatCollision"
	var seat_shape := BoxShape3D.new()
	seat_shape.size = Vector3(seat_width, SEAT_THICKNESS, SEAT_DEPTH)
	seat_col.shape = seat_shape
	_seat_body.add_child(seat_col)
	_seat_root.add_child(_seat_body)

	# 4. External impact Area3D (detects thrown 40x40 balls/crates & walking players)
	_impact_area = Area3D.new()
	_impact_area.name = "ImpactArea"
	_impact_area.collision_layer = LAYER_TRIGGERS
	_impact_area.collision_mask = LAYER_PLAYER | LAYER_PROPS
	_impact_area.monitorable = false
	_impact_area.monitoring = true
	var area_col := CollisionShape3D.new()
	area_col.name = "ImpactShape"
	var area_shape := BoxShape3D.new()
	area_shape.size = Vector3(seat_width + 0.14, 0.26, SEAT_DEPTH + 0.16)
	area_col.shape = area_shape
	area_col.position = Vector3(0.0, 0.06, 0.0)
	_impact_area.add_child(area_col)
	_impact_area.body_entered.connect(_on_impact_area_body_entered)
	_impact_area.body_exited.connect(_on_impact_area_body_exited)
	_seat_root.add_child(_impact_area)


func _build_rope_line(parent: Node3D, node_name: String, x_pos: float, eff_len: float) -> void:
	var radius := clampf(eff_len * 0.0015, 0.013, 0.035)
	var rope_len := maxf(eff_len - SEAT_THICKNESS * 0.5 - 0.024, 0.2)
	var rope_mid_y := -0.012 - rope_len * 0.5
	_add_mesh_cyl(
		parent,
		node_name,
		radius,
		radius,
		rope_len,
		Vector3(x_pos, rope_mid_y, 0.0),
		_mat_rope,
		12
	)
	# Top and bottom brass ferrules
	_add_mesh_cyl(
		parent,
		node_name + "_TopFerrule",
		radius + 0.006,
		radius + 0.006,
		0.044,
		Vector3(x_pos, -0.042, 0.0),
		_mat_brass,
		12
	)
	_add_mesh_cyl(
		parent,
		node_name + "_BottomFerrule",
		radius + 0.006,
		radius + 0.006,
		0.044,
		Vector3(x_pos, -eff_len + SEAT_THICKNESS * 0.5 + 0.048, 0.0),
		_mat_brass,
		12
	)


func _build_chain_line(parent: Node3D, node_name: String, x_pos: float, eff_len: float) -> void:
	var usable_len := maxf(eff_len - SEAT_THICKNESS * 0.5 - 0.036, 0.2)
	var link_pitch := 0.056
	var count := maxi(int(floor(usable_len / link_pitch)), 4)
	var actual_pitch := usable_len / float(count)
	var holder := Node3D.new()
	holder.name = node_name
	holder.set_meta(&"whitebox_preserve", true)
	parent.add_child(holder)

	for i in range(count):
		var ly := -0.024 - actual_pitch * (float(i) + 0.5)
		var rot_y := 0.0 if (i % 2 == 0) else PI * 0.5
		var mat := _mat_iron if (i % 2 == 0) else _mat_brass
		var link := _add_mesh_torus(
			holder,
			"Link_%d" % i,
			0.012,
			0.022,
			Vector3(x_pos, ly, 0.0),
			mat,
			Vector3(PI * 0.5, rot_y, 0.0)
		)
		link.scale = Vector3(0.85, 0.85, 1.42)


func _apply_pendulum_pose() -> void:
	var eff_len := get_effective_rope_length()
	var visual_len := eff_len + _seat_dip_offset + _rope_tautness_stretch
	if is_instance_valid(_pendulum_pivot):
		_pendulum_pivot.rotation = Vector3(_swing_angle, 0.0, _lateral_angle)
	if is_instance_valid(_seat_root):
		_seat_root.position.y = -visual_len
		# A pivoting seat stays under the upright rider even over the top.
		_seat_root.rotation.x = -_swing_angle + 0.14 * sin(_swing_angle)
	if is_instance_valid(_interactable) and is_instance_valid(_seat_root):
		var sin_t := sin(_swing_angle)
		var cos_t := cos(_swing_angle)
		var sin_l := sin(_lateral_angle)
		var cos_l := cos(_lateral_angle)
		var seat_local_x := visual_len * sin_l
		var seat_local_y := get_pivot_local_height() - visual_len * cos_t * cos_l
		var seat_local_z := -visual_len * sin_t * cos_l
		_interactable.set("anchor_offset", Vector3(seat_local_x, seat_local_y + 0.36, seat_local_z))


func _sync_seat_collision_for_mount_state() -> void:
	if not is_instance_valid(_seat_body):
		return
	if is_mounted():
		# While player sits on the seat, keep seat solid to world/props but non-blocking to player layer.
		_seat_body.collision_layer = LAYER_PROPS
		_seat_body.collision_mask = LAYER_WORLD | LAYER_PROPS
	else:
		_seat_body.collision_layer = LAYER_PROPS
		_seat_body.collision_mask = LAYER_WORLD | LAYER_PROPS


func _sync_interactable() -> void:
	_interactable = get_node_or_null("Interactable")
	if _interactable == null:
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var resolved_verb := resolve_verb()
	var rest_seat_y := get_pivot_local_height() - get_effective_rope_length()

	_interactable.set("interactable_id", "swing_%d" % get_instance_id())
	_interactable.set("action_id", get_mount_action_id())
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title if resolved_title != "木秋千" else "Wooden Swing")
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb if resolved_verb != "坐上" else "Sit")
	_interactable.set("anchor_offset", Vector3(0.0, rest_seat_y + 0.36, 0.0))
	_interactable.set("dist_selected", 2.8)
	_interactable.set("dist_activatable", 4.2)
	_interactable.set("enabled", not is_mounted())


func _resolve_localized_text(key: String) -> String:
	if key.is_empty():
		return ""
	var translated: String = tr(key)
	if translated == key:
		translated = preload("res://framework/ui/R18n.gd").t(key)
	return translated if not translated.is_empty() else key


static func _make_mat(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


static func _add_mesh_box(
	parent: Node,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_rad: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot_rad
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_static_box(
	parent: Node,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_rad: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation = rot_rad
	body.collision_layer = LAYER_WORLD
	body.collision_mask = LAYER_WORLD | LAYER_PLAYER | LAYER_PROPS
	body.set_meta(&"whitebox_preserve", true)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)

	parent.add_child(body)
	return body


static func _add_mesh_cyl(
	parent: Node,
	node_name: String,
	top_r: float,
	bottom_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segments: int = 12
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = segments
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_mesh_torus(
	parent: Node,
	node_name: String,
	inner_r: float,
	outer_r: float,
	pos: Vector3,
	mat: Material,
	rot_rad: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 16
	tm.ring_segments = 10
	mi.mesh = tm
	mi.position = pos
	mi.rotation = rot_rad
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi
