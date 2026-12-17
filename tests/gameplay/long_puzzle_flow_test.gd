extends SceneTree
## Headless integration test for SA-05 Long Puzzle Flow Playable Scenario:
##   Stage 1: Archive Clues (NP-04 imperial_times_1922_4812 & NP-18 delayed_gazette_1922_094)
##   Stage 2: Lamp Verification (Rule I-03 active light enforcement)
##   Stage 3: Physical Re-enactment (12.0..18.0 kg counterweight + 17.0s relay window)
##   Stage 4: Structural Mutation (bulkhead shift, gate unseal, passage unlock, solved fact)
##   Rollback: Clean reset_scenario() restoring exact initial transforms/colliders + full replay.

const ScenarioScript := preload("res://gameplay/puzzle/ParityReenactmentScenario.gd")

var _failures: PackedStringArray = PackedStringArray()


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)


func _initialize() -> void:
	var scenario := ScenarioScript.new()
	scenario.immediate_mutations = true
	root.add_child(scenario)
	scenario.ensure_initialized()

	var initial_bulkhead_pos := scenario.corridor_bulkhead.position
	var gate_col := scenario.sealed_passage_gate.get_node("CollisionRoot/Shape") as CollisionShape3D

	_assert(scenario.get_current_stage_id() == ScenarioScript.STAGE_ARCHIVE_CLUES,
		"Expected initial stage stage_1_archive_clues, got %s" % String(scenario.get_current_stage_id()))
	_assert(not gate_col.disabled, "Sealed passage gate collider must start enabled")
	_assert(not scenario.next_district_passage.visible, "Next district passage must start hidden")

	# ── Stage 1: Archive Clues (NP-04 + NP-18) ──
	var np04 := scenario.inspect_newspaper(ScenarioScript.ISSUE_NP04_ID)
	_assert(bool(np04.get("ok", false)), "NP-04 discovery must succeed")
	_assert(str(np04.get("press_code", "")) == "NP-04", "Expected press_code NP-04")
	_assert(scenario.get_current_stage_id() == ScenarioScript.STAGE_ARCHIVE_CLUES,
		"Should remain in Stage 1 until both NP-04 and NP-18 are discovered")

	var np18 := scenario.inspect_newspaper(ScenarioScript.ISSUE_NP18_ID)
	_assert(bool(np18.get("ok", false)), "NP-18 discovery must succeed")
	_assert(str(np18.get("press_code", "")) == "NP-18", "Expected press_code NP-18")
	_assert(scenario.get_current_stage_id() == ScenarioScript.STAGE_LAMP_VERIFY,
		"Should advance to stage_2_lamp_verification after NP-04 + NP-18")

	# ── Stage 2: Lamp Verification (Rule I-03) ──
	var dark_try := scenario.verify_archive_clues_under_lamp()
	_assert(not bool(dark_try.get("ok", true)), "Rule I-03 must reject clue verification in darkness")
	_assert(str(dark_try.get("reason", "")) == "darkness_unverified", "Expected darkness_unverified reason")
	_assert(scenario.get_current_stage_id() == ScenarioScript.STAGE_LAMP_VERIFY,
		"Stage must not advance when verification fails in darkness")

	scenario.set_lamp_active(true, "brass_desk_lamp")
	var lit_try := scenario.verify_archive_clues_under_lamp()
	_assert(bool(lit_try.get("ok", false)), "Rule I-03 clue verification must succeed under active light")
	_assert(scenario.get_current_stage_id() == ScenarioScript.STAGE_PHYSICAL_REENACT,
		"Should advance to stage_3_physical_reenactment after lamp verification")

	# ── Stage 3: Physical Re-enactment (negative bounds + expiry + positive) ──
	var under := scenario.place_counterweight("small_crate", 8.0)
	_assert(not bool(under.get("in_range", true)), "8.0 kg must be below 12.0..18.0 kg range")
	var under_relay := scenario.activate_relay()
	_assert(not bool(under_relay.get("ok", true)), "Relay must reject underweight counterweight")

	var over := scenario.place_counterweight("heavy_ballast", 14.0) # total 22.0 kg
	_assert(not bool(over.get("in_range", true)), "22.0 kg must exceed 12.0..18.0 kg range")
	var over_relay := scenario.activate_relay()
	_assert(not bool(over_relay.get("ok", true)), "Relay must reject overweight counterweight")

	scenario.remove_counterweight("small_crate") # remaining 14.0 kg -> in range (arms 17s window)
	_assert(scenario.is_counterweight_in_range(), "14.0 kg must be within 12.0..18.0 kg")
	_assert(scenario.relay_window_open, "Relay window must arm when counterweight enters valid range")

	# Expire the 17-second window
	scenario.advance_relay_clock(18.5)
	_assert(scenario.relay_window_timed_out, "Advancing 18.5s must expire the 17.0s relay window")
	var late_relay := scenario.activate_relay()
	_assert(not bool(late_relay.get("ok", true)), "Relay must fail after 17.0s window expires")
	_assert(str(late_relay.get("reason", "")) == "relay_window_expired", "Expected relay_window_expired")

	# Re-arm and complete within 17.0s window
	var rearm := scenario.rearm_relay_window()
	_assert(bool(rearm.get("ok", false)), "Rearming relay window with 14.0 kg must succeed")
	scenario.advance_relay_clock(6.5)
	var solved := scenario.activate_relay()
	_assert(bool(solved.get("ok", false)), "Activating relay at 6.5s with 14.0 kg must succeed")

	# ── Stage 4: Structural Mutation verification ──
	_assert(scenario.is_solved, "Scenario must be marked solved after Stage 4")
	_assert(bool(scenario.controller.get_fact(ScenarioScript.SOLVED_FACT_KEY, false)),
		"puzzle_parity_solved fact must be true")
	_assert(scenario.corridor_bulkhead.position.is_equal_approx(initial_bulkhead_pos + Vector3(0.0, 3.2, 0.0)),
		"CorridorBulkhead must shift by (0, 3.2, 0)")
	_assert(gate_col.disabled and not scenario.sealed_passage_gate.visible,
		"SealedPassageGate must disable collision and hide")
	_assert(scenario.next_district_passage.visible and bool(scenario.next_district_passage.get_meta(&"passage_unlocked", false)),
		"NextDistrictPassage must be visible and unlocked")

	# ── Rollback & Deterministic Replay ──
	var reset_res := scenario.reset_scenario(true)
	_assert(bool(reset_res.get("ok", false)), "reset_scenario() must succeed")
	_assert(not scenario.is_solved, "is_solved must reset to false")
	_assert(not bool(scenario.controller.get_fact(ScenarioScript.SOLVED_FACT_KEY, true)),
		"puzzle_parity_solved fact must reset to false")
	_assert(scenario.get_current_stage_id() == ScenarioScript.STAGE_ARCHIVE_CLUES,
		"Stage must reset to stage_1_archive_clues")
	_assert(scenario.corridor_bulkhead.position.is_equal_approx(initial_bulkhead_pos),
		"CorridorBulkhead must return to exact initial position on reset")
	_assert(not gate_col.disabled and scenario.sealed_passage_gate.visible,
		"SealedPassageGate must restore collider and visibility on reset")
	_assert(not scenario.next_district_passage.visible and not bool(scenario.next_district_passage.get_meta(&"passage_unlocked", true)),
		"NextDistrictPassage must re-lock on reset")

	# Replay once more to guarantee zero stale state
	scenario.inspect_newspaper(ScenarioScript.ISSUE_NP04_ID)
	scenario.inspect_newspaper(ScenarioScript.ISSUE_NP18_ID)
	scenario.set_lamp_active(true)
	scenario.verify_archive_clues_under_lamp()
	scenario.place_counterweight("lantern_slug_weight", 15.0)
	scenario.advance_relay_clock(3.0)
	var replay := scenario.activate_relay()
	_assert(bool(replay.get("ok", false)) and scenario.is_solved,
		"Second full replay after reset must complete cleanly")

	root.remove_child(scenario)
	scenario.free()

	if _failures.is_empty():
		print("PASS long_puzzle_flow_test (4 stages + Rule I-03 + 17s window + mutation + rollback + replay)")
		quit(0)
	else:
		print("FAIL long_puzzle_flow_test (%d failures)" % _failures.size())
		quit(1)
