@tool
class_name HandcartProp
extends RigidBody3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s dock/warehouse four-wheel wooden flatbed handcart.
## - ~1.22m x 0.82m usable deck (fits 6x 40x40cm crates in a 3x2 grid) with low perimeter guard rails.
## - Rear wrought-iron push handle (+Z) and 4 cast-iron rubber-rimmed wheels rotating with linear speed.
## - Supports three polymorphic emergent modes:
##   1) Push/Pull transport (`pushable` group, `get_push_profile`, `begin_push`, `drive_cart`).
##   2) Deck cargo velocity coupling via `CargoDeckArea` (smooth motion couples cargo; hard braking/impacts slip realistically).
##   3) Slope skateboard/coasting ride (`is_rideable() -> true`, `begin_ride`, `drive_ride`, `end_ride`).

signal push_started(operator: Node3D)
signal push_ended(operator: Node3D)
signal ride_started(rider: Node3D)
signal ride_ended(rider: Node3D, jump_off: bool)
signal cargo_changed(cargo_count: int, total_cargo_mass: float)

class PushHandle extends AcademyInteractable:
	var view_context: Dictionary = {}

	func describe(flags: Dictionary, on_activate: Callable = Callable()) -> Dictionary:
		var group := super.describe(flags, on_activate)
		if group.is_empty() or not view_context.has("player_pos"):
			return group
		var cart := get_parent() as HandcartProp
		var actor: Vector3 = view_context.player_pos
		if not cart.can_grab_handle_from(actor):
			return {}
		# Prefer the handle directly behind the cart. From either side pick cargo.
		var local := cart.to_local(actor)
		if absf(local.x) <= DECK_WIDTH * 0.6 and local.z > DECK_LENGTH * 0.5:
			group.aim_half_angle = 52.0
			group.focus_bias = 55.0
		return group

const DEFAULT_COLLISION_LAYER: int = 4
const DEFAULT_COLLISION_MASK: int = 5
const CARGO_DETECT_MASK: int = 5

# ── Physical Dimensions (meters; wheel bottom at y = 0.0, forward = -Z, handle = +Z) ──
const DECK_INNER_LENGTH: float = 1.22
const DECK_INNER_WIDTH: float = 0.82
const RAIL_THICKNESS: float = 0.022
const RAIL_HEIGHT: float = 0.055
const DECK_LENGTH: float = 1.264
const DECK_WIDTH: float = 0.864
const DECK_THICKNESS: float = 0.046
const WHEEL_RADIUS: float = 0.11
const WHEEL_WIDTH: float = 0.048
const AXLE_Y: float = 0.11
const DECK_TOP_Y: float = 0.25
const HANDLE_HEIGHT: float = 0.96
const HANDLE_RAKE_Z: float = 0.09
const WHEEL_BASE_HALF_Z: float = 0.44
const WHEEL_TRACK_HALF_X: float = 0.34

# ── Physics & Handling Tuning ──
const BASE_MASS: float = 24.0
const BASE_LINEAR_DAMP: float = 0.18
const BASE_ANGULAR_DAMP: float = 2.8
const WHEEL_FRICTION: float = 0.08
const WHEEL_BOUNCE: float = 0.0
const LATERAL_GRIP_RATE: float = 9.5
const COAST_ROLL_DAMP: float = 0.24
const MAX_PITCH_RAD: float = 0.56 # ~32 deg
const ANTI_TIP_ROLL_STIFFNESS: float = 26.0
const ANTI_TIP_ROLL_DAMPING: float = 6.5
const ANTI_TIP_PITCH_STIFFNESS: float = 14.0
const GROUND_PROBE_START_Y: float = WHEEL_RADIUS + 0.08
const GROUND_PROBE_END_Y: float = -0.22
const CREST_PITCH_GUIDE_RATE: float = 4.5

# ── Unified Physics & Game-Feel Facades (Wave 6B-2) ──
const Calc := preload("res://framework/physics/PhysicsCalculator.gd")
const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")
const SecondOrder := preload("res://framework/math/SecondOrderDynamics.gd")

# ── Push/Pull Tuning (calibrated for empty -> 6x 40x40 crates = 48kg full load) ──
const CARGO_FULL_LOAD_MASS: float = 48.0
const Tuning := preload("res://gameplay/player/GameFeel.tres")
const CART_CRR_KINETIC: float = 0.055
const CART_CRR_STATIC: float = 0.092
const CART_STRIBECK_VEL: float = 0.28
const CART_OPERATOR_PUSH_FORCE_N: float = 320.0
const PARKING_DETENT_SLOPE_SIN: float = 0.105 # ~6 deg
const PARKING_DETENT_SPEED: float = 0.30
const PARKING_DETENT_DECEL: float = 4.8
const WALL_BUMP_MIN_SPEED: float = 1.05
const WALL_BUMP_COOLDOWN_SEC: float = 0.16
const PUSH_ACCEL_EMPTY: float = 8.2
const PUSH_ACCEL_MIN: float = 7.0
const PUSH_BRAKE_DECEL_EMPTY: float = 16.0
const PUSH_BRAKE_DECEL_FULL: float = 14.0
const PUSH_TURN_SPEED_EMPTY: float = 2.25
const PUSH_TURN_SPEED_FULL: float = 1.95
const PUSH_YAW_RESPONSE: float = 15.0
const COAST_ROLL_DAMP_EMPTY: float = 0.28
const COAST_ROLL_DAMP_FULL: float = 0.14
const WEDGE_CHASSIS_BONUS_MASS: float = 18.0
const WEDGE_RIDER_BONUS_MASS: float = 65.0

# ── Cargo Coupling Tuning (Coulomb-capped velocity transfer + 2-tier stack attenuation) ──
const CARGO_SLIP_ACCEL_THRESHOLD: float = 8.5
const CARGO_TRACTION_ACCEL: float = 8.5
const CARGO_REL_DAMP_RATE: float = 8.0
const CARGO_YAW_FOLLOW_RATE: float = 10.0
const CARGO_UPPER_TIER_HEIGHT: float = 0.42
const CARGO_UPPER_TIER_COUPLING_MULT: float = 0.62
const CARGO_MAX_HEIGHT_ABOVE_DECK: float = 1.25
const CARGO_MIN_HEIGHT_OFFSET: float = -0.08
const CARGO_SLOPE_RETENTION_FRAC: float = 0.94

# ── Slope Skateboard / Ride & Juice Tuning ──
const RIDE_MAX_SPEED: float = 6.2
const RIDE_SPRINT_SPEED: float = 7.6
const RIDE_SLOPE_MAX_SPEED: float = 12.0
const RIDE_STEER_RATE: float = 1.85
const RIDE_CARVE_ALIGN_RATE: float = 3.2
const RIDE_BRAKE_DECEL: float = 11.5
const RIDE_BRAKE_BOOST_MULT: float = 1.45
const RIDE_SLOPE_BOOST_ACCEL: float = 4.8
const RIDE_DISMOUNT_JUMP_VELOCITY: float = 5.4
const RIDE_MOUNT_TIME: float = 0.26
const MAX_SUSPENSION_SAG: float = 0.018
const HANDLE_PUSH_PITCH_RAD: float = 0.12
const HANDLE_GRAB_MAX_DIST: float = 1.35

# ── Numerical Stability & Anti-Launch Guards ──
const MAX_SAFE_HORIZ_SPEED: float = 13.5
const MAX_SAFE_UPWARD_SPEED: float = 4.2
const MAX_SAFE_DOWNWARD_SPEED: float = 16.0
const MAX_SAFE_ANGULAR_SPEED: float = 8.0
const MAX_SAFE_PITCH_ROLL_RATE: float = 5.5
const MAX_IMPACT_SPEED: float = 40.0
const SLEEP_SPEED_EPS_SQ: float = 0.0001
const MIN_DELTA: float = 0.0001
const MAX_SAFE_DELTA: float = 0.05

@export var title_key: String = "[ID:prop_handcart_title]":
	set(value):
		title_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_key: String = "[ID:prop_handcart_push]":
	set(value):
		verb_key = value
		if is_node_ready():
			_sync_interactable()

@export var low_guard_rails_enabled: bool = true:
	set(value):
		if low_guard_rails_enabled == value and _built:
			return
		low_guard_rails_enabled = value
		if is_node_ready():
			_rebuild_handcart()

@export var cargo_coupling_enabled: bool = true

var _built: bool = false
var _visual_root: Node3D = null
var _deck_visual_root: Node3D = null
var _handle_pivot: Node3D = null
var _cargo_deck_area: Area3D = null
var _interactable: Node = null
var _wheel_spin_pivots: Array[Node3D] = []
var _front_steer_pivots: Array[Node3D] = []

var _push_operator: Node3D = null
var _rider: Node3D = null
# Deliberately placed cargo travels in deck space. Loose impacts still use friction.
const PlacementSurface := preload("res://framework/interaction/PlacementSurface.gd")
const CARGO_CELLS := Vector2i(2, 3)
const CARGO_PITCH := Vector2(0.410, 0.405)
const STACK_LIMIT := PlacementSurface.STACK_LIMIT
const STACK_PITCH := 0.4 + PlacementSurface.STACK_GAP
var _secured: Dictionary = {}
var _sway := Vector3.ZERO
var _sway_rate := Vector3.ZERO
var _tracked_cargo: Dictionary = {} # instance_id (int) -> RigidBody3D

var _prev_linear_vel_horiz: Vector3 = Vector3.ZERO
var _wheel_spin_angle: float = 0.0
var _steer_visual_angle: float = 0.0
var _handle_pitch_angle: float = 0.0
var _suspension_sag: float = 0.0
var _last_cargo_coupling_ratio: float = 1.0
var _driven_this_tick: bool = false
var _grounded_cache: bool = true
var _front_grounded: bool = true
var _rear_grounded: bool = true
var _ground_normal_cache: Vector3 = Vector3.UP
var _front_ground_normal: Vector3 = Vector3.UP
var _rear_ground_normal: Vector3 = Vector3.UP
var _crest_pitch_rad: float = 0.0

var _front_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _rear_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _front_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _rear_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _ray_exclude: Array[RID] = []
var _prune_scratch_ids: Array[int] = []
var _phys_profile: ObjectProfile = null
var _handle_spring: SecondOrder = SecondOrder.new(5.4, 0.70, 0.72, 0.0)
var _sag_spring: SecondOrder = SecondOrder.new(4.6, 0.62, 0.85, 0.0)
var _roll_cadence_state: Dictionary = {"dist": 0.0}
var _breakaway_strain: float = 0.0
var _wall_scrape_gain: float = 0.0
var _wall_bump_cooldown: float = 0.0
var _last_wall_bump_speed: float = 0.0
var _last_cargo_scrape_gain: float = 0.0
var _last_rattle_intensity: float = 0.0
var _last_brake_screech: float = 0.0
var _pending_haptic_impulse: float = 0.0
var _last_accel_mag: float = 0.0
var _telemetry_audio_cache: Dictionary = {
	"plank_roll_gain": 0.0,
	"plank_roll_pitch": 0.85,
	"iron_axle_creak": 0.0,
	"cargo_scrape_gain": 0.0,
	"cargo_rattle": 0.0,
	"brake_screech": 0.0,
	"breakaway_strain": 0.0,
	"wall_scrape_gain": 0.0,
}
var _telemetry_cache: Dictionary = {
	"kind": &"handcart",
	"active": false,
	"intensity": 0.0,
	"speed": 0.0,
	"audio": {},
	"haptic_impulse": 0.0,
}


func _enter_tree() -> void:
	if not is_in_group(&"pushable"):
		add_to_group(&"pushable")
	if not is_in_group(&"handcart"):
		add_to_group(&"handcart")


func _exit_tree() -> void:
	if is_instance_valid(_push_operator):
		end_push()
	else:
		_push_operator = null
	if is_instance_valid(_rider):
		end_ride(false)
	else:
		_rider = null
	for id in _secured.keys():
		_release_slot(id)
	_tracked_cargo.clear()
	_prune_scratch_ids.clear()


const SurfaceImpact := preload("res://framework/interaction/SurfaceImpact.gd")
var _surface_impact := SurfaceImpact.new()


func _ready() -> void:
	max_contacts_reported = maxi(8, max_contacts_reported)
	set_meta(&"whitebox_preserve", true)
	_init_physical_profile()
	_rebuild_handcart()
	_ray_exclude = [get_rid()]
	_front_ray_query.collision_mask = DEFAULT_COLLISION_MASK
	_front_ray_query.exclude = _ray_exclude
	_rear_ray_query.collision_mask = DEFAULT_COLLISION_MASK
	_rear_ray_query.exclude = _ray_exclude
	_prev_linear_vel_horiz = Vector3(linear_velocity.x, 0.0, linear_velocity.z)


