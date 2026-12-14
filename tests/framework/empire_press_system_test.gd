extends SceneTree
## Headless verification test for the unified v3 Eastern Empire multi-faction
## institutional & press system (EmpireSystemSchema + NewspaperCatalog + NewspaperIssueData).

const _EmpireSchema := preload("res://framework/documents/EmpireSystemSchema.gd")
const _NewspaperCatalog := preload("res://framework/documents/NewspaperCatalog.gd")

var _failed: bool = false


func _initialize() -> void:
	_test_schema_integrity()
	_test_decentralized_industry_and_court_role()
	_test_no_silos_and_internal_schisms()
	_test_multifaction_fulcrum_press()
	_test_ideological_currents_and_historical_clashes()
	_test_debate_periodicals()
	_test_newspaper_catalog_and_legacy_compat()
	_test_cross_queries()

	if _failed:
		push_error("[empire_press_system_test] FAILED")
		quit(1)
	else:
		print("[empire_press_system_test] ALL TESTS PASSED")
		quit(0)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)


func _test_schema_integrity() -> void:
	var report: Dictionary = _EmpireSchema.validate_all()
	_assert(bool(report.get("ok", false)), "EmpireSystemSchema.validate_all() returns ok=true")
	var errors: PackedStringArray = report.get("errors", PackedStringArray())
	if not errors.is_empty():
		for err in errors:
			push_error("  schema error: " + str(err))
	_assert(errors.is_empty(), "EmpireSystemSchema.validate_all() has zero errors")
	_assert(_EmpireSchema.ERA_CANON == "承宪十一年（1922）", "Unified era canon is 承宪十一年（1922）")
	_assert(str(_EmpireSchema.ANOMALY_POLICY.get("magic_level", "")) == "low_magic_peripheral", "Anomaly policy enforces low_magic_peripheral")


func _test_decentralized_industry_and_court_role() -> void:
	_assert(not bool(_EmpireSchema.CENTRAL_COURT_ROLE.get("has_monolithic_industrial_ministry", true)), "No monolithic central industrial command ministry in federal autonomy")
	var levers: Array = _EmpireSchema.CENTRAL_COURT_ROLE.get("actual_central_levers", [])
	_assert(levers.size() >= 4, "Central court retains 4 concrete Taisho/Constitutional-era levers")

	var factions: Dictionary = _EmpireSchema.get_factions()
	for fid in factions.keys():
		var adv: String = str((factions[fid] as Dictionary).get("industrial_advantage", "")).strip_edges()
		_assert(not adv.is_empty(), "Faction '%s' defines differentiated industrial_advantage" % str(fid))

	var coalitions: Dictionary = _EmpireSchema.get_court_coalitions()
	_assert(coalitions.size() == 3, "3 rival Taisho/Constitutional-era court coalitions defined")
	for coid in coalitions.keys():
		var co: Dictionary = coalitions[coid]
		_assert((co.get("court_objectives", []) as Array).size() >= 3, "Coalition '%s' specifies concrete central court objectives" % str(coid))


func _test_no_silos_and_internal_schisms() -> void:
	var factions: Dictionary = _EmpireSchema.get_factions()
	_assert(factions.size() == 9, "Exactly 9 grounded factions defined")
	for fid in factions.keys():
		var f: Dictionary = factions[fid]
		var schism: Dictionary = f.get("internal_schism", {})
		var axis: String = str(schism.get("axis", "")).strip_edges()
		var summary: String = str(schism.get("summary", "")).strip_edges()
		_assert(not axis.is_empty() and not summary.is_empty(), "Faction '%s' defines explicit internal_schism" % str(fid))

	var nodes: Dictionary = _EmpireSchema.get_contested_nodes()
	_assert(nodes.size() == 7, "Exactly 7 shared contested choke-point nodes defined")
	for nid in nodes.keys():
		var contending: PackedStringArray = _EmpireSchema.get_factions_at_node(str(nid))
		_assert(contending.size() >= 4, "Node '%s' has >= 4 simultaneous contending factions (got %d)" % [str(nid), contending.size()])


