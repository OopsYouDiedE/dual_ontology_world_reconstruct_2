extends SceneTree
## E2E headless test for T-03 (CelestialTideRule) single-mechanic testbed, audit() negative
## checks, and T-03 × T-01 celestial pendulum synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/celestial_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w4/test_celestial_rule/test_celestial_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w4/test_synergy_t03_t01/test_synergy_t03_t01.tscn"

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
	await _test_synergy_t03_t01()
	print("\ncelestial_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 5.0) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. T-03 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var t03 := host.system("T-03") as CelestialTideRule
	check(t03 != null and host.awake_ids() == PackedStringArray(["T-03"]), "T-03 wakes alone; other 16 rules stay dormant")
	t03.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var player := scene.get_node("Player") as Node3D
	var shaft := scene.find_child("EscapeShaftMarker", true, false) as Node3D
	var stairs := scene.find_child("TidalStairsDoor", true, false) as FactSwitch3D
	var exit_gate := scene.find_child("ObservatoryExitGate", true, false) as FactSwitch3D

	# 1) Off-alignment pry fails and adds +30s star-skew backlash
	var before_closed := float(t03.closed_left.get("crypt_sky", 0.0))
	t03.handle_action("pry_star_chest:star_coffer")
	host.step(0.05)
	check(
		not bool(host.fact("star_chest_opened_star_coffer", true)) and t03.pry_penalties == 1 and float(t03.closed_left.get("crypt_sky", 0.0)) >= before_closed + 29.0,
		"off-alignment pry fails and skews star phase (+30s backlash)"
	)

	# 2) Calibrate brass armillary -> stars align for 180s, TidalStairsDoor rises!
	t03.handle_action("armillary_align:crypt_sky")
	host.step(0.05)
	check(
		bool(host.fact("stars_aligned_crypt_sky", false)) and bool(host.fact("stars_aligned", false)) and stairs.index == 1 and not bool(host.fact("celestial_warning_crypt_sky", true)),
		"armillary calibration aligns stars (180s) and raises TidalStairsDoor"
	)

	# 3) Open StarLockedChest3D cleanly during alignment -> ObservatoryExitGate unlocks!
	player.global_position = Vector3(10.0, 0.0, 4.0)
	t03.handle_action("pry_star_chest:star_coffer")
	host.step(0.05)
	check(
		bool(host.fact("star_chest_opened_star_coffer", false)) and exit_gate.index == 1,
		"opening StarLockedChest3D during alignment unlocks ObservatoryExitGate"
	)

	# 4) Advance 140s -> remaining <= 45s triggers seepage/rumble warning
	_step_host(host, 140.0, 10.0)
	check(
		bool(host.fact("celestial_warning_crypt_sky", false)) and bool(host.fact("stars_aligned_crypt_sky", false)),
		"final 45s triggers celestial_warning_crypt_sky seepage/rumble warning"
	)

	# 5) Advance remaining 45s while still in crypt -> submerges & safely evacuates via EscapeShaftMarker!
	_step_host(host, 45.0, 5.0)
	check(
		bool(host.fact("celestial_submerged_crypt_sky", false)) and stairs.index == 0 and player.global_position.distance_to(shaft.global_position) < 0.2,
		"submergence closes TidalStairsDoor and safely evacuates player via EscapeShaftMarker"
	)

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. T-03 Audit Negative Checks ──")
	# Case A: StarLockedChest3D referencing unknown armillary
	var s1 := Node3D.new()
	root.add_child(s1)
	var c1 := StarLockedChest3D.new()
	c1.chest_id = "orphan_chest"
	c1.armillary_id = "missing_sky"
	s1.add_child(c1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "unknown CelestialArmillary3D" in " ".join(a1), "audit catches StarLockedChest3D referencing unknown CelestialArmillary3D")
	h1.queue_free()
	s1.queue_free()
	await process_frame

	# Case B: CelestialArmillary3D with alignment_window < 30s
	var s2 := Node3D.new()
	root.add_child(s2)
	var a_short := CelestialArmillary3D.new()
	a_short.armillary_id = "too_short"
	a_short.alignment_window = 15.0
	s2.add_child(a_short)
	var h2 := WorldRuleHost.new()
	root.add_child(h2)
	h2.attach(s2)
	h2.set_physics_process(false)
	var a2 := h2.audit()
	check(not a2.is_empty() and "must be >= 30.0s" in " ".join(a2), "audit catches CelestialArmillary3D with alignment_window < 30s")
	h2.queue_free()
	s2.queue_free()
	await process_frame

func _test_synergy_t03_t01() -> void:
	print("\n── 3. T-03 × T-01 Synergy Testbed ──")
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
	check(awake.has("T-03") and awake.has("T-01"), "synergy testbed wakes T-03 and T-01 together")
	var t03 := host.system("T-03") as CelestialTideRule
	var t01 := host.system("T-01") as PendulumRule
	t03.sounds = false
	t01.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (T-03 + T-01) passes: " + ", ".join(comb_audit))

	var player := scene.get_node("Player") as Node3D
	var safe_target := scene.find_child("SafeEscapeTarget", true, false) as Node3D

	# 1) Align armillary & open star_coffer
	t03.handle_action("armillary_align:crypt_sky")
	host.step(0.05)
	t03.handle_action("pry_star_chest:star_coffer")
	host.step(0.05)
	check(bool(host.fact("stars_aligned_crypt_sky", false)) and bool(host.fact("star_chest_opened_star_coffer", false)), "stars aligned and star_coffer opened in crypt")

	# 2) Pass T-01 TemporalGate3D during safe non-double-tick window -> arrives cleanly at SafeEscapeTarget!
	check(not bool(host.fact("pendulum_double_tick", true)), "pendulum starts outside double-tick window")
	t01.handle_action("push_temporal_gate:crypt_iron_gate")
	host.step(0.05)
	check(
		player.global_position.distance_to(safe_target.global_position) < 0.25,
		"passing TemporalGate3D in safe non-double-tick window escapes crypt cleanly to SafeEscapeTarget!"
	)

	scene.queue_free()
	await process_frame
