class_name SecondOrderDynamics
extends RefCounted
## Frame-rate-independent second-order spring dynamics (f, z, r) after t3ssel8r.
## Supports both scalar (float) and 3D vector (Vector3) updates with sub-stepped
## k2 stability clamping so arbitrary frame rates never overshoot or diverge.
##
## Parameters:
## - f (Hz): natural frequency — higher values react faster.
## - z (damping ratio): < 1 underdamped (bouncy), 1.0 critical, > 1 overdamped.
## - r (initial response): 0 slow start, 1 immediate, > 1 overshoot, < 0 anticipation.

const MAX_SUBSTEP_DT: float = 0.025
const MAX_SUBSTEPS: int = 8

var _k1: float = 0.0
var _k2: float = 0.0
var _k3: float = 0.0

# Scalar state
var _xp: float = 0.0
var y: float = 0.0
var yd: float = 0.0

# Vector3 state
var _xp_v3: Vector3 = Vector3.ZERO
var y_v3: Vector3 = Vector3.ZERO
var yd_v3: Vector3 = Vector3.ZERO


func _init(
	freq_hz: float = 4.0,
	damping_ratio: float = 0.85,
	response: float = 1.0,
	initial_scalar: float = 0.0,
	initial_vec3: Vector3 = Vector3.ZERO
) -> void:
	configure(freq_hz, damping_ratio, response)
	reset(initial_scalar, 0.0)
	reset_vec3(initial_vec3, Vector3.ZERO)


func configure(freq_hz: float, damping_ratio: float, response: float) -> void:
	var f := maxf(freq_hz if is_finite(freq_hz) else 4.0, 0.05)
	var z := maxf(damping_ratio if is_finite(damping_ratio) else 0.85, 0.02)
	var r := response if is_finite(response) else 1.0
	var pi_f := PI * f
	_k1 = z / pi_f
	_k2 = 1.0 / (4.0 * pi_f * pi_f)
	_k3 = r * z / (2.0 * pi_f)


func reset(x0: float = 0.0, v0: float = 0.0) -> void:
	var safe_x := x0 if is_finite(x0) else 0.0
	var safe_v := v0 if is_finite(v0) else 0.0
	_xp = safe_x
	y = safe_x
	yd = safe_v


func reset_vec3(x0: Vector3 = Vector3.ZERO, v0: Vector3 = Vector3.ZERO) -> void:
	var safe_x := x0 if x0.is_finite() else Vector3.ZERO
	var safe_v := v0 if v0.is_finite() else Vector3.ZERO
	_xp_v3 = safe_x
	y_v3 = safe_x
	yd_v3 = safe_v


func impulse(delta_v: float) -> void:
	if is_finite(delta_v):
		yd += delta_v


func impulse_vec3(delta_v: Vector3) -> void:
	if delta_v.is_finite():
		yd_v3 += delta_v


func step(dt: float, target: float) -> float:
	if dt <= 0.0 or not is_finite(dt) or not is_finite(target):
		return y
	var clamped_dt := minf(dt, MAX_SUBSTEP_DT * float(MAX_SUBSTEPS))
	var steps := clampi(int(ceil(clamped_dt / MAX_SUBSTEP_DT)), 1, MAX_SUBSTEPS)
	var h := clamped_dt / float(steps)
	var xd := (target - _xp) / clamped_dt
	_xp = target
	var k2_stable := maxf(_k2, maxf(h * h * 0.5 + h * _k1 * 0.5, h * _k1))
	for _i in steps:
		y += h * yd
		yd += h * (target + _k3 * xd - y - _k1 * yd) / k2_stable
	if not is_finite(y) or not is_finite(yd):
		reset(target, 0.0)
	return y


func step_vec3(dt: float, target: Vector3) -> Vector3:
	if dt <= 0.0 or not is_finite(dt) or not target.is_finite():
		return y_v3
	var clamped_dt := minf(dt, MAX_SUBSTEP_DT * float(MAX_SUBSTEPS))
	var steps := clampi(int(ceil(clamped_dt / MAX_SUBSTEP_DT)), 1, MAX_SUBSTEPS)
	var h := clamped_dt / float(steps)
	var xd := (target - _xp_v3) / clamped_dt
	_xp_v3 = target
	var k2_stable := maxf(_k2, maxf(h * h * 0.5 + h * _k1 * 0.5, h * _k1))
	for _i in steps:
		y_v3 += yd_v3 * h
		yd_v3 += (target + xd * _k3 - y_v3 - yd_v3 * _k1) * (h / k2_stable)
	if not y_v3.is_finite() or not yd_v3.is_finite():
		reset_vec3(target, Vector3.ZERO)
	return y_v3


func is_settled(target: float, pos_eps: float = 0.0005, vel_eps: float = 0.002) -> bool:
	return absf(target - y) <= pos_eps and absf(yd) <= vel_eps


func is_settled_vec3(target: Vector3, pos_eps: float = 0.0005, vel_eps: float = 0.002) -> bool:
	return y_v3.distance_to(target) <= pos_eps and yd_v3.length() <= vel_eps
