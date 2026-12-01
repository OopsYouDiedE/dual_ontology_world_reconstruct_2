extends RefCounted
class_name AcademyArchitectureAudit
## Source-level guard that keeps every level, item, UI and post-render on ONE pipeline.
##
## Each rule names a construct that only the shared pipeline may use, and the files that
## implement that pipeline. Any other formal-runtime file using it is a bypass and fails
## `tests/architecture/architecture_unity_test.gd` (and `tools/inspect/inspect_level.py`).
##
##   level logic ─▶ AcademyLevelRuntime.install()            (UI stack, input routing)
##                   └▶ AcademyInteractionDirector ─▶ DualModeInteractionHud (presenter)
##   scene items ─▶ AcademyInteractable / AcademyInteractionSchema descriptors
##   rendering   ─▶ AcademyLevelPipeline.bootstrap_viewport ─▶ AcademyStage (env/ink/essence)
##   items       ─▶ AcademyFurnitureCatalog / ComponentFactory (catalog.json)
##
## Directory contract: `scan_layout()` enforces the repo-root `layout.toml` (allowed top-level
## entries, layer dependencies, files per directory, forbidden files, test placement, READMEs)
## and reports in the same {rule, file, line, text, why} format as `scan()`.

const FORMAL_DIRS := [
	"res://app",
	"res://framework",
	"res://world",
	"res://gameplay",
	"res://levels",
]

## Editor/CLI tooling that is audited alongside the runtime (layout rules only apply by prefix).
const TOOLING_DIRS := [
	"res://addons/path_guard",
]
const SCAN_DIRS := [
	"res://app",
	"res://framework",
	"res://world",
	"res://gameplay",
	"res://levels",
	"res://addons/path_guard",
]

const SELF_PATH := "res://framework/level/AcademyArchitectureAudit.gd"
const PIPELINE := "res://framework/level/AcademyLevelPipeline.gd"
const RUNTIME := "res://framework/level/AcademyLevelRuntime.gd"
const DIRECTOR := "res://framework/interaction/AcademyInteractionDirector.gd"
const STAGE := "res://framework/rendering/AcademyStage.gd"
const HUD := "res://framework/ui/DualModeInteractionHud.gd"
const PRESENTER := "res://framework/ui/UnifiedDialoguePresenter.gd"
const TEAMMATE := "res://framework/interaction/TeammateInteractable.gd"

