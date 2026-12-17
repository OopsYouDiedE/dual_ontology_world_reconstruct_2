@tool
class_name RollingBarrelProp
extends RigidBody3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s HK-Chongqing dock/warehouse iron-hooped oak rolling barrel prop.
## Physical dimensions: diameter 0.64m (radius 0.32m), height 0.90m (half-height 0.45m).
## Dual-state physics:
##   - UPRIGHT: high-friction stable vertical cylinder (0.90m stepping platform, pushable, tippable).
##   - HORIZONTAL: smooth single-axis rolling cylinder, mountable for acrobatic single-axis barrel
##     riding (compatible with ShoulderPlayer3D's rideable_ball interface) and downhill ramp rolling.
## Rounds 2-8 upgrades:
##   - Slope-aware surface-normal placement & clearance probes (`can_stand_up()`, `can_tip_over()`,
##     `has_occupant_on_top()`) preventing ceiling/wall clips, player trapping, and rug-pull tipping.
##   - Smooth 0.18s cubic-out visual transition with re-entrant Tween & `_exit_tree()` lifecycle cleanup.
##   - Cross-prop emergence: `get_prop_kind()`, `get_effective_weight_kg()`, `on_thrown_prop_impact()`,
##     `is_volatile_impact()`, and `volatile_shock` signal for powder keg chains.
##   - Diegetic variant feedback (water slosh counter-rocking, hollow wood resonance, powder brass-bung
##     warning glint/tremor) & zero-allocation `get_interaction_telemetry()` / `get_rolling_audio_params()`.

signal state_changed(new_state: int, previous_state: int)
signal impact_detected(impact_speed: float, collider: Object)
signal volatile_shock(impact_speed: float, source: Object, impact_point: Vector3)

enum BarrelState {
	UPRIGHT = 0,
	HORIZONTAL = 1,
}

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const Calc := preload("res://framework/physics/PhysicsCalculator.gd")
const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")

const PROP_KIND: StringName = &"rolling_barrel"
const DEFAULT_COLLISION_LAYER: int = 4
const DEFAULT_COLLISION_MASK: int = 5
const PLAYER_COLLISION_LAYER_BIT: int = 2
const STAND_CLEARANCE_MASK: int = DEFAULT_COLLISION_MASK | PLAYER_COLLISION_LAYER_BIT
const OCCUPANT_CHECK_MASK: int = PLAYER_COLLISION_LAYER_BIT | DEFAULT_COLLISION_LAYER

const BARREL_DIAMETER: float = 0.64
const BARREL_RADIUS: float = 0.32
const BARREL_HEIGHT: float = 0.90
const BARREL_HALF_HEIGHT: float = 0.45

# Upright clearance probe dimensions (lifted 0.05m above floor to avoid false floor contact,
# reaches full 0.90m top height and 0.305m side radius to catch low ceilings, walls, and players)
const STAND_CLEARANCE_RADIUS: float = BARREL_RADIUS - 0.015
const STAND_CLEARANCE_HEIGHT: float = BARREL_HEIGHT - 0.05
const STAND_CLEARANCE_BOTTOM_LIFT: float = 0.05
const OCCUPANT_PROBE_RADIUS: float = BARREL_RADIUS - 0.02
const OCCUPANT_PROBE_HEIGHT: float = 0.26
const MAX_SLOPE_UPRIGHT_LIFT: float = 0.22
const MIN_FLOOR_NORMAL_Y: float = 0.55

# Smooth visual transition duration for tip_over / stand_up
const STATE_TRANSITION_DURATION: float = 0.21

# Variant presets: mass, visuals, differentiated ride/push/impact tuning, and acoustic profile
const VARIANT_PRESETS: Dictionary = {
	"empty": {
		"mass": 14.0,
		"oak_body": Color(0.46, 0.31, 0.18, 1.0),
		"oak_lid": Color(0.54, 0.38, 0.23, 1.0),
		"oak_trim": Color(0.35, 0.22, 0.12, 1.0),
		"oak_roughness": 0.80,
		"hoop_color": Color(0.18, 0.19, 0.21, 1.0),
		"bung_color": Color(0.70, 0.54, 0.26, 1.0),
		"hazard_bands": false,
		"audio_material": "hollow_wood",
		"pitch_base": 1.12,
		"impact_threshold": 2.8,
		"volatile_threshold": INF,
		"upright_push_speed": 1.65,
		"upright_push_accel": 9.0,
		"horiz_push_speed": 2.45,
		"horiz_push_accel": 12.5,
		"ride_max_speed": 4.55,
		"ride_sprint_speed": 5.85,
		"ride_accel": 10.5,
		"ride_brake": 15.0,
		"ride_turn_accel": 18.0,
		"ride_coast_damp": 1.25,
		"ride_max_yaw_rate": 1.55,
		"ride_mount_time": 0.22,
		"ride_pedal_anim_scale": 1.32,
	},
	"water": {
		"mass": 45.0,
		"oak_body": Color(0.26, 0.17, 0.10, 1.0),
		"oak_lid": Color(0.32, 0.21, 0.13, 1.0),
		"oak_trim": Color(0.20, 0.12, 0.07, 1.0),
		"oak_roughness": 0.56,
		"hoop_color": Color(0.14, 0.16, 0.19, 1.0),
		"bung_color": Color(0.48, 0.40, 0.26, 1.0),
		"hazard_bands": false,
		"audio_material": "water_slosh",
		"pitch_base": 0.78,
		"impact_threshold": 2.3,
		"volatile_threshold": INF,
		"upright_push_speed": 0.95,
		"upright_push_accel": 5.0,
		"horiz_push_speed": 1.75,
		"horiz_push_accel": 7.2,
		"ride_max_speed": 3.85,
		"ride_sprint_speed": 4.95,
		"ride_accel": 6.4,
		"ride_brake": 9.5,
		"ride_turn_accel": 12.0,
		"ride_coast_damp": 0.62,
		"ride_max_yaw_rate": 1.05,
		"ride_mount_time": 0.28,
		"ride_pedal_anim_scale": 1.12,
	},
	"powder": {
		"mass": 28.0,
		"oak_body": Color(0.36, 0.23, 0.13, 1.0),
		"oak_lid": Color(0.45, 0.30, 0.17, 1.0),
		"oak_trim": Color(0.28, 0.17, 0.09, 1.0),
		"oak_roughness": 0.76,
		"hoop_color": Color(0.16, 0.17, 0.19, 1.0),
		"bung_color": Color(0.78, 0.58, 0.22, 1.0),
		"hazard_bands": true,
		"audio_material": "powder_keg",
		"pitch_base": 0.95,
		"impact_threshold": 1.9,
		"volatile_threshold": 2.1,
		"upright_push_speed": 1.25,
		"upright_push_accel": 6.8,
		"horiz_push_speed": 2.10,
		"horiz_push_accel": 10.0,
		"ride_max_speed": 4.20,
		"ride_sprint_speed": 5.40,
		"ride_accel": 8.8,
		"ride_brake": 13.5,
		"ride_turn_accel": 16.0,
		"ride_coast_damp": 1.05,
		"ride_max_yaw_rate": 1.35,
		"ride_mount_time": 0.24,
		"ride_pedal_anim_scale": 1.25,
	},
}

# Upright physics (high-grip 0.90m stepping platform, zero micro-drift)
const UPRIGHT_FRICTION: float = 0.92
const UPRIGHT_BOUNCE: float = 0.0
const UPRIGHT_LINEAR_DAMP: float = 4.2
const UPRIGHT_ANGULAR_DAMP: float = 8.0
const UPRIGHT_ANTI_CREEP_SPEED: float = 0.08
const UPRIGHT_ANTI_CREEP_DAMP: float = 16.0

# Horizontal rolling physics (smooth single-axis roll + downhill momentum)
const HORIZONTAL_FRICTION: float = 0.62
const HORIZONTAL_BOUNCE: float = 0.06
const HORIZONTAL_LINEAR_DAMP: float = 0.22
const HORIZONTAL_ANGULAR_DAMP: float = 0.28
const HORIZONTAL_LEVEL_STIFFNESS: float = 18.0
const HORIZONTAL_WOBBLE_DAMP: float = 10.0
const HORIZONTAL_LATERAL_DAMP: float = 4.5
const HORIZONTAL_CRR_STATIC: float = 0.088
const HORIZONTAL_CRR_KINETIC: float = 0.044
const HORIZONTAL_STRIBECK_VEL: float = 0.22
const HORIZONTAL_SETTLE_SPEED: float = 0.045
const HORIZONTAL_SETTLE_OMEGA: float = 0.16
const HORIZONTAL_SETTLE_DAMP: float = 14.0

# Shared riding & diegetic constants
const RIDE_YAW_DEADZONE: float = 0.04
const RIDE_LATERAL_LOCK_RATE: float = 18.0
const WATER_SLOSH_FREQ: float = 5.2
const WATER_SLOSH_DECAY: float = 1.8
const HOLLOW_RESONANCE_DECAY: float = 3.5
const POWDER_TREMOR_DURATION: float = 0.65
const HAPTIC_DECAY_RATE: float = 6.0

