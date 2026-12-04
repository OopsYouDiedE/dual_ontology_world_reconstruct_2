extends SceneTree
## Verification, manifest export, and multi-camera screenshot capture for Backrooms Level 0.
## Run via:
##   env LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" \
##     --rendering-driver opengl3 --rendering-method gl_compatibility --audio-driver Dummy \
##     --path /tmp/repo -s res://tools/capture/capture_backrooms_level_0.gd

const LEVEL_SCENE := "res://levels/backrooms/level_0/level_0.tscn"
const MANIFEST_OUT := "res://docs/design/manifests/backrooms_level_0.md"
const SHOTS_DIR := "res://.runtime/backrooms_shots/level_0/"
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

func _initialize() -> void:
	run.call_deferred()

func _wait_frames(count := 4) -> void:
	for _i in count:
		await process_frame

func _save_shot(filename: String) -> void:
	await _wait_frames(2)
	var img := root.get_texture().get_image()
	if img == null:
		push_error("Failed to capture viewport image for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path(SHOTS_DIR + filename)
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("Failed to save PNG %s (err=%d)" % [abs_path, err])
		return
	print("SAVED_SHOT: ", filename, " size=", img.get_size())

func run() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOTS_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/design/manifests/"))

	var packed := load(LEVEL_SCENE) as PackedScene
	if packed == null:
		push_error("Cannot load scene: %s" % LEVEL_SCENE)
		quit(1)
		return

	var lvl := packed.instantiate()
	root.add_child(lvl)
	current_scene = lvl
	await _wait_frames(2)

	# 1. Verify AcademyLevelAudit zero-error validation
	var report: Dictionary = lvl.audit_report
	print("AUDIT_OK: ", report.get("ok", false))
	print("AUDIT_ERRORS: ", report.get("errors", []))
	print("AUDIT_COUNTS: ", report.get("counts", {}))
	if not bool(report.get("ok", false)):
		push_error("Level 0 manifest audit FAILED!")
		quit(2)
		return

	# 2. Export Markdown design manifest
	var md := LevelAudit.export_markdown(lvl.level_manifest)
	var abs_md := ProjectSettings.globalize_path(MANIFEST_OUT)
	var f := FileAccess.open(abs_md, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write manifest markdown: %s" % abs_md)
		quit(3)
		return
	f.store_string(md)
	f.close()
	print("EXPORTED_MANIFEST: ", abs_md, " bytes=", md.length())

	# 3. Shot 1: Main Threshold Hall perspective (offset yellow partitions, pillar grid, damp carpet, fluorescents)
	lvl.set_blueprint_inspector_visible(false)
	lvl.set_ceiling_visible(true)
	lvl.set_camera_view(Vector3(2.8, 1.58, 6.2), Vector3(-1.4, 1.38, -8.2), 68.0)
	await _save_shot("01_main_hall_perspective.png")

	# 4. Shot 2: West Corridor Maze + Ballast Panel + Red Rooms Fringe glow ahead
	lvl.set_camera_view(Vector3(-11.2, 1.56, -2.0), Vector3(-11.8, 1.38, -16.8), 66.0)
	await _save_shot("02_corridor_maze_fluorescent.png")

	# 5. Shot 3: Manila Room detail (desk, notes, banker lamp, chalkboard, bookshelf & peeling wall crack)
	lvl.set_camera_view(Vector3(6.1, 1.52, -13.2), Vector3(9.4, 1.15, -17.4), 64.0)
	await _save_shot("03_manila_room_detail.png")

	# 6. Shot 4: F2 Blueprint Inspector + 3D AI Route Gizmos overview
	lvl.set_blueprint_inspector_visible(true)
	lvl.set_camera_view(Vector3(4.2, 2.35, 7.6), Vector3(-3.8, 1.0, -9.0), 72.0)
	await _save_shot("04_blueprint_inspector_overview.png")

	print("CAPTURE_COMPLETE")
	quit(0)