## id, regex, allowed files, why
const RULES := [
	{"id": "ui.hud_instance", "pattern": "(DualModeInteractionHud|DualHud|DualInteractionHud)\\.new\\(",
		"allow": [PIPELINE], "why": "Interaction UI is created only by AcademyLevelRuntime.install()."},
	{"id": "ui.dialogue_instance", "pattern": "(UnifiedDialoguePresenter|DialoguePresenter)\\.new\\(",
		"allow": [PIPELINE, "res://framework/level/StoryDirector.gd"], "why": "Captions/voice come from the runtime (cutscenes reuse the same presenter)."},
	{"id": "ui.teammate_wheel_removed", "pattern": "(UnifiedTeammateWheel|AcademyCommandWheel|CommandWheel)",
		"allow": [], "why": "Teammates use the object interaction HUD: a TeammateInteractable group whose hotspots are his orders (Q only calls him up)."},
	{"id": "ui.raw_components", "pattern": "preload\\(\"res://framework/ui/AcademyCaptions\\.gd\"\\)",
		"allow": [PRESENTER], "why": "The raw caption bar is wrapped by the unified presenter."},
	{"id": "ui.direct_sync", "pattern": "\\.sync_groups\\(",
		"allow": [DIRECTOR], "why": "Levels publish interaction descriptors; only the director talks to the presenter."},
	{"id": "ui.stack_bootstrap", "pattern": "bootstrap_ui_stack\\(",
		"allow": [RUNTIME, PIPELINE], "why": "Install AcademyLevelRuntime instead of assembling the UI stack."},
	{"id": "render.stage_env", "pattern": "(Stage|AcademyStage)\\.(environment|ink|apply_to_viewport|create_compatibility_fill_light)\\(",
		"allow": [PIPELINE, STAGE], "why": "Render stage + post passes come from AcademyLevelPipeline.bootstrap_viewport()."},
	{"id": "render.post_pass", "pattern": "(EssenceShiftPass|InkPass)(\\.gd\"\\))?\\.create\\(|post/(EssenceShiftPass|InkPass)\\.gd",
		"allow": [STAGE], "why": "Post-render passes are attached only by AcademyStage."},
	{"id": "render.blue_prince_lab", "pattern": "res://scenes/blue_prince_lab/",
		"allow": [], "why": "Formal runtime must not depend on the experimental blue_prince_lab."},
	{"id": "render.shared_to_expedition", "pattern": "res://levels/expedition_01/",
		"allow_prefix_block": ["res://framework", "res://world"], "why": "Shared framework / world components must not depend on a specific level."},
	{"id": "items.catalog_json", "pattern": "building/catalog\\.json",
		"allow": ["res://world/building/recipes/Shared/ComponentFactory.gd"], "why": "Load items via ComponentFactory.load_catalog() / AcademyFurnitureCatalog."},
	# Placement layers (docs/production/project-structure.html): framework < world < gameplay/levels < app.
	{"id": "layout.framework_upward", "pattern": "res://(app|gameplay|levels|world/(?!furniture/))",
		"allow_prefix_block": ["res://framework"], "why": "framework/ is the bottom layer: only assets/ and the world/furniture/ catalog entry."},
	{"id": "layout.world_upward", "pattern": "res://(app|gameplay|levels)/",
		"allow_prefix_block": ["res://world"], "allow": [
			"res://world/structure/StageSocket3D.gd",
			"res://world/building/gallery/GallerySample3D.gd",
			"res://world/building/gallery/GalleryTeammate.gd",
		], "why": "world/ components are reusable: no app/gameplay/levels references (listed exceptions only)."},
	{"id": "layout.runtime_to_tooling", "pattern": "res://(tests|tools|mcp)/",
		"allow_prefix_block": FORMAL_DIRS, "why": "Runtime code never depends on tests/, tools/ or mcp/."},
	# Registered exception: addons/path_guard is not runtime code, it is the move/check tool the
	# whole repo relies on (enabled in project.godot). tests/ may load it, never the reverse.
	{"id": "layout.tooling_addon_to_tests", "pattern": "res://(tests|tools)/",
		"allow_prefix_block": TOOLING_DIRS, "why": "addons/path_guard must stay self-contained: it may not load tests/ or tools/."},
]

## Returns {ok, violations: [{rule, file, line, text, why}], scanned}
static func scan(dirs: Array = SCAN_DIRS) -> Dictionary:
	var files: PackedStringArray = []
	for d in dirs:
		_collect(str(d), files)
	var compiled := []
	for rule in RULES:
		var re := RegEx.new()
		re.compile(str(rule.pattern))
		compiled.append(re)
	var violations: Array[Dictionary] = []
	for path in files:
		if path == SELF_PATH:
			continue
		var text := FileAccess.get_file_as_string(path)
		var lines := text.split("\n")
		for ri in RULES.size():
			var rule: Dictionary = RULES[ri]
			if _allowed(rule, path):
				continue
			var re: RegEx = compiled[ri]
			for li in lines.size():
				var line := lines[li]
				var code := line.split("#", true, 1)[0] if not line.strip_edges().begins_with("##") else ""
				if code.strip_edges().is_empty():
					continue
				if re.search(code) != null:
					violations.append({"rule": rule.id, "file": path, "line": li + 1, "text": line.strip_edges(), "why": rule.why})
	return {"ok": violations.is_empty(), "violations": violations, "scanned": files.size()}

