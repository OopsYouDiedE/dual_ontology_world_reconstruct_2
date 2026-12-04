extends SceneTree
## Headless/Xvfb screenshot & manifest audit verification for Backrooms Level 94 ("Motion").
## Exports docs/design/manifests/backrooms_level_94.md and saves 4x 1280x720 PNG views to
## .runtime/backrooms_shots/level_94/.

const LEVEL_SCENE := "res://levels/backrooms/level_94/level_94.tscn"
const MANIFEST_OUT := "res://docs/design/manifests/backrooms_level_94.md"
const SHOT_OUT := "res://.runtime/backrooms_shots/level_94/"
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

func _initialize() -> void:
	run.call_deferred()

func _wait_frames(count := 2) -> void:
	for _i in count:
		await process_frame

func _save_shot(filename: String) -> void:
	await _wait_frames(2)
	var img := root.get_texture().get_image()
	if img == null:
		push_error("Failed to capture viewport image for: %s" % filename)
		return
	var full_path := ProjectSettings.globalize_path(SHOT_OUT + filename)
	var err := img.save_png(full_path)
	print("[L94 Capture] saved %s (%dx%d) err=%d" % [full_path, img.get_width(), img.get_height(), err])

func run() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_OUT))

	var packed := load(LEVEL_SCENE) as PackedScene
	if packed == null:
		push_error("Failed to load scene: %s" % LEVEL_SCENE)
		quit(1)
		return

	var level := packed.instantiate()
	root.add_child(level)
	current_scene = level
	await _wait_frames(2)

	# 1. Verify manifest audit == PASS (zero errors)
	var audit: Dictionary = level.audit_report
	print("[L94 Audit] ok=%s errors=%s counts=%s" % [str(audit.get("ok", false)), str(audit.get("errors", [])), str(audit.get("counts", {}))])
	if not bool(audit.get("ok", false)):
		push_error("Level 94 manifest audit FAILED!")
		quit(2)
		return

	# 2. Export human-readable Markdown design manifest
	var md := LevelAudit.export_markdown(level.level_manifest)
	var md_path := ProjectSettings.globalize_path(MANIFEST_OUT)
	DirAccess.make_dir_recursive_absolute(md_path.get_base_dir())
	var f := FileAccess.open(md_path, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open manifest path for writing: %s" % md_path)
		quit(3)
		return
	f.store_string(md)
	f.close()
	print("[L94 Manifest] exported %s (%d bytes)" % [md_path, md.length()])

	# Hide HUD overlays for clean architectural beauty shots
	if is_instance_valid(level.ui_layer):
		level.ui_layer.visible = false

	# Shot 1: Daytime 1930s Stop-Motion Town, Almond Water Fountain, Milk Van, Siren Poles & Floating Castle backdrop
	level.set_time_of_day("day")
	level.set_camera_view(Vector3(1.5, 5.0, 22.0), Vector3(-0.5, 9.5, -18.0), 64.0)
	await _save_shot("01_day_stop_motion_town.png")

	# Shot 2: Infinite Grass Hills — Open-Air Single-Wall Furniture Set + Water Tower gazing up at Castle of Transparent Mountain
	level.set_time_of_day("day")
	level.set_camera_view(Vector3(17.5, 8.2, -26.5), Vector3(-2.5, 19.5, -66.0), 66.0)
	await _save_shot("02_hills_water_tower_castle.png")

	# Shot 3: Nighttime Silence — Unobstructed Plaza View of Crimson/Cobalt Siren Beacons, Fountain & Stop-Motion Animations
	level.set_time_of_day("night")
	level.set_camera_view(Vector3(8.5, 3.6, 11.2), Vector3(-2.5, 2.6, -5.5), 60.0)
	await _save_shot("03_night_siren_danger.png")

	# Shot 4: Castle of Transparent Mountain Interior — Fun-House Ball Pit, Animation Studio Miniature Replica, Robo-Men & Animated King's Throne Gate
	var ci: Vector3 = level.CASTLE_INTERIOR_ORIGIN
	level.set_time_of_day("castle_interior")
	level.set_camera_view(ci + Vector3(0.4, 3.2, 8.8), ci + Vector3(-0.2, 2.2, -7.5), 62.0)
	await _save_shot("04_castle_studio_throne.png")

	print("[L94 Capture] ALL 4 SHOTS COMPLETED SUCCESSFULLY.")
	quit(0)
