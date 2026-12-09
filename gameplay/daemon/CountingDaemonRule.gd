extends WorldRuleSystem
class_name CountingDaemonRule
## Resident rule D-04 (Daemon · Counting-Loop Stalker Process).
## Wakes wherever any `counting_daemon` or `scatter_supply` stands.
## Runs at PHASE_DAEMON (90). One-press `throw_scatter` (after refilling from ScatterSupply3D)
## immediately interrupts engaging daemons, luring them to crouch and count for 12s—usable both
## to escape and to hold down pressure plates or trap daemons inside a P-07 flash-freeze zone.

signal scatter_picked(supply_id: String, charges: int)
signal scatter_thrown(at: Vector3, charges_left: int)
signal daemon_state_changed(daemon_id: String, state: String)

const RULE_ID := "D-04"
const TITLE_ZH := "计数进程 · 撒币停摆"
const TITLE_EN := "Counting daemon · scatter stall"
const TAGS := ["counting_daemon", "scatter_supply"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var daemons: Array[CountingDaemon3D] = []
var supplies: Array[ScatterSupply3D] = []

var scatter_charges := 0
var daemon_states: Dictionary = {}      # did -> "PATROL" | "ENGAGE" | "COUNTING" | "COOLDOWN" | "FROZEN"
var daemon_stall_left: Dictionary = {}  # did -> float
var daemon_cooldown: Dictionary = {}    # did -> float
var daemon_target_pos: Dictionary = {}  # did -> Vector3
var active_piles: Array[Dictionary] = []

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_DAEMON

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	daemons.clear()
	supplies.clear()
	scatter_charges = 0
	daemon_states.clear()
	daemon_stall_left.clear()
	daemon_cooldown.clear()
	daemon_target_pos.clear()
	active_piles.clear()

	for n in nodes:
		if n is CountingDaemon3D:
			var d := n as CountingDaemon3D
			daemons.append(d)
			var did := d.fact_id()
			daemon_states[did] = "PATROL"
			daemon_stall_left[did] = 0.0
			daemon_cooldown[did] = 0.0
			daemon_target_pos[did] = d.global_position
		elif n is ScatterSupply3D:
			supplies.append(n as ScatterSupply3D)

func reset_all() -> void:
	scatter_charges = 0
	active_piles.clear()
	for d in daemons:
		var did := d.fact_id()
		daemon_states[did] = "PATROL"
		daemon_stall_left[did] = 0.0
		daemon_cooldown[did] = 0.0
		daemon_target_pos[did] = d.home_position
		d.reset_state()

func _find_supply(sid: String) -> ScatterSupply3D:
	for s in supplies:
		if s.fact_id() == sid:
			return s
	return null

func _player_pos() -> Vector3:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p.global_position
	return Vector3.ZERO

func _set_state(d: CountingDaemon3D, next_state: String) -> void:
	var did := d.fact_id()
	if str(daemon_states.get(did, "")) == next_state:
		return
	daemon_states[did] = next_state
	d.set_visual_state(next_state)
	daemon_state_changed.emit(did, next_state)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("pickup_scatter:"):
		return _act_pickup(action_id.substr(15))
	if action_id == "throw_scatter":
		return _act_throw(_player_pos())
	if action_id.begins_with("throw_scatter:"):
		var parts := action_id.substr(14).split(",")
		if parts.size() >= 2:
			return _act_throw(Vector3(float(parts[0]), 0.0, float(parts[1])))
		return _act_throw(_player_pos())
	return false

func _act_pickup(sid: String) -> bool:
	var s := _find_supply(sid)
	if s == null or not s.is_inside_tree():
		return false
	scatter_charges = maxi(scatter_charges, s.refill_charges)
	_play(Sound.lamp_click(), s.global_position, -6.0)
	scatter_picked.emit(sid, scatter_charges)
	return true

func _act_throw(at_pos: Vector3) -> bool:
	if scatter_charges <= 0:
		_play(Sound.thud(), at_pos, -6.0)
		return true
	scatter_charges -= 1
	active_piles.append({"pos": at_pos, "ttl": 16.0})
	_play(Sound.latch(), at_pos, -5.0)

	for d in daemons:
		if not d.is_inside_tree():
			continue
		var did := d.fact_id()
		if str(daemon_states.get(did, "")) == "FROZEN":
			continue
		var dist := Vector2(d.global_position.x - at_pos.x, d.global_position.z - at_pos.z).length()
		if dist <= d.attract_radius:
			daemon_target_pos[did] = at_pos
			daemon_stall_left[did] = d.stall_duration
			daemon_cooldown[did] = 0.0
			_set_state(d, "COUNTING")

	scatter_thrown.emit(at_pos, scatter_charges)
	return true

func _is_daemon_frozen_by_p07(d: CountingDaemon3D) -> bool:
	var zk := d.freeze_zone_key()
	if zk == "" or host == null:
		return false
	if not bool(host.fact("supercooled_frozen_" + zk, false)):
		return false
	var p07 := host.system("P-07")
	if p07 != null:
		var z = p07._find_zone(zk)
		if z != null and z.contains_point(d.global_position):
			return true
	return false

func step(delta: float) -> void:
	if suspended:
		return

	# Tick active scatter piles
	var kept: Array[Dictionary] = []
	for pile in active_piles:
		var ttl := float(pile.get("ttl", 0.0)) - delta
		if ttl > 0.0:
			pile["ttl"] = ttl
			kept.append(pile)
	active_piles = kept

	var ppos := _player_pos()
	for d in daemons:
		if not d.is_inside_tree():
			continue
		var did := d.fact_id()
		var st := str(daemon_states.get(did, "PATROL"))
		if st == "FROZEN":
			continue

		if _is_daemon_frozen_by_p07(d):
			daemon_stall_left[did] = 0.0
			_set_state(d, "FROZEN")
			_play(Sound.latch(), d.global_position, -4.0)
			continue

		if st == "COUNTING":
			var target: Vector3 = daemon_target_pos.get(did, d.global_position)
			var to_t := Vector3(target.x - d.global_position.x, 0.0, target.z - d.global_position.z)
			if to_t.length() > 0.12:
				d.global_position += to_t.normalized() * minf(to_t.length(), d.move_speed * 2.5 * delta)
			var rem := maxf(0.0, float(daemon_stall_left.get(did, 0.0)) - delta)
			daemon_stall_left[did] = rem
			if rem == 0.0:
				daemon_cooldown[did] = 2.5
				_set_state(d, "COOLDOWN")
		elif st == "COOLDOWN":
			var cd := maxf(0.0, float(daemon_cooldown.get(did, 0.0)) - delta)
			daemon_cooldown[did] = cd
			if cd == 0.0:
				_set_state(d, "PATROL")
		else:
			var dist_p := Vector2(ppos.x - d.global_position.x, ppos.z - d.global_position.z).length()
			if dist_p <= d.detect_radius:
				_set_state(d, "ENGAGE")
				var standoff := maxf(0.5, d.min_player_distance)
				if dist_p > standoff:
					var dir := Vector3(ppos.x - d.global_position.x, 0.0, ppos.z - d.global_position.z).normalized()
					d.global_position += dir * minf(dist_p - standoff, d.move_speed * delta)
			else:
				_set_state(d, "PATROL")

func facts() -> Dictionary:
	var out := {}
	var any_stalled := false
	var any_engaged := false
	out["scatter_charges"] = scatter_charges
	for d in daemons:
		var did := d.fact_id()
		var st := str(daemon_states.get(did, "PATROL"))
		if st == "COUNTING" or st == "FROZEN":
			any_stalled = true
		if st == "ENGAGE":
			any_engaged = true
		out["daemon_state_" + did] = st
		out["daemon_stall_left_" + did] = float(daemon_stall_left.get(did, 0.0))
		out["daemon_on_plate_" + did] = d.is_on_plate()
		out["daemon_frozen_" + did] = (st == "FROZEN")
	out["counting_daemon_stalled"] = any_stalled
	out["daemon_counting_trap"] = any_engaged
	return out

func capture() -> Dictionary:
	var positions := {}
	for d in daemons:
		positions[d.fact_id()] = d.global_position
	return {
		"scatter_charges": scatter_charges,
		"daemon_states": daemon_states.duplicate(),
		"daemon_stall_left": daemon_stall_left.duplicate(),
		"positions": positions,
	}

func restore(snap: Dictionary) -> void:
	scatter_charges = int(snap.get("scatter_charges", 0))
	daemon_states = (snap.get("daemon_states", {}) as Dictionary).duplicate()
	daemon_stall_left = (snap.get("daemon_stall_left", {}) as Dictionary).duplicate()
	var positions: Dictionary = snap.get("positions", {})
	for d in daemons:
		var did := d.fact_id()
		if positions.has(did):
			d.global_position = positions[did]
		d.set_visual_state(str(daemon_states.get(did, "PATROL")))

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_daemons := {}
	var seen_supplies := {}
	for d in daemons:
		out.append_array(d.rule_warnings())
		var did := d.fact_id()
		if seen_daemons.has(did):
			out.append("D-04: duplicate CountingDaemon3D daemon_id '%s'." % did)
		seen_daemons[did] = true
	for s in supplies:
		out.append_array(s.rule_warnings())
		var sid := s.fact_id()
		if seen_supplies.has(sid):
			out.append("D-04: duplicate ScatterSupply3D supply_id '%s'." % sid)
		seen_supplies[sid] = true
	if not daemons.is_empty() and supplies.is_empty():
		out.append("D-04: level has CountingDaemon3D but no ScatterSupply3D (anti-softlock coin/seed supply required).")
	return out

func describe() -> String:
	var parts := PackedStringArray(["charges=%d" % scatter_charges])
	for d in daemons:
		var did := d.fact_id()
		parts.append("%s:%s" % [did, str(daemon_states.get(did, "PATROL"))])
	return ", ".join(parts)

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
