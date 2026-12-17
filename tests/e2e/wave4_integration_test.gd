extends SceneTree
## Wave 4 End-to-End Cross-System Integration Test (SA-10).
## Exercises all 5 Wave 4 pillars working together as one seamless headless vertical slice:
##   1. Unified Newspaper System (NewspaperArchiveLoader + NewspaperClueExtractor + NewspaperSessionState + BroadsheetStack + NewspaperInspectionBridge)
##   2. Unified Physical Object Property & Physics Calculator (paper_bundle, oak_desk, iron_handcart + cargo + impact acoustics)
##   3. Rain World-Style Ecological Creature System (EcologyWorldState + PaperMoth + PipeCrawler + LanternSlug living counterweight)
##   4. Long Puzzle Flow (ParityReenactmentScenario + PuzzleFlowGraph + ReenactmentValidator + StructuralMutationBridge + rollback)
##   5. Wabi-Sabi Dream-City Aesthetics (DreamCityAtmosphere + DuskRainMist / MorningSteamHaze / LanternNightInk under render-lite)
##
## Run headless:
##   godot --headless --path . --audio-driver Dummy --fixed-fps 60 \
##     --script res://tests/e2e/wave4_integration_test.gd -- --no-mouse-capture --no-rule-save

# Pillar 1: Unified Newspaper
const ArchiveLoader := preload("res://framework/documents/NewspaperArchiveLoader.gd")
const ClueExtractor := preload("res://framework/documents/NewspaperClueExtractor.gd")
const SessionStateScript := preload("res://framework/documents/NewspaperSessionState.gd")
const BroadsheetStackScene := preload("res://interactables/newspaper/broadsheet_stack/BroadsheetStack.tscn")
const InspectionBridgeScript := preload("res://framework/ui/NewspaperInspectionBridge.gd")
const ReaderOverlayScript := preload("res://framework/ui/NewspaperReaderOverlay.gd")

# Pillar 2: Unified Physics Calculator & Presets
const PhysicsCalc := preload("res://framework/physics/PhysicsCalculator.gd")
const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const PresetPaperBundle := preload("res://framework/physics/presets/paper_bundle.tres")
const PresetOakDesk := preload("res://framework/physics/presets/oak_desk.tres")
const PresetIronHandcart := preload("res://framework/physics/presets/iron_handcart.tres")

# Pillar 3: Ecology Core & 3 Whitebox Creatures
const EcologyWorldScript := preload("res://framework/ecology/EcologyWorldState.gd")
const PaperMothScene := preload("res://gameplay/creatures/paper_moth/PaperMoth.tscn")
const PipeCrawlerScene := preload("res://gameplay/creatures/pipe_crawler/PipeCrawler.tscn")
const LanternSlugScene := preload("res://gameplay/creatures/lantern_slug/LanternSlug.tscn")

# Pillar 4: Long Puzzle Flow
const FlowGraphScript := preload("res://framework/puzzle/PuzzleFlowGraph.gd")
const ValidatorScript := preload("res://framework/puzzle/ReenactmentValidator.gd")
const MutationBridgeScript := preload("res://framework/puzzle/StructuralMutationBridge.gd")
const ParityScenarioScript := preload("res://gameplay/puzzle/ParityReenactmentScenario.gd")

# Pillar 5: Wabi-Sabi Dream-City Rendering
const Atmosphere := preload("res://framework/rendering/wabi_sabi/DreamCityAtmosphere.gd")
const WabiSabiPresetScript := preload("res://framework/rendering/wabi_sabi/WabiSabiPreset.gd")
const Stage := preload("res://framework/rendering/AcademyStage.gd")

var _passed: int = 0
var _failed: int = 0

# Shared cross-pillar handoff state
var _verified_clue_ids: PackedStringArray = PackedStringArray()
var _impact_acoustic: Dictionary = {}
var _impact_impulse_ns: float = 0.0
var _slug_counterweight_kg: float = 0.0


func _initialize() -> void:
	call_deferred(&"_run_e2e")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % msg)


