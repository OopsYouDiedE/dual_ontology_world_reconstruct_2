extends SceneTree
## Headless unit & integration test suite for the Godot 4.7 native Cinemachine 3D framework
## (framework/camera/*): damping, blend curves, Brain arbitration & mid-blend interruption,
## Body/Aim components, Impulse Bus/Source/Listener, TargetGroup3D, and CameraConfiner3D.

const Damper := preload("res://framework/camera/CameraDamper3D.gd")
const State := preload("res://framework/camera/CameraState3D.gd")
const Lens := preload("res://framework/camera/CameraLens3D.gd")
const VCam := preload("res://framework/camera/VirtualCamera3D.gd")
const Brain := preload("res://framework/camera/CinemachineBrain3D.gd")
const TPFollow := preload("res://framework/camera/ThirdPersonFollow3D.gd")
const Orbital := preload("res://framework/camera/OrbitalFollow3D.gd")
const Transposer := preload("res://framework/camera/FollowTransposer3D.gd")
const RotComposer := preload("res://framework/camera/RotationComposer3D.gd")
const HardLook := preload("res://framework/camera/HardLookAt3D.gd")
const ImpulseBus := preload("res://framework/camera/CameraImpulseBus.gd")
const ImpulseSrc := preload("res://framework/camera/ImpulseSource3D.gd")
const ImpulseLst := preload("res://framework/camera/ImpulseListener3D.gd")
const TGroup := preload("res://framework/camera/TargetGroup3D.gd")
const Confiner := preload("res://framework/camera/CameraConfiner3D.gd")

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
	_test_camera_damper()
	_test_cinemachine_brain()
	_test_third_person_follow()
	_test_orbital_follow()
	_test_follow_transposer()
	_test_rotation_composer()
	_test_hard_look_at()
	_test_impulse_pipeline()
	_test_target_group()
	_test_camera_confiner()

	print("CINEMACHINE_3D_TEST: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


func _test_camera_damper() -> void:
	# 1. Framerate independence: 1 step of 0.1s vs 10 steps of 0.01s
	var v_one: float = Damper.damp_float(0.0, 10.0, 0.35, 0.1)
	var v_ten: float = 0.0
	for _i in range(10):
		v_ten = Damper.damp_float(v_ten, 10.0, 0.35, 0.01)
	var err_f: float = absf(v_one - v_ten)
	check(err_f < 1e-4, "CameraDamper3D float framerate-independent (err=%.6f < 1e-4)" % err_f)

	var vec_one: Vector3 = Damper.damp_vec3(Vector3.ZERO, Vector3(4.0, -8.0, 12.0), Vector3(0.2, 0.5, 0.8), 0.1)
	var vec_ten: Vector3 = Vector3.ZERO
	for _i in range(10):
		vec_ten = Damper.damp_vec3(vec_ten, Vector3(4.0, -8.0, 12.0), Vector3(0.2, 0.5, 0.8), 0.01)
	var err_v: float = vec_one.distance_to(vec_ten)
	check(err_v < 1e-4, "CameraDamper3D vec3 framerate-independent (err=%.6f < 1e-4)" % err_v)

	# 2. All 6 BlendStyle endpoints & monotonicity
	var styles: Array[int] = [
		Damper.BlendStyle.CUT,
		Damper.BlendStyle.LINEAR,
		Damper.BlendStyle.EASE_IN_OUT,
		Damper.BlendStyle.CUBIC_OUT,
		Damper.BlendStyle.HARD_IN,
		Damper.BlendStyle.HARD_OUT,
	]
	for style: int in styles:
		var y0: float = Damper.evaluate_blend_curve(style, 0.0)
		var y1: float = Damper.evaluate_blend_curve(style, 1.0)
		if style == Damper.BlendStyle.CUT:
			check(is_equal_approx(y0, 1.0) and is_equal_approx(y1, 1.0), "BlendStyle CUT endpoints == 1.0")
		else:
			check(is_equal_approx(y0, 0.0) and is_equal_approx(y1, 1.0), "BlendStyle %d endpoints [0, 1]" % style)
		var mono_ok: bool = true
		var prev_y: float = y0
		for step_i in range(1, 21):
			var u: float = float(step_i) / 20.0
			var cur_y: float = Damper.evaluate_blend_curve(style, u)
			if cur_y < prev_y - 1e-6:
				mono_ok = false
				break
			prev_y = cur_y
		check(mono_ok, "BlendStyle %d is monotonically non-decreasing" % style)


func _test_cinemachine_brain() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var out_cam := Camera3D.new()
	host.add_child(out_cam)

	var brain := Brain.new()
	brain.output_camera = out_cam
	brain.default_blend_style = Damper.BlendStyle.LINEAR
	brain.default_blend_duration = 1.0
	host.add_child(brain)

	var vcam_a := VCam.new()
	vcam_a.name = "VCamA"
	vcam_a.priority = 10
	vcam_a.position = Vector3(0.0, 0.0, 0.0)
	host.add_child(vcam_a)

	var vcam_b := VCam.new()
	vcam_b.name = "VCamB"
	vcam_b.priority = 20
	vcam_b.position = Vector3(10.0, 0.0, 0.0)
	host.add_child(vcam_b)

	# Priority arbitration: B (20) beats A (10)
	brain.manual_update(0.016)
	check(brain.get_active_vcam() == vcam_b, "Brain priority arbitration picks highest priority VCamB")

	# Same-priority later-activation wins
	var vcam_c := VCam.new()
	vcam_c.name = "VCamC"
	vcam_c.priority = 20
	vcam_c.position = Vector3(0.0, 10.0, 0.0)
	host.add_child(vcam_c)
	vcam_c.bump_activation_seq()
	brain.manual_update(0.016)
	check(brain.get_active_vcam() == vcam_c, "Brain tie-break picks later-activated equal-priority VCamC")

	# Reset to clean A -> B smooth blend test
	vcam_c.vcam_active = false
	vcam_b.priority = 5
	vcam_a.priority = 20
	brain.cut_to(vcam_a)
	brain.manual_update(0.016)
	check(out_cam.global_position.distance_to(Vector3.ZERO) < 1e-3, "Brain cut_to VCamA snaps to origin")

	# Start A -> B blend (1.0s LINEAR)
	vcam_b.priority = 30
	brain.manual_update(0.5)
	check(brain.is_blending(), "Brain is_blending during A->B transition")
	var mid_pos: Vector3 = out_cam.global_position
	check(absf(mid_pos.x - 5.0) < 0.05, "Brain A->B at 50%% sits near x=5.0 (got %.3f)" % mid_pos.x)

	# Mid-blend interruption: A->B at 50% switches to C -> continuous position without jump
	vcam_c.vcam_active = true
	vcam_c.priority = 40
	brain.manual_update(0.001)
	var after_interrupt_pos: Vector3 = out_cam.global_position
	var jump_dist: float = mid_pos.distance_to(after_interrupt_pos)
	check(jump_dist < 0.08, "Brain mid-blend interrupt A->B->C is continuous (jump=%.4f < 0.08)" % jump_dist)
	for _i in range(25):
		brain.manual_update(0.05)
	check(not brain.is_blending(), "Brain finishes interrupted blend to VCamC")
	check(out_cam.global_position.distance_to(Vector3(0.0, 10.0, 0.0)) < 1e-3, "Brain settles cleanly on VCamC")

	# Reverse blend back to A shortens duration proportionally
	vcam_c.vcam_active = false
	vcam_a.priority = 20
	vcam_b.priority = 10
	brain.cut_to(vcam_a)
	brain.manual_update(0.016)

	var recorded_durations: Array[float] = []
	brain.blend_started.connect(func(_from: Variant, _to: Variant, dur: float) -> void:
		recorded_durations.append(dur)
	)
	vcam_b.priority = 30
	brain.manual_update(0.3) # 30% of 1.0s blend A->B
	vcam_b.priority = 5      # Switch back to A mid-blend
	brain.manual_update(0.016)
	check(recorded_durations.size() >= 2, "Brain emitted blend_started for forward and reverse blends")
	if recorded_durations.size() >= 2:
		var fwd_dur: float = recorded_durations[0]
		var rev_dur: float = recorded_durations[1]
		check(rev_dur < fwd_dur and absf(rev_dur - 0.3) < 0.05,
			"Brain reverse blend back to A shortens duration (fwd=%.2f, rev=%.2f)" % [fwd_dur, rev_dur])

	host.queue_free()


func _test_third_person_follow() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var target := Node3D.new()
	target.position = Vector3.ZERO
	host.add_child(target)

	var vcam := VCam.new()
	vcam.follow_target = target
	var body := TPFollow.new()
	body.shoulder_offset = Vector3(0.5, 1.5, 0.0)
	body.vertical_arm_length = 0.0
	body.camera_distance = 2.0
	body.camera_side = 1.0
	body.side_switch_damp_time = 0.2
	body.damping = Vector3(0.05, 0.6, 0.25)
	body.avoid_obstacles = false
	vcam.body = body
	host.add_child(vcam)

	var st_right := vcam.update_camera_state(Vector3.UP, 0.016)
	check(st_right.raw_position.x > 0.4, "ThirdPersonFollow3D right shoulder sits at +X (%.3f)" % st_right.raw_position.x)

	# Shoulder swap right -> left
	body.swap_shoulder()
	check(is_equal_approx(body.camera_side, 0.0), "ThirdPersonFollow3D swap_shoulder toggles camera_side to 0.0")
	var st_mid := vcam.update_camera_state(Vector3.UP, 0.05)
	check(st_mid.raw_position.x < st_right.raw_position.x and st_mid.raw_position.x > -0.5,
		"ThirdPersonFollow3D shoulder swap transitions smoothly (mid x=%.3f)" % st_mid.raw_position.x)
	for _i in range(30):
		vcam.update_camera_state(Vector3.UP, 0.05)
	var st_left := vcam.get_camera_state()
	check(st_left.raw_position.x < -0.4, "ThirdPersonFollow3D converges to left shoulder -X (%.3f)" % st_left.raw_position.x)

	# 3-axis independent damping: X (0.05s) converges much faster than Y (0.6s)
	body.reset_camera_state()
	target.position = Vector3.ZERO
	var st0 := vcam.update_camera_state(Vector3.UP, 0.016)
	var start_pos: Vector3 = st0.raw_position
	target.position = Vector3(4.0, 4.0, 4.0)
	var st1 := vcam.update_camera_state(Vector3.UP, 0.05)
	var dx: float = st1.raw_position.x - start_pos.x
	var dy: float = st1.raw_position.y - start_pos.y
	var dz: float = st1.raw_position.z - start_pos.z
	check(dx > dz and dz > dy and dy > 0.0,
		"ThirdPersonFollow3D 3-axis damping respects per-axis rates (dx=%.2f > dz=%.2f > dy=%.2f)" % [dx, dz, dy])

	host.queue_free()


func _test_orbital_follow() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var target := Node3D.new()
	target.position = Vector3.ZERO
	host.add_child(target)

	var vcam := VCam.new()
	vcam.follow_target = target
	var orbital := Orbital.new()
	orbital.radius = 5.0
	orbital.yaw_deg = 0.0
	orbital.pitch_deg = -15.0
	orbital.input_accel_time = 0.01
	orbital.input_decel_time = 0.05
	orbital.recenter_enabled = true
	orbital.recenter_wait_time = 0.2
	orbital.recenter_time = 0.2
	orbital.recenter_pitch_deg = -15.0
	orbital.recenter_to_target_heading = true
	vcam.body = orbital
	host.add_child(vcam)

	vcam.update_camera_state(Vector3.UP, 0.016)
	orbital.apply_look_input(60.0, 20.0)
	for _i in range(5):
		vcam.update_camera_state(Vector3.UP, 0.02)
	check(absf(orbital.yaw_deg - 60.0) < 2.0, "OrbitalFollow3D rotates yaw toward look input (%.1f deg)" % orbital.yaw_deg)
	check(absf(orbital.pitch_deg - 5.0) < 2.0, "OrbitalFollow3D rotates pitch toward look input (%.1f deg)" % orbital.pitch_deg)

	# Idle wait then auto-recenter back toward target heading (0 deg) and recenter_pitch_deg (-15 deg)
	var saw_recentering: bool = false
	for _i in range(60):
		vcam.update_camera_state(Vector3.UP, 0.05)
		if orbital.get_recenter_state() == Orbital.RecenterState.RECENTERING:
			saw_recentering = true
	check(saw_recentering, "OrbitalFollow3D enters RECENTERING after idle wait")
	check(absf(orbital.yaw_deg) < 1.0 and absf(orbital.pitch_deg - (-15.0)) < 1.0,
		"OrbitalFollow3D auto-recenters to target heading (yaw=%.2f, pitch=%.2f)" % [orbital.yaw_deg, orbital.pitch_deg])

	host.queue_free()


func _test_follow_transposer() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var target := Node3D.new()
	target.position = Vector3.ZERO
	target.basis = Basis.from_euler(Vector3(deg_to_rad(30.0), deg_to_rad(90.0), 0.0), EULER_ORDER_YXZ)
	host.add_child(target)

	var vcam := VCam.new()
	vcam.follow_target = target
	var transposer := Transposer.new()
	transposer.follow_offset = Vector3(0.0, 0.0, 5.0)
	transposer.position_damping = Vector3.ZERO
	transposer.angular_damping = 0.0
	vcam.body = transposer
	host.add_child(vcam)

	# Mode 1: WORLD_SPACE ignores target rotation
	transposer.binding_mode = Transposer.BindingMode.WORLD_SPACE
	transposer.reset_camera_state()
	var st_world := vcam.update_camera_state(Vector3.UP, 0.016)
	check(st_world.raw_position.distance_to(Vector3(0.0, 0.0, 5.0)) < 1e-3,
		"FollowTransposer3D WORLD_SPACE keeps world offset (got %s)" % str(st_world.raw_position))

	# Mode 2: LOCK_TO_TARGET_WITH_WORLD_UP follows yaw (90 deg -> +X) but ignores pitch (y == 0)
	transposer.binding_mode = Transposer.BindingMode.LOCK_TO_TARGET_WITH_WORLD_UP
	transposer.reset_camera_state()
	var st_up := vcam.update_camera_state(Vector3.UP, 0.016)
	check(absf(st_up.raw_position.y) < 1e-3 and absf(st_up.raw_position.x - 5.0) < 0.05,
		"FollowTransposer3D LOCK_TO_TARGET_WITH_WORLD_UP follows yaw only (got %s)" % str(st_up.raw_position))

	# Mode 3: LOCK_TO_TARGET follows full 3D rotation including pitch (y != 0)
	transposer.binding_mode = Transposer.BindingMode.LOCK_TO_TARGET
	transposer.reset_camera_state()
	var st_full := vcam.update_camera_state(Vector3.UP, 0.016)
	check(absf(st_full.raw_position.y) > 1.5,
		"FollowTransposer3D LOCK_TO_TARGET follows full target pitch+yaw (y=%.2f)" % st_full.raw_position.y)

	host.queue_free()


func _test_rotation_composer() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, -10.0)
	host.add_child(target)

	var vcam := VCam.new()
	vcam.position = Vector3.ZERO
	vcam.look_at_target = target
	vcam.lens.fov = 60.0
	var comp := RotComposer.new()
	comp.dead_zone_enabled = true
	comp.dead_zone_size = Vector2(0.25, 0.25)
	comp.soft_zone_enabled = true
	comp.soft_zone_size = Vector2(0.5, 0.5)
	comp.damping = Vector2(1.5, 1.5)
	comp.lookahead_time = 0.0
	vcam.aim = comp
	host.add_child(vcam)

	var st0 := vcam.update_camera_state(Vector3.UP, 0.016)
	var q0: Quaternion = st0.raw_orientation

	# 1. DeadZone: slight target shift inside dead zone produces zero camera rotation
	target.position = Vector3(0.3, 0.1, -10.0)
	var st_dead := vcam.update_camera_state(Vector3.UP, 0.016)
	check(q0.angle_to(st_dead.raw_orientation) < 1e-4,
		"RotationComposer3D holds still inside DeadZone (angle=%.6f)" % q0.angle_to(st_dead.raw_orientation))

	# 2. SoftZone hard clamp: target jumps far right -> immediate hard clamp even with high damping
	target.position = Vector3(12.0, 0.0, -10.0)
	var st_soft := vcam.update_camera_state(Vector3.UP, 0.016)
	var turned_rad: float = q0.angle_to(st_soft.raw_orientation)
	check(turned_rad > 0.2, "RotationComposer3D hard-clamps target at SoftZone edge (turned=%.3f rad)" % turned_rad)

	# 3. Lookahead: moving target aims ahead of current target position
	comp.reset_camera_state()
	comp.dead_zone_enabled = false
	comp.damping = Vector2.ZERO
	comp.lookahead_time = 0.5
	comp.lookahead_smoothing = 0.0
	target.position = Vector3(0.0, 0.0, -10.0)
	vcam.update_camera_state(Vector3.UP, 0.05)
	target.position = Vector3(1.0, 0.0, -10.0) # velocity = +20 m/s on +X -> lookahead +10m
	var st_la := vcam.update_camera_state(Vector3.UP, 0.05)
	var cam_fwd: Vector3 = (st_la.raw_orientation * Vector3.FORWARD).normalized()
	var dir_to_now: Vector3 = (target.position - vcam.position).normalized()
	check(cam_fwd.x > dir_to_now.x + 0.15,
		"RotationComposer3D Lookahead leads moving target (fwd.x=%.3f > now.x=%.3f)" % [cam_fwd.x, dir_to_now.x])

	host.queue_free()


