extends SceneTree
## Headless verification test for SA-09 Wave 4 Dream-City & Ecology Sandbox Showcase Hall.
## Boots Wave4ShowcaseLevel.tscn, teleports across all 5 zones, exercises each zone's
## primary interaction, verifies ShowcaseDirectory modal & F5 reset, and exits cleanly.

const SHOWCASE_SCENE := preload("res://levels/sandbox/test_wave4_showcase/Wave4ShowcaseLevel.tscn")

var _failures: PackedStringArray = []


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)
		push_error("FAIL: " + label)


func _wait_frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _send_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	get_root().push_input(ev)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame

	var hall := SHOWCASE_SCENE.instantiate()
	_check(hall != null, "Wave4ShowcaseLevel.tscn instantiates")
	get_root().add_child(hall)
	await _wait_frames(6)

	# Structural & player checks
	var struct_node := hall.get_node_or_null("LevelStructure3D")
	_check(struct_node != null, "LevelStructure3D exists")
	var floor_cols := struct_node.find_children("*", "CollisionShape3D", true, false) if struct_node != null else []
	_check(floor_cols.size() >= 5, "LevelStructure3D generates floor + 4 wall CollisionShape3D nodes")
	var player := hall.get_node_or_null("Player")
	_check(player != null and player.hero_id == "whitebox" and player.camera != null, "ShoulderPlayer3D whitebox ready with camera")

	# Directory modal check (M key + WindowFocusMouseGuard)
	var guard := get_root().get_node_or_null("WindowFocusMouseGuard")
	_check(hall._directory != null and not hall._directory.visible, "ShowcaseDirectory starts hidden")
	_send_key(KEY_M)
	await _wait_frames(3)
	_check(hall._directory.visible, "M opens ShowcaseDirectory modal")
	if guard != null and guard.has_method("is_top_modal"):
		_check(bool(guard.is_top_modal(hall._directory.ID)), "ShowcaseDirectory registers as top modal in WindowFocusMouseGuard")
	_send_key(KEY_1)
	await _wait_frames(4)
	_check(not hall._directory.visible and hall._current_zone == 1, "Directory key 1 teleports to Zone 1 and closes modal")

	# ── Zone 1: Press & Lamp Verification Kiosk ──────────────────────────────
	_check(player.global_position.x < -12.0, "Player teleported into Zone 1")
	_check(not hall._zone1_stack.is_lamp_lit(), "Zone 1 BroadsheetStack starts unlit")
	var lit_now: bool = hall.toggle_zone1_lamp()
	await _wait_frames(4)
	_check(lit_now and hall._zone1_stack.is_lamp_lit(), "Zone 1 DeskLamp illuminates BroadsheetStack")
	var opened: bool = hall.inspect_zone1_broadsheet()
	await _wait_frames(3)
	_check(opened and hall._bridge.is_reading(), "Zone 1 NewspaperInspectionBridge opens NewspaperReaderOverlay")
	_check(hall._bridge.is_issue_verified(hall._zone1_stack.issue_id), "Zone 1 Rule I-03 lamp verification succeeds")
	hall._bridge.close_active()
	await _wait_frames(2)
	_check(not hall._bridge.is_reading(), "Zone 1 reader closes cleanly")

	# ── Zone 2: Unified Physics & Counterweight Lab ──────────────────────────
	hall.travel_to_zone(2)
	await _wait_frames(3)
	_check(hall._current_zone == 2 and absf(player.global_position.x + 8.0) < 1.0, "Player teleported into Zone 2")
	var paper_res: Dictionary = hall.evaluate_physics_specimen(0)
	var desk_res: Dictionary = hall.evaluate_physics_specimen(1)
	var cart_res: Dictionary = hall.evaluate_physics_specimen(2)
	_check(float(paper_res.get("mass_kg", 0.0)) > 0.0 and float(paper_res.get("mass_kg", 0.0)) < float(desk_res.get("mass_kg", 0.0)), "Zone 2 paper_bundle lighter than oak_desk")
	_check(bool(cart_res.get("has_wheels", false)), "Zone 2 iron_handcart has_wheels == true")
	_check(float(cart_res.get("breakaway_force_n", 9999.0)) < float(desk_res.get("breakaway_force_n", 0.0)), "Zone 2 wheeled iron_handcart has lower breakaway force than non-wheeled oak_desk")

	# ── Zone 3: Long Puzzle Re-enactment + Structural Mutation Chamber ───────
	hall.travel_to_zone(3)
	await _wait_frames(3)
	_check(hall._current_zone == 3 and absf(player.global_position.x) < 1.0, "Player teleported into Zone 3")
	var bulkhead_y_before: float = hall._parity_scenario.corridor_bulkhead.position.y
	var parity_res: Dictionary = hall.run_zone3_parity_reenactment()
	await _wait_frames(4)
	_check(bool(parity_res.get("ok", false)) and hall._parity_scenario.is_solved, "Zone 3 ParityReenactmentScenario completes all 4 stages")
	_check(hall._parity_scenario.corridor_bulkhead.position.y > bulkhead_y_before + 2.5, "Zone 3 corridor bulkhead shifts upward on structural mutation")
	_send_key(KEY_F5)
	await _wait_frames(4)
	_check(not hall._parity_scenario.is_solved and is_equal_approx(hall._parity_scenario.corridor_bulkhead.position.y, bulkhead_y_before), "Zone 3 F5 bay reset rolls back bulkhead and scenario state")

	# ── Zone 4: Rain World Ecology Terrarium ─────────────────────────────────
	hall.travel_to_zone(4)
	await _wait_frames(3)
	_check(hall._current_zone == 4 and absf(player.global_position.x - 8.0) < 1.0, "Player teleported into Zone 4")
	_check(hall._moth != null and hall._crawler != null and hall._slug != null, "Zone 4 spawns PaperMoth, PipeCrawler, and LanternSlug")
	var light_on: bool = hall.toggle_ecology_light()
	_check(light_on, "Zone 4 beacon light activates")
	await _wait_frames(35)
	_check(hall._moth.current_state == &"seek_light", "Zone 4 PaperMoth responds to beacon light with seek_light")
	var bait_key: StringName = hall.drop_ecology_bait()
	_check(bait_key != &"", "Zone 4 paper bait registered in EcologyWorldState")
	var sound_ev: Dictionary = hall.trigger_ecology_sound(0.95)
	_check(not sound_ev.is_empty(), "Zone 4 sound impulse emitted into EcologyWorldState")
	await _wait_frames(20)
	_check(hall._moth.global_position.is_finite() and hall._crawler.global_position.is_finite() and hall._slug.global_position.is_finite(), "Zone 4 creature transforms remain finite")

	# ── Zone 5: Wabi-Sabi Dream-City Terrace ─────────────────────────────────
	hall.travel_to_zone(5)
	await _wait_frames(3)
	_check(hall._current_zone == 5 and absf(player.global_position.x - 16.0) < 1.0, "Player teleported into Zone 5")
	_send_key(KEY_1)
	await _wait_frames(2)
	_check(hall.get_active_atmosphere_preset_id() == &"dusk_rain_mist", "Zone 5 key 1 applies DuskRainMist")
	_send_key(KEY_2)
	await _wait_frames(2)
	_check(hall.get_active_atmosphere_preset_id() == &"morning_steam_haze", "Zone 5 key 2 applies MorningSteamHaze")
	_send_key(KEY_3)
	await _wait_frames(2)
	_check(hall.get_active_atmosphere_preset_id() == &"lantern_night_ink", "Zone 5 key 3 applies LanternNightInk")

	# Clean shutdown
	hall.queue_free()
	await _wait_frames(2)

	if _failures.is_empty():
		print("PASS: wave4_showcase_test (all 5 zones + directory + F5 reset verified)")
		quit(0)
	else:
		printerr("FAILURES (%d): %s" % [_failures.size(), ", ".join(_failures)])
		quit(1)
