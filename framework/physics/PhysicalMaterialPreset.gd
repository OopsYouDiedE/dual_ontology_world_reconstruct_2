@tool
class_name PhysicalMaterialPreset
extends Resource
## Canonical material properties shared across all physical objects.
## Individual objects only vary their physical parameters (dimensions, mass, wheels, etc.)
## while inheriting consistent material physics and acoustic behavior.

@export var material_id: StringName = &"wood"
@export_range(10.0, 25000.0, 1.0) var density_kg_m3: float = 650.0
@export_range(0.0, 2.0, 0.01) var static_friction_mu: float = 0.55
@export_range(0.0, 2.0, 0.01) var kinetic_friction_mu: float = 0.42
@export_range(0.0, 1.0, 0.01) var bounce: float = 0.12
@export_range(0.001, 0.5, 0.001) var rolling_resistance_crr: float = 0.08
@export_range(0.0, 3.0, 0.05) var buoyancy_factor: float = 1.0
@export_range(0.0, 2.0, 0.05) var absorption_rate: float = 0.0
@export_range(0.0, 10000.0, 1.0) var fragility_impulse_ns: float = 80.0
@export_range(0.0, 2.0, 0.05) var acoustic_loudness: float = 0.65


static func builtin(id: StringName) -> PhysicalMaterialPreset:
	var preset := new()
	preset.material_id = id
	match id:
		&"paper":
			preset.density_kg_m3 = 700.0
			preset.static_friction_mu = 0.50
			preset.kinetic_friction_mu = 0.38
			preset.bounce = 0.02
			preset.rolling_resistance_crr = 0.12
			preset.buoyancy_factor = 1.0
			preset.absorption_rate = 0.35
			preset.fragility_impulse_ns = 35.0
			preset.acoustic_loudness = 0.25
		&"wood":
			preset.density_kg_m3 = 650.0
			preset.static_friction_mu = 0.55
			preset.kinetic_friction_mu = 0.42
			preset.bounce = 0.12
			preset.rolling_resistance_crr = 0.08
			preset.buoyancy_factor = 1.0
			preset.absorption_rate = 0.04
			preset.fragility_impulse_ns = 90.0
			preset.acoustic_loudness = 0.65
		&"brass":
			preset.density_kg_m3 = 8500.0
			preset.static_friction_mu = 0.45
			preset.kinetic_friction_mu = 0.35
			preset.bounce = 0.25
			preset.rolling_resistance_crr = 0.04
			preset.buoyancy_factor = 0.45
			preset.absorption_rate = 0.0
			preset.fragility_impulse_ns = 120.0
			preset.acoustic_loudness = 1.0
		&"iron":
			preset.density_kg_m3 = 7870.0
			preset.static_friction_mu = 0.58
			preset.kinetic_friction_mu = 0.44
			preset.bounce = 0.18
			preset.rolling_resistance_crr = 0.025
			preset.buoyancy_factor = 0.40
			preset.absorption_rate = 0.0
			preset.fragility_impulse_ns = 600.0
			preset.acoustic_loudness = 1.15
		&"stone":
			preset.density_kg_m3 = 2400.0
			preset.static_friction_mu = 0.65
			preset.kinetic_friction_mu = 0.55
			preset.bounce = 0.06
			preset.rolling_resistance_crr = 0.10
			preset.buoyancy_factor = 0.40
			preset.absorption_rate = 0.01
			preset.fragility_impulse_ns = 900.0
			preset.acoustic_loudness = 0.85
		&"glass":
			preset.density_kg_m3 = 2500.0
			preset.static_friction_mu = 0.35
			preset.kinetic_friction_mu = 0.25
			preset.bounce = 0.15
			preset.rolling_resistance_crr = 0.05
			preset.buoyancy_factor = 0.50
			preset.absorption_rate = 0.0
			preset.fragility_impulse_ns = 12.0
			preset.acoustic_loudness = 1.10
		&"cloth":
			preset.density_kg_m3 = 320.0
			preset.static_friction_mu = 0.62
			preset.kinetic_friction_mu = 0.50
			preset.bounce = 0.01
			preset.rolling_resistance_crr = 0.18
			preset.buoyancy_factor = 0.90
			preset.absorption_rate = 0.50
			preset.fragility_impulse_ns = 60.0
			preset.acoustic_loudness = 0.15
		_:
			preset.density_kg_m3 = 650.0
			preset.static_friction_mu = 0.55
			preset.kinetic_friction_mu = 0.42
			preset.bounce = 0.12
			preset.rolling_resistance_crr = 0.08
			preset.buoyancy_factor = 1.0
			preset.absorption_rate = 0.0
			preset.fragility_impulse_ns = 80.0
			preset.acoustic_loudness = 0.65
	return preset
