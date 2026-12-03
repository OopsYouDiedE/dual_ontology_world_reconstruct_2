extends SceneTree
## Headless regression & unit test suite for the 4-layer action feel architecture:
## - FeelProfile backward compatibility + half-life damper, SmoothDamp, elliptical map, local lean
## - ActionInputBuffer timed buffer, expiry, explicit window latch, coyote reset, variable jump gravity
## - ActionCombatState 5-phase progression, dodge i-frame short-circuit, attack magnetism stop distance
## - MotionFeedbackController local hitstop isolation from camera clock, Trauma^2 shake & landing decay
## - StairStepper3D visual Y-offset decay & config + ShoulderPlayer3D frozen core constants

const Feel := preload("res://framework/level/FeelProfile.gd")
const InputBuf := preload("res://framework/level/ActionInputBuffer.gd")
const Combat := preload("res://framework/level/ActionCombatState.gd")
const Feedback := preload("res://framework/level/MotionFeedbackController.gd")
const StairStepper := preload("res://gameplay/player/StairStepper3D.gd")
const ShoulderPlayer := preload("res://gameplay/player/ShoulderPlayer3D.gd")

var fails: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		print("  ok  " + what)
	else:
		push_error("FAIL " + what)
		fails += 1


func run() -> void:
	_test_feel_profile_compat_and_new_math()
	_test_action_input_buffer()
	_test_action_combat_state()
	_test_motion_feedback_controller()
	_test_stair_stepper_and_shoulder_constants()

	print("ACTION_FEEL_SUITE_TEST: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


func _test_feel_profile_compat_and_new_math() -> void:
	# 1. All legacy FeelProfile constants 100% preserved
	check(Feel.ST_QUIET == 0 and Feel.ST_WALK == 1 and Feel.ST_RUN == 2,
		"FeelProfile legacy stance enums unchanged")
	check(Feel.EXPEDITION_SPEEDS == [1.55, 3.8, 6.4],
		"FeelProfile EXPEDITION_SPEEDS unchanged")
	check(Feel.STRIDE_LENGTHS == [0.68, 0.92, 1.24],
		"FeelProfile STRIDE_LENGTHS unchanged")
	check(
		is_equal_approx(Feel.ACCEL_GROUND, 26.0)
		and is_equal_approx(Feel.ACCEL_TURN, 52.0)
		and is_equal_approx(Feel.ACCEL_STOP, 34.0)
		and is_equal_approx(Feel.ACCEL_QUIET, 44.0)
		and is_equal_approx(Feel.AIR_CONTROL, 0.20),
		"FeelProfile legacy acceleration & air control constants unchanged"
	)
	check(
		is_equal_approx(Feel.AIM_SENS_SCALE, 0.45)
		and is_equal_approx(Feel.AIM_BREATH_SCALE, 0.42)
		and is_equal_approx(Feel.LAND_MIN_SPEED, 3.0)
		and is_equal_approx(Feel.STEP_ABSORB_MIN, 0.04)
		and is_equal_approx(Feel.STEP_ABSORB_MAX, 0.65),
		"FeelProfile legacy aim & landing constants unchanged"
	)

	# 2. Legacy step_planar_velocity behavior 100% preserved
	var v_accel: Vector2 = Feel.step_planar_velocity(Vector2.ZERO, Vector2(3.8, 0.0), 0.05, true)
	check(absf(v_accel.x - 1.3) < 1e-4, "step_planar_velocity ground accel == 1.3 (got %.4f)" % v_accel.x)

	var v_turn: Vector2 = Feel.step_planar_velocity(Vector2(3.8, 0.0), Vector2(-3.8, 0.0), 0.05, true)
	check(absf(v_turn.x - 1.2) < 1e-4, "step_planar_velocity reversal turn accel == 1.2 (got %.4f)" % v_turn.x)

	var v_stop: Vector2 = Feel.step_planar_velocity(Vector2(3.8, 0.0), Vector2.ZERO, 0.05, true)
	check(absf(v_stop.x - 2.1) < 1e-4, "step_planar_velocity stop decel == 2.1 (got %.4f)" % v_stop.x)

	var v_quiet: Vector2 = Feel.step_planar_velocity(Vector2.ZERO, Vector2(1.55, 0.0), 0.02, true,
		Feel.ACCEL_GROUND, Feel.ACCEL_TURN, Feel.ACCEL_STOP, Feel.AIR_CONTROL, true)
	check(absf(v_quiet.x - 0.88) < 1e-4, "step_planar_velocity quiet accel == 0.88 (got %.4f)" % v_quiet.x)

	var v_air: Vector2 = Feel.step_planar_velocity(Vector2.ZERO, Vector2(3.8, 0.0), 0.05, false)
	check(absf(v_air.x - (0.05 * 26.0 * 0.20)) < 1e-4, "step_planar_velocity air control scales by 0.20")

	# 3. damper_exact_alpha: half-life exact 0.5
	var half_alpha: float = Feel.damper_exact_alpha(0.25, 0.25)
	check(absf(half_alpha - 0.5) < 1e-6, "damper_exact_alpha(hl, hl) == 0.5 exactly (got %.7f)" % half_alpha)
	check(is_equal_approx(Feel.damper_exact_alpha(0.0, 0.25), 0.0), "damper_exact_alpha(0, hl) == 0.0")
	check(is_equal_approx(Feel.damper_exact_alpha(0.1, 0.0), 1.0), "damper_exact_alpha(dt, 0) == 1.0")

	# 4. smooth_damp_float: monotonic convergence without overshoot
	var cur: float = 0.0
	var vel_ref: Array = [0.0]
	var overshot: bool = false
	for _i in range(120):
		var nxt: float = Feel.smooth_damp_float(cur, 10.0, vel_ref, 0.12, 0.016)
		if nxt > 10.0 + 1e-5 or nxt < cur - 1e-5:
			overshot = true
		cur = nxt
	check(not overshot and absf(cur - 10.0) < 0.01,
		"smooth_damp_float converges to 10.0 without overshoot (final=%.4f)" % cur)

	# 5. elliptical_grid_map: diagonal magnitude <= 1.0
	var corners: Array[Vector2] = [
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
		Vector2(1.0, -1.0),
		Vector2(-1.0, -1.0),
		Vector2(0.8, 0.9),
	]
	var all_within_unit: bool = true
	for c: Vector2 in corners:
		var m: Vector2 = Feel.elliptical_grid_map(c)
		if m.length() > 1.0 + 1e-6:
			all_within_unit = false
	check(all_within_unit, "elliptical_grid_map keeps all mapped magnitudes <= 1.0")
	var card: Vector2 = Feel.elliptical_grid_map(Vector2(1.0, 0.0))
	check(card.distance_to(Vector2(1.0, 0.0)) < 1e-6, "elliptical_grid_map preserves cardinal axes")

	# 6. compute_local_lean: accel forward pitch, braking backward pitch, turning lateral roll signs
	# At body_yaw = 0.0: forward = (0, 0, -1), right = (1, 0, 0).
	var lean_accel: Vector2 = Feel.compute_local_lean(
		Vector3(0.0, 0.0, -2.0), Vector3.ZERO, 0.0, 0.1, 20.0, 30.0
	)
	check(lean_accel.y > 0.5 and absf(lean_accel.x) < 1e-4,
		"compute_local_lean forward acceleration pitches forward (+y=%.3f)" % lean_accel.y)

	var lean_brake: Vector2 = Feel.compute_local_lean(
		Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -4.0), 0.0, 0.1, 20.0, 30.0
	)
	check(lean_brake.y < -0.5,
		"compute_local_lean sudden braking pitches backward (-y=%.3f)" % lean_brake.y)

	var lean_right: Vector2 = Feel.compute_local_lean(
		Vector3(1.5, 0.0, -3.0), Vector3(0.0, 0.0, -3.0), 0.0, 0.1, 20.0, 30.0
	)
	var lean_left: Vector2 = Feel.compute_local_lean(
		Vector3(-1.5, 0.0, -3.0), Vector3(0.0, 0.0, -3.0), 0.0, 0.1, 20.0, 30.0
	)
	check(lean_right.x > 0.5 and lean_left.x < -0.5,
		"compute_local_lean lateral turning banks with matching signs (R=%.3f, L=%.3f)" % [lean_right.x, lean_left.x])


