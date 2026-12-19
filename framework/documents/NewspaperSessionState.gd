class_name NewspaperSessionState
extends RefCounted
## Session state for collected/read newspapers and Rule I-03 light-verified clues.
## Enforces Rule I-03 ("离线媒介缓存漂移"): clues inspected in darkness remain
## unverified; inspecting under an active light source (is_lit = true) promotes
## them to verified and emits clue_verified(clue_id).

const _IssueData := preload("res://framework/documents/NewspaperIssueData.gd")
const _Loader := preload("res://framework/documents/NewspaperArchiveLoader.gd")
const _Extractor := preload("res://framework/documents/NewspaperClueExtractor.gd")

signal issue_collected(issue_id: String)
signal issue_read(issue_id: String, is_lit: bool)
signal clue_unlocked(clue_id: String)
signal clue_verified(clue_id: String)

const STATUS_UNKNOWN := &"unknown"
const STATUS_UNVERIFIED := &"unverified"
const STATUS_VERIFIED := &"verified"

var collected_issues: PackedStringArray = PackedStringArray()
var read_issues: PackedStringArray = PackedStringArray()
var lamp_verified_clues: PackedStringArray = PackedStringArray()

var _unlocked_clues: Dictionary = {} # clue_id -> Dictionary
var _clue_status: Dictionary = {}    # clue_id -> StringName


func reset() -> void:
	collected_issues = PackedStringArray()
	read_issues = PackedStringArray()
	lamp_verified_clues = PackedStringArray()
	_unlocked_clues.clear()
	_clue_status.clear()


func collect_issue(issue_id: String) -> bool:
	var id := issue_id.strip_edges()
	if id.is_empty():
		return false
	if id in collected_issues:
		return false
	collected_issues.append(id)
	issue_collected.emit(id)
	return true


func has_collected(issue_id: String) -> bool:
	return issue_id.strip_edges() in collected_issues


func has_read(issue_id: String) -> bool:
	return issue_id.strip_edges() in read_issues


func record_read(issue: _IssueData, is_lit: bool = false) -> Array[Dictionary]:
	if issue == null or not issue.validate():
		return []
	var id := issue.issue_id
	if not (id in read_issues):
		read_issues.append(id)
	issue_read.emit(id, is_lit)

	var clues := _Extractor.extract_clues(issue)
	for clue in clues:
		var cid := str(clue.get("clue_id", "")).strip_edges()
		if cid.is_empty():
			continue
		if not _unlocked_clues.has(cid):
			_unlocked_clues[cid] = clue.duplicate(true)
			_clue_status[cid] = STATUS_UNVERIFIED
			clue_unlocked.emit(cid)
		if is_lit:
			_promote_clue_verified(cid)
	return clues


func record_read_by_id(
	issue_id: String,
	is_lit: bool = false,
	archive_dir: String = _Loader.ARCHIVE_DIR
) -> Array[Dictionary]:
	var issue := _Loader.load_issue(issue_id, archive_dir)
	if issue == null:
		return []
	return record_read(issue, is_lit)


func verify_clue(clue_id: String, is_lit: bool) -> bool:
	var cid := clue_id.strip_edges()
	if not is_lit or not _unlocked_clues.has(cid):
		return false
	return _promote_clue_verified(cid)


func verify_issue_clues(issue_id: String, is_lit: bool) -> PackedStringArray:
	var verified_now := PackedStringArray()
	if not is_lit:
		return verified_now
	var id := issue_id.strip_edges()
	for cid in _unlocked_clues.keys():
		var clue: Dictionary = _unlocked_clues[cid]
		if str(clue.get("issue_id", "")) == id:
			if _promote_clue_verified(str(cid)):
				verified_now.append(str(cid))
	return verified_now


func _promote_clue_verified(clue_id: String) -> bool:
	if _clue_status.get(clue_id, STATUS_UNKNOWN) == STATUS_VERIFIED:
		return false
	_clue_status[clue_id] = STATUS_VERIFIED
	if not (clue_id in lamp_verified_clues):
		lamp_verified_clues.append(clue_id)
	clue_verified.emit(clue_id)
	return true


func is_clue_unlocked(clue_id: String) -> bool:
	return _unlocked_clues.has(clue_id.strip_edges())


