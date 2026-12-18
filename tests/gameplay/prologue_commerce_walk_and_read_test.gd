extends SceneTree
const Preview := preload("res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn")
const Catalog := preload("res://framework/documents/NewspaperCatalog.gd")
var failures := 0
var assertions := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	assertions += 1
	print("PASS " if ok else "FAIL ", message)
	if not ok: failures += 1

func run() -> void:
	for hero in ["detective", "quer"]:
		var preview := Preview.instantiate()
		root.add_child(preview)
		var actor: ShoulderPlayer3D = preview._start_player(hero)
		var stage := preview.get_node("Prologue")
		var counter := stage.get_node("PreviewStreetCounter")
		var wallet: RefCounted = counter.seller
		check(actor.position.is_equal_approx(Vector3(0.0, 0.12, -2.5)), hero + " original spawn")
		if "--read-only" not in OS.get_cmdline_user_args():
			var beats: Array[String] = []
			stage.prologue_beat_reached.connect(func(id: String) -> void:
				if id != "airship_first_lookup":
					beats.append(id))
			actor.global_position = Vector3(93.0, 18.05, -39.5)
			for _f in range(6):
				await physics_frame
			beats.clear()
			for destination in [Vector2(101.0, -39.5), Vector2(120.0, -36.0), Vector2(172.0, -36.0), Vector2(204.0, -36.0)]:
				var reached := await walk_to(actor, destination, hero)
				check(reached, "%s continuously reached waypoint %s" % [hero, destination])
				if not reached: break
			print("BEATS ",hero," ",beats," ",actor.position)
			check(beats == ["beat_s8_press_pavilion", "beat_s9_ceremonial_bridge", "beat_s10_tower_forecourt"], hero + " all upper-avenue location triggers in order")
			check(actor.position.x >= 203.0 and wallet.balance_fen == 8 and wallet.list_offers()[&"press"].stock == 2, hero + " reached door with zero purchases")
			preview.queue_free()
			await process_frame
			preview = Preview.instantiate()
			root.add_child(preview)
			actor = preview._start_player(hero)
			stage = preview.get_node("Prologue")
			counter = stage.get_node("PreviewStreetCounter")
		# Fresh stage for deterministic reading; the walking actor is never teleported.
		actor.global_position = Vector3(99.2, 18.05, -39.5)
		await physics_frame
		check(counter.open_counter(), hero + " can access market")
		var button: Button = counter.find_child("press", true, false)
		button.pressed.emit()
		counter.close_counter()
		var hud := actor.get_node("InventoryHud") as InventoryHud
		var reader := actor.get_node("NewspaperReaderOverlay") as NewspaperReaderOverlay
		hud.set_menu_open(true)
		await process_frame
		var grid := hud.find_child("PocketGridView", true, false) as Control
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = Vector2(12, 12)
		click.pressed = true
		click.double_click = true
		grid._gui_input(click)
		check(reader.is_open() and reader.get_current_issue().issue_id == Catalog.ISSUE_JIANGHAI_CHRONICLE_2891, hero + " actual pocket grid opens same purchased issue")
		var escape := InputEventKey.new()
		escape.pressed = true
		escape.keycode = KEY_ESCAPE
		escape.physical_keycode = KEY_ESCAPE
		Input.parse_input_event(escape)
		Input.flush_buffered_events()
		await process_frame
		check(not reader.is_open() and hud.is_menu_open(), hero + " Escape closes reader back to bag")
		hud.find_child("CloseInventoryButton", true, false).pressed.emit()
		var guard := root.get_node("WindowFocusMouseGuard")
		check(not hud.is_menu_open() and not guard.has_modal(), hero + " bag closes without leaving a modal")
		var reading_end := actor.global_position
		actor.yaw = -PI/2.0
		Input.action_press("move_up")
		for i in 24: await physics_frame
		Input.action_release("move_up")
		check(actor.global_position.distance_to(reading_end) > 0.35, hero + " actual movement resumes after reading")
		preview.queue_free()
		await process_frame
	print("Continuous walk/read: ", assertions, " checks; failures=", failures)
	quit(0 if failures == 0 else 1)

func walk_to(actor: ShoulderPlayer3D, goal: Vector2, hero: String) -> bool:
	var initial := Vector2(actor.position.x, actor.position.z)
	var ticks := ceili(initial.distance_to(goal) * 60 / 1.3) + 120
	var last := initial
	var stall := 0
	Input.action_press("move_up")
	for frame in ticks:
		var here := Vector2(actor.position.x, actor.position.z)
		var left := goal - here
		if left.length() < 0.19:
			Input.action_release("move_up")
			await physics_frame
			return actor.position.y > -0.2
		actor.yaw = atan2(-left.x, -left.y)
		if frame % 60 == 0:
			stall = stall + 1 if here.distance_to(last) < 0.14 else 0
			last = here
			if stall >= 3: break
		if actor.position.y < -1: break
		await physics_frame
	Input.action_release("move_up")
	print("ROUTE BLOCK ",hero," goal ",goal," actual ",actor.position," grounded=",actor.is_on_floor())
	return false