const TIP_ROLL_SPEED: float = 0.85
const IMPACT_COOLDOWN_SEC: float = 0.25
const MAX_IMPACT_SPEED: float = 35.0
const MAX_SIM_STEP: float = 0.05
const MAX_PEDAL_DELTA: float = 0.10

@export var initial_state: BarrelState = BarrelState.UPRIGHT:
	set(value):
		var normalized: BarrelState = BarrelState.HORIZONTAL if int(value) == int(BarrelState.HORIZONTAL) else BarrelState.UPRIGHT
		if initial_state == normalized and _built:
			return
		initial_state = normalized
		if is_node_ready():
			_apply_barrel_state(initial_state, Vector3.ZERO, false, false)

@export_enum("empty", "water", "powder") var barrel_variant: String = "empty":
	set(value):
		var normalized := value if VARIANT_PRESETS.has(value) else "empty"
		if barrel_variant == normalized and _built:
			return
		barrel_variant = normalized
		if barrel_variant != "powder":
			_powder_tremor_timer = 0.0
			_powder_tremor_intensity = 0.0
		if barrel_variant != "water":
			_water_slosh_energy = 0.0
			_water_slosh_angle = 0.0
			_water_slosh_vel = 0.0
		if barrel_variant != "empty":
			_hollow_resonance_energy = 0.0
		var cfg := get_variant_config()
		barrel_mass = float(cfg.get("mass", 14.0))
		impact_speed_threshold = float(cfg.get("impact_threshold", 2.6))
		if is_node_ready():
			_refresh_cached_profiles()
			_apply_physics_for_state(_barrel_state)
			_apply_variant_visuals()
			_sync_interactable()

@export_range(5.0, 120.0, 1.0) var barrel_mass: float = 14.0:
	set(value):
		if not is_finite(value):
			return
		barrel_mass = clampf(value, 1.0, 500.0)
		if is_node_ready():
			mass = barrel_mass
			_refresh_cached_profiles()

@export var impact_speed_threshold: float = 2.8

@export var title_key: String = "[ID:prop_rolling_barrel_title]":
	set(value):
		title_key = value
		if is_node_ready():
			_sync_interactable()

@export var tip_verb_key: String = "[ID:prop_rolling_barrel_tip]":
	set(value):
		tip_verb_key = value
		if is_node_ready():
			_sync_interactable()

@export var stand_verb_key: String = "[ID:prop_rolling_barrel_stand]":
	set(value):
		stand_verb_key = value
		if is_node_ready():
			_sync_interactable()

var _built: bool = false
var _barrel_state: BarrelState = BarrelState.UPRIGHT
var _visual_root: Node3D = null
var _collision_shape: CollisionShape3D = null
var _interactable: Node = null
var _state_tween: Tween = null

# Cached visual materials & variant-toggled nodes (zero node churn on rapid variant switches)
var _oak_body_mat: StandardMaterial3D = null
var _oak_lid_mat: StandardMaterial3D = null
var _oak_trim_mat: StandardMaterial3D = null
var _iron_hoop_mat: StandardMaterial3D = null
var _iron_rivet_mat: StandardMaterial3D = null
var _brass_bung_mat: StandardMaterial3D = null
var _hazard_band_upper: MeshInstance3D = null
var _hazard_band_lower: MeshInstance3D = null
var _bung_mesh_inst: MeshInstance3D = null

# Cached physics & zero-allocation query/telemetry buffers (Rounds 5-8)
var _physics_mat: PhysicsMaterial = PhysicsMaterial.new()
var _ride_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ride_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _stand_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _stand_probe_shape: CylinderShape3D = CylinderShape3D.new()
var _occupant_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _occupant_probe_shape: CylinderShape3D = CylinderShape3D.new()
var _self_exclude_rids: Array[RID] = []
var _ride_profile_cache: Dictionary = {}
var _push_profile_cache: Dictionary = {}
var _audio_params_cache: Dictionary = {
	"active": false,
	"variant": "empty",
	"audio_material": "hollow_wood",
	"spin_speed": 0.0,
	"linear_speed": 0.0,
	"normalized_speed": 0.0,
	"volume_db": -40.0,
	"pitch_scale": 0.84,
	"hoop_clatter": 0.0,
	"grounded": false,
	"state": 0,
}
var _interaction_telemetry_cache: Dictionary = {
	"kind": PROP_KIND,
	"active": false,
	"intensity": 0.0,
	"speed": 0.0,
	"audio": {},
	"haptic_impulse": 0.0,
	"water_slosh": 0.0,
	"hollow_resonance": 0.0,
	"powder_tremor": 0.0,
	"variant": "empty",
	"state": 0,
}

var _prev_linear_velocity: Vector3 = Vector3.ZERO
var _impact_cooldown: float = 0.0
var _pedal_active_timer: float = 0.0
var _last_haptic_impulse: float = 0.0
var _phys_profile: ObjectProfile = null
var _roll_inertia_cache: float = 1.2
var _roll_cadence_state: Dictionary = {"dist": 0.0}
var _water_slosh_phase: float = 0.0
var _water_slosh_energy: float = 0.0
var _water_slosh_angle: float = 0.0
var _water_slosh_vel: float = 0.0
var _hollow_resonance_energy: float = 0.0
var _powder_tremor_timer: float = 0.0
var _powder_tremor_intensity: float = 0.0


func _enter_tree() -> void:
	if not is_in_group(&"pushable"):
		add_to_group(&"pushable")


func _exit_tree() -> void:
	if is_instance_valid(_state_tween):
		_state_tween.kill()
		_state_tween = null


const SurfaceImpact := preload("res://framework/interaction/SurfaceImpact.gd")
var _surface_impact := SurfaceImpact.new()


func _ready() -> void:
	set_meta(&"whitebox_preserve", true)
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	collision_layer = DEFAULT_COLLISION_LAYER
	collision_mask = DEFAULT_COLLISION_MASK
	physics_material_override = _physics_mat

	_self_exclude_rids.clear()
	_self_exclude_rids.append(get_rid())
	_ride_ray_query.collision_mask = DEFAULT_COLLISION_MASK
	_ride_ray_query.exclude = _self_exclude_rids

	_stand_probe_shape.radius = STAND_CLEARANCE_RADIUS
	_stand_probe_shape.height = STAND_CLEARANCE_HEIGHT
	_stand_query.shape = _stand_probe_shape
	_stand_query.collision_mask = STAND_CLEARANCE_MASK
	_stand_query.exclude = _self_exclude_rids

	_occupant_probe_shape.radius = OCCUPANT_PROBE_RADIUS
	_occupant_probe_shape.height = OCCUPANT_PROBE_HEIGHT
	_occupant_query.shape = _occupant_probe_shape
	_occupant_query.collision_mask = OCCUPANT_CHECK_MASK
	_occupant_query.exclude = _self_exclude_rids

	_interaction_telemetry_cache["audio"] = _audio_params_cache

	_init_physical_profile()
	var cfg := get_variant_config()
	barrel_mass = float(cfg.get("mass", 14.0))
	impact_speed_threshold = float(cfg.get("impact_threshold", 2.6))
	_rebuild_barrel()
	_apply_barrel_state(initial_state, Vector3.ZERO, false, false)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not Engine.is_editor_hint() and not freeze:
		_surface_impact.observe(self, state)
	# Zero-overhead early exit when editor, frozen, invalid step, or sleeping with no active diegetic decay
	if Engine.is_editor_hint() or freeze:
		return
	if not is_finite(state.step) or state.step <= 0.0:
		return
	var step := clampf(state.step, 0.0001, MAX_SIM_STEP)
	var has_diegetic := (
		_last_haptic_impulse > 0.001
		or _water_slosh_energy > 0.005
		or _hollow_resonance_energy > 0.005
		or _powder_tremor_timer > 0.0
	)
	if state.sleeping and not has_diegetic:
		return

	if _impact_cooldown > 0.0:
		_impact_cooldown = maxf(0.0, _impact_cooldown - step)
	if _pedal_active_timer > 0.0:
		_pedal_active_timer = maxf(0.0, _pedal_active_timer - step)
	if has_diegetic:
		_tick_diegetic_feedback(state, step)

	if state.sleeping:
		return

	if _barrel_state == BarrelState.HORIZONTAL:
		_stabilize_horizontal_roll(state, step)
		_check_horizontal_impacts(state)
		_tick_roll_cadence_feedback(state, step)
	elif state.get_contact_count() > 0:
		# Upright anti-creep stabilization so the 0.90m stepping platform never drifts underfoot
		var v := state.linear_velocity
		var horiz_sq := v.x * v.x + v.z * v.z
		if horiz_sq > 1e-6 and horiz_sq < UPRIGHT_ANTI_CREEP_SPEED * UPRIGHT_ANTI_CREEP_SPEED:
			var damp := exp(-UPRIGHT_ANTI_CREEP_DAMP * step)
			state.linear_velocity = Vector3(v.x * damp, v.y, v.z * damp)

	_prev_linear_velocity = state.linear_velocity