func _test_action_input_buffer() -> void:
	var buf := InputBuf.new(0.12)

	# 1. Timed buffer consumption
	buf.buffer_action(&"attack", 0.14)
	buf.tick(0.06)
	check(buf.has_buffered(&"attack"), "ActionInputBuffer retains action within timed window")
	check(buf.consume_action(&"attack"), "ActionInputBuffer consumes buffered action once")
	check(not buf.consume_action(&"attack"), "ActionInputBuffer does not double-consume")

	# 2. Timeout expiration
	buf.buffer_action(&"dodge", 0.10)
	buf.tick(0.12)
	check(not buf.has_buffered(&"dodge") and not buf.consume_action(&"dodge"),
		"ActionInputBuffer expires action after timeout")

	# 3. Explicit animation window latching
	buf.buffer_action(&"combo_next", 0.25)
	check(not buf.try_consume_in_window(&"combo_next", &"cancel_win"),
		"ActionInputBuffer blocks consumption while animation window is closed")
	check(buf.has_buffered(&"combo_next"),
		"ActionInputBuffer preserves buffered action when window is closed")
	buf.open_window(&"cancel_win")
	check(buf.try_consume_in_window(&"combo_next", &"cancel_win"),
		"ActionInputBuffer consumes action once animation window opens")
	buf.close_window(&"cancel_win")
	check(not buf.is_window_open(&"cancel_win"), "ActionInputBuffer closes animation window cleanly")

	# 4. Coyote time + grounded reset fix
	buf.update_grounded(true, 0.016)
	check(buf.can_coyote_jump(), "ActionInputBuffer allows coyote jump when grounded")
	buf.update_grounded(false, 0.06)
	check(buf.can_coyote_jump(), "ActionInputBuffer allows coyote jump within 0.12s after leaving ground")
	buf.update_grounded(false, 0.08) # total 0.14s > 0.12s
	check(not buf.can_coyote_jump(), "ActionInputBuffer expires coyote jump after coyote_duration")
	buf.update_grounded(true, 0.016)
	check(is_equal_approx(buf.airborne_elapsed, 0.0) and buf.can_coyote_jump(),
		"ActionInputBuffer resets airborne_elapsed to 0.0 on landing")
	buf.consume_coyote()
	check(not buf.can_coyote_jump(), "ActionInputBuffer prevents double coyote jump once consumed")
	buf.update_grounded(true, 0.016)
	check(buf.can_coyote_jump(), "ActionInputBuffer restores coyote eligibility after re-landing")

	# 5. Variable jump gravity multiplier
	var g_rise_held: float = InputBuf.compute_jump_gravity_scale(4.0, true, 1.0, 1.85, 2.4)
	var g_rise_cut: float = InputBuf.compute_jump_gravity_scale(4.0, false, 1.0, 1.85, 2.4)
	var g_fall: float = InputBuf.compute_jump_gravity_scale(-2.0, true, 1.0, 1.85, 2.4)
	check(is_equal_approx(g_rise_held, 1.0) and is_equal_approx(g_rise_cut, 2.4) and is_equal_approx(g_fall, 1.85),
		"compute_jump_gravity_scale returns rise=1.0, low_jump=2.4, fall=1.85")