func _run_e2e() -> void:
	var guard := root.get_node_or_null("WindowFocusMouseGuard")
	if guard != null and guard.has_method("disable_mouse_capture"):
		guard.disable_mouse_capture()

	print("=== Wave 4 End-to-End 5-Pillar Integration Test ===")
	await _stage_1_unified_newspaper()
	_stage_2_unified_physics()
	await _stage_3_ecology_creatures()
	await _stage_4_long_puzzle_flow()
	await _stage_5_wabi_sabi_atmosphere()

	print("=== Wave 4 E2E Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _stage_1_unified_newspaper() -> void:
	print("\n[Pillar 1] Unified Newspaper System (NP-04 & NP-18 + Rule I-03)")
	var np04 := ArchiveLoader.load_issue("imperial_times_1922_4812")
	var np18 := ArchiveLoader.load_issue("delayed_gazette_1922_094")
	_assert(np04 != null and np04.press_code == "NP-04", "ArchiveLoader loads canonical NP-04 (imperial_times_1922_4812)")
	_assert(np18 != null and np18.press_code == "NP-18", "ArchiveLoader loads canonical NP-18 (delayed_gazette_1922_094)")

	var clues_04: Array[Dictionary] = ClueExtractor.extract_clues(np04)
	var clues_18: Array[Dictionary] = ClueExtractor.extract_clues(np18)
	_assert(clues_04.size() > 0 and clues_18.size() > 0, "ClueExtractor extracts structured clues from NP-04 (%d) and NP-18 (%d)" % [clues_04.size(), clues_18.size()])

	var has_i03 := false
	for c in clues_04 + clues_18:
		if bool(c.get("requires_lamp_verification", false)):
			has_i03 = true
			break
	_assert(has_i03, "Extracted clues include Rule I-03 lamp-verification markers")

	var session := SessionStateScript.new()
	session.collect_issue(np04.issue_id)
	session.collect_issue(np18.issue_id)
	session.record_read(np04, false)
	session.record_read(np18, false)
	_assert(session.has_read(np04.issue_id) and session.has_read(np18.issue_id), "SessionState tracks dark reads for NP-04 & NP-18")
	_assert(session.lamp_verified_clues.is_empty(), "Rule I-03: dark inspection leaves lamp_verified_clues empty")

	# Re-inspect under active lamp light -> promotes clues to verified
	session.verify_issue_clues(np04.issue_id, true)
	session.verify_issue_clues(np18.issue_id, true)
	_assert(session.lamp_verified_clues.size() >= 2, "Rule I-03: active light verifies clues (%d verified)" % session.lamp_verified_clues.size())
	_verified_clue_ids = session.lamp_verified_clues.duplicate()

	# Verify 3D BroadsheetStack + NewspaperInspectionBridge integration
	var holder := Node3D.new()
	root.add_child(holder)
	var stack := BroadsheetStackScene.instantiate()
	stack.issue_id = np04.issue_id
	holder.add_child(stack)
	var reader := ReaderOverlayScript.new()
	holder.add_child(reader)
	var bridge := InspectionBridgeScript.new()
	holder.add_child(bridge)
	bridge.bind(reader, null, session)
	await process_frame

	stack.on_lamp_light_changed(true, 0.85)
	_assert(bridge.inspect_prop(stack) and bridge.is_issue_verified(np04.issue_id), "BroadsheetStack + NewspaperInspectionBridge verifies NP-04 under lamp light")
	bridge.close_active()
	holder.queue_free()
	await process_frame


func _stage_2_unified_physics() -> void:
	print("\n[Pillar 2] Unified Physical Object Property & Physics Calculator")
	var paper: ObjectProfile = PresetPaperBundle
	var desk: ObjectProfile = PresetOakDesk
	var cart: ObjectProfile = PresetIronHandcart
	_assert(paper != null and desk != null and cart != null, "All 3 physical presets (.tres) load cleanly")

	var eval_paper: Dictionary = PhysicsCalc.evaluate_handling(paper)
	var eval_desk: Dictionary = PhysicsCalc.evaluate_handling(desk)
	var eval_cart_empty: Dictionary = PhysicsCalc.evaluate_handling(cart, null, 0.0)
	var eval_cart_loaded: Dictionary = PhysicsCalc.evaluate_handling(cart, null, 80.0)

	_assert(
		bool(eval_paper.get("can_carry", false)) and eval_paper.get("capability") in [&"pocket_carry", &"one_hand_carry", &"two_hand_carry"],
		"Newspaper bundle (6.0 kg) evaluates as carryable (capability=%s)" % str(eval_paper.get("capability"))
	)
	_assert(not bool(eval_desk.get("can_carry", true)) and not bool(eval_desk.get("has_wheels", true)), "Oak desk evaluates as non-carryable flat-slide object")
	_assert(bool(eval_cart_empty.get("has_wheels", false)) and bool(eval_cart_loaded.get("can_push", false)), "Wheeled iron handcart (+80 kg cargo) remains pushable via rolling resistance")
	_assert(
		float(eval_cart_loaded.get("breakaway_force_n", INF)) < float(eval_desk.get("breakaway_force_n", 0.0)),
		"Wheeled cart + 80 kg cargo requires less breakaway force (%.1f N) than flat-sliding oak desk (%.1f N)" % [
			float(eval_cart_loaded.get("breakaway_force_n", 0.0)),
			float(eval_desk.get("breakaway_force_n", 0.0)),
		]
	)

	# Compute physical impact impulse & acoustic stimulus for Pillar 3 ecology handoff
	var throw_speed: float = PhysicsCalc.compute_throw_velocity(8.0, 220.0, 0.9)
	_impact_impulse_ns = PhysicsCalc.compute_impact_impulse(8.0, maxf(throw_speed, 2.5), 0.15)
	_impact_acoustic = PhysicsCalc.compute_impact_acoustic_radius(cart, 3.2, 0.85)
	var paper_acoustic: Dictionary = PhysicsCalc.compute_impact_acoustic_radius(paper, 3.2, 0.85)
	_assert(_impact_impulse_ns >= 10.0, "Computed physical impact impulse is finite and >= 10 N·s (%.2f N·s)" % _impact_impulse_ns)
	_assert(
		float(_impact_acoustic.get("alert_radius_m", 0.0)) > float(paper_acoustic.get("alert_radius_m", 0.0)),
		"Iron handcart impact radius (%.1f m) exceeds quiet paper bundle impact (%.1f m)" % [
			float(_impact_acoustic.get("alert_radius_m", 0.0)),
			float(paper_acoustic.get("alert_radius_m", 0.0)),
		]
	)


func _stage_3_ecology_creatures() -> void:
	print("\n[Pillar 3] Rain World-Style Ecology Core & 3 Whitebox Creatures")
	var arena := Node3D.new()
	root.add_child(arena)

	var eco_world := EcologyWorldScript.new()
	eco_world.name = "EcologyWorldState"
	arena.add_child(eco_world)

	var moth := PaperMothScene.instantiate()
	var crawler := PipeCrawlerScene.instantiate()
	var slug := LanternSlugScene.instantiate()
	arena.add_child(moth)
	arena.add_child(crawler)
	arena.add_child(slug)

	moth.global_position = Vector3(0.0, 1.5, 0.0)
	# Keep PipeCrawler outside sense_radius (18m) of PaperMoth so sound investigation is isolated from prey-hunting
	crawler.global_position = Vector3(32.0, 0.2, 0.0)
	slug.global_position = Vector3(-12.0, 0.2, 0.0)

	moth.set_ecology_world(eco_world)
	crawler.set_ecology_world(eco_world)
	slug.set_ecology_world(eco_world)
	await process_frame

	# 3a. Phototaxis: active light near PaperMoth draws it into &"seek_light"
	eco_world.register_light(Vector3(3.0, 1.8, 0.0), 10.0, 2.0, &"kiosk_lamp")
	for _i in 4:
		moth.step_ecology(0.05)
	_assert(moth.current_state == &"seek_light", "PaperMoth exhibits phototaxis toward active light (state=%s)" % str(moth.current_state))

	# 3b. Emit Pillar 2's calculated physical impact sound into EcologyWorldState
	var sound_radius: float = maxf(float(_impact_acoustic.get("alert_radius_m", 12.0)), 12.0)
	var sound_intensity: float = maxf(float(_impact_acoustic.get("intensity_01", 0.85)), 0.85)
	eco_world.emit_sound(Vector3(0.5, 0.5, 0.0), sound_radius, sound_intensity, &"physics_impact_moth")
	eco_world.emit_sound(Vector3(28.0, 0.2, 0.0), sound_radius, sound_intensity, &"physics_impact_crawler")

	for _i in 4:
		eco_world.step_world(0.05)
		moth.step_ecology(0.05)
		crawler.step_ecology(0.05)

	_assert(moth.current_state == &"scatter", "PaperMoth scatters from Pillar 2 impact sound (state=%s)" % str(moth.current_state))
	_assert(crawler.current_state == &"investigate_sound", "PipeCrawler investigates Pillar 2 impact sound (state=%s)" % str(crawler.current_state))

	# 3c. Apply Pillar 2's calculated impact impulse to LanternSlug -> curls into 14 kg living counterweight
	slug.apply_physical_impact(_impact_impulse_ns, slug.global_position, null)
	slug.step_ecology(0.05)
	_slug_counterweight_kg = slug.get_effective_counterweight_mass_kg()
	_assert(slug.is_curled and slug.current_state == &"curled_shell", "LanternSlug curls into armored shell on physical impact")
	_assert(is_equal_approx(_slug_counterweight_kg, 14.0), "Curled LanternSlug provides 14.0 kg living counterweight (got %.1f kg)" % _slug_counterweight_kg)

	arena.queue_free()
	await process_frame


func _stage_4_long_puzzle_flow() -> void:
	print("\n[Pillar 4] Long Puzzle Flow (Newspaper Re-enactment + Structural Mutation + Rollback)")
	# 4a. Direct core engine verification (PuzzleFlowGraph + ReenactmentValidator + StructuralMutationBridge)
	var graph := FlowGraphScript.new("wave4_e2e_graph")
	var sample_clue := _verified_clue_ids[0] if not _verified_clue_ids.is_empty() else "clue_np04_demo"
	graph.add_stage("s1_clue", &"clue", PackedStringArray(), PackedStringArray(), [{"type": "clue_verified", "clue_id": sample_clue}])
	graph.add_stage("s2_weight", &"reenactment", PackedStringArray(["s1_clue"]), PackedStringArray([sample_clue]), [{"type": "mass_on_plate_range", "plate_id": "scale_a", "min_kg": 12.0, "max_kg": 18.0}])
	var dag_check: Dictionary = graph.validate_dag()
	_assert(bool(dag_check.get("ok", false)), "PuzzleFlowGraph validates acyclic DAG")

	var facts := {
		"verified_clues": [sample_clue],
		"plates": {"scale_a": {"mass_kg": _slug_counterweight_kg, "tags": ["living_counterweight"]}},
	}
	var pred_res: Dictionary = ValidatorScript.evaluate_predicates(
		[{"type": "clue_verified", "clue_id": sample_clue}, {"type": "mass_on_plate_range", "plate_id": "scale_a", "min_kg": 12.0, "max_kg": 18.0}],
		facts
	)
	_assert(bool(pred_res.get("ok", false)), "ReenactmentValidator validates Pillar 1 clue + Pillar 3 living counterweight mass")

	var mut_holder := Node3D.new()
	root.add_child(mut_holder)
	var test_wall := Node3D.new()
	test_wall.name = "TestBulkhead"
	test_wall.position = Vector3(0.0, 1.0, 0.0)
	mut_holder.add_child(test_wall)
	var mut_bridge := MutationBridgeScript.new()
	mut_bridge.register_target("wall", test_wall)
	mut_bridge.apply_mutation({"type": "shift_wall_offset", "target": "wall", "offset": Vector3(0.0, 2.5, 0.0)})
	_assert(test_wall.position.is_equal_approx(Vector3(0.0, 3.5, 0.0)), "StructuralMutationBridge shifts target bulkhead deterministically")
	mut_bridge.restore()
	_assert(test_wall.position.is_equal_approx(Vector3(0.0, 1.0, 0.0)), "StructuralMutationBridge restores exact initial transform")
	mut_holder.queue_free()

	# 4b. Full playable ParityReenactmentScenario (4 stages + rollback)
	var scenario := ParityScenarioScript.new()
	scenario.immediate_mutations = true
	root.add_child(scenario)
	await process_frame

	var initial_bulkhead_pos: Vector3 = scenario.corridor_bulkhead.position
	_assert(scenario.get_current_stage_id() == ParityScenarioScript.STAGE_ARCHIVE_CLUES, "ParityReenactmentScenario starts at Stage 1 (archive clues)")

	# Stage 1: Inspect NP-04 & NP-18
	scenario.inspect_newspaper(ParityScenarioScript.ISSUE_NP04_ID)
	scenario.inspect_newspaper(ParityScenarioScript.ISSUE_NP18_ID)
	_assert(scenario.get_current_stage_id() == ParityScenarioScript.STAGE_LAMP_VERIFY, "Inspecting NP-04 & NP-18 advances to Stage 2 (Rule I-03 lamp verification)")

	# Stage 2: Dark verify rejected, active lamp verify advances to Stage 3
	var dark_res: Dictionary = scenario.verify_archive_clues_under_lamp()
	_assert(not bool(dark_res.get("ok", true)) and str(dark_res.get("reason", "")) == "darkness_unverified", "Dark verification rejected under Rule I-03")
	scenario.set_lamp_active(true, "desk_lamp")
	var lit_res: Dictionary = scenario.verify_archive_clues_under_lamp()
	_assert(bool(lit_res.get("ok", false)) and scenario.get_current_stage_id() == ParityScenarioScript.STAGE_PHYSICAL_REENACT, "Lit verification advances to Stage 3 (physical re-enactment)")

	# Stage 3 -> 4: Place LanternSlug's 14.0 kg living counterweight & activate relay within 17s window
	scenario.place_counterweight("lantern_slug_shell", _slug_counterweight_kg)
	_assert(scenario.is_counterweight_in_range() and scenario.relay_window_open, "14.0 kg LanternSlug counterweight arms the 17s relay window")
	scenario.advance_relay_clock(6.5)
	var solve_res: Dictionary = scenario.activate_relay()
	_assert(bool(solve_res.get("ok", false)) and scenario.is_solved, "Activating relay within 17s solves scenario & executes Stage 4 structural mutation")
	_assert(
		scenario.corridor_bulkhead.position.distance_to(initial_bulkhead_pos) > 2.5,
		"Corridor bulkhead shifted vertically by structural mutation (dy=%.2f m)" % (scenario.corridor_bulkhead.position.y - initial_bulkhead_pos.y)
	)
	_assert(bool(scenario.next_district_passage.get_meta(&"passage_unlocked", false)), "Next-district passage unlocked")

	# Rollback verification
	var rb_res: Dictionary = scenario.reset_scenario(true)
	_assert(
		bool(rb_res.get("ok", false))
		and not scenario.is_solved
		and scenario.corridor_bulkhead.position.is_equal_approx(initial_bulkhead_pos)
		and scenario.get_current_stage_id() == ParityScenarioScript.STAGE_ARCHIVE_CLUES,
		"Scenario reset cleanly rolls back bulkhead position and returns to Stage 1"
	)

	scenario.queue_free()
	await process_frame


func _stage_5_wabi_sabi_atmosphere() -> void:
	print("\n[Pillar 5] Wabi-Sabi Dream-City Aesthetics (All 3 Presets under Render-Lite)")
	var holder := Node3D.new()
	root.add_child(holder)

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	holder.add_child(world_env)

	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	holder.add_child(key_light)
	await process_frame

	var is_lite := Stage.is_render_lite()
	_assert(is_lite, "Headless run activates AcademyStage.is_render_lite()")

	var preset_ids: Array[StringName] = [
		Atmosphere.PRESET_DUSK_RAIN_MIST,
		Atmosphere.PRESET_MORNING_STEAM_HAZE,
		Atmosphere.PRESET_LANTERN_NIGHT_INK,
	]
	for pid in preset_ids:
		var preset: WabiSabiPresetScript = Atmosphere.load_preset(pid)
		_assert(preset != null, "Loaded WabiSabiPreset '%s'" % String(pid))
		if preset == null:
			continue
		var res: Dictionary = Atmosphere.apply_preset(root, world_env, preset, holder)
		var env: Environment = world_env.environment
		_assert(env != null and env.fog_enabled == preset.fog_enabled, "Applied '%s' fog/environment cleanly" % String(pid))
		_assert(key_light.light_color.is_equal_approx(preset.sun_color), "Applied '%s' directional key sun color" % String(pid))
		_assert(
			not env.volumetric_fog_enabled and not env.ssao_enabled and not env.glow_enabled,
			"Render-lite safely disables GPU-heavy volumetric fog/SSAO/glow for '%s'" % String(pid)
		)
		_assert(res.has("environment"), "apply_preset returns structured result dict for '%s'" % String(pid))

	holder.queue_free()
	await process_frame
