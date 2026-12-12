extends SceneTree
## Headless verification suite for FoldingLadderProp:
##   1. 1900s walnut/brass/rubber geometry & whitebox_preserve metadata
##   2. Carryable two-handed inventory contract & carried physics toggle
##   3. Three-state collision shape & layer switching (FOLDED / DEPLOYED_CLIMB / DEPLOYED_BRIDGE)
##   4. Wall raycast auto-snap (72 deg) vs gap/chasm auto-bridge detection
##   5. Climbing interaction API (begin_climb / step_climb / get_top_dismount_pos)
##   6. Rapid mid-tween state transitions (0.35s animation race-condition guard)
##
## Run headless:
##   godot --headless --path . --script res://interactables/props/folding_ladder/test_folding_ladder.gd

const FoldingLadderScript := preload("res://interactables/props/folding_ladder/FoldingLadder.gd")

var _failures: Array[String] = []
var _checks: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _assert_true(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append("FAIL: %s" % msg)
		push_error("[test_folding_ladder] FAIL: %s" % msg)


func _assert_near(a: float, b: float, eps: float, msg: String) -> void:
	_assert_true(absf(a - b) <= eps, "%s (got %.4f, expected %.4f +/- %.4f)" % [msg, a, b, eps])


func _make_static_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1 # World
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


func _run_all() -> void:
	var world_root := Node3D.new()
	world_root.name = "FoldingLadderTestWorld"
	root.add_child(world_root)

	# Zone A (x = 0): Floor + Vertical Wall at z = -1.60 for CLIMB auto-snap
	_make_static_box(world_root, "ZoneA_Floor", Vector3(6.0, 0.2, 6.0), Vector3(0.0, -0.1, 0.0))
	_make_static_box(world_root, "ZoneA_Wall", Vector3(6.0, 4.0, 0.3), Vector3(0.0, 2.0, -1.75))

	# Zone B (x = 12): Near floor + 2.0m chasm + Far floor (no wall) for BRIDGE auto-deploy
	_make_static_box(world_root, "ZoneB_NearFloor", Vector3(4.0, 0.2, 2.4), Vector3(12.0, -0.1, 1.0))
	_make_static_box(world_root, "ZoneB_FarFloor", Vector3(4.0, 0.2, 2.4), Vector3(12.0, -0.1, -3.4))

	# Zone C (x = 24): Floor + low solid block directly blocking bridge middle (below wall ray height 0.85m)
	_make_static_box(world_root, "ZoneC_Floor", Vector3(6.0, 0.2, 8.0), Vector3(24.0, -0.1, -1.0))
	_make_static_box(world_root, "ZoneC_Blocker", Vector3(1.2, 0.5, 1.2), Vector3(24.0, 0.25, -1.2))

	# Zone D (x = 36): Floor + low curb right at far tip (z = -2.50) so small backward backoff clears it
	_make_static_box(world_root, "ZoneD_Floor", Vector3(6.0, 0.2, 8.0), Vector3(36.0, -0.1, -1.0))
	_make_static_box(world_root, "ZoneD_FarCurb", Vector3(1.2, 0.6, 0.24), Vector3(36.0, 0.3, -2.50))

	# Zone E (x = 48): Near floor at y=0, Far ledge at y=1.35 (> 18 deg uphill) -> bridge slope protection
	_make_static_box(world_root, "ZoneE_NearFloor", Vector3(4.0, 0.2, 2.4), Vector3(48.0, -0.1, 1.0))
	_make_static_box(world_root, "ZoneE_SteepFar", Vector3(4.0, 0.2, 2.4), Vector3(48.0, 1.25, -3.0))

	var ladder := FoldingLadderScript.new()
	ladder.name = "TestFoldingLadder"
	world_root.add_child(ladder)

	# Wait 2 physics frames so PhysicsServer3D registers all StaticBody3D colliders
	await physics_frame
	await physics_frame

	# ------------------------------------------------------------------
	# 1. Geometry, Visual Hierarchy & whitebox_preserve Metadata
	# ------------------------------------------------------------------
	_assert_true(ladder.get_ladder_state() == FoldingLadderScript.LadderState.FOLDED, "Initial state should be FOLDED")
	_assert_near(ladder.get_folded_length(), 1.35, 0.01, "Folded length ~1.35m")
	_assert_near(ladder.get_deployed_length(), 2.65, 0.01, "Deployed length ~2.65m")
	_assert_near(ladder.get_ladder_width(), 0.46, 0.01, "Ladder width ~0.46m")
	_assert_near(ladder.climb_tilt_deg, 72.0, 0.01, "Default climb lean angle 72 deg")

	var mesh_count := 0
	var rung_count := 0
	var grip_count := 0
	var foot_count := 0
	var hinge_count := 0
	var all_preserved := true
	var stack: Array[Node] = [ladder]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			mesh_count += 1
			if not bool(cur.get_meta(&"whitebox_preserve", false)):
				all_preserved = false
			var nm := String(cur.name)
			if nm.begins_with("RungGrip_"):
				grip_count += 1
			elif nm.begins_with("Rung_"):
				rung_count += 1
			elif nm.begins_with("RubberFoot_"):
				foot_count += 1
			elif nm.begins_with("HingeKnuckle_"):
				hinge_count += 1
		for ch in cur.get_children():
			stack.append(ch)
	_assert_true(mesh_count >= 26, "Should build full 1900s procedural mesh set (got %d)" % mesh_count)
	_assert_true(rung_count == 8, "Should have exactly 8 wooden rungs (got %d)" % rung_count)
	_assert_true(grip_count == 8, "Should have exactly 8 anti-slip rung grips (got %d)" % grip_count)
	_assert_true(foot_count == 2, "Should have 2 bottom rubber anti-slip feet (got %d)" % foot_count)
	_assert_true(hinge_count == 2, "Should have 2 brass hinge knuckles (got %d)" % hinge_count)
	_assert_true(all_preserved, "All MeshInstance3D nodes must have whitebox_preserve meta")

	# ------------------------------------------------------------------
	# 2. Carryable & Two-Handed Inventory Contract
	# ------------------------------------------------------------------
	_assert_true(ladder.is_carryable(), "FOLDED ladder must be carryable")
	var item: Dictionary = ladder.make_inventory_item()
	_assert_true(not item.is_empty(), "make_inventory_item() must return non-empty dict in FOLDED")
	_assert_true(str(item.get("grip_mode", "")) == "two_handed", "grip_mode must be two_handed")
	_assert_true(bool(item.get("requires_both_hands_empty", false)), "requires_both_hands_empty must be true")

	var col_folded := ladder.get_node("FoldedCollision") as CollisionShape3D
	var col_climb := ladder.get_node("ClimbCollision") as CollisionShape3D
	var col_bridge := ladder.get_node("BridgeCollision") as CollisionShape3D
	var col_ramp_start := ladder.get_node("BridgeRampStart") as CollisionShape3D
	var col_ramp_end := ladder.get_node("BridgeRampEnd") as CollisionShape3D

	ladder.set_carried_state(true)
	_assert_true(ladder.is_carried(), "is_carried() must be true after set_carried_state(true)")
	_assert_true(ladder.freeze, "Carried ladder must be frozen")
	_assert_true(ladder.collision_layer == 0 and ladder.collision_mask == 0, "Carried ladder must clear collision layers")
	_assert_true(col_folded.disabled and col_climb.disabled and col_bridge.disabled and col_ramp_start.disabled and col_ramp_end.disabled, "All colliders disabled while carried")

	ladder.set_carried_state(false)
	_assert_true(not ladder.is_carried(), "is_carried() must be false after release")
	_assert_true(not ladder.freeze, "Released FOLDED ladder must be dynamic")
	_assert_true(ladder.collision_layer == 4 and ladder.collision_mask == 5, "FOLDED ladder layer=4 mask=5")
	_assert_true(not col_folded.disabled and col_climb.disabled and col_bridge.disabled and col_ramp_start.disabled and col_ramp_end.disabled, "Only FoldedCollision active in FOLDED")

	# ------------------------------------------------------------------
	# 3. Wall Detection -> Auto-Snap DEPLOYED_CLIMB
	# ------------------------------------------------------------------
	var wall_res: Dictionary = ladder.deploy_smart(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), true)
	var wall_ctx: Dictionary = wall_res.get("context", {})
	_assert_true(bool(wall_ctx.get("has_wall", false)), "Zone A raycast should detect vertical wall")
	_assert_true(ladder.get_ladder_state() == FoldingLadderScript.LadderState.DEPLOYED_CLIMB, "Facing wall must auto-deploy DEPLOYED_CLIMB")
	_assert_true(not ladder.is_carryable(), "Deployed climb ladder must not be directly carryable")
	_assert_true(ladder.freeze, "DEPLOYED_CLIMB must be frozen")
	_assert_true(ladder.collision_layer == 4, "DEPLOYED_CLIMB layer=4 (Props)")
	_assert_true(col_folded.disabled and (not col_climb.disabled) and col_bridge.disabled, "Only ClimbCollision active in DEPLOYED_CLIMB")
	var expected_base_z := -1.60 + ladder.get_climb_base_standoff() + FoldingLadderScript.RAIL_DEPTH_Z * 0.5
	_assert_near(ladder.global_position.z, expected_base_z, 0.05, "Climb base snapped at ~72 deg standoff from wall")

	# ------------------------------------------------------------------
	# 4. Climbing Interaction API
	# ------------------------------------------------------------------
	var dummy_player := Node3D.new()
	dummy_player.name = "DummyPlayer"
	dummy_player.position = ladder.get_bottom_dismount_pos()
	world_root.add_child(dummy_player)

	var stepped_rungs: Array[int] = []
	var stepped_dirs: Array[bool] = []
	ladder.rung_stepped.connect(func(r_idx: int, up: bool) -> void:
		stepped_rungs.append(r_idx)
		stepped_dirs.append(up)
	)

	var climb_start: Dictionary = ladder.begin_climb(dummy_player)
	_assert_true(bool(climb_start.get("ok", false)), "begin_climb() should succeed in DEPLOYED_CLIMB")
	_assert_true(ladder.is_climbing(), "is_climbing() should be true")
	_assert_true(ladder.get_current_rung_index() >= 0, "get_current_rung_index() should be valid while climbing")
	var start_y: float = (climb_start["position"] as Vector3).y

	var step1: Dictionary = ladder.step_climb(1.0, 0.5)
	_assert_true(bool(step1.get("ok", false)), "step_climb() upward should succeed")
	_assert_true((step1["position"] as Vector3).y > start_y + 0.4, "Climbing up should raise player Y")

	var reached_top := false
	var last_step: Dictionary = {}
	for _i in range(10):
		last_step = ladder.step_climb(1.0, 0.35)
		if bool(last_step.get("reached_top", false)):
			reached_top = true
			break
	_assert_true(reached_top, "Sustained upward step_climb() should reach top")
	_assert_true(not ladder.is_climbing(), "Reaching top should automatically end_climb()")
	_assert_true(ladder.get_current_rung_index() == -1, "get_current_rung_index() must be -1 after climb ends")
	_assert_true(stepped_rungs.size() >= 3, "Climbing full ladder should emit rung_stepped multiple times (got %d)" % stepped_rungs.size())
	_assert_true(not stepped_dirs.is_empty() and stepped_dirs[0] == true, "Upward climb must emit climbing_up=true")
	var dismount: Vector3 = ladder.get_top_dismount_pos()
	_assert_true(dismount.y > 2.50, "Top dismount Y should clear ~2.52m second-floor ledge (got %.2f)" % dismount.y)

	# Round 3: Wall normal validation (reject floor/steep slope) & steep uphill bridge protection
	_assert_true(not ladder.is_valid_wall_normal(Vector3.UP), "Floor normal (0,1,0) must fail is_valid_wall_normal")
	var bad_climb: Dictionary = ladder.deploy_climb(Vector3.ZERO, Vector3(0.0, 0.8, 0.6), true)
	_assert_true(not bool(bad_climb.get("ok", true)) and str(bad_climb.get("reason", "")) == "invalid_wall_normal",
		"deploy_climb() must reject steep slanted wall normal")
	var steep_bridge: Dictionary = ladder.deploy_bridge(Vector3(48.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), true)
	_assert_true(not bool(steep_bridge.get("ok", true)) and str(steep_bridge.get("reason", "")) == "bridge_slope_too_steep",
		"deploy_bridge() must reject >18 deg uphill terrain to prevent ground clipping")

	# ------------------------------------------------------------------
	# 5. Gap/Chasm Detection -> Auto-Deploy DEPLOYED_BRIDGE (Continuous BoxShape)
	# ------------------------------------------------------------------
	var gap_res: Dictionary = ladder.deploy_smart(Vector3(12.0, 0.0, 0.2), Vector3(0.0, 0.0, -1.0), true)
	var gap_ctx: Dictionary = gap_res.get("context", {})
	_assert_true(not bool(gap_ctx.get("has_wall", true)), "Zone B should report no wall ahead")
	_assert_true(bool(gap_ctx.get("has_gap", false)), "Zone B should detect chasm/gap ahead")
	_assert_true(ladder.get_ladder_state() == FoldingLadderScript.LadderState.DEPLOYED_BRIDGE, "Facing gap must auto-deploy DEPLOYED_BRIDGE")
	_assert_true(ladder.freeze, "DEPLOYED_BRIDGE must be frozen")
	_assert_true(ladder.collision_layer == 5, "DEPLOYED_BRIDGE layer=5 (World|Props for player + 40x40/80x80 balls)")
	_assert_true(col_folded.disabled and col_climb.disabled and (not col_bridge.disabled), "Only BridgeCollision active in DEPLOYED_BRIDGE")
	_assert_true((not col_ramp_start.disabled) and (not col_ramp_end.disabled), "BridgeRampStart and BridgeRampEnd must be enabled in DEPLOYED_BRIDGE")
	_assert_near(col_ramp_start.rotation.x, deg_to_rad(15.0), 0.005, "BridgeRampStart tilt = +15 deg")
	_assert_near(col_ramp_end.rotation.x, -deg_to_rad(15.0), 0.005, "BridgeRampEnd tilt = -15 deg")
	var bridge_box := col_bridge.shape as BoxShape3D
	_assert_true(bridge_box != null, "BridgeCollision must use BoxShape3D")
	if bridge_box != null:
		_assert_near(bridge_box.size.x, 0.46, 0.005, "Bridge collider width = 0.46m")
		_assert_near(bridge_box.size.z, 2.65, 0.005, "Bridge collider continuous length = 2.65m")
		_assert_near(bridge_box.size.y, FoldingLadderScript.RAIL_DEPTH_Z, 0.005, "Bridge collider thickness flush with rail depth")

	# Round 4: Bridge navigation endpoints query
	var endpoints: Dictionary = ladder.get_bridge_endpoints()
	_assert_true(bool(endpoints.get("valid", false)), "get_bridge_endpoints().valid must be true in DEPLOYED_BRIDGE")
	var ep_span := ((endpoints["end"] as Vector3) - (endpoints["start"] as Vector3)).length()
	_assert_near(ep_span, 2.65, 0.01, "Bridge endpoint span length must match 2.65m")

	# ------------------------------------------------------------------
	# 5b. Pre-Deployment Clearance Check (can_deploy_at) & Safe Backoff
	# ------------------------------------------------------------------
	var clear_bridge_xf := Transform3D(Basis.IDENTITY, Vector3(12.0, 0.0, 0.0))
	_assert_true(ladder.can_deploy_at(FoldingLadderScript.LadderState.DEPLOYED_BRIDGE, clear_bridge_xf),
		"Zone B chasm should pass can_deploy_at(DEPLOYED_BRIDGE)")

	var blocked_bridge_xf := Transform3D(Basis.IDENTITY, Vector3(24.0, 0.0, 0.0))
	_assert_true(not ladder.can_deploy_at(FoldingLadderScript.LadderState.DEPLOYED_BRIDGE, blocked_bridge_xf),
		"Zone C pillar must fail can_deploy_at(DEPLOYED_BRIDGE)")
	var blocked_res: Dictionary = ladder.deploy_smart(Vector3(24.0, 0.0, 0.2), Vector3(0.0, 0.0, -1.0), true, [], true)
	_assert_true(not bool(blocked_res.get("ok", true)) and str(blocked_res.get("reason", "")) == "obstructed",
		"deploy_smart() must refuse obstructed Zone C when check_clearance=true")

	var backoff_res: Dictionary = ladder.deploy_smart(Vector3(36.0, 0.0, 0.2), Vector3(0.0, 0.0, -1.0), true, [], true)
	_assert_true(bool(backoff_res.get("ok", false)) and bool(backoff_res.get("clearance_ok", false)),
		"deploy_smart() on Zone D should succeed via safe backoff")
	_assert_true(float(backoff_res.get("backoff_distance", 0.0)) > 0.05,
		"Zone D deployment should report positive backoff_distance (got %.3f)" % float(backoff_res.get("backoff_distance", 0.0)))

	# ------------------------------------------------------------------
	# 6. One-Click Stow & Animation Tween Race-Condition Guard (0.35s)
	# ------------------------------------------------------------------
	var finished_states: Array[int] = []
	ladder.state_transition_finished.connect(func(st: int) -> void:
		finished_states.append(st)
	)

	# Fire rapid conflicting state transitions while 0.35s tween is in flight
	ladder.set_ladder_state(FoldingLadderScript.LadderState.DEPLOYED_CLIMB, false)
	_assert_true(ladder.is_transitioning(), "Non-instant transition must set is_transitioning()")
	await process_frame
	ladder.set_ladder_state(FoldingLadderScript.LadderState.DEPLOYED_BRIDGE, false)
	await process_frame
	var stow_res: Dictionary = ladder.stow_and_fold(false)
	_assert_true(bool(stow_res.get("ok", false)), "stow_and_fold() must succeed from DEPLOYED_BRIDGE")

	# Wait for 0.35s tween + margin to settle
	await create_timer(0.45).timeout

	_assert_true(ladder.get_ladder_state() == FoldingLadderScript.LadderState.FOLDED, "Final state after rapid transitions must be FOLDED")
	_assert_true(not ladder.is_transitioning(), "is_transitioning() must be false after tween completes")
	_assert_true(ladder.is_carryable(), "Stowed ladder must be immediately carryable")
	_assert_true(not col_folded.disabled and col_climb.disabled and col_bridge.disabled, "Only FoldedCollision active after stow")
	_assert_true(finished_states.size() == 1 and finished_states[0] == FoldingLadderScript.LadderState.FOLDED,
		"Killed tweens must not emit stale state_transition_finished (got %s)" % str(finished_states))
	var hinge_node := ladder.get_node("LadderVisuals/FramePivot/HingePivot") as Node3D
	_assert_near(hinge_node.rotation.x, PI, 0.02, "HingePivot rotation.x must settle at PI (folded 180 deg)")

	# ------------------------------------------------------------------
	# 7. Wave 2 (Rounds 6-8): Cross-Prop Protocol, Telemetry, Diegetic Hint & Ergonomics
	# ------------------------------------------------------------------
	_assert_true(ladder.get_prop_kind() == &"folding_ladder", "get_prop_kind() must return &'folding_ladder'")
	_assert_near(ladder.get_bridge_clearance_width(), 0.46, 0.005, "get_bridge_clearance_width() must equal 0.46m")
	_assert_true(not ladder.is_passable_bridge(), "FOLDED ladder must not report is_passable_bridge()")

	# Impact in FOLDED -> wood_clatter telemetry; impact in DEPLOYED_BRIDGE -> brass_rattle telemetry
	ladder.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -4.0), ladder.global_position, 2.0)
	var tel_folded: Dictionary = ladder.get_interaction_telemetry()
	_assert_true(tel_folded["kind"] == &"folding_ladder" and tel_folded["audio"] == &"wood_clatter",
		"Folded impact must emit wood_clatter telemetry")
	_assert_true(float(tel_folded["haptic_impulse"]) > 0.05, "Folded impact must set positive haptic_impulse")

	ladder.deploy_bridge(Vector3(12.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), true)
	_assert_true(ladder.is_passable_bridge(), "DEPLOYED_BRIDGE must report is_passable_bridge() == true")
	ladder.on_thrown_prop_impact(null, null, Vector3(0.0, -3.0, 0.0), ladder.global_position, 4.0)
	var tel_bridge: Dictionary = ladder.get_interaction_telemetry()
	_assert_true(tel_bridge["audio"] == &"brass_rattle", "Deployed impact must emit brass_rattle telemetry")
	_assert_true(ladder.resolve_interact_action(false) == &"fold", "DEPLOYED_BRIDGE primary E must fold")

	# Diegetic readiness hint (brass latch pins retract on obstructed / align on ready)
	ladder.set_deploy_readiness_hint(false, FoldingLadderScript.LadderState.DEPLOYED_CLIMB)
	_assert_true(not bool(ladder.get_deploy_readiness_state()["ready"]), "Readiness hint should report false")
	var pin_r := ladder.get_node("LadderVisuals/FramePivot/LowerHalf/LatchPin_R") as MeshInstance3D
	_assert_true(pin_r != null and pin_r.position.x > FoldingLadderScript.LADDER_WIDTH * 0.5 + 0.018,
		"LatchPin_R must retract outward when deploy readiness is false")
	ladder.set_deploy_readiness_hint(true, FoldingLadderScript.LadderState.DEPLOYED_CLIMB)
	_assert_true(pin_r != null and pin_r.position.x < FoldingLadderScript.LADDER_WIDTH * 0.5 + 0.015,
		"LatchPin_R must lock flush when deploy readiness is true")

	# Input ergonomics & rider mount hooks in DEPLOYED_CLIMB
	ladder.deploy_climb(Vector3(0.0, 0.0, -0.75), Vector3(0.0, 0.0, 1.0), true)
	_assert_true(ladder.resolve_interact_action(false) == &"climb", "DEPLOYED_CLIMB plain E must climb, never fold")
	_assert_true(ladder.resolve_interact_action(true) == &"fold", "DEPLOYED_CLIMB secondary R folds when not climbing")
	var erg: Dictionary = ladder.get_input_ergonomics_contract()
	_assert_true(bool(erg.get("prevents_accidental_fold_on_climb", false)), "Ergonomics contract must guard climb vs fold")

	dummy_player.position = ladder.get_bottom_dismount_pos()
	ladder.begin_climb(dummy_player)
	_assert_true(ladder.resolve_interact_action(false) == &"dismount", "Plain E while climbing must dismount")
	_assert_true(ladder.resolve_interact_action(true) == &"blocked_while_climbing", "Secondary fold must be blocked while climbing")
	var blocked_toggle: Dictionary = ladder.toggle_deploy_mode(Vector3.ZERO, Vector3.FORWARD, true)
	_assert_true(not bool(blocked_toggle.get("ok", true)) and str(blocked_toggle.get("reason", "")) == "climbing_active",
		"toggle_deploy_mode must refuse switching while climbing")

	# Fast-climb (Shift + W) & mid-ladder Space jump-off
	var sprint_res: Dictionary = ladder.apply_rider_input(Vector2(0.0, 1.0), false, true, 0.35)
	_assert_true(bool(sprint_res.get("ok", false)) and not bool(sprint_res.get("dismounted", true)),
		"Shift+W apply_rider_input must fast-climb smoothly")
	var jump_res: Dictionary = ladder.apply_rider_input(Vector2.ZERO, true, false, 0.016)
	_assert_true(bool(jump_res.get("dismounted", false)) and jump_res.get("dismount_mode") == &"jump_off",
		"Mid-ladder Space must perform clean jump_off dismount")
	_assert_true((jump_res["jump_impulse"] as Vector3).y > 2.0, "Jump-off must provide upward impulse")
	_assert_true(not ladder.is_climbing(), "Jump-off must end_climb()")

	# Auto-top-mantle on Space near top & request_rider_dismount()
	dummy_player.position = ladder.get_climb_position_at(0.90)
	ladder.begin_climb(dummy_player)
	var mantle_pos: Vector3 = ladder.request_rider_dismount(dummy_player)
	_assert_true(mantle_pos.y > 2.50 and not ladder.is_climbing(),
		"request_rider_dismount near top must auto-mantle to top_dismount_pos")

	# ------------------------------------------------------------------
	# 8. Wave 3 (Round 9): Adversarial Stress & Corner-Case Hardening
	# ------------------------------------------------------------------
	# 8a. NAN / INF / extreme impact_velocity & negative/zero mass in on_thrown_prop_impact()
	ladder.fold(true)
	ladder.linear_velocity = Vector3.ZERO
	ladder.angular_velocity = Vector3.ZERO
	ladder.on_thrown_prop_impact(null, null, Vector3(NAN, 0.0, -5.0), ladder.global_position, 2.0)
	ladder.on_thrown_prop_impact(null, null, Vector3(INF, -INF, 0.0), Vector3(NAN, NAN, NAN), 2.0)
	ladder.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -5.0), ladder.global_position, -10.0)
	ladder.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -5.0), ladder.global_position, 0.0)
	ladder.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -5.0), ladder.global_position, NAN)
	_assert_true(ladder.linear_velocity.is_finite() and ladder.linear_velocity.length() < 0.001,
		"Invalid/NaN/Inf/non-positive-mass impacts must be safely ignored with zero velocity corruption")
	ladder.on_thrown_prop_impact(null, null, Vector3(1e9, 0.0, 0.0), ladder.global_position, 9999.0)
	_assert_true(ladder.linear_velocity.is_finite() and ladder.linear_velocity.length() < 50.0,
		"Extreme impact velocity/mass must be clamped to finite safe impulse")

	# 8b. Climber queue_free() mid-climb
	ladder.deploy_climb(Vector3(0.0, 0.0, -0.75), Vector3(0.0, 0.0, 1.0), true)
	var transient_climber := Node3D.new()
	transient_climber.position = ladder.get_bottom_dismount_pos()
	world_root.add_child(transient_climber)
	ladder.begin_climb(transient_climber)
	_assert_true(ladder.is_climbing(), "Transient climber should mount successfully")
	transient_climber.queue_free()
	await process_frame
	_assert_true(not ladder.is_climbing(), "is_climbing() must be false after climber queue_free()")
	var dead_step: Dictionary = ladder.apply_rider_input(Vector2(0.0, 1.0), false, false, 0.016)
	_assert_true(not bool(dead_step.get("ok", true)) and str(dead_step.get("reason", "")) == "no_active_climber",
		"apply_rider_input() must safely recover after climber queue_free()")
	var dead_dismount: Vector3 = ladder.request_rider_dismount(null)
	_assert_true(dead_dismount.is_finite(), "request_rider_dismount() must return finite fallback after climber freed")

	# 8c. delta <= 0, NAN/INF move_vec, and huge lag-spike clamping in apply_rider_input()
	dummy_player.position = ladder.get_bottom_dismount_pos()
	ladder.begin_climb(dummy_player)
	var p0: float = ladder.get_climb_progress()
	var zero_dt: Dictionary = ladder.apply_rider_input(Vector2(0.0, 1.0), false, false, 0.0)
	var neg_dt: Dictionary = ladder.apply_rider_input(Vector2(0.0, 1.0), false, false, -0.5)
	var nan_vec: Dictionary = ladder.apply_rider_input(Vector2(NAN, INF), false, true, 0.016)
	_assert_true(bool(zero_dt.get("ok", false)) and bool(neg_dt.get("ok", false)) and bool(nan_vec.get("ok", false)),
		"Zero/negative delta and NaN/Inf move_vec must not crash apply_rider_input()")
	_assert_near(ladder.get_climb_progress(), p0, 0.0001,
		"Zero/negative delta and invalid move_vec must not advance climb progress")
	var lag_res: Dictionary = ladder.apply_rider_input(Vector2(0.0, 1.0), false, false, 10.0)
	var max_expected_step := (FoldingLadderScript.MAX_CLIMB_DELTA * FoldingLadderScript.CLIMB_SPEED_MPS) / FoldingLadderScript.DEPLOYED_LENGTH + 0.002
	_assert_true(bool(lag_res.get("ok", false)) and not bool(lag_res.get("dismounted", true)),
		"10s lag spike must be clamped so player does not teleport off top of ladder")
	_assert_true((ladder.get_climb_progress() - p0) <= max_expected_step,
		"Lag-spike climb delta must be bounded by MAX_CLIMB_DELTA (advanced %.4f vs max %.4f)" % [ladder.get_climb_progress() - p0, max_expected_step])
	ladder.end_climb(false)

	# 8d. Rapid fold/unfold/deploy spam mid-tween (15 rapid transitions)
	for spam_i in range(15):
		match spam_i % 3:
			0:
				ladder.deploy_climb(Vector3(0.0, 0.0, -0.75), Vector3(0.0, 0.0, 1.0), false)
			1:
				ladder.deploy_bridge(Vector3(12.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), false)
			_:
				ladder.fold(false)
	await create_timer(0.45).timeout
	_assert_true(ladder.get_ladder_state() == FoldingLadderScript.LadderState.FOLDED,
		"Rapid 15x fold/unfold/deploy spam must settle cleanly on final state FOLDED")
	_assert_true(not ladder.is_transitioning(), "is_transitioning() must be false after spam settles")
	_assert_true(ladder.global_position.is_finite() and ladder.get_interaction_telemetry()["haptic_impulse"] >= 0.0,
		"Transform and telemetry must remain finite after rapid spam")

	# ------------------------------------------------------------------
	# Summary
	# ------------------------------------------------------------------
	if _failures.is_empty():
		print("[test_folding_ladder] ALL %d CHECKS PASSED!" % _checks)
		quit(0)
	else:
		print("[test_folding_ladder] %d / %d CHECKS FAILED:" % [_failures.size(), _checks])
		for f in _failures:
			print("  ", f)
		quit(1)