static func format_report(report: Dictionary, title := "Architecture audit") -> String:
	var out: PackedStringArray = ["%s: %s (%d files)" % [title, "PASS" if report.ok else "FAIL", int(report.scanned)]]
	for v in report.violations:
		var where := "%s:%d" % [v.file, v.line] if int(v.line) > 0 else str(v.file)
		out.append("  [%s] %s  %s\n      -> %s" % [v.rule, where, v.text, v.why])
	return "\n".join(out)

static func _allowed(rule: Dictionary, path: String) -> bool:
	if rule.has("allow_prefix_block"):
		if path in (rule.get("allow", []) as Array):
			return true
		for prefix in rule.allow_prefix_block:
			if path.begins_with(str(prefix)):
				return false
		return true
	return path in (rule.get("allow", []) as Array)

static func _collect(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			if not entry.begins_with("."):
				_collect(full, out)
		elif entry.get_extension() in ["gd", "tscn"]:
			out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()

# ---------------------------------------------------------------------------
# Directory contract: repo-root layout.toml (docs/production/project-structure.html)
# ---------------------------------------------------------------------------
const LAYOUT_PATH := "res://layout.toml"
const LAYOUT_WHY := {
	"layout.contract_file": "layout.toml must exist at the repo root and parse (supported TOML subset only).",
	"layout.top_level_allowed": "Only the directories and files listed in layout.toml [top_level] may sit at the repo root.",
	"layout.dependency": "Layers depend only leftwards (framework <- world <- gameplay <-> levels <- app); see layout.toml [dependencies].",
	"layout.max_files_per_dir": "Split the directory by responsibility, or register it in layout.toml [files.exceptions] with a reason.",
	"layout.forbidden": "Generated / OS files never enter the repo (layout.toml [forbidden].globs).",
	"layout.test_location": "Assertion tests live under tests/ (layout.toml [tests]).",
	"layout.no_empty_dirs": "Delete empty or placeholder-only directories (moves via addons/path_guard remove them).",
	"layout.readme_present": "Top-level and second-level directories each need a short README.md (what goes here / what doesn't / entry points).",
}

## Parses the small TOML subset layout.toml uses: [table.sub] headers, quoted or bare keys,
## "strings", integers, booleans and (multi-line) arrays of those. Returns {data, errors}.
static func parse_toml(text: String) -> Dictionary:
	var data := {}
	var table: Dictionary = data
	var errors: PackedStringArray = []
	var lines := text.split("\n")
	var i := 0
	while i < lines.size():
		var lineno := i + 1
		var raw := _toml_strip_comment(lines[i]).strip_edges()
		i += 1
		if raw.is_empty():
			continue
		if raw.begins_with("["):
			if not raw.ends_with("]") or raw.begins_with("[["):
				errors.append("line %d: unsupported table header '%s'" % [lineno, raw])
				continue
			table = data
			for part in _toml_split_key(raw.substr(1, raw.length() - 2)):
				if not (table.get(part) is Dictionary):
					table[part] = {}
				table = table[part]
			continue
		var eq := _toml_find_unquoted(raw, "=")
		if eq <= 0:
			errors.append("line %d: expected key = value" % lineno)
			continue
		var key := _toml_unquote(raw.substr(0, eq).strip_edges())
		var value_text := raw.substr(eq + 1).strip_edges()
		while _toml_depth(value_text) > 0 and i < lines.size():
			value_text += " " + _toml_strip_comment(lines[i]).strip_edges()
			i += 1
		var parsed := _toml_parse_at(value_text, 0)
		if parsed.has("error"):
			errors.append("line %d: %s" % [lineno, parsed.error])
		elif not value_text.substr(int(parsed.pos)).strip_edges().is_empty():
			errors.append("line %d: trailing text after value" % lineno)
		else:
			table[key] = parsed.value
	return {"data": data, "errors": errors}

static func load_layout(path := LAYOUT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"data": {}, "errors": PackedStringArray(["%s not found" % path])}
	return parse_toml(FileAccess.get_file_as_string(path))

## Repo files as root-relative paths: git-tracked (incl. staged) when `root` is the project and
## git is available, otherwise a filesystem walk that skips layout.toml [scan].ignore_dirs.
static func repo_files(root := "res://", ignore_dirs: Array = []) -> Dictionary:
	var files: PackedStringArray = []
	if root == "res://":
		var out := []
		var code := OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "-c", "core.quotepath=off", "ls-files", "--cached"], out)
		if code == 0 and not out.is_empty():
			for line in str(out[0]).split("\n", false):
				var p := line.strip_edges()
				if not p.is_empty() and FileAccess.file_exists(root.path_join(p)):
					files.append(p)
			if not files.is_empty():
				return {"files": files, "source": "git"}
	_walk_files(root, "", ignore_dirs, files)
	return {"files": files, "source": "filesystem"}

