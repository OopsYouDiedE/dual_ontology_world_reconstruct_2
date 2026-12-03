extends RefCounted
## Unified movement and camera feel math shared by Expedition-01 and RoguePlayer.
## Keeps acceleration curves, stride pacing, aim scaling, and landing damping
## consistent across the lobby/rogue wing and the first-person expedition,
## extended with frame-rate-independent dampers, critically damped springs,
## elliptical stick mapping, continuous gait curves, and local lean math.

const ST_QUIET := 0
const ST_WALK := 1
const ST_RUN := 2

const EXPEDITION_SPEEDS := [1.55, 3.8, 6.4]
const STRIDE_LENGTHS := [0.68, 0.92, 1.24]

const ACCEL_GROUND := 26.0
const ACCEL_TURN := 52.0
const ACCEL_STOP := 34.0
const ACCEL_QUIET := 44.0
const AIR_CONTROL := 0.20

const AIM_SENS_SCALE := 0.45
const AIM_BREATH_SCALE := 0.42
const LAND_MIN_SPEED := 3.0
const STEP_ABSORB_MIN := 0.04
const STEP_ABSORB_MAX := 0.65

const LN2 := 0.6931471805599453
const CINEMACHINE_DECAY := 4.605170185988091


static func exp_damp(rate: float, dt: float) -> float:
	if dt <= 0.0:
		return 1.0
	return 1.0 - exp(-rate * dt)


static func step_planar_velocity(
	current: Vector2,
	wish: Vector2,
	dt: float,
	grounded: bool,
	accel_ground: float = ACCEL_GROUND,
	accel_turn: float = ACCEL_TURN,
	accel_stop: float = ACCEL_STOP,
	air_control: float = AIR_CONTROL,
	quiet_stance: bool = false
) -> Vector2:
	var has_wish := wish.length_squared() > 0.0001
	var accel := accel_ground if has_wish else accel_stop
	if has_wish and current.dot(wish) < 0.0:
		accel = accel_turn
	if quiet_stance and has_wish:
		accel = ACCEL_QUIET
	if not grounded:
		accel *= air_control
	return current.move_toward(wish, dt * accel)


static func stride_for_stance(stance: int) -> float:
	return STRIDE_LENGTHS[clampi(stance, 0, STRIDE_LENGTHS.size() - 1)]


static func aim_gain_scale(aim: float) -> float:
	return lerpf(1.0, AIM_SENS_SCALE, clampf(aim, 0.0, 1.0))


static func landing_dip(impact_vy: float) -> float:
	var down := maxf(0.0, -impact_vy)
	if down < LAND_MIN_SPEED:
		return 0.0
	return clampf(down * 0.0115, 0.02, 0.13)


static func landing_trauma(impact_vy: float) -> float:
	var down := maxf(0.0, -impact_vy)
	if down < LAND_MIN_SPEED:
		return 0.0
	return clampf(down * 0.024, 0.04, 0.20)


## ALS-Refactored exact half-life damping alpha: 1 - exp(-ln(2) * dt / half_life).
static func damper_exact_alpha(dt: float, half_life: float) -> float:
	if dt <= 0.0:
		return 0.0
	if half_life <= 0.00001:
		return 1.0
	return clampf(1.0 - exp(-LN2 * dt / half_life), 0.0, 1.0)


## Cinemachine-style damping alpha reaching ~99% convergence in damp_time seconds.
static func damper_cinemachine_alpha(dt: float, damp_time: float) -> float:
	if dt <= 0.0:
		return 0.0
	if damp_time <= 0.00001:
		return 1.0
	return clampf(1.0 - exp(-CINEMACHINE_DECAY * dt / damp_time), 0.0, 1.0)


## Critically damped scalar spring (Game Programming Gems 4 / phantom-camera 4th-order Pade)
## with speed clamping and overshoot prevention. velocity_ref is an in-out Array storing [float].
static func smooth_damp_float(
	current: float,
	target: float,
	velocity_ref: Array,
	smooth_time: float,
	dt: float,
	max_speed: float = INF
) -> float:
	if velocity_ref.is_empty():
		velocity_ref.append(0.0)
	if dt <= 0.0:
		return current

	var cur_vel: float = float(velocity_ref[0])
	var st: float = maxf(0.0001, smooth_time)
	var omega: float = 2.0 / st
	var x: float = omega * dt
	var exp_factor: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)

	var change: float = current - target
	var original_to: float = target
	if is_finite(max_speed) and max_speed >= 0.0:
		var max_change: float = max_speed * st
		change = clampf(change, -max_change, max_change)

	var clamped_target: float = current - change
	var temp: float = (cur_vel + omega * change) * dt
	cur_vel = (cur_vel - omega * temp) * exp_factor
	var output: float = clamped_target + (change + temp) * exp_factor

	if (original_to - current > 0.0) == (output > original_to):
		output = original_to
		cur_vel = 0.0

	velocity_ref[0] = cur_vel
	return output


