extends SceneTree
## E2E headless test for D-02 (LinearPatrolRule) single-mechanic testbed, audit() negative
## checks, and D-02 × M-02 screen-snag + dry-plate escape synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/linear_patrol_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w5/test_linear_patrol/test_linear_patrol.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w5/test_synergy_d02_m02/test_synergy_d02_m02.tscn"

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
	await _test_synergy_d02_m02()
	print("\nlinear_patrol_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 0.2) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. D-02 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var d02 := host.system("D-02") as LinearPatrolRule
	check(d02 != null and host.awake_ids() == PackedStringArray(["D-02"]), "D-02 wakes alone; other 19 rules stay dormant")
	d02.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var exit_gate := scene.find_child("SnagWindowExitGate", true, false) as FactSwitch3D

	# 1) Deploy folding screen at x=6.5 while daemon charges west from x=10.0
	d02.handle_action("toggle_screen:corner_screen_01")
	host.step(0.05)
	check(bool(host.fact("screen_deployed_corner_screen_01", false)), "folding screen deploys across corridor")

	# 2) Step 1.2s: daemon charges straight into screen -> 100% deterministic SNAGGED_CORNER!
	_step_host(host, 1.2, 0.1)
	check(
		str(host.fact("linear_daemon_state_patrol_01", "")) == "SNAGGED_CORNER" and bool(host.fact("linear_daemon_snagged", false)) and exit_gate.index == 1,
		"axis-aligned daemon deterministically enters SNAGGED_CORNER on deployed screen and unlocks SnagWindowExitGate"
	)

	# 3) After 10s of high-frequency vibration, folding screen collapses and daemon recovers!
	_step_host(host, 10.5, 0.5)
	check(
		bool(host.fact("screen_collapsed_corner_screen_01", false)) and not bool(host.fact("linear_daemon_snagged", true)),
		"high-frequency vibration collapses folding screen after 10s durability"
	)

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. D-02 Audit Negative Checks ──")
	var s1 := Node3D.new()
	root.add_child(s1)
	var d1 := LinearPatrolDaemon3D.new()
	d1.daemon_id = "orphan_patrol"
	s1.add_child(d1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "no ScreenObstacle3D" in " ".join(a1), "audit catches LinearPatrolDaemon3D without ScreenObstacle3D")
	h1.queue_free()
	s1.queue_free()
	await process_frame

func _test_synergy_d02_m02() -> void:
	print("\n── 3. D-02 × M-02 Synergy Testbed ──")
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
	check(awake.has("D-02") and awake.has("M-02"), "synergy testbed wakes D-02 and M-02 together")
	var d02 := host.system("D-02") as LinearPatrolRule
	var m02 := host.system("M-02") as DryPlateExposureRule
	d02.sounds = false
	m02.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (D-02 + M-02) passes: " + ", ".join(comb_audit))

	var esc_sw := scene.find_child("EscapeDoorSwitch", true, false) as FactSwitch3D

	# 1) Deploy screen to snag the charging linear daemon
	d02.handle_action("toggle_screen:corridor_screen")
	_step_host(host, 1.2, 0.1)
	check(bool(host.fact("linear_daemon_snagged", false)), "CorridorFoldingScreen snags charging linear daemon")

	# 2) During the 10s snag window, capture door archetype & double-expose EscapeTargetWall!
	m02.handle_action("capture_plate:arch_door_src")
	m02.handle_action("expose_plate:escape_target_wall")
	host.step(0.05)
	check(
		bool(host.fact("linear_daemon_snagged", false)) and bool(host.fact("plate_wall_open_escape_target_wall", false)) and esc_sw.index == 1,
		"during 10s snag window, M-02 double exposure opens EscapeDoorSwitch cleanly!"
	)

	scene.queue_free()
	await process_frame
