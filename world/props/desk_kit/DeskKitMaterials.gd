@tool
extends RefCounted
## LookToon material table for the desk kit (docs/design/desk-calibration-level.md §3).
## Values come from the Look-Dev spec; the look (AcademyLook) moves only the global layer
## (ramp softness, shadow tint/floor, specular cut), so these stay fixed per material.

const LOOK_TOON := preload("res://framework/rendering/surfaces/LookToon.gdshader")
const LOOK_FLOOR := 0.065
const COLD_RIM := Color("6f93b8")
const WARM_RIM := Color("f2c672")

const TABLE := {
	# sheet of laid paper: warm parchment white (never #FFFFFF), matte, high floor (0.14)
	"paper": {"albedo": Color("eae1cc"), "roughness": 0.90, "steps": 2, "smooth": 1.4,
		"fresnel": 0.05, "rim": COLD_RIM, "floor": 0.14, "spec_threshold": 0.9, "spec": 0.2},
	"envelope": {"albedo": Color("e0d3b6"), "roughness": 0.88, "steps": 2, "smooth": 1.4,
		"fresnel": 0.05, "rim": COLD_RIM, "floor": 0.13, "spec_threshold": 0.9, "spec": 0.2},
	# ink: deep indigo-brown, a touch glossier than the paper (0.62)
	"ink": {"albedo": Color("2a1e17"), "roughness": 0.62, "steps": 2, "smooth": 1.0,
		"fresnel": 0.0, "rim": COLD_RIM, "floor": 0.09, "spec_threshold": 0.7, "spec": 0.5},
	"stamp": {"albedo": Color("7a2c2a"), "roughness": 0.85, "steps": 2, "smooth": 1.2,
		"fresnel": 0.05, "rim": COLD_RIM, "floor": 0.12, "spec_threshold": 0.9, "spec": 0.2},
	"wax": {"albedo": Color("8e181b"), "roughness": 0.34, "steps": 2, "smooth": 0.6,
		"fresnel": 0.18, "rim": WARM_RIM, "floor": 0.10, "spec_threshold": 0.62, "spec": 0.7},
	# brushed brass lantern body: 3-band metal hard cut, warm rim
	"brass_brushed": {"albedo": Color("b88d44"), "roughness": 0.36, "metallic": 0.80, "steps": 3,
		"smooth": 0.5, "fresnel": 0.40, "rim": WARM_RIM, "floor": 0.075, "spec_threshold": 0.62, "spec": 0.6, "metal_fill": 0.22},
	# polished watch brass: 15 % brighter, 2-band, strong cold contour instead of heavy ink
	"brass_polished": {"albedo": Color("c89b45"), "roughness": 0.26, "metallic": 0.85, "steps": 2,
		"smooth": 0.3, "fresnel": 0.45, "rim": WARM_RIM, "floor": 0.09, "spec_threshold": 0.58, "spec": 0.7, "metal_fill": 0.18},
	# watch chain: same brass, burnished links (roughness < 0.22 keeps only their silhouette ink)
	"brass_chain": {"albedo": Color("c89b45"), "roughness": 0.18, "metallic": 0.85, "steps": 2,
		"smooth": 0.5, "fresnel": 0.35, "rim": WARM_RIM, "floor": 0.10, "spec_threshold": 0.6, "spec": 0.6, "metal_fill": 0.22},
	"porcelain": {"albedo": Color("f2efe6"), "roughness": 0.38, "steps": 2, "smooth": 1.0,
		"fresnel": 0.08, "rim": COLD_RIM, "floor": 0.34, "spec_threshold": 0.85, "spec": 0.15},
	"blued_steel": {"albedo": Color("0f1726"), "roughness": 0.30, "metallic": 0.75, "steps": 2,
		"smooth": 0.6, "fresnel": 0.3, "rim": COLD_RIM, "floor": 0.05, "spec_threshold": 0.6, "spec": 0.5},
	"iron": {"albedo": Color("2b2d31"), "roughness": 0.55, "metallic": 0.7, "steps": 3,
		"smooth": 0.8, "fresnel": 0.2, "rim": COLD_RIM, "floor": 0.09, "spec_threshold": 0.7, "spec": 0.5},
}

static var _cache := {}
static var _chimney_shader: Shader = null
static var _pen_font: Font = null

static func toon(key: String, unique := true) -> ShaderMaterial:
	if not unique and _cache.has(key):
		return _cache[key]
	var p: Dictionary = TABLE[key]
	var m := ShaderMaterial.new()
	m.shader = LOOK_TOON
	m.set_shader_parameter("albedo", p.albedo)
	m.set_shader_parameter("roughness", p.roughness)
	m.set_shader_parameter("metallic", float(p.get("metallic", 0.0)))
	m.set_shader_parameter("specular", float(p.get("spec", 0.5)))
	m.set_shader_parameter("ramp_steps", int(p.steps))
	m.set_shader_parameter("ramp_smoothness_scale", float(p.smooth))
	m.set_shader_parameter("fresnel_strength", float(p.fresnel))
	m.set_shader_parameter("fresnel_color", p.rim)
	m.set_shader_parameter("shadow_floor_scale", float(p.floor) / LOOK_FLOOR)
	m.set_shader_parameter("spec_threshold", float(p.spec_threshold))
	m.set_shader_parameter("metal_fill", float(p.get("metal_fill", 0.0)))
	if not unique:
		_cache[key] = m
	return m

## Warm blown glass of the lantern chimney: Fresnel radial amber rim, clear center for the flame.
static func chimney_glass() -> ShaderMaterial:
	if _chimney_shader == null:
		_chimney_shader = Shader.new()
		_chimney_shader.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.34, 1.0);
uniform float glow_energy = 0.55;
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.4);
	float smoke = smoothstep(0.65, 1.0, UV.y);
	vec3 col = mix(tint.rgb, vec3(0.22, 0.16, 0.12), smoke * 0.25);
	ALBEDO = col * (0.45 + glow_energy * 0.75);
	ALPHA = clamp(0.10 + fresnel * 0.62, 0.08, 0.75);
}
"""
	var m := ShaderMaterial.new()
	m.shader = _chimney_shader
	return m

## Watch crystal: almost invisible, only a thin glint (sits 1.5 mm above the dial).
static func crystal_glass() -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.albedo_color = Color(0.92, 0.96, 1.0, 0.03)
	g.roughness = 0.08
	# Low specular: a night room mirrored in a 44 mm crystal turns the dial navy.
	g.metallic_specular = 0.08
	return g

static func flame(color: Color, energy: float) -> StandardMaterial3D:
	var f := StandardMaterial3D.new()
	f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	f.albedo_color = Color(0.0, 0.0, 0.0, 0.96)
	f.emission_enabled = true
	f.emission = color
	f.emission_energy_multiplier = energy
	return f

## Serif "pen" face for writing on paper (falls back to the UI face for CJK).
static func pen_font() -> Font:
	if _pen_font == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["KaiTi", "STKaiti", "Kaiti SC", "Georgia", "Times New Roman", "Noto Serif CJK SC", "SimSun", "DejaVu Serif"])
		font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		font.multichannel_signed_distance_field = false
		_pen_font = font
	return _pen_font
