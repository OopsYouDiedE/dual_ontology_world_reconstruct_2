extends SceneTree
## Wave 6B-4 headless verification for WaterSeesaw + Pool.gdshader + ReturnLane feel & teleport transitions.

var failures := 0
var checks := 0

class FeelTestPlayer extends ShoulderPlayer3D:
	func _is_window_focused() -> bool:
		return true


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[FAIL] " + label)


func wait_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var guard := root.get_node_or_null("WindowFocusMouseGuard")
	if guard != null and guard.has_method("disable_mouse_capture"):
		guard.disable_mouse_capture()
	await _test_water_seesaw_feel()
	await _test_return_lane_feel()
	print("WaterDiveTeleportFeel: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_water_seesaw_feel() -> void:
	var level := (load("res://interactables/props/water_seesaw/test_water_seesaw.tscn") as PackedScene).instantiate()
	var player: ShoulderPlayer3D = level.get_node("Player")
	player.set_script(FeelTestPlayer)
	player.hero_id = "whitebox"
	root.add_child(level)
	current_scene = level
	await wait_frames(15)

	var seesaw: WaterSeesaw = level.get_node("WaterSeesaw")
	var water := seesaw.water
	check(seesaw != null and water != null, "WaterSeesaw and WaterVolume3D ready")

	# 1. Multi-slot ripple ring buffer: two distinct splashes stay concurrently active.
	water._entry_speed = 3.2
	seesaw._splash(seesaw.to_global(Vector3(-1.0, 0.0, 0.0)), 0.30)
	var light_fb := seesaw.get_last_plunge_feedback().duplicate(true)
	await wait_frames(4)
	water._entry_speed = 10.2
	seesaw._splash(seesaw.to_global(Vector3(1.1, 0.0, 0.4)), 0.95)
	var heavy_fb := seesaw.get_last_plunge_feedback().duplicate(true)
	await wait_frames(2)

	check(seesaw.get_active_ripple_count() >= 2, "concurrent multi-slot ripple buffer keeps both splashes alive")
	check(light_fb.get("cue_played", &"") == &"water_plunge", "light splash plays WATER_PLUNGE cue")
	check(heavy_fb.get("cue_played", &"") == &"water_plunge", "heavy dive plays WATER_PLUNGE cue")
	check(float(heavy_fb.get("intensity_01", 0.0)) > float(light_fb.get("intensity_01", 0.0)), "plunge intensity scales with entry velocity")
	check(seesaw._surface.get_shader_parameter("sim_time") > 0.0, "Pool.gdshader sim_time advances")

	# 2. Jet / catapult release feedback.
	seesaw._emit_jet(seesaw.to_global(Vector3.ZERO), 18.0)
	var jet_fb := seesaw.get_last_jet_feedback().duplicate(true)
	check(jet_fb.get("cue_played", &"") == &"water_plunge" and float(jet_fb.get("speed", 0.0)) >= 18.0, "jet catapult emits GameFeelFeedback launch")

	# 3. Anti-disorientation board return teleport using teleport_with_transition.
	player.global_position = seesaw.to_global(Vector3(1.5, -0.8, -1.4))
	player.yaw = 0.0
	var tp := seesaw.teleport_diver_to_board(player, false)
	check(bool(tp.get("teleported", false)) and bool(tp.get("used_transition", false)), "WaterSeesaw board return uses teleport_with_transition")
	check(player.global_position.distance_to(tp["target_pos"]) < 0.25, "player lands cleanly at board return zone")
	check(player._feedback != null and absf(player._feedback.fov_offset) > 0.5, "board return applies anti-disorientation FOV pulse")

	current_scene = null
	level.queue_free()
	await process_frame
	await process_frame


func _test_return_lane_feel() -> void:
	var level := (load("res://interactables/props/umbrella/test_umbrella.tscn") as PackedScene).instantiate()
	var player: ShoulderPlayer3D = level.get_node("Player")
	player.set_script(FeelTestPlayer)
	player.hero_id = "whitebox"
	root.add_child(level)
	current_scene = level
	await wait_frames(15)

	var umbrella := level.get_node("Umbrella")
	var lane := level.get_node("ReturnLane")
	check(umbrella != null and lane != null, "Umbrella and ReturnLane ready")

	# Equip umbrella so ReturnLane engages.
	level.runtime.refresh_interactions()
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	level._input(e)
	await wait_frames(6)
	check(umbrella.held, "umbrella equipped for ReturnLane test")

	# 1. Anti-disorientation return_actor_to_mark with momentum preservation.
	player.global_position = lane.to_global(Vector3(2.8, 0.05, 2.2))
	player.yaw = 1.8
	player.velocity = Vector3(2.0, 0.0, 0.0)
	var tp: Dictionary = lane.return_actor_to_mark(player, true)
	check(bool(tp.get("teleported", false)) and bool(tp.get("used_transition", false)), "ReturnLane uses teleport_with_transition")
	check(player.global_position.distance_to(lane.to_global(Vector3(0.0, 0.02, 0.0))) < 0.25, "player returns cleanly onto mark")
	check(player.velocity.length() > 1.5, "return teleport preserves horizontal momentum")
	check(player._feedback != null and absf(player._feedback.fov_offset) > 0.5, "return teleport triggers FOV pulse")

	# 2. Forgiving grace zone: brief hop / edge step does not instantly abort COUNT phase.
	await wait_frames(8)
	check(lane.phase == lane.Phase.COUNT, "standing on mark starts COUNT phase")
	player.global_position = lane.to_global(Vector3(1.18, 0.25, 0.0))
	await wait_frames(6)
	check(lane.phase == lane.Phase.COUNT, "brief edge step / hop stays alive during coyote grace window")

	# 3. Stepping far outside resets immediately to IDLE.
	player.global_position = lane.to_global(Vector3(3.2, 0.02, 0.0))
	await wait_frames(3)
	check(lane.phase == lane.Phase.IDLE and lane.ball.freeze, "leaving lane far resets immediately to IDLE")

	current_scene = null
	level.queue_free()
	await process_frame
	await process_frame
