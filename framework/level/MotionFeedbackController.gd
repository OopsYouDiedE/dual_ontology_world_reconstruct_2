class_name MotionFeedbackController
extends RefCounted
## Local hitstop (without touching Engine.time_scale), Trauma^2 6D Perlin camera shake,
## dynamic FOV pulse, and landing compression spring controller.

const Tuning := preload("res://gameplay/player/GameFeel.tres")
const FeelProfile := preload("res://framework/level/FeelProfile.gd")

const _AXIS_SEEDS := [11.3, 29.7, 47.1, 67.9, 89.3, 113.7]

var actor_time_scale: float = 1.0
var trauma: float = 0.0
var trauma_decay: float = Tuning.trauma_decay
var noise_frequency: float = Tuning.noise_frequency

var max_offset: Vector3 = Vector3(0.06, 0.06, 0.03)
var max_rotation_rad: Vector3 = Vector3(0.035, 0.035, 0.045)

var shake_offset: Vector3 = Vector3.ZERO
var shake_rotation_rad: Vector3 = Vector3.ZERO

var fov_offset: float = 0.0
var fov_return_smooth_time: float = Tuning.fov_return_smooth_time
var fov_target_half_life: float = Tuning.fov_target_half_life
var fov_min_offset: float = -18.0
var fov_max_offset: float = 24.0

var landing_dip: float = 0.0
var landing_smooth_time: float = Tuning.landing_smooth_time
var landing_target_half_life: float = Tuning.landing_target_half_life

var _hitstop_remaining: float = 0.0
var _hitstop_scale: float = 1.0
var _noise: FastNoiseLite = null
var _noise_time: float = 0.0
var _fov_target: float = 0.0
var _fov_velocity: Array = [0.0]
var _landing_target: float = 0.0
var _landing_velocity: Array = [0.0]


func _init(noise_seed: int = 1337) -> void:
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noise.seed = noise_seed
	_noise.frequency = 1.0


## Triggers local actor hitstop without modifying global Engine.time_scale.
func trigger_local_hitstop(duration: float = 0.05, time_scale: float = 0.05) -> void:
	if duration <= 0.0:
		return
	_hitstop_remaining = maxf(_hitstop_remaining, duration)
	_hitstop_scale = clampf(time_scale, 0.0, 1.0)
	actor_time_scale = _hitstop_scale


func is_hitstop_active() -> bool:
	return _hitstop_remaining > 0.0


func get_actor_dt(raw_dt: float) -> float:
	return maxf(0.0, raw_dt) * actor_time_scale


func add_trauma(amount: float) -> void:
	if amount <= 0.0:
		return
	trauma = clampf(trauma + amount, 0.0, 1.0)


func trigger_fov_kick(delta_fov: float) -> void:
	_fov_target = clampf(_fov_target + delta_fov, fov_min_offset, fov_max_offset)
	fov_offset = clampf(fov_offset + delta_fov * 0.45, fov_min_offset, fov_max_offset)


func trigger_landing(impact_vy: float) -> void:
	var dip: float = FeelProfile.landing_dip(impact_vy)
	var impact_trauma: float = FeelProfile.landing_trauma(impact_vy)
	if dip > 0.0:
		_landing_target = maxf(_landing_target, dip)
		landing_dip = maxf(landing_dip, dip * 0.5)
	if impact_trauma > 0.0:
		add_trauma(impact_trauma)


func get_shake_sample() -> Dictionary:
	return {
		"offset": shake_offset,
		"rotation_rad": shake_rotation_rad,
	}


func reset() -> void:
	_hitstop_remaining = 0.0
	_hitstop_scale = 1.0
	actor_time_scale = 1.0
	trauma = 0.0
	shake_offset = Vector3.ZERO
	shake_rotation_rad = Vector3.ZERO
	fov_offset = 0.0
	_fov_target = 0.0
	_fov_velocity = [0.0]
	landing_dip = 0.0
	_landing_target = 0.0
	_landing_velocity = [0.0]


## Advances local hitstop, Trauma^2 6D Perlin shake, FOV kick, and landing spring using raw_dt.
## Returns {offset: Vector3, rotation_rad: Vector3, actor_time_scale: float, fov_offset: float, landing_dip: float}.
func step(raw_dt: float) -> Dictionary:
	var dt: float = maxf(0.0, raw_dt)
	if dt > 0.0:
		# 1. Local hitstop countdown (keeps camera shake and UI at full frame rate).
		if _hitstop_remaining > 0.0:
			actor_time_scale = _hitstop_scale
			_hitstop_remaining = maxf(0.0, _hitstop_remaining - dt)
			if _hitstop_remaining <= 0.0:
				_hitstop_scale = 1.0
				actor_time_scale = 1.0
		else:
			actor_time_scale = 1.0

		# 2. Trauma^2 6D Perlin camera shake.
		_noise_time += dt * noise_frequency
		var shake_power: float = trauma * trauma
		if shake_power > 0.00001 and _noise != null:
			shake_offset = Vector3(
				_noise.get_noise_2d(_noise_time, _AXIS_SEEDS[0]) * max_offset.x,
				_noise.get_noise_2d(_noise_time, _AXIS_SEEDS[1]) * max_offset.y,
				_noise.get_noise_2d(_noise_time, _AXIS_SEEDS[2]) * max_offset.z
			) * shake_power
			shake_rotation_rad = Vector3(
				_noise.get_noise_2d(_noise_time, _AXIS_SEEDS[3]) * max_rotation_rad.x,
				_noise.get_noise_2d(_noise_time, _AXIS_SEEDS[4]) * max_rotation_rad.y,
				_noise.get_noise_2d(_noise_time, _AXIS_SEEDS[5]) * max_rotation_rad.z
			) * shake_power
		else:
			shake_offset = Vector3.ZERO
			shake_rotation_rad = Vector3.ZERO
		trauma = maxf(0.0, trauma - trauma_decay * dt)

		# 3. Dynamic FOV kick recovery.
		_fov_target = lerpf(_fov_target, 0.0, FeelProfile.damper_exact_alpha(dt, fov_target_half_life))
		fov_offset = clampf(
			FeelProfile.smooth_damp_float(fov_offset, _fov_target, _fov_velocity, fov_return_smooth_time, dt),
			fov_min_offset,
			fov_max_offset
		)
		if absf(fov_offset) < 0.0005 and absf(_fov_target) < 0.0005:
			fov_offset = 0.0
			_fov_target = 0.0
			_fov_velocity[0] = 0.0

		# 4. Landing compression spring recovery.
		_landing_target = lerpf(_landing_target, 0.0, FeelProfile.damper_exact_alpha(dt, landing_target_half_life))
		landing_dip = maxf(
			0.0,
			FeelProfile.smooth_damp_float(landing_dip, _landing_target, _landing_velocity, landing_smooth_time, dt)
		)
		if landing_dip < 0.0002 and _landing_target < 0.0002:
			landing_dip = 0.0
			_landing_target = 0.0
			_landing_velocity[0] = 0.0

	return {
		"offset": shake_offset,
		"rotation_rad": shake_rotation_rad,
		"actor_time_scale": actor_time_scale,
		"fov_offset": fov_offset,
		"landing_dip": landing_dip,
	}
