class_name PhysicsCalculator
extends RefCounted
## Pure static mathematical engine for the Unified Physical Object System.
## Every object—newspaper, lantern, crate, oak desk, wheeled handcart, stone block—
## is evaluated through these exact formulas with zero per-object special cases.

const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const StrengthProfile := preload("res://framework/physics/CharacterStrengthProfile.gd")

const DEFAULT_GRAVITY: float = 9.8
const WATER_DENSITY_KG_M3: float = 1000.0
const WHEEL_STICTION_FACTOR: float = 1.35
const MAX_THROW_SPEED_MPS: float = 14.0
const DEFAULT_ARM_MASS_KG: float = 3.2
const ACOUSTIC_REF_SPL_DB: float = 54.0
const ACOUSTIC_AMBIENT_FLOOR_DB: float = 52.0
const ACOUSTIC_DECAY_DB_PER_DECADE: float = 22.0
const ACOUSTIC_MAX_RADIUS_M: float = 45.0


static func compute_mass(volume_m3: float, density_kg_m3: float) -> float:
	var vol := maxf(volume_m3 if is_finite(volume_m3) else 0.0, 0.0)
	var dens := maxf(density_kg_m3 if is_finite(density_kg_m3) else 0.0, 0.0)
	return vol * dens


static func compute_box_inertia(mass_kg: float, dimensions_m: Vector3) -> Vector3:
	var m := maxf(mass_kg if is_finite(mass_kg) else 0.0, 0.0)
	var d := dimensions_m.abs()
	var factor := m / 12.0
	return Vector3(
		factor * (d.y * d.y + d.z * d.z),
		factor * (d.x * d.x + d.z * d.z),
		factor * (d.x * d.x + d.y * d.y)
	)


static func classify_carry_class(mass_kg: float) -> StringName:
	return ObjectProfile.classify_mass_tier(mass_kg)


static func evaluate_handling(
	profile: ObjectProfile,
	strength: StrengthProfile = null,
	cargo_mass_kg: float = 0.0
) -> Dictionary:
	var actor: StrengthProfile = strength if strength != null else StrengthProfile.default_detective()
	var base_mass := profile.get_effective_mass_kg() if profile != null else 1.0
	var extra_cargo := maxf(cargo_mass_kg if is_finite(cargo_mass_kg) else 0.0, 0.0)
	var total_mass := maxf(base_mass + extra_cargo, 0.01)
	var weight_n := total_mass * DEFAULT_GRAVITY

	var dims := profile.dimensions_m.abs() if profile != null else Vector3(0.4, 0.4, 0.4)
	var axes := [dims.x, dims.y, dims.z]
	axes.sort()
	var mid_span: float = axes[1]
	var max_dim: float = axes[2]

	var has_wheels := profile.has_wheels if profile != null else false
	var static_mu := maxf(profile.static_friction_mu if profile != null else 0.55, 0.01)
	var kinetic_mu := maxf(profile.kinetic_friction_mu if profile != null else 0.42, 0.01)
	var crr := maxf(profile.rolling_resistance_crr if profile != null else 0.08, 0.005)

	var breakaway_force_n: float
	var kinetic_resist_n: float
	if has_wheels:
		kinetic_resist_n = weight_n * crr
		breakaway_force_n = kinetic_resist_n * WHEEL_STICTION_FACTOR
	else:
		breakaway_force_n = weight_n * static_mu
		kinetic_resist_n = weight_n * kinetic_mu

	var no_cargo := extra_cargo <= 1e-6
	var can_pocket := no_cargo and (weight_n <= actor.one_hand_lift_n * 0.35) and (max_dim <= 0.35)
	var can_one_hand := no_cargo and (weight_n <= actor.one_hand_lift_n) and (mid_span <= actor.max_grip_span_m * 0.60)
	var can_two_hand := no_cargo and (weight_n <= actor.two_hand_lift_n) and (mid_span <= actor.max_grip_span_m)
	var can_push := breakaway_force_n <= actor.max_push_force_n

	var capability: StringName
	if can_pocket:
		capability = &"pocket_carry"
	elif can_one_hand:
		capability = &"one_hand_carry"
	elif can_two_hand:
		capability = &"two_hand_carry"
	elif can_push:
		capability = &"push_pull_roll"
	else:
		capability = &"too_heavy_requires_assist"

	var can_carry := can_pocket or can_one_hand or can_two_hand
	var carry_speed_multiplier := 0.0
	if can_carry:
		var lift_ratio := weight_n / maxf(actor.two_hand_lift_n, 1.0)
		carry_speed_multiplier = clampf(1.0 - 0.35 * lift_ratio, 0.55, 1.0)

	var push_velocity_mps := 0.0
	var push_accel_mps2 := 0.0
	if can_push:
		var max_push := maxf(actor.max_push_force_n, 1.0)
		var force_margin := clampf(1.0 - (kinetic_resist_n / max_push), 0.0, 1.0)
		var inertia_factor := 1.0 / (1.0 + total_mass / maxf(actor.body_mass_kg * 3.5, 1.0))
		push_velocity_mps = actor.base_push_speed_mps * pow(force_margin, 0.55) * inertia_factor
		push_accel_mps2 = maxf((actor.max_push_force_n - kinetic_resist_n) / total_mass, 0.0)

	var effort_ratio := clampf(breakaway_force_n / maxf(actor.max_push_force_n, 1.0), 0.0, 10.0)

	return {
		"total_mass_kg": total_mass,
		"weight_n": weight_n,
		"carry_class": classify_carry_class(total_mass),
		"capability": capability,
		"can_carry": can_carry,
		"can_push": can_push,
		"breakaway_force_n": breakaway_force_n,
		"kinetic_resist_n": kinetic_resist_n,
		"carry_speed_multiplier": carry_speed_multiplier,
		"push_velocity_mps": push_velocity_mps,
		"push_accel_mps2": push_accel_mps2,
		"effort_ratio": effort_ratio,
		"has_wheels": has_wheels,
	}


