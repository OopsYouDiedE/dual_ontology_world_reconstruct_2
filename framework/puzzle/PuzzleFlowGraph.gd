class_name PuzzleFlowGraph
extends RefCounted
## Declarative ordered & branching DAG engine for Long Puzzle Flow chains.
##
## Models multi-stage historical re-enactment chains (`clue`, `reenactment`,
## `mutation`, `goal`) decoupled from any hardcoded level script, with
## predicate validation via ReenactmentValidator and full JSON-safe serialization.

const _Validator := preload("res://framework/puzzle/ReenactmentValidator.gd")

signal stage_completed(stage_id: String, stage_data: Dictionary)
signal graph_completed()
signal graph_reset()

const VALID_KINDS: Array[StringName] = [&"clue", &"reenactment", &"mutation", &"goal"]
const STATUS_LOCKED: StringName = &"locked"
const STATUS_AVAILABLE: StringName = &"available"
const STATUS_COMPLETED: StringName = &"completed"
const STATUS_UNKNOWN: StringName = &"unknown"

var graph_id: String = ""
var _stages: Dictionary = {}              # stage_id -> stage dict
var _stage_order: PackedStringArray = PackedStringArray()
var _completed: Dictionary = {}           # stage_id -> true
var _completed_order: PackedStringArray = PackedStringArray()


func _init(p_graph_id: String = "") -> void:
	graph_id = p_graph_id


## Registers a stage in the DAG.
## Accepts either:
##   - add_stage({"stage_id": "s1", "stage_kind": &"clue", ...})
##   - add_stage("s1", {"stage_kind": &"clue", ...})
##   - add_stage("s1", &"clue", prereqs, required_clues, predicates, mutations, metadata)
func add_stage(
	stage_id_or_def: Variant,
	stage_kind_or_cfg: Variant = &"clue",
	prerequisites: PackedStringArray = PackedStringArray(),
	required_clues: PackedStringArray = PackedStringArray(),
	predicates: Array = [],
	mutations: Array = [],
	metadata: Dictionary = {}
) -> bool:
	var sid: String = ""
	var kind: StringName = &"clue"
	var prereqs := PackedStringArray()
	var clues := PackedStringArray()
	var preds: Array[Dictionary] = []
	var muts: Array[Dictionary] = []
	var meta: Dictionary = {}

	if stage_id_or_def is Dictionary:
		var def := stage_id_or_def as Dictionary
		sid = str(def.get("stage_id", def.get("id", ""))).strip_edges()
		kind = StringName(str(def.get("stage_kind", def.get("kind", "clue"))))
		prereqs = _to_packed_strings(def.get("prerequisites", def.get("requires", [])))
		clues = _to_packed_strings(def.get("required_clues", []))
		preds = _to_dict_array(def.get("predicates", []))
		muts = _to_dict_array(def.get("mutations", []))
		var raw_meta: Variant = def.get("metadata", {})
		meta = (raw_meta as Dictionary).duplicate(true) if raw_meta is Dictionary else {}
	else:
		sid = str(stage_id_or_def).strip_edges()
		if stage_kind_or_cfg is Dictionary:
			var cfg := stage_kind_or_cfg as Dictionary
			kind = StringName(str(cfg.get("stage_kind", cfg.get("kind", "clue"))))
			prereqs = _to_packed_strings(cfg.get("prerequisites", cfg.get("requires", [])))
			clues = _to_packed_strings(cfg.get("required_clues", []))
			preds = _to_dict_array(cfg.get("predicates", []))
			muts = _to_dict_array(cfg.get("mutations", []))
			var raw_meta: Variant = cfg.get("metadata", {})
			meta = (raw_meta as Dictionary).duplicate(true) if raw_meta is Dictionary else {}
		else:
			kind = StringName(str(stage_kind_or_cfg))
			prereqs = prerequisites.duplicate()
			clues = required_clues.duplicate()
			preds = _to_dict_array(predicates)
			muts = _to_dict_array(mutations)
			meta = metadata.duplicate(true)

	if sid.is_empty():
		return false
	if not (kind in VALID_KINDS):
		return false

	var is_new := not _stages.has(sid)
	_stages[sid] = {
		"stage_id": sid,
		"stage_kind": kind,
		"prerequisites": prereqs,
		"required_clues": clues,
		"predicates": preds,
		"mutations": muts,
		"metadata": meta,
	}
	if is_new:
		_stage_order.append(sid)
	return true


func has_stage(stage_id: String) -> bool:
	return _stages.has(stage_id)


func get_stage(stage_id: String) -> Dictionary:
	if not _stages.has(stage_id):
		return {}
	return (_stages[stage_id] as Dictionary).duplicate(true)


func list_stage_ids() -> PackedStringArray:
	return _stage_order.duplicate()


