extends SceneTree
## Hall review shots in a real Forward+ window: the first view after the opening hands control
## back, the bedside up close, the North Wing door and its mist, the timing ring with a paged
## Hale caption, and the watch desk. PNGs go to the folder given as `--out=<dir>` (default
## .runtime/hall_review/). Run:
##   Godot_console --path . --rendering-method forward_plus --windowed --resolution 1280x720 \
##     -s res://tools/playtest/capture_hall_views.gd -- --run-seed=1

const RunScene := preload("res://app/Run.tscn")

var game: Node
var out_dir := ""

func _initialize() -> void:
	out_dir = ProjectSettings.globalize_path("res://") + ".runtime/hall_review"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func seconds(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame

func shot(name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("SHOT ", path)

func place(feet: Vector3, facing: Vector3, pitch_deg: float) -> void:
	game.room_view.place_player(feet, facing, deg_to_rad(pitch_deg))
	await seconds(0.6)

func run() -> void:
	game = RunScene.instantiate()
	root.add_child(game)
	await frames(5)
	# Let the opening play (eyelids + sitting up) and hand control back.
	await seconds(1.0)
	var waited := 0.0
	while is_instance_valid(game._opening) and game._opening.active and waited < 15.0:
		await seconds(0.25)
		waited += 0.25
	await seconds(0.8)
	await shot("01_first_view")
	var cot: Vector3 = game.room_view.hall_opening_anchors().cot
	var cab: Node3D = game.room_view.find_child("WakeBedsideCabinet", true, false) as Node3D
	if cab != null:
		await place(cab.global_position + Vector3(0.95, 0, 0.0), Vector3(-1, 0, 0), -38.0)
		await shot("02_bedside_close")
		await place(cab.global_position + Vector3(0.62, 0, 0.0), Vector3(-1, 0, 0), -52.0)
		await shot("02b_bedside_top")
		await place(cab.global_position + Vector3(2.4, 0, -1.6), Vector3(-1, 0, 0.6), -14.0)
		await shot("02c_bedside_wide")
	await place(cot + Vector3(2.9, 0, 0.0), Vector3(-1, 0, 0.55), -18.0)
	await shot("03_bedside_from_foot")
	var mist: Node = game.room_view.find_child("NorthGateMist", true, false)
	if mist != null and mist.has_method("set_level"):
		mist.set_level(2.0)
	var gate: Vector3 = game.room_view.hall_opening_anchors().gate
	await place(gate + Vector3(0.0, 0.0, 4.2), Vector3(0, 0, -1), -8.0)
	game.dialogue_presenter.say("review", "霍铎", "中间那根摆变慢了，还绕开正中——这里重力不对劲，你发飘不是宿醉。门缝在渗海盐味的白雾，小心，我跟你一起走。", "hale")
	await seconds(0.4)
	await shot("04_north_door_caption")
	await place(gate + Vector3(0.0, 0.0, 1.6), Vector3(0, 0, -1), -26.0)
	await shot("05_north_door_sill")
	game.dialogue_presenter.clear()
	var pend: Vector3 = game.room_view.hall_opening_anchors().pendulum
	await place(pend + Vector3(0.0, 0.0, 2.4), Vector3(0, 0, -1), -6.0)
	game._start_pendulum_timing()
	await seconds(1.2)
	await shot("06_timing_ring")
	game._stop_pendulum_timing()
	var desk: Vector3 = game.room_view.hall_opening_anchors().get("lectern", pend)
	await place(desk + Vector3(0.0, 0.0, 1.5), Vector3(0, 0, -1), -30.0)
	await shot("07_watch_desk")
	# Taking the rules copy opens the manual on the eight rules, with the thought still showing.
	await place(cot + Vector3(-0.8, 0, 1.0), Vector3(-1, 0, 0), -10.0)
	game._story_interact("rules")
	await seconds(2.2)
	await shot("08_rules_open")
	game._close()
	print("CAPTURE_DONE")
	quit(0)
