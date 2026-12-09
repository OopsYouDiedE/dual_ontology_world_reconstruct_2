extends SceneTree
## End-to-end headless tests for T-01 (PendulumRule) and T-01 × S-06 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules/test_pendulum_rule/test_pendulum_rule.tscn):
##      - Auto-wake of T-01 alone, manifest audit, WorldRuleHost.audit() clean
##      - Sync watch (`sync_watch:hall`) -> watch_synced_hall == true, watch_offset_hall == 0
##      - Push gate during safe window -> lands at NormalLanding (not warped)
##      - Advance distorted 8.1s pendulum through 2 half-cycles -> double-tick window activates (2.0s)
##      - Push gate during natural double-tick -> warps to WrongWarpLanding, temporal_gate_warped_main_iron_gate == true
##      - Collect Hidden Wing Key & use one-way return door back to Hall
##      - Reset -> manually offset watch (+1 beat) -> immediate double-tick -> warp into Wing cleanly
##   2. PendulumRule.audit() negative checks:
##      - TemporalGate3D referencing missing pendulum_id caught
##      - TemporalGate3D with empty wrong_warp_target caught
##      - Drifting TemporalPendulum3D without PocketWatchSyncPoint3D caught
##   3. Synergy testbed (levels/sandbox_rules/test_synergy_t01_s06/test_synergy_t01_s06.tscn):
##      - Both S-06 and T-01 wake cleanly, combined audit clean
##      - Offset watch + push gate -> warps to SpinWing (`temporal_gate_warped_main_iron_gate == true`)
##      - Return switch still Blocked (`index == 0`) before orbiting pillar
##      - Orbit central pillar across BranchCutPlane3D (`phase_wing == 1`) -> FactSwitch3D flips to ReturnOpen (`index == 1`)!
##
##   godot --headless --path . -s res://tests/e2e/pendulum_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules/test_pendulum_rule/test_pendulum_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules/test_synergy_t01_s06/test_synergy_t01_s06.tscn"

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func sim(host: WorldRuleHost, seconds: float) -> void:
	var n := maxi(1, int(round(seconds / 0.1)))
	for i in n:
		host.step(0.1)

func has_issue(list: PackedStringArray, part: String) -> bool:
	for it in list:
		if it.contains(part):
			return true
	return false