func _clamp_step_delta(delta: float) -> float:
	if not is_finite(delta) or delta < MIN_DELTA:
		return 0.0
	return minf(delta, MAX_SAFE_DELTA)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var dt := _clamp_step_delta(delta)
	if dt <= 0.0:
		return
	delta = dt

	_sanitize_velocities()
	_prune_invalid_operators()
	if not _tracked_cargo.is_empty():
		_prune_invalid_cargo()

	if freeze:
		if is_being_pushed():
			end_push()
		if is_being_ridden():
			end_ride(false)
		_last_cargo_scrape_gain = move_toward(_last_cargo_scrape_gain, 0.0, 4.0 * delta)
		_prev_linear_vel_horiz = Vector3.ZERO
		_driven_this_tick = false
		return

	if not _secured.is_empty() and (not sleeping or not _sway.is_zero_approx() or not _sway_rate.is_zero_approx()):
		_animate_load(dt)
	# Sleep / idle short-circuit: skip redundant raycasts, wheel spins, and cargo coupling when at rest
	var v_sq := linear_velocity.length_squared()
	var w_sq := angular_velocity.length_squared()
	var is_idle_sleep := (
		not _driven_this_tick
		and not is_being_pushed()
		and not is_being_ridden()
		and (sleeping or (v_sq < SLEEP_SPEED_EPS_SQ and w_sq < SLEEP_SPEED_EPS_SQ))
		and _prev_linear_vel_horiz.length_squared() < SLEEP_SPEED_EPS_SQ
	)
	if is_idle_sleep:
		_last_cargo_coupling_ratio = 1.0
		_last_accel_mag = 0.0
		_last_cargo_scrape_gain = move_toward(_last_cargo_scrape_gain, 0.0, 5.0 * delta)
		_last_rattle_intensity = move_toward(_last_rattle_intensity, 0.0, 4.5 * delta)
		_last_brake_screech = move_toward(_last_brake_screech, 0.0, 6.0 * delta)
		_pending_haptic_impulse = move_toward(_pending_haptic_impulse, 0.0, 8.0 * delta)
		_breakaway_strain = move_toward(_breakaway_strain, 0.0, 6.0 * delta)
		_wall_scrape_gain = move_toward(_wall_scrape_gain, 0.0, 6.0 * delta)
		_wall_bump_cooldown = maxf(0.0, _wall_bump_cooldown - delta)
		var target_sag := -get_load_factor() * MAX_SUSPENSION_SAG
		if absf(_steer_visual_angle) > 0.002 or absf(_handle_pitch_angle) > 0.002 or absf(_suspension_sag - target_sag) > 0.0004:
			_update_wheel_visuals(delta)
		return

	_last_rattle_intensity = move_toward(_last_rattle_intensity, 0.0, 3.2 * delta)
	_last_brake_screech = move_toward(_last_brake_screech, 0.0, 4.5 * delta)
	_pending_haptic_impulse = move_toward(_pending_haptic_impulse, 0.0, 7.0 * delta)
	_breakaway_strain = move_toward(_breakaway_strain, 0.0, 4.5 * delta)
	_wall_scrape_gain = move_toward(_wall_scrape_gain, 0.0, 5.0 * delta)
	_wall_bump_cooldown = maxf(0.0, _wall_bump_cooldown - delta)

	_update_ground_probe()
	_apply_anti_tip_stabilization(delta)
	_apply_wheel_ground_dynamics(delta)

	if cargo_coupling_enabled and not _tracked_cargo.is_empty():
		_update_cargo_coupling(delta)
	else:
		var cart_v_h := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
		_last_accel_mag = (cart_v_h - _prev_linear_vel_horiz).length() / delta
		_last_cargo_coupling_ratio = 1.0 if cargo_coupling_enabled else 0.0
		_last_cargo_scrape_gain = move_toward(_last_cargo_scrape_gain, 0.0, 5.0 * delta)
		_prev_linear_vel_horiz = cart_v_h

	_tick_roll_cadence_feedback(delta)
	_update_wheel_visuals(delta)
	_sanitize_velocities()
	_driven_this_tick = false


# ── Geometry & Layout Queries ────────────────────────────────────────────────

func get_deck_size() -> Vector2:
	return Vector2(DECK_INNER_WIDTH, DECK_INNER_LENGTH)


func get_deck_top_y() -> float:
	return DECK_TOP_Y


func get_deck_world_center() -> Vector3:
	return to_global(Vector3(0.0, DECK_TOP_Y, 0.0))


func get_cargo_slot_local_positions() -> Array[Vector3]:
	var slots: Array[Vector3] = []
	for row in CARGO_CELLS.y:
		for col in CARGO_CELLS.x:
			var at := PlacementSurface.grid_offset(Vector2i(col, row), CARGO_CELLS, CARGO_PITCH)
			slots.append(Vector3(at.x, DECK_TOP_Y, at.y))
	return slots


func _stackable(body: Node3D) -> bool:
	return body.has_method("get_crate_dimension") and is_equal_approx(body.get_crate_dimension(), 0.4)


func configure_placement(surface: PlacementSurface, actor: Node) -> void:
	var prop: Node3D = actor.held_two_handed
	surface.frame = global_transform.translated_local(Vector3.UP * DECK_TOP_Y)
	surface.span = get_deck_size()
	surface.enabled = global_basis.y.y > 0.90 and is_instance_valid(prop) and (prop.has_method("get_crate_dimension") or prop.has_method("get_radius"))
	var cargo := get_cargo_bodies()
	surface.ignore_for_reach(cargo)
	if not surface.enabled or maxf(surface.size.x, surface.size.z) > CARGO_PITCH.y:
		surface.enabled = surface.enabled and _secured.is_empty()
		return
	surface.cells = CARGO_CELLS
	surface.pitch = CARGO_PITCH
	var levels := _cargo_levels(_stackable(prop))
	for i in levels.size():
		surface.set_level(i, levels[i])
	# Loose cargo does not have a reservation, but still blocks its column.
	var slots := get_cargo_slot_local_positions()
	for body in cargo:
		if body.freeze:
			continue
		var local := to_local(body.global_position)
		var clearance: float = 0.19 + actor._get_two_handed_half_size(body)
		for i in slots.size():
			var offset := local - slots[i]
			if absf(offset.x) < clearance and absf(offset.z) < clearance:
				surface.set_level(i, PlacementSurface.BLOCKED)


func get_handle_world_transform() -> Transform3D:
	if is_instance_valid(_handle_pivot) and _handle_pivot.is_inside_tree():
		return _handle_pivot.global_transform.translated_local(Vector3(0, HANDLE_HEIGHT - DECK_TOP_Y, HANDLE_RAKE_Z + 0.015))
	var local_pos := Vector3(0.0, HANDLE_HEIGHT, DECK_LENGTH * 0.5 + HANDLE_RAKE_Z)
	return global_transform * Transform3D(Basis.IDENTITY, local_pos)


func get_ride_anchor_world_position() -> Vector3:
	return to_global(Vector3(0.0, DECK_TOP_Y + 0.02, 0.08))


func get_wheel_spin_angle() -> float:
	return _wheel_spin_angle


func get_cargo_deck_area() -> Area3D:
	return _cargo_deck_area


func get_interactable() -> Node:
	return _interactable


func resolve_title() -> String:
	return _resolve_localized_text(title_key, "Wooden Handcart")


func resolve_verb() -> String:
	return _resolve_localized_text(verb_key, "Push Cart")


# ── Cross-Prop Protocol, Audio/Haptic Telemetry & Door-Wedge API ─────────────

func get_prop_kind() -> StringName:
	return &"handcart"


func on_thrown_prop_impact(
	_thrower: Node,
	_thrown_body: Node3D,
	impact_velocity: Vector3,
	impact_point: Vector3,
	impact_mass: float
) -> void:
	## Applies rolling impulse along the cart wheelbase scaled by current cargo load + rattle feedback.
	if freeze or not impact_velocity.is_finite() or not impact_point.is_finite():
		return
	if not is_finite(impact_mass) or impact_mass <= 0.0:
		return
	if SurfaceImpact.strong(impact_velocity, impact_mass):
		scatter_load.call_deferred(impact_velocity, impact_point)
	_sanitize_velocities()
	var v_horiz := Vector3(impact_velocity.x, 0.0, impact_velocity.z)
	var v_len := v_horiz.length()
	if not is_finite(v_len) or v_len < 0.05:
		return
	if v_len > MAX_IMPACT_SPEED:
		v_horiz = v_horiz * (MAX_IMPACT_SPEED / v_len)
		v_len = MAX_IMPACT_SPEED

	sleeping = false
	var safe_m := clampf(impact_mass, 0.2, 80.0)
	var eff_m := get_effective_mass()
	var momentum := v_horiz * safe_m
	var forward := _get_flat_forward()
	var right := _get_flat_right()
	var dv_fwd := (momentum.dot(forward) / eff_m) * 0.72
	var dv_lat := (momentum.dot(right) / eff_m) * 0.22
	var dv_horiz := forward * dv_fwd + right * dv_lat
	var dv_len := dv_horiz.length()
	if is_finite(dv_len) and dv_len > MAX_SAFE_HORIZ_SPEED:
		dv_horiz = dv_horiz * (MAX_SAFE_HORIZ_SPEED / dv_len)
	if dv_horiz.is_finite():
		linear_velocity = Vector3(linear_velocity.x + dv_horiz.x, linear_velocity.y, linear_velocity.z + dv_horiz.z)

	# Off-center hit imparts controlled yaw spin (lever arm clamped to chassis length)
	var r := impact_point - global_position
	var r_horiz := Vector3(r.x, 0.0, r.z)
	var r_len := r_horiz.length()
	if is_finite(r_len) and r_len > DECK_LENGTH:
		r_horiz = r_horiz * (DECK_LENGTH / r_len)
	var torque_y := r_horiz.cross(momentum).y / maxf(eff_m * 0.45, 4.0)
	if is_finite(torque_y):
		angular_velocity.y = clampf(angular_velocity.y + clampf(torque_y * 0.25, -2.2, 2.2), -MAX_SAFE_ANGULAR_SPEED, MAX_SAFE_ANGULAR_SPEED)

	var impact_strength := clampf((safe_m * v_len) / maxf(eff_m * 1.4, 10.0), 0.0, 1.0)
	_last_rattle_intensity = maxf(_last_rattle_intensity, clampf(impact_strength * (0.45 + 0.55 * get_load_factor()), 0.15, 1.0))
	_pending_haptic_impulse = maxf(_pending_haptic_impulse, impact_strength)
	_sag_spring.impulse(-0.14 * impact_strength)
	_sync_physical_profile_mass()
	FeelFeedback.impact(self, impact_point, v_len, _phys_profile, {
		"normal": -v_horiz.normalized(),
		"trauma_mult": 0.55,
		"punch_mult": 0.024,
		"cooldown_ms": 110,
	})
	_sanitize_velocities()


func get_load_factor() -> float:
	return clampf(get_cargo_mass() / CARGO_FULL_LOAD_MASS, 0.0, 1.0)


func get_wedge_resistance_mass() -> float:
	## Effective structural blocking resistance (kg-equivalent) for iron gates / rolling shutters.
	if is_queued_for_deletion():
		return 0.0
	var total := maxf(mass, 1.0) + get_cargo_mass()
	if _grounded_cache:
		total += WEDGE_CHASSIS_BONUS_MASS
	if is_being_ridden():
		total += WEDGE_RIDER_BONUS_MASS
	return total


func get_visual_feedback_state() -> Dictionary:
	return {
		"wheel_spin_angle": _wheel_spin_angle,
		"steer_visual_angle": _steer_visual_angle,
		"handle_pitch_angle": _handle_pitch_angle,
		"suspension_sag": _suspension_sag,
	}


func get_interaction_telemetry() -> Dictionary:
	## Zero-allocation telemetry combining wheel creak, cargo rattle, brake screech, and haptic impulse.
	var speed := Vector2(linear_velocity.x, linear_velocity.z).length()
	if not is_finite(speed):
		speed = 0.0
	var load_f := get_load_factor()
	var grounded := _grounded_cache
	var roll_gain := 0.0
	var roll_pitch := 0.85
	var axle_creak := 0.0
	if grounded and speed > 0.05:
		roll_gain = clampf((speed / 6.0) * (0.75 + 0.35 * load_f), 0.0, 1.0)
		roll_pitch = clampf(0.75 + (speed / 10.0) * 0.65 - load_f * 0.12, 0.65, 1.45)
		var turn_stress := clampf(absf(angular_velocity.y) / 2.2, 0.0, 1.0)
		var low_speed_weight := clampf(1.0 - speed / 7.5, 0.25, 1.0)
		axle_creak = clampf((0.25 + 0.75 * load_f) * (0.35 * low_speed_weight + 0.65 * turn_stress), 0.0, 1.0)

	var cargo_rattle := clampf(_last_rattle_intensity, 0.0, 1.0)
	if grounded and speed > 0.4 and not _tracked_cargo.is_empty():
		var speed_rattle := clampf((speed / 8.0) * (0.30 + 0.70 * load_f), 0.0, 0.75)
		cargo_rattle = maxf(cargo_rattle, speed_rattle)

	var scrape := clampf(_last_cargo_scrape_gain, 0.0, 1.0)
	var screech := clampf(_last_brake_screech, 0.0, 1.0)

	axle_creak = maxf(axle_creak, clampf(_breakaway_strain * (0.45 + 0.55 * load_f), 0.0, 1.0))
	_telemetry_audio_cache["plank_roll_gain"] = roll_gain
	_telemetry_audio_cache["plank_roll_pitch"] = roll_pitch
	_telemetry_audio_cache["iron_axle_creak"] = axle_creak
	_telemetry_audio_cache["cargo_scrape_gain"] = scrape
	_telemetry_audio_cache["cargo_rattle"] = cargo_rattle
	_telemetry_audio_cache["brake_screech"] = screech
	_telemetry_audio_cache["breakaway_strain"] = clampf(_breakaway_strain, 0.0, 1.0)
	_telemetry_audio_cache["wall_scrape_gain"] = clampf(_wall_scrape_gain, 0.0, 1.0)

	var active := is_being_pushed() or is_being_ridden() or speed > 0.08 or _pending_haptic_impulse > 0.02
	var intensity := clampf(maxf(maxf(roll_gain, cargo_rattle), maxf(screech, scrape)), 0.0, 1.0)

	_telemetry_cache["kind"] = &"handcart"
	_telemetry_cache["active"] = active
	_telemetry_cache["intensity"] = intensity
	_telemetry_cache["speed"] = speed
	_telemetry_cache["audio"] = _telemetry_audio_cache
	_telemetry_cache["haptic_impulse"] = clampf(_pending_haptic_impulse, 0.0, 1.0)
	return _telemetry_cache


