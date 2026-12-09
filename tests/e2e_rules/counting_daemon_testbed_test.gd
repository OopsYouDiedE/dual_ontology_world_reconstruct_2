extends SceneTree
## E2E headless test for D-04 (CountingDaemonRule) single-mechanic testbed, audit() negative
## checks, and D-04 × P-07 freeze-the-daemon synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/counting_daemon_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w5/test_counting_daemon/test_counting_daemon.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w5/test_synergy_d04_p07/test_synergy_d04_p07.tscn"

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
	await _test_synergy_d04_p07()
	print("\ncounting_daemon_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 0.2) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. D-04 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var d04 := host.system("D-04") as CountingDaemonRule
	check(d04 != null and host.awake_ids() == PackedStringArray(["D-04"]), "D-04 wakes alone; other 18 rules stay dormant")
	d04.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var player := scene.get_node("Player") as Node3D
	var exit_gate := scene.find_child("PlateExitGate", true, false) as FactSwitch3D

	# 1) Refill coins from CoinSupplyJar
	d04.handle_action("pickup_scatter:coin_jar_01")
	host.step(0.05)
	check(int(host.fact("scatter_charges", 0)) == 3, "CoinSupplyJar refills 3 scatter charges")

	# 2) Approach daemon so it enters ENGAGE chase
	player.global_position = Vector3(6.5, 0.0, 4.0)
	_step_host(host, 0.4, 0.1)
	check(str(host.fact("daemon_state_counter_01", "")) == "ENGAGE", "CountingDaemon3D engages player inside detect_radius")

	# 3) Throw coins onto FloorPressurePlate (7.0, 4.0) -> daemon crouches on plate for 12s & unlocks PlateExitGate!
	d04.handle_action("throw_scatter:7.0,4.0")
	_step_host(host, 1.2, 0.2)
	check(
		str(host.fact("daemon_state_counter_01", "")) == "COUNTING" and bool(host.fact("counting_daemon_stalled", false)) and bool(host.fact("daemon_on_plate_counter_01", false)) and exit_gate.index == 1,
		"scattering coins onto pressure plate stalls daemon 12s on plate and unlocks PlateExitGate"
	)

	# 4) After 12s stall finishes, daemon enters COOLDOWN then resumes
	_step_host(host, 11.2, 0.5)
	check(str(host.fact("daemon_state_counter_01", "")) == "COOLDOWN", "after 12s counting stall, daemon transitions to COOLDOWN")

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. D-04 Audit Negative Checks ──")
	var s1 := Node3D.new()
	root.add_child(s1)
	var d1 := CountingDaemon3D.new()
	d1.daemon_id = "orphan_counter"
	s1.add_child(d1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "no ScatterSupply3D" in " ".join(a1), "audit catches CountingDaemon3D without ScatterSupply3D")
	h1.queue_free()
	s1.queue_free()
	await process_frame

func _test_synergy_d04_p07() -> void:
	print("\n── 3. D-04 × P-07 Synergy Testbed ──")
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
	check(awake.has("D-04") and awake.has("P-07"), "synergy testbed wakes D-04 and P-07 together")
	var d04 := host.system("D-04") as CountingDaemonRule
	var p07 := host.system("P-07") as SupercooledRule
	check(p07.phase_priority() < d04.phase_priority(), "P-07 (PHASE_WORLD=50) steps before D-04 (PHASE_DAEMON=90)")
	d04.sounds = false
	p07.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (D-04 + P-07) passes: " + ", ".join(comb_audit))

	var exit_gate := scene.find_child("FrozenDaemonExitGate", true, false) as FactSwitch3D

	# 1) Refill coins & scatter inside supercooled ice_trap (8.0, 4.0) -> daemon walks in & crouches counting!
	d04.handle_action("pickup_scatter:coin_jar_01")
	d04.handle_action("throw_scatter:8.0,4.0")
	_step_host(host, 1.2, 0.2)
	check(str(host.fact("daemon_state_counter_ice", "")) == "COUNTING", "scattered coins lure IceCountingDaemon into supercooled chamber")

	# 2) From outside in vestibule, toss pebble (`nucleate_zone:ice_trap`) -> daemon freezes solid & exit unlocks!
	p07.handle_action("nucleate_zone:ice_trap")
	host.step(0.1)
	check(
		bool(host.fact("supercooled_frozen_ice_trap", false)) and bool(host.fact("daemon_frozen_counter_ice", false)) and exit_gate.index == 1,
		"remote flash-freeze turns counting daemon into solid ice and unlocks FrozenDaemonExitGate!"
	)

	scene.queue_free()
	await process_frame