static func compute_throw_velocity(
	mass_kg: float,
	player_strength_n: float = 220.0,
	charge_01: float = 1.0
) -> float:
	var m := maxf(mass_kg if is_finite(mass_kg) else 0.0, 0.01)
	var strength := maxf(player_strength_n if is_finite(player_strength_n) else 0.0, 0.0)
	if strength <= 0.0:
		return 0.0
	if m * DEFAULT_GRAVITY > strength * 1.1:
		return 0.0
	var charge := clampf(charge_01 if is_finite(charge_01) else 0.0, 0.0, 1.0)
	var impulse_ns := strength * 0.255 * lerpf(0.35, 1.0, charge)
	var v_mps := impulse_ns / (m + DEFAULT_ARM_MASS_KG)
	return clampf(v_mps, 0.0, MAX_THROW_SPEED_MPS)


static func compute_throw_arc_apex(
	launch_speed_mps: float,
	launch_angle_deg: float = 35.0,
	gravity: float = DEFAULT_GRAVITY
) -> Dictionary:
	var v := maxf(launch_speed_mps if is_finite(launch_speed_mps) else 0.0, 0.0)
	var g := maxf(gravity if is_finite(gravity) else DEFAULT_GRAVITY, 0.01)
	var rad := deg_to_rad(clampf(launch_angle_deg, 0.0, 89.0))
	var vx := v * cos(rad)
	var vy := v * sin(rad)
	var apex_height_m := (vy * vy) / (2.0 * g)
	var flight_time_s := (2.0 * vy) / g
	var horizontal_range_m := vx * flight_time_s
	return {
		"apex_height_m": apex_height_m,
		"flight_time_s": flight_time_s,
		"horizontal_range_m": horizontal_range_m,
	}


static func compute_buoyant_force(
	submerged_vol_m3: float,
	fluid_density: float = WATER_DENSITY_KG_M3,
	gravity: float = DEFAULT_GRAVITY
) -> float:
	var vol := maxf(submerged_vol_m3 if is_finite(submerged_vol_m3) else 0.0, 0.0)
	var rho := maxf(fluid_density if is_finite(fluid_density) else 0.0, 0.0)
	var g := maxf(gravity if is_finite(gravity) else 0.0, 0.0)
	return vol * rho * g


