extends WorldRuleSystem
class_name CheckoutRule
## Resident rule C-01 (L6 · Transaction state machine — checkout soft-lock).
## Wakes wherever any `checkout_*` modifier node stands in the level.
##
## Four-state machine per `hotel_id`:
##   IDLE (0)       not checked in; standard affiliated doors open, VIP doors closed
##   CHECKED_IN (1) holding room key (or start_checked_in); VIP internal doors open;
##                  leaving CheckoutZone3D or crossing an EMERGENCY_WINDOW triggers BREACHED
##   BREACHED (2)   escaped without checkout; all STANDARD_AFFILIATED doors lock immediately
##                  (`affiliated_locked_<hotel> = true`); resolved by returning keys + ringing
##                  bell (-> CLOSED) or wiring TelegraphReset3D (-> IDLE, +debt_c01)
##   CLOSED (3)     clean checkout completed; affiliated doors unlocked, VIP closed

signal state_changed(hotel_id: String, from_state: int, to_state: int)
signal transaction_breached(hotel_id: String)
signal key_picked(hotel_id: String, key_id: String)
signal keys_deposited(hotel_id: String, count: int)
signal bell_rung(hotel_id: String, success: bool)
signal telegraph_reset_completed(hotel_id: String)

const RULE_ID := "C-01"
const TITLE_ZH := "状态机事务 · 退房联锁"
const TITLE_EN := "Transaction · checkout lock"
const TAGS := [
	"checkout_zone",
	"checkout_desk",
	"checkout_bell",
	"checkout_key",
	"checkout_door",
	"checkout_telegraph",
]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const BODY_HEIGHT := 0.9
const MAX_STEP := 2.5

enum State { IDLE = 0, CHECKED_IN = 1, BREACHED = 2, CLOSED = 3 }

var zones: Array[CheckoutZone3D] = []
var desks: Array[CheckoutDesk3D] = []
var bells: Array[CheckoutBell3D] = []
var keys: Array[RoomKey3D] = []
var doors: Array[AffiliatedDoor3D] = []
var telegraphs: Array[TelegraphReset3D] = []

## Per-hotel_id runtime dictionaries
var states: Dictionary = {}             # hotel_id -> int (State)
var telegraph_used: Dictionary = {}     # hotel_id -> bool
var debt_c01: int = 0
var sounds := true

var _prev_pos := Vector3.INF
var _outside_timers: Dictionary = {}    # hotel_id -> float
var _was_inside: Dictionary = {}        # hotel_id -> bool
var _pending_telegraph: Dictionary = {} # hotel_id -> {remaining: float, cost: int, at: Vector3}
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	zones.clear()
	desks.clear()
	bells.clear()
	keys.clear()
	doors.clear()
	telegraphs.clear()
	states.clear()
	telegraph_used.clear()
	_outside_timers.clear()
	_was_inside.clear()
	_pending_telegraph.clear()
	_prev_pos = Vector3.INF
	debt_c01 = 0

	for n in nodes:
		if n is CheckoutZone3D:
			zones.append(n)
		elif n is CheckoutDesk3D:
			desks.append(n)
		elif n is CheckoutBell3D:
			bells.append(n)
		elif n is RoomKey3D:
			keys.append(n)
		elif n is AffiliatedDoor3D:
			doors.append(n)
		elif n is TelegraphReset3D:
			telegraphs.append(n)

	for z in zones:
		var h := z.fact_id()
		states[h] = State.CHECKED_IN if z.start_checked_in else State.IDLE
		telegraph_used[h] = false
		_outside_timers[h] = 0.0
		_was_inside[h] = false
	for d in desks:
		_ensure_hotel(d.fact_id())
	for b in bells:
		_ensure_hotel(b.fact_id())
	for k in keys:
		var h := k.hotel_key()
		_ensure_hotel(h)
		if k.starts_held:
			k.set_holder_state(RoomKey3D.HolderState.HELD)
			if states[h] == State.IDLE:
				states[h] = State.CHECKED_IN
		else:
			k.set_holder_state(RoomKey3D.HolderState.WORLD)
	for dr in doors:
		_ensure_hotel(dr.hotel_key())
	_sync_all_desks()

