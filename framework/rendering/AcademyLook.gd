@tool
extends Resource
class_name AcademyLook
## A level's own look on top of the shared AcademyStage: grading, GI, outline and material
## globals in one blendable resource. A level asks for it by path through the capability
## `render_look` (AcademyLevelPipeline.with_overrides); AcademyStage applies it and mounts an
## AcademyLookBlender that blends between looks in 0.4 s (cubic in-out). One texture set for every
## asset, two layers of parameters (docs/design/desk-calibration-level.md §4):
##   material layer  -> global shader uniforms (look_*) read by LookToon.gdshader
##   screen layer    -> HallInk outline uniforms + LookGradeEffect (CompositorEffect, post-transparent)
## Baseline = clean hard-edged toon with the WPA blue/amber colour grammar; Deco = high-pressure
## anomaly; Riso = a 0.4–1.5 s cognitive pulse only (duotone capped at 0.62).

# ── material layer (global shader uniforms) ──
@export_range(0.0, 0.3, 0.005) var ramp_smoothness := 0.10
@export var shadow_tint := Color("1b2c4a")
@export_range(0.0, 0.2, 0.001) var shadow_floor := 0.065
@export_range(0.0, 1.0, 0.01) var specular_hard_cut := 0.35

# ── outline (HallInk) ──
@export_range(0.0, 1.0, 0.01) var outline_strength := 0.72
@export var outline_color := Color("141d2e")
## Grazing-angle boost of the depth threshold: T * (1 + k (1 - N·V)^3).
@export_range(0.0, 10.0, 0.1) var outline_grazing_gain := 5.5
## Polished metal (roughness < 0.22) keeps only its silhouette: crease ink × (1 - this).
@export_range(0.0, 1.0, 0.01) var outline_polish_suppress := 0.82
## Near-field silhouettes with a depth step below this (mm) fade out (0 = off): watch chains.
@export_range(0.0, 20.0, 0.1) var outline_fine_detail_mm := 0.0

# ── screen grade (LookGradeEffect) ──
@export_range(0.0, 1.0, 0.01) var wpa_band_weight := 0.25
@export var wpa_cold := Color("1b2a44")
@export var wpa_warm := Color("ffb84d")
@export_range(0.0, 1.0, 0.01) var deco_radial_vignette := 0.12
@export_range(0.5, 2.0, 0.01) var deco_gold_boost := 1.0
@export_range(0.0, 0.62, 0.01) var riso_duotone_mix := 0.0
@export_range(0.0, 6.0, 0.1) var riso_misregister_px := 0.0
@export_range(0.0, 0.5, 0.01) var riso_halftone_alpha := 0.0

# ── environment ──
@export var ambient_color := Color("1b2a44")
@export_range(0.0, 2.0, 0.01) var ambient_energy := 0.35
## Cold floor (linear radiance) the room surfaces and actors never fall below (0 = off): the dark
## coat and the stone corners keep their folds instead of turning into black blocks.
@export_range(0.0, 0.3, 0.001) var ambient_floor := 0.0
@export var background_color := Color("0e1420")
@export_range(0.2, 3.0, 0.01) var exposure := 1.05
@export_range(0.5, 3.0, 0.01) var glow_threshold := 1.25
@export_range(0.0, 1.0, 0.01) var glow_intensity := 0.22
@export var glow_blend_mode := Environment.GLOW_BLEND_MODE_SOFTLIGHT
@export_range(0.0, 2.0, 0.01) var sdfgi_energy := 0.75
@export_range(0.0, 1.0, 0.01) var sdfgi_bounce := 0.45
@export_range(0.0, 0.05, 0.0005) var fog_density := 0.0035
@export var fog_color := Color("2a3a55")
@export_range(0.5, 1.5, 0.01) var saturation := 0.92
@export_range(0.5, 1.5, 0.01) var contrast := 1.04
@export var contact_shadows_enabled := true
@export_range(0.0, 1.0, 0.01) var contact_shadow_blur := 0.22

