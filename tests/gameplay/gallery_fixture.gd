extends SceneTree
## Run headless, or add -- --capture --no-rule-save --no-mouse-capture on Forward+.
const SCENE := "res://levels/sandbox/test_综合_交互演示厅/test_综合_交互演示厅.tscn"
const OUT := "res://.runtime/interactable_review"
var failures := 0
var checks := 0
var finished := false
var hall: Node
var player: ShoulderPlayer3D
var guard: Node

class TestPlayer extends ShoulderPlayer3D:
	func _is_window_focused() -> bool:
		return true

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func wait_frames(count: int) -> void:
	for i in count:
		await physics_frame

func capture(id: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + "/gallery" + id + ".png")

func _run() -> void:
	guard = root.get_node("WindowFocusMouseGuard")
	guard.disable_mouse_capture()
	hall = load(SCENE).instantiate()
	hall.get_node("Player").set_script(TestPlayer)
	root.add_child(hall)
	current_scene = hall
	player = hall.get_node("Player")
	await wait_frames(25)
	var paths := {}
	for node in hall.get_children():
		if node.scene_file_path.begins_with("res://interactables/"):
			paths[node.scene_file_path] = true
	var assets: Array = preload("res://addons/archbuilder/prefab_browser/asset_registry.gd").build_index()
	for asset in assets:
		if asset.path.begins_with("res://interactables/"):
			check(paths.has(asset.path), "Missing " + asset.path)
	check(paths.size() >= 22, "all exhibits")
	check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "cursor")
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		await capture("")
		hall._directory.open(0)
		await capture("_menu")
		hall._directory.close()
		for station in range(1, 13):
			hall._travel(station)
			await wait_frames(10)
			await capture(str(station))
		hall._travel(0)
	await _exercise()
	check(finished, "tour interrupted")
	print("Interaction gallery: %d prefabs, %d checks, %d failures" % [paths.size(), checks, failures])
	hall.queue_free()
	await process_frame
	await process_frame
	# A final chime may still be queued on the audio thread when the display
	# is ticking faster than real time. Let the mixer retire the last playback.
	if DisplayServer.get_name() == "headless":
		# Fixed-FPS timers can elapse before the audio thread has mixed a buffer.
		OS.delay_msec(150)
		await process_frame
	else:
		await create_timer(0.15, true, false, true).timeout
	quit(1 if failures else 0)

func _act(target: String) -> void:
	for node in get_nodes_in_group(hall.Interactable.GROUP):
		if node is AcademyInteractable and node.get_parent().name == target and node.enabled:
			hall._route_level_action(node.action_id, {})
			return
	check(false, "Missing action " + target)

func _key(code: Key, shift := false) -> void:
	var key := InputEventKey.new()
	key.shift_pressed = shift
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)

func _cancel() -> void:
	_button(MOUSE_BUTTON_RIGHT, true)
	_button(MOUSE_BUTTON_RIGHT, false)

func _place_item() -> void:
	_left(true)
	_left(false)

func _throw_button(pressed: bool) -> void:
	_button(MOUSE_BUTTON_RIGHT, pressed)

func _left(pressed: bool, at := Vector2.ZERO) -> void:
	_button(MOUSE_BUTTON_LEFT, pressed, at)

func _button(index: MouseButton, pressed: bool, at := Vector2.ZERO) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)

func _move_mouse(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)

func _exercise() -> void:
	push_error("Missing gallery route")
