@tool
class_name PulleyBasket
extends Node3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s industrial/harbor twin-pulley counterweight basket mechanism.
## Left end: open-top catch basket (AnimatableBody3D, sync_to_physics = true) with
## flared funnel rim, catch velocity absorption damping, visual-only damped sway
## on BasketVisualPivot, and an internal WeightSensorArea.
## Right end: cast-iron counterweight / lift platform (AnimatableBody3D, sync_to_physics = true)
## with overhead spring-damped brass WeightDialGauge, spatially separated RatchetReleaseLever
## on the right stanchion (zero E-key conflict with basket cargo), cross-prop thrown impact
## protocol, get_effective_weight_kg() support, and zero-alloc interaction telemetry.

signal weight_changed(total_mass: float, ratio: float)
signal threshold_crossed(activated: bool)
signal basket_item_caught(body: Node3D)
signal ratchet_lock_changed(locked: bool)

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")
const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")

const PROP_KIND: StringName = &"pulley_basket"

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_PROPS: int = 4
const SENSOR_COLLISION_MASK: int = LAYER_WORLD | LAYER_PLAYER | LAYER_PROPS
const BODY_COLLISION_MASK: int = LAYER_WORLD | LAYER_PLAYER | LAYER_PROPS

const PULLEY_WHEEL_RADIUS: float = 0.22
const PULLEY_WHEEL_WIDTH: float = 0.07
const ROPE_RADIUS: float = 0.018
const BASKET_FLOOR_THICKNESS: float = 0.08
const BASKET_FLOOR_COL_THICKNESS: float = 0.16
const BASKET_WALL_THICKNESS: float = 0.06
const BASKET_WALL_HEIGHT: float = 0.52
const BASKET_FUNNEL_SLANT_LEN: float = 0.24
const BASKET_FUNNEL_THICKNESS: float = 0.036
const BASKET_FUNNEL_ANGLE_DEG: float = 34.0
const BASKET_BRIDLE_HEIGHT: float = 1.28
const COUNTERWEIGHT_WIDTH: float = 0.78
const COUNTERWEIGHT_HEIGHT: float = 0.94
const COUNTERWEIGHT_SHACKLE_HEIGHT: float = 1.06
const THRESHOLD_HYSTERESIS: float = 0.04
const RATIO_EPSILON: float = 0.0005
const VELOCITY_EPSILON: float = 0.001
const IMPACT_DECAY_RATE: float = 1.4
const RATCHET_PULSE_DECAY_RATE: float = 4.5
const HAPTIC_DECAY_RATE: float = 3.2
const CATCH_SETTLE_DURATION: float = 0.45
const CATCH_HORIZONTAL_DAMP_RATE: float = 6.5
const CATCH_MAX_UPWARD_BOUNCE_MPS: float = 0.85
const GAUGE_MIN_DEG: float = 120.0
const GAUGE_MAX_DEG: float = -120.0
const GAUGE_SPRING_STIFFNESS: float = 52.0
const GAUGE_SPRING_DAMPING: float = 9.5
const GAUGE_OVERSHOOT_MARGIN_DEG: float = 10.0
const GAUGE_MAX_NEEDLE_VEL_DEG: float = 900.0
const MAX_PHYSICS_STEP_DELTA: float = 0.05
const MAX_IMPACT_SPEED_MPS: float = 40.0
const SENSOR_POLL_INTERVAL_TICKS: int = 6

# Wave 6B-7: Inertia-scaled SecondOrderDynamics, viscoelastic soft-stop detents & rider stability
const BASE_SPRING_FREQ_HZ: float = 1.05
const BASE_SPRING_ZETA: float = 0.56
const BASE_SPRING_RESPONSE: float = 0.65
const SOFT_STOP_ZONE: float = 0.07
const SOFT_STOP_CUSHION_DAMP: float = 7.5
const RIDER_MAX_SWAY_DEG: float = 2.4
const STOP_REBOUND_MAX_M: float = 0.045

@export_group("Counterweight Physics")
@export_range(1.0, 200.0, 0.5) var counterweight_mass: float = 10.0:
	set(v):
		counterweight_mass = maxf(0.5, v)
		_recompute_target_ratio(false)
		_update_gauge_target_angle()

@export_range(0.5, 1.2, 0.05) var balance_mass_factor: float = 0.75:
	set(v):
		balance_mass_factor = clampf(v, 0.5, 1.2)
		_recompute_target_ratio(false)
		if is_node_ready():
			_rebuild_mechanism()

@export_range(0.5, 8.0, 0.1) var travel_distance: float = 2.6:
	set(v):
		travel_distance = maxf(0.5, v)
		if is_node_ready():
			_rebuild_mechanism()

@export_range(0.1, 0.98, 0.02) var threshold_ratio: float = 0.75:
	set(v):
		threshold_ratio = clampf(v, 0.1, 0.98)

@export var ratchet_lock_on_threshold: bool = false:
	set(v):
		ratchet_lock_on_threshold = v
		if not ratchet_lock_on_threshold and _ratchet_locked:
			release_ratchet_lock()

@export_range(10.0, 150.0, 1.0) var player_mass: float = 65.0

@export_range(2.0, 60.0, 0.5) var spring_stiffness: float = 18.0
@export_range(1.0, 30.0, 0.5) var spring_damping: float = 8.0
@export_range(0.5, 6.0, 0.1) var max_vertical_speed: float = 3.2
@export_range(0.15, 1.0, 0.05) var catch_velocity_retain: float = 0.48

@export_group("Visual Basket Sway")
@export_range(4.0, 40.0, 0.5) var sway_stiffness: float = 22.0
@export_range(1.0, 15.0, 0.5) var sway_damping: float = 4.2
@export_range(2.0, 18.0, 0.5) var max_sway_deg: float = 9.0
@export_range(0.05, 1.5, 0.05) var sway_impulse_scale: float = 0.42

@export_group("Geometry")
@export_range(1.6, 6.0, 0.1) var pulley_span: float = 2.6:
	set(v):
		pulley_span = maxf(1.6, v)
		if is_node_ready():
			_rebuild_mechanism()

@export_range(3.2, 10.0, 0.1) var frame_height: float = 4.4:
	set(v):
		frame_height = maxf(3.2, v)
		if is_node_ready():
			_rebuild_mechanism()

@export_range(0.8, 1.8, 0.04) var basket_inner_width: float = 1.12:
	set(v):
		basket_inner_width = clampf(v, 0.8, 1.8)
		if is_node_ready():
			_rebuild_mechanism()

@export_range(0.05, 1.0, 0.05) var bottom_clearance: float = 0.15:
	set(v):
		bottom_clearance = maxf(0.05, v)
		_pose_dirty = true
		if is_node_ready():
			_apply_kinematic_pose()

@export_group("Linked Gate / Platform")
@export var linked_gate_path: NodePath = NodePath(""):
	set(v):
		linked_gate_path = v
		_unbind_linked_gate()
		_linked_gate_lookup_attempted = false
		if is_node_ready() and is_inside_tree():
			_resolve_linked_gate()

@export var linked_gate_travel_offset: Vector3 = Vector3(0.0, 2.6, 0.0)

# Runtime state
var _built: bool = false
var _total_mass: float = 0.0
var _target_ratio: float = 0.0
var _current_ratio: float = 0.0
var _ratio_velocity: float = 0.0
var _threshold_activated: bool = false
var _ratchet_locked: bool = false
var _tracked_bodies: Dictionary = {}        # int (instance_id) -> Node3D
var _catch_settle_timers: Dictionary = {}   # int (instance_id) -> float (remaining seconds)

# Pre-allocated scratch buffers & telemetry caches for zero-allocation hot paths (Rounds 5 & 7)
var _scratch_overlap_ids: Dictionary = {}
var _scratch_stale_ids: Array[int] = []
var _scratch_expired_timers: Array[int] = []
var _telemetry_audio_cache: Dictionary = {
	"rope_creak": 0.0,
	"chain_volume_norm": 0.0,
	"chain_pitch_scale": 0.78,
	"ratchet_click": 0.0,
	"basket_thud": 0.0,
	"bottom_stop_impact": 0.0,
	"top_stop_impact": 0.0,
}
var _telemetry_cache: Dictionary = {
	"kind": PROP_KIND,
	"active": false,
	"intensity": 0.0,
	"speed": 0.0,
	"audio": {},
	"haptic_impulse": 0.0,
}
var _sensor_dirty: bool = false
var _sensor_poll_tick: int = 0
var _pose_dirty: bool = true

# Visual-only basket sway state (x = rot_x pitch, y = rot_z roll)
var _sway_angle: Vector2 = Vector2.ZERO
var _sway_ang_vel: Vector2 = Vector2.ZERO

# Spring-damped analog brass weight gauge state (Round 7 overshoot)
var _gauge_display_angle_deg: float = GAUGE_MIN_DEG
var _gauge_target_angle_deg: float = GAUGE_MIN_DEG
var _gauge_needle_vel_deg: float = 0.0

# Wave 6B-7: SecondOrderDynamics counterweight spring, soft-stop rebound, rider tracking & rope creak cadence
var _ratio_spring: SpringMath = SpringMath.new(BASE_SPRING_FREQ_HZ, BASE_SPRING_ZETA, BASE_SPRING_RESPONSE, 0.0)
var _stop_rebound_spring: FeelFeedback.SettleSpring = FeelFeedback.SettleSpring.new(4.4, 0.44, 0.9, 0.0)
var _creak_cadence_state: Dictionary = {"dist": 0.0}
var _prev_basket_y: float = 0.0
var _prev_cw_y: float = 0.0
var _has_riding_character: bool = false
var _cw_top_sensor: Area3D = null
var _cw_riders: Dictionary = {}  # int (instance_id) -> CharacterBody3D

# Tactile pulses & audio telemetry transient impacts
var _bottom_stop_impact: float = 0.0
var _top_stop_impact: float = 0.0
var _last_catch_impact: float = 0.0
var _ratchet_click_pulse: float = 0.0
var _haptic_impulse: float = 0.0
var _last_rope_shimmer: float = -1.0
var _at_bottom_stop: bool = false
var _at_top_stop: bool = true

# Linked gate state
var _linked_gate_node: Node3D = null
var _linked_gate_base_pos: Vector3 = Vector3.ZERO
var _linked_gate_bound: bool = false
var _linked_gate_lookup_attempted: bool = false

# Managed scene nodes & dynamic materials
var _structure_root: Node3D = null
var _left_pulley_wheel: Node3D = null
var _right_pulley_wheel: Node3D = null
var _ratchet_pawl_pivot: Node3D = null
var _ratchet_pawl_mat: StandardMaterial3D = null
var _ratchet_lever_root: Node3D = null
var _ratchet_lever_handle: Node3D = null
var _ratchet_interactable: Node = null
var _gauge_needle_pivot: Node3D = null
var _rope_mat: StandardMaterial3D = null
var _left_rope_mesh: MeshInstance3D = null
var _right_rope_mesh: MeshInstance3D = null
var _top_rope_mesh: MeshInstance3D = null
var _basket_body: AnimatableBody3D = null
var _basket_visual_pivot: Node3D = null
var _basket_visual_offset: Node3D = null
var _counterweight_body: AnimatableBody3D = null
var _weight_sensor_area: Area3D = null
var _status_beacon_mat: StandardMaterial3D = null


