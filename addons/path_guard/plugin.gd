@tool
extends EditorPlugin
## path_guard editor side: after a drag-and-drop move or rename in the FileSystem dock, Godot
## has moved the files and updated native dependencies. Wait for the editor's scan/import
## before patching remaining paths. Collect the dock's files_moved / folder_moved signals,
## moves leftover model extraction products, rewrites every remaining reference with
## PathRewriter (already-moved mode) and rescans the file system.

const Rewriter := preload("PathRewriter.gd")
const Planner := preload("MovePlanner.gd")

var _pending: Array = []
var _flush_queued := false
var _dock: FileSystemDock


func _enter_tree() -> void:
	_dock = EditorInterface.get_file_system_dock()
	if _dock == null:
		return
	_dock.files_moved.connect(_on_files_moved)
	_dock.folder_moved.connect(_on_folder_moved)


func _exit_tree() -> void:
	if _dock != null and is_instance_valid(_dock):
		if _dock.files_moved.is_connected(_on_files_moved):
			_dock.files_moved.disconnect(_on_files_moved)
		if _dock.folder_moved.is_connected(_on_folder_moved):
			_dock.folder_moved.disconnect(_on_folder_moved)
	_dock = null


func _on_files_moved(old_file: String, new_file: String) -> void:
	_queue(old_file, new_file, false)


func _on_folder_moved(old_folder: String, new_folder: String) -> void:
	_queue(old_folder, new_folder, true)


## One drag can emit many signals (every file of a folder, multi-selection): batch them.
func _queue(old_path: String, new_path: String, is_dir: bool) -> void:
	_pending.append([old_path, new_path, is_dir])
	if not _flush_queued:
		_flush_queued = true
		get_tree().create_timer(0.25).timeout.connect(_flush)


func _flush() -> void:
	if not is_inside_tree():
		return
	var fs := EditorInterface.get_resource_filesystem()
	if fs.is_scanning() or fs.is_importing():
		get_tree().create_timer(0.25).timeout.connect(_flush)
		return
	_flush_queued = false
	var batch := _pending.duplicate()
	_pending.clear()
	var root := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var report := handle_moves(root, batch)
	if int(report.files) > 0 or not report.warnings.is_empty():
		print("path_guard: rewrote %d reference(s) in %d file(s) after %d move(s)" % [report.changes, report.files, batch.size()])
	for w in report.warnings:
		push_warning("path_guard: " + w)
	if report.files > 0 or report.products > 0:
		fs.scan()


## Shared with the tests: `moves` = [[old, new, is_dir], ...] already performed on disk.
## Returns {files, changes, products, warnings}.
static func handle_moves(root: String, moves: Array) -> Dictionary:
	var file_moves := {}
	var dir_moves: Array = []
	for m in moves:
		var o := Rewriter.normalize(str(m[0]))
		var n := Rewriter.normalize(str(m[1]))
		if o == n or o == Rewriter.INVALID or n == Rewriter.INVALID:
			continue
		if bool(m[2]):
			dir_moves.append({"from": o, "to": n})
		else:
			file_moves[o] = n
	var warnings: PackedStringArray = []
	# Godot moved .import / .uid itself; record them so references to sidecars resolve too.
	for o in file_moves.keys():
		for s in Planner.SIDECARS:
			if FileAccess.file_exists(Rewriter.abs_path(root, file_moves[o] + s)):
				file_moves[o + s] = file_moves[o] + s
	# Textures Godot extracted from a moved model are still in the old folder: move them along.
	var products := 0
	for o in file_moves.keys():
		var ext := str(o).get_extension().to_lower()
		if not ext in ["glb", "gltf"]:
			continue
		var n: String = file_moves[o]
		var old_dir_products := _products_left_behind(root, o, n)
		for p in old_dir_products:
			var pdst := Planner._product_destination(o, n, p)
			if pdst.is_empty() or FileAccess.file_exists(Rewriter.abs_path(root, pdst)):
				continue
			var extra := {p: pdst}
			for s in Planner.SIDECARS:
				if FileAccess.file_exists(Rewriter.abs_path(root, p + s)):
					extra[p + s] = pdst + s
			var conflicts: PackedStringArray = []
			Planner._check_conflicts(root, extra, conflicts)
			if not conflicts.is_empty():
				warnings.append_array(conflicts)
				continue
			var ex := Planner.execute(root, extra, true)
			if ex.ok:
				products += 1
				file_moves.merge(extra)
			else:
				warnings.append_array(ex.errors)
	var map := Rewriter.make_map(file_moves, dir_moves, true)
	var plan := Rewriter.plan(root, map)
	warnings.append_array(plan.warnings)
	warnings.append_array(Rewriter.apply(root, plan))
	var changes := 0
	for e in plan.edits:
		changes += e.changes.size()
	return {"files": plan.edits.size(), "changes": changes, "products": products, "warnings": warnings}


## Extraction products of the model now at `new_model` that still sit next to its old location.
static func _products_left_behind(root: String, old_model: String, new_model: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var old_dir := Rewriter.parent_dir(old_model)
	var base := old_model.get_file().get_basename()
	for name in Planner.embedded_image_names(Rewriter.abs_path(root, new_model)):
		for ext in Planner.IMAGE_EXTS:
			var p := Rewriter.join(old_dir, "%s_%s.%s" % [base, name, ext])
			if FileAccess.file_exists(Rewriter.abs_path(root, p)) and not p in out:
				out.append(p)
	return out
