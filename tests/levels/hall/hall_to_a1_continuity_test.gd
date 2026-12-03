extends SceneTree
## Regression tests for Hall -> A1 (Expedition) continuity & north-door inventory checks
## covering the human.mp4 (skipped rules / unnamed / skipped pendulum) and chaotic.mp4
## (unlocked 霍铎 in hall -> entered A1) scenarios.

const RunScene := preload("res://app/Run.tscn")
const StoryScript := preload("res://gameplay/screenplay/AcademyStoryScript.gd")
const R18n := preload("res://framework/ui/R18n.gd")

var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

## Let Hale finish the bar at the door (a push right after it is ignored as a double-tap) and
## every line still owed reach the screen.
func _wait_door(game) -> void:
	var waited := 0.0
	while game._story.owes_lines() and waited < 40.0:
		await process_frame
		waited += 1.0 / 60.0
	var eng = game._story.engine
	eng.set_var("story.scene_s", float(eng.get_var("story.scene_s")) + game.DOOR_BLOCK_MAX + 0.1)
	await frames(1)

func _ids(posts: Array) -> Array:
	return posts.map(func(p): return p.id)

func run() -> void:
	R18n.set_locale("zh")

	# 1. Inventory-accurate door kit reminders
	# 1a. Lamp + Watch held, missing ONLY rules -> reminder mentions booklet, NOT watch
	var e := StoryScript.engine()
	e.load_scene("public_hall")
	e.set_var("lamp.held", true)
	e.set_var("watch.held", true)
	e.set_var("rules.held", false)
	e.set_var("player.knows_gravity", true)  # Hale has briefed already (door_brief)
	e.set_var("hale.urged", true)  # …and has said they go out through this door together
	var r1 := e.fire("event", "door_try")
	check(_ids(r1) == ["door_kit_reminder"] and ("薄册子" in r1[0].text) and not ("怀表" in r1[0].text),
		"lamp+watch held, missing rules: reminder asks only about booklet (%s)" % (r1[0].text if not r1.is_empty() else ""))

	# 1b. Lamp + Rules held, missing ONLY watch -> reminder mentions watch, NOT booklet
	e = StoryScript.engine()
	e.load_scene("public_hall")
	e.set_var("lamp.held", true)
	e.set_var("watch.held", false)
	e.set_var("rules.held", true)
	e.set_var("player.knows_gravity", true)  # Hale has briefed already (door_brief)
	e.set_var("hale.urged", true)  # …and has said they go out through this door together
	var r2 := e.fire("event", "door_try")
	check(_ids(r2) == ["door_kit_reminder_watch"] and ("怀表" in r2[0].text) and not ("薄册子" in r2[0].text),
		"lamp+rules held, missing watch: reminder asks only about watch (%s)" % (r2[0].text if not r2.is_empty() else ""))

	# 1c. Only lamp held, missing BOTH -> reminder mentions both watch and booklet
	e = StoryScript.engine()
	e.load_scene("public_hall")
	e.set_var("lamp.held", true)
	e.set_var("watch.held", false)
	e.set_var("rules.held", false)
	e.set_var("player.knows_gravity", true)  # Hale has briefed already (door_brief)
	e.set_var("hale.urged", true)  # …and has said they go out through this door together
	var r3 := e.fire("event", "door_try")
	check(_ids(r3) == ["door_kit_reminder_both"] and ("怀表" in r3[0].text) and ("薄册子" in r3[0].text),
		"only lamp held: reminder asks about both watch and booklet (%s)" % (r3[0].text if not r3.is_empty() else ""))

	# 2. Speedrun (human.mp4): lamp + watch, no booklet, never talked to Hale -> push 1: Hale
	#    briefs (name, gravity, mist); push 2: booklet reminder; push 3: A1, knowing all of it.
	var game := RunScene.instantiate()
	root.add_child(game)
	await frames(3)
	game._story_interact("watch")
	game._story_interact("lamp")
	await frames(1)
	game._attempt_north_door()
	await frames(2)
	check(game.first_sortie == null and game._story.engine.state.fired.has("door_brief"), "speedrun: 1st push -> Hale briefs, door stays shut")
	await _wait_door(game)
	game._attempt_north_door()
	await frames(2)
	check(game.first_sortie == null and bool(game._story.var_of("north_gate.warned")), "speedrun: 2nd push -> booklet reminder")
	await _wait_door(game)
	game._attempt_north_door()
	await frames(6)
	var a1 = game.first_sortie
	check(a1 != null, "speedrun: 3rd push enters first expedition")
	if a1 != null:
		var lvl = a1.get_node("Level") if a1.has_node("Level") else a1
		check(lvl.hall_hale_named == true and lvl.hall_knows_gravity == true and lvl.hall_rules_held == false,
			"speedrun: expedition receives the briefed context (named=%s, gravity=%s, rules=%s)" % [str(lvl.hall_hale_named), str(lvl.hall_knows_gravity), str(lvl.hall_rules_held)])
		check(lvl.hale_display_name() == "霍铎", "speedrun: Hale introduced himself at the door (%s)" % lvl.hale_display_name())
	game.queue_free()
	await frames(3)

	# 2b. Timed the pendulum alone, never asked his name -> no brief; he stays '那人' in North Wing.
	var game1 := RunScene.instantiate()
	root.add_child(game1)
	await frames(3)
	game1._story_interact("watch")
	game1._story_interact("lamp")
	game1._story.engine.set_var("player.knows_gravity", true)
	await frames(1)
	game1._attempt_north_door()
	await frames(2)
	check(game1.first_sortie == null and game1._story.engine.state.fired.has("door_urge") and not game1._story.engine.state.fired.has("door_brief"),
		"solo-timed: no brief, but Hale first says why this door and that he comes along")
	await _wait_door(game1)
	game1._attempt_north_door()
	await frames(2)
	check(game1.first_sortie == null and bool(game1._story.var_of("north_gate.warned")), "solo-timed: then the booklet reminder")
	await _wait_door(game1)
	game1._attempt_north_door()
	await frames(6)
	var a1s = game1.first_sortie
	check(a1s != null, "solo-timed: the next push enters first expedition")
	if a1s != null:
		var lvls = a1s.get_node("Level") if a1s.has_node("Level") else a1s
		if a1s.has_node("Level"):
			var h_ui = lvls.hale.get_node_or_null("TeammateInteractable")
			check(lvls.hall_hale_named == false and lvls.hale_display_name() == "那人" and h_ui != null and h_ui.title_zh == "那人",
				"unnamed companion stays '那人' in North Wing (display=%s, ui=%s)" % [lvls.hale_display_name(), h_ui.title_zh if h_ui != null else ""])
			var start_entry: Dictionary = lvls.dialogue_presenter.captions.entries.get("那人", {})
			var start_text: String = str(start_entry.get("prefix", "")) + str(start_entry.get("text", "")) if start_entry.has("text") else ""
			check(start_entry.get("id", "") == "n01_enter_cue" and start_text.begins_with("那人："),
				"North Wing start caption is spoken by '那人' (%s)" % start_text)
		else:
			check(a1s.hall_hale_named == false and a1s.hale_display_name() == "那人" and a1s.hale_ix.title_zh == "那人",
				"unnamed companion stays '那人' in A1 (display=%s, ix=%s)" % [a1s.hale_display_name(), a1s.hale_ix.title_zh])
			check("那人" in a1s.polish.hale_brief.text and not ("Hale" in a1s.polish.hale_brief.text),
				"A1 top-left HUD shows '那人' without 'Hale' (%s)" % a1s.polish.hale_brief.text)
			var start_entry: Dictionary = a1s.captions.entries.get("Hale", {})
			var start_text: String = start_entry.get("label").text if start_entry.has("label") else ""
			check(start_entry.get("id", "") == "start" and start_text.begins_with("那人："),
				"A1 start caption is spoken by '那人' (%s)" % start_text)
	game1.queue_free()
	await frames(3)

	# 3. chaotic.mp4 scenario: unlocked 霍铎 + knows gravity + full kit -> enter North Wing
	var game2 := RunScene.instantiate()
	root.add_child(game2)
	await frames(3)
	game2._story_interact("watch")
	game2._story_interact("lamp")
	game2._story_interact("rules")
	game2._story.engine.set_var("hale.met", true)
	game2._story.choose("ask_who")
	game2._story.choose("ask_what")
	await frames(2)
	game2._attempt_north_door()
	await frames(2)
	check(game2.first_sortie == null, "chaotic.mp4: the door waits while Hale's replies are still owed")
	await _wait_door(game2)
	game2._attempt_north_door()
	await frames(2)
	check(game2.first_sortie == null and bool(game2._story.var_of("hale.urged")), "chaotic.mp4: before leaving Hale says the only way out is this door, together")
	await _wait_door(game2)
	game2._attempt_north_door()
	await frames(6)
	var a1b = game2.first_sortie
	check(a1b != null, "chaotic.mp4: full kit enters first expedition once that is said")
	if a1b != null:
		var lvlb = a1b.get_node("Level") if a1b.has_node("Level") else a1b
		if a1b.has_node("Level"):
			var h_uib = lvlb.hale.get_node_or_null("TeammateInteractable")
			check(lvlb.hall_hale_named == true and lvlb.hall_knows_gravity == true and lvlb.hall_rules_held == true,
				"chaotic.mp4: North Wing receives named=true, gravity=true, rules=true")
			check(lvlb.hale_display_name() == "霍铎" and h_uib != null and h_uib.title_zh == "霍铎",
				"chaotic.mp4: North Wing keeps Chinese name '霍铎' (display=%s, ui=%s)" % [lvlb.hale_display_name(), h_uib.title_zh if h_uib != null else ""])
			var start_entry2: Dictionary = lvlb.dialogue_presenter.captions.entries.get("霍铎", {})
			var start_text2: String = str(start_entry2.get("prefix", "")) + str(start_entry2.get("text", "")) if start_entry2.has("text") else ""
			check(start_entry2.get("id", "") == "n01_enter_cue" and start_text2.begins_with("霍铎：") and not ("备用源核" in start_text2) and not ("八秒" in start_text2),
				"chaotic.mp4: North Wing start caption is spoken by '霍铎', obeys epistemic firewall (%s)" % start_text2)
		else:
			check(a1b.hall_hale_named == true and a1b.hall_knows_gravity == true and a1b.hall_rules_held == true,
				"chaotic.mp4: A1 receives named=true, gravity=true, rules=true")
			check(a1b.hale_display_name() == "霍铎" and a1b.hale_ix.title_zh == "霍铎",
				"chaotic.mp4: A1 keeps Chinese name '霍铎' instead of falling back to 'Hale' (display=%s, ix=%s)" % [a1b.hale_display_name(), a1b.hale_ix.title_zh])
			check("霍铎" in a1b.polish.hale_brief.text and not ("Hale" in a1b.polish.hale_brief.text),
				"chaotic.mp4: A1 top-left HUD shows '霍铎' instead of 'Hale' (%s)" % a1b.polish.hale_brief.text)
			var start_entry2: Dictionary = a1b.captions.entries.get("Hale", {})
			# Captions page long lines; the entry keeps the whole line.
			var start_text2: String = str(start_entry2.get("prefix", "")) + str(start_entry2.get("text", "")) if start_entry2.has("text") else ""
			check(start_entry2.get("id", "") == "start" and start_text2.begins_with("霍铎：") and ("傅科摆" in start_text2) and not ("备用源核" in start_text2) and not ("八秒" in start_text2),
				"chaotic.mp4: A1 start caption is spoken by '霍铎', keeps the pendulum, obeys the epistemic firewall and claims no measured period when never timed (%s)" % start_text2)
	game2.queue_free()
	await frames(2)

	print("HALL_TO_A1_CONTINUITY_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