func get_cart_audio_params() -> Dictionary:
	## Continuous normalized audio parameters for wood-plank rolling, iron axle creak, and cargo scrape.
	var telem := get_interaction_telemetry()
	var a: Dictionary = telem["audio"]
	return {
		"plank_roll_gain": float(a["plank_roll_gain"]),
		"plank_roll_pitch": float(a["plank_roll_pitch"]),
		"iron_axle_creak": float(a["iron_axle_creak"]),
		"cargo_scrape_gain": float(a["cargo_scrape_gain"]),
		"cargo_rattle": float(a["cargo_rattle"]),
		"brake_screech": float(a["brake_screech"]),
		"speed_mps": float(telem["speed"]),
		"load_factor": get_load_factor(),
		"grounded": _grounded_cache,
	}


# ── Input Ergonomics & Conflict Resolution (E / Space / Shift) ───────────────

func can_grab_handle_from(actor_world_pos: Vector3) -> bool:
	## Restricts [E] handle grabbing to the rear handle zone so picking up cargo on the deck never conflicts.
	if freeze or not actor_world_pos.is_finite():
		return false
	if is_being_pushed():
		return true
	var local_p := to_local(actor_world_pos)
	var handle_z := DECK_LENGTH * 0.5 + HANDLE_RAKE_Z
	var dx := local_p.x
	var dz := local_p.z - handle_z
	var dist_sq := dx * dx + dz * dz
	return absf(local_p.y) < 0.65 and local_p.z >= (DECK_LENGTH * 0.5 - 0.18) and dist_sq <= (HANDLE_GRAB_MAX_DIST * HANDLE_GRAB_MAX_DIST)


func can_mount_deck_from(actor_world_pos: Vector3, approach := Vector3.ZERO) -> bool:
	if not is_rideable() or is_being_pushed() or not actor_world_pos.is_finite():
		return false
	var local_p := to_local(actor_world_pos)
	# Step aboard with one press from the front or side. Keep the handle and
	# jumps facing away from the deck available for normal movement.
	if not approach.is_zero_approx() and absf(local_p.y) <= 0.34 and local_p.z < DECK_LENGTH * 0.5:
		var toward := (get_ride_anchor_world_position() - actor_world_pos).slide(Vector3.UP)
		if toward.length() <= 1.16 and approach.dot(toward.normalized()) > 0.55:
			return true
	return (
		absf(local_p.x) <= DECK_WIDTH * 0.65
		and absf(local_p.z) <= DECK_LENGTH * 0.65
		and local_p.y >= DECK_TOP_Y - 0.12
		and local_p.y <= DECK_TOP_Y + 1.35
	)


func resolve_interact_action(player: Node3D, actor_world_pos: Vector3 = Vector3.INF) -> Dictionary:
	## Conflict-free [E] resolver:
	## - Already pushing -> releases handle cleanly.
	## - Currently riding -> ignores [E] (keeps Space dedicated to hop-off).
	## - Standing beside/front of loaded deck -> yields [E] to cargo pickup.
	## - Near rear handle -> grabs handle to begin push/pull.
	_prune_invalid_operators()
	if not is_instance_valid(player) or player.is_queued_for_deletion() or freeze:
		return {"handled": false, "action": "invalid"}
	if is_being_pushed() and _push_operator == player:
		end_push()
		return {"handled": true, "action": "release_handle"}
	if is_being_ridden() and _rider == player:
		return {"handled": false, "action": "riding_ignore_e"}
	if actor_world_pos.is_finite() and not can_grab_handle_from(actor_world_pos):
		if get_cargo_count() > 0:
			return {"handled": false, "action": "yield_to_cargo"}
		return {"handled": false, "action": "out_of_handle_zone"}
	var ok := begin_push(player)
	return {"handled": ok, "action": "grab_handle" if ok else "busy"}


func get_push_profile() -> Dictionary:
	var load_factor := get_load_factor()
	return {
		"max_push_speed": Tuning.carry.cart_push_speed * lerpf(1.0, Tuning.carry.cart_loaded_ratio, load_factor),
		"sprint_speed_mult": Tuning.carry.cart_sprint_mult,
		"push_accel": lerpf(PUSH_ACCEL_EMPTY, PUSH_ACCEL_MIN, load_factor),
		"turn_speed": lerpf(PUSH_TURN_SPEED_EMPTY, PUSH_TURN_SPEED_FULL, load_factor),
		"brake_decel": lerpf(PUSH_BRAKE_DECEL_EMPTY, PUSH_BRAKE_DECEL_FULL, load_factor),
		"load_factor": load_factor,
		"push_mass": get_effective_mass(),
		"rollable": false,
		"steerable": true,
		"cart_mode": true,
	}


func begin_push(player: Node3D) -> bool:
	_prune_invalid_operators()
	if not is_instance_valid(player) or player.is_queued_for_deletion() or freeze:
		return false
	if is_being_pushed() and _push_operator == player:
		return true
	if is_being_pushed() and _push_operator != player:
		return false
	if is_being_ridden() and _rider != player:
		return false
	if _rider == player:
		end_ride(false)
	_push_operator = player
	sleeping = false
	_handle_spring.impulse(1.65)
	_pending_haptic_impulse = maxf(_pending_haptic_impulse, 0.22)
	FeelFeedback.latch(
		self,
		get_handle_world_transform().origin,
		&"switch_toggle",
		0.32,
		-_get_flat_forward(),
		{"mass_kg": get_effective_mass(), "max_feel_dist_m": 8.0}
	)
	push_started.emit(player)
	return true


func end_push() -> void:
	if not is_instance_valid(_push_operator):
		_push_operator = null
		return
	var prev := _push_operator
	_push_operator = null
	_breakaway_strain = 0.0
	_handle_spring.impulse(-1.25)
	FeelFeedback.latch(
		self,
		get_handle_world_transform().origin,
		&"switch_toggle",
		0.16,
		Vector3.UP,
		{"mass_kg": get_effective_mass(), "max_feel_dist_m": 6.0}
	)
	push_ended.emit(prev)


func is_being_pushed() -> bool:
	return is_instance_valid(_push_operator) and not _push_operator.is_queued_for_deletion()


func get_push_operator() -> Node3D:
	return _push_operator if is_being_pushed() else null


func drive_cart(wish_dir: Vector3, turn_input: float, sprinting: bool, delta: float) -> void:
	var dt := _clamp_step_delta(delta)
	if freeze or dt <= 0.0:
		return
	delta = dt
	_sanitize_velocities()
	_prune_invalid_operators()
	if not wish_dir.is_finite():
		wish_dir = Vector3.ZERO
	var safe_turn := clampf(turn_input if is_finite(turn_input) else 0.0, -1.0, 1.0)

	sleeping = false
	_driven_this_tick = true

	var prof := get_push_profile()
	var load_f := float(prof["load_factor"])
	var eff_mass := float(prof["push_mass"])
	var max_spd := float(prof["max_push_speed"]) * (float(prof["sprint_speed_mult"]) if sprinting else 1.0)
	var accel := float(prof["push_accel"])
	var turn_spd := float(prof["turn_speed"])
	var brake_decel := float(prof["brake_decel"])
	var grounded := _grounded_cache
	var air_scale := 1.0 if grounded else 0.20

	var forward := _get_flat_forward()
	var right := _get_flat_right()
	var v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var v_fwd := v_horiz.dot(forward)
	var v_lat := v_horiz.dot(right)

	# Stribeck static-to-kinetic breakaway resistance (tactile weight on start, silky glide at speed)
	var mu_eff := Calc.compute_stribeck_friction_coeff(v_fwd, CART_CRR_STATIC, CART_CRR_KINETIC, CART_STRIBECK_VEL)
	var stiction_01 := clampf((mu_eff - CART_CRR_KINETIC) / maxf(CART_CRR_STATIC - CART_CRR_KINETIC, 0.001), 0.0, 1.0)

	# Slope force balance (uphill effort scaling + downhill assist + hill-hold rollback resistance)
	var slope_grade_signed := 0.0
	if grounded and _ground_normal_cache.is_finite() and _ground_normal_cache.length_squared() > 0.5:
		slope_grade_signed = clampf(-_ground_normal_cache.normalized().dot(forward), -0.65, 0.65)
	var push_force_n := CART_OPERATOR_PUSH_FORCE_N * (1.25 if sprinting else 1.0)
	var slope_bal := Calc.compute_slope_force_balance(eff_mass, slope_grade_signed, mu_eff, push_force_n)
	var slope_speed_mult := clampf(float(slope_bal.get("speed_mult", 1.0)), 0.52, 1.25)

	var wish_horiz := Vector3(wish_dir.x, 0.0, wish_dir.z)
	var has_wish := wish_horiz.length_squared() > 0.0004
	# Effortful low-speed pivot, nimble walk steering, wider arc at sprint speed.
	var turning := lerpf(lerpf(0.96, 0.78, load_f), 0.66, smoothstep(0.35, 3.2, absf(v_fwd)))
	var desired_yaw_rate := -safe_turn * turn_spd * turning

	if has_wish:
		var w := wish_horiz.normalized()
		var w_fwd := w.dot(forward)
		var w_lat := w.dot(right)
		# Smoothly steer toward wish direction if player didn't provide explicit turn_input
		if absf(safe_turn) < 0.01 and absf(w_lat) > 0.05:
			var steer_sign := 1.0 if w_fwd >= -0.25 else -1.0
			desired_yaw_rate = clampf(-w_lat * steer_sign * turn_spd * turning, -turn_spd, turn_spd)
		var target_fwd_speed := clampf(w_fwd, -1.0, 1.0) * max_spd * slope_speed_mult
		# Pulling backwards (-w_fwd) is slightly more controlled than pushing forward
		if target_fwd_speed < 0.0:
			target_fwd_speed *= 0.80
		var is_reversing_brake := (v_fwd * target_fwd_speed < 0.0)
		var breakaway_scale := 1.0
		if not is_reversing_brake and absf(target_fwd_speed) > absf(v_fwd):
			# Tactile Stribeck resistance at v ~ 0 that opens into smooth kinetic acceleration
			breakaway_scale = lerpf(1.0, lerpf(0.72, 0.48, load_f), stiction_01)
			_breakaway_strain = maxf(_breakaway_strain, stiction_01 * (0.45 + 0.55 * load_f))
		else:
			_breakaway_strain = move_toward(_breakaway_strain, 0.0, 6.0 * delta)
		var rate := (brake_decel if is_reversing_brake else accel * breakaway_scale) * air_scale
		v_fwd = move_toward(v_fwd, target_fwd_speed, rate * delta)
	else:
		_breakaway_strain = move_toward(_breakaway_strain, 0.0, 6.0 * delta)
		# Active hill-hold rollback prevention while operator holds the handle on a slope
		var hold_decel := brake_decel * 0.87
		if grounded and absf(slope_grade_signed) > 0.03 and bool(slope_bal.get("can_hold_hill", true)):
			hold_decel += absf(slope_grade_signed) * Calc.DEFAULT_GRAVITY * 1.15
		v_fwd = move_toward(v_fwd, 0.0, hold_decel * air_scale * delta)

	# Dampen sideways scrub so the cart rolls cleanly along its wheelbase
	v_lat *= exp(-LATERAL_GRIP_RATE * 1.75 * air_scale * delta)
	var next_horiz := forward * v_fwd + right * v_lat
	linear_velocity = Vector3(next_horiz.x, linear_velocity.y, next_horiz.z)

	# Load-scaled differential turn damping: heavier cargo has authentic rotational inertia
	var load_yaw_resp := lerpf(PUSH_YAW_RESPONSE, PUSH_YAW_RESPONSE * 0.62, load_f)
	var yaw_blend := 1.0 - exp(-load_yaw_resp * (1.45 if absf(safe_turn) < 0.01 else 1.0) * air_scale * delta)
	angular_velocity.y = lerpf(angular_velocity.y, desired_yaw_rate, yaw_blend)
	var steer_norm := clampf(-desired_yaw_rate / maxf(turn_spd, 0.1), -1.0, 1.0)
	_steer_visual_angle = lerpf(_steer_visual_angle, steer_norm * 0.34, 1.0 - exp(-11.0 * delta))


# ── Slope Skateboard / Coasting Ride Mode ────────────────────────────────────

func is_rideable() -> bool:
	return not freeze


func get_ride_profile() -> Dictionary:
	return {
		"max_speed": RIDE_MAX_SPEED,
		"sprint_speed": RIDE_SPRINT_SPEED,
		"slope_max_speed": RIDE_SLOPE_MAX_SPEED,
		"accel": 5.5,
		"brake": RIDE_BRAKE_DECEL,
		"turn_accel": 9.0,
		"coast_damp": COAST_ROLL_DAMP,
		"mount_time": RIDE_MOUNT_TIME,
		"cam_height_bonus": 0.12,
		"cam_arm_bonus": 0.25,
		"ride_surface_y": DECK_TOP_Y,
	}


