extends SceneTree
## End-to-end headless tests for P-03 (VolumeConservationRule) and P-03 × S-02 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules_w2/test_volume_rule/test_volume_rule.tscn):
##      - Auto-wake of P-03 alone, manifest audit, WorldRuleHost.audit() clean
##      - Combinational 2 + 1 = 3 replacement on Slot B (large_chest -> spare_medium_1 + spare_small_1)
##      - Overload test on Slot A (placing extra small_2 -> overloaded, NO collapse even after 7s!)
##      - 6.0s cavitation collapse on Slot A -> volume_collapsed_slot_a == true, debt_p03 == 2,
##        VaultExitGate slams shut -> refilling spare_medium_2 recovers balanced & unlocks exit!
##   2. VolumeConservationRule.audit() negative checks:
##      - Zero-requirement empty slot caught
##      - Impossible subset-sum (slot needs 3, external props only [2]) caught
##      - Overlapping slots caught
##   3. Synergy testbed (levels/sandbox_rules_w2/test_synergy_p03_s02/test_synergy_p03_s02.tscn):
##      - Both S-02 and P-03 wake cleanly, combined audit clean
##      - Unanchored quantum_globe placed on core_slot vanishes when north_alcove drifts to Empty ->
##        triggers P-03 cavitation collapse!
##      - Anchoring north_alcove via SwitchLamp3D keeps quantum_globe stable on core_slot forever!
##
##   godot --headless --path . -s res://tests/e2e/volume_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w2/test_volume_rule/test_volume_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w2/test_synergy_p03_s02/test_synergy_p03_s02.tscn"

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
	await _test_synergy_p03_s02()
	print("\nvolume_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. P-03 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as VolumeRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("P-03") as VolumeConservationRule
	host.set_physics_process(false)
	if rule != null:
		rule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["P-03"]) and host.dormant.has("S-02") and host.dormant.has("B-01"),
		"P-03 wakes alone; other 7 rules stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))

	var exit_door := s.get_node("Rooms/Vault/VaultExitGate") as PortalPort3D
	check(host.fact("volume_balanced_slot_a") == true and host.fact("volume_balanced_slot_b") == true and exit_door.is_open(),
		"both slots start balanced (2/2, 3/3) and VaultExitGate is open")

	# 1. Combinational 2 + 1 = 3 replacement on Slot B (take large_chest, place spare_medium_1 + spare_small_1)
	lv._route_level_action("vol_pick:large_chest", {})
	lv._route_level_action("vol_drop", {})
	host.step(0.1)
	check(str(host.fact("volume_state_slot_b")) == "open" and host.fact("volume_cavity_open") == true,
		"removing large_chest opens Slot B cavitation countdown")
	lv._route_level_action("vol_pick:spare_medium_1", {})
	lv._route_level_action("vol_place:slot_b", {})
	lv._route_level_action("vol_pick:spare_small_1", {})
	lv._route_level_action("vol_place:slot_b", {})
	host.step(0.1)
	check(int(host.fact("volume_cur_slot_b")) == 3 and str(host.fact("volume_state_slot_b")) == "balanced",
		"2 + 1 = 3 combinational replacement balances Slot B cleanly")

	# 2. Overload test on Slot A (place spare_small_2 on top of medium_relic -> 3 > 2, NO collapse!)
	lv._route_level_action("vol_pick:spare_small_2", {})
	lv._route_level_action("vol_place:slot_a", {})
	sim(host, 7.0)
	check(str(host.fact("volume_state_slot_a")) == "overloaded" and host.fact("volume_collapsed_slot_a") == false,
		"overloaded Slot A (3/2) warns without collapsing even after 7s")

	# 3. Collapse test on Slot A (remove both items, wait 6.2s -> collapsed + debt_p03=2 + exit locked!)
	lv._route_level_action("vol_pick:spare_small_2", {})
	lv._route_level_action("vol_drop", {})
	lv._route_level_action("vol_pick:medium_relic", {})
	lv._route_level_action("vol_drop", {})
	sim(host, 6.2)
	check(str(host.fact("volume_state_slot_a")) == "collapsed"
		and host.fact("volume_collapsed_slot_a") == true
		and int(host.fact("debt_p03")) == 2
		and not exit_door.is_open(),
		"abandoning Slot A for 6s triggers cavitation collapse, debt_p03=2, and locks VaultExitGate")

	# 4. Refill Slot A with spare_medium_2 (2) -> recovers balanced, debt_p03=0, exit unlocks!
	lv._route_level_action("vol_pick:spare_medium_2", {})
	lv._route_level_action("vol_place:slot_a", {})
	host.step(0.1)
	check(str(host.fact("volume_state_slot_a")) == "balanced"
		and host.fact("volume_any_collapsed") == false
		and int(host.fact("debt_p03")) == 0
		and exit_door.is_open(),
		"refilling Slot A with equal volume (2) recovers from collapse and unlocks VaultExitGate")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. P-03 Audit Negative Checks ──")
	var scope := Node3D.new()
	scope.name = "BadVolumeScope"
	root.add_child(scope)

	var sl1 := VolumeSlot3D.new()
	sl1.slot_id = "empty_slot"
	sl1.required_units = 0 # auto with no items inside!
	sl1.position = Vector3(0.0, 0.0, 0.0)
	scope.add_child(sl1)

	var sl2 := VolumeSlot3D.new()
	sl2.slot_id = "hard_slot"
	sl2.required_units = 3
	sl2.position = Vector3(0.4, 0.0, 0.0) # overlaps sl1!
	scope.add_child(sl2)

	var p := VolumeProp3D.new()
	p.prop_id = "only_medium"
	p.volume_class = "medium" # 2 cannot form subset-sum 3!
	p.position = Vector3(5.0, 0.0, 0.0)
	scope.add_child(p)

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, "required_units == 0"), "audit catches zero-requirement empty slot")
	check(has_issue(warns, "overlap"), "audit catches overlapping VolumeSlot3D radii")
	check(has_issue(warns, "subset-sum"), "audit catches unsolvable external subset-sum")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_p03_s02() -> void:
	print("\n── 3. P-03 × S-02 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyP03S02TestbedLevel
	var host := lv.world_rules
	var qrule := host.system("S-02")
	var vrule := host.system("P-03") as VolumeConservationRule
	host.set_physics_process(false)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	host.eye_provider = func(): return _eye
	if qrule != null:
		qrule.director.eye_provider = func(): return _eye
		qrule.director.sounds = false
	if vrule != null:
		vrule.sounds = false
	sim(host, 0.3)

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("S-02") and host.awake_ids().has("P-03"), "synergy testbed wakes S-02 and P-03 together")
	check(host.audit().is_empty(), "synergy testbed combined audit (S-02 + P-03) passes: %s" % ", ".join(host.audit()))

	# Move quantum_globe onto core_slot and take core_key_box WITHOUT anchoring!
	lv._route_level_action("vol_pick:core_key_box", {})
	lv._route_level_action("vol_drop", {})
	lv._route_level_action("vol_pick:quantum_globe", {})
	lv._route_level_action("vol_place:core_slot", {})
	host.step(0.1)
	check(host.fact("volume_balanced_core_slot") == true, "quantum_globe balances core_slot while alcove is Present")

	# Look SOUTH (away from north_alcove) without anchor -> alcove drifts to Empty -> globe vanishes -> collapse!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	sim(host, 3.0)
	check(lv.director.sector("north_alcove").variant_name() == "Empty", "unanchored north_alcove drifts to Empty behind player's back")
	sim(host, 6.2)
	check(host.fact("volume_collapsed_core_slot") == true,
		"vanished quantum_globe triggers P-03 cavitation collapse on core_slot!")

	# Look north, let alcove cycle back to Present, then engage S-02 SwitchLamp3D anchor!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	sim(host, 0.4)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	sim(host, 3.0)
	check(lv.director.sector("north_alcove").variant_name() == "Present", "north_alcove cycles back to Present")
	lv._route_level_action("obs_lamp:alcove_anchor_lamp", {})
	sim(host, 0.2)
	check(host.fact("anchored_north_alcove") == true and host.fact("volume_balanced_core_slot") == true,
		"anchoring north_alcove locks quantum_globe on core_slot and restores balanced state")
	sim(host, 6.0)
	check(lv.director.sector("north_alcove").variant_name() == "Present" and host.fact("volume_balanced_core_slot") == true,
		"6s unwatched with anchor engaged: quantum_globe stays put and core_slot remains balanced!")

	s.queue_free()
	await physics_frame
