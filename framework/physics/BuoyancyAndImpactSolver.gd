class_name BuoyancyAndImpactSolver
extends RefCounted
## Higher-level buoyancy equilibrium, water-step, fragility/impact, and
## EcologyWorldState acoustic-stimulus solver built on PhysicsCalculator.

const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const Calc := preload("res://framework/physics/PhysicsCalculator.gd")


static func solve_buoyancy_equilibrium(
	profile: ObjectProfile,
	fluid_density_kg_m3: float = Calc.WATER_DENSITY_KG_M3,
	gravity: float = Calc.DEFAULT_GRAVITY
) -> Dictionary:
	var vol := profile.get_effective_volume_m3() if profile != null else 0.064
	var mass := profile.get_effective_mass_kg() if profile != null else 8.0
	var b_factor := maxf(profile.buoyancy_factor if profile != null else 1.0, 0.0)
	var rho_f := maxf(fluid_density_kg_m3 if is_finite(fluid_density_kg_m3) else 1000.0, 0.0)
	var g := maxf(gravity if is_finite(gravity) else Calc.DEFAULT_GRAVITY, 0.0)

	var eff_density := mass / maxf(vol, 1e-6)
	var buoyancy_ratio := (rho_f * b_factor) / maxf(eff_density, 1e-6)
	var floats := buoyancy_ratio >= 1.0
	var equilibrium_submerged_fraction := clampf(1.0 / maxf(buoyancy_ratio, 1e-6), 0.0, 1.0)
	var max_buoyant_force_n := Calc.compute_buoyant_force(vol * b_factor, rho_f, g)
	var weight_n := mass * g

	return {
		"effective_density_kg_m3": eff_density,
		"buoyancy_ratio": buoyancy_ratio,
		"floats": floats,
		"equilibrium_submerged_fraction": equilibrium_submerged_fraction,
		"max_buoyant_force_n": max_buoyant_force_n,
		"weight_n": weight_n,
		"net_submerged_force_n": max_buoyant_force_n - weight_n,
	}


static func compute_submerged_buoyancy_step(
	profile: ObjectProfile,
	object_center_y: float,
	water_surface_y: float,
	vertical_velocity_mps: float = 0.0,
	fluid_density_kg_m3: float = Calc.WATER_DENSITY_KG_M3,
	gravity: float = Calc.DEFAULT_GRAVITY
) -> Dictionary:
	var vol := profile.get_effective_volume_m3() if profile != null else 0.064
	var mass := profile.get_effective_mass_kg() if profile != null else 8.0
	var height := maxf(absf(profile.dimensions_m.y) if profile != null else 0.4, 0.01)
	var b_factor := maxf(profile.buoyancy_factor if profile != null else 1.0, 0.0)

	var bottom_y := object_center_y - 0.5 * height
	var submerged_height := clampf(water_surface_y - bottom_y, 0.0, height)
	var submerged_fraction := submerged_height / height
	var submerged_vol_m3 := vol * submerged_fraction
	var buoyant_force_n := Calc.compute_buoyant_force(
		submerged_vol_m3 * b_factor,
		fluid_density_kg_m3,
		gravity
	)
	var weight_n := mass * maxf(gravity, 0.0)
	var v_y := vertical_velocity_mps if is_finite(vertical_velocity_mps) else 0.0
	var drag_force_n := -submerged_fraction * (6.0 * v_y + 18.0 * v_y * absf(v_y))
	var net_vertical_force_n := buoyant_force_n - weight_n + drag_force_n

	return {
		"submerged_fraction": submerged_fraction,
		"submerged_volume_m3": submerged_vol_m3,
		"buoyant_force_n": buoyant_force_n,
		"drag_force_n": drag_force_n,
		"net_vertical_force_n": net_vertical_force_n,
	}


static func evaluate_impact(
	profile: ObjectProfile,
	rel_velocity_mps: float,
	surface_loudness: float = 0.65,
	surface_restitution: float = 0.0
) -> Dictionary:
	var mass := profile.get_effective_mass_kg() if profile != null else 1.0
	var e := surface_restitution if surface_restitution > 0.0 else (profile.bounce if profile != null else 0.0)
	var impulse_ns := Calc.compute_impact_impulse(mass, rel_velocity_mps, e)
	var threshold := profile.fragility_impulse_ns if profile != null else 80.0
	var fractured := (threshold > 0.0) and (impulse_ns >= threshold)
	var damage_ratio := 0.0 if threshold <= 0.0 else (impulse_ns / threshold)
	var acoustic := Calc.compute_impact_acoustic_radius(profile, rel_velocity_mps, surface_loudness)

	return {
		"impulse_ns": impulse_ns,
		"fragility_threshold_ns": threshold,
		"fractured": fractured,
		"damage_ratio": damage_ratio,
		"energy_j": acoustic["energy_j"],
		"spl_db": acoustic["spl_db"],
		"alert_radius_m": acoustic["alert_radius_m"],
		"intensity_01": acoustic["intensity_01"],
	}


static func emit_impact_to_ecology(
	ecology_world_state: Node,
	world_pos: Vector3,
	profile: ObjectProfile,
	rel_velocity_mps: float,
	source: Node = null,
	surface_loudness: float = 0.65
) -> Dictionary:
	var result := evaluate_impact(profile, rel_velocity_mps, surface_loudness)
	if ecology_world_state != null and ecology_world_state.has_method("emit_sound"):
		var radius: float = result["alert_radius_m"]
		var intensity: float = result["intensity_01"]
		if radius > 0.0 and intensity > 0.0:
			ecology_world_state.call("emit_sound", world_pos, radius, intensity, source)
	return result
