extends SceneTree
## Headless game-feel & physics verification test for BallProp (Wave 6B-1).
## Run with: godot --headless --path . -s res://tests/interactables/ball_feel_test.gd

const BallScene := preload("res://interactables/props/ball/Ball.tscn")
const BallScript := preload("res://interactables/props/ball/Ball.gd")
const PropPhysicsProfileScript := preload("res://interactables/PropPhysicsProfile.gd")

var _failures: int = 0
var _checks: int = 0


class MockPlayer extends Node3D:
	var trauma_total: float = 0.0
	var fov_kick_count: int = 0
	var punch_count: int = 0

	func add_camera_trauma(amount: float) -> void:
		trauma_total += amount

	func kick_fov(_delta_deg: float) -> void:
		fov_kick_count += 1

	func punch_camera(_dir: Vector3, _strength: float) -> void:
		punch_count += 1

	func trigger_hitstop(_duration: float) -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("FAIL: " + msg)
		print("FAIL: ", msg)


func _step_frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _make_floor(parent: Node3D) -> StaticBody3D:
	var floor_body := StaticBody3D.new()
	floor_body.name = "TestFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(60.0, 1.0, 60.0)
	cs.shape = shape
	floor_body.add_child(cs)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	var mat := PhysicsMaterial.new()
	mat.friction = 0.8
	mat.bounce = 0.1
	floor_body.physics_material_override = mat
	parent.add_child(floor_body)
	return floor_body


