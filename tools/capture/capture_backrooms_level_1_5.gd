extends SceneTree
## Headless audit, manifest export, procedural mirror wing verification, physical walk test,
## and 4-viewpoint visual capture for Backrooms Level 1.5 — "Inverted" (反转地).
##
## Verifies:
##   1. AcademyLevelAudit.validate_manifest() == ok (0 errors) & exports Markdown manifest
##   2. ProceduralMirrorWing generated >= 4 modular room nodes
##   3. Real physical walk test on Visitor (CharacterBody3D) for 60 physics frames
##      (horiz_disp > 1.5m, is_on_floor == true, global_position.y > -0.5)
##   4. Renders 4 1280x720 PNGs to .runtime/backrooms_shots/level_1_5/

const LEVEL_SCENE_PATH := "res://levels/backrooms/level_1_5/level_1_5.tscn"
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

var _level: Node3D
var _shot_dir := ""
var _manifest_path := ""


func _initialize() -> void:
	var repo_root := ProjectSettings.globalize_path("res://")
	_shot_dir = repo_root.path_join(".runtime/backrooms_shots/level_1_5")
	_manifest_path = repo_root.path_join("docs/design/manifests/backrooms_level_1_5.md")
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	DirAccess.make_dir_recursive_absolute(_manifest_path.get_base_dir())
	_run.call_deferred()


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


func _wait_physics(n: int) -> void:
	for _i in n:
		await physics_frame


func _count_descendants(node: Node) -> int:
	var total := 0
	for c in node.get_children():
		total += 1 + _count_descendants(c)
	return total