func _test_action_combat_state() -> void:
	var cs := Combat.new()

	# 1. Phase progression: STARTUP -> ACTIVE -> RECOVERY -> CANCELABLE -> IDLE
	var slash := Combat.ActionSpec.new(&"slash", 0.10, 0.12, 0.20, 0.30)
	cs.register_action(slash)
	check(cs.start_action(&"slash"), "ActionCombatState starts registered slash action")
	check(cs.phase == Combat.Phase.STARTUP, "ActionCombatState enters STARTUP initially")

	cs.step(0.11)
	check(cs.phase == Combat.Phase.ACTIVE and cs.is_active(), "ActionCombatState advances to ACTIVE")

	cs.step(0.13) # elapsed = 0.24
	check(cs.phase == Combat.Phase.RECOVERY, "ActionCombatState advances to RECOVERY")

	cs.step(0.08) # elapsed = 0.32 >= 0.30
	check(cs.phase == Combat.Phase.CANCELABLE, "ActionCombatState advances to CANCELABLE")
	check(cs.resolve_intent(&"slash", true) == Combat.START_NOW,
		"ActionCombatState resolves START_NOW during CANCELABLE when allow_cancel=true")

	cs.step(0.12) # elapsed = 0.44 >= 0.42
	check(cs.phase == Combat.Phase.IDLE and cs.is_idle(), "ActionCombatState returns to IDLE on completion")

	# 2. Dodge i-frame short-circuit
	var roll := Combat.ActionSpec.new(&"roll", 0.04, 0.20, 0.16, 0.32, 0.02, 0.22, 15.0, 0.0, 0.0, true)
	cs.register_action(roll)
	cs.start_action(&"roll")
	check(cs.phase == Combat.Phase.DODGING, "ActionCombatState enters DODGING for dodge spec")
	check(not cs.is_invulnerable(), "Dodge is not invulnerable before iframe_start_sec")
	cs.step(0.05) # elapsed = 0.05 in [0.02, 0.22)
	check(cs.is_invulnerable(), "Dodge i-frame short-circuit active inside [0.02, 0.22)")
	cs.step(0.20) # elapsed = 0.25 >= 0.22
	check(not cs.is_invulnerable(), "Dodge i-frame ends after iframe_end_sec")

	# 3. Attack lunge magnetism safe stop distance
	var attacker_pos := Vector3(0.0, 1.2, 0.0)
	var target_pos := Vector3(3.0, 1.8, 0.0)
	var lunge_dst: Vector3 = Combat.compute_magnetism_target(attacker_pos, target_pos, 4.0, 0.95)
	var xz_remaining: float = Vector2(target_pos.x - lunge_dst.x, target_pos.z - lunge_dst.z).length()
	check(absf(xz_remaining - 0.95) < 1e-4 and is_equal_approx(lunge_dst.y, attacker_pos.y),
		"compute_magnetism_target stops at safe stop_distance=0.95 and preserves Y (rem=%.4f)" % xz_remaining)

	var too_close: Vector3 = Combat.compute_magnetism_target(attacker_pos, Vector3(0.5, 1.2, 0.0), 4.0, 0.95)
	check(too_close.distance_to(attacker_pos) < 1e-5,
		"compute_magnetism_target does not overshoot when already inside stop_distance")


