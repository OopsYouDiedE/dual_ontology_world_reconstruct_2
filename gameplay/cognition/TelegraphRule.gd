extends WorldRuleSystem
class_name TelegraphRule
## Resident rule I-02 (L5 · Information cognition — Untranslatable Raw Telegraph Syllables).
## Wakes wherever any `telegraph_desk` stands.
## Copying raw syllables executes `command_fact_key = true` directly on the blackboard.
## Paraphrasing—or failing to pull the emergency cut-off lever within 2.5s when a hijacked exchange
## emits blank dots—triggers a 12s regional grid overload blackout (`grid_overload_<zone>`), which
## also powers down any linked `overload_lamp_paths` (enabling I-02 × S-02 blackout anchor breaks).

signal command_executed(desk_id: String, command_key: String)
signal blank_dots_started(desk_id: String)
signal transmission_aborted(desk_id: String)
signal grid_overload_triggered(zone_id: String, reason: String)
signal grid_overload_cleared(zone_id: String)

const RULE_ID := "I-02"
const TITLE_ZH := "不可译电码 · 原始抄发"
const TITLE_EN := "Raw telegraph · no paraphrase"
const TAGS := ["telegraph_desk"]
const Facts := preload("res://framework/rules/FactExpression.gd")
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var desks: Array[TelegraphDesk3D] = []
var command_values: Dictionary = {}       # command_key -> bool
var exchange_compromised: Dictionary = {} # desk_id -> bool
var blank_dot_timers: Dictionary = {}     # desk_id -> float
var grid_overload_timers: Dictionary = {} # zone_id -> float
var _saved_lamps: Dictionary = {}         # zone_id -> Array[Dictionary{lamp, lit}]

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	desks.clear()
	command_values.clear()
	exchange_compromised.clear()
	blank_dot_timers.clear()
	grid_overload_timers.clear()
	_saved_lamps.clear()

	for n in nodes:
		if n is TelegraphDesk3D:
			var d := n as TelegraphDesk3D
			desks.append(d)
			var did := d.fact_id()
			var zid := d.zone_key()
			var ck := d.command_key()
			if ck != "":
				command_values[ck] = false
			exchange_compromised[did] = false
			blank_dot_timers[did] = 0.0
			if not grid_overload_timers.has(zid):
				grid_overload_timers[zid] = 0.0

func reset_all() -> void:
	for zid in _saved_lamps.keys():
		_restore_zone_lamps(str(zid))
	_saved_lamps.clear()
	for ck in command_values.keys():
		command_values[ck] = false
	for d in desks:
		var did := d.fact_id()
		exchange_compromised[did] = false
		blank_dot_timers[did] = 0.0
		grid_overload_timers[d.zone_key()] = 0.0
		d.set_visual_state("idle")

func _find_desk(did: String) -> TelegraphDesk3D:
	for d in desks:
		if d.fact_id() == did:
			return d
	return null

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("telegraph_send:"):
		var parts := action_id.substr(15).split(":")
		if parts.size() >= 2:
			return _act_send(parts[0], parts[1])
	if action_id.begins_with("telegraph_abort:"):
		return _act_abort(action_id.substr(16))
	return false

func _act_send(did: String, mode: String) -> bool:
	var d := _find_desk(did)
	if d == null or not d.is_inside_tree():
		return false
	if mode == "paraphrase":
		_trigger_overload(d, "paraphrase")
		return true
	if mode == "raw":
		if d.exchange_hijacked:
			blank_dot_timers[did] = d.abort_window_seconds
			d.set_visual_state("blank_dots")
			_play(Sound.lamp_click(), d.global_position, -5.0)
			blank_dots_started.emit(did)
			return true
		var ck := d.command_key()
		if ck != "":
			command_values[ck] = true
		d.set_visual_state("sent")
		_play(Sound.latch(), d.global_position, -6.0)
		command_executed.emit(did, ck)
		return true
	return false

func _act_abort(did: String) -> bool:
	var d := _find_desk(did)
	if d == null or not d.is_inside_tree():
		return false
	if float(blank_dot_timers.get(did, 0.0)) > 0.0:
		blank_dot_timers[did] = 0.0
		exchange_compromised[did] = true
		d.set_visual_state("aborted")
		_play(Sound.lamp_click(), d.global_position, -5.0)
		transmission_aborted.emit(did)
	return true