## Critically damped 3D spring (Game Programming Gems 4 / phantom-camera 4th-order Pade)
## with radial speed clamping and overshoot prevention. velocity_ref is an in-out Array storing [Vector3].
static func smooth_damp_vec3(
	current: Vector3,
	target: Vector3,
	velocity_ref: Array,
	smooth_time: float,
	dt: float,
	max_speed: float = INF
) -> Vector3:
	if velocity_ref.is_empty():
		velocity_ref.append(Vector3.ZERO)
	if dt <= 0.0:
		return current

	var cur_vel: Vector3 = velocity_ref[0] if velocity_ref[0] is Vector3 else Vector3.ZERO
	var st: float = maxf(0.0001, smooth_time)
	var omega: float = 2.0 / st
	var x: float = omega * dt
	var exp_factor: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)

	var change: Vector3 = current - target
	var original_to: Vector3 = target
	if is_finite(max_speed) and max_speed >= 0.0:
		var max_change: float = max_speed * st
		var max_change_sq: float = max_change * max_change
		var sq_dist: float = change.length_squared()
		if sq_dist > max_change_sq and sq_dist > 0.0:
			change = change / sqrt(sq_dist) * max_change

	var clamped_target: Vector3 = current - change
	var temp: Vector3 = (cur_vel + omega * change) * dt
	cur_vel = (cur_vel - omega * temp) * exp_factor
	var output: Vector3 = clamped_target + (change + temp) * exp_factor

	var orig_minus_cur: Vector3 = original_to - current
	var out_minus_orig: Vector3 = output - original_to
	if orig_minus_cur.dot(out_minus_orig) > 0.0:
		output = original_to
		cur_vel = Vector3.ZERO

	velocity_ref[0] = cur_vel
	return output


## GDQuest / Fong elliptical grid mapping from square stick input [-1, 1]^2 to unit disk.
static func elliptical_grid_map(input: Vector2) -> Vector2:
	var u: float = clampf(input.x, -1.0, 1.0)
	var v: float = clampf(input.y, -1.0, 1.0)
	var mapped := Vector2(
		u * sqrt(maxf(0.0, 1.0 - 0.5 * v * v)),
		v * sqrt(maxf(0.0, 1.0 - 0.5 * u * u))
	)
	if mapped.length_squared() > 1.0:
		mapped = mapped.normalized()
	return mapped


## ALS continuous 0..3 gait amount mapped across idle -> walk -> run -> sprint thresholds.
static func compute_gait_amount(
	planar_speed: float,
	walk_speed: float,
	run_speed: float,
	sprint_speed: float
) -> float:
	if planar_speed <= 0.0:
		return 0.0
	var w: float = maxf(0.0001, walk_speed)
	var r: float = maxf(w + 0.0001, run_speed)
	var s: float = maxf(r + 0.0001, sprint_speed)

	if planar_speed <= w:
		return clampf(planar_speed / w, 0.0, 1.0)
	if planar_speed <= r:
		return 1.0 + clampf((planar_speed - w) / (r - w), 0.0, 1.0)
	return 2.0 + clampf((planar_speed - r) / (s - r), 0.0, 1.0)


## Gait-aware planar velocity stepper with dot-product reversal turn boost and stop-snap cutoff.
static func step_gait_velocity(
	current: Vector2,
	wish: Vector2,
	dt: float,
	grounded: bool,
	max_accel: float,
	max_brake: float,
	turn_boost: float = 1.65,
	air_control: float = AIR_CONTROL,
	stop_snap_speed: float = 0.08
) -> Vector2:
	if dt <= 0.0:
		return current

	var has_wish: bool = wish.length_squared() > 0.0001
	var rate: float = maxf(0.0, max_accel if has_wish else max_brake)

	if has_wish and current.length_squared() > 0.0001:
		var align: float = current.normalized().dot(wish.normalized())
		if align < 0.0:
			rate *= lerpf(1.0, maxf(1.0, turn_boost), -align)

	if not grounded:
		rate *= clampf(air_control, 0.0, 1.0)

	var next_vel: Vector2 = current.move_toward(wish, dt * rate)
	if not has_wish and grounded and next_vel.length() <= maxf(0.0, stop_snap_speed):
		return Vector2.ZERO
	return next_vel


## ALS acceleration/deceleration adaptive normalized local lean vector:
## x = right_bank ([-1, 1]), y = forward_pitch ([-1, 1]).
static func compute_local_lean(
	velocity: Vector3,
	prev_velocity: Vector3,
	body_yaw: float,
	dt: float,
	max_accel: float,
	max_brake: float
) -> Vector2:
	if dt <= 0.00001:
		return Vector2.ZERO

	var accel_world := Vector3(
		(velocity.x - prev_velocity.x) / dt,
		0.0,
		(velocity.z - prev_velocity.z) / dt
	)
	var planar_vel := Vector2(velocity.x, velocity.z)
	var planar_accel := Vector2(accel_world.x, accel_world.z)
	var is_braking: bool = planar_vel.length_squared() > 0.0001 and planar_accel.dot(planar_vel) < 0.0
	var denom: float = maxf(0.0001, max_brake if is_braking else max_accel)

	var cos_y: float = cos(body_yaw)
	var sin_y: float = sin(body_yaw)
	var right_axis := Vector3(cos_y, 0.0, -sin_y)
	var forward_axis := Vector3(-sin_y, 0.0, -cos_y)

	var right_bank: float = clampf(accel_world.dot(right_axis) / denom, -1.0, 1.0)
	var forward_pitch: float = clampf(accel_world.dot(forward_axis) / denom, -1.0, 1.0)
	var lean := Vector2(right_bank, forward_pitch)
	if lean.length_squared() > 1.0:
		lean = lean.normalized()
	return lean
