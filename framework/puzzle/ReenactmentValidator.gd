class_name ReenactmentValidator
extends RefCounted
## Pure, deterministic predicate evaluator for Long Puzzle Flow historical re-enactments.
##
## Evaluates typed predicates against a merged blackboard `facts: Dictionary`
## (compatible with WorldRuleHost facts, PhysicsCalculator outputs, and NewspaperSessionState clues).
##
## Supported predicate types (`type` or `kind` key):
##   - "clue_verified"        : checks clue verification state
##   - "mass_on_plate_range"  : checks weight on a plate/basket within [min_kg, max_kg]
##   - "light_beam_active"    : checks optical beam/sensor activation (and optional hold duration)
##   - "timing_window_sec"    : checks elapsed time or timestamp delta within [min_sec, max_sec]
##   - "rule_fact_equals"     : checks blackboard/rule fact equality (with float tolerance)
##   - "object_placed_at"     : checks physical prop placement (or absence) at a zone/slot

const DEFAULT_EPSILON: float = 1e-5


static func evaluate_predicates(predicates: Array, facts: Dictionary) -> Dictionary:
	var total: int = predicates.size()
	var matched: int = 0
	var missing := PackedStringArray()

	for i in range(total):
		var raw: Variant = predicates[i]
		if not (raw is Dictionary):
			missing.append("predicate[%d]:invalid_entry" % i)
			continue
		var res: Dictionary = evaluate_predicate(raw as Dictionary, facts)
		if bool(res.get("ok", false)):
			matched += 1
		else:
			var label: String = str(res.get("label", "predicate[%d]" % i))
			var reason: String = str(res.get("reason", "not_satisfied"))
			missing.append("%s:%s" % [label, reason])

	return {
		"ok": matched == total,
		"matched": matched,
		"total": total,
		"missing": missing,
	}


static func evaluate_predicate(predicate: Dictionary, facts: Dictionary) -> Dictionary:
	var ptype: String = str(predicate.get("type", predicate.get("kind", ""))).strip_edges()
	var pid: String = str(predicate.get("id", "")).strip_edges()
	var label: String = pid if not pid.is_empty() else ptype

	match ptype:
		"clue_verified":
			return _eval_clue_verified(predicate, facts, label)
		"mass_on_plate_range":
			return _eval_mass_on_plate_range(predicate, facts, label)
		"light_beam_active":
			return _eval_light_beam_active(predicate, facts, label)
		"timing_window_sec":
			return _eval_timing_window_sec(predicate, facts, label)
		"rule_fact_equals":
			return _eval_rule_fact_equals(predicate, facts, label)
		"object_placed_at":
			return _eval_object_placed_at(predicate, facts, label)
		_:
			return {
				"ok": false,
				"label": label if not label.is_empty() else "unknown",
				"reason": "unsupported_predicate_type(%s)" % ptype,
			}


static func _eval_clue_verified(pred: Dictionary, facts: Dictionary, label: String) -> Dictionary:
	var clue_ids := PackedStringArray()
	if pred.has("clue_ids") and (pred["clue_ids"] is Array or pred["clue_ids"] is PackedStringArray):
		for cid in pred["clue_ids"]:
			var s := str(cid).strip_edges()
			if not s.is_empty():
				clue_ids.append(s)
	else:
		var single := str(pred.get("clue_id", pred.get("clue", ""))).strip_edges()
		if not single.is_empty():
			clue_ids.append(single)

	if clue_ids.is_empty():
		return {"ok": false, "label": label, "reason": "missing_clue_id"}

	for cid in clue_ids:
		if not _is_clue_verified(cid, facts):
			return {"ok": false, "label": "%s(%s)" % [label, cid], "reason": "clue_not_verified"}

	return {"ok": true, "label": label, "reason": "ok"}


