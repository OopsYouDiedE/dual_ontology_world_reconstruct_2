extends SceneTree
## Headless unit & integration test suite for Wave 6A-2 Unified Cross-Mechanism Game-Feel Foundation.
## Verifies SecondOrderDynamics, PhysicsCalculator heavy-prop math, MotionFeedbackController
## directional punch & horizon roll, ActionInputBuffer coyote grace, GameFeelFeedback facade,
## InteractionCues synthesis, ShoulderPlayer3D teleport_with_transition, and LaunchSurface feel hooks.

const SecondOrder := preload("res://framework/math/SecondOrderDynamics.gd")
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")
const Calc := preload("res://framework/physics/PhysicsCalculator.gd")
const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const Feedback := preload("res://framework/level/MotionFeedbackController.gd")
const InputBuf := preload("res://framework/level/ActionInputBuffer.gd")
const Cues := preload("res://framework/audio/InteractionCues.gd")
const PlayerScript := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const LaunchSurfaceScript := preload("res://interactables/LaunchSurface.gd")
const PropBaseScript := preload("res://interactables/InteractablePropBase.gd")

const TOL := 1e-4

var _failures: PackedStringArray = PackedStringArray()


class MockEcology extends Node:
	var calls: Array[Dictionary] = []

	func emit_sound(pos: Vector3, radius: float, intensity: float, source: Node = null) -> void:
		calls.append({
			"pos": pos,
			"radius": radius,
			"intensity": intensity,
			"source": source,
		})


class MockPlayer extends Node3D:
	var trauma_total: float = 0.0
	var fov_total: float = 0.0
	var punch_count: int = 0
	var last_punch_dir: Vector3 = Vector3.ZERO
	var last_punch_strength: float = 0.0
	var hitstop_count: int = 0
	var _buf: InputBuf = InputBuf.new(0.12)

	func add_camera_trauma(amount: float) -> void:
		trauma_total += amount

	func kick_fov(delta_deg: float) -> void:
		fov_total += delta_deg

	func punch_camera(world_dir: Vector3, strength: float = 0.03) -> void:
		punch_count += 1
		last_punch_dir = world_dir
		last_punch_strength = strength

	func trigger_hitstop(_duration: float) -> void:
		hitstop_count += 1

	func grant_coyote_grace(duration: float = -1.0) -> void:
		_buf.grant_coyote_grace(duration)

	func buffer_prop_action(action: StringName, window_sec: float = -1.0) -> void:
		_buf.buffer_action(action, 0.14 if window_sec < 0.0 else window_sec)

	func consume_prop_action(action: StringName) -> bool:
		return _buf.consume_action(action)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_second_order_dynamics()
	_test_physics_calculator_extensions()
	_test_motion_feedback_and_coyote()
	_test_interaction_cues_synthesis()
	_test_game_feel_feedback_facade()
	_test_squash_and_settle_springs()
	_test_player_and_launch_surface_integration()

	if _failures.is_empty():
		print("PASS game_feel_foundation_test (all checks passed)")
		quit(0)
	else:
		for msg in _failures:
			push_error("FAIL: " + msg)
		print("FAIL game_feel_foundation_test failures=", _failures.size())
		quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _check_near(actual: float, expected: float, tol: float, msg: String) -> void:
	if not is_finite(actual) or absf(actual - expected) > tol:
		_failures.append("%s (actual=%.6f, expected=%.6f, tol=%.6f)" % [msg, actual, expected, tol])


