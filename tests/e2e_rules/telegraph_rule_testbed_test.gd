extends SceneTree
## E2E headless test for I-02 (TelegraphRule) single-mechanic testbed, audit() negative
## checks, and I-02 × S-02 blackout unanchor synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/telegraph_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w3/test_telegraph_rule/test_telegraph_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w3/test_synergy_i02_s02/test_synergy_i02_s02.tscn"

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
	await _test_synergy_i02_s02()
	print("\ntelegraph_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 0.25) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. I-02 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var i02 := host.system("I-02") as TelegraphRule
	check(i02 != null and host.awake_ids() == PackedStringArray(["I-02"]), "I-02 wakes alone; other 13 rules stay dormant")
	i02.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var sluice := scene.find_child("SluiceGate", true, false) as FactSwitch3D

	# 1) Send raw syllables on safe_exchange -> tg_cmd_sluice_open = true & SluiceGate opens
	i02.handle_action("telegraph_send:safe_exchange:raw")
	host.step(0.05)
	check(bool(host.fact("tg_cmd_sluice_open", false)) and sluice.index == 1, "raw syllable transmission opens SluiceGate")

	# 2) Send raw on hijacked_exchange -> emits blank dots; pull cut-off within 2.5s -> safe abort without overload!
	i02.handle_action("telegraph_send:hijacked_exchange:raw")
	host.step(0.05)
	check(bool(host.fact("telegram_blank_dots", false)), "hijacked exchange triggers telegram_blank_dots alert")
	_step_host(host, 1.0, 0.25)
	i02.handle_action("telegraph_abort:hijacked_exchange")
	host.step(0.05)
	check(
		not bool(host.fact("telegram_blank_dots", true)) and bool(host.fact("exchange_compromised_hijacked_exchange", false)) and not bool(host.fact("grid_overload_west_wing", true)),
		"pulling cut-off lever within 2.5s aborts cleanly and marks exchange_compromised without overload"
	)

	# 3) Paraphrasing on safe_exchange triggers 12s regional grid overload blackout that expires after 12s
	i02.handle_action("telegraph_send:safe_exchange:paraphrase")
	host.step(0.05)
	check(bool(host.fact("grid_overload_east_wing", false)), "paraphrasing triggers 12s grid_overload_east_wing blackout")
	_step_host(host, 12.25, 0.5)
	check(not bool(host.fact("grid_overload_east_wing", true)), "grid_overload_east_wing clears cleanly after 12s")

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. I-02 Audit Negative Checks ──")
	# Case A: TelegraphDesk3D with empty command_fact_key
	var s1 := Node3D.new()
	root.add_child(s1)
	var d1 := TelegraphDesk3D.new()
	d1.desk_id = "empty_cmd_desk"
	d1.command_fact_key = ""
	s1.add_child(d1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "command_fact_key is empty" in " ".join(a1), "audit catches TelegraphDesk3D with empty command_fact_key")
	h1.queue_free()
	s1.queue_free()
	await process_frame

	# Case B: TelegraphDesk3D whose command_fact_key has no fact_reader consumer
	var s2 := Node3D.new()
	root.add_child(s2)
	var d2 := TelegraphDesk3D.new()
	d2.desk_id = "unconsumed_desk"
	d2.command_fact_key = "tg_cmd_nobody_reads"
	s2.add_child(d2)
	var h2 := WorldRuleHost.new()
	root.add_child(h2)
	h2.attach(s2)
	h2.set_physics_process(false)
	var a2 := h2.audit()
	check(not a2.is_empty() and "no fact_reader consumer" in " ".join(a2), "audit catches TelegraphDesk3D command_fact_key with no fact_reader consumer")
	h2.queue_free()
	s2.queue_free()
	await process_frame

func _test_synergy_i02_s02() -> void:
	print("\n── 3. I-02 × S-02 Synergy Testbed ──")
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
	check(awake.has("S-02") and awake.has("I-02"), "synergy testbed wakes S-02 and I-02 together")
	var qrule := host.system("S-02")
	var i02 := host.system("I-02") as TelegraphRule
	qrule.director.sounds = false
	i02.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (S-02 + I-02) passes: " + ", ".join(comb_audit))

	# Look away from east exit_wall (face west)
	host.eye_provider = func(): return Transform3D(Basis.looking_at(Vector3(-1, 0, 0), Vector3.UP), Vector3(5.0, 1.6, 4.0))
	_step_host(host, 3.25, 0.25)
	check(
		bool(host.fact("anchored_exit_wall", false)) and int(host.fact("variant_exit_wall", -1)) == 0,
		"distant always-lit lamp keeps exit_wall anchored in Blocked state despite looking away"
	)

	# Deliberately paraphrase on relay_desk -> 12s blackout extinguishes distant_anchor_lamp & releases S-02 anchor!
	i02.handle_action("telegraph_send:relay_desk:paraphrase")
	host.step(0.05)
	check(
		bool(host.fact("grid_overload_relay_hall", false)) and not bool(host.fact("anchored_exit_wall", true)),
		"deliberate paraphrase blackout cuts distant anchor lamp and releases S-02 quantum anchor"
	)

	# Look away for 3.0s during blackout -> exit_wall drifts from Blocked (0) to OpenDoor (1)!
	_step_host(host, 3.0, 0.25)
	check(
		int(host.fact("variant_exit_wall", -1)) == 1,
		"unanchored exit_wall shifts to OpenDoor during blackout!"
	)

	scene.queue_free()
	await process_frame