static func _is_clue_verified(clue_id: String, facts: Dictionary) -> bool:
	var verified: Variant = facts.get("verified_clues", null)
	if verified is PackedStringArray:
		if clue_id in (verified as PackedStringArray):
			return true
	elif verified is Array:
		for entry in verified as Array:
			if str(entry) == clue_id:
				return true
	elif verified is Dictionary:
		if bool((verified as Dictionary).get(clue_id, false)):
			return true

	if bool(facts.get("clue_verified_" + clue_id, false)):
		return true

	var clues: Variant = facts.get("clues", null)
	if clues is Dictionary:
		var state: Variant = (clues as Dictionary).get(clue_id, null)
		if state is bool and bool(state):
			return true
		if state is String and (state as String) == "verified":
			return true
		if state is Dictionary and bool((state as Dictionary).get("verified", false)):
			return true

	return false


static func _eval_mass_on_plate_range(pred: Dictionary, facts: Dictionary, label: String) -> Dictionary:
	var plate_id: String = str(pred.get("plate_id", pred.get("anchor_id", ""))).strip_edges()
	var min_kg: float = float(pred.get("min_kg", pred.get("min", 0.0)))
	var max_kg: float = float(pred.get("max_kg", pred.get("max", INF)))
	var eps: float = float(pred.get("tolerance", DEFAULT_EPSILON))

	var mass_val: Variant = null
	var plate_tags: Array = []

	var plates: Variant = facts.get("plates", null)
	if not plate_id.is_empty() and plates is Dictionary and (plates as Dictionary).has(plate_id):
		var pdata: Variant = (plates as Dictionary)[plate_id]
		if pdata is Dictionary:
			var pd := pdata as Dictionary
			if pd.has("mass_kg"):
				mass_val = pd["mass_kg"]
			elif pd.has("mass"):
				mass_val = pd["mass"]
			var raw_tags: Variant = pd.get("tags", [])
			if raw_tags is Array:
				plate_tags = raw_tags as Array
			elif raw_tags is PackedStringArray:
				for t in raw_tags as PackedStringArray:
					plate_tags.append(t)
		else:
			mass_val = pdata
	elif not plate_id.is_empty() and facts.has("plate_mass_" + plate_id):
		mass_val = facts["plate_mass_" + plate_id]
	elif facts.has("mass_on_plate_kg"):
		mass_val = facts["mass_on_plate_kg"]
	elif facts.has("mass_kg"):
		mass_val = facts["mass_kg"]

	var full_label := "%s(%s)" % [label, plate_id] if not plate_id.is_empty() else label
	if mass_val == null or not (mass_val is int or mass_val is float):
		return {"ok": false, "label": full_label, "reason": "mass_unavailable"}

	var mass_kg: float = float(mass_val)
	if is_nan(mass_kg) or is_inf(mass_kg):
		return {"ok": false, "label": full_label, "reason": "mass_non_finite"}

	var forbidden: Variant = pred.get("forbidden_tags", [])
	if forbidden is Array or forbidden is PackedStringArray:
		for ftag in forbidden:
			if str(ftag) in plate_tags:
				return {"ok": false, "label": full_label, "reason": "forbidden_tag(%s)" % str(ftag)}

	if mass_kg < min_kg - eps or mass_kg > max_kg + eps:
		return {
			"ok": false,
			"label": full_label,
			"reason": "mass_out_of_range(%.3f not in [%.3f, %.3f])" % [mass_kg, min_kg, max_kg],
		}

	return {"ok": true, "label": full_label, "reason": "ok"}


