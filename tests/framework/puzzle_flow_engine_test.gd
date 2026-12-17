extends SceneTree
## Headless unit & integration test for framework/puzzle/ Long Puzzle Flow Core Engine:
##   - PuzzleFlowGraph (ordered + branching DAG, validation, advancement, reset, serialization)
##   - ReenactmentValidator (all 6 typed predicates: pass, fail, edge cases)
##   - StructuralMutationBridge (capture, all 5 mutation ops, deterministic restore rollback)

const _FlowGraph := preload("res://framework/puzzle/PuzzleFlowGraph.gd")
const _Validator := preload("res://framework/puzzle/ReenactmentValidator.gd")
const _MutationBridge := preload("res://framework/puzzle/StructuralMutationBridge.gd")

var _failed: bool = false


class _MockMechanismNode extends Node3D:
	var pressure_atm: float = 1.0
	var valve_state: String = "closed"
	var method_log: PackedStringArray = PackedStringArray()

	func set_valve(state: String) -> void:
		valve_state = state
		method_log.append("set_valve:" + state)


func _initialize() -> void:
	_test_reenactment_validator()
	_test_puzzle_flow_graph_dag_and_serialization()
	_test_puzzle_flow_graph_cycle_detection()
	_test_structural_mutation_bridge()

	if _failed:
		push_error("[puzzle_flow_engine_test] FAILED")
		quit(1)
	else:
		print("[puzzle_flow_engine_test] ALL TESTS PASSED")
		quit(0)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)


func _test_reenactment_validator() -> void:
	var predicates: Array = [
		{"id": "p_clue", "type": "clue_verified", "clue_id": "np04_moisture_8_5"},
		{"id": "p_mass", "type": "mass_on_plate_range", "plate_id": "weighhouse_basket", "min_kg": 12.0, "max_kg": 18.0, "forbidden_tags": ["wet_yarn"]},
		{"id": "p_beam", "type": "light_beam_active", "target_id": "timeball_sensor", "min_duration_sec": 1.5},
		{"id": "p_win", "type": "timing_window_sec", "window_id": "dual_clock_17s", "min_sec": 1.0, "max_sec": 17.0},
		{"id": "p_fact", "type": "rule_fact_equals", "fact_key": "east_eye_open", "expected": true},
		{"id": "p_place", "type": "object_placed_at", "object_id": "master_clock_plaque", "zone_id": "left_column"},
	]

	# 1. Empty facts -> all 6 predicates fail cleanly
	var empty_res: Dictionary = _Validator.evaluate_predicates(predicates, {})
	_assert(not bool(empty_res["ok"]), "Validator rejects empty facts")
	_assert(int(empty_res["matched"]) == 0 and int(empty_res["total"]) == 6, "Validator reports 0/6 matched on empty facts")
	_assert((empty_res["missing"] as PackedStringArray).size() == 6, "Validator reports 6 missing entries on empty facts")

	# 2. Partial + forbidden tag + out-of-range failures
	var partial_facts: Dictionary = {
		"verified_clues": PackedStringArray(["np04_moisture_8_5"]),
		"plates": {"weighhouse_basket": {"mass_kg": 15.0, "tags": ["wet_yarn"]}},
		"light_beams": {"timeball_sensor": {"active": true, "duration_sec": 0.5}},
		"timing_windows": {"dual_clock_17s": 22.0},
		"rule_facts": {"east_eye_open": true},
		"placements": {"left_column": "master_clock_plaque"},
	}
	var partial_res: Dictionary = _Validator.evaluate_predicates(predicates, partial_facts)
	_assert(not bool(partial_res["ok"]), "Validator fails when forbidden tag / short beam / late timing")
	_assert(int(partial_res["matched"]) == 3, "Validator matches 3/6 on partial facts")
	_assert((partial_res["missing"] as PackedStringArray).size() == 3, "Validator reports 3 missing entries on partial facts")

	# 3. Full passing facts
	var pass_facts: Dictionary = {
		"verified_clues": PackedStringArray(["np04_moisture_8_5"]),
		"plates": {"weighhouse_basket": {"mass_kg": 15.5, "tags": ["dry_yarn"]}},
		"light_beams": {"timeball_sensor": {"active": true, "duration_sec": 2.0}},
		"timing_windows": {"dual_clock_17s": 14.2},
		"rule_facts": {"east_eye_open": true},
		"placements": {"left_column": "master_clock_plaque"},
	}
	var pass_res: Dictionary = _Validator.evaluate_predicates(predicates, pass_facts)
	_assert(bool(pass_res["ok"]), "Validator passes when all 6 typed predicates are satisfied")
	_assert(int(pass_res["matched"]) == 6 and (pass_res["missing"] as PackedStringArray).is_empty(), "Validator reports 6/6 matched and empty missing")

	# 4. Timestamp delta timing + require_absent + coordinate distance + unknown predicate
	var extra_preds: Array = [
		{"type": "timing_window_sec", "start_fact": "t_master", "end_fact": "t_hall", "min_sec": 2.0, "max_sec": 17.0},
		{"type": "object_placed_at", "object_id": "scrap_crate", "zone_id": "east_eye", "require_absent": true},
		{"type": "object_placed_at", "object_id": "iron_shim", "zone_id": "tower2_base", "max_distance_m": 0.5},
		{"type": "rule_fact_equals", "fact_key": "moisture_pct", "expected": 8.5, "tolerance": 0.01},
	]
	var extra_facts: Dictionary = {
		"t_master": 100.0,
		"t_hall": 112.5,
		"placements": {"east_eye": []},
		"object_positions": {"iron_shim": Vector3(1.0, 0.0, 2.0)},
		"zone_positions": {"tower2_base": Vector3(1.2, 0.0, 2.1)},
		"moisture_pct": 8.502,
	}
	var extra_res: Dictionary = _Validator.evaluate_predicates(extra_preds, extra_facts)
	_assert(bool(extra_res["ok"]) and int(extra_res["matched"]) == 4, "Validator handles timestamp delta, require_absent, distance, and float tolerance")

	var bad_res: Dictionary = _Validator.evaluate_predicates([{"type": "nonexistent_pred"}], {})
	_assert(not bool(bad_res["ok"]) and (bad_res["missing"] as PackedStringArray).size() == 1, "Validator rejects unknown predicate type gracefully")


