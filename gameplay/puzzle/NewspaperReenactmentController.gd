class_name NewspaperReenactmentController
extends Node
## Reusable multi-stage controller for Newspaper Historical Re-enactment puzzles.
##
## Coordinates:
##   1. Archive clue discovery grounded in canonical NewspaperCatalog issues.
##   2. Rule I-03 active-light verification before clues unlock re-enactment steps.
##   3. Blackboard predicate evaluation (built-in or delegated to a duck-typed SA-04 validator).
##   4. Stage progression, completion signals, and deterministic reset().

signal stage_changed(old_stage_id: StringName, new_stage_id: StringName)
signal clue_discovered(issue_id: String, clue_id: String)
signal clue_lamp_verified(clue_id: String, light_source_id: String)
signal predicate_evaluated(stage_id: StringName, result: Dictionary)
signal reenactment_completed(scenario_id: String, facts: Dictionary)
signal scenario_reset(scenario_id: String)

const CatalogScript := preload("res://framework/documents/NewspaperCatalog.gd")

@export var scenario_id: String = ""

var stages: Array[Dictionary] = []
var issue_to_clues: Dictionary = {} # issue_id -> Array[String]
var current_stage_index: int = 0
var is_completed: bool = false

var discovered_issues: PackedStringArray = PackedStringArray()
var discovered_clues: PackedStringArray = PackedStringArray()
var verified_clues: PackedStringArray = PackedStringArray()
var facts: Dictionary = {}

var _external_validator: Object = null
var _external_session: Object = null
var _world_rules: Object = null


func configure(
	p_scenario_id: String,
	p_stages: Array[Dictionary],
	p_issue_to_clues: Dictionary = {}
) -> void:
	scenario_id = p_scenario_id
	stages = p_stages.duplicate(true)
	issue_to_clues = p_issue_to_clues.duplicate(true)
	reset()


## Optional duck-typed binding to SA-04 ReenactmentValidator (evaluate_predicates).
func bind_validator(validator: Object) -> void:
	_external_validator = validator


## Optional duck-typed binding to SA-02 NewspaperSessionState.
func bind_newspaper_session(session: Object) -> void:
	_external_session = session


## Optional duck-typed binding to WorldRuleHost (facts dictionary).
func bind_world_rules(rule_host: Object) -> void:
	_world_rules = rule_host


func get_current_stage_id() -> StringName:
	if stages.is_empty():
		return &""
	var idx := clampi(current_stage_index, 0, stages.size() - 1)
	return StringName(str(stages[idx].get("stage_id", "")))


func get_current_stage() -> Dictionary:
	if stages.is_empty():
		return {}
	var idx := clampi(current_stage_index, 0, stages.size() - 1)
	return (stages[idx] as Dictionary).duplicate(true)


func set_fact(key: String, value: Variant, evaluate_now: bool = false) -> void:
	if key.is_empty():
		return
	facts[key] = value
	if _world_rules != null and is_instance_valid(_world_rules) and "facts" in _world_rules:
		var host_facts: Variant = _world_rules.get("facts")
		if host_facts is Dictionary:
			(host_facts as Dictionary)[key] = value
	if evaluate_now:
		evaluate_progression()


func get_fact(key: String, default_value: Variant = null) -> Variant:
	return facts.get(key, default_value)


func has_issue(issue_id: String) -> bool:
	return discovered_issues.has(issue_id)


func has_clue(clue_id: String) -> bool:
	return discovered_clues.has(clue_id)


func is_clue_verified(clue_id: String) -> bool:
	return verified_clues.has(clue_id)


