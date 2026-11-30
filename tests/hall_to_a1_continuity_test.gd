extends SceneTree
## Regression tests for Hall -> A1 (Expedition) continuity & north-door inventory checks
## covering the human.mp4 (skipped rules / unnamed / skipped pendulum) and chaotic.mp4
## (unlocked 霍铎 in hall -> entered A1) scenarios.

const RunScene := preload("res://app/Run.tscn")
const StoryScript := preload("res://gameplay/story/AcademyStoryScript.gd")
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
	var r1 := e.fire("event", "door_try")
	check(_ids(r1) == ["door_kit_reminder"] and ("薄册子" in r1[0].text) and not ("怀表" in r1[0].text),
		"lamp+watch held, missing rules: reminder asks only about booklet (%s)" % (r1[0].text if not r1.is_empty() else ""))

	# 1b. Lamp + Rules held, missing ONLY watch -> reminder mentions watch, NOT booklet
	e = StoryScript.engine()
	e.load_scene("public_hall")
	e.set_var("lamp.held", true)
	e.set_var("watch.held", false)
	e.set_var("rules.held", true)
	var r2 := e.fire("event", "door_try")
	check(_ids(r2) == ["door_kit_reminder_watch"] and ("怀表" in r2[0].text) and not ("薄册子" in r2[0].text),
		"lamp+rules held, missing watch: reminder asks only about watch (%s)" % (r2[0].text if not r2.is_empty() else ""))

	# 1c. Only lamp held, missing BOTH -> reminder mentions both watch and booklet
	e = StoryScript.engine()
	e.load_scene("public_hall")
	e.set_var("lamp.held", true)
	e.set_var("watch.held", false)
	e.set_var("rules.held", false)
	var r3 := e.fire("event", "door_try")
	check(_ids(r3) == ["door_kit_reminder_both"] and ("怀表" in r3[0].text) and ("薄册子" in r3[0].text),
		"only lamp held: reminder asks about both watch and booklet (%s)" % (r3[0].text if not r3.is_empty() else ""))

	# 2. human.mp4 scenario: lamp+watch only, NO rules, NO ask_who, NO pendulum -> push door twice -> A1
	var game := RunScene.instantiate()
	root.add_child(game)
	await frames(3)
	game._story_interact("watch")
	game._story_interact("lamp")
	await frames(1)
	game._attempt_north_door()  # 1st push -> soft reminder (door stays closed)
	await frames(2)
	check(game.first_sortie == null, "1st north-door push without rules blocks departure")
	game._attempt_north_door()  # 2nd push -> departs to A1
	await frames(6)
	var a1 = game.first_sortie
	check(a1 != null, "2nd north-door push enters A1")
	if a1 != null:
		check(a1.hall_hale_named == false and a1.hall_knows_gravity == false and a1.hall_rules_held == false,
			"A1 receives exact hall context (named=%s, gravity=%s, rules=%s)" % [str(a1.hall_hale_named), str(a1.hall_knows_gravity), str(a1.hall_rules_held)])
		check(a1.hale_display_name() == "那人" and a1.hale_ix.title_zh == "那人",
			"human.mp4: unnamed companion stays '那人' in A1 (display=%s, ix=%s)" % [a1.hale_display_name(), a1.hale_ix.title_zh])
		check("那人" in a1.polish.hale_brief.text and not ("Hale" in a1.polish.hale_brief.text),
			"human.mp4: A1 top-left HUD shows '那人' without 'Hale' (%s)" % a1.polish.hale_brief.text)
		var start_entry: Dictionary = a1.captions.entries.get("Hale", {})
		var start_text: String = start_entry.get("label").text if start_entry.has("label") else ""
		check(start_entry.get("id", "") == "start" and start_text.begins_with("那人：") and not ("傅科摆" in start_text) and not ("三度" in start_text),
			"human.mp4: A1 start caption is spoken by '那人' and does not claim pendulum drifted 3 deg (%s)" % start_text)
	game.queue_free()
	await frames(3)

	# 3. chaotic.mp4 scenario: unlocked 霍铎 + knows gravity + full kit -> enter A1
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
	await frames(6)
	var a1b = game2.first_sortie
	check(a1b != null, "chaotic.mp4: full kit enters A1 immediately")
	if a1b != null:
		check(a1b.hall_hale_named == true and a1b.hall_knows_gravity == true and a1b.hall_rules_held == true,
			"chaotic.mp4: A1 receives named=true, gravity=true, rules=true")
		check(a1b.hale_display_name() == "霍铎" and a1b.hale_ix.title_zh == "霍铎",
			"chaotic.mp4: A1 keeps Chinese name '霍铎' instead of falling back to 'Hale' (display=%s, ix=%s)" % [a1b.hale_display_name(), a1b.hale_ix.title_zh])
		check("霍铎" in a1b.polish.hale_brief.text and not ("Hale" in a1b.polish.hale_brief.text),
			"chaotic.mp4: A1 top-left HUD shows '霍铎' instead of 'Hale' (%s)" % a1b.polish.hale_brief.text)
		var start_entry2: Dictionary = a1b.captions.entries.get("Hale", {})
		var start_text2: String = start_entry2.get("label").text if start_entry2.has("label") else ""
		check(start_entry2.get("id", "") == "start" and start_text2.begins_with("霍铎：") and ("傅科摆已经偏了三度" in start_text2),
			"chaotic.mp4: A1 start caption is spoken by '霍铎' and keeps pendulum line (%s)" % start_text2)
	game2.queue_free()
	await frames(2)

	print("HALL_TO_A1_CONTINUITY_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
