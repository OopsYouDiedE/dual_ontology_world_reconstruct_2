extends WorldRuleSystem
class_name LiteralPlaqueRule
## Resident rule C-03 (L6 · State-machine transaction — Literal Notary Plaque & Luggage Cart).
## Wakes wherever any `literal_plaque` or `luggage_cart` stands.
## Runs in PHASE_WORLD (50), consuming I-01 `identity_living` (published in PHASE_SENSOR = 10)
## on the exact same tick for `NO_LIVING_ENTRY` clauses.

signal cart_mounted_changed(cart_id: String, mounted: bool)
signal plaque_violated_signal(plaque_id: String)
signal plaque_loophole_passed(plaque_id: String)

const RULE_ID := "C-03"
const TITLE_ZH := "公证铁牌 · 字面推车"
const TITLE_EN := "Literal plaque · luggage cart"
const TAGS := ["literal_plaque", "luggage_cart"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var plaques: Array[LiteralPlaque3D] = []
var carts: Array[LuggageCart3D] = []

var mounted_cart_id := ""
var plaque_active: Dictionary = {}        # plaque_id -> bool
var plaque_loophole_ok: Dictionary = {}   # plaque_id -> bool
var plaque_violated: Dictionary = {}      # plaque_id -> bool
var plaque_grace_timers: Dictionary = {}  # plaque_id -> float
var violation_count := 0

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	plaques.clear()
	carts.clear()
	mounted_cart_id = ""
	plaque_active.clear()
	plaque_loophole_ok.clear()
	plaque_violated.clear()
	plaque_grace_timers.clear()
	violation_count = 0

	for n in nodes:
		if n is LiteralPlaque3D:
			var q := n as LiteralPlaque3D
			plaques.append(q)
			var pid := q.fact_id()
			plaque_active[pid] = false
			plaque_loophole_ok[pid] = false
			plaque_violated[pid] = false
			plaque_grace_timers[pid] = 0.0
		elif n is LuggageCart3D:
			carts.append(n as LuggageCart3D)

func reset_all() -> void:
	mounted_cart_id = ""
	violation_count = 0
	for c in carts:
		c.reset_state()
	for q in plaques:
		var pid := q.fact_id()
		plaque_active[pid] = false
		plaque_loophole_ok[pid] = false
		plaque_violated[pid] = false
		plaque_grace_timers[pid] = 0.0
		q.set_visual_state(false, false)

func _find_cart(cid: String) -> LuggageCart3D:
	for c in carts:
		if c.fact_id() == cid:
			return c
	return null

func _player_node() -> Node3D:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p
	return null

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("cart_toggle:"):
		return _act_toggle_cart(action_id.substr(12))
	if action_id == "cart_dismount":
		return _act_dismount()
	return false

func _act_toggle_cart(cid: String) -> bool:
	var c := _find_cart(cid)
	if c == null or not c.is_inside_tree():
		return false
	if mounted_cart_id == cid:
		return _act_dismount()
	if mounted_cart_id != "":
		var prev := _find_cart(mounted_cart_id)
		if prev != null:
			prev.set_mounted(false)
	mounted_cart_id = cid
	c.set_mounted(true)
	var p := _player_node()
	if p != null:
		c.sync_to_player(p.global_position, p.rotation.y)
	_play(Sound.latch(), c.global_position, -6.0)
	cart_mounted_changed.emit(cid, true)
	return true

func _act_dismount() -> bool:
	if mounted_cart_id == "":
		return false
	var prev_id := mounted_cart_id
	var prev := _find_cart(prev_id)
	if prev != null:
		prev.set_mounted(false)
	mounted_cart_id = ""
	_play(Sound.lamp_click(), prev.global_position if prev != null else Vector3.ZERO, -7.0)
	cart_mounted_changed.emit(prev_id, false)
	return true

func _is_clause_compliant(q: LiteralPlaque3D) -> bool:
	match q.clause_type:
		LiteralPlaque3D.ClauseType.NO_FEET_ON_FLOOR:
			return mounted_cart_id != "" or (host != null and bool(host.fact("elevated_feet", false)))
		LiteralPlaque3D.ClauseType.NO_OPEN_FLAME:
			return not (host != null and bool(host.fact("holding_open_flame", false)))
		LiteralPlaque3D.ClauseType.NO_LIVING_ENTRY:
			return not (host != null and bool(host.fact("identity_living", true)))
		LiteralPlaque3D.ClauseType.NO_CARRY_IRON:
			return not (host != null and bool(host.fact("carrying_iron", false)))
		_:
			return true

func step(delta: float) -> void:
	if suspended:
		return
	var p := _player_node()
	var ppos := p.global_position if p != null else Vector3.ZERO

	# Keep mounted cart gliding cleanly beneath player
	if mounted_cart_id != "":
		var mc := _find_cart(mounted_cart_id)
		if mc == null or not mc.is_inside_tree():
			mounted_cart_id = ""
		elif p != null:
			mc.sync_to_player(ppos, p.rotation.y)

	# Evaluate all LiteralPlaque3D enforcement halls
	for q in plaques:
		if not q.is_inside_tree():
			continue
		var pid := q.fact_id()
		var inside := q.contains_point(ppos)
		plaque_active[pid] = inside

		if inside:
			if _is_clause_compliant(q):
				var was_ok := bool(plaque_loophole_ok.get(pid, false))
				plaque_loophole_ok[pid] = true
				plaque_violated[pid] = false
				plaque_grace_timers[pid] = 0.0
				if not was_ok:
					_play(Sound.lamp_click(), q.global_position, -7.0)
					plaque_loophole_passed.emit(pid)
			else:
				var t := float(plaque_grace_timers.get(pid, 0.0)) + delta
				plaque_grace_timers[pid] = t
				if t >= q.grace_seconds:
					if not bool(plaque_violated.get(pid, false)):
						plaque_violated[pid] = true
						plaque_loophole_ok[pid] = false
						violation_count += 1
						_play(Sound.thud(), q.global_position, -4.0)
						plaque_violated_signal.emit(pid)
					if not q.eject_marker.is_empty() and p != null:
						var dst := q.resolve_eject_position(ppos)
						p.global_position = dst
						if p is CharacterBody3D:
							(p as CharacterBody3D).velocity = Vector3.ZERO
						plaque_active[pid] = q.contains_point(p.global_position)
						plaque_grace_timers[pid] = 0.0
		else:
			plaque_grace_timers[pid] = 0.0
		q.set_visual_state(bool(plaque_loophole_ok.get(pid, false)), bool(plaque_violated.get(pid, false)))

func facts() -> Dictionary:
	var out := {}
	var any_active := false
	var debt := 0
	for q in plaques:
		var pid := q.fact_id()
		var act := bool(plaque_active.get(pid, false))
		var vio := bool(plaque_violated.get(pid, false))
		out["plaque_active_" + pid] = act
		out["plaque_loophole_ok_" + pid] = bool(plaque_loophole_ok.get(pid, false))
		out["plaque_violated_" + pid] = vio
		if act:
			any_active = true
		if vio:
			debt += q.violation_debt
	out["on_luggage_cart"] = (mounted_cart_id != "")
	out["feet_off_floor"] = (mounted_cart_id != "")
	out["literal_sign_active"] = any_active
	out["debt_c03"] = debt
	return out

func capture() -> Dictionary:
	return {
		"mounted_cart_id": mounted_cart_id,
		"plaque_loophole_ok": plaque_loophole_ok.duplicate(),
		"plaque_violated": plaque_violated.duplicate(),
		"violation_count": violation_count,
	}

func restore(snap: Dictionary) -> void:
	mounted_cart_id = str(snap.get("mounted_cart_id", ""))
	plaque_loophole_ok = (snap.get("plaque_loophole_ok", {}) as Dictionary).duplicate()
	plaque_violated = (snap.get("plaque_violated", {}) as Dictionary).duplicate()
	violation_count = int(snap.get("violation_count", 0))
	for c in carts:
		c.set_mounted(c.fact_id() == mounted_cart_id)

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_plaques := {}
	var seen_carts := {}
	for c in carts:
		out.append_array(c.rule_warnings())
		var cid := c.fact_id()
		if seen_carts.has(cid):
			out.append("C-03: duplicate LuggageCart3D cart_id '%s'." % cid)
		seen_carts[cid] = true

	var has_guest_ledger := false
	if host != null:
		var i01 := host.system("I-01")
		if i01 != null and not (i01 as RegistryNameRule).ledgers.is_empty():
			has_guest_ledger = true

	for q in plaques:
		out.append_array(q.rule_warnings())
		var pid := q.fact_id()
		if seen_plaques.has(pid):
			out.append("C-03: duplicate LiteralPlaque3D plaque_id '%s'." % pid)
		seen_plaques[pid] = true

		if q.clause_type == LiteralPlaque3D.ClauseType.NO_FEET_ON_FLOOR and carts.is_empty():
			out.append("C-03: NO_FEET_ON_FLOOR LiteralPlaque3D '%s' has no LuggageCart3D in the level." % q.name)
		if q.clause_type == LiteralPlaque3D.ClauseType.NO_LIVING_ENTRY and not has_guest_ledger:
			out.append("C-03: NO_LIVING_ENTRY LiteralPlaque3D '%s' requires a GuestLedger3D (I-01) in the level." % q.name)
	return out

func describe() -> String:
	return "cart=%s violations=%d" % [mounted_cart_id if mounted_cart_id != "" else "FOOT", violation_count]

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
