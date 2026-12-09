extends SceneTree
## End-to-end headless tests for S-05 (TransitRule) and S-05 × S-06 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules_w2/test_transit_rule/test_transit_rule.tscn):
##      - Auto-wake of S-05 alone, manifest audit, WorldRuleHost.audit() clean
##      - Revolving door: dwell 2.6s -> Layer 1 (Mezzanine, pursuit_severed=true, key taken)
##      - Suspended immunity: while `set_suspended("menu", true)`, dwell timer & layer DO NOT advance!
##      - Resume & dwell to 5.6s -> Layer 2 (Displaced Wing, transit_displaced=true, debt_s05=1)
##      - Return door resets back to Layer 0
##      - Elevator mode: facing forward stays Layer 0; glancing back >=135 deg for 0.6s shifts to Layer 1!
##   2. TransitRule.audit() negative checks:
##      - First dwell threshold < 1.5s caught
##      - Non-monotonic dwell_thresholds caught
##      - Revolving door radius < 1.5m caught
##      - exit_switch_path without return_port_path caught
##   3. Synergy testbed (levels/sandbox_rules_w2/test_synergy_s05_s06/test_synergy_s05_s06.tscn):
##      - Both S-05 and S-06 wake cleanly, combined audit clean
##      - Orbit pillar -> phase_atrium == 1 (SecretVaultSwitch still Locked)
##      - Dwell 2.6s in NorthRevolvingDoor -> transit_layer == 1 -> SecretVaultSwitch opens SecretOpen!
##
##   godot --headless --path . -s res://tests/e2e/transit_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w2/test_transit_rule/test_transit_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w2/test_synergy_s05_s06/test_synergy_s05_s06.tscn"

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
	await _test_synergy_s05_s06()
	print("\ntransit_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. S-05 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as TransitRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("S-05") as TransitRule
	host.set_physics_process(false)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 6.2))
	host.eye_provider = func(): return _eye
	if rule != null:
		rule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["S-05"]) and host.dormant.has("S-02") and host.dormant.has("B-01"),
		"S-05 wakes alone; other 8 rules stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))

	var world_sw := s.get_node("Rooms/Hall/NorthWorldSwitch") as FactSwitch3D
	check(int(host.fact("transit_layer_revolving_door")) == 0 and world_sw.index == 0,
		"starts at Layer 0 (Normal Lobby)")

	# Step into revolving door (3.2, 0, 3.0) and dwell 2.7s -> Layer 1 Mezzanine!
	lv.player.global_position = Vector3(3.2, 0.0, 3.0)
	sim(host, 2.7)
	check(int(host.fact("transit_layer_revolving_door")) == 1
		and host.fact("in_transitional_space") == true
		and host.fact("pursuit_severed") == true
		and world_sw.index == 1,
		"dwelling 2.7s in revolving door ticks to Layer 1 Mezzanine and sets pursuit_severed")
	lv._route_level_action("s05_take_key", {})
	check(lv.mezzanine_key_taken, "hidden Mezzanine key collected on Layer 1")

	# Suspended immunity: pause host for 5.0s -> dwell & layer MUST NOT advance!
	var dwell_before := float(host.fact("transit_dwell_revolving_door"))
	host.set_suspended("test_menu", true)
	sim(host, 5.0)
	check(int(host.fact("transit_layer_revolving_door")) == 1 and is_equal_approx(float(host.fact("transit_dwell_revolving_door")), dwell_before),
		"suspended immunity: menu/F2 freeze stops dwell timer and layer drift completely")
	host.set_suspended("test_menu", false)

	# Resume dwelling 3.0s more (total ~5.7s >= 5.5s) -> Layer 2 Displaced Wing + debt_s05=1!
	sim(host, 3.0)
	check(int(host.fact("transit_layer_revolving_door")) == 2
		and host.fact("transit_displaced") == true
		and int(host.fact("debt_s05")) == 1
		and world_sw.index == 2,
		"dwelling past 5.5s falls into Layer 2 Displaced Wing with debt_s05=1")

	# Safe return resets cleanly to Layer 0
	lv._route_level_action("s05_return_lobby", {})
	host.step(0.05)
	check(int(host.fact("transit_layer_revolving_door")) == 0 and host.fact("transit_displaced") == false,
		"displaced return door resets cleanly to Layer 0")

	# Elevator mode: step into service_lift (7.6, 0, 3.0), face forward (North) -> stays Layer 0
	lv.player.global_position = Vector3(7.6, 0.0, 3.0)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(7.6, 1.6, 3.0))
	sim(host, 2.0)
	check(int(host.fact("transit_layer_service_lift")) == 0, "facing forward in elevator stays Layer 0")

	# Glance back South (180 deg >= 135 deg) for 0.7s -> ticks to Layer 1!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(7.6, 1.6, 3.0))
	sim(host, 0.7)
	check(int(host.fact("transit_layer_service_lift")) == 1,
		"glancing back >=135 deg for 0.6s in elevator advances layer to 1")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. S-05 Audit Negative Checks ──")
	var scope := Node3D.new()
	scope.name = "BadTransitScope"
	root.add_child(scope)

	var dummy_sw := FactSwitch3D.new()
	scope.add_child(dummy_sw)

	var tz := LiminalTransitZone3D.new()
	tz.transit_id = "bad_door"
	tz.mode = LiminalTransitZone3D.TransitMode.REVOLVING_DOOR
	tz.zone_radius = 1.0 # < 1.5m!
	tz.dwell_thresholds = PackedFloat32Array([0.8, 0.5]) # < 1.5s AND non-monotonic!
	scope.add_child(tz)
	tz.exit_switch_path = tz.get_path_to(dummy_sw) # no return_port_path!

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, ">= 1.5s"), "audit catches first dwell_threshold < 1.5s")
	check(has_issue(warns, "strictly increasing"), "audit catches non-monotonic dwell_thresholds")
	check(has_issue(warns, "zone_radius"), "audit catches revolving door radius < 1.5m")
	check(has_issue(warns, "return_port_path"), "audit catches exit_switch_path without return_port_path")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_s05_s06() -> void:
	print("\n── 3. S-05 × S-06 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyS05S06TestbedLevel
	var host := lv.world_rules
	var srule = host.system("S-06")
	var trule := host.system("S-05") as TransitRule
	host.set_physics_process(false)
	if srule != null:
		srule.sounds = false
	if trule != null:
		trule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("S-06") and host.awake_ids().has("S-05"), "synergy testbed wakes S-06 and S-05 together")
	check(host.audit().is_empty(), "synergy testbed combined audit (S-06 + S-05) passes: %s" % ", ".join(host.audit()))

	var vault_sw := s.get_node("Rooms/Atrium/SecretVaultSwitch") as FactSwitch3D
	check(vault_sw.index == 0, "SecretVaultSwitch starts Locked")

	# 1. Orbit central pillar across AtriumSpinCut at (7.8, 0, 6.0) from z=5.0 -> z=7.0
	lv.player.global_position = Vector3(7.5, 0.0, 5.0)
	srule.lose_track()
	host.step(0.1)
	lv.player.global_position = Vector3(7.5, 0.0, 6.0)
	host.step(0.1)
	lv.player.global_position = Vector3(7.5, 0.0, 7.0)
	host.step(0.1)
	check(int(host.fact("phase_atrium")) == 1 and vault_sw.index == 0,
		"after orbiting pillar (phase_atrium == 1), SecretVaultSwitch still Locked until revolving door Layer 1")

	# 2. Step into NorthRevolvingDoor (5.0, 0, 2.2) and dwell 2.7s -> Layer 1 -> SecretVaultSwitch opens!
	lv.player.global_position = Vector3(5.0, 0.0, 2.2)
	srule.lose_track()
	sim(host, 2.7)
	check(int(host.fact("transit_layer_north_revolving")) == 1 and vault_sw.index == 1 and vault_sw.current_name() == "SecretOpen",
		"dwelling 2.7s in NorthRevolvingDoor aligns Leaf 1 + Layer 1 and opens SecretOpen vault!")

	s.queue_free()
	await physics_frame
