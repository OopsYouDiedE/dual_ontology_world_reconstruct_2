extends SceneTree
## End-to-end headless tests for S-07 (BoundaryRule) and S-07 × S-02 synergy:
##   1. Single-mechanic testbed (levels/sandbox_rules_w2/test_boundary_rule/test_boundary_rule.tscn):
##      - Auto-wake of S-07 alone, manifest audit, WorldRuleHost.audit() clean
##      - West Hall (ALL_ZERO): knocking sealed coffer pulses busbars; toggling all 3 boundary nodes
##        drops boundary_active_circuit_hall 3 -> 0 and unlocks CentralBulkCoffer!
##      - East Hall (FLUX_SUM target=0): starting +1 + +1 = +2 -> cycling valve_a to -1 makes
##        (-1) + (+1) = 0 -> unlocks EastFluxLock!
##   2. BoundaryRule.audit() negative checks:
##      - BulkLock3D with no BoundaryNode3D in room caught
##      - BoundaryNode3D with interact_radius < 1.2m (pixel-hunting) caught
##      - FLUX_SUM with mathematically unreachable target_flux caught
##   3. Synergy testbed (levels/sandbox_rules_w2/test_synergy_s07_s02/test_synergy_s07_s02.tscn):
##      - Both S-02 and S-07 wake cleanly, combined audit clean
##      - Cutting South drain alone while North quantum breaker is Sealed keeps SanctumBulkLock locked
##      - Letting north_breaker drift to Cut, engaging SwitchLamp3D anchor (`anchored_north_breaker == true`),
##        and turning south keeps north_breaker Cut -> SanctumBulkLock unlocks cleanly!
##
##   godot --headless --path . -s res://tests/e2e/boundary_rule_testbed_test.gd

