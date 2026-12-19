class_name NewspaperClueExtractor
extends RefCounted
## Extracts standardized, queryable clue records from any validated NewspaperIssueData
## (both built-in multi-faction issues and dated archive selections) without hardcoding prose.

const _IssueData := preload("res://framework/documents/NewspaperIssueData.gd")
const _Loader := preload("res://framework/documents/NewspaperArchiveLoader.gd")

const RULE_LAMP_VERIFICATION := "I-03"


static func _sanitize_token(raw: String) -> String:
	var src := raw.strip_edges().to_lower()
	var parts := PackedStringArray()
	var prev_us := true
	for i in range(src.length()):
		var ch := src.unicode_at(i)
		var is_ok := (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57)
		if is_ok:
			parts.append(String.chr(ch))
			prev_us = false
		elif not prev_us:
			parts.append("_")
			prev_us = true
	var out := "".join(parts).trim_suffix("_")
	return out if not out.is_empty() else "h%x" % src.hash()


static func _make_clue_record(
	clue_id: String,
	issue: _IssueData,
	rule_hint_id: String,
	summary: String,
	requires_lamp: bool,
	source_kind: String,
	extra_predicate: Dictionary = {}
) -> Dictionary:
	var predicate: Dictionary = {
		"type": "clue_verified" if requires_lamp else "clue_unlocked",
		"clue_id": clue_id,
		"issue_id": issue.issue_id,
		"press_code": issue.press_code,
		"rule_hint_id": rule_hint_id,
		"incident_id": issue.incident_id,
		"source_kind": source_kind,
		"node_ids": Array(issue.node_ids),
		"requires_lamp_verification": requires_lamp,
	}
	for k in extra_predicate.keys():
		predicate[k] = extra_predicate[k]
	return {
		"clue_id": clue_id,
		"issue_id": issue.issue_id,
		"press_code": issue.press_code,
		"rule_hint_id": rule_hint_id,
		"incident_id": issue.incident_id,
		"summary": summary.strip_edges(),
		"requires_lamp_verification": requires_lamp,
		"reenactment_predicate": predicate,
	}


static func extract_clues(issue: _IssueData) -> Array[Dictionary]:
	var clues: Array[Dictionary] = []
	if issue == null or not issue.validate():
		return clues

	var seen_ids: Dictionary = {}
	var issue_key := _sanitize_token(issue.issue_id)

	# 1. Article rule_hint_id clues across all body sections.
	for sec_idx in range(issue.body_sections.size()):
		var sec: Dictionary = issue.body_sections[sec_idx]
		var articles: Variant = sec.get("articles", [])
		if not (articles is Array):
			continue
		for art_idx in range((articles as Array).size()):
			var raw_art: Variant = (articles as Array)[art_idx]
			if not (raw_art is Dictionary):
				continue
			var art := raw_art as Dictionary
			var rule_id := str(art.get("rule_hint_id", "")).strip_edges()
			if rule_id.is_empty():
				continue
			var base_id := "clue::%s::rule_%s" % [issue_key, _sanitize_token(rule_id)]
			var clue_id := base_id
			if seen_ids.has(clue_id):
				clue_id = "%s_%d_%d" % [base_id, sec_idx, art_idx]
			seen_ids[clue_id] = true
			var headline := str(art.get("headline", "")).strip_edges()
			var deck := str(art.get("deck", "")).strip_edges()
			var summary := headline if deck.is_empty() else "%s — %s" % [headline, deck]
			var requires_lamp := rule_id.to_upper() == RULE_LAMP_VERIFICATION
			clues.append(_make_clue_record(
				clue_id,
				issue,
				rule_id,
				summary,
				requires_lamp,
				"article_rule_hint",
				{"section_index": sec_idx, "article_index": art_idx}
			))

	# 2. Fuseji (redacted / obscured print) markers always require Rule I-03 light verification.
	for f_idx in range(issue.fuseji_markers.size()):
		var marker := str(issue.fuseji_markers[f_idx]).strip_edges()
		if marker.is_empty():
			continue
		var clue_id := "clue::%s::fuseji_%d" % [issue_key, f_idx]
		seen_ids[clue_id] = true
		clues.append(_make_clue_record(
			clue_id,
			issue,
			RULE_LAMP_VERIFICATION,
			marker,
			true,
			"fuseji_marker",
			{"marker_index": f_idx}
		))

	# 3. Censorship stamps provide institutional provenance clues.
	for c_idx in range(issue.censorship_stamps.size()):
		var stamp := str(issue.censorship_stamps[c_idx]).strip_edges()
		if stamp.is_empty():
			continue
		var clue_id := "clue::%s::stamp_%d" % [issue_key, c_idx]
		seen_ids[clue_id] = true
		clues.append(_make_clue_record(
			clue_id,
			issue,
			"",
			stamp,
			false,
			"censorship_stamp",
			{"stamp_index": c_idx}
		))

	# 4. Dated archive selections (artifacts/press/*.json) without structured articles/markers
	#    expose their front-page lead selection as an archive clue.
	if clues.is_empty() and issue.front_page.has("selection"):
		var headline := str(issue.front_page.get("headline", "")).strip_edges()
		var subhead := str(issue.front_page.get("subhead", "")).strip_edges()
		var summary := headline if subhead.is_empty() else "%s — %s" % [headline, subhead]
		var clue_id := "clue::%s::archive_front" % issue_key
		clues.append(_make_clue_record(
			clue_id,
			issue,
			"",
			summary,
			false,
			"archive_selection",
			{"publish_date": issue.publish_date}
		))

	return clues


static func extract_clues_by_issue_id(issue_id: String, archive_dir: String = _Loader.ARCHIVE_DIR) -> Array[Dictionary]:
	var issue := _Loader.load_issue(issue_id, archive_dir)
	if issue == null:
		return []
	return extract_clues(issue)


static func filter_by_rule_hint(clues: Array[Dictionary], rule_hint_id: String) -> Array[Dictionary]:
	var needle := rule_hint_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	if needle.is_empty():
		return out
	for clue in clues:
		if str(clue.get("rule_hint_id", "")).strip_edges().to_lower() == needle:
			out.append(clue)
	return out


static func filter_lamp_required(clues: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for clue in clues:
		if bool(clue.get("requires_lamp_verification", false)):
			out.append(clue)
	return out