func _ready() -> void:
	set_meta(&"whitebox_preserve", true)
	_telemetry_cache["audio"] = _telemetry_audio_cache
	_rebuild_mechanism()
	_resolve_linked_gate()
	_pose_dirty = true
	_apply_kinematic_pose()
	_pose_dirty = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_finite(delta) or delta <= 0.0:
		return
	var dt: float = minf(delta, MAX_PHYSICS_STEP_DELTA)

	if (
		_bottom_stop_impact > 0.0
		or _top_stop_impact > 0.0
		or _last_catch_impact > 0.0
		or _ratchet_click_pulse > 0.0
		or _haptic_impulse > 0.0
	):
		_decay_transient_pulses(dt)

	_poll_sensor_if_needed()

	if not _catch_settle_timers.is_empty():
		_step_catch_velocity_damping(dt)

	var kinematic_moved: bool = _step_spring_damper(dt)
	var rebound_active: bool = _step_stop_rebound(dt)
	var sway_moved: bool = _step_visual_sway(dt)
	var gauge_moved: bool = _step_weight_gauge(dt)

	if kinematic_moved or rebound_active or _pose_dirty:
		if is_instance_valid(_basket_body):
			_prev_basket_y = _basket_body.global_position.y
		if is_instance_valid(_counterweight_body):
			_prev_cw_y = _counterweight_body.global_position.y
		_apply_kinematic_pose()
		_pose_dirty = false
		_wake_payload_if_moving()
		_stabilize_riding_characters(dt)
		_update_threshold_state()
		_update_linked_gate()
		_update_rope_tension_shimmer()
		_tick_pulley_creak_audio(dt)
	elif sway_moved and is_instance_valid(_basket_visual_pivot):
		_basket_visual_pivot.rotation = Vector3(_sway_angle.x, 0.0, _sway_angle.y)

	if gauge_moved and is_instance_valid(_gauge_needle_pivot):
		_gauge_needle_pivot.rotation_degrees.z = _gauge_display_angle_deg


## Cross-prop protocol identifier (Round 6).
func get_prop_kind() -> StringName:
	return PROP_KIND


## Cross-prop thrown impact hook (Rounds 6 & 9): sanitizes NAN/INF/extreme velocity & mass,
## imparts visual basket sway, records impact telemetry/haptics, and wakes the 10Hz sensor.
func on_thrown_prop_impact(
	_thrower: Node,
	thrown_body: Node3D,
	impact_velocity: Vector3,
	impact_point: Vector3,
	mass: float
) -> void:
	_sensor_dirty = true
	_sensor_poll_tick = SENSOR_POLL_INTERVAL_TICKS

	var safe_vel: Vector3 = impact_velocity if _is_finite_vec3(impact_velocity) else Vector3.ZERO
	if safe_vel.length_squared() > MAX_IMPACT_SPEED_MPS * MAX_IMPACT_SPEED_MPS:
		safe_vel = safe_vel.normalized() * MAX_IMPACT_SPEED_MPS

	var safe_hit_point: Vector3 = impact_point if _is_finite_vec3(impact_point) else get_basket_drop_target_global_position()

	var effective_mass: float = mass if (is_finite(mass) and mass > 0.0) else 0.0
	if effective_mass <= 0.0 and is_instance_valid(thrown_body):
		effective_mass = _get_body_mass_kg(thrown_body)
	effective_mass = clampf(effective_mass, 0.5, 500.0)

	if is_instance_valid(_basket_body):
		var v_local: Vector3 = _basket_body.global_transform.basis.inverse() * safe_vel
		var local_hit: Vector3 = _basket_body.to_local(safe_hit_point)
		local_hit.x = clampf(local_hit.x, -basket_inner_width, basket_inner_width)
		local_hit.z = clampf(local_hit.z, -basket_inner_width, basket_inner_width)
		var mass_factor: float = clampf(effective_mass / maxf(counterweight_mass, 1.0), 0.30, 1.50)
		var gain: float = sway_impulse_scale * mass_factor

		var lever_pitch: float = clampf(local_hit.z * clampf(-v_local.y, 0.0, 8.0) * 0.14 * mass_factor, -1.2, 1.2)
		var lever_roll: float = clampf(-local_hit.x * clampf(-v_local.y, 0.0, 8.0) * 0.14 * mass_factor, -1.2, 1.2)
		var dv_pitch_x: float = clampf(-v_local.z * gain - lever_pitch, -2.8, 2.8)
		var dv_roll_z: float = clampf(v_local.x * gain + lever_roll, -2.8, 2.8)
		_sway_ang_vel.x = clampf(_sway_ang_vel.x + dv_pitch_x, -3.4, 3.4)
		_sway_ang_vel.y = clampf(_sway_ang_vel.y + dv_roll_z, -3.4, 3.4)

		var impact_mag: float = clampf((v_local.length() / 5.5) * mass_factor, 0.20, 1.0)
		_last_catch_impact = maxf(_last_catch_impact, impact_mag)
		_haptic_impulse = maxf(_haptic_impulse, impact_mag * 0.85)


## Returns true when the mechanism is completely stationary with no active sway, gauge, or pulses.
func is_idle_sleeping() -> bool:
	var effective_target: float = 1.0 if _ratchet_locked else _target_ratio
	return (
		not _pose_dirty
		and absf(effective_target - _current_ratio) < RATIO_EPSILON
		and absf(_ratio_velocity) < VELOCITY_EPSILON
		and _sway_angle == Vector2.ZERO
		and _sway_ang_vel == Vector2.ZERO
		and absf(_gauge_display_angle_deg - _gauge_target_angle_deg) < 0.05
		and absf(_gauge_needle_vel_deg) < 0.1
		and _bottom_stop_impact == 0.0
		and _top_stop_impact == 0.0
		and _last_catch_impact == 0.0
		and _ratchet_click_pulse == 0.0
		and _haptic_impulse == 0.0
		and _catch_settle_timers.is_empty()
		and _stop_rebound_spring.is_settled(0.0, 0.001, 0.005)
	)


## Returns the total measured mass (kg) currently inside the basket.
func get_total_mass() -> float:
	return _total_mass


## Returns the current physical descent ratio of the basket in [0.0, 1.0].
func get_current_ratio() -> float:
	return _current_ratio


## Returns the equilibrium target ratio for the current mass in [0.0, 1.0].
func get_target_ratio() -> float:
	return _target_ratio


## Returns true when the basket has crossed threshold_ratio.
func is_threshold_activated() -> bool:
	return _threshold_activated


## Returns true when the one-way ratchet pawl is currently locking the basket at the bottom.
func is_ratchet_locked() -> bool:
	return _ratchet_locked


## Releases the ratchet one-way lock so the basket can rebound according to current weight.
func release_ratchet_lock() -> void:
	if not _ratchet_locked:
		return
	_ratchet_locked = false
	_pose_dirty = true
	_ratchet_click_pulse = 0.85
	_haptic_impulse = maxf(_haptic_impulse, 0.55)
	_update_beacon_visual()
	_update_ratchet_pawl_visual()
	_sync_ratchet_interactable()
	FeelFeedback.latch(self, get_ratchet_lever_global_position(), &"switch_toggle", 0.45, Vector3.UP, {"mass_kg": 6.0})
	ratchet_lock_changed.emit(false)


## Action ID for the spatially separated right-stanchion ratchet release lever (Round 8).
func get_ratchet_release_action_id() -> String:
	return "release_pulley_ratchet::%d" % get_instance_id()


## World position of the ratchet release lever on the right stanchion (away from basket cargo).
func get_ratchet_lever_global_position() -> Vector3:
	if is_instance_valid(_ratchet_lever_root):
		return _ratchet_lever_root.global_position
	return global_position + Vector3(pulley_span * 0.36, 1.05, 0.0)


func get_ratchet_interactable() -> Node:
	return _ratchet_interactable


## Ergonomic E-key conflict guard (Round 8): returns true only when ratchet is locked,
## the actor is within range of the right-side release lever, and not closer to basket cargo.
func can_interact_ratchet_release(actor_global_pos: Vector3, max_range: float = 1.65) -> bool:
	if not _ratchet_locked:
		return false
	var lever_dist_sq: float = actor_global_pos.distance_squared_to(get_ratchet_lever_global_position())
	if lever_dist_sq > max_range * max_range:
		return false
	var basket_dist_sq: float = actor_global_pos.distance_squared_to(get_basket_drop_target_global_position())
	return lever_dist_sq < basket_dist_sq


## Handles an interact action routed from AcademyLevelBase._on_level_action().
func handle_interact_action(action_id: String) -> bool:
	if action_id == get_ratchet_release_action_id() and _ratchet_locked:
		release_ratchet_lock()
		return true
	return false


## Forces re-resolution of linked_gate_path if the external node was spawned dynamically.
func rebind_linked_gate() -> void:
	_unbind_linked_gate()
	_linked_gate_lookup_attempted = false
	_resolve_linked_gate()
	_update_linked_gate()


## Zero-allocation unified interaction telemetry (Round 7).
## Mutates and returns a reusable Dictionary — do not retain across frames if snapshotting.
func get_interaction_telemetry() -> Dictionary:
	var linear_speed: float = absf(_ratio_velocity) * travel_distance
	var speed_norm: float = clampf(linear_speed / maxf(max_vertical_speed, 0.1), 0.0, 1.0)
	var moving: bool = linear_speed > 0.03
	var chain_vol: float = clampf(pow(speed_norm, 0.7), 0.0, 1.0) if moving else 0.0
	var chain_pitch: float = lerpf(0.78, 1.52, speed_norm)
	var tension_norm: float = clampf(_total_mass / maxf(counterweight_mass, 1.0), 0.0, 1.2)
	var rope_creak: float = clampf(speed_norm * (0.45 + 0.55 * minf(tension_norm, 1.0)), 0.0, 1.0) if moving else 0.0

	_telemetry_audio_cache["rope_creak"] = rope_creak
	_telemetry_audio_cache["chain_volume_norm"] = chain_vol
	_telemetry_audio_cache["chain_pitch_scale"] = chain_pitch
	_telemetry_audio_cache["ratchet_click"] = _ratchet_click_pulse
	_telemetry_audio_cache["basket_thud"] = _last_catch_impact
	_telemetry_audio_cache["bottom_stop_impact"] = _bottom_stop_impact
	_telemetry_audio_cache["top_stop_impact"] = _top_stop_impact

	var peak_intensity: float = maxf(
		maxf(rope_creak, _last_catch_impact),
		maxf(_ratchet_click_pulse, maxf(_bottom_stop_impact, _top_stop_impact))
	)
	var is_active: bool = moving or _threshold_activated or _ratchet_locked or peak_intensity > 0.02

	_telemetry_cache["kind"] = PROP_KIND
	_telemetry_cache["active"] = is_active
	_telemetry_cache["intensity"] = clampf(peak_intensity, 0.0, 1.0)
	_telemetry_cache["speed"] = linear_speed
	_telemetry_cache["audio"] = _telemetry_audio_cache
	_telemetry_cache["haptic_impulse"] = _haptic_impulse
	return _telemetry_cache


## Returns live audio synthesis / FMOD telemetry for pulley chains, speed, and end-stop impacts.
func get_pulley_audio_params() -> Dictionary:
	var linear_speed: float = absf(_ratio_velocity) * travel_distance
	var angular_speed: float = linear_speed / maxf(PULLEY_WHEEL_RADIUS, 0.05)
	var speed_norm: float = clampf(linear_speed / maxf(max_vertical_speed, 0.1), 0.0, 1.0)
	var moving: bool = linear_speed > 0.03
	var chain_vol: float = clampf(pow(speed_norm, 0.7), 0.0, 1.0) if moving else 0.0
	var chain_pitch: float = lerpf(0.78, 1.52, speed_norm)
	var tension_norm: float = clampf(_total_mass / maxf(counterweight_mass, 1.0), 0.0, 1.0)
	var rope_creak: float = clampf(speed_norm * (0.45 + 0.55 * tension_norm), 0.0, 1.0) if moving else 0.0
	return {
		"linear_speed_mps": linear_speed,
		"angular_speed_rps": angular_speed,
		"chain_volume_norm": chain_vol,
		"chain_pitch_scale": chain_pitch,
		"rope_creak": rope_creak,
		"ratchet_click": _ratchet_click_pulse,
		"is_moving": moving,
		"is_ratchet_locked": _ratchet_locked,
		"bottom_stop_impact": _bottom_stop_impact,
		"top_stop_impact": _top_stop_impact,
		"last_catch_impact": _last_catch_impact,
		"ratio": _current_ratio,
		"total_mass": _total_mass,
	}