func get_prop_kind() -> StringName:
	return PROP_KIND


func get_effective_weight_kg() -> float:
	return barrel_mass


func get_roll_inertia() -> float:
	## Rotational inertia around the barrel's rolling symmetry axis (I = k * m * r^2) via PhysicsCalculator.
	return Calc.compute_barrel_inertia(barrel_mass, BARREL_RADIUS, StringName(barrel_variant))


func get_effective_roll_mass() -> float:
	## Combined translational + rotational effective mass m_eff = m + I / r^2.
	var I_roll := get_roll_inertia()
	return maxf(barrel_mass + I_roll / (BARREL_RADIUS * BARREL_RADIUS), 0.1)


func apply_roll_torque(push_dir: Vector3, torque_nm: float, delta: float) -> void:
	## Physically grounded torque-driven rolling around the barrel's single symmetry axis,
	## synced to no-slip linear speed and Stribeck static-to-kinetic rolling resistance.
	if _barrel_state != BarrelState.HORIZONTAL or freeze:
		return
	if not push_dir.is_finite() or not is_finite(torque_nm) or not is_finite(delta) or delta <= 0.0:
		return
	var dt := minf(delta, MAX_SIM_STEP)
	var roll_fwd := get_roll_forward()
	var axle := get_barrel_axle()
	var dir_h := Vector3(push_dir.x, 0.0, push_dir.z)
	if dir_h.length_squared() < 0.0001:
		return
	var align := dir_h.normalized().dot(roll_fwd)
	if absf(align) < 0.05:
		return
	var r := BARREL_RADIUS
	var v_roll := Vector3(linear_velocity.x, 0.0, linear_velocity.z).dot(roll_fwd)
	var mu_eff := Calc.compute_stribeck_friction_coeff(v_roll, HORIZONTAL_CRR_STATIC, HORIZONTAL_CRR_KINETIC, HORIZONTAL_STRIBECK_VEL)
	var resist_torque := barrel_mass * Calc.DEFAULT_GRAVITY * mu_eff * r
	var applied_tau := torque_nm * align
	var net_tau := applied_tau - signf(applied_tau) * minf(absf(applied_tau), resist_torque * 0.65)
	var eff_inertia := get_roll_inertia() + barrel_mass * r * r
	var alpha := clampf(net_tau / maxf(eff_inertia, 0.05), -45.0, 45.0)
	var next_omega := clampf(angular_velocity.dot(axle) + alpha * dt, -35.0, 35.0)
	var next_v_roll := next_omega * r
	var v_lat := Vector3(linear_velocity.x, 0.0, linear_velocity.z).dot(axle)
	var next_h := roll_fwd * next_v_roll + axle * (v_lat * exp(-HORIZONTAL_LATERAL_DAMP * dt))
	sleeping = false
	linear_velocity = Vector3(next_h.x, linear_velocity.y, next_h.z)
	angular_velocity = axle * next_omega + Vector3.UP * angular_velocity.y


func get_variant_config() -> Dictionary:
	return VARIANT_PRESETS.get(barrel_variant, VARIANT_PRESETS["empty"]) as Dictionary


func get_barrel_state() -> BarrelState:
	return _barrel_state


func is_upright() -> bool:
	return _barrel_state == BarrelState.UPRIGHT


func is_horizontal() -> bool:
	return _barrel_state == BarrelState.HORIZONTAL


func is_transitioning_visual() -> bool:
	return is_instance_valid(_state_tween) and _state_tween.is_running()


func get_radius() -> float:
	return BARREL_RADIUS


func get_diameter() -> float:
	return BARREL_DIAMETER


func get_height() -> float:
	return BARREL_HEIGHT


func get_half_height() -> float:
	return BARREL_HALF_HEIGHT


func is_rideable() -> bool:
	return _barrel_state == BarrelState.HORIZONTAL and not freeze


func is_volatile_impact(speed: float) -> bool:
	if barrel_variant != "powder" or not is_finite(speed):
		return false
	var thresh := float(get_variant_config().get("volatile_threshold", 2.1))
	return speed >= thresh


func get_barrel_axle() -> Vector3:
	# Cylinder symmetry axis is local +Y. In HORIZONTAL state it lies in the XZ plane.
	var raw := global_basis.y if is_inside_tree() else transform.basis.y
	var horiz := Vector3(raw.x, 0.0, raw.z)
	if horiz.length_squared() > 0.0001:
		return horiz.normalized()
	var fallback := global_basis.x if is_inside_tree() else transform.basis.x
	var fb_horiz := Vector3(fallback.x, 0.0, fallback.z)
	if fb_horiz.length_squared() > 0.0001:
		return fb_horiz.normalized()
	return Vector3.RIGHT


func get_roll_forward() -> Vector3:
	# Right-handed single-axis roll direction perpendicular to the horizontal axle:
	# Vector3.UP.cross(roll_fwd) == axle, so rolling at +v_roll along roll_fwd produces
	# no-slip angular velocity omega = (v_roll / radius) * axle.
	var axle := get_barrel_axle()
	var fwd := axle.cross(Vector3.UP)
	if fwd.length_squared() > 0.0001:
		return fwd.normalized()
	return Vector3.FORWARD


func get_push_profile() -> Dictionary:
	if _push_profile_cache.is_empty():
		_refresh_cached_profiles()
	return _push_profile_cache


func get_ride_profile() -> Dictionary:
	if _barrel_state != BarrelState.HORIZONTAL:
		return {}
	if _ride_profile_cache.is_empty():
		_refresh_cached_profiles()
	return _ride_profile_cache


func get_rolling_audio_params() -> Dictionary:
	var cfg := get_variant_config()
	var pitch_base := float(cfg.get("pitch_base", 1.0))
	var audio_mat := str(cfg.get("audio_material", "hollow_wood"))

	# Fast zero-raycast path when upright, frozen, or sleeping
	if _barrel_state != BarrelState.HORIZONTAL or freeze or sleeping:
		_audio_params_cache["active"] = false
		_audio_params_cache["variant"] = barrel_variant
		_audio_params_cache["audio_material"] = audio_mat
		_audio_params_cache["spin_speed"] = 0.0
		_audio_params_cache["linear_speed"] = 0.0
		_audio_params_cache["normalized_speed"] = 0.0
		_audio_params_cache["volume_db"] = -40.0
		_audio_params_cache["pitch_scale"] = pitch_base * 0.75
		_audio_params_cache["hoop_clatter"] = 0.0
		_audio_params_cache["grounded"] = false
		_audio_params_cache["state"] = int(_barrel_state)
		return _audio_params_cache

	var axle := get_barrel_axle()
	var spin_speed := absf(angular_velocity.dot(axle))
	var lin_speed := Vector2(linear_velocity.x, linear_velocity.z).length()
	var grounded := is_grounded_for_ride()
	var active := grounded and spin_speed > 0.15
	var max_sprint := maxf(float(cfg.get("ride_sprint_speed", 5.4)), 0.1)
	var max_ride := maxf(float(cfg.get("ride_max_speed", 4.2)), 0.1)
	var norm_speed := clampf(lin_speed / max_sprint, 0.0, 1.5)
	var volume_db := -40.0
	if active:
		var gain := clampf(spin_speed / (max_ride / BARREL_RADIUS), 0.0, 1.0)
		volume_db = lerpf(-26.0, 0.0, sqrt(gain))
	var pitch_scale := pitch_base * clampf(0.75 + 0.45 * norm_speed, 0.65, 1.45)
	var hoop_clatter := clampf(norm_speed * 0.85, 0.0, 1.0) if active else 0.0

	_audio_params_cache["active"] = active
	_audio_params_cache["variant"] = barrel_variant
	_audio_params_cache["audio_material"] = audio_mat
	_audio_params_cache["spin_speed"] = spin_speed
	_audio_params_cache["linear_speed"] = lin_speed
	_audio_params_cache["normalized_speed"] = norm_speed
	_audio_params_cache["volume_db"] = volume_db
	_audio_params_cache["pitch_scale"] = pitch_scale
	_audio_params_cache["hoop_clatter"] = hoop_clatter
	_audio_params_cache["grounded"] = grounded
	_audio_params_cache["state"] = int(_barrel_state)
	return _audio_params_cache


