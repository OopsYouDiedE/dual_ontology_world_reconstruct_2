extends SceneTree
## E2E headless test for P-07 (SupercooledRule) single-mechanic testbed, audit() negative
## checks, and P-07 × S-05 frozen liminal escape synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/supercooled_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w4/test_supercooled_rule/test_supercooled_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w4/test_synergy_p07_s05/test_synergy_p07_s05.tscn"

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
	await _test_synergy_p07_s05()
	print("\nsupercooled_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 0.1) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. P-07 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var p07 := host.system("P-07") as SupercooledRule
	check(p07 != null and host.awake_ids() == PackedStringArray(["P-07"]), "P-07 wakes alone; other 15 rules stay dormant")
	p07.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var player := scene.get_node("Player") as Node3D
	var bridge := scene.find_child("ToxicPoolBridge", true, false) as FactSwitch3D

	# Solution A: Hold breath & tiptoe smoothly (1.0 m/s <= 1.45 m/s) through ice_cellar -> stays unfrozen!
	player.global_position = Vector3(5.0, 0.0, 4.0)
	host.step(0.05) # initialize prev_pos
	p07.handle_action("breath_hold_toggle")
	for step_i in range(10):
		player.global_position += Vector3(0.1, 0.0, 0.0) # 1.0 m/s over dt=0.1
		host.step(0.1)
	check(
		bool(host.fact("breath_holding", false)) and bool(host.fact("supercooled_still", false)) and not bool(host.fact("supercooled_frozen_ice_cellar", true)) and float(host.fact("supercooled_disturbance_ice_cellar", 1.0)) <= 0.05,
		"Solution A: breath-hold tiptoe traverses ice_cellar with zero disturbance and no flash-freeze"
	)

	# Release breath & bump SilverNeedleProp -> triggers instant flash-freeze!
	p07.handle_action("breath_hold_toggle")
	player.global_position = Vector3(7.5, 0.0, 2.5)
	host.step(0.1)
	check(
		bool(host.fact("supercooled_frozen_ice_cellar", false)) and bridge.index == 1,
		"bumping SilverNeedleProp without breath-hold triggers instant flash-freeze"
	)

	# Solution B: Reset, stand safely outside in vestibule, toss pebble (`nucleate_zone:ice_cellar`) -> freezes ToxicPoolBridge!
	p07.reset_all()
	player.global_position = Vector3(2.0, 0.0, 4.0)
	host.step(0.05)
	check(not bool(host.fact("supercooled_frozen_ice_cellar", true)) and bridge.index == 0, "after reset, ToxicPoolBridge returns to liquid")

	p07.handle_action("nucleate_zone:ice_cellar")
	host.step(0.05)
	check(
		bool(host.fact("supercooled_frozen_ice_cellar", false)) and bridge.index == 1,
		"Solution B: remote pebble nucleation from vestibule freezes ToxicPoolBridge into SolidIceBridge!"
	)

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. P-07 Audit Negative Checks ──")
	# Case A: SupercooledZone3D whose span exceeds single-breath quiet reach
	var s1 := Node3D.new()
	root.add_child(s1)
	var z1 := SupercooledZone3D.new()
	z1.zone_id = "too_long_hall"
	z1.box_size = Vector3(40.0, 3.2, 6.0)
	z1.safe_speed_limit = 1.0
	z1.breath_capacity = 10.0
	s1.add_child(z1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "exceeds single-breath quiet reach" in " ".join(a1), "audit catches SupercooledZone3D uncrossable on one breath")
	h1.queue_free()
	s1.queue_free()
	await process_frame

	# Case B: FragileTriggerProp3D referencing unknown zone_id
	var s2 := Node3D.new()
	root.add_child(s2)
	var pr := FragileTriggerProp3D.new()
	pr.zone_id = "ghost_zone"
	pr.prop_id = "orphan_needle"
	s2.add_child(pr)
	var h2 := WorldRuleHost.new()
	root.add_child(h2)
	h2.attach(s2)
	h2.set_physics_process(false)
	var a2 := h2.audit()
	check(not a2.is_empty() and "unknown SupercooledZone3D" in " ".join(a2), "audit catches FragileTriggerProp3D referencing unknown zone")
	h2.queue_free()
	s2.queue_free()
	await process_frame

func _test_synergy_p07_s05() -> void:
	print("\n── 3. P-07 × S-05 Synergy Testbed ──")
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
	check(awake.has("P-07") and awake.has("S-05"), "synergy testbed wakes P-07 and S-05 together")
	var p07 := host.system("P-07") as SupercooledRule
	var s05 := host.system("S-05") as TransitRule
	p07.sounds = false
	s05.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (P-07 + S-05) passes: " + ", ".join(comb_audit))

	var player := scene.get_node("Player") as Node3D
	var main_exit := scene.find_child("FrozenHallExit", true, false) as FactSwitch3D
	var esc_gate := scene.find_child("LiminalEscapeGate", true, false) as FactSwitch3D

	# 1) Flash-freeze frozen_hall -> FrozenHallExit seals with ice (`index == 0`)
	p07.handle_action("nucleate_zone:frozen_hall")
	host.step(0.05)
	check(
		bool(host.fact("supercooled_frozen_frozen_hall", false)) and main_exit.index == 0 and esc_gate.index == 0,
		"flash-freezing frozen_hall seals FrozenHallExit with ice"
	)

	# 2) Step into adjacent S-05 revolving door (2.5, 0, 6.2) and dwell 2.8s -> shifts to layer 1 -> LiminalEscapeGate opens!
	player.global_position = Vector3(2.5, 0.0, 6.2)
	_step_host(host, 2.8, 0.1)
	check(
		int(host.fact("transit_layer_ice_revolver", 0)) == 1 and esc_gate.index == 1,
		"dwelling 2.8s in IceRevolvingDoor shifts to unfrozen layer 1 and unlocks LiminalEscapeGate!"
	)

	scene.queue_free()
	await process_frame