const FLOATS := ["ramp_smoothness", "shadow_floor", "specular_hard_cut", "outline_strength",
	"outline_grazing_gain", "outline_polish_suppress", "outline_fine_detail_mm", "wpa_band_weight", "deco_radial_vignette",
	"deco_gold_boost", "riso_duotone_mix", "riso_misregister_px", "riso_halftone_alpha",
	"ambient_energy", "ambient_floor", "exposure", "glow_threshold", "glow_intensity", "sdfgi_energy", "sdfgi_bounce",
	"fog_density", "saturation", "contrast"]
const COLORS := ["shadow_tint", "outline_color", "wpa_cold", "wpa_warm", "ambient_color",
	"background_color", "fog_color"]

## Global shader uniforms (registered in project.godot [shader_globals]).
const GLOBALS := {"look_ramp_smoothness": "ramp_smoothness", "look_shadow_tint": "shadow_tint",
	"look_shadow_floor": "shadow_floor", "look_specular_hard_cut": "specular_hard_cut",
	"look_ambient_floor": "ambient_floor"}

## Cubic ease-in-out: soft start, decisive middle, no overshoot.
static func ease_cubic(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0

static func mix_looks(a: AcademyLook, b: AcademyLook, t: float) -> AcademyLook:
	var out := AcademyLook.new()
	for k in FLOATS:
		out.set(k, lerpf(float(a.get(k)), float(b.get(k)), t))
	for k in COLORS:
		out.set(k, (a.get(k) as Color).lerp(b.get(k) as Color, t))
	return out

func copy() -> AcademyLook:
	return mix_looks(self, self, 0.0)

## Grade the stage's own Environment (never a new one: the stage owns it).
func apply_environment(e: Environment) -> void:
	if e == null:
		return
	e.background_mode = Environment.BG_COLOR
	e.background_color = background_color
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = ambient_color
	e.ambient_light_energy = ambient_energy
	# AgX keeps a 2400 K lantern golden instead of clipping to white.
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = exposure
	e.glow_hdr_threshold = glow_threshold
	e.glow_intensity = glow_intensity
	e.glow_blend_mode = glow_blend_mode
	e.sdfgi_energy = sdfgi_energy
	e.sdfgi_bounce_feedback = sdfgi_bounce
	e.sdfgi_min_cell_size = 0.2
	e.fog_density = fog_density
	e.fog_light_color = fog_color
	e.adjustment_enabled = true
	e.adjustment_saturation = saturation
	e.adjustment_contrast = contrast
	# Desk-scale contact shading: small radius so paper on walnut keeps a thin dark rim only.
	e.ssao_radius = 0.42
	e.ssao_intensity = 1.6


## Apply Godot 4.8 Screen-Space Contact Shadows to a key Light3D (Forward+ only).
func apply_light_grounding(light: Light3D) -> void:
	if light == null or str(RenderingServer.get_current_rendering_method()) != "forward_plus":
		return
	light.shadow_contact_shadows_allow = contact_shadows_enabled
	light.shadow_contact_shadows_blur = contact_shadow_blur

func push_globals() -> void:
	for g in GLOBALS:
		var v: Variant = get(GLOBALS[g])
		RenderingServer.global_shader_parameter_set(g, v)

func apply_ink(m: ShaderMaterial) -> void:
	if m == null:
		return
	m.set_shader_parameter("opacity", outline_strength)
	# The ink multiplies the HDR scene: hand it the linear colour (#141D2E ≈ 0.007, 0.013, 0.028).
	var lin := outline_color.srgb_to_linear()
	m.set_shader_parameter("ink_color", Vector3(lin.r, lin.g, lin.b))
	m.set_shader_parameter("grazing_gain", outline_grazing_gain)
	m.set_shader_parameter("polish_suppress", outline_polish_suppress)
	m.set_shader_parameter("fine_detail_mm", outline_fine_detail_mm)