func is_grounded() -> bool:
	if not is_inside_tree():
		return _grounded_cache
	_update_ground_probe()
	return _grounded_cache


func is_grounded_for_ride() -> bool:
	return is_grounded()


func is_front_grounded() -> bool:
	return _front_grounded


func is_rear_grounded() -> bool:
	return _rear_grounded


func get_ground_normal() -> Vector3:
	return _ground_normal_cache


func get_ground_probe_state() -> Dictionary:
	return {
		"grounded": _grounded_cache,
		"front_grounded": _front_grounded,
		"rear_grounded": _rear_grounded,
		"normal": _ground_normal_cache,
		"front_normal": _front_ground_normal,
		"rear_normal": _rear_ground_normal,
		"crest_pitch_rad": _crest_pitch_rad,
	}


func begin_ride(rider: Node3D) -> bool:
	_prune_invalid_operators()
	if not is_rideable() or not is_instance_valid(rider) or rider.is_queued_for_deletion():
		return false
	if is_being_ridden() and _rider == rider:
		return true
	if is_being_ridden() and _rider != rider:
		return false
	if is_being_pushed() and _push_operator != rider:
		return false
	if is_being_pushed() and _push_operator == rider:
		end_push()
	_rider = rider
	sleeping = false
	ride_started.emit(rider)
	return true


func end_ride(jump_off: bool = true) -> Dictionary:
	var prev := _rider
	_rider = null
	_sanitize_velocities()
	var cart_v := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	if not cart_v.is_finite():
		cart_v = Vector3.ZERO
	var launch_vel := cart_v * 0.75 + (Vector3.UP * RIDE_DISMOUNT_JUMP_VELOCITY if jump_off else Vector3.ZERO)
	if is_instance_valid(prev):
		ride_ended.emit(prev, jump_off)
	return {
		"dismounted": true,
		"jump_off": jump_off,
		"launch_velocity": launch_vel,
		"dismount_position": get_ride_anchor_world_position() + Vector3.UP * 0.25,
	}


func is_being_ridden() -> bool:
	return is_instance_valid(_rider) and not _rider.is_queued_for_deletion()


func get_rider() -> Node3D:
	return _rider if is_being_ridden() else null


func drive_ride(steer_input: float, brake_input: float, jump_pressed: bool, delta: float) -> Dictionary:
	## Slope skateboard/coasting controller:
	## - steer_input: -1.0 (A / left) to +1.0 (D / right)
	## - brake_input: 0.0 to 1.0 (S / brake)
	## - jump_pressed: true (Space / jump off cart)
	_prune_invalid_operators()
	if jump_pressed:
		return end_ride(true)

	var dt := _clamp_step_delta(delta)
	if freeze or dt <= 0.0:
		return {"dismounted": false, "speed": 0.0, "slope_grade": 0.0}
	delta = dt
	_sanitize_velocities()

	var safe_steer := clampf(steer_input if is_finite(steer_input) else 0.0, -1.0, 1.0)
	var safe_brake := clampf(brake_input if is_finite(brake_input) else 0.0, 0.0, 1.5)

	sleeping = false
	_driven_this_tick = true

	var grounded := _grounded_cache
	var air_scale := 1.0 if grounded else 0.18
	var forward := _get_flat_forward()
	var right := _get_flat_right()
	var v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var speed := v_horiz.length()

	# Steering authority scales gracefully with movement speed while still allowing gentle low-speed nudges
	var speed_steer_factor := clampf(0.45 + speed * 0.20, 0.45, 1.25)
	var target_yaw := -safe_steer * RIDE_STEER_RATE * speed_steer_factor
	angular_velocity.y = lerpf(angular_velocity.y, target_yaw, 1.0 - exp(-9.0 * air_scale * delta))
	_steer_visual_angle = lerpf(_steer_visual_angle, safe_steer * 0.32, 1.0 - exp(-12.0 * delta))

	# Slope acceleration: downhill tangent accelerates cart smoothly up to RIDE_SLOPE_MAX_SPEED
	var slope_grade := 0.0
	if grounded and _ground_normal_cache.is_finite() and _ground_normal_cache.length_squared() > 0.5:
		var n := _ground_normal_cache.normalized()
		var downhill := Vector3.DOWN - n * Vector3.DOWN.dot(n)
		slope_grade = clampf(downhill.length(), 0.0, 0.85)
		if slope_grade > 0.03:
			var downhill_horiz := Vector3(downhill.x, 0.0, downhill.z).normalized()
			v_horiz += downhill_horiz * (RIDE_SLOPE_BOOST_ACCEL * slope_grade * delta)

	# Carve velocity toward the steered heading so A/D actually curves the trajectory
	var v_fwd := v_horiz.dot(forward)
	var v_lat := v_horiz.dot(right)
	if grounded and absf(v_fwd) > 0.15:
		var carve_transfer := v_lat * (1.0 - exp(-RIDE_CARVE_ALIGN_RATE * delta))
		v_lat -= carve_transfer
	else:
		v_lat *= exp(-LATERAL_GRIP_RATE * 0.65 * air_scale * delta)

	# Progressive S-key braking (with brake screech audio/haptic telemetry)
	if safe_brake > 0.01:
		var pre_brake_spd := Vector2(v_fwd, v_lat).length()
		v_fwd = move_toward(v_fwd, 0.0, RIDE_BRAKE_DECEL * safe_brake * air_scale * delta)
		v_lat = move_toward(v_lat, 0.0, RIDE_BRAKE_DECEL * safe_brake * air_scale * delta)
		if grounded and pre_brake_spd > 0.8:
			var screech := clampf((pre_brake_spd / 5.5) * safe_brake, 0.0, 1.0)
			_last_brake_screech = maxf(_last_brake_screech, screech)
			_pending_haptic_impulse = maxf(_pending_haptic_impulse, screech * 0.45)
	else:
		# Very low rolling resistance while coasting on wheels
		v_fwd *= exp(-COAST_ROLL_DAMP * 0.55 * air_scale * delta)

	var next_horiz := forward * v_fwd + right * v_lat
	var next_spd := next_horiz.length()
	if next_spd > RIDE_SLOPE_MAX_SPEED:
		next_horiz = next_horiz * (RIDE_SLOPE_MAX_SPEED / next_spd)
		next_spd = RIDE_SLOPE_MAX_SPEED

	linear_velocity = Vector3(next_horiz.x, linear_velocity.y, next_horiz.z)
	return {
		"dismounted": false,
		"speed": next_spd,
		"slope_grade": slope_grade,
		"grounded": grounded,
	}


func apply_handbrake(delta: float, boosted: bool = false) -> float:
	## Dedicated handbrake decelerator (used for Space handbrake or Shift brake boost).
	var dt := _clamp_step_delta(delta)
	if freeze or dt <= 0.0:
		return 0.0
	var brake_str := RIDE_BRAKE_BOOST_MULT if boosted else 1.0
	var res := drive_ride(0.0, brake_str, false, dt)
	return float(res.get("speed", 0.0))


func apply_rider_input(move_vec: Vector2, jump_pressed: bool, sprint_held: bool, delta: float) -> Dictionary:
	## Duck-typed ShoulderPlayer3D mount hook for both push-handle mode and slope scooter-ride mode.
	## move_vec follows Godot Input.get_vector: x = A(-1)/D(+1), y = W(-1)/S(+1).
	_prune_invalid_operators()
	var dt := _clamp_step_delta(delta)
	if freeze or dt <= 0.0:
		return {"mode": "idle", "dismounted": false, "speed": 0.0}
	delta = dt
	_sanitize_velocities()
	var safe_x := clampf(move_vec.x if is_finite(move_vec.x) else 0.0, -1.0, 1.0)
	var safe_y := clampf(move_vec.y if is_finite(move_vec.y) else 0.0, -1.0, 1.0)

	if is_being_pushed():
		if jump_pressed:
			end_push()
			return {"mode": "push", "dismounted": true, "launch_velocity": Vector3.ZERO}
		var fwd := _get_flat_forward()
		var wish := fwd * (-safe_y)
		drive_cart(wish, safe_x, sprint_held, delta)
		return {
			"mode": "push",
			"dismounted": false,
			"speed": Vector2(linear_velocity.x, linear_velocity.z).length(),
		}

	if not is_being_ridden():
		return {
			"mode": "idle",
			"dismounted": true,
			"speed": Vector2(linear_velocity.x, linear_velocity.z).length(),
			"launch_velocity": Vector3.ZERO,
		}

	# Scooter-ride mode: Space hops off; S brakes (Shift boosts braking); W gives gentle flat-ground kick
	if jump_pressed:
		var dismount := end_ride(true)
		dismount["mode"] = "ride"
		return dismount

	var brake := clampf(safe_y, 0.0, 1.0)
	if brake > 0.01 and sprint_held:
		brake = minf(brake * RIDE_BRAKE_BOOST_MULT, 1.5)
	if safe_y < -0.15 and _grounded_cache:
		var forward := _get_flat_forward()
		var right := _get_flat_right()
		var kick_cap := RIDE_SPRINT_SPEED if sprint_held else RIDE_MAX_SPEED
		var v_h := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
		var v_fwd := v_h.dot(forward)
		if v_fwd < kick_cap:
			var next_fwd := move_toward(v_fwd, kick_cap, 4.5 * (-safe_y) * delta)
			var next_h := forward * next_fwd + right * v_h.dot(right)
			linear_velocity = Vector3(next_h.x, linear_velocity.y, next_h.z)

	var ride_res := drive_ride(safe_x, brake, false, delta)
	ride_res["mode"] = "ride"
	return ride_res


func request_rider_dismount(player: Node3D) -> Vector3:
	## Duck-typed ShoulderPlayer3D dismount hook; returns launch velocity for scooter hop-off or ZERO for push release.
	_prune_invalid_operators()
	var valid_p := is_instance_valid(player)
	if is_being_pushed() and (not valid_p or player == _push_operator):
		end_push()
		return Vector3.ZERO
	if is_being_ridden() and (not valid_p or player == _rider):
		var res := end_ride(true)
		return res.get("launch_velocity", Vector3.ZERO) as Vector3
	return Vector3.ZERO


func drive_ride_from_input(delta: float) -> Dictionary:
	## Convenience wrapper reading standard WASD + Space keys when riding in-game.
	var steer := 0.0
	if Input.is_physical_key_pressed(KEY_A):
		steer -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		steer += 1.0
	var brake := 1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0
	var jump := Input.is_physical_key_pressed(KEY_SPACE)
	return drive_ride(steer, brake, jump, delta)


func apply_pedal_drive(wish_dir: Vector3, sprinting: bool, delta: float) -> void:
	## Compatibility adapter for ShoulderPlayer3D's ride loop.
	var dt := _clamp_step_delta(delta)
	if not is_rideable() or freeze or dt <= 0.0:
		return
	delta = dt
	_sanitize_velocities()
	if not wish_dir.is_finite():
		wish_dir = Vector3.ZERO
	var forward := _get_flat_forward()
	var right := _get_flat_right()
	var wish_horiz := Vector3(wish_dir.x, 0.0, wish_dir.z)
	var steer := 0.0
	var brake := 0.0
	if wish_horiz.length_squared() > 0.0004:
		var w := wish_horiz.normalized()
		steer = clampf(w.dot(right), -1.0, 1.0)
		var fwd_intent := w.dot(forward)
		if fwd_intent < -0.25:
			brake = clampf(-fwd_intent, 0.0, 1.0)
		elif fwd_intent > 0.25 and _grounded_cache:
			# Gentle foot-kick push when accelerating on flat ground
			var kick_cap := RIDE_SPRINT_SPEED if sprinting else RIDE_MAX_SPEED
			var v_fwd := Vector3(linear_velocity.x, 0.0, linear_velocity.z).dot(forward)
			if v_fwd < kick_cap:
				var next_fwd := move_toward(v_fwd, kick_cap, 4.5 * fwd_intent * delta)
				var v_lat := Vector3(linear_velocity.x, 0.0, linear_velocity.z).dot(right)
				var next_h := forward * next_fwd + right * v_lat
				linear_velocity = Vector3(next_h.x, linear_velocity.y, next_h.z)
	drive_ride(steer, brake, false, delta)


# ── Cargo Tracking & Velocity Coupling ───────────────────────────────────────

func get_cargo_bodies() -> Array[RigidBody3D]:
	if not _tracked_cargo.is_empty():
		_prune_invalid_cargo()
	var result: Array[RigidBody3D] = []
	for id_key in _tracked_cargo:
		var body = _tracked_cargo[id_key]
		if is_instance_valid(body) and body is RigidBody3D:
			result.append(body as RigidBody3D)
	return result


func get_cargo_count() -> int:
	if not _tracked_cargo.is_empty():
		_prune_invalid_cargo()
	return _tracked_cargo.size()


func get_cargo_mass() -> float:
	if not _tracked_cargo.is_empty():
		_prune_invalid_cargo()
	var total := 0.0
	for id_key in _tracked_cargo:
		var body = _tracked_cargo[id_key]
		if is_instance_valid(body) and body is RigidBody3D:
			var rb := body as RigidBody3D
			if (not rb.freeze or _secured.has(id_key)) and not rb.is_queued_for_deletion():
				var m := float(rb.call("get_effective_mass")) if rb.has_method("get_effective_mass") else rb.mass
				if is_finite(m) and m > 0.0:
					total += m
	return total


