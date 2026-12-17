extends SceneTree
## Headless verification suite for RollingBarrelProp (Round 1 + Round 2):
##   1. Geometry, CylinderShape3D orientation, whitebox_preserve meta, UPRIGHT stability
##   2. Dual-state tip_over(push_dir) -> HORIZONTAL transition & 0.18s cubic-out visual tween
##   3. Single-axis acrobatic pedal drive, angular velocity formula, slow yaw steering & audio telemetry
##   4. Downhill slope rolling & high-speed obstacle impact detection
##   5. Upright clearance probe (`can_stand_up()`) under low ceiling / tight wall & open-floor stand_up()
##   6. Barrel variants (`empty` 14kg / `water` 45kg / `powder` 28kg) & visual/audio differentiation

const RollingBarrelScript := preload("res://interactables/props/rolling_barrel/RollingBarrel.gd")

var _failures: Array[String] = []
var _checks: int = 0


class ImpactTargetStub extends StaticBody3D:
	var hit_count: int = 0
	var last_speed: float = 0.0
	var last_dir: Vector3 = Vector3.ZERO
	var last_barrel: Object = null

	func on_barrel_impact(barrel: Object, impact_speed: float, impulse_dir: Vector3) -> void:
		hit_count += 1
		last_barrel = barrel
		last_speed = impact_speed
		last_dir = impulse_dir


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _assert_true(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures.append("FAIL: " + label)
		printerr("  [FAIL] " + label)
	else:
		print("  [PASS] " + label)


func _assert_near(a: float, b: float, eps: float, label: String) -> void:
	_assert_true(absf(a - b) <= eps, "%s (got=%.4f expected=%.4f eps=%.4f)" % [label, a, b, eps])


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _make_static_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	parent.add_child(body)
	return body


func _run_all_tests() -> void:
	print("=== RollingBarrelProp Round 2 Verification ===")

	var world := Node3D.new()
	world.name = "RollingBarrelTestWorld"
	root.add_child(world)

	# Flat warehouse floor (top surface at y = 0.0)
	_make_static_box(world, "WarehouseFloor", Vector3(60.0, 1.0, 60.0), Vector3(0.0, -0.5, 0.0))

	# Spawn primary barrel standing upright on floor (center y = 0.45 -> bottom at 0.0, top at 0.90)
	var barrel: RollingBarrelScript = RollingBarrelScript.new()
	barrel.name = "TestBarrel"
	barrel.barrel_variant = "powder"
	barrel.position = Vector3(0.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 0.0)
	world.add_child(barrel)

	var state_events: Array[Array] = []
	barrel.state_changed.connect(func(new_s: int, prev_s: int) -> void:
		state_events.append([new_s, prev_s])
	)

	await _step_physics(6)

	# ── 1. Geometry, CylinderShape3D & Initial UPRIGHT State ────────────────
	print("[1/6] Geometry, CylinderShape3D & UPRIGHT State")
	_assert_near(barrel.get_diameter(), 0.64, 1e-4, "Diameter is 0.64m")
	_assert_near(barrel.get_radius(), 0.32, 1e-4, "Radius is 0.32m")
	_assert_near(barrel.get_height(), 0.90, 1e-4, "Height is 0.90m")
	_assert_true(barrel.is_upright(), "Initial state is UPRIGHT")
	_assert_true(not barrel.is_rideable(), "UPRIGHT barrel is not rideable")
	_assert_true(barrel.is_in_group(&"pushable"), "Barrel is in pushable group")
	_assert_true(not barrel.is_in_group(&"rideable_ball"), "UPRIGHT barrel is not in rideable_ball group")
	_assert_true(barrel.axis_lock_angular_x and barrel.axis_lock_angular_z, "UPRIGHT angular X/Z locked")
	_assert_true(not bool(barrel.get_push_profile().get("rollable", true)), "UPRIGHT push profile rollable=false")
	_assert_near(barrel.global_position.y + barrel.get_half_height(), 0.90, 0.03, "UPRIGHT top platform at 0.90m")

	var col := barrel.get_node_or_null("BarrelCollision") as CollisionShape3D
	_assert_true(col != null and col.shape is CylinderShape3D, "Has CylinderShape3D collision")
	if col != null and col.shape is CylinderShape3D:
		var cyl := col.shape as CylinderShape3D
		_assert_near(cyl.radius, 0.32, 1e-4, "CylinderShape3D radius == 0.32")
		_assert_near(cyl.height, 0.90, 1e-4, "CylinderShape3D height == 0.90")
		_assert_true(col.position.is_zero_approx() and col.rotation.is_zero_approx(), "CylinderShape3D centered at origin")

	var vroot := barrel.get_node_or_null("VisualRoot") as Node3D
	_assert_true(vroot != null and bool(vroot.get_meta(&"whitebox_preserve", false)), "VisualRoot has whitebox_preserve meta")
	var hoop_count := 0
	var rivet_count := 0
	var lid_count := 0
	var all_preserved := true
	if vroot != null:
		for child in vroot.get_children():
			if child is MeshInstance3D:
				if not bool(child.get_meta(&"whitebox_preserve", false)):
					all_preserved = false
				var cname := String(child.name)
				if cname.begins_with("IronHoop_"):
					hoop_count += 1
				elif cname.begins_with("Rivet_"):
					rivet_count += 1
				elif cname.begins_with("RecessedLid_"):
					lid_count += 1
	_assert_true(all_preserved, "All visual MeshInstance3D nodes have whitebox_preserve")
	_assert_true(hoop_count == 3, "Visual has 3 iron hoops (got=%d)" % hoop_count)
	_assert_true(rivet_count == 24, "Visual has 24 iron rivets across 3 hoops (got=%d)" % rivet_count)
	_assert_true(lid_count == 2, "Visual has 2 recessed oak lids (got=%d)" % lid_count)

	# ── 2. Tip Over -> HORIZONTAL Transition & 0.18s Visual Tween ───────────
	print("[2/6] tip_over() -> HORIZONTAL Transition & 0.18s Visual Tween")
	var pre_tip_y := barrel.global_position.y
	var tip_dir := Vector3(0.0, 0.0, -1.0)
	var tipped := barrel.tip_over(tip_dir)
	_assert_true(tipped, "tip_over(Vector3.FORWARD) returned true")
	_assert_true(not barrel.tip_over(tip_dir), "Duplicate tip_over() returns false")
	_assert_true(barrel.is_horizontal(), "State is HORIZONTAL after tip_over")
	_assert_true(barrel.is_rideable(), "HORIZONTAL barrel is rideable")
	_assert_true(barrel.is_in_group(&"rideable_ball"), "HORIZONTAL barrel joined rideable_ball group")
	_assert_true(not barrel.axis_lock_angular_x and not barrel.axis_lock_angular_z, "HORIZONTAL angular locks released")
	_assert_true(bool(barrel.get_push_profile().get("rollable", false)), "HORIZONTAL push profile rollable=true")
	_assert_near(barrel.global_position.y, pre_tip_y - (0.45 - 0.32), 0.02, "Center Y dropped by 0.13m to rest on radius")
	_assert_near(absf(barrel.global_basis.y.y), 0.0, 0.02, "Cylinder symmetry axis (local +Y) lies horizontal")
	_assert_true(barrel.get_roll_forward().dot(tip_dir) > 0.99, "Roll forward aligns with push_dir")
	_assert_true(state_events.size() == 1 and state_events[0][0] == int(RollingBarrelScript.BarrelState.HORIZONTAL), "state_changed emitted HORIZONTAL")
	_assert_true(barrel.get_current_action_id() == barrel.get_stand_action_id(), "Interactable switched to stand_barrel action")

	# Verify 0.18s visual tween starts smoothly from previous pose and settles to identity
	_assert_true(barrel.is_transitioning_visual(), "0.18s visual tween running immediately after tip_over")
	_assert_true(vroot != null and not vroot.quaternion.is_equal_approx(Quaternion.IDENTITY), "VisualRoot starts offset for seamless cubic-out transition")
	# Wait > 0.22s in wall/process time for tween completion
	await create_timer(0.26).timeout
	_assert_true(not barrel.is_transitioning_visual(), "Visual tween finished after 0.26s")
	_assert_true(vroot != null and vroot.quaternion.is_equal_approx(Quaternion.IDENTITY), "VisualRoot quaternion settled to IDENTITY")
	_assert_true(vroot != null and vroot.position.length() < 0.002, "VisualRoot position settled to ZERO")

	# ── 3. Single-Axis Pedal Drive, Angular Formula & Audio Telemetry ───────
	print("[3/6] Single-Axis Acrobatic Pedal Drive, Angular Formula & Audio Telemetry")
	var prof := barrel.get_ride_profile()
	var required_keys: Array[String] = [
		"max_speed", "sprint_speed", "accel", "brake", "turn_accel",
		"coast_damp", "mount_time", "cam_height_bonus", "cam_arm_bonus", "pedal_anim_scale"
	]
	var has_all_keys := true
	for k in required_keys:
		if not prof.has(k):
			has_all_keys = false
	_assert_true(has_all_keys, "get_ride_profile() has all Ball.gd / ShoulderPlayer3D keys")

	await _step_physics(4)
	_assert_true(barrel.is_grounded_for_ride(), "HORIZONTAL barrel grounded for ride")

	var dt := 1.0 / 60.0
	for _i in range(45):
		barrel.apply_pedal_drive(tip_dir, false, dt)
		await physics_frame

	var axle_after := barrel.get_barrel_axle()
	var fwd_after := barrel.get_roll_forward()
	var v_horiz := Vector3(barrel.linear_velocity.x, 0.0, barrel.linear_velocity.z)
	var v_roll := v_horiz.dot(fwd_after)
	var v_lat := absf(v_horiz.dot(axle_after))
	var expected_omega_spin := v_roll / barrel.get_radius()
	var actual_omega_spin := barrel.angular_velocity.dot(axle_after)
	var wobble_omega := absf(barrel.angular_velocity.dot(fwd_after))

	_assert_true(v_roll > 2.2, "Pedal drive accelerated along roll_fwd (v_roll=%.2f)" % v_roll)
	_assert_true(v_lat < 0.08, "Lateral slip along axle tightly suppressed (v_lat=%.4f)" % v_lat)
	_assert_near(actual_omega_spin, expected_omega_spin, 0.25, "Single-axis no-slip omega == v_roll / r")
	_assert_true(wobble_omega < 0.25, "Wobble angular velocity around roll_fwd stays near zero (%.4f)" % wobble_omega)

	# Audio telemetry while actively rolling
	var audio_roll := barrel.get_rolling_audio_params()
	_assert_true(bool(audio_roll.get("active", false)), "Rolling audio telemetry active during pedal roll")
	_assert_true(str(audio_roll.get("audio_material", "")) == "powder_keg", "Audio material matches powder variant")
	_assert_true(float(audio_roll.get("spin_speed", 0.0)) > 6.0, "Audio spin_speed reflects rolling angular velocity (%.2f)" % float(audio_roll.get("spin_speed", 0.0)))
	_assert_true(float(audio_roll.get("volume_db", -40.0)) > -20.0, "Audio volume_db rises with speed (%.2f dB)" % float(audio_roll.get("volume_db", -40.0)))
	_assert_true(float(audio_roll.get("hoop_clatter", 0.0)) > 0.2, "Audio hoop_clatter active while rolling (%.2f)" % float(audio_roll.get("hoop_clatter", 0.0)))

	# Slow steering check under diagonal wish input (left-forward)
	var fwd_before_steer := barrel.get_roll_forward()
	var steer_wish := Vector3(-0.7, 0.0, -0.7).normalized()
	for _i in range(30):
		barrel.apply_pedal_drive(steer_wish, false, dt)
		await physics_frame
	var fwd_after_steer := barrel.get_roll_forward()
	var yaw_delta := acos(clampf(fwd_before_steer.dot(fwd_after_steer), -1.0, 1.0))
	_assert_true(yaw_delta > 0.10 and yaw_delta < 0.85, "Slow controlled yaw steering turned smoothly (rad=%.3f)" % yaw_delta)
	_assert_near(absf(barrel.global_basis.y.y), 0.0, 0.08, "Barrel stayed horizontal during steering")

	# Coast damping check with zero input
	var speed_before_coast := Vector2(barrel.linear_velocity.x, barrel.linear_velocity.z).length()
	for _i in range(45):
		barrel.apply_pedal_drive(Vector3.ZERO, false, dt)
		await physics_frame
	var speed_after_coast := Vector2(barrel.linear_velocity.x, barrel.linear_velocity.z).length()
	_assert_true(speed_after_coast < speed_before_coast * 0.65, "Coast damping slowed barrel (%.2f -> %.2f)" % [speed_before_coast, speed_after_coast])

	# ── 4. Downhill Slope Roll & Obstacle Impact ────────────────────────────
	print("[4/6] Downhill Slope Rolling & Obstacle Impact")
	var ramp_angle_deg := -18.0
	_make_static_box(world, "DockRamp", Vector3(12.0, 0.5, 4.0), Vector3(15.0, 1.45, 0.0), Vector3(0.0, 0.0, ramp_angle_deg))

	var target := ImpactTargetStub.new()
	target.name = "WoodenBarricade"
	target.collision_layer = 1
	target.collision_mask = 0
	target.position = Vector3(19.6, 0.8, 0.0)
	var t_col := CollisionShape3D.new()
	var t_box := BoxShape3D.new()
	t_box.size = Vector3(0.8, 1.6, 4.0)
	t_col.shape = t_box
	target.add_child(t_col)
	world.add_child(target)

	var ramp_barrel: RollingBarrelScript = RollingBarrelScript.new()
	ramp_barrel.name = "RampBarrel"
	ramp_barrel.barrel_variant = "water"
	ramp_barrel.position = Vector3(10.8, 3.60, 0.0)
	world.add_child(ramp_barrel)

	var impact_signal_count := [0]
	var max_impact_speed := [0.0]
	ramp_barrel.impact_detected.connect(func(spd: float, _col: Object) -> void:
		impact_signal_count[0] += 1
		max_impact_speed[0] = maxf(max_impact_speed[0], spd)
	)

	await _step_physics(2)
	ramp_barrel.tip_over(Vector3.RIGHT)
	ramp_barrel.apply_roll_impulse(Vector3.RIGHT, 1.8)

	var peak_downhill_speed := 0.0
	var max_tilt_y := 0.0
	for _i in range(240):
		await physics_frame
		var spd := Vector2(ramp_barrel.linear_velocity.x, ramp_barrel.linear_velocity.z).length()
		peak_downhill_speed = maxf(peak_downhill_speed, spd)
		max_tilt_y = maxf(max_tilt_y, absf(ramp_barrel.global_basis.y.y))
		if target.hit_count > 0:
			break

	_assert_true(peak_downhill_speed > 3.2, "Downhill barrel gained high speed (peak=%.2f m/s)" % peak_downhill_speed)
	_assert_true(max_tilt_y < 0.25, "Downhill barrel stayed horizontal without tumbling (max_tilt_y=%.3f)" % max_tilt_y)
	_assert_true(impact_signal_count[0] > 0, "impact_detected signal fired on obstacle hit (speed=%.2f)" % max_impact_speed[0])
	_assert_true(target.hit_count > 0, "Obstacle on_barrel_impact() callback triggered (speed=%.2f)" % target.last_speed)

	# ── 5. Upright Clearance Check (`can_stand_up()`) & stand_up() ──────────
	print("[5/6] Upright Clearance Probe (Low Ceiling & Tight Corner) & stand_up()")
	# Low corridor ceiling: bottom face at y = 0.74m (< 0.90m upright height, > 0.64m horizontal diameter)
	_make_static_box(world, "LowCeiling", Vector3(4.0, 0.4, 4.0), Vector3(-12.0, 0.94, 0.0))
	var low_barrel: RollingBarrelScript = RollingBarrelScript.new()
	low_barrel.name = "LowCorridorBarrel"
	low_barrel.initial_state = RollingBarrelScript.BarrelState.HORIZONTAL
	low_barrel.position = Vector3(-12.0, RollingBarrelScript.BARREL_RADIUS, 0.0)
	world.add_child(low_barrel)

	# Side overhanging dock shelf/beam at y in [0.70, 1.10] protruding into upright side radius
	# (clear of the 0.64m horizontal barrel underneath, but clips the 0.90m upright silhouette)
	_make_static_box(world, "TightCornerShelf", Vector3(0.4, 0.4, 4.0), Vector3(-18.38, 0.90, 0.0))
	var corner_barrel: RollingBarrelScript = RollingBarrelScript.new()
	corner_barrel.name = "CornerBarrel"
	corner_barrel.initial_state = RollingBarrelScript.BarrelState.HORIZONTAL
	corner_barrel.position = Vector3(-18.0, RollingBarrelScript.BARREL_RADIUS, 0.0)
	world.add_child(corner_barrel)

	await _step_physics(4)
	_assert_true(not low_barrel.can_stand_up(), "can_stand_up() returns false under 0.74m low ceiling")
	_assert_true(not low_barrel.stand_up(), "stand_up() blocked under low ceiling (no ceiling clip)")
	_assert_true(low_barrel.is_horizontal(), "Low-ceiling barrel remains HORIZONTAL after blocked stand_up()")
	_assert_true(not corner_barrel.can_stand_up(), "can_stand_up() returns false when side wall clips upright radius")
	_assert_true(not corner_barrel.stand_up(), "stand_up() blocked in tight wall corner")

	# Open-floor stand_up() on primary barrel (also verify re-entrant tween safety)
	_assert_true(barrel.can_stand_up(), "can_stand_up() returns true on open warehouse floor")
	var pre_stand_y := barrel.global_position.y
	var stood := barrel.stand_up()
	_assert_true(stood, "stand_up() returned true on open floor")
	_assert_true(not barrel.stand_up(), "Duplicate stand_up() returns false")
	_assert_true(barrel.is_upright(), "State restored to UPRIGHT")
	_assert_true(not barrel.is_rideable(), "Restored UPRIGHT barrel is not rideable")
	_assert_true(not barrel.is_in_group(&"rideable_ball"), "Removed from rideable_ball group")
	_assert_true(barrel.global_basis.y.dot(Vector3.UP) > 0.99, "Cylinder axis restored to Vector3.UP")
	_assert_near(barrel.global_position.y, pre_stand_y + (0.45 - 0.32), 0.02, "Center Y lifted by 0.13m")
	_assert_true(barrel.linear_velocity.length() < 0.01 and barrel.angular_velocity.length() < 0.01, "Velocities zeroed on stand_up")
	_assert_true(barrel.axis_lock_angular_x and barrel.axis_lock_angular_z, "UPRIGHT angular locks restored")
	_assert_true(state_events.size() == 2 and state_events[1][0] == int(RollingBarrelScript.BarrelState.UPRIGHT), "state_changed emitted UPRIGHT")
	_assert_true(barrel.get_current_action_id() == barrel.get_tip_action_id(), "Interactable switched back to tip_barrel action")

	# Re-entrant toggle mid-tween: tip_over -> immediate stand_up -> verify old tween cleaned & settles cleanly
	_assert_true(barrel.is_transitioning_visual(), "stand_up() started 0.18s visual tween")
	_assert_true(barrel.tip_over(Vector3.FORWARD), "Re-entrant tip_over() mid-tween succeeded")
	_assert_true(barrel.stand_up(), "Re-entrant stand_up() mid-tween succeeded")
	await create_timer(0.26).timeout
	_assert_true(not barrel.is_transitioning_visual(), "Re-entrant tween settled without leak")
	_assert_true(vroot != null and vroot.quaternion.is_equal_approx(Quaternion.IDENTITY), "VisualRoot clean IDENTITY after re-entrant transitions")

	var audio_upright := barrel.get_rolling_audio_params()
	_assert_true(not bool(audio_upright.get("active", true)), "Rolling audio inactive when UPRIGHT")

	# ── 6. Barrel Variants (`empty` / `water` / `powder`) ───────────────────
	print("[6/6] Barrel Variants (empty 14kg / water 45kg / powder 28kg)")
	var empty_b: RollingBarrelScript = RollingBarrelScript.new()
	empty_b.barrel_variant = "empty"
	empty_b.position = Vector3(0.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 6.0)
	world.add_child(empty_b)

	var water_b: RollingBarrelScript = RollingBarrelScript.new()
	water_b.barrel_variant = "water"
	water_b.position = Vector3(2.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 6.0)
	world.add_child(water_b)

	var powder_b: RollingBarrelScript = RollingBarrelScript.new()
	powder_b.barrel_variant = "powder"
	powder_b.position = Vector3(4.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 6.0)
	world.add_child(powder_b)

	await _step_physics(2)
	_assert_near(empty_b.mass, 14.0, 1e-3, "empty variant mass == 14kg")
	_assert_near(water_b.mass, 45.0, 1e-3, "water variant mass == 45kg")
	_assert_near(powder_b.mass, 28.0, 1e-3, "powder variant mass == 28kg")
	_assert_near(float(water_b.get_push_profile()["push_mass"]), 45.0, 1e-3, "water push_mass == 45kg")
	_assert_true(str(empty_b.get_rolling_audio_params()["audio_material"]) == "hollow_wood", "empty audio_material == hollow_wood")
	_assert_true(str(water_b.get_rolling_audio_params()["audio_material"]) == "water_slosh", "water audio_material == water_slosh")
	_assert_true(str(powder_b.get_rolling_audio_params()["audio_material"]) == "powder_keg", "powder audio_material == powder_keg")
	_assert_true(
		float(empty_b.get_rolling_audio_params()["pitch_scale"]) > float(powder_b.get_rolling_audio_params()["pitch_scale"])
		and float(powder_b.get_rolling_audio_params()["pitch_scale"]) > float(water_b.get_rolling_audio_params()["pitch_scale"]),
		"Variant pitch_scale ordering: empty > powder > water"
	)
	var empty_hb := empty_b.get_node_or_null("VisualRoot/HazardBand_Upper") as MeshInstance3D
	var water_hb := water_b.get_node_or_null("VisualRoot/HazardBand_Upper") as MeshInstance3D
	var powder_hb := powder_b.get_node_or_null("VisualRoot/HazardBand_Upper") as MeshInstance3D
	_assert_true(empty_hb != null and not empty_hb.visible, "empty variant hides hazard bands")
	_assert_true(water_hb != null and not water_hb.visible, "water variant hides hazard bands")
	_assert_true(powder_hb != null and powder_hb.visible, "powder variant shows vermilion hazard bands")

	# Round 3-5 checks: differentiated profiles, volatile impact, rapid variant switch, cached telemetry
	_assert_true(
		float(empty_b.get_push_profile()["max_push_speed"]) > float(powder_b.get_push_profile()["max_push_speed"])
		and float(powder_b.get_push_profile()["max_push_speed"]) > float(water_b.get_push_profile()["max_push_speed"]),
		"Push speed ordering: empty > powder > water"
	)
	_assert_true(powder_b.is_volatile_impact(2.5) and not powder_b.is_volatile_impact(1.2), "powder is_volatile_impact() threshold works")
	_assert_true(not empty_b.is_volatile_impact(10.0) and not water_b.is_volatile_impact(10.0), "empty/water are never volatile")

	# Rapid variant switching: zero VisualRoot leak
	var vr_before := empty_b.get_node_or_null("VisualRoot")
	for v in ["water", "powder", "empty", "water", "powder", "empty"]:
		empty_b.barrel_variant = v
	_assert_true(empty_b.get_node_or_null("VisualRoot") == vr_before, "Rapid variant switch reuses single VisualRoot (zero node leak)")
	_assert_near(empty_b.mass, 14.0, 1e-3, "Mass synced accurately after rapid variant switches")

	# Zero per-frame allocation check: audio telemetry & push profile reuse cached Dictionary
	var a1 := empty_b.get_rolling_audio_params()
	var a2 := empty_b.get_rolling_audio_params()
	_assert_true(is_same(a1, a2), "get_rolling_audio_params() reuses cached Dictionary (zero alloc)")
	_assert_true(is_same(empty_b.get_push_profile(), empty_b.get_push_profile()), "get_push_profile() reuses cached Dictionary")

	# ── 7. Rounds 6-8: Cross-Prop Emergence, Telemetry & Input Ergonomics ───
	print("[7/7] Rounds 6-8: Cross-Prop Protocol, Diegetic Telemetry & Input Ergonomics")
	_assert_true(empty_b.get_prop_kind() == &"rolling_barrel", "get_prop_kind() == &'rolling_barrel'")
	_assert_near(empty_b.get_effective_weight_kg(), 14.0, 1e-3, "empty get_effective_weight_kg() == 14.0")
	_assert_near(water_b.get_effective_weight_kg(), 45.0, 1e-3, "water get_effective_weight_kg() == 45.0")
	_assert_near(powder_b.get_effective_weight_kg(), 28.0, 1e-3, "powder get_effective_weight_kg() == 28.0")

	# Thrown prop impact on UPRIGHT empty barrel -> rocks upright, excites hollow resonance
	var dummy_thrower := Node3D.new()
	var dummy_thrown := Node3D.new()
	world.add_child(dummy_thrower)
	world.add_child(dummy_thrown)
	empty_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(2.4, 0.0, 0.0), empty_b.global_position, 4.0)
	_assert_true(empty_b.is_upright(), "UPRIGHT barrel stays upright on thrown impact")
	_assert_true(empty_b.is_transitioning_visual(), "UPRIGHT barrel plays visual rock impulse on thrown hit")
	var empty_tel1 := empty_b.get_interaction_telemetry()
	var empty_tel2 := empty_b.get_interaction_telemetry()
	_assert_true(is_same(empty_tel1, empty_tel2), "get_interaction_telemetry() reuses cached Dictionary (zero alloc)")
	_assert_true(is_same(empty_tel1["audio"], empty_b.get_rolling_audio_params()), "telemetry['audio'] reuses cached audio Dictionary")
	_assert_true(empty_tel1.get("kind") == &"rolling_barrel" and bool(empty_tel1.get("active", false)), "telemetry kind & active populated")
	_assert_true(float(empty_tel1.get("hollow_resonance", 0.0)) > 0.2, "empty barrel hollow wood resonance excited")
	_assert_true(float(empty_tel1.get("haptic_impulse", 0.0)) > 0.05, "haptic_impulse populated on knock")

	# Thrown prop impact on HORIZONTAL water barrel -> rolls forward & excites water slosh
	water_b.tip_over(Vector3.FORWARD)
	await _step_physics(2)
	water_b.linear_velocity = Vector3.ZERO
	water_b.angular_velocity = Vector3.ZERO
	water_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(0.0, 0.0, -4.5), water_b.global_position, 8.0)
	await _step_physics(2)
	_assert_true(Vector2(water_b.linear_velocity.x, water_b.linear_velocity.z).length() > 0.4, "HORIZONTAL barrel rolls on thrown impact")
	_assert_true(float(water_b.get_interaction_telemetry().get("water_slosh", 0.0)) > 0.2, "water barrel slosh energy excited")

	# Powder barrel: non-lethal knock -> warning glint/tremor; lethal knock -> volatile_shock signal
	var shock_hits: Array[float] = []
	powder_b.volatile_shock.connect(func(spd: float, _src: Object, _pt: Vector3) -> void:
		shock_hits.append(spd)
	)
	powder_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(1.1, 0.0, 0.0), powder_b.global_position, 3.0)
	_assert_true(shock_hits.is_empty(), "Non-lethal powder knock does not emit volatile_shock")
	_assert_true(float(powder_b.get_interaction_telemetry().get("powder_tremor", 0.0)) > 0.2, "Non-lethal powder knock triggers tremor telemetry")
	powder_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(3.4, 0.0, 0.0), powder_b.global_position, 4.0)
	_assert_true(shock_hits.size() == 1 and shock_hits[0] >= 3.0, "High-speed thrown impact emits volatile_shock on powder barrel")

	# Round 8 Ergonomics: occupant standing on UPRIGHT step-stool blocks tip_over()
	var occupant := StaticBody3D.new()
	occupant.name = "PlayerStepStoolStub"
	occupant.collision_layer = 2
	occupant.collision_mask = 0
	occupant.position = Vector3(4.0, RollingBarrelScript.BARREL_HEIGHT + 0.12, 6.0)
	var occ_cs := CollisionShape3D.new()
	var occ_box := BoxShape3D.new()
	occ_box.size = Vector3(0.36, 0.24, 0.36)
	occ_cs.shape = occ_box
	occupant.add_child(occ_cs)
	world.add_child(occupant)
	await _step_physics(2)
	_assert_true(powder_b.has_occupant_on_top(), "has_occupant_on_top() detects player standing on 0.90m UPRIGHT barrel")
	_assert_true(not powder_b.can_tip_over(), "can_tip_over() returns false while occupant stands on top")
	_assert_true(not powder_b.tip_over(Vector3.FORWARD), "tip_over() blocked while player stands on top")

	# Round 8 Ergonomics: player riding/overlapping HORIZONTAL barrel blocks stand_up()
	occupant.position = Vector3(water_b.global_position.x, RollingBarrelScript.BARREL_RADIUS * 2.0 + 0.10, water_b.global_position.z)
	await _step_physics(2)
	_assert_true(not water_b.can_stand_up(), "can_stand_up() returns false while player occupies upright envelope")
	_assert_true(not water_b.stand_up(), "stand_up() blocked so player is never trapped")

	# ── 8. Round 9: Adversarial Stress & Corner-Case Hardening ──────────────
	print("[8/8] Round 9: Adversarial Stress & Corner-Case Hardening")
	var stress_b: RollingBarrelScript = RollingBarrelScript.new()
	stress_b.name = "StressBarrel"
	stress_b.barrel_variant = "powder"
	stress_b.position = Vector3(-6.0, RollingBarrelScript.BARREL_HALF_HEIGHT, 6.0)
	world.add_child(stress_b)
	await _step_physics(3)

	# 8a. NAN / INF / negative / zero / extreme inputs on on_thrown_prop_impact()
	var shock_stress := [0]
	stress_b.volatile_shock.connect(func(_spd: float, _src: Object, _pt: Vector3) -> void:
		shock_stress[0] += 1
	)
	stress_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(NAN, 0.0, 0.0), Vector3.ZERO, 5.0)
	stress_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(INF, 0.0, 0.0), Vector3.ZERO, 5.0)
	stress_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(5.0, 0.0, 0.0), Vector3.ZERO, -10.0)
	stress_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(5.0, 0.0, 0.0), Vector3.ZERO, 0.0)
	stress_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(5.0, 0.0, 0.0), Vector3.ZERO, NAN)
	_assert_true(shock_stress[0] == 0, "Invalid NAN/INF/non-positive-mass impacts rejected without volatile_shock")
	_assert_true(not stress_b.is_volatile_impact(NAN) and not stress_b.is_volatile_impact(INF), "is_volatile_impact rejects NAN/INF")

	# Extreme finite velocity (1e6 m/s) with NAN impact_point -> safely clamped, no INF/NAN explosion
	stress_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(1e6, 0.0, 0.0), Vector3(NAN, NAN, NAN), 10.0)
	await _step_physics(2)
	_assert_true(stress_b.global_position.is_finite() and stress_b.linear_velocity.is_finite(), "Extreme impact velocity keeps position & velocity finite")
	_assert_true(stress_b.linear_velocity.length() < 120.0, "Extreme impact velocity clamped cleanly (got=%.2f)" % stress_b.linear_velocity.length())
	_assert_true(shock_stress[0] == 1, "Clamped extreme impact still triggers volatile_shock safely")

	# 8b. Rapid tip_over() / stand_up() spam mid-transition tween (20 alternating toggles)
	stress_b.linear_velocity = Vector3.ZERO
	stress_b.angular_velocity = Vector3.ZERO
	for i in range(10):
		stress_b.tip_over(Vector3(NAN, 0.0, -1.0) if i == 0 else Vector3.FORWARD, true)
		stress_b.stand_up(true)
	await create_timer(0.24).timeout
	var stress_vr := stress_b.get_node_or_null("VisualRoot") as Node3D
	_assert_true(stress_b.global_transform.is_finite(), "Transform finite after 20x rapid mid-tween spam")
	_assert_true(stress_vr != null and stress_vr.quaternion.is_equal_approx(Quaternion.IDENTITY), "VisualRoot settled to IDENTITY after 20x spam")
	_assert_true(stress_vr != null and stress_vr.position.length() < 0.002, "VisualRoot position settled to ZERO after 20x spam")

	# 8c. Runtime barrel_variant switch clears stale powder tremor/glint & syncs mass
	stress_b.on_thrown_prop_impact(dummy_thrower, dummy_thrown, Vector3(1.2, 0.0, 0.0), stress_b.global_position, 4.0)
	_assert_true(float(stress_b.get_interaction_telemetry()["powder_tremor"]) > 0.1, "Powder tremor active before runtime variant switch")
	stress_b.barrel_variant = "water"
	_assert_near(stress_b.get_effective_weight_kg(), 45.0, 1e-3, "Runtime variant switch synced weight to 45kg")
	_assert_near(float(stress_b.get_interaction_telemetry()["powder_tremor"]), 0.0, 1e-4, "Runtime switch from powder cleared stale tremor")
	stress_b.barrel_mass = NAN
	_assert_near(stress_b.get_effective_weight_kg(), 45.0, 1e-3, "barrel_mass setter ignores NAN")

	# 8d. delta <= 0 / NAN / lag-spike clamping in apply_pedal_drive & _tick_diegetic_feedback
	stress_b.tip_over(Vector3.FORWARD, true)
	stress_b.apply_pedal_drive(Vector3(NAN, 0.0, -1.0), false, -0.5)
	stress_b.apply_pedal_drive(Vector3(NAN, 0.0, -1.0), false, 0.0)
	stress_b.apply_pedal_drive(Vector3(0.0, 0.0, -1.0), true, 12.0)
	stress_b.apply_roll_impulse(Vector3(NAN, 0.0, 0.0), INF)
	stress_b._tick_diegetic_feedback(null, -1.0)
	stress_b._tick_diegetic_feedback(null, 0.0)
	stress_b._tick_diegetic_feedback(null, NAN)
	stress_b._tick_diegetic_feedback(null, 15.0)
	_assert_true(stress_b.linear_velocity.is_finite() and stress_b.angular_velocity.is_finite(), "Velocities stay finite after invalid deltas & lag spikes")
	_assert_true(is_finite(float(stress_b.get_interaction_telemetry()["intensity"])), "Telemetry intensity stays finite after lag spikes")

	# ── Summary ─────────────────────────────────────────────────────────────
	print("=== Verification Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("ALL CHECKS PASSED")
		quit(0)
	else:
		for f in _failures:
			printerr(f)
		quit(1)
