class_name ActionCombatState
extends RefCounted
## Frame-driven action combat state machine with ActionSpec descriptors,
## unified intent arbitration, invulnerability frame queries, and attack lunge magnetism.

enum Phase {
	IDLE,
	STARTUP,
	ACTIVE,
	RECOVERY,
	CANCELABLE,
	DODGING,
	STUNNED,
}

enum {
	START_NOW,
	BUFFER_ONCE,
	REJECT,
}

signal phase_changed(old_phase: int, new_phase: int, action_name: StringName)
signal action_started(action_name: StringName)
signal action_finished(action_name: StringName)


class ActionSpec extends RefCounted:
	var name: StringName = &""
	var startup_sec: float = 0.12
	var active_sec: float = 0.14
	var recovery_sec: float = 0.24
	var cancel_from_sec: float = -1.0
	var iframe_start_sec: float = -1.0
	var iframe_end_sec: float = -1.0
	var stamina_cost: float = 0.0
	var lunge_stop_distance: float = 0.95
	var hitstop_sec: float = 0.05
	var is_dodge: bool = false

	func _init(
		p_name: StringName = &"",
		p_startup_sec: float = 0.12,
		p_active_sec: float = 0.14,
		p_recovery_sec: float = 0.24,
		p_cancel_from_sec: float = -1.0,
		p_iframe_start_sec: float = -1.0,
		p_iframe_end_sec: float = -1.0,
		p_stamina_cost: float = 0.0,
		p_lunge_stop_distance: float = 0.95,
		p_hitstop_sec: float = 0.05,
		p_is_dodge: bool = false
	) -> void:
		name = p_name
		startup_sec = maxf(0.0, p_startup_sec)
		active_sec = maxf(0.0, p_active_sec)
		recovery_sec = maxf(0.0, p_recovery_sec)
		cancel_from_sec = p_cancel_from_sec
		iframe_start_sec = p_iframe_start_sec
		iframe_end_sec = p_iframe_end_sec
		stamina_cost = maxf(0.0, p_stamina_cost)
		lunge_stop_distance = maxf(0.0, p_lunge_stop_distance)
		hitstop_sec = maxf(0.0, p_hitstop_sec)
		is_dodge = p_is_dodge

	func total_duration() -> float:
		return startup_sec + active_sec + recovery_sec


var phase: Phase = Phase.IDLE
var current_action: ActionSpec = null
var elapsed_sec: float = 0.0
var stun_remaining_sec: float = 0.0

var _specs: Dictionary = {}


func register_action(spec: ActionSpec) -> void:
	if spec == null or spec.name == &"":
		return
	_specs[spec.name] = spec


func get_action_spec(action_name: StringName) -> ActionSpec:
	var val: Variant = _specs.get(action_name, null)
	return val as ActionSpec


func has_action(action_name: StringName) -> bool:
	return _specs.has(action_name)


func start_action(action_name: StringName) -> bool:
	var spec: ActionSpec = get_action_spec(action_name)
	if spec == null:
		return false
	if phase == Phase.STUNNED:
		return false
	return start_spec(spec)


func start_spec(spec: ActionSpec) -> bool:
	if spec == null or phase == Phase.STUNNED:
		return false
	current_action = spec
	elapsed_sec = 0.0
	var initial_phase: Phase = _compute_phase_for_elapsed(spec, 0.0)
	_set_phase(initial_phase, spec.name)
	action_started.emit(spec.name)
	return true


func apply_stun(duration_sec: float) -> void:
	if duration_sec <= 0.0:
		return
	var finished_name: StringName = current_action.name if current_action != null else &""
	current_action = null
	elapsed_sec = 0.0
	stun_remaining_sec = maxf(stun_remaining_sec, duration_sec)
	_set_phase(Phase.STUNNED, finished_name)


func reset() -> void:
	current_action = null
	elapsed_sec = 0.0
	stun_remaining_sec = 0.0
	_set_phase(Phase.IDLE, &"")


## Unified intent arbitration returning START_NOW, BUFFER_ONCE, or REJECT.
func resolve_intent(action_name: StringName, allow_cancel: bool = true) -> int:
	if action_name == &"":
		return REJECT
	if not _specs.is_empty() and not _specs.has(action_name):
		return REJECT
	match phase:
		Phase.IDLE:
			return START_NOW
		Phase.CANCELABLE:
			return START_NOW if allow_cancel else BUFFER_ONCE
		Phase.ACTIVE, Phase.RECOVERY, Phase.DODGING:
			return BUFFER_ONCE
		Phase.STARTUP, Phase.STUNNED:
			return REJECT
	return REJECT


func step(dt: float) -> void:
	if dt <= 0.0:
		return

	if phase == Phase.STUNNED:
		stun_remaining_sec -= dt
		if stun_remaining_sec <= 0.0:
			stun_remaining_sec = 0.0
			_set_phase(Phase.IDLE, &"")
		return

	if current_action == null:
		if phase != Phase.IDLE:
			_set_phase(Phase.IDLE, &"")
		return

	elapsed_sec += dt
	var total: float = current_action.total_duration()
	if elapsed_sec >= total:
		var finished_name: StringName = current_action.name
		current_action = null
		elapsed_sec = 0.0
		_set_phase(Phase.IDLE, finished_name)
		action_finished.emit(finished_name)
		return

	var next_phase: Phase = _compute_phase_for_elapsed(current_action, elapsed_sec)
	if next_phase != phase:
		_set_phase(next_phase, current_action.name)


func is_invulnerable() -> bool:
	if current_action == null or phase == Phase.IDLE or phase == Phase.STUNNED:
		return false
	if current_action.iframe_start_sec < 0.0:
		return false
	if current_action.iframe_end_sec <= current_action.iframe_start_sec:
		return false
	return elapsed_sec >= current_action.iframe_start_sec and elapsed_sec < current_action.iframe_end_sec


func is_active() -> bool:
	return phase == Phase.ACTIVE


func is_idle() -> bool:
	return phase == Phase.IDLE


## Computes planar XZ lunge destination toward target_pos, stopping at stop_distance
## and clamping displacement to max_lunge_dist while preserving attacker_pos.y.
static func compute_magnetism_target(
	attacker_pos: Vector3,
	target_pos: Vector3,
	max_lunge_dist: float,
	stop_distance: float = 0.95
) -> Vector3:
	var safe_max: float = maxf(0.0, max_lunge_dist)
	var safe_stop: float = maxf(0.0, stop_distance)
	if safe_max <= 0.0:
		return attacker_pos

	var delta := Vector3(target_pos.x - attacker_pos.x, 0.0, target_pos.z - attacker_pos.z)
	var dist: float = delta.length()
	if dist <= safe_stop or dist <= 0.0001:
		return attacker_pos

	var move_dist: float = minf(dist - safe_stop, safe_max)
	return attacker_pos + (delta / dist) * move_dist


func _compute_phase_for_elapsed(spec: ActionSpec, t: float) -> Phase:
	if spec.cancel_from_sec >= 0.0 and t >= spec.cancel_from_sec:
		return Phase.CANCELABLE
	if spec.is_dodge:
		return Phase.DODGING
	if t < spec.startup_sec:
		return Phase.STARTUP
	if t < spec.startup_sec + spec.active_sec:
		return Phase.ACTIVE
	return Phase.RECOVERY


func _set_phase(new_phase: Phase, action_name: StringName) -> void:
	if new_phase == phase:
		return
	var old_phase: Phase = phase
	phase = new_phase
	phase_changed.emit(int(old_phase), int(new_phase), action_name)
