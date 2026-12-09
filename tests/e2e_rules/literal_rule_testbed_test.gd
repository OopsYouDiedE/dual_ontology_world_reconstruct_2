extends SceneTree
## E2E headless test for C-03 (LiteralPlaqueRule) single-mechanic testbed, audit() negative
## checks, and I-01 × C-03 synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/literal_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w3/test_literal_rule/test_literal_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w3/test_synergy_i01_c03/test_synergy_i01_c03.tscn"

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
	await _test_synergy_i01_c03()
	print("\nliteral_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 0.1) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. C-03 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var c03 := host.system("C-03") as LiteralPlaqueRule
	check(c03 != null and host.awake_ids() == PackedStringArray(["C-03"]), "C-03 wakes alone; other 12 rules stay dormant")
	c03.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var player := scene.get_node("Player") as Node3D
	var eject := scene.find_child("EjectMarker", true, false) as Node3D
	var exit_gate := scene.find_child("HallExitGate", true, false) as FactSwitch3D

	# 1) Walk on foot into NO_FEET_ON_FLOOR hall -> 0.35s grace expires -> violation + debt_c03=2 + eviction
	player.global_position = Vector3(8.0, 0.0, 4.0)
	_step_host(host, 0.45, 0.05)
	check(
		bool(host.fact("plaque_violated_grand_hall", false)) and int(host.fact("debt_c03", 0)) == 2 and player.global_position.distance_to(eject.global_position) < 0.2 and exit_gate.index == 0,
		"walking on foot into NO_FEET_ON_FLOOR hall triggers violation, debt_c03=2, and eviction"
	)

	# 2) Mount LuggageCart3D -> on_luggage_cart & feet_off_floor become true
	player.global_position = Vector3(2.6, 0.0, 4.0)
	c03.handle_action("cart_toggle:hall_cart_01")
	host.step(0.05)
	check(bool(host.fact("on_luggage_cart", false)) and bool(host.fact("feet_off_floor", false)), "mounting LuggageCart3D sets on_luggage_cart and feet_off_floor")

	# 3) Glide across Grand Hall on cart -> loophole satisfied, violation cleared, HallExitGate unlocks!
	player.global_position = Vector3(8.0, 0.0, 4.0)
	_step_host(host, 0.5, 0.1)
	check(
		bool(host.fact("plaque_loophole_ok_grand_hall", false)) and not bool(host.fact("plaque_violated_grand_hall", true)) and int(host.fact("debt_c03", -1)) == 0 and exit_gate.index == 1,
		"gliding across Grand Hall on LuggageCart3D satisfies literal clause and unlocks HallExitGate"
	)

	# 4) Dismount cart outside hall -> on_luggage_cart & feet_off_floor reset to false
	player.global_position = Vector3(13.0, 0.0, 4.0)
	c03.handle_action("cart_toggle:hall_cart_01")
	host.step(0.05)
	check(not bool(host.fact("on_luggage_cart", true)) and not bool(host.fact("feet_off_floor", true)), "dismounting LuggageCart3D clears on_luggage_cart and feet_off_floor")

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. C-03 Audit Negative Checks ──")
	# Case A: NO_FEET_ON_FLOOR plaque without any LuggageCart3D
	var s1 := Node3D.new()
	root.add_child(s1)
	var p1 := LiteralPlaque3D.new()
	p1.plaque_id = "orphan_floor_plaque"
	p1.clause_type = LiteralPlaque3D.ClauseType.NO_FEET_ON_FLOOR
	s1.add_child(p1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "no LuggageCart3D" in " ".join(a1), "audit catches NO_FEET_ON_FLOOR plaque without LuggageCart3D")
	h1.queue_free()
	s1.queue_free()
	await process_frame

	# Case B: NO_LIVING_ENTRY plaque without any GuestLedger3D (I-01)
	var s2 := Node3D.new()
	root.add_child(s2)
	var p2 := LiteralPlaque3D.new()
	p2.plaque_id = "orphan_living_plaque"
	p2.clause_type = LiteralPlaque3D.ClauseType.NO_LIVING_ENTRY
	s2.add_child(p2)
	var h2 := WorldRuleHost.new()
	root.add_child(h2)
	h2.attach(s2)
	h2.set_physics_process(false)
	var a2 := h2.audit()
	check(not a2.is_empty() and "requires a GuestLedger3D" in " ".join(a2), "audit catches NO_LIVING_ENTRY plaque without GuestLedger3D")
	h2.queue_free()
	s2.queue_free()
	await process_frame

func _test_synergy_i01_c03() -> void:
	print("\n── 3. I-01 × C-03 Synergy Testbed ──")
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
	check(awake.has("I-01") and awake.has("C-03"), "synergy testbed wakes I-01 and C-03 together")
	var i01 := host.system("I-01") as RegistryNameRule
	var c03 := host.system("C-03") as LiteralPlaqueRule
	check(i01.phase_priority() < c03.phase_priority(), "I-01 (PHASE_SENSOR=10) steps before C-03 (PHASE_WORLD=50)")
	i01.sounds = false
	c03.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (I-01 + C-03) passes: " + ", ".join(comb_audit))

	var player := scene.get_node("Player") as Node3D
	var eject := scene.find_child("EjectMarker", true, false) as Node3D
	var exit_gate := scene.find_child("LivingExitGate", true, false) as FactSwitch3D

	# 1) Entering NO_LIVING_ENTRY hall as a living guest triggers violation & eviction
	player.global_position = Vector3(8.5, 0.0, 4.0)
	_step_host(host, 0.45, 0.05)
	check(
		bool(host.fact("plaque_violated_vault_hall", false)) and player.global_position.distance_to(eject.global_position) < 0.2,
		"living guest entering NO_LIVING_ENTRY hall triggers C-03 violation and eviction"
	)

	# 2) Deliberately sign deceased full name on GuestLedger3D -> deregistered ghost (`identity_living = false`)
	i01.handle_action("ledger_sign:vault_register:full")
	host.step(0.05)
	check(not bool(host.fact("identity_living", true)), "deliberate name collision sets identity_living = false")

	# 3) Walk legally through NO_LIVING_ENTRY hall as deregistered ghost!
	player.global_position = Vector3(8.5, 0.0, 4.0)
	_step_host(host, 0.5, 0.1)
	check(
		bool(host.fact("plaque_loophole_ok_vault_hall", false)) and not bool(host.fact("plaque_violated_vault_hall", true)) and exit_gate.index == 0,
		"deregistered ghost crosses NO_LIVING_ENTRY hall legally without triggering alarm"
	)

	# 4) Reach East Wing NotaryReissueDesk3D -> restore living status -> LivingExitGate unlocks!
	player.global_position = Vector3(14.0, 0.0, 2.2)
	i01.handle_action("notary_reissue:vault_notary")
	host.step(0.05)
	check(
		bool(host.fact("identity_living", false)) and exit_gate.index == 1,
		"reissuing living identity at VaultNotaryDesk unlocks LivingExitGate!"
	)

	scene.queue_free()
	await process_frame
