extends SceneTree
## Visual screenshot audit for the compact 14-room Opening15mLevel.
## Captures 6 compact 960x540 PNG viewpoints to .runtime/opening_15m_audit/view_*.png.
##
## Run (requires renderer / Xvfb, not --headless):
##   xvfb-run -a Godot --path . --rendering-method forward_plus --windowed --resolution 960x540 \
##     -s res://tools/capture/capture_opening_15m_audit.gd

const LevelScript := preload("res://levels/opening_15m/Opening15mLevel.gd")

const TARGET_W := 960
const TARGET_H := 540

const VIEWPOINTS := [
	{
		"name": "view_01_room_302",
		"pos": Vector3(4.2, 1.85, -43.5),
		"target": Vector3(-0.8, 1.05, -49.5),
		"desc": "Room 302 hearth, anchor desk, and door notice",
	},
	{
		"name": "view_02_room_304",
		"pos": Vector3(-4.2, 1.75, -55.2),
		"target": Vector3(1.4, 1.55, -59.5),
		"desc": "Room 304 Hale, cyan gas lamp, copper pipe, and charred page",
	},
	{
		"name": "view_03_north_corridor",
		"pos": Vector3(1.6, 1.80, -39.5),
		"target": Vector3(-0.4, 1.45, -24.0),
		"desc": "North Corridor colonnade, gas lamps, wallpaper, and alcove signs",
	},
	{
		"name": "view_04_pendulum_atrium",
		"pos": Vector3(-9.5, 2.45, -7.8),
		"target": Vector3(1.5, 1.45, 2.5),
		"desc": "Pendulum Atrium Foucault pendulum, hearth, and wing gates",
	},
	{
		"name": "view_05_dining_salon",
		"pos": Vector3(-25.8, 2.10, 7.6),
		"target": Vector3(-34.5, 1.10, 0.5),
		"desc": "Dining Salon tables, muddy boot, luggage cart, and C-03 sign",
	},
	{
		"name": "view_06_clocktower_desk",
		"pos": Vector3(-7.5, 2.15, 43.8),
		"target": Vector3(3.2, 1.15, 50.2),
		"desc": "Clocktower Desk checkout bell, east candlestick, and causal scale",
	},
]

var out_dir := ""
var run_seed := 101

func _initialize() -> void:
	out_dir = ProjectSettings.globalize_path("res://") + ".runtime/opening_15m_audit"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			run_seed = int(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()

func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame

func _capture_view(cam: Camera3D, vp: Dictionary) -> void:
	cam.global_position = vp.pos
	cam.look_at(vp.target, Vector3.UP)
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	var tex := root.get_texture()
	if tex == null:
		print("WARN no viewport texture for ", vp.name)
		return
	var img := tex.get_image()
	if img == null:
		print("WARN null image for ", vp.name)
		return
	if img.get_width() != TARGET_W or img.get_height() != TARGET_H:
		img.resize(TARGET_W, TARGET_H, Image.INTERPOLATE_BILINEAR)
	var path := out_dir.path_join(String(vp.name) + ".png")
	var err := img.save_png(path)
	if err != OK:
		print("ERR save_png failed (", err, ") for ", path)
	else:
		print("SHOT ", path, " (", img.get_width(), "x", img.get_height(), ") — ", vp.desc)

func _run() -> void:
	root.size = Vector2i(TARGET_W, TARGET_H)

	var lvl := LevelScript.new()
	lvl.run_seed = run_seed
	root.add_child(lvl)
	await _wait_frames(8)

	# Pause simulation and disable player input so the scene holds still during audit capture
	if is_instance_valid(lvl.player):
		lvl.player.set_controls_enabled(false)
		lvl.player.visible = false
	lvl.set_physics_process(false)

	var cam := Camera3D.new()
	cam.name = "AuditReviewCamera"
	cam.fov = 68.0
	cam.near = 0.08
	cam.far = 160.0
	lvl.add_child(cam)
	cam.current = true
	await _wait_frames(4)

	for vp in VIEWPOINTS:
		await _capture_view(cam, vp)

	lvl.queue_free()
	await _wait_frames(2)
	print("AUDIT_CAPTURE_DONE")
	quit(0)