## Returns the current visual angle (deg around Z) of the overhead brass weight gauge needle.
func get_weight_gauge_needle_angle_deg() -> float:
	return _gauge_display_angle_deg


## Returns a copy of valid bodies currently tracked inside WeightSensorArea.
func get_tracked_bodies() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for body_val in _tracked_bodies.values():
		if body_val is Node3D and is_instance_valid(body_val):
			result.append(body_val as Node3D)
	return result


func get_basket_body() -> AnimatableBody3D:
	return _basket_body


func get_basket_visual_pivot() -> Node3D:
	return _basket_visual_pivot


## Returns the current visual-only sway angle (rad) as Vector2(rot_x, rot_z).
func get_basket_visual_sway_rad() -> Vector2:
	return _sway_angle


func get_counterweight_body() -> AnimatableBody3D:
	return _counterweight_body


func get_weight_sensor_area() -> Area3D:
	return _weight_sensor_area


## Returns the world-space center of the basket opening for throw/aim targeting.
func get_basket_drop_target_global_position() -> Vector3:
	if is_instance_valid(_basket_body):
		return _basket_body.to_global(Vector3(0.0, BASKET_FLOOR_THICKNESS + BASKET_WALL_HEIGHT * 0.75, 0.0))
	return global_position + Vector3(_get_left_rope_x(), _get_basket_y(0.0) + 0.5, 0.0)


## Pure curve mapping basket mass (kg) to equilibrium target ratio in [0.0, 1.0].
func compute_target_ratio(mass_kg: float) -> float:
	if not is_finite(mass_kg) or mass_kg <= 0.001:
		return 0.0
	var tip_mass: float = maxf(0.1, counterweight_mass * balance_mass_factor)
	if mass_kg >= tip_mass:
		return 1.0
	var pre_tip: float = clampf(mass_kg / tip_mass, 0.0, 1.0)
	return pow(pre_tip, 1.35) * 0.42


## Forces an immediate recount of all qualifying bodies inside WeightSensorArea.
func recalculate_weight() -> float:
	_reconcile_sensor_bodies(true)
	return _total_mass


## Resets tracked bodies, spring velocity, visual sway, gauge, ratchet lock, and threshold state.
func reset_mechanism() -> void:
	for body_val in _tracked_bodies.values():
		if body_val is Node3D and is_instance_valid(body_val):
			_disconnect_body_lifecycle(body_val as Node3D)
	_tracked_bodies.clear()
	_catch_settle_timers.clear()
	_sensor_dirty = false
	_total_mass = 0.0
	_target_ratio = 0.0
	_current_ratio = 0.0
	_ratio_velocity = 0.0
	_ratio_spring.reset(0.0, 0.0)
	_stop_rebound_spring.reset(0.0, 0.0)
	_creak_cadence_state["dist"] = 0.0
	_cw_riders.clear()
	_has_riding_character = false
	_sway_angle = Vector2.ZERO
	_sway_ang_vel = Vector2.ZERO
	_gauge_target_angle_deg = GAUGE_MIN_DEG
	_gauge_display_angle_deg = GAUGE_MIN_DEG
	_gauge_needle_vel_deg = 0.0
	_bottom_stop_impact = 0.0
	_top_stop_impact = 0.0
	_last_catch_impact = 0.0
	_ratchet_click_pulse = 0.0
	_haptic_impulse = 0.0
	_at_bottom_stop = false
	_at_top_stop = true
	var was_active: bool = _threshold_activated
	var was_locked: bool = _ratchet_locked
	_threshold_activated = false
	_ratchet_locked = false
	_pose_dirty = false
	_apply_kinematic_pose()
	if is_instance_valid(_gauge_needle_pivot):
		_gauge_needle_pivot.rotation_degrees.z = _gauge_display_angle_deg
	_update_beacon_visual()
	_update_ratchet_pawl_visual()
	_sync_ratchet_interactable()
	_update_rope_tension_shimmer()
	_update_linked_gate()
	weight_changed.emit(0.0, 0.0)
	if was_locked:
		ratchet_lock_changed.emit(false)
	if was_active:
		threshold_crossed.emit(false)


func _get_effective_frame_height() -> float:
	var min_required: float = (
		bottom_clearance
		+ travel_distance
		+ BASKET_BRIDLE_HEIGHT
		+ PULLEY_WHEEL_RADIUS
		+ 0.18
	)
	return maxf(frame_height, min_required)


func _get_left_rope_x() -> float:
	return -pulley_span * 0.5 - PULLEY_WHEEL_RADIUS


func _get_right_rope_x() -> float:
	return pulley_span * 0.5 + PULLEY_WHEEL_RADIUS


func _get_basket_y(ratio: float) -> float:
	return bottom_clearance + travel_distance * (1.0 - clampf(ratio, 0.0, 1.0))


func _get_counterweight_y(ratio: float) -> float:
	return bottom_clearance + travel_distance * clampf(ratio, 0.0, 1.0)


func _rebuild_mechanism() -> void:
	_built = true
	_clear_generated_children()

	var eff_height: float = _get_effective_frame_height()
	var cast_iron_mat := Finish.finish(Finish.iron, 0.69, 0.46)
	var steel_mat := Finish.finish(Finish.steel, 0.74, 0.38)
	var brass_mat := Finish.hardware()
	_ratchet_pawl_mat = _make_mat(Color(0.82, 0.66, 0.28), 0.86, 0.26)
	var oak_mat := Finish.wood(Finish.timber)
	var plank_mat := Finish.wood(Finish.board)
	_rope_mat = Finish.finish(Finish.cord, 0.0, 0.86)
	var dial_face_mat := Finish.finish(Finish.porcelain, 0.02, 0.54)
	var needle_mat := Finish.finish(Finish.blocked, 0.08, 0.35)
	var threshold_tick_mat := Finish.finish(Finish.valid, 0.1, 0.4)
	_status_beacon_mat = _make_mat(Color(0.86, 0.34, 0.16), 0.12, 0.32, 0.75)

	_structure_root = Node3D.new()
	_structure_root.name = "PulleyFrame"
	_structure_root.set_meta(&"whitebox_preserve", true)
	add_child(_structure_root)

	_build_overhead_gantry(eff_height, cast_iron_mat, steel_mat, brass_mat, dial_face_mat, needle_mat, threshold_tick_mat)
	_build_ropes(eff_height, _rope_mat)
	_build_basket_body(cast_iron_mat, brass_mat, oak_mat, plank_mat, _rope_mat)
	_build_counterweight_body(cast_iron_mat, steel_mat, brass_mat)

	_update_beacon_visual()
	_update_ratchet_pawl_visual()
	_sync_ratchet_interactable()
	_update_gauge_target_angle()
	_gauge_display_angle_deg = _gauge_target_angle_deg
	_gauge_needle_vel_deg = 0.0
	if is_instance_valid(_gauge_needle_pivot):
		_gauge_needle_pivot.rotation_degrees.z = _gauge_display_angle_deg
	_pose_dirty = true
	_apply_kinematic_pose()
	_pose_dirty = false


func _clear_generated_children() -> void:
	for child_name in ["PulleyFrame", "Ropes", "BasketBody", "CounterweightBody"]:
		var existing := get_node_or_null(child_name)
		if is_instance_valid(existing):
			remove_child(existing)
			existing.queue_free()
	_structure_root = null
	_left_pulley_wheel = null
	_right_pulley_wheel = null
	_ratchet_pawl_pivot = null
	_ratchet_lever_root = null
	_ratchet_lever_handle = null
	_ratchet_interactable = null
	_gauge_needle_pivot = null
	_left_rope_mesh = null
	_right_rope_mesh = null
	_top_rope_mesh = null
	_basket_body = null
	_basket_visual_pivot = null
	_basket_visual_offset = null
	_counterweight_body = null
	_weight_sensor_area = null
	_cw_top_sensor = null
	_cw_riders.clear()


func _build_overhead_gantry(
	eff_height: float,
	cast_iron_mat: StandardMaterial3D,
	steel_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D,
	dial_face_mat: StandardMaterial3D,
	needle_mat: StandardMaterial3D,
	threshold_tick_mat: StandardMaterial3D
) -> void:
	var half_span: float = pulley_span * 0.5
	var beam_y: float = eff_height + PULLEY_WHEEL_RADIUS + 0.24
	var beam_len: float = pulley_span + PULLEY_WHEEL_RADIUS * 2.0 + 0.56

	var beam_body := StaticBody3D.new()
	beam_body.name = "OverheadGantryBody"
	beam_body.collision_layer = LAYER_WORLD
	beam_body.collision_mask = 0
	beam_body.set_meta(&"whitebox_preserve", true)
	_structure_root.add_child(beam_body)

	_add_mesh_box(beam_body, "BeamTopFlange", Vector3(beam_len, 0.05, 0.26), Vector3(0.0, beam_y + 0.095, 0.0), cast_iron_mat)
	_add_mesh_box(beam_body, "BeamWeb", Vector3(beam_len - 0.04, 0.14, 0.07), Vector3(0.0, beam_y, 0.0), steel_mat)
	_add_mesh_box(beam_body, "BeamBottomFlange", Vector3(beam_len, 0.05, 0.26), Vector3(0.0, beam_y - 0.095, 0.0), cast_iron_mat)

	var beam_col := CollisionShape3D.new()
	beam_col.name = "BeamCol"
	var beam_shape := BoxShape3D.new()
	beam_shape.size = Vector3(beam_len, 0.24, 0.26)
	beam_col.shape = beam_shape
	beam_col.position = Vector3(0.0, beam_y, 0.0)
	beam_body.add_child(beam_col)

	var rear_z: float = -(basket_inner_width * 0.5 + 0.48)
	var post_h: float = beam_y - 0.12
	for side_idx in range(2):
		var sx: float = -1.0 if side_idx == 0 else 1.0
		var tag: String = "Left" if side_idx == 0 else "Right"
		var post_x: float = sx * (half_span * 0.72)

		_add_mesh_box(beam_body, "RearPost_%s" % tag, Vector3(0.14, post_h, 0.14), Vector3(post_x, post_h * 0.5, rear_z), cast_iron_mat)
		_add_mesh_box(beam_body, "RearFoot_%s" % tag, Vector3(0.28, 0.06, 0.28), Vector3(post_x, 0.03, rear_z), steel_mat)
		var arm_len: float = absf(rear_z) - 0.13
		_add_mesh_box(beam_body, "CantileverArm_%s" % tag, Vector3(0.12, 0.14, arm_len), Vector3(post_x, beam_y, rear_z * 0.5 - 0.065), steel_mat)

		var post_col := CollisionShape3D.new()
		post_col.name = "RearPostCol_%s" % tag
		var post_shape := BoxShape3D.new()
		post_shape.size = Vector3(0.14, post_h, 0.14)
		post_col.shape = post_shape
		post_col.position = Vector3(post_x, post_h * 0.5, rear_z)
		beam_body.add_child(post_col)

	var brace_span: float = half_span * 1.44 - 0.14
	_add_mesh_box(beam_body, "RearCrossBrace", Vector3(brace_span, 0.10, 0.08), Vector3(0.0, post_h * 0.62, rear_z), steel_mat)

	_left_pulley_wheel = _build_pulley_assembly("LeftPulley", Vector3(-half_span, eff_height, 0.0), beam_y - 0.12, cast_iron_mat, brass_mat)
	_right_pulley_wheel = _build_pulley_assembly("RightPulley", Vector3(half_span, eff_height, 0.0), beam_y - 0.12, cast_iron_mat, brass_mat)

	# Mechanical brass ratchet pawl mounted beside left pulley clevis
	_ratchet_pawl_pivot = Node3D.new()
	_ratchet_pawl_pivot.name = "RatchetPawlPivot"
	_ratchet_pawl_pivot.position = Vector3(-half_span + 0.19, eff_height + 0.18, PULLEY_WHEEL_WIDTH * 0.5 + 0.055)
	_ratchet_pawl_pivot.set_meta(&"whitebox_preserve", true)
	_structure_root.add_child(_ratchet_pawl_pivot)
	_add_mesh_box(_ratchet_pawl_pivot, "RatchetPawlArm", Vector3(0.16, 0.032, 0.022), Vector3(-0.07, 0.0, 0.0), _ratchet_pawl_mat)
	_add_mesh_cyl(_ratchet_pawl_pivot, "RatchetPawlPin", 0.022, 0.022, 0.034, Vector3.ZERO, cast_iron_mat, 10, Vector3(90.0, 0.0, 0.0))

	# Spatially separated Ratchet Release Lever on the RIGHT stanchion (Round 8 — zero E conflict with left basket)
	var right_post_x: float = half_span * 0.72
	_ratchet_lever_root = Node3D.new()
	_ratchet_lever_root.name = "RatchetReleaseLever"
	_ratchet_lever_root.position = Vector3(right_post_x, 1.05, rear_z + 0.11)
	_ratchet_lever_root.set_meta(&"whitebox_preserve", true)
	_structure_root.add_child(_ratchet_lever_root)
	_add_mesh_box(_ratchet_lever_root, "LeverHousing", Vector3(0.14, 0.24, 0.08), Vector3.ZERO, cast_iron_mat)

	_ratchet_lever_handle = Node3D.new()
	_ratchet_lever_handle.name = "LeverHandlePivot"
	_ratchet_lever_handle.position = Vector3(0.0, 0.0, 0.05)
	_ratchet_lever_handle.set_meta(&"whitebox_preserve", true)
	_ratchet_lever_root.add_child(_ratchet_lever_handle)
	_add_mesh_cyl(_ratchet_lever_handle, "LeverRod", 0.014, 0.014, 0.26, Vector3(0.0, 0.12, 0.0), steel_mat, 10)
	_add_mesh_cyl(_ratchet_lever_handle, "LeverKnob", 0.032, 0.032, 0.06, Vector3(0.0, 0.26, 0.0), _ratchet_pawl_mat, 12)

	_ratchet_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
	_ratchet_interactable.name = "Interactable"
	_ratchet_lever_root.add_child(_ratchet_interactable)

	# Overhead analog brass weight dial gauge
	_build_weight_dial_gauge(Vector3(0.0, beam_y + 0.02, 0.16), cast_iron_mat, brass_mat, dial_face_mat, needle_mat, threshold_tick_mat)


