extends SceneTree
## Wave 6B-2 verification suite for HandcartProp & RollingBarrelProp game-feel upgrades:
##   1) Handcart Stribeck static-to-kinetic breakaway curve (heavier initial stiction -> smooth kinetic glide)
##   2) Handcart Ackermann differential front-caster steering & load-scaled turn damping
##   3) Handcart slope force assist, hill-hold rollback resistance & gentle-slope parking detent
##   4) Handcart SecondOrderDynamics handle grab/release & suspension spring feel
##   5) RollingBarrel PhysicsCalculator.compute_barrel_inertia() differentiation (empty / powder / water)
##   6) RollingBarrel torque-driven apply_roll_torque() with no-slip spin sync
##   7) RollingBarrel flat-ground anti-jitter settle & GameFeelFeedback telemetry safety

const HandcartScript := preload("res://interactables/props/handcart/Handcart.gd")
const RollingBarrelScript := preload("res://interactables/props/rolling_barrel/RollingBarrel.gd")
const Calc := preload("res://framework/physics/PhysicsCalculator.gd")

var _checks: int = 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	_checks += 1
	if not cond:
		var msg := "[FAIL] %s%s" % [label, (" -> " + detail) if not detail.is_empty() else ""]
		_failures.append(msg)
		push_error(msg)