func get_effective_mass() -> float:
	return maxf(mass + get_cargo_mass(), 1.0)


func get_last_cargo_coupling_ratio() -> float:
	return _last_cargo_coupling_ratio


func _cargo_levels(stackable: bool) -> PackedVector2Array:
	var levels := PackedVector2Array()
	levels.resize(CARGO_CELLS.x * CARGO_CELLS.y)
	for slot in _secured.values():
		var cell: int = slot.cell
		if cell == -1:
			levels.fill(PlacementSurface.BLOCKED)
			break
		var next := PlacementSurface.above(slot, stackable)
		if levels[cell].x >= 0 and (next.x < 0 or next.x > levels[cell].x):
			levels[cell] = next
	return levels


# -1 marks a blocked column. Otherwise the value is the next free tier.
func loading_tiers(stackable: bool) -> PackedInt32Array:
	var tiers := PackedInt32Array()
	for level in _cargo_levels(stackable):
		tiers.append(int(level.x))
	return tiers


func get_top_cargo(body: RigidBody3D) -> RigidBody3D:
	var id := body.get_instance_id()
	if not _secured.has(id):
		return body
	var top: Dictionary = _secured[id]
	for other in _secured:
		var slot: Dictionary = _secured[other]
		if slot.cell == top.cell and slot.tier > top.tier and is_instance_valid(_tracked_cargo.get(other)):
			body = _tracked_cargo[other]
			top = slot
	return body


func secure_cargo(body: RigidBody3D, cell: int) -> bool:
	if not _is_eligible_cargo(body):
		return false
	var slots := get_cargo_slot_local_positions()
	if cell < -1 or cell >= slots.size():
		return false
	var anchor := slots[cell] if cell >= 0 else Vector3(0, DECK_TOP_Y, 0)
	var stackable := _stackable(body)
	var level := _cargo_levels(stackable)[cell] if cell >= 0 else Vector2.ZERO
	var tier := int(level.x)
	if tier < 0 or (cell == -1 and not _secured.is_empty()):
		return false
	anchor.y += level.y
	if body.has_method("get_radius"):
		anchor.y += body.get_radius()
	anchor.y += PlacementSurface.GAP
	var id := body.get_instance_id()
	_secured[id] = {"anchor": anchor, "mode": body.freeze_mode, "cell": cell, "tier": tier, "stackable": stackable, "height": 0.4, "rise": level.y}
	# The mass notification prunes loose bodies before the first transform update.
	if not _tracked_cargo.has(id) and not register_cargo_body(body):
		_secured.erase(id)
		return false
	if stackable and tier > 0:
		# One reachable pickup marker per column, even above eye height.
		body.get_interactable().enabled = false
	body.set_meta(SurfaceImpact.CARRIER, get_instance_id())
	body.add_collision_exception_with(self)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	# A frozen kinematic can publish the previous pose after this cart has integrated.
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true
	body.global_transform = global_transform.translated_local(anchor)
	body.reset_physics_interpolation()
	return true


# Synchronize at the physics server's transform update, before gameplay reads the deck.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not Engine.is_editor_hint() and not freeze:
		_surface_impact.observe(self, state)
		_observe_wall_bump_feedback(state)
	for id in _secured:
		var body := _tracked_cargo.get(id) as RigidBody3D
		if is_instance_valid(body) and body.is_inside_tree() and not body.is_queued_for_deletion():
			body.global_transform = state.transform.translated_local(_secured[id].anchor)


# One damped response for the entire pile. Each joint leans a little more
# than the one below. Physics anchors never drift, even at full steering lock.
func _animate_load(dt: float) -> void:
	var speed := linear_velocity.slide(Vector3.UP)
	var local := global_basis.inverse() * ((_prev_linear_vel_horiz - speed) / dt)
	local.y = 0
	var target := local.limit_length(9.0) * 0.015
	_sway_rate += ((target - _sway) * 95.0 - _sway_rate * 7.2) * dt
	_sway = (_sway + _sway_rate * dt).limit_length(0.072)
	for id in _secured:
		var slot: Dictionary = _secured[id]
		if not slot.stackable:
			continue
		var box: RigidBody3D = _tracked_cargo[id]
		var t: float = slot.tier
		var lean := _sway * (0.32 + t * 0.46)
		var offset := (_sway * (STACK_PITCH * t * (0.09 + t * 0.23))).limit_length(0.055)
		# The whole column leans as one, with a small uneven overhang at rest.
		var outward := signf(slot.anchor.x)
		offset.x += outward * t * t * 0.0035
		lean.x += outward * t * 0.014
		var bias := sin(float(slot.cell + 3) * 4.6 + t * 1.7)
		box.set_stack_pose(offset, lean, bias * minf(t * 0.038, 0.095))


func scatter_load(velocity: Vector3, point: Vector3) -> void:
	if not is_inside_tree():
		return
	var ids := _secured.keys()
	ids.reverse()
	for id in ids:
		var body := _tracked_cargo.get(id) as RigidBody3D
		var tier: int = _secured[id].tier
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			continue
		# Spill over the nearest side rail, clear of the wheels and operator.
		var side := _get_flat_right()
		if _secured[id].anchor.x < 0:
			side = -side
		unregister_cargo_body(body)
		SurfaceImpact.release(body, velocity, point, tier, side)


func _release_slot(id: int) -> void:
	if not _secured.has(id):
		return
	var body := _tracked_cargo.get(id) as RigidBody3D
	var record: Dictionary = _secured[id]
	_secured.erase(id)
	for other in _secured:
		var above: Dictionary = _secured[other]
		if above.cell == record.cell and above.tier > record.tier:
			above.tier -= 1
			above.rise -= STACK_PITCH
			above.anchor.y -= STACK_PITCH
			var upper := _tracked_cargo.get(other) as RigidBody3D
			if above.tier == 0 and is_instance_valid(upper):
				upper.get_interactable().enabled = true
			sleeping = false
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	if record.stackable:
		if not body.is_carried():
			body.get_interactable().enabled = true
		body.set_stack_pose(Vector3.ZERO, Vector3.ZERO, 0.0)
	body.remove_meta(SurfaceImpact.CARRIER)
	body.remove_collision_exception_with(self)
	body.freeze_mode = record.mode
	if not (body.has_method("is_carried") and body.is_carried()):
		body.freeze = false
		body.linear_velocity = linear_velocity + angular_velocity.cross(body.global_position - global_position)


func register_cargo_body(body: RigidBody3D) -> bool:
	if not _is_eligible_cargo(body):
		return false
	var id := body.get_instance_id()
	if _tracked_cargo.has(id):
		return false
	_tracked_cargo[id] = body
	var exit_cb := Callable(self, "_on_cargo_tree_exiting").bind(id)
	if not body.is_connected("tree_exiting", exit_cb):
		body.connect("tree_exiting", exit_cb, CONNECT_ONE_SHOT)
	cargo_changed.emit(_tracked_cargo.size(), get_cargo_mass())
	return true


func unregister_cargo_body(body: RigidBody3D) -> void:
	if not is_instance_valid(body):
		_prune_invalid_cargo()
		return
	var id := body.get_instance_id()
	_release_slot(id)
	if _tracked_cargo.erase(id):
		cargo_changed.emit(_tracked_cargo.size(), get_cargo_mass())


func _on_cargo_tree_exiting(body_id: int) -> void:
	_release_slot(body_id)
	if _tracked_cargo.erase(body_id):
		cargo_changed.emit(_tracked_cargo.size(), get_cargo_mass())


func _is_eligible_cargo(body: Node3D) -> bool:
	if not is_instance_valid(body) or body == self or body.is_queued_for_deletion():
		return false
	if not (body is RigidBody3D):
		return false
	var rb := body as RigidBody3D
	if rb.freeze:
		return false
	if rb.has_method("is_carried") and bool(rb.call("is_carried")):
		return false
	return true


