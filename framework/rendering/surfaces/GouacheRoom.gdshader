shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Painterly 2D-style gouache & light-cutting environment shader.
// Runs identically on Godot 4.7 Forward+ and Compatibility (OpenGL3 / llvmpipe).
// Key Godot 4 note: DIFFUSE_LIGHT is automatically multiplied by ALBEDO by the engine,
// so light() outputs pure lighting/shadow-tint response (never double-multiplies ALBEDO!).

uniform vec4 base_color : source_color = vec4(0.32, 0.37, 0.44, 1.0);
uniform vec4 stroke_light_tint : source_color = vec4(0.39, 0.44, 0.51, 1.0);
uniform vec4 stroke_dark_tint : source_color = vec4(0.26, 0.31, 0.38, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.28, 0.36, 0.50, 1.0);

uniform float brush_scale : hint_range(0.5, 16.0) = 1.65;
uniform float brush_contrast : hint_range(0.0, 0.6) = 0.14;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.04;

// Vertical wall gradient (subtle architectural AO near floor baseboard & ceiling cornice)
uniform float room_height : hint_range(1.5, 6.0) = 2.8;
uniform float floor_ao_height : hint_range(0.0, 1.5) = 0.50;
uniform float ceiling_ao_height : hint_range(0.0, 1.5) = 0.60;
uniform float vertical_ao_strength : hint_range(0.0, 0.6) = 0.22;

// 2D-style light cutting parameters (2 crisp painted light bands + hue-shifted shadow)
uniform float light_cut_low : hint_range(0.0, 0.8) = 0.12;
uniform float light_cut_high : hint_range(0.1, 1.0) = 0.52;
uniform float light_cut_feather : hint_range(0.01, 0.25) = 0.045;
uniform float brush_cut_breakup : hint_range(0.0, 0.25) = 0.085;
uniform float shadow_floor : hint_range(0.0, 0.5) = 0.18;

// Optional wood-floorboard mode
uniform bool is_wood_floor = false;
uniform float plank_width : hint_range(0.08, 0.5) = 0.18;
uniform float floor_sheen : hint_range(0.0, 0.6) = 0.22;
uniform float base_roughness : hint_range(0.2, 1.0) = 0.90;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_brush_mask;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Calm, broad vertical European gouache brush strokes (never noisy/blotchy).
float gouache_sample(vec2 uv) {
	float broad = vnoise(uv * 0.45);
	// Long soft vertical bristle strokes
	float vert_stroke = vnoise(vec2(uv.x * 3.2, uv.y * 0.55));
	// Gentle wide wash
	float wash = vnoise(vec2(uv.x * 1.1 + uv.y * 0.15, uv.y * 0.85));
	return broad * 0.45 + vert_stroke * 0.35 + wash * 0.20;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = abs(v_world_normal);
	vec2 wuv = (wn.y > 0.65)
		? v_world_pos.xz
		: ((wn.x > wn.z) ? v_world_pos.zy : v_world_pos.xy);

	float paint = gouache_sample(wuv * brush_scale);
	float tooth = vnoise(wuv * brush_scale * 9.0);
	v_brush_mask = paint;

	// Subtle, refined pigment shift between warm-light & cool-dark gouache strokes
	vec3 stroke_col = mix(stroke_dark_tint.rgb, stroke_light_tint.rgb, smoothstep(0.28, 0.74, paint));
	vec3 col = mix(base_color.rgb, stroke_col, clamp(brush_contrast * 1.6, 0.0, 0.65));
	col *= 1.0 + (tooth - 0.5) * grain_strength * 2.0;

	float rough = base_roughness;

	if (is_wood_floor) {
		// Dark walnut floorboards along Z with subtle plank seams & per-plank tonal variation
		float px = v_world_pos.x / max(plank_width, 0.05);
		float plank_id = floor(px);
		float seam_x = abs(fract(px) - 0.5);
		float seam_mask = smoothstep(0.46, 0.495, seam_x);
		float plank_rand = hash21(vec2(plank_id, 13.7));
		float pz = (v_world_pos.z + plank_rand * 2.4) * 0.40;
		float butt = smoothstep(0.488, 0.50, abs(fract(pz) - 0.5));
		float grain = vnoise(vec2(v_world_pos.x * 24.0 + plank_rand * 7.0, v_world_pos.z * 2.2));
		col *= mix(0.86, 1.14, plank_rand);
		col *= mix(0.92, 1.08, grain);
		col *= 1.0 - max(seam_mask * 0.38, butt * 0.24);
		rough = mix(0.46, 0.72, plank_rand * 0.6 + grain * 0.4);
	} else if (wn.y < 0.65) {
		// Gentle architectural grounding near floor & ceiling
		float h = clamp(v_world_pos.y, 0.0, room_height);
		float bot_ao = smoothstep(0.0, max(floor_ao_height, 0.05), h);
		float top_ao = smoothstep(0.0, max(ceiling_ao_height, 0.05), room_height - h);
		float v_ao = mix(1.0 - vertical_ao_strength, 1.0, bot_ao * top_ao);
		col *= v_ao;
		rough = clamp(base_roughness + (paint - 0.5) * 0.08, 0.70, 1.0);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = is_wood_floor ? 0.35 : 0.06;
}

void light() {
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	float raw_lit = ndotl * ATTENUATION;
	float brush_off = (v_brush_mask - 0.5) * brush_cut_breakup;

	// Clean 2D painterly light cutting: shadow -> mid-tone -> bright lit plane, broken by brush strokes!
	float band1 = smoothstep(light_cut_low - light_cut_feather, light_cut_low + light_cut_feather, raw_lit + brush_off);
	float band2 = smoothstep(light_cut_high - light_cut_feather, light_cut_high + light_cut_feather, raw_lit + brush_off * 0.8);
	float cut_intensity = mix(shadow_floor, 0.56, band1) + 0.44 * band2;

	// Hue-shifted shadow tint vs clean lit light color (NO double ALBEDO multiplication!)
	vec3 lit_contrib = LIGHT_COLOR / PI;
	vec3 shd_contrib = shadow_tint.rgb * LIGHT_COLOR * 0.55 / PI;
	float range_fade = smoothstep(0.0, 0.12, ATTENUATION);
	DIFFUSE_LIGHT += mix(shd_contrib, lit_contrib, cut_intensity) * range_fade;

	// Painterly grazing sheen streak across walnut floorboards
	if (is_wood_floor && floor_sheen > 0.001) {
		vec3 hvec = normalize(LIGHT + VIEW);
		float ndoth = max(dot(NORMAL, hvec), 0.0);
		float spec_band = smoothstep(0.74 - brush_off * 0.4, 0.84 - brush_off * 0.4, pow(ndoth, 10.0));
		SPECULAR_LIGHT += LIGHT_COLOR * spec_band * floor_sheen * ATTENUATION * band1;
	}
}
