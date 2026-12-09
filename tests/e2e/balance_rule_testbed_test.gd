extends SceneTree
## End-to-end headless tests for B-01 (BalanceRule) and B-01 × C-01 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules_w2/test_balance_rule/test_balance_rule.tscn):
##      - Auto-wake of B-01 alone, manifest audit, WorldRuleHost.audit() clean
##      - Four-tier progression: balanced (0) -> tilted (2) -> critical (5, warning=true)
##        -> liquidation (7 >= 6, liquidation=true, causal_deficit_high=true, North Exit locked!)
##      - Pay tribute at LedgerTributeTray3D (-2 per deposit) -> net debt drops < 6 -> liquidation lifts!
##   2. BalanceRule.audit() negative checks:
##      - Scale with no LedgerTributeTray3D and no cancellable upstream rule caught
##      - Scale with no balance_liquidation / balance_warning fact_reader caught
##      - Unpayable initial_debt >= debt_limit caught
##   3. Synergy testbed (levels/sandbox_rules_w2/test_synergy_b01_c01/test_synergy_b01_c01.tscn):
##      - Both C-01 and B-01 wake cleanly, combined audit clean
##      - Starts at balance_debt=4 (tilted), AlleyLiquidationGate open
##      - Jumping out FireEscapeWindow triggers C-01 BREACHED -> debt_c01=2 -> SAME FRAME B-01
##        hits 4+2=6 -> balance_liquidation=true, AlleyLiquidationGate slams shut!
##      - Path A (zero-interest cancellation): return to desk, drop key + ring bell -> C-01 CLOSED
##        -> debt_c01=0 -> balance_debt=4 -> liquidation lifts & gate opens!
##      - Path B (alley tribute payment): re-trigger breach -> pay_tribute:alley_tray (-2) ->
##        balance_debt=4 -> liquidation lifts & gate opens!
##
##   godot --headless --path . -s res://tests/e2e/balance_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w2/test_balance_rule/test_balance_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w2/test_synergy_b01_c01/test_synergy_b01_c01.tscn"

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func has_issue(list: PackedStringArray, part: String) -> bool:
	for it in list:
		if it.contains(part):
			return true
	return false