func _run_all() -> void:
	var stage := Node3D.new()
	stage.name = "Wave6B2FeelStage"
	root.add_child(stage)

	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(50.0, 1.0, 50.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	stage.add_child(floor_body)

	var mock_player := Node3D.new()
	stage.add_child(mock_player)

	var cart: HandcartScript = HandcartScript.new()
	stage.add_child(cart)
	await physics_frame

	var dt := 1.0 / 60.0

	# ── 1. Stribeck static-to-kinetic breakaway curve ────────────────────────
	cart.begin_push(mock_player)
	cart.linear_velocity = Vector3.ZERO
	cart.drive_cart(Vector3.FORWARD, 0.0, false, dt)
	var dv_start := -cart.linear_velocity.z
	var strain_start := float((cart.get_interaction_telemetry()["audio"] as Dictionary).get("breakaway_strain", 0.0))

	# Once past Stribeck velocity (~1.2 m/s), per-tick acceleration should be higher than at v=0
	cart.linear_velocity = Vector3(0.0, 0.0, -1.2)
	cart.drive_cart(Vector3.FORWARD, 0.0, false, dt)
	var dv_cruise := (-cart.linear_velocity.z) - 1.2
	_assert(
		dv_cruise > dv_start * 1.15 and strain_start > 0.20,
		"Handcart Stribeck breakaway: higher kinetic accel than static start + strain telemetry",
		"dv_start=%.4f dv_cruise=%.4f strain=%.3f" % [dv_start, dv_cruise, strain_start]
	)

	# ── 2. Ackermann differential caster angles ──────────────────────────────
	var ack_right: Vector2 = cart.compute_ackermann_wheel_angles(0.28)
	var ack_left: Vector2 = cart.compute_ackermann_wheel_angles(-0.28)
	_assert(
		ack_right.x > ack_right.y and ack_right.y > 0.0,
		"Ackermann positive steer: inner wheel turns sharper than outer wheel",
		"ack_right=%s" % str(ack_right)
	)
	_assert(
		absf(ack_left.y) > absf(ack_left.x) and ack_left.x < 0.0,
		"Ackermann negative steer: symmetric inner/outer wheel angles",
		"ack_left=%s" % str(ack_left)
	)

	# ── 3. Slope force assist, hill-hold & parking detent ────────────────────
	# Uphill 15 deg: top speed capped below flat speed; holding handle with zero wish brakes hard
	cart._grounded_cache = true
	cart._ground_normal_cache = Vector3(0.0, cos(deg_to_rad(15.0)), sin(deg_to_rad(15.0))).normalized()
	cart.linear_velocity = Vector3(0.0, 0.0, 0.45) # slight rollback
	cart.drive_cart(Vector3.ZERO, 0.0, false, dt)
	var after_hold := cart.linear_velocity.z
	_assert(
		after_hold < 0.25,
		"Handcart hill-hold resists rollback on 15-deg uphill slope",
		"before=0.45 after=%.4f" % after_hold
	)
	cart.end_push()

	# Parking detent on gentle 3-deg slope when released at low speed
	cart._ground_normal_cache = Vector3(0.0, cos(deg_to_rad(3.0)), -sin(deg_to_rad(3.0))).normalized()
	cart.linear_velocity = Vector3(0.0, 0.0, -0.22)
	for _i in range(10):
		cart._physics_process(dt)
	_assert(
		absf(cart.linear_velocity.z) < 0.02,
		"Handcart parking detent settles cleanly on gentle (<6 deg) slope",
		"vz=%.4f" % cart.linear_velocity.z
	)

	# ── 4. SecondOrderDynamics handle grab/release spring ────────────────────
	cart._ground_normal_cache = Vector3.UP
	cart.linear_velocity = Vector3.ZERO
	cart.begin_push(mock_player)
	for _i in range(12):
		cart._physics_process(dt)
	var pitch_grab := float(cart.get_visual_feedback_state().get("handle_pitch_angle", 0.0))
	cart.end_push()
	for _i in range(30):
		cart._physics_process(dt)
	var pitch_release := float(cart.get_visual_feedback_state().get("handle_pitch_angle", 1.0))
	_assert(
		pitch_grab > 0.06 and absf(pitch_release) < 0.02,
		"SecondOrderDynamics handle spring engages smoothly and settles upright on release",
		"grab=%.4f release=%.4f" % [pitch_grab, pitch_release]
	)

	# ── 5. RollingBarrel PhysicsCalculator.compute_barrel_inertia ────────────
	var b_empty: RollingBarrelScript = RollingBarrelScript.new()
	b_empty.barrel_variant = "empty"
	b_empty.position = Vector3(4.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 0.0)
	stage.add_child(b_empty)

	var b_powder: RollingBarrelScript = RollingBarrelScript.new()
	b_powder.barrel_variant = "powder"
	b_powder.position = Vector3(6.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 0.0)
	stage.add_child(b_powder)

	var b_water: RollingBarrelScript = RollingBarrelScript.new()
	b_water.barrel_variant = "water"
	b_water.position = Vector3(8.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 0.0)
	stage.add_child(b_water)
	await physics_frame

	var i_empty: float = b_empty.get_roll_inertia()
	var i_powder: float = b_powder.get_roll_inertia()
	var i_water: float = b_water.get_roll_inertia()
	_assert(
		is_equal_approx(i_empty, Calc.compute_barrel_inertia(14.0, 0.32, &"empty"))
		and is_equal_approx(i_powder, Calc.compute_barrel_inertia(28.0, 0.32, &"powder"))
		and is_equal_approx(i_water, Calc.compute_barrel_inertia(45.0, 0.32, &"water")),
		"RollingBarrel get_roll_inertia() matches PhysicsCalculator.compute_barrel_inertia()",
		"empty=%.4f powder=%.4f water=%.4f" % [i_empty, i_powder, i_water]
	)
	_assert(
		i_water > i_powder and i_powder > i_empty,
		"RollingBarrel inertia ordering: water > powder > empty",
		"empty=%.4f powder=%.4f water=%.4f" % [i_empty, i_powder, i_water]
	)

	# ── 6. Torque-driven apply_roll_torque & no-slip spin sync ───────────────
	b_empty.tip_over(Vector3.FORWARD, true)
	b_water.tip_over(Vector3.FORWARD, true)
	await physics_frame
	b_empty.linear_velocity = Vector3.ZERO
	b_empty.angular_velocity = Vector3.ZERO
	b_water.linear_velocity = Vector3.ZERO
	b_water.angular_velocity = Vector3.ZERO

	for _i in range(15):
		b_empty.apply_roll_torque(Vector3.FORWARD, 22.0, dt)
		b_water.apply_roll_torque(Vector3.FORWARD, 22.0, dt)

	var v_empty_roll := Vector3(b_empty.linear_velocity.x, 0.0, b_empty.linear_velocity.z).dot(b_empty.get_roll_forward())
	var v_water_roll := Vector3(b_water.linear_velocity.x, 0.0, b_water.linear_velocity.z).dot(b_water.get_roll_forward())
	var omega_empty := b_empty.angular_velocity.dot(b_empty.get_barrel_axle())
	_assert(
		v_empty_roll > v_water_roll * 1.4 and v_water_roll > 0.15,
		"Same roll torque accelerates lighter hollow barrel faster than 45kg water barrel",
		"v_empty=%.3f v_water=%.3f" % [v_empty_roll, v_water_roll]
	)
	_assert(
		absf(omega_empty - (v_empty_roll / b_empty.get_radius())) < 0.05,
		"apply_roll_torque maintains exact no-slip omega == v_roll / r",
		"omega=%.3f expected=%.3f" % [omega_empty, v_empty_roll / b_empty.get_radius()]
	)

	# ── 7. Anti-jitter settle on flat ground ─────────────────────────────────
	b_empty.linear_velocity = Vector3(0.0, 0.0, -0.025)
	b_empty.angular_velocity = b_empty.get_barrel_axle() * (0.025 / b_empty.get_radius())
	for _i in range(20):
		await physics_frame
	_assert(
		Vector2(b_empty.linear_velocity.x, b_empty.linear_velocity.z).length() < 0.008,
		"Horizontal barrel anti-jitter settle damps micro-creep to rest",
		"v_h=%.5f" % Vector2(b_empty.linear_velocity.x, b_empty.linear_velocity.z).length()
	)

	stage.queue_free()
	if _failures.is_empty():
		print("[PASS] Wave 6B-2 Handcart & RollingBarrel feel suite: %d/%d checks passed." % [_checks, _checks])
		quit(0)
	else:
		print("[FAIL] Wave 6B-2 Handcart & RollingBarrel feel suite: %d passed, %d failed." % [_checks - _failures.size(), _failures.size()])
		for f in _failures:
			print("  ", f)
		quit(1)