func get_interaction_telemetry() -> Dictionary:
	var audio := get_rolling_audio_params()
	var lin_speed := float(audio["linear_speed"])
	var roll_intensity := clampf(float(audio["normalized_speed"]), 0.0, 1.0) if bool(audio["active"]) else 0.0
	var powder_tremor := _powder_tremor_intensity if _powder_tremor_timer > 0.0 else 0.0
	var intensity := maxf(
		maxf(roll_intensity, _water_slosh_energy),
		maxf(_hollow_resonance_energy, maxf(powder_tremor, _last_haptic_impulse))
	)
	var active := (
		bool(audio["active"])
		or is_transitioning_visual()
		or _water_slosh_energy > 0.02
		or _hollow_resonance_energy > 0.02
		or _powder_tremor_timer > 0.0
		or _last_haptic_impulse > 0.02
	)
	_interaction_telemetry_cache["kind"] = PROP_KIND
	_interaction_telemetry_cache["active"] = active
	_interaction_telemetry_cache["intensity"] = clampf(intensity, 0.0, 1.0)
	_interaction_telemetry_cache["speed"] = lin_speed
	_interaction_telemetry_cache["audio"] = audio
	_interaction_telemetry_cache["haptic_impulse"] = _last_haptic_impulse
	_interaction_telemetry_cache["water_slosh"] = _water_slosh_energy
	_interaction_telemetry_cache["hollow_resonance"] = _hollow_resonance_energy
	_interaction_telemetry_cache["powder_tremor"] = powder_tremor
	_interaction_telemetry_cache["variant"] = barrel_variant
	_interaction_telemetry_cache["state"] = int(_barrel_state)
	return _interaction_telemetry_cache


func is_grounded_for_ride() -> bool:
	var probe_dist := (BARREL_RADIUS if _barrel_state == BarrelState.HORIZONTAL else BARREL_HALF_HEIGHT) + 0.08
	return _probe_support_surface(probe_dist)


func has_occupant_on_top() -> bool:
	if not is_inside_tree():
		return false
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var top_offset := (BARREL_HALF_HEIGHT if _barrel_state == BarrelState.UPRIGHT else BARREL_RADIUS) + OCCUPANT_PROBE_HEIGHT * 0.5 + 0.02
	var probe_pos := global_position + Vector3.UP * top_offset
	_occupant_query.transform = Transform3D(Basis.IDENTITY, probe_pos)
	return not world.direct_space_state.intersect_shape(_occupant_query, 1).is_empty()


func can_tip_over() -> bool:
	if freeze or _barrel_state == BarrelState.HORIZONTAL:
		return false
	# Never pull the 0.90m stepping platform out from under a standing player or stacked prop
	if has_occupant_on_top():
		return false
	return true


func can_stand_up() -> bool:
	if freeze:
		return false
	if _barrel_state == BarrelState.UPRIGHT:
		return true
	if not is_inside_tree():
		return true
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return true

	# Account for sloped surfaces & check layers 1 (world), 2 (player), 4 (props)
	# so standing up can never clip low ceilings/walls or trap a riding/adjacent player
	var target_bottom_y := global_position.y - BARREL_RADIUS
	if _probe_support_surface(BARREL_RADIUS + 0.25) and _ride_ray_result.normal.y >= MIN_FLOOR_NORMAL_Y:
		var ny := clampf(_ride_ray_result.normal.y, MIN_FLOOR_NORMAL_Y, 1.0)
		var tan_theta := sqrt(maxf(0.0, 1.0 - ny * ny)) / ny
		var slope_lift := minf(BARREL_RADIUS * tan_theta, MAX_SLOPE_UPRIGHT_LIFT)
		target_bottom_y = _ride_ray_result.position.y + slope_lift

	var probe_center_y := target_bottom_y + STAND_CLEARANCE_BOTTOM_LIFT + STAND_CLEARANCE_HEIGHT * 0.5
	var probe_center := Vector3(global_position.x, probe_center_y, global_position.z)

	_stand_query.transform = Transform3D(Basis.IDENTITY, probe_center)
	return world.direct_space_state.intersect_shape(_stand_query, 1).is_empty()


func on_thrown_prop_impact(
	thrower: Node,
	thrown_body: Node3D,
	impact_velocity: Vector3,
	impact_point: Vector3,
	impact_mass: float
) -> void:
	if freeze:
		return
	if not impact_velocity.is_finite():
		return
	if not is_finite(impact_mass) or impact_mass <= 0.0:
		return
	var impact_speed := impact_velocity.length()
	if not is_finite(impact_speed) or impact_speed < 0.05:
		return
	var safe_vel := impact_velocity
	if impact_speed > MAX_IMPACT_SPEED:
		safe_vel = impact_velocity * (MAX_IMPACT_SPEED / impact_speed)
		impact_speed = MAX_IMPACT_SPEED
	var safe_point := impact_point if impact_point.is_finite() else (global_position if is_inside_tree() else position)
	var safe_mass := clampf(impact_mass, 0.05, 250.0)

	var horiz_vel := Vector3(safe_vel.x, 0.0, safe_vel.z)
	var mass_ratio := clampf(safe_mass / maxf(barrel_mass, 1.0), 0.08, 2.5)
	_last_haptic_impulse = maxf(_last_haptic_impulse, clampf(impact_speed * mass_ratio * 0.30, 0.08, 1.0))

	if _barrel_state == BarrelState.HORIZONTAL:
		sleeping = false
		var roll_fwd := get_roll_forward()
		var axle := get_barrel_axle()
		var inertia_scale := clampf(barrel_mass / get_effective_roll_mass(), 0.45, 0.85)
		var roll_push := clampf(horiz_vel.dot(roll_fwd) * mass_ratio * (0.65 + 0.55 * inertia_scale), -MAX_IMPACT_SPEED, MAX_IMPACT_SPEED)
		if absf(roll_push) > 0.05:
			apply_central_impulse(roll_fwd * roll_push * barrel_mass)
			angular_velocity += axle * (roll_push / BARREL_RADIUS) * 0.85
	else:
		sleeping = false
		if horiz_vel.length_squared() > 0.001:
			apply_central_impulse(horiz_vel * mass_ratio * 0.30 * barrel_mass)
			_play_upright_rock_impulse(horiz_vel, clampf(impact_speed * mass_ratio * 0.14, 0.03, 0.16))

	_trigger_variant_knock_feedback(impact_speed)
	_sync_physical_profile()
	FeelFeedback.impact(self, safe_point, impact_speed, _phys_profile, {
		"normal": -horiz_vel.normalized() if horiz_vel.length_squared() > 0.001 else Vector3.UP,
		"trauma_mult": 0.45,
		"punch_mult": 0.020,
		"cooldown_ms": 95,
	})

	if is_volatile_impact(impact_speed):
		var src: Object = thrown_body if is_instance_valid(thrown_body) else thrower
		volatile_shock.emit(impact_speed, src, safe_point)


func apply_pedal_drive(wish_dir: Vector3, sprinting: bool, delta: float) -> void:
	if not is_rideable() or not is_finite(delta) or delta <= 0.0:
		return
	var safe_delta := minf(delta, MAX_PEDAL_DELTA)
	var prof := get_ride_profile()
	if prof.is_empty():
		return

	sleeping = false
	_pedal_active_timer = 0.12

	var r := maxf(get_radius(), 0.05)
	var grounded := is_grounded_for_ride()
	var axle := get_barrel_axle()
	var roll_fwd := get_roll_forward()

	var v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var v_roll := v_horiz.dot(roll_fwd)
	var prev_v_roll := v_roll
	var v_lat := v_horiz.dot(axle)

	var safe_wish := wish_dir if wish_dir.is_finite() else Vector3.ZERO
	var wish_horiz := Vector3(safe_wish.x, 0.0, safe_wish.z)
	var yaw_rate := 0.0

	if wish_horiz.length_squared() > 0.0001:
		var w := wish_horiz.normalized()
		var target_max := float(prof["sprint_speed"]) if sprinting else float(prof["max_speed"])

		# 1. Single-axis forward/backward rolling along roll_fwd
		var wish_roll := w.dot(roll_fwd)
		var target_v_roll := wish_roll * target_max
		var braking := (v_roll * target_v_roll) < 0.0 or absf(target_v_roll) < absf(v_roll)
		var mu_eff := Calc.compute_stribeck_friction_coeff(v_roll, HORIZONTAL_CRR_STATIC, HORIZONTAL_CRR_KINETIC, HORIZONTAL_STRIBECK_VEL)
		var stiction_01 := clampf((mu_eff - HORIZONTAL_CRR_KINETIC) / maxf(HORIZONTAL_CRR_STATIC - HORIZONTAL_CRR_KINETIC, 0.001), 0.0, 1.0)
		var breakaway_mult := 1.0 if braking else lerpf(1.0, 0.72, stiction_01)
		var along_rate := (float(prof["brake"]) if braking else float(prof["accel"]) * breakaway_mult) * (1.0 if grounded else 0.35)
		v_roll = move_toward(v_roll, target_v_roll, along_rate * safe_delta)

		# 2. Slow, stable yaw steering toward the nearer roll-line direction (variant-scaled)
		var align_dir := roll_fwd if wish_roll >= 0.0 else -roll_fwd
		var cross_y := align_dir.cross(w).y
		var dot_a := clampf(align_dir.dot(w), -1.0, 1.0)
		var yaw_err := atan2(cross_y, dot_a)
		if absf(yaw_err) > RIDE_YAW_DEADZONE:
			var max_yaw := float(prof["max_yaw_rate"]) * (1.0 if grounded else 0.35)
			yaw_rate = clampf(yaw_err * 2.8, -max_yaw, max_yaw)
	else:
		var coast_damp := float(prof["coast_damp"]) * (1.0 if grounded else 0.15)
		v_roll *= exp(-coast_damp * safe_delta)
		if absf(v_roll) < 0.03:
			v_roll = 0.0

	# Excite subtle water slosh inertia when braking/accelerating a water barrel
	if barrel_variant == "water":
		var a_roll := (v_roll - prev_v_roll) / maxf(safe_delta, 0.001)
		var dv := absf(a_roll)
		if dv > 1.2:
			_water_slosh_energy = clampf(_water_slosh_energy + dv * 0.035 * safe_delta * 6.0, 0.0, 1.0)
			_water_slosh_vel = clampf(_water_slosh_vel - (a_roll / r) * safe_delta * 0.35, -6.0, 6.0)

	# 3. Apply controlled slow yaw steering directly to basis so cylindrical line-contact friction
	#    on dock planks never cancels out the player's intentional steering input
	if absf(yaw_rate) > 0.001 and is_inside_tree():
		var yaw_step := yaw_rate * safe_delta
		global_basis = (Basis(Vector3.UP, yaw_step) * global_basis).orthonormalized()
		axle = get_barrel_axle()
		roll_fwd = get_roll_forward()

	# 4. Strongly suppress sideways slip along the barrel axle
	var lat_lock := RIDE_LATERAL_LOCK_RATE * (1.0 if grounded else 0.25)
	v_lat = move_toward(v_lat, 0.0, lat_lock * safe_delta)

	var next_horiz := roll_fwd * v_roll + axle * v_lat
	linear_velocity = Vector3(next_horiz.x, linear_velocity.y, next_horiz.z)

	# 5. Exact single-axis no-slip angular velocity around axle + controlled yaw around UP
	if grounded:
		var omega_target := axle * (v_roll / r) + Vector3.UP * yaw_rate
		var k := 1.0 - exp(-20.0 * safe_delta)
		angular_velocity = angular_velocity.lerp(omega_target, k)


