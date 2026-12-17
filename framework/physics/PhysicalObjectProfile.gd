@tool
class_name PhysicalObjectProfile
extends Resource
## Unified physical parameter resource for ANY world object (newspaper, lantern,
## crate, oak desk, wheeled handcart, stone block). All handling, buoyancy, throw,
## counterweight, and acoustic behaviors derive solely from these parameters.

const MaterialPreset := preload("res://framework/physics/PhysicalMaterialPreset.gd")

@export var material_id: StringName = &"wood"
@export var dimensions_m: Vector3 = Vector3(0.4, 0.4, 0.4)
@export_range(0.0, 100.0, 0.0001) var volume_m3: float = 0.0
@export_range(10.0, 25000.0, 1.0) var density_kg_m3: float = 650.0
## Explicit mass in kg. When <= 0.0, auto-computed as density_kg_m3 * get_effective_volume_m3().
@export_range(0.0, 50000.0, 0.01) var mass_kg: float = 0.0

@export_group("Surface & Rolling")
@export_range(0.0, 2.0, 0.01) var static_friction_mu: float = 0.55
@export_range(0.0, 2.0, 0.01) var kinetic_friction_mu: float = 0.42
@export_range(0.001, 0.5, 0.001) var rolling_resistance_crr: float = 0.08
@export var has_wheels: bool = false
@export_range(0.0, 1.0, 0.01) var friction: float = 0.55
@export_range(0.0, 1.0, 0.01) var bounce: float = 0.12
@export_range(0.0, 10.0, 0.01) var linear_damp: float = 0.08
@export_range(0.0, 10.0, 0.01) var angular_damp: float = 0.12

@export_group("Buoyancy, Fragility & Acoustics")
@export_range(0.0, 3.0, 0.05) var buoyancy_factor: float = 1.0
@export_range(0.0, 10000.0, 1.0) var fragility_impulse_ns: float = 80.0
@export_range(0.0, 2.0, 0.05) var acoustic_loudness: float = 0.65

@export_group("Derived Classification")
## Optional cached carry class (&"pocket", &"one_hand", &"two_hand", &"heavy", &"immovable").
## Left empty to derive dynamically from effective mass.
@export var carry_class: StringName = &""


static func classify_mass_tier(p_mass_kg: float) -> StringName:
	var m := maxf(p_mass_kg if is_finite(p_mass_kg) else 0.0, 0.0)
	if m < 1.5:
		return &"pocket"
	if m < 6.0:
		return &"one_hand"
	if m < 35.0:
		return &"two_hand"
	if m < 90.0:
		return &"heavy"
	return &"immovable"


func get_effective_volume_m3() -> float:
	if volume_m3 > 0.0 and is_finite(volume_m3):
		return volume_m3
	var dims := dimensions_m.abs()
	var box_vol := dims.x * dims.y * dims.z
	if not is_finite(box_vol) or box_vol <= 1e-6:
		return 1e-6
	return box_vol


func get_effective_mass_kg() -> float:
	if mass_kg > 0.0 and is_finite(mass_kg):
		return maxf(mass_kg, 0.01)
	var eff_density := maxf(density_kg_m3 if is_finite(density_kg_m3) else 650.0, 1.0)
	var computed := get_effective_volume_m3() * eff_density
	if not is_finite(computed):
		return 0.01
	return maxf(computed, 0.01)


func get_effective_carry_class() -> StringName:
	if carry_class != &"":
		return carry_class
	return classify_mass_tier(get_effective_mass_kg())


func apply_to_rigid_body(body: RigidBody3D, surface: PhysicsMaterial = null) -> PhysicsMaterial:
	if body == null:
		return surface
	var eff_mass := get_effective_mass_kg()
	body.mass = eff_mass
	body.linear_damp = clampf(linear_damp if is_finite(linear_damp) else 0.08, 0.0, 100.0)
	body.angular_damp = clampf(angular_damp if is_finite(angular_damp) else 0.12, 0.0, 100.0)

	var mat := surface
	if mat == null:
		if body.physics_material_override != null:
			mat = body.physics_material_override
		else:
			mat = PhysicsMaterial.new()

	var eff_friction := friction if (friction > 0.0 and is_finite(friction)) else kinetic_friction_mu
	mat.friction = clampf(eff_friction if is_finite(eff_friction) else 0.55, 0.0, 1.0)
	mat.bounce = clampf(bounce if is_finite(bounce) else 0.12, 0.0, 1.0)
	body.physics_material_override = mat
	return mat


static func from_material_preset(
	preset: MaterialPreset,
	dims: Vector3,
	override_mass_kg: float = 0.0,
	wheels: bool = false
) -> PhysicalObjectProfile:
	var src: MaterialPreset = preset if preset != null else MaterialPreset.builtin(&"wood")
	var profile := new()
	profile.material_id = src.material_id
	profile.dimensions_m = dims.abs()
	profile.volume_m3 = 0.0
	profile.density_kg_m3 = src.density_kg_m3
	profile.mass_kg = maxf(override_mass_kg, 0.0)
	profile.static_friction_mu = src.static_friction_mu
	profile.kinetic_friction_mu = src.kinetic_friction_mu
	profile.rolling_resistance_crr = src.rolling_resistance_crr
	profile.has_wheels = wheels
	profile.friction = clampf(src.static_friction_mu, 0.0, 1.0)
	profile.bounce = clampf(src.bounce, 0.0, 1.0)
	profile.buoyancy_factor = src.buoyancy_factor
	profile.fragility_impulse_ns = src.fragility_impulse_ns
	profile.acoustic_loudness = src.acoustic_loudness
	profile.carry_class = classify_mass_tier(profile.get_effective_mass_kg())
	return profile


static func from_legacy_prop_profile(
	legacy: Resource,
	base_mass_kg: float = 8.0
) -> PhysicalObjectProfile:
	var profile := new()
	profile.material_id = &"wood"
	var safe_base := maxf(base_mass_kg if is_finite(base_mass_kg) else 8.0, 0.01)

	var mass_scale := 1.0
	var grip := 1.0
	var damping := 1.0
	var rebound := 1.0

	if legacy != null:
		var v_mass: Variant = legacy.get("mass_scale")
		if v_mass is float or v_mass is int:
			mass_scale = clampf(float(v_mass), 0.1, 10.0)
		var v_grip: Variant = legacy.get("grip")
		if v_grip is float or v_grip is int:
			grip = clampf(float(v_grip), 0.0, 4.0)
		var v_damp: Variant = legacy.get("damping")
		if v_damp is float or v_damp is int:
			damping = clampf(float(v_damp), 0.0, 10.0)
		var v_reb: Variant = legacy.get("rebound")
		if v_reb is float or v_reb is int:
			rebound = clampf(float(v_reb), 0.0, 5.0)

	profile.mass_kg = maxf(safe_base * mass_scale, 0.01)
	profile.static_friction_mu = clampf(0.55 * grip, 0.0, 2.0)
	profile.kinetic_friction_mu = clampf(0.42 * grip, 0.0, 2.0)
	profile.friction = clampf(0.55 * grip, 0.0, 1.0)
	profile.linear_damp = clampf(0.08 * damping, 0.0, 10.0)
	profile.angular_damp = clampf(0.12 * damping, 0.0, 10.0)
	profile.bounce = clampf(0.12 * rebound, 0.0, 1.0)
	profile.carry_class = classify_mass_tier(profile.mass_kg)
	return profile
