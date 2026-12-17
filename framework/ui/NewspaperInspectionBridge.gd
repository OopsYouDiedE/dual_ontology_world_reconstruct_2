class_name NewspaperInspectionBridge
extends Node
## Bridges 3D BroadsheetStack props, NewspaperReaderOverlay modal UI,
## Rule I-03 lamp-light verification, inventory pickup, and optional duck-typed
## NewspaperSessionState / NewspaperArchiveLoader instances.

signal inspection_started(issue_id: String, prop: Node, is_lit: bool)
signal inspection_closed(issue_id: String, pages_read: int, lamp_verified: bool)
signal issue_taken(issue_id: String, prop: Node)
signal issue_lamp_verified(issue_id: String, prop: Node, intensity: float)

const _NewspaperCatalog := preload("res://framework/documents/NewspaperCatalog.gd")
const _ReaderOverlayScript := preload("res://framework/ui/NewspaperReaderOverlay.gd")

var _reader: Node = null
var _inventory: Node = null
var _session_state: Object = null
var _archive_loader: Object = null

var _active_prop: Node = null
var _active_issue_id: String = ""
var _active_is_lit: bool = false
var _active_lamp_intensity: float = 0.0
var _active_lamp_verified: bool = false

var _collected_issues: Dictionary = {}
var _verified_issues: Dictionary = {}
var _read_pages_by_issue: Dictionary = {}


func bind(reader: Node, inventory: Node = null, session_state: Object = null, archive_loader: Object = null) -> void:
	_disconnect_reader()
	_reader = reader
	_inventory = inventory
	_session_state = session_state
	_archive_loader = archive_loader
	_connect_reader()


func ensure_reader(parent: Node = null) -> Node:
	if is_instance_valid(_reader):
		return _reader
	var overlay: Node = _ReaderOverlayScript.new()
	overlay.name = "NewspaperReaderOverlay"
	var host := parent if is_instance_valid(parent) else self
	host.add_child(overlay)
	bind(overlay, _inventory, _session_state, _archive_loader)
	return _reader


func get_reader() -> Node:
	return _reader


func set_inventory(inventory: Node) -> void:
	_inventory = inventory


func set_session_state(session_state: Object) -> void:
	_session_state = session_state


func set_archive_loader(archive_loader: Object) -> void:
	_archive_loader = archive_loader


func is_reading() -> bool:
	return is_instance_valid(_reader) and _reader.has_method("is_open") and bool(_reader.call("is_open"))


func get_active_issue_id() -> String:
	return _active_issue_id if is_reading() else ""


func is_issue_verified(issue_id: String) -> bool:
	if bool(_verified_issues.get(issue_id, false)):
		return true
	if _session_state != null and _session_state.has_method("is_issue_verified"):
		return bool(_session_state.call("is_issue_verified", issue_id))
	return false


func is_issue_collected(issue_id: String) -> bool:
	return bool(_collected_issues.get(issue_id, false))


