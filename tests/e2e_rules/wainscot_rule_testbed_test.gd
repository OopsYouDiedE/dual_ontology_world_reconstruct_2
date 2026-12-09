extends SceneTree
## E2E headless test for C-02 (WainscotChainRule) single-mechanic testbed, audit() negative
## checks, and C-02 × S-02 synergy testbed.
##   godot --headless --path . -s res://tests/e2e_rules/wainscot_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w3/test_wainscot_rule/test_wainscot_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w3/test_synergy_c02_s02/test_synergy_c02_s02.tscn"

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
	await _test_synergy_c02_s02()
	print("\nwainscot_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _step_host(host: WorldRuleHost, secs: float, dt := 0.1) -> void:
	var rem := secs
	while rem > 0.0001:
		var s := minf(dt, rem)
		host.step(s)
		rem -= s

func _test_single_mechanic() -> void:
	print("\n── 1. C-02 Single-Mechanic Testbed ──")
	var packed := load(SINGLE_SCENE) as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var level := scene.get_node("Level") as AcademyLevelBase
	check(bool(level.audit_report.get("ok", false)), "single testbed manifest audit passes")

	var host: WorldRuleHost = level.world_rules
	host.set_physics_process(false)
	var c02 := host.system("C-02") as WainscotChainRule
	check(c02 != null and host.awake_ids() == PackedStringArray(["C-02"]), "C-02 wakes alone; other 10 rules stay dormant")
	c02.sounds = false

	var host_audit := host.audit()
	check(host_audit.is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: " + ", ".join(host_audit))

	var player := scene.get_node("Player") as Node3D
	var vault := scene.find_child("WardVaultDoor", true, false) as FactSwitch3D
	var evict := scene.find_child("EvictMarker", true, false) as Node3D

	# 1) Direct entry into purple-mist Sealed Study without wainscot chain -> 0.6s backlash & eviction
	player.global_position = Vector3(9.5, 0.0, 4.0)
	_step_host(host, 0.7, 0.1)
	check(
		bool(host.fact("auspicious_chain_broken", false)) and bool(host.fact("ward_breached_sealed_study", false)) and player.global_position.distance_to(evict.global_position) < 0.2,
		"direct entry into ominous ward triggers purple-mist backlash and evicts to EvictMarker"
	)

	# 2) Start chain while gap is still open -> crossing gap breaks chain after coyote time
	player.global_position = Vector3(1.5, 0.0, 0.6)
	c02.handle_action("c02_start:study_rail")
	host.step(0.05)
	check(bool(host.fact("chain_active_study_rail", false)) and not bool(host.fact("chain_bridged_study_rail", true)), "auspicious start activates chain while gap remains unbridged")

	player.global_position = Vector3(7.5, 0.0, 0.6) # past segment 0 while segment 1 is unbridged
	_step_host(host, 0.55, 0.05) # > 0.45s coyote_seconds
	check(not bool(host.fact("chain_active_study_rail", true)), "unbridged gap breaks chain beyond reach_radius + coyote_seconds")

	# 3) Close the gap panel -> chain_bridged_study_rail becomes true
	player.global_position = Vector3(5.6, 0.0, 1.0)
	c02.handle_action("c02_bridge:study_rail")
	host.step(0.05)
	check(bool(host.fact("chain_bridged_study_rail", false)), "closing gap wooden panel bridges wainscot chain")

	# 4) Start at auspicious plaque, walk into ward, brief corner drift (0.25s < 0.45s coyote) survives, reach vault -> exempt & unlocked
	player.global_position = Vector3(1.5, 0.0, 0.6)
	c02.handle_action("c02_start:study_rail")
	host.step(0.05)
	player.global_position = Vector3(6.2, 0.0, 0.6)
	host.step(0.1)
	player.global_position = Vector3(10.0, 0.0, 2.2) # > 1.15m from wall (corner drift)
	_step_host(host, 0.25, 0.05) # within 0.45s coyote time
	check(bool(host.fact("chain_active_study_rail", false)), "0.25s corner drift stays alive inside 0.45s coyote window")

	player.global_position = Vector3(11.4, 0.0, 3.8) # back on east wall rail inside Sealed Study
	_step_host(host, 0.2, 0.1)
	check(
		bool(host.fact("ward_exempt_sealed_study", false)) and vault.index == 1,
		"continuous auspicious trace exempts Sealed Study and unlocks WardVaultDoor"
	)

	# 5) Breaking chain inside ward triggers 0.6s purple-mist backlash & eviction
	c02.handle_action("c02_release")
	_step_host(host, 0.7, 0.1)
	check(
		bool(host.fact("auspicious_chain_broken", false)) and player.global_position.distance_to(evict.global_position) < 0.2,
		"breaking chain inside ominous ward triggers 0.6s purple-mist backlash and evicts player"
	)

	scene.queue_free()
	await process_frame

func _test_audit_negative_cases() -> void:
	print("\n── 2. C-02 Audit Negative Checks ──")
	# Case A: OminousWard3D without any WainscotChain3D -> audit flags softlock
	var s1 := Node3D.new()
	root.add_child(s1)
	var w1 := OminousWard3D.new()
	w1.ward_id = "orphan_ward"
	s1.add_child(w1)
	var h1 := WorldRuleHost.new()
	root.add_child(h1)
	h1.attach(s1)
	h1.set_physics_process(false)
	var a1 := h1.audit()
	check(not a1.is_empty() and "no auspicious WainscotChain3D" in " ".join(a1), "audit catches OminousWard3D without auspicious chain")
	h1.queue_free()
	s1.queue_free()
	await process_frame

	# Case B: WainscotChain3D whose start points[0] lies INSIDE the OminousWard3D -> audit flags softlock
	var s2 := Node3D.new()
	root.add_child(s2)
	var w2 := OminousWard3D.new()
	w2.ward_id = "trapped_ward"
	w2.box_size = Vector3(6.0, 3.2, 6.0)
	s2.add_child(w2)
	var c2 := WainscotChain3D.new()
	c2.chain_id = "inside_start_chain"
	c2.points = PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0)])
	s2.add_child(c2)
	var h2 := WorldRuleHost.new()
	root.add_child(h2)
	h2.attach(s2)
	h2.set_physics_process(false)
	var a2 := h2.audit()
	check(not a2.is_empty() and "starting outside all wards" in " ".join(a2), "audit catches WainscotChain3D starting inside OminousWard3D")
	h2.queue_free()
	s2.queue_free()
	await process_frame