func _on_cargo_body_entered(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	if body is RigidBody3D:
		register_cargo_body(body as RigidBody3D)


func _on_cargo_body_exited(body: Node3D) -> void:
	if not is_instance_valid(body):
		_prune_invalid_cargo()
		return
	if body is RigidBody3D and not _secured.has(body.get_instance_id()):
		unregister_cargo_body(body as RigidBody3D)


func _prune_invalid_cargo() -> void:
	if _tracked_cargo.is_empty():
		return
	_prune_scratch_ids.clear()
	for id_key in _tracked_cargo:
		var body = _tracked_cargo[id_key]
		if not is_instance_valid(body) or not (body is RigidBody3D):
			_prune_scratch_ids.append(int(id_key))
			continue
		var rb := body as RigidBody3D
		if rb.is_queued_for_deletion() or (rb.freeze and not _secured.has(id_key)) or (rb.has_method("is_carried") and bool(rb.call("is_carried"))):
			_prune_scratch_ids.append(int(id_key))
			continue
		# Drop cargo if it fell well below or far outside the deck bounds (generous bounds for wide/tall props on ramps)
		if _secured.has(id_key):
			continue
		var local_p := to_local(rb.global_position)
		if local_p.y < DECK_TOP_Y + CARGO_MIN_HEIGHT_OFFSET - 0.15 or local_p.y > DECK_TOP_Y + CARGO_MAX_HEIGHT_ABOVE_DECK + 0.65:
			_prune_scratch_ids.append(int(id_key))
			continue
		if absf(local_p.x) > DECK_WIDTH * 0.78 or absf(local_p.z) > DECK_LENGTH * 0.78:
			_prune_scratch_ids.append(int(id_key))
	if not _prune_scratch_ids.is_empty():
		for id in _prune_scratch_ids:
			_release_slot(id)
			_tracked_cargo.erase(id)
		_prune_scratch_ids.clear()
		cargo_changed.emit(_tracked_cargo.size(), get_cargo_mass())


func compute_cargo_tier_multiplier(local_y: float) -> float:
	## Bottom-tier cargo (center <= DECK_TOP_Y + 0.42m) keeps 1.0x traction;
	## upper-tier stacked cargo (> DECK_TOP_Y + 0.42m) attenuates to 0.62x for realistic top-layer slip.
	if (local_y - DECK_TOP_Y) > CARGO_UPPER_TIER_HEIGHT:
		return CARGO_UPPER_TIER_COUPLING_MULT
	return 1.0


func _update_cargo_coupling(delta: float) -> void:
	if not _prev_linear_vel_horiz.is_finite():
		_prev_linear_vel_horiz = Vector3.ZERO
	var cart_v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var delta_v := cart_v_horiz - _prev_linear_vel_horiz
	var accel_mag := delta_v.length() / delta
	var yaw_rate := angular_velocity.y
	_last_accel_mag = accel_mag

	# Coulomb static-friction traction budget:
	# - Smooth acceleration / turning (accel <= threshold): ~100% velocity increment transfers -> zero fling.
	# - Emergency brake / wall impact (accel >> threshold): capped traction -> realistic inertial slide!
	var coupling_ratio := 1.0
	if accel_mag > CARGO_SLIP_ACCEL_THRESHOLD:
		coupling_ratio = clampf(CARGO_SLIP_ACCEL_THRESHOLD / accel_mag, 0.05, 0.45)
	_last_cargo_coupling_ratio = coupling_ratio

	# Update cargo scrape audio telemetry based on slip intensity
	var target_scrape := 0.0
	if coupling_ratio < 0.98:
		target_scrape = clampf((1.0 - coupling_ratio) * 1.25, 0.0, 1.0)
	_last_cargo_scrape_gain = maxf(target_scrape, move_toward(_last_cargo_scrape_gain, 0.0, 3.5 * delta))

	# Slope-retention counter-gravity vector so round/tall props (Ball, RollingBarrel, SwivelChair, Lantern)
	# stay seated on bridge ramps & slopes during smooth travel
	var slope_counter_dv := Vector3.ZERO
	if _grounded_cache and _ground_normal_cache.is_finite() and _ground_normal_cache.y < 0.996 and accel_mag <= CARGO_SLIP_ACCEL_THRESHOLD:
		var n := _ground_normal_cache.normalized()
		var downhill := Vector3.DOWN - n * Vector3.DOWN.dot(n)
		var downhill_h := Vector3(downhill.x, 0.0, downhill.z)
		slope_counter_dv = -downhill_h * (9.8 * CARGO_SLOPE_RETENTION_FRAC * delta)

	var max_traction_dv := CARGO_TRACTION_ACCEL * delta
	var yaw_follow_alpha := 1.0 - exp(-CARGO_YAW_FOLLOW_RATE * delta)
	var rel_damp_alpha := 1.0 - exp(-CARGO_REL_DAMP_RATE * delta)

	for id_key in _tracked_cargo:
		var body = _tracked_cargo[id_key]
		if not is_instance_valid(body) or not (body is RigidBody3D):
			continue
		var rb := body as RigidBody3D
		if rb.freeze or rb.is_queued_for_deletion():
			continue

		var local_p := to_local(rb.global_position)
		if local_p.y < DECK_TOP_Y + CARGO_MIN_HEIGHT_OFFSET or local_p.y > DECK_TOP_Y + CARGO_MAX_HEIGHT_ABOVE_DECK:
			continue

		var tier_mult := compute_cargo_tier_multiplier(local_p.y)
		var eff_coupling := coupling_ratio * tier_mult
		var eff_max_traction_dv := max_traction_dv * tier_mult

		var r_world := rb.global_position - global_position
		var r_horiz := Vector3(r_world.x, 0.0, r_world.z)
		# Tangential deck velocity at cargo position due to cart yaw
		var deck_point_vel := cart_v_horiz + Vector3(0.0, yaw_rate, 0.0).cross(r_horiz)

		var rb_v := rb.linear_velocity
		if not rb_v.is_finite():
			continue
		var rb_horiz := Vector3(rb_v.x, 0.0, rb_v.z)

		# 1) Feed-forward horizontal delta_v (scaled by coupling_ratio * tier_mult)
		var dv_transfer := delta_v * eff_coupling
		# 2) Gentle relative slip suppression + slope retention during smooth non-slipping travel
		var rel_err := deck_point_vel - (rb_horiz + dv_transfer)
		var dv_correct := Vector3.ZERO
		if accel_mag <= CARGO_SLIP_ACCEL_THRESHOLD:
			dv_correct = rel_err * (rel_damp_alpha * tier_mult) + slope_counter_dv * tier_mult
		else:
			# During hard slip, only apply tiny kinetic friction drag
			dv_correct = rel_err * minf(0.15 * eff_coupling, 0.08)

		var total_dv := dv_transfer + dv_correct
		var total_dv_len := total_dv.length()
		if total_dv_len > eff_max_traction_dv and total_dv_len > 0.00001:
			total_dv = total_dv * (eff_max_traction_dv / total_dv_len)

		if total_dv.length_squared() > 0.0000001 and total_dv.is_finite():
			rb.sleeping = false
			var next_rb_horiz := rb_horiz + total_dv
			if next_rb_horiz.is_finite():
				rb.linear_velocity = Vector3(next_rb_horiz.x, rb_v.y, next_rb_horiz.z)

		# 3) Couple yaw rotation smoothly when turning (upper tier lags naturally)
		if absf(yaw_rate) > 0.005 and accel_mag <= CARGO_SLIP_ACCEL_THRESHOLD:
			if rb.angular_velocity.is_finite():
				rb.angular_velocity.y = lerpf(rb.angular_velocity.y, yaw_rate, yaw_follow_alpha * eff_coupling)

	_prev_linear_vel_horiz = cart_v_horiz


# ── Internal Physics Stability & Wheel Dynamics ──────────────────────────────

func _prune_invalid_operators() -> void:
	if _push_operator != null and (not is_instance_valid(_push_operator) or _push_operator.is_queued_for_deletion()):
		_push_operator = null
	if _rider != null and (not is_instance_valid(_rider) or _rider.is_queued_for_deletion()):
		_rider = null


func _update_ground_probe() -> void:
	## Zero-allocation dual-axle (front + rear) terrain raycast probe using intersect_ray_into.
	if not is_inside_tree():
		_front_grounded = true
		_rear_grounded = true
		_grounded_cache = true
		_front_ground_normal = Vector3.UP
		_rear_ground_normal = Vector3.UP
		_ground_normal_cache = Vector3.UP
		_crest_pitch_rad = 0.0
		return
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		_front_grounded = true
		_rear_grounded = true
		_grounded_cache = true
		_front_ground_normal = Vector3.UP
		_rear_ground_normal = Vector3.UP
		_ground_normal_cache = Vector3.UP
		_crest_pitch_rad = 0.0
		return

	var space := world.direct_space_state
	if _ray_exclude.is_empty():
		_ray_exclude = [get_rid()]
		_front_ray_query.collision_mask = DEFAULT_COLLISION_MASK
		_front_ray_query.exclude = _ray_exclude
		_rear_ray_query.collision_mask = DEFAULT_COLLISION_MASK
		_rear_ray_query.exclude = _ray_exclude

	_front_ray_query.from = to_global(Vector3(0.0, GROUND_PROBE_START_Y, -WHEEL_BASE_HALF_Z))
	_front_ray_query.to = to_global(Vector3(0.0, GROUND_PROBE_END_Y, -WHEEL_BASE_HALF_Z))
	_front_grounded = space.intersect_ray_into(_front_ray_query, _front_ray_result)

	_rear_ray_query.from = to_global(Vector3(0.0, GROUND_PROBE_START_Y, WHEEL_BASE_HALF_Z))
	_rear_ray_query.to = to_global(Vector3(0.0, GROUND_PROBE_END_Y, WHEEL_BASE_HALF_Z))
	_rear_grounded = space.intersect_ray_into(_rear_ray_query, _rear_ray_result)

	_grounded_cache = _front_grounded or _rear_grounded

	if _front_grounded:
		var fn := _front_ray_result.normal
		_front_ground_normal = fn.normalized() if fn.is_finite() and fn.length_squared() > 0.01 else Vector3.UP
	else:
		_front_ground_normal = Vector3.UP

	if _rear_grounded:
		var rn := _rear_ray_result.normal
		_rear_ground_normal = rn.normalized() if rn.is_finite() and rn.length_squared() > 0.01 else Vector3.UP
	else:
		_rear_ground_normal = Vector3.UP

	if _front_grounded and _rear_grounded:
		var avg_n := _front_ground_normal + _rear_ground_normal
		_ground_normal_cache = avg_n.normalized() if avg_n.length_squared() > 0.01 else Vector3.UP
		var wheelbase := maxf(WHEEL_BASE_HALF_Z * 2.0, 0.1)
		_crest_pitch_rad = clampf(atan2(_front_ray_result.position.y - _rear_ray_result.position.y, wheelbase), -MAX_PITCH_RAD, MAX_PITCH_RAD)
	elif _front_grounded:
		_ground_normal_cache = _front_ground_normal
		_crest_pitch_rad = clampf(asin(clampf(-_front_ground_normal.dot(_get_flat_forward()), -0.8, 0.8)), -MAX_PITCH_RAD, MAX_PITCH_RAD)
	elif _rear_grounded:
		_ground_normal_cache = _rear_ground_normal
		_crest_pitch_rad = clampf(asin(clampf(-_rear_ground_normal.dot(_get_flat_forward()), -0.8, 0.8)), -MAX_PITCH_RAD, MAX_PITCH_RAD)
	else:
		_ground_normal_cache = Vector3.UP
		_crest_pitch_rad = 0.0


func _apply_anti_tip_stabilization(delta: float) -> void:
	## Keeps axis_lock_angular_x = false so the cart naturally pitches on slopes,
	## softly guiding pitch along dual-axle crest/trough geometry while damping sideways roll.
	var b := global_transform.basis
	var local_up := b.y
	var local_fwd := -b.z
	var local_right := b.x

	# Roll error: how much local_right tilts away from horizontal
	var roll_sin := clampf(local_right.y, -1.0, 1.0)
	var roll_angle := asin(roll_sin)
	var ang_vel_local := b.inverse() * angular_velocity

	# Restoring damping on local Z (roll) to prevent sideways capsize
	var roll_correction := (-roll_angle * ANTI_TIP_ROLL_STIFFNESS - ang_vel_local.z * ANTI_TIP_ROLL_DAMPING) * delta
	ang_vel_local.z += clampf(roll_correction, -3.0, 3.0)

	# Allow natural slope pitch on local X; softly align at crests/troughs and clamp beyond MAX_PITCH_RAD
	var pitch_sin := clampf(local_fwd.y, -1.0, 1.0)
	var pitch_angle := asin(pitch_sin)
	if absf(pitch_angle) > MAX_PITCH_RAD:
		var excess := pitch_angle - signf(pitch_angle) * MAX_PITCH_RAD
		ang_vel_local.x -= clampf(excess * ANTI_TIP_PITCH_STIFFNESS * delta, -2.5, 2.5)
	elif _grounded_cache and local_up.y >= 0.25:
		var pitch_err := _crest_pitch_rad - pitch_angle
		ang_vel_local.x += clampf(pitch_err * CREST_PITCH_GUIDE_RATE * delta, -1.5, 1.5)
	elif local_up.y < 0.25:
		# Emergency self-righting if knocked near-inverted
		ang_vel_local.x *= exp(-8.0 * delta)
		ang_vel_local.z *= exp(-8.0 * delta)

	var next_ang := b * ang_vel_local
	if next_ang.is_finite():
		angular_velocity = next_ang


func _apply_wheel_ground_dynamics(delta: float) -> void:
	if not _grounded_cache or _driven_this_tick:
		return
	var forward := _get_flat_forward()
	var right := _get_flat_right()
	var v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var v_fwd := v_horiz.dot(forward)
	var v_lat := v_horiz.dot(right)

	# Heavy full-load carts carry noticeably more rolling momentum than empty carts,
	# with Stribeck low-speed stiction and a static parking detent on gentle (< 6 deg) slopes.
	var coast_damp := lerpf(COAST_ROLL_DAMP_EMPTY, COAST_ROLL_DAMP_FULL, get_load_factor())
	var mu_coast := Calc.compute_stribeck_friction_coeff(v_fwd, CART_CRR_STATIC, CART_CRR_KINETIC, CART_STRIBECK_VEL)
	var slope_sin := absf(_ground_normal_cache.normalized().dot(forward)) if (_ground_normal_cache.is_finite() and _ground_normal_cache.length_squared() > 0.5) else 0.0
	if absf(v_fwd) < PARKING_DETENT_SPEED and slope_sin < PARKING_DETENT_SLOPE_SIN:
		v_fwd = move_toward(v_fwd, 0.0, PARKING_DETENT_DECEL * delta)
	else:
		v_fwd *= exp(-(coast_damp + (mu_coast - CART_CRR_KINETIC) * 4.5) * delta)
	v_lat *= exp(-LATERAL_GRIP_RATE * delta)
	if absf(v_fwd) < 0.018 and absf(v_lat) < 0.018:
		v_fwd = 0.0
		v_lat = 0.0

	var next_horiz := forward * v_fwd + right * v_lat
	if next_horiz.is_finite():
		linear_velocity = Vector3(next_horiz.x, linear_velocity.y, next_horiz.z)


func _update_wheel_visuals(delta: float) -> void:
	var forward := _get_flat_forward()
	var fwd_speed := linear_velocity.dot(forward)
	if is_finite(fwd_speed) and absf(fwd_speed) > 0.002 and WHEEL_RADIUS > 0.01:
		# Rolling forward along -Z corresponds to negative rotation around local +X (exact ds / R)
		_wheel_spin_angle = wrapf(_wheel_spin_angle - (fwd_speed / WHEEL_RADIUS) * delta, -TAU, TAU)
		for pivot in _wheel_spin_pivots:
			if is_instance_valid(pivot):
				pivot.rotation.x = _wheel_spin_angle

	if not _driven_this_tick:
		_steer_visual_angle = lerpf(_steer_visual_angle, 0.0, 1.0 - exp(-8.0 * delta))
		if absf(_steer_visual_angle) < 0.0005:
			_steer_visual_angle = 0.0
	var ack := compute_ackermann_wheel_angles(_steer_visual_angle)
	for idx in range(_front_steer_pivots.size()):
		var sp := _front_steer_pivots[idx]
		if is_instance_valid(sp):
			var wheel_ang := ack.x if idx == 0 else ack.y
			sp.rotation.y = -wheel_ang
			# Subtle front-caster steering lean into the turn
			sp.rotation.z = wheel_ang * 0.14

	# Second-order spring handle pitch feedback: weighted grab dip, push lean & breakaway strain
	var target_handle_pitch := 0.0
	if is_being_pushed():
		var push_lean := clampf(fwd_speed * 0.025 + _breakaway_strain * 0.045, -0.05, 0.09)
		target_handle_pitch = HANDLE_PUSH_PITCH_RAD + push_lean
	_handle_pitch_angle = _handle_spring.step(delta, target_handle_pitch)
	if _handle_spring.is_settled(target_handle_pitch, 0.0005, 0.002):
		_handle_pitch_angle = target_handle_pitch
	if is_instance_valid(_handle_pivot):
		_handle_pivot.rotation.x = _handle_pitch_angle

	# Second-order leaf-spring deck suspension sag proportional to cargo weight (0-48kg)
	var target_sag := -get_load_factor() * MAX_SUSPENSION_SAG
	_suspension_sag = clampf(_sag_spring.step(delta, target_sag), -MAX_SUSPENSION_SAG * 1.65, 0.004)
	if _sag_spring.is_settled(target_sag, 0.0002, 0.001):
		_suspension_sag = target_sag
	if is_instance_valid(_deck_visual_root):
		_deck_visual_root.position.y = _suspension_sag


func _sanitize_velocities() -> void:
	if not linear_velocity.is_finite():
		linear_velocity = Vector3.ZERO
	else:
		# Anti-launch vertical & horizontal speed clamp (prevents corner-impact catapulting)
		var v := linear_velocity
		var vy := clampf(v.y, -MAX_SAFE_DOWNWARD_SPEED, MAX_SAFE_UPWARD_SPEED)
		var vh_sq := v.x * v.x + v.z * v.z
		if vh_sq > MAX_SAFE_HORIZ_SPEED * MAX_SAFE_HORIZ_SPEED:
			var s := MAX_SAFE_HORIZ_SPEED / sqrt(vh_sq)
			linear_velocity = Vector3(v.x * s, vy, v.z * s)
		elif vy != v.y:
			linear_velocity = Vector3(v.x, vy, v.z)

	if not angular_velocity.is_finite():
		angular_velocity = Vector3.ZERO
	else:
		# Clamp pitch/roll tumble rates more tightly than yaw steering
		var w := angular_velocity
		var wx := clampf(w.x, -MAX_SAFE_PITCH_ROLL_RATE, MAX_SAFE_PITCH_ROLL_RATE)
		var wy := clampf(w.y, -MAX_SAFE_ANGULAR_SPEED, MAX_SAFE_ANGULAR_SPEED)
		var wz := clampf(w.z, -MAX_SAFE_PITCH_ROLL_RATE, MAX_SAFE_PITCH_ROLL_RATE)
		if wx != w.x or wy != w.y or wz != w.z:
			angular_velocity = Vector3(wx, wy, wz)


func _get_flat_forward() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0.0
	if f.length_squared() < 0.0001:
		return Vector3.FORWARD
	return f.normalized()


func _get_flat_right() -> Vector3:
	var r := global_transform.basis.x
	r.y = 0.0
	if r.length_squared() < 0.0001:
		return Vector3.RIGHT
	return r.normalized()


# ── Procedural Build (Physics, Colliders, CargoDeckArea, 1900s Visuals) ──────

func _rebuild_handcart() -> void:
	_built = true
	_configure_physics_body()
	_rebuild_colliders()
	_ensure_cargo_deck_area()
	_rebuild_visuals()
	_sync_interactable()


func _configure_physics_body() -> void:
	mass = BASE_MASS
	linear_damp = BASE_LINEAR_DAMP
	angular_damp = BASE_ANGULAR_DAMP
	can_sleep = true
	continuous_cd = true
	# Allow pitching smoothly along gentle slopes; anti-tip stabilization guards roll
	axis_lock_angular_x = false
	axis_lock_angular_y = false
	axis_lock_angular_z = false
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.14, 0.02)

	collision_layer = DEFAULT_COLLISION_LAYER
	collision_mask = DEFAULT_COLLISION_MASK

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = WHEEL_FRICTION
	phys_mat.bounce = WHEEL_BOUNCE
	physics_material_override = phys_mat


