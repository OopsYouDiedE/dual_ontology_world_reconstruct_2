@tool
extends RefCounted
## path_guard core: find every path reference in the repository and rewrite it for a move.
##
## Given a move map (repo-relative old -> new, files and directories), `plan()` scans every
## text file and returns the exact edits as a diff plan; `apply()` writes them. The same
## scanner powers `check.gd` (`scan_refs()` + `resolve_ref()`).
##
## Reference forms understood (all with path boundaries, so `X.gd` never matches `X.gdshader`):
##   res:// literals anywhere (code, scenes, .import, project.godot, JSON, docs, backticks)
##   root-relative paths in prose / comments / Python strings (`app/Run.tscn`)
##   file-relative paths: Markdown / HTML links (`../../app/Run.tscn`), and preload / load /
##     extends / #include strings holding a sibling name or a ./ ../ path
##   directory prefixes that code concatenates names onto (a res:// string ending in "/")
##   extension-less stems that code completes with an extension (`tests/x_test` + ".gd")
##   Python `Path(__file__).resolve().parents[N]` repo-root depth (fixed when a .py moves)
##
## Paths are repo-relative, "/"-separated, without a trailing slash ("" is the repo root).
## Lines containing IGNORE_LINE and files containing IGNORE_FILE are never touched or checked.

const EXCLUDED_DIRS := [".git", ".godot", ".runtime", ".claude", "artifacts", "node_modules",
	"__pycache__", ".venv", ".pytest_cache", ".vs", ".idea", "bin", "obj"]
const TEXT_EXTS := ["gd", "gdshader", "gdshaderinc", "tscn", "tres", "godot", "cfg", "import",
	"cs", "csproj", "props", "targets", "sln", "config", "py", "md", "html", "htm", "json",
	"txt", "toml", "yml", "yaml", "ini", "ps1", "sh", "bat", "cmd", "xml", "js", "css",
	"gitignore", "gitattributes", "editorconfig", "csv"]
## Files whose quoted strings may be file-relative resource paths (Godot resolves them per script).
const SCRIPT_EXTS := ["gd", "gdshader", "gdshaderinc"]
const LINK_EXTS := ["md", "html", "htm"]
const INVALID := "::outside-root::"
const IGNORE_LINE := "path-guard: " + "ignore"
const IGNORE_FILE := "path-guard: " + "ignore-file"
## A token directly followed by one of these is a template / glob, not a whole path.
const PLACEHOLDER_NEXT := "%{$*<[(?|" + "\\"
const PLACEHOLDER_PREV := "<{}$%"

const MAX_TOKEN := 240
# Include Unicode filenames in explicit link destinations without swallowing surrounding prose.
const LINK_PATH := "(?:(?<=\\]\\()|(?<=\\]\\(<)|(?<=src=[\\\"'])|(?<=href=[\\\"']))(?![A-Za-z][A-Za-z0-9+.\\-]*://)[\\p{L}\\p{M}\\p{N}_.\\-/]+"
const QUOTED_RESOURCE := "(?<=[\"'])res://[\\p{L}\\p{M}\\p{N}_.\\-/]+(?=[\"'])"
const TOKEN_PATTERN := LINK_PATH + "|" + QUOTED_RESOURCE + "|(?:[A-Za-z][A-Za-z0-9+.\\-]*://)?[A-Za-z0-9_.\\-/]+"
const LOADER_PATTERN := "(?:\\bpreload|\\bload|\\bexists|\\bload_threaded_request|\\bResourceLoader\\.load)\\s*\\(\\s*$|\\bextends\\s+$|#include\\s+$"
const PY_PARENTS_PATTERN := "Path\\(\\s*__file__\\s*\\)(?:\\.resolve\\(\\))?\\.parents\\[(\\d+)\\]"

static var _token_re: RegEx
static var _loader_re: RegEx
static var _py_re: RegEx
static var _refdef_re: RegEx


static func _regexes() -> void:
	if _token_re != null:
		return
	_token_re = RegEx.create_from_string(TOKEN_PATTERN)
	_loader_re = RegEx.create_from_string(LOADER_PATTERN)
	_py_re = RegEx.create_from_string(PY_PARENTS_PATTERN)
	_refdef_re = RegEx.create_from_string("^\\s*\\[[^\\]]+\\]:\\s*$")


