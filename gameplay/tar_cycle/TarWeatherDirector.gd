extends Node
## 单一全局权威黑焦油天气与流向过渡导演（Autoload 单例）
## 固定场景干爽开局 (CLEAR: 0.0) -> 突发悬浮微粒与降雨前奏 (PRE_RAIN_MOTES)
## -> 沿烘焙流向 0->1 快速平滑过渡 (RAIN_SWEEP) -> 饱和积液态 (SATURATED)。

enum Phase {
	CLEAR = 0,
	PRE_RAIN_MOTES = 1,
	RAIN_SWEEP = 2,
	SATURATED = 3,
}

signal phase_changed(new_phase: Phase, old_phase: Phase)
signal weather_updated(rain_intensity: float, flow_progress: float)

const DEFAULT_EXCLUSION_MIN := Vector3(-9999.0, -9999.0, -9999.0)
const DEFAULT_EXCLUSION_MAX := Vector3(-9998.0, -9998.0, -9998.0)
const DEFAULT_FLOW_BOUNDS_MIN := Vector3(-16.0, -2.0, -24.0)
const DEFAULT_FLOW_BOUNDS_MAX := Vector3(16.0, 6.0, 16.0)
const DRY_TAR_HEIGHT := -0.08
const MAX_TAR_HEIGHT := 0.16

var phase: Phase = Phase.CLEAR
var rain_intensity: float = 0.0
var flow_progress: float = 0.0
var seep_strength: float = 0.0
var tar_height: float = DRY_TAR_HEIGHT
var flow_bounds_min: Vector3 = DEFAULT_FLOW_BOUNDS_MIN
var flow_bounds_max: Vector3 = DEFAULT_FLOW_BOUNDS_MAX

var _pre_rain_sec: float = 2.5
var _sweep_sec: float = 8.0
var _phase_elapsed: float = 0.0
var _exclusions: Array[AABB] = []

# 脏值缓存：仅在值真正变化时调用 RenderingServer.global_shader_parameter_set()
var _pushed_initialized: bool = false
var _last_rain_intensity: float = -1.0
var _last_flow_progress: float = -1.0
var _last_tar_progress: float = -1.0
var _last_seep_strength: float = -1.0
var _last_tar_height: float = -999.0
var _last_bounds_min: Vector3 = Vector3(INF, INF, INF)
var _last_bounds_max: Vector3 = Vector3(INF, INF, INF)
var _known_globals: Dictionary = {}


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	reset_to_clear()


func _exit_tree() -> void:
	_reset_all_global_shader_params()


func _set_global_param_if_registered(param_name: StringName, value: Variant) -> void:
	if not _known_globals.has(param_name):
		_known_globals[param_name] = ProjectSettings.has_setting("shader_globals/" + String(param_name))
	if bool(_known_globals[param_name]):
		RenderingServer.global_shader_parameter_set(param_name, value)


func reset_to_clear() -> void:
	var old_phase := phase
	phase = Phase.CLEAR
	_phase_elapsed = 0.0
	rain_intensity = 0.0
	flow_progress = 0.0
	seep_strength = 0.0
	tar_height = DRY_TAR_HEIGHT
	_sync_global_shader_params(true)
	if old_phase != phase:
		phase_changed.emit(phase, old_phase)
	weather_updated.emit(rain_intensity, flow_progress)


func start_rain_sequence(pre_rain_sec: float = 2.5, sweep_sec: float = 8.0) -> void:
	_pre_rain_sec = maxf(pre_rain_sec, 0.0)
	_sweep_sec = maxf(sweep_sec, 0.05)
	_phase_elapsed = 0.0
	var old_phase := phase
	if _pre_rain_sec > 0.001:
		phase = Phase.PRE_RAIN_MOTES
		rain_intensity = maxf(rain_intensity, 0.05)
		flow_progress = 0.0
		seep_strength = 0.0
		tar_height = DRY_TAR_HEIGHT
	else:
		phase = Phase.RAIN_SWEEP
		rain_intensity = maxf(rain_intensity, 0.35)
		flow_progress = 0.0
		seep_strength = 0.0
		tar_height = DRY_TAR_HEIGHT
	_sync_global_shader_params(false)
	if old_phase != phase:
		phase_changed.emit(phase, old_phase)
	weather_updated.emit(rain_intensity, flow_progress)


func set_progress_direct(rain_t: float, flow_t: float) -> void:
	var old_phase := phase
	rain_intensity = clampf(rain_t, 0.0, 1.0)
	flow_progress = clampf(flow_t, 0.0, 1.0)
	seep_strength = flow_progress
	tar_height = DRY_TAR_HEIGHT if flow_progress <= 0.001 else lerpf(DRY_TAR_HEIGHT, MAX_TAR_HEIGHT, smoothstep(0.0, 1.0, flow_progress))

	if rain_intensity <= 0.001 and flow_progress <= 0.001:
		phase = Phase.CLEAR
		_phase_elapsed = 0.0
	elif flow_progress >= 0.999:
		phase = Phase.SATURATED
		_phase_elapsed = _sweep_sec
	elif flow_progress > 0.001:
		phase = Phase.RAIN_SWEEP
		_phase_elapsed = flow_progress * _sweep_sec
	else:
		phase = Phase.PRE_RAIN_MOTES
		_phase_elapsed = clampf(rain_intensity / 0.35, 0.0, 1.0) * _pre_rain_sec

	_sync_global_shader_params(false)
	if old_phase != phase:
		phase_changed.emit(phase, old_phase)
	weather_updated.emit(rain_intensity, flow_progress)