func get_stage_status(stage_id: String) -> StringName:
	if not _stages.has(stage_id):
		return STATUS_UNKNOWN
	if _completed.has(stage_id):
		return STATUS_COMPLETED
	var prereqs: PackedStringArray = (_stages[stage_id] as Dictionary)["prerequisites"]
	for pid in prereqs:
		if not _completed.has(pid):
			return STATUS_LOCKED
	return STATUS_AVAILABLE


func get_available_stages() -> PackedStringArray:
	var out := PackedStringArray()
	for sid in _stage_order:
		if get_stage_status(sid) == STATUS_AVAILABLE:
			out.append(sid)
	return out


func get_completed_stages() -> PackedStringArray:
	return _completed_order.duplicate()


func is_goal_reached() -> bool:
	if _stage_order.is_empty():
		return false
	var goal_count: int = 0
	for sid in _stage_order:
		var kind: StringName = (_stages[sid] as Dictionary)["stage_kind"]
		if kind == &"goal":
			goal_count += 1
			if not _completed.has(sid):
				return false
	if goal_count > 0:
		return true
	return _completed.size() == _stage_order.size()


## Validates graph integrity: valid kinds, existing prerequisites, and acyclicity (DAG).
func validate_dag() -> Dictionary:
	var errors := PackedStringArray()
	for sid in _stage_order:
		var st: Dictionary = _stages[sid]
		var kind: StringName = st["stage_kind"]
		if not (kind in VALID_KINDS):
			errors.append("invalid_kind:%s(%s)" % [sid, str(kind)])
		var prereqs: PackedStringArray = st["prerequisites"]
		for pid in prereqs:
			if pid == sid:
				errors.append("self_cycle:%s" % sid)
			elif not _stages.has(pid):
				errors.append("missing_prerequisite:%s->%s" % [sid, pid])

	# Cycle detection using 3-color DFS (0=unvisited, 1=visiting, 2=visited)
	var color: Dictionary = {}
	for sid in _stage_order:
		color[sid] = 0

	for sid in _stage_order:
		if int(color[sid]) == 0:
			if _dfs_has_cycle(sid, color):
				errors.append("cycle_detected:%s" % sid)
				break

	return {
		"ok": errors.is_empty(),
		"errors": errors,
	}


func _dfs_has_cycle(sid: String, color: Dictionary) -> bool:
	color[sid] = 1
	var prereqs: PackedStringArray = (_stages[sid] as Dictionary)["prerequisites"]
	for pid in prereqs:
		if not _stages.has(pid):
			continue
		var c: int = int(color.get(pid, 0))
		if c == 1:
			return true
		if c == 0 and _dfs_has_cycle(pid, color):
			return true
	color[sid] = 2
	return false


## Evaluates whether `stage_id` can advance given merged `facts`.
func can_advance(stage_id: String, facts: Dictionary = {}) -> Dictionary:
	if not _stages.has(stage_id):
		return {
			"ok": false,
			"stage_id": stage_id,
			"reason": "unknown_stage",
			"missing_prereqs": PackedStringArray(),
			"missing_clues": PackedStringArray(),
			"validation": {"ok": false, "matched": 0, "total": 0, "missing": PackedStringArray()},
		}

	if _completed.has(stage_id):
		return {
			"ok": false,
			"stage_id": stage_id,
			"reason": "already_completed",
			"missing_prereqs": PackedStringArray(),
			"missing_clues": PackedStringArray(),
			"validation": {"ok": true, "matched": 0, "total": 0, "missing": PackedStringArray()},
		}

	var st: Dictionary = _stages[stage_id]
	var missing_prereqs := PackedStringArray()
	for pid in st["prerequisites"] as PackedStringArray:
		if not _completed.has(pid):
			missing_prereqs.append(pid)

	var missing_clues := PackedStringArray()
	for cid in st["required_clues"] as PackedStringArray:
		if not _has_required_clue(cid, facts):
			missing_clues.append(cid)

	var preds: Array = st["predicates"]
	var validation: Dictionary = _Validator.evaluate_predicates(preds, facts)

	var ok: bool = missing_prereqs.is_empty() and missing_clues.is_empty() and bool(validation.get("ok", false))
	var reason: String = "ok"
	if not missing_prereqs.is_empty():
		reason = "prerequisites_not_met"
	elif not missing_clues.is_empty():
		reason = "required_clues_missing"
	elif not bool(validation.get("ok", false)):
		reason = "predicates_not_satisfied"

	return {
		"ok": ok,
		"stage_id": stage_id,
		"reason": reason,
		"missing_prereqs": missing_prereqs,
		"missing_clues": missing_clues,
		"validation": validation,
	}


