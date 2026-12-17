extends SceneTree
## Headless unit test suite for the Unified Physical Object Property & Physics Calculator (SA-01).
## Verifies analytical accuracy (< 1e-4), unified handling across all object tiers,
## wheeled vs sliding physics, buoyancy, impact fragility/acoustics, counterweight balance,
## legacy PropPhysicsProfile adaptation, clamping on extreme inputs, and RigidBody3D application.

const MaterialPreset := preload("res://framework/physics/PhysicalMaterialPreset.gd")
const StrengthProfile := preload("res://framework/physics/CharacterStrengthProfile.gd")
const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const Calc := preload("res://framework/physics/PhysicsCalculator.gd")
const Solver := preload("res://framework/physics/BuoyancyAndImpactSolver.gd")

const TOL := 1e-4

var _failures: PackedStringArray = PackedStringArray()


class MockEcologyWorldState extends Node:
	var calls: Array[Dictionary] = []

	func emit_sound(pos: Vector3, radius: float, intensity: float, source: Node = null) -> void:
		calls.append({
			"pos": pos,
			"radius": radius,
			"intensity": intensity,
			"source": source,
		})


func _initialize() -> void:
	_test_presets_load()
	_test_mass_and_inertia()
	_test_carry_classification()
	_test_unified_handling_benchmarks()
	_test_strength_profile_scaling()
	_test_throw_velocity_and_arc()
	_test_buoyancy_and_submersion()
	_test_impact_fragility_and_acoustics()
	_test_counterweight_balance()
	_test_legacy_adapter()
	_test_rigid_body_application()
	_test_extreme_and_invalid_clamping()

	if _failures.is_empty():
		print("PASS physics_calculator_test (all checks passed)")
		quit(0)
	else:
		for msg in _failures:
			push_error("FAIL: " + msg)
		print("FAIL physics_calculator_test failures=", _failures.size())
		quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _check_near(actual: float, expected: float, tol: float, msg: String) -> void:
	if not is_finite(actual) or absf(actual - expected) > tol:
		_failures.append("%s (actual=%.6f, expected=%.6f, tol=%.6f)" % [msg, actual, expected, tol])


func _test_presets_load() -> void:
	var paths := [
		"res://framework/physics/presets/paper_bundle.tres",
		"res://framework/physics/presets/wood_crate.tres",
		"res://framework/physics/presets/oak_desk.tres",
		"res://framework/physics/presets/iron_handcart.tres",
		"res://framework/physics/presets/brass_hardware.tres",
		"res://framework/physics/presets/stone_block.tres",
	]
	for p in paths:
		var res := load(p)
		_check(res is ObjectProfile, "preset loads as PhysicalObjectProfile: " + p)
		if res is ObjectProfile:
			var prof := res as ObjectProfile
			_check(prof.get_effective_mass_kg() > 0.0, "positive effective mass: " + p)
			_check(is_finite(prof.get_effective_volume_m3()), "finite effective volume: " + p)


func _test_mass_and_inertia() -> void:
	_check_near(Calc.compute_mass(0.5, 650.0), 325.0, TOL, "compute_mass basic")
	_check_near(Calc.compute_mass(-2.0, 650.0), 0.0, TOL, "compute_mass clamps negative vol")
	_check_near(Calc.compute_mass(0.5, -100.0), 0.0, TOL, "compute_mass clamps negative density")

	var auto_prof := ObjectProfile.new()
	auto_prof.dimensions_m = Vector3(0.5, 0.4, 0.2) # 0.04 m^3
	auto_prof.volume_m3 = 0.0
	auto_prof.density_kg_m3 = 1000.0
	auto_prof.mass_kg = 0.0
	_check_near(auto_prof.get_effective_volume_m3(), 0.04, TOL, "auto volume from dimensions")
	_check_near(auto_prof.get_effective_mass_kg(), 40.0, TOL, "auto mass from density * volume")

	var inertia := Calc.compute_box_inertia(12.0, Vector3(1.0, 2.0, 3.0))
	_check_near(inertia.x, 13.0, TOL, "inertia Ix = 1/12 * 12 * (4+9)")
	_check_near(inertia.y, 10.0, TOL, "inertia Iy = 1/12 * 12 * (1+9)")
	_check_near(inertia.z, 5.0, TOL, "inertia Iz = 1/12 * 12 * (1+4)")