func run() -> void:
	root.size = Vector2i(1280, 720)
	await _test_single_mechanic()
	await _test_audit_negatives()
	await _test_synergy_b01_c01()
	print("\nbalance_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. B-01 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as BalanceRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("B-01") as BalanceRule
	host.set_physics_process(false)
	if rule != null:
		rule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["B-01"]) and host.dormant.has("S-02") and host.dormant.has("C-01"),
		"B-01 wakes alone; other 6 rules stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))

	var exit_door := s.get_node("Rooms/Hall/LiquidationExitGate") as PortalPort3D
	var beacon := s.get_node("Rooms/Hall/NorthLiquidationBeacon") as LiquidationBeacon3D

	# Tier 1: balanced (0)
	check(int(host.fact("balance_debt")) == 0 and str(host.fact("balance_state")) == "balanced" and exit_door.is_open(),
		"starts balanced (0/6) with LiquidationExitGate open")

	# Tier 2: tilted (2)
	lv._route_level_action("b01_record_debt:shortcut:2", {})
	host.step(0.05)
	check(int(host.fact("balance_debt")) == 2 and str(host.fact("balance_state")) == "tilted" and host.fact("balance_warning") == false,
		"borrowing +2 enters tilted state without warning")

	# Tier 3: critical (5 = limit - 1)
	lv._route_level_action("b01_record_debt:heavy:3", {})
	host.step(0.05)
	check(int(host.fact("balance_debt")) == 5 and str(host.fact("balance_state")) == "critical"
		and host.fact("balance_warning") == true and host.fact("balance_liquidation") == false and beacon.is_warning,
		"reaching 5/6 enters critical state with balance_warning == true")

	# Tier 4: liquidation (7 >= 6)
	lv._route_level_action("b01_record_debt:shortcut:2", {})
	host.step(0.05)
	check(int(host.fact("balance_debt")) == 7 and str(host.fact("balance_state")) == "liquidation"
		and host.fact("balance_liquidation") == true and host.fact("causal_deficit_high") == true
		and beacon.is_liquidation and not exit_door.is_open(),
		"exceeding redline (7/6) triggers Hubris Liquidation and slams LiquidationExitGate shut")

	# Pay tribute (-2 -> 5 < 6) -> lifts liquidation immediately!
	lv._route_level_action("pay_tribute:main_tray", {})
	host.step(0.05)
	check(int(host.fact("balance_debt")) == 5 and int(host.fact("balance_paid")) == 2
		and host.fact("balance_liquidation") == false and exit_door.is_open(),
		"paying -2 tribute at LedgerTributeTray3D drops debt to 5/6 and unlocks LiquidationExitGate")

	# Pay 3 more times -> debt reaches 0 (balanced)
	for i in 3:
		lv._route_level_action("pay_tribute:main_tray", {})
	host.step(0.05)
	check(int(host.fact("balance_debt")) == 0 and str(host.fact("balance_state")) == "balanced",
		"paying remaining tribute returns scale cleanly to balanced (0/6)")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. B-01 Audit Negative Checks ──")
	var scope := Node3D.new()
	scope.name = "BadBalanceScope"
	root.add_child(scope)

	var sc := BrassBalanceScale3D.new()
	sc.scale_id = "bad_scale"
	sc.debt_limit = 4
	sc.initial_debt = 6 # >= debt_limit with no tray!
	scope.add_child(sc)

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, "no LedgerTributeTray3D"), "audit catches BrassBalanceScale3D without tribute tray or upstream cancel")
	check(has_issue(warns, "initial_debt"), "audit catches unpayable initial_debt >= debt_limit")
	check(has_issue(warns, "no fact_reader"), "audit catches missing liquidation/warning fact_reader")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_b01_c01() -> void:
	print("\n── 3. B-01 × C-01 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyB01C01TestbedLevel
	var host := lv.world_rules
	var crule := host.system("C-01") as CheckoutRule
	var brule := host.system("B-01") as BalanceRule
	host.set_physics_process(false)
	if crule != null:
		crule.sounds = false
	if brule != null:
		brule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("C-01") and host.awake_ids().has("B-01"),
		"synergy testbed wakes C-01 and B-01 together (C-01 priority 50 before B-01 priority 85)")
	check(host.audit().is_empty(), "synergy testbed combined audit (C-01 + B-01) passes: %s" % ", ".join(host.audit()))

	var liq_gate := s.get_node("Rooms/Alley/AlleyLiquidationGate") as PortalPort3D
	check(int(host.fact("balance_debt")) == 4 and host.fact("balance_liquidation") == false and liq_gate.is_open(),
		"starts at 4/6 debt (tilted) with AlleyLiquidationGate open")

	# Jump out South FireEscapeWindow (z: 7.2 -> 8.8) -> C-01 BREACHED -> debt_c01=2 -> SAME FRAME B-01 liquidation!
	lv.player.global_position = Vector3(3.0, 0.0, 7.2)
	crule.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(3.0, 0.0, 8.8)
	host.step(0.1)
	check(int(host.fact("debt_c01")) == 2 and int(host.fact("balance_debt")) == 6
		and host.fact("balance_liquidation") == true and not liq_gate.is_open(),
		"window breach writes debt_c01=2, tipping B-01 scale to 6/6 liquidation in same frame and locking AlleyLiquidationGate")

	# Path A: Zero-interest cancellation — return to desk, drop key + ring bell -> debt_c01 drops to 0!
	lv._route_level_action("chk_tray:inn", {})
	lv._route_level_action("chk_bell:inn", {})
	host.step(0.1)
	check(int(host.fact("debt_c01")) == 0 and int(host.fact("balance_debt")) == 4
		and host.fact("balance_liquidation") == false and liq_gate.is_open(),
		"Path A (zero-interest checkout): debt_c01 clears to 0, lifting B-01 liquidation & unlocking gate")

	# Path B: Re-trigger breach via reset + window jump, then pay tribute at AlleyTributeTray!
	lv._route_level_action("syn_reset", {})
	lv.player.global_position = Vector3(3.0, 0.0, 7.2)
	crule.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(3.0, 0.0, 8.8)
	host.step(0.1)
	check(host.fact("balance_liquidation") == true and not liq_gate.is_open(), "re-triggered breach liquidation")
	lv._route_level_action("pay_tribute:alley_tray", {})
	host.step(0.1)
	check(int(host.fact("balance_debt")) == 4 and host.fact("balance_liquidation") == false and liq_gate.is_open(),
		"Path B (alley tribute payment): -2 tribute offsets breach debt, lifting liquidation & unlocking gate")

	s.queue_free()
	await physics_frame