func _trigger_overload(d: TelegraphDesk3D, reason: String) -> void:
	var zid := d.zone_key()
	var already := float(grid_overload_timers.get(zid, 0.0)) > 0.0
	grid_overload_timers[zid] = maxf(float(grid_overload_timers.get(zid, 0.0)), d.overload_duration)
	if not already:
		_blackout_zone_lamps(zid)
	d.set_visual_state("overload")
	_play(Sound.thud(), d.global_position, -4.0)
	grid_overload_triggered.emit(zid, reason)

func _blackout_zone_lamps(zid: String) -> void:
	var saved: Array = []
	for d in desks:
		if d.zone_key() != zid:
			continue
		for lamp in d.resolve_overload_lamps():
			if is_instance_valid(lamp) and lamp.get("lit") != null:
				saved.append({"lamp": lamp, "was_lit": bool(lamp.get("lit"))})
				lamp.set("lit", false)
	_saved_lamps[zid] = saved

func _restore_zone_lamps(zid: String) -> void:
	var saved: Array = _saved_lamps.get(zid, [])
	for entry in saved:
		var lamp = entry.get("lamp")
		if lamp != null and is_instance_valid(lamp) and lamp.get("lit") != null:
			lamp.set("lit", bool(entry.get("was_lit", true)))
	_saved_lamps.erase(zid)

func step(delta: float) -> void:
	if suspended:
		return

	# 1. Tick blank-dot abort windows
	for d in desks:
		var did := d.fact_id()
		var bt := float(blank_dot_timers.get(did, 0.0))
		if bt > 0.0:
			bt = maxf(0.0, bt - delta)
			blank_dot_timers[did] = bt
			if bt == 0.0:
				exchange_compromised[did] = true
				_trigger_overload(d, "blank_dots_timeout")

	# 2. Tick regional grid overload timers
	for zid in grid_overload_timers.keys():
		var ot := float(grid_overload_timers[zid])
		if ot > 0.0:
			ot = maxf(0.0, ot - delta)
			grid_overload_timers[zid] = ot
			if ot == 0.0:
				_restore_zone_lamps(str(zid))
				for d in desks:
					if d.zone_key() == str(zid) and float(blank_dot_timers.get(d.fact_id(), 0.0)) <= 0.0:
						d.set_visual_state("idle")
				grid_overload_cleared.emit(str(zid))

func facts() -> Dictionary:
	var out := {}
	var any_blank := false
	for ck in command_values.keys():
		out[str(ck)] = bool(command_values[ck])
	for d in desks:
		var did := d.fact_id()
		var zid := d.zone_key()
		if float(blank_dot_timers.get(did, 0.0)) > 0.0:
			any_blank = true
		out["exchange_compromised_" + did] = bool(exchange_compromised.get(did, false))
		out["grid_overload_" + zid] = float(grid_overload_timers.get(zid, 0.0)) > 0.0
	out["telegram_blank_dots"] = any_blank
	return out

func capture() -> Dictionary:
	return {
		"command_values": command_values.duplicate(),
		"exchange_compromised": exchange_compromised.duplicate(),
		"blank_dot_timers": blank_dot_timers.duplicate(),
		"grid_overload_timers": grid_overload_timers.duplicate(),
	}

func restore(snap: Dictionary) -> void:
	command_values = (snap.get("command_values", {}) as Dictionary).duplicate()
	exchange_compromised = (snap.get("exchange_compromised", {}) as Dictionary).duplicate()
	blank_dot_timers = (snap.get("blank_dot_timers", {}) as Dictionary).duplicate()
	grid_overload_timers = (snap.get("grid_overload_timers", {}) as Dictionary).duplicate()

func _has_reader_for_key(key: String) -> bool:
	if host == null or key == "":
		return false
	for r in host.readers:
		if r == null or not is_instance_valid(r):
			continue
		var expr_val = r.get("expression")
		if expr_val is String and str(expr_val).strip_edges() != "":
			var refs := Facts.unknown_names(str(expr_val), PackedStringArray())
			if refs.has(key):
				return true
	return false

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_desks := {}
	for d in desks:
		out.append_array(d.rule_warnings())
		var did := d.fact_id()
		if seen_desks.has(did):
			out.append("I-02: duplicate TelegraphDesk3D desk_id '%s'." % did)
		seen_desks[did] = true

		var ck := d.command_key()
		if ck != "" and not _has_reader_for_key(ck):
			out.append("I-02: TelegraphDesk3D '%s' command_fact_key '%s' has no fact_reader consumer." % [d.name, ck])
	return out

func describe() -> String:
	var active_overloads := 0
	for zid in grid_overload_timers.keys():
		if float(grid_overload_timers[zid]) > 0.0:
			active_overloads += 1
	return "desks=%d overloads=%d" % [desks.size(), active_overloads]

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