func _test_synergy_c02_s02() -> void:
	print("\n── 3. C-02 × S-02 Synergy Testbed ──")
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
	check(awake.has("S-02") and awake.has("C-02"), "synergy testbed wakes S-02 and C-02 together")
	var qrule := host.system("S-02")
	var c02 := host.system("C-02") as WainscotChainRule
	qrule.director.sounds = false
	c02.sounds = false

	var comb_audit := host.audit()
	check(comb_audit.is_empty(), "synergy testbed combined audit (S-02 + C-02) passes: " + ", ".join(comb_audit))

	var player := scene.get_node("Player") as Node3D
	var gate := scene.find_child("SanctumExitGate", true, false) as FactSwitch3D

	# Initially gap_wall is Broken (variant 0) -> chain_bridged_sanctum_rail == false
	host.eye_provider = func(): return Transform3D(Basis.looking_at(Vector3(0, 0, 1), Vector3.UP), Vector3(2.0, 1.6, 4.0))
	host.step(0.05)
	check(int(host.fact("variant_gap_wall", -1)) == 0 and not bool(host.fact("chain_bridged_sanctum_rail", true)), "quantum gap_wall starts Broken; wainscot bridge is open")

	# Look away for 3.0s so gap_wall drifts to Intact (variant 1) -> chain_bridged_sanctum_rail == true
	_step_host(host, 3.0, 0.25)
	check(int(host.fact("variant_gap_wall", -1)) == 1 and bool(host.fact("chain_bridged_sanctum_rail", false)), "gap_wall drifts to Intact -> wainscot bridge connects automatically")

	# Anchor gap_wall in Intact state with Tea Room SwitchLamp3D
	qrule.director.handle_action("obs_lamp:gap_anchor_lamp")
	host.step(0.05)
	check(bool(host.fact("anchored_gap_wall", false)), "SwitchLamp3D anchors gap_wall in Intact state")

	# Even after looking away 4.0s, gap_wall stays Intact; start at auspicious plaque & trace into Purple Sanctum!
	_step_host(host, 4.0, 0.5)
	player.global_position = Vector3(1.5, 0.0, 0.6)
	c02.handle_action("c02_start:sanctum_rail")
	host.step(0.05)
	player.global_position = Vector3(6.2, 0.0, 0.6)
	host.step(0.1)
	player.global_position = Vector3(11.4, 0.0, 3.8)
	_step_host(host, 0.2, 0.1)
	check(
		bool(host.fact("chain_bridged_sanctum_rail", false)) and bool(host.fact("ward_exempt_purple_sanctum", false)) and gate.index == 1,
		"anchored quantum wainscot lets player trace continuously into Purple Sanctum and open SanctumExitGate!"
	)

	scene.queue_free()
	await process_frame
