extends SceneTree
## path_guard check: fails when any res:// literal, Markdown/HTML link, relative preload,
## root-relative path or Python repo-root depth in the repository points at nothing.
##
##   godot --headless --path . --script res://addons/path_guard/check.gd [-- options]
##     --root <dir>        scan another tree (default: this project)
##     --known <file>      known-missing list (default: addons/path_guard/known_missing.txt)
##     --no-known          report known-missing targets as failures too
##     --write-known       rewrite the known-missing list from the current findings
##     --quiet             print only failures
##
## Exit code 0 = clean, 1 = missing references (listed as file:line), 2 = bad arguments.

const Rewriter := preload("PathRewriter.gd")
const DEFAULT_KNOWN := "addons/path_guard/known_missing.txt"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var root := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var known := ""
	var use_known := true
	var write_known := false
	var quiet := false
	var i := 0
	while i < args.size():
		match args[i]:
			"--root":
				i += 1
				root = args[i].replace("\\", "/").trim_suffix("/") if i < args.size() else ""
			"--known":
				i += 1
				known = args[i] if i < args.size() else ""
			"--no-known":
				use_known = false
			"--write-known":
				write_known = true
			"--quiet":
				quiet = true
			"--check":
				pass
			_:
				printerr("path_guard check: unknown argument '%s'" % args[i])
				quit(2)
				return
		i += 1
	if root.is_empty() or not DirAccess.dir_exists_absolute(root):
		printerr("path_guard check: root '%s' does not exist" % root)
		quit(2)
		return
	if known.is_empty():
		known = root.path_join(DEFAULT_KNOWN)
	elif known.is_relative_path():
		known = root.path_join(known)
	var t0 := Time.get_ticks_msec()
	var allow := Rewriter.load_known_missing(known) if use_known and not write_known else PackedStringArray()
	var skip: PackedStringArray = []
	if known.begins_with(root + "/"):
		skip.append(known.substr(root.length() + 1))
	var report := Rewriter.check(root, allow, skip)
	var missing: Array = report.missing
	if write_known:
		var targets := {}
		for m in missing:
			if m.kind != "py_root_depth":
				targets[str(m.path)] = str(m.file)
		var keys := targets.keys()
		keys.sort()
		var lines: PackedStringArray = ["# path_guard known-missing targets: references to these paths are reported but do not fail",
			"# check.gd. Remove a line once its stale references are fixed; moves rewrite these paths too."]
		for k in keys:
			lines.append("%s  # first seen %s" % [k, targets[k]])
		var f := FileAccess.open(known, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
		print("path_guard check: wrote %d known-missing targets to %s" % [keys.size(), known])
		missing = missing.filter(func(m): return m.kind == "py_root_depth")
	if not missing.is_empty():
		print(Rewriter.format_missing(missing))
	if not quiet and not report.allowed.is_empty():
		print("path_guard check: %d reference(s) to %s known-missing target(s) allowed" % [report.allowed.size(), allow.size()])
	if not quiet or not missing.is_empty():
		print("PATH_GUARD_CHECK %s missing=%d allowed=%d scanned=%d (%d ms)" % ["FAIL" if missing.size() > 0 else "PASS",
			missing.size(), report.allowed.size(), int(report.scanned), Time.get_ticks_msec() - t0])
	Rewriter.clear_cache()
	quit(1 if missing.size() > 0 else 0)
