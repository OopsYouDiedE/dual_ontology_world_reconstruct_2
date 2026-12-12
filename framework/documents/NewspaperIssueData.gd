class_name NewspaperIssueData
extends Resource
## Structured 1900s-1920s broadsheet newspaper issue data model.
## Covers masthead metadata (标题 / 发行时间 / 版号), front page (头版),
## multi-column inner spread sections (正文内容), and optional multi-faction
## press metadata (报系编号 / 博弈节点 / 涉事势力 / 检阅戳记 / 伏字标记 / 关联事件).

@export var issue_id: String = ""
@export var title: String = ""
@export var publish_date: String = ""
@export var edition_code: String = ""
@export var issue_number: int = 1
@export var price_stamp: String = ""
@export var press_code: String = ""
@export var incident_id: String = ""
@export var node_ids: PackedStringArray = PackedStringArray()
@export var stakeholder_factions: PackedStringArray = PackedStringArray()
@export var ideological_currents: PackedStringArray = PackedStringArray()
@export var censorship_stamps: PackedStringArray = PackedStringArray()
@export var fuseji_markers: PackedStringArray = PackedStringArray()
@export var front_page: Dictionary = {}
@export var body_sections: Array[Dictionary] = []


func get_page_count() -> int:
	return 1 + body_sections.size()


func validate() -> bool:
	if issue_id.strip_edges().is_empty():
		return false
	if title.strip_edges().is_empty():
		return false
	if publish_date.strip_edges().is_empty():
		return false
	if edition_code.strip_edges().is_empty():
		return false
	if issue_number <= 0:
		return false
	if front_page.is_empty():
		return false
	if str(front_page.get("headline", "")).strip_edges().is_empty():
		return false
	if str(front_page.get("lead", "")).strip_edges().is_empty():
		return false
	for sec in body_sections:
		if not (sec is Dictionary):
			return false
		var sec_dict: Dictionary = sec
		if str(sec_dict.get("section_title", "")).strip_edges().is_empty():
			return false
		var cols := int(sec_dict.get("column_count", 2))
		if cols < 1 or cols > 3:
			return false
		var articles: Variant = sec_dict.get("articles", [])
		if not (articles is Array):
			return false
		for art in articles as Array:
			if not (art is Dictionary):
				return false
			if str((art as Dictionary).get("headline", "")).strip_edges().is_empty():
				return false
	return true


func to_dict() -> Dictionary:
	var sections_copy: Array[Dictionary] = []
	for sec in body_sections:
		sections_copy.append(sec.duplicate(true))
	return {
		"issue_id": issue_id,
		"title": title,
		"publish_date": publish_date,
		"edition_code": edition_code,
		"issue_number": issue_number,
		"price_stamp": price_stamp,
		"press_code": press_code,
		"incident_id": incident_id,
		"node_ids": Array(node_ids),
		"stakeholder_factions": Array(stakeholder_factions),
		"ideological_currents": Array(ideological_currents),
		"censorship_stamps": Array(censorship_stamps),
		"fuseji_markers": Array(fuseji_markers),
		"front_page": front_page.duplicate(true),
		"body_sections": sections_copy,
	}


static func _to_packed_string_array(raw: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if raw is PackedStringArray:
		return (raw as PackedStringArray).duplicate()
	if raw is Array:
		for item in raw as Array:
			var s := str(item).strip_edges()
			if not s.is_empty():
				out.append(s)
	return out


static func from_dict(d: Dictionary) -> NewspaperIssueData:
	var issue: NewspaperIssueData = new()
	if d.is_empty():
		return issue
	issue.issue_id = str(d.get("issue_id", ""))
	issue.title = str(d.get("title", ""))
	issue.publish_date = str(d.get("publish_date", ""))
	issue.edition_code = str(d.get("edition_code", ""))
	issue.issue_number = int(d.get("issue_number", 1))
	issue.price_stamp = str(d.get("price_stamp", ""))
	issue.press_code = str(d.get("press_code", ""))
	issue.incident_id = str(d.get("incident_id", ""))
	issue.node_ids = _to_packed_string_array(d.get("node_ids", []))
	issue.stakeholder_factions = _to_packed_string_array(d.get("stakeholder_factions", []))
	issue.ideological_currents = _to_packed_string_array(d.get("ideological_currents", []))
	issue.censorship_stamps = _to_packed_string_array(d.get("censorship_stamps", []))
	issue.fuseji_markers = _to_packed_string_array(d.get("fuseji_markers", []))
	var raw_front: Variant = d.get("front_page", {})
	if raw_front is Dictionary:
		issue.front_page = (raw_front as Dictionary).duplicate(true)
	var raw_sections: Variant = d.get("body_sections", [])
	var typed_sections: Array[Dictionary] = []
	if raw_sections is Array:
		for entry in raw_sections as Array:
			if entry is Dictionary:
				typed_sections.append((entry as Dictionary).duplicate(true))
	issue.body_sections = typed_sections
	return issue
