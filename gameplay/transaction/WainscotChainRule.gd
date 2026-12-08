extends WorldRuleSystem
class_name WainscotChainRule
## Resident rule C-02 (L6 · State-machine transaction — Auspicious Start & Continuous Wainscot Chain).
## Wakes wherever any `wainscot_chain` or `ominous_ward` stands.
## One-press E at an auspicious WainscotChain3D start enters CHAIN_ACTIVE with a 1.15m auto-trace
## envelope and 0.45s corner coyote time. Entering an OminousWard3D directly—or breaking the chain
## inside for more than `penalty_grace` (0.6s)—triggers purple-mist backlash (`auspicious_chain_broken`)
## and evicts the player safely to the ward's evict_marker or auspicious start.

signal chain_started(chain_id: String)
signal chain_released(chain_id: String, reason: String)
signal bridge_toggled(chain_id: String, closed: bool)
signal ward_breached_signal(ward_id: String)

const RULE_ID := "C-02"
const TITLE_ZH := "吉位起手 · 连步扶墙"
const TITLE_EN := "Auspicious start · wainscot chain"
const TAGS := ["wainscot_chain", "ominous_ward"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var chains: Array[WainscotChain3D] = []
var wards: Array[OminousWard3D] = []

var active_chain_id := ""
var coyote_timer := 0.0
var auspicious_chain_broken := false
var breach_count := 0

var chain_progress: Dictionary = {}      # chain_id -> float
var ward_entered: Dictionary = {}        # ward_id -> bool
var ward_exempt: Dictionary = {}         # ward_id -> bool
var ward_breached: Dictionary = {}       # ward_id -> bool
var ward_breach_timers: Dictionary = {}  # ward_id -> float

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	chains.clear()
	wards.clear()
	active_chain_id = ""
	coyote_timer = 0.0
	auspicious_chain_broken = false
	breach_count = 0
	chain_progress.clear()
	ward_entered.clear()
	ward_exempt.clear()
	ward_breached.clear()
	ward_breach_timers.clear()

	for n in nodes:
		if n is WainscotChain3D:
			var c := n as WainscotChain3D
			chains.append(c)
			chain_progress[c.fact_id()] = 0.0
		elif n is OminousWard3D:
			var w := n as OminousWard3D
			wards.append(w)
			var wid := w.fact_id()
			ward_entered[wid] = false
			ward_exempt[wid] = false
			ward_breached[wid] = false
			ward_breach_timers[wid] = 0.0

func reset_all() -> void:
	active_chain_id = ""
	coyote_timer = 0.0
	auspicious_chain_broken = false
	breach_count = 0
	for c in chains:
		c.reset_state()
		chain_progress[c.fact_id()] = 0.0
	for w in wards:
		var wid := w.fact_id()
		ward_entered[wid] = false
		ward_exempt[wid] = false
		ward_breached[wid] = false
		ward_breach_timers[wid] = 0.0
		w.set_visual_state(false, false)

func _find_chain(cid: String) -> WainscotChain3D:
	for c in chains:
		if c.fact_id() == cid:
			return c
	return null

func _find_ward(wid: String) -> OminousWard3D:
	for w in wards:
		if w.fact_id() == wid:
			return w
	return null

func _player_pos() -> Vector3:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p.global_position
	return Vector3.ZERO

func _evict_player_to(target_pos: Vector3) -> void:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			p.global_position = target_pos
			if p is CharacterBody3D:
				(p as CharacterBody3D).velocity = Vector3.ZERO

func _default_evict_pos(w: OminousWard3D) -> Vector3:
	var req := w.required_chain_key()
	for c in chains:
		if req != "" and c.fact_id() != req:
			continue
		if c.start_is_auspicious and not _point_in_any_ward(c.start_world_pos()):
			return c.start_world_pos()
	return w.global_position

func _point_in_any_ward(pos: Vector3) -> bool:
	for w in wards:
		if w.is_inside_tree() and w.contains_point(pos):
			return true
	return false

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("c02_start:"):
		return _act_start(action_id.substr(10))
	if action_id == "c02_release":
		return _act_release("manual")
	if action_id.begins_with("c02_bridge:"):
		return _act_bridge(action_id.substr(11))
	return false

func _act_start(cid: String) -> bool:
	var c := _find_chain(cid)
	if c == null or not c.is_inside_tree():
		return false
	if active_chain_id == cid:
		return _act_release("manual")
	if not c.start_is_auspicious:
		_play(Sound.thud(), c.start_world_pos(), -6.0)
		return true
	if _point_in_any_ward(c.start_world_pos()):
		_play(Sound.thud(), c.start_world_pos(), -6.0)
		return true
	active_chain_id = cid
	coyote_timer = 0.0
	auspicious_chain_broken = false
	for wid in ward_breached.keys():
		ward_breached[wid] = false
	_play(Sound.lamp_click(), c.start_world_pos(), -6.0)
	chain_started.emit(cid)
	return true

func _act_release(reason: String) -> bool:
	if active_chain_id == "":
		return false
	var prev := active_chain_id
	active_chain_id = ""
	coyote_timer = 0.0
	chain_released.emit(prev, reason)
	return true

func _act_bridge(cid: String) -> bool:
	var c := _find_chain(cid)
	if c == null or not c.is_inside_tree():
		return false
	if c.bridge_segment_index < 0 or c.bridge_expression.strip_edges() != "":
		return false
	c.bridge_closed = not c.bridge_closed
	_play(Sound.latch() if c.bridge_closed else Sound.thud(), c.global_position, -6.0)
	bridge_toggled.emit(cid, c.bridge_closed)
	return true

func step(delta: float) -> void:
	if suspended:
		return
	var ppos := _player_pos()
	var current_facts: Dictionary = host.facts if host != null else {}

	# 1. Maintain or break active wainscot chain with coyote tolerance
	if active_chain_id != "":
		var ac := _find_chain(active_chain_id)
		if ac == null or not ac.is_inside_tree():
			_act_release("missing")
		else:
			var res := ac.distance_to_reachable_chain(ppos, current_facts)
			chain_progress[active_chain_id] = float(res.progress)
			if float(res.dist) <= ac.reach_radius:
				coyote_timer = 0.0
			else:
				coyote_timer += delta
				if coyote_timer > ac.coyote_seconds:
					_act_release("distance")

	# 2. Evaluate all OminousWard3D volumes
	for w in wards:
		if not w.is_inside_tree():
			continue
		var wid := w.fact_id()
		var inside := w.contains_point(ppos)
		ward_entered[wid] = inside
		var req := w.required_chain_key()
		var chain_ok := (active_chain_id != "" and (req == "" or active_chain_id == req))

		if inside:
			if chain_ok:
				ward_exempt[wid] = true
				ward_breach_timers[wid] = 0.0
				ward_breached[wid] = false
			else:
				ward_exempt[wid] = false
				var t := float(ward_breach_timers.get(wid, 0.0)) + delta
				ward_breach_timers[wid] = t
				if t >= w.penalty_grace:
					ward_breached[wid] = true
					auspicious_chain_broken = true
					breach_count += 1
					ward_breach_timers[wid] = 0.0
					var fallback := _default_evict_pos(w)
					var dst := w.resolve_evict_position(fallback)
					_evict_player_to(dst)
					ward_entered[wid] = w.contains_point(_player_pos())
					_play(Sound.thud(), w.global_position, -4.0)
					ward_breached_signal.emit(wid)
		else:
			ward_exempt[wid] = false
			ward_breach_timers[wid] = 0.0
		w.set_visual_state(bool(ward_exempt.get(wid, false)), bool(ward_breached.get(wid, false)))

	# 3. Sync chain visuals
	for c in chains:
		if not c.is_inside_tree():
			continue
		var cid := c.fact_id()
		var is_act := (active_chain_id == cid)
		var bridged := c.is_bridge_intact(current_facts)
		c.set_visual_state(is_act, bridged, is_act and coyote_timer > 0.01)

func facts() -> Dictionary:
	var out := {}
	var current_facts: Dictionary = host.facts if host != null else {}
	out["chain_active"] = (active_chain_id != "")
	out["auspicious_chain_broken"] = auspicious_chain_broken
	for c in chains:
		var cid := c.fact_id()
		out["chain_active_" + cid] = (active_chain_id == cid)
		out["chain_progress_" + cid] = float(chain_progress.get(cid, 0.0))
		out["chain_bridged_" + cid] = c.is_bridge_intact(current_facts)
	for w in wards:
		var wid := w.fact_id()
		out["ward_entered_" + wid] = bool(ward_entered.get(wid, false))
		out["ward_exempt_" + wid] = bool(ward_exempt.get(wid, false))
		out["ward_breached_" + wid] = bool(ward_breached.get(wid, false))
	return out

func capture() -> Dictionary:
	var bridges := {}
	for c in chains:
		bridges[c.fact_id()] = c.bridge_closed
	return {
		"active_chain_id": active_chain_id,
		"coyote_timer": coyote_timer,
		"auspicious_chain_broken": auspicious_chain_broken,
		"bridges": bridges,
	}

func restore(snap: Dictionary) -> void:
	active_chain_id = str(snap.get("active_chain_id", ""))
	coyote_timer = float(snap.get("coyote_timer", 0.0))
	auspicious_chain_broken = bool(snap.get("auspicious_chain_broken", false))
	var bridges: Dictionary = snap.get("bridges", {})
	for c in chains:
		if bridges.has(c.fact_id()):
			c.bridge_closed = bool(bridges[c.fact_id()])

func _chain_enters_ward(c: WainscotChain3D, w: OminousWard3D) -> bool:
	var pts := c.sample_world_points(0.4)
	for p in pts:
		if w.contains_point(p):
			return true
	return false

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_chains := {}
	for c in chains:
		out.append_array(c.rule_warnings())
		var cid := c.fact_id()
		if seen_chains.has(cid):
			out.append("C-02: duplicate WainscotChain3D chain_id '%s'." % cid)
		seen_chains[cid] = true

	var seen_wards := {}
	for w in wards:
		out.append_array(w.rule_warnings())
		var wid := w.fact_id()
		if seen_wards.has(wid):
			out.append("C-02: duplicate OminousWard3D ward_id '%s'." % wid)
		seen_wards[wid] = true

		var req := w.required_chain_key()
		var has_valid_chain := false
		for c in chains:
			if req != "" and c.fact_id() != req:
				continue
			if not c.start_is_auspicious:
				continue
			if _point_in_any_ward(c.start_world_pos()):
				continue
			if _chain_enters_ward(c, w):
				has_valid_chain = true
				break
		if not has_valid_chain:
			out.append("C-02: OminousWard3D '%s' has no auspicious WainscotChain3D starting outside all wards and entering it." % w.name)
	return out

func describe() -> String:
	var act := active_chain_id if active_chain_id != "" else "IDLE"
	return "chain=%s broken=%s breaches=%d" % [act, str(auspicious_chain_broken), breach_count]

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