func _ensure_hotel(h: String) -> void:
	if h == "":
		return
	if not states.has(h):
		states[h] = State.IDLE
	if not telegraph_used.has(h):
		telegraph_used[h] = false
	if not _outside_timers.has(h):
		_outside_timers[h] = 0.0
	if not _was_inside.has(h):
		_was_inside[h] = false

func hotel_state(hotel_id: String) -> int:
	return int(states.get(hotel_id, State.IDLE))

func hotel_state_name(hotel_id: String) -> String:
	var s := hotel_state(hotel_id)
	match s:
		State.IDLE: return "IDLE"
		State.CHECKED_IN: return "CHECKED_IN"
		State.BREACHED: return "BREACHED"
		State.CLOSED: return "CLOSED"
	return "UNKNOWN"

func lose_track() -> void:
	_prev_pos = Vector3.INF

func reset_all() -> void:
	_pending_telegraph.clear()
	_outside_timers.clear()
	_was_inside.clear()
	_prev_pos = Vector3.INF
	debt_c01 = 0
	for h in states.keys():
		var start_in := false
		for z in zones:
			if z.fact_id() == h and z.start_checked_in:
				start_in = true
				break
		states[h] = State.CHECKED_IN if start_in else State.IDLE
		telegraph_used[h] = false
		_outside_timers[h] = 0.0
		_was_inside[h] = false
	for k in keys:
		k.set_breached_glow(false)
		if k.starts_held:
			k.set_holder_state(RoomKey3D.HolderState.HELD)
			states[k.hotel_key()] = State.CHECKED_IN
		else:
			k.set_holder_state(RoomKey3D.HolderState.WORLD)
	for b in bells:
		b.cooldown_left = 0.0
	_sync_all_desks()

func step(delta: float) -> void:
	if suspended:
		return
	for b in bells:
		b.tick_cooldown(delta)
	_step_telegraphs(delta)

	var p := host.player()
	if p == null:
		_prev_pos = Vector3.INF
		return
	var now := p.global_position + Vector3(0.0, BODY_HEIGHT, 0.0)
	if _prev_pos == Vector3.INF or _prev_pos.distance_to(now) > MAX_STEP:
		_prev_pos = now
		for z in zones:
			if z.is_inside_tree():
				var h := z.fact_id()
				if z.contains_point(now):
					_was_inside[h] = true
					_outside_timers[h] = 0.0
		return

	var from := _prev_pos
	_prev_pos = now
	_check_emergency_windows(from, now)
	_check_zone_boundaries(now, delta)

func _step_telegraphs(delta: float) -> void:
	if _pending_telegraph.is_empty():
		return
	var done: Array[String] = []
	for h in _pending_telegraph.keys():
		var entry: Dictionary = _pending_telegraph[h]
		entry.remaining = float(entry.remaining) - delta
		if float(entry.remaining) <= 0.0:
			done.append(h)
	for h in done:
		var entry: Dictionary = _pending_telegraph[h]
		_pending_telegraph.erase(h)
		_complete_telegraph_reset(h, int(entry.cost), entry.at as Vector3)

func _check_emergency_windows(from: Vector3, now: Vector3) -> void:
	for dr in doors:
		if not dr.is_inside_tree() or dr.door_role != AffiliatedDoor3D.DoorRole.EMERGENCY_WINDOW:
			continue
		var h := dr.hotel_key()
		if hotel_state(h) != State.CHECKED_IN:
			continue
		if dr.crossing(from, now) != 0:
			_trigger_breach(h, dr.global_position + Vector3(0.0, 1.2, 0.0))

func _check_zone_boundaries(now: Vector3, delta: float) -> void:
	for z in zones:
		if not z.is_inside_tree():
			continue
		var h := z.fact_id()
		var inside := z.contains_point(now)
		if inside:
			_was_inside[h] = true
			_outside_timers[h] = 0.0
			continue
		if hotel_state(h) == State.CHECKED_IN and bool(_was_inside.get(h, false)):
			_outside_timers[h] = float(_outside_timers.get(h, 0.0)) + delta
			if float(_outside_timers[h]) >= z.breach_grace_sec:
				_trigger_breach(h, now)

