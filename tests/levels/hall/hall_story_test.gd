extends SceneTree
## The Public Hall plays the story script for real (Run.tscn, headless):
##   - the hall loads story scene public_hall at 03:38, the wake line plays, the corner shows
##     only place and time until Hale is met / things are picked up;
##   - bedside hotspots and Hale's orders come from the story state; picking things up hides them;
##   - the three-beat pendulum timing reads the real swing (presses at the bottom pass);
##   - the north door is barred without the lantern and opens the sortie with the kit.
##   Godot --headless --path . -s res://tests/levels/hall/hall_story_test.gd

const RunScene = preload("res://app/Run.tscn")
const Driver = preload("res://gameplay/crossing/HallStoryDriver.gd")
const R18n = preload("res://framework/ui/R18n.gd")

var failed := 0

func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	run.call_deferred()

func hotspot_ids(game, group_id: String) -> Array:
	for g in game.runtime.interactions.last_groups():
		if str(g.id) == group_id:
			return g.hotspots.map(func(h): return str(h.id))
	return []

## Bedside things are one group each (watch, lamp, copy, the next cot).
func bedside_ids(game) -> Array:
	var out: Array = []
	for gid in ["WakeWatch", "WakeLamp", "WakeRules", "NeighborCot"]:
		out.append_array(hotspot_ids(game, gid))
	return out

func wait_bottom(gothic, limit := 12.0) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		if gothic.pendulum_seconds_from_bottom() < 0.08:
			return true
		await process_frame
	return false

## Caption pacing on a bare driver: passive lines never queue, wait out a quiet gap, gaze does
## not charge while busy, and a player action replaces whatever is waiting / on screen.
func pacing() -> void:
	var d = Driver.new()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.global_position = Vector3(0, 1.6, 0)
	cam.look_at(Vector3(0, 1.0, -2.0))
	var pts := {"cot": Vector3(0, 0, 5), "rules": Vector3(0, 1.0, -2.0), "desk": Vector3(40, 1, 40),
		"pendulum": Vector3(80, 0, 80), "watch": Vector3(60, 1, 60), "lamp": Vector3(60, 1, 61)}
	d.begin("public_hall", pts)
	var feet := Vector3(0, 0, 5)
	var step := func(n: int, busy: bool) -> Array:
		var out: Array = []
		for i in n:
			var p: Dictionary = d.tick(0.1, cam, feet, busy)
			if not p.is_empty():
				out.append(p)
		return out
	d.engine.set_var("story.scene_s", 5.0)
	for quiet_line in ["wake_memory", "wake_woozy", "vault_church"]:
		d.engine.state.fired[quiet_line] = true  # keep the timer lines out of this check
	step.call(30, true)
	check(not d.engine.state.fired.has("rules_glance") and not d.has_pending(), "a gaze while a caption shows is neither played nor queued")
	var got: Array = step.call(12, false)
	check(got.size() == 1 and got[0].id == "rules_glance" and bool(got[0].passive), "once clear, holding the gaze ~1 s plays it (%s)" % str(got.map(func(p): return p.id)))
	# An action right after: its line replaces the passive one at once.
	d.interact("watch")
	var now: Dictionary = d.tick(0.016, cam, feet, true)
	check(str(now.get("id", "")) in ["watch_take", "watch_take_blank"] and bool(now.get("replace", false)), "E on the watch replaces the caption on screen at once (%s)" % str(now.get("id", "")))
	check(str(got[0].get("trigger", "")) == "gaze rules" and str(now.get("trigger", "")) == "interact watch", "posts name the trigger that set them off (%s / %s)" % [str(got[0].get("trigger", "")), str(now.get("trigger", ""))])
	# A passive line dropped before it reached the screen never happened: rolled back and unfired.
	d.engine.state.fired.erase("rules_glance")
	d.engine.fire("gaze", "rules", false)
	check(d.has_pending() and d.engine.state.fired.has("rules_glance"), "a glance line waits in the queue")
	d.interact("lamp")
	check(not d.engine.state.fired.has("rules_glance"), "an action drops the unseen glance line and unfires it so it can play later")
	now = d.tick(0.016, cam, feet, true)
	check(now.get("id", "").begins_with("lamp_take") and not d.has_pending(), "a second E right away replaces the first instead of queueing behind it")
	# Quiet gap: after the bar clears, a passive line waits PASSIVE_QUIET before it may speak.
	cam.look_at(Vector3(0, 1.0, -2.0))
	d.engine.state.fired.erase("rules_glance")
	d.engine.set_var("story.quiet_s", 0.0)
	got = step.call(20, false)
	check(got.is_empty(), "within the quiet gap a glance says nothing")
	got = step.call(20, false)
	check(got.size() == 1 and got[0].id == "rules_glance", "after the gap the glance may speak again (%s, quiet %.1f)" % [str(got.map(func(p): return p.id)), float(d.engine.get_var("story.quiet_s"))])
	d.stop()
	cam.queue_free()