func tip_over(push_dir: Vector3 = Vector3.ZERO, force: bool = false) -> bool:
	if _barrel_state == BarrelState.HORIZONTAL:
		return false
	if not force and not can_tip_over():
		return false
	var safe_dir := push_dir if push_dir.is_finite() else Vector3.ZERO
	return _apply_barrel_state(BarrelState.HORIZONTAL, safe_dir, true, true)


func stand_up(force: bool = false) -> bool:
	if _barrel_state == BarrelState.UPRIGHT:
		return false
	if not force and not can_stand_up():
		return false
	return _apply_barrel_state(BarrelState.UPRIGHT, Vector3.ZERO, true, true)


func toggle_state(push_dir: Vector3 = Vector3.ZERO) -> bool:
	if _barrel_state == BarrelState.UPRIGHT:
		return tip_over(push_dir)
	return stand_up()


func apply_roll_impulse(push_dir: Vector3, speed: float = 2.4) -> void:
	if _barrel_state != BarrelState.HORIZONTAL or freeze:
		return
	if not push_dir.is_finite() or not is_finite(speed):
		return
	var clamped_speed := clampf(speed, -MAX_IMPACT_SPEED, MAX_IMPACT_SPEED)
	var roll_fwd := get_roll_forward()
	var axle := get_barrel_axle()
	var dir_horiz := Vector3(push_dir.x, 0.0, push_dir.z)
	var sign_dir := 1.0
	if dir_horiz.length_squared() > 0.0001:
		sign_dir = 1.0 if dir_horiz.dot(roll_fwd) >= 0.0 else -1.0
	var v_roll := sign_dir * clamped_speed
	sleeping = false
	linear_velocity = Vector3(roll_fwd.x * v_roll, linear_velocity.y, roll_fwd.z * v_roll)
	angular_velocity = axle * (v_roll / BARREL_RADIUS)
	if barrel_variant == "water":
		_water_slosh_energy = clampf(_water_slosh_energy + absf(clamped_speed) * 0.18, 0.0, 1.0)
	elif barrel_variant == "empty":
		_hollow_resonance_energy = clampf(_hollow_resonance_energy + absf(clamped_speed) * 0.14, 0.0, 1.0)


func get_interactable() -> Node:
	return _interactable


func get_tip_action_id() -> String:
	return "tip_barrel::" + str(get_instance_id())


func get_stand_action_id() -> String:
	return "stand_barrel::" + str(get_instance_id())


func get_current_action_id() -> String:
	return get_tip_action_id() if _barrel_state == BarrelState.UPRIGHT else get_stand_action_id()


func resolve_title() -> String:
	return _resolve_localized_text(title_key, "Oak Rolling Barrel")


func resolve_verb() -> String:
	if _barrel_state == BarrelState.UPRIGHT:
		return _resolve_localized_text(tip_verb_key, "Tip Over")
	return _resolve_localized_text(stand_verb_key, "Stand Up")


func _probe_support_surface(probe_dist: float) -> bool:
	if not is_inside_tree():
		return false
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	_ride_ray_query.from = global_position
	_ride_ray_query.to = global_position + Vector3.DOWN * probe_dist
	return world.direct_space_state.intersect_ray_into(_ride_ray_query, _ride_ray_result)


func _trigger_variant_knock_feedback(impact_speed: float) -> void:
	match barrel_variant:
		"water":
			_water_slosh_energy = clampf(_water_slosh_energy + impact_speed * 0.24, 0.0, 1.0)
		"empty":
			_hollow_resonance_energy = clampf(_hollow_resonance_energy + impact_speed * 0.30, 0.0, 1.0)
		"powder":
			if impact_speed >= 0.45:
				var v_thresh := maxf(float(get_variant_config().get("volatile_threshold", 2.1)), 0.1)
				_powder_tremor_intensity = clampf(impact_speed / v_thresh, 0.25, 1.0)
				_powder_tremor_timer = POWDER_TREMOR_DURATION
				_update_powder_glint()


func _tick_diegetic_feedback(state: PhysicsDirectBodyState3D, step: float) -> void:
	if not is_finite(step) or step <= 0.0:
		return
	var dt := minf(step, MAX_SIM_STEP)
	if _last_haptic_impulse > 0.0:
		_last_haptic_impulse = maxf(0.0, _last_haptic_impulse - HAPTIC_DECAY_RATE * dt)
	if _hollow_resonance_energy > 0.0:
		_hollow_resonance_energy *= exp(-HOLLOW_RESONANCE_DECAY * dt)
		if _hollow_resonance_energy < 0.005:
			_hollow_resonance_energy = 0.0
	if _water_slosh_energy > 0.0 or absf(_water_slosh_angle) > 0.004 or absf(_water_slosh_vel) > 0.004:
		_water_slosh_phase = fmod(_water_slosh_phase + dt * WATER_SLOSH_FREQ, TAU)
		# Damped 1-DOF internal fluid pendulum coupled to shell rolling torque
		var wn := WATER_SLOSH_FREQ
		var zeta := 0.26
		var slosh_acc := -(wn * wn) * _water_slosh_angle - 2.0 * zeta * wn * _water_slosh_vel
		_water_slosh_vel = clampf(_water_slosh_vel + slosh_acc * dt, -8.0, 8.0)
		_water_slosh_angle = clampf(_water_slosh_angle + _water_slosh_vel * dt, -1.2, 1.2)
		if state != null and barrel_variant == "water" and _barrel_state == BarrelState.HORIZONTAL and _pedal_active_timer <= 0.0 and not state.sleeping:
			var axle_raw := state.transform.basis.y
			var axle_xz := Vector3(axle_raw.x, 0.0, axle_raw.z)
			if axle_xz.length_squared() > 0.0001:
				axle_xz = axle_xz.normalized()
				var slosh_kick := (sin(_water_slosh_phase) * _water_slosh_energy * 0.65) + (_water_slosh_angle * 1.15)
				state.angular_velocity += axle_xz * (slosh_kick * dt)
		_water_slosh_energy *= exp(-WATER_SLOSH_DECAY * dt)
		if _water_slosh_energy < 0.005:
			_water_slosh_energy = 0.0
		if _water_slosh_energy == 0.0 and absf(_water_slosh_angle) <= 0.004 and absf(_water_slosh_vel) <= 0.004:
			_water_slosh_angle = 0.0
			_water_slosh_vel = 0.0
	if _powder_tremor_timer > 0.0:
		_powder_tremor_timer = maxf(0.0, _powder_tremor_timer - dt)
		if _powder_tremor_timer <= 0.0:
			_powder_tremor_intensity = 0.0
		_update_powder_glint()


func _update_powder_glint() -> void:
	if _brass_bung_mat == null:
		return
	if barrel_variant == "powder" and _powder_tremor_timer > 0.0 and _powder_tremor_intensity > 0.01:
		var pulse := 0.5 + 0.5 * sin(_powder_tremor_timer * 28.0)
		_brass_bung_mat.emission_enabled = true
		_brass_bung_mat.emission = Color(0.95, 0.42, 0.14, 1.0)
		_brass_bung_mat.emission_energy_multiplier = (0.6 + 1.4 * pulse) * _powder_tremor_intensity
	else:
		_brass_bung_mat.emission_enabled = false
		_brass_bung_mat.emission_energy_multiplier = 0.0


