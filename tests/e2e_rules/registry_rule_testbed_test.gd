extends SceneTree
## E2E headless test for I-01 (RegistryNameRule) single-mechanic testbed, audit() negative
## checks, and I-01 × C-01 synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/registry_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w3/test_registry_rule/test_registry_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w3/test_synergy_i01_c01/test_synergy_i01_c01.tscn"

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
	await _test_synergy_i01_c01()
	print("\nregistry_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. I-01 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var i01 := host.system("I-01") as RegistryNameRule
	check(i01 != null and host.awake_ids() == PackedStringArray(["I-01"]), "I-01 wakes alone; other 11 rules stay dormant")
	i01.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var living_gate := scene.find_child("LivingMainGate", true, false) as FactSwitch3D
	var ghost_gate := scene.find_child("GhostPassageGate", true, false) as FactSwitch3D

	# 1) Missing-stroke taboo sign -> safe living identity, LivingMainGate opens, GhostPassageGate stays locked
	i01.handle_action("ledger_sign:lobby_register:missing_stroke")
	host.step(0.05)
	check(
		str(host.fact("identity_state", "")) == "taboo_safe" and bool(host.fact("identity_living", false)) and living_gate.index == 1 and ghost_gate.index == 0,
		"missing-stroke taboo sign preserves living identity and opens LivingMainGate"
	)

	# 2) Homophone safe sign -> stays living
	i01.handle_action("ledger_sign:lobby_register:homophone")
	host.step(0.05)
	check(
		str(host.fact("identity_state", "")) == "taboo_safe" and bool(host.fact("identity_living", false)),
		"homophone taboo sign keeps identity_living = true"
	)

	# 3) Full name collides with deceased archive -> GHOST_DEREGISTERED: LivingMainGate locks, GhostPassageGate opens!
	i01.handle_action("ledger_sign:lobby_register:full")
	host.step(0.05)
	check(
		str(host.fact("identity_state", "")) == "ghost" and not bool(host.fact("identity_living", true)) and bool(host.fact("identity_voided", false)) and living_gate.index == 0 and ghost_gate.index == 1,
		"name collision voids living status, locks LivingMainGate, and opens GhostPassageGate"
	)

	# 4) Visit NotaryReissueDesk3D via Ghost Passage -> restores identity_living = true, LivingMainGate opens!
	i01.handle_action("notary_reissue:notary_desk_01")
	host.step(0.05)
	check(
		str(host.fact("identity_state", "")) == "living" and bool(host.fact("identity_living", false)) and not bool(host.fact("identity_voided", true)) and living_gate.index == 1 and ghost_gate.index == 0,
		"notary reissue restores living identity and unlocks LivingMainGate"
	)

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. I-01 Audit Negative Checks ──")
	# Collidable GuestLedger3D without any NotaryReissueDesk3D -> audit flags softlock!
	var s1 := Node3D.new()
	root.add_child(s1)
	var l1 := GuestLedger3D.new()
	l1.ledger_id = "trapped_ledger"
	l1.deceased_names = PackedStringArray(["沈清安 / S. Vance"])
	l1.option_exact_name = "沈清安 / S. Vance"
	s1.add_child(l1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "no NotaryReissueDesk3D" in " ".join(a1), "audit catches collidable GuestLedger3D without NotaryReissueDesk3D")
	h1.queue_free()
	s1.queue_free()
	await process_frame

func _test_synergy_i01_c01() -> void:
	print("\n── 3. I-01 × C-01 Synergy Testbed ──")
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
	check(awake.has("I-01") and awake.has("C-01"), "synergy testbed wakes I-01 and C-01 together")
	var i01 := host.system("I-01") as RegistryNameRule
	var c01 := host.system("C-01") as CheckoutRule
	check(i01.phase_priority() < c01.phase_priority(), "I-01 (PHASE_SENSOR=10) steps before C-01 (PHASE_WORLD=50)")
	i01.sounds = false
	c01.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (I-01 + C-01) passes: " + ", ".join(comb_audit))

	var ghost_gate := scene.find_child("GhostNotaryGate", true, false) as FactSwitch3D
	var exit_gate := scene.find_child("InnExitGate", true, false) as FactSwitch3D

	# 1) Pick up Room 101 key -> checked in & holding key
	c01.handle_action("chk_key:room_101")
	host.step(0.05)
	check(bool(host.fact("checkout_pending", false)) and not bool(host.fact("keys_returned_harbor_inn", true)), "Harbor Inn starts checked-in with held key")

	# 2) Collide on InnGuestLedger -> deregistered ghost; front desk refuses key drop & bell ring!
	i01.handle_action("ledger_sign:inn_register:full")
	host.step(0.05)
	check(not bool(host.fact("identity_living", true)) and ghost_gate.index == 1, "name collision voids identity and opens GhostNotaryGate")

	c01.handle_action("chk_tray:harbor_inn")
	c01.handle_action("chk_bell:harbor_inn")
	host.step(0.05)
	check(
		bool(host.fact("checkout_pending", false)) and not bool(host.fact("keys_returned_harbor_inn", true)) and exit_gate.index == 0,
		"front desk refuses key deposit and checkout bell while deregistered"
	)

	# 3) Visit InnNotaryDesk via GhostNotaryGate -> restore living identity
	i01.handle_action("notary_reissue:inn_notary")
	host.step(0.05)
	check(bool(host.fact("identity_living", false)), "InnNotaryDesk restores living identity")

	# 4) Now front desk accepts key deposit + bell ring -> checkout closes & InnExitGate opens!
	c01.handle_action("chk_tray:harbor_inn")
	c01.handle_action("chk_bell:harbor_inn")
	host.step(0.05)
	check(
		not bool(host.fact("checkout_pending", true)) and bool(host.fact("keys_returned_harbor_inn", false)) and exit_gate.index == 1,
		"restored living guest completes C-01 checkout and unlocks InnExitGate!"
	)

	scene.queue_free()
	await process_frame