func _test_hard_look_at() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var target := Node3D.new()
	target.position = Vector3(3.0, 1.5, -4.0)
	host.add_child(target)

	var vcam := VCam.new()
	vcam.position = Vector3(0.0, 0.0, 5.0)
	vcam.look_at_target = target
	vcam.aim = HardLook.new()
	host.add_child(vcam)

	var st := vcam.update_camera_state(Vector3.UP, 0.016)
	var fwd: Vector3 = (st.raw_orientation * Vector3.FORWARD).normalized()
	var expected_dir: Vector3 = (target.position - vcam.position).normalized()
	check(fwd.dot(expected_dir) > 0.9999, "HardLookAt3D aims accurately at target (dot=%.6f)" % fwd.dot(expected_dir))

	# Collinearity guard: target directly overhead parallel to Vector3.UP
	target.position = Vector3(0.0, 15.0, 5.0)
	var st_up := vcam.update_camera_state(Vector3.UP, 0.016)
	var q_up: Quaternion = st_up.raw_orientation
	var fwd_up: Vector3 = (q_up * Vector3.FORWARD).normalized()
	check(q_up.is_finite() and is_equal_approx(q_up.length(), 1.0) and fwd_up.dot(Vector3.UP) > 0.999,
		"HardLookAt3D handles collinear up-vector safely without NaN")

	host.queue_free()