## World-space AABB of every mesh under `node` (the prop as it stands in the hall).
func world_box(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func run() -> void:
	var game = RunScene.instantiate()
	root.add_child(game)
	await frames(4)
	var story = game._story
	check(story.active and story.engine.state.scene == "public_hall", "the hall loads story scene public_hall")
	check(story.engine.state.fired.has("wake_where"), "with the opening skipped (headless), the wake line has played")
	check(story.engine.clock_text() == "03:38", "the story clock starts at 03:38")
	game._update_story_readout(true)
	check(game._hud.status_label.text == "" and game._hud.kit_label.text == "", "the corner shows no partner and no kit before meeting / picking up")
	game.runtime.refresh_interactions()
	var bedside: Array = bedside_ids(game)
	check("wake_watch" in bedside and "wake_lamp" in bedside and "wake_rules" in bedside and "neighbor_bed" in bedside, "bedside offers watch, lamp, copy and the next cot (%s)" % str(bedside))
	check(hotspot_ids(game, "WakeBedside").is_empty() and hotspot_ids(game, "WakeWatch") == ["wake_watch"], "one bedside thing per group, not one bundle")
	for name in ["WakeWatch", "WakeRules", "WakeBedLamp", "WakeBedsideCabinet", "WakeFootChest"]:
		check(game.room_view.find_child(name, true, false) != null, "the bedside %s is a scene node" % name)
	var cab_box := world_box(game.room_view.find_child("WakeBedsideCabinet", true, false) as Node3D)
	var watch_box := world_box(game.room_view.find_child("WakeWatch", true, false) as Node3D)
	var book_box := world_box(game.room_view.find_child("WakeRules", true, false) as Node3D)
	check(cab_box.size.x >= 0.7 or cab_box.size.z >= 0.7, "the bedside cabinet is a full-size one (%s)" % str(cab_box.size))
	check(absf(cab_box.end.y - 0.67) < 0.08, "the cabinet top sits at 0.6-0.7 m (%.2f)" % cab_box.end.y)
	check(maxf(watch_box.size.x, watch_box.size.z) >= 0.12, "the pocket watch reads from the third person: >= 12 cm across incl. chain (%s)" % str(watch_box.size))
	check(maxf(book_box.size.x, book_box.size.z) >= 0.3 and book_box.size.y < 0.05, "the rules copy is a hand-sized booklet (%s)" % str(book_box.size))
	check(abs(watch_box.position.y - cab_box.end.y) < 0.03 and abs(book_box.position.y - cab_box.end.y) < 0.03, "watch and booklet rest on the cabinet top")
	check(not watch_box.grow(-0.01).intersects(book_box.grow(-0.01)), "the watch and the booklet do not overlap")
	check(game.teammate_orders().map(func(o): return o.id) == ["greet"], "before meeting, Hale's only order is to walk up")
	check(not game.handbook and not game._hud.visible_buttons(false).any(func(b): return "Hale" in str(b) or "手册" in str(b)), "no sortie or manual button names the unseen before the first sortie (%s)" % str(game._hud.visible_buttons(false)))
	var tag := game.hall_hale.get_node("HaleTag") as Label3D
	check(not tag.visible, "Hale's name tag is hidden before he says his name")

	game._story_interact("watch")
	game._story_interact("lamp")
	await frames(2)
	game.runtime.refresh_interactions()
	bedside = bedside_ids(game)
	check(not "wake_watch" in bedside and not "wake_lamp" in bedside and "wake_rules" in bedside, "picked-up things leave the bedside (%s)" % str(bedside))
	var watch_model := game.room_view.find_child("WakeWatch", true, false) as Node3D
	check(watch_model != null and not watch_model.visible, "the watch model leaves the cabinet once taken")
	var lamp := game.room_view.find_child("WakeBedLamp", true, false) as Node3D
	check(lamp == null or not lamp.visible, "the bedside lantern model is gone once carried")
	game._update_story_readout(true)
	check(R18n.pick("怀表", "Pocket watch") in game._hud.kit_label.text and R18n.pick("提灯", "lantern") in game._hud.kit_label.text, "the corner lists what is carried (%s)" % game._hud.kit_label.text)

	game.on_teammate_order("greet", {})
	check(bool(story.var_of("hale.met")), "walking up to Hale meets him")
	var orders: Array = game.teammate_orders().map(func(o): return o.id)
	check("say:ask_who" in orders and "say:ask_what" in orders and not "depart_north" in orders, "Hale's orders become the script's choices; no 'go to the door' before there is a reason (%s)" % str(orders))
	game.on_teammate_order("say:ask_what", {})
	check(bool(story.var_of("hale.offered_test")), "asking what he was looking at unlocks the timing")
	orders = game.teammate_orders().map(func(o): return o.id)
	check(orders == ["hear"], "while his answer is still owed the menu is closed: E only hears him out (%s)" % str(orders))
	game.on_teammate_order("hear", {})
	var heard := false
	for i in 30:
		await process_frame
		for e in game.dialogue_presenter.captions.entries.values():
			heard = heard or str(e.get("id", "")) in ["ask_what_plain", "ask_what_plain_named"]
	check(heard, "'hear him out' puts his reply on screen at once")
	var reopened := 0.0
	while game.teammate_orders().map(func(o): return o.id) == ["hear"] and reopened < 3.0:
		await process_frame
		reopened += 1.0 / 60.0
	orders = game.teammate_orders().map(func(o): return o.id)
	if orders == ["hear"]:
		# His answer comes in two lines: hear the second one out too.
		game.on_teammate_order("hear", {})
		reopened = 0.0
		while game.teammate_orders().map(func(o): return o.id) == ["hear"] and reopened < 3.0:
			await process_frame
			reopened += 1.0 / 60.0
		orders = game.teammate_orders().map(func(o): return o.id)
	check(not "depart_north" in orders and not "say:ask_what" in orders and not "hear" in orders, "once his reply has been seen the menu reopens: no door order, the answered question closed (%s)" % str(orders))
	await frames(2)
	check(tag.visible and story.engine.speaker_name("hale") == R18n.pick("霍铎", "Hale"), "after 'I'm Hale' the tag and captions use his name")

	game._story_interact("pendulum")
	check(game._pendulum_measuring, "E on the pendulum starts the three-beat timing")
	var gothic = game.room_view.find_child("PublicHallGothic", true, false)
	await frames(1)
	game.runtime.refresh_interactions()
	check(hotspot_ids(game, "FoucaultPendulum").is_empty(), "while timing, no pin label sits over the bob")
	var ring: Control = game._timing_ring
	check(ring != null and ring.visible, "the timing ring is up, right of centre")
	while game._now() - game._timing_started_at < game.TIMING_ENTRY_GUARD + 0.02:
		await process_frame
	# One good beat, then a near miss: Hale corrects, the beat already taken is kept.
	check(await wait_bottom(gothic), "bob reaches the bottom for the first beat")
	game._pendulum_tap()
	check(game._timing_taps.size() == 1, "a press at the bottom counts a beat")
	while gothic.pendulum_signed_seconds_from_bottom() > -0.25 or gothic.pendulum_signed_seconds_from_bottom() < -0.5:
		await process_frame
	while gothic.pendulum_signed_seconds_from_bottom() < -0.2:
		await process_frame
	var fails_before := int(story.var_of("pendulum.fails"))
	game._pendulum_tap()
	check(int(story.var_of("pendulum.fails")) == fails_before + 1 and game._timing_taps.size() == 1, "a near miss: Hale corrects and the beat already taken is kept")
	while gothic.pendulum_seconds_from_bottom() < 1.0:
		await process_frame
	game._pendulum_tap()
	check(int(story.var_of("pendulum.fails")) == fails_before + 1 and game._timing_taps.size() == 1, "a stray tap far from the bottom is only marked, not a miss")
	for beat in 2:
		check(await wait_bottom(gothic), "bob reaches the bottom for beat %d" % (beat + 1))
		game._pendulum_tap()
		while gothic.pendulum_seconds_from_bottom() < 0.6:
			await process_frame
	check(game.pendulum_measured and is_equal_approx(game.pendulum_measured_sec, 8.1), "three presses at the bottom passes measure 8.1 s (%.1f)" % game.pendulum_measured_sec)
	check(bool(story.var_of("pendulum.timed")) and not game._pendulum_measuring, "the story hears the success and timing ends")

	# Door: Hale first says why this door and that he comes along (never a silent cut); then,
	# without the copy, one soft reminder; then it opens.
	story.engine.set_var("hale.urged", false)
	game._attempt_north_door()
	await frames(2)
	check(game.phase == "camp" and not bool(story.var_of("hale.urged")) and story.owes_lines(), "while his reply to the timing is still owed the door does not even try")
	var owed_wait := 0.0
	while story.owes_lines() and owed_wait < 20.0:
		await process_frame
		owed_wait += 1.0 / 60.0
	story.engine.set_var("story.scene_s", float(story.var_of("story.scene_s")) + game.DOOR_BLOCK_MAX)
	game._attempt_north_door()
	await frames(2)
	check(game.phase == "camp" and bool(story.var_of("hale.urged")) and story.engine.state.fired.has("door_urge"), "before any door opens Hale says the only way out is this door and he is coming along")
	story.engine.set_var("story.scene_s", float(story.var_of("story.scene_s")) + game.DOOR_BLOCK_MAX)
	game._attempt_north_door()
	await frames(2)
	check(game.phase == "camp" and bool(story.var_of("north_gate.warned")), "without the booklet Hale stops you once")
	game._attempt_north_door()
	await frames(3)
	check(game.phase == "camp", "a double-tap right after Hale's bar cannot skip what he is saying")
	story.engine.set_var("story.scene_s", float(story.var_of("story.scene_s")) + game.DOOR_BLOCK_MAX)
	game._attempt_north_door()
	await frames(3)
	check(game.phase == "first_expedition", "pushing again opens the north door into the first sortie (%s)" % game.phase)

	# Walking away from the pendulum while timing auto-puts the watch away (freeing E for the door).
	var anchors: Dictionary = game.room_view.hall_opening_anchors()
	game.phase = "camp"
	game.room_view._player.position = anchors.pendulum + Vector3(0.0, 0.0, 2.0)
	game._start_pendulum_timing()
	check(game._pendulum_measuring and game._pendulum_timing_started_near, "timing started near the pendulum")
	game.room_view._player.position = anchors.gate
	await frames(2)
	check(not game._pendulum_measuring and not bool(story.var_of("pendulum.timing")), "walking away to the north gate auto-stops pendulum timing")

	# Zone cancellation: leaving west wing while busy then stepping back in cancels pending enter left_wing.
	var zd = Driver.new()
	zd.begin("public_hall", {"cot": Vector3.ZERO, "pendulum": Vector3(12.0, 0.0, 0.0)})
	var zcam := Camera3D.new()
	zcam.position = Vector3(0.0, 1.6, 0.0)
	root.add_child(zcam)
	zcam.look_at(Vector3(0.0, 1.6, -2.0))
	zd.tick(0.1, zcam, Vector3(Driver.WING_EXIT_DX + 1.0, 0.0, 0.0), true)  # leave wing while busy
	zd.tick(0.1, zcam, Vector3(0.5, 0.0, 0.0), true)  # step back to bedside while busy
	var late := []
	for _i in 35:
		var post: Dictionary = zd.tick(0.1, zcam, Vector3(0.5, 0.0, 0.0), false)
		if not post.is_empty():
			late.append(post.id)
	check(not ("vault_church" in late), "stepping back into west wing cancels pending vault_church (%s)" % str(late))
	zcam.queue_free()

	# Taking the rules copy opens the manual (fresh hall: it changes what the door script says).
	var rgame = RunScene.instantiate()
	root.add_child(rgame)
	await frames(4)
	rgame._story_interact("rules")
	await frames(3)
	check(rgame.handbook and rgame.modal == "guide", "taking the rules copy opens the manual at once (modal=%s)" % rgame.modal)
	var rule_labels := 0
	for child in rgame._hud.sheet.get_children():
		if child is Label and (child as Label).text.length() > 3 and (child as Label).text.substr(0, 4).match("0? /"):
			rule_labels += 1
	check(rule_labels == 8, "the open manual lists the eight rules (%d)" % rule_labels)
	check(rgame._story.engine.state.fired.has("rules_open"), "the thought that answers taking the copy fires")
	for i in 20:
		await frames(5)
		if rgame.dialogue_presenter.has_active_caption():
			break
	check(rgame.dialogue_presenter.has_active_caption() and rgame.modal == "guide", "the thought still reaches the subtitle while the manual is open")
	rgame._close()
	check(rgame.modal == "", "closing the manual returns to the game")

	rgame.queue_free()

	await pacing()
	print("HALL_STORY_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