static func _eval_light_beam_active(pred: Dictionary, facts: Dictionary, label: String) -> Dictionary:
	var target_id: String = str(pred.get("target_id", pred.get("sensor_id", pred.get("beam_id", "")))).strip_edges()
	var min_dur: float = float(pred.get("min_duration_sec", pred.get("hold_seconds", 0.0)))
	var eps: float = float(pred.get("tolerance", DEFAULT_EPSILON))
	var full_label := "%s(%s)" % [label, target_id] if not target_id.is_empty() else label

	var entry: Variant = null
	var beams: Variant = facts.get("light_beams", null)
	if not target_id.is_empty() and beams is Dictionary and (beams as Dictionary).has(target_id):
		entry = (beams as Dictionary)[target_id]
	elif not target_id.is_empty() and facts.has("light_beam_" + target_id):
		entry = facts["light_beam_" + target_id]
	elif target_id.is_empty() and facts.has("light_beam_active"):
		entry = facts["light_beam_active"]

	if entry == null:
		return {"ok": false, "label": full_label, "reason": "beam_inactive"}

	var active: bool = false
	var duration: float = 0.0
	if entry is bool:
		active = bool(entry)
		duration = min_dur if active else 0.0
	elif entry is int or entry is float:
		duration = float(entry)
		active = duration > 0.0
	elif entry is Dictionary:
		var ed := entry as Dictionary
		active = bool(ed.get("active", false))
		duration = float(ed.get("duration_sec", ed.get("duration", min_dur if active else 0.0)))

	if not active:
		return {"ok": false, "label": full_label, "reason": "beam_inactive"}
	if min_dur > 0.0 and duration < min_dur - eps:
		return {
			"ok": false,
			"label": full_label,
			"reason": "beam_duration_short(%.3f < %.3f)" % [duration, min_dur],
		}

	return {"ok": true, "label": full_label, "reason": "ok"}


static func _eval_timing_window_sec(pred: Dictionary, facts: Dictionary, label: String) -> Dictionary:
	var window_id: String = str(pred.get("window_id", "")).strip_edges()
	var min_sec: float = float(pred.get("min_sec", 0.0))
	var max_sec: float = float(pred.get("max_sec", pred.get("max_window_sec", pred.get("window_sec", INF))))
	var eps: float = float(pred.get("tolerance", DEFAULT_EPSILON))
	var full_label := "%s(%s)" % [label, window_id] if not window_id.is_empty() else label

	var delta_val: Variant = null
	var start_key: String = str(pred.get("start_fact", "")).strip_edges()
	var end_key: String = str(pred.get("end_fact", "")).strip_edges()

	if not start_key.is_empty() and not end_key.is_empty():
		var start_t: Variant = _lookup_fact(facts, start_key)
		var end_t: Variant = _lookup_fact(facts, end_key)
		if (start_t is int or start_t is float) and (end_t is int or end_t is float):
			delta_val = float(end_t) - float(start_t)
	else:
		var windows: Variant = facts.get("timing_windows", null)
		if not window_id.is_empty() and windows is Dictionary and (windows as Dictionary).has(window_id):
			delta_val = (windows as Dictionary)[window_id]
		elif not window_id.is_empty() and facts.has("timing_" + window_id):
			delta_val = facts["timing_" + window_id]
		elif facts.has("elapsed_sec"):
			delta_val = facts["elapsed_sec"]
		elif facts.has("timing_window_sec"):
			delta_val = facts["timing_window_sec"]

	if delta_val == null or not (delta_val is int or delta_val is float):
		return {"ok": false, "label": full_label, "reason": "timing_unavailable"}

	var elapsed: float = float(delta_val)
	if is_nan(elapsed) or is_inf(elapsed):
		return {"ok": false, "label": full_label, "reason": "timing_non_finite"}
	if elapsed < min_sec - eps or elapsed > max_sec + eps:
		return {
			"ok": false,
			"label": full_label,
			"reason": "timing_out_of_window(%.3f not in [%.3f, %.3f])" % [elapsed, min_sec, max_sec],
		}

	return {"ok": true, "label": full_label, "reason": "ok"}


