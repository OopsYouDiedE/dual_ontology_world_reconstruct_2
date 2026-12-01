extends SceneTree
## path_guard headless mover: moves files / folders and rewrites every reference to them.
##
##   godot --headless --path . --script res://addons/path_guard/move.gd -- <src> <dst> [<src> <dst> ...] [options]
##   godot --headless --path . --script res://addons/path_guard/move.gd -- --map moves.json [options]
##
## <dst> ending in "/" (or an existing folder) moves <src> into it. moves.json is either
## {"old": "new", ...} or [{"from": "old", "to": "new"}, ...] / [["old", "new"], ...].
## Options:
##   --preview     print the move list, every rewritten line and the warnings; change nothing
##   --strict      treat warnings (dynamic prefixes, __file__ use) as errors
##   --no-git      plain renames instead of git mv
##   --no-import   skip the final `godot --headless --import` (refreshes UID / class caches)
##   --root <dir>  operate on another tree (tests)
##   --quiet       do not print the per-line diff
##
## Order: plan + conflict check -> reference check (before) -> git mv -> write rewrites ->
## remove emptied folders -> reference check (after; new misses fail) -> godot --import.
## Exit: 0 ok, 1 new missing references after the move, 2 bad arguments / conflicts,
##       3 warnings under --strict, 4 move or write failure.

const Rewriter := preload("PathRewriter.gd")
const Planner := preload("MovePlanner.gd")


func _initialize() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(args: PackedStringArray) -> int:
	var root := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var pairs: Array = []
	var positional: PackedStringArray = []
	var preview := false
	var strict := false
	var use_git := true
	var do_import := true
	var quiet := false
	var i := 0
	while i < args.size():
		var a := args[i]
		match a:
			"--preview", "--dry-run":
				preview = true
			"--strict":
				strict = true
			"--no-git":
				use_git = false
			"--no-import":
				do_import = false
			"--quiet":
				quiet = true
			"--root":
				i += 1
				if i >= args.size():
					return _fail(2, "--root needs a directory")
				root = args[i].replace("\\", "/").trim_suffix("/")
			"--map":
				i += 1
				if i >= args.size():
					return _fail(2, "--map needs a JSON file")
				var loaded := _load_map(args[i], root)
				if loaded == null:
					return _fail(2, "cannot read move map '%s'" % args[i])
				pairs.append_array(loaded)
			_:
				if a.begins_with("--"):
					return _fail(2, "unknown option '%s'" % a)
				positional.append(a)
		i += 1
	if positional.size() % 2 != 0:
		return _fail(2, "sources and destinations must come in pairs (got %d paths)" % positional.size())
	for k in range(0, positional.size(), 2):
		pairs.append([positional[k], positional[k + 1]])
	if pairs.is_empty():
		return _fail(2, "nothing to move. Usage: move.gd -- <src> <dst> [...] [--map moves.json] [--preview]")
	if not DirAccess.dir_exists_absolute(root):
		return _fail(2, "root '%s' does not exist" % root)

	var t0 := Time.get_ticks_msec()
	var mp := Planner.expand(root, pairs)
	for n in mp.notes:
		print("note: " + n)
	if not mp.ok:
		for e in mp.errors:
			printerr("error: " + e)
		return _fail(2, "move refused (%d error(s)); nothing changed" % mp.errors.size())
	var map: Dictionary = mp.map
	var plan := Rewriter.plan(root, map)
	var warnings: PackedStringArray = mp.warnings.duplicate()
	warnings.append_array(Planner.analyze(root, map))
	warnings.append_array(plan.warnings)

	var srcs: Array = mp.file_moves.keys()
	srcs.sort()
	print("path_guard: %d file(s) to move, %d file(s) to rewrite (%d references), %d scanned" % [
		srcs.size(), plan.edits.size(), _count_changes(plan), int(plan.scanned)])
	for s in srcs:
		print("  move %s -> %s" % [s, mp.file_moves[s]])
	if not quiet and not plan.edits.is_empty():
		print(Rewriter.format_plan(plan))
	for w in warnings:
		print("warning: " + w)
	if preview:
		print("PATH_GUARD_MOVE PREVIEW files=%d edits=%d warnings=%d (%d ms)" % [srcs.size(), plan.edits.size(), warnings.size(), Time.get_ticks_msec() - t0])
		return 0
	if strict and not warnings.is_empty():
		return _fail(3, "%d warning(s) under --strict; nothing changed" % warnings.size())

	var before := _missing_keys(root)
	var ex := Planner.execute(root, mp.file_moves, use_git)
	if not ex.ok:
		for e in ex.errors:
			printerr("error: " + e)
		return _fail(4, "move stopped after %d file(s); inspect `git status` (rewrites not written)" % int(ex.moved))
	var werr := Rewriter.apply(root, plan)
	if not werr.is_empty():
		for e in werr:
			printerr("error: " + e)
		return _fail(4, "%d rewrite(s) failed" % werr.size())
	print("path_guard: moved %d file(s) (%d via git mv), rewrote %d file(s)" % [int(ex.moved), int(ex.git), plan.edits.size()])

	var after := Rewriter.check(root, PackedStringArray(), PackedStringArray())
	var fresh: Array = []
	for m in after.missing:
		var key := _key(m)
		if not before.has(key):
			fresh.append(m)
	if do_import:
		_reimport(root)
	if not fresh.is_empty():
		print(Rewriter.format_missing(fresh))
		return _fail(1, "%d reference(s) became missing after the move" % fresh.size())
	print("PATH_GUARD_MOVE OK files=%d edits=%d warnings=%d (%d ms)" % [int(ex.moved), plan.edits.size(), warnings.size(), Time.get_ticks_msec() - t0])
	return 0