func _rebuild_colliders() -> void:
	for child in get_children():
		if child is CollisionShape3D and String(child.name).begins_with("CartCol_"):
			remove_child(child)
			child.queue_free()

	# 4 corner sphere wheel colliders -> smooth rolling over floor seams and slope transitions
	var wheel_coords: Array = [
		["FL", -WHEEL_TRACK_HALF_X, -WHEEL_BASE_HALF_Z],
		["FR", WHEEL_TRACK_HALF_X, -WHEEL_BASE_HALF_Z],
		["RL", -WHEEL_TRACK_HALF_X, WHEEL_BASE_HALF_Z],
		["RR", WHEEL_TRACK_HALF_X, WHEEL_BASE_HALF_Z],
	]
	for wc in wheel_coords:
		var col := CollisionShape3D.new()
		col.name = "CartCol_Wheel_%s" % String(wc[0])
		var sp := SphereShape3D.new()
		sp.radius = WHEEL_RADIUS
		col.shape = sp
		col.position = Vector3(float(wc[1]), AXLE_Y, float(wc[2]))
		add_child(col)

	# Flatbed deck slab collider
	var deck_col := CollisionShape3D.new()
	deck_col.name = "CartCol_Deck"
	var deck_box := BoxShape3D.new()
	deck_box.size = Vector3(DECK_WIDTH, DECK_THICKNESS, DECK_LENGTH)
	deck_col.shape = deck_box
	deck_col.position = Vector3(0.0, DECK_TOP_Y - DECK_THICKNESS * 0.5, 0.0)
	add_child(deck_col)

	# Low perimeter guard rails (leaving exact 1.22m x 0.82m inner cargo bay)
	if low_guard_rails_enabled:
		var rail_y := DECK_TOP_Y + RAIL_HEIGHT * 0.5
		var half_l := DECK_LENGTH * 0.5 - RAIL_THICKNESS * 0.5
		var half_w := DECK_WIDTH * 0.5 - RAIL_THICKNESS * 0.5
		_add_box_collider("CartCol_RailFront", Vector3(DECK_WIDTH, RAIL_HEIGHT, RAIL_THICKNESS), Vector3(0.0, rail_y, -half_l))
		_add_box_collider("CartCol_RailBack", Vector3(DECK_WIDTH, RAIL_HEIGHT, RAIL_THICKNESS), Vector3(0.0, rail_y, half_l))
		_add_box_collider("CartCol_RailLeft", Vector3(RAIL_THICKNESS, RAIL_HEIGHT, DECK_INNER_LENGTH), Vector3(-half_w, rail_y, 0.0))
		_add_box_collider("CartCol_RailRight", Vector3(RAIL_THICKNESS, RAIL_HEIGHT, DECK_INNER_LENGTH), Vector3(half_w, rail_y, 0.0))

	# Rear iron push handle bounding collider
	var handle_h := HANDLE_HEIGHT - DECK_TOP_Y
	_add_box_collider(
		"CartCol_Handle",
		Vector3(DECK_WIDTH * 0.88, handle_h, 0.08),
		Vector3(0.0, DECK_TOP_Y + handle_h * 0.5, DECK_LENGTH * 0.5 + HANDLE_RAKE_Z * 0.5)
	)


