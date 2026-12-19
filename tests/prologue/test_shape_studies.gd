extends SceneTree
## Pass a page directory after --pages= to exercise the entire offline export.
var seen := {}
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func inspect_page(path: String, edit: bool) -> void:
	var scene := load(path) as PackedScene
	if not scene:
		check(false, path)
		return
	var page := scene.instantiate() as LevelStructure3D
	root.add_child(page)
	for piece in page.get_children():
		var key := str(piece.get_meta("source_id"))
		check(not seen.has(key), key)
		seen[key] = true
		check(piece is StructurePiece3D and piece.plan_outline().size() == 4 and piece.plan_handles().size() == 2, key)
		var visual: MeshInstance3D = piece._preview
		var box := visual.transform * visual.get_aabb()
		check(box.size.is_finite() and box.has_volume(), key)
		if piece.get_meta("design_status") == "proxy":
			check(box.size.is_equal_approx(Vector3(piece.width, piece.height, piece.depth)), key)
	if edit:
		var probe = page.get_child(0)
		probe.set_plan_handle(&"move",Vector2(4, 7))
		probe.set_plan_handle(&"size",Vector2(5, 9))
		probe.rebuild()
		var packed := PackedScene.new()
		check(packed.pack(page) == OK, "pack")
		var copy := packed.instantiate()
		root.add_child(copy)
		var restored = copy.get_child(0)
		check(restored.position == Vector3(4,0,7) and restored.width == 2 and restored.depth == 4, "move/resize")
		check(restored.get_meta("source_id") == probe.get_meta("source_id") and restored.get_child_count() == 1, "preview rebuilt once")
		copy.free()
	page.free()

func _run() -> void:
	inspect_page("res://levels/prologue_imperial_tower/ShapeStudies.tscn", true)
	check(seen.size() == 12, "showcase")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pages="):
			seen.clear()
			var folder := arg.trim_prefix("--pages=")
			for file in DirAccess.get_files_at(folder):
				if file.ends_with(".tscn"):
					inspect_page(folder.path_join(file), false)
			check(seen.size() == 28936, "catalog coverage")
	print("Shape studies: ", seen.size(), " unique IDs")
	quit(1 if failed else 0)
