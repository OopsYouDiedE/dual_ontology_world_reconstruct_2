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
	_check(level.get_parent().walls().size() >= 10 and level.get_parent().floors().size() >= 3, "Authored ArchBuilder shell covers all three spaces")
	_check(level._kit.letter is DeskNote3D, "Welcome message is an unfolded, printed sheet")
	_check(level.story.state.fired.has("opening_hint_move"), "W hint appears after waking")
	await _walk(&"move_up", 31)
	_check(level.story.state.fired.has("opening_hint_look") and level.story.state.fired.has("opening_hint_interact"), "Look and interaction hints follow movement to the desk")
	level._on_level_action("try_door", {})
	_check(not level._door.is_open and level.story.state.fired.has("opening_exit_missing_kit"), "Closed door responds with a missing-kit thought")
	for id in ["letter", "lamp"]:
		level._on_level_action("take_" + id, {})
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
	level.on_teammate_order("opening_hale", {})
	_check(level.story.get_var("hale.met") and level.unlocked_flags.get("hall_available", false), "Hale introduces himself and reveals the hall exit")
	level._on_level_action("enter_hall", {})
	await _frames(15)
	_check(game._wake_room == null and game.phase == "camp", "Run hands off to the existing Public Hall")
	_check(game._story.var_of("opening.letter_held") and game._story.var_of("watch.held") and game._story.var_of("lamp.held") and game._story.var_of("hale.named"), "Letter, gear and Hale's introduction survive the scene transition")
	game.free()
	quit(1 if failures else 0)
