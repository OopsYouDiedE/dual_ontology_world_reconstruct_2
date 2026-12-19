class_name NewspaperArchiveLoader
extends RefCounted
## Unified newspaper loader combining built-in NewspaperCatalog issues with
## dated JSON archives under res://artifacts/press/ (validated against
## EmpireSystemSchema canonical press IDs NP-01..NP-52 and SP-01).

const _EmpireSchema := preload("res://framework/documents/EmpireSystemSchema.gd")
const _NewspaperCatalog := preload("res://framework/documents/NewspaperCatalog.gd")
const _IssueData := preload("res://framework/documents/NewspaperIssueData.gd")

const ARCHIVE_DIR := "res://artifacts/press"
const CATALOG_FILE := "res://artifacts/press/issues.catalog"

static var _canonical_press_cache: Dictionary = {}
static var _catalog_cache: Dictionary = {} # catalog_path -> {"mtime": int, "rows": Array[Dictionary]}


static func clear_catalog_cache() -> void:
	_catalog_cache.clear()


static func _get_catalog_rows(catalog_path: String) -> Array[Dictionary]:
	if not FileAccess.file_exists(catalog_path):
		_catalog_cache.erase(catalog_path)
		return []
	var mtime := int(FileAccess.get_modified_time(catalog_path))
	if _catalog_cache.has(catalog_path):
		var cached: Dictionary = _catalog_cache[catalog_path]
		if int(cached.get("mtime", -1)) == mtime:
			return cached["rows"] as Array[Dictionary]
	var rows: Array[Dictionary] = []
	var f := FileAccess.open(catalog_path, FileAccess.READ)
	if f != null:
		var catalog_text := f.get_as_text()
		f.close()
		var parser := JSON.new()
		var parsed: Variant = parser.data if parser.parse(catalog_text) == OK else null
		if parsed is Array:
			for row in parsed as Array:
				if not (row is Array) or (row as Array).size() < 3:
					continue
				var rid := str(row[0])
				var rpress := _extract_press_prefix(rid)
				if not is_valid_press_code(rpress):
					continue
				var rtitle := str(row[1])
				var rhead := str(row[2])
				rows.append({
					"issue_id": rid,
					"press_code": rpress,
					"title": rtitle,
					"headline": rhead,
					"haystack": ("%s %s %s" % [rid, rtitle, rhead]).to_lower(),
				})
	_catalog_cache[catalog_path] = {"mtime": mtime, "rows": rows}
	return rows


static func _ensure_press_cache() -> void:
	if _canonical_press_cache.is_empty():
		_canonical_press_cache = _EmpireSchema.get_press_ecosystem()


static func is_valid_press_code(press_code: String) -> bool:
	var code := press_code.strip_edges()
	if code.is_empty():
		return false
	_ensure_press_cache()
	return _canonical_press_cache.has(code)


static func get_canonical_press_codes() -> PackedStringArray:
	_ensure_press_cache()
	var codes: Array[String] = []
	for key in _canonical_press_cache.keys():
		codes.append(str(key))
	codes.sort()
	return PackedStringArray(codes)


static func get_press_profile(press_code: String) -> Dictionary:
	if not is_valid_press_code(press_code):
		return {}
	return _EmpireSchema.get_press(press_code.strip_edges())


static func list_builtin_issue_ids() -> PackedStringArray:
	return _NewspaperCatalog.list_issue_ids()


static func _is_safe_archive_id(issue_id: String) -> bool:
	if issue_id.is_empty():
		return false
	if issue_id.contains("/") or issue_id.contains("\\") or issue_id.contains(".."):
		return false
	return issue_id.is_valid_filename()


static func _extract_press_prefix(issue_id: String) -> String:
	var at_idx := issue_id.find("@")
	if at_idx <= 0:
		return ""
	return issue_id.substr(0, at_idx)


static func list_archive_issue_ids(archive_dir: String = ARCHIVE_DIR) -> PackedStringArray:
	var out: Array[String] = []
	var dir := DirAccess.open(archive_dir)
	if dir == null:
		return PackedStringArray()
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var stem := fname.get_basename()
			var prefix := _extract_press_prefix(stem)
			if _is_safe_archive_id(stem) and is_valid_press_code(prefix):
				out.append(stem)
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return PackedStringArray(out)


