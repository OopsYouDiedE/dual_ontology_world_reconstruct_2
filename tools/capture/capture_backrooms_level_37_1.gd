extends SceneTree
## Verification & Screenshot Capture Script for Backrooms Level 37.1 — "The Sanguine Reservoir".
## Validates AcademyLevelAudit.validate_manifest() == ok, exports the Markdown design manifest to
## docs/design/manifests/backrooms_level_37_1.md, and renders 4 distinct 1280x720 PNG views to
## .runtime/backrooms_shots/level_37_1/.

const LEVEL_SCENE := "res://levels/backrooms/level_37_1/level_37_1.tscn"
const MANIFEST_OUT := "res://docs/design/manifests/backrooms_level_37_1.md"
const SHOTS_OUT := "res://.runtime/backrooms_shots/level_37_1"
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

func _initialize() -> void:
	run.call_deferred()

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _capture_view(level_node: Node, shot_name: String, eye: Vector3, target: Vector3, fov_deg: float, out_dir: String) -> void:
	level_node.call("set_camera_view", eye, target, fov_deg)
	await _wait_frames(2)
	var img := root.get_texture().get_image()
	if img == null:
		push_error("Failed to capture viewport image for: %s" % shot_name)
		return
	var out_path := out_dir.path_join(shot_name + ".png")
	var err := img.save_png(out_path)
	if err != OK:
		push_error("Failed to save PNG (%d): %s" % [err, out_path])
	else:
		print("SHOT_SAVED ", out_path, " size=", img.get_size())

func run() -> void:
	root.size = Vector2i(1280, 720)
	var out_dir := ProjectSettings.globalize_path(SHOTS_OUT)
	DirAccess.make_dir_recursive_absolute(out_dir)

	var packed := load(LEVEL_SCENE) as PackedScene
	if packed == null:
		push_error("Failed to load scene: %s" % LEVEL_SCENE)
		quit(1)
		return

	var level_node := packed.instantiate()
	root.add_child(level_node)
	current_scene = level_node

	# Software llvmpipe optimization: disable 4x MSAA & huge shadow atlas during headless/xvfb capture
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.positional_shadow_atlas_size = 512

	# 1. Verify audit_report.ok == true
	var report: Dictionary = level_node.get("audit_report")
	var ok := bool(report.get("ok", false))
	print("AUDIT_OK=", ok, " ERRORS=", report.get("errors", []), " COUNTS=", report.get("counts", {}))
	if not ok:
		push_error("Level 37.1 manifest audit FAILED: %s" % str(report.get("errors", [])))
		quit(2)
		return

	# 2. Export Markdown design manifest
	var manifest: Dictionary = level_node.get("level_manifest")
	var md := LevelAudit.export_markdown(manifest)
	var md_abs := ProjectSettings.globalize_path(MANIFEST_OUT)
	DirAccess.make_dir_recursive_absolute(md_abs.get_base_dir())
	var f := FileAccess.open(md_abs, FileAccess.WRITE)
	if f == null:
		push_error("Failed to write manifest Markdown: %s" % md_abs)
		quit(3)
		return
	f.store_string(md)
	f.close()
	print("MANIFEST_EXPORTED ", md_abs, " bytes=", md.length())

	# Hide HUD overlay for clean architectural screenshots
	var ui_layer := level_node.get("ui_layer") as CanvasLayer
	if ui_layer != null:
		ui_layer.visible = false

	# 3. Capture 4 distinct 1280x720 shots
	await _capture_view(
		level_node,
		"01_attenuation_threshold",
		Vector3(0.0, 1.70, -0.8),
		Vector3(0.0, 1.35, -18.5),
		68.0,
		out_dir
	)

	await _capture_view(
		level_node,
		"02_crimson_waterway_sprouts",
		Vector3(-1.35, 1.55, -19.2),
		Vector3(0.25, 0.72, -33.5),
		68.0,
		out_dir
	)

	await _capture_view(
		level_node,
		"03_sanguine_atrium_colonnade",
		Vector3(-4.6, 2.55, -39.6),
		Vector3(0.8, 1.65, -56.5),
		72.0,
		out_dir
	)

	await _capture_view(
		level_node,
		"04_chanting_steps_closeup",
		Vector3(-2.15, 1.65, -45.6),
		Vector3(0.20, 0.35, -53.2),
		64.0,
		out_dir
	)

	print("CAPTURE_LEVEL_37_1_DONE")
	quit(0)