func _test_motion_feedback_controller() -> void:
	var fb := Feedback.new(2026)

	# 1. Local hitstop does NOT modify Engine.time_scale or block camera clock
	var engine_scale_before: float = Engine.time_scale
	fb.trigger_local_hitstop(0.08, 0.05)
	fb.add_trauma(0.8)
	check(fb.is_hitstop_active(), "MotionFeedbackController activates local hitstop")
	check(is_equal_approx(Engine.time_scale, engine_scale_before),
		"MotionFeedbackController never modifies global Engine.time_scale")
	check(absf(fb.get_actor_dt(0.016) - 0.0008) < 1e-6,
		"MotionFeedbackController scales actor_dt during hitstop")

	var trauma_before: float = fb.trauma
	var out1: Dictionary = fb.step(0.04)
	check(is_equal_approx(float(out1["actor_time_scale"]), 0.05),
		"MotionFeedbackController keeps actor_time_scale=0.05 mid-hitstop")
	check(fb.trauma < trauma_before,
		"MotionFeedbackController camera trauma still ticks during local hitstop")

	fb.step(0.05) # total 0.09 > 0.08
	check(not fb.is_hitstop_active() and is_equal_approx(fb.actor_time_scale, 1.0),
		"MotionFeedbackController restores actor_time_scale=1.0 after hitstop")

	# 2. Trauma^2 shake & landing compression decay
	fb.reset()
	fb.trigger_landing(-8.0)
	check(fb.landing_dip > 0.0 and fb.trauma > 0.0,
		"MotionFeedbackController trigger_landing injects landing_dip and trauma")
	var peak_dip: float = fb.landing_dip
	var peak_trauma: float = fb.trauma
	for _i in range(4):
		fb.step(0.03)
	check(fb.trauma < peak_trauma, "MotionFeedbackController decays trauma over time")
	for _i in range(80):
		fb.step(0.03)
	check(is_equal_approx(fb.trauma, 0.0) and fb.landing_dip < peak_dip * 0.05,
		"MotionFeedbackController decays trauma and landing_dip cleanly to rest")