## Returns {ok, violations: [{rule, file, line, text, why}], scanned, source} like scan().
static func scan_layout(layout: Dictionary = {}, root := "res://", files: PackedStringArray = PackedStringArray()) -> Dictionary:
	var violations: Array[Dictionary] = []
	if layout.is_empty():
		var loaded := load_layout(root.path_join("layout.toml"))
		for e in loaded.errors:
			violations.append(_lv("layout.contract_file", "layout.toml", str(e)))
		layout = loaded.data
	if layout.is_empty():
		return {"ok": false, "violations": violations, "scanned": 0, "source": "none"}
	var ignore: Array = (layout.get("scan", {}) as Dictionary).get("ignore_dirs", [])
	var source := "given"
	if files.is_empty():
		var listed := repo_files(root, ignore)
		files = listed.files
		source = listed.source
	var file_set := {}
	for p in files:
		file_set[p] = true

	# layout.top_level_allowed
	var top: Dictionary = layout.get("top_level", {})
	var top_dirs: Dictionary = top.get("dirs", {})
	var top_files: Array = top.get("files", [])
	var unmanaged: Array = top.get("unmanaged", [])
	var managed: PackedStringArray = []
	var reported := {}
	for p in files:
		var slash := p.find("/")
		if slash < 0:
			if not (p in top_files):
				violations.append(_lv("layout.top_level_allowed", p, "file not listed in [top_level].files"))
			managed.append(p)
			continue
		var head := p.substr(0, slash)
		if not top_dirs.has(head):
			if not reported.has(head):
				reported[head] = true
				violations.append(_lv("layout.top_level_allowed", head + "/", "directory not listed in [top_level.dirs]"))
			continue
		if not (head in unmanaged):
			managed.append(p)

	# layout.dependency
	var deps: Dictionary = layout.get("dependencies", {})
	var dep_exceptions: Dictionary = deps.get("exceptions", {})
	var ref_re := RegEx.new()
	ref_re.compile("res://([A-Za-z0-9_.\\-]+)(/[^\"'\\s)\\]]*)?")
	var self_rel := SELF_PATH.trim_prefix("res://")
	for p in managed:
		var slash := p.find("/")
		if slash < 0 or p == self_rel or not (p.get_extension() in ["gd", "tscn", "tres"]):
			continue
		var layer := p.substr(0, slash)
		if not (deps.get(layer) is Array):
			continue
		var allowed: Array = (deps[layer] as Array) + (dep_exceptions.get(p, []) as Array)
		var lines := FileAccess.get_file_as_string(root.path_join(p)).split("\n")
		for li in lines.size():
			var line := lines[li]
			var code := line.split("#", true, 1)[0] if not line.strip_edges().begins_with("##") else ""
			for m in ref_re.search_all(code):
				var target := m.get_string(1) + m.get_string(2)
				if not top_dirs.has(m.get_string(1)) or _has_prefix(target, allowed):
					continue
				violations.append({"rule": "layout.dependency", "file": p, "line": li + 1,
					"text": "%s -> res://%s (allowed: %s)" % [layer, target, ", ".join(PackedStringArray(allowed))], "why": LAYOUT_WHY["layout.dependency"]})

	# layout.max_files_per_dir
	var limits: Dictionary = layout.get("files", {})
	var max_files := int(limits.get("max_per_dir", 25))
	var uncounted: Array = limits.get("uncounted_ext", [])
	var count_exceptions: Dictionary = limits.get("exceptions", {})
	var per_dir := {}
	for p in managed:
		if p.get_extension() in uncounted:
			continue
		var d := p.get_base_dir()
		d = "." if d.is_empty() else d
		per_dir[d] = int(per_dir.get(d, 0)) + 1
	for d in per_dir:
		if int(per_dir[d]) > max_files and not count_exceptions.has(d):
			violations.append(_lv("layout.max_files_per_dir", str(d) + "/", "%d files (limit %d)" % [per_dir[d], max_files]))
	for d in count_exceptions:
		if not per_dir.has(d):
			violations.append(_lv("layout.max_files_per_dir", str(d) + "/", "stale [files.exceptions] entry: directory has no files"))

	# layout.forbidden / layout.test_location
	var forbidden: Dictionary = layout.get("forbidden", {})
	var tests: Dictionary = layout.get("tests", {})
	var test_root := str(tests.get("root", "tests/"))
	for p in managed:
		for g in forbidden.get("globs", []):
			if p.match(str(g)):
				violations.append(_lv("layout.forbidden", p, "matches forbidden glob '%s'" % g))
				break
		if not p.begins_with(test_root):
			for g in tests.get("globs", []):
				if p.get_file().match(str(g)):
					violations.append(_lv("layout.test_location", p, "'%s' file outside %s" % [g, test_root]))
					break

	# layout.no_empty_dirs (on disk, managed top-level directories only)
	var placeholders: Array = forbidden.get("placeholder_files", [])
	var empty: PackedStringArray = []
	for head in top_dirs:
		if not (head in unmanaged) and DirAccess.dir_exists_absolute(root.path_join(head)):
			_find_empty_dirs(root, str(head), ignore, placeholders, empty)
	for d in empty:
		violations.append(_lv("layout.no_empty_dirs", d + "/", "no files (placeholders only or empty)"))

	# layout.readme_present
	var readme: Dictionary = layout.get("readme", {})
	var depth := int(readme.get("max_depth", 2))
	var names: Array = readme.get("names", ["README.md"])
	var need := {}
	for p in managed:
		var parts := p.split("/")
		for k in range(1, mini(depth, parts.size() - 1) + 1):
			need["/".join(parts.slice(0, k))] = true
	var need_dirs := need.keys()
	need_dirs.sort()
	for d in need_dirs:
		var found := false
		for n in names:
			if file_set.has("%s/%s" % [d, n]):
				found = true
				break
		if not found:
			violations.append(_lv("layout.readme_present", str(d) + "/", "missing %s" % " / ".join(PackedStringArray(names))))

	return {"ok": violations.is_empty(), "violations": violations, "scanned": files.size(), "source": source}

