extends SceneTree
## Run with --headless --fixed-fps 60 --script <this file> -- --play-intro --no-rule-save --lang=en.

const Run := preload("res://app/Run.tscn")
var failures := 0
var capture := false
var _capture_dir := ""

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	if capture:
		_capture_dir = ProjectSettings.globalize_path("res://.runtime/capture/wake_flow")
		DirAccess.make_dir_recursive_absolute(_capture_dir)
	_run.call_deferred()

func _shot(shot_name: String) -> void:
	if not capture or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _capture_dir.path_join(shot_name + ".png")
	var result := image.save_png(path)
	print("CAPTURE %s %s" % [shot_name, "PASS" if result == OK else "FAIL"])

func _aim_at(level, point: Vector3) -> void:
	var eye: Vector3 = level.player.global_position
	var flat := point - eye
	level.player.spawn_at(eye, atan2(-flat.x, -flat.z))
	level.player.pitch = deg_to_rad(-8.0)

func _check(condition: bool, detail: String) -> void:
	print(("PASS " if condition else "FAIL ") + detail)
	if not condition:
		failures += 1

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _walk(action: StringName, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await _frames(7)

func _send_key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)

## Check that each sculpted grip covers both sides of the edge, then sample every
## triangle edge across the paper's ±1 mm seated contact envelope through the raise.
func _grip_clearance(note: DeskNote3D, turn := 0.0) -> bool:
	var half := DeskNote3D.SIZE * 0.5
	var to_leaf := Basis(Vector3.BACK, -DeskNote3D.leaf_angle(turn))
	for hand: String in ["LeftGrip", "RightGrip"]:
		var grip := note.get_node("ExamineHands/" + hand) as Node3D
		var skin := grip.get_child(0, true) as MeshInstance3D
		var data := skin.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for reach: float in [0.28, 0.45, 0.60, 0.75, 1.0]:
			note.set_grip_reach(reach, turn)
			var front := false
			var back := false
			for vertex in verts:
				var p: Vector3 = grip.transform * vertex
				if absf(p.x) <= half.x - 0.004 and absf(p.z) < half.y:
					front = front or p.y > 0.003
					back = back or p.y < -0.003
			if reach == 1.0 and (turn == 0.0 or turn == 1.0) and (not front or not back):
				return false
			for t in range(0, ids.size(), 3):
				for edge in 3:
					var a := to_leaf * (grip.transform * verts[ids[t + edge]] - Vector3(0, 0.0004, 0))
					var b := to_leaf * (grip.transform * verts[ids[t + (edge + 1) % 3]] - Vector3(0, 0.0004, 0))
					for y: float in [-0.0014, -0.0004, 0.0001, 0.0006, 0.0011, 0.0016, 0.0021]:
						if (a.y < y) == (b.y < y):
							continue
						var p := a.lerp(b, (y - a.y) / (b.y - a.y))
						if absf(p.x) < half.x and absf(p.z) < half.y:
							return false
	return true

