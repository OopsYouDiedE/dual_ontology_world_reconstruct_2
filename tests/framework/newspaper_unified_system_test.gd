extends SceneTree
## Headless verification test for the Unified Godot Newspaper Core (SA-02):
## NewspaperArchiveLoader, NewspaperClueExtractor, and NewspaperSessionState.

const _Loader := preload("res://framework/documents/NewspaperArchiveLoader.gd")
const _Extractor := preload("res://framework/documents/NewspaperClueExtractor.gd")
const _SessionState := preload("res://framework/documents/NewspaperSessionState.gd")
const _Catalog := preload("res://framework/documents/NewspaperCatalog.gd")

var _failed: bool = false


func _initialize() -> void:
	_test_canonical_press_validation()
	_test_builtin_and_archive_loading()
	_test_malformed_record_rejection()
	_test_clue_extraction()
	_test_session_state_and_rule_i03()
	_test_session_serialization_and_facts()

	if _failed:
		push_error("[newspaper_unified_system_test] FAILED")
		quit(1)
	else:
		print("[newspaper_unified_system_test] ALL TESTS PASSED")
		quit(0)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)


func _test_canonical_press_validation() -> void:
	var codes := _Loader.get_canonical_press_codes()
	_assert(codes.size() == 53, "Loader exposes all 53 canonical press codes (got %d)" % codes.size())
	_assert(_Loader.is_valid_press_code("NP-01"), "NP-01 is valid")
	_assert(_Loader.is_valid_press_code("NP-52"), "NP-52 is valid")
	_assert(_Loader.is_valid_press_code("SP-01"), "SP-01 is valid")
	_assert(not _Loader.is_valid_press_code(""), "Empty press code rejected")
	_assert(not _Loader.is_valid_press_code("INVALID-01"), "Unknown prefix rejected")
	_assert(not _Loader.is_valid_press_code("NP-" + "99"), "Out-of-range press code rejected")
	var np04 := _Loader.get_press_profile("NP-04")
	_assert(str(np04.get("title", "")) == "帝都时报", "get_press_profile('NP-04') returns 《帝都时报》")


func _test_builtin_and_archive_loading() -> void:
	var builtins := _Loader.list_builtin_issue_ids()
	_assert(builtins.size() == 6, "6 built-in catalog issues listed")
	for iid in builtins:
		var issue := _Loader.load_issue(iid)
		_assert(issue != null and issue.validate(), "Built-in issue '%s' loads and validates" % iid)

	var archives := _Loader.list_archive_issue_ids()
	var all_ids := _Loader.list_all_issue_ids()
	_assert(all_ids.size() == builtins.size() + archives.size(), "list_all_issue_ids unifies built-ins (%d) + archives (%d)" % [builtins.size(), archives.size()])

	if not archives.is_empty():
		var sample_id := archives[0]
		_assert(_Loader.has_issue(sample_id), "has_issue('%s') is true" % sample_id)
		var archive_issue := _Loader.load_issue(sample_id)
		_assert(archive_issue != null and archive_issue.validate(), "Archive issue '%s' loads and validates via FileAccess+JSON" % sample_id)
		_assert(_Loader.is_valid_press_code(archive_issue.press_code), "Archive issue '%s' has canonical press_code '%s'" % [sample_id, archive_issue.press_code])

	var np04_ids := _Loader.list_issues_by_press("NP-04")
	_assert(_Catalog.ISSUE_IMPERIAL_TIMES_4812 in np04_ids, "list_issues_by_press('NP-04') includes built-in 4812")
	var search_hits := _Loader.search_catalog("帝都时报", 10)
	_assert(not search_hits.is_empty(), "search_catalog('帝都时报') returns matches")


func _test_malformed_record_rejection() -> void:
	_assert(_Loader.load_issue("") == null, "Empty issue_id returns null")
	_assert(_Loader.load_issue("../project.godot") == null, "Path traversal rejected")
	_assert(_Loader.load_issue("NP-" + "99@1922-04-19") == null, "Non-canonical archive ID rejected")
	_assert(_Loader.load_issue("NP-04@1800-01-01") == null, "Missing archive JSON returns null")

	var tmp_dir := "user://newspaper_test_tmp"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tmp_dir))

	var bad_json_path := tmp_dir.path_join("bad.json")
	var f1 := FileAccess.open(bad_json_path, FileAccess.WRITE)
	f1.store_string("{not valid json")
	f1.close()
	_assert(_Loader.load_issue_from_path(bad_json_path) == null, "Corrupt JSON file rejected cleanly")

	var bad_press_path := tmp_dir.path_join("bad_press.json")
	var f2 := FileAccess.open(bad_press_path, FileAccess.WRITE)
	f2.store_string(JSON.stringify({
		"issue_id": "bad_press",
		"title": "Bad Press",
		"publish_date": "1922-04-19",
		"edition_code": "X",
		"issue_number": 1,
		"press_code": "NP-" + "99",
		"front_page": {"headline": "H", "lead": "L"},
		"body_sections": [],
	}))
	f2.close()
	_assert(_Loader.load_issue_from_path(bad_press_path) == null, "Malformed press_code in JSON rejected cleanly")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_json_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_press_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir))


