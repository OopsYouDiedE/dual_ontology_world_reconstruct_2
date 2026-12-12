extends SceneTree
## Headless physics, ratchet lock, visual sway, audio telemetry & signal test for PulleyBasket.
## Run via:
##   godot --headless --path <repo> --script res://interactables/mechanisms/pulley_basket/test_pulley_basket.gd

const PulleyBasketScript := preload("res://interactables/mechanisms/pulley_basket/PulleyBasket.gd")
const BallPropScript := preload("res://interactables/props/ball/Ball.gd")
const CrateScript := preload("res://interactables/furniture/crate/Crate.gd")

var _pass_count: int = 0
var _failures: Array[String] = []
var _weight_events: Array[Dictionary] = []
var _threshold_events: Array[bool] = []
var _ratchet_events: Array[bool] = []
var _caught_bodies: Array[Node3D] = []


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	print("[TEST] Starting PulleyBasket Round 2 headless physics & feature suite...")

	var world_root := Node3D.new()
	world_root.name = "PulleyBasketTestWorld"
	root.add_child(world_root)

	# Ground floor
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(24.0, 0.4, 24.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_col)
	world_root.add_child(floor_body)

	# External linked iron gate (AnimatableBody3D)
	var linked_gate := AnimatableBody3D.new()
	linked_gate.name = "LinkedIronGate"
	linked_gate.sync_to_physics = true
	linked_gate.position = Vector3(5.0, 0.0, 0.0)
	world_root.add_child(linked_gate)
	var gate_base_pos: Vector3 = linked_gate.position

	# Instantiate PulleyBasket
	var pulley: PulleyBasketScript = PulleyBasketScript.new()
	pulley.name = "PulleyBasket"
	pulley.counterweight_mass = 10.0
	pulley.travel_distance = 2.6
	pulley.threshold_ratio = 0.75
	pulley.ratchet_lock_on_threshold = false
	pulley.linked_gate_travel_offset = Vector3(0.0, 2.6, 0.0)
	world_root.add_child(pulley)
	pulley.linked_gate_path = pulley.get_path_to(linked_gate)

	pulley.weight_changed.connect(_on_weight_changed)
	pulley.threshold_crossed.connect(_on_threshold_crossed)
	pulley.basket_item_caught.connect(_on_basket_item_caught)
	pulley.ratchet_lock_changed.connect(_on_ratchet_lock_changed)

	await _step_physics_frames(4)

	# 1. Structural & physics synchronization audit
	var basket_body: AnimatableBody3D = pulley.get_basket_body()
	var basket_visual_pivot: Node3D = pulley.get_basket_visual_pivot()
	var cw_body: AnimatableBody3D = pulley.get_counterweight_body()
	var sensor_area: Area3D = pulley.get_weight_sensor_area()
	_assert_true(is_instance_valid(basket_body), "BasketBody exists")
	_assert_true(is_instance_valid(basket_visual_pivot), "BasketVisualPivot exists")
	_assert_true(is_instance_valid(cw_body), "CounterweightBody exists")
	_assert_true(is_instance_valid(sensor_area), "WeightSensorArea exists")
	_assert_true(basket_body.sync_to_physics, "BasketBody has sync_to_physics = true")
	_assert_true(cw_body.sync_to_physics, "CounterweightBody has sync_to_physics = true")
	_assert_true(bool(pulley.get_meta(&"whitebox_preserve", false)), "PulleyBasket sets whitebox_preserve meta")
	_assert_true(sensor_area.monitoring, "WeightSensorArea monitoring is enabled")

	var initial_basket_y: float = basket_body.position.y
	var initial_cw_y: float = cw_body.position.y
	var left_wheel: Node3D = pulley.get_node_or_null("PulleyFrame/LeftPulley_Wheel") as Node3D
	var right_wheel: Node3D = pulley.get_node_or_null("PulleyFrame/RightPulley_Wheel") as Node3D
	_assert_true(is_instance_valid(left_wheel) and is_instance_valid(right_wheel), "Both pulley wheels exist")

	# 2. Throw 1x 40x40 Ball (4kg) at high horizontal speed -> test visual sway + slight descent
	var ball1 := BallPropScript.new() as BallProp
	ball1.name = "ThrownBall1"
	ball1.size_preset = "40x40"
	world_root.add_child(ball1)
	_launch_body_into_basket(ball1, pulley, Vector3(0.0, 0.25, 2.4), 0.50)

	var peak_sway_rad: float = 0.0
	var peak_chain_vol: float = 0.0
	var peak_catch_impact: float = 0.0
	var collision_axis_kept_zero: bool = true
	for _f in range(150):
		await physics_frame
		peak_sway_rad = maxf(peak_sway_rad, pulley.get_basket_visual_sway_rad().length())
		var ap: Dictionary = pulley.get_pulley_audio_params()
		peak_chain_vol = maxf(peak_chain_vol, float(ap.get("chain_volume_norm", 0.0)))
		peak_catch_impact = maxf(peak_catch_impact, float(ap.get("last_catch_impact", 0.0)))
		if basket_body.rotation.length_squared() > 0.000001:
			collision_axis_kept_zero = false

	_assert_true(_caught_bodies.has(ball1), "basket_item_caught emitted for first 40x40 ball")
	_assert_near(pulley.get_total_mass(), 4.0, 0.15, "Total mass after 1x 40x40 ball is ~4.0kg")
	_assert_true(pulley.get_current_ratio() > 0.10 and pulley.get_current_ratio() < 0.45,
		"1x 4kg ball causes slight descent (ratio=%.3f)" % pulley.get_current_ratio())
	_assert_true(not pulley.is_threshold_activated(), "1x 4kg ball does NOT trigger threshold_crossed")
	_assert_true(basket_body.position.y < initial_basket_y - 0.25, "Basket descended on 4kg load")
	_assert_true(cw_body.position.y > initial_cw_y + 0.25, "Counterweight rose on 4kg load")
	_assert_true(left_wheel.rotation.z > 0.5 and right_wheel.rotation.z > 0.5, "Brass pulley wheels rotated in sync")
	_assert_true(peak_sway_rad > 0.015, "High-speed ball throw induced visual basket sway (peak=%.4f rad)" % peak_sway_rad)
	_assert_true(pulley.get_basket_visual_sway_rad().length() < peak_sway_rad * 0.55,
		"Visual basket sway damped cleanly after impact (settled=%.4f rad)" % pulley.get_basket_visual_sway_rad().length())
	_assert_true(collision_axis_kept_zero, "BasketBody collision rotation remained strictly zero during visual sway")
	_assert_true(peak_chain_vol > 0.15, "Audio telemetry reported chain volume during motion (peak=%.3f)" % peak_chain_vol)
	_assert_true(peak_catch_impact > 0.10, "Audio telemetry reported catch impact (peak=%.3f)" % peak_catch_impact)

	# 3. Throw 2nd 40x40 Ball (4kg -> total 8kg) -> tips past balance point & tests bottom stop impact
	var ball2 := BallPropScript.new() as BallProp
	ball2.name = "ThrownBall2"
	ball2.size_preset = "40x40"
	world_root.add_child(ball2)
	_launch_body_into_basket(ball2, pulley, Vector3(0.28, 0.45, 1.7), 0.68)

	var peak_bottom_stop_impact: float = 0.0
	var peak_pitch: float = 0.0
	for _f in range(200):
		await physics_frame
		var ap2: Dictionary = pulley.get_pulley_audio_params()
		peak_bottom_stop_impact = maxf(peak_bottom_stop_impact, float(ap2.get("bottom_stop_impact", 0.0)))
		peak_pitch = maxf(peak_pitch, float(ap2.get("chain_pitch_scale", 0.0)))

	_assert_true(_caught_bodies.has(ball2), "basket_item_caught emitted for second 40x40 ball")
	_assert_near(pulley.get_total_mass(), 8.0, 0.15, "Total mass after 2x 40x40 balls is ~8.0kg")
	_assert_true(pulley.is_threshold_activated(), "2x 4kg balls (8kg) activate threshold_crossed")
	_assert_true(_threshold_events.size() >= 1 and _threshold_events[_threshold_events.size() - 1] == true,
		"threshold_crossed(true) signal received")
	_assert_true(pulley.get_current_ratio() > 0.92,
		"Basket descended to bottom (ratio=%.3f)" % pulley.get_current_ratio())
	_assert_near(linked_gate.position.y, gate_base_pos.y + 2.6 * pulley.get_current_ratio(), 0.08,
		"Linked gate moved smoothly with pulley ratio")
	_assert_true(peak_pitch > 1.0, "Audio telemetry chain_pitch_scale scaled up with speed (peak=%.3f)" % peak_pitch)
	_assert_true(peak_bottom_stop_impact > 0.10,
		"Audio telemetry recorded bottom end-stop impact (peak=%.3f)" % peak_bottom_stop_impact)

	# 4. Remove both balls -> basket returns up and emits threshold_crossed(false)
	ball1.queue_free()
	ball2.queue_free()
	await _step_physics_frames(200)

	_assert_near(pulley.get_total_mass(), 0.0, 0.05, "Total mass returns to 0kg after unloading")
	_assert_true(not pulley.is_threshold_activated(), "Threshold deactivates after unloading")
	_assert_true(_threshold_events.size() >= 2 and _threshold_events[_threshold_events.size() - 1] == false,
		"threshold_crossed(false) signal received")
	_assert_true(pulley.get_current_ratio() < 0.08,
		"Basket returned to top rest position (ratio=%.3f)" % pulley.get_current_ratio())

	# 5. Ratchet one-way lock mode + single 40x40 Crate (8kg) throw -> stays locked after unload until released
	pulley.ratchet_lock_on_threshold = true
	var crate := CrateScript.new() as Crate
	crate.name = "ThrownCrate40"
	crate.size_preset = "40x40"
	world_root.add_child(crate)
	_launch_body_into_basket(crate, pulley, Vector3(-0.10, 0.30, 2.0), 0.55)

	await _step_physics_frames(200)

	_assert_true(_caught_bodies.has(crate), "basket_item_caught emitted for thrown 40x40 crate")
	_assert_near(pulley.get_total_mass(), 8.0, 0.15, "Total mass after 1x 40x40 crate is ~8.0kg")
	_assert_true(pulley.is_threshold_activated(), "Single 8kg crate activates threshold_crossed")
	_assert_true(pulley.is_ratchet_locked(), "Ratchet lock engaged upon crossing threshold")
	_assert_true(_ratchet_events.size() >= 1 and _ratchet_events[_ratchet_events.size() - 1] == true,
		"ratchet_lock_changed(true) signal received")
	_assert_true(bool(pulley.get_pulley_audio_params().get("is_ratchet_locked", false)),
		"Audio telemetry reflects is_ratchet_locked = true")

	# Remove crate while ratchet is locked -> basket MUST remain locked at bottom!
	crate.queue_free()
	await _step_physics_frames(120)

	_assert_near(pulley.get_total_mass(), 0.0, 0.05, "Mass is 0kg after removing crate under ratchet lock")
	_assert_true(pulley.is_ratchet_locked(), "Ratchet remains locked after removing crate")
	_assert_true(pulley.get_current_ratio() > 0.96,
		"Basket stays locked at bottom when unloaded (ratio=%.3f)" % pulley.get_current_ratio())
	_assert_true(pulley.is_threshold_activated(), "Threshold stays active while ratchet locked")

	# Release ratchet lock -> basket rebounds to top and deactivates threshold
	pulley.release_ratchet_lock()
	_assert_true(not pulley.is_ratchet_locked(), "release_ratchet_lock() disengages ratchet immediately")
	_assert_true(_ratchet_events.size() >= 2 and _ratchet_events[_ratchet_events.size() - 1] == false,
		"ratchet_lock_changed(false) signal received")

	await _step_physics_frames(200)

	_assert_true(pulley.get_current_ratio() < 0.08,
		"Basket rebounded to top after ratchet release (ratio=%.3f)" % pulley.get_current_ratio())
	_assert_true(not pulley.is_threshold_activated(), "Threshold deactivated after ratchet release")

	# 6. CharacterBody3D (default 65kg player weight) + invalid linked_gate_path safety
	pulley.ratchet_lock_on_threshold = false
	var mock_player := CharacterBody3D.new()
	mock_player.name = "MockPlayer"
	mock_player.collision_layer = 2
	mock_player.collision_mask = 1
	var p_col := CollisionShape3D.new()
	var p_cap := CapsuleShape3D.new()
	p_cap.radius = 0.28
	p_cap.height = 1.65
	p_col.shape = p_cap
	p_col.position = Vector3(0.0, 0.85, 0.0)
	mock_player.add_child(p_col)
	world_root.add_child(mock_player)
	mock_player.global_position = pulley.get_basket_drop_target_global_position()

	pulley.linked_gate_path = NodePath("NonExistent/MissingGate")
	var fixed_dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	for _p in range(45):
		mock_player.velocity.y -= 9.8 * fixed_dt
		mock_player.move_and_slide()
		await physics_frame

	_assert_near(pulley.get_total_mass(), 65.0, 0.15, "CharacterBody3D contributes default 65kg player weight")
	_assert_true(mock_player.global_position.y >= basket_body.global_position.y + 0.05,
		"Riding CharacterBody3D did not clip through basket floor")
	_assert_true(pulley.get_weight_gauge_needle_angle_deg() < -60.0,
		"Analog brass weight gauge needle deflected past threshold under 65kg load (deg=%.1f)" % pulley.get_weight_gauge_needle_angle_deg())

	# 7. Round 3-5 checks: in-basket carry pickup immediate recount, runtime linked_gate free safety, idle fast-path
	mock_player.queue_free()
	await _step_physics_frames(180)
	_assert_true(pulley.is_idle_sleeping(), "Pulley enters zero-allocation idle fast-path at rest")
	_assert_near(pulley.get_weight_gauge_needle_angle_deg(), 120.0, 1.5,
		"Analog weight gauge returned to empty 120 deg at rest")

	var carried_test_ball := BallPropScript.new() as BallProp
	carried_test_ball.name = "CarriedPickupBall"
	carried_test_ball.size_preset = "40x40"
	world_root.add_child(carried_test_ball)
	carried_test_ball.global_position = pulley.get_basket_drop_target_global_position()
	await _step_physics_frames(20)
	_assert_near(pulley.get_total_mass(), 4.0, 0.15, "Ball inside basket registered 4.0kg before pickup")
	carried_test_ball.set_carried_state(true)
	await _step_physics_frames(3)
	_assert_near(pulley.get_total_mass(), 0.0, 0.05, "Picking up ball inside basket immediately drops mass to 0kg")

	# Runtime linked gate queue_free safety
	pulley.linked_gate_path = pulley.get_path_to(linked_gate)
	linked_gate.queue_free()
	await _step_physics_frames(4)
	_assert_true(_weight_events.size() >= 6, "weight_changed emitted across all load/unload/pickup transitions")

	# 8. Round 6-8 checks: prop_kind, on_thrown_prop_impact, get_effective_weight_kg(), telemetry, E-key ergonomics
	_assert_true(pulley.get_prop_kind() == &"pulley_basket", "get_prop_kind() returns &'pulley_basket'")

	var hit_point: Vector3 = pulley.get_basket_drop_target_global_position() + Vector3(0.25, 0.0, 0.15)
	pulley.on_thrown_prop_impact(null, carried_test_ball, Vector3(2.8, -3.2, -3.5), hit_point, 4.0)
	await _step_physics_frames(2)
	var tel: Dictionary = pulley.get_interaction_telemetry()
	_assert_true(tel.get("kind", &"") == &"pulley_basket", "get_interaction_telemetry() reports kind='pulley_basket'")
	_assert_true(float(tel.get("haptic_impulse", 0.0)) > 0.10, "on_thrown_prop_impact triggers haptic_impulse")
	_assert_true(pulley.get_basket_visual_sway_rad().length() > 0.005, "on_thrown_prop_impact imparts immediate visual sway")
	var tel_audio: Dictionary = tel.get("audio", {}) as Dictionary
	_assert_true(tel_audio.has("rope_creak") and tel_audio.has("ratchet_click") and tel_audio.has("basket_thud"),
		"get_interaction_telemetry().audio exposes rope_creak, ratchet_click, and basket_thud")

	# Custom effective weight prop (simulating RollingBarrel 28kg via get_effective_weight_kg())
	var custom_barrel := MockEffectiveWeightProp.new()
	custom_barrel.name = "MockEffectiveWeightBarrel"
	custom_barrel.mass = 10.0
	custom_barrel.effective_weight_kg = 28.0
	custom_barrel.collision_layer = 4
	custom_barrel.collision_mask = 5
	var b_col := CollisionShape3D.new()
	var b_box := BoxShape3D.new()
	b_box.size = Vector3(0.36, 0.36, 0.36)
	b_col.shape = b_box
	custom_barrel.add_child(b_col)
	world_root.add_child(custom_barrel)
	pulley.ratchet_lock_on_threshold = true
	custom_barrel.global_position = pulley.get_basket_drop_target_global_position()
	await _step_physics_frames(120)
	_assert_near(pulley.get_total_mass(), 28.0, 0.15, "get_effective_weight_kg() overrides RigidBody3D.mass (28kg)")
	_assert_true(pulley.is_ratchet_locked(), "Ratchet locked under 28kg custom prop")

	# Ergonomics audit: E near basket cargo MUST NOT trigger ratchet release; E near right lever MUST
	var near_basket_pos: Vector3 = pulley.get_basket_drop_target_global_position() + Vector3(0.0, 0.0, 0.8)
	var near_lever_pos: Vector3 = pulley.get_ratchet_lever_global_position() + Vector3(0.0, 0.0, 0.6)
	_assert_true(not pulley.can_interact_ratchet_release(near_basket_pos),
		"Standing near basket cargo cannot accidentally trigger ratchet release (zero E conflict)")
	_assert_true(pulley.can_interact_ratchet_release(near_lever_pos),
		"Standing near right-stanchion ratchet lever enables ratchet release")
	_assert_true(pulley.handle_interact_action(pulley.get_ratchet_release_action_id()),
		"handle_interact_action() releases ratchet lock cleanly")
	_assert_true(not pulley.is_ratchet_locked(), "Ratchet unlocked after handle_interact_action()")

	# 9. Round 9 adversarial stress: NAN/INF/extreme impacts, negative/zero mass, lag-spike dt,
	# mid-motion cargo & linked_gate queue_free, and rapid ratchet lock/release spam
	pulley.on_thrown_prop_impact(null, null, Vector3(NAN, INF, -INF), Vector3(NAN, NAN, NAN), NAN)
	pulley.on_thrown_prop_impact(null, custom_barrel, Vector3(1e9, -1e9, 1e9), Vector3(1e6, 0.0, -1e6), -42.0)
	pulley.on_thrown_prop_impact(null, custom_barrel, Vector3(0.0, -10.0, 0.0), Vector3.ZERO, 0.0)
	pulley._physics_process(0.0)
	pulley._physics_process(-0.5)
	pulley._physics_process(NAN)
	for _spike in range(12):
		pulley._physics_process(2.5)  # Massive lag spikes must NOT diverge 2nd-order gauge/sway springs!

	_assert_true(is_finite(pulley.get_current_ratio()) and pulley.get_current_ratio() >= 0.0 and pulley.get_current_ratio() <= 1.0,
		"Ratio stays finite in [0, 1] after NAN/INF impacts and 2.5s lag spikes")
	_assert_true(is_finite(pulley.get_weight_gauge_needle_angle_deg()) and absf(pulley.get_weight_gauge_needle_angle_deg()) <= 135.0,
		"Second-order WeightDialGauge spring did not diverge under 2.5s lag spikes (deg=%.2f)" % pulley.get_weight_gauge_needle_angle_deg())
	var sway_after_stress: Vector2 = pulley.get_basket_visual_sway_rad()
	_assert_true(is_finite(sway_after_stress.x) and is_finite(sway_after_stress.y) and sway_after_stress.length() <= deg_to_rad(15.0),
		"Visual sway stayed finite and bounded after extreme impact stress")

	# Rapid ratchet lock/release spam + mid-motion cargo & linked_gate queue_free
	var temp_gate := AnimatableBody3D.new()
	temp_gate.name = "TempMidMotionGate"
	world_root.add_child(temp_gate)
	pulley.linked_gate_path = pulley.get_path_to(temp_gate)
	for _spam in range(15):
		pulley.ratchet_lock_on_threshold = true
		pulley.release_ratchet_lock()
		pulley.handle_interact_action(pulley.get_ratchet_release_action_id())
		pulley.ratchet_lock_on_threshold = false
	pulley.ratchet_lock_on_threshold = true
	await _step_physics_frames(10)
	temp_gate.queue_free()
	custom_barrel.queue_free()
	await _step_physics_frames(15)
	_assert_near(pulley.get_total_mass(), 0.0, 0.05, "Mid-motion/locked cargo queue_free zeroes mass cleanly")
	_assert_true(is_finite(pulley.get_current_ratio()), "Mid-motion linked_gate queue_free leaves mechanism stable")

	carried_test_ball.queue_free()
	world_root.queue_free()
	await _step_physics_frames(2)

	if _failures.is_empty():
		print("[PASS] PulleyBasket Wave 3 (Rounds 1-10) test suite passed all %d assertions!" % _pass_count)
		quit(0)
	else:
		printerr("[FAIL] PulleyBasket Wave 3 test suite had %d failure(s) (%d passed):" % [_failures.size(), _pass_count])
		for msg in _failures:
			printerr("  - %s" % msg)
		quit(1)


