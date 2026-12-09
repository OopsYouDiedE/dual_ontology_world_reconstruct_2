extends SceneTree
## End-to-end tests for Formal Chapter 1 North Wing (N-01 -> N-02 -> N-03) and
## full FirstWatch -> NorthWing -> Hall round-trip (first_returned = true).
## Run: Godot --headless --fixed-fps 60 --path . -s res://tests/levels/chapter1/north_wing_flow_test.gd

const NorthWingScene := preload("res://levels/chapter1/chapter1_north_wing/chapter1_north_wing.tscn")
const NorthWingLevel := preload("res://levels/chapter1/chapter1_north_wing/Chapter1NorthWingLevel.gd")
const RunScene := preload("res://app/Run.tscn")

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

func run() -> void:
	# 1. Standalone scene verification
	var inst := NorthWingScene.instantiate()
	root.add_child(inst)
	await frames(6)
	var lvl: NorthWingLevel = inst.get_node("Level")
	check(is_instance_valid(lvl) and lvl.audit_report.ok, "NorthWing passes LevelAudit")
	check(lvl.env_audit_report.ok and lvl.env_audit_report.checked.size() >= 10, "NorthWing passes EnvAudit (env.climate + F1..F8 + P5)")
	check(lvl.player.allow_lamp_toggle and lvl.player.allow_watch_peek and lvl.player.allow_gaze_lower and lvl.player.allow_crouch,
		"NorthWing inherits full survival toolset")
	check(lvl.story.state.fired.has("n01_enter_cue"), "N-01 opening plaque cue fires on entry")

	# 2. N-01 shutter & drift item sweep (H2 / H5)
	lvl._on_level_action("toggle_shutter", {})
	check(lvl.shutter_closed, "Sea window shutter closes cleanly")
	lvl._on_level_action("toggle_shutter", {})
	check(not lvl.shutter_closed, "Sea window shutter toggles open again")
	lvl._on_level_action("inspect_drift", {})
	lvl._on_level_action("sweep_drift", {})
	check(lvl.drift_swept and lvl.story.state.fired.has("n01_drift_sweep_cue"), "Salted drift mail swept clear without carrying into hall")

	# 3. N-02 archive cavity (H4) + reversible ink bleed (H3)
	lvl._on_level_action("take_logbook", {})
	check(lvl.logbook_taken and lvl._logbook_node.get_meta("carried", false), "Logbook taken from archive desk")
	await frames(25)
	check(lvl.story.state.fired.has("n02_cavity_open_cue"), "Taking logbook opens H4 volume cavity")
	lvl._on_level_action("pickup_replacement", {})
	check(lvl.carrying_replacement and not lvl._repl_medium.visible, "Picked up medium replacement shelf weight")
	lvl._on_level_action("place_replacement", {})
	await frames(6)
	check(lvl.cavity_settled and not lvl.carrying_replacement and lvl._repl_medium.visible and not lvl._archive_zone.collapsed,
		"Placing same-class weight settles H4 cavity without collapse")

	lvl._on_level_action("copy_notes", {})
	check(lvl.notes_copied, "Mechanical copying succeeds safely")
	lvl._on_level_action("analyze_notes", {})
	await frames(4)
	check(lvl.analyzing and float(lvl._fx_mat.get_shader_parameter("intensity")) > 0.1 and lvl.story.state.fired.has("n02_ink_bleed_cue"),
		"In-field analysis triggers reversible H3 ink bleed + tinnitus")
	lvl._on_level_action("close_notes", {})
	await frames(2)
	check(not lvl.analyzing and is_zero_approx(float(lvl._fx_mat.get_shader_parameter("intensity"))),
		"Closing notebook cleanly aborts H3 ink bleed")

	# 4. N-02 Hale Rule-05 mistake windup & stop + floodgate (Rule 07)
	lvl.hale.start_mistake("05")
	await frames(4)
	check(lvl.story.state.fired.has("n02_shadow_mistake_cue"), "Hale Rule-05 shadow mistake cue fires")
	lvl.hale.stop_mistake()
	await frames(2)
	check(lvl.story.state.fired.has("n02_shadow_stop_cue"), "Stopping Hale averts Rule-05 shadow mistake")

	lvl._on_level_action("shut_floodgate", {})
	await frames(15)
	check(lvl.floodgate_shut and is_zero_approx(lvl._n02_tide.rise_rate) and lvl._n02_latch.sprung and lvl._n02_latch_door.is_open and lvl.story.state.fired.has("n02_floodgate_shut_cue"),
		"Floodgate seals mist and Rule-07 springs N-02 north side door")

	# 5. N-02 -> N-03 loop corridor + stopped clock pair (Rule 08)
	lvl.player.spawn_at(Vector3(18.0, 2.45, 6.0), 0.0)
	lvl._loop_corridor.looped.emit(lvl.player, 1)
	await frames(4)
	check(lvl.story.state.fired.has("n03_loop_detected_cue"), "Loop corridor fires detection cue on repeat")
	lvl.player.spawn_at(Vector3(14.5, 2.45, 9.5), 0.0)
	await frames(20)
	check(lvl.loop_escaped and not lvl._loop_corridor.active and lvl.story.state.fired.has("n03_loop_escape_cue"),
		"Retreating west-south resolves N-02 loop corridor")

	lvl.player.spawn_at(Vector3(27.0, 2.45, 6.0), 0.0)
	await frames(20)
	lvl.player.spawn_at(Vector3(33.0, 2.45, 6.0), 0.0)
	await frames(20)
	check(lvl.clocks_pair_seen and lvl.story.state.fired.has("n03_clock_stop_pair_cue"),
		"Walking past stopped Clocks A & B sets clocks_pair_seen")
	var facts_b: Dictionary = lvl.actor_facts(lvl.player)
	check(bool(facts_b.get("chime_imminent", false)), "EnvFacts reports chime_imminent=true")
	var hp_before: int = lvl._hp
	check(lvl.player.peek_watch(), "Player can check pocket watch")
	await frames(2)
	check(lvl._hp == hp_before - 1, "Checking watch inside dual stopped clocks inflicts Rule-08 disorientation")

	lvl.hale.start_mistake("T-01")
	await frames(4)
	check(lvl.story.state.fired.has("n03_clock_watch_mistake_cue"), "Hale Rule-08 clock-watch mistake cue fires")
	lvl.hale.stop_mistake()
	await frames(2)
	check(lvl.story.state.fired.has("n03_clock_watch_stop_cue"), "Stopping Hale averts Rule-08 watch check")

	# 6. N-03 anchored duty room resolution & return signal
	var returned_summary := {}
	lvl.returned.connect(func(sum: Dictionary): returned_summary.merge(sum, true))
	lvl._on_level_action("archive_logbook", {})
	lvl._on_level_action("release_portals", {})
	lvl._on_level_action("open_dorm_return", {})
	await frames(10)
	check(lvl.completed and lvl._dorm_gate.is_open and lvl.story.state.fired.has("n03_duty_complete_cue"),
		"Archiving logbook + releasing portals opens DormIsolateGate")
	check(bool(returned_summary.get("floodgate_shut", false)) and bool(returned_summary.get("portals_released", false)),
		"NorthWing emits complete return summary")
	inst.queue_free()
	await frames(4)

	# 7. Full FirstWatch -> NorthWing -> Return round-trip in Run.tscn
	var game = RunScene.instantiate()
	root.add_child(game)
	await frames(4)
	game._story_interact("watch")
	game._story_interact("lamp")
	game._story_interact("rules")
	game._story.engine.set_var("hale.met", true)
	game._story.engine.set_var("player.knows_gravity", true)
	game._story.engine.set_var("hale.urged", true)
	game._attempt_north_door()
	await frames(6)
	check(game.first_sortie != null and game.mcp_observe().phase == "north_wing",
		"FirstWatch routes north door into Chapter1NorthWing")
	var nw_lvl: NorthWingLevel = game._expedition_target()
	nw_lvl._on_level_action("take_logbook", {})
	nw_lvl._on_level_action("shut_floodgate", {})
	nw_lvl._on_level_action("archive_logbook", {})
	nw_lvl._on_level_action("release_portals", {})
	nw_lvl._on_level_action("open_dorm_return", {})
	await frames(8)
	check(game.first_sortie == null and game.first_returned and game.phase == "camp",
		"Returning from Chapter1NorthWing restores Public Hall camp with first_returned=true")
	game.queue_free()
	await frames(4)

	print("NORTH_WING_FLOW_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
