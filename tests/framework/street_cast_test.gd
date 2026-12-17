extends SceneTree
## Run headless or with -- --no-mouse-capture --capture for main-viewport plates.
const STREET := preload("res://levels/sandbox/test_street_print/test_street_cast.tscn")
const OUT := "res://.runtime/look-review"
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		failed = true


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	for frame in 6:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var image := root.get_texture().get_image()
	check(image.save_png(OUT + "/street_" + label + ".png") == OK, "Capture " + label)


func run() -> void:
	var street := STREET.instantiate()
	root.add_child(street)
	await process_frame
	var cast = street.cast
	var camera := root.get_camera_3d()
	check(camera == street.get_node("Eye"), "Expected the street camera")
	for id in ["detective","quer"]:
		if id == "quer":
			press(KEY_TAB)
		check(cast.actor == id, "Switch to " + id)
		if cast.actor != id:
			break
		var mat: ShaderMaterial = cast.materials[id][0]
		for slot in ["sheet","atlas","relief"]:
			check(mat.get_shader_parameter(slot) is Texture2D, id + " missing " + slot)
		check(cast.models[id].get_world_3d() == camera.get_world_3d(), "Shared street world")
		await capture(id)
		press(KEY_T)
		check(not mat.get_shader_parameter("use_sheet"), "UV comparison")
		await capture(id + "_uv")
		press(KEY_T)
		press(KEY_B)
		check(mat.get_shader_parameter("relief_strength") == 0.0, "Disable normals")
		press(KEY_B)
		press(KEY_7)
		check(is_equal_approx(cast.rotation.y,-PI/2), "Side")
		await capture(id + "_side")
		press(KEY_8)
		await capture(id + "_back")
		press(KEY_6)
		press(KEY_SPACE)
		await capture(id + "_close")
		press(KEY_N)
		check(street.night, "Night")
		await capture(id + "_night")
		press(KEY_N)
		press(KEY_SPACE)
	press(KEY_1)
	check(not cast.visible and not cast.status.visible, "Return to street")
	press(KEY_4)
	check(cast.visible and cast.actor == "detective", "Return to detective")
	press(KEY_5)
	check(cast.actor == "quer" and cast.models.size() == 2, "Reuse models")
	check(root.get_camera_3d() == camera, "Retain camera")
	street.queue_free()
	await process_frame
	print("Street cast: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