func _test_stair_stepper_and_shoulder_constants() -> void:
	# 1. StairStepper3D config params & visual Y offset exponential decay
	var stepper := StairStepper.new()
	stepper.configure(0.38, 0.10, 0.42, 4.5)
	check(
		is_equal_approx(stepper.max_step_height, 0.38)
		and is_equal_approx(stepper.min_step_depth, 0.10)
		and is_equal_approx(stepper.max_snap_down, 0.42)
		and is_equal_approx(stepper.max_snap_down_speed, 4.5),
		"StairStepper3D configure updates step & snap parameters accurately"
	)

	stepper.visual_y_offset = -0.30
	var after_one: float = stepper.decay_visual_offset(0.05, 18.0)
	var expected_one: float = -0.30 * exp(-18.0 * 0.05)
	check(absf(after_one - expected_one) < 1e-4,
		"StairStepper3D visual_y_offset decays exponentially (got %.4f, exp %.4f)" % [after_one, expected_one])
	for _i in range(40):
		stepper.decay_visual_offset(0.03, 18.0)
	check(is_equal_approx(stepper.visual_y_offset, 0.0),
		"StairStepper3D visual_y_offset snaps cleanly to 0.0 after settling")

	# 2. ShoulderPlayer3D frozen core constants (zero-regression contract)
	check(
		is_equal_approx(ShoulderPlayer.CAPSULE_RADIUS, 0.28)
		and is_equal_approx(ShoulderPlayer.CAPSULE_HEIGHT, 1.76)
		and is_equal_approx(ShoulderPlayer.WALK_SPEED, 1.85)
		and is_equal_approx(ShoulderPlayer.SPRINT_SPEED, 3.4)
		and is_equal_approx(ShoulderPlayer.START_STOP_TIME, 0.12)
		and is_equal_approx(ShoulderPlayer.TURN_RATE, deg_to_rad(480.0)),
		"ShoulderPlayer3D body & movement constants unchanged"
	)
	check(
		is_equal_approx(ShoulderPlayer.PIVOT_HEIGHT, 1.54)
		and is_equal_approx(ShoulderPlayer.SHOULDER_X, 0.32)
		and is_equal_approx(ShoulderPlayer.ARM_LENGTH, 1.35)
		and is_equal_approx(ShoulderPlayer.OTS_FOV, 66.0)
		and is_equal_approx(ShoulderPlayer.TIGHT_SHOULDER_X, 0.26)
		and is_equal_approx(ShoulderPlayer.TIGHT_ARM, 1.05)
		and is_equal_approx(ShoulderPlayer.TIGHT_CLEARANCE, 1.8)
		and is_equal_approx(ShoulderPlayer.LAMBDA_IN, 22.0)
		and is_equal_approx(ShoulderPlayer.LAMBDA_OUT, 5.5)
		and is_equal_approx(ShoulderPlayer.SHOULDER_SWAP_TIME, 0.25),
		"ShoulderPlayer3D over-the-shoulder camera constants unchanged"
	)
	check(
		is_equal_approx(ShoulderPlayer.EYE_HEIGHT, 1.62)
		and is_equal_approx(ShoulderPlayer.FP_FOV, 68.0)
		and is_equal_approx(ShoulderPlayer.TABLE_FOV, 50.0)
		and is_equal_approx(ShoulderPlayer.EXAMINE_FOV, 52.0),
		"ShoulderPlayer3D first-person & desk calibration constants unchanged"
	)