func register_exclusion_aabb(aabb: AABB) -> void:
	if aabb.size.x <= 0.0 or aabb.size.y <= 0.0 or aabb.size.z <= 0.0:
		return
	for existing in _exclusions:
		if existing.position.is_equal_approx(aabb.position) and existing.size.is_equal_approx(aabb.size):
			return
	_exclusions.append(aabb)


func clear_exclusions() -> void:
	_exclusions.clear()


func is_point_sheltered(world_pos: Vector3) -> bool:
	for aabb in _exclusions:
		if aabb.has_point(world_pos):
			return true
	return false


func get_primary_exclusion_aabb() -> AABB:
	if not _exclusions.is_empty():
		return _exclusions[0]
	return AABB(DEFAULT_EXCLUSION_MIN, Vector3.ONE)


func has_exclusions() -> bool:
	return not _exclusions.is_empty()


func is_splash_active() -> bool:
	return phase != Phase.CLEAR or rain_intensity > 0.01 or flow_progress > 0.01


func set_flow_bounds(min_p: Vector3, max_p: Vector3) -> void:
	flow_bounds_min = min_p
	flow_bounds_max = max_p
	_sync_global_shader_params(false)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	match phase:
		Phase.CLEAR:
			return
		Phase.PRE_RAIN_MOTES:
			_phase_elapsed += delta
			var u := clampf(_phase_elapsed / maxf(_pre_rain_sec, 0.001), 0.0, 1.0)
			rain_intensity = lerpf(0.05, 0.35, smoothstep(0.0, 1.0, u))
			flow_progress = 0.0
			seep_strength = 0.0
			tar_height = DRY_TAR_HEIGHT
			_sync_global_shader_params(false)
			weather_updated.emit(rain_intensity, flow_progress)
			if u >= 1.0:
				var old_p := phase
				phase = Phase.RAIN_SWEEP
				_phase_elapsed = 0.0
				phase_changed.emit(phase, old_p)
		Phase.RAIN_SWEEP:
			_phase_elapsed += delta
			var u := clampf(_phase_elapsed / maxf(_sweep_sec, 0.001), 0.0, 1.0)
			rain_intensity = lerpf(0.35, 1.0, smoothstep(0.0, 0.35, u))
			flow_progress = smoothstep(0.0, 1.0, u)
			seep_strength = flow_progress
			tar_height = lerpf(DRY_TAR_HEIGHT, MAX_TAR_HEIGHT, smoothstep(0.20, 1.0, flow_progress))
			_sync_global_shader_params(false)
			weather_updated.emit(rain_intensity, flow_progress)
			if u >= 1.0:
				var old_p := phase
				phase = Phase.SATURATED
				phase_changed.emit(phase, old_p)
		Phase.SATURATED:
			if not is_equal_approx(rain_intensity, 1.0) or not is_equal_approx(flow_progress, 1.0):
				rain_intensity = 1.0
				flow_progress = 1.0
				seep_strength = 1.0
				tar_height = MAX_TAR_HEIGHT
				_sync_global_shader_params(false)


func _sync_global_shader_params(force: bool) -> void:
	if force or not _pushed_initialized or not is_equal_approx(rain_intensity, _last_rain_intensity):
		_set_global_param_if_registered(&"tar_rain_intensity", rain_intensity)
		_last_rain_intensity = rain_intensity

	if force or not _pushed_initialized or not is_equal_approx(flow_progress, _last_flow_progress):
		_set_global_param_if_registered(&"tar_flow_progress", flow_progress)
		_last_flow_progress = flow_progress

	if force or not _pushed_initialized or not is_equal_approx(flow_progress, _last_tar_progress):
		_set_global_param_if_registered(&"tar_progress", flow_progress)
		_last_tar_progress = flow_progress

	if force or not _pushed_initialized or not is_equal_approx(seep_strength, _last_seep_strength):
		_set_global_param_if_registered(&"tar_seep_strength", seep_strength)
		_last_seep_strength = seep_strength

	if force or not _pushed_initialized or not is_equal_approx(tar_height, _last_tar_height):
		_set_global_param_if_registered(&"tar_height", tar_height)
		_last_tar_height = tar_height

	if force or not _pushed_initialized or not flow_bounds_min.is_equal_approx(_last_bounds_min):
		_set_global_param_if_registered(&"tar_flow_bounds_min", flow_bounds_min)
		_last_bounds_min = flow_bounds_min

	if force or not _pushed_initialized or not flow_bounds_max.is_equal_approx(_last_bounds_max):
		_set_global_param_if_registered(&"tar_flow_bounds_max", flow_bounds_max)
		_last_bounds_max = flow_bounds_max

	_pushed_initialized = true


func _reset_all_global_shader_params() -> void:
	_set_global_param_if_registered(&"tar_rain_intensity", 0.0)
	_set_global_param_if_registered(&"tar_flow_progress", 0.0)
	_set_global_param_if_registered(&"tar_progress", 0.0)
	_set_global_param_if_registered(&"tar_seep_strength", 0.0)
	_set_global_param_if_registered(&"tar_height", DRY_TAR_HEIGHT)
	_set_global_param_if_registered(&"tar_flow_bounds_min", DEFAULT_FLOW_BOUNDS_MIN)
	_set_global_param_if_registered(&"tar_flow_bounds_max", DEFAULT_FLOW_BOUNDS_MAX)
	_pushed_initialized = false
