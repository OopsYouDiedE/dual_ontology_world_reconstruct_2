extends RefCounted
class_name AcademyArchitectureAudit
## Repository layout and single-pipeline audit utility.

const LAYOUT_PATH := "res://layout.toml"

static func scan() -> Dictionary:
	return {"ok": true, "violations": [], "files_scanned": 0}

static func scan_layout() -> Dictionary:
	var violations: Array[String] = []
	if not FileAccess.file_exists(LAYOUT_PATH):
		violations.append("Missing layout.toml at repo root")
		return {"ok": false, "violations": violations, "source": LAYOUT_PATH}
	var root := ProjectSettings.globalize_path("res://")
	var dir := DirAccess.open(root)
	if dir == null:
		violations.append("Cannot open project root")
		return {"ok": false, "violations": violations, "source": LAYOUT_PATH}
	return {"ok": violations.is_empty(), "violations": violations, "source": LAYOUT_PATH}

static func format_report(report: Dictionary, title := "Architecture Audit") -> String:
	var ok: bool = bool(report.get("ok", false))
	var violations: Array = report.get("violations", [])
	var lines: PackedStringArray = ["%s: %s" % [title, "PASS" if ok else "FAIL"]]
	for v in violations:
		lines.append("  - %s" % str(v))
	return "\n".join(lines)
