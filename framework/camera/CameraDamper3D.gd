class_name CameraDamper3D
extends RefCounted
## Cinemachine 3.x exponential damping math and blend curve evaluation helpers.

## -ln(0.01) ~= 4.605170186, reaches 99% convergence in damp_time seconds.
const DECAY_CONSTANT: float = 4.605170186
const EPSILON: float = 1e-6

enum BlendStyle {
	CUT = 0,
	LINEAR = 1,
	EASE_IN_OUT = 2,
	CUBIC_OUT = 3,
	HARD_IN = 4,
	HARD_OUT = 5,
}


## Computes Cinemachine frame-rate-independent exponential damping factor in [0, 1].
static func damp_alpha(damp_time: float, dt: float) -> float:
	if dt <= 0.0:
		return 0.0
	if damp_time <= EPSILON:
		return 1.0
	return clampf(1.0 - exp(-DECAY_CONSTANT * dt / damp_time), 0.0, 1.0)


## Exponentially damps a scalar float from current toward target.
static func damp_float(current: float, target: float, damp_time: float, dt: float) -> float:
	var alpha: float = damp_alpha(damp_time, dt)
	return lerpf(current, target, alpha)


## Exponentially damps a Vector3 with per-axis damp times.
static func damp_vec3(current: Vector3, target: Vector3, damp_time: Vector3, dt: float) -> Vector3:
	return Vector3(
		damp_float(current.x, target.x, damp_time.x, dt),
		damp_float(current.y, target.y, damp_time.y, dt),
		damp_float(current.z, target.z, damp_time.z, dt)
	)


## Exponentially damps a Vector3 with a uniform scalar damp time.
static func damp_vec3_scalar(current: Vector3, target: Vector3, damp_time: float, dt: float) -> Vector3:
	var alpha: float = damp_alpha(damp_time, dt)
	return current.lerp(target, alpha)


## Exponentially damps an angle (in radians) along the shortest arc.
static func damp_angle(current_rad: float, target_rad: float, damp_time: float, dt: float) -> float:
	var alpha: float = damp_alpha(damp_time, dt)
	return lerp_angle(current_rad, target_rad, alpha)


## Exponentially damps an angle (in degrees) along the shortest arc.
static func damp_angle_deg(current_deg: float, target_deg: float, damp_time: float, dt: float) -> float:
	return rad_to_deg(damp_angle(deg_to_rad(current_deg), deg_to_rad(target_deg), damp_time, dt))


## Exponentially damps a Quaternion along the shortest arc.
static func damp_quat(current: Quaternion, target: Quaternion, damp_time: float, dt: float) -> Quaternion:
	var qa: Quaternion = current.normalized() if current.length_squared() > EPSILON else Quaternion.IDENTITY
	var qb: Quaternion = target.normalized() if target.length_squared() > EPSILON else Quaternion.IDENTITY
	if qa.dot(qb) < 0.0:
		qb = -qb
	var alpha: float = damp_alpha(damp_time, dt)
	return qa.slerp(qb, alpha).normalized()


## Evaluates a Cinemachine blend curve for normalized time u in [0, 1].
static func evaluate_blend_curve(style: int, u: float) -> float:
	var t: float = clampf(u, 0.0, 1.0)
	match style:
		BlendStyle.CUT:
			return 1.0
		BlendStyle.LINEAR:
			return t
		BlendStyle.EASE_IN_OUT:
			return t * t * (3.0 - 2.0 * t)
		BlendStyle.CUBIC_OUT:
			var inv: float = 1.0 - t
			return 1.0 - inv * inv * inv
		BlendStyle.HARD_IN:
			return t * t * t
		BlendStyle.HARD_OUT:
			var inv_hard: float = 1.0 - t
			return 1.0 - inv_hard * inv_hard * inv_hard * inv_hard
		_:
			return t