func _test_second_order_dynamics() -> void:
	# Scalar convergence at 60 Hz vs 120 Hz vs 30 Hz
	var s60 := SecondOrder.new(4.0, 1.0, 1.0, 0.0)
	var s120 := SecondOrder.new(4.0, 1.0, 1.0, 0.0)
	var s30 := SecondOrder.new(4.0, 1.0, 1.0, 0.0)
	for _i in 60:
		s60.step(1.0 / 60.0, 1.0)
	for _i in 120:
		s120.step(1.0 / 120.0, 1.0)
	for _i in 30:
		s30.step(1.0 / 30.0, 1.0)
	_check_near(s60.y, 1.0, 0.01, "SecondOrder scalar 60Hz converges to 1.0")
	_check_near(s120.y, 1.0, 0.01, "SecondOrder scalar 120Hz converges to 1.0")
	_check_near(s30.y, 1.0, 0.02, "SecondOrder scalar 30Hz converges to 1.0")
	_check(s60.is_settled(1.0, 0.01, 0.05), "SecondOrder scalar settles cleanly")

	# Underdamped overshoot
	var bouncy := SecondOrder.new(4.5, 0.25, 1.4, 0.0)
	var peak := 0.0
	for _i in 90:
		var v := bouncy.step(1.0 / 60.0, 1.0)
		peak = maxf(peak, v)
	_check(peak > 1.15, "Underdamped SecondOrder overshoots target (peak=%.3f)" % peak)

	# Large dt stability (no NaN / explosion)
	var extreme := SecondOrder.new(25.0, 0.15, 2.0, 0.0)
	for _i in 20:
		var val := extreme.step(0.5, 5.0)
		_check(is_finite(val) and absf(val) < 100.0, "SecondOrder remains finite under large dt")

	# Vector3 mode
	var vspring := SecondOrder.new(5.0, 0.85, 1.0, 0.0, Vector3.ZERO)
	var target_v := Vector3(2.0, -1.5, 3.0)
	for _i in 90:
		vspring.step_vec3(1.0 / 60.0, target_v)
	_check(vspring.y_v3.distance_to(target_v) < 0.02, "SecondOrder Vector3 converges cleanly")
	_check(vspring.is_settled_vec3(target_v, 0.02, 0.05), "SecondOrder Vector3 settles cleanly")


func _test_physics_calculator_extensions() -> void:
	# Stribeck friction curve
	var mu0 := Calc.compute_stribeck_friction_coeff(0.0, 0.60, 0.35, 0.22)
	var mu_mid := Calc.compute_stribeck_friction_coeff(0.22, 0.60, 0.35, 0.22)
	var mu_fast := Calc.compute_stribeck_friction_coeff(2.0, 0.60, 0.35, 0.22)
	_check_near(mu0, 0.60, TOL, "Stribeck at v=0 equals mu_static")
	_check(mu_mid < mu0 and mu_mid > mu_fast, "Stribeck decreases monotonically with speed")
	_check_near(mu_fast, 0.35, 0.001, "Stribeck at high speed approaches mu_kinetic")
	_check_near(
		Calc.compute_stribeck_resistance_n(0.0, 100.0, 0.60, 0.35, 0.22),
		60.0,
		TOL,
		"Stribeck resistance at v=0 equals N * mu_static"
	)

	# Barrel inertia
	var i_water := Calc.compute_barrel_inertia(40.0, 0.32, &"water")
	var i_solid := Calc.compute_barrel_inertia(40.0, 0.32, &"solid")
	var i_powder := Calc.compute_barrel_inertia(40.0, 0.32, &"powder")
	var i_empty := Calc.compute_barrel_inertia(40.0, 0.32, &"empty")
	_check_near(i_water, 0.38 * 40.0 * 0.32 * 0.32, TOL, "Barrel water inertia formula")
	_check_near(i_powder, 0.52 * 40.0 * 0.32 * 0.32, TOL, "Barrel powder inertia formula")
	_check_near(i_empty, 0.84 * 40.0 * 0.32 * 0.32, TOL, "Barrel empty inertia formula")
	_check(i_water < i_solid and i_solid < i_powder and i_powder < i_empty, "Barrel inertia ordering")

	# Slope force balance
	var flat := Calc.compute_slope_force_balance(50.0, 0.0, 0.05, 220.0)
	var uphill := Calc.compute_slope_force_balance(50.0, 0.25, 0.05, 220.0)
	var downhill := Calc.compute_slope_force_balance(50.0, -0.25, 0.05, 220.0)
	_check_near(float(flat["normal_n"]), 50.0 * Calc.DEFAULT_GRAVITY, 0.01, "Flat slope normal = m*g")
	_check(float(uphill["grav_along_n"]) > 0.0, "Uphill gravity resists push")
	_check(float(downhill["grav_along_n"]) < 0.0, "Downhill gravity assists push")
	_check(float(uphill["speed_mult"]) < float(flat["speed_mult"]), "Uphill lowers speed_mult")
	_check(float(downhill["speed_mult"]) > float(flat["speed_mult"]), "Downhill increases speed_mult")
	_check(bool(flat["can_climb"]) and bool(uphill["can_climb"]), "50kg wheeled cart climbs 14 deg ramp")