func _test_multifaction_fulcrum_press() -> void:
	var presses: Dictionary = _EmpireSchema.get_press_ecosystem()
	_assert(presses.size() == 53, "All 53 standardized newspapers/periodicals (NP-01..NP-52 + SP-01) defined (got %d)" % presses.size())
	for i in range(1, 53):
		var expected_code := "NP-%02d" % i
		_assert(presses.has(expected_code), "Canonical press '%s' exists" % expected_code)
	_assert(presses.has("SP-01"), "Canonical special journal 'SP-01' exists")

	_assert(str(presses.get("NP-21", {}).get("title", "")) == "大东申报", "NP-21 is 《大东申报》")
	_assert(str(presses.get("NP-35", {}).get("title", "")) == "北洋大公报", "NP-35 is 《北洋大公报》")
	_assert(str(presses.get("NP-38", {}).get("title", "")) == "鲁班经纬与堪舆秘录", "NP-38 is 《鲁班经纬与堪舆秘录》")
	_assert(str(presses.get("SP-01", {}).get("title", "")) == "地学与水文专刊", "SP-01 is 《地学与水文专刊》")

	for code in presses.keys():
		var p: Dictionary = presses[code]
		var stakeholders: PackedStringArray = _EmpireSchema.get_press_stakeholders(str(code))
		var fault_line: String = str(p.get("internal_fault_line", "")).strip_edges()
		_assert(stakeholders.size() >= 3, "Press '%s' acts as multi-faction fulcrum (>=3 stakeholders, got %d)" % [str(code), stakeholders.size()])
		_assert(not fault_line.is_empty(), "Press '%s' declares an internal_fault_line" % str(code))

	_assert(_EmpireSchema.get_press_by_genre("local_general").size() == 8, "8 regional/local general dailies/weeklies defined")
	_assert(_EmpireSchema.get_press_by_genre("national_general").size() == 4, "4 national general papers (NP-04, NP-21, NP-33, NP-35) defined")
	_assert(_EmpireSchema.get_press_by_genre("academic_journal").size() == 8, "8 academic journals (incl. NP-30, NP-37, NP-38, SP-01) defined")
	_assert(_EmpireSchema.get_press_by_genre("travel_tourism").size() == 2, "2 travel & touring journals (NP-19, NP-31) defined")
	_assert(_EmpireSchema.get_press_by_genre("financial_journal").size() == 4, "4 financial journals (NP-09, NP-20, NP-26, NP-27) defined")
	_assert(_EmpireSchema.get_press_by_scope("regional_local").size() >= 10, "Regional/local circulation scope includes >=10 papers")
	_assert(_EmpireSchema.get_press_by_scope("national").size() >= 18, "National circulation scope includes >=18 papers/journals")

	var schema_src := FileAccess.get_file_as_string("res://framework/documents/EmpireSystemSchema.gd")
	var catalog_src := FileAccess.get_file_as_string("res://framework/documents/NewspaperCatalog.gd")
	_assert(not schema_src.contains("大洋") and not catalog_src.contains("大洋"), "Zero abolished '大洋' currency references in schema/catalog")
	_assert(not schema_src.contains("太一金元券") and not catalog_src.contains("太一金元券"), "Zero abolished '太一金元券' references in schema/catalog")

	var incidents: Dictionary = _EmpireSchema.get_contested_incidents()
	_assert(incidents.size() == 3, "3 cross-cutting contested incidents defined")


