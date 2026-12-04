extends SceneTree
## Verification, physical walk test, manifest export, and 4-view screenshot capture
## for Backrooms Level 94 (Motion).

const LEVEL_SCENE := "res://levels/backrooms/level_94/level_94.tscn"
const MANIFEST_OUT := "res://docs/design/manifests/backrooms_level_94.md"
const SHOTS_DIR := "res://.runtime/backrooms_shots/level_94/"
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")


func _initialize() -> void:
	run.call_deferred()


func _wait_frames(count := 4) -> void:
	for _i in count:
		await process_frame


func _wait_physics(count := 4) -> void:
	for _i in count:
		await physics_frame


func _save_shot(filename: String) -> void:
	await _wait_frames(3)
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


func _count_descendants(node: Node) -> int:
	var total := 0
	for c in node.get_children():
		total += 1 + _count_descendants(c)
	return total


func run() -> void:
	root.size = Vector2i(1280, 720)
	root.msaa_3d = Viewport.MSAA_DISABLED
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
	await _wait_frames(4)
	await _wait_physics(4)

	# 1. Verify AcademyLevelAudit zero-error validation
	var report: Dictionary = lvl.audit_report
	if report.is_empty():
		report = LevelAudit.validate_manifest(lvl.level_manifest)
	print("AUDIT_OK: ", report.get("ok", false))
	print("AUDIT_ERRORS: ", report.get("errors", []))
	print("AUDIT_COUNTS: ", report.get("counts", {}))
	if not bool(report.get("ok", false)):
		push_error("Level 94 manifest audit FAILED!")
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

	# 3. Verify ProceduralHills generated multiple patches (>= 4)
	var hills := lvl.get_node_or_null("ProceduralHills")
	if hills == null:
		push_error("ProceduralHills node missing!")
		quit(4)
		return
	var generated_patches: Array = hills.call("get_generated_patches") if hills.has_method("get_generated_patches") else []
	var hills_summary: Dictionary = hills.call("get_layout_summary") if hills.has_method("get_layout_summary") else {}
	print("PROCEDURAL_HILLS_PATCHES: ", generated_patches.size(), " summary=", hills_summary)
	if generated_patches.size() < 4:
		push_error("ProceduralHills generated too few patches: %d < 4" % generated_patches.size())
		quit(5)
		return

	# Node statistics
	var arch_root := lvl.get_node_or_null("ArchRoot")
	var total_nodes := 1 + _count_descendants(lvl)
	var arch_direct := arch_root.get_child_count() if arch_root != null else 0
	var arch_total := _count_descendants(arch_root) if arch_root != null else 0
	var hills_total := _count_descendants(hills)
	print("NODE_STATS: total=", total_nodes, " arch_direct=", arch_direct, " arch_total=", arch_total, " hills_total=", hills_total)

	# 4. Real physical walk test with Visitor (CharacterBody3D)
	var visitor := lvl.get_node_or_null("Visitor") as CharacterBody3D
	if visitor == null:
		push_error("Visitor CharacterBody3D missing!")
		quit(6)
		return

	var cam: Camera3D = lvl.get_level_camera()
	print("VISITOR_CAMERA_OK: ", cam != null, " cam_path=", str(cam.get_path()) if cam != null else "null")
	if cam == null:
		push_error("Level 94 Visitor camera is null!")
		quit(6)
		return

	visitor.set_physics_process(false)
	await _wait_physics(6)
	# Settle onto town square floor
	var dt := 1.0 / 60.0
	for _s in 12:
		visitor.velocity = Vector3(0.0, 0.0 if visitor.is_on_floor() else visitor.velocity.y - 9.8 * dt, 0.0)
		visitor.move_and_slide()
		await physics_frame

	var start_pos: Vector3 = visitor.global_position
	for _step in 60:
		visitor.velocity.x = 0.0
		visitor.velocity.z = -3.2
		visitor.velocity.y = 0.0 if visitor.is_on_floor() else visitor.velocity.y - 9.8 * dt
		visitor.move_and_slide()
		await physics_frame

	var end_pos: Vector3 = visitor.global_position
	var horiz_disp := Vector2(end_pos.x - start_pos.x, end_pos.z - start_pos.z).length()
	var on_floor := visitor.is_on_floor()
	visitor.set_physics_process(true)
	print("WALK_TEST: start=", start_pos, " end=", end_pos, " horiz_disp=", snappedf(horiz_disp, 0.001), "m on_floor=", on_floor, " y=", snappedf(end_pos.y, 0.001))

	if horiz_disp <= 1.5 or not on_floor or end_pos.y <= -0.5:
		push_error("Physical walk test FAILED! horiz_disp=%f on_floor=%s y=%f" % [horiz_disp, str(on_floor), end_pos.y])
		quit(7)
		return
	print("WALK_TEST_PASSED: true")

	# Hide UI / inspector for clean visual captures
	if lvl.has_method("set_blueprint_inspector_visible"):
		lvl.set_blueprint_inspector_visible(false)
	if lvl.get("ui_layer") != null:
		lvl.ui_layer.visible = false

	# 5. Shot 1: 1930s Stop-Motion Town Square (Grainy Filter ON + High Floating Castle Silhouette Backdrop)
	lvl.set_time_of_day("day")
	lvl.set_camera_view(Vector3(3.4, 3.2, 10.6), Vector3(-0.6, 5.4, -18.0), 66.0)
	print("VINTAGE_FILTER_SHOT_1: ", lvl.is_vintage_filter_enabled())
	await _save_shot("01_town_square.png")

	# 6. Shot 2: Infinite Grass Hills — Open-Air Single Wall, Water Tower & Towering Transparent Mountain + Floating Castle
	lvl.set_camera_view(Vector3(-2.6, 3.6, -12.8), Vector3(0.4, 9.2, -52.0), 68.0)
	print("VINTAGE_FILTER_SHOT_2: ", lvl.is_vintage_filter_enabled())
	await _save_shot("02_grass_hills_wall.png")

	# 7. Shot 3: Transparent Castle Fun-House Studio Interior (Grainy Filter Auto-OFF — Bright Crisp Contrast)
	var ci: Vector3 = lvl.CASTLE_ORIGIN
	lvl.set_camera_view(ci + Vector3(0.2, 2.8, 9.2), ci + Vector3(0.0, 1.8, -8.5), 68.0)
	print("VINTAGE_FILTER_SHOT_3: ", lvl.is_vintage_filter_enabled())
	await _save_shot("03_transparent_castle.png")

	# 8. Shot 4: Procedural Hills & Full Level 94 Modular Overview (Town + Grass Hills + Elevated Transparent Mountain Castle)
	lvl.set_camera_view(Vector3(42.0, 40.0, 28.0), Vector3(12.0, 5.5, -36.0), 58.0)
	print("VINTAGE_FILTER_SHOT_4: ", lvl.is_vintage_filter_enabled())
	await _save_shot("04_procedural_hills_overview.png")

	print("CAPTURE_COMPLETE")
	quit(0)