func run() -> void:
	root.size = Vector2i(1280, 720)
	await _test_single_mechanic()
	await _test_audit_negatives()
	await _test_synergy_t01_s06()
	print("\npendulum_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. T-01 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as PendulumRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("T-01") as PendulumRule
	host.set_physics_process(false)
	if rule != null:
		rule.sounds = false
		rule.reset_all()
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["T-01"]) and host.dormant.has("S-02") and host.dormant.has("U-02"),
		"T-01 wakes alone; S-02, S-06, C-01, U-02 stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))
	check(is_equal_approx(float(host.fact("pendulum_period_hall")), 8.1) and host.fact("pendulum_drifting_hall") == true,
		"hall pendulum reports 8.1s distorted period")

	# Sync watch
	lv._route_level_action("sync_watch:hall", {})
	host.step(0.05)
	check(host.fact("watch_synced_hall") == true and int(host.fact("watch_offset_hall")) == 0 and host.fact("pendulum_double_tick") == false,
		"sync_watch:hall calibrates watch with offset 0 and no active double-tick")

	# Push gate in safe window -> NormalLanding (z < 0)
	lv._route_level_action("push_temporal_gate:main_iron_gate", {})
	host.step(0.05)
	check(lv.player.global_position.z < -0.5 and host.fact("temporal_gate_warped_main_iron_gate") == false,
		"pushing gate in safe window reaches NormalLanding without warping")

	# Return to hall, advance distorted pendulum ~8.2s (2 half-cycles of 8.1s) -> natural double-tick!
	lv.player.global_position = Vector3(5.0, 0.0, 7.0)
	sim(host, 8.2)
	check(host.fact("pendulum_double_tick") == true and host.fact("pendulum_double_tick_hall") == true,
		"8.1s distorted pendulum triggers 2.0s double-tick window after 2 half-cycles")
	var gate := s.get_node("Rooms/Hall/MainIronGate") as TemporalGate3D
	check(gate.in_double_tick, "TemporalGate3D brass lamp reflects double-tick state")

	# Push gate during double-tick -> warps to Safe Mis-Warped Wing (x > 13.0)
	lv._route_level_action("push_temporal_gate:main_iron_gate", {})
	host.step(0.05)
	check(lv.player.global_position.x > 13.0 and host.fact("temporal_gate_warped_main_iron_gate") == true,
		"pushing gate during double-tick warps player to Mis-Warped Wing and sets temporal_gate_warped_main_iron_gate")

	# Collect Hidden Wing Key and return via one-way return door
	lv._route_level_action("t01_take_wing_key", {})
	check(lv.wing_key_taken, "Hidden Wing Key collected inside safe mis-warped wing")
	lv._route_level_action("t01_return_hall", {})
	check(lv.player.global_position.x < 10.0, "one-way return door safely returns player to Hall")

	# Reset -> manual offset (+1 beat) -> immediate double-tick -> deliberate warp!
	lv._route_level_action("t01_reset", {})
	host.step(0.05)
	check(host.fact("pendulum_double_tick") == false and host.fact("temporal_gate_warped_main_iron_gate") == false,
		"reset clears double-tick and warp state")
	lv._route_level_action("offset_watch:hall", {})
	host.step(0.05)
	check(int(host.fact("watch_offset_hall")) == 1 and host.fact("pendulum_double_tick_hall") == true,
		"manual watch offset (+1 beat) immediately primes double-tick resonance")
	lv._route_level_action("push_temporal_gate:main_iron_gate", {})
	host.step(0.05)
	check(lv.player.global_position.x > 13.0 and host.fact("temporal_gate_warped_main_iron_gate") == true,
		"deliberate offset warp succeeds immediately without waiting")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. T-01 Audit Negative Checks ──")
	var scope := Node3D.new()
	scope.name = "BadTemporalScope"
	root.add_child(scope)

	var p := TemporalPendulum3D.new()
	p.pendulum_id = "orphan_pendulum"
	p.drifting = true
	scope.add_child(p)

	var g := TemporalGate3D.new()
	g.gate_id = "bad_gate"
	g.pendulum_id = "missing_pendulum"
	scope.add_child(g)

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, "no PocketWatchSyncPoint3D"), "audit catches drifting pendulum without PocketWatchSyncPoint3D")
	check(has_issue(warns, "missing pendulum_id"), "audit catches TemporalGate3D bound to missing pendulum_id")
	check(has_issue(warns, "wrong_warp_target"), "audit catches TemporalGate3D with empty/invalid wrong_warp_target")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_t01_s06() -> void:
	print("\n── 3. T-01 × S-06 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyT01S06TestbedLevel
	var host := lv.world_rules
	var prule := host.system("T-01") as PendulumRule
	var srule = host.system("S-06")
	host.set_physics_process(false)
	if prule != null:
		prule.sounds = false
		prule.reset_all()
	if srule != null:
		srule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("T-01") and host.awake_ids().has("S-06") and host.dormant.has("S-02") and host.dormant.has("C-01"),
		"synergy testbed wakes T-01 and S-06 together")
	check(host.audit().is_empty(), "synergy testbed combined audit (T-01 + S-06) passes: %s" % ", ".join(host.audit()))

	var ret_sw := s.get_node("Rooms/SpinWing/WingReturnSwitch") as FactSwitch3D
	check(ret_sw.index == 0, "WingReturnSwitch starts Blocked (index == 0)")

	# 1. Offset watch + push gate -> warp into Mis-Warped Spin Wing
	lv._route_level_action("offset_watch:hall", {})
	host.step(0.05)
	lv._route_level_action("push_temporal_gate:main_iron_gate", {})
	host.step(0.05)
	check(lv.player.global_position.x > 13.0 and host.fact("temporal_gate_warped_main_iron_gate") == true,
		"offset + push warps player into Mis-Warped Spin Wing")
	check(ret_sw.index == 0, "WingReturnSwitch remains Blocked before orbiting pillar (phase_wing == 0)")

	# 2. Orbit central pillar across WingSpinCut at (20.8, 0, 5.0) from z=4.0 -> z=6.0
	lv.player.global_position = Vector3(20.5, 0.0, 4.0)
	srule.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(20.5, 0.0, 5.0)
	host.step(0.1)
	lv.player.global_position = Vector3(20.5, 0.0, 6.0)
	host.step(0.1)
	check(int(host.fact("phase_wing")) == 1, "orbiting wing pillar turns phase_wing to 1")
	check(ret_sw.index == 1 and ret_sw.current_name() == "ReturnOpen",
		"FactSwitch3D reads phase_wing == 1 and temporal_gate_warped_main_iron_gate -> reveals ReturnOpen portal!")

	s.queue_free()
	await physics_frame