static func compute_impact_impulse(
	mass_kg: float,
	rel_velocity: float,
	restitution: float = 0.0
) -> float:
	var m := maxf(mass_kg if is_finite(mass_kg) else 0.0, 0.0)
	var v := absf(rel_velocity if is_finite(rel_velocity) else 0.0)
	var e := clampf(restitution if is_finite(restitution) else 0.0, 0.0, 1.0)
	return (1.0 + e) * m * v


static func compute_impact_acoustic_radius(
	profile: ObjectProfile,
	rel_velocity_mps: float,
	surface_loudness: float = 0.65
) -> Dictionary:
	var m := profile.get_effective_mass_kg() if profile != null else 1.0
	var v := absf(rel_velocity_mps if is_finite(rel_velocity_mps) else 0.0)
	var energy_j := 0.5 * m * v * v
	if energy_j <= 1e-6:
		return {
			"energy_j": 0.0,
			"spl_db": 0.0,
			"alert_radius_m": 0.0,
			"intensity_01": 0.0,
		}
	var obj_loud := maxf(profile.acoustic_loudness if profile != null else 0.65, 0.05)
	var surf_loud := maxf(surface_loudness if is_finite(surface_loudness) else 0.65, 0.10)
	var acoustic_energy := maxf(energy_j * (obj_loud * surf_loud) / 0.4225, 1e-9)
	var spl_db := clampf(ACOUSTIC_REF_SPL_DB + 10.0 * (log(acoustic_energy) / log(10.0)), 0.0, 115.0)

	var alert_radius_m: float
	if spl_db > ACOUSTIC_AMBIENT_FLOOR_DB:
		alert_radius_m = clampf(
			pow(10.0, (spl_db - ACOUSTIC_AMBIENT_FLOOR_DB) / ACOUSTIC_DECAY_DB_PER_DECADE),
			0.0,
			ACOUSTIC_MAX_RADIUS_M
		)
	else:
		alert_radius_m = 0.5 * clampf(spl_db / ACOUSTIC_AMBIENT_FLOOR_DB, 0.0, 1.0)

	var intensity_01 := clampf((spl_db - 40.0) / 55.0, 0.0, 1.0)
	return {
		"energy_j": energy_j,
		"spl_db": spl_db,
		"alert_radius_m": alert_radius_m,
		"intensity_01": intensity_01,
	}


static func compute_counterweight_balance(
	mass_a: float,
	lever_a: float,
	mass_b: float,
	lever_b: float,
	gravity: float = DEFAULT_GRAVITY
) -> Dictionary:
	var g := maxf(gravity if is_finite(gravity) else DEFAULT_GRAVITY, 0.0)
	var torque_a_nm := maxf(mass_a if is_finite(mass_a) else 0.0, 0.0) * maxf(lever_a if is_finite(lever_a) else 0.0, 0.0) * g
	var torque_b_nm := maxf(mass_b if is_finite(mass_b) else 0.0, 0.0) * maxf(lever_b if is_finite(lever_b) else 0.0, 0.0) * g
	var net_torque_nm := torque_a_nm - torque_b_nm
	var total_torque := torque_a_nm + torque_b_nm
	var imbalance_ratio := 0.0 if total_torque <= 1e-6 else clampf(net_torque_nm / total_torque, -1.0, 1.0)
	var is_balanced := absf(net_torque_nm) <= maxf(0.02 * total_torque, 0.1)
	var heavier_side: StringName = &"balanced"
	if not is_balanced:
		heavier_side = &"a" if net_torque_nm > 0.0 else &"b"
	return {
		"torque_a_nm": torque_a_nm,
		"torque_b_nm": torque_b_nm,
		"net_torque_nm": net_torque_nm,
		"imbalance_ratio": imbalance_ratio,
		"is_balanced": is_balanced,
		"heavier_side": heavier_side,
	}