func _test_puzzle_flow_graph_dag_and_serialization() -> void:
	var g := _FlowGraph.new("district_01_parity")
	var completed_events: PackedStringArray = PackedStringArray()
	var goal_signal_count: Array[int] = [0]
	g.stage_completed.connect(func(sid: String, _data: Dictionary): completed_events.append(sid))
	g.graph_completed.connect(func(): goal_signal_count[0] += 1)

	# Build branching & converging DAG:
	#   clue_press -> (reenact_weight || reenact_clock) -> mutate_bulkhead -> goal_passage
	_assert(g.add_stage("clue_press", &"clue", PackedStringArray(), PackedStringArray(["np04_moisture"])), "Add clue stage")
	_assert(g.add_stage("reenact_weight", &"reenactment", PackedStringArray(["clue_press"]), PackedStringArray(), [
		{"type": "mass_on_plate_range", "plate_id": "basket_a", "min_kg": 12.0, "max_kg": 18.0},
	]), "Add branch A reenactment stage")
	_assert(g.add_stage("reenact_clock", &"reenactment", PackedStringArray(["clue_press"]), PackedStringArray(), [
		{"type": "timing_window_sec", "window_id": "relay_17s", "max_sec": 17.0},
	]), "Add branch B reenactment stage")
	_assert(g.add_stage("mutate_bulkhead", &"mutation", PackedStringArray(["reenact_weight", "reenact_clock"]), PackedStringArray(), [], [
		{"op": "shift_position", "target": "bulkhead", "offset": Vector3(0.0, 3.0, 0.0)},
	]), "Add converging mutation stage")
	_assert(g.add_stage("goal_passage", &"goal", PackedStringArray(["mutate_bulkhead"]), PackedStringArray(), [
		{"type": "rule_fact_equals", "fact_key": "passage_crossed", "expected": true},
	]), "Add goal stage")

	var dag_check: Dictionary = g.validate_dag()
	_assert(bool(dag_check["ok"]), "Valid branching DAG passes validate_dag()")
	_assert(g.get_stage_status("clue_press") == _FlowGraph.STATUS_AVAILABLE, "Root stage starts available")
	_assert(g.get_stage_status("reenact_weight") == _FlowGraph.STATUS_LOCKED, "Child branch starts locked")
	_assert(g.get_stage_status("missing_stage") == _FlowGraph.STATUS_UNKNOWN, "Unknown stage returns STATUS_UNKNOWN")

	# Cannot advance without required clue
	var blocked: Dictionary = g.can_advance("clue_press", {})
	_assert(not bool(blocked["ok"]) and str(blocked["reason"]) == "required_clues_missing", "Stage blocks when required clue missing")

	# Advance root clue stage
	var adv_clue: Dictionary = g.advance_stage("clue_press", {"verified_clues": ["np04_moisture"]})
	_assert(bool(adv_clue["ok"]), "Root clue stage advances when clue present")
	_assert(g.get_stage_status("reenact_weight") == _FlowGraph.STATUS_AVAILABLE and g.get_stage_status("reenact_clock") == _FlowGraph.STATUS_AVAILABLE, "Both parallel branches unlock after clue")
	_assert(g.get_stage_status("mutate_bulkhead") == _FlowGraph.STATUS_LOCKED, "Converging mutation stays locked until both branches finish")

	# Complete branch B first (out-of-order branching)
	var adv_b: Dictionary = g.advance_stage("reenact_clock", {"timing_windows": {"relay_17s": 9.5}})
	_assert(bool(adv_b["ok"]), "Branch B advances independently")
	_assert(g.get_stage_status("mutate_bulkhead") == _FlowGraph.STATUS_LOCKED, "Converging mutation still locked with only 1 of 2 branches done")

	# Serialize mid-progress -> restore into fresh PuzzleFlowGraph
	var payload: Dictionary = g.to_dict()
	var json_roundtrip: Variant = JSON.parse_string(JSON.stringify(payload))
	_assert(json_roundtrip is Dictionary, "Serialized graph is valid JSON")
	var g2 := _FlowGraph.new()
	_assert(g2.from_dict(json_roundtrip as Dictionary), "Fresh graph deserializes from JSON roundtrip")
	_assert(g2.get_stage_status("clue_press") == _FlowGraph.STATUS_COMPLETED, "Deserialized graph preserves clue_press completed")
	_assert(g2.get_stage_status("reenact_clock") == _FlowGraph.STATUS_COMPLETED, "Deserialized graph preserves reenact_clock completed")
	_assert(g2.get_stage_status("reenact_weight") == _FlowGraph.STATUS_AVAILABLE, "Deserialized graph preserves reenact_weight available")

	# Complete branch A, then mutation, then goal on g
	_assert(bool(g.advance_stage("reenact_weight", {"plates": {"basket_a": 15.0}})["ok"]), "Branch A advances")
	_assert(g.get_stage_status("mutate_bulkhead") == _FlowGraph.STATUS_AVAILABLE, "Converging mutation unlocks once both branches complete")
	var adv_mut: Dictionary = g.advance_stage("mutate_bulkhead", {})
	_assert(bool(adv_mut["ok"]) and (adv_mut["mutations"] as Array).size() == 1, "Mutation stage returns authored mutations list")
	_assert(not g.is_goal_reached(), "Goal not yet reached before goal stage completes")

	var adv_goal: Dictionary = g.advance_stage("goal_passage", {"passage_crossed": true})
	_assert(bool(adv_goal["ok"]) and g.is_goal_reached(), "Goal stage completes and reaches graph goal")
	_assert(goal_signal_count[0] == 1 and completed_events.size() == 5, "Signals fired cleanly for all 5 stages and 1 goal")

	# Reset preserves definitions and clears progress
	g.reset()
	_assert(g.get_stage_status("clue_press") == _FlowGraph.STATUS_AVAILABLE, "Reset restores root stage to available")
	_assert(g.get_stage_status("goal_passage") == _FlowGraph.STATUS_LOCKED, "Reset relocks downstream stages")
	_assert(not g.is_goal_reached() and g.get_completed_stages().is_empty(), "Reset clears completed stages")