static func _eval_rule_fact_equals(pred: Dictionary, facts: Dictionary, label: String) -> Dictionary:
	var key: String = str(pred.get("fact_key", pred.get("key", ""))).strip_edges()
	if key.is_empty():
		return {"ok": false, "label": label, "reason": "missing_fact_key"}
	if not pred.has("expected") and not pred.has("value"):
		return {"ok": false, "label": "%s(%s)" % [label, key], "reason": "missing_expected_value"}

	var expected: Variant = pred.get("expected", pred.get("value"))
	var eps: float = float(pred.get("tolerance", DEFAULT_EPSILON))
	var full_label := "%s(%s)" % [label, key]

	if not _has_fact(facts, key):
		return {"ok": false, "label": full_label, "reason": "fact_missing"}

	var actual: Variant = _lookup_fact(facts, key)
	if _values_equal(actual, expected, eps):
		return {"ok": true, "label": full_label, "reason": "ok"}

	return {
		"ok": false,
		"label": full_label,
		"reason": "fact_mismatch(actual=%s, expected=%s)" % [str(actual), str(expected)],
	}


static func _eval_object_placed_at(pred: Dictionary, facts: Dictionary, label: String) -> Dictionary:
	var object_id: String = str(pred.get("object_id", pred.get("prop_tag", ""))).strip_edges()
	var zone_id: String = str(pred.get("zone_id", pred.get("anchor_id", pred.get("slot_id", "")))).strip_edges()
	var require_absent: bool = bool(pred.get("require_absent", false))
	var max_dist: float = float(pred.get("max_distance_m", -1.0))

	if object_id.is_empty() or zone_id.is_empty():
		return {"ok": false, "label": label, "reason": "missing_object_or_zone"}

	var full_label := "%s(%s@%s)" % [label, object_id, zone_id]
	var is_present: bool = _is_object_at_zone(object_id, zone_id, max_dist, facts)

	if require_absent:
		if not is_present:
			return {"ok": true, "label": full_label, "reason": "ok"}
		return {"ok": false, "label": full_label, "reason": "object_still_present"}

	if is_present:
		return {"ok": true, "label": full_label, "reason": "ok"}
	return {"ok": false, "label": full_label, "reason": "object_not_in_zone"}


static func _is_object_at_zone(object_id: String, zone_id: String, max_dist: float, facts: Dictionary) -> bool:
	var placements: Variant = facts.get("placements", null)
	if placements is Dictionary and (placements as Dictionary).has(zone_id):
		var slot: Variant = (placements as Dictionary)[zone_id]
		if slot is String or slot is StringName:
			if str(slot) == object_id:
				return true
		elif slot is Array:
			for item in slot as Array:
				if str(item) == object_id:
					return true
		elif slot is PackedStringArray:
			if object_id in (slot as PackedStringArray):
				return true

	var obj_zones: Variant = facts.get("object_zones", null)
	if obj_zones is Dictionary and str((obj_zones as Dictionary).get(object_id, "")) == zone_id:
		return true

	if max_dist >= 0.0:
		var obj_pos_map: Variant = facts.get("object_positions", null)
		var zone_pos_map: Variant = facts.get("zone_positions", null)
		if obj_pos_map is Dictionary and zone_pos_map is Dictionary:
			var op: Variant = (obj_pos_map as Dictionary).get(object_id, null)
			var zp: Variant = (zone_pos_map as Dictionary).get(zone_id, null)
			if op is Vector3 and zp is Vector3:
				if (op as Vector3).distance_to(zp as Vector3) <= max_dist + DEFAULT_EPSILON:
					return true

	return false


static func _has_fact(facts: Dictionary, key: String) -> bool:
	if facts.has(key):
		return true
	var rf: Variant = facts.get("rule_facts", null)
	return rf is Dictionary and (rf as Dictionary).has(key)


static func _lookup_fact(facts: Dictionary, key: String) -> Variant:
	if facts.has(key):
		return facts[key]
	var rf: Variant = facts.get("rule_facts", null)
	if rf is Dictionary and (rf as Dictionary).has(key):
		return (rf as Dictionary)[key]
	return null


static func _values_equal(actual: Variant, expected: Variant, eps: float) -> bool:
	if (actual is int or actual is float) and (expected is int or expected is float):
		return absf(float(actual) - float(expected)) <= eps
	if (actual is String or actual is StringName) and (expected is String or expected is StringName):
		return str(actual) == str(expected)
	return actual == expected
