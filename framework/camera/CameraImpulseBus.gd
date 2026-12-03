class_name CameraImpulseBus
extends RefCounted
## Lightweight global static impulse bus (no Autoload required; plug-and-play in levels & unit tests).
## Maintains active ImpulseEvents with ADSR-style envelope and spatial distance attenuation.


class ImpulseEvent extends RefCounted:
	var origin: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var radius: float = 1.0
	var dissipation_distance: float = 25.0
	var attack_time: float = 0.02
	var sustain_time: float = 0.05
	var decay_time: float = 0.3
	var trauma: float = 0.5
	var channel_mask: int = 1
	var elapsed: float = 0.0


	func total_duration() -> float:
		return maxf(attack_time, 0.0) + maxf(sustain_time, 0.0) + maxf(decay_time, 0.0)


	func is_finished() -> bool:
		return elapsed >= total_duration()


	func get_envelope() -> float:
		var atk: float = maxf(attack_time, 0.0)
		var sus: float = maxf(sustain_time, 0.0)
		var dec: float = maxf(decay_time, 0.0)
		var total: float = atk + sus + dec
		if total <= 0.0 or elapsed < 0.0 or elapsed >= total:
			return 0.0
		if atk > 0.0 and elapsed < atk:
			return clampf(elapsed / atk, 0.0, 1.0)
		if elapsed < atk + sus:
			return 1.0
		if dec <= 0.0:
			return 0.0
		var decay_t: float = clampf((elapsed - atk - sus) / dec, 0.0, 1.0)
		var remaining: float = 1.0 - decay_t
		return remaining * remaining


static var _events: Array[ImpulseEvent] = []


static func emit_impulse(
	origin: Vector3,
	velocity: Vector3,
	radius: float = 1.0,
	dissipation_distance: float = 25.0,
	attack_time: float = 0.02,
	sustain_time: float = 0.05,
	decay_time: float = 0.3,
	trauma: float = 0.5,
	channel_mask: int = 1
) -> ImpulseEvent:
	var ev: ImpulseEvent = ImpulseEvent.new()
	ev.origin = origin
	ev.velocity = velocity
	ev.radius = maxf(radius, 0.0)
	ev.dissipation_distance = maxf(dissipation_distance, 0.0)
	ev.attack_time = maxf(attack_time, 0.0)
	ev.sustain_time = maxf(sustain_time, 0.0)
	ev.decay_time = maxf(decay_time, 0.0)
	ev.trauma = clampf(trauma, 0.0, 1.0)
	ev.channel_mask = channel_mask
	ev.elapsed = 0.0
	_events.append(ev)
	return ev


static func step_all(dt: float) -> void:
	if dt <= 0.0:
		return
	var i: int = _events.size() - 1
	while i >= 0:
		var ev: ImpulseEvent = _events[i]
		ev.elapsed += dt
		if ev.is_finished():
			_events.remove_at(i)
		i -= 1


static func sample_at(listener_pos: Vector3, channel_mask: int = 1) -> Dictionary:
	var total_offset: Vector3 = Vector3.ZERO
	var total_trauma: float = 0.0

	for ev: ImpulseEvent in _events:
		if (ev.channel_mask & channel_mask) == 0:
			continue
		if ev.is_finished():
			continue

		var env: float = ev.get_envelope()
		if env <= 0.0:
			continue

		var atten: float = _compute_attenuation(listener_pos, ev)
		if atten <= 0.0:
			continue

		total_offset += ev.velocity * env * atten
		total_trauma += ev.trauma * env * atten

	return {
		"position_offset": total_offset,
		"trauma_add": clampf(total_trauma, 0.0, 1.0),
	}


static func clear_all() -> void:
	_events.clear()


static func get_active_count() -> int:
	return _events.size()


static func _compute_attenuation(listener_pos: Vector3, ev: ImpulseEvent) -> float:
	var dist: float = listener_pos.distance_to(ev.origin)
	if dist <= ev.radius:
		return 1.0
	if ev.dissipation_distance <= 0.0:
		return 0.0
	var normalized: float = 1.0 - (dist - ev.radius) / ev.dissipation_distance
	var clamped: float = clampf(normalized, 0.0, 1.0)
	return clamped * clamped