func _build_weight_dial_gauge(
	pos: Vector3,
	iron_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D,
	face_mat: StandardMaterial3D,
	needle_mat: StandardMaterial3D,
	threshold_tick_mat: StandardMaterial3D
) -> void:
	var gauge_root := Node3D.new()
	gauge_root.name = "WeightDialGauge"
	gauge_root.position = pos
	gauge_root.set_meta(&"whitebox_preserve", true)
	_structure_root.add_child(gauge_root)

	_add_mesh_cyl(gauge_root, "GaugeHousing", 0.24, 0.24, 0.056, Vector3.ZERO, brass_mat, 24, Vector3(90.0, 0.0, 0.0))
	_add_mesh_cyl(gauge_root, "GaugeFace", 0.205, 0.205, 0.012, Vector3(0.0, 0.0, 0.030), face_mat, 24, Vector3(90.0, 0.0, 0.0))

	for tick_i in range(5):
		var frac: float = float(tick_i) / 4.0
		var ang_deg: float = lerpf(GAUGE_MIN_DEG, GAUGE_MAX_DEG, frac)
		var ang_rad: float = deg_to_rad(ang_deg)
		var tick_r: float = 0.165
		var tick_pos := Vector3(-sin(ang_rad) * tick_r, cos(ang_rad) * tick_r, 0.040)
		_add_mesh_box(gauge_root, "GaugeTick_%d" % tick_i, Vector3(0.016, 0.044, 0.008), tick_pos, iron_mat, Vector3(0.0, 0.0, ang_deg))

	var tip_frac: float = clampf(balance_mass_factor / 1.2, 0.0, 1.0)
	var tip_deg: float = lerpf(GAUGE_MIN_DEG, GAUGE_MAX_DEG, tip_frac)
	var tip_rad: float = deg_to_rad(tip_deg)
	var tip_pos := Vector3(-sin(tip_rad) * 0.162, cos(tip_rad) * 0.162, 0.044)
	_add_mesh_box(gauge_root, "ThresholdMarkerTick", Vector3(0.026, 0.062, 0.010), tip_pos, threshold_tick_mat, Vector3(0.0, 0.0, tip_deg))

	_gauge_needle_pivot = Node3D.new()
	_gauge_needle_pivot.name = "WeightGaugeNeedlePivot"
	_gauge_needle_pivot.position = Vector3(0.0, 0.0, 0.052)
	_gauge_needle_pivot.rotation_degrees.z = GAUGE_MIN_DEG
	_gauge_needle_pivot.set_meta(&"whitebox_preserve", true)
	gauge_root.add_child(_gauge_needle_pivot)

	_add_mesh_box(_gauge_needle_pivot, "NeedleBlade", Vector3(0.018, 0.165, 0.008), Vector3(0.0, 0.068, 0.0), needle_mat)
	_add_mesh_cyl(_gauge_needle_pivot, "NeedleCap", 0.028, 0.028, 0.016, Vector3(0.0, 0.0, 0.006), brass_mat, 12, Vector3(90.0, 0.0, 0.0))


func _build_pulley_assembly(
	prefix: String,
	axle_pos: Vector3,
	beam_bottom_y: float,
	iron_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D
) -> Node3D:
	var clevis_h: float = maxf(0.16, beam_bottom_y - axle_pos.y + 0.08)
	var clevis_center_y: float = beam_bottom_y - clevis_h * 0.5
	var cheek_z: float = PULLEY_WHEEL_WIDTH * 0.5 + 0.028

	_add_mesh_box(_structure_root, prefix + "_CheekF", Vector3(0.10, clevis_h, 0.024), Vector3(axle_pos.x, clevis_center_y, cheek_z), iron_mat)
	_add_mesh_box(_structure_root, prefix + "_CheekB", Vector3(0.10, clevis_h, 0.024), Vector3(axle_pos.x, clevis_center_y, -cheek_z), iron_mat)

	_add_mesh_cyl(
		_structure_root,
		prefix + "_AxlePin",
		0.026,
		0.026,
		cheek_z * 2.0 + 0.048,
		axle_pos,
		iron_mat,
		14,
		Vector3(90.0, 0.0, 0.0)
	)

	var wheel_pivot := Node3D.new()
	wheel_pivot.name = prefix + "_Wheel"
	wheel_pivot.position = axle_pos
	wheel_pivot.set_meta(&"whitebox_preserve", true)
	_structure_root.add_child(wheel_pivot)

	_add_mesh_cyl(
		wheel_pivot,
		"SheaveCore",
		PULLEY_WHEEL_RADIUS - 0.028,
		PULLEY_WHEEL_RADIUS - 0.028,
		PULLEY_WHEEL_WIDTH * 0.56,
		Vector3.ZERO,
		brass_mat,
		24,
		Vector3(90.0, 0.0, 0.0)
	)
	var flange_z: float = PULLEY_WHEEL_WIDTH * 0.38
	_add_mesh_cyl(wheel_pivot, "FlangeFront", PULLEY_WHEEL_RADIUS, PULLEY_WHEEL_RADIUS, 0.014, Vector3(0.0, 0.0, flange_z), brass_mat, 24, Vector3(90.0, 0.0, 0.0))
	_add_mesh_cyl(wheel_pivot, "FlangeBack", PULLEY_WHEEL_RADIUS, PULLEY_WHEEL_RADIUS, 0.014, Vector3(0.0, 0.0, -flange_z), brass_mat, 24, Vector3(90.0, 0.0, 0.0))

	var spoke_len: float = (PULLEY_WHEEL_RADIUS - 0.02) * 2.0
	_add_mesh_box(wheel_pivot, "SpokeA", Vector3(spoke_len, 0.026, PULLEY_WHEEL_WIDTH + 0.008), Vector3.ZERO, iron_mat)
	_add_mesh_box(wheel_pivot, "SpokeB", Vector3(0.026, spoke_len, PULLEY_WHEEL_WIDTH + 0.008), Vector3.ZERO, iron_mat)

	return wheel_pivot


func _build_ropes(eff_height: float, rope_mat: StandardMaterial3D) -> void:
	var ropes_root := Node3D.new()
	ropes_root.name = "Ropes"
	ropes_root.set_meta(&"whitebox_preserve", true)
	add_child(ropes_root)

	_top_rope_mesh = _add_mesh_cyl(
		ropes_root,
		"TopRopeSegment",
		ROPE_RADIUS,
		ROPE_RADIUS,
		pulley_span,
		Vector3(0.0, eff_height + PULLEY_WHEEL_RADIUS, 0.0),
		rope_mat,
		10,
		Vector3(0.0, 0.0, 90.0)
	)

	_left_rope_mesh = _add_mesh_cyl(ropes_root, "LeftRopeSegment", ROPE_RADIUS, ROPE_RADIUS, 1.0, Vector3(_get_left_rope_x(), eff_height - 0.5, 0.0), rope_mat, 10)
	_right_rope_mesh = _add_mesh_cyl(ropes_root, "RightRopeSegment", ROPE_RADIUS, ROPE_RADIUS, 1.0, Vector3(_get_right_rope_x(), eff_height - 0.5, 0.0), rope_mat, 10)