func _test_puzzle_flow_graph_cycle_detection() -> void:
	var cyc := _FlowGraph.new("cycle_test")
	cyc.add_stage("a", &"clue", PackedStringArray(["b"]))
	cyc.add_stage("b", &"reenactment", PackedStringArray(["a"]))
	var res: Dictionary = cyc.validate_dag()
	_assert(not bool(res["ok"]), "validate_dag() rejects cyclic dependency graph")


func _test_structural_mutation_bridge() -> void:
	var container := Node3D.new()
	container.name = "MutationTestRoot"
	root.add_child(container)

	var bulkhead := StaticBody3D.new()
	bulkhead.name = "Bulkhead"
	bulkhead.position = Vector3(2.0, 0.0, -4.0)
	var col := CollisionShape3D.new()
	col.name = "BulkheadCol"
	col.shape = BoxShape3D.new()
	col.disabled = false
	bulkhead.add_child(col)
	container.add_child(bulkhead)

	var mech := _MockMechanismNode.new()
	mech.name = "SteamValve"
	mech.position = Vector3(-1.0, 1.5, 0.0)
	mech.visible = true
	mech.pressure_atm = 2.0
	mech.valve_state = "closed"
	container.add_child(mech)

	var bridge := _MutationBridge.new()
	var captured: int = bridge.capture({"bulkhead": bulkhead, "valve": mech})
	_assert(captured == 2 and bridge.has_snapshot(bulkhead) and bridge.has_snapshot(mech), "StructuralMutationBridge captures both target nodes")

	var mutations: Array = [
		{"op": "shift_position", "target": "bulkhead", "offset": Vector3(0.0, 3.5, 0.0)},
		{"op": "set_collision_enabled", "target": "bulkhead", "enabled": false},
		{"op": "set_visible", "target": "valve", "visible": false},
		{"op": "set_property", "target": "valve", "property": "pressure_atm", "value": 6.5},
		{"op": "call_method", "target": "valve", "method": "set_valve", "args": ["open"], "restore_method": "set_valve", "restore_args": ["closed"]},
	]

	var apply_res: Dictionary = bridge.apply_mutations(mutations)
	_assert(bool(apply_res["ok"]) and int(apply_res["applied"]) == 5, "All 5 structural mutation ops apply cleanly")
	_assert(bulkhead.position.is_equal_approx(Vector3(2.0, 3.5, -4.0)), "shift_position moves bulkhead deterministically")
	_assert(col.disabled == true, "set_collision_enabled disables descendant CollisionShape3D")
	_assert(mech.visible == false, "set_visible hides target node")
	_assert(is_equal_approx(mech.pressure_atm, 6.5), "set_property mutates custom property")
	_assert(mech.valve_state == "open", "call_method invokes target method")

	# Rollback via restore()
	var restore_res: Dictionary = bridge.restore()
	_assert(bool(restore_res["ok"]) and int(restore_res["restored"]) == 2, "restore() succeeds on both captured nodes")
	_assert(bulkhead.position.is_equal_approx(Vector3(2.0, 0.0, -4.0)), "restore() rolls back bulkhead position")
	_assert(col.disabled == false, "restore() re-enables CollisionShape3D")
	_assert(mech.visible == true, "restore() restores visibility")
	_assert(is_equal_approx(mech.pressure_atm, 2.0), "restore() restores custom property")
	_assert(mech.valve_state == "closed", "restore() executes restore_method hook")

	# Re-apply after restore (deterministic replay)
	var replay_res: Dictionary = bridge.apply_mutations(mutations)
	_assert(bool(replay_res["ok"]) and bulkhead.position.is_equal_approx(Vector3(2.0, 3.5, -4.0)), "Re-applying mutations after restore is deterministic")

	# Cleanup spawned nodes so headless exit has zero leaked instances
	bridge.clear_snapshots()
	container.queue_free()
	root.remove_child(container)
	container.free()