## Discovers a canonical newspaper issue via NewspaperCatalog and unlocks mapped clues.
func discover_issue(issue_id: String) -> Dictionary:
	var issue := CatalogScript.get_issue(issue_id)
	if issue == null:
		return {
			"ok": false,
			"reason": "unknown_issue",
			"issue_id": issue_id,
		}

	if not discovered_issues.has(issue_id):
		discovered_issues.append(issue_id)
	_sync_collection_facts()

	if _external_session != null and is_instance_valid(_external_session) and _external_session.has_method(&"mark_read"):
		_external_session.call(&"mark_read", issue_id)

	var newly_unlocked := PackedStringArray()
	var mapped: Variant = issue_to_clues.get(issue_id, [])
	if mapped is Array:
		for raw_clue in mapped:
			var cid := str(raw_clue)
			if not cid.is_empty() and not discovered_clues.has(cid):
				discovered_clues.append(cid)
				newly_unlocked.append(cid)
				clue_discovered.emit(issue_id, cid)
	_sync_collection_facts()

	var prog := evaluate_progression()
	return {
		"ok": true,
		"issue_id": issue_id,
		"press_code": issue.press_code,
		"incident_id": issue.incident_id,
		"title": issue.title,
		"unlocked_clues": Array(newly_unlocked),
		"stage_id": String(get_current_stage_id()),
		"progression": prog,
	}


## Enforces Rule I-03: an archive clue can only be verified under an active light source.
func verify_clue_under_lamp(clue_id: String, is_lamp_lit: bool, light_source_id: String = "desk_lamp") -> Dictionary:
	if not discovered_clues.has(clue_id):
		return {
			"ok": false,
			"reason": "clue_not_discovered",
			"clue_id": clue_id,
		}
	if not is_lamp_lit:
		return {
			"ok": false,
			"reason": "darkness_unverified",
			"rule_id": "I-03",
			"clue_id": clue_id,
		}

	if not verified_clues.has(clue_id):
		verified_clues.append(clue_id)
		clue_lamp_verified.emit(clue_id, light_source_id)
	facts["lamp_active"] = true
	facts["last_light_source_id"] = light_source_id
	_sync_collection_facts()

	if _external_session != null and is_instance_valid(_external_session) and _external_session.has_method(&"verify_clue"):
		_external_session.call(&"verify_clue", clue_id, true)

	var prog := evaluate_progression()
	return {
		"ok": true,
		"clue_id": clue_id,
		"light_source_id": light_source_id,
		"stage_id": String(get_current_stage_id()),
		"progression": prog,
	}


## Evaluates current stage predicates and advances through satisfied stages.
func evaluate_progression() -> Dictionary:
	if stages.is_empty():
		return {"ok": false, "advanced": false, "stage_id": "", "completed": false}

	var advanced := false
	var last_eval := {"ok": true, "matched": 0, "total": 0, "missing": PackedStringArray()}

	while current_stage_index < stages.size():
		var stage: Dictionary = stages[current_stage_index]
		var stage_id := StringName(str(stage.get("stage_id", "")))
		var preds: Array[Dictionary] = []
		var raw_preds: Variant = stage.get("predicates", [])
		if raw_preds is Array:
			for p in raw_preds:
				if p is Dictionary:
					preds.append(p as Dictionary)

		last_eval = evaluate_predicates(preds, facts)
		predicate_evaluated.emit(stage_id, last_eval)
		if not bool(last_eval.get("ok", false)):
			break

		if current_stage_index + 1 < stages.size():
			var prev_id := stage_id
			current_stage_index += 1
			var next_id := get_current_stage_id()
			advanced = true
			stage_changed.emit(prev_id, next_id)
		else:
			if not is_completed:
				is_completed = true
				reenactment_completed.emit(scenario_id, facts.duplicate(true))
			break

	return {
		"ok": bool(last_eval.get("ok", false)),
		"advanced": advanced,
		"stage_id": String(get_current_stage_id()),
		"stage_index": current_stage_index,
		"completed": is_completed,
		"evaluation": last_eval,
	}


