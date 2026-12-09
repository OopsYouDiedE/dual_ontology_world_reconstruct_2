extends SceneTree
## End-to-end headless tests for Pack A Three-Rule Concurrent Gauntlets (`levels/sandbox_multi_rules/`):
##   1. gauntlet_hotel_c01_s02_b01.tscn   (C-01 × S-02 × B-01)
##   2. gauntlet_archive_u02_s06_p03.tscn (U-02 × S-06 × P-03)
##   3. gauntlet_vault_i01_c03_s07.tscn   (I-01 × C-03 × S-07)
##
##   godot --headless --path . -s res://tests/e2e_rules/multi_rule_pack_a_test.gd

const G1_SCENE := "res://levels/sandbox_multi_rules/test_gauntlet_hotel_c01_s02_b01/test_gauntlet_hotel_c01_s02_b01.tscn"
const G2_SCENE := "res://levels/sandbox_multi_rules/test_gauntlet_archive_u02_s06_p03/test_gauntlet_archive_u02_s06_p03.tscn"
const G3_SCENE := "res://levels/sandbox_multi_rules/test_gauntlet_vault_i01_c03_s07/test_gauntlet_vault_i01_c03_s07.tscn"
const G1_SAVE := "user://world_rules/gauntlet_hotel_c01_s02_b01.json"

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

