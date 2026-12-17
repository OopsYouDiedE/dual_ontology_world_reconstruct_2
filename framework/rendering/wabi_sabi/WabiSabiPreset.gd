@tool
class_name WabiSabiPreset
extends Resource
## Authored Wabi-Sabi atmospheric, lighting, ink, and surface patina preset for East of Babel.
## Applied via DreamCityAtmosphere.apply_preset() without mutating WhiteboxStyle.tres or Daylight.tres.

@export_group("Identity")
@export var preset_id: StringName = &"dusk_rain_mist"
@export var display_name: String = "Dusk Rain Mist"
@export var mood_note: String = ""

@export_group("Sky & Ambient")
@export var use_sky_background := true
@export var background_color := Color(0.145, 0.184, 0.243, 1.0)
@export var ambient_light_color := Color(0.596, 0.678, 0.780, 1.0)
@export_range(0.0, 2.0, 0.01) var ambient_light_energy := 0.62
@export_range(0.0, 1.0, 0.01) var ambient_light_sky_contribution := 0.42
@export var sky_zenith := Color(0.294, 0.365, 0.471, 1.0)
@export var sky_horizon := Color(0.851, 0.690, 0.549, 1.0)
@export var sky_cloud := Color(0.920, 0.855, 0.775, 1.0)
@export var sky_ground := Color(0.320, 0.310, 0.300, 1.0)
@export_range(0.0, 1.0, 0.01) var sky_coverage := 0.55

@export_group("Key & Fill Light")
@export var sun_color := Color(0.949, 0.722, 0.502, 1.0)
@export_range(0.0, 4.0, 0.01) var sun_energy := 1.15
@export var sun_rotation_degrees := Vector3(-22.0, 38.0, 0.0)
@export var fill_color := Color(0.596, 0.678, 0.780, 1.0)
@export_range(0.0, 2.0, 0.01) var fill_energy := 0.32

@export_group("Yugen Fog")
@export var fog_enabled := true
@export var fog_light_color := Color(0.710, 0.639, 0.592, 1.0)
@export_range(0.0, 2.0, 0.01) var fog_light_energy := 0.78
@export_range(0.0, 0.15, 0.001) var fog_density := 0.014
@export_range(0.0, 1.0, 0.01) var fog_sun_scatter := 0.35
@export var fog_height := 2.0
@export_range(-1.0, 1.0, 0.01) var fog_height_density := 0.10
@export_range(0.0, 1.0, 0.01) var fog_sky_affect := 0.45
@export var volumetric_fog_enabled := true
@export_range(0.0, 0.15, 0.001) var volumetric_fog_density := 0.018
@export var volumetric_fog_albedo := Color(0.831, 0.729, 0.643, 1.0)
@export var volumetric_fog_emission := Color(0.322, 0.278, 0.282, 1.0)
@export_range(0.0, 2.0, 0.01) var volumetric_fog_emission_energy := 0.06
@export_range(-0.9, 0.9, 0.01) var volumetric_fog_anisotropy := 0.55
@export_range(4.0, 128.0, 1.0) var volumetric_fog_length := 52.0

@export_group("Grading & Post")
@export_range(0.2, 2.5, 0.01) var tonemap_exposure := 1.0
@export_range(0.5, 1.5, 0.01) var adjustment_contrast := 1.05
@export_range(0.5, 1.5, 0.01) var adjustment_saturation := 0.92
@export_range(0.5, 1.5, 0.01) var adjustment_brightness := 1.0
@export var glow_enabled := true
@export_range(0.0, 2.0, 0.01) var glow_intensity := 0.24
@export_range(0.0, 2.0, 0.01) var glow_strength := 0.78
@export_range(0.0, 1.0, 0.005) var glow_bloom := 0.03
@export_range(0.5, 3.0, 0.05) var glow_hdr_threshold := 1.15
@export var ssao_enabled := true
@export_range(0.1, 2.5, 0.05) var ssao_radius := 0.80
@export_range(0.0, 3.0, 0.05) var ssao_intensity := 1.25

@export_group("Ligne Claire Ink & Shadow Floor")
@export var look_shadow_tint := Color(0.149, 0.220, 0.302, 1.0)
@export_range(0.0, 0.2, 0.005) var look_ambient_floor := 0.04
@export var ink_lit_color := Color(0.173, 0.137, 0.110, 1.0)
@export_range(0.0, 1.0, 0.01) var ink_lit_opacity := 0.50
@export var ink_dark_color := Color(0.320, 0.455, 0.610, 1.0)
@export_range(0.0, 1.0, 0.01) var ink_dark_opacity := 0.22
@export_range(2.0, 40.0, 0.5) var ink_fade_start := 18.0
@export_range(4.0, 80.0, 0.5) var ink_fade_end := 38.0

@export_group("Sabi Surface Defaults")
@export var plaster_color := Color(0.875, 0.835, 0.765, 1.0)
@export var stone_color := Color(0.706, 0.675, 0.627, 1.0)
@export var damp_color := Color(0.353, 0.337, 0.310, 1.0)
@export var moss_color := Color(0.431, 0.478, 0.396, 1.0)
@export var verdigris_color := Color(0.357, 0.494, 0.463, 1.0)
@export var accent_brass_color := Color(0.796, 0.643, 0.361, 1.0)
@export_range(0.0, 1.0, 0.01) var damp_strength := 0.48
@export_range(0.0, 1.0, 0.01) var moss_strength := 0.28
@export_range(0.0, 1.0, 0.01) var rain_streak_strength := 0.42
@export_range(0.0, 1.0, 0.01) var plaster_variation := 0.22


func to_ink_overrides() -> Dictionary:
	return {
		"lit_ink_color": ink_lit_color,
		"lit_ink_opacity": ink_lit_opacity,
		"dark_edge_color": ink_dark_color,
		"dark_edge_opacity": ink_dark_opacity,
		"fade_start": ink_fade_start,
		"fade_end": ink_fade_end,
	}


func to_material_params() -> Dictionary:
	return {
		"albedo_color": plaster_color,
		"damp_color": damp_color,
		"moss_color": moss_color,
		"verdigris_color": verdigris_color,
		"damp_strength": damp_strength,
		"moss_strength": moss_strength,
		"rain_streak_strength": rain_streak_strength,
		"plaster_variation": plaster_variation,
		"shadow_tint_fallback": look_shadow_tint,
	}