func _trigger_breach(hotel_id: String, at: Vector3) -> void:
	var prev := hotel_state(hotel_id)
	if prev == State.BREACHED:
		return
	states[hotel_id] = State.BREACHED
	for k in keys:
		if k.hotel_key() == hotel_id:
			k.set_breached_glow(true)
	_play(Sound.latch(), at, -4.0)
	state_changed.emit(hotel_id, prev, State.BREACHED)
	transaction_breached.emit(hotel_id)

func _set_state(hotel_id: String, next_state: int) -> void:
	var prev := hotel_state(hotel_id)
	if prev == next_state:
		return
	states[hotel_id] = next_state
	if next_state != State.BREACHED:
		for k in keys:
			if k.hotel_key() == hotel_id:
				k.set_breached_glow(false)
	state_changed.emit(hotel_id, prev, next_state)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("chk_key:"):
		return _act_pick_key(action_id.substr(8))
	if action_id.begins_with("chk_tray:"):
		return _act_drop_keys(action_id.substr(9))
	if action_id.begins_with("chk_bell:"):
		return _act_ring_bell(action_id.substr(9))
	if action_id.begins_with("chk_telegraph:"):
		return _act_telegraph(action_id.substr(14))
	return false

func _act_pick_key(key_id: String) -> bool:
	for k in keys:
		if k.resolved_key_id() != key_id:
			continue
		if k.holder_state == RoomKey3D.HolderState.HELD:
			return true
		var h := k.hotel_key()
		k.set_holder_state(RoomKey3D.HolderState.HELD)
		var st := hotel_state(h)
		if st == State.IDLE or st == State.CLOSED:
			_set_state(h, State.CHECKED_IN)
		_sync_all_desks()
		_play(Sound.lamp_click(), k.global_position, -8.0)
		key_picked.emit(h, key_id)
		return true
	return false

func _act_drop_keys(hotel_id: String) -> bool:
	var desk := _desk_for(hotel_id)
	var tray_pos := desk.tray_world_position() if desk != null and desk.is_inside_tree() else Vector3.ZERO
	if host != null and not bool(host.fact("identity_living", true)):
		_play(Sound.thud(), tray_pos, -10.0)
		return states.has(hotel_id)
	var count := 0
	for k in keys:
		if k.hotel_key() == hotel_id and k.holder_state == RoomKey3D.HolderState.HELD:
			k.set_holder_state(RoomKey3D.HolderState.IN_TRAY, tray_pos + Vector3(0.06 * count, 0.0, 0.0))
			count += 1
	_sync_all_desks()
	if count > 0:
		_play(Sound.chain_drop(), tray_pos, -8.0)
		keys_deposited.emit(hotel_id, count)
		return true
	# Even if no held keys, acknowledge action if hotel exists so UI doesn't fall through.
	return states.has(hotel_id)

func _act_ring_bell(hotel_id: String) -> bool:
	var bell := _bell_for(hotel_id)
	var at := bell.global_position if bell != null and bell.is_inside_tree() else Vector3.ZERO
	if bell != null and bell.cooldown_left > 0.0:
		return true
	if bell != null:
		bell.cooldown_left = bell.ring_cooldown
	if host != null and not bool(host.fact("identity_living", true)):
		_play(Sound.thud(), at, -10.0)
		bell_rung.emit(hotel_id, false)
		return true
	var require_keys := bell.require_all_keys_in_tray if bell != null else true
	var ready := (not require_keys) or keys_returned(hotel_id)
	var st := hotel_state(hotel_id)
	if ready and (st == State.CHECKED_IN or st == State.BREACHED):
		_set_state(hotel_id, State.CLOSED)
		_play(Sound.latch(), at, -6.0)
		bell_rung.emit(hotel_id, true)
		return true
	_play(Sound.thud(), at, -10.0)
	bell_rung.emit(hotel_id, false)
	return true