func _test_impulse_pipeline() -> void:
	ImpulseBus.clear_all()
	var host := Node3D.new()
	root.add_child(host)

	var src := ImpulseSrc.new()
	src.position = Vector3.ZERO
	src.default_velocity = Vector3(0.0, -1.0, 0.0)
	src.impact_radius = 1.0
	src.dissipation_distance = 10.0
	src.attack_time = 0.0
	src.sustain_time = 0.15
	src.decay_time = 0.20
	src.trauma_amount = 0.8
	host.add_child(src)

	src.generate_impulse()
	check(ImpulseBus.get_active_count() == 1, "ImpulseSource3D emits active event to CameraImpulseBus")

	# Distance attenuation: near (0.5m) > mid (6m) > far (15m == 0)
	var s_near: Dictionary = ImpulseBus.sample_at(Vector3(0.5, 0.0, 0.0))
	var s_mid: Dictionary = ImpulseBus.sample_at(Vector3(6.0, 0.0, 0.0))
	var s_far: Dictionary = ImpulseBus.sample_at(Vector3(15.0, 0.0, 0.0))
	var t_near: float = float(s_near["trauma_add"])
	var t_mid: float = float(s_mid["trauma_add"])
	var t_far: float = float(s_far["trauma_add"])
	check(t_near > t_mid and t_mid > 0.0 and is_equal_approx(t_far, 0.0),
		"CameraImpulseBus distance attenuation (near=%.2f > mid=%.2f > far=%.2f)" % [t_near, t_mid, t_far])

	# ImpulseListener3D absorbs trauma & decays cleanly
	var vcam := VCam.new()
	vcam.position = Vector3(0.5, 0.0, 0.0)
	var listener := ImpulseLst.new()
	listener.trauma_decay_rate = 2.0
	vcam.extensions = [listener]
	host.add_child(vcam)

	var st_hit := vcam.update_camera_state(Vector3.UP, 0.016)
	var peak_trauma: float = listener.get_trauma()
	check(peak_trauma > 0.7, "ImpulseListener3D absorbs impulse trauma (%.2f)" % peak_trauma)
	check(st_hit.position_correction.length() > 0.01, "ImpulseListener3D applies positional impulse kick")

	ImpulseBus.clear_all()
	vcam.update_camera_state(Vector3.UP, 0.2)
	var mid_trauma: float = listener.get_trauma()
	check(mid_trauma < peak_trauma and mid_trauma > 0.0,
		"ImpulseListener3D decays trauma over time (%.2f -> %.2f)" % [peak_trauma, mid_trauma])
	for _i in range(20):
		vcam.update_camera_state(Vector3.UP, 0.05)
	check(is_equal_approx(listener.get_trauma(), 0.0), "ImpulseListener3D decays trauma back to 0.0")

	host.queue_free()