func get_read_pages(issue_id: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var seen: Dictionary = _read_pages_by_issue.get(issue_id, {})
	var keys := seen.keys()
	keys.sort()
	for k in keys:
		out.append(int(k))
	return out


func get_state_snapshot() -> Dictionary:
	var pages_copy := {}
	for k in _read_pages_by_issue.keys():
		pages_copy[k] = Array(get_read_pages(str(k)))
	return {
		"reading": is_reading(),
		"active_issue_id": _active_issue_id,
		"active_is_lit": _active_is_lit,
		"active_lamp_verified": _active_lamp_verified,
		"collected_issues": _collected_issues.keys(),
		"verified_issues": _verified_issues.keys(),
		"read_pages": pages_copy,
	}


func inspect_prop(prop: Node) -> bool:
	if not is_instance_valid(prop):
		return false
	ensure_reader()

	var payload := {}
	if prop.has_method("mark_inspected"):
		payload = prop.call("mark_inspected")
	elif prop.has_method("get_inspection_payload"):
		payload = prop.call("get_inspection_payload")

	var target_id: String = str(payload.get("issue_id", prop.get("issue_id") if "issue_id" in prop else ""))
	var issue: NewspaperIssueData = payload.get("issue", null) as NewspaperIssueData
	if issue == null:
		issue = _resolve_issue(target_id)
	if issue == null or not issue.validate():
		return false

	var allow_take: bool = bool(payload.get("allow_take", false))
	var is_lit: bool = bool(payload.get("is_lit", false))
	var intensity: float = float(payload.get("lamp_intensity", 0.0))
	var lamp_verified: bool = bool(payload.get("lamp_verified", is_lit))

	_active_prop = prop
	return _open_issue_internal(issue, allow_take, is_lit, intensity, lamp_verified, prop)


func inspect_issue_id(issue_id: String, allow_take: bool = false, is_lit: bool = false, lamp_intensity: float = 0.0) -> bool:
	ensure_reader()
	var issue := _resolve_issue(issue_id)
	if issue == null or not issue.validate():
		return false
	_active_prop = null
	return _open_issue_internal(issue, allow_take, is_lit, lamp_intensity, is_lit, null)


func close_active() -> void:
	if is_reading() and _reader.has_method("close_reader"):
		_reader.call("close_reader")


func _open_issue_internal(
	issue: NewspaperIssueData,
	allow_take: bool,
	is_lit: bool,
	lamp_intensity: float,
	lamp_verified: bool,
	prop: Node
) -> bool:
	if not is_instance_valid(_reader) or not _reader.has_method("open_issue"):
		return false
	if not bool(_reader.call("open_issue", issue, allow_take)):
		return false

	_active_issue_id = issue.issue_id
	_active_is_lit = is_lit
	_active_lamp_intensity = lamp_intensity
	_active_lamp_verified = lamp_verified
	_record_page_read(issue.issue_id, 0)
	_notify_session_read(issue.issue_id, 0, is_lit)

	inspection_started.emit(issue.issue_id, prop, is_lit)
	if lamp_verified:
		_verified_issues[issue.issue_id] = true
		_notify_session_verified(issue.issue_id, lamp_intensity)
		issue_lamp_verified.emit(issue.issue_id, prop, lamp_intensity)
	return true


func _resolve_issue(issue_id: String) -> NewspaperIssueData:
	if issue_id.strip_edges().is_empty():
		return null
	if _archive_loader != null and _archive_loader.has_method("load_issue"):
		var loaded: Variant = _archive_loader.call("load_issue", issue_id)
		if loaded is NewspaperIssueData:
			return loaded as NewspaperIssueData
	return _NewspaperCatalog.get_issue(issue_id)


func _record_page_read(issue_id: String, page_index: int) -> void:
	if not _read_pages_by_issue.has(issue_id):
		_read_pages_by_issue[issue_id] = {}
	(_read_pages_by_issue[issue_id] as Dictionary)[page_index] = true


func _connect_reader() -> void:
	if not is_instance_valid(_reader):
		return
	if _reader.has_signal("page_changed") and not _reader.is_connected("page_changed", _on_reader_page_changed):
		_reader.connect("page_changed", _on_reader_page_changed)
	if _reader.has_signal("closed") and not _reader.is_connected("closed", _on_reader_closed):
		_reader.connect("closed", _on_reader_closed)
	if _reader.has_signal("take_requested") and not _reader.is_connected("take_requested", _on_reader_take_requested):
		_reader.connect("take_requested", _on_reader_take_requested)


func _disconnect_reader() -> void:
	if not is_instance_valid(_reader):
		return
	if _reader.has_signal("page_changed") and _reader.is_connected("page_changed", _on_reader_page_changed):
		_reader.disconnect("page_changed", _on_reader_page_changed)
	if _reader.has_signal("closed") and _reader.is_connected("closed", _on_reader_closed):
		_reader.disconnect("closed", _on_reader_closed)
	if _reader.has_signal("take_requested") and _reader.is_connected("take_requested", _on_reader_take_requested):
		_reader.disconnect("take_requested", _on_reader_take_requested)


func _on_reader_page_changed(page_index: int, _page_count: int) -> void:
	if _active_issue_id.is_empty():
		return
	_record_page_read(_active_issue_id, page_index)
	_notify_session_read(_active_issue_id, page_index, _active_is_lit)


func _on_reader_closed(issue_id: String) -> void:
	var closed_id := issue_id if not issue_id.is_empty() else _active_issue_id
	var pages_count := get_read_pages(closed_id).size()
	var verified := _active_lamp_verified or is_issue_verified(closed_id)
	_active_prop = null
	_active_issue_id = ""
	_active_is_lit = false
	_active_lamp_intensity = 0.0
	_active_lamp_verified = false
	inspection_closed.emit(closed_id, pages_count, verified)


func _on_reader_take_requested(issue_id: String) -> void:
	var prop := _active_prop
	var took := false
	if is_instance_valid(prop) and prop.has_method("take_copy"):
		took = bool(prop.call("take_copy", _inventory))
	else:
		took = true
	if took:
		_collected_issues[issue_id] = true
		_notify_session_collected(issue_id)
		issue_taken.emit(issue_id, prop)
		close_active()


func _notify_session_read(issue_id: String, page_index: int, is_lit: bool) -> void:
	if _session_state == null:
		return
	if _session_state.has_method("mark_page_read"):
		_session_state.call("mark_page_read", issue_id, page_index, is_lit)
	elif _session_state.has_method("mark_read"):
		_session_state.call("mark_read", issue_id)


func _notify_session_collected(issue_id: String) -> void:
	if _session_state == null:
		return
	if _session_state.has_method("mark_collected"):
		_session_state.call("mark_collected", issue_id)


func _notify_session_verified(issue_id: String, intensity: float) -> void:
	if _session_state == null:
		return
	if _session_state.has_method("mark_lamp_verified"):
		_session_state.call("mark_lamp_verified", issue_id, intensity)
	elif _session_state.has_method("verify_issue_under_light"):
		_session_state.call("verify_issue_under_light", issue_id, true)


func _exit_tree() -> void:
	_disconnect_reader()