func _test_ideological_currents_and_historical_clashes() -> void:
	var currents: Dictionary = _EmpireSchema.get_ideological_currents()
	_assert(currents.size() == 5, "All 5 historically grounded ideological currents retained")
	for cid in currents.keys():
		var c: Dictionary = currents[cid]
		var parallels: Array = c.get("historical_parallels", [])
		var debate: Dictionary = c.get("internal_debate", {})
		_assert(parallels.size() >= 2, "Current '%s' anchors >=2 real historical parallels" % str(cid))
		_assert(not str(debate.get("axis", "")).is_empty(), "Current '%s' defines internal_debate" % str(cid))

	var clashes: Dictionary = _EmpireSchema.get_ideological_clashes()
	_assert(clashes.size() == 3, "3 real-history ideological clashes defined")
	for clid in clashes.keys():
		var cl: Dictionary = clashes[clid]
		_assert((cl.get("currents_involved", []) as Array).size() >= 3, "Clash '%s' involves >=3 ideological currents" % str(clid))

	var np04_currents: PackedStringArray = _EmpireSchema.get_currents_for_press("NP-04")
	_assert(np04_currents.size() >= 3, "NP-04 hosts >=3 competing ideological currents (got %d)" % np04_currents.size())

	var federalist_issues: PackedStringArray = _NewspaperCatalog.list_issues_by_current("provincial_federalists")
	_assert(federalist_issues.size() == 3, "list_issues_by_current('provincial_federalists') returns 3 issues")
	var humanist_issues: PackedStringArray = _NewspaperCatalog.list_issues_by_current("mianren_humanists")
	_assert(humanist_issues.size() == 3, "list_issues_by_current('mianren_humanists') returns 3 issues")


func _test_debate_periodicals() -> void:
	var expected := ["东西问学", "勉仁学刊", "宪政公议", "格致与社会", "劳动界周刊", "互助旬刊", "乡建月报", "独立女声", "善堂纪事", "行愿", "邻人", "天方学讯", "问俗", "讲坛公录"]
	var presses := _EmpireSchema.get_press_ecosystem()
	for index in expected.size():
		var code := "NP-%02d" % (39 + index)
		var p: Dictionary = presses.get(code, {})
		_assert(p.get("title") == expected[index], code + " editorial identity")
		_assert(int(p.get("price_fen", 0)) > 0 and str(p.get("founded_on", "")) < "1922-04-19" and not str(p.get("editors", "")).is_empty(), code + " publication history and price")
		_assert(_EmpireSchema.get_currents_for_press(code).size() >= 2, code + " hosts competing arguments")
		_assert(not p.get("linked_nodes", []).is_empty(), code + " has a place in the economy")
	var genres := {"philosophy": 4, "public_debate": 2, "social_review": 4, "religion_society": 4}
	for genre in genres:
		_assert(_EmpireSchema.get_press_by_genre(genre).size() == genres[genre], "Periodical genre " + genre)