func run() -> void:
	root.size = Vector2i(1280, 720)
	if FileAccess.file_exists(G1_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(G1_SAVE))
	await _test_g1_hotel()
	await _test_g2_archive()
	await _test_g3_vault()
	print("\nmulti_rule_pack_a_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_g1_hotel() -> void:
	print("\n── 1. Gauntlet C-01 × S-02 × B-01 (Burning Pawn-Hotel) ──")
	var s := (load(G1_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv = s.get_node("Level")
	var host: WorldRuleHost = lv.world_rules
	var qrule := host.system("S-02")
	var crule := host.system("C-01") as CheckoutRule
	var brule := host.system("B-01") as BalanceRule
	host.set_physics_process(false)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	host.eye_provider = func(): return _eye
	if qrule != null:
		qrule.director.eye_provider = func(): return _eye
		qrule.director.sounds = false
	if crule != null:
		crule.sounds = false
	if brule != null:
		brule.sounds = false
	sim(host, 0.3)

	check(bool(lv.audit_report.get("ok", false)), "G1 manifest audit passes")
	check(host.awake_ids().size() == 3 and host.awake_ids().has("C-01") and host.awake_ids().has("S-02") and host.awake_ids().has("B-01"),
		"G1 wakes exactly 3 concurrent rules: C-01, S-02, B-01")
	check(host.audit().is_empty(), "G1 combined 3-rule audit passes with zero warnings: %s" % ", ".join(host.audit()))

	# Drift north_exit from Wall -> Door, then anchor it
	var north_sec := lv.director.sector("north_exit") as ObservedSector3D
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	sim(host, 3.6)
	check(north_sec.variant_name() == "Door", "G1 north_exit drifts to Door")
	lv._route_level_action("obs_lamp:exit_anchor_lamp", {})
	sim(host, 0.2)
	check(host.fact("anchored_north_exit") == true, "G1 west switch anchors north_exit as Door")

	# Anti-bypass check: anchoring Door WITHOUT ringing checkout bell MUST keep NorthMainGate locked!
	var gate := north_sec.get_node_or_null("Door/NorthMainGate") as PortalPort3D
	check(gate != null and not gate.is_open(), "G1 anti-bypass: skipping checkout bell keeps NorthMainGate locked even when anchored as Door")

	# Solution A: turn south, drop key + ring bell -> C-01 CLOSED, balance_debt=4, north gate open!
	sim(host, 3.5)
	lv._route_level_action("chk_tray:inn", {})
	lv._route_level_action("chk_bell:inn", {})
	host.step(0.1)
	check(north_sec.variant_name() == "Door" and host.fact("checkout_state_inn") == CheckoutRule.State.CLOSED
		and int(host.fact("balance_debt")) == 4 and gate != null and gate.is_open(),
		"G1 Path A (zero-interest checkout): anchored Door stays open and C-01/B-01 stay clear")

	# Solution B: reset -> anchor Door -> breach FireEscapeWindow -> 6/6 liquidation locks gate -> pay alley tribute + telegraph!
	lv._route_level_action("g1_reset", {})
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	sim(host, 0.3)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.8))
	sim(host, 3.6)
	lv._route_level_action("obs_lamp:exit_anchor_lamp", {})
	sim(host, 0.2)
	lv.player.global_position = Vector3(9.2, 0.0, 4.5)
	crule.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(10.8, 0.0, 4.5)
	host.step(0.1)
	check(int(host.fact("debt_c01")) == 2 and int(host.fact("balance_debt")) == 6
		and host.fact("balance_liquidation") == true and not gate.is_open(),
		"G1 Path B: fire-window breach hits 6/6 liquidation and slams NorthMainGate shut")
	lv._route_level_action("pay_tribute:alley_tray", {})
	lv._route_level_action("chk_telegraph:inn", {})
	sim(host, 1.8)
	check(host.fact("balance_liquidation") == false and host.fact("affiliated_locked_inn") == false and gate.is_open(),
		"G1 Path B: alley tribute + telegraph clears liquidation & lock, reopening anchored NorthMainGate")

	s.queue_free()
	await physics_frame

func _test_g2_archive() -> void:
	print("\n── 2. Gauntlet U-02 × S-06 × P-03 (Half-Spin Archive) ──")
	var s := (load(G2_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv = s.get_node("Level")
	var host: WorldRuleHost = lv.world_rules
	var spin = host.system("S-06")
	var contam := host.system("U-02") as ContaminationRule
	var vol := host.system("P-03") as VolumeConservationRule
	host.set_physics_process(false)
	if spin != null:
		spin.sounds = false
	if contam != null:
		contam.sounds = false
	if vol != null:
		vol.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "G2 manifest audit passes")
	check(host.awake_ids().size() == 3 and host.awake_ids().has("U-02") and host.awake_ids().has("S-06") and host.awake_ids().has("P-03"),
		"G2 wakes exactly 3 concurrent rules: U-02, S-06, P-03")
	check(host.audit().is_empty(), "G2 combined 3-rule audit passes with zero warnings: %s" % ", ".join(host.audit()))

	# Leaf 0: wrap cleaver in oilcloth
	lv._route_level_action("cont_acquire_wrap:oilcloth", {})
	lv._route_level_action("cont_pick:cleaver", {})
	lv._route_level_action("cont_wrap", {})
	host.step(0.1)
	check(host.fact("carrying_wrapped_kitchen") == true, "G2 cleaver wrapped on Leaf 0 Kitchen")

	# Orbit pillar -> Leaf 1 Study (0% contamination!)
	lv.player.global_position = Vector3(7.5, 0.0, 4.2)
	spin.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(7.5, 0.0, 5.2)
	host.step(0.1)
	lv.player.global_position = Vector3(7.5, 0.0, 6.2)
	host.step(0.1)
	sim(host, 2.0)
	check(int(host.fact("phase_hall")) == 1 and host.fact("zone_exposed_hall_study") == false,
		"G2 crossed into Leaf 1 Study with 0% contamination while wrapped")

	# Unwrap -> cut rope seal -> verify anti-bypass (cannot exit without retrieving & rebalancing Archive Core!)
	lv._route_level_action("cont_wrap", {})
	sim(host, 1.0)
	lv._route_level_action("g2_cut_seal", {})
	check(lv.north_seal_cut and not lv.is_exit_unsealed(), "G2 anti-bypass: cutting rope seal alone does not unseal exit before P-03 core swap")

	lv._route_level_action("vol_pick:archive_core", {})
	lv._route_level_action("vol_drop", {})
	lv._route_level_action("vol_pick:spare_medium", {})
	lv._route_level_action("vol_place:archive_slot", {})
	lv._route_level_action("vol_pick:spare_small", {})
	lv._route_level_action("vol_place:archive_slot", {})
	lv._route_level_action("cont_wrap", {}) # re-wrap!
	sim(host, 2.0)
	var north_door := s.get_node_or_null("Rooms/Hall/HallLeafSwitch/Leaf1_Study/StudyNorthExit") as PortalPort3D
	check(int(host.fact("volume_cur_archive_slot")) == 3 and host.fact("volume_any_collapsed") == false
		and lv.is_exit_unsealed() and host.fact("zone_tainted_hall_study") == false and north_door != null and north_door.is_open(),
		"G2 2+1=3 P-03 swap + U-02 re-wrap unseals barrier & keeps StudyNorthExit open for escape!")

	s.queue_free()
	await physics_frame

func _test_g3_vault() -> void:
	print("\n── 3. Gauntlet I-01 × C-03 × S-07 (Deregistered Notary Vault) ──")
	var s := (load(G3_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv = s.get_node("Level")
	var host: WorldRuleHost = lv.world_rules
	var id_r = host.system("I-01")
	var pl_r = host.system("C-03")
	var bnd_r := host.system("S-07") as BoundaryRule
	host.set_physics_process(false)
	for r in [id_r, pl_r, bnd_r]:
		if r != null and r.get("sounds") != null:
			r.set("sounds", false)
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "G3 manifest audit passes")
	check(host.awake_ids().size() == 3 and host.awake_ids().has("I-01") and host.awake_ids().has("C-03") and host.awake_ids().has("S-07"),
		"G3 wakes exactly 3 concurrent rules: I-01, C-03, S-07")
	check(host.audit().is_empty(), "G3 combined 3-rule audit passes with zero warnings: %s" % ", ".join(host.audit()))

	var exit_gate := s.get_node("Rooms/Vestibule/LivingExitGate") as PortalPort3D
	check(host.fact("identity_living") == true and not exit_gate.is_open(), "G3 starts living with LivingExitGate locked")

	# 1. Entering NO_LIVING_ENTRY hall while living violates & ejects!
	lv.player.global_position = Vector3(5.0, 0.0, 4.0)
	sim(host, 0.6)
	check(host.fact("plaque_violated_vault_plaque") == true and lv.player.global_position.z > 8.0,
		"G3 entering NO_LIVING_ENTRY hall while living triggers C-03 violation & ejects to foyer")

	# 2. Collide name at GuestLedger3D -> deregistered -> enter vault legally!
	lv._route_level_action("ledger_sign:vault_register:full", {})
	host.step(0.1)
	check(host.fact("identity_living") == false, "G3 signing deceased full name deregisters player (identity_living == false)")
	lv.player.global_position = Vector3(5.0, 0.0, 4.0)
	sim(host, 0.8)
	check(host.fact("plaque_loophole_ok_vault_plaque") == true and lv.player.global_position.z < 7.5,
		"G3 deregistered ghost legally stays inside NO_LIVING_ENTRY vault hall")

	# 3. Cut both S-07 copper busbars -> unlock VaultBulkLock (disabling KnockInteractable) -> take Notary Seal Stamp
	lv._route_level_action("bnd_toggle:vault_hall:west_bus", {})
	lv._route_level_action("bnd_toggle:vault_hall:east_bus", {})
	host.step(0.1)
	var bulk_knock := s.get_node_or_null("Rooms/VaultHall/VaultBulkLock/KnockInteractable") as AcademyInteractable
	check(host.fact("boundary_solved_vault_hall") == true and (bulk_knock == null or not bulk_knock.enabled),
		"G3 cutting both busbars solves S-07 vault_hall and disables overlapping BulkLock interactable")
	lv._route_level_action("g3_take_stamp", {})
	check(lv.seal_stamp_taken and not exit_gate.is_open(), "G3 stamp claimed; LivingExitGate still locked while ghost")

	# 4. Step to North Vestibule -> NotaryReissueDesk3D -> identity_living=true -> LivingExitGate opens!
	lv.player.global_position = Vector3(2.8, 0.0, -2.0)
	lv._route_level_action("notary_reissue:notary_desk", {})
	host.step(0.1)
	check(host.fact("identity_living") == true and exit_gate.is_open(),
		"G3 notary reissue restores living status and unlocks LivingExitGate!")

	s.queue_free()
	await physics_frame