func _capture(filename: String, cam_pos: Vector3, look_target: Vector3, roll_deg := 0.0, fov_deg := 68.0) -> void:
	_level.call("set_camera_view", cam_pos, look_target, roll_deg, fov_deg)
	await _wait_frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null:
		push_error("Failed to capture viewport image for %s" % filename)
		return
	var full_path := _shot_dir.path_join(filename)
	var err := img.save_png(full_path)
	print("CAPTURE [%s] err=%d size=%dx%d" % [filename, err, img.get_width(), img.get_height()])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var packed := load(LEVEL_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Cannot load scene: %s" % LEVEL_SCENE_PATH)
		quit(1)
		return

	_level = packed.instantiate() as Node3D
	if _level == null:
		push_error("Failed to instantiate Level 1.5 scene")
		quit(1)
		return

	root.add_child(_level)
	current_scene = _level
	await _wait_frames(4)
	await _wait_physics(4)

	# 1. Verify audit_report.ok == true (0 errors)
	var audit: Dictionary = _level.get("audit_report")
	var manifest: Dictionary = _level.get("level_manifest")
	var direct_audit: Dictionary = LevelAudit.validate_manifest(manifest)
	print("AUDIT_OK=", audit.get("ok", false), " DIRECT_OK=", direct_audit.get("ok", false))
	print("AUDIT_ERRORS=", audit.get("errors", []))
	print("AUDIT_COUNTS=", audit.get("counts", {}))
	if not bool(audit.get("ok", false)) or not bool(direct_audit.get("ok", false)):
		push_error("Level 1.5 manifest audit FAILED: " + str(audit.get("errors", [])))
		quit(2)
		return

	# 2. Export Markdown design manifest
	var md := LevelAudit.export_markdown(manifest)
	var f := FileAccess.open(_manifest_path, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open manifest path for writing: " + _manifest_path)
		quit(3)
		return
	f.store_string(md)
	f.close()
	print("MANIFEST_EXPORTED=", _manifest_path, " bytes=", md.length())

	# 3. Verify ProceduralMirrorWing generated >= 4 room nodes
	var mirrors := _level.get_node_or_null("ProceduralMirrorWing")
	if mirrors == null:
		push_error("ProceduralMirrorWing node missing!")
		quit(4)
		return
	var generated_rooms: Array = mirrors.call("get_generated_rooms") if mirrors.has_method("get_generated_rooms") else []
	var summary: Dictionary = mirrors.call("get_layout_summary") if mirrors.has_method("get_layout_summary") else {}
	print("PROCEDURAL_MIRRORS: room_count=", generated_rooms.size(), " summary=", summary)
	if generated_rooms.size() < 4:
		push_error("ProceduralMirrorWing generated too few rooms: %d < 4" % generated_rooms.size())
		quit(5)
		return

	# Node statistics
	var arch_root := _level.get_node_or_null("ArchRoot")
	var total_nodes := 1 + _count_descendants(_level)
	var arch_direct := arch_root.get_child_count() if arch_root != null else 0
	var arch_total := _count_descendants(arch_root) if arch_root != null else 0
	var mirrors_total := _count_descendants(mirrors)
	print("NODE_STATS: total=", total_nodes, " arch_direct=", arch_direct, " arch_total=", arch_total, " mirrors_total=", mirrors_total)

	# 4. Real physical walk test with Visitor (CharacterBody3D)
	var visitor := _level.get_node_or_null("Visitor") as CharacterBody3D
	if visitor == null:
		push_error("Visitor CharacterBody3D missing!")
		quit(6)
		return

	var level_cam: Camera3D = _level.call("get_level_camera") as Camera3D
	print("VISITOR_CAMERA_OK=", level_cam != null, " name=", level_cam.name if level_cam != null else "null")

	visitor.set_physics_process(false)
	var dt := 1.0 / 60.0
	# Settle onto RoomInvertedEntry floor
	for _s in 12:
		visitor.velocity = Vector3(0.0, -4.0, 0.0)
		visitor.move_and_slide()
		await physics_frame

	var start_pos := visitor.global_position
	var start_on_floor := visitor.is_on_floor()

	# Walk forward along -Z for 60 physics frames
	for _step in 60:
		visitor.velocity.x = 0.0
		visitor.velocity.z = -3.2
		if visitor.is_on_floor():
			visitor.velocity.y = 0.0
		else:
			visitor.velocity.y -= 9.8 * dt
		visitor.move_and_slide()
		await physics_frame

	var end_pos := visitor.global_position
	var end_on_floor := visitor.is_on_floor()
	var horiz_disp := Vector2(end_pos.x - start_pos.x, end_pos.z - start_pos.z).length()
	visitor.set_physics_process(true)

	print("WALK_TEST: start=%s end=%s horiz_disp=%.3fm start_on_floor=%s end_on_floor=%s end_y=%.3f" % [
		str(start_pos), str(end_pos), horiz_disp, str(start_on_floor), str(end_on_floor), end_pos.y
	])

	if horiz_disp <= 1.5 or not end_on_floor or end_pos.y <= -0.5:
		push_error("Physical walk test FAILED! horiz_disp=%.3f on_floor=%s y=%.3f" % [horiz_disp, str(end_on_floor), end_pos.y])
		quit(7)
		return

	# Hide HUD overlay so architectural views are unobstructed
	var ui_layer: Node = _level.get("ui_layer")
	if is_instance_valid(ui_layer):
		ui_layer.set("visible", false)
	if _level.has_method("set_blueprint_inspector_visible"):
		_level.call("set_blueprint_inspector_visible", false)

	# 5. Capture 4 distinct 1280x720 PNG viewpoints
	# Shot 1: Inverted Entry Corridor — black negative bulbs, monochrome portals & perspective
	await _capture("01_inverted_entry.png", Vector3(0.0, 1.58, 4.8), Vector3(0.0, 1.85, -5.5), 0.0, 70.0)
	# Shot 2: Upside-Down House Living Room — ceiling-mounted sofa, coffee table, bookshelf, floor lamp + floor chandelier
	await _capture("02_upside_down_house.png", Vector3(4.6, 1.48, -7.8), Vector3(-1.8, 2.35, -13.8), 2.0, 74.0)
	# Shot 3: Radio Logs & Core Door Sanctum — approaching the obsidian Core Door with cold seam glow
	await _capture("03_radio_logs_sanctum.png", Vector3(0.0, 1.62, -45.2), Vector3(0.0, 2.05, -57.4), 0.0, 70.0)
	# Shot 4: Procedural Mirror Wing Overview — looking west from Monochrome Halls junction into the procedural mirror wing
	await _capture("04_procedural_mirrors_overview.png", Vector3(2.8, 1.68, -26.0), Vector3(-18.0, 1.72, -26.0), 0.0, 72.0)

	print("CAPTURE_ALL_DONE")
	quit(0)
