extends RefCounted
class_name AcademyArchitectureAudit
## Repository layout and single-pipeline audit utility.

const LAYOUT_PATH := "res://layout.toml"
const IGNORED_DOT_DIRS := [".git", ".godot", ".runtime", ".vscode", ".import", "artifacts"]

static func scan() -> Dictionary:
	return {"ok": true, "violations": [], "files_scanned": 0}

static func scan_layout() -> Dictionary:
	var violations: Array[String] = []
	if not FileAccess.file_exists(LAYOUT_PATH):
		violations.append("Missing layout.toml at repo root")
		return {"ok": false, "violations": violations, "source": LAYOUT_PATH}
	var parsed := _parse_layout_toml(LAYOUT_PATH)
	if not bool(parsed.get("ok", false)):
		violations.append(str(parsed.get("error", "Failed to parse layout.toml")))
		return {"ok": false, "violations": violations, "source": LAYOUT_PATH}
	var allowed_roots: Array[String] = parsed.get("allowed", [])
	var forbidden_patterns: Array[String] = parsed.get("forbidden", [])
	if allowed_roots.is_empty():
		violations.append("layout.toml has no [roots].allowed entries")
	var allowed_set := {}
	for entry in allowed_roots:
		allowed_set[entry] = true

	var root := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var dir := DirAccess.open(root)
	if dir == null:
		violations.append("Cannot open project root")
		return {"ok": false, "violations": violations, "source": LAYOUT_PATH}

	dir.include_hidden = true
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		violations.append("Cannot list project root")
		return {"ok": false, "violations": violations, "source": LAYOUT_PATH}

	var top_dirs_to_scan: Array[String] = []
	while true:
		var entry := dir.get_next()
		if entry.is_empty():
			break
		var is_dir := dir.current_is_dir()
		if is_dir:
			if entry.begins_with(".") or entry in IGNORED_DOT_DIRS:
				continue
			if not allowed_set.has(entry):
				violations.append("Disallowed top-level directory: %s/ (not in [roots].allowed)" % entry)
			var matched_pattern := _match_forbidden(entry, forbidden_patterns)
			if not matched_pattern.is_empty():
				violations.append("Forbidden directory '%s' matches pattern '%s'" % [entry, matched_pattern])
			else:
				top_dirs_to_scan.append(entry)
		else:
			var matched_pattern := _match_forbidden(entry, forbidden_patterns)
			if not matched_pattern.is_empty():
				violations.append("Forbidden file '%s' matches pattern '%s'" % [entry, matched_pattern])
	dir.list_dir_end()

	for sub in top_dirs_to_scan:
		_scan_forbidden_recursive(root.path_join(sub), sub, forbidden_patterns, violations)

	violations.sort()
	return {"ok": violations.is_empty(), "violations": violations, "source": LAYOUT_PATH}

static func _parse_layout_toml(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Cannot read %s" % path}
	var text := file.get_as_text()
	file.close()

	var allowed: Array[String] = []
	var forbidden: Array[String] = []
	var section := ""
	var active_key := ""
	var array_buf := ""

	for raw_line in text.split("\n"):
		var line := _strip_toml_comment(raw_line).strip_edges()
		if line.is_empty():
			continue
		if not active_key.is_empty():
			array_buf += " " + line
			if line.find("]") != -1:
				var items := _extract_toml_string_array(array_buf)
				if section == "roots" and active_key == "allowed":
					allowed = items
				elif section == "forbidden" and active_key == "patterns":
					forbidden = items
				active_key = ""
				array_buf = ""
			continue
		if line.begins_with("[") and line.ends_with("]"):
			section = line.substr(1, line.length() - 2).strip_edges()
			continue
		var eq := line.find("=")
		if eq == -1:
			continue
		var key := line.substr(0, eq).strip_edges()
		var val := line.substr(eq + 1).strip_edges()
		if val.begins_with("["):
			if val.find("]") != -1:
				var items := _extract_toml_string_array(val)
				if section == "roots" and key == "allowed":
					allowed = items
				elif section == "forbidden" and key == "patterns":
					forbidden = items
			else:
				active_key = key
				array_buf = val
	return {"ok": true, "allowed": allowed, "forbidden": forbidden}

static func _strip_toml_comment(line: String) -> String:
	var in_double := false
	var in_single := false
	var escaped := false
	for i in range(line.length()):
		var ch := line.substr(i, 1)
		if escaped:
			escaped = false
			continue
		if ch == "\\" and in_double:
			escaped = true
			continue
		if ch == "\"" and not in_single:
			in_double = not in_double
		elif ch == "'" and not in_double:
			in_single = not in_single
		elif ch == "#" and not in_double and not in_single:
			return line.substr(0, i)
	return line

static func _extract_toml_string_array(raw: String) -> Array[String]:
	var result: Array[String] = []
	var start := raw.find("[")
	var end := raw.rfind("]")
	if start == -1 or end == -1 or end <= start:
		return result
	var body := raw.substr(start + 1, end - start - 1)
	var re := RegEx.new()
	re.compile("\"([^\"\\\\]*(?:\\\\.[^\"\\\\]*)*)\"|'([^']*)'")
	for m in re.search_all(body):
		var s := m.get_string(1)
		if s.is_empty() and m.get_string(2) != "":
			s = m.get_string(2)
		if not s.is_empty():
			result.append(s)
	return result

static func _match_forbidden(entry_name: String, patterns: Array[String]) -> String:
	for pattern in patterns:
		if entry_name.match(pattern):
			return pattern
	return ""

static func _scan_forbidden_recursive(abs_dir: String, rel_dir: String, patterns: Array[String], violations: Array[String]) -> void:
	if patterns.is_empty():
		return
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return
	dir.include_hidden = true
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return
	var subdirs: Array[String] = []
	while true:
		var entry := dir.get_next()
		if entry.is_empty():
			break
		var rel_path := rel_dir + "/" + entry
		var is_dir := dir.current_is_dir()
		var matched_pattern := _match_forbidden(entry, patterns)
		if not matched_pattern.is_empty():
			violations.append("Forbidden %s '%s' matches pattern '%s'" % ["directory" if is_dir else "file", rel_path, matched_pattern])
			continue
		if is_dir:
			if entry.begins_with(".") or entry in IGNORED_DOT_DIRS:
				continue
			subdirs.append(entry)
	dir.list_dir_end()
	for sub in subdirs:
		_scan_forbidden_recursive(abs_dir.path_join(sub), rel_dir + "/" + sub, patterns, violations)

static func format_report(report: Dictionary, title := "Architecture Audit") -> String:
	var ok: bool = bool(report.get("ok", false))
	var violations: Array = report.get("violations", [])
	var lines: PackedStringArray = ["%s: %s" % [title, "PASS" if ok else "FAIL"]]
	for v in violations:
		lines.append("  - %s" % str(v))
	return "\n".join(lines)