## Releases static RegEx references before SceneTree exit to prevent ObjectDB leak warnings.
static func clear_cache() -> void:
	_token_re = null
	_loader_re = null
	_py_re = null
	_refdef_re = null


# ---------------------------------------------------------------- paths

## Scheme prefix, backslashes, "./", "..", leading and trailing slashes are folded away:
## "res" + "://a/b/" -> "a/b". Returns "" for the root, INVALID if it escapes the root.
static func normalize(p: String) -> String:
	var s := p.strip_edges().replace("\\", "/")
	if s.begins_with("res://"):
		s = s.substr(6)
	while s.begins_with("/"):
		s = s.substr(1)
	if s.is_empty() or s == ".":
		return ""
	var parts: PackedStringArray = []
	for seg in s.split("/", false):
		if seg == ".":
			continue
		if seg == "..":
			if parts.is_empty():
				return INVALID
			parts.remove_at(parts.size() - 1)
			continue
		parts.append(seg)
	return "/".join(parts)


static func join(dir: String, rel: String) -> String:
	return normalize(rel if dir.is_empty() else dir + "/" + rel)


static func parent_dir(p: String) -> String:
	var i := p.rfind("/")
	return "" if i < 0 else p.substr(0, i)


## Relative path from directory `from_dir` to `to` ("" means the directory itself).
static func relative(from_dir: String, to: String) -> String:
	var a := from_dir.split("/", false)
	var b := to.split("/", false)
	var common := 0
	while common < a.size() and common < b.size() and a[common] == b[common]:
		common += 1
	var out: PackedStringArray = []
	for i in a.size() - common:
		out.append("..")
	for i in range(common, b.size()):
		out.append(b[i])
	return "/".join(out)


static func abs_path(root: String, rel: String) -> String:
	return root if rel.is_empty() else root.path_join(rel)


static func exists_on_disk(root: String, rel: String) -> bool:
	if rel == INVALID:
		return false
	var a := abs_path(root, rel)
	return FileAccess.file_exists(a) or DirAccess.dir_exists_absolute(a)


static func is_excluded_dir(name: String) -> bool:
	return name in EXCLUDED_DIRS


static func is_text_file(rel: String) -> bool:
	var name := rel.get_file()
	var ext := name.get_extension().to_lower()
	return ext in TEXT_EXTS or name in ["Dockerfile", "Makefile"]


## Every file under `root`/`sub` (repo-relative, sorted), skipping EXCLUDED_DIRS.
static func list_files(root: String, sub := "") -> PackedStringArray:
	var out: PackedStringArray = []
	_walk(root, sub, out)
	out.sort()
	return out


static func _walk(root: String, rel_dir: String, out: PackedStringArray) -> void:
	var d := DirAccess.open(abs_path(root, rel_dir))
	if d == null:
		return
	d.include_hidden = true
	d.include_navigational = false
	for f in d.get_files():
		out.append(f if rel_dir.is_empty() else rel_dir + "/" + f)
	for sd in d.get_directories():
		if is_excluded_dir(sd):
			continue
		_walk(root, sd if rel_dir.is_empty() else rel_dir + "/" + sd, out)


static func top_level_entries(root: String) -> Dictionary:
	var out := {}
	var d := DirAccess.open(root)
	if d == null:
		return out
	d.include_hidden = true
	for sd in d.get_directories():
		if not is_excluded_dir(sd):
			out[sd] = true
	return out


## Fast 512-byte prefix check so ignored multi-MB blobs are never read in full.
static func has_ignore_header(abs_file: String, head_bytes := 512) -> bool:
	var f := FileAccess.open(abs_file, FileAccess.READ)
	if f == null:
		return false
	var buf := f.get_buffer(head_bytes)
	f.close()
	return not buf.is_empty() and buf.get_string_from_ascii().contains(IGNORE_FILE)


## UTF-8 text of a file, or null for binary / undecodable content.
static func read_text(abs_file: String) -> Variant:
	var bytes := FileAccess.get_file_as_bytes(abs_file)
	if bytes.is_empty():
		return ""
	if bytes.find(0) >= 0:
		return null
	var text := bytes.get_string_from_utf8()
	if text.is_empty():
		return null
	if bytes.size() < 262144 and text.to_utf8_buffer() != bytes:
		return null
	return text


