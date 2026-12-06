extends SceneTree
## AI playthrough as a still-frame sequence: the Opening15mPilot plays a full run in a real Forward+ window
## and ONE PNG is saved every `--every` seconds of game time. No screen recording or Movie Maker is used;
## every frame is capped at 1280x720 (checked after saving, exit 1 otherwise). Stitch the PNGs afterwards
## with ffmpeg if a playable file is wanted.
## Run (windowed, not headless):
##   Godot_console --path . --rendering-method forward_plus --resolution 1280x720 \
##     -s res://tools/capture/opening_15m_ai_frames.gd -- --seed=1001 [--every=1.0] [--speed=4] [--max=900] \
##     [--out=res://.runtime/opening_15m_ai_frames]

const ScenePath := "res://levels/opening_15m/opening_15m_structure.tscn"
const Pilot := preload("res://tools/playtest/Opening15mPilot.gd")
const MAX_W := 1280
const MAX_H := 720

var run_seed := 1001
var every := 1.0
var speed := 4.0
var max_t := 900.0
var out_dir := "res://.runtime/opening_15m_ai_frames"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			run_seed = int(a.substr(7))
		elif a.begins_with("--every="):
			every = maxf(0.2, float(a.substr(8)))
		elif a.begins_with("--speed="):
			speed = clampf(float(a.substr(8)), 1.0, 10.0)
		elif a.begins_with("--max="):
			max_t = float(a.substr(6))
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir.begins_with("res://") or out_dir.begins_with("user://"):
		out_dir = ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(MAX_W, MAX_H))
	root.size = Vector2i(MAX_W, MAX_H)
	_run.call_deferred()

func _save_frame(index: int) -> bool:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	if img.get_width() > MAX_W or img.get_height() > MAX_H:
		var k := minf(float(MAX_W) / img.get_width(), float(MAX_H) / img.get_height())
		img.resize(mini(MAX_W, int(img.get_width() * k)), mini(MAX_H, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var path := out_dir.path_join("f_%04d.png" % index)
	if img.save_png(path) != OK:
		printerr("SAVE_FAIL ", path)
		return false
	var check := Image.load_from_file(path)
	if check == null or check.get_width() > MAX_W or check.get_height() > MAX_H:
		printerr("SIZE_FAIL ", path)
		return false
	return true

func _run() -> void:
	Engine.physics_ticks_per_second = 20
	Engine.max_physics_steps_per_frame = 12
	Engine.time_scale = speed
	var structure := (load(ScenePath) as PackedScene).instantiate()
	var lvl = structure.get_node("Level")
	lvl.run_seed = run_seed
	root.add_child(structure)
	await physics_frame
	await physics_frame
	var pilot := Pilot.new()
	pilot.setup(lvl, run_seed)
	lvl.add_child(pilot)
	var next := 0.0
	var idx := 0
	while not lvl.sim.finished and lvl.sim.sim_time < max_t:
		await process_frame
		if lvl.sim.sim_time >= next:
			next += every
			if not await _save_frame(idx):
				quit(1)
				return
			idx += 1
	for i in 6:  # a few closing frames of the end state
		await process_frame
	await _save_frame(idx)
	idx += 1
	print("AI_FRAMES count=%d seed=%d won=%s phase=%s sim_time=%.1f" % [idx, run_seed, str(lvl.sim.won), pilot._plan_phase, lvl.sim.sim_time])
	structure.queue_free()
	await process_frame
	quit(0)