func _act_telegraph(target: String) -> bool:
	var booth := _telegraph_for(target)
	var delay := booth.reset_delay_sec if booth != null else 0.0
	var cost := booth.debt_cost if booth != null else 1
	var at := booth.global_position if booth != null and booth.is_inside_tree() else Vector3.ZERO
	var hotels: Array[String] = []
	if target == "all" or target == "":
		for h in states.keys():
			hotels.append(str(h))
	elif states.has(target):
		hotels.append(target)
	else:
		return false

	for h in hotels:
		if delay <= 0.0:
			_complete_telegraph_reset(h, cost, at)
		else:
			_pending_telegraph[h] = {"remaining": delay, "cost": cost, "at": at}
	_play(Sound.lamp_click(), at, -8.0)
	return true

func _complete_telegraph_reset(hotel_id: String, cost: int, at: Vector3) -> void:
	var prev := hotel_state(hotel_id)
	if prev == State.BREACHED or prev == State.CHECKED_IN:
		debt_c01 += cost
		telegraph_used[hotel_id] = true
		for k in keys:
			if k.hotel_key() == hotel_id and k.holder_state == RoomKey3D.HolderState.HELD:
				k.set_holder_state(RoomKey3D.HolderState.WORLD)
		_sync_all_desks()
		_set_state(hotel_id, State.IDLE)
		_play(Sound.latch(), at, -6.0)
		telegraph_reset_completed.emit(hotel_id)

func _desk_for(hotel_id: String) -> CheckoutDesk3D:
	for d in desks:
		if d.fact_id() == hotel_id:
			return d
	return null

func _bell_for(hotel_id: String) -> CheckoutBell3D:
	for b in bells:
		if b.fact_id() == hotel_id:
			return b
	return null

func _telegraph_for(target: String) -> TelegraphReset3D:
	for t in telegraphs:
		var hk := t.hotel_key()
		if hk == target or (hk == "" and (target == "all" or target == "")):
			return t
	return telegraphs[0] if not telegraphs.is_empty() else null

func keys_returned(hotel_id: String) -> bool:
	var desk := _desk_for(hotel_id)
	var req := desk.required_keys if desk != null else PackedStringArray()
	var matching: Array[RoomKey3D] = []
	for k in keys:
		if k.hotel_key() != hotel_id:
			continue
		if req.is_empty() or req.has(k.resolved_key_id()):
			matching.append(k)
	if matching.is_empty():
		return true
	for k in matching:
		if k.holder_state != RoomKey3D.HolderState.IN_TRAY:
			return false
	return true

func _sync_all_desks() -> void:
	for d in desks:
		var h := d.fact_id()
		var in_tray := PackedStringArray()
		for k in keys:
			if k.hotel_key() == h and k.holder_state == RoomKey3D.HolderState.IN_TRAY:
				in_tray.append(k.resolved_key_id())
		d.set_keys_in_tray(in_tray)

func facts() -> Dictionary:
	var out := {}
	var pending := false
	for h in states.keys():
		var st := int(states[h])
		out["checkout_state_" + h] = st
		out["checkout_open_" + h] = (st == State.CHECKED_IN)
		out["affiliated_locked_" + h] = (st == State.BREACHED)
		out["keys_returned_" + h] = keys_returned(h)
		out["telegraph_used_" + h] = bool(telegraph_used.get(h, false))
		if st == State.CHECKED_IN or st == State.BREACHED:
			pending = true
	out["checkout_pending"] = pending
	var active_breach_debt := 0
	for z in zones:
		if int(states.get(z.fact_id(), State.IDLE)) == State.BREACHED:
			active_breach_debt += z.breach_debt
	out["debt_c01"] = debt_c01 + active_breach_debt
	return out

func capture() -> Dictionary:
	var key_states := {}
	for k in keys:
		key_states[k.resolved_key_id()] = k.holder_state
	return {
		"states": states.duplicate(true),
		"telegraph_used": telegraph_used.duplicate(true),
		"debt_c01": debt_c01,
		"key_states": key_states,
	}