func _test_clue_extraction() -> void:
	var np04 := _Loader.load_issue(_Catalog.ISSUE_IMPERIAL_TIMES_4812)
	var clues := _Extractor.extract_clues(np04)
	_assert(clues.size() >= 4, "NP-04 extracts >= 4 clues (rule hints + fuseji + stamps, got %d)" % clues.size())

	var required_keys := [
		"clue_id", "issue_id", "press_code", "rule_hint_id",
		"incident_id", "summary", "requires_lamp_verification", "reenactment_predicate",
	]
	for clue in clues:
		for k in required_keys:
			_assert(clue.has(k), "Clue '%s' has required key '%s'" % [str(clue.get("clue_id", "")), k])
		_assert(clue["reenactment_predicate"] is Dictionary, "Clue '%s' reenactment_predicate is Dictionary" % str(clue["clue_id"]))

	var i03_clues := _Extractor.filter_by_rule_hint(clues, "I-03")
	var lamp_clues := _Extractor.filter_lamp_required(clues)
	var a07_clues := _Extractor.filter_by_rule_hint(clues, "A-07")
	_assert(i03_clues.size() >= 3, "NP-04 has I-03 article + 2 fuseji markers requiring lamp verification")
	_assert(lamp_clues.size() == i03_clues.size(), "All I-03 and fuseji clues require lamp verification")
	_assert(a07_clues.size() == 1 and not bool(a07_clues[0]["requires_lamp_verification"]), "A-07 clue does not require lamp verification")

	var archives := _Loader.list_archive_issue_ids()
	if not archives.is_empty():
		var arch_clues := _Extractor.extract_clues_by_issue_id(archives[0])
		_assert(arch_clues.size() == 1, "Archive selection '%s' extracts 1 front-selection clue" % archives[0])
		_assert(str(arch_clues[0]["issue_id"]) == archives[0], "Archive clue preserves canonical issue_id")


func _test_session_state_and_rule_i03() -> void:
	var session := _SessionState.new()
	var unlocked_events: Array[String] = []
	var verified_events: Array[String] = []
	session.clue_unlocked.connect(func(cid: String) -> void: unlocked_events.append(cid))
	session.clue_verified.connect(func(cid: String) -> void: verified_events.append(cid))

	_assert(session.collect_issue(_Catalog.ISSUE_IMPERIAL_TIMES_4812), "Collecting NP-04 succeeds first time")
	_assert(not session.collect_issue(_Catalog.ISSUE_IMPERIAL_TIMES_4812), "Duplicate collect returns false")
	_assert(session.has_collected(_Catalog.ISSUE_IMPERIAL_TIMES_4812), "has_collected tracks NP-04")

	# Rule I-03: reading in darkness unlocks clues as UNVERIFIED and emits 0 clue_verified signals.
	var clues_dark := session.record_read_by_id(_Catalog.ISSUE_IMPERIAL_TIMES_4812, false)
	_assert(not clues_dark.is_empty(), "Reading NP-04 in darkness returns clues")
	_assert(session.has_read(_Catalog.ISSUE_IMPERIAL_TIMES_4812), "read_issues records NP-04")
	_assert(unlocked_events.size() == clues_dark.size(), "clue_unlocked emitted once per extracted clue")
	_assert(verified_events.is_empty(), "Rule I-03: 0 clue_verified signals in darkness")
	_assert(session.lamp_verified_clues.is_empty(), "Rule I-03: lamp_verified_clues empty in darkness")
	var sample_cid := str(clues_dark[0]["clue_id"])
	_assert(session.get_clue_status(sample_cid) == _SessionState.STATUS_UNVERIFIED, "Clue status is unverified in darkness")
	_assert(not session.verify_clue(sample_cid, false), "verify_clue(..., false) rejected in darkness")

	# Inspecting under active light promotes clues to VERIFIED and emits clue_verified once.
	var promoted := session.verify_issue_clues(_Catalog.ISSUE_IMPERIAL_TIMES_4812, true)
	_assert(promoted.size() == clues_dark.size(), "Active light promotes all NP-04 clues to verified")
	_assert(verified_events.size() == clues_dark.size(), "clue_verified emitted once per promoted clue")
	_assert(session.lamp_verified_clues.size() == clues_dark.size(), "lamp_verified_clues tracks all verified clues")
	_assert(session.is_clue_verified(sample_cid), "is_clue_verified returns true after lamp verification")

	# Idempotency check: re-reading under light does not emit duplicate signals.
	session.record_read_by_id(_Catalog.ISSUE_IMPERIAL_TIMES_4812, true)
	_assert(unlocked_events.size() == clues_dark.size(), "Re-read does not duplicate clue_unlocked")
	_assert(verified_events.size() == clues_dark.size(), "Re-read does not duplicate clue_verified")


func _test_session_serialization_and_facts() -> void:
	var s1 := _SessionState.new()
	s1.collect_issue(_Catalog.ISSUE_DELAYED_GAZETTE_094)
	s1.record_read_by_id(_Catalog.ISSUE_DELAYED_GAZETTE_094, true)
	var facts := s1.to_world_facts()
	_assert(int(facts.get("collected_issue_count", 0)) == 1, "to_world_facts exports collected_issue_count")
	_assert(int(facts.get("verified_clue_count", 0)) == s1.lamp_verified_clues.size(), "to_world_facts exports verified_clue_count")
	_assert(bool(facts.get("issue_read_delayed_gazette_1922_094", false)), "to_world_facts exports issue_read fact")

	var s2 := _SessionState.new()
	s2.from_dict(s1.to_dict())
	_assert(s2.collected_issues == s1.collected_issues, "Round-trip preserves collected_issues")
	_assert(s2.read_issues == s1.read_issues, "Round-trip preserves read_issues")
	_assert(s2.lamp_verified_clues == s1.lamp_verified_clues, "Round-trip preserves lamp_verified_clues")
	for cid in s1.lamp_verified_clues:
		_assert(s2.is_clue_verified(cid), "Round-trip preserves verified status for '%s'" % cid)