static func _lv(rule: String, file: String, text: String) -> Dictionary:
	return {"rule": rule, "file": file, "line": 0, "text": text, "why": LAYOUT_WHY.get(rule, "")}

static func _has_prefix(path: String, prefixes: Array) -> bool:
	for prefix in prefixes:
		if path.begins_with(str(prefix)):
			return true
	return false

static func _walk_files(root: String, rel: String, ignore: Array, out: PackedStringArray) -> void:
	var dir := DirAccess.open(root.path_join(rel) if not rel.is_empty() else root)
	if dir == null:
		return
	dir.include_hidden = true
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		var child := entry if rel.is_empty() else rel + "/" + entry
		if dir.current_is_dir():
			if not (entry in ignore) and entry != ".git":
				_walk_files(root, child, ignore, out)
		else:
			out.append(child)
		entry = dir.get_next()
	dir.list_dir_end()

## Returns the number of real files below `rel`; appends the topmost directories that hold none.
## A directory containing an ignored folder (cache, build output) counts as non-empty.
static func _find_empty_dirs(root: String, rel: String, ignore: Array, placeholders: Array, out: PackedStringArray) -> int:
	var dir := DirAccess.open(root.path_join(rel))
	if dir == null:
		return 1
	dir.include_hidden = true
	var total := 0
	var empty_children: PackedStringArray = []
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if dir.current_is_dir():
			if entry in ignore or entry == ".git":
				total += 1
			else:
				var n := _find_empty_dirs(root, rel + "/" + entry, ignore, placeholders, out)
				if n == 0:
					empty_children.append(rel + "/" + entry)
				total += n
		elif not (entry in placeholders):
			total += 1
		entry = dir.get_next()
	dir.list_dir_end()
	if total > 0:
		out.append_array(empty_children)
	elif rel.find("/") < 0:
		out.append(rel)
	return total

