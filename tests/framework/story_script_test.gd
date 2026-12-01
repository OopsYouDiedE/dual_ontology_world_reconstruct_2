extends SceneTree
## Story script (gameplay/screenplay/AcademyStoryScript.gd) through StoryEngine and the 「剧情」 dock:
##   - the one script compiles with no errors; every spoken cue has ZH + EN and passes the
##     epistemic firewall; unknown words in a cue are compile errors;
##   - the debug list holds every cue, and its 可触发 filter is exactly what can play now;
##   - playthroughs in different orders hear each key fact once, in its right variant
##     (knowing something downgrades the other triggers), tone follows Hale's trust, the
##     pendulum timing unlocks only after Hale offers it, the north door is gated by the kit;
##   - the clock runs 03:38 → 04:00 at 10 s a minute and keeps going; time cues fire in order.
##   Godot --headless --path . -s res://tests/framework/story_script_test.gd

const StoryScript := preload("res://gameplay/screenplay/AcademyStoryScript.gd")
const Compiler := preload("res://framework/story/StoryDslCompiler.gd")
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")
const Dock := preload("res://addons/story_director/story_dock.gd")
const R18n := preload("res://framework/ui/R18n.gd")

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func ids(posts: Array) -> Array:
	return posts.map(func(p): return p.id)

func fresh() -> StoryEngine:
	var e := StoryScript.engine()
	e.load_scene("public_hall")
	e.fire("event", "scene_loaded")
	return e

## Run the clock for `seconds` real seconds in 0.1 s frames; returns every post.
func run(e: StoryEngine, seconds: float, busy := false) -> Array:
	var out: Array = []
	var t := 0.0
	while t < seconds:
		out.append_array(e.tick(0.1, busy))
		t += 0.1
	return out