func _test_target_group() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var a := Node3D.new()
	a.position = Vector3(0.0, 0.0, 0.0)
	var b := Node3D.new()
	b.position = Vector3(4.0, 0.0, 0.0)
	host.add_child(a)
	host.add_child(b)

	var grp := TGroup.new()
	grp.auto_refresh = false
	host.add_child(grp)
	grp.add_member(a, 1.0, 0.5)
	grp.add_member(b, 3.0, 1.0)
	grp.refresh()

	# Weighted centroid = (0*1 + 4*3) / 4 = (3, 0, 0)
	check(grp.centroid.distance_to(Vector3(3.0, 0.0, 0.0)) < 1e-4,
		"TargetGroup3D weighted centroid == (3,0,0) (got %s)" % str(grp.centroid))
	# Bounding radius = max(dist(3,0)+0.5, dist(3,4)+1.0) = max(3.5, 2.0) = 3.5
	check(absf(grp.bounding_radius - 3.5) < 1e-4,
		"TargetGroup3D bounding_radius == 3.5 (got %.3f)" % grp.bounding_radius)

	host.queue_free()


func _test_camera_confiner() -> void:
	var host := Node3D.new()
	root.add_child(host)

	var vcam := VCam.new()
	vcam.position = Vector3(20.0, -4.0, 15.0)
	var confiner := Confiner.new()
	confiner.bounds = AABB(Vector3(-5.0, 0.0, -5.0), Vector3(10.0, 6.0, 10.0))
	confiner.margin = 0.5
	confiner.damping = 0.0
	vcam.extensions = [confiner]
	host.add_child(vcam)

	var st := vcam.update_camera_state(Vector3.UP, 0.016)
	var final_pos: Vector3 = st.get_final_position()
	check(final_pos.distance_to(Vector3(4.5, 0.5, 4.5)) < 1e-4,
		"CameraConfiner3D clamps position inside AABB with margin (got %s)" % str(final_pos))

	host.queue_free()
