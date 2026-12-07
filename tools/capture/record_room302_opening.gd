extends SceneTree
## Records the full Room 302 opening (Banana 2D short film → entering room 302 → bed/lamp/sleep →
## night structural rebuild → morning wake-up → real WASD + mouse exploration lap → noticing vent →
## climbing up into the vent) as one continuous take.
##   xvfb-run -a -s "-screen 0 1280x720x24" Godot --path . --rendering-driver opengl3 \
##     --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --fixed-fps 15 \
##     --write-movie /tmp/room302_opening.avi -s res://tools/capture/record_room302_opening.gd
## Pass `-- --skip-film` to skip the 2D opening film for rapid 3D choreography/feel review.

const SCENE := "res://levels/sandbox/room302_opening.tscn"
const Stage := preload("res://framework/rendering/AcademyStage.gd")

var s: Node3D
var lv: Room302OpeningLevel
var p: ShoulderPlayer3D

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func wait_until(cond: Callable, limit := 60.0) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await process_frame
		t += maxf(root.get_process_delta_time(), 1.0 / 60.0)
	return cond.call()

func _adapt_actor_for_software_gl(node: Node) -> void:
	if not RenderingServer.get_video_adapter_name().to_lower().contains("llvmpipe"):
		return
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is ShaderMaterial:
				var sm := StandardMaterial3D.new()
				var tex: Variant = m.get_shader_parameter("base_texture")
				if tex == null:
					tex = m.get_shader_parameter("albedo_tex")
				if tex is Texture2D:
					sm.albedo_texture = tex
				var col: Variant = m.get_shader_parameter("base_color")
				if col is Color:
					sm.albedo_color = col
				sm.roughness = 0.78
				mi.set_surface_override_material(i, sm)

## Smoothly steer the real player toward a world XZ point using actual WASD + mouse look.
func walk_to(target: Vector3, max_seconds := 6.0, stop_dist := 0.72) -> void:
	var elapsed := 0.0
	Input.action_press("move_up")
	while elapsed < max_seconds and lv.phase == "awake":
		await process_frame
		var dt := maxf(root.get_process_delta_time(), 1.0 / 60.0)
		elapsed += dt
		var flat := Vector2(target.x - p.global_position.x, target.z - p.global_position.z)
		if flat.length() <= stop_dist:
			break
		var want_yaw := atan2(-flat.x, -flat.y)
		var yaw_err := wrapf(want_yaw - p.yaw, -PI, PI)
		var step_yaw := clampf(yaw_err, -3.4 * dt, 3.4 * dt)
		var want_pitch := deg_to_rad(-6.0)
		var step_pitch := clampf(want_pitch - p.pitch, -1.6 * dt, 1.6 * dt)
		p.look(Vector2(-step_yaw / Stage.LOOK_SENSITIVITY, -step_pitch / Stage.LOOK_SENSITIVITY))
	Input.action_release("move_up")
	await wait(0.16)

func run() -> void:
	var skip_film := OS.get_cmdline_user_args().has("--skip-film")
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait_until(func(): return s.get_node_or_null("Level") != null, 5.0)
	lv = s.get_node("Level") as Room302OpeningLevel
	await wait_until(func(): return lv.director != null, 5.0)
	p = lv.player
	_adapt_actor_for_software_gl(p.visual)
	lv.pace = 1.0

	if skip_film:
		await process_frame
		await process_frame
		var film := lv.ui_layer.find_child("OpeningFilm", true, false)
		if film != null and film.has_method("skip"):
			film.skip()

	# Wait for the 2D film, room entry, sleep, night rebuild, and morning wake-up to hand over control.
	var ok_awake := await wait_until(func(): return lv.phase == "awake", 90.0)
	print("RECORD_STAGE awake=%s pos=%s" % [str(ok_awake), str(p.global_position)])
	if not ok_awake:
		quit(1)
		return

	# Pause briefly as a real player taking in the missing door, then walk a natural lap around Room 302.
	await wait(0.5)
	var morning := lv.root.get_node("Room302/Morning") as Node3D
	var waypoints := [
		(morning.get_node("Lap/VentWall") as Node3D).global_position,
		(morning.get_node("Lap/WestWall") as Node3D).global_position,
		(morning.get_node("Lap/Window") as Node3D).global_position,
		(morning.get_node("Lap/Alcove") as Node3D).global_position,
	]
	for wp in waypoints:
		if lv.phase != "awake":
			break
		await walk_to(wp, 6.5, 0.78)

	# Wait for the vent-noticing cutscene to complete and hand back control.
	var ok_vent := await wait_until(func(): return lv.phase == "vent_noticed", 25.0)
	print("RECORD_STAGE vent_noticed=%s" % str(ok_vent))
	await wait(0.6)

	# Trigger climb into the vent and record through the end card.
	lv._on_level_action("climb_vent", {})
	var ok_end := await wait_until(func(): return lv.beats.has("opening_end"), 25.0)
	print("RECORD_STAGE opening_end=%s beats=%d" % [str(ok_end), lv.beats.size()])
	await wait(1.2)
	quit(0 if ok_end else 1)