func _play_upright_rock_impulse(horiz_vel: Vector3, rock_rad: float) -> void:
	if not is_instance_valid(_visual_root) or not is_inside_tree() or Engine.is_editor_hint():
		return
	if is_transitioning_visual():
		return
	if not horiz_vel.is_finite() or not is_finite(rock_rad) or rock_rad <= 0.0:
		return
	var dir := horiz_vel.normalized()
	var rock_axis_world := Vector3.UP.cross(dir)
	if rock_axis_world.length_squared() < 0.0001:
		return
	var rock_axis_local := (global_basis.inverse() * rock_axis_world.normalized()).normalized()
	var safe_rad := clampf(rock_rad, 0.01, 0.22)
	var peak_q := Quaternion(rock_axis_local, safe_rad)
	var rebound_q := Quaternion(rock_axis_local, -safe_rad * 0.35)
	if is_instance_valid(_state_tween):
		_state_tween.kill()
	_state_tween = create_tween()
	_state_tween.set_trans(Tween.TRANS_SINE)
	_state_tween.set_ease(Tween.EASE_OUT)
	_state_tween.tween_property(_visual_root, "quaternion", peak_q, 0.08)
	_state_tween.tween_property(_visual_root, "quaternion", rebound_q, 0.10)
	_state_tween.tween_property(_visual_root, "quaternion", Quaternion.IDENTITY, 0.10)


func _refresh_cached_profiles() -> void:
	var cfg := get_variant_config()
	_roll_inertia_cache = get_roll_inertia()
	_sync_physical_profile()
	if _barrel_state == BarrelState.HORIZONTAL:
		_push_profile_cache["max_push_speed"] = float(cfg.get("horiz_push_speed", 2.10))
		_push_profile_cache["sprint_speed_mult"] = 1.15
		_push_profile_cache["push_accel"] = float(cfg.get("horiz_push_accel", 10.0))
		_push_profile_cache["push_mass"] = barrel_mass
		_push_profile_cache["roll_inertia"] = _roll_inertia_cache
		_push_profile_cache["rollable"] = true
	else:
		_push_profile_cache["max_push_speed"] = float(cfg.get("upright_push_speed", 1.25))
		_push_profile_cache["sprint_speed_mult"] = 1.10
		_push_profile_cache["push_accel"] = float(cfg.get("upright_push_accel", 6.8))
		_push_profile_cache["push_mass"] = barrel_mass
		_push_profile_cache["roll_inertia"] = _roll_inertia_cache
		_push_profile_cache["rollable"] = false

	_ride_profile_cache["max_speed"] = float(cfg.get("ride_max_speed", 4.20))
	_ride_profile_cache["sprint_speed"] = float(cfg.get("ride_sprint_speed", 5.40))
	_ride_profile_cache["accel"] = float(cfg.get("ride_accel", 8.8))
	_ride_profile_cache["brake"] = float(cfg.get("ride_brake", 13.5))
	_ride_profile_cache["turn_accel"] = float(cfg.get("ride_turn_accel", 16.0))
	_ride_profile_cache["coast_damp"] = float(cfg.get("ride_coast_damp", 1.05))
	_ride_profile_cache["mount_time"] = float(cfg.get("ride_mount_time", 0.24))
	_ride_profile_cache["cam_height_bonus"] = 0.10
	_ride_profile_cache["cam_arm_bonus"] = 0.20
	_ride_profile_cache["pedal_anim_scale"] = float(cfg.get("ride_pedal_anim_scale", 1.25))
	_ride_profile_cache["single_axis"] = true
	_ride_profile_cache["max_yaw_rate"] = float(cfg.get("ride_max_yaw_rate", 1.35))


func _apply_barrel_state(
	target_state: BarrelState,
	push_dir: Vector3,
	adjust_transform: bool,
	emit_signal_flag: bool
) -> bool:
	var prev_state := _barrel_state
	var old_vis_world := Transform3D.IDENTITY
	var capture_visual := adjust_transform and is_inside_tree() and not Engine.is_editor_hint() and is_instance_valid(_visual_root)
	if capture_visual:
		old_vis_world = global_transform * _visual_root.transform

	_barrel_state = target_state

	if _barrel_state == BarrelState.HORIZONTAL:
		if not is_in_group(&"rideable_ball"):
			add_to_group(&"rideable_ball")
	elif is_in_group(&"rideable_ball"):
		remove_from_group(&"rideable_ball")

	_refresh_cached_profiles()
	_apply_physics_for_state(_barrel_state)

	if adjust_transform:
		_last_haptic_impulse = maxf(_last_haptic_impulse, 0.28)
		var state_pos := global_position if is_inside_tree() else position
		var weight_strength := clampf(0.24 + (barrel_mass / 45.0) * 0.36, 0.22, 0.65)
		FeelFeedback.latch(
			self,
			state_pos,
			&"impact_wood",
			weight_strength,
			Vector3.DOWN if _barrel_state == BarrelState.HORIZONTAL else Vector3.UP,
			{"mass_kg": barrel_mass, "max_feel_dist_m": 10.0}
		)
		if _barrel_state == BarrelState.HORIZONTAL:
			var dir := Vector3(push_dir.x, 0.0, push_dir.z)
			if dir.length_squared() < 0.0001:
				var cur_fwd := -(global_basis.z if is_inside_tree() else transform.basis.z)
				dir = Vector3(cur_fwd.x, 0.0, cur_fwd.z)
			if dir.length_squared() < 0.0001:
				dir = Vector3.FORWARD
			dir = dir.normalized()

			# Build right-handed orthonormal basis with local +Y along axle so roll_fwd == dir:
			# y_axis = axle = UP.cross(dir), z_axis = UP, x_axis = y_axis.cross(z_axis) = dir.
			var axle := Vector3.UP.cross(dir).normalized()
			var x_axis := axle.cross(Vector3.UP).normalized()
			var horiz_basis := Basis(x_axis, axle, Vector3.UP).orthonormalized()

			if is_inside_tree():
				var pos := global_position
				# Slope-aware placement: tangent to floor/ramp normal so barrel never clips into inclines
				if _probe_support_surface(BARREL_HALF_HEIGHT + 0.30) and _ride_ray_result.normal.y >= MIN_FLOOR_NORMAL_Y:
					var n := _ride_ray_result.normal.normalized()
					pos = _ride_ray_result.position + n * (BARREL_RADIUS + 0.005)
				else:
					pos.y -= (BARREL_HALF_HEIGHT - BARREL_RADIUS)
				global_transform = Transform3D(horiz_basis, pos)
			else:
				var pos := position
				pos.y -= (BARREL_HALF_HEIGHT - BARREL_RADIUS)
				transform = Transform3D(horiz_basis, pos)

			sleeping = false
			if push_dir.length_squared() > 0.0001:
				linear_velocity = dir * TIP_ROLL_SPEED
				angular_velocity = axle * (TIP_ROLL_SPEED / BARREL_RADIUS)
			else:
				linear_velocity = Vector3.ZERO
				angular_velocity = Vector3.ZERO
			if barrel_variant == "water":
				_water_slosh_energy = clampf(_water_slosh_energy + 0.35, 0.0, 1.0)
			elif barrel_variant == "empty":
				_hollow_resonance_energy = clampf(_hollow_resonance_energy + 0.30, 0.0, 1.0)
		else:
			var fwd := get_roll_forward()
			var y_axis := Vector3.UP
			var z_axis := -fwd
			var x_axis := y_axis.cross(z_axis).normalized()
			var upright_basis := Basis(x_axis, y_axis, z_axis).orthonormalized()

			if is_inside_tree():
				var pos := global_position
				# Slope-aware upright placement: add r * tan(slope) lift so flat bottom clears incline
				if _probe_support_surface(BARREL_RADIUS + 0.25) and _ride_ray_result.normal.y >= MIN_FLOOR_NORMAL_Y:
					var ny := clampf(_ride_ray_result.normal.y, MIN_FLOOR_NORMAL_Y, 1.0)
					var tan_theta := sqrt(maxf(0.0, 1.0 - ny * ny)) / ny
					var slope_lift := minf(BARREL_RADIUS * tan_theta, MAX_SLOPE_UPRIGHT_LIFT)
					pos.y = _ride_ray_result.position.y + BARREL_HALF_HEIGHT + slope_lift + 0.005
				else:
					pos.y += (BARREL_HALF_HEIGHT - BARREL_RADIUS)
				global_transform = Transform3D(upright_basis, pos)
			else:
				var pos := position
				pos.y += (BARREL_HALF_HEIGHT - BARREL_RADIUS)
				transform = Transform3D(upright_basis, pos)

			sleeping = false
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO

		if capture_visual:
			_play_visual_state_transition(old_vis_world)
	elif _barrel_state == BarrelState.HORIZONTAL:
		# Initial placement in HORIZONTAL state (ensure local +Y lies in XZ plane)
		var cur_basis := global_basis if is_inside_tree() else transform.basis
		if absf(cur_basis.y.y) > 0.25:
			var dir := Vector3(-cur_basis.z.x, 0.0, -cur_basis.z.z)
			if dir.length_squared() < 0.0001:
				dir = Vector3.FORWARD
			dir = dir.normalized()
			var axle := Vector3.UP.cross(dir).normalized()
			var x_axis := axle.cross(Vector3.UP).normalized()
			var horiz_basis := Basis(x_axis, axle, Vector3.UP).orthonormalized()
			if is_inside_tree():
				global_basis = horiz_basis
			else:
				transform.basis = horiz_basis

	_sync_interactable()
	if emit_signal_flag and prev_state != _barrel_state:
		state_changed.emit(int(_barrel_state), int(prev_state))
	return true