## Evaluates declarative predicates against a facts dictionary.
## Mirrors the frozen SA-04 ReenactmentValidator contract:
##   { "ok": bool, "matched": int, "total": int, "missing": PackedStringArray }
func evaluate_predicates(predicates: Array[Dictionary], facts_dict: Dictionary) -> Dictionary:
	if _external_validator != null and is_instance_valid(_external_validator) and _external_validator.has_method(&"evaluate_predicates"):
		var ext: Variant = _external_validator.call(&"evaluate_predicates", predicates, facts_dict)
		if ext is Dictionary:
			return ext as Dictionary

	var total := predicates.size()
	var matched := 0
	var missing := PackedStringArray()

	for pred in predicates:
		var kind := str(pred.get("type", ""))
		var ok := _eval_single_predicate(kind, pred, facts_dict)
		if ok:
			matched += 1
		else:
			var label := str(pred.get("id", pred.get("clue_id", pred.get("fact", kind))))
			missing.append(label)

	return {
		"ok": matched == total,
		"matched": matched,
		"total": total,
		"missing": missing,
	}


func reset() -> void:
	var prev_stage := get_current_stage_id()
	current_stage_index = 0
	is_completed = false
	discovered_issues = PackedStringArray()
	discovered_clues = PackedStringArray()
	verified_clues = PackedStringArray()
	facts.clear()
	_sync_collection_facts()
	if not stages.is_empty():
		var first_stage := get_current_stage_id()
		if prev_stage != first_stage:
			stage_changed.emit(prev_stage, first_stage)
	scenario_reset.emit(scenario_id)


func get_state_snapshot() -> Dictionary:
	return {
		"scenario_id": scenario_id,
		"stage_index": current_stage_index,
		"stage_id": String(get_current_stage_id()),
		"is_completed": is_completed,
		"discovered_issues": Array(discovered_issues),
		"discovered_clues": Array(discovered_clues),
		"verified_clues": Array(verified_clues),
		"facts": facts.duplicate(true),
	}


func _sync_collection_facts() -> void:
	facts["discovered_issues"] = Array(discovered_issues)
	facts["discovered_clues"] = Array(discovered_clues)
	facts["verified_clues"] = Array(verified_clues)


static func _eval_single_predicate(kind: String, pred: Dictionary, facts_dict: Dictionary) -> bool:
	match kind:
		"issue_discovered":
			var iid := str(pred.get("issue_id", ""))
			var list: Variant = facts_dict.get("discovered_issues", [])
			return list is Array and (list as Array).has(iid)
		"clue_discovered":
			var cid := str(pred.get("clue_id", ""))
			var list: Variant = facts_dict.get("discovered_clues", [])
			return list is Array and (list as Array).has(cid)
		"clue_verified":
			var cid := str(pred.get("clue_id", ""))
			var list: Variant = facts_dict.get("verified_clues", [])
			return list is Array and (list as Array).has(cid)
		"mass_on_plate_range":
			var key := str(pred.get("fact", "counterweight_mass_kg"))
			var mass := float(facts_dict.get(key, 0.0))
			var min_kg := float(pred.get("min_kg", 0.0))
			var max_kg := float(pred.get("max_kg", INF))
			return mass >= min_kg and mass <= max_kg
		"light_beam_active":
			var key := str(pred.get("fact", "lamp_active"))
			return bool(facts_dict.get(key, false))
		"timing_window_sec":
			var trig_key := str(pred.get("triggered_fact", "relay_activated"))
			var elapsed_key := str(pred.get("elapsed_fact", "relay_elapsed_sec"))
			var min_s := float(pred.get("min_sec", 0.0))
			var max_s := float(pred.get("max_sec", 17.0))
			if not bool(facts_dict.get(trig_key, false)):
				return false
			var elapsed := float(facts_dict.get(elapsed_key, INF))
			return elapsed >= min_s and elapsed <= max_s
		"rule_fact_equals":
			var key := str(pred.get("fact", ""))
			if not facts_dict.has(key):
				return false
			return facts_dict[key] == pred.get("expected")
		_:
			return false