const SINGLE_SCENE := "res://levels/sandbox_rules_w2/test_boundary_rule/test_boundary_rule.tscn"
const SYNERGY_SCENE := "res://levels/sandbox_rules_w2/test_synergy_s07_s02/test_synergy_s07_s02.tscn"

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
	await _test_synergy_s07_s02()
	print("\nboundary_rule_testbed_test: %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(0 if failed == 0 else 1)

func _test_single_mechanic() -> void:
	print("\n── 1. S-07 Single-Mechanic Testbed ──")
	var s := (load(SINGLE_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as BoundaryRuleTestbedLevel
	var host := lv.world_rules
	var rule := host.system("S-07") as BoundaryRule
	host.set_physics_process(false)
	if rule != null:
		rule.sounds = false
	host.step(0.05)

	check(bool(lv.audit_report.get("ok", false)), "single testbed manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["S-07"]) and host.dormant.has("S-02") and host.dormant.has("B-01"),
		"S-07 wakes alone; other 9 rules stay dormant")
	check(host.audit().is_empty(), "single testbed WorldRuleHost.audit() passes with zero warnings: %s" % ", ".join(host.audit()))

	var bulk_w := s.get_node("Rooms/CircuitHall/CentralBulkCoffer") as BulkLock3D
	var bulk_e := s.get_node("Rooms/FluxHall/EastFluxLock") as BulkLock3D
	check(host.fact("bulk_locked") == true and int(host.fact("boundary_active_circuit_hall")) == 3 and bulk_w.index == 0,
		"West Hall starts locked with 3 active boundary circuits")

	# Knock coffer -> pulses busbars without unlocking
	lv._route_level_action("bnd_knock:circuit_hall", {})
	host.step(0.05)
	check(bulk_w.index == 0, "knocking locked coffer guides player via busbars while staying locked")

	# Cut all 3 West Hall boundary nodes -> CentralBulkCoffer unlocks!
	lv._route_level_action("bnd_toggle:circuit_hall:skirting_w", {})
	lv._route_level_action("bnd_toggle:circuit_hall:window_n", {})
	host.step(0.05)
	check(int(host.fact("boundary_active_circuit_hall")) == 1 and bulk_w.index == 0,
		"cutting 2 of 3 circuits leaves 1 active and coffer locked")
	lv._route_level_action("bnd_toggle:circuit_hall:drain_s", {})
	host.step(0.05)
	check(int(host.fact("boundary_active_circuit_hall")) == 0
		and host.fact("boundary_solved_circuit_hall") == true
		and bulk_w.index == 1,
		"cutting final boundary circuit unlocks CentralBulkCoffer (ALL_ZERO)")

	# East Hall (FLUX_SUM target=0): starts at +1 + +1 = +2 -> toggle valve_a twice (+1 -> 0 -> -1) -> (-1) + (+1) = 0!
	check(int(host.fact("boundary_flux_flux_hall")) == 2 and bulk_e.index == 0,
		"East Hall starts at flux +2 (locked)")
	lv._route_level_action("bnd_toggle:flux_hall:valve_a", {}) # 0 -> sum=1
	lv._route_level_action("bnd_toggle:flux_hall:valve_a", {}) # -1 -> sum=0!
	host.step(0.05)
	check(int(host.fact("boundary_flux_flux_hall")) == 0
		and host.fact("boundary_solved_flux_hall") == true
		and bulk_e.index == 1
		and host.fact("bulk_locked") == false,
		"balancing flux to 0 unlocks EastFluxLock (FLUX_SUM) and clears global bulk_locked")

	s.queue_free()
	await physics_frame

func _test_audit_negatives() -> void:
	print("\n── 2. S-07 Audit Negative Checks ──")
	var scope := Node3D.new()
	scope.name = "BadBoundaryScope"
	root.add_child(scope)

	# Room 1: BulkLock3D with NO BoundaryNode3D
	var b1 := BulkLock3D.new()
	b1.room_id = "empty_room"
	scope.add_child(b1)

	# Room 2: FLUX_SUM target=5 with single node states=[1, 0] (mathematically unreachable!) + small radius
	var b2 := BulkLock3D.new()
	b2.room_id = "unsolvable_room"
	b2.solve_mode = BulkLock3D.SolveMode.FLUX_SUM
	b2.target_flux = 5
	scope.add_child(b2)

	var bn := BoundaryNode3D.new()
	bn.room_id = "unsolvable_room"
	bn.node_id = "tiny_node"
	bn.states = PackedInt32Array([1, 0])
	bn.interact_radius = 0.6 # < 1.2m!
	scope.add_child(bn)

	var h := WorldRuleHost.new()
	root.add_child(h)
	h.attach(scope)
	h.set_physics_process(false)
	var warns := h.audit()
	check(has_issue(warns, "no BoundaryNode3D"), "audit catches BulkLock3D without BoundaryNode3D")
	check(has_issue(warns, "anti-pixel-hunting"), "audit catches BoundaryNode3D with interact_radius < 1.2m")
	check(has_issue(warns, "mathematically unreachable"), "audit catches mathematically unsolvable FLUX_SUM target")

	h.queue_free()
	scope.queue_free()
	await physics_frame

func _test_synergy_s07_s02() -> void:
	print("\n── 3. S-07 × S-02 Synergy Testbed ──")
	var s := (load(SYNERGY_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame

	var lv := s.get_node("Level") as SynergyS07S02TestbedLevel
	var host := lv.world_rules
	var qrule := host.system("S-02")
	var brule := host.system("S-07") as BoundaryRule
	host.set_physics_process(false)
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	host.eye_provider = func(): return _eye
	if qrule != null:
		qrule.director.eye_provider = func(): return _eye
		qrule.director.sounds = false
	if brule != null:
		brule.sounds = false
	sim(host, 0.3)

	check(bool(lv.audit_report.get("ok", false)), "synergy testbed manifest audit passes")
	check(host.awake_ids().has("S-02") and host.awake_ids().has("S-07"), "synergy testbed wakes S-02 and S-07 together")
	check(host.audit().is_empty(), "synergy testbed combined audit (S-02 + S-07) passes: %s" % ", ".join(host.audit()))

	var bulk := s.get_node("Rooms/Sanctum/SanctumBulkLock") as BulkLock3D
	check(int(host.fact("boundary_active_sanctum")) == 2 and bulk.index == 0,
		"Sanctum starts with 2 active boundaries (North quantum Sealed + South drain)")

	# Look SOUTH (away from north_breaker) -> north_breaker drifts to Cut!
	_eye = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, 1.0), Vector3.UP), Vector3(5.0, 1.6, 4.5))
	sim(host, 3.0)
	check(lv.director.sector("north_breaker").variant_name() == "Cut" and int(host.fact("boundary_active_sanctum")) == 1,
		"north_breaker drifts to Cut -> only South drain remains active (1)")

	# Anchor north_breaker in Cut via West SwitchLamp3D, then cut South drain!
	lv._route_level_action("obs_lamp:breaker_anchor_lamp", {})
	sim(host, 0.2)
	check(host.fact("anchored_north_breaker") == true, "SwitchLamp3D locks north_breaker in Cut state")
	lv._route_level_action("bnd_toggle:sanctum:drain_s", {})
	sim(host, 3.5)
	check(lv.director.sector("north_breaker").variant_name() == "Cut"
		and int(host.fact("boundary_active_sanctum")) == 0
		and host.fact("boundary_solved_sanctum") == true
		and bulk.index == 1,
		"anchored north Cut + toggled south drain unlocks SanctumBulkLock cleanly even with back turned!")

	s.queue_free()
	await physics_frame