func _test_motion_feedback_and_coyote() -> void:
	var fb := Feedback.new(42)
	fb.trigger_punch(Vector3(0.0, 0.06, -0.02))
	fb.trigger_horizon_roll(0.08)
	fb.trigger_local_hitstop(0.04, 0.1)
	_check_near(Engine.time_scale, 1.0, TOL, "Local hitstop never mutates Engine.time_scale")
	_check(fb.punch_offset.length() > 0.01, "Directional punch activates immediately")
	_check(absf(fb.horizon_roll_rad) > 0.05, "Horizon roll activates immediately")

	for _i in 60:
		fb.step(1.0 / 60.0)
	_check(fb.punch_offset.length() < 0.002, "Directional punch recovers cleanly to zero")
	_check(absf(fb.horizon_roll_rad) < 0.005, "Horizon roll recovers cleanly to zero")
	_check(not fb.is_hitstop_active(), "Local hitstop finishes cleanly")
	_check_near(Engine.time_scale, 1.0, TOL, "Engine.time_scale stays 1.0 after stepping")

	# Accessibility shake_scale = 0.0
	fb.shake_scale = 0.0
	fb.add_trauma(0.9)
	var sample := fb.step(1.0 / 60.0)
	_check((sample["offset"] as Vector3).is_zero_approx(), "shake_scale=0 silences shake offset")
	_check((sample["rotation_rad"] as Vector3).is_zero_approx(), "shake_scale=0 silences shake rotation")

	# ActionInputBuffer coyote grace
	var buf := InputBuf.new(0.12)
	buf.update_grounded(false, 0.5)
	_check(not buf.can_coyote_jump(), "Coyote expired after 0.5s airborne")
	buf.grant_coyote_grace(0.14)
	_check(buf.can_coyote_jump(), "grant_coyote_grace re-enables coyote jump")
	buf.update_grounded(false, 0.10)
	_check(buf.can_coyote_jump(), "Coyote grace active at 0.10s / 0.14s")
	buf.update_grounded(false, 0.06)
	_check(not buf.can_coyote_jump(), "Coyote grace expires after 0.14s")


func _test_interaction_cues_synthesis() -> void:
	for cue_val in Cues.Cue.values():
		var wav := Cues.make_sample(cue_val as Cues.Cue)
		_check(wav != null and wav.data.size() > 100, "InteractionCues synthesizes cue %d" % int(cue_val))
	_check(Cues.cue_from_name(&"impact_wood") == Cues.Cue.IMPACT_WOOD, "cue_from_name resolves impact_wood")
	_check(Cues.cue_from_name(&"spring_boing") == Cues.Cue.SPRING_BOING, "cue_from_name resolves spring_boing")
	_check(Cues.cue_from_name(&"water_plunge") == Cues.Cue.WATER_PLUNGE, "cue_from_name resolves water_plunge")


func _test_game_feel_feedback_facade() -> void:
	var host := Node3D.new()
	root.add_child(host)
	var player := MockPlayer.new()
	player.add_to_group(&"player")
	host.add_child(player)
	var eco := MockEcology.new()
	eco.add_to_group(&"ecology_world_state")
	host.add_child(eco)

	var prop := PropBaseScript.new()
	prop.prop_material = &"iron"
	host.add_child(prop)

	var prof := ObjectProfile.new()
	prof.material_id = &"iron"
	prof.mass_kg = 24.0
	prof.acoustic_loudness = 1.15

	var res := FeelFeedback.impact(prop, Vector3(1.0, 0.5, 0.0), 4.5, prof, {"ignore_cooldown": true})
	_check(float(res["trauma_added"]) > 0.0, "impact() adds camera trauma to player")
	_check(player.trauma_total > 0.0, "MockPlayer received trauma")
	_check(player.punch_count == 1, "MockPlayer received directional punch")
	_check(res["cue_played"] == &"impact_metal", "iron material maps to impact_metal cue")
	_check(bool(res["ecology_emitted"]) and eco.calls.size() == 1, "impact() emits to EcologyWorldState")

	# Cooldown throttling
	var res2 := FeelFeedback.impact(prop, Vector3(1.0, 0.5, 0.0), 4.5, prof, {"cooldown_ms": 500})
	var res3 := FeelFeedback.impact(prop, Vector3(1.0, 0.5, 0.0), 4.5, prof, {"cooldown_ms": 500})
	_check(not bool(res2["throttled"]), "First impact within cooldown window fires")
	_check(bool(res3["throttled"]), "Immediate repeat impact is throttled by cooldown")

	# Roll cadence ticker
	var cadence := {}
	var fired := false
	for _i in 20:
		if FeelFeedback.roll_or_slide_tick(prop, Vector3.ZERO, 2.0, prof, cadence, 0.05, {"step_distance": 0.4}):
			fired = true
	_check(fired, "roll_or_slide_tick fires cadence ticks at rolling speed")

	# Action buffer & coyote bridge
	FeelFeedback.buffer_action(player, &"swing_pump", 0.2)
	_check(FeelFeedback.consume_action(player, &"swing_pump"), "buffer_action/consume_action round-trip works")
	_check(not FeelFeedback.consume_action(player, &"swing_pump"), "consume_action clears action after consumption")

	host.free()


