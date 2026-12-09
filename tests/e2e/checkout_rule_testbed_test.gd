extends SceneTree
## End-to-end headless tests for C-01 (CheckoutRule) and C-01 × S-02 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules/test_checkout_rule/test_checkout_rule.tscn):
##      - Auto-wake of C-01 alone (S-02 / S-06 dormant), manifest audit, WorldRuleHost audit clean
##      - IDLE -> pick key -> CHECKED_IN -> VIP door opens & ledger taken -> drop key -> ring bell -> CLOSED
##      - Ringing bell before dropping key fails gracefully (stays CHECKED_IN)
##      - Reset -> pick key -> cross EMERGENCY_WINDOW -> BREACHED immediately, affiliated doors lock red
##      - TelegraphReset3D anti-softlock -> 2.0s -> IDLE, affiliated doors unlock green, debt_c01 += 1
##      - Re-entry breach recovery: returning to desk, dropping key & ringing bell -> CLOSED unlocks doors
##   2. CheckoutRule.audit() negative checks:
##      - Missing CheckoutDesk3D / CheckoutBell3D detected
##      - EMERGENCY_WINDOW without outside TelegraphReset3D detected (anti-softlock)
##      - TelegraphReset3D placed inside CheckoutZone3D detected
##   3. Synergy testbed (levels/sandbox_rules/test_synergy_c01_s02/test_synergy_c01_s02.tscn):
##      - Both S-02 and C-01 wake cleanly, audits pass
##      - Unanchored north_exit drifts from Wall -> Door, then turning back to South desk without
##        anchoring causes Door -> Wall behind the player's back
##      - Anchoring north_exit via SwitchLamp3D (anchored_north_exit == true) keeps north_exit as
##        Door while player turns away, drops key & rings bell at South desk -> CLOSED + open north door!
##
##   godot --headless --path . -s res://tests/e2e/checkout_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules/test_checkout_rule/test_checkout_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules/test_synergy_c01_s02/test_synergy_c01_s02.tscn"
const SAVE_SINGLE := "user://world_rules/checkout_rule_testbed.json"
const SAVE_SYNERGY := "user://world_rules/synergy_c01_s02_testbed.json"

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
	var steps_n := maxi(1, int(round(seconds / 0.1)))
	for i in steps_n:
		host.step(0.1)

func has_issue(list: PackedStringArray, part: String) -> bool:
	for it in list:
		if it.contains(part):
			return true
	return false

