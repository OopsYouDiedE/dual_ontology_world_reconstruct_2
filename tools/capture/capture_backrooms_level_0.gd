extends SceneTree
## Verification, physical walk test, manifest export, and 4-view screenshot capture
## for Backrooms Level 0 (Threshold).
## Run via:
##   export DOTNET_ROOT=/home/spark/.dotnet PATH="/home/spark/.dotnet:$PATH"
##   GODOT=/home/spark/godot_472/Godot_v4.7.2-stable_mono_linux_x86_64/Godot_v4.7.2-stable_mono_linux.x86_64
##   env LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" \
##     --rendering-driver opengl3 --rendering-method gl_compatibility --audio-driver Dummy \
##     --path /working_dir/c_b3aa7c96d31358ea/repo -s res://tools/capture/capture_backrooms_level_0.gd

const LEVEL_SCENE := "res://levels/backrooms/level_0/level_0.tscn"
const MANIFEST_OUT := "res://docs/design/manifests/backrooms_level_0.md"
const SHOTS_DIR := "res://.runtime/backrooms_shots/level_0/"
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

func _set_wing_ceilings_visible(wing: Node, vis: bool) -> void:
	for n in wing.find_children("*", "Node3D", true, false):
		var low := n.name.to_lower()
		if low.contains("ceiling") or low.contains("troffer") or low.contains("fluorescent") or low.contains("roofshell") or low.contains("roof_shell"):
			(n as Node3D).visible = vis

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
	await _wait_frames(4)
	await _wait_physics(4)

	# 1. Verify AcademyLevelAudit zero-error validation
	var report: Dictionary = LevelAudit.validate_manifest(lvl.level_manifest)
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

	# 3. Verify ProceduralWing generated multi-room nodes (child_count >= 4)
	var wing := lvl.get_node_or_null("ProceduralWing")
	if wing == null:
		push_error("ProceduralWing node missing!")
		quit(4)
		return
	var wing_rooms := wing.get_node_or_null("_GeneratedWing/Rooms")
	var wing_room_count := wing_rooms.get_child_count() if wing_rooms != null else 0
	var wing_summary: Dictionary = wing.call("get_layout_summary") if wing.has_method("get_layout_summary") else {}
	print("PROCEDURAL_WING_ROOMS: ", wing_room_count, " summary=", wing_summary)
	if wing_room_count < 4:
		push_error("ProceduralWing generated too few rooms: %d < 4" % wing_room_count)
		quit(5)
		return

	# Node statistics
	var arch_root := lvl.get_node_or_null("ArchRoot")
	var total_nodes := 1 + _count_descendants(lvl)
	var arch_direct := arch_root.get_child_count() if arch_root != null else 0
	var arch_total := _count_descendants(arch_root) if arch_root != null else 0
	var wing_total := _count_descendants(wing)
	print("NODE_STATS: total=", total_nodes, " arch_direct=", arch_direct, " arch_total=", arch_total, " wing_total=", wing_total)

	# 4. Real physical walk test with Visitor (CharacterBody3D)
	var visitor := lvl.get_node_or_null("Visitor") as CharacterBody3D
	if visitor == null:
		push_error("Visitor CharacterBody3D missing!")
		quit(6)
		return

	var cam: Camera3D = lvl.get_level_camera()
	print("VISITOR_CAMERA_OK: ", cam != null, " cam_path=", str(cam.get_path()) if cam != null else "null")

	# Pause GalleryVisitor's keyboard input polling during automated walk assertion,
	# then drive real physics frames with gravity + move_and_slide().
	visitor.set_physics_process(false)
	await _wait_physics(6)
	# Settle onto floor
	for _s in 10:
		visitor.velocity = Vector3(0.0, -9.8 * (1.0 / 60.0) if not visitor.is_on_floor() else 0.0, 0.0)
		visitor.move_and_slide()
		await physics_frame

	var start_pos: Vector3 = visitor.global_position
	var dt := 1.0 / 60.0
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

	# 5. Shot 1: Classic yellow wallpaper lobby + archway variation perspective
	lvl.set_camera_view(Vector3(2.2, 1.58, 4.2), Vector3(-0.3, 1.36, -12.0), 68.0)
	await _save_shot("01_lobby_archway.png")

	# 6. Shot 2: Pillar maze + blackout zone ankle-deep water perspective
	lvl.set_camera_view(Vector3(-3.4, 1.55, -21.2), Vector3(-11.4, 1.05, -22.2), 68.0)
	await _save_shot("02_pillar_blackout.png")

	# 7. Shot 3: Manila room + Red Rooms edge perspective (from PillarMaze NE doorway framing both or Manila interior -> Red edge)
	lvl.set_camera_view(Vector3(-1.4, 1.62, -23.6), Vector3(3.2, 1.28, -28.6), 74.0)
	await _save_shot("03_manila_red_edge.png")

	# 8. Shot 4: Procedural wing multi-room overview (hide wing ceilings for clear elevated architectural overview)
	_set_wing_ceilings_visible(wing, false)
	lvl.set_camera_view(Vector3(28.5, 24.0, 24.5), Vector3(14.5, 0.5, 5.5), 58.0)
	await _save_shot("04_procedural_wing_overview.png")
	_set_wing_ceilings_visible(wing, true)

	print("CAPTURE_COMPLETE")
	quit(0)
