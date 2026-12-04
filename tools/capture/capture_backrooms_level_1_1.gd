extends SceneTree
## Headless audit, manifest export, procedural alcove verification, physical walk test,
## and 5-Sector visual capture for Backrooms Level 1.1 (Corrupted Corridor · 500m).
##
## Verifies:
##   1. AcademyLevelAudit.validate_manifest() == ok (0 errors) & exports Markdown manifest
##   2. ProceduralAlcoves generated >= 4 alcove nodes
##   3. Real physical walk test on Visitor (CharacterBody3D) for 60 physics frames
##      (horiz_disp > 1.5m, is_on_floor == true, global_position.y > -0.5)
##   4. Renders 5 1280x720 PNGs to .runtime/backrooms_shots/level_1_1/

const LEVEL_SCENE_PATH := "res://levels/backrooms/level_1_1/level_1_1.tscn"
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


func _capture(filename: String, cam_pos: Vector3, look_target: Vector3, fov_deg := 68.0) -> void:
	_level.call("set_view_pose", cam_pos, look_target, fov_deg)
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
		push_error("Failed to instantiate Level 1.1 scene")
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
		push_error("Level 1.1 manifest audit FAILED: " + str(audit.get("errors", [])))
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

	# 3. Verify ProceduralAlcoves generated >= 4 alcove nodes
	var alcoves := _level.get_node_or_null("ProceduralAlcoves")
	if alcoves == null:
		push_error("ProceduralAlcoves node missing!")
		quit(4)
		return
	var gen_root := alcoves.get_node_or_null("ProceduralAlcovesGenerated")
	var alcove_node_count := gen_root.get_child_count() if gen_root != null else 0
	var alcove_descs: Array = alcoves.call("get_alcove_descriptors") if alcoves.has_method("get_alcove_descriptors") else []
	print("PROCEDURAL_ALCOVES: node_count=", alcove_node_count, " descriptor_count=", alcove_descs.size())
	if alcove_node_count < 4:
		push_error("ProceduralAlcoves generated too few alcoves: %d < 4" % alcove_node_count)
		quit(5)
		return

	# Node statistics
	var arch_root := _level.get_node_or_null("ArchRoot")
	var total_nodes := 1 + _count_descendants(_level)
	var arch_direct := arch_root.get_child_count() if arch_root != null else 0
	var arch_total := _count_descendants(arch_root) if arch_root != null else 0
	var alcoves_total := _count_descendants(alcoves)
	print("NODE_STATS: total=", total_nodes, " arch_direct=", arch_direct, " arch_total=", arch_total, " alcoves_total=", alcoves_total)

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
	# Settle onto Sector 1 floor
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

	# Hide HUD overlay so architectural sector views are unobstructed
	var ui_layer: Node = _level.get("ui_layer")
	if is_instance_valid(ui_layer):
		ui_layer.set("visible", false)

	# 5. Capture all 5 Sectors (1280x720)
	# Sector 1: Blue-tile & white-cinder stable corridor + Outpost 1 trading alcove
	await _capture("01_sector1_stable.png", Vector3(-0.65, 1.68, -25.5), Vector3(1.85, 1.50, -37.5), 70.0)
	# Sector 2: Glitched corridor, blocking pipes, graffiti wall & noclip rift
	await _capture("02_sector2_glitched.png", Vector3(-0.20, 1.62, -158.0), Vector3(0.05, 1.35, -172.0), 72.0)
	# Sector 3: 6m tall dark corridor, floor hazard stripe, supply crates & M.E.G. blockade sign
	await _capture("03_sector3_dark_blockade.png", Vector3(0.35, 1.72, -331.5), Vector3(-0.35, 1.55, -342.0), 68.0)
	# Sector 4: Stark black-and-white undulating corridor, missing floor void chasm & floating debris
	await _capture("04_sector4_bw_void.png", Vector3(0.15, 2.05, -384.0), Vector3(-0.25, 0.55, -402.0), 74.0)
	# Sector 5: Uncompiled Seam wireframe corridor, mirror slabs & Blank Doorframe Portal
	await _capture("05_sector5_uncompiled_seam.png", Vector3(0.0, 1.85, -478.0), Vector3(0.0, 2.10, -496.5), 72.0)

	print("CAPTURE_ALL_DONE")
	quit(0)
