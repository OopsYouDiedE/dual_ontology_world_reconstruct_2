extends WorldRuleSystem
class_name LinearPatrolRule
## Resident rule D-02 (Daemon · Axis-Aligned Linear Patrol & Folding Screen Corner Snag).
## Wakes wherever any `linear_daemon` or `screen_obstacle` stands.
## Runs at PHASE_DAEMON (90). Deliberately uses an axis-aligned linear stepper (no NavMesh A*)
## so deploying a ScreenObstacle3D across the corridor deterministically triggers `SNAGGED_CORNER`
## until high-frequency vibration collapses the screen after its durability (10s / 18s).

signal screen_toggled(screen_id: String, deployed: bool)
signal screen_collapsed_signal(screen_id: String)
signal daemon_state_changed(daemon_id: String, state: String)

const RULE_ID := "D-02"
const TITLE_ZH := "直线巡检 · 屏风卡角"
const TITLE_EN := "Linear patrol · screen snag"
const TAGS := ["linear_daemon", "screen_obstacle"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var daemons: Array[LinearPatrolDaemon3D] = []
var screens: Array[ScreenObstacle3D] = []

var daemon_states: Dictionary = {}     # did -> "PATROL" | "CHARGE" | "SNAGGED_CORNER" | "RECOVERY"
var daemon_dirs: Dictionary = {}       # did -> float (+1.0 / -1.0)
var snagged_screen_id: Dictionary = {} # did -> screen_id
var recovery_left: Dictionary = {}     # did -> float

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_DAEMON

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	daemons.clear()
	screens.clear()
	daemon_states.clear()
	daemon_dirs.clear()
	snagged_screen_id.clear()
	recovery_left.clear()

	for n in nodes:
		if n is LinearPatrolDaemon3D:
			var d := n as LinearPatrolDaemon3D
			daemons.append(d)
			var did := d.fact_id()
			daemon_states[did] = "PATROL"
			daemon_dirs[did] = 1.0
			snagged_screen_id[did] = ""
			recovery_left[did] = 0.0
		elif n is ScreenObstacle3D:
			screens.append(n as ScreenObstacle3D)

func reset_all() -> void:
	for d in daemons:
		var did := d.fact_id()
		daemon_states[did] = "PATROL"
		daemon_dirs[did] = 1.0
		snagged_screen_id[did] = ""
		recovery_left[did] = 0.0
		d.reset_state()
	for s in screens:
		s.reset_state()

func _find_screen(sid: String) -> ScreenObstacle3D:
	for s in screens:
		if s.fact_id() == sid:
			return s
	return null

func _player_pos() -> Vector3:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p.global_position
	return Vector3.ZERO

func _set_state(d: LinearPatrolDaemon3D, next_state: String) -> void:
	var did := d.fact_id()
	if str(daemon_states.get(did, "")) == next_state:
		return
	daemon_states[did] = next_state
	d.set_visual_state(next_state)
	daemon_state_changed.emit(did, next_state)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("toggle_screen:"):
		return _act_toggle_screen(action_id.substr(14))
	return false

func _act_toggle_screen(sid: String) -> bool:
	var s := _find_screen(sid)
	if s == null or not s.is_inside_tree():
		return false
	if s.collapsed:
		s.set_collapsed(false)
		s.deployed = true
		s.hp_left = s.durability
	else:
		s.deployed = not s.deployed
		if s.deployed:
			s.hp_left = s.durability
		else:
			for d in daemons:
				var did := d.fact_id()
				if str(snagged_screen_id.get(did, "")) == sid:
					snagged_screen_id[did] = ""
					_set_state(d, "PATROL")
	_play(Sound.latch() if s.deployed else Sound.lamp_click(), s.global_position, -6.0)
	screen_toggled.emit(sid, s.deployed)
	return true

func _find_blocking_screen(d: LinearPatrolDaemon3D, next_pos: Vector3) -> ScreenObstacle3D:
	for s in screens:
		if not s.is_inside_tree() or not s.deployed or s.collapsed:
			continue
		var sp := s.global_position
		var dist_now := Vector2(d.global_position.x - sp.x, d.global_position.z - sp.z).length()
		var dist_next := Vector2(next_pos.x - sp.x, next_pos.z - sp.z).length()
		if minf(dist_now, dist_next) <= d.snag_radius:
			return s
	return null

func step(delta: float) -> void:
	if suspended:
		return
	var ppos := _player_pos()

	for d in daemons:
		if not d.is_inside_tree():
			continue
		var did := d.fact_id()
		var st := str(daemon_states.get(did, "PATROL"))

		if st == "SNAGGED_CORNER":
			var sid := str(snagged_screen_id.get(did, ""))
			var s := _find_screen(sid)
			if s == null or not s.deployed or s.collapsed:
				snagged_screen_id[did] = ""
				recovery_left[did] = 0.8
				_set_state(d, "RECOVERY")
			else:
				s.hp_left = maxf(0.0, s.hp_left - delta)
				if s.hp_left == 0.0:
					s.set_collapsed(true)
					snagged_screen_id[did] = ""
					recovery_left[did] = 0.8
					_set_state(d, "RECOVERY")
					_play(Sound.thud(), s.global_position, -4.0)
					screen_collapsed_signal.emit(sid)
			continue

		if st == "RECOVERY":
			var rem := maxf(0.0, float(recovery_left.get(did, 0.0)) - delta)
			recovery_left[did] = rem
			if rem == 0.0:
				_set_state(d, "PATROL")
			continue

		# Axis-aligned linear stepper (PATROL or CHARGE along cardinal_axis only)
		var axis := d.cardinal_axis()
		var to_p := Vector3(ppos.x - d.global_position.x, 0.0, ppos.z - d.global_position.z)
		var along_p := to_p.dot(axis)
		var perp_p := (to_p - axis * along_p).length()

		var move_dir := float(daemon_dirs.get(did, 1.0))
		if absf(along_p) <= d.charge_range and perp_p <= 2.4:
			_set_state(d, "CHARGE")
			if absf(along_p) > 0.8:
				move_dir = 1.0 if along_p > 0.0 else -1.0
				daemon_dirs[did] = move_dir
		else:
			_set_state(d, "PATROL")
			var off_home := (d.global_position - d.home_position).dot(axis)
			var half := d.patrol_span * 0.5
			if off_home >= half:
				move_dir = -1.0
				daemon_dirs[did] = move_dir
			elif off_home <= -half:
				move_dir = 1.0
				daemon_dirs[did] = move_dir

		var next_pos := d.global_position + axis * (move_dir * d.patrol_speed * delta)
		var standoff := maxf(0.5, d.min_player_distance)
		var dist_now_p := Vector2(ppos.x - d.global_position.x, ppos.z - d.global_position.z).length()
		var dist_next_p := Vector2(ppos.x - next_pos.x, ppos.z - next_pos.z).length()
		if dist_next_p < standoff and dist_next_p < dist_now_p:
			next_pos = d.global_position
		var blocker := _find_blocking_screen(d, next_pos)
		if blocker != null:
			snagged_screen_id[did] = blocker.fact_id()
			_set_state(d, "SNAGGED_CORNER")
			_play(Sound.thud(), blocker.global_position, -5.0)
		else:
			d.global_position = next_pos

func facts() -> Dictionary:
	var out := {}
	var any_snagged := false
	var any_charge := false
	for d in daemons:
		var did := d.fact_id()
		var st := str(daemon_states.get(did, "PATROL"))
		if st == "SNAGGED_CORNER":
			any_snagged = true
		if st == "CHARGE":
			any_charge = true
		var snag_left := 0.0
		if st == "SNAGGED_CORNER":
			var s := _find_screen(str(snagged_screen_id.get(did, "")))
			if s != null:
				snag_left = s.hp_left
		out["linear_daemon_state_" + did] = st
		out["linear_snag_left_" + did] = snag_left
	out["linear_daemon_snagged"] = any_snagged
	out["stalker_linear_chase"] = any_charge
	for s in screens:
		var sid := s.fact_id()
		out["screen_deployed_" + sid] = s.deployed and not s.collapsed
		out["screen_collapsed_" + sid] = s.collapsed
	return out

func capture() -> Dictionary:
	var pos_map := {}
	for d in daemons:
		pos_map[d.fact_id()] = d.global_position
	var scr_map := {}
	for s in screens:
		scr_map[s.fact_id()] = {"deployed": s.deployed, "collapsed": s.collapsed, "hp": s.hp_left}
	return {
		"daemon_states": daemon_states.duplicate(),
		"snagged_screen_id": snagged_screen_id.duplicate(),
		"positions": pos_map,
		"screens": scr_map,
	}

func restore(snap: Dictionary) -> void:
	daemon_states = (snap.get("daemon_states", {}) as Dictionary).duplicate()
	snagged_screen_id = (snap.get("snagged_screen_id", {}) as Dictionary).duplicate()
	var pos_map: Dictionary = snap.get("positions", {})
	for d in daemons:
		var did := d.fact_id()
		if pos_map.has(did):
			d.global_position = pos_map[did]
		d.set_visual_state(str(daemon_states.get(did, "PATROL")))
	var scr_map: Dictionary = snap.get("screens", {})
	for s in screens:
		var sid := s.fact_id()
		if scr_map.has(sid):
			var sd: Dictionary = scr_map[sid]
			s.set_collapsed(bool(sd.get("collapsed", false)))
			s.deployed = bool(sd.get("deployed", false))
			s.hp_left = float(sd.get("hp", s.durability))

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_daemons := {}
	var seen_screens := {}
	for d in daemons:
		out.append_array(d.rule_warnings())
		var did := d.fact_id()
		if seen_daemons.has(did):
			out.append("D-02: duplicate LinearPatrolDaemon3D daemon_id '%s'." % did)
		seen_daemons[did] = true
	for s in screens:
		out.append_array(s.rule_warnings())
		var sid := s.fact_id()
		if seen_screens.has(sid):
			out.append("D-02: duplicate ScreenObstacle3D screen_id '%s'." % sid)
		seen_screens[sid] = true
	if not daemons.is_empty() and screens.is_empty():
		out.append("D-02: level has LinearPatrolDaemon3D but no ScreenObstacle3D (anti-softlock folding screen or half gate required).")
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for d in daemons:
		var did := d.fact_id()
		parts.append("%s:%s" % [did, str(daemon_states.get(did, "PATROL"))])
	return ", ".join(parts) if not parts.is_empty() else "no linear daemon"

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