func _count_changes(plan: Dictionary) -> int:
	var n := 0
	for e in plan.edits:
		n += e.changes.size()
	return n


## Missing references before the move, keyed by target + raw text (line numbers shift).
func _missing_keys(root: String) -> Dictionary:
	var out := {}
	for m in Rewriter.check(root).missing:
		out[_key(m)] = true
	return out


func _key(m: Dictionary) -> String:
	return "%s|%s" % [m.kind, m.path]


func _reimport(root: String) -> void:
	var out: Array = []
	print("path_guard: refreshing import / UID caches (godot --headless --import) ...")
	var exe := OS.get_executable_path()
	var console := exe.get_basename() + "_console.exe"
	if exe.get_extension() == "exe" and not exe.ends_with("_console.exe") and FileAccess.file_exists(console):
		exe = console
	var code := OS.execute(exe, ["--headless", "--path", root, "--import"], out, true)
	var text := "".join(out)
	var errors: PackedStringArray = []
	var lines := text.split("\n")
	for li in lines.size():
		var line := lines[li].strip_edges()
		if line.begins_with("ERROR") or line.begins_with("SCRIPT ERROR"):
			var at := lines[li + 1].strip_edges() if li + 1 < lines.size() else ""
			errors.append(line + ("  " + at if at.begins_with("at:") else ""))
	print("path_guard: import finished (exit %d, %d error line(s))" % [code, errors.size()])
	for e in errors.slice(0, 20):
		print("  import: " + e)


func _load_map(path: String, root: String) -> Variant:
	var p := path if not path.is_relative_path() else root.path_join(path)
	if not FileAccess.file_exists(p):
		p = path
	if not FileAccess.file_exists(p):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	var out: Array = []
	if typeof(data) == TYPE_DICTIONARY:
		for k in data:
			out.append([str(k), str(data[k])])
	elif typeof(data) == TYPE_ARRAY:
		for e in data:
			if typeof(e) == TYPE_DICTIONARY and e.has("from") and e.has("to"):
				out.append([str(e.from), str(e.to)])
			elif typeof(e) == TYPE_ARRAY and e.size() == 2:
				out.append([str(e[0]), str(e[1])])
			else:
				return null
	else:
		return null
	return out


func _fail(code: int, msg: String) -> int:
	printerr("path_guard move: " + msg)
	return code