func _add_box_collider(col_name: String, size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	add_child(col)


func _ensure_cargo_deck_area() -> void:
	_cargo_deck_area = get_node_or_null("CargoDeckArea") as Area3D
	if _cargo_deck_area == null:
		_cargo_deck_area = Area3D.new()
		_cargo_deck_area.name = "CargoDeckArea"
		add_child(_cargo_deck_area)

	_cargo_deck_area.monitoring = true
	_cargo_deck_area.monitorable = false
	_cargo_deck_area.collision_layer = 0
	_cargo_deck_area.collision_mask = CARGO_DETECT_MASK

	var shape_node := _cargo_deck_area.get_node_or_null("CargoDeckShape") as CollisionShape3D
	if shape_node == null:
		shape_node = CollisionShape3D.new()
		shape_node.name = "CargoDeckShape"
		_cargo_deck_area.add_child(shape_node)

	var area_h := 1.15
	var box := BoxShape3D.new()
	box.size = Vector3(DECK_INNER_WIDTH, area_h, DECK_INNER_LENGTH)
	shape_node.shape = box
	shape_node.position = Vector3(0.0, DECK_TOP_Y + area_h * 0.5, 0.0)

	var enter_cb := Callable(self, "_on_cargo_body_entered")
	if not _cargo_deck_area.is_connected("body_entered", enter_cb):
		_cargo_deck_area.connect("body_entered", enter_cb)
	var exit_cb := Callable(self, "_on_cargo_body_exited")
	if not _cargo_deck_area.is_connected("body_exited", exit_cb):
		_cargo_deck_area.connect("body_exited", exit_cb)


func _rebuild_visuals() -> void:
	_wheel_spin_pivots.clear()
	_front_steer_pivots.clear()
	_deck_visual_root = null
	_handle_pivot = null

	for child in get_children():
		if child.name == "VisualRoot" or String(child.name).begins_with("VisualRoot"):
			remove_child(child)
			child.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.set_meta(&"whitebox_preserve", true)
	add_child(_visual_root)

	# Sprung deck sub-root (sags subtly under cargo weight while axles/wheels stay grounded)
	_deck_visual_root = Node3D.new()
	_deck_visual_root.name = "SprungDeckRoot"
	_deck_visual_root.set_meta(&"whitebox_preserve", true)
	_visual_root.add_child(_deck_visual_root)

	# 1900s dock/warehouse material palette (matching Crate.gd & Ball.gd)
	var walnut_mat := Finish.wood(Finish.frame)
	var plank_a_mat := Finish.wood(Finish.board)
	var plank_b_mat := Finish.wood(Finish.timber)
	var iron_mat := Finish.finish(Finish.iron, 0.69, 0.46)
	var rubber_mat := Finish.finish(Finish.rubber, 0.01, 0.88)
	var brass_mat := Finish.hardware()
	var grip_mat := Finish.finish(Finish.hide_color, 0.03, 0.61)

	# 1) Under-chassis walnut longitudinal beams & cross-members
	var chassis_h := 0.042
	var chassis_y := DECK_TOP_Y - DECK_THICKNESS - chassis_h * 0.5
	var beam_x := WHEEL_TRACK_HALF_X - 0.04
	_add_mesh_box(_deck_visual_root, "ChassisBeam_L", Vector3(0.055, chassis_h, DECK_LENGTH - 0.12), Vector3(-beam_x, chassis_y, 0.0), walnut_mat)
	_add_mesh_box(_deck_visual_root, "ChassisBeam_R", Vector3(0.055, chassis_h, DECK_LENGTH - 0.12), Vector3(beam_x, chassis_y, 0.0), walnut_mat)
	_add_mesh_box(_deck_visual_root, "ChassisCross_F", Vector3(beam_x * 2.0 - 0.06, chassis_h, 0.055), Vector3(0.0, chassis_y, -WHEEL_BASE_HALF_Z), walnut_mat)
	_add_mesh_box(_deck_visual_root, "ChassisCross_M", Vector3(beam_x * 2.0 - 0.06, chassis_h, 0.050), Vector3(0.0, chassis_y, 0.0), walnut_mat)
	_add_mesh_box(_deck_visual_root, "ChassisCross_R", Vector3(beam_x * 2.0 - 0.06, chassis_h, 0.055), Vector3(0.0, chassis_y, WHEEL_BASE_HALF_Z), walnut_mat)

	# 2) Flatbed deck: 5 longitudinal wooden planks with 4mm seam gaps (zero Z-fighting)
	var plank_count := 5
	var gap := 0.004
	var plank_w := (DECK_INNER_WIDTH - gap * float(plank_count - 1)) / float(plank_count)
	var plank_h := DECK_THICKNESS
	var plank_y := DECK_TOP_Y - plank_h * 0.5
	var start_x := -DECK_INNER_WIDTH * 0.5 + plank_w * 0.5
	for i in range(plank_count):
		var px := start_x + float(i) * (plank_w + gap)
		var mat := plank_a_mat if (i % 2 == 0) else plank_b_mat
		_add_mesh_box(_deck_visual_root, "DeckPlank_%d" % i, Vector3(plank_w, plank_h, DECK_INNER_LENGTH), Vector3(px, plank_y, 0.0), mat)

	# Outer walnut deck apron trim (flush with planks, strictly outside inner bay)
	var apron_y := plank_y
	var apron_half_l := DECK_LENGTH * 0.5 - RAIL_THICKNESS * 0.5
	var apron_half_w := DECK_WIDTH * 0.5 - RAIL_THICKNESS * 0.5
	_add_mesh_box(_deck_visual_root, "Apron_Front", Vector3(DECK_WIDTH, plank_h, RAIL_THICKNESS), Vector3(0.0, apron_y, -apron_half_l), walnut_mat)
	_add_mesh_box(_deck_visual_root, "Apron_Back", Vector3(DECK_WIDTH, plank_h, RAIL_THICKNESS), Vector3(0.0, apron_y, apron_half_l), walnut_mat)
	_add_mesh_box(_deck_visual_root, "Apron_Left", Vector3(RAIL_THICKNESS, plank_h, DECK_INNER_LENGTH), Vector3(-apron_half_w, apron_y, 0.0), walnut_mat)
	_add_mesh_box(_deck_visual_root, "Apron_Right", Vector3(RAIL_THICKNESS, plank_h, DECK_INNER_LENGTH), Vector3(apron_half_w, apron_y, 0.0), walnut_mat)

	# 3) Low perimeter guard rails & corner iron reinforcement brackets + brass rivets
	if low_guard_rails_enabled:
		var rail_y := DECK_TOP_Y + RAIL_HEIGHT * 0.5
		_add_mesh_box(_deck_visual_root, "GuardRail_Front", Vector3(DECK_WIDTH, RAIL_HEIGHT, RAIL_THICKNESS), Vector3(0.0, rail_y, -apron_half_l), walnut_mat)
		_add_mesh_box(_deck_visual_root, "GuardRail_Back", Vector3(DECK_WIDTH, RAIL_HEIGHT, RAIL_THICKNESS), Vector3(0.0, rail_y, apron_half_l), walnut_mat)
		_add_mesh_box(_deck_visual_root, "GuardRail_Left", Vector3(RAIL_THICKNESS, RAIL_HEIGHT, DECK_INNER_LENGTH), Vector3(-apron_half_w, rail_y, 0.0), walnut_mat)
		_add_mesh_box(_deck_visual_root, "GuardRail_Right", Vector3(RAIL_THICKNESS, RAIL_HEIGHT, DECK_INNER_LENGTH), Vector3(apron_half_w, rail_y, 0.0), walnut_mat)

		# Corner iron L-straps proud by 2mm
		var strap_h := RAIL_HEIGHT + plank_h - 0.008
		var strap_y := DECK_TOP_Y + (RAIL_HEIGHT - plank_h) * 0.5
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var ctag := "%s%s" % ["R" if sx > 0.0 else "L", "B" if sz > 0.0 else "F"]
				_add_mesh_box(
					_deck_visual_root,
					"CornerIronX_%s" % ctag,
					Vector3(0.075, strap_h, 0.006),
					Vector3(sx * (DECK_WIDTH * 0.5 - 0.038), strap_y, sz * (DECK_LENGTH * 0.5 + 0.003)),
					iron_mat
				)
				_add_mesh_box(
					_deck_visual_root,
					"CornerIronZ_%s" % ctag,
					Vector3(0.006, strap_h, 0.075),
					Vector3(sx * (DECK_WIDTH * 0.5 + 0.003), strap_y, sz * (DECK_LENGTH * 0.5 - 0.038)),
					iron_mat
				)
				_add_mesh_box(
					_deck_visual_root,
					"CornerBolt_%s" % ctag,
					Vector3(0.014, 0.006, 0.014),
					Vector3(sx * apron_half_w, DECK_TOP_Y + RAIL_HEIGHT + 0.003, sz * apron_half_l),
					brass_mat
				)

	# Front brass dockyard serial nameplate
	_add_mesh_box(
		_deck_visual_root,
		"BrassNameplate",
		Vector3(0.18, 0.032, 0.006),
		Vector3(0.0, DECK_TOP_Y - DECK_THICKNESS * 0.5, -(DECK_LENGTH * 0.5 + 0.004)),
		brass_mat
	)

	# 4) Rear wrought-iron push handle (+Z end, pivoted for pushed vs. parked pitch feedback)
	_build_rear_handle(iron_mat, grip_mat, brass_mat)

	# 5) Iron axles & 4 cast-iron rubber-rimmed wheels
	_add_mesh_cylinder(_visual_root, "Axle_Front", 0.015, WHEEL_TRACK_HALF_X * 2.0 + 0.04, Vector3(0.0, AXLE_Y, -WHEEL_BASE_HALF_Z), Vector3(0.0, 0.0, PI * 0.5), iron_mat)
	_add_mesh_cylinder(_visual_root, "Axle_Rear", 0.015, WHEEL_TRACK_HALF_X * 2.0 + 0.04, Vector3(0.0, AXLE_Y, WHEEL_BASE_HALF_Z), Vector3(0.0, 0.0, PI * 0.5), iron_mat)

	_build_wheel("FL", Vector3(-WHEEL_TRACK_HALF_X, AXLE_Y, -WHEEL_BASE_HALF_Z), true, -1.0, iron_mat, rubber_mat, brass_mat)
	_build_wheel("FR", Vector3(WHEEL_TRACK_HALF_X, AXLE_Y, -WHEEL_BASE_HALF_Z), true, 1.0, iron_mat, rubber_mat, brass_mat)
	_build_wheel("RL", Vector3(-WHEEL_TRACK_HALF_X, AXLE_Y, WHEEL_BASE_HALF_Z), false, -1.0, iron_mat, rubber_mat, brass_mat)
	_build_wheel("RR", Vector3(WHEEL_TRACK_HALF_X, AXLE_Y, WHEEL_BASE_HALF_Z), false, 1.0, iron_mat, rubber_mat, brass_mat)


func _build_rear_handle(iron_mat: Material, grip_mat: Material, brass_mat: Material) -> void:
	var post_x := DECK_WIDTH * 0.5 - 0.055
	var base_z := DECK_LENGTH * 0.5 - 0.015
	var top_z := DECK_LENGTH * 0.5 + HANDLE_RAKE_Z
	var base_y := DECK_TOP_Y
	var top_y := HANDLE_HEIGHT
	var dy := top_y - base_y
	var dz := top_z - base_z
	var post_len := sqrt(dy * dy + dz * dz)
	var rake_angle := atan2(dz, dy)
	var mid_y := dy * 0.5
	var mid_z := dz * 0.5

	_handle_pivot = Node3D.new()
	_handle_pivot.name = "PushHandle"
	_handle_pivot.position = Vector3(0.0, base_y, base_z)
	_handle_pivot.set_meta(&"whitebox_preserve", true)
	_deck_visual_root.add_child(_handle_pivot)

	for sx in [-1.0, 1.0]:
		var side := "R" if sx > 0.0 else "L"
		_add_mesh_cylinder(
			_handle_pivot,
			"HandlePost_%s" % side,
			0.016,
			post_len,
			Vector3(sx * post_x, mid_y, mid_z),
			Vector3(rake_angle, 0.0, 0.0),
			iron_mat
		)
		# Diagonal gusset brace anchoring post into deck side
		_add_mesh_cylinder(
			_handle_pivot,
			"HandleBrace_%s" % side,
			0.011,
			0.28,
			Vector3(sx * post_x, 0.14, -0.08),
			Vector3(0.68, 0.0, 0.0),
			iron_mat
		)
		# Brass collar at grip joint
		_add_mesh_cylinder(
			_handle_pivot,
			"HandleCollar_%s" % side,
			0.022,
			0.028,
			Vector3(sx * post_x, dy, dz),
			Vector3(0.0, 0.0, PI * 0.5),
			brass_mat
		)

	# Horizontal ash-wood/leather grip crossbar
	_add_mesh_cylinder(
		_handle_pivot,
		"HandleGripBar",
		0.019,
		post_x * 2.0 - 0.02,
		Vector3(0.0, dy, dz),
		Vector3(0.0, 0.0, PI * 0.5),
		grip_mat
	)
	# Mid-height wrought-iron cross-brace
	_add_mesh_cylinder(
		_handle_pivot,
		"HandleMidBrace",
		0.012,
		post_x * 2.0 - 0.01,
		Vector3(0.0, dy * 0.52, dz * 0.52),
		Vector3(0.0, 0.0, PI * 0.5),
		iron_mat
	)


func _build_wheel(
	tag: String,
	axle_pos: Vector3,
	is_front: bool,
	side_sign: float,
	iron_mat: Material,
	rubber_mat: Material,
	brass_mat: Material
) -> void:
	var mount := Node3D.new()
	mount.name = "WheelMount_%s" % tag
	mount.position = axle_pos
	mount.set_meta(&"whitebox_preserve", true)
	_visual_root.add_child(mount)

	var steer_pivot := Node3D.new()
	steer_pivot.name = "WheelSteerPivot_%s" % tag
	steer_pivot.set_meta(&"whitebox_preserve", true)
	mount.add_child(steer_pivot)
	if is_front:
		_front_steer_pivots.append(steer_pivot)

	# Caster fork bracket connecting axle to chassis underside
	var fork_h := (DECK_TOP_Y - DECK_THICKNESS) - AXLE_Y
	if fork_h > 0.02:
		_add_mesh_box(steer_pivot, "ForkPlate_%s" % tag, Vector3(0.070, 0.014, 0.070), Vector3(0.0, fork_h - 0.007, 0.0), iron_mat)
		_add_mesh_box(steer_pivot, "ForkLegIn_%s" % tag, Vector3(0.010, fork_h, 0.036), Vector3(-side_sign * (WHEEL_WIDTH * 0.5 + 0.008), fork_h * 0.5, 0.0), iron_mat)
		_add_mesh_box(steer_pivot, "ForkLegOut_%s" % tag, Vector3(0.010, fork_h, 0.036), Vector3(side_sign * (WHEEL_WIDTH * 0.5 + 0.008), fork_h * 0.5, 0.0), iron_mat)

	var spin_pivot := Node3D.new()
	spin_pivot.name = "WheelSpinPivot_%s" % tag
	spin_pivot.set_meta(&"whitebox_preserve", true)
	steer_pivot.add_child(spin_pivot)
	_wheel_spin_pivots.append(spin_pivot)

	# Rubber outer tread
	_add_mesh_cylinder(spin_pivot, "Tire_%s" % tag, WHEEL_RADIUS, WHEEL_WIDTH, Vector3.ZERO, Vector3(0.0, 0.0, PI * 0.5), rubber_mat)
	# Cast-iron inner wheel drum (slightly wider by 2mm and smaller radius -> crisp rim, zero Z-fighting)
	_add_mesh_cylinder(spin_pivot, "IronRim_%s" % tag, WHEEL_RADIUS * 0.78, WHEEL_WIDTH + 0.004, Vector3.ZERO, Vector3(0.0, 0.0, PI * 0.5), iron_mat)
	# Crossed spokes (proud on wheel face so spin rotation is clearly visible!)
	_add_mesh_box(spin_pivot, "SpokeA_%s" % tag, Vector3(WHEEL_WIDTH + 0.010, WHEEL_RADIUS * 1.44, 0.018), Vector3.ZERO, iron_mat)
	_add_mesh_box(spin_pivot, "SpokeB_%s" % tag, Vector3(WHEEL_WIDTH + 0.010, 0.018, WHEEL_RADIUS * 1.44), Vector3.ZERO, iron_mat)
	# Brass axle hub cap
	_add_mesh_cylinder(spin_pivot, "HubCap_%s" % tag, 0.024, WHEEL_WIDTH + 0.018, Vector3.ZERO, Vector3(0.0, 0.0, PI * 0.5), brass_mat)


func _sync_interactable() -> void:
	_interactable = get_node_or_null("Interactable")
	if _interactable == null:
		_interactable = PushHandle.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var resolved_verb := resolve_verb()
	_interactable.set("interactable_id", "handcart_%d" % get_instance_id())
	_interactable.set("action_id", "push_handcart::%d" % get_instance_id())
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb)
	_interactable.position = Vector3(0.0, HANDLE_HEIGHT, DECK_LENGTH * 0.5 + HANDLE_RAKE_Z)
	_interactable.set("enabled", not freeze)


func _resolve_localized_text(key: String, fallback: String) -> String:
	if key.is_empty():
		return fallback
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
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_mesh_cylinder(
	parent: Node,
	node_name: String,
	radius: float,
	height: float,
	pos: Vector3,
	rot: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 20
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


# ── Wave 6B-2 Game-Feel Helpers (Ackermann, Cadence, Wall-Bump Feedback) ─────

func compute_ackermann_wheel_angles(steer_rad: float) -> Vector2:
	## Differential front-caster steering angles (x = FL, y = FR) from wheelbase & track geometry.
	if not is_finite(steer_rad) or absf(steer_rad) < 0.002:
		return Vector2.ZERO
	var clamped := clampf(steer_rad, -0.55, 0.55)
	var L := WHEEL_BASE_HALF_Z * 2.0
	var W := WHEEL_TRACK_HALF_X * 2.0
	var R := L / maxf(tan(absf(clamped)), 0.001)
	var inner := atan(L / maxf(R - W * 0.5, 0.18))
	var outer := atan(L / (R + W * 0.5))
	return Vector2(inner, outer) if clamped > 0.0 else Vector2(-outer, -inner)


func _init_physical_profile() -> void:
	_phys_profile = ObjectProfile.new()
	_phys_profile.material_id = &"wood"
	_phys_profile.dimensions_m = Vector3(DECK_WIDTH, HANDLE_HEIGHT, DECK_LENGTH)
	_phys_profile.mass_kg = BASE_MASS
	_phys_profile.has_wheels = true
	_phys_profile.rolling_resistance_crr = CART_CRR_KINETIC
	_phys_profile.acoustic_loudness = 0.72


func _sync_physical_profile_mass() -> void:
	if _phys_profile == null:
		_init_physical_profile()
	_phys_profile.mass_kg = get_effective_mass()


func _tick_roll_cadence_feedback(delta: float) -> void:
	if not _grounded_cache:
		return
	var speed := Vector2(linear_velocity.x, linear_velocity.z).length()
	if not is_finite(speed) or speed < 0.25:
		return
	_sync_physical_profile_mass()
	FeelFeedback.roll_or_slide_tick(
		self,
		global_position,
		speed,
		_phys_profile,
		_roll_cadence_state,
		delta,
		{
			"cue": &"wheel_roll_tick",
			"step_distance": 0.62,
			"min_speed": 0.25,
			"player_coupled": is_being_pushed() or is_being_ridden(),
		}
	)


func _observe_wall_bump_feedback(state: PhysicsDirectBodyState3D) -> void:
	if _wall_bump_cooldown > 0.0:
		return
	var contact_count := state.get_contact_count()
	if contact_count <= 0:
		return
	var pre_v := _prev_linear_vel_horiz
	var pre_spd := pre_v.length()
	if pre_spd < WALL_BUMP_MIN_SPEED:
		return
	var forward := _get_flat_forward()
	for i in range(contact_count):
		var n := state.get_contact_local_normal(i)
		if absf(n.y) > 0.45:
			continue
		var n_h := Vector3(n.x, 0.0, n.z)
		if n_h.length_squared() < 0.01:
			continue
		n_h = n_h.normalized()
		var approach := -pre_v.dot(n_h)
		if approach >= WALL_BUMP_MIN_SPEED:
			_wall_bump_cooldown = WALL_BUMP_COOLDOWN_SEC
			_last_wall_bump_speed = approach
			var strength := clampf((approach - WALL_BUMP_MIN_SPEED) / 4.0 + 0.25, 0.2, 1.0)
			_last_rattle_intensity = maxf(_last_rattle_intensity, strength * (0.45 + 0.55 * get_load_factor()))
			_pending_haptic_impulse = maxf(_pending_haptic_impulse, strength * 0.85)
			_sag_spring.impulse(-0.10 * strength)
			_sync_physical_profile_mass()
			var contact_pt := state.get_contact_collider_position(i)
			FeelFeedback.impact(self, contact_pt, approach, _phys_profile, {
				"normal": n_h,
				"trauma_mult": 0.65 if (is_being_pushed() or is_being_ridden()) else 0.35,
				"punch_mult": 0.028,
				"cooldown_ms": 140,
			})
			return
		# Glancing wall scrape: feed tangential grind telemetry without harsh spill
		if absf(forward.dot(n_h)) < 0.55 and pre_spd > 0.45:
			var tangent_spd := (pre_v - n_h * pre_v.dot(n_h)).length()
			_wall_scrape_gain = maxf(_wall_scrape_gain, clampf(tangent_spd / 3.0, 0.0, 1.0))