func _test_carry_classification() -> void:
	_check(Calc.classify_carry_class(0.15) == &"pocket", "0.15kg -> pocket")
	_check(Calc.classify_carry_class(1.49) == &"pocket", "1.49kg -> pocket")
	_check(Calc.classify_carry_class(1.50) == &"one_hand", "1.50kg -> one_hand")
	_check(Calc.classify_carry_class(5.99) == &"one_hand", "5.99kg -> one_hand")
	_check(Calc.classify_carry_class(6.00) == &"two_hand", "6.00kg -> two_hand")
	_check(Calc.classify_carry_class(34.99) == &"two_hand", "34.99kg -> two_hand")
	_check(Calc.classify_carry_class(35.00) == &"heavy", "35.00kg -> heavy")
	_check(Calc.classify_carry_class(89.99) == &"heavy", "89.99kg -> heavy")
	_check(Calc.classify_carry_class(90.00) == &"immovable", "90.00kg -> immovable")
	_check(Calc.classify_carry_class(-5.0) == &"pocket", "negative clamped -> pocket")


func _test_unified_handling_benchmarks() -> void:
	var detective := StrengthProfile.default_detective()

	# 1. Single folded newspaper (0.15 kg)
	var paper_mat := MaterialPreset.builtin(&"paper")
	var newspaper := ObjectProfile.from_material_preset(paper_mat, Vector3(0.30, 0.02, 0.22), 0.15, false)
	var h_news := Calc.evaluate_handling(newspaper, detective)
	_check(h_news["capability"] == &"pocket_carry", "newspaper capability == pocket_carry")
	_check(h_news["can_carry"] == true, "newspaper can_carry")
	_check(h_news["carry_speed_multiplier"] > 0.98, "newspaper minimal carry slowdown")

	# 2. Brass lantern / hardware (1.8 kg)
	var brass: ObjectProfile = load("res://framework/physics/presets/brass_hardware.tres")
	var h_brass := Calc.evaluate_handling(brass, detective)
	_check(h_brass["capability"] == &"one_hand_carry", "brass hardware == one_hand_carry")
	_check(h_brass["can_carry"] == true, "brass hardware can_carry")

	# 3. Newspaper bundle (6.0 kg)
	var bundle: ObjectProfile = load("res://framework/physics/presets/paper_bundle.tres")
	var h_bundle := Calc.evaluate_handling(bundle, detective)
	_check(h_bundle["capability"] == &"two_hand_carry", "paper bundle == two_hand_carry")
	_check(h_bundle["can_carry"] == true, "paper bundle can_carry")
	_check(h_bundle["carry_speed_multiplier"] < h_brass["carry_speed_multiplier"], "heavier bundle slower than brass")

	# 4. Oak desk (48 kg, flat skids)
	var desk: ObjectProfile = load("res://framework/physics/presets/oak_desk.tres")
	var h_desk := Calc.evaluate_handling(desk, detective)
	_check(h_desk["capability"] == &"push_pull_roll", "oak desk == push_pull_roll")
	_check(h_desk["can_carry"] == false, "oak desk not liftable")
	_check(h_desk["can_push"] == true, "oak desk pushable on flat skids")
	_check_near(h_desk["breakaway_force_n"], 48.0 * 9.8 * 0.55, TOL, "oak desk breakaway force")

	# 5. Empty iron handcart (28 kg, wheeled crr=0.025)
	var cart: ObjectProfile = load("res://framework/physics/presets/iron_handcart.tres")
	var h_cart_empty := Calc.evaluate_handling(cart, detective, 0.0)
	_check(h_cart_empty["capability"] == &"push_pull_roll", "empty handcart == push_pull_roll")
	_check(h_cart_empty["can_push"] == true, "empty handcart pushable")
	_check_near(h_cart_empty["breakaway_force_n"], 28.0 * 9.8 * 0.025 * 1.35, TOL, "empty handcart rolling breakaway")
	_check(h_cart_empty["push_velocity_mps"] > h_desk["push_velocity_mps"], "wheeled cart faster than flat oak desk")

	# 6. Loaded iron handcart (28 kg + 60 kg cargo = 88 kg, wheeled)
	var h_cart_loaded := Calc.evaluate_handling(cart, detective, 60.0)
	_check_near(h_cart_loaded["total_mass_kg"], 88.0, TOL, "loaded cart total mass 88 kg")
	_check(h_cart_loaded["capability"] == &"push_pull_roll", "loaded handcart still push_pull_roll")
	_check(h_cart_loaded["can_push"] == true, "loaded 88 kg wheeled cart still pushable")
	_check(h_cart_loaded["push_velocity_mps"] > h_desk["push_velocity_mps"], "loaded 88 kg wheeled cart still faster than 48 kg flat desk")
	_check(h_cart_loaded["push_velocity_mps"] < h_cart_empty["push_velocity_mps"], "loaded cart slower than empty cart")

	# 7. Stone block (180 kg, flat)
	var stone: ObjectProfile = load("res://framework/physics/presets/stone_block.tres")
	var h_stone := Calc.evaluate_handling(stone, detective)
	_check(h_stone["capability"] == &"too_heavy_requires_assist", "stone block == too_heavy_requires_assist")
	_check(h_stone["can_push"] == false, "stone block immovable by hand")
	_check_near(h_stone["push_velocity_mps"], 0.0, TOL, "stone block push speed == 0")


