extends SceneTree
## End-to-end headless tests for I-03 (UnreliableMediaRule) and I-03 × S-02 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules/test_media_rule/test_media_rule.tscn):
##      - Auto-wake of I-03 alone, manifest audit, WorldRuleHost.audit() clean
##      - Backlight AnnotatedMapBoard3D -> map_truth_revealed_wing_map == true, old_map_diverges == true
##      - Play WaxCylinderPlayer3D 1..3 times -> clean (wax_polluted == false); 4th replay -> polluted!
##      - While looking at MisleadingSign3D, sign stays clean (`swap_unseen`); looking away flips it!
##      - Clean stylus (`clean_wax:tape_01`) -> pollution clears, sign reverts cleanly when unseen
##   2. UnreliableMediaRule.audit() negative checks:
##      - WaxCylinderPlayer3D with no consumer caught
##      - MisleadingSign3D with invalid pollution_expression caught
##   3. Synergy testbed (levels/sandbox_rules/test_synergy_i03_s02/test_synergy_i03_s02.tscn):
##      - Both S-02 and I-03 wake cleanly, combined audit clean
##      - Overplaying tech_tape > 3 times silently swaps Left/Right switch plaques when unseen
##      - Physical map crease (`inspect_map:circuit_map`) remains uncorrupted and reveals LEFT switch
##      - Flipping decoy_lamp does NOT anchor north_exit; flipping real_anchor_lamp locks north_exit as Door!
##
##   godot --headless --path . -s res://tests/e2e/media_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules/test_media_rule/test_media_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules/test_synergy_i03_s02/test_synergy_i03_s02.tscn"

var failed := 0
var _eye := Transform3D.IDENTITY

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
	await _test_synergy_i03_s02()
	print("\nmedia_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. I-03 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as MediaRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("I-03") as UnreliableMediaRule
	host.set_physics_process(false)
	# Look directly NORTH at CorridorForkSign (5.0, 1.85, 0.14)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	host.eye_provider = func(): return _eye
	if rule != null:
		rule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["I-03"]) and host.dormant.has("S-02") and host.dormant.has("T-01"),
		"I-03 wakes alone; other 5 rules stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))
	check(host.fact("old_map_diverges") == true and host.fact("map_truth_revealed_wing_map") == false,
		"old_map_diverges == true and map crease hidden before inspection")

	# Backlight map -> reveals physical crease & pencil notes
	lv._route_level_action("inspect_map:wing_map", {})
	host.step(0.05)
	check(host.fact("map_truth_revealed_wing_map") == true, "inspect_map reveals physical crease truth")

	# Play wax cylinder 1..3 times (clean)
	for i in 3:
		lv._route_level_action("play_wax:tape_01", {})
		host.step(0.05)
	check(int(host.fact("wax_replays_tape_01")) == 3 and host.fact("wax_polluted_tape_01") == false and int(host.fact("media_pollution_level")) == 0,
		"3 replays stay within safe limit (wax_polluted == false)")

	# 4th replay triggers pollution!
	lv._route_level_action("play_wax:tape_01", {})
	host.step(0.05)
	var sign := s.get_node("Rooms/Gallery/CorridorForkSign") as MisleadingSign3D
	check(int(host.fact("wax_replays_tape_01")) == 4 and host.fact("wax_polluted_tape_01") == true and int(host.fact("media_pollution_level")) == 1,
		"4th replay triggers cognitive pollution (wax_polluted_tape_01 == true)")
	check(not sign.is_misleading, "while player looks directly at MisleadingSign3D, swap_unseen holds it clean")

	# Turn back (look SOUTH) -> sign silently flips to polluted false lead!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	host.step(0.05)
	check(sign.is_misleading and sign.displayed_text().contains("EAST"),
		"turning back silently flips MisleadingSign3D to false EAST lead")

	# Clean stylus -> pollution resets to 0 and sign reverts cleanly!
	lv._route_level_action("clean_wax:tape_01", {})
	host.step(0.05)
	check(host.fact("wax_polluted_tape_01") == false and int(host.fact("media_pollution_level")) == 0 and not sign.is_misleading,
		"cleaning stylus clears pollution and reverts MisleadingSign3D back to WEST ARCHIVE")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. I-03 Audit Negative Checks ──")
	var scope := Node3D.new()
	scope.name = "BadMediaScope"
	root.add_child(scope)

	var wax := WaxCylinderPlayer3D.new()
	wax.cylinder_id = "orphan_tape"
	scope.add_child(wax)

	var sg := MisleadingSign3D.new()
	sg.sign_id = "bad_sign"
	sg.pollution_expression = "nonexistent_fact_xyz"
	scope.add_child(sg)

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, "has no consumer"), "audit catches WaxCylinderPlayer3D with no consumer")
	check(has_issue(warns, "invalid"), "audit catches MisleadingSign3D with unknown fact expression")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_i03_s02() -> void:
	print("\n── 3. I-03 × S-02 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyI03S02TestbedLevel
	var host := lv.world_rules
	var qrule := host.system("S-02")
	var mrule := host.system("I-03") as UnreliableMediaRule
	host.set_physics_process(false)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 5.5))
	host.eye_provider = func(): return _eye
	if qrule != null:
		qrule.director.eye_provider = func(): return _eye
		qrule.director.sounds = false
	if mrule != null:
		mrule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("S-02") and host.awake_ids().has("I-03") and host.dormant.has("S-06"),
		"synergy testbed wakes S-02 and I-03 together")
	check(host.audit().is_empty(), "synergy testbed combined audit (S-02 + I-03) passes: %s" % ", ".join(host.audit()))

	var left_sign := s.get_node("Rooms/Hall/LeftSwitchSign") as MisleadingSign3D
	var right_sign := s.get_node("Rooms/Hall/RightSwitchSign") as MisleadingSign3D

	# Overplay tech_tape 4 times while looking SOUTH (away from both side signs)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 5.5))
	for i in 4:
		lv._route_level_action("play_wax:tech_tape", {})
	host.step(0.1)
	check(left_sign.is_misleading and right_sign.is_misleading and right_sign.displayed_text().contains("TRUE ANCHOR"),
		"overplaying tech_tape >3x swaps Left/Right switch plaques behind player's back")

	# Physical map crease remains true despite wax pollution!
	lv._route_level_action("inspect_map:circuit_map", {})
	host.step(0.05)
	check(host.fact("map_truth_revealed_circuit_map") == true, "physical map crease still reveals LEFT = TRUE ANCHOR")

	# Let north_exit drift to Door while looking south
	var north_sec := lv.director.sector("north_exit") as ObservedSector3D
	sim(host, 3.0)
	check(north_sec.variant_name() == "Door", "north_exit drifts to Door")

	# Flipping decoy right switch does NOT anchor north_exit
	lv._route_level_action("obs_lamp:decoy_lamp", {})
	sim(host, 0.2)
	check(host.fact("anchored_north_exit") == false, "decoy right switch does NOT anchor north_exit")

	# Flipping true left switch (from physical crease) anchors north_exit as Door!
	lv._route_level_action("obs_lamp:real_anchor_lamp", {})
	sim(host, 0.2)
	check(host.fact("anchored_north_exit") == true, "true left switch locks S-02 anchor (anchored_north_exit == true)")
	sim(host, 4.0)
	check(north_sec.variant_name() == "Door", "north_exit stays locked as Door while anchored")

	s.queue_free()
	await physics_frame
