class_name ActionInputBuffer
extends RefCounted
## Timed action input buffer, explicit UE5-Soulslike animation window latch,
## coyote-time tracker (with grounded reset fix), and variable jump gravity helper.

const Tuning := preload("res://gameplay/player/GameFeel.tres")

var coyote_duration: float = Tuning.movement.coyote_time
var airborne_elapsed: float = 0.0

var _buffered: Dictionary = {}
var _open_windows: Dictionary = {}
var _coyote_consumed: bool = false


func _init(p_coyote_duration: float = Tuning.movement.coyote_time) -> void:
	coyote_duration = maxf(0.0, p_coyote_duration)


## Buffers an action for window_sec seconds (retains the longer remaining window if already buffered).
func buffer_action(action: StringName, window_sec: float = Tuning.movement.action_buffer) -> void:
	if action == &"" or window_sec <= 0.0:
		return
	var existing: float = float(_buffered.get(action, 0.0))
	_buffered[action] = maxf(existing, window_sec)


func has_buffered(action: StringName) -> bool:
	return float(_buffered.get(action, 0.0)) > 0.0


func get_remaining(action: StringName) -> float:
	return maxf(0.0, float(_buffered.get(action, 0.0)))


func consume_action(action: StringName) -> bool:
	if not has_buffered(action):
		return false
	_buffered.erase(action)
	return true


func tick(dt: float) -> void:
	if dt <= 0.0 or _buffered.is_empty():
		return
	var expired: Array[StringName] = []
	for key in _buffered.keys():
		var action_key: StringName = key as StringName
		var rem: float = float(_buffered[action_key]) - dt
		if rem <= 0.0:
			expired.append(action_key)
		else:
			_buffered[action_key] = rem
	for action_key in expired:
		_buffered.erase(action_key)


func clear(action: StringName = &"") -> void:
	if action == &"":
		_buffered.clear()
	else:
		_buffered.erase(action)


## Opens an explicit animation/cancel window for Soulslike buffered consumption.
func open_window(window_name: StringName) -> void:
	if window_name == &"":
		return
	_open_windows[window_name] = true


func close_window(window_name: StringName) -> void:
	if window_name == &"":
		return
	_open_windows.erase(window_name)


func clear_windows() -> void:
	_open_windows.clear()


func is_window_open(window_name: StringName) -> bool:
	return bool(_open_windows.get(window_name, false))


func try_consume_in_window(action: StringName, window_name: StringName) -> bool:
	if not is_window_open(window_name):
		return false
	return consume_action(action)


## Tracks grounded state for coyote time. Resets airborne_elapsed = 0.0 whenever grounded.
func update_grounded(is_grounded: bool, dt: float) -> void:
	if is_grounded:
		airborne_elapsed = 0.0
		_coyote_consumed = false
	elif dt > 0.0:
		airborne_elapsed += dt


## Grants a bounded coyote jump grace window (e.g., on swing/ball/ladder dismount).
func grant_coyote_grace(duration: float = -1.0) -> void:
	var target_dur: float = coyote_duration if duration < 0.0 else maxf(0.0, duration)
	if target_dur <= 0.0:
		return
	if target_dur > coyote_duration:
		coyote_duration = target_dur
	_coyote_consumed = false
	airborne_elapsed = maxf(0.0, coyote_duration - target_dur)


func can_coyote_jump() -> bool:
	return (not _coyote_consumed) and airborne_elapsed <= coyote_duration


func consume_coyote() -> void:
	_coyote_consumed = true
	airborne_elapsed = maxf(airborne_elapsed, coyote_duration + 1.0)


## Computes variable jump-height gravity multiplier based on vertical velocity and jump hold state.
static func compute_jump_gravity_scale(
	vy: float,
	jump_held: bool,
	rise_mult: float = 1.0,
	fall_mult: float = 1.85,
	low_jump_mult: float = 2.4
) -> float:
	if vy < 0.0:
		return fall_mult
	if vy > 0.0 and not jump_held:
		return low_jump_mult
	return rise_mult
