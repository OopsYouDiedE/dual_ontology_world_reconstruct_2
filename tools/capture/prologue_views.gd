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
	var out_dir := OUTPUT
	var settle_frames := 8
	for i in range(args.size() - 1):
		if args[i] == "--out":
			out_dir = args[i + 1].rstrip("/") + "/"
		elif args[i] == "--frames":
			settle_frames = max(1, int(args[i + 1]))
	var mk_err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		push_error("Cannot create output directory: %s (err=%d)" % [out_dir, mk_err])
		quit(2)
		return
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
		if cam == null:
			push_error("Missing audit camera %d" % i)
			failed = true
			continue
		for frame in settle_frames:
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := out_dir + "%s%d.png" % [label, i]
		if image == null or image.is_empty() or image.get_size() != Vector2i(1280, 720) or image.save_png(path) != OK:
			push_error("Capture failed: " + path)
			failed = true
		else:
			print(cam.name, " ", cam.global_transform, " ", path)
	level.free()
	quit(int(failed))
