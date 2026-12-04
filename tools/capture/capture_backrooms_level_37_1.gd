extends SceneTree
## Verification, physical walk test, water wake CPU benchmark, manifest export,
## and 5-view screenshot + contact sheet capture for Backrooms Level 37.1 —
## "The Sanguine Reservoir" (猩红蓄水池).

const LEVEL_SCENE := "res://levels/backrooms/level_37_1/level_37_1.tscn"
const MANIFEST_OUT := "res://docs/design/manifests/backrooms_level_37_1.md"
const SHOTS_DIR := "res://.runtime/backrooms_shots/level_37_1/"
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")


func _initialize() -> void:
	run.call_deferred()


func _wait_frames(count: int = 4) -> void:
	for _i in count:
		await process_frame


func _wait_physics(count: int = 4) -> void:
	for _i in count:
		await physics_frame


func _save_shot(filename: String) -> Image:
	await _wait_frames(3)
	var img := root.get_texture().get_image()
	if img == null:
		push_error("Failed to capture viewport image for %s" % filename)
		return null
	var abs_path := ProjectSettings.globalize_path(SHOTS_DIR + filename)
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("Failed to save PNG %s (err=%d)" % [abs_path, err])
		return null
	print("SAVED_SHOT: ", filename, " size=", img.get_size())
	return img


func _build_contact_sheet(images: Array[Image]) -> void:
	if images.is_empty():
		return
	var tile_w := 640
	var tile_h := 360
	var pad := 12
	var cols := 3 if images.size() > 4 else 2
	var rows := int(ceil(float(images.size()) / float(cols)))
	var sheet_w := cols * tile_w + (cols + 1) * pad
	var sheet_h := rows * tile_h + (rows + 1) * pad
	var sheet := Image.create(sheet_w, sheet_h, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.05, 0.02, 0.025, 1.0))

	for i in images.size():
		var src := images[i]
		if src == null:
			continue
		var scaled := src.duplicate() as Image
		if scaled.get_format() != Image.FORMAT_RGB8:
			scaled.convert(Image.FORMAT_RGB8)
		scaled.resize(tile_w, tile_h, Image.INTERPOLATE_BILINEAR)
		var col := i % cols
		var row := i / cols
		var dst_x := pad + col * (tile_w + pad)
		var dst_y := pad + row * (tile_h + pad)
		sheet.blit_rect(scaled, Rect2i(0, 0, tile_w, tile_h), Vector2i(dst_x, dst_y))

	var out_path := ProjectSettings.globalize_path(SHOTS_DIR + "contact_sheet.png")
	var err := sheet.save_png(out_path)
	if err == OK:
		print("SAVED_CONTACT_SHEET: contact_sheet.png size=", sheet.get_size(), " tiles=", images.size())
	else:
		push_error("Failed to save contact_sheet.png (err=%d)" % err)


func _count_descendants(node: Node) -> int:
	var total := 0
	for c in node.get_children():
		total += 1 + _count_descendants(c)
	return total