func restore(snap: Dictionary) -> void:
	if snap.has("states"):
		for h in (snap.states as Dictionary).keys():
			states[h] = int(snap.states[h])
	if snap.has("telegraph_used"):
		for h in (snap.telegraph_used as Dictionary).keys():
			telegraph_used[h] = bool(snap.telegraph_used[h])
	debt_c01 = int(snap.get("debt_c01", 0))
	var ks: Dictionary = snap.get("key_states", {})
	for k in keys:
		var kid := k.resolved_key_id()
		if ks.has(kid):
			var st := int(ks[kid])
			var desk := _desk_for(k.hotel_key())
			var pos := desk.tray_world_position() if desk != null and desk.is_inside_tree() else Vector3.ZERO
			k.set_holder_state(st, pos)
		k.set_breached_glow(hotel_state(k.hotel_key()) == State.BREACHED)
	_pending_telegraph.clear()
	_prev_pos = Vector3.INF
	_sync_all_desks()

func save_state() -> Dictionary:
	var breached := {}
	for h in states.keys():
		if int(states[h]) == State.BREACHED:
			breached[h] = true
	if breached.is_empty() and debt_c01 == 0:
		return {}
	return {"breached": breached, "debt_c01": debt_c01}

func load_state(state: Dictionary) -> void:
	var breached: Dictionary = state.get("breached", {})
	for h in breached.keys():
		if states.has(h) and bool(breached[h]):
			states[h] = State.BREACHED
	debt_c01 = int(state.get("debt_c01", debt_c01))

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_zones := {}
	for z in zones:
		out.append_array(z.rule_warnings())
		var h := z.fact_id()
		if seen_zones.has(h):
			out.append("C-01: duplicate CheckoutZone3D for hotel_id '%s'." % h)
		seen_zones[h] = true
		if _desk_for(h) == null:
			out.append("C-01: CheckoutZone3D '%s' has no matching CheckoutDesk3D (hotel_id='%s')." % [z.name, h])
		if _bell_for(h) == null:
			out.append("C-01: CheckoutZone3D '%s' has no matching CheckoutBell3D (hotel_id='%s')." % [z.name, h])
		var has_window := false
		for dr in doors:
			if dr.hotel_key() == h and dr.door_role == AffiliatedDoor3D.DoorRole.EMERGENCY_WINDOW:
				has_window = true
				break
		if has_window:
			var has_telegraph := false
			for t in telegraphs:
				if t.hotel_key() == "" or t.hotel_key() == h:
					if not z.contains_point(t.global_position):
						has_telegraph = true
						break
			if not has_telegraph:
				out.append("C-01: hotel '%s' has an EMERGENCY_WINDOW but no outside TelegraphReset3D (anti-softlock required)." % h)
	var seen_keys := {}
	for k in keys:
		out.append_array(k.rule_warnings())
		var pair := "%s:%s" % [k.hotel_key(), k.resolved_key_id()]
		if seen_keys.has(pair):
			out.append("C-01: duplicate RoomKey3D '%s' in hotel '%s'." % [k.resolved_key_id(), k.hotel_key()])
		seen_keys[pair] = true
	for d in desks:
		out.append_array(d.rule_warnings())
	for b in bells:
		out.append_array(b.rule_warnings())
	for dr in doors:
		out.append_array(dr.rule_warnings())
	for t in telegraphs:
		out.append_array(t.rule_warnings())
		for z in zones:
			if z.is_inside_tree() and t.is_inside_tree() and (t.hotel_key() == "" or t.hotel_key() == z.fact_id()):
				if z.contains_point(t.global_position):
					out.append("C-01: TelegraphReset3D '%s' sits inside CheckoutZone3D '%s' and could be locked in." % [t.name, z.name])
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for h in states.keys():
		parts.append("%s=%s" % [h, hotel_state_name(h)])
	return "%s · debt %d" % [", ".join(parts) if not parts.is_empty() else "none", debt_c01]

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