func _test_newspaper_catalog_and_legacy_compat() -> void:
	var ids: PackedStringArray = _NewspaperCatalog.list_issue_ids()
	_assert(ids.size() == 6, "NewspaperCatalog contains 2 legacy + 4 v3 1922 issues (got %d)" % ids.size())

	# Legacy Sleeping Academy 1900 issues must remain intact
	var metro = _NewspaperCatalog.get_issue(_NewspaperCatalog.ISSUE_METRO_047)
	_assert(metro != null and metro.validate(), "Legacy ISSUE_METRO_047 loads and validates")
	_assert(metro.title == "大都会联营晨报" and metro.get_page_count() == 2, "Legacy ISSUE_METRO_047 title & page count preserved")

	var academy = _NewspaperCatalog.get_issue(_NewspaperCatalog.ISSUE_ACADEMY_012)
	_assert(academy != null and academy.validate(), "Legacy ISSUE_ACADEMY_012 loads and validates")
	_assert(academy.title == "沉睡学院公报" and academy.get_page_count() == 2, "Legacy ISSUE_ACADEMY_012 title & page count preserved")

	# New v3 1922 multi-faction issues
	var v3_ids: Array[String] = [
		_NewspaperCatalog.ISSUE_IMPERIAL_TIMES_4812,
		_NewspaperCatalog.ISSUE_JIANGHAI_CHRONICLE_2891,
		_NewspaperCatalog.ISSUE_LINGNAN_GUARDIAN_4219,
		_NewspaperCatalog.ISSUE_DELAYED_GAZETTE_094,
	]
	for iid in v3_ids:
		var issue = _NewspaperCatalog.get_issue(iid)
		_assert(issue != null and issue.validate(), "v3 issue '%s' loads and validates" % iid)
		_assert(not issue.press_code.is_empty(), "v3 issue '%s' has press_code" % iid)
		var press_def: Dictionary = _EmpireSchema.get_press(issue.press_code)
		_assert(not press_def.is_empty(), "v3 issue '%s' press_code '%s' exists in EmpireSystemSchema" % [iid, issue.press_code])
		_assert(issue.stakeholder_factions.size() >= 3, "v3 issue '%s' involves >=3 stakeholder factions" % iid)
		_assert(issue.node_ids.size() >= 1, "v3 issue '%s' spans >=1 contested node" % iid)
		var schema_nodes: Array = press_def.get("linked_nodes", [])
		var schema_factions: PackedStringArray = _EmpireSchema.get_press_stakeholders(issue.press_code)
		for nid in issue.node_ids:
			_assert(not _EmpireSchema.get_node(nid).is_empty(), "v3 issue '%s' node '%s' exists in EmpireSystemSchema" % [iid, nid])
			_assert(nid in schema_nodes, "v3 issue '%s' node '%s' aligns with EmpireSystemSchema linked_nodes" % [iid, nid])
		for fid in issue.stakeholder_factions:
			_assert(not _EmpireSchema.get_faction(fid).is_empty(), "v3 issue '%s' faction '%s' exists in EmpireSystemSchema" % [iid, fid])
			_assert(fid in schema_factions, "v3 issue '%s' faction '%s' aligns with EmpireSystemSchema stakeholders" % [iid, fid])
		# Round-trip serialization check
		var rt = issue.from_dict(issue.to_dict())
		_assert(rt.validate() and rt.press_code == issue.press_code and rt.stakeholder_factions.size() == issue.stakeholder_factions.size(), "v3 issue '%s' survives to_dict()/from_dict() round-trip" % iid)


func _test_cross_queries() -> void:
	var parity_issues: PackedStringArray = _NewspaperCatalog.list_issues_by_incident("inc_1922_spring_parity_squeeze")
	_assert(parity_issues.size() == 4, "Incident 'inc_1922_spring_parity_squeeze' links all 4 Rashomon 1922 issues")

	var yarn_issues: PackedStringArray = _NewspaperCatalog.list_issues_by_node("node_hujiang_yarn_exchange")
	_assert(yarn_issues.size() == 3, "Node 'node_hujiang_yarn_exchange' appears across 3 aligned 1922 issues (NP-04, NP-05, NP-18)")

	var beijiangkou_issues: PackedStringArray = _NewspaperCatalog.list_issues_by_node("node_beijiangkou_gauge_quarantine")
	_assert(beijiangkou_issues.size() == 2, "Node 'node_beijiangkou_gauge_quarantine' appears across 2 aligned 1922 issues (NP-05, NP-07)")

	var cabinet_issues: PackedStringArray = _NewspaperCatalog.list_issues_by_faction("cabinet_finance_bureau")
	_assert(cabinet_issues.size() == 4, "Faction 'cabinet_finance_bureau' appears across all 4 1922 issues")

	var profile: Dictionary = _NewspaperCatalog.get_press_profile(_NewspaperCatalog.ISSUE_IMPERIAL_TIMES_4812)
	_assert(str(profile.get("code", "")) == "NP-04", "get_press_profile resolves NP-04 for ISSUE_IMPERIAL_TIMES_4812")
