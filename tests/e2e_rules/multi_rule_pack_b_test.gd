extends SceneTree
## Pack B Three-Rule Concurrent Gauntlets End-to-End Test (headless):
##   1. gauntlet_corridor_m01_c02_b01.tscn   (M-01 × C-02 × B-01)
##   2. gauntlet_observatory_t03_m02_d02.tscn (T-03 × M-02 × D-02)
##   3. gauntlet_cryo_i02_p07_d04.tscn        (I-02 × P-07 × D-04)
## Verifies exact 3 concurrent rules per room, zero audit warnings, full multi-rule puzzle chains,
## failure/safety guards, and gauntlet clear states.
##   godot --headless --path . -s res://tests/e2e_rules/multi_rule_pack_b_test.gd

const SCENE_1 := "res://levels/sandbox_multi_rules_b/test_gauntlet_corridor_m01_c02_b01/test_gauntlet_corridor_m01_c02_b01.tscn"
const SCENE_2 := "res://levels/sandbox_multi_rules_b/test_gauntlet_observatory_t03_m02_d02/test_gauntlet_observatory_t03_m02_d02.tscn"
const SCENE_3 := "res://levels/sandbox_multi_rules_b/test_gauntlet_cryo_i02_p07_d04/test_gauntlet_cryo_i02_p07_d04.tscn"

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func open_level(path: String) -> Dictionary:
	var s := (load(path) as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	await wait(0.6)
	await physics_frame
	var lv := s.get_node("Level")
	var host: WorldRuleHost = lv.world_rules
	host.set_physics_process(false)
	return {"scene": s, "level": lv, "host": host}

func close_level(ctx: Dictionary) -> void:
	var s: Node = ctx.scene
	if is_instance_valid(s):
		s.queue_free()
	await process_frame
	await process_frame

func sim(host: WorldRuleHost, seconds: float, dt := 0.1) -> void:
	var steps := int(round(seconds / dt))
	for i in steps:
		host.step(dt)

func run() -> void:
	root.size = Vector2i(1280, 720)
	await _test_gauntlet_1()
	await _test_gauntlet_2()
	await _test_gauntlet_3()
	print("PACK_B_MULTI_RULE_SUMMARY %s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILED", failed])
	quit(1 if failed > 0 else 0)

# ── 1. M-01 × C-02 × B-01 希尔伯特紫雾长廊 ─────────────────────────────────────

