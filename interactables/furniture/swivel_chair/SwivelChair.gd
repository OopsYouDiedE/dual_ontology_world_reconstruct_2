@tool
class_name SwivelChairProp
extends RigidBody3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s Eastern Empire study/office brass five-star caster wooden swivel chair.
## Supports three polymorphic interaction modes:
##   1. Sit & Scoot (`sit_and_scoot`): press [E] to sit, WASD to foot-scoot,
##      mouse/left-right keys to spin the seat with bearing inertia, [Space] to dismount,
##      and automatic downhill acceleration on slopes.
##   2. Push & Slope Glide: in `&"pushable"` group with `get_push_profile()`, low caster
##      friction for long hallway glides, pressure-plate triggering, and rolling SFX.
##   3. Carry & Step-Stool: two-handed carryable (`is_carryable() -> true`,
##      `make_inventory_item()`, `set_carried_state()`), offering a flat 0.48m seat top
##      to stand on for reaching high ledges.

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const ACADEMY_HOTSPOT_SCRIPT := preload("res://framework/interaction/AcademyHotspot.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const SWIVEL_CHAIR_SCENE_PATH := "res://interactables/furniture/swivel_chair/SwivelChair.tscn"
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")
const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")

# ── Physical & Geometric Dimensions (meters / kg) ────────────────────────────
const DEFAULT_COLLISION_LAYER: int = 4
const DEFAULT_COLLISION_MASK: int = 5
const CHAIR_MASS: float = 11.5
const RIDER_WEIGHT_KG: float = 68.0
const SEAT_HEIGHT: float = 0.48
const DEFAULT_SEAT_HEIGHT: float = 0.48
const MIN_SEAT_HEIGHT: float = 0.44
const MAX_SEAT_HEIGHT: float = 0.54
const SEAT_TOP_OFFSET_FROM_PIVOT: float = 0.058
const SPINDLE_BASE_Y: float = 0.184
const BACKREST_TOP_HEIGHT: float = 1.01
const BASE_RADIUS: float = 0.35
const SEAT_RADIUS: float = 0.27
const CASTER_RADIUS: float = 0.022
const CASTER_ARM_RADIUS: float = 0.335
const CASTER_TRAIL_OFFSET: float = 0.008
const SEAT_PIVOT_Y: float = 0.422
const CASTER_COUNT: int = 5
const THREAD_RING_COUNT: int = 11
const THREAD_RING_BASE_Y: float = 0.214
const THREAD_RING_STEP_Y: float = 0.024
const MOUNT_DISMOUNT_GRACE_SEC: float = 0.25
const MAX_STEP_DELTA: float = 0.05
const MAX_THROWN_IMPACT_SPEED: float = 25.0
const MAX_PUSH_STRENGTH: float = 15.0

# ── Rolling / Glide / Spin / Step-Stool Brake Tuning ─────────────────────────
const CASTER_FRICTION: float = 0.045
const CASTER_BOUNCE: float = 0.08
const CHAIR_LINEAR_DAMP: float = 0.42
const CHAIR_ANGULAR_DAMP: float = 2.2
const STEP_STOOL_FRICTION: float = 0.92
const STEP_STOOL_LINEAR_DAMP: float = 10.0
const CASTER_SWIVEL_MIN_SPEED: float = 0.16
const FISHTAIL_SPIN_COUPLING: float = 2.6
const DISMOUNT_CLEARANCE: float = 0.62
const DISMOUNT_WALL_MARGIN: float = 0.28
const SEAT_SPIN_DAMP: float = 4.6
const SEAT_SPIN_ACCEL: float = 18.0
const SEAT_MAX_SPIN_SPEED: float = 4.2
const SLOPE_MIN_NORMAL_Y: float = 0.996
const SLOPE_ASSIST_ACCEL: float = 7.8
const SLOPE_MAX_SPEED: float = 8.5
const AUDIO_ROLL_MIN_SPEED: float = 0.12
const AUDIO_ROLL_MAX_SPEED: float = 6.5

signal sit_started(rider: Node3D)
signal sit_ended(rider: Node3D, dismount_pos: Vector3)
signal seat_height_changed(new_height: float, old_height: float)
signal rolling_audio_updated(speed: float, volume_db: float, pitch_scale: float)
signal impact_detected(impact_speed: float, collider: Node)
signal impact_audio_telemetry(telemetry: Dictionary)

@export_range(0.44, 0.54, 0.005) var seat_height: float = DEFAULT_SEAT_HEIGHT:
	set(v):
		if not is_finite(v):
			return
		var clamped := clampf(v, MIN_SEAT_HEIGHT, MAX_SEAT_HEIGHT)
		var prev := seat_height
		seat_height = clamped
		if is_node_ready() and _built:
			var dh := clamped - prev
			if absf(dh) > 0.0001:
				_trigger_height_tactile_feedback(dh)
			_apply_seat_height_sync()
			if absf(dh) > 0.0001:
				seat_height_changed.emit(clamped, prev)

@export var title_key: String = "[ID:prop_swivel_chair_title]":
	set(v):
		title_key = v
		if is_node_ready():
			_sync_interactable()

@export var sit_verb_key: String = "[ID:prop_swivel_chair_sit]":
	set(v):
		sit_verb_key = v
		if is_node_ready():
			_sync_interactable()

@export var carry_verb_key: String = "[ID:prop_swivel_chair_carry]":
	set(v):
		carry_verb_key = v
		if is_node_ready():
			_sync_interactable()

@export var enable_procedural_audio: bool = true

var _built: bool = false
var _carried: bool = false
var _occupied: bool = false
var _rider: Node3D = null

var _visual_root: Node3D = null
var _seat_pivot: Node3D = null
var _seat_anchor: Marker3D = null
var _spindle_mesh: MeshInstance3D = null
var _handwheel_pivot: Node3D = null
var _base_collar_mat: StandardMaterial3D = null
var _thread_rings: Array[MeshInstance3D] = []
var _caster_swivels: Array[Node3D] = []
var _caster_wheels: Array[Node3D] = []

var _base_collision: CollisionShape3D = null
var _seat_collision: CollisionShape3D = null
var _backrest_collision: CollisionShape3D = null
var _interactable: Node = null

var _seat_yaw: float = 0.0
var _seat_angular_vel: float = 0.0
var _seat_settle_offset: float = 0.0
var _seat_settle_vel: float = 0.0
var _seat_dip_spring: SpringMath = SpringMath.new(5.6, 0.56, 0.65, 0.0)
var _seat_dip_target: float = 0.0
var _caster_roll_cadence: Dictionary = {"dist": 0.0}
var _collar_glint_timer: float = 0.0
var _haptic_impulse: float = 0.0
var _mount_grace_timer: float = 0.0
var _lift_target := -1.0
var _hop_lock := 0.0
var _caster_wheel_angle: float = 0.0
var _caster_swivel_yaw: float = 0.0
var _caster_has_heading: bool = false
var _prev_horiz_vel: Vector3 = Vector3.ZERO
var _last_floor_normal: Vector3 = Vector3.UP
var _is_grounded: bool = true
var _slope_accel_active: bool = false
var _step_stool_braked: bool = false
var _step_stool_brake_override: bool = false

var _roll_audio_player: AudioStreamPlayer3D = null
var _roll_audio_phase: float = 0.0
var _roll_click_phase: float = 0.0
var _last_audio_volume_db: float = -80.0
var _last_audio_pitch: float = 1.0
var _last_audio_speed: float = 0.0
var _audio_was_active: bool = false
var _last_impact_telemetry: Dictionary = {}

# Pre-allocated zero-alloc telemetry containers (Round 7)
var _interaction_audio_dict: Dictionary = {
	"roll_rumble_db": -80.0,
	"roll_pitch_scale": 1.0,
	"spindle_whirr_db": -80.0,
	"spindle_whirr_hz": 180.0,
}
var _interaction_telemetry: Dictionary = {
	"kind": &"swivel_chair",
	"active": false,
	"intensity": 0.0,
	"speed": 0.0,
	"spin_speed": 0.0,
	"audio": {},
	"haptic_impulse": 0.0,
}

# Pre-allocated physics raycast queries, results & exclude arrays (zero per-frame heap allocation)
var _self_exclude: Array[RID] = []
var _floor_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _floor_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _step_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _step_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _dismount_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _dismount_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()


func _enter_tree() -> void:
	if not is_in_group(&"pushable"):
		add_to_group(&"pushable")
	if not is_in_group(&"swivel_chair"):
		add_to_group(&"swivel_chair")


func _exit_tree() -> void:
	if _occupied:
		_occupied = false
		_rider = null
		if is_instance_valid(_backrest_collision):
			_backrest_collision.disabled = false
	if is_instance_valid(_roll_audio_player) and _roll_audio_player.playing:
		_roll_audio_player.stop()
	_audio_was_active = false


func _ready() -> void:
	set_meta(&"whitebox_preserve", true)
	contact_monitor = true
	max_contacts_reported = 4
	_interaction_telemetry["audio"] = _interaction_audio_dict
	_self_exclude = [get_rid()]
	_floor_ray_query.collision_mask = DEFAULT_COLLISION_MASK
	_floor_ray_query.exclude = _self_exclude
	_step_ray_query.collision_mask = 7
	_step_ray_query.exclude = _self_exclude
	_dismount_ray_query.collision_mask = DEFAULT_COLLISION_MASK
	_dismount_ray_query.exclude = _self_exclude
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_rebuild_chair()
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless" and enable_procedural_audio:
		_setup_procedural_audio()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_finite(delta) or delta <= 0.0:
		return
	var dt := minf(delta, MAX_STEP_DELTA)

	if _mount_grace_timer > 0.0:
		_mount_grace_timer = maxf(0.0, _mount_grace_timer - dt)
	_hop_lock = maxf(0.0, _hop_lock-dt)
	if _lift_target > 0.0:
		seat_height = move_toward(seat_height, _lift_target, 0.27*dt)
		if is_equal_approx(seat_height, _lift_target):
			_lift_target = -1.0
	_step_tactile_feedback(dt)

	# Round 3/9: auto-recover immediately if seated rider was freed, queued for deletion, or removed from tree.
	if _occupied and (not is_instance_valid(_rider) or _rider.is_queued_for_deletion() or not _rider.is_inside_tree()):
		exit_sit_and_scoot()

	if _carried:
		if _audio_was_active:
			_update_rolling_audio(0.0)
		return

	var vel := linear_velocity
	if not vel.is_finite():
		vel = Vector3.ZERO
		linear_velocity = Vector3.ZERO
	var horiz_speed_sq := vel.x * vel.x + vel.z * vel.z
	var is_idle := (not _occupied) and horiz_speed_sq < 0.000225 and absf(_seat_angular_vel) < 0.001

	_sample_floor_state()
	_update_step_stool_brake()

	if _slope_accel_active and not _step_stool_braked:
		_apply_slope_glide(dt)
	if absf(_seat_angular_vel) > 0.001:
		_step_seat_spin(dt)

	if horiz_speed_sq >= 0.000225:
		var horiz_speed := sqrt(horiz_speed_sq)
		_update_caster_visuals(dt, vel, horiz_speed)
		_update_rolling_audio(horiz_speed)
	elif _audio_was_active:
		_update_rolling_audio(0.0)

	if not is_idle or _prev_horiz_vel != Vector3.ZERO:
		_prev_horiz_vel.x = vel.x
		_prev_horiz_vel.y = 0.0
		_prev_horiz_vel.z = vel.z


# ── Cross-Prop Protocol & Telemetry API (Rounds 6–8) ─────────────────────────

func get_prop_kind() -> StringName:
	return &"swivel_chair"


func get_effective_weight_kg() -> float:
	return mass + (RIDER_WEIGHT_KG if _occupied else 0.0)


func is_handcart_loadable() -> bool:
	return not _carried and not _occupied


func get_deck_footprint_extents() -> Vector3:
	return Vector3(BASE_RADIUS * 2.0, BACKREST_TOP_HEIGHT + (seat_height - DEFAULT_SEAT_HEIGHT), BASE_RADIUS * 2.0)


func get_input_bindings() -> Dictionary:
	return {
		"sit": "E",
		"step_stool": "Walk/Jump onto seat",
		"height_raise": "R",
		"height_lower": "F",
		"scoot": "WASD",
		"scoot_sprint": "Shift",
		"spin_ccw": "Q",
		"spin_cw": "C",
		"spin_mouse": "Mouse X",
		"dismount": "E",
		"jump": "Space",
	}


func can_dismount_now(height_adjusting: bool = false, spinning: bool = false) -> bool:
	return _occupied and _mount_grace_timer <= 0.0 and (not height_adjusting) and (not spinning)


func on_thrown_prop_impact(_thrower: Node, thrown_body: Node3D, impact_velocity: Vector3, impact_point: Vector3, thrown_mass: float) -> void:
	if _carried or freeze:
		return
	if not impact_velocity.is_finite() or not is_finite(thrown_mass) or thrown_mass <= 0.0:
		return
	var horiz_vel := Vector3(impact_velocity.x, 0.0, impact_velocity.z)
	var raw_speed := horiz_vel.length()
	if not is_finite(raw_speed) or raw_speed < 0.05:
		return
	var impact_speed := minf(raw_speed, MAX_THROWN_IMPACT_SPEED)
	horiz_vel = (horiz_vel / raw_speed) * impact_speed

	# Release step-stool brake if struck with meaningful force so casters glide naturally
	if impact_speed >= 0.8 and _step_stool_braked and not _step_stool_brake_override:
		_apply_step_stool_brake_state(false)

	var mass_ratio := clampf(thrown_mass / maxf(self.mass, 1.0), 0.15, 2.5)
	var shove_impulse := horiz_vel * (mass_ratio * self.mass * 0.72)
	sleeping = false
	apply_central_impulse(shove_impulse)

	# Comical off-center spindle torque spin from lever arm (r x v)
	var self_origin := global_position if is_inside_tree() else position
	var safe_pt := impact_point if impact_point.is_finite() else self_origin
	var r := Vector3(safe_pt.x - self_origin.x, 0.0, safe_pt.z - self_origin.z)
	var torque_y := r.x * horiz_vel.z - r.z * horiz_vel.x
	var spin_sign := 1.0 if torque_y >= 0.0 else -1.0
	var lever_gain := clampf(absf(torque_y) * 2.8, 0.45, 2.6)
	apply_seat_spin_impulse(spin_sign * clampf(impact_speed * mass_ratio * lever_gain * 1.35, 1.4, SEAT_MAX_SPIN_SPEED))

	_haptic_impulse = maxf(_haptic_impulse, clampf(impact_speed * 0.22, 0.18, 1.0))
	record_impact_telemetry(impact_speed, thrown_body, false)


func apply_rider_input(move_vec: Vector2, jump_pressed: bool, sprint_held: bool, delta: float) -> void:
	if not _occupied or not is_finite(delta) or delta <= 0.0:
		return
	if jump_pressed:
		hop()
	var safe_move := move_vec if move_vec.is_finite() else Vector2.ZERO
	var seat_xf := get_seat_world_transform()
	var fwd := Vector3(-seat_xf.basis.z.x, 0.0, -seat_xf.basis.z.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right := Vector3(seat_xf.basis.x.x, 0.0, seat_xf.basis.x.z)
	right = right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
	var wish_world := right * safe_move.x - fwd * safe_move.y
	apply_sit_scoot_input(wish_world, 0.0, sprint_held, minf(delta, MAX_STEP_DELTA))


func request_rider_dismount(player: Node3D = null) -> Vector3:
	if _occupied and (player == null or player == _rider):
		return exit_sit_and_scoot()
	return compute_safe_dismount_position(Vector3.ZERO, player)


func get_interaction_telemetry() -> Dictionary:
	var vel := linear_velocity
	var speed := sqrt(vel.x * vel.x + vel.z * vel.z)
	var spin_speed := absf(_seat_angular_vel)
	var roll_norm := clampf((speed - AUDIO_ROLL_MIN_SPEED) / (AUDIO_ROLL_MAX_SPEED - AUDIO_ROLL_MIN_SPEED), 0.0, 1.0) if (_is_grounded and not _carried and speed >= AUDIO_ROLL_MIN_SPEED) else 0.0
	var spin_norm := clampf((spin_speed - 0.35) / (SEAT_MAX_SPIN_SPEED - 0.35), 0.0, 1.0) if (not _carried and spin_speed >= 0.35) else 0.0
	var intensity := clampf(maxf(maxf(roll_norm, spin_norm), _haptic_impulse), 0.0, 1.0)
	var active := (roll_norm > 0.0) or (spin_norm > 0.0) or (_haptic_impulse > 0.01) or (absf(_seat_settle_offset) > 0.0005)

	_interaction_audio_dict["roll_rumble_db"] = lerpf(-34.0, -8.0, sqrt(roll_norm)) if roll_norm > 0.0 else -80.0
	_interaction_audio_dict["roll_pitch_scale"] = lerpf(0.78, 1.55, roll_norm) if roll_norm > 0.0 else 1.0
	_interaction_audio_dict["spindle_whirr_db"] = lerpf(-32.0, -10.0, sqrt(spin_norm)) if spin_norm > 0.0 else -80.0
	_interaction_audio_dict["spindle_whirr_hz"] = lerpf(180.0, 540.0, spin_norm) if spin_norm > 0.0 else 180.0

	_interaction_telemetry["kind"] = &"swivel_chair"
	_interaction_telemetry["active"] = active
	_interaction_telemetry["intensity"] = intensity
	_interaction_telemetry["speed"] = speed
	_interaction_telemetry["spin_speed"] = spin_speed
	_interaction_telemetry["audio"] = _interaction_audio_dict
	_interaction_telemetry["haptic_impulse"] = clampf(maxf(_haptic_impulse, roll_norm * 0.25), 0.0, 1.0)
	return _interaction_telemetry


# ── Public Dimension & State Queries ─────────────────────────────────────────

func get_seat_height() -> float:
	return seat_height


func get_step_stool_height() -> float:
	return seat_height


func get_half_height() -> float:
	return seat_height * 0.5


func set_seat_height(height_m: float) -> float:
	if not is_finite(height_m):
		return seat_height
	seat_height = clampf(height_m, MIN_SEAT_HEIGHT, MAX_SEAT_HEIGHT)
	return seat_height


func drive_height(up: bool) -> void:
	var target := 0.54 if up else 0.44
	_lift_target = -1.0 if is_equal_approx(_lift_target, target) else target
	if _lift_target > 0:
		seat_height = move_toward(seat_height, target, 0.004)


func hop() -> void:
	if not _occupied or _hop_lock > 0 or not _is_grounded or absf(linear_velocity.y) > 0.35:
		return
	_hop_lock = 0.40
	sleeping = false
	linear_velocity.y = 4.5


func adjust_seat_height(delta_m: float) -> float:
	_lift_target = -1.0
	if not is_finite(delta_m):
		return seat_height
	return set_seat_height(seat_height + delta_m)


func get_seat_pivot() -> Node3D:
	return _seat_pivot


func get_seat_anchor() -> Marker3D:
	return _seat_anchor


func get_spindle_mesh() -> MeshInstance3D:
	return _spindle_mesh


func get_caster_wheel_nodes() -> Array[Node3D]:
	return _caster_wheels


func get_caster_wheel_angle() -> float:
	return _caster_wheel_angle


func get_seat_yaw() -> float:
	return _seat_yaw


func get_seat_angular_velocity() -> float:
	return _seat_angular_vel


func is_grounded() -> bool:
	return _is_grounded


func is_on_slope() -> bool:
	return _slope_accel_active


func get_last_floor_normal() -> Vector3:
	return _last_floor_normal


func is_carried() -> bool:
	return _carried


func is_occupied() -> bool:
	return _occupied


func get_rider() -> Node3D:
	return _rider if is_instance_valid(_rider) else null


func is_carryable() -> bool:
	return true


func is_throwable() -> bool:
	return false


func can_sit() -> bool:
	return not _carried and not _occupied and not freeze


func is_step_stool_braked() -> bool:
	return _step_stool_braked


func set_step_stool_braked_override(braked: bool) -> void:
	_step_stool_brake_override = braked
	_apply_step_stool_brake_state(braked and not _occupied and not _carried)


func get_caster_swivel_yaw() -> float:
	return _caster_swivel_yaw


func get_last_impact_telemetry() -> Dictionary:
	return _last_impact_telemetry.duplicate(true)


func get_audio_telemetry() -> Dictionary:
	return {
		"rolling_speed": _last_audio_speed,
		"rolling_volume_db": _last_audio_volume_db,
		"rolling_pitch_scale": _last_audio_pitch,
		"last_impact": _last_impact_telemetry.duplicate(true),
	}


func get_interactable() -> Node:
	if is_instance_valid(_interactable):
		return _interactable
	return get_node_or_null("Interactable")


func get_sit_action_id() -> String:
	return "sit_swivel_chair::%d" % get_instance_id()


func get_carry_action_id() -> String:
	return "carry_swivel_chair::%d" % get_instance_id()


func resolve_title() -> String:
	return _resolve_localized_text(title_key, "Brass Swivel Chair")


func resolve_sit_verb() -> String:
	return _resolve_localized_text(sit_verb_key, "Sit & Scoot")


func resolve_carry_verb() -> String:
	return _resolve_localized_text(carry_verb_key, "Carry")


# ── Push & Glide Profile (`&"pushable"`) ─────────────────────────────────────

func get_push_profile() -> Dictionary:
	return {
		"max_push_speed": 2.95,
		"sprint_speed_mult": 1.18,
		"push_accel": 18.0,
		"push_mass": CHAIR_MASS,
		"rollable": true,
	}


func get_sit_profile() -> Dictionary:
	return {
		"mode": "sit_and_scoot",
		"max_scoot_speed": 2.9,
		"sprint_scoot_speed": 4.4,
		"scoot_accel": 11.5,
		"scoot_brake": 14.0,
		"turn_accel": 17.0,
		"coast_damp": 3.9,
		"spin_accel": SEAT_SPIN_ACCEL,
		"spin_damp": SEAT_SPIN_DAMP,
		"max_spin_speed": SEAT_MAX_SPIN_SPEED,
		"slope_assist_accel": SLOPE_ASSIST_ACCEL,
		"fishtail_spin_coupling": FISHTAIL_SPIN_COUPLING,
		"seat_height": seat_height,
		"min_seat_height": MIN_SEAT_HEIGHT,
		"max_seat_height": MAX_SEAT_HEIGHT,
		"dismount_clearance": DISMOUNT_CLEARANCE,
	}


func apply_push_impulse(direction: Vector3, strength: float = 3.2) -> void:
	if _carried or freeze:
		return
	if not direction.is_finite() or not is_finite(strength) or strength <= 0.0:
		return
	var horiz := Vector3(direction.x, 0.0, direction.z)
	if horiz.length_squared() < 0.0001:
		return
	sleeping = false
	apply_central_impulse(horiz.normalized() * minf(strength, MAX_PUSH_STRENGTH) * mass)


# ── Sit & Scoot Interaction API ──────────────────────────────────────────────

func enter_sit_and_scoot(rider: Node3D) -> bool:
	if not can_sit() or not is_instance_valid(rider) or rider.is_queued_for_deletion():
		return false
	_occupied = true
	_rider = rider
	_mount_grace_timer = MOUNT_DISMOUNT_GRACE_SEC
	_apply_step_stool_brake_state(false)
	sleeping = false
	if is_instance_valid(_backrest_collision):
		_backrest_collision.disabled = true
	# Align seat forward (-Z) with rider's current facing if available.
	var rider_xf := rider.global_transform if rider.is_inside_tree() else rider.transform
	var self_xf := global_transform if is_inside_tree() else transform
	var rider_fwd := -rider_xf.basis.z
	if "yaw" in rider:
		rider_fwd = Vector3.FORWARD.rotated(Vector3.UP, rider.yaw)
	var prev_yaw := _seat_yaw
	_seat_angular_vel = 0.0
	rider_fwd.y = 0.0
	if rider_fwd.length_squared() > 0.0001:
		var local_fwd := self_xf.basis.inverse() * rider_fwd.normalized()
		_seat_yaw = atan2(-local_fwd.x, -local_fwd.z)
		_seat_angular_vel = clampf(angle_difference(prev_yaw, _seat_yaw) * 0.25, -0.8, 0.8)
	# Rider weight pneumatic dip spring + tactile cushion settle
	_seat_dip_target = -0.014
	_seat_dip_spring.impulse(-0.22)
	_haptic_impulse = maxf(_haptic_impulse, 0.36)
	_apply_seat_pivot_transform()
	if not Engine.is_editor_hint() and is_inside_tree():
		FeelFeedback.latch(self, global_position, &"impact_fabric", 0.34, Vector3.DOWN, {"mass_kg": CHAIR_MASS})
	_sync_interactable()
	sit_started.emit(rider)
	return true


func exit_sit_and_scoot(dismount_offset: Vector3 = Vector3.ZERO) -> Vector3:
	var prev_rider := _rider
	_occupied = false
	_rider = null
	_mount_grace_timer = 0.0
	if is_instance_valid(_backrest_collision):
		_backrest_collision.disabled = false
	_sync_interactable()

	var safe_offset := dismount_offset if dismount_offset.is_finite() else Vector3.ZERO
	var dismount_pos := compute_safe_dismount_position(safe_offset, prev_rider)
	# Pneumatic decompression rebound + gentle backward caster push-back & bearing spin coast
	_seat_dip_target = 0.0
	_seat_dip_spring.impulse(0.24)
	_haptic_impulse = maxf(_haptic_impulse, 0.28)
	var seat_xf := get_seat_world_transform()
	var seat_fwd := Vector3(-seat_xf.basis.z.x, 0.0, -seat_xf.basis.z.z)
	seat_fwd = seat_fwd.normalized() if seat_fwd.length_squared() > 0.0001 else Vector3.FORWARD
	if not Engine.is_editor_hint() and is_inside_tree() and not freeze and not _carried:
		sleeping = false
		apply_central_impulse(-seat_fwd * 0.45 * mass)
		if absf(_seat_angular_vel) < 0.35:
			_seat_angular_vel = 0.85 if (_seat_yaw >= 0.0) else -0.85
		FeelFeedback.latch(self, global_position, &"wheel_roll_tick", 0.26, -seat_fwd, {"mass_kg": CHAIR_MASS})
	if is_instance_valid(prev_rider) and not prev_rider.is_queued_for_deletion():
		sit_ended.emit(prev_rider, dismount_pos)
	return dismount_pos


func compute_safe_dismount_position(preferred_offset: Vector3 = Vector3.ZERO, ignore_rider: Node3D = null) -> Vector3:
	var self_origin := global_position if is_inside_tree() else position
	var seat_xf := get_seat_world_transform()
	var seat_right := Vector3(seat_xf.basis.x.x, 0.0, seat_xf.basis.x.z)
	seat_right = seat_right.normalized() if seat_right.length_squared() > 0.0001 else Vector3.RIGHT
	var seat_fwd := Vector3(-seat_xf.basis.z.x, 0.0, -seat_xf.basis.z.z)
	seat_fwd = seat_fwd.normalized() if seat_fwd.length_squared() > 0.0001 else Vector3.FORWARD

	var candidates: Array[Vector3] = []
	if preferred_offset.length_squared() > 0.0001:
		candidates.append(Vector3(preferred_offset.x, 0.0, preferred_offset.z))
	candidates.append(seat_right * DISMOUNT_CLEARANCE)
	candidates.append(-seat_right * DISMOUNT_CLEARANCE)
	candidates.append(seat_fwd * DISMOUNT_CLEARANCE)
	candidates.append(-seat_fwd * DISMOUNT_CLEARANCE)

	var space_state: PhysicsDirectSpaceState3D = null
	if is_inside_tree():
		var world := get_world_3d()
		if world != null:
			space_state = world.direct_space_state

	if space_state == null:
		var fallback_off := candidates[0]
		return self_origin + Vector3(fallback_off.x, 0.02, fallback_off.z)

	var ray_origin := self_origin + Vector3(0.0, 0.55, 0.0)
	if is_instance_valid(ignore_rider) and ignore_rider is CollisionObject3D:
		_dismount_ray_query.exclude = [get_rid(), (ignore_rider as CollisionObject3D).get_rid()]
	else:
		_dismount_ray_query.exclude = _self_exclude

	var best_clipped_pos := self_origin + Vector3(0.0, 0.02, 0.0)
	var best_clipped_dist := -1.0

	for cand in candidates:
		var cand_len := cand.length()
		if cand_len < 0.001:
			continue
		var dir := cand / cand_len
		_dismount_ray_query.from = ray_origin
		_dismount_ray_query.to = ray_origin + dir * (cand_len + DISMOUNT_WALL_MARGIN)
		if not space_state.intersect_ray_into(_dismount_ray_query, _dismount_ray_result):
			return self_origin + Vector3(cand.x, 0.02, cand.z)
		var hit_dist := ray_origin.distance_to(_dismount_ray_result.position)
		var safe_dist := maxf(0.0, hit_dist - DISMOUNT_WALL_MARGIN)
		if safe_dist > best_clipped_dist:
			best_clipped_dist = safe_dist
			best_clipped_pos = self_origin + Vector3(dir.x * safe_dist, 0.02, dir.z * safe_dist)

	return best_clipped_pos


func get_seat_world_transform() -> Transform3D:
	if is_inside_tree():
		if is_instance_valid(_seat_anchor):
			return _seat_anchor.global_transform
		if is_instance_valid(_seat_pivot):
			return _seat_pivot.global_transform.translated_local(Vector3(0.0, SEAT_TOP_OFFSET_FROM_PIVOT, -0.025))
		return global_transform.translated_local(Vector3(0.0, seat_height, 0.0))
	return transform.translated_local(Vector3(0.0, seat_height, -0.025))


func apply_seat_spin_impulse(delta_rad_per_sec: float) -> void:
	if _carried or not is_finite(delta_rad_per_sec):
		return
	_seat_angular_vel = clampf(_seat_angular_vel + delta_rad_per_sec, -SEAT_MAX_SPIN_SPEED, SEAT_MAX_SPIN_SPEED)


func apply_sit_scoot_input(wish_dir: Vector3, spin_input: float, sprinting: bool, delta: float) -> void:
	if not _occupied or _carried or freeze or not is_finite(delta) or delta <= 0.0:
		return
	var dt := minf(delta, MAX_STEP_DELTA)
	var safe_wish := wish_dir if wish_dir.is_finite() else Vector3.ZERO
	var safe_spin := spin_input if is_finite(spin_input) else 0.0
	var prof := get_sit_profile()
	sleeping = false

	# 1. Seat inertial spin from mouse/left-right input
	if absf(safe_spin) > 0.001:
		_seat_angular_vel = clampf(
			_seat_angular_vel + safe_spin * float(prof["spin_accel"]) * dt,
			-SEAT_MAX_SPIN_SPEED,
			SEAT_MAX_SPIN_SPEED
		)

	# 2. Horizontal foot-push scooting + sharp-turn fishtail spin coupling
	var v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z) if linear_velocity.is_finite() else Vector3.ZERO
	var wish_horiz := Vector3(safe_wish.x, 0.0, safe_wish.z)
	var ground_factor := 1.0 if _is_grounded else 0.28
	if wish_horiz.length_squared() > 0.0001:
		var w := wish_horiz.normalized()
		var speed_before := v_horiz.length()
		if _is_grounded and speed_before > 0.85:
			var v_dir := v_horiz / speed_before
			# 2D cross product (v x w) induces a playful centrifugal fishtail twist on sharp turns
			var turn_cross := v_dir.x * w.z - v_dir.z * w.x
			if absf(turn_cross) > 0.18:
				var fishtail_impulse := -turn_cross * clampf(speed_before / 3.5, 0.25, 1.35) * FISHTAIL_SPIN_COUPLING * dt
				_seat_angular_vel = clampf(_seat_angular_vel + fishtail_impulse, -SEAT_MAX_SPIN_SPEED, SEAT_MAX_SPIN_SPEED)

		var target_max := float(prof["sprint_scoot_speed"]) if sprinting else float(prof["max_scoot_speed"])
		var v_along := v_horiz.dot(w)
		var v_lat := v_horiz - w * v_along
		var along_rate := (float(prof["scoot_brake"]) if v_along < 0.0 else float(prof["scoot_accel"])) * ground_factor
		var next_along := move_toward(v_along, maxf(target_max, v_along), along_rate * dt) if v_along > target_max and _slope_accel_active else move_toward(v_along, target_max, along_rate * dt)
		var lat_rate := float(prof["turn_accel"]) * ground_factor
		var next_lat := v_lat.move_toward(Vector3.ZERO, lat_rate * dt)
		v_horiz = w * next_along + next_lat
	elif _is_grounded and not _slope_accel_active:
		var coast := float(prof["coast_damp"])
		v_horiz *= exp(-coast * dt)
		if v_horiz.length_squared() < 0.0004:
			v_horiz = Vector3.ZERO

	var vy := linear_velocity.y if is_finite(linear_velocity.y) else 0.0
	linear_velocity = Vector3(v_horiz.x, vy, v_horiz.z)


# ── Carry & Step-Stool API ───────────────────────────────────────────────────

func make_inventory_item() -> Dictionary:
	var item := ITEM_DATA_SCRIPT.make_item(
		"swivel_chair_brass",
		resolve_title(),
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		Vector2i(4, 4),
		"",
		0,
		"1900s brass five-star caster swivel chair (carryable; 0.48m indoor step-stool when placed)",
		"",
		Vector2i.ZERO,
		false
	)
	item["category"] = "prop"
	item["grip_mode"] = "two_handed"
	item["requires_both_hands_empty"] = true
	item["grid_size"] = Vector2i(4, 4)
	item["allow_table_place"] = false
	item["throwable"] = false
	item["mesh_scene_path"] = SWIVEL_CHAIR_SCENE_PATH
	item["prop_height"] = seat_height
	item["step_stool_height"] = seat_height
	item["prop_instance_id"] = get_instance_id()
	return item


func set_carried_state(carried: bool) -> void:
	if carried and _occupied:
		exit_sit_and_scoot()
	_carried = carried
	if carried:
		_apply_step_stool_brake_state(false)
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_seat_angular_vel = 0.0
		collision_layer = 0
		collision_mask = 0
		_sync_interactable()
	else:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
		freeze = false
		sleeping = false
		if is_instance_valid(_backrest_collision):
			_backrest_collision.disabled = false
		if _built:
			_apply_seat_height_sync()
		else:
			_sync_interactable()


# ── Internal Physics, Slope, Step-Stool Brake, Spin & Caster Simulation ──────

func _sample_floor_state() -> void:
	_is_grounded = false
	_last_floor_normal = Vector3.UP
	_slope_accel_active = false
	if not is_inside_tree():
		return
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	var origin := global_position
	_floor_ray_query.from = Vector3(origin.x, origin.y + 0.14, origin.z)
	_floor_ray_query.to = Vector3(origin.x, origin.y - 0.12, origin.z)
	if world.direct_space_state.intersect_ray_into(_floor_ray_query, _floor_ray_result):
		_is_grounded = true
		var n := _floor_ray_result.normal.normalized()
		_last_floor_normal = n
		if n.y < SLOPE_MIN_NORMAL_Y and n.y > 0.35:
			_slope_accel_active = true


func _update_step_stool_brake() -> void:
	if _occupied or _carried or not _is_grounded:
		if _step_stool_braked:
			_apply_step_stool_brake_state(false)
		return
	if _step_stool_brake_override:
		if not _step_stool_braked:
			_apply_step_stool_brake_state(true)
		return
	if not is_inside_tree():
		return
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	var origin := global_position
	_step_ray_query.from = Vector3(origin.x, origin.y + seat_height - 0.04, origin.z)
	_step_ray_query.to = Vector3(origin.x, origin.y + seat_height + 0.28, origin.z)
	var standing_detected := world.direct_space_state.intersect_ray_into(_step_ray_query, _step_ray_result)
	if standing_detected != _step_stool_braked:
		_apply_step_stool_brake_state(standing_detected)


func _apply_step_stool_brake_state(braked: bool) -> void:
	_step_stool_braked = braked
	if physics_material_override != null:
		physics_material_override.friction = STEP_STOOL_FRICTION if braked else CASTER_FRICTION
	linear_damp = STEP_STOOL_LINEAR_DAMP if braked else CHAIR_LINEAR_DAMP


func _apply_slope_glide(delta: float) -> void:
	if not _is_grounded or not _slope_accel_active or freeze:
		return
	# Project gravity onto the slope plane so the chair naturally accelerates downhill.
	var gravity_dir := Vector3.DOWN
	var slope_tangent := gravity_dir - _last_floor_normal * gravity_dir.dot(_last_floor_normal)
	var sin_theta := slope_tangent.length()
	if sin_theta < 0.03:
		return
	var downhill_dir := slope_tangent / sin_theta
	var horiz_speed := Vector2(linear_velocity.x, linear_velocity.z).length()
	if horiz_speed < SLOPE_MAX_SPEED:
		sleeping = false
		var accel := SLOPE_ASSIST_ACCEL * sin_theta * (1.25 if _occupied else 1.0)
		linear_velocity += downhill_dir * accel * delta


# Track the world view in the base's local space, even on a rotated instance.
func steer_seat(world_yaw: float, delta: float) -> void:
	if not _occupied or delta <= 0.0:
		return
	var forward := global_basis.inverse() * Vector3.FORWARD.rotated(Vector3.UP, world_yaw)
	var target := atan2(-forward.x, -forward.z)
	var error := angle_difference(_seat_yaw, target)
	var rate := clampf(error * 14.0, -SEAT_MAX_SPIN_SPEED, SEAT_MAX_SPIN_SPEED)
	_seat_angular_vel = lerpf(_seat_angular_vel, rate, 1.0 - exp(-30.0 * delta))


func _step_seat_spin(delta: float) -> void:
	if absf(_seat_angular_vel) > 0.001:
		_seat_yaw = wrapf(_seat_yaw + _seat_angular_vel * delta, -PI, PI)
		var spin_damp := SEAT_SPIN_DAMP if _occupied else (SEAT_SPIN_DAMP * 0.42)
		_seat_angular_vel *= exp(-spin_damp * delta)
		if absf(_seat_angular_vel) < 0.012:
			_seat_angular_vel = 0.0
		_apply_seat_pivot_transform()


func _trigger_height_tactile_feedback(delta_h: float) -> void:
	# Subtle pneumatic/threaded-screw settle overshoot (visual-only, zero collider shift)
	_seat_settle_offset = clampf(-delta_h * 0.25, -0.008, 0.008)
	_seat_settle_vel = signf(delta_h) * 0.045
	_collar_glint_timer = 0.28
	_haptic_impulse = maxf(_haptic_impulse, 0.35)


func _step_tactile_feedback(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var dt := minf(delta, MAX_STEP_DELTA)
	var seat_y_dirty := false
	if absf(_seat_settle_offset) > 0.0001 or absf(_seat_settle_vel) > 0.0005:
		var spring_acc := -220.0 * _seat_settle_offset - 22.0 * _seat_settle_vel
		_seat_settle_vel += spring_acc * dt
		_seat_settle_offset = clampf(_seat_settle_offset + _seat_settle_vel * dt, -0.012, 0.012)
		if absf(_seat_settle_offset) < 0.0002 and absf(_seat_settle_vel) < 0.002:
			_seat_settle_offset = 0.0
			_seat_settle_vel = 0.0
		seat_y_dirty = true
	if not _seat_dip_spring.is_settled(_seat_dip_target, 0.0003, 0.0015):
		_seat_dip_spring.step(dt, _seat_dip_target)
		seat_y_dirty = true
	if seat_y_dirty and is_instance_valid(_seat_pivot):
		var dip_off := clampf(_seat_dip_spring.y, -0.028, 0.014)
		_seat_pivot.position.y = (seat_height - SEAT_TOP_OFFSET_FROM_PIVOT) + _seat_settle_offset + dip_off
	if not _carried and not freeze:
		var roll_spd := Vector2(linear_velocity.x, linear_velocity.z).length()
		FeelFeedback.roll_or_slide_tick(self, global_position, roll_spd, null, _caster_roll_cadence, dt, {"cue": &"wheel_roll_tick", "step_distance": 0.42, "min_speed": 0.35, "player_coupled": _occupied, "silent_ecology": true})

	if _collar_glint_timer > 0.0:
		_collar_glint_timer = maxf(0.0, _collar_glint_timer - dt)
		if _base_collar_mat != null:
			var glint := (_collar_glint_timer / 0.28) * 0.45
			_base_collar_mat.emission_enabled = glint > 0.005
			_base_collar_mat.emission_energy_multiplier = glint

	if _haptic_impulse > 0.0:
		_haptic_impulse = maxf(0.0, _haptic_impulse - dt * 3.2)


func _apply_seat_pivot_transform() -> void:
	var pivot_y := seat_height - SEAT_TOP_OFFSET_FROM_PIVOT
	if is_instance_valid(_seat_pivot):
		var dip_off := clampf(_seat_dip_spring.y, -0.028, 0.014)
		_seat_pivot.position = Vector3(0.0, pivot_y + _seat_settle_offset + dip_off, 0.0)
		_seat_pivot.rotation = Vector3(0.0, _seat_yaw, 0.0)
	if is_instance_valid(_backrest_collision):
		var back_local := Vector3(sin(_seat_yaw) * 0.265, pivot_y + 0.308, cos(_seat_yaw) * 0.265)
		_backrest_collision.position = back_local
		_backrest_collision.rotation = Vector3(0.0, _seat_yaw, 0.0)


func _apply_seat_height_sync() -> void:
	var pivot_y := seat_height - SEAT_TOP_OFFSET_FROM_PIVOT
	_apply_seat_pivot_transform()

	# 1. Update SeatCollision height so top surface is ALWAYS exact `seat_height`
	if is_instance_valid(_seat_collision) and _seat_collision.shape is CylinderShape3D:
		var seat_col_h := maxf(0.10, seat_height - 0.160)
		(_seat_collision.shape as CylinderShape3D).height = seat_col_h
		_seat_collision.position = Vector3(0.0, 0.160 + seat_col_h * 0.5, 0.0)

	# 2. Update exposed threaded elevation spindle height (flush between SPINDLE_BASE_Y and pivot_y)
	if is_instance_valid(_spindle_mesh) and _spindle_mesh.mesh is CylinderMesh:
		var spindle_h := maxf(0.06, pivot_y - SPINDLE_BASE_Y)
		(_spindle_mesh.mesh as CylinderMesh).height = spindle_h
		_spindle_mesh.position = Vector3(0.0, SPINDLE_BASE_Y + spindle_h * 0.5, 0.0)

	# 3. Toggle exposed thread rings strictly below SpiderFlange (zero Z-fighting / zero poke-through)
	for ring in _thread_rings:
		if is_instance_valid(ring):
			ring.visible = ring.position.y <= (pivot_y - 0.014)

	# 4. Rotate elevation handwheel visually with screw travel
	if is_instance_valid(_handwheel_pivot):
		var turns := (seat_height - DEFAULT_SEAT_HEIGHT) / 0.015
		_handwheel_pivot.rotation = Vector3(0.0, turns * TAU, 0.0)

	# 5. Keep interactable hotspot anchors aligned with current seat/backrest height
	_sync_interactable()


func _update_caster_visuals(delta: float, vel: Vector3 = Vector3.INF, precomputed_speed: float = -1.0) -> void:
	var use_vel := linear_velocity if vel == Vector3.INF else vel
	var speed := precomputed_speed if precomputed_speed >= 0.0 else sqrt(use_vel.x * use_vel.x + use_vel.z * use_vel.z)
	if speed < 0.015:
		return

	# Roll each wheel proportionally to ground travel distance (arc = v * dt, angle = arc / r).
	var d_angle := (speed * delta) / CASTER_RADIUS
	_caster_wheel_angle = wrapf(_caster_wheel_angle + d_angle, -TAU, TAU)
	for i in range(_caster_wheels.size()):
		var wh := _caster_wheels[i]
		if is_instance_valid(wh):
			wh.rotation.x = _caster_wheel_angle

	# Round 4: low-speed swivel hysteresis prevents 180-deg caster twitching when settling.
	if speed < CASTER_SWIVEL_MIN_SPEED:
		return

	# Round 7: orient trailing caster fork (+Z) opposite to horizontal travel direction.
	var self_basis := global_transform.basis if is_inside_tree() else transform.basis
	var local_vel := self_basis.inverse() * Vector3(use_vel.x, 0.0, use_vel.z)
	var target_swivel_yaw := atan2(-local_vel.x, -local_vel.z)
	if not _caster_has_heading:
		_caster_swivel_yaw = target_swivel_yaw
		_caster_has_heading = true
	else:
		var turn_rate := clampf(speed / 0.85, 0.25, 1.0) * 12.0
		var swivel_lerp := 1.0 - exp(-turn_rate * delta)
		_caster_swivel_yaw = lerp_angle(_caster_swivel_yaw, target_swivel_yaw, swivel_lerp)

	for i in range(_caster_swivels.size()):
		var sw := _caster_swivels[i]
		if is_instance_valid(sw):
			sw.rotation.y = _caster_swivel_yaw


func _on_body_entered(body: Node) -> void:
	if _carried:
		return
	var impact_speed := _prev_horiz_vel.length()
	if impact_speed >= 0.45:
		record_impact_telemetry(impact_speed, body)


func record_impact_telemetry(impact_speed: float, collider: Node = null, apply_spin: bool = true) -> Dictionary:
	var clamped_speed := clampf(impact_speed, 0.0, MAX_THROWN_IMPACT_SPEED) if is_finite(impact_speed) else 0.0
	var induced_spin := _seat_angular_vel
	if apply_spin and clamped_speed >= 0.45 and not _occupied and not _carried:
		var spin_sign := 1.0 if (_prev_horiz_vel.x + _prev_horiz_vel.z) >= 0.0 else -1.0
		induced_spin = spin_sign * clampf(clamped_speed * 1.4, 0.8, 5.5)
		apply_seat_spin_impulse(induced_spin)

	var norm := clampf((clamped_speed - 0.45) / 4.5, 0.0, 1.0)
	var severity := "high" if clamped_speed >= 2.2 else ("medium" if clamped_speed >= 1.1 else "low")
	var collider_name := str(collider.name) if is_instance_valid(collider) else ""
	var telemetry := {
		"impact_speed": clamped_speed,
		"severity": severity,
		"wood_creak_db": lerpf(-24.0, -4.0, sqrt(norm)),
		"brass_ring_db": lerpf(-28.0, -6.0, norm),
		"brass_ring_hz": lerpf(620.0, 980.0, norm),
		"induced_spin_rad_s": induced_spin,
		"collider_name": collider_name,
		"seat_height": seat_height,
	}
	_last_impact_telemetry = telemetry
	impact_detected.emit(clamped_speed, collider)
	impact_audio_telemetry.emit(telemetry)
	return telemetry


# ── Procedural Caster Rolling Audio ──────────────────────────────────────────

func _setup_procedural_audio() -> void:
	if is_instance_valid(_roll_audio_player):
		return
	_roll_audio_player = AudioStreamPlayer3D.new()
	_roll_audio_player.name = "CasterRollAudio"
	_roll_audio_player.bus = &"Sfx" if AudioServer.get_bus_index(&"Sfx") != -1 else &"Master"
	_roll_audio_player.position = Vector3(0.0, 0.04, 0.0)
	_roll_audio_player.unit_size = 3.5
	_roll_audio_player.max_distance = 14.0
	_roll_audio_player.max_db = 0.0
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.12
	_roll_audio_player.stream = gen
	add_child(_roll_audio_player)


func _update_rolling_audio(speed: float) -> void:
	var active := _is_grounded and speed >= AUDIO_ROLL_MIN_SPEED and not _carried
	if not active and not _audio_was_active:
		return
	_audio_was_active = active
	var norm_speed := clampf((speed - AUDIO_ROLL_MIN_SPEED) / (AUDIO_ROLL_MAX_SPEED - AUDIO_ROLL_MIN_SPEED), 0.0, 1.0)
	var vol_db := lerpf(-34.0, -8.0, sqrt(norm_speed)) if active else -80.0
	var pitch := lerpf(0.78, 1.55, norm_speed) if active else 1.0
	_last_audio_speed = speed if active else 0.0

	if absf(vol_db - _last_audio_volume_db) > 0.5 or absf(pitch - _last_audio_pitch) > 0.04:
		_last_audio_volume_db = vol_db
		_last_audio_pitch = pitch
		rolling_audio_updated.emit(speed, vol_db, pitch)

	if not is_instance_valid(_roll_audio_player):
		return
	if not active:
		if _roll_audio_player.playing:
			_roll_audio_player.stop()
		return

	_roll_audio_player.volume_db = vol_db
	_roll_audio_player.pitch_scale = pitch
	if not _roll_audio_player.playing:
		_roll_audio_player.play()
	var pb := _roll_audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var frames := mini(pb.get_frames_available(), 512)
	if frames <= 0:
		return
	var mix_rate := 22050.0
	var rumble_freq := lerpf(58.0, 145.0, norm_speed)
	var click_freq := lerpf(4.5, 22.0, norm_speed)
	for _i in range(frames):
		_roll_audio_phase = fmod(_roll_audio_phase + TAU * rumble_freq / mix_rate, TAU)
		_roll_click_phase = fmod(_roll_click_phase + TAU * click_freq / mix_rate, TAU)
		var rumble := sin(_roll_audio_phase) * 0.22 + sin(_roll_audio_phase * 2.37) * 0.11
		var bearing_tick := 0.14 * maxf(0.0, sin(_roll_click_phase) - 0.88) / 0.12
		var sample := clampf((rumble + bearing_tick) * (0.25 + 0.75 * norm_speed), -0.6, 0.6)
		pb.push_frame(Vector2(sample, sample))


# ── Procedural Geometry, Physics & Interactable Assembly ─────────────────────

func _rebuild_chair() -> void:
	_built = true
	_apply_physics_setup()
	_ensure_collision_shapes()
	_rebuild_visuals()
	_apply_seat_height_sync()


func _apply_physics_setup() -> void:
	mass = CHAIR_MASS
	linear_damp = CHAIR_LINEAR_DAMP
	angular_damp = CHAIR_ANGULAR_DAMP
	continuous_cd = true
	can_sleep = true
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	axis_lock_angular_y = false
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.24, 0.0)

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = CASTER_FRICTION
	phys_mat.bounce = CASTER_BOUNCE
	physics_material_override = phys_mat

	if _carried:
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK


func _ensure_collision_shapes() -> void:
	# 1. Five-star base collider: y = 0.000 .. 0.160 (exact floor contact, zero sink)
	_base_collision = _ensure_collision_child("BaseCollision")
	var base_cyl := CylinderShape3D.new()
	base_cyl.radius = BASE_RADIUS
	base_cyl.height = 0.160
	_base_collision.shape = base_cyl
	_base_collision.position = Vector3(0.0, 0.080, 0.0)

	# 2. Spindle + Seat collider: y = 0.160 .. 0.480 (flat 0.48m step-stool top!)
	_seat_collision = _ensure_collision_child("SeatCollision")
	var seat_cyl := CylinderShape3D.new()
	seat_cyl.radius = SEAT_RADIUS + 0.007
	seat_cyl.height = SEAT_HEIGHT - 0.160
	_seat_collision.shape = seat_cyl
	_seat_collision.position = Vector3(0.0, 0.160 + (SEAT_HEIGHT - 0.160) * 0.5, 0.0)

	# 3. Backrest collider: dynamically follows _seat_pivot, disabled while seated
	_backrest_collision = _ensure_collision_child("BackrestCollision")
	var back_box := BoxShape3D.new()
	back_box.size = Vector3(0.46, 0.50, 0.065)
	_backrest_collision.shape = back_box
	_backrest_collision.disabled = _occupied


func _ensure_collision_child(node_name: String) -> CollisionShape3D:
	var cs := get_node_or_null(node_name) as CollisionShape3D
	if cs == null:
		cs = CollisionShape3D.new()
		cs.name = node_name
		add_child(cs)
	return cs


func _rebuild_visuals() -> void:
	if is_instance_valid(_visual_root):
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.queue_free()
		_visual_root = null
	for child in get_children():
		if child.name == "ChairVisuals" or String(child.name).begins_with("ChairVisuals"):
			remove_child(child)
			child.queue_free()

	_caster_swivels.clear()
	_caster_wheels.clear()
	_thread_rings.clear()
	_spindle_mesh = null
	_handwheel_pivot = null

	_visual_root = Node3D.new()
	_visual_root.name = "ChairVisuals"
	_visual_root.set_meta(&"whitebox_preserve", true)
	add_child(_visual_root)

	# 1900s Eastern Empire study palette: aged walnut, oxblood saddle leather, brushed brass, cast iron, vulcanized rubber
	var walnut_mat := Finish.wood(Finish.frame)
	var bentwood_mat := Finish.wood(Finish.timber)
	var leather_mat := Finish.finish(Finish.hide_color, 0.03, 0.61)
	var brass_mat := Finish.hardware()
	_base_collar_mat = _make_mat(Color(0.80, 0.64, 0.30), 0.88, 0.26)
	_base_collar_mat.emission = Color(0.95, 0.78, 0.38)
	_base_collar_mat.emission_enabled = false
	_base_collar_mat.emission_energy_multiplier = 0.0
	var dark_brass_mat := Finish.finish(Finish.antique, 0.70, 0.39)
	var cast_iron_mat := Finish.finish(Finish.iron, 0.69, 0.46)
	var rubber_mat := Finish.finish(Finish.rubber, 0.01, 0.88)

	# ── A. Five-Star Cast-Iron & Brass Base (y = 0.000 .. 0.184) ─────────────
	_add_cylinder(_visual_root, "BaseHub", 0.042, 0.058, 0.092, Vector3(0.0, 0.118, 0.0), cast_iron_mat, 20)
	_add_cylinder(_visual_root, "BaseBrassCollar", 0.046, 0.046, 0.020, Vector3(0.0, 0.174, 0.0), _base_collar_mat, 20)

	for i in range(CASTER_COUNT):
		var angle := float(i) * TAU / float(CASTER_COUNT)
		var dir_x := sin(angle)
		var dir_z := cos(angle)

		# Tapered leg from hub (r=0.046, y=0.128) to ferrule (r=0.270, y=0.076)
		var leg_pivot := Node3D.new()
		leg_pivot.name = "BaseLegPivot_%d" % i
		leg_pivot.position = Vector3(dir_x * 0.188, 0.102, dir_z * 0.188)
		leg_pivot.rotation = Vector3(0.18, angle, 0.0)
		leg_pivot.set_meta(&"whitebox_preserve", true)
		_visual_root.add_child(leg_pivot)

		_add_box(leg_pivot, "LegBody", Vector3(0.042, 0.030, 0.294), Vector3.ZERO, cast_iron_mat)
		_add_box(leg_pivot, "LegBrassRidge", Vector3(0.018, 0.004, 0.266), Vector3(0.0, 0.014, 0.0), brass_mat)

		# Brass caster socket ferrule (y = 0.062 .. 0.086)
		var tip_pos := Vector3(dir_x * CASTER_ARM_RADIUS, 0.0, dir_z * CASTER_ARM_RADIUS)
		_add_cylinder(_visual_root, "CasterFerrule_%d" % i, 0.019, 0.021, 0.024, tip_pos + Vector3(0.0, 0.074, 0.0), brass_mat, 14)

		# Independent swivel fork + trailing rolling wheel (y = 0.000 .. 0.062)
		var swivel := Node3D.new()
		swivel.name = "CasterSwivel_%d" % i
		swivel.position = tip_pos
		swivel.rotation = Vector3(0.0, angle, 0.0)
		swivel.set_meta(&"whitebox_preserve", true)
		_visual_root.add_child(swivel)
		_caster_swivels.append(swivel)

		_add_cylinder(swivel, "CasterStem", 0.007, 0.007, 0.012, Vector3(0.0, 0.056, 0.0), dark_brass_mat, 10)
		_add_box(swivel, "YokeTop", Vector3(0.026, 0.005, 0.030), Vector3(0.0, 0.0475, CASTER_TRAIL_OFFSET * 0.5), brass_mat)
		_add_box(swivel, "YokeLeft", Vector3(0.003, 0.028, 0.024), Vector3(-0.0115, 0.030, CASTER_TRAIL_OFFSET), brass_mat)
		_add_box(swivel, "YokeRight", Vector3(0.003, 0.028, 0.024), Vector3(0.0115, 0.030, CASTER_TRAIL_OFFSET), brass_mat)

		var wheel_node := Node3D.new()
		wheel_node.name = "CasterWheel_%d" % i
		wheel_node.position = Vector3(0.0, CASTER_RADIUS, CASTER_TRAIL_OFFSET)
		wheel_node.set_meta(&"whitebox_preserve", true)
		swivel.add_child(wheel_node)
		_caster_wheels.append(wheel_node)

		var tire := _add_cylinder(wheel_node, "Tire", CASTER_RADIUS, CASTER_RADIUS, 0.014, Vector3.ZERO, rubber_mat, 16)
		tire.rotation = Vector3(0.0, 0.0, PI * 0.5)
		var hubcap := _add_cylinder(wheel_node, "Hubcap", 0.011, 0.011, 0.017, Vector3.ZERO, brass_mat, 12)
		hubcap.rotation = Vector3(0.0, 0.0, PI * 0.5)
		# Visual spoke marker so caster wheel spin is crisp and readable
		_add_box(wheel_node, "SpokeMarker", Vector3(0.0185, 0.0035, 0.028), Vector3.ZERO, dark_brass_mat)

	# ── B. Central Threaded Elevation Screw (y = SPINDLE_BASE_Y .. pivot_y) ──
	var pivot_y := seat_height - SEAT_TOP_OFFSET_FROM_PIVOT
	var spindle_h := maxf(0.06, pivot_y - SPINDLE_BASE_Y)
	_spindle_mesh = _add_cylinder(_visual_root, "ThreadedSpindle", 0.017, 0.017, spindle_h, Vector3(0.0, SPINDLE_BASE_Y + spindle_h * 0.5, 0.0), dark_brass_mat, 16)

	_handwheel_pivot = Node3D.new()
	_handwheel_pivot.name = "ElevationHandwheelPivot"
	_handwheel_pivot.position = Vector3(0.0, 0.197, 0.0)
	_handwheel_pivot.set_meta(&"whitebox_preserve", true)
	_visual_root.add_child(_handwheel_pivot)
	_add_cylinder(_handwheel_pivot, "ElevationHandwheel", 0.044, 0.044, 0.018, Vector3.ZERO, brass_mat, 20)
	for s in range(4):
		var sa := float(s) * PI * 0.5
		var knob := _add_cylinder(
			_handwheel_pivot,
			"HandwheelKnob_%d" % s,
			0.007,
			0.007,
			0.016,
			Vector3(sin(sa) * 0.050, 0.0, cos(sa) * 0.050),
			brass_mat,
			10
		)
		knob.rotation = Vector3(PI * 0.5, sa, 0.0)

	for t in range(THREAD_RING_COUNT):
		var ty := THREAD_RING_BASE_Y + float(t) * THREAD_RING_STEP_Y
		var ring := _add_torus(_visual_root, "ThreadRing_%d" % t, 0.0155, 0.0205, Vector3(0.0, ty, 0.0), brass_mat, 18, 8)
		ring.visible = ty <= (pivot_y - 0.014)
		_thread_rings.append(ring)

	# ── C. Independently Rotating Upper Seat & Bentwood Backrest (`_seat_pivot`) ──
	_seat_pivot = Node3D.new()
	_seat_pivot.name = "SeatPivot"
	_seat_pivot.position = Vector3(0.0, pivot_y, 0.0)
	_seat_pivot.set_meta(&"whitebox_preserve", true)
	_visual_root.add_child(_seat_pivot)

	# Under-seat cast-iron spider bracket (non-coplanar cross heights -> zero Z-fighting)
	_add_cylinder(_seat_pivot, "SpiderFlange", 0.046, 0.046, 0.018, Vector3(0.0, 0.009, 0.0), cast_iron_mat, 18)
	_add_box(_seat_pivot, "SpiderCrossX", Vector3(0.240, 0.012, 0.036), Vector3(0.0, 0.022, 0.0), cast_iron_mat)
	_add_box(_seat_pivot, "SpiderCrossZ", Vector3(0.036, 0.011, 0.240), Vector3(0.0, 0.022, 0.0), cast_iron_mat)

	# Contoured wooden seat pan (local y = 0.026 .. 0.054 -> world 0.448 .. 0.476)
	_add_cylinder(_seat_pivot, "SeatPan", SEAT_RADIUS, SEAT_RADIUS - 0.010, 0.028, Vector3(0.0, 0.040, 0.0), walnut_mat, 28)
	_add_torus(_seat_pivot, "SeatBrassRim", SEAT_RADIUS - 0.004, SEAT_RADIUS + 0.006, Vector3(0.0, 0.040, 0.0), brass_mat, 32, 10)

	# Oxblood leather saddle inlay (local y = 0.054 .. 0.058 -> world top EXACTLY 0.480m!)
	_add_cylinder(_seat_pivot, "SeatLeatherInlay", 0.218, 0.224, 0.004, Vector3(0.0, 0.056, 0.0), leather_mat, 28)

	# Curved bentwood backrest & horseshoe armrests (rear is +Z so seated rider faces -Z)
	_build_bentwood_backrest(_seat_pivot, bentwood_mat, brass_mat)

	# Seated rider anchor marker at exact top of seat surface (world y = 0.480)
	_seat_anchor = Marker3D.new()
	_seat_anchor.name = "SeatAnchor"
	_seat_anchor.position = Vector3(0.0, SEAT_HEIGHT - SEAT_PIVOT_Y, -0.025)
	_seat_pivot.add_child(_seat_anchor)


func _build_bentwood_backrest(parent: Node3D, wood_mat: Material, brass_mat: Material) -> void:
	# 1. Lower curved horseshoe rail (armrests + mid-back at local y = 0.255)
	var hoop_angles_deg: Array[float] = [-78.0, -52.0, -26.0, 0.0, 26.0, 52.0, 78.0]
	var hoop_r := 0.262
	var hoop_y := 0.295
	for idx in range(hoop_angles_deg.size() - 1):
		var a0 := deg_to_rad(hoop_angles_deg[idx])
		var a1 := deg_to_rad(hoop_angles_deg[idx + 1])
		var p0 := Vector3(sin(a0) * hoop_r, hoop_y, cos(a0) * hoop_r)
		var p1 := Vector3(sin(a1) * hoop_r, hoop_y, cos(a1) * hoop_r)
		_add_oriented_bar(parent, "HoopSeg_%d" % idx, p0, p1, 0.026, 0.032, wood_mat)
		if idx > 0:
			_add_sphere(parent, "HoopJoint_%d" % idx, 0.019, p0, brass_mat, 10, 8)

	# Brass elbow caps at armrest front ends (±78 deg)
	for side_deg in [-78.0, 78.0]:
		var ea := deg_to_rad(side_deg)
		var ep := Vector3(sin(ea) * hoop_r, hoop_y, cos(ea) * hoop_r)
		_add_sphere(parent, "ArmCap_%d" % int(side_deg), 0.020, ep, brass_mat, 12, 8)

	# 2. Upper curved crest rail (local y = 0.415 -> world y = 0.837)
	var crest_angles_deg: Array[float] = [-48.0, -24.0, 0.0, 24.0, 48.0]
	var crest_r := 0.285
	var crest_y := 0.56
	for idx in range(crest_angles_deg.size() - 1):
		var a0 := deg_to_rad(crest_angles_deg[idx])
		var a1 := deg_to_rad(crest_angles_deg[idx + 1])
		var p0 := Vector3(sin(a0) * crest_r, crest_y, cos(a0) * crest_r)
		var p1 := Vector3(sin(a1) * crest_r, crest_y, cos(a1) * crest_r)
		_add_oriented_bar(parent, "CrestSeg_%d" % idx, p0, p1, 0.024, 0.044, wood_mat)
		if idx > 0:
			_add_sphere(parent, "CrestJoint_%d" % idx, 0.023, p0, brass_mat, 10, 8)

	# Brass crest corner finials
	for side_deg in [-48.0, 48.0]:
		var ca := deg_to_rad(side_deg)
		var cp := Vector3(sin(ca) * crest_r, crest_y, cos(ca) * crest_r)
		_add_sphere(parent, "CrestFinial_%d" % int(side_deg), 0.024, cp, brass_mat, 12, 8)

	# 3. Five turned vertical backrest spindles (connecting seat rim up through hoop to crest)
	var spindle_angles_deg: Array[float] = [-46.0, -23.0, 0.0, 23.0, 46.0]
	for i in range(spindle_angles_deg.size()):
		var a := deg_to_rad(spindle_angles_deg[i])
		var p_bot := Vector3(sin(a) * 0.242, 0.050, cos(a) * 0.242)
		var p_top := Vector3(sin(a) * crest_r, crest_y - 0.008, cos(a) * crest_r)
		_add_oriented_cylinder(parent, "BackSpindle_%d" % i, p_bot, p_top, 0.010, wood_mat, 10)
		_add_cylinder(parent, "SpindleFerrule_%d" % i, 0.014, 0.014, 0.014, Vector3(p_bot.x, 0.062, p_bot.z), brass_mat, 10)

	# 4. Two front armrest support posts (±78 deg)
	for side_deg in [-78.0, 78.0]:
		var a := deg_to_rad(side_deg)
		var p_bot := Vector3(sin(a) * 0.248, 0.050, cos(a) * 0.248)
		var p_top := Vector3(sin(a) * hoop_r, hoop_y - 0.012, cos(a) * hoop_r)
		var tag := "R" if side_deg > 0.0 else "L"
		_add_oriented_cylinder(parent, "ArmPost_%s" % tag, p_bot, p_top, 0.012, wood_mat, 10)
		_add_cylinder(parent, "ArmFerruleBot_%s" % tag, 0.016, 0.016, 0.016, Vector3(p_bot.x, 0.063, p_bot.z), brass_mat, 10)


func _sync_interactable() -> void:
	if not is_instance_valid(_interactable):
		_interactable = get_node_or_null("Interactable")
	if not is_instance_valid(_interactable):
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var sit_verb := resolve_sit_verb()
	var carry_verb := resolve_carry_verb()

	var height_delta := seat_height - DEFAULT_SEAT_HEIGHT
	_interactable.set("interactable_id", "swivel_chair_%d" % get_instance_id())
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", sit_verb)
	_interactable.set("verb_en", sit_verb)
	_interactable.set("action_id", get_sit_action_id())
	_interactable.set("anchor_offset", Vector3(0.0, BACKREST_TOP_HEIGHT + height_delta + 0.08, 0.0))
	_interactable.set("enabled", not _carried and not _occupied)

	# Dual hotspots so player can either Sit & Scoot or Carry Two-Handed
	var sit_hs := _ensure_hotspot(_interactable, "SitHotspot")
	sit_hs.set("hotspot_id", "sit_%d" % get_instance_id())
	sit_hs.set("part_zh", "坐上转椅")
	sit_hs.set("part_en", "Seat (Sit & Scoot)")
	sit_hs.set("verb_zh", sit_verb)
	sit_hs.set("verb_en", sit_verb)
	sit_hs.set("action_id", get_sit_action_id())
	sit_hs.set("enabled", not _carried and not _occupied)
	sit_hs.position = Vector3(0.0, seat_height + 0.12, 0.0)

	var carry_hs := _ensure_hotspot(_interactable, "CarryHotspot")
	carry_hs.set("hotspot_id", "carry_%d" % get_instance_id())
	carry_hs.set("part_zh", "搬起转椅")
	carry_hs.set("part_en", "Chair Frame (Step-Stool)")
	carry_hs.set("verb_zh", carry_verb)
	carry_hs.set("verb_en", carry_verb)
	carry_hs.set("action_id", get_carry_action_id())
	carry_hs.set("enabled", not _carried and not _occupied)
	carry_hs.position = Vector3(0.0, BACKREST_TOP_HEIGHT + height_delta + 0.04, 0.0)


func _ensure_hotspot(parent: Node, node_name: String) -> Node3D:
	var hs := parent.get_node_or_null(node_name) as Node3D
	if hs == null:
		hs = ACADEMY_HOTSPOT_SCRIPT.new() as Node3D
		hs.name = node_name
		parent.add_child(hs)
	return hs


func _resolve_localized_text(key: String, fallback: String) -> String:
	if key.is_empty():
		return fallback
	var translated: String = tr(key)
	if translated == key:
		translated = preload("res://framework/ui/R18n.gd").t(key)
	if translated.is_empty() or translated == key:
		return fallback if key.begins_with("[ID:") else key
	return translated


# ── Static Mesh Builder Helpers (Zero Z-Fighting, `whitebox_preserve`) ───────

static func _make_mat(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


static func _add_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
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


static func _add_cylinder(
	parent: Node,
	node_name: String,
	top_r: float,
	bot_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segments: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = segments
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_torus(
	parent: Node,
	node_name: String,
	inner_r: float,
	outer_r: float,
	pos: Vector3,
	mat: Material,
	rings: int = 24,
	ring_segments: int = 10
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = rings
	tm.ring_segments = ring_segments
	mi.mesh = tm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node,
	node_name: String,
	radius: float,
	pos: Vector3,
	mat: Material,
	segments: int = 12,
	rings: int = 8
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segments
	sm.rings = rings
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_oriented_bar(
	parent: Node,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	height: float,
	mat: Material
) -> MeshInstance3D:
	var diff := p1 - p0
	var length := diff.length()
	var mi := _add_box(parent, node_name, Vector3(width, height, maxf(length - 0.004, 0.01)), (p0 + p1) * 0.5, mat)
	if length > 0.0001:
		var z_axis := diff / length
		var up := Vector3.UP if absf(z_axis.y) < 0.99 else Vector3.RIGHT
		var x_axis := up.cross(z_axis).normalized()
		var y_axis := z_axis.cross(x_axis).normalized()
		mi.basis = Basis(x_axis, y_axis, z_axis)
	return mi


static func _add_oriented_cylinder(
	parent: Node,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	radius: float,
	mat: Material,
	segments: int = 10
) -> MeshInstance3D:
	var diff := p1 - p0
	var length := diff.length()
	var mi := _add_cylinder(parent, node_name, radius, radius, length, (p0 + p1) * 0.5, mat, segments)
	if length > 0.0001:
		var y_axis := diff / length
		var ref := Vector3.RIGHT if absf(y_axis.x) < 0.9 else Vector3.FORWARD
		var z_axis := ref.cross(y_axis).normalized()
		var x_axis := y_axis.cross(z_axis).normalized()
		mi.basis = Basis(x_axis, y_axis, z_axis)
	return mi