func is_clue_verified(clue_id: String) -> bool:
	return _clue_status.get(clue_id.strip_edges(), STATUS_UNKNOWN) == STATUS_VERIFIED


func get_clue_status(clue_id: String) -> StringName:
	return _clue_status.get(clue_id.strip_edges(), STATUS_UNKNOWN)


func get_clue(clue_id: String) -> Dictionary:
	var cid := clue_id.strip_edges()
	if not _unlocked_clues.has(cid):
		return {}
	var copy: Dictionary = (_unlocked_clues[cid] as Dictionary).duplicate(true)
	copy["status"] = str(_clue_status.get(cid, STATUS_UNVERIFIED))
	return copy


func get_unlocked_clues() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cid in _unlocked_clues.keys():
		out.append(get_clue(str(cid)))
	return out


func get_unverified_clue_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for cid in _clue_status.keys():
		if _clue_status[cid] == STATUS_UNVERIFIED:
			out.append(str(cid))
	return out


func get_verified_clue_ids() -> PackedStringArray:
	return lamp_verified_clues.duplicate()


static func _fact_key(prefix: String, raw: String) -> String:
	var clean := ""
	for ch in raw.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			clean += ch
		else:
			clean += "_"
	while clean.contains("__"):
		clean = clean.replace("__", "_")
	return prefix + clean.trim_prefix("_").trim_suffix("_")


func to_world_facts() -> Dictionary:
	var facts: Dictionary = {
		"collected_issue_count": collected_issues.size(),
		"read_issue_count": read_issues.size(),
		"unlocked_clue_count": _unlocked_clues.size(),
		"verified_clue_count": lamp_verified_clues.size(),
	}
	for id in collected_issues:
		facts[_fact_key("issue_collected_", id)] = true
	for id in read_issues:
		facts[_fact_key("issue_read_", id)] = true
	for cid in _unlocked_clues.keys():
		var cid_str := str(cid)
		facts[_fact_key("clue_unlocked_", cid_str)] = true
		facts[_fact_key("clue_verified_", cid_str)] = (_clue_status.get(cid_str, STATUS_UNVERIFIED) == STATUS_VERIFIED)
	return facts


func to_dict() -> Dictionary:
	var clues_copy: Dictionary = {}
	for cid in _unlocked_clues.keys():
		clues_copy[str(cid)] = (_unlocked_clues[cid] as Dictionary).duplicate(true)
	var status_copy: Dictionary = {}
	for cid in _clue_status.keys():
		status_copy[str(cid)] = str(_clue_status[cid])
	return {
		"collected_issues": Array(collected_issues),
		"read_issues": Array(read_issues),
		"lamp_verified_clues": Array(lamp_verified_clues),
		"unlocked_clues": clues_copy,
		"clue_status": status_copy,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	if data.is_empty():
		return
	var raw_collected: Variant = data.get("collected_issues", [])
	if raw_collected is Array:
		for id in raw_collected:
			var s := str(id).strip_edges()
			if not s.is_empty() and not (s in collected_issues):
				collected_issues.append(s)
	var raw_read: Variant = data.get("read_issues", [])
	if raw_read is Array:
		for id in raw_read:
			var s := str(id).strip_edges()
			if not s.is_empty() and not (s in read_issues):
				read_issues.append(s)
	var raw_verified: Variant = data.get("lamp_verified_clues", [])
	if raw_verified is Array:
		for cid in raw_verified:
			var s := str(cid).strip_edges()
			if not s.is_empty() and not (s in lamp_verified_clues):
				lamp_verified_clues.append(s)
	var raw_clues: Variant = data.get("unlocked_clues", {})
	if raw_clues is Dictionary:
		for cid in (raw_clues as Dictionary).keys():
			if raw_clues[cid] is Dictionary:
				_unlocked_clues[str(cid)] = (raw_clues[cid] as Dictionary).duplicate(true)
	var raw_status: Variant = data.get("clue_status", {})
	if raw_status is Dictionary:
		for cid in (raw_status as Dictionary).keys():
			var st := StringName(str(raw_status[cid]))
			_clue_status[str(cid)] = STATUS_VERIFIED if st == STATUS_VERIFIED else STATUS_UNVERIFIED
	for cid in lamp_verified_clues:
		_clue_status[cid] = STATUS_VERIFIED