## Stribeck static-to-kinetic friction coefficient curve:
## mu_eff(v) = mu_k + (mu_s - mu_k) * exp(-(v / v_s)^2)
## Produces authentic breakaway resistance at v ~ 0 that drops cleanly into kinetic glide.
static func compute_stribeck_friction_coeff(
	speed_mps: float,
	mu_static: float,
	mu_kinetic: float,
	stribeck_vel_mps: float = 0.22
) -> float:
	var v := absf(speed_mps if is_finite(speed_mps) else 0.0)
	var ms := maxf(mu_static if is_finite(mu_static) else 0.0, 0.0)
	var mk := clampf(mu_kinetic if is_finite(mu_kinetic) else 0.0, 0.0, ms)
	var vs := maxf(stribeck_vel_mps if is_finite(stribeck_vel_mps) else 0.22, 0.02)
	var ratio := v / vs
	return mk + (ms - mk) * exp(-(ratio * ratio))


## Stribeck resistance force in Newtons: F_resist = N * mu_eff(v).
static func compute_stribeck_resistance_n(
	speed_mps: float,
	normal_force_n: float,
	mu_static: float,
	mu_kinetic: float,
	stribeck_vel_mps: float = 0.22
) -> float:
	var fn := maxf(normal_force_n if is_finite(normal_force_n) else 0.0, 0.0)
	return fn * compute_stribeck_friction_coeff(speed_mps, mu_static, mu_kinetic, stribeck_vel_mps)


## Rotational inertia around a barrel's rolling symmetry axis:
## I = k * m * r^2 (empty hollow oak k=0.84, granular powder k=0.52, sloshing water core k=0.38, solid k=0.50).
static func compute_barrel_inertia(
	mass_kg: float,
	radius_m: float,
	fill_mode: StringName = &"empty"
) -> float:
	var m := maxf(mass_kg if is_finite(mass_kg) else 1.0, 0.01)
	var r := maxf(radius_m if is_finite(radius_m) else 0.32, 0.02)
	var k := 0.84
	match fill_mode:
		&"water":
			k = 0.38
		&"powder":
			k = 0.52
		&"solid":
			k = 0.50
		_:
			k = 0.84
	return k * m * r * r


## Slope force decomposition for wheeled or sliding heavy props on inclined ramps.
## slope_grade_signed: > 0 pushing uphill, < 0 pushing downhill (equals sin(theta) along heading).
static func compute_slope_force_balance(
	total_mass_kg: float,
	slope_grade_signed: float,
	crr_or_mu: float,
	max_push_force_n: float,
	gravity: float = DEFAULT_GRAVITY
) -> Dictionary:
	var m := maxf(total_mass_kg if is_finite(total_mass_kg) else 1.0, 0.01)
	var g := maxf(gravity if is_finite(gravity) else DEFAULT_GRAVITY, 0.0)
	var sin_t := clampf(slope_grade_signed if is_finite(slope_grade_signed) else 0.0, -0.75, 0.75)
	var cos_t := sqrt(maxf(0.0, 1.0 - sin_t * sin_t))
	var normal_n := m * g * cos_t
	var grav_along_n := m * g * sin_t
	var mu := maxf(crr_or_mu if is_finite(crr_or_mu) else 0.05, 0.005)
	var push_n := maxf(max_push_force_n if is_finite(max_push_force_n) else 0.0, 0.0)
	var roll_resist_n := normal_n * mu
	var total_resist_n := roll_resist_n + grav_along_n
	var net_accel_mps2 := (push_n - total_resist_n) / m
	var speed_mult := clampf(1.0 - maxf(sin_t, 0.0) * 1.15 + maxf(-sin_t, 0.0) * 0.45, 0.42, 1.38)
	var breakaway_needed_n := roll_resist_n * WHEEL_STICTION_FACTOR + maxf(grav_along_n, 0.0)
	return {
		"normal_n": normal_n,
		"grav_along_n": grav_along_n,
		"roll_resist_n": roll_resist_n,
		"total_resist_n": total_resist_n,
		"net_accel_mps2": net_accel_mps2,
		"speed_mult": speed_mult,
		"can_climb": push_n > breakaway_needed_n,
		"can_hold_hill": (push_n * 1.15) >= absf(grav_along_n),
	}
