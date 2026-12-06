extends SceneTree
## Verification Gate: Citadel V2 Multi-Day Stranded World + 4-Layer Benchmark Gate.
## Validates:
##   1. Tool System 1 (`world/environment/` EnvClimate3D + 6 EnvField nodes) mounts cleanly
##   2. Tool System 2 (`framework/rules/RuleAstEngine.gd`) instantiates with 10 orthogonal axioms
##   3. 4-Day irreversible stranded world reaches ESCAPE with zero soft-locks
##   4. Anti-padding invariants: BRR <= 0.20, IDM >= 1.5/min, max_zero_info <= 45s, 0 RNG blockers

const StrandedWorld := preload("res://levels/opening_15m_citadel_v2/CitadelV2StrandedWorld.gd")
const V2Graph := preload("res://levels/opening_15m_citadel_v2/CitadelV2Graph.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		printerr("  [FAIL] ", msg)


func _run() -> void:
	print("=== Citadel V2 Multi-Day Stranded World & Axiom Gate ===")
	var m := StrandedWorld.verify_multiday_state_machine()
	_check(int(m["effective_stay_days"]) >= 4, "Effective stay days = %d (>= 4)" % int(m["effective_stay_days"]))
	_check(float(m["total_optimal_stay_min"]) >= 45.0, "Optimal meaningful stay = %.2f min (>= 45 min)" % float(m["total_optimal_stay_min"]))
	_check(int(m["orthogonal_axiom_count"]) >= 8 and int(m["orthogonal_axiom_count"]) <= 12, "Orthogonal axioms = %d (in [8, 12])" % int(m["orthogonal_axiom_count"]))
	_check(float(m["enemy_player_symmetry_ratio"]) >= 0.70, "Enemy-player symmetry = %.2f (>= 0.70)" % float(m["enemy_player_symmetry_ratio"]))
	_check(int(m["diagnostic_chain_count"]) >= 6, "Diagnostic causal chains = %d (>= 6)" % int(m["diagnostic_chain_count"]))
	_check(int(m["rule_conflict_loophole_count"]) >= 2, "Rule-conflict loopholes = %d (>= 2)" % int(m["rule_conflict_loophole_count"]))
	_check(float(m["backtracking_redundancy_ratio"]) <= 0.20, "Backtracking redundancy BRR = %.3f (<= 0.20)" % float(m["backtracking_redundancy_ratio"]))
	_check(float(m["info_density_per_min"]) >= 1.5, "Info density IDM = %.2f/min (>= 1.5/min)" % float(m["info_density_per_min"]))
	_check(float(m["max_zero_info_stretch_s"]) <= 45.0, "Max zero-info stretch = %.1fs (<= 45s)" % float(m["max_zero_info_stretch_s"]))
	_check(int(m["rng_validation_blockers"]) == 0, "Zero RNG blockers on known-rule verification")
	_check(bool(m["multiday_state_softlock_free"]), "Multi-day state machine Tarjan/BFS zero soft-locks")
	_check(int(m["godot_tool_systems_wired"]) == 2, "Both native Godot tool systems wired")

	# Live scene mount check for Tool System 1 + Tool System 2
	var root := Node3D.new()
	get_root().add_child(root)
	var mounted := StrandedWorld.mount_into_level(root)
	await process_frame
	var env_nodes: Array = mounted.get("mounted_env_nodes", [])
	_check(env_nodes.size() >= 6, "Mounted %d live ArchBuilder EnvField nodes (>= 6)" % env_nodes.size())
	_check(mounted.get("rule_engine", null) != null, "Live RuleAstEngine instance created")

	# Cross-check with V2Graph 5-zone progression
	var g := V2Graph.generate(1900)
	var prog := V2Graph.analyze_progression(g)
	_check(bool(prog.get("reachable_goal", false)), "5-zone spatial graph progression ok=true")

	root.queue_free()
	await process_frame
	print("=== Summary: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