func _test_squash_and_settle_springs() -> void:
	var visual := Node3D.new()
	var squash := FeelFeedback.SquashSpring3D.new(Vector3.ONE, 5.0, 0.35, 1.2)
	squash.impulse(-0.24)
	var active := squash.step(visual, 1.0 / 60.0)
	_check(active, "SquashSpring3D is active right after impulse")
	var vol := visual.scale.x * visual.scale.y * visual.scale.z
	_check_near(vol, 1.0, 0.01, "SquashSpring3D conserves volume (sx*sy*sz == 1)")
	_check(visual.scale.y < 1.0 and visual.scale.x > 1.0, "Negative impulse squashes Y and widens XZ")

	for _i in 180:
		if not squash.step(visual, 1.0 / 60.0):
			break
	_check(visual.scale.is_equal_approx(Vector3.ONE), "SquashSpring3D snaps cleanly back to base_scale")
	visual.free()

	var settle := FeelFeedback.SettleSpring.new(4.5, 0.65, 0.8, 0.0)
	settle.impulse(3.0)
	for _i in 120:
		settle.step(1.0 / 60.0, 0.0)
	_check(settle.is_settled(0.0, 0.005, 0.02), "SettleSpring settles cleanly to target")


func _test_player_and_launch_surface_integration() -> void:
	var host := Node3D.new()
	root.add_child(host)
	var player := PlayerScript.new()
	host.add_child(player)

	# Camera punch & prop action buffer on real ShoulderPlayer3D
	player.punch_camera(Vector3.UP, 0.04)
	_check(player._feedback.punch_offset.length() > 0.005, "ShoulderPlayer3D.punch_camera drives _feedback.punch_offset")
	player.buffer_prop_action(&"test_latch", 0.2)
	_check(player.consume_prop_action(&"test_latch"), "ShoulderPlayer3D prop action buffer works")

	# Anti-disorientation teleport_with_transition
	player.velocity = Vector3(0.0, 0.0, -3.0)
	player.teleport_with_transition(Vector3(4.0, 1.0, -2.0), PI * 0.5, deg_to_rad(-5.0), {"preserve_velocity": true})
	_check(player.global_position.distance_to(Vector3(4.0, 1.0, -2.0)) < 0.05, "teleport_with_transition relocates player")
	_check(player._feedback.fov_offset > 0.5, "teleport_with_transition applies FOV pulse")
	_check(absf(player._feedback.horizon_roll_rad) > 0.01, "teleport_with_transition applies horizon roll recovery")
	_check_near(Engine.time_scale, 1.0, TOL, "teleport_with_transition keeps Engine.time_scale == 1.0")

	# LaunchSurface forgiving early jump-boost vs passive launch
	var pad := LaunchSurfaceScript.new()
	host.add_child(pad)
	pad.sense(Vector3(2.0, 1.0, 2.0))
	# Passive launch (no jump buffer): exact speed
	player._clear_jump_state()
	pad.launch(player, 9.5)
	_check_near(player.velocity.y, 9.5, TOL, "Passive LaunchSurface launch preserves exact base speed")
	_check(not pad.last_launch_was_boosted, "Passive launch is not flagged boosted")

	# Active buffered jump launch: adds jump_boost_bonus
	player.request_jump()
	pad.launch(player, 9.5)
	_check_near(player.velocity.y, 9.5 + pad.jump_boost_bonus, TOL, "Buffered jump adds jump_boost_bonus")
	_check(pad.last_launch_was_boosted, "Buffered launch is flagged boosted")

	host.free()
