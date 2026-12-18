extends SceneTree
## Lock pose, sky and flight for repeatable, unscaled A/B captures.
const OUTPUT := "res://artifacts/ink/"
const STAGE := preload("res://levels/prologue_imperial_tower/PrologueImperialTower.tscn")

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or not args.has("--no-mouse-capture"):
		push_error("Capture requires a graphical backend and -- --no-mouse-capture")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	seed(1234)
	var level := STAGE.instantiate()
	root.add_child(level)
	level.process_mode = Node.PROCESS_MODE_DISABLED
	var label := "paint" if level.painted_city else "plain"
	if level.night_city:
		label = "night"
	if args.has("--repeat"):
		label += "_repeat"
	print(Engine.get_version_info(), RenderingServer.get_current_rendering_method())
	var failed := false
	for i in range(1, 8):
		var cam: Camera3D = level.switch_audit_camera(i)
		for frame in 8:
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := OUTPUT + "%s%d.png" % [label, i]
		if image == null or image.is_empty() or image.get_size() != Vector2i(1280, 720) or image.save_png(path) != OK:
			push_error("Capture failed: " + path)
			failed = true
		else:
			print(cam.name, " ", cam.global_transform, " ", path)
	level.free()
	quit(int(failed))