func _test_gauntlet_1() -> void:
	print("--- Gauntlet 1: M-01 x C-02 x B-01 ---")
	var ctx := await open_level(SCENE_1)
	var s: Node3D = ctx.scene
	var lv = ctx.level
	var host: WorldRuleHost = ctx.host
	var awake := host.awake_ids()
	check(awake.size() == 3 and awake.has("M-01") and awake.has("C-02") and awake.has("B-01"),
		"G1: exactly 3 concurrent rules awake (M-01, C-02, B-01): %s" % ", ".join(awake))
	check(host.audit().is_empty(), "G1: host audit clean (%s)" % ", ".join(host.audit()))
	var g1_corr := s.get_node("Rooms/HilbertMistCorridor/MistHallCorridor") as Node3D
	check(Vector2(g1_corr.global_position.x - 4.0, g1_corr.global_position.z - 3.0).length() >= 2.0,
		"G1: Copper Rail console sits well clear of west door & C-02 wainscot lane")
	var g1_exit_it := s.get_node("Rooms/HilbertMistCorridor/MainExitTrigger/Interactable")
	check(g1_exit_it.anchor_offset.y >= 1.1 and g1_exit_it.dist_activatable >= 2.5,
		"G1: exit pedestal interactable raised to eye/chest height with dist_activatable >= 2.5")
	var g1_lbl := s.get_node("Rooms/HilbertMistCorridor/PlaqueTitle/Label") as Label3D
	check(not g1_lbl.shaded and g1_lbl.position.z >= 0.05 and g1_lbl.font != null,
		"G1: wall plaque Label3D unshaded, offset in front of board, with CJK font")

	var r1_door := s.get_node("Rooms/HilbertMistCorridor/SecretRoom1Door") as FactSwitch3D
	var exit_gate := s.get_node("Rooms/HilbertMistCorridor/MainExitGate") as FactSwitch3D
	host.step(0.1)
	check(r1_door.current_name() == "Wall" and host.fact("chain_bridged_mist_rail") == false
		and exit_gate.current_name() == "Unlocked", "G1: initial state — Room 1 closed, wainscot gap open, exit unlocked")

	# Step 1: Shift doorplates forward -> opens Room 1, bridges C-02 gap, pushes B-01 into liquidation
	lv._route_level_action("hilbert_shift:mist_hall:forward", {})
	host.step(0.1)
	check(host.fact("hilbert_room1_open_mist_hall") == true and r1_door.current_name() == "OpenDoor",
		"G1: M-01 shift opens Secret Room 1")
	check(host.fact("chain_bridged_mist_rail") == true,
		"G1: M-01 shift bridges C-02 wainscot gap via bridge_expression")
	check(int(host.fact("debt_m01", 0)) == 4 and host.fact("balance_liquidation") == true
		and exit_gate.current_name() == "Locked",
		"G1: debt_m01=4 breaches B-01 redline (limit=4) and locks MainExitGate")

	# Step 2: Start C-02 at auspicious plaque, trace along bridged wainscot into Purple Mist Ward & take key
	lv.player.global_position = Vector3(4.8, 0.0, 1.0)
	lv._route_level_action("c02_start:mist_rail", {})
	host.step(0.1)
	check(host.fact("chain_active_mist_rail") == true, "G1: C-02 chain started at auspicious plaque")
	for pt in [Vector3(4.8, 0.0, 2.5), Vector3(3.2, 0.0, 2.5), Vector3(1.6, 0.0, 2.5), Vector3(1.6, 0.0, 4.4)]:
		lv.player.global_position = pt
		host.step(0.1)
	check(host.fact("ward_exempt_purple_ward") == true and host.fact("auspicious_chain_broken") == false,
		"G1: player safely enters Purple Mist Ward while holding bridged wainscot")
	lv._route_level_action("packb_take_ward_key", {})
	check(lv.has_ward_key == true, "G1: Ward Key acquired inside Purple Mist Ward")

	# Step 3: Retreat to corridor, revert M-01 doorplates -> clears debt_m01 & lifts B-01 liquidation
	lv.player.global_position = Vector3(6.8, 0.0, 3.0)
	host.step(0.1)
	lv._route_level_action("packb_m01_exit", {})
	check(lv.cleared == false, "G1: exit blocked while B-01 liquidation is still active")
	lv._route_level_action("hilbert_shift:mist_hall:revert", {})
	host.step(0.1)
	check(int(host.fact("debt_m01", -1)) == 0 and host.fact("balance_liquidation") == false
		and exit_gate.current_name() == "Unlocked",
		"G1: reverting M-01 zeroes debt_m01, clears B-01 liquidation, unlocks MainExitGate")
	lv._route_level_action("packb_m01_exit", {})
	check(lv.cleared == true, "G1: M-01 x C-02 x B-01 gauntlet cleared!")
	await close_level(ctx)

# ── 2. T-03 × M-02 × D-02 星象暗房巡检廊 ───────────────────────────────────────

