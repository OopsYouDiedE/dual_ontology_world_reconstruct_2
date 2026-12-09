extends SceneTree
## E2E headless test for M-01 (HilbertShiftRule) single-mechanic testbed, audit() negative
## checks, and M-01 × B-01 causal balance synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/hilbert_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w4/test_hilbert_rule/test_hilbert_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w4/test_synergy_m01_b01/test_synergy_m01_b01.tscn"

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
	await _test_synergy_m01_b01()
	print("\nhilbert_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. M-01 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var m01 := host.system("M-01") as HilbertShiftRule
	check(m01 != null and host.awake_ids() == PackedStringArray(["M-01"]), "M-01 wakes alone; other 14 rules stay dormant")
	m01.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var player := scene.get_node("Player") as Node3D
	var r1_door := scene.find_child("SecretRoom1Door", true, false) as FactSwitch3D
	var exit_gate := scene.find_child("CorridorExitGate", true, false) as FactSwitch3D
	var plate1 := scene.find_child("Doorplate_1", true, false) as DoorplateSlot3D
	var plate3 := scene.find_child("Doorplate_3", true, false) as DoorplateSlot3D

	# 1) Shift forward n -> n+1: plates 1..3 become 2..4, SecretRoom1Door opens, debt_m01 = 2
	m01.handle_action("hilbert_shift:dorm_west:forward")
	host.step(0.05)
	check(
		int(host.fact("hilbert_shift_dorm_west", 0)) == 1 and bool(host.fact("hilbert_room1_open_dorm_west", false)) and int(host.fact("debt_m01", 0)) == 2 and plate1.current_plate == 2 and plate3.current_plate == 4 and r1_door.index == 1 and exit_gate.index == 0,
		"forward shift extrudes Room 1, updates doorplates 1..3 -> 2..4, and records debt_m01 = 2"
	)

	# 2) Enter Room 1 (x=2.0, z=3.0) and attempt revert -> blocked by anti-entombment lock!
	player.global_position = Vector3(2.0, 0.0, 3.0)
	m01.handle_action("hilbert_shift:dorm_west:revert")
	host.step(0.05)
	check(
		int(host.fact("hilbert_shift_dorm_west", 0)) == 1 and m01.revert_blocked_count == 1,
		"anti-entombment lock refuses reverting while player stands inside Room 1"
	)

	# 3) Exit Room 1 back to corridor (x=6.0, z=3.0) and revert -> Room 1 closes, debt_m01 = 0, exit opens!
	player.global_position = Vector3(6.0, 0.0, 3.0)
	m01.handle_action("hilbert_shift:dorm_west:revert")
	host.step(0.05)
	check(
		int(host.fact("hilbert_shift_dorm_west", -1)) == 0 and not bool(host.fact("doorplates_shifted", true)) and int(host.fact("debt_m01", -1)) == 0 and plate1.current_plate == 1 and r1_door.index == 0 and exit_gate.index == 1,
		"reverting outside Room 1 collapses Room 1, resets doorplates, clears debt_m01, and unlocks CorridorExitGate"
	)

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. M-01 Audit Negative Checks ──")
	# Case A: HilbertCorridor3D without DoorplateSlot3D nodes
	var s1 := Node3D.new()
	root.add_child(s1)
	var c1 := HilbertCorridor3D.new()
	c1.corridor_id = "orphan_corr"
	s1.add_child(c1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "fewer than 2 DoorplateSlot3D" in " ".join(a1), "audit catches HilbertCorridor3D without DoorplateSlot3D nodes")
	h1.queue_free()
	s1.queue_free()
	await process_frame

	# Case B: HilbertCorridor3D with zeroed anti-entombment box
	var s2 := Node3D.new()
	root.add_child(s2)
	var c2 := HilbertCorridor3D.new()
	c2.corridor_id = "nobox_corr"
	c2.secret_room_bounds = Vector3.ZERO
	s2.add_child(c2)
	for i in range(2):
		var sl := DoorplateSlot3D.new()
		sl.corridor_id = "nobox_corr"
		sl.base_number = i + 1
		s2.add_child(sl)
	var h2 := WorldRuleHost.new()
	root.add_child(h2)
	h2.attach(s2)
	h2.set_physics_process(false)
	var a2 := h2.audit()
	check(not a2.is_empty() and "anti-entombment box required" in " ".join(a2), "audit catches HilbertCorridor3D missing secret_room_bounds")
	h2.queue_free()
	s2.queue_free()
	await process_frame

func _test_synergy_m01_b01() -> void:
	print("\n── 3. M-01 × B-01 Synergy Testbed ──")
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
	check(awake.has("M-01") and awake.has("B-01"), "synergy testbed wakes M-01 and B-01 together")
	var m01 := host.system("M-01") as HilbertShiftRule
	var b01 := host.system("B-01") as BalanceRule
	check(m01.phase_priority() < b01.phase_priority(), "M-01 (PHASE_WORLD=50) steps before B-01 (PHASE_META=80)")
	m01.sounds = false
	b01.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (M-01 + B-01) passes: " + ", ".join(comb_audit))

	var player := scene.get_node("Player") as Node3D
	var r1_door := scene.find_child("SecretRoom1Door", true, false) as FactSwitch3D
	var exit_gate := scene.find_child("DormExitGate", true, false) as FactSwitch3D

	# 1) Shift forward -> debt_m01 = 4 hits B-01 debt_limit = 4 on the SAME tick -> balance_liquidation locks DormExitGate!
	m01.handle_action("hilbert_shift:dorm_b01:forward")
	host.step(0.05)
	check(
		int(host.fact("debt_m01", 0)) == 4 and int(host.fact("balance_debt", 0)) == 4 and bool(host.fact("balance_liquidation", false)) and r1_door.index == 1 and exit_gate.index == 0,
		"M-01 forward shift feeds debt_m01=4 into B-01 on same tick, tripping balance_liquidation and locking DormExitGate"
	)

	# 2) Step into Room 1 (x=2.0), then return to corridor (x=6.0) and revert -> debt_m01 = 0 -> liquidation lifted & exit opens!
	player.global_position = Vector3(2.0, 0.0, 3.0)
	host.step(0.05)
	player.global_position = Vector3(6.0, 0.0, 3.0)
	m01.handle_action("hilbert_shift:dorm_b01:revert")
	host.step(0.05)
	check(
		int(host.fact("debt_m01", -1)) == 0 and int(host.fact("balance_debt", -1)) == 0 and not bool(host.fact("balance_liquidation", true)) and exit_gate.index == 1,
		"reverting doorplates clears debt_m01, lifts B-01 liquidation, and unlocks DormExitGate!"
	)

	scene.queue_free()
	await process_frame
