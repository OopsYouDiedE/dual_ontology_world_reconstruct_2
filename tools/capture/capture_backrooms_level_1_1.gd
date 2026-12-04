extends SceneTree
## Headless audit, manifest export, and 5-Sector visual capture for Backrooms Level 1.1.
## Verifies AcademyLevelAudit.validate_manifest() == ok, exports Markdown manifest to
## docs/design/manifests/backrooms_level_1_1.md, and renders 5 1280x720 PNGs to
## .runtime/backrooms_shots/level_1_1/.

const LevelScene := preload("res://levels/backrooms/level_1_1/level_1_1.tscn")
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

var _level: Node3D
var _shot_dir := ""
var _manifest_path := ""

func _initialize() -> void:
	var repo_root := ProjectSettings.globalize_path("res://")
	_shot_dir = repo_root.path_join(".runtime/backrooms_shots/level_1_1")
	_manifest_path = repo_root.path_join("docs/design/manifests/backrooms_level_1_1.md")
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	DirAccess.make_dir_recursive_absolute(_manifest_path.get_base_dir())
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _capture(filename: String, cam_pos: Vector3, look_target: Vector3, fov_deg := 68.0) -> void:
	_level.set_view_pose(cam_pos, look_target, fov_deg)
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var full_path := _shot_dir.path_join(filename)
	var err := img.save_png(full_path)
	print("CAPTURE [%s] err=%d size=%dx%d" % [full_path, err, img.get_width(), img.get_height()])

func _run() -> void:
	root.size = Vector2i(1280, 720)
	_level = LevelScene.instantiate()
	print("STEP_0_ADDING_LEVEL")
	root.add_child(_level)
	print("STEP_1_READY")
	await _frames(2)
	print("STEP_2_AFTER_FRAMES")

	# 1. Verify audit_report.ok == true
	var audit: Dictionary = _level.audit_report
	print("AUDIT_OK=", audit.get("ok", false), " ERRORS=", audit.get("errors", []), " COUNTS=", audit.get("counts", {}))
	if not bool(audit.get("ok", false)):
		push_error("Level 1.1 manifest audit FAILED: " + str(audit.get("errors", [])))
		quit(1)
		return

	# 2. Export Markdown design manifest
	var md := LevelAudit.export_markdown(_level.level_manifest)
	var f := FileAccess.open(_manifest_path, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open manifest path for writing: " + _manifest_path)
		quit(2)
		return
	f.store_string(md)
	f.close()
	print("MANIFEST_EXPORTED=", _manifest_path, " bytes=", md.length())

	# Hide HUD overlay so architectural sector views are unobstructed
	if is_instance_valid(_level.ui_layer):
		_level.ui_layer.visible = false

	# 3. Capture all 5 Sectors (1280x720)
	# Sector 1: Blue-tile & white-cinder stable corridor + Outpost 1 trading post alcove
	await _capture("01_sector1_outpost1.png", Vector3(-0.55, 1.68, -28.0), Vector3(2.2, 1.45, -39.5), 70.0)
	# Sector 2: Mildly glitched tilted floor, blocking metal pipes/ducts, graffiti & noclip rift
	await _capture("02_sector2_glitch_pipes.png", Vector3(-0.35, 1.62, -162.5), Vector3(0.2, 1.28, -179.0), 70.0)
	# Sector 3: 6m tall dark high-pressure corridor, inexplicable lit patches & M.E.G. blockade sign
	await _capture("03_sector3_dark_meg_blockade.png", Vector3(0.0, 1.72, -333.0), Vector3(0.0, 1.85, -342.0), 68.0)
	# Sector 4: Stark black-and-white undulating corridor, missing floor void & floating debris
	await _capture("04_sector4_bw_void_wave.png", Vector3(0.2, 1.95, -377.0), Vector3(0.0, 0.15, -398.0), 75.0)
	# Sector 5: Unconfirmed Sector 5 ("The Uncompiled Seam") wireframe, mirror slabs, S1 echo & blank doorframe
	await _capture("05_sector5_uncompiled_seam.png", Vector3(0.0, 1.85, -477.0), Vector3(0.0, 2.35, -495.0), 72.0)

	print("CAPTURE_ALL_DONE")
	quit(0)