func run() -> void:
	root.size = Vector2i(1280, 720)
	for p in [SAVE_SINGLE, SAVE_SYNERGY]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	await _test_single_mechanic()
	await _test_audit_negatives()
	await _test_synergy_c01_s02()

	print("\ncheckout_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. C-01 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as CheckoutRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("C-01") as CheckoutRule
	host.set_physics_process(false)
	if rule != null:
		rule.sounds = false

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["C-01"]) and host.dormant.has("S-02") and host.dormant.has("S-06"),
		"C-01 wakes alone; S-02 and S-06 stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))

	var north_door := s.get_node("Rooms/Lobby/NorthAffiliatedExit") as AffiliatedDoor3D
	var vip_door := s.get_node("Rooms/Lobby/EastVipDoor") as AffiliatedDoor3D
	var alley_gate := s.get_node("Rooms/Alley/AlleyAffiliatedGate") as AffiliatedDoor3D
	host.step(0.05)

	# Initial state: IDLE
	check(host.fact("checkout_state_inn") == CheckoutRule.State.IDLE and host.fact("checkout_pending") == false,
		"starts IDLE with checkout_pending == false")
	check(north_door.is_open() and alley_gate.is_open() and not vip_door.is_open(),
		"in IDLE: standard affiliated doors open, VIP door shut")

	# Pick up Room 304 key -> CHECKED_IN
	lv._route_level_action("chk_key:room_304", {})
	host.step(0.05)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.CHECKED_IN
		and host.fact("checkout_open_inn") == true
		and host.fact("affiliated_locked_inn") == false
		and host.fact("checkout_pending") == true,
		"picking up RoomKey3D transitions to CHECKED_IN and sets checkout_open_inn & checkout_pending")
	check(vip_door.is_open() and north_door.is_open(),
		"in CHECKED_IN: VIP internal shortcut door opens alongside standard doors")

	# Claim VIP archive ledger while CHECKED_IN
	lv._route_level_action("chk_vip_ledger", {})
	check(lv.vip_ledger_taken, "VIP archive ledger claimed while CHECKED_IN")

	# Ringing bell before dropping key fails gracefully
	lv._route_level_action("chk_bell:inn", {})
	host.step(0.05)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.CHECKED_IN and host.fact("keys_returned_inn") == false,
		"ringing bell without key in tray stays CHECKED_IN")

	# Wait bell cooldown, drop key in tray, ring bell -> CLOSED
	sim(host, 1.0)
	lv._route_level_action("chk_tray:inn", {})
	host.step(0.05)
	check(host.fact("keys_returned_inn") == true, "dropping key in tray sets keys_returned_inn == true")
	lv._route_level_action("chk_bell:inn", {})
	host.step(0.05)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.CLOSED
		and host.fact("checkout_open_inn") == false
		and host.fact("affiliated_locked_inn") == false
		and host.fact("checkout_pending") == false,
		"ringing bell after dropping key closes transaction (-> CLOSED)")
	check(north_door.is_open() and not vip_door.is_open(),
		"in CLOSED: standard affiliated exits stay open, VIP door closes")

	# Reset -> pick key -> cross EMERGENCY_WINDOW -> BREACHED
	lv._route_level_action("chk_reset", {})
	host.step(0.05)
	lv._route_level_action("chk_key:room_304", {})
	lv.player.global_position = Vector3(2.0, 0.0, 7.2)
	rule.lose_track()
	host.step(0.1)
	# Step across z = 8.0 fire escape window into alley
	lv.player.global_position = Vector3(2.0, 0.0, 8.8)
	host.step(0.1)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.BREACHED
		and host.fact("affiliated_locked_inn") == true
		and host.fact("checkout_pending") == true,
		"crossing EMERGENCY_WINDOW while CHECKED_IN triggers BREACHED immediately")
	check(not north_door.is_open() and not alley_gate.is_open() and not vip_door.is_open(),
		"in BREACHED: all affiliated doors slam locked immediately")

	# Street Telegraph anti-softlock -> 2.0s -> IDLE + debt_c01
	lv._route_level_action("chk_telegraph:inn", {})
	sim(host, 1.0)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.BREACHED, "telegraph still transmitting at 1.0s")
	sim(host, 1.2)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.IDLE
		and host.fact("affiliated_locked_inn") == false
		and host.fact("telegraph_used_inn") == true
		and int(host.fact("debt_c01")) == 1,
		"telegraph completes at 2.0s: resets BREACHED -> IDLE, clears locks, increments debt_c01")
	check(north_door.is_open() and alley_gate.is_open(),
		"after telegraph reset: affiliated doors unlock green")

	# Also verify BREACHED can be recovered by returning key + ringing bell -> CLOSED
	lv._route_level_action("chk_key:room_304", {})
	lv.player.global_position = Vector3(2.0, 0.0, 7.2)
	rule.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(2.0, 0.0, 8.8)
	host.step(0.1)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.BREACHED, "re-triggered BREACHED")
	lv._route_level_action("chk_tray:inn", {})
	sim(host, 1.0)
	lv._route_level_action("chk_bell:inn", {})
	host.step(0.05)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.CLOSED and host.fact("affiliated_locked_inn") == false,
		"returning key + ringing bell recovers BREACHED -> CLOSED")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. C-01 Audit Negative Checks ──")
	# Case A: Zone without desk/bell, plus emergency window without outside telegraph
	var scope := Node3D.new()
	scope.name = "BadCheckoutScope"
	root.add_child(scope)

	var z := CheckoutZone3D.new()
	z.hotel_id = "bad_inn"
	z.bounds_size = Vector3(8.0, 3.0, 8.0)
	scope.add_child(z)

	var win := AffiliatedDoor3D.new()
	win.hotel_id = "bad_inn"
	win.door_role = AffiliatedDoor3D.DoorRole.EMERGENCY_WINDOW
	win.zone = "lobby"
	win.leads_to = "alley"
	scope.add_child(win)

	var trapped_tel := TelegraphReset3D.new()
	trapped_tel.hotel_id = "bad_inn"
	trapped_tel.position = Vector3(0.0, 0.5, 0.0) # inside CheckoutZone3D!
	scope.add_child(trapped_tel)

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, "no matching CheckoutDesk3D"), "audit catches missing CheckoutDesk3D")
	check(has_issue(warns, "no matching CheckoutBell3D"), "audit catches missing CheckoutBell3D")
	check(has_issue(warns, "no outside TelegraphReset3D"), "audit catches EMERGENCY_WINDOW without outside telegraph")
	check(has_issue(warns, "sits inside CheckoutZone3D"), "audit catches TelegraphReset3D trapped inside CheckoutZone3D")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_c01_s02() -> void:
	print("\n── 3. C-01 × S-02 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyC01S02TestbedLevel
	var host := lv.world_rules
	var qrule := host.system("S-02")
	var crule := host.system("C-01") as CheckoutRule
	host.set_physics_process(false)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	host.eye_provider = func(): return _eye
	if qrule != null:
		qrule.director.eye_provider = func(): return _eye
		qrule.director.sounds = false
	if crule != null:
		crule.sounds = false

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("S-02") and host.awake_ids().has("C-01") and host.dormant.has("S-06"),
		"synergy testbed wakes both S-02 and C-01 (S-06 dormant)")
	check(host.audit().is_empty(), "synergy testbed combined audit (S-02 + C-01) passes: %s" % ", ".join(host.audit()))

	var north_sec := lv.director.sector("north_exit") as ObservedSector3D
	check(north_sec.variant_name() == "Wall", "north_exit starts as Wall")
	check(host.fact("checkout_state_inn") == CheckoutRule.State.CHECKED_IN, "player starts CHECKED_IN in burning lobby")

	# Look at north_exit first so cyclic gaze-arm is deterministic, then look south for 3.6s -> Wall -> Door
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	sim(host, 0.4)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	sim(host, 3.6)
	check(north_sec.variant_name() == "Door", "north_exit drifts to Door while unwatched")

	# Look at north_exit briefly, then turn back to south desk WITHOUT anchoring -> drifts back to Wall!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	sim(host, 0.4)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	sim(host, 3.6)
	check(north_sec.variant_name() == "Wall", "without anchor, turning back to South desk lets north_exit vanish back into Wall")

	# Wait again for Door to appear, then engage SwitchLamp3D light-circuit anchor!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	sim(host, 0.4)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	sim(host, 3.6)
	check(north_sec.variant_name() == "Door", "north_exit becomes Door again")
	lv._route_level_action("obs_lamp:exit_anchor_lamp", {})
	sim(host, 0.2)
	check(host.fact("anchored_north_exit") == true, "SwitchLamp3D engages S-02 anchor (anchored_north_exit == true)")

	# Now turn back to South desk for 6.0s, drop key, and ring bell!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 7.6))
	sim(host, 4.0)
	check(north_sec.variant_name() == "Door", "anchored north_exit stays Door even with back turned for 4.0s")
	lv._route_level_action("chk_tray:inn", {})
	host.step(0.1)
	lv._route_level_action("chk_bell:inn", {})
	sim(host, 2.0)
	check(host.fact("checkout_state_inn") == CheckoutRule.State.CLOSED
		and host.fact("affiliated_locked_inn") == false
		and north_sec.variant_name() == "Door",
		"C-01 checkout closed while S-02 anchor holds north_exit open as Door")
	var north_door := north_sec.get_node_or_null("Door/NorthAffiliatedDoor") as AffiliatedDoor3D
	check(north_door != null and north_door.is_open(),
		"NorthAffiliatedDoor inside anchored quantum Door is open and passable for safe escape")

	s.queue_free()
	await physics_frame