## Attempts to complete `stage_id`. Returns mutations to apply if advanced.
func advance_stage(stage_id: String, facts: Dictionary = {}, force: bool = false) -> Dictionary:
	if not _stages.has(stage_id):
		return {
			"ok": false,
			"stage_id": stage_id,
			"status": STATUS_UNKNOWN,
			"mutations": [],
			"reason": "unknown_stage",
		}

	var check: Dictionary = can_advance(stage_id, facts)
	if not force and not bool(check.get("ok", false)):
		return {
			"ok": false,
			"stage_id": stage_id,
			"status": get_stage_status(stage_id),
			"mutations": [],
			"reason": str(check.get("reason", "cannot_advance")),
			"check": check,
		}

	if _completed.has(stage_id):
		return {
			"ok": false,
			"stage_id": stage_id,
			"status": STATUS_COMPLETED,
			"mutations": [],
			"reason": "already_completed",
			"check": check,
		}

	var was_goal_reached := is_goal_reached()
	_completed[stage_id] = true
	_completed_order.append(stage_id)

	var st: Dictionary = get_stage(stage_id)
	var muts: Array = (st.get("mutations", []) as Array).duplicate(true)
	stage_completed.emit(stage_id, st)

	if not was_goal_reached and is_goal_reached():
		graph_completed.emit()

	return {
		"ok": true,
		"stage_id": stage_id,
		"status": STATUS_COMPLETED,
		"mutations": muts,
		"reason": "ok",
		"check": check,
	}


func reset() -> void:
	_completed.clear()
	_completed_order.clear()
	graph_reset.emit()


func to_dict() -> Dictionary:
	var serialized_stages: Array = []
	for sid in _stage_order:
		var st: Dictionary = _stages[sid]
		serialized_stages.append({
			"stage_id": str(st["stage_id"]),
			"stage_kind": str(st["stage_kind"]),
			"prerequisites": Array(st["prerequisites"] as PackedStringArray),
			"required_clues": Array(st["required_clues"] as PackedStringArray),
			"predicates": (st["predicates"] as Array).duplicate(true),
			"mutations": (st["mutations"] as Array).duplicate(true),
			"metadata": (st["metadata"] as Dictionary).duplicate(true),
		})
	return {
		"schema_version": 1,
		"graph_id": graph_id,
		"stages": serialized_stages,
		"completed_order": Array(_completed_order),
	}


func from_dict(data: Dictionary) -> bool:
	if not (data is Dictionary):
		return false
	var raw_stages: Variant = data.get("stages", null)
	if not (raw_stages is Array):
		return false

	_stages.clear()
	_stage_order.clear()
	_completed.clear()
	_completed_order.clear()
	graph_id = str(data.get("graph_id", ""))

	for item in raw_stages as Array:
		if not (item is Dictionary):
			return false
		if not add_stage(item as Dictionary):
			return false

	var raw_completed: Variant = data.get("completed_order", [])
	if raw_completed is Array or raw_completed is PackedStringArray:
		for sid in raw_completed:
			var s := str(sid)
			if _stages.has(s) and not _completed.has(s):
				_completed[s] = true
				_completed_order.append(s)
	return true


static func _has_required_clue(clue_id: String, facts: Dictionary) -> bool:
	# Satisfied if present in verified_clues, unlocked_clues, collected_clues, or clue_<id>
	for bucket_key in ["verified_clues", "unlocked_clues", "collected_clues", "discovered_clues"]:
		var bucket: Variant = facts.get(bucket_key, null)
		if bucket is PackedStringArray and clue_id in (bucket as PackedStringArray):
			return true
		elif bucket is Array:
			for entry in bucket as Array:
				if str(entry) == clue_id:
					return true
		elif bucket is Dictionary and bool((bucket as Dictionary).get(clue_id, false)):
			return true
	if bool(facts.get("clue_verified_" + clue_id, false)) or bool(facts.get("clue_" + clue_id, false)):
		return true
	var clues: Variant = facts.get("clues", null)
	if clues is Dictionary and (clues as Dictionary).has(clue_id):
		var v: Variant = (clues as Dictionary)[clue_id]
		if v is bool:
			return bool(v)
		if v is String:
			return (v as String) in ["unlocked", "verified", "read"]
		if v is Dictionary:
			return bool((v as Dictionary).get("verified", false)) or bool((v as Dictionary).get("unlocked", false))
	return false


static func _to_packed_strings(raw: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if raw is PackedStringArray:
		for s in raw as PackedStringArray:
			var t := str(s).strip_edges()
			if not t.is_empty():
				out.append(t)
	elif raw is Array:
		for s in raw as Array:
			var t := str(s).strip_edges()
			if not t.is_empty():
				out.append(t)
	elif raw is String and not (raw as String).strip_edges().is_empty():
		out.append((raw as String).strip_edges())
	return out


static func _to_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item in raw as Array:
			if item is Dictionary:
				out.append((item as Dictionary).duplicate(true))
	return out
