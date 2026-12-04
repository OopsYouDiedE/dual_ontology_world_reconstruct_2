@tool
class_name Level0Materials
extends RefCounted
## Shared procedural PBR material library for Backrooms Level 0 ("Threshold").
## Visual reference: HobbyTown Oshkosh DSC00161.jpg & Backrooms Wikidot canon.
## All shaders are world-space triplanar/planar and gl_compatibility / Forward+ safe.

const _WALLPAPER_SHADER_CODE := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.79, 0.72, 0.40);
uniform vec3 pattern_color : source_color = vec3(0.64, 0.57, 0.29);
uniform vec3 stain_tint : source_color = vec3(0.46, 0.41, 0.24);
uniform float pattern_strength = 0.56;
uniform float pattern_style = 0.0; // 0 = classic herringbone/arrow, 1 = manila kraft fiber, 2 = blackout rough peel
uniform float stain_strength = 0.38;
uniform float damp_bottom = 0.46;
uniform float seam_strength = 0.14;
uniform float roughness_base = 0.86;
uniform float roughness_wet_drop = 0.24;
uniform float top_shadow_height = 3.20;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += noise(p) * amp;
		p = p * 2.03 + vec2(11.3, 7.7);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = abs(wnrm.x) > abs(wnrm.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);

	// Classic DSC00161.jpg mono-yellow vertical stripe + herringbone chevron + dotted diamond motif
	float col_phase = fract(uv.x * 4.4);
	float stripe_band = smoothstep(0.04, 0.10, col_phase) * (1.0 - smoothstep(0.40, 0.46, col_phase));
	float thin_pinstripe = 1.0 - smoothstep(0.0, 0.025, abs(col_phase - 0.72));

	vec2 cell = fract(vec2(uv.x * 4.4, uv.y * 3.8)) - 0.5;
	float chevron_a = 1.0 - smoothstep(0.028, 0.058, abs(abs(cell.x) * 1.25 - (cell.y + 0.16)));
	float chevron_b = 1.0 - smoothstep(0.025, 0.052, abs(abs(cell.x) * 1.25 - (cell.y - 0.14)));
	float diamond = 1.0 - smoothstep(0.11, 0.155, abs(cell.x) + abs(cell.y) * 0.9);
	float classic_motif = clamp(stripe_band * 0.28 + thin_pinstripe * 0.22 + chevron_a * 0.42 + chevron_b * 0.30 + diamond * 0.36, 0.0, 1.0);

	// Manila kraft paper subtle vertical weave & fiber flecks
	float kraft_grain = noise(vec2(uv.x * 42.0, uv.y * 8.0)) * 0.55 + noise(uv * 28.0) * 0.45;
	float manila_motif = clamp((kraft_grain - 0.35) * 0.8 + stripe_band * 0.12, 0.0, 1.0);

	// Blackout rough peeling wallpaper patches
	float peel_mask = smoothstep(0.56, 0.72, fbm(uv * 1.65 + vec2(4.2, 1.9)));
	float rough_grain = fbm(uv * 9.5);
	float blackout_motif = clamp(classic_motif * (1.0 - peel_mask * 0.65) + rough_grain * 0.45, 0.0, 1.0);

	float motif = classic_motif;
	if (pattern_style > 0.5 && pattern_style < 1.5) {
		motif = manila_motif;
	} else if (pattern_style >= 1.5) {
		motif = blackout_motif;
	}

	// Wallpaper roll vertical seam every ~0.91m (36 in)
	float seam_dist = abs(fract(uv.x / 0.91) - 0.5) * 2.0;
	float seam = 1.0 - smoothstep(0.0, 0.014, seam_dist);

	// Organic damp stains, mildew blotches & rising wicking moisture
	float n_macro = fbm(uv * 0.95 + vec2(3.1, 1.7));
	float n_detail = noise(uv * 5.2 + vec2(7.3, 2.9));
	float paper_tooth = noise(uv * 36.0);
	float grime = clamp((n_macro * 0.72 + n_detail * 0.28 - 0.40) * 2.15, 0.0, 1.0) * stain_strength;
	float bottom_damp = (1.0 - smoothstep(0.06, 0.88, max(wpos.y, 0.0))) * damp_bottom * (0.55 + 0.45 * n_detail);
	float top_shadow = smoothstep(top_shadow_height - 0.55, top_shadow_height + 0.04, wpos.y) * 0.22;

	vec3 col = mix(base_color, pattern_color, motif * pattern_strength);
	col *= (0.95 + paper_tooth * 0.09);
	col *= (1.0 - seam * seam_strength);

	float total_stain = clamp(grime + bottom_damp, 0.0, 0.78);
	col = mix(col, stain_tint, total_stain);

	if (pattern_style >= 1.5) {
		// Exposed dark rough plaster under peeling blackout paper
		vec3 raw_plaster = stain_tint * vec3(0.62, 0.60, 0.58) * (0.8 + rough_grain * 0.4);
		col = mix(col, raw_plaster, peel_mask * 0.68);
	}

	col *= (1.0 - top_shadow);

	ALBEDO = col;
	ROUGHNESS = clamp(roughness_base - bottom_damp * roughness_wet_drop + (paper_tooth - 0.5) * 0.08 + (pattern_style >= 1.5 ? peel_mask * 0.12 : 0.0), 0.48, 0.98);
	METALLIC = 0.0;
	SPECULAR = clamp(0.18 + bottom_damp * 0.22, 0.12, 0.48);
}
"""

const _CARPET_SHADER_CODE := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.58, 0.51, 0.30);
uniform vec3 stain_color : source_color = vec3(0.24, 0.21, 0.13);
uniform float wetness = 0.64;
uniform float sticky_sheen = 0.0;
uniform float tile_seam_strength = 0.12;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 789.21));
	p += dot(p, p + 34.45);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += noise(p) * a;
		p = p * 2.1 + vec2(5.1, 3.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	// Commercial short-pile office carpet loop weave (anisotropic rib + fine tuft)
	float rib = sin(p.x * 165.0) * 0.5 + 0.5;
	float tuft = noise(p * 38.0) * 0.55 + noise(p * 86.0) * 0.45;
	float weave = mix(tuft, rib, 0.22);

	// Commercial carpet tile grid (0.5m x 0.5m subtle seam)
	float seam_x = step(0.986, fract(p.x * 2.0));
	float seam_z = step(0.986, fract(p.y * 2.0));
	float tile_seam = clamp(seam_x + seam_z, 0.0, 1.0);

	// Damp water-logged patches & traffic wear
	float patch_n = fbm(p * 0.36 + vec2(1.4, 5.2));
	float puddle_n = noise(p * 1.25 + vec2(4.2, 1.9));
	float damp_patch = smoothstep(0.46, 0.76, patch_n * 0.72 + puddle_n * 0.28) * wetness;
	float wear = smoothstep(0.35, 0.75, noise(p * 0.18 + vec2(9.1, 2.4))) * 0.14;

	vec3 col = base_color * (0.84 + weave * 0.26 - wear);
	col *= (1.0 - tile_seam * tile_seam_strength);
	col = mix(col, stain_color, damp_patch * 0.76);

	ALBEDO = col;
	float wet_rough = clamp(0.95 - damp_patch * (0.44 + sticky_sheen * 0.22), 0.26, 0.96);
	ROUGHNESS = wet_rough;
	METALLIC = 0.0;
	SPECULAR = clamp(0.22 + damp_patch * (0.36 + sticky_sheen * 0.28), 0.18, 0.78);
}
"""