static func list_all_issue_ids(archive_dir: String = ARCHIVE_DIR) -> PackedStringArray:
	var seen: Dictionary = {}
	var out := PackedStringArray()
	for id in list_builtin_issue_ids():
		if not seen.has(id):
			seen[id] = true
			out.append(id)
	for id in list_archive_issue_ids(archive_dir):
		if not seen.has(id):
			seen[id] = true
			out.append(id)
	return out


static func has_issue(issue_id: String, archive_dir: String = ARCHIVE_DIR) -> bool:
	if issue_id.is_empty():
		return false
	if _NewspaperCatalog.is_builtin_issue(issue_id):
		return true
	if not _is_safe_archive_id(issue_id):
		return false
	var prefix := _extract_press_prefix(issue_id)
	if not is_valid_press_code(prefix):
		return false
	return FileAccess.file_exists(archive_dir.path_join(issue_id + ".json"))


static func load_issue(issue_id: String, archive_dir: String = ARCHIVE_DIR) -> _IssueData:
	if issue_id.is_empty():
		return null
	if _NewspaperCatalog.is_builtin_issue(issue_id):
		var builtin := _NewspaperCatalog.get_issue(issue_id)
		if builtin == null or not builtin.validate():
			return null
		if not builtin.press_code.is_empty() and not is_valid_press_code(builtin.press_code):
			return null
		return builtin
	if not _is_safe_archive_id(issue_id):
		return null
	var prefix := _extract_press_prefix(issue_id)
	if not is_valid_press_code(prefix):
		return null
	var path := archive_dir.path_join(issue_id + ".json")
	var issue := load_issue_from_path(path)
	if issue == null or issue.issue_id != issue_id:
		return null
	return issue


static func load_issue_from_path(file_path: String) -> _IssueData:
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		return null
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return null
	var raw_text := f.get_as_text()
	f.close()
	if raw_text.strip_edges().is_empty():
		return null
	var parser := JSON.new()
	if parser.parse(raw_text) != OK:
		return null
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return null
	var data := parsed as Dictionary
	var press_code := str(data.get("press_code", "")).strip_edges()
	if not is_valid_press_code(press_code):
		return null
	var issue := _IssueData.from_dict(data)
	if issue == null or not issue.validate():
		return null
	return issue


static func list_issues_by_press(press_code: String, archive_dir: String = ARCHIVE_DIR) -> PackedStringArray:
	var code := press_code.strip_edges()
	if not is_valid_press_code(code):
		return PackedStringArray()
	var out := PackedStringArray()
	for id in list_builtin_issue_ids():
		var issue := _NewspaperCatalog.get_issue(id)
		if issue != null and issue.press_code == code:
			out.append(id)
	var prefix := code + "@"
	for id in list_archive_issue_ids(archive_dir):
		if id.begins_with(prefix):
			out.append(id)
	return out


static func search_catalog(query: String, limit: int = 50, archive_dir: String = ARCHIVE_DIR) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var needle := query.strip_edges().to_lower()
	var max_items := maxi(1, limit)
	for id in list_builtin_issue_ids():
		var issue := _NewspaperCatalog.get_issue(id)
		if issue == null:
			continue
		var headline := str(issue.front_page.get("headline", ""))
		var haystack := ("%s %s %s %s" % [id, issue.press_code, issue.title, headline]).to_lower()
		if needle.is_empty() or haystack.contains(needle):
			results.append({
				"issue_id": id,
				"press_code": issue.press_code,
				"title": issue.title,
				"headline": headline,
				"source": &"builtin",
			})
			if results.size() >= max_items:
				return results
	var catalog_path := archive_dir.path_join("issues.catalog")
	for row in _get_catalog_rows(catalog_path):
		if needle.is_empty() or (row["haystack"] as String).contains(needle):
			results.append({
				"issue_id": row["issue_id"],
				"press_code": row["press_code"],
				"title": row["title"],
				"headline": row["headline"],
				"source": &"archive",
			})
			if results.size() >= max_items:
				return results
	return results
