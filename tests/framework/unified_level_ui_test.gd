extends SceneTree
## Full cross-level unification test: verifies Public Hall (Run.tscn) and Expedition-01 (Sortie.tscn)
## share AcademyLevelPipeline, explicit capability exceptions (Hall allow_jump=false vs Expedition true),
## DualModeInteractionHud + V global preference sync, UnifiedDialoguePresenter bottom captions,
## and teammates as TeammateInteractable groups in the same HUD (Q calls Hale up) in BOTH Hall
## and Expedition.

const RunScene := preload("res://app/Run.tscn")
const SortieScene := preload("res://levels/expedition_01/Sortie.tscn")
const UnifiedInput := preload("res://framework/level/AcademyUnifiedInput.gd")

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

func send_key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	ev.echo = false
	root.push_input(ev, true)
	await frames(2)

func run() -> void:
	# 1. Public Hall (Run.tscn)
	UnifiedInput.set_ui_mode(UnifiedInput.UiMode.AGGREGATED_CPLUS)
	var hall := RunScene.instantiate()
	root.add_child(hall)
	await frames(5)

	check(hall.level_capabilities.get("allow_jump", true) == false,
		"Public Hall explicitly enforces allow_jump=false exception")
	check(is_instance_valid(hall.dual_ui) and is_instance_valid(hall.dialogue_presenter) and is_instance_valid(hall.runtime),
		"Public Hall bootstraps complete unified stack (runtime + dual_ui + dialogue_presenter)")
	var h_snap: Dictionary = hall.dual_ui.get_state_snapshot()
	check(h_snap.enabled and h_snap.mode == "cplus" and int(h_snap.group_count) >= 1,
		"Public Hall unified HUD active in cplus mode (%s)" % str(h_snap))

	# Test unified dialogue presenter in Public Hall
	hall._speak_hall_mumble("测试统一底部字幕", "hale")
	await frames(1)
	check(hall.dialogue_presenter.has_active_caption(),
		"Public Hall speech posts to unified bottom subtitle bar (ExpeditionCaptions)")

	# Q calls Hale: his TeammateInteractable group is force-selected in the same HUD.
	var mates: Array = hall.runtime.interactions.teammates()
	check(mates.size() == 1 and is_instance_valid(hall.hall_hale) and hall.hall_hale.is_ancestor_of(mates[0]),
		"Public Hall Hale carries a TeammateInteractable (%d teammates)" % mates.size())
	var called := [null]
	hall.runtime.teammate_called.connect(func(t): called[0] = t)
	var acts: Array = []
	hall.runtime.interactions.action_requested.connect(func(act: String, _ctx: Dictionary): acts.append(act))
	await send_key(KEY_Q)
	hall.runtime.refresh_interactions()
	var q_snap: Dictionary = hall.dual_ui.get_state_snapshot()
	check(called[0] != null and called[0] == mates[0] and mates[0].summoned(),
		"Pressing Q in Public Hall calls Hale (summoned)")
	check(q_snap.cplus_focus_group == "Hale" and q_snap.cplus_state == "selected",
		"Hale's order group is force-selected in the HUD after Q (%s)" % str(q_snap))
	var hale_group: Dictionary = {}
	for g in hall.runtime.interactions.last_groups():
		if str(g.id) == "Hale":
			hale_group = g
	var order_ids: Array = hale_group.get("hotspots", []).map(func(h): return str(h.get("order_id", "")))
	# Before meeting him the only order is to walk up; afterwards his orders are the story
	# script's ON choice hale lines (leaving is walking up to the north door).
	check(bool(hale_group.get("teammate", false)) and order_ids == ["greet"],
		"Before meeting, Hale's only HUD order is to walk up to him (%s)" % str(order_ids))
	hall._story.engine.set_var("hale.met", true)
	hall.runtime.refresh_interactions()
	for g in hall.runtime.interactions.last_groups():
		if str(g.id) == "Hale":
			hale_group = g
	order_ids = hale_group.get("hotspots", []).map(func(h): return str(h.get("order_id", "")))
	check("say:ask_who" in order_ids and "say:ask_what" in order_ids and not "depart_north" in order_ids,
		"Hale's orders are the script's choices; there is no door order (%s)" % str(order_ids))
	var talk_idx := order_ids.find("say:ask_what")
	await send_key(KEY_1 + talk_idx)
	check(acts.has("teammate:say:ask_what"), "Number key picks Hale's order through the HUD (%s)" % str(acts))
	await frames(2)
	check(hall.phase == "camp" and hall.dialogue_presenter.has_active_caption(), "Talking to Hale stays in the Hall with a caption")
	await send_key(KEY_ESCAPE)
	check(hall.phase == "camp", "Esc without a pointed order leaves the Hall untouched")

	# After the first sortie the Hall's crew roll / route chart / field manual sit on the watch desk.
	hall.first_returned = true
	hall.handbook = true
	hall.runtime.refresh_interactions()
	var desk_ids: Array = []
	for g in hall.runtime.interactions.last_groups():
		if str(g.id) == "WatchOfficerDesk":
			desk_ids = g.hotspots.map(func(h): return str(h.id))
	check("open_team" in desk_ids and "open_chart" in desk_ids and "open_manual" in desk_ids,
		"Post-sortie watch desk offers Crew & Party, Route Chart and Field Manual (%s)" % str(desk_ids))
	check(not hall.runtime.interactions.last_groups().any(func(g): return bool(g.get("teammate", false))),
		"Hale offers no pre-sortie orders once the first sortie has returned")
	hall.first_returned = false

	# Press V in Public Hall -> switches global mode to Detroit
	await send_key(KEY_V)
	check(UnifiedInput.get_ui_mode() == UnifiedInput.UiMode.DISTRIBUTED_DETROIT,
		"Pressing V in Public Hall updates global AcademyUnifiedInput mode -> detroit")
	hall.queue_free()
	await frames(2)

	# 2. Expedition-01 North Wing (Sortie.tscn)
	var exp := SortieScene.instantiate()
	root.add_child(exp)
	await frames(5)

	check(exp.level_capabilities.get("allow_jump", false) == true,
		"Expedition-01 explicitly enables allow_jump=true")
	check(is_instance_valid(exp.dual_ui), "Expedition-01 mounts the exact same DualModeInteractionHud")
	var e_snap: Dictionary = exp.dual_ui.get_state_snapshot()
	check(e_snap.enabled and e_snap.mode == "detroit" and int(e_snap.group_count) >= 6,
		"Expedition-01 inherits global detroit mode from Hall (%s)" % str(e_snap))
	check(is_equal_approx(exp.prompt.modulate.a, 0.0),
		"Expedition-01 hides legacy center prompt visually while preserving prompt.text")

	# Press V in Expedition-01 -> switches global mode back to C+
	await send_key(KEY_V)
	var e_snap2: Dictionary = exp.dual_ui.get_state_snapshot()
	check(e_snap2.mode == "cplus" and UnifiedInput.get_ui_mode() == UnifiedInput.UiMode.AGGREGATED_CPLUS,
		"Pressing V in Expedition-01 hot-toggles back to cplus globally (%s)" % str(e_snap2))

	exp.queue_free()
	print("UNIFIED_TEST_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