func _set_ceilings_visible(node: Node, vis: bool) -> void:
	for n in node.find_children("*", "Node3D", true, false):
		var low := n.name.to_lower()
		if (
			low.contains("ceiling")
			or low.contains("skylight")
			or low.contains("roof")
			or low.contains("deadfixture")
			or low.contains("vault")
			or low.contains("beam")
		):
			if not (n is Light3D):
				(n as Node3D).visible = vis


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
		push_error("Level 37.1 manifest audit FAILED!")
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

	# 3. Verify ProceduralSanguineWing generated multi-room nodes (>= 4)
	var wing := lvl.get_node_or_null("ProceduralSanguineWing")
	if wing == null:
		push_error("ProceduralSanguineWing node missing!")
		quit(4)
		return
	var generated_rooms: Array = wing.call("get_generated_rooms") if wing.has_method("get_generated_rooms") else []
	var wing_summary: Dictionary = wing.call("get_layout_summary") if wing.has_method("get_layout_summary") else {}
	print("PROCEDURAL_WING_ROOMS: ", generated_rooms.size(), " summary=", wing_summary)
	if generated_rooms.size() < 4:
		push_error("ProceduralSanguineWing generated too few rooms: %d < 4" % generated_rooms.size())
		quit(5)
		return

	# Node statistics
	var arch_root := lvl.get_node_or_null("ArchRoot")
	var total_nodes := 1 + _count_descendants(lvl)
	var arch_direct := arch_root.get_child_count() if arch_root != null else 0
	var arch_total := _count_descendants(arch_root) if arch_root != null else 0
	var wing_total := _count_descendants(wing)
	print("NODE_STATS: total=", total_nodes, " arch_direct=", arch_direct, " arch_total=", arch_total, " wing_total=", wing_total)

	# 4. Real physical walk test with Visitor (CharacterBody3D) + interactive water CPU benchmark
	var visitor := lvl.get_node_or_null("Visitor") as CharacterBody3D
	if visitor == null:
		push_error("Visitor CharacterBody3D missing!")
		quit(6)
		return

	var cam: Camera3D = lvl.get_level_camera()
	print("VISITOR_CAMERA_OK: ", cam != null, " cam_path=", str(cam.get_path()) if cam != null else "null")
	if cam == null:
		push_error("Level 37.1 Visitor camera is null!")
		quit(6)
		return

	var water_ctrl := lvl.get_node_or_null("InteractiveWaterController")
	if water_ctrl == null:
		push_error("InteractiveWaterController node missing!")
		quit(6)
		return
	if water_ctrl.has_method("bind_all_water_surfaces"):
		water_ctrl.call("bind_all_water_surfaces")

	visitor.set_physics_process(false)
	await _wait_physics(6)
	# Settle onto floor
	var dt := 1.0 / 60.0
	for _s in 12:
		visitor.velocity = Vector3(0.0, 0.0 if visitor.is_on_floor() else visitor.velocity.y - 9.8 * dt, 0.0)
		visitor.move_and_slide()
		await physics_frame

	if water_ctrl.has_method("reset_perf_stats"):
		water_ctrl.call("reset_perf_stats")

	var start_pos: Vector3 = visitor.global_position
	for _step in 60:
		visitor.velocity.x = 0.0
		visitor.velocity.z = -3.2
		visitor.velocity.y = 0.0 if visitor.is_on_floor() else visitor.velocity.y - 9.8 * dt
		visitor.move_and_slide()
		await physics_frame

	var water_perf: Dictionary = water_ctrl.call("get_perf_stats") if water_ctrl.has_method("get_perf_stats") else {}
	print(
		"WATER_WAKE_PERF: avg_usec=", snappedf(float(water_perf.get("avg_usec", 0.0)), 0.1),
		" max_usec=", int(water_perf.get("max_usec", 0)),
		" samples=", int(water_perf.get("sample_count", 0)),
		" emitted_wakes=", int(water_perf.get("total_emitted_wakes", 0)),
		" bound_water_meshes=", int(water_perf.get("bound_water_meshes", 0)),
		" tracked_interactors=", int(water_perf.get("tracked_interactors", 0))
	)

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

	var captured_images: Array[Image] = []

	# 5. Shot 1: Transition Hall (darkened tiles -> attenuating threshold -> viscous red water & Visitor wake)
	lvl.set_camera_view(Vector3(1.8, 1.75, 5.4), Vector3(-0.4, 1.10, -4.5), 70.0)
	captured_images.append(await _save_shot("01_transition_hall.png"))

	# 6. Shot 2: Sanguine Channels (viscous crimson water, drifting buoy Kelvin V-wake, glowing red sprouts)
	lvl.set_camera_view(Vector3(-4.6, 1.85, -9.2), Vector3(0.4, 0.75, -15.5), 72.0)
	captured_images.append(await _save_shot("02_sanguine_channels.png"))

	# 7. Shot 3: Chanting Atrium (darkened colonnade over deep sanguine basin with live buoy V-wake & reflections)
	lvl.set_camera_view(Vector3(-1.0, 2.15, -24.1), Vector3(0.6, 0.25, -31.0), 74.0)
	captured_images.append(await _save_shot("03_chanting_atrium.png"))

	# 8. Shot 5 (inserted into contact sheet): High-angle oblique close-up of Visitor wading + drifting buoy
	#    generating directional backward Kelvin V-wakes & specular crimson ripple crests in Sanguine Channels
	visitor.set_physics_process(false)
	visitor.global_position = Vector3(-0.6, 0.12, -10.2)
	await _wait_physics(2)
	for _w in 36:
		visitor.velocity = Vector3(-0.40, 0.0, -2.6)
		visitor.move_and_slide()
		await physics_frame
	var v_pos := visitor.global_position
	lvl.set_camera_view(
		Vector3(v_pos.x + 2.2, 2.95, v_pos.z + 4.4),
		Vector3(v_pos.x - 0.4, 0.34, v_pos.z + 1.2),
		56.0
	)
	captured_images.append(await _save_shot("05_wake_ripples_closeup.png"))
	visitor.set_physics_process(true)

	# 9. Shot 4: Procedural Sanguine Reservoir Wing overview (hide wing ceilings & ease fog)
	_set_ceilings_visible(wing, false)
	var world_env := lvl.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var prev_fog := true
	if world_env != null and world_env.environment != null:
		prev_fog = world_env.environment.fog_enabled
		world_env.environment.fog_enabled = false
	lvl.set_camera_view(Vector3(44.0, 24.0, 17.5), Vector3(20.5, 0.0, -4.0), 56.0)
	captured_images.append(await _save_shot("04_procedural_reservoir_overview.png"))
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = prev_fog
	_set_ceilings_visible(wing, true)

	_build_contact_sheet(captured_images)

	print("CAPTURE_COMPLETE")
	quit(0)