func _test_strength_profile_scaling() -> void:
	var desk: ObjectProfile = load("res://framework/physics/presets/oak_desk.tres")
	var injured := StrengthProfile.injured_detective()
	var detective := StrengthProfile.default_detective()
	var porter := StrengthProfile.strong_porter()

	var h_inj := Calc.evaluate_handling(desk, injured)
	var h_det := Calc.evaluate_handling(desk, detective)
	var h_por := Calc.evaluate_handling(desk, porter)

	_check(h_inj["can_push"] == false, "injured detective cannot push 48kg oak desk")
	_check(h_det["can_push"] == true, "default detective can push 48kg oak desk")
	_check(h_por["push_velocity_mps"] > h_det["push_velocity_mps"], "porter pushes desk faster than detective")


func _test_throw_velocity_and_arc() -> void:
	var v_light := Calc.compute_throw_velocity(0.15, 220.0, 1.0)
	var v_mid := Calc.compute_throw_velocity(6.0, 220.0, 1.0)
	var v_low_charge := Calc.compute_throw_velocity(6.0, 220.0, 0.0)
	var v_heavy := Calc.compute_throw_velocity(48.0, 220.0, 1.0)
	var v_zero_str := Calc.compute_throw_velocity(1.0, 0.0, 1.0)

	_check(v_light > v_mid and v_mid > 0.0, "lighter object throws faster")
	_check(v_mid > v_low_charge and v_low_charge > 0.0, "higher charge throws faster")
	_check_near(v_heavy, 0.0, TOL, "unliftable 48kg object cannot be thrown")
	_check_near(v_zero_str, 0.0, TOL, "zero strength yields zero throw speed")

	var arc := Calc.compute_throw_arc_apex(10.0, 45.0, 9.8)
	var expected_apex := (10.0 * sin(deg_to_rad(45.0))) ** 2 / (2.0 * 9.8)
	var expected_range := (10.0 * 10.0 * sin(deg_to_rad(90.0))) / 9.8
	_check_near(arc["apex_height_m"], expected_apex, TOL, "ballistic apex height exact")
	_check_near(arc["horizontal_range_m"], expected_range, TOL, "ballistic horizontal range exact")


