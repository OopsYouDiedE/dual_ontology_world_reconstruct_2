extends WorldRuleSystem
class_name UnreliableMediaRule
## Resident rule I-03 (L5 · Information cognition — annotated map creases & wax cylinder pollution).
## Wakes wherever any `annotated_map`, `wax_cylinder`, or `misleading_sign` stands.
## Runs at PHASE_WORLD (50), publishing `old_map_diverges`, `map_truth_revealed_<id>`,
## `wax_replays_<id>`, `wax_polluted_<id>`, and `media_pollution_level`.

signal map_inspected(map_id: String, revealed: bool)
signal wax_played(cylinder_id: String, replay_count: int, polluted: bool, line: String)
signal wax_cleansed(cylinder_id: String)

const RULE_ID := "I-03"
const TITLE_ZH := "不可靠媒介 · 折痕与蜡筒"
const TITLE_EN := "Unreliable media · crease & wax"
const TAGS := ["annotated_map", "wax_cylinder", "misleading_sign"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

var maps: Array[AnnotatedMapBoard3D] = []
var cylinders: Array[WaxCylinderPlayer3D] = []
var signs: Array[MisleadingSign3D] = []
var sounds := true

var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	maps.clear()
	cylinders.clear()
	signs.clear()
	for n in nodes:
		if n is AnnotatedMapBoard3D:
			maps.append(n)
		elif n is WaxCylinderPlayer3D:
			cylinders.append(n)
		elif n is MisleadingSign3D:
			signs.append(n)

func reset_all() -> void:
	for m in maps:
		m.set_truth_revealed(false)
	for c in cylinders:
		c.cleanse()
	for sg in signs:
		sg.is_misleading = false
		sg.pending = -1

func map_by_id(mid: String) -> AnnotatedMapBoard3D:
	for m in maps:
		if m.fact_id() == mid:
			return m
	return null

func cylinder_by_id(cid: String) -> WaxCylinderPlayer3D:
	for c in cylinders:
		if c.fact_id() == cid:
			return c
	return null

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("inspect_map:"):
		return _act_inspect_map(action_id.substr(12))
	if action_id.begins_with("play_wax:"):
		return _act_play_wax(action_id.substr(9))
	if action_id.begins_with("clean_wax:"):
		return _act_clean_wax(action_id.substr(10))
	return false

func _act_inspect_map(mid: String) -> bool:
	var m := map_by_id(mid)
	if m == null:
		return false
	m.set_truth_revealed(true)
	_play(Sound.paper_tear(), m.global_position, -10.0)
	map_inspected.emit(mid, true)
	return true

func _act_play_wax(cid: String) -> bool:
	var c := cylinder_by_id(cid)
	if c == null:
		return false
	var line := c.play_once()
	var polluted := c.is_polluted()
	_play(Sound.creak() if polluted else Sound.lamp_click(), c.global_position, -7.0)
	wax_played.emit(cid, c.replay_count, polluted, line)
	return true

func _act_clean_wax(cid: String) -> bool:
	var c := cylinder_by_id(cid)
	if c == null:
		return false
	c.cleanse()
	_play(Sound.latch(), c.global_position, -8.0)
	wax_cleansed.emit(cid)
	return true

func facts() -> Dictionary:
	var out := {}
	out["old_map_diverges"] = not maps.is_empty()
	for m in maps:
		out["map_truth_revealed_" + m.fact_id()] = m.truth_revealed
	var total_pollution := 0
	for c in cylinders:
		var cid := c.fact_id()
		out["wax_replays_" + cid] = c.replay_count
		out["wax_polluted_" + cid] = c.is_polluted()
		total_pollution += c.pollution_excess()
	out["media_pollution_level"] = total_pollution
	return out

func capture() -> Dictionary:
	var m_snap := {}
	for m in maps:
		m_snap[m.fact_id()] = m.truth_revealed
	var c_snap := {}
	for c in cylinders:
		c_snap[c.fact_id()] = c.replay_count
	return {"maps": m_snap, "cylinders": c_snap}

func restore(snap: Dictionary) -> void:
	var ms: Dictionary = snap.get("maps", {})
	for m in maps:
		if ms.has(m.fact_id()):
			m.set_truth_revealed(bool(ms[m.fact_id()]))
	var cs: Dictionary = snap.get("cylinders", {})
	for c in cylinders:
		if cs.has(c.fact_id()):
			c.replay_count = int(cs[c.fact_id()])
			c._sync_lamp()

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var known := WorldRuleHost.published_facts_in(host.scope) if host != null and host.scope != null else PackedStringArray()
	var seen_m := {}
	for m in maps:
		out.append_array(m.rule_warnings())
		var mid := m.fact_id()
		if seen_m.has(mid):
			out.append("I-03: duplicate AnnotatedMapBoard3D map_id '%s'." % mid)
		seen_m[mid] = true

	var seen_c := {}
	for c in cylinders:
		out.append_array(c.rule_warnings())
		var cid := c.fact_id()
		if seen_c.has(cid):
			out.append("I-03: duplicate WaxCylinderPlayer3D cylinder_id '%s'." % cid)
		seen_c[cid] = true
		var consumed := false
		var key_pol := "wax_polluted_" + cid
		var key_rep := "wax_replays_" + cid
		for r in host.readers:
			var expr_str := ""
			if r is MisleadingSign3D:
				expr_str = (r as MisleadingSign3D).pollution_expression
			elif r.get("expression") != null:
				expr_str = str(r.get("expression"))
			if expr_str.contains(key_pol) or expr_str.contains(key_rep) or expr_str.contains("media_pollution_level"):
				consumed = true
				break
		if not consumed:
			out.append("I-03: WaxCylinderPlayer3D '%s' has no consumer reading %s / media_pollution_level." % [cid, key_pol])

	for sg in signs:
		out.append_array(sg.rule_warnings())
		var expr_s := sg.pollution_expression.strip_edges()
		if expr_s != "" and not known.is_empty():
			var err := Facts.check(expr_s, known)
			if err != "":
				out.append("I-03: MisleadingSign3D '%s' expression '%s' invalid (%s)." % [sg.name, expr_s, err])
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for c in cylinders:
		parts.append("%s:%d/%d%s" % [c.fact_id(), c.replay_count, c.safe_replay_limit, " POLLUTED" if c.is_polluted() else ""])
	return "%d maps · %s" % [maps.size(), ", ".join(parts) if not parts.is_empty() else "no wax"]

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
