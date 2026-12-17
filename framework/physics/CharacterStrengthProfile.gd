@tool
class_name CharacterStrengthProfile
extends Resource
## Actor-side physical capabilities used by PhysicsCalculator.evaluate_handling().
## Paired with any PhysicalObjectProfile so carry/push/throw eligibility emerges
## strictly from physical parameters rather than per-object hardcoded branches.

@export var profile_id: StringName = &"detective_1900"
@export_range(20.0, 250.0, 0.5) var body_mass_kg: float = 65.0
@export_range(5.0, 500.0, 1.0) var one_hand_lift_n: float = 45.0
@export_range(20.0, 2000.0, 1.0) var two_hand_lift_n: float = 220.0
@export_range(20.0, 3000.0, 1.0) var max_push_force_n: float = 320.0
@export_range(0.2, 2.0, 0.05) var max_grip_span_m: float = 0.85
@export_range(0.5, 6.0, 0.05) var base_walk_speed_mps: float = 1.85
@export_range(1.0, 10.0, 0.05) var base_push_speed_mps: float = 2.90
@export_range(0.5, 20.0, 0.1) var arm_effective_mass_kg: float = 3.2
@export_range(5.0, 300.0, 1.0) var throw_impulse_max_ns: float = 56.0


static func default_detective() -> CharacterStrengthProfile:
	return new()


static func injured_detective() -> CharacterStrengthProfile:
	var p := new()
	p.profile_id = &"detective_injured"
	p.one_hand_lift_n = 25.0
	p.two_hand_lift_n = 120.0
	p.max_push_force_n = 180.0
	p.base_walk_speed_mps = 1.45
	p.base_push_speed_mps = 2.00
	p.throw_impulse_max_ns = 32.0
	return p


static func strong_porter() -> CharacterStrengthProfile:
	var p := new()
	p.profile_id = &"dock_porter"
	p.body_mass_kg = 82.0
	p.one_hand_lift_n = 85.0
	p.two_hand_lift_n = 420.0
	p.max_push_force_n = 540.0
	p.max_grip_span_m = 1.00
	p.base_walk_speed_mps = 1.95
	p.base_push_speed_mps = 3.20
	p.throw_impulse_max_ns = 82.0
	return p
