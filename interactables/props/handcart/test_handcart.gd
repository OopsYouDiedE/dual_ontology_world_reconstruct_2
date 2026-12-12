extends SceneTree
## Headless Round 1 verification test for HandcartProp:
## Run with: godot --headless --script res://interactables/props/handcart/test_handcart.gd
## Verifies:
##  1) 1900s geometry, 3x2 40x40 crate layout, colliders, CargoDeckArea, and slope pitch unlock.
##  2) Push/Pull mode (`pushable`, `get_push_profile`, `begin_push`, `drive_cart`, NaN resilience).
##  3) Cargo velocity coupling (smooth tracking + realistic inertial slip on hard brake/impact).
##  4) Slope skateboard ride mode (`is_rideable`, `begin_ride`, `drive_ride` A/D/S/Space, `end_ride`).

const HandcartScript := preload("res://interactables/props/handcart/Handcart.gd")

var _failures: Array[String] = []
var _checks_passed: int = 0


func _init() -> void:
	call_deferred("_run_all_tests")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_checks_passed += 1
	else:
		var msg := "[FAIL] %s%s" % [label, (" -> " + detail) if not detail.is_empty() else ""]
		_failures.append(msg)
		push_error(msg)


func _run_all_tests() -> void:
	var stage := Node3D.new()
	stage.name = "HandcartTestStage"
	root.add_child(stage)

	# Flat ground plane so ground raycast probes hit real static collision
	var floor_body := StaticBody3D.new()
	floor_body.name = "TestFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(40.0, 1.0, 40.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	stage.add_child(floor_body)

	var cart := HandcartScript.new()
	cart.name = "TestHandcart"
	stage.add_child(cart)
	await physics_frame

	var mock_player := Node3D.new()
	mock_player.name = "MockPlayer"
	stage.add_child(mock_player)

	# ── 1. Geometry, Physics & Structure ─────────────────────────────────────
	_assert(cart.is_in_group(&"pushable"), "Group membership", "Expected cart in 'pushable' group")
	_assert(cart.is_in_group(&"handcart"), "Group membership", "Expected cart in 'handcart' group")
	_assert(not cart.axis_lock_angular_x, "Slope pitch unlocked", "axis_lock_angular_x must be false")

	var deck_size: Vector2 = cart.get_deck_size()
	_assert(deck_size.x >= 0.80 and deck_size.y >= 1.20, "Deck size fits 3x2 40x40 crates", "got %s" % str(deck_size))

	var slots: Array[Vector3] = cart.get_cargo_slot_local_positions()
	_assert(slots.size() == 6, "3x2 cargo slot count", "got %d" % slots.size())

	var deck_area: Area3D = cart.get_cargo_deck_area()
	_assert(is_instance_valid(deck_area) and deck_area.monitoring, "CargoDeckArea monitoring")
	_assert(cart.get_node_or_null("CartCol_Wheel_FL") != null and cart.get_node_or_null("CartCol_Wheel_RR") != null, "4-wheel colliders created")

	# ── 2. Push / Pull Mode & Wheel Spin ─────────────────────────────────────
	var prof_empty: Dictionary = cart.get_push_profile()
	_assert(not prof_empty.is_empty(), "Push profile non-empty")
	_assert(bool(prof_empty.get("rollable", true)) == false, "Push profile rollable=false (prevents sphere tumble)")
	_assert(bool(prof_empty.get("steerable", false)) == true, "Push profile steerable=true")

	var push_started_flag: Array[bool] = [false]
	cart.push_started.connect(func(_op: Node3D) -> void: push_started_flag[0] = true)
	_assert(cart.begin_push(mock_player), "begin_push returns true")
	_assert(push_started_flag[0] and cart.is_being_pushed(), "push_started signal & state")

	var dt := 1.0 / 60.0
	for _i in range(20):
		cart.drive_cart(Vector3.FORWARD, 0.0, false, dt)
		cart._physics_process(dt)

	var fwd_speed := -cart.linear_velocity.z
	_assert(fwd_speed > 1.0 and cart.linear_velocity.is_finite(), "Push accelerates forward smoothly", "fwd_speed=%.3f" % fwd_speed)
	_assert(absf(cart.get_wheel_spin_angle()) > 0.1, "Wheels rotate proportionally to speed", "spin=%.3f" % cart.get_wheel_spin_angle())

	# Test steering + NaN/Inf sanitization
	cart.drive_cart(Vector3(NAN, 0.0, INF), NAN, false, dt)
	cart._physics_process(dt)
	_assert(cart.linear_velocity.is_finite() and cart.angular_velocity.is_finite(), "NaN/Inf input sanitized safely")

	cart.drive_cart(Vector3.BACK, 0.6, false, dt)
	_assert(cart.angular_velocity.y < -0.05, "Turn input induces yaw rotation", "ang_y=%.3f" % cart.angular_velocity.y)

	cart.end_push()
	_assert(not cart.is_being_pushed(), "end_push clears push state")

	# ── 3. Cargo Stability Coupling & Inertial Slip ──────────────────────────
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	cart._prev_linear_vel_horiz = Vector3.ZERO

	var crate := RigidBody3D.new()
	crate.name = "MockCrate40"
	crate.mass = 8.0
	stage.add_child(crate)
	crate.global_position = cart.to_global(Vector3(0.0, cart.get_deck_top_y() + 0.20, 0.0))

	_assert(cart.register_cargo_body(crate), "register_cargo_body succeeds")
	_assert(cart.get_cargo_count() == 1, "cargo count == 1", "got %d" % cart.get_cargo_count())
	_assert(is_equal_approx(cart.get_cargo_mass(), 8.0), "cargo mass == 8.0", "got %.2f" % cart.get_cargo_mass())

	var prof_loaded: Dictionary = cart.get_push_profile()
	_assert(
		float(prof_loaded["max_push_speed"]) < float(prof_empty["max_push_speed"]),
		"Loaded cart max_push_speed scales down with cargo mass"
	)

	# Smooth acceleration: cargo should stay coupled closely to cart velocity
	cart.begin_push(mock_player)
	for _i in range(15):
		cart.drive_cart(Vector3.FORWARD, 0.0, false, dt)
		cart._physics_process(dt)

	var cart_v_smooth := Vector3(cart.linear_velocity.x, 0.0, cart.linear_velocity.z)
	var crate_v_smooth := Vector3(crate.linear_velocity.x, 0.0, crate.linear_velocity.z)
	var rel_err_smooth := (cart_v_smooth - crate_v_smooth).length()
	_assert(
		cart.get_last_cargo_coupling_ratio() >= 0.99 and rel_err_smooth < 0.25,
		"Smooth push couples cargo tightly",
		"ratio=%.2f rel_err=%.3f cart=%.2f crate=%.2f" % [cart.get_last_cargo_coupling_ratio(), rel_err_smooth, cart_v_smooth.length(), crate_v_smooth.length()]
	)
	cart.end_push()

	# Sudden wall impact / emergency stop: cart drops from 4.0 m/s to 0.0 m/s in 1 tick -> cargo must slip forward!
	cart.linear_velocity = Vector3(0.0, 0.0, -4.0)
	cart._prev_linear_vel_horiz = Vector3(0.0, 0.0, -4.0)
	crate.linear_velocity = Vector3(0.0, 0.0, -4.0)

	# Simulate instant wall stop
	cart.linear_velocity = Vector3.ZERO
	cart._physics_process(dt)
	var crate_fwd_after_crash := -crate.linear_velocity.z
	_assert(
		cart.get_last_cargo_coupling_ratio() < 0.5 and crate_fwd_after_crash > 2.5,
		"Hard impact triggers realistic cargo inertial slip",
		"ratio=%.3f crate_fwd=%.3f" % [cart.get_last_cargo_coupling_ratio(), crate_fwd_after_crash]
	)
	_assert(crate.linear_velocity.is_finite(), "Cargo velocity remains finite after impact")

	cart.unregister_cargo_body(crate)
	_assert(cart.get_cargo_count() == 0, "unregister_cargo_body clears cargo")

	# ── 3B. Round 2: Two-Tier Stacked Cargo Attenuation ──────────────────────
	var deck_y: float = cart.get_deck_top_y()
	_assert(is_equal_approx(cart.compute_cargo_tier_multiplier(deck_y + 0.20), 1.0), "Bottom tier multiplier == 1.0")
	_assert(is_equal_approx(cart.compute_cargo_tier_multiplier(deck_y + 0.60), 0.62), "Upper tier multiplier == 0.62")

	var bottom_crate := RigidBody3D.new()
	bottom_crate.name = "BottomCrate40"
	bottom_crate.mass = 8.0
	stage.add_child(bottom_crate)
	bottom_crate.global_position = cart.to_global(Vector3(0.0, deck_y + 0.20, 0.0))

	var top_crate := RigidBody3D.new()
	top_crate.name = "TopCrate40"
	top_crate.mass = 8.0
	stage.add_child(top_crate)
	top_crate.global_position = cart.to_global(Vector3(0.0, deck_y + 0.60, 0.0))

	_assert(cart.register_cargo_body(bottom_crate) and cart.register_cargo_body(top_crate), "Register 2-tier stacked crates")
	_assert(cart.get_cargo_count() == 2 and is_equal_approx(cart.get_cargo_mass(), 16.0), "2-tier cargo count & mass")

	# Sharp brake: cart drops from 3.0 -> 0.0 m/s in 1 tick; top tier must slip more (retain higher fwd speed)
	cart.linear_velocity = Vector3(0.0, 0.0, -3.0)
	cart._prev_linear_vel_horiz = Vector3(0.0, 0.0, -3.0)
	cart.angular_velocity = Vector3.ZERO
	bottom_crate.linear_velocity = Vector3(0.0, 0.0, -3.0)
	top_crate.linear_velocity = Vector3(0.0, 0.0, -3.0)

	cart.linear_velocity = Vector3.ZERO
	cart._physics_process(dt)
	var bottom_fwd := -bottom_crate.linear_velocity.z
	var top_fwd := -top_crate.linear_velocity.z
	_assert(
		top_fwd > bottom_fwd + 0.02 and bottom_crate.linear_velocity.is_finite() and top_crate.linear_velocity.is_finite(),
		"Upper tier retains more inertial slip on hard brake",
		"bottom_fwd=%.4f top_fwd=%.4f" % [bottom_fwd, top_fwd]
	)

	# Sharp turn: upper tier yaw follow lags naturally behind bottom tier
	cart.linear_velocity = Vector3.ZERO
	cart._prev_linear_vel_horiz = Vector3.ZERO
	cart.angular_velocity = Vector3(0.0, 2.0, 0.0)
	bottom_crate.angular_velocity = Vector3.ZERO
	top_crate.angular_velocity = Vector3.ZERO
	cart._physics_process(dt)
	_assert(
		absf(top_crate.angular_velocity.y) < absf(bottom_crate.angular_velocity.y) and absf(bottom_crate.angular_velocity.y) > 0.05,
		"Upper tier yaw coupling attenuated during sharp turn",
		"bottom_yaw=%.4f top_yaw=%.4f" % [bottom_crate.angular_velocity.y, top_crate.angular_velocity.y]
	)

	cart.unregister_cargo_body(bottom_crate)
	cart.unregister_cargo_body(top_crate)

	# ── 3C. Round 2: Dual-Axle Terrain Raycast Slope Crest Alignment ─────────
	# On flat floor: both axles grounded with UP normal
	cart.is_grounded()
	_assert(cart.is_front_grounded() and cart.is_rear_grounded(), "Dual-axle both grounded on flat floor")
	_assert(cart.get_ground_normal().dot(Vector3.UP) > 0.99, "Flat floor averaged normal is UP")

	# Build a slope crest seam at x=30 (outside TestFloor): rear axle on flat landing (z>0), front axle on 18-deg downhill ramp (z<0)
	var crest_landing := StaticBody3D.new()
	crest_landing.name = "CrestFlatLanding"
	crest_landing.collision_layer = 1
	crest_landing.collision_mask = 0
	var landing_col := CollisionShape3D.new()
	var landing_box := BoxShape3D.new()
	landing_box.size = Vector3(6.0, 1.0, 4.0)
	landing_col.shape = landing_box
	landing_col.position = Vector3(30.0, -0.5, 2.0)
	crest_landing.add_child(landing_col)
	stage.add_child(crest_landing)

	var ramp_angle := deg_to_rad(18.0)
	var crest_ramp := StaticBody3D.new()
	crest_ramp.name = "CrestDownhillRamp"
	crest_ramp.collision_layer = 1
	crest_ramp.collision_mask = 0
	var ramp_col := CollisionShape3D.new()
	var ramp_box := BoxShape3D.new()
	ramp_box.size = Vector3(6.0, 1.0, 4.0)
	ramp_col.shape = ramp_box
	# Place top surface of ramp meeting (30, 0, 0) and sloping down toward -Z
	crest_ramp.position = Vector3(30.0, 0.0, 0.0)
	crest_ramp.rotation = Vector3(-ramp_angle, 0.0, 0.0)
	ramp_col.position = Vector3(0.0, -0.5, -2.0)
	crest_ramp.add_child(ramp_col)
	stage.add_child(crest_ramp)

	# Place cart straddling the crest seam at (30.0, 0.02, 0.0)
	cart.freeze = true
	cart.global_transform = Transform3D(Basis.IDENTITY, Vector3(30.0, 0.02, 0.0))
	cart.freeze = false
	await physics_frame
	cart.is_grounded()
	var probe_state: Dictionary = cart.get_ground_probe_state()
	var avg_n: Vector3 = probe_state.get("normal", Vector3.UP)
	var crest_pitch: float = float(probe_state.get("crest_pitch_rad", 0.0))
	_assert(
		bool(probe_state.get("front_grounded", false)) and bool(probe_state.get("rear_grounded", false)),
		"Dual-axle both hit across slope crest seam",
		"state=%s" % str(probe_state)
	)
	_assert(
		avg_n.z < -0.05 and avg_n.y > 0.90,
		"Dual-axle averages flat rear normal & sloped front normal",
		"avg_n=%s" % str(avg_n)
	)
	_assert(
		crest_pitch < -0.02,
		"Dual-axle computes negative crest pitch across downhill seam",
		"crest_pitch=%.4f" % crest_pitch
	)

	# Return cart to flat origin for ride tests
	cart.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	await physics_frame

	# ── 4. Slope Skateboard / Coasting Ride Mode ─────────────────────────────
	_assert(cart.is_rideable(), "is_rideable() returns true")
	var ride_prof: Dictionary = cart.get_ride_profile()
	_assert(float(ride_prof.get("slope_max_speed", 0.0)) >= 10.0, "Ride profile supports slope speed")

	_assert(cart.begin_ride(mock_player), "begin_ride returns true")
	_assert(cart.is_being_ridden() and cart.get_rider() == mock_player, "Rider state tracked")

	# Simulate coasting down a 15-degree forward slope
	cart.linear_velocity = Vector3(0.0, 0.0, -1.0)
	cart.angular_velocity = Vector3.ZERO
	cart._grounded_cache = true
	cart._ground_normal_cache = Vector3(0.0, cos(deg_to_rad(15.0)), -sin(deg_to_rad(15.0))).normalized()

	var speed_before_slope := Vector2(cart.linear_velocity.x, cart.linear_velocity.z).length()
	var ride_res := {}
	for _i in range(25):
		ride_res = cart.drive_ride(0.0, 0.0, false, dt)
	var speed_after_slope := float(ride_res.get("speed", 0.0))
	_assert(
		speed_after_slope > speed_before_slope + 0.25,
		"Slope coasting accelerates cart downhill",
		"before=%.3f after=%.3f" % [speed_before_slope, speed_after_slope]
	)

	# A/D steering while riding
	cart.drive_ride(0.85, 0.0, false, dt)
	_assert(cart.angular_velocity.y < -0.1, "Ride A/D steer turns cart", "ang_y=%.3f" % cart.angular_velocity.y)

	# S braking while riding
	var speed_before_brake := Vector2(cart.linear_velocity.x, cart.linear_velocity.z).length()
	for _i in range(15):
		ride_res = cart.drive_ride(0.0, 1.0, false, dt)
	var speed_after_brake := float(ride_res.get("speed", 0.0))
	_assert(
		speed_after_brake < speed_before_brake - 0.5,
		"Ride S brake decelerates cart",
		"before=%.3f after=%.3f" % [speed_before_brake, speed_after_brake]
	)

	# Space jump dismount
	var dismount_res: Dictionary = cart.drive_ride(0.0, 0.0, true, dt)
	var launch_v: Vector3 = dismount_res.get("launch_velocity", Vector3.ZERO)
	_assert(bool(dismount_res.get("dismounted", false)), "Space triggers ride dismount")
	_assert(not cart.is_being_ridden(), "Rider cleared on dismount")
	_assert(launch_v.y > 3.0 and launch_v.is_finite(), "Dismount provides upward jump velocity", "launch=%s" % str(launch_v))

	# ── 5. Round 3: Lifecycle Hardening & Anti-Launch Clamp ──────────────────
	var temp_crate := RigidBody3D.new()
	temp_crate.name = "FreedMidwayCrate"
	temp_crate.mass = 8.0
	stage.add_child(temp_crate)
	temp_crate.global_position = cart.to_global(Vector3(0.0, deck_y + 0.20, 0.0))
	_assert(cart.register_cargo_body(temp_crate) and cart.get_cargo_count() == 1, "Register temp cargo for free test")
	temp_crate.queue_free()
	_assert(cart.get_cargo_count() == 0, "Queued-for-deletion cargo evicted immediately")

	# Anti-launch upward/horizontal/angular clamping
	cart.sleeping = false
	cart.linear_velocity = Vector3(0.0, 22.0, -30.0)
	cart.angular_velocity = Vector3(15.0, 12.0, -15.0)
	cart._physics_process(dt)
	var clamped_h := Vector2(cart.linear_velocity.x, cart.linear_velocity.z).length()
	_assert(
		cart.linear_velocity.y <= 4.21 and clamped_h <= 13.51,
		"Anti-launch clamps extreme upward & horizontal speed",
		"v=%s" % str(cart.linear_velocity)
	)
	_assert(
		absf(cart.angular_velocity.x) <= 5.51 and absf(cart.angular_velocity.y) <= 8.01 and absf(cart.angular_velocity.z) <= 5.51,
		"Anti-launch clamps extreme pitch/roll/yaw rates",
		"w=%s" % str(cart.angular_velocity)
	)

	# _exit_tree cleans up active push operator
	var disposable_cart := HandcartScript.new()
	stage.add_child(disposable_cart)
	var exit_ended: Array[bool] = [false]
	disposable_cart.push_ended.connect(func(_op: Node3D) -> void: exit_ended[0] = true)
	disposable_cart.begin_push(mock_player)
	stage.remove_child(disposable_cart)
	_assert(exit_ended[0] and not disposable_cart.is_being_pushed(), "_exit_tree releases active push operator")
	disposable_cart.queue_free()

	# ── 6. Round 4: Full-Load Feel, Audio Telemetry & Door-Wedge Mass ────────
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	cart._prev_linear_vel_horiz = Vector3.ZERO
	var wedge_empty: float = cart.get_wedge_resistance_mass()
	var full_crates: Array[RigidBody3D] = []
	for slot in slots:
		var c := RigidBody3D.new()
		c.mass = 8.0
		stage.add_child(c)
		c.global_position = cart.to_global(slot + Vector3(0.0, 0.20, 0.0))
		cart.register_cargo_body(c)
		full_crates.append(c)

	var prof_full: Dictionary = cart.get_push_profile()
	_assert(is_equal_approx(float(prof_full.get("load_factor", 0.0)), 1.0), "6x 40x40 crates reach full load_factor=1.0")
	_assert(
		float(prof_full["turn_speed"]) < float(prof_empty["turn_speed"]) and float(prof_full["brake_decel"]) < float(prof_empty["brake_decel"]),
		"Full 6-crate load reduces turn speed & increases braking inertia"
	)

	var wedge_full: float = cart.get_wedge_resistance_mass()
	cart.begin_ride(mock_player)
	var wedge_full_ridden: float = cart.get_wedge_resistance_mass()
	cart.end_ride(false)
	_assert(
		wedge_full > wedge_empty + 40.0 and wedge_full_ridden > wedge_full + 50.0,
		"Door-wedge resistance scales with cargo & rider mass",
		"empty=%.1f full=%.1f ridden=%.1f" % [wedge_empty, wedge_full, wedge_full_ridden]
	)

	# Audio telemetry on hard brake with cargo
	cart.linear_velocity = Vector3(0.0, 0.0, -3.5)
	cart._prev_linear_vel_horiz = Vector3(0.0, 0.0, -3.5)
	cart.angular_velocity = Vector3(0.0, 1.2, 0.0)
	var audio_roll: Dictionary = cart.get_cart_audio_params()
	_assert(
		float(audio_roll.get("plank_roll_gain", 0.0)) > 0.2 and float(audio_roll.get("iron_axle_creak", 0.0)) > 0.2,
		"Audio params report plank roll & iron axle creak during loaded turn",
		"audio=%s" % str(audio_roll)
	)
	cart.linear_velocity = Vector3.ZERO
	cart._physics_process(dt)
	var audio_brake: Dictionary = cart.get_cart_audio_params()
	_assert(
		float(audio_brake.get("cargo_scrape_gain", 0.0)) > 0.2,
		"Audio params spike cargo_scrape_gain on hard brake slip",
		"scrape=%.3f" % float(audio_brake.get("cargo_scrape_gain", 0.0))
	)

	for c in full_crates:
		cart.unregister_cargo_body(c)
		c.queue_free()

	# ── 7. Round 5: Sleep Short-Circuit ──────────────────────────────────────
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	cart._prev_linear_vel_horiz = Vector3.ZERO
	cart.sleeping = true
	var spin_before_sleep: float = cart.get_wheel_spin_angle()
	cart._physics_process(dt)
	_assert(is_equal_approx(cart.get_wheel_spin_angle(), spin_before_sleep), "Sleeping idle cart skips wheel spin work")

	# ── 8. Round 6: Cross-Prop Emergence, Thrown Impact & Rider Mount Hooks ──
	_assert(cart.get_prop_kind() == &"handcart", "get_prop_kind() == &'handcart'")

	# Thrown prop impact: empty cart rolls further than loaded cart + triggers rattle/haptic
	cart.sleeping = false
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	cart.on_thrown_prop_impact(mock_player, null, Vector3(0.0, 0.0, -8.0), cart.global_position, 6.0)
	var dv_empty_impact := -cart.linear_velocity.z
	var telem_impact: Dictionary = cart.get_interaction_telemetry()
	_assert(dv_empty_impact > 0.5, "Thrown prop impact imparts forward rolling impulse", "dv=%.3f" % dv_empty_impact)
	_assert(float(telem_impact.get("haptic_impulse", 0.0)) > 0.1, "Thrown prop impact triggers haptic impulse")
	_assert(float((telem_impact["audio"] as Dictionary).get("cargo_rattle", 0.0)) > 0.1, "Thrown prop impact triggers rattle")

	# Non-crate heavy/tall props (RollingBarrel + BrassMirror + Lantern) on deck & slope retention
	var barrel := RigidBody3D.new()
	barrel.name = "RollingBarrel"
	barrel.mass = 28.0
	stage.add_child(barrel)
	barrel.global_position = cart.to_global(Vector3(-0.20, deck_y + 0.35, -0.25))

	var mirror := RigidBody3D.new()
	mirror.name = "BrassMirror"
	mirror.mass = 18.0
	stage.add_child(mirror)
	mirror.global_position = cart.to_global(Vector3(0.20, deck_y + 0.90, 0.20))

	var lantern := RigidBody3D.new()
	lantern.name = "Lantern"
	lantern.mass = 2.0
	stage.add_child(lantern)
	lantern.global_position = cart.to_global(Vector3(0.0, deck_y + 0.16, 0.0))

	_assert(
		cart.register_cargo_body(barrel) and cart.register_cargo_body(mirror) and cart.register_cargo_body(lantern),
		"Non-crate props (Barrel/Mirror/Lantern) register cleanly on deck"
	)
	_assert(is_equal_approx(cart.get_cargo_mass(), 48.0), "Mixed non-crate cargo mass == 48.0", "got %.2f" % cart.get_cargo_mass())

	# Same thrown impact while loaded must produce noticeably smaller dv
	cart.linear_velocity = Vector3.ZERO
	cart.on_thrown_prop_impact(mock_player, null, Vector3(0.0, 0.0, -8.0), cart.global_position, 6.0)
	var dv_loaded_impact := -cart.linear_velocity.z
	_assert(
		dv_loaded_impact > 0.1 and dv_loaded_impact < dv_empty_impact * 0.65,
		"Thrown impact scales down with cargo load",
		"empty=%.3f loaded=%.3f" % [dv_empty_impact, dv_loaded_impact]
	)

	# On a 15-deg slope, tall BrassMirror & RollingBarrel remain tracked (not ejected)
	cart._grounded_cache = true
	cart._ground_normal_cache = Vector3(0.0, cos(deg_to_rad(15.0)), -sin(deg_to_rad(15.0))).normalized()
	cart.linear_velocity = Vector3(0.0, 0.0, -1.5)
	cart._prev_linear_vel_horiz = Vector3(0.0, 0.0, -1.5)
	cart._physics_process(dt)
	_assert(cart.get_cargo_count() == 3, "Tall/heavy non-crate props stay tracked on 15-deg slope", "count=%d" % cart.get_cargo_count())

	# Duck-typed ShoulderPlayer3D hooks: apply_rider_input & request_rider_dismount
	cart.linear_velocity = Vector3.ZERO
	cart.begin_push(mock_player)
	var push_hook_res: Dictionary = cart.apply_rider_input(Vector2(0.0, -1.0), false, true, dt)
	_assert(str(push_hook_res.get("mode", "")) == "push" and float(push_hook_res.get("speed", 0.0)) > 0.01, "apply_rider_input drives push mode")
	var push_dismount_v: Vector3 = cart.request_rider_dismount(mock_player)
	_assert(not cart.is_being_pushed() and push_dismount_v == Vector3.ZERO, "request_rider_dismount releases push cleanly")

	cart.begin_ride(mock_player)
	cart.linear_velocity = Vector3(0.0, 0.0, -4.0)
	var ride_hook_res: Dictionary = cart.apply_rider_input(Vector2(0.5, 1.0), false, true, dt)
	_assert(str(ride_hook_res.get("mode", "")) == "ride" and float(ride_hook_res.get("speed", 4.0)) < 4.0, "apply_rider_input brakes with Shift boost in ride mode")
	var ride_dismount_v: Vector3 = cart.request_rider_dismount(mock_player)
	_assert(not cart.is_being_ridden() and ride_dismount_v.y > 3.0, "request_rider_dismount launches rider on hop-off")

	# ── 9. Round 7: Juice, Visual Feedback & Zero-Alloc Telemetry ────────────
	cart.begin_push(mock_player)
	for _i in range(25):
		cart.drive_cart(Vector3.FORWARD, 0.5, false, dt)
		cart._physics_process(dt)
	var vis_pushed: Dictionary = cart.get_visual_feedback_state()
	_assert(float(vis_pushed.get("handle_pitch_angle", 0.0)) > 0.05, "Handle pitches toward operator when pushed", "pitch=%.4f" % float(vis_pushed.get("handle_pitch_angle", 0.0)))
	_assert(float(vis_pushed.get("suspension_sag", 0.0)) < -0.008, "Deck suspension sags under 48kg cargo weight", "sag=%.4f" % float(vis_pushed.get("suspension_sag", 0.0)))
	cart.end_push()

	# Zero-alloc telemetry returns stable keys & audio sub-dict
	cart.linear_velocity = Vector3(0.0, 0.0, -4.5)
	cart.apply_handbrake(dt, true)
	var telem_a: Dictionary = cart.get_interaction_telemetry()
	var telem_b: Dictionary = cart.get_interaction_telemetry()
	_assert(telem_a.get("kind") == &"handcart" and bool(telem_a.get("active", false)), "Interaction telemetry reports active handcart")
	_assert(float((telem_a["audio"] as Dictionary).get("brake_screech", 0.0)) > 0.1, "Handbrake spikes brake_screech telemetry")
	_assert(telem_a.has("intensity") and telem_a.has("haptic_impulse") and telem_b.has("audio"), "Telemetry contract complete")

	# ── 10. Round 8: Input Ergonomics & Conflict Resolution (E / Space) ──────
	# Standing at side of loaded deck -> [E] must yield to cargo pickup!
	var side_pos := cart.to_global(Vector3(0.55, 0.5, 0.0))
	var res_side: Dictionary = cart.resolve_interact_action(mock_player, side_pos)
	_assert(not bool(res_side.get("handled", true)) and str(res_side.get("action", "")) == "yield_to_cargo", "Side [E] yields to deck cargo pickup")

	# Standing at rear handle -> [E] grabs handle, second [E] releases handle
	var rear_pos := cart.to_global(Vector3(0.0, 0.5, 0.95))
	var res_grab: Dictionary = cart.resolve_interact_action(mock_player, rear_pos)
	_assert(bool(res_grab.get("handled", false)) and str(res_grab.get("action", "")) == "grab_handle" and cart.is_being_pushed(), "Rear [E] grabs handle")
	var res_rel: Dictionary = cart.resolve_interact_action(mock_player, rear_pos)
	_assert(bool(res_rel.get("handled", false)) and str(res_rel.get("action", "")) == "release_handle" and not cart.is_being_pushed(), "Second [E] releases handle")

	# Jumping onto deck -> can_mount_deck_from returns true
	var above_deck_pos := cart.to_global(Vector3(0.0, deck_y + 0.35, 0.0))
	_assert(cart.can_mount_deck_from(above_deck_pos), "Jumping over deck enables scooter-ride mount")

	cart.unregister_cargo_body(barrel)
	cart.unregister_cargo_body(mirror)
	cart.unregister_cargo_body(lantern)
	barrel.queue_free()
	mirror.queue_free()
	lantern.queue_free()

	# ── 11. Round 9: Adversarial Stress & Corner-Case Hardening ──────────────
	# 11A. NAN / INF / extreme impact_velocity & negative/zero/NAN mass in on_thrown_prop_impact()
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	cart.on_thrown_prop_impact(mock_player, null, Vector3(NAN, 0.0, INF), cart.global_position, 10.0)
	cart.on_thrown_prop_impact(mock_player, null, Vector3(0.0, 0.0, -5.0), Vector3(INF, NAN, 0.0), 10.0)
	cart.on_thrown_prop_impact(mock_player, null, Vector3(0.0, 0.0, -5.0), cart.global_position, 0.0)
	cart.on_thrown_prop_impact(mock_player, null, Vector3(0.0, 0.0, -5.0), cart.global_position, -25.0)
	cart.on_thrown_prop_impact(mock_player, null, Vector3(0.0, 0.0, -5.0), cart.global_position, NAN)
	_assert(
		cart.linear_velocity == Vector3.ZERO and cart.angular_velocity == Vector3.ZERO,
		"Adversarial NAN/INF/non-positive mass impacts are safely ignored",
		"v=%s w=%s" % [str(cart.linear_velocity), str(cart.angular_velocity)]
	)

	# Extreme finite velocity + far-off impact point must remain bounded & finite
	cart.on_thrown_prop_impact(mock_player, null, Vector3(0.0, 0.0, -1e9), Vector3(1e6, 0.0, 1e6), 1e5)
	_assert(
		cart.linear_velocity.is_finite() and cart.angular_velocity.is_finite()
		and Vector2(cart.linear_velocity.x, cart.linear_velocity.z).length() <= 13.51
		and absf(cart.angular_velocity.y) <= 8.01,
		"Extreme finite impact velocity & lever arm are safely clamped",
		"v=%s w=%s" % [str(cart.linear_velocity), str(cart.angular_velocity)]
	)

	# 11B. Cargo queue_free() while resting on deck mid-push
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	cart._prev_linear_vel_horiz = Vector3.ZERO
	var doomed_crate := RigidBody3D.new()
	doomed_crate.name = "DoomedMidPushCrate"
	doomed_crate.mass = 12.0
	stage.add_child(doomed_crate)
	doomed_crate.global_position = cart.to_global(Vector3(0.0, deck_y + 0.20, 0.0))
	cart.register_cargo_body(doomed_crate)
	cart.begin_push(mock_player)
	for _i in range(5):
		cart.drive_cart(Vector3.FORWARD, 0.0, false, dt)
		cart._physics_process(dt)
	doomed_crate.queue_free()
	cart.drive_cart(Vector3.FORWARD, 0.2, false, dt)
	cart._physics_process(dt)
	_assert(
		cart.get_cargo_count() == 0 and is_equal_approx(cart.get_cargo_mass(), 0.0) and cart.linear_velocity.is_finite(),
		"Cargo queue_free() mid-push is cleanly evicted without crash or NaN",
		"count=%d mass=%.2f" % [cart.get_cargo_count(), cart.get_cargo_mass()]
	)
	cart.end_push()

	# 11C. Pusher / rider queue_free() mid-push and mid-ride
	var temp_pusher := Node3D.new()
	temp_pusher.name = "TempPusher"
	stage.add_child(temp_pusher)
	_assert(cart.begin_push(temp_pusher) and cart.is_being_pushed(), "Temp pusher begins push")
	temp_pusher.queue_free()
	cart._physics_process(dt)
	_assert(not cart.is_being_pushed() and cart.get_push_operator() == null, "Pusher queue_free() mid-push clears push state cleanly")

	var temp_rider := Node3D.new()
	temp_rider.name = "TempRider"
	stage.add_child(temp_rider)
	_assert(cart.begin_ride(temp_rider) and cart.is_being_ridden(), "Temp rider begins ride")
	temp_rider.queue_free()
	var freed_rider_res: Dictionary = cart.apply_rider_input(Vector2(0.5, -1.0), false, false, dt)
	cart._physics_process(dt)
	_assert(
		not cart.is_being_ridden() and cart.get_rider() == null and str(freed_rider_res.get("mode", "")) == "idle",
		"Rider queue_free() mid-ride clears ride state & returns idle",
		"res=%s" % str(freed_rider_res)
	)

	# 11D. Rapid handle-grab / release / scooter-ride spam (idempotency & mutual exclusion)
	var push_sig_count: Array[int] = [0]
	var ride_sig_count: Array[int] = [0]
	cart.push_started.connect(func(_op: Node3D) -> void: push_sig_count[0] += 1)
	cart.ride_started.connect(func(_r: Node3D) -> void: ride_sig_count[0] += 1)
	for _i in range(30):
		cart.begin_push(mock_player)
		cart.begin_push(mock_player) # idempotent duplicate must not double-emit
		cart.begin_ride(mock_player)
		cart.begin_ride(mock_player) # idempotent duplicate must not double-emit
		cart.end_ride(false)
		cart.resolve_interact_action(mock_player, rear_pos)
		cart.resolve_interact_action(mock_player, rear_pos)
	_assert(
		push_sig_count[0] == 60 and ride_sig_count[0] == 30 and not cart.is_being_pushed() and not cart.is_being_ridden(),
		"Rapid grab/release/ride spam is idempotent & leaves clean state",
		"push_sigs=%d ride_sigs=%d" % [push_sig_count[0], ride_sig_count[0]]
	)

	# 11E. delta <= 0, NAN/INF delta, and lag-spike delta clamping
	cart.linear_velocity = Vector3(0.0, 0.0, -2.0)
	cart.angular_velocity = Vector3.ZERO
	cart._prev_linear_vel_horiz = Vector3(0.0, 0.0, -2.0)
	var vel_before_bad_dt := cart.linear_velocity
	for bad_dt in [0.0, -0.016, -10.0, NAN, INF, -INF]:
		cart._physics_process(bad_dt)
		cart.drive_cart(Vector3.FORWARD, 0.5, true, bad_dt)
		cart.drive_ride(0.5, 0.5, false, bad_dt)
		cart.apply_handbrake(bad_dt, true)
		cart.apply_rider_input(Vector2(0.5, -1.0), false, true, bad_dt)
		cart.apply_pedal_drive(Vector3.FORWARD, true, bad_dt)
	_assert(
		cart.linear_velocity == vel_before_bad_dt and cart.linear_velocity.is_finite() and cart.angular_velocity.is_finite(),
		"Zero, negative, and NAN/INF deltas are safely ignored",
		"v=%s" % str(cart.linear_velocity)
	)

	# Lag spike (delta = 2.5s) must be clamped to MAX_SAFE_DELTA (0.05s) so speed doesn't teleport
	cart.linear_velocity = Vector3.ZERO
	cart.angular_velocity = Vector3.ZERO
	cart._prev_linear_vel_horiz = Vector3.ZERO
	cart.begin_push(mock_player)
	cart.drive_cart(Vector3.FORWARD, 0.0, false, 2.5)
	cart._physics_process(2.5)
	var lag_spike_spd := -cart.linear_velocity.z
	cart.end_push()
	_assert(
		lag_spike_spd > 0.05 and lag_spike_spd <= 0.45 and cart.linear_velocity.is_finite(),
		"2.5s lag spike is clamped to MAX_SAFE_DELTA (no velocity teleport)",
		"lag_spike_spd=%.4f" % lag_spike_spd
	)

	# ── Summary ──────────────────────────────────────────────────────────────
	stage.queue_free()
	if _failures.is_empty():
		print("[PASS] HandcartProp Wave 3 (Rounds 1-10) suite: %d/%d checks passed." % [_checks_passed, _checks_passed])
		quit(0)
	else:
		print("[FAIL] HandcartProp Wave 3 (Rounds 1-10) suite: %d passed, %d failed." % [_checks_passed, _failures.size()])
		for f in _failures:
			print("  ", f)
		quit(1)