func _run() -> void:
	var game = Run.instantiate()
	root.add_child(game)
	current_scene = game
	await _frames(66)
	var level := game.get_node_or_null("WakeRoom/Level")
	_check(is_instance_valid(level), "Formal run starts in the wake room")
	if level == null:
		quit(1)
		return
	_check(level.audit_report.ok and is_instance_valid(level.runtime), "Manifest passes unified runtime audit")
	if not level.audit_report.ok or not is_instance_valid(level.runtime):
		game.free()
		quit(1)
		return
	_check(level.get_parent().walls().size() >= 10 and level.get_parent().floors().size() >= 3, "Authored ArchBuilder shell covers all three spaces")
	_check(level._kit.letter is DeskNote3D, "Welcome message is an unfolded, printed sheet")
	_check(level.story.state.fired.has("opening_hint_move"), "W hint appears after waking")
	await _walk(&"move_up", 31)
	_check(level.story.state.fired.has("opening_hint_look") and level.story.state.fired.has("opening_hint_interact"), "Look and interaction hints follow movement to the desk")
	level._on_level_action("try_door", {})
	_check(not level._door.is_open and level.story.state.fired.has("opening_exit_missing_kit"), "Closed door responds with a missing-kit thought")
	level._on_level_action("take_letter", {})
	await _frames(33)
	_check(level.player.is_first_person() and level.player.state == level.player.EXAMINE and level._reading.get_node("ExamineHands").visible,
		"E lifts the note into the player's first-person two-handed view")
	_check(_grip_clearance(level._reading), "Both thumbs cover the upper margins and the supporting fingers sit under the paper with no grip intersections")
	_check(not level.story.get_var("opening.letter_held") and not level.runtime.is_interaction_active(), "Only reading controls are active until the note is kept or returned")
	var paper_before: Transform3D = level._reading.global_transform
	level.player.look(Vector2(35, -7))
	await _frames(3)
	_check(not paper_before.basis.is_equal_approx(level._reading.global_basis), "Mouse turns the actual sheet and its hand grips together")
	var preface: Label = level._reading.preface_layout
	var printed: Label = level._reading.front_layout
	var expected: String = level.story.book.cue("opening_letter_read").text_zh
	if "--lang=zh" not in OS.get_cmdline_user_args():
		expected = level.story.book.cue("opening_letter_read").text_en
	_check(preface != null and printed != null and preface.text.replace("\n\n— ", " — ") == expected
		and preface.get_theme_font("font") != printed.get_theme_font("font"), "Original porter message has its own handwriting above the print")
	for block: Label in [preface, printed, level._reading.back_layout]:
		_check(block != null and block.get_line_count() == block.get_visible_line_count()
			and block.get_global_rect().end.y < block.get_viewport_rect().size.y, "Each ink block fits on its printed side")
	for i in range(1, 9):
		var face: Label = level._reading.front_layout if i <= 4 else level._reading.back_layout
		_check(face != null and face.text.contains("%02d. " % i), "Public rule %02d is visible on its intended side" % i)
	_send_key(KEY_R)
	await _frames(38)
	_check(level._read_reverse_seen and is_equal_approx(level._flip, 1.0), "R turns the sheet to its printed back")
	for turn: float in [0.05, 0.1, 0.15, 0.25, 0.5, 0.75, 0.85, 0.9, 0.95, 1.0]:
		_check(_grip_clearance(level._reading, turn), "Grip stays clear during the turn at %.2f" % turn)
	_send_key(KEY_R)
	await _frames(38)
	_check(is_zero_approx(level._flip), "R returns to the front")
	_send_key(KEY_ESCAPE)
	await _frames(26)
	_check(level._reading == null and level._kit.letter.is_home() and not level.story.get_var("opening.letter_held"), "Esc returns the same sheet to its place without registering pickup")
	level._on_level_action("take_letter", {})
	await _frames(33)
	_send_key(KEY_E)
	await _frames(2)
	_check(level._kit.letter.taken and level.player.state == level.player.EXPLORE, "A second E keeps the sheet and restores exploration")
	level._on_level_action("take_lamp", {})
	level._on_level_action("try_door", {})
	_check(not level._door.is_open and level.story.state.fired.has("opening_exit_missing_watch"), "The thought names the sole missing item")
	level._on_level_action("take_watch", {})
	_check(level.story.get_var("opening.exit_ready") and level.player.held_watch != null and level.player.held_lantern != null, "All three pickups register and both instruments reach the hands")
	_check(level.player.allow_lamp_toggle and level.player.allow_watch_peek and level.player.allow_gaze_lower, "Progressive survival controls activate after collecting equipment")
	_send_key(KEY_R)
	await _frames(3)
	_check(not level.player.lantern_lit, "R toggles carried lantern off")
	_send_key(KEY_R)
	await _frames(3)
	_check(level.player.lantern_lit, "R toggles carried lantern back on")
	_send_key(KEY_T)
	await _frames(3)
	_check(level.story.get_var("watch.held") and level.dialogue_presenter != null, "T allows checking the pocket watch")
	_send_key(KEY_TAB)
	await _frames(3)
	_check(is_instance_valid(level._guide_panel), "Tab opens the 8-rule reference sheet")
	_send_key(KEY_ESCAPE)
	await _frames(3)
	_check(not is_instance_valid(level._guide_panel), "Esc closes the reference sheet without pausing progression")
	var idle_visit := "--idle-visit" in OS.get_cmdline_user_args()
	var lead := "--lead" in OS.get_cmdline_user_args()
	var reset_retry := "--reset-retry" in OS.get_cmdline_user_args()
	if idle_visit:
		var idle_f := 0
		while not level._idle_hale_called and idle_f < 600:
			await _frames(5)
			idle_f += 5
		_check(level._idle_hale_called and level._door.is_open, "Staying with the full kit for eight seconds makes Hale open the rest-room door")
		var enter_f := 0
		while not level._idle_hale_entered and enter_f < 600:
			await _frames(5)
			enter_f += 5
		_check(level._idle_hale_entered and level.story.state.fired.has("opening_hale_enters_room"), "Hale enters the room and says the note told him to meet his partner")
		if capture:
			_aim_at(level, level._hale.global_position + Vector3.UP * 1.3)
			await _frames(3)
		await _shot("01_hale_enters_room")
		var share_wait := 0
		while level.teammate_orders().is_empty() and share_wait < 300:
			await _frames(5)
			share_wait += 5
		_check(level.teammate_orders().size() == 1 and level.teammate_orders()[0].id == "share_note", "The idle-route introduction leads directly to sharing the rule sheet")
		level.on_teammate_order("share_note", {})
		_check(level._rules_shared and level._hale_task == "follow" and level.unlocked_flags.get("plate_available", false), "Sharing the rules in the room prepares Hale to follow and exposes the G-01 plate")
		level.player.spawn_at(Vector3(0, 0.02, -1.9), 0.0)
		var lock_f := 0
		while not level._door_locked and lock_f < 600:
			await _frames(5)
			lock_f += 5
		_check(level._door_locked and not level._door.is_open and level.story.get_var("opening.room_locked"),
			"Both leave together and the hinged door locks behind them (hale=%s goal=%s state=%d player=%s)" % [
				level._hale.global_position, level._hale.goal, level._hale.state, level.player.global_position])
	else:
		level._on_level_action("try_door", {})
		await _frames(38)
		_check(level._door.is_open and not level._door_locked, "All items release the hinged door, which waits for the player to leave")
		level.player.spawn_at(Vector3(0, 0.02, 0.8), 0.0)
		await _walk(&"move_up", 85)
		await _frames(40)
		_check(level.player.position.z < -1.0 and level._door_locked and level.story.get_var("opening.room_locked"), "Player clears the threshold and hears the physical door lock")
		await _walk(&"move_down", 90)
		_check(level.player.position.z < 0.0 and not level._door.is_open, "The locked door physically prevents a return")
	level.player.spawn_at(Vector3(0, 0.02, -5.95), -PI / 2)
	level.player.pitch = -0.05
	await _frames(12)
	_check(level.story.get_var("opening.route_stage") == 2 and level._said_hello, "Turning into the gallery reveals Hale in line of sight")
	level.player.spawn_at(Vector3(3.6, 0.02, -5.95), -PI / 2)
	await _frames(10)
	if not idle_visit:
		var contact := "opening_hale_lantern" if lead else "opening_hale_voice"
		var order := "opening_hale_lead" if lead else "opening_hale_hold"
		_check(level.teammate_orders().size() == 2, "Both ways to make contact are offered")
		level.on_teammate_order(order, {})
		_check(level._hale_task.is_empty(), "Orders cannot skip the introduction")
		level.on_teammate_order(contact, {})
		_check(level.story.get_var("hale.met") and level.teammate_orders().is_empty(), "Hale introduces himself before the orders appear")
		await _frames(185)
		var share_orders: Array = level.teammate_orders()
		_check(share_orders.size() == 1 and share_orders[0].id == "share_note", "Sharing the 8-rule note is offered before scouting orders")
		level.on_teammate_order("share_note", {})
		_check(level._rules_shared and level._hale.known_rules.has("04") and level._hale.known_rules.has("07"), "Hale receives and registers the 8-rule note")
		_check(level.teammate_orders().size() == 2, "Both scouting orders appear after sharing the note")
		level.on_teammate_order(order, {})
		_check(level._hale_task == ("lead" if lead else "hold"), "Selected order is accepted")
	level._on_level_action("enter_hall", {})
	_check(not level._leaving, "The hall cannot be entered before the prologue lock-chamber gate")
	if not idle_visit:
		var before: Vector3 = level._hale.position
		await _frames(100)
		_check(before.is_equal_approx(level._hale.position), "Hale stays at the lamp during the advance cue")
		await _frames(169)
		_check(before.is_equal_approx(level._hale.position) != lead, "Hale departs only when the chosen order permits it")
	level.player.spawn_at(Vector3(6.58, 0.02, -6.21), -PI / 2)
	level._on_level_action("verify_plate", {})
	_check(level._plate_verified, "The player checks the brass plate")
	await _frames(340)
	_check(not level.unlocked_flags.get("g02_unlocked", false), "G-02 remains locked until the G-01S side door is latched")
	if idle_visit:
		var reunion_f := 0
		while is_inf(level._reunited_at) and reunion_f < 900:
			await _frames(5)
			reunion_f += 5
		_check(not is_inf(level._reunited_at), "Hale follows the idle-route player back to the G-01 checkpoint")
	level.player.spawn_at(Vector3(7.4, 0.02, -6.6), 0.0)
	await _frames(6)
	level._on_level_action("shut_side_door", {})
	_check(level._side_door_latched and level._latch_g01s.closed_by_hand and level.unlocked_flags.get("g02_unlocked", false), "Latching G-01S side door unlocks G-02 storeroom")
	level._on_level_action("open_g02_door", {})
	await _frames(45)
	_check(level._door_g02.is_open, "G-02 door swings open")
	# Enter G-02 with lantern still lit -> Hale intervenes after ~2.6s anomaly warning (Rule 04)
	level.player.spawn_at(Vector3(12.8, 0.02, -5.5), -PI / 2)
	await _frames(190)
	_check(level.story.state.fired.has("opening_g02_entered") and level.story.state.fired.has("opening_g02_hale_save") and level._g02_cleared and level._hale_saved_player and not level.player.lantern_lit,
		"G-02 anomaly triggers Rule 04 and Hale steps in to extinguish the lantern")
	# G-03: order the brace, wait for Hale to take the opposite lever, then release together.
	level.player.spawn_at(Vector3(21.2, 0.02, -5.8), PI / 2)
	level._hale.global_position = Vector3(20.4, 0, -6.55)
	level._hale.state = level._hale.State.HOLD
	await _frames(2)
	level._on_level_action("g03_joint_release", {})
	_check(not level._g03_crisis and level.story.state.fired.has("opening_g03_brace_needed"), "The release pin explains that Hale must brace the counterweight first")
	level.on_teammate_order("brace_lever", {})
	_check(level._g03_braced, "Ordering Hale to brace counterweight starts him toward the opposite lever")
	level._on_level_action("g03_joint_release", {})
	_check(not level._g03_counterweight_ready() and level.story.state.fired.has("opening_g03_brace_arrival_needed"), "The pin waits until Hale has actually reached and held the opposite lever")
	var brace_f := 0
	while level._hale.global_position.distance_to(level.G03_HALE_BRACE) > 0.8 and brace_f < 360:
		await _frames(5)
		brace_f += 5
	level._on_level_action("g03_joint_release", {})
	_check(level._g03_counterweight_ready() and not level._g03_crisis and not level._latch_g01s.sprung,
		"Joint release seats the counterweight without starting the flood (ready=%s crisis=%s sprung=%s distance=%.2f)" % [
			level._g03_counterweight_ready(), level._g03_crisis, level._latch_g01s.sprung,
			level._hale.global_position.distance_to(level.G03_HALE_BRACE)])
	var climb_orders: Array = level.teammate_orders()
	_check(climb_orders.size() == 1 and climb_orders[0].id == "g03_climb_with_me", "After the puzzle, the player orders Hale up to the safe landing")
	level.on_teammate_order("g03_climb_with_me", {})
	level.player.spawn_at(level.SAFE_LANDING + Vector3(0.2, 0.05, 0), PI / 2)
	level._hale.global_position = level.SAFE_REST_POINT
	await _frames(10)
	_check(level._g03_safe_arrived and level.unlocked_flags.get("safe_rest_available", false), "Both reach the upper landing and the bench becomes available")
	var tide_before: float = level._g03_tide.env_tide_height(level.env_sys.elapsed)
	level._on_level_action("rest_safe", {})
	_check(level.story.get_var("opening.g03_rested") and not level._g03_crisis, "Sitting and resting starts the quiet phase without an immediate flood")
	await _frames(120)
	var tide_quiet: float = level._g03_tide.env_tide_height(level.env_sys.elapsed)
	_check(tide_quiet > tide_before and not level._g03_crisis, "White mist rises slowly while the pair rest")
	if capture:
		_aim_at(level, level._hale.global_position + Vector3.UP * 1.1)
		await _frames(3)
	await _shot("02_safe_landing_rest")
	var flood_f := 0
	while not level._g03_crisis and flood_f < 360:
		await _frames(5)
		flood_f += 5
	_check(level._g03_crisis and level._g03_tide._surge_tween != null and level._latch_g01s.sprung, "The flood accelerates, the side door springs open, and Hale stays waiting for an order")
	_check(level._g03_tide._mist.visible, "The white mist sheets are visible during the surge")
	if capture:
		_aim_at(level, Vector3(21.8, 1.2, -6.15))
		await _frames(150)
	await _shot("03_flood_surge_side_door")
	if reset_retry:
		level._trigger_prologue_reset("mist")
		await _frames(110)
		_check(level.story.state.fired.has("opening_prologue_reset_mist") and level.story.state.fired.has("opening_g03_hale_stop") == false, "The mist reset is spoken by a repeatable story cue")
		_check(not level._g03_crisis and level.story.get_var("opening.g03_crisis") == false and level._g03_tide._surge == -1.0, "Reset clears the surge and the crisis state")
		_check(not level.story.state.fired.has("opening_g03_safe_landing") and not level.story.state.fired.has("opening_g03_safe_rest") and not level.story.state.fired.has("opening_g03_flood_start"), "Reset rewinds the landing, rest, and flood cues")
		_check(level.interactable_nodes["g03_lever"].enabled and level.interactable_nodes["g03_safe_rest"].enabled and level.interactable_nodes["g03_bypass_wheel"].enabled, "Reset restores every G-03 interaction for another attempt")
		level.player.spawn_at(Vector3(21.2, 0.02, -5.8), PI / 2)
		level._hale.global_position = Vector3(20.4, 0, -6.55)
		level._hale.state = level._hale.State.HOLD
		await _frames(10)
		level.on_teammate_order("brace_lever", {})
		level._hale.global_position = level.G03_HALE_BRACE
		level._hale.state = level._hale.State.HOLD
		await _frames(2)
		level._on_level_action("g03_joint_release", {})
		_check(level._g03_counterweight_ready() and not level._g03_crisis, "The counterweight puzzle can be completed again after reset")
		level.on_teammate_order("g03_climb_with_me", {})
		_check(level._g03_withdraw_ordered, "The climb order is accepted again after reset")
		level.player.spawn_at(level.SAFE_LANDING + Vector3(0.2, 0.05, 0), PI / 2)
		level._hale.global_position = level.SAFE_REST_POINT
		await _frames(10)
		_check(level._g03_safe_arrived and level.unlocked_flags.get("safe_rest_available", false), "The second climb reopens the bench")
		level._on_level_action("rest_safe", {})
		var retry_f := 0
		while not level._g03_crisis and retry_f < 360:
			await _frames(5)
			retry_f += 5
		_check(level._g03_crisis and level._g03_tide._surge_tween != null, "The white mist surge replays after the retry")
	_check(not level._g03_hale_stopped and not level._g03_run_ordered, "The crisis first asks the player to order Hale to run")
	level.on_teammate_order("g03_run_with_me", {})
	var warning_f := 0
	while not level._g03_rule_warned and warning_f < 300:
		await _frames(5)
		warning_f += 5
	_check(level.story.state.fired.has("opening_g03_rule_warning") and level._g03_rule_mistake_at - level._g03_rule_warning_at >= 0.75, "A thought warns about Rule 07 with time enough to react")
	var panic_f := 0
	while not level._g03_panic_started and panic_f < 300:
		await _frames(5)
		panic_f += 5
	_check(level._g03_panic_started and level.story.state.fired.has("opening_g03_hale_panic_mistake"), "Hale forgets Rule 07 and starts toward the self-opened side door")
	var urgent: Array = level.teammate_orders()
	_check(urgent.size() == 1 and urgent[0].id == "stop" and bool(urgent[0].get("urgent", false)), "Urgent 'stop' hotspot overrides Hale's orders")
	if capture:
		_aim_at(level, level._hale.global_position + Vector3.UP * 1.2)
		await _frames(3)
		await _shot("04_urgent_stop")
	level.on_teammate_order("stop", {})
	await _frames(5)
	_check(level._g03_hale_stopped and level.unlocked_flags.get("bypass_ready", false), "Stopping Hale ends the Rule-07 wind-up and reveals the bypass wheel")
	level._on_level_action("g03_bypass_wheel", {})
	await _frames(15)
	_check(level.unlocked_flags.get("hall_available", false) and level._bulkhead.is_open, "Bypass wheel raises the Public Hall South Bulkhead")
	level._on_level_action("enter_hall", {})
	await _frames(15)
	_check(game._wake_room == null and game.phase == "camp", "Run hands off to the existing Public Hall")
	await _shot("05_hall_handoff")
	_check(game._story.var_of("opening.letter_held") and game._story.var_of("watch.held") and game._story.var_of("lamp.held") and game._story.var_of("hale.named"), "Letter, gear and Hale's introduction survive the scene transition")
	_check(game._story.var_of("opening.rules_shared") and game._story.var_of("opening.side_door_latched") and game._story.var_of("opening.g02_cleared") and game._story.var_of("opening.g03_safe") and game._story.var_of("opening.g03_rested") and game._story.var_of("opening.g03_evacuating") and game._story.var_of("opening.g03_hale_stopped") and game._story.var_of("player.from_wake_room"), "Prologue puzzle, rest, evacuation and stop flags carry into the Public Hall")
	_check(game._story.var_of("rules.held") and game._story.var_of("rules.read"), "Rule sheet and reverse-side progress carry into the hall")
	game.free()
	quit(1 if failures else 0)