func _launch_body_into_basket(
	body: RigidBody3D,
	pulley: PulleyBasketScript,
	start_offset_from_target: Vector3,
	flight_time: float
) -> void:
	var target_pos: Vector3 = pulley.get_basket_drop_target_global_position() + Vector3(0.0, 0.25, 0.0)
	var start_pos: Vector3 = target_pos + start_offset_from_target
	body.global_position = start_pos
	var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var t: float = maxf(0.25, flight_time)
	var displacement: Vector3 = target_pos - start_pos
	var k: float = maxf(0.0, body.linear_damp)
	var vx: float
	var vz: float
	var vy: float
	if k > 0.01:
		var exp_factor: float = (1.0 - exp(-k * t)) / k
		vx = displacement.x / exp_factor
		vz = displacement.z / exp_factor
		vy = (displacement.y + (gravity / k) * t) / exp_factor - (gravity / k)
	else:
		vx = displacement.x / t
		vz = displacement.z / t
		vy = (displacement.y + 0.5 * gravity * t * t) / t
	body.linear_velocity = Vector3(vx, vy, vz)
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false


func _step_physics_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _on_weight_changed(total_mass: float, ratio: float) -> void:
	_weight_events.append({"mass": total_mass, "ratio": ratio})


func _on_threshold_crossed(activated: bool) -> void:
	_threshold_events.append(activated)


func _on_ratchet_lock_changed(locked: bool) -> void:
	_ratchet_events.append(locked)


func _on_basket_item_caught(body: Node3D) -> void:
	_caught_bodies.append(body)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_pass_count += 1
		print("  [OK] %s" % label)
	else:
		_failures.append(label)
		printerr("  [NG] %s" % label)


func _assert_near(actual: float, expected: float, tol: float, label: String) -> void:
	var ok: bool = absf(actual - expected) <= tol
	if ok:
		_pass_count += 1
		print("  [OK] %s (actual=%.3f, expected=%.3f)" % [label, actual, expected])
	else:
		var msg := "%s (actual=%.3f, expected=%.3f, tol=%.3f)" % [label, actual, expected, tol]
		_failures.append(msg)
		printerr("  [NG] %s" % msg)


class MockEffectiveWeightProp extends RigidBody3D:
	var effective_weight_kg: float = 28.0

	func get_effective_weight_kg() -> float:
		return effective_weight_kg