func _play_visual_state_transition(old_vis_world: Transform3D) -> void:
	if not is_instance_valid(_visual_root) or not is_inside_tree():
		return
	if is_instance_valid(_state_tween):
		_state_tween.kill()
		_state_tween = null

	var start_local := global_transform.affine_inverse() * old_vis_world
	var start_pos := start_local.origin if start_local.origin.is_finite() else Vector3.ZERO
	if start_pos.length() > 1.5:
		start_pos = start_pos.normalized() * 1.5
	var start_q := start_local.basis.orthonormalized().get_rotation_quaternion().normalized()
	if not start_q.is_finite():
		start_q = Quaternion.IDENTITY
	_visual_root.position = start_pos
	_visual_root.quaternion = start_q

	_state_tween = create_tween()
	_state_tween.set_parallel(true)
	_state_tween.set_trans(Tween.TRANS_CUBIC)
	_state_tween.set_ease(Tween.EASE_OUT)
	_state_tween.tween_property(_visual_root, "quaternion", Quaternion.IDENTITY, STATE_TRANSITION_DURATION)
	_state_tween.tween_property(_visual_root, "position", Vector3.ZERO, STATE_TRANSITION_DURATION)


func _apply_physics_for_state(state_val: BarrelState) -> void:
	mass = barrel_mass
	can_sleep = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.ZERO

	if state_val == BarrelState.UPRIGHT:
		axis_lock_angular_x = true
		axis_lock_angular_y = false
		axis_lock_angular_z = true
		linear_damp = UPRIGHT_LINEAR_DAMP
		angular_damp = UPRIGHT_ANGULAR_DAMP
		continuous_cd = false
		_physics_mat.friction = UPRIGHT_FRICTION
		_physics_mat.bounce = UPRIGHT_BOUNCE
	else:
		axis_lock_angular_x = false
		axis_lock_angular_y = false
		axis_lock_angular_z = false
		linear_damp = HORIZONTAL_LINEAR_DAMP
		angular_damp = HORIZONTAL_ANGULAR_DAMP
		continuous_cd = true
		_physics_mat.friction = HORIZONTAL_FRICTION
		_physics_mat.bounce = HORIZONTAL_BOUNCE
	physics_material_override = _physics_mat


func _stabilize_horizontal_roll(state: PhysicsDirectBodyState3D, step: float) -> void:
	var axle_raw := state.transform.basis.y
	var axle_xz := Vector3(axle_raw.x, 0.0, axle_raw.z)
	if axle_xz.length_squared() < 0.0001:
		return
	axle_xz = axle_xz.normalized()
	var roll_fwd := axle_xz.cross(Vector3.UP).normalized()

	# 1. Gently keep the barrel's symmetry axis horizontal (prevents awkward end-over-end tipping
	#    on stair lips while leaving spin around axle_xz and yaw around UP completely free)
	if absf(axle_raw.y) < 0.85:
		var tilt_axis := axle_raw.cross(axle_xz)
		var wobble_omega := state.angular_velocity.dot(roll_fwd)
		var corr := tilt_axis * HORIZONTAL_LEVEL_STIFFNESS - roll_fwd * (wobble_omega * HORIZONTAL_WOBBLE_DAMP)
		state.angular_velocity += corr * minf(step, 0.05)

	# 2. During free rolling (not actively pedaled), lightly damp sideways slip along axle
	#    when in contact with a surface so downhill barrels track straight down slopes/stairs
	if _pedal_active_timer <= 0.0 and state.get_contact_count() > 0:
		var v := state.linear_velocity
		var v_lat := Vector3(v.x, 0.0, v.z).dot(axle_xz)
		var damped_lat := v_lat * exp(-HORIZONTAL_LATERAL_DAMP * step)
		var delta_lat := damped_lat - v_lat
		state.linear_velocity = v + axle_xz * delta_lat

		# Anti-jitter settle on flat surfaces when rolling velocity & spin are near zero
		var floor_n_y := 1.0
		for ci in range(state.get_contact_count()):
			var cn := state.get_contact_local_normal(ci)
			if cn.y > 0.65:
				floor_n_y = minf(floor_n_y, cn.y)
		if floor_n_y > 0.996:
			var vh_sq := state.linear_velocity.x * state.linear_velocity.x + state.linear_velocity.z * state.linear_velocity.z
			var spin_abs := absf(state.angular_velocity.dot(axle_xz))
			if vh_sq < HORIZONTAL_SETTLE_SPEED * HORIZONTAL_SETTLE_SPEED and spin_abs < HORIZONTAL_SETTLE_OMEGA:
				var settle_k := exp(-HORIZONTAL_SETTLE_DAMP * step)
				state.linear_velocity = Vector3(state.linear_velocity.x * settle_k, state.linear_velocity.y, state.linear_velocity.z * settle_k)
				state.angular_velocity *= settle_k


func _check_horizontal_impacts(state: PhysicsDirectBodyState3D) -> void:
	if _impact_cooldown > 0.0:
		return
	var contact_count := state.get_contact_count()
	if contact_count <= 0:
		return
	var pre_horiz := Vector3(_prev_linear_velocity.x, 0.0, _prev_linear_velocity.z)
	var pre_speed := pre_horiz.length()
	if pre_speed < impact_speed_threshold:
		return

	var impact_dir := pre_horiz / pre_speed
	for i in range(contact_count):
		var normal := state.get_contact_local_normal(i)
		# Ignore mostly-vertical floor/ramp support contacts
		if absf(normal.y) > 0.65:
			continue
		var approach := -pre_horiz.dot(normal)
		var effective_speed := maxf(approach, pre_speed * 0.75)
		if effective_speed < impact_speed_threshold:
			continue
		var collider := state.get_contact_collider_object(i)
		if collider == null or not is_instance_valid(collider):
			continue
		if collider is Node and (collider as Node).is_queued_for_deletion():
			continue
		var contact_pt := state.get_contact_collider_position(i)
		_impact_cooldown = IMPACT_COOLDOWN_SEC
		_last_haptic_impulse = maxf(_last_haptic_impulse, clampf(effective_speed * 0.22, 0.2, 1.0))
		_trigger_variant_knock_feedback(effective_speed)
		_sync_physical_profile()
		FeelFeedback.impact(self, contact_pt, effective_speed, _phys_profile, {
			"normal": normal,
			"trauma_mult": 0.65,
			"punch_mult": 0.026,
			"cooldown_ms": 140,
		})
		impact_detected.emit(effective_speed, collider)
		if is_instance_valid(self) and is_volatile_impact(effective_speed):
			volatile_shock.emit(effective_speed, collider, contact_pt)
		# Re-validate both self and collider in case signal listeners freed either node
		if is_instance_valid(self) and is_instance_valid(collider):
			if not (collider is Node and (collider as Node).is_queued_for_deletion()):
				if collider.has_method("on_barrel_impact"):
					collider.call("on_barrel_impact", self, effective_speed, impact_dir)
		return


func _rebuild_barrel() -> void:
	_built = true
	_ensure_collision_shape()
	_rebuild_visuals()
	_refresh_cached_profiles()
	_sync_interactable()


func _ensure_collision_shape() -> void:
	_collision_shape = get_node_or_null("BarrelCollision") as CollisionShape3D
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "BarrelCollision"
		add_child(_collision_shape)
	var cyl := CylinderShape3D.new()
	cyl.radius = BARREL_RADIUS
	cyl.height = BARREL_HEIGHT
	_collision_shape.shape = cyl
	_collision_shape.position = Vector3.ZERO
	_collision_shape.rotation = Vector3.ZERO


