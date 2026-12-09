extends SceneTree
## End-to-end headless tests for U-02 (ContaminationRule) and U-02 × S-06 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules/test_contamination_rule/test_contamination_rule.tscn):
##      - Auto-wake of U-02 alone, manifest audit, WorldRuleHost.audit() clean
##      - Dining Hall starts tainted with muddy_boot -> doors shut
##      - Pick up boot -> move to Entryway -> drop boot -> Dining clears & doors unlock
##      - Pick up cleaver (unwrapped) -> walk into Study -> 15s rejection countdown -> Study locks
##      - Acquire oilcloth -> wrap cleaver -> Study clears & doors unlock (wrapped immunity!)
##      - Unwrap cleaver in Study -> cut rope seal (<15s) -> re-wrap -> escape clean!
##   2. ContaminationRule.audit() negative checks:
##      - FunctionalZone3D missing RejectionIndicator3D caught
##      - > 2 pre-placed out-of-place props triggers chore fatigue (保洁疲劳) warning
##      - Cross-zone tool_capability prop without ContainmentWrap3D caught
##   3. Synergy testbed (levels/sandbox_rules/test_synergy_u02_s06/test_synergy_u02_s06.tscn):
##      - Both S-06 and U-02 wake cleanly, combined audit clean
##      - Leaf 0 (Kitchen): acquire oilcloth + pick up cleaver + wrap cleaver
##      - Orbit pillar across BranchCutPlane3D -> Leaf 1 (Study): 0% contamination while wrapped!
##      - Unwrap cleaver -> Study rejection countdown starts -> cut north rope seal -> re-wrap!
##      - Also verify unwrapped cleaver in Leaf 1 triggers 15s rejection and locks StudyNorthExit.
##
##   godot --headless --path . -s res://tests/e2e/contamination_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules/test_contamination_rule/test_contamination_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules/test_synergy_u02_s06/test_synergy_u02_s06.tscn"

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func sim(host: WorldRuleHost, seconds: float) -> void:
	var n := maxi(1, int(round(seconds / 0.1)))
	for i in n:
		host.step(0.1)

func has_issue(list: PackedStringArray, part: String) -> bool:
	for it in list:
		if it.contains(part):
			return true
	return false

