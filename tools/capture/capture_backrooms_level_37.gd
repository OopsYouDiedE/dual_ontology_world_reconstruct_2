extends SceneTree
## Validation, manifest export, and multi-angle 1280x720 PNG capture for Backrooms Level 37 (Sublimity).
## Usage:
##   env LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" \
##     --rendering-driver opengl3 --rendering-method gl_compatibility --audio-driver Dummy \
##     --path /tmp/repo -s res://tools/capture/capture_backrooms_level_37.gd

const LevelScene := preload("res://levels/backrooms/level_37/level_37.tscn")
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

var _out_dir := ""
var _manifest_path := ""


func _initialize() -> void:
	var repo_root := ProjectSettings.globalize_path("res://")
	_out_dir = repo_root.path_join(".runtime/backrooms_shots/level_37")
	_manifest_path = repo_root.path_join("docs/design/manifests/backrooms_level_37.md")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DirAccess.make_dir_recursive_absolute(_manifest_path.get_base_dir())
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _capture_view(cam: Camera3D, eye: Vector3, target: Vector3, fov: float, filename: String) -> void:
	cam.fov = fov
	cam.look_at_from_position(eye, target, Vector3.UP)
	cam.current = true
	await _frames(2)
	print("BEFORE_POST_DRAW ", filename)
	await RenderingServer.frame_post_draw
	print("AFTER_POST_DRAW ", filename)
	var img := root.get_texture().get_image()
	var full_path := _out_dir.path_join(filename)
	var err := img.save_png(full_path)
	print("SHOT %s (%dx%d, err=%d)" % [full_path, img.get_width(), img.get_height(), err])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.msaa_3d = Viewport.MSAA_DISABLED
	print("LEVEL37_CAPTURE_START")
	var lvl: Node = LevelScene.instantiate()
	root.add_child(lvl)
	print("AFTER_ADD_CHILD audit_ok=", lvl.audit_report.get("ok", false))
	root.msaa_3d = Viewport.MSAA_DISABLED
	await _frames(1)
	print("AFTER_FIRST_FRAME")

	# 1. Verify AcademyLevelAudit.validate_manifest() == ok
	var report: Dictionary = lvl.audit_report
	print("AUDIT_OK=%s ERRORS=%s COUNTS=%s" % [
		str(report.get("ok", false)),
		str(report.get("errors", [])),
		str(report.get("counts", {})),
	])
	if not bool(report.get("ok", false)):
		push_error("Level 37 manifest audit failed!")
		quit(1)
		return

	# 2. Export manifest Markdown
	var md := LevelAudit.export_markdown(lvl.level_manifest)
	var f := FileAccess.open(_manifest_path, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open manifest export path: %s" % _manifest_path)
		quit(2)
		return
	f.store_string(md)
	f.close()
	print("MANIFEST_EXPORTED %s (%d bytes)" % [_manifest_path, md.length()])

	# Hide HUD overlays during pure architectural beauty shots
	root.msaa_3d = Viewport.MSAA_DISABLED
	if is_instance_valid(lvl.ui_layer):
		lvl.ui_layer.visible = false

	var cam: Camera3D = lvl.get_level_camera()
	if cam == null:
		push_error("Level 37 camera is null!")
		quit(3)
		return

	# Shot 1: Main Arched Pool Hall panorama (arched colonnades, knee-deep turquoise pool, submerged steps, skylight reflection)
	await _capture_view(
		cam,
		Vector3(-4.6, 2.35, 1.3),
		Vector3(0.6, 1.35, -14.5),
		68.0,
		"01_main_arched_pool_hall.png"
	)

	# Shot 2: Skylight Atrium & Deep Plunge (towering 3x3 skylight daylight, deep turquoise basin, submerged grand stairs, tall columns)
	await _capture_view(
		cam,
		Vector3(-5.2, 2.9, -17.2),
		Vector3(0.4, 1.9, -27.5),
		74.0,
		"02_skylight_atrium_deep_plunge.png"
	)

	# Shot 3: Nonsensical Corridors, Dead-End Stairs, Tile Chute & Dark Corridor transition
	await _capture_view(
		cam,
		Vector3(14.1, 2.05, -12.4),
		Vector3(19.8, 1.25, -9.8),
		72.0,
		"03_maze_canals_dead_end_stairs.png"
	)

	# Shot 4: Submerged Dead-End Stairs & Dark Corridor Echo Mouth (liminal contrast into the unlit eastern passage)
	await _capture_view(
		cam,
		Vector3(18.6, 1.85, -16.4),
		Vector3(28.5, 1.35, -16.5),
		68.0,
		"04_dark_corridor_transition.png"
	)

	print("CAPTURE_LEVEL_37_DONE")
	quit(0)