func _test_buoyancy_and_submersion() -> void:
	_check_near(Calc.compute_buoyant_force(0.5, 1000.0, 9.8), 4900.0, TOL, "Archimedes buoyant force exact")

	var crate: ObjectProfile = load("res://framework/physics/presets/wood_crate.tres")
	var eq_crate := Solver.solve_buoyancy_equilibrium(crate)
	_check(eq_crate["floats"] == true, "wood crate (8kg in 0.064m^3) floats")
	_check(eq_crate["equilibrium_submerged_fraction"] < 0.5, "wood crate floats mostly above water")

	var stone: ObjectProfile = load("res://framework/physics/presets/stone_block.tres")
	var eq_stone := Solver.solve_buoyancy_equilibrium(stone)
	_check(eq_stone["floats"] == false, "stone block sinks")
	_check_near(eq_stone["equilibrium_submerged_fraction"], 1.0, TOL, "sinking stone submerged fraction == 1.0")

	var step_above := Solver.compute_submerged_buoyancy_step(crate, 2.0, 0.0)
	_check_near(step_above["submerged_fraction"], 0.0, TOL, "above water submerged fraction == 0")
	var step_half := Solver.compute_submerged_buoyancy_step(crate, 0.0, 0.0)
	_check_near(step_half["submerged_fraction"], 0.5, TOL, "half submerged fraction == 0.5")


func _test_impact_fragility_and_acoustics() -> void:
	_check_near(Calc.compute_impact_impulse(4.0, 5.0, 0.0), 20.0, TOL, "impact impulse inelastic")
	_check_near(Calc.compute_impact_impulse(4.0, 5.0, 0.5), 30.0, TOL, "impact impulse with restitution")

	var glass_prof := ObjectProfile.from_material_preset(MaterialPreset.builtin(&"glass"), Vector3(0.2, 0.2, 0.2), 2.0, false)
	var hit_hard := Solver.evaluate_impact(glass_prof, 8.0)
	_check(hit_hard["fractured"] == true, "glass fractures above fragility_impulse_ns")

	var stone: ObjectProfile = load("res://framework/physics/presets/stone_block.tres")
	var hit_stone := Solver.evaluate_impact(stone, 2.5)
	_check(hit_stone["fractured"] == false, "stone survives 2.5 m/s drop")

	var paper_prof := ObjectProfile.from_material_preset(MaterialPreset.builtin(&"paper"), Vector3(0.3, 0.02, 0.22), 0.15, false)
	var brass: ObjectProfile = load("res://framework/physics/presets/brass_hardware.tres")
	var desk: ObjectProfile = load("res://framework/physics/presets/oak_desk.tres")
	var ac_paper := Calc.compute_impact_acoustic_radius(paper_prof, 2.5)
	var ac_brass := Calc.compute_impact_acoustic_radius(brass, 2.5)
	var ac_desk := Calc.compute_impact_acoustic_radius(desk, 2.5)
	var ac_stone := Calc.compute_impact_acoustic_radius(stone, 2.5)
	_check(ac_paper["alert_radius_m"] < ac_brass["alert_radius_m"], "brass louder than newspaper")
	_check(ac_brass["alert_radius_m"] < ac_desk["alert_radius_m"], "oak desk louder than brass")
	_check(ac_desk["alert_radius_m"] < ac_stone["alert_radius_m"], "stone block louder than oak desk")

	var mock_eco := MockEcologyWorldState.new()
	Solver.emit_impact_to_ecology(mock_eco, Vector3(1, 0, 2), brass, 3.0)
	_check(mock_eco.calls.size() == 1, "emit_impact_to_ecology emits sound to EcologyWorldState")
	if mock_eco.calls.size() == 1:
		_check(mock_eco.calls[0]["radius"] > 0.0, "emitted sound has positive radius")
		_check(mock_eco.calls[0]["intensity"] > 0.0, "emitted sound has positive intensity")
	mock_eco.free()