func run() -> void:
	root.size = Vector2i(1280, 720)
	await _test_single_mechanic()
	await _test_audit_negatives()
	await _test_synergy_u02_s06()
	print("\ncontamination_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. U-02 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as ContaminationRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("U-02") as ContaminationRule
	host.set_physics_process(false)
	if rule != null:
		rule.sounds = false

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["U-02"]) and host.dormant.has("S-02") and host.dormant.has("C-01"),
		"U-02 wakes alone; S-02, S-06, C-01 stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))

	var kitchen_door := s.get_node("Rooms/Dining/KitchenDoor") as PortalPort3D
	var study_door := s.get_node("Rooms/Dining/StudyDoor") as PortalPort3D
	host.step(0.05)

	# Zero-text tutorial: Dining starts tainted with muddy_boot on table
	check(host.fact("zone_tainted_dining") == true and host.fact("item_out_of_place") == true,
		"Dining starts tainted (zone_tainted_dining == true, item_out_of_place == true)")
	check(not kitchen_door.is_open() and not study_door.is_open(),
		"while Dining is tainted, Kitchen & Study doors stay locked")

	# Pick up muddy_boot, carry to Entryway (-2.5, 0, 3.0), drop -> Dining clears!
	lv._route_level_action("cont_pick:muddy_boot", {})
	lv.player.global_position = Vector3(-2.5, 0.0, 3.0)
	lv._route_level_action("cont_drop", {})
	host.step(0.1)
	check(host.fact("zone_tainted_dining") == false and host.fact("item_out_of_place") == false,
		"returning muddy_boot to Entryway clears Dining rejection immediately")
	check(kitchen_door.is_open() and study_door.is_open(),
		"Dining cleared: Kitchen & Study doors unlock")

	# Test exposed cleaver in Study -> 15s countdown -> Study locks
	lv.player.global_position = Vector3(3.5, 0.0, 8.5)
	lv._route_level_action("cont_pick:cleaver", {})
	host.step(0.1)
	check(host.fact("carrying_exposed_kitchen") == true and host.fact("zone_exposed_kitchen") == false,
		"carrying unwrapped cleaver in Kitchen is clean (carrying_exposed_kitchen == true)")

	lv.player.global_position = Vector3(10.0, 0.0, 3.0) # Enter Study unwrapped!
	sim(host, 5.0)
	check(host.fact("zone_exposed_study") == true
		and float(host.fact("zone_grace_study")) > 0.25
		and host.fact("zone_tainted_study") == false,
		"unwrapped cleaver in Study advances 15s grace meter (~33% at 5s) without instant lock")
	sim(host, 10.5)
	check(host.fact("zone_tainted_study") == true and not study_door.is_open(),
		"after 15s exposed in Study, zone_tainted_study == true and StudyDoor locks")

	# Acquire oilcloth & wrap cleaver -> Study immediately clears & unlocks!
	lv._route_level_action("cont_acquire_wrap:oilcloth", {})
	lv._route_level_action("cont_wrap", {})
	host.step(0.1)
	check(host.fact("carrying_wrapped_kitchen") == true
		and host.fact("carrying_exposed_kitchen") == false
		and host.fact("zone_tainted_study") == false
		and study_door.is_open(),
		"wrapping cleaver in oilcloth grants immunity and clears Study rejection immediately")

	# Verify wrapped cleaver cannot cut seal, then unwrap -> cut seal -> re-wrap within grace window!
	lv._route_level_action("cont_cut_seal", {})
	check(not lv.seal_cut, "wrapped cleaver cannot cut Study rope seal")
	lv._route_level_action("cont_wrap", {}) # unwrap
	sim(host, 2.0)
	lv._route_level_action("cont_cut_seal", {})
	check(lv.seal_cut, "unwrapped cleaver cuts Study rope seal inside grace window")
	lv._route_level_action("cont_wrap", {}) # re-wrap before 15s!
	sim(host, 2.0)
	check(host.fact("zone_tainted_study") == false and float(host.fact("zone_grace_study")) < 0.05 and study_door.is_open(),
		"re-wrapping cleaver decays grace meter back to 0 and keeps StudyDoor open")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. U-02 Audit Negative Checks ──")
	var scope := Node3D.new()
	scope.name = "BadContamScope"
	root.add_child(scope)

	var z := FunctionalZone3D.new()
	z.zone_id = "bad_dining"
	z.zone_tag = FunctionalZone3D.ZoneTag.DINING
	z.bounds_size = Vector3(8.0, 3.0, 8.0)
	scope.add_child(z)

	# 3 pre-placed out-of-place props (> limit of 2) + tool_capability with no ContainmentWrap3D
	for i in 3:
		var p := TaggedProp3D.new()
		p.prop_id = "boot_%d" % i
		p.home_zone_tag = "entry"
		p.position = Vector3(float(i) * 0.5, 0.5, 0.0)
		if i == 0:
			p.tool_capability = "cut_seal"
		scope.add_child(p)

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, "no RejectionIndicator3D"), "audit catches FunctionalZone3D without RejectionIndicator3D")
	check(has_issue(warns, "chore fatigue"), "audit catches >2 pre-placed out-of-place props (chore fatigue)")
	check(has_issue(warns, "no ContainmentWrap3D"), "audit catches cross-zone tool_capability prop without ContainmentWrap3D")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_u02_s06() -> void:
	print("\n── 3. U-02 × S-06 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyU02S06TestbedLevel
	var host := lv.world_rules
	var spin = host.system("S-06")
	var contam := host.system("U-02") as ContaminationRule
	host.set_physics_process(false)
	if spin != null:
		spin.sounds = false
	if contam != null:
		contam.sounds = false

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("S-06") and host.awake_ids().has("U-02") and host.dormant.has("S-02") and host.dormant.has("C-01"),
		"synergy testbed wakes S-06 and U-02 together (S-02 & C-01 dormant)")
	check(host.audit().is_empty(), "synergy testbed combined audit (S-06 + U-02) passes: %s" % ", ".join(host.audit()))
	check(int(host.fact("phase_hall")) == 0, "starts on Leaf 0 (Kitchen)")

	# Leaf 0: acquire oilcloth, pick up cleaver, wrap cleaver
	lv._route_level_action("cont_acquire_wrap:oilcloth", {})
	lv._route_level_action("cont_pick:cleaver", {})
	lv._route_level_action("cont_wrap", {})
	host.step(0.1)
	check(host.fact("carrying_wrapped_kitchen") == true, "cleaver wrapped in Leaf 0 Kitchen")

	# Orbit central pillar across BranchCutPlane3D at (7.8, 0, 5.0) from z=4.0 -> z=6.0
	lv.player.global_position = Vector3(7.5, 0.0, 4.0)
	spin.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(7.5, 0.0, 5.0)
	host.step(0.1)
	lv.player.global_position = Vector3(7.5, 0.0, 6.0)
	host.step(0.1)
	# One more step so U-02 evaluates the newly active Leaf 1 Study FunctionalZone3D
	sim(host, 3.0)
	check(int(host.fact("phase_hall")) == 1, "crossed BranchCutPlane3D into Leaf 1 (Study)")
	check(host.fact("zone_exposed_hall_study") == false and float(host.fact("zone_grace_hall_study")) == 0.0,
		"wrapped cleaver triggers 0% contamination in Leaf 1 Study")

	# Unwrap at North seal -> Study rejection countdown starts -> cut seal -> re-wrap!
	lv._route_level_action("cont_wrap", {}) # unwrap
	sim(host, 2.0)
	check(host.fact("zone_exposed_hall_study") == true and float(host.fact("zone_grace_hall_study")) > 0.1,
		"unwrapping cleaver in Leaf 1 Study starts 15s rejection countdown")
	lv._route_level_action("syn_cut_north_seal", {})
	check(lv.north_seal_cut, "cut North Exit rope seal in Leaf 1 Study")
	lv._route_level_action("cont_wrap", {}) # re-wrap!
	sim(host, 2.0)
	check(host.fact("zone_tainted_hall_study") == false, "re-wrapping cleaver keeps Study North Exit open")

	# Verify leaving cleaver unwrapped for 15s in Leaf 1 Study locks StudyNorthExit
	lv._route_level_action("cont_wrap", {}) # unwrap again
	sim(host, 15.5)
	var north_door := s.get_node_or_null("Rooms/Hall/HallLeafSwitch/Leaf1_Study/StudyNorthExit") as PortalPort3D
	check(host.fact("zone_tainted_hall_study") == true and north_door != null and not north_door.is_open(),
		"leaving cleaver unwrapped for 15s in Leaf 1 Study taints room and locks StudyNorthExit")

	s.queue_free()
	await physics_frame
