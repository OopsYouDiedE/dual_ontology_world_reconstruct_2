extends SceneTree
## E2E headless test for E-02 (EssenceAssimilationRule) single-mechanic testbed, audit() negative
## checks, save_state/load_state persistence, and E-02 × D-04 × I-02 grand finale synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/essence_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w5/test_essence_rule/test_essence_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w5/test_synergy_e02_d04_i02/test_synergy_e02_d04_i02.tscn"

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	await _test_single_mechanic()
	await _test_audit_negative_cases()
	await _test_synergy_e02_d04_i02()
	print("\nessence_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _cross_one_stage(e02: EssenceAssimilationRule, host: WorldRuleHost, altar_id: String) -> void:
	# Invoke until warning triggers, then confirm once during warning to cross stage irreversibly
	for _i in range(4):
		e02.handle_action("invoke_arcane:" + altar_id)
		host.step(0.05)
		if bool(host.fact("essence_warning", false)):
			break
	e02.handle_action("invoke_arcane:" + altar_id)
	host.step(0.05)

func _test_single_mechanic() -> void:
	print("\n── 1. E-02 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var e02 := host.system("E-02") as EssenceAssimilationRule
	check(e02 != null and host.awake_ids() == PackedStringArray(["E-02"]), "E-02 wakes alone; other 20 rules stay dormant")
	e02.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var mortal_gate := scene.find_child("MortalExitGate", true, false) as FactSwitch3D
	var ascend_gate := scene.find_child("AscensionGate", true, false) as FactSwitch3D

	# Branch A: Invoke twice to trigger 10s frost-breath warning -> soothe with tea -> stays Stage 0 & mortal!
	e02.handle_action("invoke_arcane:winter_altar")
	e02.handle_action("invoke_arcane:winter_altar")
	host.step(0.05)
	check(
		bool(host.fact("essence_warning", false)) and bool(host.fact("frost_breath_active", false)) and int(host.fact("essence_stage", -1)) == 0,
		"acute strain >= 0.75 triggers 10s frost-breath warning without involuntary stage crossing"
	)

	e02.handle_action("soothe_strain:hearth_tea_01")
	host.step(0.05)
	check(
		not bool(host.fact("essence_warning", true)) and int(host.fact("essence_stage", -1)) == 0 and bool(host.fact("human_privilege_intact", false)) and mortal_gate.index == 1 and ascend_gate.index == 0,
		"Branch A: tea/smoke suppresses acute strain, keeping Stage 0 and MortalExitGate open"
	)

	# Branch B: Intentional 2nd confirmation crosses Stage 0 -> 1; tea CANNOT revert Stage 1!
	_cross_one_stage(e02, host, "winter_altar")
	check(int(host.fact("essence_stage", -1)) == 1, "intentional confirmation during warning irreversibly crosses to Stage 1")

	e02.handle_action("soothe_strain:hearth_tea_01")
	host.step(0.05)
	check(int(host.fact("essence_stage", -1)) == 1, "tea/smoke cannot revert already-crossed Stage 1")

	# Verify save_state() / load_state() persistence of irreversible essence_stage
	var saved := e02.save_state()
	e02.reset_all()
	check(int(e02.essence_stage) == 0, "reset_all clears stage for test verification")
	e02.load_state(saved)
	host.step(0.05)
	check(int(host.fact("essence_stage", -1)) == 1, "save_state/load_state persists irreversible essence_stage")

	# Cross Stage 1 -> 2 -> 3: human privilege lost, MortalExitGate locks, AscensionGate unlocks!
	_cross_one_stage(e02, host, "winter_altar")
	_cross_one_stage(e02, host, "winter_altar")
	check(
		int(host.fact("essence_stage", -1)) == 3 and not bool(host.fact("human_privilege_intact", true)) and bool(host.fact("essence_ascended", false)) and mortal_gate.index == 0 and ascend_gate.index == 1,
		"Branch B: Stage 3 locks MortalExitGate and unlocks AscensionGate!"
	)

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. E-02 Audit Negative Checks ──")
	var s1 := Node3D.new()
	root.add_child(s1)
	var a1 := ArcaneAltar3D.new()
	a1.altar_id = "orphan_altar"
	s1.add_child(a1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var au1 := h1.audit()
	check(not au1.is_empty() and "no TeaSmokeStation3D" in " ".join(au1), "audit catches ArcaneAltar3D without TeaSmokeStation3D")
	h1.queue_free()
	s1.queue_free()
	await process_frame

func _test_synergy_e02_d04_i02() -> void:
	print("\n── 3. E-02 × D-04 × I-02 Grand Finale Synergy Testbed ──")
	var packed := load(SYNERGY_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "synergy testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var awake := host.awake_ids()
	check(awake.has("E-02") and awake.has("D-04") and awake.has("I-02"), "grand finale wakes I-02, E-02, and D-04 together")
	var e02 := host.system("E-02") as EssenceAssimilationRule
	var d04 := host.system("D-04") as CountingDaemonRule
	var i02 := host.system("I-02") as TelegraphRule
	check(i02.phase_priority() < e02.phase_priority() and e02.phase_priority() < d04.phase_priority(), "priority order: I-02 (50) < E-02 (80) < D-04 (90)")
	e02.sounds = false
	d04.sounds = false
	i02.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "grand finale combined audit (I-02 + E-02 + D-04) passes: " + ", ".join(comb_audit))

	var inner_door := scene.find_child("SanctumInnerDoor", true, false) as FactSwitch3D
	var ascend_exit := scene.find_child("AscendedFinaleExit", true, false) as FactSwitch3D

	# 1) D-04: Refill coins & scatter to stall FinaleCountingDaemon
	d04.handle_action("pickup_scatter:finale_coins")
	d04.handle_action("throw_scatter:7.0,4.0")
	host.step(0.2)
	check(bool(host.fact("counting_daemon_stalled", false)), "D-04: scattered coins stall FinaleCountingDaemon")

	# 2) I-02: Transmit raw syllables on FinaleTelegraphDesk -> opens SanctumInnerDoor
	i02.handle_action("telegraph_send:finale_telegraph:raw")
	host.step(0.05)
	check(bool(host.fact("tg_cmd_sanctum_open", false)) and inner_door.index == 1, "I-02: raw syllable transmission opens SanctumInnerDoor")

	# 3) E-02: Cross all 3 stages at FinaleArcaneAltar -> unlocks AscendedFinaleExit!
	_cross_one_stage(e02, host, "finale_altar")
	_cross_one_stage(e02, host, "finale_altar")
	_cross_one_stage(e02, host, "finale_altar")
	check(
		bool(host.fact("essence_ascended", false)) and ascend_exit.index == 1,
		"E-02: Stage 3 ascension unlocks AscendedFinaleExit — all 21 ROLLOUT_TIER1 rules complete!"
	)

	scene.queue_free()
	await process_frame
