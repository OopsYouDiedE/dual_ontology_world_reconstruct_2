extends SceneTree
## Run with --headless --fixed-fps 60 --script <this file> -- --play-intro --no-rule-save --lang=en.

const Run := preload("res://app/Run.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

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
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	current_scene.get_node("WakeRoom/Level")._input(event)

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
	_check(level._kit.letter.taken and level.player.state == level.player.EXPLORE, "A second E keeps the sheet and restores exploration")
	level._on_level_action("take_lamp", {})
	level._on_level_action("try_door", {})
	_check(not level._door.is_open and level.story.state.fired.has("opening_exit_missing_watch"), "The thought names the sole missing item")
	level._on_level_action("take_watch", {})
	_check(level.story.get_var("opening.exit_ready") and level.player.held_watch != null and level.player.held_lantern != null, "All three pickups register and both instruments reach the hands")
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
	var lead := "--lead" in OS.get_cmdline_user_args()
	var contact := "opening_hale_lantern" if lead else "opening_hale_voice"
	var order := "opening_hale_lead" if lead else "opening_hale_hold"
	_check(level.teammate_orders().size() == 2, "Both ways to make contact are offered")
	level.on_teammate_order(order, {})
	_check(level._hale_task.is_empty(), "Orders cannot skip the introduction")
	level.on_teammate_order(contact, {})
	_check(level.story.get_var("hale.met") and level.teammate_orders().is_empty(), "Hale introduces himself before the orders appear")
	await _frames(183)
	_check(level.teammate_orders().size() == 2, "Both scouting orders are offered")
	level.on_teammate_order(order, {})
	_check(level._hale_task == ("lead" if lead else "hold"), "Selected order is accepted")
	level._on_level_action("enter_hall", {})
	_check(not level._leaving, "The hall cannot be entered before a verified rendezvous")
	var before: Vector3 = level._hale.position
	await _frames(100)
	_check(before.is_equal_approx(level._hale.position), "Hale stays at the lamp during the advance cue")
	await _frames(169)
	_check(before.is_equal_approx(level._hale.position) != lead, "Hale departs only when the chosen order permits it")
	level.player.spawn_at(Vector3(6.58, 0.02, -6.21), -PI / 2)
	level._on_level_action("verify_plate", {})
	_check(level._plate_verified, "The player checks the brass plate")
	if not lead:
		_check(not level.unlocked_flags.get("hall_available", false), "Scouting is followed by a rendezvous")
	await _frames(340)
	_check(level.unlocked_flags.get("hall_available", false), "Verified plate and both people present unlock the hall")
	level._on_level_action("enter_hall", {})
	await _frames(15)
	_check(game._wake_room == null and game.phase == "camp", "Run hands off to the existing Public Hall")
	_check(game._story.var_of("opening.letter_held") and game._story.var_of("watch.held") and game._story.var_of("lamp.held") and game._story.var_of("hale.named"), "Letter, gear and Hale's introduction survive the scene transition")
	_check(game._story.var_of("rules.held") and game._story.var_of("rules.read"), "Rule sheet and reverse-side progress carry into the hall")
	game.free()
	quit(1 if failures else 0)
