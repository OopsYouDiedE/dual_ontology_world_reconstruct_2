extends SceneTree
## Verification & Screenshot Capture Script for Backrooms Level 1.5 — "Inverted" (反转地).
## Validates AcademyLevelAudit.validate_manifest(), exports docs/design/manifests/backrooms_level_1_5.md,
## and renders 4 distinct 1280x720 PNG viewpoints to .runtime/backrooms_shots/level_1_5/.

const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")
const SCENE_PATH := "res://levels/backrooms/level_1_5/level_1_5.tscn"
const MANIFEST_MD_PATH := "res://docs/design/manifests/backrooms_level_1_5.md"
const SHOT_DIR := "res://.runtime/backrooms_shots/level_1_5/"

func _initialize() -> void:
	run.call_deferred()

func _wait_frames(count := 4) -> void:
	for _i in count:
		await process_frame

func _capture_png(filename: String) -> void:
	await _wait_frames(2)
	var img := root.get_texture().get_image()
	if img == null:
		push_error("capture_backrooms_level_1_5: failed to read viewport image for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path(SHOT_DIR + filename)
	var err := img.save_png(abs_path)
	print("[SHOT] %s -> %s (size=%s, err=%d)" % [filename, abs_path, str(img.get_size()), err])

func run() -> void:
	root.size = Vector2i(1280, 720)
	var abs_shot_dir := ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_shot_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/design/manifests/"))

	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Failed to load scene: " + SCENE_PATH)
		quit(1)
		return

	var level := packed.instantiate()
	root.add_child(level)
	current_scene = level
	await _wait_frames(3)

	# 1. Verify AcademyLevelAudit
	var report: Dictionary = level.audit_report
	print("[AUDIT] level_id=%s ok=%s errors=%s counts=%s" % [
		str(level.level_manifest.get("level_id", "")),
		str(report.get("ok", false)),
		str(report.get("errors", [])),
		str(report.get("counts", {})),
	])
	if not bool(report.get("ok", false)):
		push_error("Manifest audit FAILED: " + str(report.get("errors", [])))
		quit(2)
		return

	# 2. Export Design Manifest Markdown
	var md_text := LevelAudit.export_markdown(level.level_manifest)
	var abs_md := ProjectSettings.globalize_path(MANIFEST_MD_PATH)
	var f := FileAccess.open(abs_md, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open manifest output path: " + abs_md)
		quit(3)
		return
	f.store_string(md_text)
	f.close()
	print("[MANIFEST] Exported -> %s (%d bytes)" % [abs_md, md_text.length()])

	# Hide HUD overlay for clean architectural screenshots
	if is_instance_valid(level.ui_layer):
		level.ui_layer.visible = false
	level.set_blueprint_inspector_visible(false)

	# Shot 1: Inverted Black-and-White Entry Corridor + Black Darkness-Radiating Fluorescent Tubes + Upside-Down Doors
	level.set_camera_view(Vector3(0.0, 1.62, 0.8), Vector3(0.0, 1.95, -13.0), 0.0)
	await _capture_png("01_inverted_corridor_black_lights.png")

	# Shot 2: Upside-Down Monochrome Living Room (Ceiling-Mounted Dining Table, Chairs, Bookshelf, Floor Lamp vs Upright Log 3 Desk)
	level.set_camera_view(Vector3(-4.1, 1.48, -15.4), Vector3(0.9, 2.75, -22.2), 2.5)
	await _capture_png("02_upside_down_house_room.png")

	# Shot 3: Monochromatic Domestic Hallway Perspective toward the Towering Upside-Down Pitch-Black Core Door
	level.set_camera_view(Vector3(0.0, 1.56, -29.2), Vector3(0.0, 1.85, -43.3), 0.0)
	await _capture_png("03_core_door_perspective.png")

	# Shot 4: Close Dramatic Perspective of the Core Door, High Inverted Handle & Log 7
	level.set_camera_view(Vector3(0.55, 1.48, -38.4), Vector3(-0.15, 2.05, -43.3), -1.5)
	await _capture_png("04_core_door_closeup_log7.png")

	print("[DONE] Level 1.5 audit & 4 screenshots completed successfully.")
	quit(0)