func _test_counterweight_balance() -> void:
	var bal := Calc.compute_counterweight_balance(10.0, 2.0, 20.0, 1.0, 9.8)
	_check(bal["is_balanced"] == true, "10kg*2m balances 20kg*1m")
	_check(bal["heavier_side"] == &"balanced", "balanced heavier_side")
	_check_near(bal["net_torque_nm"], 0.0, TOL, "balanced net torque == 0")

	var heavy_a := Calc.compute_counterweight_balance(15.0, 2.0, 10.0, 2.0, 9.8)
	_check(heavy_a["is_balanced"] == false, "15kg*2m > 10kg*2m not balanced")
	_check(heavy_a["heavier_side"] == &"a", "heavier side A")
	_check_near(heavy_a["net_torque_nm"], 10.0 * 9.8, TOL, "net torque A exact")

	var heavy_b := Calc.compute_counterweight_balance(5.0, 1.0, 12.0, 1.5, 9.8)
	_check(heavy_b["heavier_side"] == &"b", "heavier side B")


func _test_legacy_adapter() -> void:
	var legacy_res := load("res://interactables/PropPhysicsProfile.tres")
	_check(legacy_res != null, "legacy PropPhysicsProfile.tres exists")
	var adapted := ObjectProfile.from_legacy_prop_profile(legacy_res, 10.0)
	_check(adapted is ObjectProfile, "adapter returns PhysicalObjectProfile")
	_check_near(adapted.mass_kg, 10.0, TOL, "adapted default mass_scale preserves base mass")
	_check(adapted.carry_class == &"two_hand", "adapted 10kg carry class == two_hand")

	var from_null := ObjectProfile.from_legacy_prop_profile(null, 2.0)
	_check_near(from_null.mass_kg, 2.0, TOL, "null legacy gracefully defaults to base_mass_kg")
	_check(from_null.carry_class == &"one_hand", "null legacy 2kg carry class == one_hand")


func _test_rigid_body_application() -> void:
	var desk: ObjectProfile = load("res://framework/physics/presets/oak_desk.tres")
	var body := RigidBody3D.new()
	var mat := desk.apply_to_rigid_body(body)
	_check_near(body.mass, 48.0, TOL, "RigidBody3D mass applied")
	_check_near(body.linear_damp, desk.linear_damp, TOL, "RigidBody3D linear_damp applied")
	_check_near(body.angular_damp, desk.angular_damp, TOL, "RigidBody3D angular_damp applied")
	_check(mat != null and body.physics_material_override == mat, "PhysicsMaterial assigned")
	_check_near(mat.friction, desk.friction, TOL, "PhysicsMaterial friction applied")
	_check_near(mat.bounce, desk.bounce, TOL, "PhysicsMaterial bounce applied")
	_check(is_finite(body.mass) and is_finite(mat.friction) and is_finite(mat.bounce), "zero NaNs on RigidBody3D")
	body.free()


func _test_extreme_and_invalid_clamping() -> void:
	_check(is_finite(Calc.compute_mass(NAN, INF)), "compute_mass handles NaN/Inf")
	_check(is_finite(Calc.compute_buoyant_force(-10.0, NAN, -9.8)), "buoyancy handles negative/NaN")
	_check(is_finite(Calc.compute_throw_velocity(-1.0, -50.0, 5.0)), "throw handles negative/overshoot")
	_check(is_finite(Calc.compute_impact_impulse(-5.0, NAN, 2.0)), "impact impulse handles NaN")
	var zero_ac := Calc.compute_impact_acoustic_radius(null, 0.0)
	_check_near(zero_ac["alert_radius_m"], 0.0, TOL, "zero velocity produces zero acoustic radius")
	var zero_bal := Calc.compute_counterweight_balance(0.0, 0.0, 0.0, 0.0)
	_check(zero_bal["is_balanced"] == true and is_finite(zero_bal["imbalance_ratio"]), "zero counterweight safe")