func _initialize() -> void:
	R18n.set_locale("zh")
	var e := fresh()
	check(e.book.ok(), "the story script compiles (%s)" % str(e.book.errors))
	check(e.book.cues.size() >= 70, "the opening is scripted as cues (%d)" % e.book.cues.size())
	var spoken: Array = e.book.cues.filter(func(c): return not c.silent())
	check(spoken.all(func(c): return not c.text_zh.is_empty() and not c.text_en.is_empty()), "every spoken cue has Chinese and English")
	var dialogues: Array = spoken.map(func(c): return {"id": c.id, "text_zh": c.text_zh, "text_en": c.text_en})
	var audit := LevelAudit.validate_manifest({"level_id": "story_script", "title": "Story", "capabilities": {"level_kind": "hall"}, "dialogues": dialogues})
	check(audit.ok, "every line passes the epistemic firewall (%s)" % str(audit.errors))
	check(spoken.all(func(c): return not ("落闸" in c.text_zh or "整点重排" in c.text_zh)), "no unrevealed rule names in the opening")
	var bad := Compiler.compile("OBJECT a A\nVAR a.x bool false x\nCUE c\nON gaze nowhere\nWHEN a.y AND not a.x\nBY nobody\nDO a.z = 1\nZH 测\nEN t")
	check(bad.errors.size() >= 4, "undeclared triggers / variables / speakers are compile errors (%d)" % bad.errors.size())

	# ── debug list ──
	check(e.rows().size() == e.book.cues.size(), "the debug list holds every cue of the script")
	var ready0: Array = e.ready_rows().map(func(r): return r.id)
	check("wake_where" in ready0 and "watch_take" in ready0 and not "watch_check" in ready0 and not "after_pendulum" in ready0,
		"at 03:38 the ready list holds the wake line and the watch, not the held-watch line or the other scene")
	check(e.rows().filter(func(r): return r.id == "watch_check")[0].blockers == PackedStringArray(["watch.held"]), "a blocked cue names the term that blocks it")

	# ── A: equipped, cooperative, measures the pendulum ──
	var heard: Array = []
	heard.append_array(ids(e.fire("event", "wake")))
	heard.append_array(ids(run(e, 0.5)))
	e.set_var("player.awake_s", 5.0)
	heard.append_array(ids(run(e, 0.2)))
	check(heard == ["wake_where", "wake_memory"], "wake: where am I, then the blank memory after ~4.5 s (%s)" % str(heard))
	var watch := e.fire("interact", "watch")
	check(ids(watch) == ["watch_take"] and "凌晨三点三十八分" in watch[0].text, "the watch reads the story clock (%s)" % (watch[0].text if not watch.is_empty() else ""))
	check(e.fire("gaze", "stool").is_empty(), "the stool says nothing once the watch is in hand")
	check(ids(e.fire("interact", "lamp")) == ["lamp_take_reason"], "without the stool glance, the lamp is what rules out a kidnapping")
	check(ids(e.fire("gaze", "high_window")) == ["window_dark"], "after the blank memory the dark windows read as 'where is this'")
	check(e.fire("gaze", "pendulum_far").is_empty(), "before leaving the west wing, pendulum_far does not fire from bedside")
	e.set_var("player.left_wing", true)
	check(ids(e.fire("enter", "left_wing")) == ["vault_church"], "leaving the wing: stone arches, a church with beds")
	check(e.fire("gaze", "vault").is_empty(), "the vault line is not repeated")
	check(ids(e.fire("gaze", "pendulum_far")) == ["pendulum_far"], "from afar (after leaving west wing): a pendulum and someone crouched beside it")
	check(ids(e.fire("gaze", "pendulum")) == ["pendulum_close"], "looking closely at the pendulum notices it skirts the pin")
	check(e.fire("gaze", "pendulum").is_empty(), "…and the close look is not repeated")
	var greet := e.fire("enter", "nave")
	check(ids(greet) == ["hale_greet_kit"], "walking into the nave with the watch: Hale's 'just woke up?'")
	check(greet[0].speaker == "那人", "before he gives his name the caption calls him 'that man' (%s)" % greet[0].speaker)
	var menu: Array = e.choices("hale").map(func(c): return c.id)
	check(menu == ["ask_who", "ask_what"], "Hale's menu: who are you / what were you looking at (%s)" % str(menu))
	var what := e.choose("ask_what")
	check(ids(what) == ["ask_what", "ask_what_plain", "ask_what_plain_more"], "a calm question gets the cooperative answer and the offer to test")
	check(what[0].speaker == "我" and what[1].speaker == "霍铎", "'I'm Hale' names him in the caption of that very line")
	check(bool(e.get_var("hale.offered_test")) and bool(e.get_var("player.knows_gravity")), "Hale's offer unlocks the timing")
	var hooks: Array = []
	e.hook.connect(func(n, _c): hooks.append(n))
	e.fire("interact", "pendulum")
	check(hooks == ["start_timing"], "with the watch in hand the pendulum starts the three-beat timing (%s)" % str(hooks))
	check(ids(e.fire("event", "timing_fail")) == ["timing_miss_plain"], "a missed beat: Hale's patient correction")
	check(ids(e.fire("event", "timing_fail")) == ["timing_miss_again"], "…a shorter nudge after the first miss")
	check(ids(e.fire("event", "timing_success")) == ["timing_done", "timing_done_plain"], "three good beats: 8.1 s thought, then Hale agrees")
	check(e.fire("event", "timing_success").is_empty(), "timing it again says nothing new")
	check(ids(e.fire("gaze", "pendulum")) == ["pendulum_after"], "the pendulum now reads as measured")
	check(ids(e.fire("gaze", "vault_pivot")) == ["vault_pivot"], "the vault pivot line comes only after measuring")
	var log_line := e.fire("interact", "log")
	check(ids(log_line) == ["log_since"] and "现在才三点三十八" in log_line[0].text, "once gravity is known, the log reads 'three sharp was fine; it changed since' (%s)" % (log_line[0].text if not log_line.is_empty() else ""))
	check(ids(e.fire("interact", "north_gate")) == ["gate_first"], "first look at the gap: mist and sea smell (never skipped)")
	check(ids(e.fire("interact", "north_gate")) == ["gate_only_exit"], "looking again, knowing gravity: the only way out, not a cause")
	var go := run(e, 5.0)
	check(ids(go) == ["go_north_plain"], "after a quiet beat Hale proposes the north door together (%s)" % str(ids(go)))
	hooks.clear()
	check(ids(e.fire("event", "door_try")) == ["door_kit_reminder"] and hooks.has("hale_block_door") and not hooks.has("open_north_door"),
		"pushing the door without the booklet: one soft reminder, door stays shut")
	hooks.clear()
	e.fire("event", "door_try")
	check(hooks == ["open_north_door"], "pushing again opens the door (%s)" % str(hooks))

	# ── B: runs out empty-handed ──
	e = fresh()
	e.fire("event", "wake")
	check(ids(e.fire("enter", "nave")) == ["hale_greet_empty"], "empty-handed: 'you left something at your bedside'")
	hooks.clear()
	e.hook.connect(func(n, _c): hooks.append(n))
	check(ids(e.fire("event", "door_try")) == ["door_no_lamp"] and hooks == ["hale_block_door"], "no lantern: Hale bars the door")
	check(ids(e.fire("event", "door_try")) == ["door_no_lamp_again"], "…every time, in a shorter nudge")
	check(ids(e.fire("gaze", "stool")) == ["stool_not_kidnapped"], "the stool glance rules out a kidnapping")
	check(ids(e.fire("interact", "lamp")) == ["lamp_take_calm"], "…so picking up the lamp no longer repeats it")
	check(ids(e.fire("gaze", "neighbor_bed")) == ["neighbor_was_hale"], "after meeting Hale the next cot was his")

	# ── C: a neutral "who are you" costs nothing; the accusation is its own option ──
	e = fresh()
	e.fire("event", "wake")
	e.fire("interact", "rules")
	run(e, 0.2, true)
	e.fire("enter", "nave")
	var c_menu: Array = e.choices("hale").map(func(c): return c.id)
	check(c_menu == ["ask_who", "ask_kidnap", "ask_what"], "kidnapping not ruled out: the accusation is a separate option (%s)" % str(c_menu))
	var neutral := fresh()
	neutral.fire("event", "wake")
	neutral.fire("interact", "rules")
	neutral.fire("enter", "nave")
	check(ids(neutral.choose("ask_who")) == ["ask_who", "ask_who_plain"] and float(neutral.get_var("hale.trust")) == 0.0, "'who are you?' is neutral: 'Hale. And who are you?', trust unchanged")
	check(not neutral.choices("hale").any(func(c): return c.id in ["ask_who", "ask_kidnap"]), "once he has said his name, neither 'who' option is offered again")
	check(ids(e.choose("ask_kidnap")) == ["ask_kidnap", "ask_kidnap_wary"], "the accusation: 'don't look at me like a kidnapper'")
	check(float(e.get_var("hale.trust")) < 0.0, "the hostile question cools Hale down")
	check(ids(e.choose("ask_what")) == ["ask_what", "ask_what_wary"], "afterwards his answers are guarded")
	check(not e.choices("hale").any(func(c): return c.id == "ask_what"), "once he has explained the pendulum, 'what were you looking at' closes")
	check(e.fire("interact", "pendulum").map(func(p): return p.id) == ["pendulum_need_watch"], "unlocked but no watch: counting in my head is too rough")
	check(ids(e.fire("interact", "north_gate")) == ["gate_only_exit"], "Hale's word is enough to know gravity (skipping the test is allowed)")

	# ── D: sharing first warms him up ──
	e = fresh()
	e.fire("event", "wake")
	e.set_var("player.walk_s", 7.0)
	check(ids(run(e, 0.2)) == ["wake_woozy"], "walking a while: 'did I drink too much?'")
	e.fire("gaze", "north_gate")
	e.fire("enter", "nave")
	check(ids(e.choose("tell_woozy")) == ["tell_woozy", "tell_woozy_plain"], "mentioning the light feeling: 'I knew it wasn't just me'")
	check(ids(e.choose("tell_mist")) == ["tell_mist", "tell_mist_reply"], "mentioning the mist: 'is this church by the sea?'")
	var warm := float(e.get_var("hale.trust"))
	check(ids(e.choose("ask_who")) == ["ask_who", "ask_who_plain"] and float(e.get_var("hale.trust")) == warm, "with trust earned, 'who are you' still costs nothing")

	# ── E: the clock ──
	e = fresh()
	e.fire("event", "wake")
	e.set_var("player.awake_s", 5.0)
	var timeline: Array = []
	hooks.clear()
	e.hook.connect(func(n, _c): hooks.append(n))
	var spm := e.seconds_per_minute()
	check(is_equal_approx(spm, 10.0) and e.clock_text() == "03:38", "the hall clock starts at 03:38 and runs 10 s a minute")
	timeline.append_array(ids(run(e, 23.0 * spm + 1.0)))
	check(e.clock_text() == "04:01", "after 3 min 50 s the clock reads 04:01 (%s)" % e.clock_text())
	check(timeline == ["wake_memory", "t0345_call", "t0354_hale", "t0401_hale"], "time lines in order (%s)" % str(timeline))
	check(hooks.has("hale_step") and hooks.has("mist_spread") and hooks.has("tower_click") and hooks.has("bell_toll"), "time hooks fire: Hale steps out, mist spreads, tower clicks, bell tolls (%s)" % str(hooks))
	check(float(e.get_var("north_gate.mist")) == 2.0 and bool(e.get_var("tower.bell")), "time changes object variables (mist 2, bell rung)")
	run(e, 30.0)
	check(e.clock_text() == "04:04", "the clock keeps going after four; nothing locks (%s)" % e.clock_text())
	# A gaze line is not queued while a caption shows.
	e = fresh()
	check(e.fire("gaze", "beds", true).is_empty() and e.fire("gaze", "beds", false).size() == 1, "gaze lines wait while a caption shows instead of queueing")

	# ── F: the after-scene ──
	e = StoryScript.engine()
	e.load_scene("public_hall_after")
	e.fire("event", "scene_loaded")
	check(bool(e.get_var("watch.held")) and ids(e.fire("interact", "pendulum")) == ["after_pendulum"], "after the first sortie the hall has its own pendulum line")
	check(e.rows().filter(func(r): return r.status == "scene").size() > 50, "opening cues are listed as other-scene there")

	# ── G: the dock filters the same list ──
	var dock := Dock.new()
	dock.setup(null)
	check(dock.engine.book.ok() and dock.engine.state.scene == "public_hall", "the dock loads the same script and scene")
	var shown: Array = dock.visible_rows().map(func(r): return r.id)
	check(shown == dock.engine.ready_rows().map(func(r): return r.id), "the dock's 可触发 view is the engine's ready list")
	dock.set_var("watch.held", true)
	shown = dock.visible_rows().map(func(r): return r.id)
	check("watch_check" in shown and not "watch_take" in shown, "setting a variable in the dock re-filters the list")
	dock._kind_menu.select(dock.KINDS.find("choice"))
	check(dock.visible_rows().is_empty(), "no choice cue is ready before meeting Hale")
	dock.set_var("hale.met", true)
	check(dock.visible_rows().map(func(r): return r.id) == ["ask_who", "ask_kidnap", "ask_what"], "the dock lists Hale's menu once he is met")
	dock._kind_menu.select(0)
	dock.set_var("hale.met", false)
	dock.set_clock(dock.engine.state.clock_minutes + 7.0)
	dock.simulate("t0345_call")
	check(dock.engine.state.fired.has("t0345_call"), "simulating a time cue at 03:45 plays it")
	dock.root.free()
	dock.free()

	# Self-discovery path: player measures pendulum with the watch before ever talking to Hale.
	var solo := StoryScript.engine()
	solo.load_scene("public_hall", true)
	solo.fire("interact", "watch")
	check(ids(solo.fire("interact", "pendulum")) == ["pendulum_close"], "solo: first interact notices the pendulum anomaly")
	var solo_hooks: Array = []
	solo.hook.connect(func(n, _c): solo_hooks.append(n))
	solo.fire("interact", "pendulum")
	check(solo_hooks == ["start_timing"], "solo: second interact with watch starts timing without Hale (%s)" % str(solo_hooks))
	check(ids(solo.fire("event", "timing_fail")) == ["timing_miss_solo"], "solo: missed beat plays solo inner voice")
	check(ids(solo.fire("event", "timing_success")) == ["timing_done"], "solo: three good beats confirm gravity anomaly")
	check(bool(solo.get_var("player.knows_gravity")) and not bool(solo.get_var("hale.offered_test")), "solo: knows_gravity set by self-timing without Hale")

	# Speedrun: E on everything at the bedside, straight past Hale to the door. Every passive line
	# (blank memory, light feet, church) is crowded out, so the critical path must carry the facts.
	var rush := StoryScript.engine()
	rush.load_scene("public_hall", true)
	rush.fire("event", "wake")
	var rw := rush.fire("interact", "watch")
	check(ids(rw) == ["watch_take_blank"] and "想不起来" in rw[0].text, "speedrun: grabbing the watch before the blank-memory beat realises the amnesia on the spot")
	check(ids(rush.fire("interact", "rules")) == ["rules_open"] and ids(rush.fire("interact", "lamp")) == ["lamp_take_reason"], "speedrun: booklet, then the lamp rules out a kidnapping")
	rush.set_var("player.left_wing", true)
	check(rush.fire("enter", "left_wing", true).is_empty(), "speedrun: the church line is crowded out by the busy caption bar")
	check(ids(rush.fire("interact", "hale")) == ["hale_greet_kit"], "speedrun: a quick hello")
	var rush_hooks: Array = []
	rush.hook.connect(func(n, _c): rush_hooks.append(n))
	var brief := rush.fire("event", "door_try")
	check(ids(brief) == ["door_brief", "door_brief_more"] and rush_hooks.has("hale_block_door") and not rush_hooks.has("open_north_door"),
		"speedrun: Hale stops the first push and briefs in two short lines (%s)" % str(ids(brief)))
	var brief_text: String = brief[0].text + brief[1].text
	check(brief[0].speaker == "那人" and brief[1].speaker == "霍铎" and "霍铎" in brief_text and "重力" in brief_text and "白雾" in brief_text and "想不起来" in brief_text,
		"the brief names him, the gravity, the mist and the shared blank memory")
	check(brief.all(func(p): return str(p.text_zh).length() <= 56), "each half of the brief fits two caption screens")
	for k in ["hale.named", "player.knows_gravity", "player.woozy", "player.amnesia", "north_gate.seen", "hale.offered_test"]:
		check(bool(rush.get_var(k)), "speedrun knows %s at the door" % k)
	check(not bool(rush.get_var("pendulum.timed")), "…all but having timed the pendulum personally")
	rush_hooks.clear()
	rush.fire("event", "door_try")
	check(rush_hooks == ["open_north_door"], "pushing again opens the door (%s)" % str(rush_hooks))
	check(run(rush, 10.0).is_empty(), "no stale blank-memory / light-feet thought after the brief")
	var named := fresh()
	named.fire("event", "wake")
	named.fire("interact", "lamp")
	named.fire("enter", "nave")
	named.choose("ask_who")
	check(ids(named.fire("event", "door_try")) == ["door_brief_named", "door_brief_named_more"], "already named: the brief skips the introduction")
	# Regression: Hale already explained gravity, so the player must not be offered "I thought it was a hangover" again.
	var rewind := fresh()
	rewind.fire("event", "wake")
	rewind.fire("interact", "lamp")
	rewind.fire("enter", "nave")
	rewind.choose("ask_who")
	rewind.fire("event", "door_try")
	check(not rewind.choices("hale").any(func(c): return c.id == "tell_woozy"), "no cognitive rewind: hangover choice is gone once Hale explained gravity")
	# Regression: named once, never re-introduces himself in the pendulum reply.
	var twice := fresh()
	twice.fire("event", "wake")
	twice.fire("enter", "nave")
	twice.choose("ask_who")
	var twice_what := twice.choose("ask_what")
	check(not twice_what.any(func(p): return "我叫霍铎" in p.text), "no second self-introduction after he already gave his name")

		# ── H: DSL static checks, COOLDOWN, STOP, VAR PERSIST & plan_event ──
	var bad_types := StoryDslCompiler.compile("SCENE s S | S\nOBJECT o O | O\nVAR PERSIST o.flag bool false f\nIN s\nCUE a\nON tick\nDO o.flag += 1\nCUE b\nON after c\nDO o.flag = true\nCUE c\nON after b\nDO o.flag = false")
	check(not bad_types.ok() and Array(bad_types.errors).any(func(err): return "bool" in err) and Array(bad_types.errors).any(func(err): return "cycle" in err), "compiler rejects bool += and ON after cycles (%s)" % str(bad_types.errors))
	var cd_eng := StoryEngine.from_source("SCENE s S | S\nCLOCK 03:38 10\nOBJECT o O | O\nVAR PERSIST o.p num 0 0..9 p\nTRIGGER interact x x\nIN s\nCUE c1\nON interact x\nPRIORITY 5\nREPEAT\nCOOLDOWN 3.0\nSTOP\nBY thought\nDO o.p += 1\nZH 一\nEN one\nCUE c2\nON interact x\nPRIORITY 1\nREPEAT\nBY thought\nZH 二\nEN two")
	cd_eng.load_scene("s", true)
	check(cd_eng.book.ok() and bool(cd_eng.book.vars["o.p"].persist), "VAR PERSIST, COOLDOWN and STOP compile cleanly")
	check(cd_eng.plan_event("interact", "x").spoken_id == "c1", "plan_event previews c1 with zero side effects")
	check(float(cd_eng.get_var("o.p")) == 0.0, "plan_event does not mutate state")
	check(ids(cd_eng.fire("interact", "x")) == ["c1"], "STOP barrier blocks lower-priority cue c2")
	check(ids(cd_eng.fire("interact", "x")) == ["c2"], "COOLDOWN suppresses c1 within 3s so c2 runs")
	cd_eng.tick(3.5, false, 0.0)
	check(ids(cd_eng.fire("interact", "x")) == ["c1"], "after 3.5s COOLDOWN expires and c1 runs again")

	print("STORY_SCRIPT_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