const _CEILING_SHADER_CODE := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 tile_color : source_color = vec3(0.81, 0.78, 0.65);
uniform vec3 grid_color : source_color = vec3(0.56, 0.54, 0.47);
uniform vec2 tile_size = vec2(1.27, 1.14);

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(171.3, 319.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Exact 1.27m x 1.14m acoustic mineral-fiber ceiling grid
	vec2 g = fract(wpos.xz / tile_size);
	vec2 tile_id = floor(wpos.xz / tile_size);

	float rail_x = step(g.x, 0.028) + step(0.972, g.x);
	float rail_z = step(g.y, 0.031) + step(0.969, g.y);
	float rail = clamp(rail_x + rail_z, 0.0, 1.0);

	// Slight bevel shadow adjacent to T-bar metal grid
	float bevel_x = smoothstep(0.028, 0.055, g.x) * (1.0 - smoothstep(0.945, 0.972, g.x));
	float bevel_z = smoothstep(0.031, 0.060, g.y) * (1.0 - smoothstep(0.940, 0.969, g.y));
	float bevel_ao = mix(0.86, 1.0, bevel_x * bevel_z);

	// Mineral fiber pinhole & fissure acoustic texture
	float fine_grain = noise(wpos.xz * 26.0);
	float pinholes = step(0.76, noise(wpos.xz * 68.0));
	float tile_var = 0.95 + hash21(tile_id) * 0.10;
	float water_ring = smoothstep(0.58, 0.82, noise(wpos.xz * 0.42 + vec2(2.3, 6.1)));

	vec3 panel = tile_color * tile_var * (0.91 + fine_grain * 0.12 - pinholes * 0.10) * bevel_ao;
	panel = mix(panel, tile_color * vec3(0.70, 0.62, 0.42), water_ring * 0.56);

	ALBEDO = mix(panel, grid_color, rail);
	ROUGHNESS = mix(0.93, 0.46, rail);
	METALLIC = mix(0.0, 0.34, rail);
	SPECULAR = mix(0.18, 0.48, rail);
}
"""

static var _wp_shader: Shader
static var _carpet_shader: Shader
static var _ceiling_shader: Shader


static func _get_wallpaper_shader() -> Shader:
	if _wp_shader == null:
		_wp_shader = Shader.new()
		_wp_shader.code = _WALLPAPER_SHADER_CODE
	return _wp_shader


static func _get_carpet_shader() -> Shader:
	if _carpet_shader == null:
		_carpet_shader = Shader.new()
		_carpet_shader.code = _CARPET_SHADER_CODE
	return _carpet_shader


static func _get_ceiling_shader() -> Shader:
	if _ceiling_shader == null:
		_ceiling_shader = Shader.new()
		_ceiling_shader.code = _CEILING_SHADER_CODE
	return _ceiling_shader


## 1. Classic Level 0 mono-yellow herringbone/arrow wallpaper (HobbyTown Oshkosh DSC00161.jpg)
static func wallpaper_yellow() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_wallpaper_shader()
	mat.set_shader_parameter("base_color", Color("d2c268"))
	mat.set_shader_parameter("pattern_color", Color("a79541"))
	mat.set_shader_parameter("stain_tint", Color("6c6132"))
	mat.set_shader_parameter("pattern_strength", 0.58)
	mat.set_shader_parameter("pattern_style", 0.0)
	mat.set_shader_parameter("stain_strength", 0.38)
	mat.set_shader_parameter("damp_bottom", 0.46)
	mat.set_shader_parameter("seam_strength", 0.14)
	mat.set_shader_parameter("roughness_base", 0.86)
	mat.set_shader_parameter("roughness_wet_drop", 0.24)
	return mat


## 2. Damp, mildly stained beige-yellow commercial short-pile carpet
static func carpet_damp() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_carpet_shader()
	mat.set_shader_parameter("base_color", Color("968449"))
	mat.set_shader_parameter("stain_color", Color("453d21"))
	mat.set_shader_parameter("wetness", 0.72)
	mat.set_shader_parameter("sticky_sheen", 0.15)
	mat.set_shader_parameter("tile_seam_strength", 0.12)
	return mat


## 3. Drop-ceiling mineral fiber acoustic tile grid (1.27m x 1.14m)
static func ceiling_mineral_grid() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_ceiling_shader()
	mat.set_shader_parameter("tile_color", Color("cfc8a4"))
	mat.set_shader_parameter("grid_color", Color("8e8a77"))
	mat.set_shader_parameter("tile_size", Vector2(1.27, 1.14))
	return mat


## 4. Manila Room warm kraft-paper beige wallpaper (dry, minimal stains)
static func wallpaper_manila() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_wallpaper_shader()
	mat.set_shader_parameter("base_color", Color("cbb187"))
	mat.set_shader_parameter("pattern_color", Color("b89c70"))
	mat.set_shader_parameter("stain_tint", Color("8c7450"))
	mat.set_shader_parameter("pattern_strength", 0.36)
	mat.set_shader_parameter("pattern_style", 1.0)
	mat.set_shader_parameter("stain_strength", 0.12)
	mat.set_shader_parameter("damp_bottom", 0.10)
	mat.set_shader_parameter("seam_strength", 0.10)
	mat.set_shader_parameter("roughness_base", 0.90)
	mat.set_shader_parameter("roughness_wet_drop", 0.10)
	return mat


## 5. Manila Room dry warm beige office carpet
static func carpet_manila() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_carpet_shader()
	mat.set_shader_parameter("base_color", Color("a18d65"))
	mat.set_shader_parameter("stain_color", Color("6b5c3f"))
	mat.set_shader_parameter("wetness", 0.16)
	mat.set_shader_parameter("sticky_sheen", 0.0)
	mat.set_shader_parameter("tile_seam_strength", 0.08)
	return mat


## 6. Red Rooms deep crimson darkroom wallpaper
static func wallpaper_red_rooms() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_wallpaper_shader()
	mat.set_shader_parameter("base_color", Color("7c2220"))
	mat.set_shader_parameter("pattern_color", Color("4d1012"))
	mat.set_shader_parameter("stain_tint", Color("2b0809"))
	mat.set_shader_parameter("pattern_strength", 0.62)
	mat.set_shader_parameter("pattern_style", 0.0)
	mat.set_shader_parameter("stain_strength", 0.56)
	mat.set_shader_parameter("damp_bottom", 0.60)
	mat.set_shader_parameter("seam_strength", 0.16)
	mat.set_shader_parameter("roughness_base", 0.80)
	mat.set_shader_parameter("roughness_wet_drop", 0.30)
	return mat


## 7. Red Rooms sticky, dark crimson-brown sodden carpet
static func carpet_red_sticky() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_carpet_shader()
	mat.set_shader_parameter("base_color", Color("5e231e"))
	mat.set_shader_parameter("stain_color", Color("240908"))
	mat.set_shader_parameter("wetness", 0.88)
	mat.set_shader_parameter("sticky_sheen", 0.85)
	mat.set_shader_parameter("tile_seam_strength", 0.10)
	return mat


## 8. Blackout zone rough, faded, peeling wallpaper
static func wallpaper_blackout_rough() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_wallpaper_shader()
	mat.set_shader_parameter("base_color", Color("7e764e"))
	mat.set_shader_parameter("pattern_color", Color("595234"))
	mat.set_shader_parameter("stain_tint", Color("333022"))
	mat.set_shader_parameter("pattern_strength", 0.52)
	mat.set_shader_parameter("pattern_style", 2.0)
	mat.set_shader_parameter("stain_strength", 0.66)
	mat.set_shader_parameter("damp_bottom", 0.54)
	mat.set_shader_parameter("seam_strength", 0.18)
	mat.set_shader_parameter("roughness_base", 0.94)
	mat.set_shader_parameter("roughness_wet_drop", 0.16)
	return mat


## Helper PBR materials for Level 0 architectural props and fixtures
static func metal_aluminum() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("cfd2cc")
	m.metallic = 0.78
	m.roughness = 0.34
	return m


static func metal_panel_housing() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("5f6661")
	m.metallic = 0.52
	m.roughness = 0.58
	return m


static func metal_conduit() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("868b86")
	m.metallic = 0.72
	m.roughness = 0.42
	return m


static func wood_trim_dark() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("4f3e29")
	m.metallic = 0.0
	m.roughness = 0.74
	return m


static func handrail_metal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("6b6659")
	m.metallic = 0.68
	m.roughness = 0.38
	return m