func _run() -> void:
	var arena := Node3D.new()
	arena.name = "BallFeelTestArena"
	root.add_child(arena)
	_make_floor(arena)

	var player := MockPlayer.new()
	player.name = "MockPlayer"
	player.add_to_group(&"player")
	player.position = Vector3(0.0, 0.0, 2.0)
	arena.add_child(player)

	# 1. Verify presets: DAMP_MODE_REPLACE, CCD, restitution, PhysicalObjectProfile, mass_scale sync
	var ball40 := BallScene.instantiate() as BallScript
	ball40.size_preset = "40x40"
	ball40.position = Vector3(0.0, 2.0, 0.0)
	arena.add_child(ball40)

	var ball80 := BallScene.instantiate() as BallScript
	ball80.size_preset = "80x80"
	ball80.position = Vector3(4.0, 0.45, 0.0)
	arena.add_child(ball80)

	var ball120 := BallScene.instantiate() as BallScript
	ball120.size_preset = "120x120"
	ball120.position = Vector3(8.0, 0.65, 0.0)
	arena.add_child(ball120)

	await _step_frames(2)

	for b in [ball40, ball80, ball120]:
		_check(b.linear_damp_mode == RigidBody3D.DAMP_MODE_REPLACE, b.size_preset + " uses DAMP_MODE_REPLACE")
		_check(b.angular_damp_mode == RigidBody3D.DAMP_MODE_REPLACE, b.size_preset + " angular uses DAMP_MODE_REPLACE")
		_check(b.continuous_cd, b.size_preset + " has continuous_cd enabled")
		_check(not b.contact_monitor and b.max_contacts_reported >= 8, b.size_preset + " reports contacts via max_contacts_reported without idle contact_monitor")
		_check(b.get_physical_profile() != null, b.size_preset + " builds PhysicalObjectProfile")

	_check(is_equal_approx(ball40.physics_material_override.bounce, 0.34), "40x40 tuned bounce 0.34")
	_check(is_equal_approx(ball80.physics_material_override.bounce, 0.18), "80x80 tuned bounce 0.18")
	_check(is_equal_approx(ball120.physics_material_override.bounce, 0.09), "120x120 tuned bounce 0.09")

	var base_throw_max := float(ball40.get_throw_profile().get("max_speed", 0.0))
	var heavy_prof := PropPhysicsProfileScript.new()
	heavy_prof.mass_scale = 1.6
	var ball_heavy := BallScene.instantiate() as BallScript
	ball_heavy.physics_profile = heavy_prof
	ball_heavy.size_preset = "40x40"
	ball_heavy.position = Vector3(-10.0, 0.25, 0.0)
	arena.add_child(ball_heavy)
	await _step_frames(1)
	var heavy_throw_max := float(ball_heavy.get_throw_profile().get("max_speed", 0.0))
	_check(heavy_throw_max < base_throw_max, "heavy mass_scale lowers throw max_speed via PhysicsCalculator")
	ball_heavy.queue_free()

	# 2. Bounce from 2.0m: verify bounced signal, visual-only squash & volume conservation, collision untouched, camera micro-punch
	var bounce_events: Array[float] = []
	ball40.bounced.connect(func(spd: float, _n: Vector3, _c: Node) -> void:
		bounce_events.append(spd)
	)
	var saw_squash := false
	var volume_ok := true
	var col_untouched := true
	var orig_radius := (ball40._collision_shape.shape as SphereShape3D).radius
	for _f in 90:
		await physics_frame
		await process_frame
		var s: Vector3 = ball40._visual_root.scale
		if s.distance_to(Vector3.ONE) > 0.015:
			saw_squash = true
			var vol := s.x * s.y * s.z
			if absf(vol - 1.0) > 0.03:
				volume_ok = false
		if ball40._collision_shape.scale != Vector3.ONE or not is_equal_approx((ball40._collision_shape.shape as SphereShape3D).radius, orig_radius):
			col_untouched = false

	_check(bounce_events.size() >= 1, "40x40 drop emits bounced signal (got %d)" % bounce_events.size())
	_check(saw_squash, "40x40 bounce triggers visual SquashSpring3D deformation")
	_check(volume_ok, "SquashSpring3D preserves volume (sx*sy*sz ~= 1.0)")
	_check(col_untouched, "SquashSpring3D never mutates CollisionShape3D")
	_check(player.trauma_total > 0.0 and player.punch_count > 0, "bounce drives camera trauma and micro-punch via GameFeelFeedback")
	var tel_bounce := ball40.get_interaction_telemetry()
	_check(int(tel_bounce.get("bounce_count", 0)) >= 1 and StringName(tel_bounce.get("last_cue", &"")) != &"", "bounce telemetry records count and audio cue")

	# Wait for squash spring to settle back to Vector3.ONE
	for _f in 60:
		await process_frame
	_check(ball40._visual_root.scale.distance_to(Vector3.ONE) < 0.01, "visual_root scale settles cleanly to Vector3.ONE")

	# 3. Rolling friction, roll cadence audio ticks, and anti-micro-jitter settle
	ball40.global_position = Vector3(0.0, 0.21, 0.0)
	ball40.linear_velocity = Vector3(0.0, 0.0, -3.2)
	ball40.angular_velocity = Vector3(-3.2 / ball40.get_radius(), 0.0, 0.0)
	ball40.sleeping = false
	var start_speed := 3.2
	await _step_frames(60)
	var mid_speed := Vector2(ball40.linear_velocity.x, ball40.linear_velocity.z).length()
	_check(mid_speed < start_speed - 0.15, "ground rolling resistance decelerates rolling sphere (%.2f -> %.2f)" % [start_speed, mid_speed])
	var tel_roll := ball40.get_interaction_telemetry()
	_check(int(tel_roll.get("roll_tick_count", 0)) >= 2, "rolling emits cadence roll_or_slide_tick cues (got %d)" % int(tel_roll.get("roll_tick_count", 0)))

	# Anti-micro-jitter settle deadzone test
	ball40.linear_velocity = Vector3(0.03, 0.0, 0.0)
	ball40.angular_velocity = Vector3(0.0, 0.0, -0.10)
	await _step_frames(8)
	_check(ball40.linear_velocity.length() < 0.01, "anti-micro-jitter deadzone settles low-speed creep cleanly")

	# 4. Drop-roll no-slip spin test
	ball40.linear_velocity = Vector3.ZERO
	ball40.angular_velocity = Vector3.ZERO
	ball40.apply_drop_roll_impulse(Vector3.FORWARD)
	await _step_frames(1)
	_check(absf(ball40.angular_velocity.x) > 3.0, "apply_drop_roll_impulse sets matching no-slip angular velocity")

	# 5. Kick zone forgiveness, directional assist, kick impulse & 120x120 rejection
	ball40.global_position = Vector3(0.0, 0.21, 0.0)
	ball40.linear_velocity = Vector3.ZERO
	ball40.angular_velocity = Vector3.ZERO
	var near_pos := Vector3(0.0, 0.0, 0.72)
	var coyote_pos := Vector3(0.0, 0.0, 0.98)
	var far_pos := Vector3(0.0, 0.0, 2.5)
	_check(ball40.can_kick_from(near_pos, Vector3.FORWARD, false), "can_kick_from accepts ball inside forgiving kick zone")
	_check(not ball40.can_kick_from(coyote_pos, Vector3.FORWARD, false), "nominal kick zone rejects beyond base reach")
	_check(ball40.can_kick_from(coyote_pos, Vector3.FORWARD, true), "coyote_grace extends kick zone cleanly")
	_check(not ball40.can_kick_from(far_pos, Vector3.FORWARD, true), "far position rejected even with coyote grace")

	# Directional assist toward throw_target within 10 deg cone
	var target := Node3D.new()
	target.name = "TargetBell"
	target.add_to_group(&"throw_target")
	target.position = Vector3(0.7, 0.21, -8.0) # ~5 deg right of Vector3.FORWARD
	arena.add_child(target)
	var assisted := ball40.compute_assisted_direction(Vector3.FORWARD, ball40.global_position, 10.0, 14.0, 0.5)
	_check(assisted.x > 0.015, "directional assist gently pulls aim toward in-cone throw_target")
	var unassisted := ball40.compute_assisted_direction(Vector3.RIGHT, ball40.global_position, 10.0, 14.0, 0.5)
	_check(unassisted.distance_to(Vector3.RIGHT) < 0.001, "directional assist does not pull aim outside cone")

	var kick_events: Array[float] = []
	ball40.kicked.connect(func(spd: float, _d: Vector3, _st: Node) -> void:
		kick_events.append(spd)
	)
	var pre_fov := player.fov_kick_count
	var kick_res := ball40.apply_kick_impulse(Vector3.FORWARD, Vector3(0.0, 0.0, -3.0), -1.0, player)
	_check(bool(kick_res.get("ok", false)), "40x40 apply_kick_impulse succeeds")
	_check(float(kick_res.get("speed", 0.0)) >= 5.4 and ball40.linear_velocity.y > 0.8, "40x40 kick applies snappy speed and upward loft")
	_check(kick_events.size() == 1, "40x40 kick emits kicked signal")
	_check(player.fov_kick_count > pre_fov, "40x40 kick triggers camera FOV micro-punch via GameFeelFeedback.launch")

	var heavy_kick := ball120.apply_kick_impulse(Vector3.FORWARD, Vector3(0.0, 0.0, -3.0), -1.0, player)
	_check(not bool(heavy_kick.get("ok", true)), "120x120 heavy stone ball rejects kick cleanly")

	# 6. Airborne Magnus lift sanity check (backspin travels slightly higher than zero spin)
	var spin_ball := BallScene.instantiate() as BallScript
	spin_ball.size_preset = "40x40"
	spin_ball.position = Vector3(-4.0, 1.5, 0.0)
	arena.add_child(spin_ball)
	var flat_ball := BallScene.instantiate() as BallScript
	flat_ball.size_preset = "40x40"
	flat_ball.position = Vector3(-6.0, 1.5, 0.0)
	arena.add_child(flat_ball)
	await _step_frames(1)
	var launch_v := Vector3(0.0, 3.0, -9.0)
	spin_ball.apply_throw_impulse(launch_v, Vector3(12.0, 0.0, 0.0)) # backspin: +X x -Z = +Y lift
	flat_ball.apply_throw_impulse(launch_v, Vector3.ZERO)
	await _step_frames(25)
	_check(spin_ball.global_position.y > flat_ball.global_position.y + 0.01, "backspin produces subtle positive Magnus lift (spin_y=%.3f vs flat_y=%.3f)" % [spin_ball.global_position.y, flat_ball.global_position.y])

	arena.queue_free()
	await process_frame
	print("BALL FEEL TEST: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