func _rebuild_visuals() -> void:
	if is_instance_valid(_state_tween):
		_state_tween.kill()
		_state_tween = null

	if is_instance_valid(_visual_root):
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.queue_free()
		_visual_root = null
	for child in get_children():
		if child.name == "VisualRoot" or String(child.name).begins_with("VisualRoot"):
			remove_child(child)
			child.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.position = Vector3.ZERO
	_visual_root.rotation = Vector3.ZERO
	_visual_root.set_meta(&"whitebox_preserve", true)
	add_child(_visual_root)

	# Allocate reusable materials once; rapid variant switches update these in-place (zero node leaks)
	_oak_body_mat = Finish.wood(Finish.timber)
	_oak_lid_mat = Finish.wood(Finish.board)
	_oak_trim_mat = Finish.wood(Finish.frame)
	_iron_hoop_mat = Finish.finish(Finish.iron, 0.69, 0.46)
	_iron_rivet_mat = Finish.finish(Finish.steel, 0.74, 0.38)
	_brass_bung_mat = Finish.hardware()
	var hazard_mat := Finish.finish(Finish.blocked, 0.08, 0.35)

	# 1. Three-segment non-overlapping oak barrel body (subtle authentic bilge, zero Z-fighting)
	_add_cylinder(
		_visual_root, "OakBody_Bottom",
		0.314, 0.298, 0.272, 24,
		Vector3(0.0, -0.286, 0.0), _oak_body_mat,
		false, false
	)
	_add_cylinder(
		_visual_root, "OakBody_Belly",
		0.314, 0.314, 0.300, 24,
		Vector3(0.0, 0.0, 0.0), _oak_body_mat,
		false, false
	)
	_add_cylinder(
		_visual_root, "OakBody_Top",
		0.298, 0.314, 0.272, 24,
		Vector3(0.0, 0.286, 0.0), _oak_body_mat,
		false, false
	)

	# 2. Recessed top & bottom oak lids + raised chime rims (strictly non-coplanar -> zero Z-fighting)
	for sy in [-1.0, 1.0]:
		var tag := "Top" if sy > 0.0 else "Bottom"
		_add_torus(
			_visual_root, "ChimeRim_%s" % tag,
			0.266, 0.300, 28, 12,
			Vector3(0.0, sy * 0.433, 0.0), _oak_trim_mat
		)
		_add_cylinder(
			_visual_root, "RecessedLid_%s" % tag,
			0.270, 0.270, 0.018, 24,
			Vector3(0.0, sy * 0.424, 0.0), _oak_lid_mat,
			true, true
		)
		_add_box(
			_visual_root, "LidBatten_%s" % tag,
			Vector3(0.46, 0.010, 0.056),
			Vector3(0.0, sy * 0.439, 0.0),
			_oak_trim_mat
		)

	# 3. Three riveted iron hoops (strictly proud of oak body by ~6mm -> zero Z-fighting)
	var hoop_specs: Array[Dictionary] = [
		{"name": "Top", "y": 0.34, "r": 0.310},
		{"name": "Mid", "y": 0.00, "r": 0.320},
		{"name": "Bot", "y": -0.34, "r": 0.310},
	]
	const RIVETS_PER_HOOP: int = 8
	for spec in hoop_specs:
		var h_name := str(spec["name"])
		var h_y := float(spec["y"])
		var h_r := float(spec["r"])
		_add_cylinder(
			_visual_root, "IronHoop_%s" % h_name,
			h_r, h_r, 0.044, 24,
			Vector3(0.0, h_y, 0.0), _iron_hoop_mat,
			true, true
		)
		for idx in range(RIVETS_PER_HOOP):
			var angle := (TAU * float(idx)) / float(RIVETS_PER_HOOP)
			var rx := cos(angle) * (h_r + 0.002)
			var rz := sin(angle) * (h_r + 0.002)
			_add_sphere(
				_visual_root, "Rivet_%s_%d" % [h_name, idx],
				0.0085, 8, 6,
				Vector3(rx, h_y, rz),
				_iron_rivet_mat
			)

	# 4. Powder-keg vermilion hazard bands (pre-built & visibility-toggled -> zero node leaks)
	_hazard_band_upper = _add_cylinder(
		_visual_root, "HazardBand_Upper",
		0.3155, 0.3155, 0.032, 24,
		Vector3(0.0, 0.088, 0.0), hazard_mat,
		false, false
	)
	_hazard_band_lower = _add_cylinder(
		_visual_root, "HazardBand_Lower",
		0.3155, 0.3155, 0.032, 24,
		Vector3(0.0, -0.088, 0.0), hazard_mat,
		false, false
	)

	# 5. Brass bung plug on belly (+Z side, shifted clear of hazard bands on powder variant)
	_bung_mesh_inst = _add_cylinder(
		_visual_root, "BrassBungPlug",
		0.022, 0.022, 0.012, 12,
		Vector3(0.0, 0.085, 0.316), _brass_bung_mat,
		true, true
	)
	_bung_mesh_inst.rotation = Vector3(PI * 0.5, 0.0, 0.0)

	_apply_variant_visuals()


func _apply_variant_visuals() -> void:
	if not is_instance_valid(_visual_root):
		return
	var cfg := get_variant_config()
	var oak_rough := float(cfg.get("oak_roughness", 0.78))
	if _oak_body_mat != null:
		_oak_body_mat.albedo_color = cfg.get("oak_body", Color(0.36, 0.23, 0.13, 1.0)) as Color
		_oak_body_mat.roughness = oak_rough
	if _oak_lid_mat != null:
		_oak_lid_mat.albedo_color = cfg.get("oak_lid", Color(0.45, 0.30, 0.17, 1.0)) as Color
		_oak_lid_mat.roughness = minf(oak_rough + 0.02, 0.90)
	if _oak_trim_mat != null:
		_oak_trim_mat.albedo_color = cfg.get("oak_trim", Color(0.28, 0.17, 0.09, 1.0)) as Color
		_oak_trim_mat.roughness = maxf(oak_rough - 0.04, 0.40)
	if _iron_hoop_mat != null:
		_iron_hoop_mat.albedo_color = cfg.get("hoop_color", Color(0.16, 0.17, 0.19, 1.0)) as Color
	if _brass_bung_mat != null:
		_brass_bung_mat.albedo_color = cfg.get("bung_color", Color(0.68, 0.52, 0.24, 1.0)) as Color

	var show_hazard := bool(cfg.get("hazard_bands", false))
	if is_instance_valid(_hazard_band_upper):
		_hazard_band_upper.visible = show_hazard
	if is_instance_valid(_hazard_band_lower):
		_hazard_band_lower.visible = show_hazard
	if is_instance_valid(_bung_mesh_inst):
		_bung_mesh_inst.position = Vector3(0.0, 0.126 if show_hazard else 0.085, 0.316)
	_update_powder_glint()


func _sync_interactable() -> void:
	_interactable = get_node_or_null("Interactable")
	if _interactable == null:
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var resolved_verb := resolve_verb()
	var anchor_y := (BARREL_HALF_HEIGHT + 0.14) if _barrel_state == BarrelState.UPRIGHT else (BARREL_RADIUS + 0.16)
	_interactable.set("interactable_id", "rolling_barrel_%s_%d" % [barrel_variant, get_instance_id()])
	_interactable.set("action_id", get_current_action_id())
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb)
	_interactable.set("anchor_offset", Vector3(0.0, anchor_y, 0.0))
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


static func _add_cylinder(
	parent: Node,
	node_name: String,
	top_r: float,
	bot_r: float,
	height: float,
	radial_segments: int,
	pos: Vector3,
	mat: Material,
	cap_top: bool,
	cap_bottom: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = radial_segments
	cm.cap_top = cap_top
	cm.cap_bottom = cap_bottom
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
	rings: int,
	ring_segments: int,
	pos: Vector3,
	mat: Material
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


static func _add_box(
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


static func _add_sphere(
	parent: Node,
	node_name: String,
	radius: float,
	radial_segments: int,
	rings: int,
	pos: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = radial_segments
	sm.rings = rings
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


# ── Wave 6B-2 Game-Feel Helpers (Profile Sync & Roll Cadence Feedback) ───────

func _init_physical_profile() -> void:
	_phys_profile = ObjectProfile.new()
	_phys_profile.material_id = &"wood"
	_phys_profile.dimensions_m = Vector3(BARREL_DIAMETER, BARREL_HEIGHT, BARREL_DIAMETER)
	_phys_profile.mass_kg = barrel_mass
	_phys_profile.rolling_resistance_crr = HORIZONTAL_CRR_KINETIC
	_phys_profile.acoustic_loudness = 0.72


func _sync_physical_profile() -> void:
	if _phys_profile == null:
		_init_physical_profile()
	_phys_profile.mass_kg = barrel_mass
	match barrel_variant:
		"empty":
			_phys_profile.acoustic_loudness = 0.80
		"water":
			_phys_profile.acoustic_loudness = 0.62
		_:
			_phys_profile.acoustic_loudness = 0.70


func _tick_roll_cadence_feedback(state: PhysicsDirectBodyState3D, step: float) -> void:
	if state.get_contact_count() <= 0:
		return
	var v := state.linear_velocity
	var speed := sqrt(v.x * v.x + v.z * v.z)
	if not is_finite(speed) or speed < 0.25:
		return
	_sync_physical_profile()
	FeelFeedback.roll_or_slide_tick(
		self,
		state.transform.origin,
		speed,
		_phys_profile,
		_roll_cadence_state,
		step,
		{
			"cue": &"wheel_roll_tick",
			"step_distance": 0.56,
			"min_speed": 0.25,
			"player_coupled": _pedal_active_timer > 0.0,
		}
	)