func _test_gauntlet_2() -> void:
	print("--- Gauntlet 2: T-03 x M-02 x D-02 ---")
	var ctx := await open_level(SCENE_2)
	var s: Node3D = ctx.scene
	var lv = ctx.level
	var host: WorldRuleHost = ctx.host
	var awake := host.awake_ids()
	check(awake.size() == 3 and awake.has("T-03") and awake.has("M-02") and awake.has("D-02"),
		"G2: exactly 3 concurrent rules awake (T-03, M-02, D-02): %s" % ", ".join(awake))
	check(host.audit().is_empty(), "G2: host audit clean (%s)" % ", ".join(host.audit()))
	var g2_wall_it := s.get_node("Rooms/ObservatoryPatrolHall/CryptEscapeTargetWall/ExposeInteractable")
	var g2_anchor_y: float = g2_wall_it.global_position.y + g2_wall_it.anchor_offset.y
	check(g2_anchor_y >= 1.20 and g2_anchor_y <= 1.40 and g2_wall_it.dist_activatable >= 2.5,
		"G2: Photosensitive Target Wall anchor at eye/chest height (y=%.2fm)" % g2_anchor_y)
	var g2_exit_it := s.get_node("Rooms/ObservatoryPatrolHall/BasementEscapeTrigger/Interactable")
	check(g2_exit_it.anchor_offset.y >= 1.1 and g2_exit_it.dist_activatable >= 2.5,
		"G2: exit pedestal interactable raised with dist_activatable >= 2.5")

	var stairs := s.get_node("Rooms/ObservatoryPatrolHall/TidalStairsGate") as FactSwitch3D
	var esc_door := s.get_node("Rooms/ObservatoryPatrolHall/ExposedEscapeDoor") as FactSwitch3D
	host.step(0.1)
	check(stairs.current_name() == "Submerged" and esc_door.current_name() == "SolidWall",
		"G2: initial state — stairs submerged, basement dead-end solid")

	# Step 1: Align brass armillary (T-03) -> raises basement stone stairs
	lv._route_level_action("armillary_align:star_hall", {})
	host.step(0.1)
	check(host.fact("stars_aligned_star_hall") == true and stairs.current_name() == "StairsOpen",
		"G2: T-03 armillary alignment raises subterranean stone stairs")

	# Step 2: Deploy folding screen (D-02) as linear patrol charges -> snagged 10s
	lv.player.global_position = Vector3(8.8, 0.0, 4.0)
	lv._route_level_action("toggle_screen:corridor_screen", {})
	check(host.fact("screen_deployed_corridor_screen") == true, "G2: D-02 folding screen deployed")
	sim(host, 2.0)
	check(str(host.fact("linear_daemon_state_inspector_01", "")) == "SNAGGED_CORNER"
		and float(host.fact("linear_snag_left_inspector_01", 0.0)) > 5.0,
		"G2: D-02 linear patrol daemon snagged at screen corner (state=%s left=%.1fs)" % [
			str(host.fact("linear_daemon_state_inspector_01", "")),
			float(host.fact("linear_snag_left_inspector_01", 0.0)),
		])

	# Step 3: Capture master door onto dry plate & double-expose basement target wall (M-02)
	lv._route_level_action("capture_plate:master_door", {})
	host.step(0.1)
	check(host.fact("dry_plate_loaded") == true and str(host.fact("dry_plate_kind", "")) == "door",
		"G2: M-02 dry plate captured door archetype")
	lv.player.global_position = Vector3(14.8, 0.0, 4.0)
	lv._route_level_action("expose_plate:crypt_escape_wall", {})
	host.step(0.1)
	check(host.fact("plate_wall_open_crypt_escape_wall") == true and esc_door.current_name() == "ExposedDoor"
		and float(host.fact("plate_decay_left_crypt_escape_wall", 0.0)) > 10.0,
		"G2: M-02 double exposure opened 15s doorway at basement dead-end")
	lv._route_level_action("packb_t03_exit", {})
	check(lv.cleared == true, "G2: T-03 x M-02 x D-02 gauntlet cleared!")
	await close_level(ctx)

# ── 3. I-02 × P-07 × D-04 电报过冷封锁室 ───────────────────────────────────────

