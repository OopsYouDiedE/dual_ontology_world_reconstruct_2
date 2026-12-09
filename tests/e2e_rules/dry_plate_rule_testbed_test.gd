extends SceneTree
## E2E headless test for M-02 (DryPlateExposureRule) single-mechanic testbed, audit() negative
## checks, and M-02 × T-03 crypt exposure synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/dry_plate_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w4/test_dry_plate_rule/test_dry_plate_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w4/test_synergy_m02_t03/test_synergy_m02_t03.tscn"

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
	await _test_synergy_m02_t03()
	print("\ndry_plate_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 1.0) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. M-02 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var m02 := host.system("M-02") as DryPlateExposureRule
	check(m02 != null and host.awake_ids() == PackedStringArray(["M-02"]), "M-02 wakes alone; other 17 rules stay dormant")
	m02.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var player := scene.get_node("Player") as Node3D
	var knockback := scene.find_child("SafeKnockbackMarker", true, false) as Node3D
	var door_sw := scene.find_child("ExposedDoorSwitch", true, false) as FactSwitch3D

	# 1) Capture door archetype onto blank plate
	m02.handle_action("capture_plate:arch_door_src")
	host.step(0.05)
	check(bool(host.fact("dry_plate_loaded", false)) and str(host.fact("dry_plate_kind", "")) == "door", "capturing arch_door_src loads door archetype onto dry plate")

	# 2) Double-expose onto dead_end_wall -> opens for 15s (zero CSG atomic swap!)
	m02.handle_action("expose_plate:dead_end_wall")
	host.step(0.05)
	check(
		bool(host.fact("plate_wall_open_dead_end_wall", false)) and not bool(host.fact("dry_plate_loaded", true)) and door_sw.index == 1,
		"double exposure opens dead_end_wall for 15s and consumes dry plate"
	)

	# 3) Stand inside aperture when 15s decay expires -> plate_truncated + safe knockback + debt_m02=1
	player.global_position = Vector3(9.65, 0.0, 4.0)
	_step_host(host, 15.2, 1.0)
	check(
		not bool(host.fact("plate_wall_open_dead_end_wall", true)) and bool(host.fact("plate_truncated_dead_end_wall", false)) and int(host.fact("debt_m02", 0)) == 1 and player.global_position.distance_to(knockback.global_position) < 0.2 and door_sw.index == 0,
		"lingering in aperture at 15s expiry triggers truncation, debt_m02=1, and safe knockback"
	)

	# 4) Cannot capture again until recoating blank plate at darkroom_tray
	m02.handle_action("capture_plate:arch_door_src")
	host.step(0.05)
	check(not bool(host.fact("dry_plate_loaded", true)), "cannot capture without recoating blank plate at darkroom")

	m02.handle_action("recoat_plate:darkroom_tray")
	m02.handle_action("capture_plate:arch_door_src")
	host.step(0.05)
	check(bool(host.fact("dry_plate_loaded", false)), "darkroom recoating restores blank plate for fresh capture")

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. M-02 Audit Negative Checks ──")
	# Case A: PlateTargetWall3D without matching DryPlateSource3D kind
	var s1 := Node3D.new()
	root.add_child(s1)
	var dr := DryPlateSource3D.new()
	dr.source_id = "dr1"
	dr.is_darkroom_station = true
	s1.add_child(dr)
	var w1 := PlateTargetWall3D.new()
	w1.wall_id = "ladder_wall"
	w1.accepts_kind = "ladder"
	s1.add_child(w1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "no matching DryPlateSource3D" in " ".join(a1), "audit catches PlateTargetWall3D without matching DryPlateSource3D kind")
	h1.queue_free()
	s1.queue_free()
	await process_frame

	# Case B: PlateTargetWall3D + source without darkroom recoating station
	var s2 := Node3D.new()
	root.add_child(s2)
	var src := DryPlateSource3D.new()
	src.source_id = "door_src"
	src.plate_kind = "door"
	src.is_darkroom_station = false
	s2.add_child(src)
	var w2 := PlateTargetWall3D.new()
	w2.wall_id = "door_wall"
	w2.accepts_kind = "door"
	s2.add_child(w2)
	var h2 := WorldRuleHost.new()
	root.add_child(h2)
	h2.attach(s2)
	h2.set_physics_process(false)
	var a2 := h2.audit()
	check(not a2.is_empty() and "no darkroom recoating station" in " ".join(a2), "audit catches level missing darkroom recoating station")
	h2.queue_free()
	s2.queue_free()
	await process_frame

func _test_synergy_m02_t03() -> void:
	print("\n── 3. M-02 × T-03 Synergy Testbed ──")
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
	check(awake.has("M-02") and awake.has("T-03"), "synergy testbed wakes M-02 and T-03 together")
	var m02 := host.system("M-02") as DryPlateExposureRule
	var t03 := host.system("T-03") as CelestialTideRule
	m02.sounds = false
	t03.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (M-02 + T-03) passes: " + ", ".join(comb_audit))

	var stairs := scene.find_child("TidalStairsDoor", true, false) as FactSwitch3D
	var shortcut := scene.find_child("CryptShortcutGate", true, false) as FactSwitch3D

	# 1) Capture door plate in observatory & align armillary -> tidal stairs open
	m02.handle_action("capture_plate:obs_door_src")
	t03.handle_action("armillary_align:crypt_sky")
	host.step(0.05)
	check(bool(host.fact("dry_plate_loaded", false)) and bool(host.fact("stars_aligned_crypt_sky", false)) and stairs.index == 1, "door plate captured and tidal crypt stairs opened")

	# 2) Double-expose crypt dead-end wall before submergence -> CryptShortcutGate opens for 15s!
	m02.handle_action("expose_plate:crypt_dead_wall")
	host.step(0.05)
	check(
		bool(host.fact("plate_wall_open_crypt_dead_wall", false)) and shortcut.index == 1 and bool(host.fact("stars_aligned_crypt_sky", false)),
		"double exposure opens crypt shortcut doorway during alignment window!"
	)

	scene.queue_free()
	await process_frame