func _build_basket_body(
	iron_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D,
	oak_mat: StandardMaterial3D,
	plank_mat: StandardMaterial3D,
	rope_mat: StandardMaterial3D
) -> void:
	_basket_body = AnimatableBody3D.new()
	_basket_body.name = "BasketBody"
	# Start at the rope end before joining physics. Moving a new kinematic
	# body several metres on its first tick leaves a spurious impact velocity.
	_basket_body.position = Vector3(_get_left_rope_x(), _get_basket_y(_current_ratio), 0.0)
	_basket_body.sync_to_physics = true
	_basket_body.collision_layer = LAYER_WORLD
	_basket_body.collision_mask = BODY_COLLISION_MASK
	_basket_body.set_meta(&"whitebox_preserve", true)

	var basket_phys := PhysicsMaterial.new()
	basket_phys.friction = 0.88
	basket_phys.bounce = 0.02
	_basket_body.physics_material_override = basket_phys
	add_child(_basket_body)

	_basket_visual_pivot = Node3D.new()
	_basket_visual_pivot.name = "BasketVisualPivot"
	_basket_visual_pivot.position = Vector3(0.0, BASKET_BRIDLE_HEIGHT, 0.0)
	_basket_visual_pivot.set_meta(&"whitebox_preserve", true)
	_basket_body.add_child(_basket_visual_pivot)

	_basket_visual_offset = Node3D.new()
	_basket_visual_offset.name = "BasketVisualOffset"
	_basket_visual_offset.position = Vector3(0.0, -BASKET_BRIDLE_HEIGHT, 0.0)
	_basket_visual_offset.set_meta(&"whitebox_preserve", true)
	_basket_visual_pivot.add_child(_basket_visual_offset)

	var inner_w: float = basket_inner_width
	var half_in: float = inner_w * 0.5
	var floor_t: float = BASKET_FLOOR_THICKNESS
	var wall_t: float = BASKET_WALL_THICKNESS
	var wall_h: float = BASKET_WALL_HEIGHT
	var outer_w: float = inner_w + wall_t * 2.0
	var post_w: float = 0.08
	var post_off: float = half_in + wall_t * 0.5

	_add_mesh_box(_basket_visual_offset, "BasketFloor", Vector3(outer_w, floor_t, outer_w), Vector3(0.0, floor_t * 0.5, 0.0), plank_mat)
	_add_mesh_box(_basket_visual_offset, "FloorStrapX", Vector3(outer_w + 0.012, 0.018, 0.09), Vector3(0.0, -0.009, 0.0), iron_mat)
	_add_mesh_box(_basket_visual_offset, "FloorStrapZ", Vector3(0.09, 0.018, outer_w + 0.012), Vector3(0.0, -0.009, 0.0), iron_mat)
	_add_box_col(
		_basket_body,
		"FloorCol",
		Vector3(outer_w, BASKET_FLOOR_COL_THICKNESS, outer_w),
		Vector3(0.0, floor_t - BASKET_FLOOR_COL_THICKNESS * 0.5, 0.0)
	)

	var post_h: float = wall_h + 0.04
	var post_cy: float = floor_t + post_h * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tag: String = "%s%s" % ["E" if sx > 0.0 else "W", "S" if sz > 0.0 else "N"]
			_add_mesh_box(_basket_visual_offset, "CornerPost_%s" % tag, Vector3(post_w, post_h, post_w), Vector3(sx * post_off, post_cy, sz * post_off), iron_mat)

	var wall_span: float = inner_w - 0.02
	var wall_cy: float = floor_t + wall_h * 0.5
	var wall_off: float = half_in + wall_t * 0.5
	var rail_ys: Array[float] = [floor_t + wall_h * 0.22, floor_t + wall_h * 0.54, floor_t + wall_h * 0.86]
	var rail_h: float = wall_h * 0.24

	for idx in range(rail_ys.size()):
		var ry: float = rail_ys[idx]
		var mat_use: StandardMaterial3D = oak_mat if idx != 1 else plank_mat
		_add_mesh_box(_basket_visual_offset, "WallN_Rail%d" % idx, Vector3(wall_span, rail_h, wall_t), Vector3(0.0, ry, -wall_off), mat_use)
		_add_mesh_box(_basket_visual_offset, "WallS_Rail%d" % idx, Vector3(wall_span, rail_h, wall_t), Vector3(0.0, ry, wall_off), mat_use)
		_add_mesh_box(_basket_visual_offset, "WallW_Rail%d" % idx, Vector3(wall_t, rail_h, wall_span), Vector3(-wall_off, ry, 0.0), mat_use)
		_add_mesh_box(_basket_visual_offset, "WallE_Rail%d" % idx, Vector3(wall_t, rail_h, wall_span), Vector3(wall_off, ry, 0.0), mat_use)

	_add_box_col(_basket_body, "WallN_Col", Vector3(outer_w, wall_h, wall_t), Vector3(0.0, wall_cy, -wall_off))
	_add_box_col(_basket_body, "WallS_Col", Vector3(outer_w, wall_h, wall_t), Vector3(0.0, wall_cy, wall_off))
	_add_box_col(_basket_body, "WallW_Col", Vector3(wall_t, wall_h, inner_w), Vector3(-wall_off, wall_cy, 0.0))
	_add_box_col(_basket_body, "WallE_Col", Vector3(wall_t, wall_h, inner_w), Vector3(wall_off, wall_cy, 0.0))

	var flare_rad: float = deg_to_rad(BASKET_FUNNEL_ANGLE_DEG)
	var flare_out_horiz: float = sin(flare_rad) * (BASKET_FUNNEL_SLANT_LEN * 0.5)
	var flare_up_vert: float = cos(flare_rad) * (BASKET_FUNNEL_SLANT_LEN * 0.5)
	var rim_base_y: float = floor_t + wall_h + 0.012
	var funnel_span: float = outer_w + flare_out_horiz * 1.4

	_add_funnel_flange("FunnelN", Vector3(funnel_span, BASKET_FUNNEL_SLANT_LEN, BASKET_FUNNEL_THICKNESS), Vector3(0.0, rim_base_y + flare_up_vert, -(wall_off + flare_out_horiz)), Vector3(-BASKET_FUNNEL_ANGLE_DEG, 0.0, 0.0), brass_mat)
	_add_funnel_flange("FunnelS", Vector3(funnel_span, BASKET_FUNNEL_SLANT_LEN, BASKET_FUNNEL_THICKNESS), Vector3(0.0, rim_base_y + flare_up_vert, wall_off + flare_out_horiz), Vector3(BASKET_FUNNEL_ANGLE_DEG, 0.0, 0.0), brass_mat)
	_add_funnel_flange("FunnelW", Vector3(BASKET_FUNNEL_THICKNESS, BASKET_FUNNEL_SLANT_LEN, outer_w), Vector3(-(wall_off + flare_out_horiz), rim_base_y + flare_up_vert, 0.0), Vector3(0.0, 0.0, BASKET_FUNNEL_ANGLE_DEG), brass_mat)
	_add_funnel_flange("FunnelE", Vector3(BASKET_FUNNEL_THICKNESS, BASKET_FUNNEL_SLANT_LEN, outer_w), Vector3(wall_off + flare_out_horiz, rim_base_y + flare_up_vert, 0.0), Vector3(0.0, 0.0, -BASKET_FUNNEL_ANGLE_DEG), brass_mat)

	var ring_pos := Vector3(0.0, BASKET_BRIDLE_HEIGHT, 0.0)
	_add_mesh_torus(_basket_visual_offset, "BridleShackleRing", 0.045, 0.075, ring_pos, brass_mat, Vector3(90.0, 0.0, 0.0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner_top := Vector3(sx * post_off, floor_t + post_h, sz * post_off)
			var tag: String = "%s%s" % ["E" if sx > 0.0 else "W", "S" if sz > 0.0 else "N"]
			_add_segment_cyl(_basket_visual_offset, "BridleChain_%s" % tag, corner_top, ring_pos, 0.012, rope_mat)

	_weight_sensor_area = Area3D.new()
	_weight_sensor_area.name = "WeightSensorArea"
	_weight_sensor_area.monitoring = true
	_weight_sensor_area.monitorable = false
	_weight_sensor_area.collision_layer = 0
	_weight_sensor_area.collision_mask = SENSOR_COLLISION_MASK
	_weight_sensor_area.set_meta(&"whitebox_preserve", true)

	var sensor_col := CollisionShape3D.new()
	sensor_col.name = "WeightSensorShape"
	var sensor_box := BoxShape3D.new()
	var sensor_h: float = wall_h + 0.68
	sensor_box.size = Vector3(inner_w + 0.04, sensor_h, inner_w + 0.04)
	sensor_col.shape = sensor_box
	sensor_col.position = Vector3(0.0, floor_t + sensor_h * 0.5 + 0.01, 0.0)
	_weight_sensor_area.add_child(sensor_col)
	_basket_body.add_child(_weight_sensor_area)

	_weight_sensor_area.body_entered.connect(_on_sensor_body_entered)
	_weight_sensor_area.body_exited.connect(_on_sensor_body_exited)


func _add_funnel_flange(
	node_name: String,
	size: Vector3,
	pos: Vector3,
	rot_deg: Vector3,
	mat: StandardMaterial3D
) -> void:
	_add_mesh_box(_basket_visual_offset, node_name, size, pos, mat, rot_deg)
	_add_box_col(_basket_body, node_name + "_Col", size, pos, rot_deg)


func _build_counterweight_body(
	iron_mat: StandardMaterial3D,
	steel_mat: StandardMaterial3D,
	brass_mat: StandardMaterial3D
) -> void:
	_counterweight_body = AnimatableBody3D.new()
	_counterweight_body.name = "CounterweightBody"
	_counterweight_body.position = Vector3(_get_right_rope_x(), _get_counterweight_y(_current_ratio), 0.0)
	_counterweight_body.sync_to_physics = true
	_counterweight_body.collision_layer = LAYER_WORLD
	_counterweight_body.collision_mask = BODY_COLLISION_MASK
	_counterweight_body.set_meta(&"whitebox_preserve", true)
	add_child(_counterweight_body)

	var w: float = COUNTERWEIGHT_WIDTH
	var h: float = COUNTERWEIGHT_HEIGHT

	_add_mesh_box(_counterweight_body, "BaseBlock", Vector3(w, h * 0.42, w), Vector3(0.0, h * 0.21, 0.0), iron_mat)
	_add_mesh_box(_counterweight_body, "MidWaist", Vector3(w - 0.08, h * 0.16, w - 0.08), Vector3(0.0, h * 0.50, 0.0), steel_mat)
	_add_mesh_box(_counterweight_body, "UpperBlock", Vector3(w, h * 0.34, w), Vector3(0.0, h * 0.75, 0.0), iron_mat)
	_add_mesh_box(_counterweight_body, "PlatformCap", Vector3(w + 0.06, h * 0.08, w + 0.06), Vector3(0.0, h * 0.96, 0.0), brass_mat)

	_add_mesh_torus(_counterweight_body, "CounterweightShackle", 0.042, 0.072, Vector3(0.0, COUNTERWEIGHT_SHACKLE_HEIGHT, 0.0), brass_mat, Vector3(90.0, 0.0, 0.0))

	_add_mesh_box(_counterweight_body, "StatusBezel", Vector3(0.32, 0.12, 0.024), Vector3(0.0, h * 0.75, w * 0.5 + 0.012), brass_mat)
	_add_mesh_box(_counterweight_body, "StatusBeacon", Vector3(0.26, 0.07, 0.016), Vector3(0.0, h * 0.75, w * 0.5 + 0.026), _status_beacon_mat)

	_add_box_col(_counterweight_body, "CounterweightCol", Vector3(w + 0.06, h, w + 0.06), Vector3(0.0, h * 0.5, 0.0))

	# Wave 6B-7: Lightweight top-cap rider sensor so players riding CounterweightBody also get zero-jitter foot-sticking
	_cw_top_sensor = Area3D.new()
	_cw_top_sensor.name = "CounterweightRiderSensor"
	_cw_top_sensor.monitoring = true
	_cw_top_sensor.monitorable = false
	_cw_top_sensor.collision_layer = 0
	_cw_top_sensor.collision_mask = LAYER_PLAYER
	_cw_top_sensor.set_meta(&"whitebox_preserve", true)
	var cw_s_col := CollisionShape3D.new()
	cw_s_col.name = "RiderSensorShape"
	var cw_s_box := BoxShape3D.new()
	cw_s_box.size = Vector3(w + 0.12, 0.55, w + 0.12)
	cw_s_col.shape = cw_s_box
	cw_s_col.position = Vector3(0.0, h + 0.25, 0.0)
	_cw_top_sensor.add_child(cw_s_col)
	_counterweight_body.add_child(_cw_top_sensor)
	_cw_top_sensor.body_entered.connect(_on_cw_rider_entered)
	_cw_top_sensor.body_exited.connect(_on_cw_rider_exited)


func _on_cw_rider_entered(body: Node3D) -> void:
	if body is CharacterBody3D and is_instance_valid(body):
		_cw_riders[body.get_instance_id()] = body as CharacterBody3D


func _on_cw_rider_exited(body: Node3D) -> void:
	if body != null:
		_cw_riders.erase(body.get_instance_id())


func _on_sensor_body_entered(body: Node3D) -> void:
	if not _is_qualifying_weight_body(body):
		return
	var bid: int = body.get_instance_id()
	var is_new: bool = not _tracked_bodies.has(bid)
	_tracked_bodies[bid] = body
	_connect_body_lifecycle(body)
	_recompute_mass_and_emit()
	if is_new:
		_apply_basket_catch_impulse(body)
		_begin_catch_velocity_absorption(body, bid)
		basket_item_caught.emit(body)


func _on_sensor_body_exited(body: Node3D) -> void:
	if body == null:
		return
	var bid: int = body.get_instance_id()
	_catch_settle_timers.erase(bid)
	_disconnect_body_lifecycle(body)
	if _tracked_bodies.erase(bid):
		_recompute_mass_and_emit()


func _on_tracked_body_tree_exiting(bid: int) -> void:
	_catch_settle_timers.erase(bid)
	if _tracked_bodies.erase(bid):
		_sensor_dirty = true
		_recompute_mass_and_emit()


func _connect_body_lifecycle(body: Node3D) -> void:
	var bid: int = body.get_instance_id()
	var cb := Callable(self, "_on_tracked_body_tree_exiting").bind(bid)
	if not body.tree_exiting.is_connected(cb):
		body.tree_exiting.connect(cb, CONNECT_ONE_SHOT)


func _disconnect_body_lifecycle(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	var bid: int = body.get_instance_id()
	var cb := Callable(self, "_on_tracked_body_tree_exiting").bind(bid)
	if body.tree_exiting.is_connected(cb):
		body.tree_exiting.disconnect(cb)


func _poll_sensor_if_needed() -> void:
	if _sensor_dirty:
		_sensor_dirty = false
		_sensor_poll_tick = 0
		_reconcile_sensor_bodies(true)
		return

	if not _tracked_bodies.is_empty():
		_validate_tracked_bodies_fast()

	_sensor_poll_tick += 1
	if _sensor_poll_tick >= SENSOR_POLL_INTERVAL_TICKS:
		_sensor_poll_tick = 0
		if not _tracked_bodies.is_empty() or absf(_ratio_velocity) > VELOCITY_EPSILON:
			_reconcile_sensor_bodies(true)


func _validate_tracked_bodies_fast() -> void:
	_scratch_stale_ids.clear()
	var sum_kg: float = 0.0
	for bid_key in _tracked_bodies.keys():
		var bid: int = int(bid_key)
		var tracked_ref: Variant = _tracked_bodies[bid_key]
		if not (tracked_ref is Node3D) or not is_instance_valid(tracked_ref):
			_scratch_stale_ids.append(bid)
			continue
		var body_node := tracked_ref as Node3D
		if not body_node.is_inside_tree() or not _is_qualifying_weight_body(body_node):
			_scratch_stale_ids.append(bid)
			continue
		sum_kg += _get_body_mass_kg(body_node)

	var changed: bool = false
	for bid in _scratch_stale_ids:
		var removed_ref: Variant = _tracked_bodies.get(bid, null)
		if removed_ref is Node3D and is_instance_valid(removed_ref):
			_disconnect_body_lifecycle(removed_ref as Node3D)
		_tracked_bodies.erase(bid)
		_catch_settle_timers.erase(bid)
		changed = true

	if changed or absf(sum_kg - _total_mass) > 0.001:
		_recompute_mass_and_emit()


func _reconcile_sensor_bodies(full_overlap_scan: bool) -> void:
	if not is_instance_valid(_weight_sensor_area):
		return
	if not full_overlap_scan:
		_validate_tracked_bodies_fast()
		return

	var changed: bool = false
	_scratch_overlap_ids.clear()
	_scratch_stale_ids.clear()

	for overlap_body in _weight_sensor_area.get_overlapping_bodies():
		if not (overlap_body is Node3D):
			continue
		var body_node := overlap_body as Node3D
		if not _is_qualifying_weight_body(body_node):
			continue
		var bid: int = body_node.get_instance_id()
		_scratch_overlap_ids[bid] = true
		if not _tracked_bodies.has(bid):
			_tracked_bodies[bid] = body_node
			_connect_body_lifecycle(body_node)
			changed = true
			_apply_basket_catch_impulse(body_node)
			_begin_catch_velocity_absorption(body_node, bid)
			basket_item_caught.emit(body_node)

	for bid_key in _tracked_bodies.keys():
		var bid: int = int(bid_key)
		var tracked_ref: Variant = _tracked_bodies[bid_key]
		if not (tracked_ref is Node3D) or not is_instance_valid(tracked_ref):
			_scratch_stale_ids.append(bid)
		elif not _scratch_overlap_ids.has(bid):
			_scratch_stale_ids.append(bid)
		elif not _is_qualifying_weight_body(tracked_ref as Node3D):
			_scratch_stale_ids.append(bid)

	for bid in _scratch_stale_ids:
		var removed_ref: Variant = _tracked_bodies.get(bid, null)
		if removed_ref is Node3D and is_instance_valid(removed_ref):
			_disconnect_body_lifecycle(removed_ref as Node3D)
		_tracked_bodies.erase(bid)
		_catch_settle_timers.erase(bid)
		changed = true

	if changed:
		_recompute_mass_and_emit()
	else:
		var measured: float = _sum_tracked_mass()
		if absf(measured - _total_mass) > 0.001:
			_recompute_mass_and_emit()


func _begin_catch_velocity_absorption(body: Node3D, bid: int) -> void:
	if not (body is RigidBody3D):
		return
	var rb := body as RigidBody3D
	if rb.freeze:
		return
	var v: Vector3 = rb.linear_velocity
	v.x *= catch_velocity_retain
	v.z *= catch_velocity_retain
	if v.y > CATCH_MAX_UPWARD_BOUNCE_MPS:
		v.y = CATCH_MAX_UPWARD_BOUNCE_MPS
	rb.linear_velocity = v
	rb.angular_velocity *= 0.65
	_catch_settle_timers[bid] = CATCH_SETTLE_DURATION


func _step_catch_velocity_damping(delta: float) -> void:
	_scratch_expired_timers.clear()
	var basket_vy: float = -_ratio_velocity * travel_distance
	var horiz_damp: float = exp(-CATCH_HORIZONTAL_DAMP_RATE * delta)

	for bid_key in _catch_settle_timers.keys():
		var bid: int = int(bid_key)
		var rem: float = float(_catch_settle_timers[bid_key]) - delta
		var tracked_ref: Variant = _tracked_bodies.get(bid, null)
		if rem <= 0.0 or not (tracked_ref is RigidBody3D) or not is_instance_valid(tracked_ref):
			_scratch_expired_timers.append(bid)
			continue
		var rb := tracked_ref as RigidBody3D
		if rb.freeze:
			_scratch_expired_timers.append(bid)
			continue
		var v: Vector3 = rb.linear_velocity
		v.x *= horiz_damp
		v.z *= horiz_damp
		var rel_vy: float = v.y - basket_vy
		if rel_vy > CATCH_MAX_UPWARD_BOUNCE_MPS:
			v.y = basket_vy + CATCH_MAX_UPWARD_BOUNCE_MPS
		rb.linear_velocity = v
		_catch_settle_timers[bid_key] = rem

	for bid in _scratch_expired_timers:
		_catch_settle_timers.erase(bid)


func _apply_basket_catch_impulse(body: Node3D) -> void:
	if not is_instance_valid(body) or not is_instance_valid(_basket_body):
		return
	var v_world := Vector3.ZERO
	if body is RigidBody3D:
		v_world = (body as RigidBody3D).linear_velocity
	elif body is CharacterBody3D:
		v_world = (body as CharacterBody3D).velocity

	var v_local: Vector3 = _basket_body.global_transform.basis.inverse() * v_world
	var mass_kg: float = _get_body_mass_kg(body)
	var mass_factor: float = clampf(mass_kg / maxf(counterweight_mass, 1.0), 0.30, 1.40)

	var gain: float = sway_impulse_scale * mass_factor
	var dv_pitch_x: float = clampf(-v_local.z * gain, -2.6, 2.6)
	var dv_roll_z: float = clampf(v_local.x * gain, -2.6, 2.6)
	_sway_ang_vel.x = clampf(_sway_ang_vel.x + dv_pitch_x, -3.2, 3.2)
	_sway_ang_vel.y = clampf(_sway_ang_vel.y + dv_roll_z, -3.2, 3.2)

	var impact_mag: float = clampf((v_local.length() / 5.5) * mass_factor, 0.15, 1.0)
	_last_catch_impact = maxf(_last_catch_impact, impact_mag)
	_haptic_impulse = maxf(_haptic_impulse, impact_mag * 0.75)
	_stop_rebound_spring.impulse(-clampf(impact_mag * 0.24, 0.04, 0.28))
	FeelFeedback.impact(self, get_basket_drop_target_global_position(), v_local.length(), null, {
		"cue": &"impact_wood",
		"mass_kg": mass_kg,
		"trauma_mult": 0.35,
	})


func _step_visual_sway(delta: float) -> bool:
	if not is_finite(delta) or delta <= 0.0:
		return false
	if not is_finite(_sway_angle.x) or not is_finite(_sway_angle.y) or not is_finite(_sway_ang_vel.x) or not is_finite(_sway_ang_vel.y):
		_sway_angle = Vector2.ZERO
		_sway_ang_vel = Vector2.ZERO
		return true
	if _sway_angle == Vector2.ZERO and _sway_ang_vel == Vector2.ZERO:
		return false

	var dt: float = minf(delta, MAX_PHYSICS_STEP_DELTA)
	var eff_damp: float = sway_damping * (1.85 if _has_riding_character else 1.0)
	var accel: Vector2 = -_sway_angle * sway_stiffness - _sway_ang_vel * eff_damp
	_sway_ang_vel += accel * dt
	_sway_angle += _sway_ang_vel * dt

	var eff_max_deg: float = minf(max_sway_deg, RIDER_MAX_SWAY_DEG) if _has_riding_character else max_sway_deg
	var max_rad: float = deg_to_rad(eff_max_deg)
	_sway_angle.x = clampf(_sway_angle.x, -max_rad, max_rad)
	_sway_angle.y = clampf(_sway_angle.y, -max_rad, max_rad)

	if _sway_angle.length_squared() < 0.000004 and _sway_ang_vel.length_squared() < 0.00001:
		_sway_angle = Vector2.ZERO
		_sway_ang_vel = Vector2.ZERO
	return true


func _update_gauge_target_angle() -> void:
	var norm_mass: float = clampf(_total_mass / maxf(counterweight_mass * 1.2, 0.1), 0.0, 1.0)
	_gauge_target_angle_deg = lerpf(GAUGE_MIN_DEG, GAUGE_MAX_DEG, norm_mass)


## Second-order underdamped brass needle spring with lag-spike dt clamping (Rounds 7 & 9).
func _step_weight_gauge(delta: float) -> bool:
	if not is_finite(delta) or delta <= 0.0:
		return false
	if not is_finite(_gauge_display_angle_deg) or not is_finite(_gauge_needle_vel_deg):
		_gauge_display_angle_deg = _gauge_target_angle_deg
		_gauge_needle_vel_deg = 0.0
		return true

	var diff: float = _gauge_target_angle_deg - _gauge_display_angle_deg
	if absf(diff) < 0.05 and absf(_gauge_needle_vel_deg) < 0.1:
		if _gauge_display_angle_deg != _gauge_target_angle_deg or _gauge_needle_vel_deg != 0.0:
			_gauge_display_angle_deg = _gauge_target_angle_deg
			_gauge_needle_vel_deg = 0.0
			return true
		return false

	var dt: float = minf(delta, MAX_PHYSICS_STEP_DELTA)
	var accel: float = diff * GAUGE_SPRING_STIFFNESS - _gauge_needle_vel_deg * GAUGE_SPRING_DAMPING
	_gauge_needle_vel_deg = clampf(_gauge_needle_vel_deg + accel * dt, -GAUGE_MAX_NEEDLE_VEL_DEG, GAUGE_MAX_NEEDLE_VEL_DEG)
	_gauge_display_angle_deg += _gauge_needle_vel_deg * dt
	_gauge_display_angle_deg = clampf(
		_gauge_display_angle_deg,
		GAUGE_MAX_DEG - GAUGE_OVERSHOOT_MARGIN_DEG,
		GAUGE_MIN_DEG + GAUGE_OVERSHOOT_MARGIN_DEG
	)
	return true


func _decay_transient_pulses(delta: float) -> void:
	_bottom_stop_impact = move_toward(_bottom_stop_impact, 0.0, delta * IMPACT_DECAY_RATE)
	_top_stop_impact = move_toward(_top_stop_impact, 0.0, delta * IMPACT_DECAY_RATE)
	_last_catch_impact = move_toward(_last_catch_impact, 0.0, delta * IMPACT_DECAY_RATE)
	_haptic_impulse = move_toward(_haptic_impulse, 0.0, delta * HAPTIC_DECAY_RATE)

	if _ratchet_click_pulse > 0.0:
		_ratchet_click_pulse = move_toward(_ratchet_click_pulse, 0.0, delta * RATCHET_PULSE_DECAY_RATE)
		_update_ratchet_pawl_visual()


func _update_rope_tension_shimmer() -> void:
	if _rope_mat == null:
		return
	var linear_speed: float = absf(_ratio_velocity) * travel_distance
	var speed_norm: float = clampf(linear_speed / maxf(max_vertical_speed, 0.1), 0.0, 1.0)
	var tension_norm: float = clampf(_total_mass / maxf(counterweight_mass, 1.0), 0.0, 1.0)
	var shimmer: float = clampf(tension_norm * 0.55 + speed_norm * 0.45, 0.0, 1.0)
	if absf(shimmer - _last_rope_shimmer) < 0.008:
		return
	_last_rope_shimmer = shimmer
	_rope_mat.roughness = lerpf(0.86, 0.54, shimmer)
	_rope_mat.metallic = lerpf(0.08, 0.28, shimmer)


func _is_qualifying_weight_body(body: Node3D) -> bool:
	if not is_instance_valid(body):
		return false
	if body == _basket_body or body == _counterweight_body or is_ancestor_of(body):
		return false
	if body is RigidBody3D:
		if body.has_method("is_carried") and bool(body.call("is_carried")):
			return false
		var rb := body as RigidBody3D
		if rb.freeze and rb.collision_layer == 0:
			return false
		return true
	if body is CharacterBody3D:
		return true
	return false


## Cargo mass resolution (Round 6): queries get_effective_weight_kg() first (e.g., RollingBarrel 14/45/28kg
## or SwivelChair) before falling back to RigidBody3D.mass or CharacterBody3D player weight.
func _get_body_mass_kg(body: Node3D) -> float:
	if not is_instance_valid(body):
		return 0.0
	if body.has_method("get_effective_weight_kg"):
		var eff_mass: float = float(body.call("get_effective_weight_kg"))
		if is_finite(eff_mass) and eff_mass > 0.0:
			return clampf(eff_mass, 0.0, 10000.0)
	if body is RigidBody3D:
		var rb_mass: float = (body as RigidBody3D).mass
		return clampf(rb_mass, 0.0, 10000.0) if is_finite(rb_mass) else 0.0
	if body is CharacterBody3D:
		if body.has_meta(&"weight_kg"):
			var meta_w: float = float(body.get_meta(&"weight_kg"))
			if is_finite(meta_w) and meta_w >= 0.0:
				return clampf(meta_w, 0.0, 10000.0)
		var custom_mass: Variant = body.get("mass")
		if (custom_mass is float or custom_mass is int):
			var cm_f: float = float(custom_mass)
			if is_finite(cm_f) and cm_f > 0.0:
				return clampf(cm_f, 0.0, 10000.0)
		return player_mass
	return 0.0


static func _is_finite_vec3(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)


func _sum_tracked_mass() -> float:
	var sum_kg: float = 0.0
	for body_val in _tracked_bodies.values():
		if body_val is Node3D and is_instance_valid(body_val):
			sum_kg += _get_body_mass_kg(body_val as Node3D)
	return sum_kg


func _recompute_mass_and_emit() -> void:
	var new_mass: float = _sum_tracked_mass()
	var mass_changed: bool = absf(new_mass - _total_mass) > 0.001
	_total_mass = new_mass
	_update_gauge_target_angle()
	_update_rope_tension_shimmer()
	_recompute_target_ratio(mass_changed)


func _recompute_target_ratio(emit_signal_if_changed: bool) -> void:
	var prev_target: float = _target_ratio
	_target_ratio = compute_target_ratio(_total_mass)
	if emit_signal_if_changed or absf(_target_ratio - prev_target) > 0.0005:
		_pose_dirty = true
		weight_changed.emit(_total_mass, _target_ratio)


func _step_spring_damper(delta: float) -> bool:
	if not is_finite(delta) or delta <= 0.0:
		return false
	if not is_finite(_current_ratio) or not is_finite(_ratio_velocity):
		_current_ratio = clampf(_target_ratio, 0.0, 1.0)
		_ratio_velocity = 0.0
		_ratio_spring.reset(_current_ratio, 0.0)
		return true

	var dt: float = minf(delta, MAX_PHYSICS_STEP_DELTA)
	var effective_target: float = 1.0 if _ratchet_locked else _target_ratio
	if absf(effective_target - _current_ratio) < RATIO_EPSILON and absf(_ratio_velocity) < VELOCITY_EPSILON:
		if _current_ratio != effective_target or _ratio_velocity != 0.0:
			_current_ratio = effective_target
			_ratio_velocity = 0.0
			_ratio_spring.reset(_current_ratio, 0.0)
			return true
		return false

	# Wave 6B-7: Inertia-scaled SecondOrderDynamics (heavier payloads accelerate with weighty momentum)
	var shell_plus_cw: float = maxf(counterweight_mass * 1.4, 5.0)
	var inertia_ratio: float = (shell_plus_cw + _total_mass) / shell_plus_cw
	var mu_eff: float = clampf(pow(inertia_ratio, 0.45), 1.0, 2.2)
	var stiffness_scale: float = sqrt(maxf(spring_stiffness / 18.0, 0.25))
	var freq_hz: float = (BASE_SPRING_FREQ_HZ * stiffness_scale) / sqrt(mu_eff)
	var zeta: float = clampf(BASE_SPRING_ZETA + 0.07 * (mu_eff - 1.0), 0.54, 0.68)
	_ratio_spring.configure(freq_hz, zeta, BASE_SPRING_RESPONSE)

	# Keep spring state synced with clamped ratio & velocity before stepping
	_ratio_spring.y = _current_ratio
	_ratio_spring.yd = _ratio_velocity

	var spring_target: float = effective_target
	if effective_target >= 0.999 and _current_ratio < 1.0:
		spring_target = 1.035
	elif effective_target <= 0.001 and _current_ratio > 0.0 and not _ratchet_locked:
		spring_target = -0.035

	var next_ratio: float = _ratio_spring.step(dt, spring_target)
	var next_vel: float = _ratio_spring.yd

	# Viscoelastic soft-stop detent cushion in final 7% of travel (smooth arrival deceleration)
	if next_ratio > 1.0 - SOFT_STOP_ZONE and next_vel > 0.0:
		var pen: float = clampf((next_ratio - (1.0 - SOFT_STOP_ZONE)) / SOFT_STOP_ZONE, 0.0, 1.0)
		next_vel *= exp(-SOFT_STOP_CUSHION_DAMP * pen * pen * dt)
	elif next_ratio < SOFT_STOP_ZONE and next_vel < 0.0:
		var pen: float = clampf((SOFT_STOP_ZONE - next_ratio) / SOFT_STOP_ZONE, 0.0, 1.0)
		next_vel *= exp(-SOFT_STOP_CUSHION_DAMP * pen * pen * dt)

	var max_ratio_speed: float = max_vertical_speed / maxf(travel_distance, 0.05)
	next_vel = clampf(next_vel, -max_ratio_speed, max_ratio_speed)
	if _ratchet_locked and next_vel < 0.0:
		next_vel = 0.0

	var pre_stop_vel: float = next_vel
	_ratio_velocity = next_vel
	_current_ratio = clampf(_current_ratio + _ratio_velocity * dt, 0.0, 1.0)
	_ratio_spring.y = _current_ratio
	_ratio_spring.yd = _ratio_velocity

	if _current_ratio > 0.02:
		_at_top_stop = false
	if _current_ratio < 0.98:
		_at_bottom_stop = false

	if _current_ratio <= 0.0:
		_current_ratio = 0.0
		if not _at_top_stop:
			_at_top_stop = true
			var top_imp: float = clampf((absf(pre_stop_vel) * travel_distance) / maxf(max_vertical_speed, 0.1), 0.18, 1.0)
			_top_stop_impact = maxf(_top_stop_impact, top_imp)
			_haptic_impulse = maxf(_haptic_impulse, top_imp * 0.65)
			_stop_rebound_spring.impulse(top_imp * 0.42)
			_emit_stop_arrival_feedback(false, top_imp)
		if _ratio_velocity < 0.0:
			_ratio_velocity = 0.0
			_ratio_spring.yd = 0.0
	elif _current_ratio >= 1.0:
		_current_ratio = 1.0
		if not _at_bottom_stop:
			_at_bottom_stop = true
			var bot_imp: float = clampf((absf(pre_stop_vel) * travel_distance) / maxf(max_vertical_speed, 0.1), 0.18, 1.0)
			_bottom_stop_impact = maxf(_bottom_stop_impact, bot_imp)
			_haptic_impulse = maxf(_haptic_impulse, bot_imp * 0.80)
			_stop_rebound_spring.impulse(-bot_imp * 0.48)
			_emit_stop_arrival_feedback(true, bot_imp)
		if _ratio_velocity > 0.0:
			_ratio_velocity = 0.0
			_ratio_spring.yd = 0.0

	if absf(effective_target - _current_ratio) < RATIO_EPSILON and absf(_ratio_velocity) < VELOCITY_EPSILON:
		_current_ratio = effective_target
		_ratio_velocity = 0.0
		_ratio_spring.reset(_current_ratio, 0.0)
	return true


func _step_stop_rebound(dt: float) -> bool:
	if _stop_rebound_spring.is_settled(0.0, 0.001, 0.005):
		if _stop_rebound_spring.value() != 0.0 or _stop_rebound_spring.velocity() != 0.0:
			_stop_rebound_spring.reset(0.0, 0.0)
			return true
		return false
	_stop_rebound_spring.step(dt, 0.0)
	return true


func _emit_stop_arrival_feedback(is_bottom: bool, impact_norm: float) -> void:
	var pos := get_basket_drop_target_global_position()
	FeelFeedback.latch(
		self,
		pos,
		&"impact_wood" if is_bottom else &"impact_metal",
		clampf(impact_norm * 0.65, 0.18, 0.72),
		Vector3.DOWN if is_bottom else Vector3.UP,
		{"mass_kg": maxf(counterweight_mass + _total_mass, 10.0)}
	)


func _tick_pulley_creak_audio(dt: float) -> void:
	var linear_speed: float = absf(_ratio_velocity) * travel_distance
	if linear_speed <= 0.06:
		return
	var wheel_pos := to_global(Vector3(_get_left_rope_x() + PULLEY_WHEEL_RADIUS, _get_effective_frame_height(), 0.0))
	FeelFeedback.roll_or_slide_tick(self, wheel_pos, linear_speed, null, _creak_cadence_state, dt, {
		"cue": &"rope_creak",
		"step_distance": 0.48,
		"min_speed": 0.08,
		"player_coupled": _has_riding_character,
	})


func _wake_payload_if_moving() -> void:
	if absf(_ratio_velocity) <= 0.005:
		return
	for body_val in _tracked_bodies.values():
		if body_val is RigidBody3D and is_instance_valid(body_val):
			var rb := body_val as RigidBody3D
			if not rb.freeze and rb.sleeping:
				rb.sleeping = false


func _stabilize_riding_characters(dt: float = 0.016) -> void:
	_has_riding_character = false
	var safe_dt: float = maxf(dt, 1e-4)
	if is_instance_valid(_basket_body) and not _tracked_bodies.is_empty():
		var floor_top_world_y: float = _basket_body.global_position.y + BASKET_FLOOR_THICKNESS
		var basket_dy: float = _basket_body.global_position.y - _prev_basket_y
		var basket_vy: float = basket_dy / safe_dt
		for body_val in _tracked_bodies.values():
			if body_val is CharacterBody3D and is_instance_valid(body_val):
				_has_riding_character = true
				_stick_character_to_surface(body_val as CharacterBody3D, floor_top_world_y, basket_dy, basket_vy)

	if is_instance_valid(_counterweight_body) and not _cw_riders.is_empty():
		var cw_top_y: float = _counterweight_body.global_position.y + COUNTERWEIGHT_HEIGHT
		var cw_dy: float = _counterweight_body.global_position.y - _prev_cw_y
		var cw_vy: float = cw_dy / safe_dt
		var stale_cw: Array[int] = []
		for cid in _cw_riders.keys():
			var ch_ref: Variant = _cw_riders[cid]
			if not (ch_ref is CharacterBody3D) or not is_instance_valid(ch_ref):
				stale_cw.append(int(cid))
				continue
			_stick_character_to_surface(ch_ref as CharacterBody3D, cw_top_y, cw_dy, cw_vy)
		for cid in stale_cw:
			_cw_riders.erase(cid)


static func _stick_character_to_surface(ch: CharacterBody3D, surface_y: float, dy: float, vy: float) -> void:
	# Never cancel an intentional jump off the moving basket/counterweight
	if ch.velocity.y > maxf(0.85, vy + 0.65):
		return
	var foot_err: float = ch.global_position.y - surface_y
	if foot_err < -0.002 and foot_err > -0.35:
		# Ascending push-up (eliminates 2cm deadband)
		ch.global_position.y = surface_y
		if ch.velocity.y < vy:
			ch.velocity.y = vy
	elif dy < -0.0005 and foot_err >= -0.02 and foot_err <= maxf(0.09, absf(dy) + 0.05):
		# Descending magnetic foot-stick (eliminates Godot 4 downward micro-hop chatter)
		ch.global_position.y = surface_y
		ch.velocity.y = minf(ch.velocity.y, vy)
		ch.floor_snap_length = maxf(ch.floor_snap_length, absf(dy) + 0.14)


func _apply_kinematic_pose() -> void:
	if not _built:
		return

	var eff_height: float = _get_effective_frame_height()
	var left_x: float = _get_left_rope_x()
	var right_x: float = _get_right_rope_x()
	var basket_y: float = _get_basket_y(_current_ratio)
	var cw_y: float = _get_counterweight_y(_current_ratio)

	if is_instance_valid(_basket_body):
		_basket_body.position = Vector3(left_x, basket_y, 0.0)
	if is_instance_valid(_basket_visual_pivot):
		var rebound_y: float = clampf(_stop_rebound_spring.value() * STOP_REBOUND_MAX_M, -STOP_REBOUND_MAX_M, STOP_REBOUND_MAX_M)
		_basket_visual_pivot.position = Vector3(0.0, BASKET_BRIDLE_HEIGHT + rebound_y, 0.0)
		_basket_visual_pivot.rotation = Vector3(_sway_angle.x, 0.0, _sway_angle.y)
	if is_instance_valid(_counterweight_body):
		_counterweight_body.position = Vector3(right_x, cw_y, 0.0)

	var drop_m: float = _current_ratio * travel_distance
	var wheel_angle: float = drop_m / maxf(PULLEY_WHEEL_RADIUS, 0.05)
	if is_instance_valid(_left_pulley_wheel):
		_left_pulley_wheel.rotation.z = wheel_angle
	if is_instance_valid(_right_pulley_wheel):
		_right_pulley_wheel.rotation.z = wheel_angle

	var left_top_y: float = eff_height
	var left_bot_y: float = basket_y + BASKET_BRIDLE_HEIGHT
	var left_len: float = maxf(0.05, left_top_y - left_bot_y)
	if is_instance_valid(_left_rope_mesh):
		_left_rope_mesh.position = Vector3(left_x, (left_top_y + left_bot_y) * 0.5, 0.0)
		_left_rope_mesh.scale = Vector3(1.0, left_len, 1.0)

	var right_top_y: float = eff_height
	var right_bot_y: float = cw_y + COUNTERWEIGHT_SHACKLE_HEIGHT
	var right_len: float = maxf(0.05, right_top_y - right_bot_y)
	if is_instance_valid(_right_rope_mesh):
		_right_rope_mesh.position = Vector3(right_x, (right_top_y + right_bot_y) * 0.5, 0.0)
		_right_rope_mesh.scale = Vector3(1.0, right_len, 1.0)


func _update_threshold_state() -> void:
	if not _threshold_activated and _current_ratio >= threshold_ratio:
		_threshold_activated = true
		if ratchet_lock_on_threshold and not _ratchet_locked:
			_ratchet_locked = true
			_ratchet_click_pulse = 1.0
			_haptic_impulse = maxf(_haptic_impulse, 0.72)
			_update_ratchet_pawl_visual()
			_sync_ratchet_interactable()
			FeelFeedback.latch(self, get_ratchet_lever_global_position(), &"gate_unlock", 0.52, Vector3.DOWN, {"mass_kg": 8.0})
			ratchet_lock_changed.emit(true)
		_update_beacon_visual()
		threshold_crossed.emit(true)
	elif _threshold_activated and not _ratchet_locked and _current_ratio < maxf(0.0, threshold_ratio - THRESHOLD_HYSTERESIS):
		_threshold_activated = false
		_update_beacon_visual()
		threshold_crossed.emit(false)


func _update_ratchet_pawl_visual() -> void:
	var pulse_kick: float = sin(_ratchet_click_pulse * PI) * 14.0
	if is_instance_valid(_ratchet_pawl_pivot):
		var base_deg: float = 8.0 if _ratchet_locked else -28.0
		_ratchet_pawl_pivot.rotation_degrees.z = base_deg + pulse_kick
	if is_instance_valid(_ratchet_lever_handle):
		_ratchet_lever_handle.rotation_degrees.x = 34.0 if _ratchet_locked else -22.0
	if _ratchet_pawl_mat != null:
		if _ratchet_click_pulse > 0.01:
			_ratchet_pawl_mat.emission_enabled = true
			_ratchet_pawl_mat.emission = Color(0.98, 0.80, 0.24)
			_ratchet_pawl_mat.emission_energy_multiplier = 0.90 * _ratchet_click_pulse
		else:
			_ratchet_pawl_mat.emission_enabled = false
			_ratchet_pawl_mat.emission_energy_multiplier = 0.0


func _sync_ratchet_interactable() -> void:
	if not is_instance_valid(_ratchet_interactable):
		return
	_ratchet_interactable.set("interactable_id", "pulley_ratchet_%d" % get_instance_id())
	_ratchet_interactable.set("action_id", get_ratchet_release_action_id())
	_ratchet_interactable.set("title_zh", "滑轮棘轮释放杆")
	_ratchet_interactable.set("title_en", "Pulley Ratchet Lever")
	_ratchet_interactable.set("verb_zh", "释放棘轮")
	_ratchet_interactable.set("verb_en", "Release Ratchet")
	_ratchet_interactable.set("anchor_offset", Vector3(0.0, 0.28, 0.0))
	_ratchet_interactable.set("enabled", _ratchet_locked)


func _update_beacon_visual() -> void:
	if _status_beacon_mat == null:
		return
	if _ratchet_locked:
		_status_beacon_mat.albedo_color = Color(0.95, 0.78, 0.18)
		_status_beacon_mat.emission = Color(0.95, 0.78, 0.18)
		_status_beacon_mat.emission_enabled = true
		_status_beacon_mat.emission_energy_multiplier = 1.35
	elif _threshold_activated:
		_status_beacon_mat.albedo_color = Color(0.22, 0.90, 0.44)
		_status_beacon_mat.emission = Color(0.22, 0.90, 0.44)
		_status_beacon_mat.emission_enabled = true
		_status_beacon_mat.emission_energy_multiplier = 1.25
	else:
		_status_beacon_mat.albedo_color = Color(0.86, 0.34, 0.16)
		_status_beacon_mat.emission = Color(0.86, 0.34, 0.16)
		_status_beacon_mat.emission_enabled = true
		_status_beacon_mat.emission_energy_multiplier = 0.75


func _unbind_linked_gate() -> void:
	if is_instance_valid(_linked_gate_node):
		var cb := Callable(self, "_on_linked_gate_tree_exiting")
		if _linked_gate_node.tree_exiting.is_connected(cb):
			_linked_gate_node.tree_exiting.disconnect(cb)
	_linked_gate_node = null
	_linked_gate_bound = false


func _on_linked_gate_tree_exiting() -> void:
	_linked_gate_node = null
	_linked_gate_bound = false
	_linked_gate_lookup_attempted = true


func _resolve_linked_gate() -> void:
	_linked_gate_lookup_attempted = true
	if linked_gate_path.is_empty() or not is_inside_tree():
		_unbind_linked_gate()
		return
	if not has_node(linked_gate_path):
		_unbind_linked_gate()
		return
	var candidate: Node = get_node_or_null(linked_gate_path)
	if candidate is Node3D and is_instance_valid(candidate):
		_linked_gate_node = candidate as Node3D
		_linked_gate_base_pos = _linked_gate_node.position
		_linked_gate_bound = true
		var cb := Callable(self, "_on_linked_gate_tree_exiting")
		if not _linked_gate_node.tree_exiting.is_connected(cb):
			_linked_gate_node.tree_exiting.connect(cb, CONNECT_ONE_SHOT)
	else:
		_unbind_linked_gate()


func _update_linked_gate() -> void:
	if linked_gate_path.is_empty():
		return
	if not _linked_gate_bound or not is_instance_valid(_linked_gate_node):
		if _linked_gate_lookup_attempted:
			return
		_resolve_linked_gate()
	if not is_instance_valid(_linked_gate_node):
		return
	if _linked_gate_node.has_method("set_pulley_ratio"):
		_linked_gate_node.call("set_pulley_ratio", _current_ratio)
	elif _linked_gate_node.has_method("set_gate_progress"):
		_linked_gate_node.call("set_gate_progress", _current_ratio)
	else:
		_linked_gate_node.position = _linked_gate_base_pos + linked_gate_travel_offset * _current_ratio


static func _make_mat(
	albedo: Color,
	metallic: float = 0.0,
	roughness: float = 0.58,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = albedo
		mat.emission_energy_multiplier = emission_energy
	return mat


static func _add_mesh_box(
	parent: Node,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_mesh_cyl(
	parent: Node,
	node_name: String,
	top_r: float,
	bottom_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segments: int = 16,
	rot_deg: Vector3 = Vector3.ZERO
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
	mi.rotation_degrees = rot_deg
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
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 16
	tm.ring_segments = 12
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_segment_cyl(
	parent: Node,
	node_name: String,
	p_from: Vector3,
	p_to: Vector3,
	radius: float,
	mat: Material
) -> MeshInstance3D:
	var diff: Vector3 = p_to - p_from
	var seg_len: float = maxf(0.01, diff.length())
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = seg_len
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	var mid: Vector3 = (p_from + p_to) * 0.5
	var up_dir: Vector3 = diff.normalized()
	var ref_axis: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	var x_axis: Vector3 = ref_axis.cross(up_dir).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	mi.transform = Transform3D(Basis(x_axis, up_dir, z_axis), mid)
	parent.add_child(mi)
	return mi


static func _add_box_col(
	parent: Node,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO
) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = node_name
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation_degrees = rot_deg
	parent.add_child(cs)
	return cs