func _test_gauntlet_3() -> void:
	print("--- Gauntlet 3: I-02 x P-07 x D-04 ---")
	var ctx := await open_level(SCENE_3)
	var s: Node3D = ctx.scene
	var lv = ctx.level
	var host: WorldRuleHost = ctx.host
	var awake := host.awake_ids()
	check(awake.size() == 3 and awake.has("I-02") and awake.has("P-07") and awake.has("D-04"),
		"G3: exactly 3 concurrent rules awake (I-02, P-07, D-04): %s" % ", ".join(awake))
	check(host.audit().is_empty(), "G3: host audit clean (%s)" % ", ".join(host.audit()))

	var bridge_sw := s.get_node("Rooms/CryoTelegraphLockdown/ToxicPoolIceBridge") as FactSwitch3D
	var sluice_gate := s.get_node("Rooms/CryoTelegraphLockdown/MainSluiceGate") as FactSwitch3D
	host.step(0.1)
	check(bridge_sw.current_name() == "ToxicPool" and sluice_gate.current_name() == "Locked",
		"G3: initial state — toxic pool liquid, main sluice locked")
	var g3_scatter := s.get_node_or_null("Rooms/CryoTelegraphLockdown/ScatterCoinsSpot/Interactable")
	check(g3_scatter != null and str(g3_scatter.action_id) == "throw_scatter",
		"G3: explicit ScatterCoinsSpot [E] interactable present inside cryo chamber")
	# Anti-bypass: attempting Remote Nucleation Toss before stalling D-04 must be rejected!
	lv._route_level_action("nucleate_zone:cryo_chamber", {})
	host.step(0.1)
	check(host.fact("supercooled_frozen_cryo_chamber") == false and host.fact("daemon_frozen_cryo_counter") == false,
		"G3: premature Remote Nucleation Toss blocked until D-04 is stalled by scattered coins")

	# Step 1: Pick up copper coins & scatter in -12°C cryo chamber to stall counting daemon (D-04)
	lv._route_level_action("pickup_scatter:copper_bowl", {})
	host.step(0.1)
	check(int(host.fact("scatter_charges", 0)) >= 3, "G3: D-04 copper coins picked up")
	# Creep slowly into -12°C cryo chamber while holding breath so P-07 does not prematurely flash-freeze
	lv._route_level_action("breath_hold_toggle", {})
	for step_i in range(42):
		lv.player.global_position = Vector3(2.0 + float(step_i + 1) * 0.1, 0.0, 4.0)
		host.step(0.1)
	check(host.fact("supercooled_frozen_cryo_chamber") == false, "G3: creeping with breath held keeps supercooled chamber unfrozen")
	lv._route_level_action("throw_scatter", {})
	sim(host, 1.8)
	check(host.fact("counting_daemon_stalled") == true
		and str(host.fact("daemon_state_cryo_counter", "")) == "COUNTING",
		"G3: D-04 counting daemon stalled counting scattered coins (state=%s)" % str(host.fact("daemon_state_cryo_counter", "")))

	# Step 2: Creep back outside cryo chamber & remotely nucleate flash freeze (P-07)
	for step_i in range(37):
		lv.player.global_position = Vector3(6.2 - float(step_i + 1) * 0.1, 0.0, 4.0)
		host.step(0.1)
	lv._route_level_action("breath_hold_toggle", {})
	lv._route_level_action("nucleate_zone:cryo_chamber", {})
	host.step(0.1)
	check(host.fact("supercooled_frozen_cryo_chamber") == true and bridge_sw.current_name() == "IceBridge",
		"G3: P-07 nucleation froze chamber and turned ToxicPool into IceBridge")
	check(host.fact("daemon_frozen_cryo_counter") == true,
		"G3: D-04 counting daemon frozen into ice statue inside cryo_chamber")

	# Step 3: Test hijacked line blank-dots emergency abort + copy raw syllables on sluice desk (I-02)
	lv.player.global_position = Vector3(14.0, 0.0, 4.0)
	lv._route_level_action("telegraph_send:hijack_line:raw", {})
	host.step(0.1)
	check(host.fact("telegram_blank_dots") == true, "G3: I-02 hijacked exchange emits blank dots")
	lv._route_level_action("telegraph_abort:hijack_line", {})
	host.step(0.1)
	check(host.fact("exchange_compromised_hijack_line") == true and host.fact("grid_overload_cryo_wing") == false,
		"G3: I-02 emergency cut-off aborted hijacked exchange without grid overload")

	lv._route_level_action("telegraph_send:sluice_desk:raw", {})
	host.step(0.1)
	check(host.fact("tg_cmd_sluice_open") == true and sluice_gate.current_name() == "Open",
		"G3: I-02 raw syllables opened MainSluiceGate")
	lv._route_level_action("packb_i02_exit", {})
	check(lv.cleared == true, "G3: I-02 x P-07 x D-04 gauntlet cleared!")
	await close_level(ctx)
