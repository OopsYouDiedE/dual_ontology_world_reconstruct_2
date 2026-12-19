shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

// Wabi-Sabi (侘寂) procedural architectural surface shader for East of Babel (Godot 4.8).
// Works cleanly on both whitebox/greybox geometry and authored street kits without requiring
// bespoke UV grunge textures. Preserves Ligne Claire + retro gouache readability.

global uniform float look_ambient_floor;
global uniform vec4 look_shadow_tint;

uniform vec4 albedo_color : source_color = vec4(0.875, 0.835, 0.765, 1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.86;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float base_specular : hint_range(0.0, 1.0) = 0.24;

// World-Y grounded rising damp & mortar moss patina (Sabi)
uniform float floor_y = 0.0;
uniform float damp_height : hint_range(0.05, 4.0) = 1.25;
uniform float damp_strength : hint_range(0.0, 1.0) = 0.42;
uniform vec4 damp_color : source_color = vec4(0.353, 0.337, 0.310, 1.0);

uniform float moss_strength : hint_range(0.0, 1.0) = 0.25;
uniform vec4 moss_color : source_color = vec4(0.431, 0.478, 0.396, 1.0);

// Vertical rain streaks on exterior/vertical faces
uniform float rain_streak_strength : hint_range(0.0, 1.0) = 0.35;
uniform float rain_streak_scale : hint_range(0.5, 8.0) = 3.2;

// Aged lime plaster / paper-fiber micro-variation & peeled plaster islands
uniform float plaster_variation : hint_range(0.0, 1.0) = 0.22;
uniform float peel_strength : hint_range(0.0, 1.0) = 0.16;
uniform vec4 peel_color : source_color = vec4(0.560, 0.525, 0.478, 1.0);

// Oxidized copper / verdigris runoff (active when verdigris_strength > 0)
uniform float verdigris_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 verdigris_color : source_color = vec4(0.357, 0.494, 0.463, 1.0);

// Ligne Claire ink-friendly shadow floor (prevents muddy black shadows)
uniform float ambient_floor_scale : hint_range(0.0, 2.0) = 0.85;
uniform vec4 shadow_tint_fallback : source_color = vec4(0.149, 0.220, 0.302, 1.0);
uniform float shadow_floor_min : hint_range(0.0, 0.15) = 0.025;

varying vec3 world_pos;
varying vec3 world_normal;

float ws_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ws_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ws_hash(i);
	float b = ws_hash(i + vec2(1.0, 0.0));
	float c = ws_hash(i + vec2(0.0, 1.0));
	float d = ws_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ws_fbm2(vec2 p) {
	float v = ws_noise(p) * 0.65;
	v += ws_noise(p * 2.13 + vec2(17.4, 9.2)) * 0.35;
	return v;
}

vec2 ws_triplanar_uv(vec3 wp, vec3 wn) {
	vec3 an = abs(wn);
	if (an.y >= an.x && an.y >= an.z) {
		return wp.xz;
	} else if (an.x >= an.z) {
		return wp.zy;
	}
	return wp.xy;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	vec3 wn = MODEL_NORMAL_MATRIX * NORMAL;
	float wn_len = length(wn);
	world_normal = wn_len > 1e-4 ? wn / wn_len : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float n_len = length(world_normal);
	vec3 n_w = n_len > 1e-4 ? world_normal / n_len : vec3(0.0, 1.0, 0.0);
	vec2 tri_uv = ws_triplanar_uv(world_pos, n_w);
	float verticality = 1.0 - abs(n_w.y);
	float upward = clamp(n_w.y, 0.0, 1.0);

	vec3 base = albedo_color.rgb * texture(base_texture, UV).rgb;
	float rough = base_roughness;
	float metal = base_metallic;

	// 1. Aged plaster / paper-fiber micro-variation (gentle painterly mottled tone)
	if (plaster_variation > 0.001) {
		float broad = ws_fbm2(tri_uv * 0.75);
		float fine = ws_noise(tri_uv * 4.8);
		float tone = mix(broad, fine, 0.35) - 0.5;
		base *= (1.0 + tone * 0.24 * plaster_variation);
		rough = clamp(rough + tone * 0.08 * plaster_variation, 0.12, 0.98);
	}

	// 2. Crisp gouache-edged peeled lime plaster islands near damp lower walls
	float rel_y = max(world_pos.y - floor_y, 0.0);
	float lower_band = 1.0 - smoothstep(0.0, max(damp_height * 1.4, 0.1), rel_y);
	if (peel_strength > 0.001) {
		float peel_n = ws_fbm2(tri_uv * 0.85 + vec2(4.1, 11.7));
		float thresh = mix(0.76, 0.54, lower_band * verticality);
		float island = smoothstep(thresh, thresh + 0.045, peel_n) * peel_strength * (0.35 + 0.65 * verticality);
		// Subtle 3mm darkened plaster lip at island edge
		float lip = smoothstep(thresh - 0.03, thresh, peel_n) * (1.0 - smoothstep(thresh, thresh + 0.045, peel_n));
		base = mix(base, peel_color.rgb, island);
		base *= (1.0 - lip * 0.14 * peel_strength);
		rough = mix(rough, 0.93, island);
	}

	// 3. Vertical rain streaks along walls/eaves
	if (rain_streak_strength > 0.001 && verticality > 0.05) {
		float streak_n = ws_fbm2(vec2(tri_uv.x * rain_streak_scale, world_pos.y * 0.32));
		float eave_cycle = smoothstep(0.15, 0.95, fract(world_pos.y / 3.6));
		float streak = smoothstep(0.46, 0.78, streak_n) * verticality * (0.45 + 0.55 * eave_cycle) * rain_streak_strength;
		base = mix(base, damp_color.rgb, streak * 0.45);
		rough = clamp(rough - streak * 0.14, 0.18, 0.98);
	}

	// 4. World-Y rising damp & upward/crevice mortar moss
	if (damp_strength > 0.001) {
		float damp_n = ws_fbm2(tri_uv * 1.15 + vec2(2.3, 6.9));
		float h_mask = 1.0 - smoothstep(0.0, damp_height, rel_y + (damp_n - 0.5) * 0.35);
		float damp = clamp(h_mask * (0.45 + 0.55 * verticality) * damp_strength, 0.0, 0.85);
		base = mix(base, damp_color.rgb, damp * 0.55);
		rough = clamp(rough - damp * 0.12, 0.20, 0.98);
	}

	if (moss_strength > 0.001) {
		float moss_n = ws_fbm2(world_pos.xz * 0.72 + vec2(world_pos.y * 0.38, -world_pos.y * 0.24));
		float near_floor = 1.0 - smoothstep(0.0, max(damp_height * 0.85, 0.1), rel_y);
		float ledge = smoothstep(0.48, 0.88, upward);
		float moss = smoothstep(0.42, 0.72, moss_n) * max(ledge, near_floor * 0.75) * moss_strength;
		base = mix(base, moss_color.rgb, clamp(moss, 0.0, 0.85));
		rough = mix(rough, 0.95, clamp(moss, 0.0, 0.85));
	}

	// 5. Oxidized copper / verdigris patina
	if (verdigris_strength > 0.001) {
		float verd_n = ws_fbm2(vec2(tri_uv.x * 2.2, world_pos.y * 0.65));
		float verd = smoothstep(0.35, 0.72, verd_n) * (0.35 + 0.65 * upward) * verdigris_strength;
		base = mix(base, verdigris_color.rgb, clamp(verd, 0.0, 0.9));
		metal = mix(metal, 0.08, clamp(verd, 0.0, 0.9));
		rough = mix(rough, 0.86, clamp(verd, 0.0, 0.9));
	}

	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = base_specular;

	// 6. Ligne Claire ink-friendly shadow floor (keeps deep shadows tinted, never muddy black)
	float floor_energy = max(look_ambient_floor, shadow_floor_min);
	if (floor_energy > 0.0 && ambient_floor_scale > 0.0) {
		vec3 tint_src = (length(look_shadow_tint.rgb) > 0.001) ? look_shadow_tint.rgb : shadow_tint_fallback.rgb;
		float peak = max(max(tint_src.r, tint_src.g), max(tint_src.b, 1e-4));
		vec3 cold = tint_src / peak;
		vec3 n_v = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
		vec3 v_v = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
		float facing = clamp(dot(n_v, v_v), 0.0, 1.0);
		EMISSION = cold * floor_energy * ambient_floor_scale * (0.30 + 0.70 * facing) * (0.14 + 0.86 * base);
	}
}