static func _toml_strip_comment(line: String) -> String:
	var hash_at := _toml_find_unquoted(line, "#")
	return line if hash_at < 0 else line.substr(0, hash_at)

static func _toml_find_unquoted(s: String, ch: String) -> int:
	var quoted := false
	var j := 0
	while j < s.length():
		var c := s[j]
		if quoted and c == "\\":
			j += 2
			continue
		if c == "\"":
			quoted = not quoted
		elif c == ch and not quoted:
			return j
		j += 1
	return -1

static func _toml_depth(s: String) -> int:
	var depth := 0
	var quoted := false
	var j := 0
	while j < s.length():
		var c := s[j]
		if quoted and c == "\\":
			j += 2
			continue
		if c == "\"":
			quoted = not quoted
		elif not quoted and c == "[":
			depth += 1
		elif not quoted and c == "]":
			depth -= 1
		j += 1
	return depth

static func _toml_split_key(s: String) -> PackedStringArray:
	var parts: PackedStringArray = []
	var rest := s.strip_edges()
	var dot := _toml_find_unquoted(rest, ".")
	while dot >= 0:
		parts.append(_toml_unquote(rest.substr(0, dot).strip_edges()))
		rest = rest.substr(dot + 1)
		dot = _toml_find_unquoted(rest, ".")
	parts.append(_toml_unquote(rest.strip_edges()))
	return parts

static func _toml_unquote(s: String) -> String:
	if s.length() >= 2 and s.begins_with("\"") and s.ends_with("\""):
		var r := _toml_parse_at(s, 0)
		return str(r.get("value", s))
	return s

static func _toml_parse_at(s: String, pos: int) -> Dictionary:
	while pos < s.length() and s[pos] in [" ", "\t", "\r"]:
		pos += 1
	if pos >= s.length():
		return {"error": "missing value"}
	var c := s[pos]
	if c == "\"":
		var out := ""
		var j := pos + 1
		while j < s.length():
			var ch := s[j]
			if ch == "\\" and j + 1 < s.length():
				var esc := s[j + 1]
				out += str({"n": "\n", "t": "\t", "\"": "\"", "\\": "\\"}.get(esc, esc))
				j += 2
				continue
			if ch == "\"":
				return {"value": out, "pos": j + 1}
			out += ch
			j += 1
		return {"error": "unterminated string"}
	if c == "[":
		var arr := []
		var j := pos + 1
		while j < s.length():
			while j < s.length() and s[j] in [" ", "\t", "\r"]:
				j += 1
			if j >= s.length():
				break
			if s[j] == "]":
				return {"value": arr, "pos": j + 1}
			var item := _toml_parse_at(s, j)
			if item.has("error"):
				return item
			arr.append(item.value)
			j = int(item.pos)
			while j < s.length() and s[j] in [" ", "\t", "\r"]:
				j += 1
			if j < s.length() and s[j] == ",":
				j += 1
			elif j < s.length() and s[j] != "]":
				return {"error": "expected ',' or ']' in array"}
		return {"error": "unterminated array"}
	var k := pos
	while k < s.length() and not (s[k] in [",", "]", " ", "\t", "\r"]):
		k += 1
	var word := s.substr(pos, k - pos)
	if word == "true" or word == "false":
		return {"value": word == "true", "pos": k}
	if word.is_valid_int():
		return {"value": word.to_int(), "pos": k}
	return {"error": "unsupported value '%s'" % word}