static func write_text(abs_file: String, text: String) -> Error:
	var f := FileAccess.open(abs_file, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(text.to_utf8_buffer())
	f.close()
	return OK


# ---------------------------------------------------------------- scanning

## Path-like references in `text` of file `rel`. Each:
## {start, end, raw, line, ctx ("link"|"loader"|"prose"), prefix (bool), cands: [{kind, path, offset}]}
## kind: "res" (res://), "root" (repo-root relative), "file" (relative to the file's directory).
## `offset` is where the path part starts inside `raw` (suffix candidates of "$ROOT/app/x").
static func scan_refs(rel: String, text: String, top_level := {}) -> Array:
	_regexes()
	var refs: Array = []
	if text.contains(IGNORE_FILE):
		return refs
	var ext := rel.get_extension().to_lower()
	if not text.contains("/") and not (ext in LINK_EXTS or ext in SCRIPT_EXTS):
		return refs
	if text.length() > 262144 and (ext == "js" or ext == "json"):
		var kept_lines := PackedStringArray()
		for ln in text.split("\n"):
			if ln.length() > 512 and not ln.contains("res://") and not ln.contains("](") and ln.count(" ") < 4:
				kept_lines.append("")
			else:
				kept_lines.append(ln)
		text = "\n".join(kept_lines)
	var line_starts := PackedInt32Array([0])
	var nl := text.find("\n")
	while nl >= 0:
		line_starts.append(nl + 1)
		nl = text.find("\n", nl + 1)
	var ignored_lines := {}
	if text.contains(IGNORE_LINE):
		for li in line_starts.size():
			var a := line_starts[li]
			var b := line_starts[li + 1] if li + 1 < line_starts.size() else text.length()
			if text.substr(a, b - a).contains(IGNORE_LINE):
				ignored_lines[li + 1] = true
	for m in _token_re.search_all(text):
		var start := m.get_start()
		var raw := m.get_string()
		# Sentence punctuation: "see app/Run.tscn." -> "app/Run.tscn"
		while raw.length() > 1 and raw.ends_with(".") and not raw.ends_with("/..") and raw != "..":
			raw = raw.substr(0, raw.length() - 1)
		if raw.is_empty():
			continue
		if raw.length() > MAX_TOKEN:
			continue  # base64 payloads, minified blobs
		var end := start + raw.length()
		var line := line_starts.bsearch(start, false)
		if ignored_lines.has(line):
			continue
		var scheme_at := raw.find("://")
		if scheme_at >= 0 and not raw.begins_with("res://"):
			continue
		var prev := text[start - 1] if start > 0 else ""
		var next := text[end] if end < text.length() else ""
		var is_res := raw.begins_with("res://")
		# After "<x>", "{ROOT}", "$ROOT": only "/rest" or a top-level suffix can be a real path.
		# (res:// literals are always real: "*res://…" is an autoload, "<res://x>" a doc placeholder.)
		var templ_prev := prev != "" and PLACEHOLDER_PREV.contains(prev) and not raw.begins_with("/") and not is_res
		var ctx := _context(text, start, end, ext, line_starts[line - 1])
		# "</code>" after a path in HTML / Markdown closes a tag; it is not a template.
		var templ_next := next != "" and PLACEHOLDER_NEXT.contains(next) and not (next == "<" and text.substr(end + 1, 1) == "/")
		var prefix := templ_next
		if not prefix and (prev == "\"" or prev == "'") and next == prev:
			var tail := text.substr(end + 1, 8).strip_edges()
			prefix = tail.begins_with("+")
		if raw.ends_with("/"):
			prefix = prefix or is_res
		# A backticked relative path in Markdown can name a sibling asset directory.
		if ext == "md" and ctx == "prose" and prev == "`" and next == "`" and raw.contains("/") and top_level.has(raw.get_slice("/", 0)):
			ctx = "link"
		var cands := _interpret(raw, rel, ctx, top_level)
		if templ_prev:
			cands = cands.filter(func(c): return c.get("suffix", false))
		if cands.is_empty():
			continue
		refs.append({"start": start, "end": end, "raw": raw, "line": line, "ctx": ctx, "prefix": prefix,
			"placeholder_next": templ_next, "angle": prev == "<" and next == ">", "quoted": prev == "\"" or prev == "'", "cands": cands})
	return refs


static func _context(text: String, start: int, end: int, ext: String, line_start: int) -> String:
	if ext in LINK_EXTS:
		if start >= 2 and text.substr(start - 2, 2) == "](":
			return "link"
		if start >= 3 and text.substr(start - 3, 3) == "](<":
			return "link"
		var before := text.substr(maxi(0, start - 8), mini(8, start))
		for attr in ["href=\"", "src=\"", "href='", "src='"]:
			if before.ends_with(attr):
				return "link"
		if start - line_start < 200 and _refdef_re.search(text.substr(line_start, start - line_start)) != null:
			return "link"
	if ext in SCRIPT_EXTS and start > 0:
		var q := text[start - 1]
		if (q == "\"" or q == "'") and end < text.length() and text[end] == q:
			var ls2 := maxi(line_start, start - 160)
			var before2 := text.substr(ls2, start - 1 - ls2)
			if _loader_re.search(before2) != null:
				return "loader"
	return "prose"


static func _interpret(raw: String, rel: String, ctx: String, top_level: Dictionary) -> Array:
	if raw.begins_with("res://"):
		var p := normalize(raw)
		if p == INVALID or p.is_empty():
			return []
		return [{"kind": "res", "path": p, "offset": 0}]
	if raw.begins_with("//"):
		return []
	var dir := parent_dir(rel)
	if raw.begins_with("/"):
		var rp := normalize(raw)
		return [] if rp.is_empty() or rp == INVALID else [{"kind": "root", "path": rp, "offset": 1}]
	var file_c := {"kind": "file", "path": join(dir, raw), "offset": 0}
	var file_ok: bool = file_c.path != INVALID and not str(file_c.path).is_empty()
	if raw.begins_with("./") or raw.begins_with("../"):
		return [file_c] if file_ok else []
	if not raw.contains("/"):
		return [file_c] if file_ok and ctx != "prose" else []
	var root_c := {"kind": "root", "path": normalize(raw), "offset": 0}
	if root_c.path == INVALID or str(root_c.path).is_empty():
		return []
	var out: Array = []
	if ctx != "prose":
		if file_ok:
			out.append(file_c)
		out.append(root_c)
		return out
	out.append(root_c)
	# "$ROOT/tools/x.py", "C:/…/repo/app/Run.tscn": the part from a top-level directory on.
	if not top_level.is_empty() and not top_level.has(str(root_c.path).get_slice("/", 0)):
		var i := raw.find("/")
		while i >= 0 and i + 1 < raw.length():
			var sub := raw.substr(i + 1)
			if top_level.has(sub.get_slice("/", 0)) and sub.contains("/"):
				var sp := normalize(sub)
				if sp != INVALID and not sp.is_empty():
					out.append({"kind": "root", "path": sp, "offset": i + 1, "suffix": true})
				break
			i = raw.find("/", i + 1)
	return out


# ---------------------------------------------------------------- move map

## Move map: {files: {old: new}, dirs: [{from, to}] (longest first), stems: {old stem: new stem},
## already_moved: bool}. Stems let "tests/x_test" (completed with ".gd" by code) follow x_test.gd.
static func make_map(file_moves: Dictionary, dir_moves: Array, already_moved := false) -> Dictionary:
	var stems := {}
	var ambiguous := {}
	for k in file_moves:
		var o: String = k
		var n: String = file_moves[k]
		if o.get_extension().is_empty() or o.get_extension() != n.get_extension():
			continue
		var os := o.get_basename()
		var ns := n.get_basename()
		if os.get_file().contains("."):
			continue  # "x.gd.uid" sidecars: the stem is "x.gd", already a full path
		if stems.has(os) and stems[os] != ns:
			ambiguous[os] = true
		stems[os] = ns
	for a in ambiguous:
		stems.erase(a)
	var dirs := dir_moves.duplicate(true)
	dirs.sort_custom(func(x, y): return str(x.from).length() > str(y.from).length())
	var rev := {}
	for k in file_moves:
		rev[file_moves[k]] = k
	var rdirs := []
	for d in dirs:
		rdirs.append({"from": d.to, "to": d.from})
	rdirs.sort_custom(func(x, y): return str(x.from).length() > str(y.from).length())
	return {"files": file_moves, "dirs": dirs, "rev_files": rev, "rev_dirs": rdirs, "stems": stems,
		"already_moved": already_moved}


static func map_path(map: Dictionary, p: String) -> String:
	var out := _map_with(map.files, map.dirs, p)
	if out == p and map.stems.has(p):
		return map.stems[p]
	return out


static func unmap_path(map: Dictionary, p: String) -> String:
	return _map_with(map.rev_files, map.rev_dirs, p)


static func _map_with(files: Dictionary, dirs: Array, p: String) -> String:
	if files.has(p):
		return files[p]
	for d in dirs:
		var f: String = d.from
		if p == f:
			return d.to
		if f.is_empty() or p.begins_with(f + "/"):
			return str(d.to) + p.substr(f.length()) if not f.is_empty() else join(d.to, p)
	return p


static func is_destination(map: Dictionary, p: String) -> bool:
	return unmap_path(map, p) != p


## Did `p` exist before the move? (In already_moved mode the tree on disk is post-move.)
static func existed_before(root: String, map: Dictionary, p: String) -> bool:
	var mapped := map_path(map, p)
	if mapped != p:
		return true
	if map.already_moved and is_destination(map, p):
		return false
	return exists_on_disk(root, p)


## Picks the candidate a reference really means: first that existed or is being moved.
static func resolve_ref(root: String, map: Dictionary, ref: Dictionary) -> Variant:
	for c in ref.cands:
		if map_path(map, c.path) != c.path or existed_before(root, map, c.path):
			return c
	return null


# ---------------------------------------------------------------- planning

## Returns {edits: [{old_file, new_file, old_text, new_text, changes: [{line, before, after}]}],
##          warnings: PackedStringArray, scanned: int}
## `map` from make_map(). Files are scanned where they are now (pre-move unless already_moved).
static func plan(root: String, map: Dictionary) -> Dictionary:
	var edits: Array = []
	var warnings: PackedStringArray = []
	var top := top_level_entries(root)
	for d in map.dirs:
		top[str(d.from).get_slice("/", 0)] = true
		top[str(d.to).get_slice("/", 0)] = true
	for f in map.files:
		if str(f).contains("/"):
			top[str(f).get_slice("/", 0)] = true
		if str(map.files[f]).contains("/"):
			top[str(map.files[f]).get_slice("/", 0)] = true
	var scanned := 0
	for cur in list_files(root):
		if not is_text_file(cur):
			continue
		var old_file := unmap_path(map, cur) if map.already_moved else cur
		var new_file := cur if map.already_moved else map_path(map, cur)
		var text: Variant = read_text(abs_path(root, cur))
		if text == null:
			continue
		scanned += 1
		var res := rewrite_text(root, map, old_file, new_file, text, top)
		for w in res.warnings:
			warnings.append(w)
		if res.text != text:
			edits.append({"old_file": old_file, "new_file": new_file, "old_text": text, "new_text": res.text,
				"changes": line_changes(text, res.text)})
	return {"edits": edits, "warnings": warnings, "scanned": scanned}


## Rewrites one file's text. `old_file` / `new_file` are its location before / after the move.
static func rewrite_text(root: String, map: Dictionary, old_file: String, new_file: String, text: String, top := {}) -> Dictionary:
	var warnings: PackedStringArray = []
	var refs := scan_refs(old_file, text, top)
	var moved := old_file != new_file
	var new_dir := parent_dir(new_file)
	var parts: PackedStringArray = []
	var pos := 0
	for ref in refs:
		var c: Variant = resolve_ref(root, map, ref)
		if c == null and moved and (ref.ctx == "link" or ref.ctx == "loader"):
			# A moving file keeps even a dangling relative link pointing at the same target.
			# Only links and loader strings: a bare "../Lamp" in code is a NodePath, not a file.
			for fc in ref.cands:
				if fc.kind == "file":
					c = fc
					break
		if c == null:
			continue
		var target: String = c.path
		var new_target := map_path(map, target)
		var raw: String = ref.raw
		var off: int = c.offset
		var body := raw.substr(off)
		var trailing := body.ends_with("/") and body.length() > 1
		var replacement := ""
		match str(c.kind):
			"res":
				if new_target == target:
					continue
				replacement = "res://" + new_target
			"root":
				if new_target == target:
					continue
				replacement = new_target
			"file":
				if new_target == target and not moved:
					continue
				var r := relative(new_dir, new_target)
				if r.is_empty():
					r = "."
				if body.begins_with("./") and not r.begins_with("../"):
					r = "./" + r
				replacement = r
		if trailing and not replacement.ends_with("/"):
			replacement += "/"
		var new_raw := raw.substr(0, off) + replacement
		if new_raw == raw:
			continue
		parts.append(text.substr(pos, int(ref.start) - pos))
		parts.append(new_raw)
		pos = int(ref.start) + raw.length()
	parts.append(text.substr(pos))
	var out := "".join(parts)
	if old_file.get_extension().to_lower() == "py":
		var fixed := fix_py_root_depth(map, old_file, new_file, out)
		out = fixed.text
		for w in fixed.warnings:
			warnings.append(w)
	return {"text": out, "warnings": warnings}


## `Path(__file__).resolve().parents[N]`: N = depth of the file when it names the repo root.
static func fix_py_root_depth(map: Dictionary, old_file: String, new_file: String, text: String) -> Dictionary:
	_regexes()
	var warnings: PackedStringArray = []
	if old_file == new_file:
		return {"text": text, "warnings": warnings}
	var parts: PackedStringArray = []
	var pos := 0
	for m in _py_re.search_all(text):
		var n := int(m.get_string(1))
		var target_old := _ancestor(old_file, n + 1)
		var want := -1
		var target_new := map_path(map, target_old)
		var nd := parent_dir(new_file)
		var k := 0
		while target_old != INVALID:
			if nd == target_new:
				want = k
				break
			if nd.is_empty():
				break
			nd = parent_dir(nd)
			k += 1
		var line := text.substr(0, m.get_start()).count("\n") + 1
		if want < 0:
			warnings.append("%s:%d: Path(__file__).parents[%d] pointed at '%s', which is no longer an ancestor after the move; fix by hand" % [new_file, line, n, target_old])
			continue
		if want == n:
			continue
		parts.append(text.substr(pos, m.get_start(1) - pos))
		parts.append(str(want))
		pos = m.get_end(1)
	parts.append(text.substr(pos))
	return {"text": "".join(parts), "warnings": warnings}


static func _py_has_parents(line: String) -> bool:
	_regexes()
	return _py_re.search(line) != null


## Ancestor directory `levels` steps up from file `p` (1 = its directory).
static func _ancestor(p: String, levels: int) -> String:
	var cur := p
	for i in levels:
		if cur.is_empty():
			return INVALID
		cur = parent_dir(cur)
	return cur


static func line_changes(a: String, b: String) -> Array:
	var la := a.split("\n")
	var lb := b.split("\n")
	var out: Array = []
	for i in mini(la.size(), lb.size()):
		if la[i] != lb[i]:
			out.append({"line": i + 1, "before": la[i].trim_suffix("\r"), "after": lb[i].trim_suffix("\r")})
	return out


static func format_plan(p: Dictionary) -> String:
	var out: PackedStringArray = []
	for e in p.edits:
		var head: String = e.old_file if e.old_file == e.new_file else "%s -> %s" % [e.old_file, e.new_file]
		out.append("--- " + head)
		for c in e.changes:
			out.append("  %4d - %s" % [c.line, str(c.before).strip_edges()])
			out.append("       + %s" % str(c.after).strip_edges())
	return "\n".join(out)


## Writes every edit to `new_file` (call after the files were moved).
static func apply(root: String, p: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = []
	for e in p.edits:
		var err := write_text(abs_path(root, e.new_file), e.new_text)
		if err != OK:
			errors.append("write %s failed (%s)" % [e.new_file, error_string(err)])
	return errors


# ---------------------------------------------------------------- checking

## Every reference that points at nothing. Returns {missing: [{file, line, raw, path, kind}], scanned}.
## Checked: all res:// literals, Markdown/HTML link targets, relative load/preload/extends/#include
## strings, root-relative prose paths starting with a top-level directory, Python repo-root depth.
## `allow`: known-missing target globs; matching targets land in `allowed` instead of `missing`.
## `skip`: repo-relative files not to scan (the known-missing list itself).
static func check(root: String, allow: PackedStringArray = [], skip: PackedStringArray = []) -> Dictionary:
	_regexes()
	var top := top_level_entries(root)
	var allowed: Array = []
	var files := list_files(root)
	var file_set := {}
	var dir_set := {"": true}
	var stem_set := {}
	for f in files:
		file_set[f] = true
		var base := f.get_basename()
		if not base.get_file().contains("."):
			stem_set[base] = true
		var d := parent_dir(f)
		while not d.is_empty() and not dir_set.has(d):
			dir_set[d] = true
			d = parent_dir(d)
	var missing: Array = []
	var scanned := 0
	for rel in files:
		if not is_text_file(rel) or rel in skip:
			continue
		var abs_f := abs_path(root, rel)
		if has_ignore_header(abs_f):
			continue
		var loaded: Variant = read_text(abs_f)
		if loaded == null:
			continue
		var text: String = loaded
		scanned += 1
		for ref in scan_refs(rel, text, top):
			var raw: String = ref.raw
			var is_res := raw.begins_with("res://")
			if (ref.placeholder_next and not is_res) or ref.angle:
				continue
			if ref.ctx == "link" and text.substr(int(ref.end), 1) == ":":
				continue
			var cands: Array = []
			for c in ref.cands:
				if c.get("suffix", false):
					continue
				if is_res or ref.ctx != "prose":
					cands.append(c)
				elif c.kind == "root" and top.has(str(c.path).get_slice("/", 0)):
					cands.append(c)
			if cands.is_empty():
				continue
			if is_excluded_dir(str(cands[0].path).get_slice("/", 0)):
				continue  # generated output (.runtime/, .godot/, artifacts/)
			var ok := false
			for c in cands:
				if file_set.has(c.path) or dir_set.has(c.path) or (ref.prefix and _has_prefix(files, c.path)) or stem_set.has(c.path) or is_excluded_dir(str(c.path).get_slice("/", 0)):
					ok = true
					break
			if ok:
				continue
			var first: Dictionary = cands[0]
			var stemlike := not raw.ends_with("/") and not str(first.path).get_file().contains(".")
			if stemlike and not is_res and ref.ctx == "prose":
				continue  # "gameplay/levels", "x/ClassName": prose words, not checkable paths
			var entry := {"file": rel, "line": ref.line, "raw": raw, "path": first.path, "kind": first.kind}
			if _matches_any(str(first.path), allow):
				allowed.append(entry)
			else:
				missing.append(entry)
		if rel.get_extension().to_lower() == "py" and not text.contains(IGNORE_FILE):
			for m in _py_re.search_all(text):
				var n := int(m.get_string(1))
				var ls := text.rfind("\n", m.get_start()) + 1
				var le := text.find("\n", m.get_start())
				var line_text := text.substr(ls, (le if le >= 0 else text.length()) - ls)
				if not line_text.contains("ROOT") or line_text.contains(IGNORE_LINE):
					continue
				if n != rel.count("/"):
					missing.append({"file": rel, "line": text.substr(0, m.get_start()).count("\n") + 1,
						"raw": m.get_string(), "path": _ancestor(rel, n + 1), "kind": "py_root_depth"})
	return {"missing": missing, "allowed": allowed, "scanned": scanned}


## Is there a file "p.<ext>" (code completes extension-less stems)?
static func stem_exists(root: String, p: String) -> bool:
	var name := p.get_file()
	if name.is_empty() or name.contains("."):
		return false
	var d := DirAccess.open(abs_path(root, parent_dir(p)))
	if d == null:
		return false
	for f in d.get_files():
		if f.get_basename() == name:
			return true
	return false


static func _matches_any(p: String, globs: PackedStringArray) -> bool:
	for g in globs:
		if p == g or p.match(g) or p.begins_with(g.trim_suffix("/") + "/"):
			return true
	return false


## Known-missing list: one repo-relative target (or glob) per line, "#" comments.
static func load_known_missing(file: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if not FileAccess.file_exists(file):
		return out
	for line in FileAccess.get_file_as_string(file).split("\n"):
		var t := line.split("#", true, 1)[0].strip_edges()
		if not t.is_empty():
			out.append(normalize(t))
	return out


static func _has_prefix(files: PackedStringArray, prefix: String) -> bool:
	var idx := files.bsearch(prefix)
	return idx < files.size() and files[idx].begins_with(prefix)


static func format_missing(missing: Array) -> String:
	var out: PackedStringArray = []
	for m in missing:
		if m.kind == "py_root_depth":
			out.append("%s:%d: %s does not name the repo root (resolves to '%s'; expected parents[%d])" % [m.file, m.line, m.raw, m.path, str(m.file).count("/")])
		else:
			out.append("%s:%d: missing %s reference '%s' -> %s" % [m.file, m.line, m.kind, m.raw, m.path])
	return "\n".join(out)
