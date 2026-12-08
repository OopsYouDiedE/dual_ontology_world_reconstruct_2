extends WorldRuleSystem
class_name PendulumRule
## Resident rule T-01 (L3 · Temporal causality — 12.24m Foucault pendulum & double-tick warp).
## Wakes wherever any `temporal_pendulum`, `temporal_sync_point`, or `temporal_gate` stands.
## Runs at PHASE_WORLD (50) so FactSwitch3D and TemporalGate3D read `pendulum_double_tick`
## and `temporal_gate_warped_<gate>` in the same physics step.

signal double_tick_changed(pendulum_id: String, active: bool)
signal watch_synced_changed(pendulum_id: String, synced: bool, offset: int)
signal gate_pushed(gate_id: String, warped: bool)

const RULE_ID := "T-01"
const TITLE_ZH := "傅科摆共振 · 怀表双跳"
const TITLE_EN := "Foucault pendulum · double-tick warp"
const TAGS := ["temporal_pendulum", "temporal_sync_point", "temporal_gate"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var pendulums: Array[TemporalPendulum3D] = []
var sync_points: Array[PocketWatchSyncPoint3D] = []
var gates: Array[TemporalGate3D] = []

var double_tick_left: Dictionary = {}  # pendulum_id -> float seconds remaining
var watch_synced: Dictionary = {}      # pendulum_id -> bool
var watch_offset: Dictionary = {}      # pendulum_id -> int (0 = normal, 1 = manually offset)
var gate_warped: Dictionary = {}       # gate_id -> bool
var sounds := true

var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	pendulums.clear()
	sync_points.clear()
	gates.clear()
	double_tick_left.clear()
	watch_synced.clear()
	watch_offset.clear()
	gate_warped.clear()

	for n in nodes:
		if n is TemporalPendulum3D:
			pendulums.append(n)
		elif n is PocketWatchSyncPoint3D:
			sync_points.append(n)
		elif n is TemporalGate3D:
			gates.append(n)

	for p in pendulums:
		var pid := p.fact_id()
		double_tick_left[pid] = 0.0
		watch_synced[pid] = false
		watch_offset[pid] = 0
	for g in gates:
		gate_warped[g.fact_id()] = false

func reset_all() -> void:
	for p in pendulums:
		var pid := p.fact_id()
		p.phase = 0.0
		p.half_cycle_count = 0
		p.set_double_tick_visual(false)
		double_tick_left[pid] = 0.0
		watch_synced[pid] = false
		watch_offset[pid] = 0
	for g in gates:
		gate_warped[g.fact_id()] = false

func pendulum_by_id(pid: String) -> TemporalPendulum3D:
	for p in pendulums:
		if p.fact_id() == pid:
			return p
	return null

func gate_by_id(gid: String) -> TemporalGate3D:
	for g in gates:
		if g.fact_id() == gid:
			return g
	return null

func is_double_tick(pid: String) -> bool:
	return float(double_tick_left.get(pid, 0.0)) > 0.0

func step(delta: float) -> void:
	if suspended:
		return
	for p in pendulums:
		if not p.is_inside_tree():
			continue
		var pid := p.fact_id()
		var was_active := is_double_tick(pid)
		var rem := maxf(0.0, float(double_tick_left.get(pid, 0.0)) - delta)
		var crossed := p.advance_phase(delta)
		if crossed:
			var off := int(watch_offset.get(pid, 0))
			var should_double := (p.is_drifting() or off != 0) and (p.half_cycle_count % maxi(1, p.double_tick_every_n_half_cycles) == 0)
			if should_double:
				rem = p.double_tick_duration_s
				_play(Sound.latch(), p.global_position + Vector3(0.0, 1.2, 0.0), -6.0)
			else:
				_play(Sound.lamp_click(), p.global_position + Vector3(0.0, 1.2, 0.0), -12.0)
		double_tick_left[pid] = rem
		var now_active := rem > 0.0
		if now_active != was_active:
			p.set_double_tick_visual(now_active)
			double_tick_changed.emit(pid, now_active)

func handle_action(action_id: String) -> bool:
	if action_id == "sync_watch" or action_id.begins_with("sync_watch:"):
		var pid := action_id.substr(11) if action_id.begins_with("sync_watch:") else _default_pendulum_id()
		return _act_sync_watch(pid)
	if action_id == "offset_watch" or action_id.begins_with("offset_watch:"):
		var pid := action_id.substr(13) if action_id.begins_with("offset_watch:") else _default_pendulum_id()
		return _act_offset_watch(pid)
	if action_id.begins_with("push_temporal_gate:"):
		return _act_push_gate(action_id.substr(19))
	return false

func _default_pendulum_id() -> String:
	return pendulums[0].fact_id() if not pendulums.is_empty() else "hall"

func _act_sync_watch(pid: String) -> bool:
	var p := pendulum_by_id(pid)
	if p == null:
		return false
	watch_synced[pid] = true
	watch_offset[pid] = 0
	if not p.is_drifting():
		double_tick_left[pid] = 0.0
		p.set_double_tick_visual(false)
	_play(Sound.lamp_click(), p.global_position, -8.0)
	watch_synced_changed.emit(pid, true, 0)
	return true

func _act_offset_watch(pid: String) -> bool:
	var p := pendulum_by_id(pid)
	if p == null:
		return false
	var next_off := 0 if int(watch_offset.get(pid, 0)) != 0 else 1
	watch_offset[pid] = next_off
	watch_synced[pid] = true
	if next_off != 0:
		# Immediately prime the double-tick resonance window so manual offset feels snappy (no forced wait).
		double_tick_left[pid] = p.double_tick_duration_s
		p.set_double_tick_visual(true)
		double_tick_changed.emit(pid, true)
		_play(Sound.latch(), p.global_position, -6.0)
	else:
		double_tick_left[pid] = 0.0
		p.set_double_tick_visual(false)
		double_tick_changed.emit(pid, false)
		_play(Sound.lamp_click(), p.global_position, -8.0)
	watch_synced_changed.emit(pid, true, next_off)
	return true

func _act_push_gate(gid: String) -> bool:
	var g := gate_by_id(gid)
	if g == null:
		return false
	var pid := g.pendulum_key()
	var dt := is_double_tick(pid) and not g.is_anchor_locked(host.facts)
	var pl := host.player()
	if dt:
		var dst := g.wrong_warp_target_node()
		if pl != null and dst != null:
			pl.global_position = dst.global_position
		gate_warped[gid] = true
		_play(Sound.thud(), g.global_position, -4.0)
		gate_pushed.emit(gid, true)
		return true
	else:
		var dst := g.normal_target_node()
		if pl != null and dst != null:
			pl.global_position = dst.global_position
		_play(Sound.lamp_click(), g.global_position, -6.0)
		gate_pushed.emit(gid, false)
		return true

func facts() -> Dictionary:
	var out := {}
	var any_dt := false
	for p in pendulums:
		var pid := p.fact_id()
		var dt := is_double_tick(pid)
		out["pendulum_double_tick_" + pid] = dt
		out["pendulum_period_" + pid] = p.current_period_s()
		out["pendulum_drifting_" + pid] = p.is_drifting()
		out["watch_synced_" + pid] = bool(watch_synced.get(pid, false))
		out["watch_offset_" + pid] = int(watch_offset.get(pid, 0))
		if dt:
			any_dt = true
	out["pendulum_double_tick"] = any_dt
	for g in gates:
		var gid := g.fact_id()
		out["temporal_gate_warped_" + gid] = bool(gate_warped.get(gid, false))
	return out

func capture() -> Dictionary:
	return {
		"double_tick_left": double_tick_left.duplicate(true),
		"watch_synced": watch_synced.duplicate(true),
		"watch_offset": watch_offset.duplicate(true),
		"gate_warped": gate_warped.duplicate(true),
	}

func restore(snap: Dictionary) -> void:
	if snap.has("double_tick_left"):
		double_tick_left = (snap.double_tick_left as Dictionary).duplicate(true)
	if snap.has("watch_synced"):
		watch_synced = (snap.watch_synced as Dictionary).duplicate(true)
	if snap.has("watch_offset"):
		watch_offset = (snap.watch_offset as Dictionary).duplicate(true)
	if snap.has("gate_warped"):
		gate_warped = (snap.gate_warped as Dictionary).duplicate(true)

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_p := {}
	for p in pendulums:
		out.append_array(p.rule_warnings())
		var pid := p.fact_id()
		if seen_p.has(pid):
			out.append("T-01: duplicate TemporalPendulum3D pendulum_id '%s'." % pid)
		seen_p[pid] = true
		if p.is_drifting():
			var has_sync := false
			for sp in sync_points:
				if sp.fact_id() == pid:
					has_sync = true
					break
			if not has_sync:
				out.append("T-01: drifting pendulum '%s' has no PocketWatchSyncPoint3D in the scene." % pid)
	for sp in sync_points:
		out.append_array(sp.rule_warnings())
		if pendulum_by_id(sp.fact_id()) == null:
			out.append("T-01: PocketWatchSyncPoint3D '%s' references missing pendulum_id '%s'." % [sp.name, sp.fact_id()])
	for g in gates:
		out.append_array(g.rule_warnings())
		if pendulum_by_id(g.pendulum_key()) == null:
			out.append("T-01: TemporalGate3D '%s' references missing pendulum_id '%s'." % [g.name, g.pendulum_key()])
		if g.wrong_warp_target_node() == null:
			out.append("T-01: TemporalGate3D '%s' wrong_warp_target does not resolve to a valid Node3D." % g.name)
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for p in pendulums:
		var pid := p.fact_id()
		parts.append("%s(%.1fs%s off=%d)" % [pid, p.current_period_s(), " DOUBLE!" if is_double_tick(pid) else "", int(watch_offset.get(pid, 0))])
	return ", ".join(parts) if not parts.is_empty() else "no pendulum"

func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if not sounds or not is_inside_tree():
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 5.0
		_voice.max_distance = 35.0
		add_child(_voice)
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.global_position = at
	_voice.play()
