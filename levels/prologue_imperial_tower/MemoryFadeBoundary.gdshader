shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

// Memory Fade Boundary Shader for East of Babel (Godot 4.8 Forward+ / Compatibility).
// Smoothly transitions side-street gouache architecture (10m–24m lateral distance from
// the L-shaped prologue main spine) into vintage newsprint draft paper (#EBE3D2) with
// crisp Ligne Claire sepia-charcoal ink lines (#2A241E) and soft warm-white mist.

// Two-segment L-shaped main spine in world XZ coordinates (Godot: +X right, -Z forward):
// Segment A: Stepped Alley (0, 0) -> (0, -44)
// Segment B: Imperial Avenue -> Bridge -> Imperial Tower (0, -44) -> (175, -44)
uniform vec2 spine_a0 = vec2(0.0, 0.0);
uniform vec2 spine_a1 = vec2(0.0, -44.0);
uniform vec2 spine_b0 = vec2(0.0, -44.0);
uniform vec2 spine_b1 = vec2(175.0, -44.0);

// Lateral fade transition thresholds (meters from the nearest point on the main spine)
uniform float fade_start : hint_range(1.0, 40.0) = 10.0;
uniform float fade_end : hint_range(4.0, 80.0) = 24.0;
uniform float fog_end : hint_range(8.0, 140.0) = 44.0;

// Base gouache surface properties (preserved when migrating from StandardMaterial3D)
uniform vec4 albedo_color : source_color = vec4(0.84, 0.79, 0.71, 1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.88;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;

// Vintage newsprint (#EBE3D2), Ligne Claire ink (#2A241E), and warm-white memory mist
uniform vec4 paper_color : source_color = vec4(0.922, 0.890, 0.824, 1.0);
uniform vec4 ink_color : source_color = vec4(0.165, 0.141, 0.118, 1.0);
uniform vec4 mist_color : source_color = vec4(0.961, 0.945, 0.906, 1.0);

uniform float ink_line_density : hint_range(0.5, 12.0) = 3.0;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.90;
uniform float paper_grain_strength : hint_range(0.0, 0.35) = 0.14;
uniform float mist_strength : hint_range(0.0, 1.0) = 0.76;
uniform float paper_unlit_lift : hint_range(0.0, 0.85) = 0.44;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float mf_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float mf_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mf_hash(i);
	float b = mf_hash(i + vec2(1.0, 0.0));
	float c = mf_hash(i + vec2(0.0, 1.0));
	float d = mf_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float mf_smootherstep(float edge0, float edge1, float x) {
	float t = clamp((x - edge0) / max(edge1 - edge0, 0.0001), 0.0, 1.0);
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

float mf_dist_to_segment(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float len_sq = max(dot(ab, ab), 0.0001);
	float t = clamp(dot(p - a, ab) / len_sq, 0.0, 1.0);
	vec2 proj = a + ab * t;
	return length(p - proj);
}

vec2 mf_triplanar_uv(vec3 wp, vec3 wn) {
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
	v_world_pos = wp.xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n_w = normalize(v_world_normal);
	vec2 tri_uv = mf_triplanar_uv(v_world_pos, n_w);

	// Distance to the L-shaped prologue main spine
	float d_a = mf_dist_to_segment(v_world_pos.xz, spine_a0, spine_a1);
	float d_b = mf_dist_to_segment(v_world_pos.xz, spine_b0, spine_b1);
	float spine_dist = min(d_a, d_b);

	float safe_fade_end = max(fade_start + 0.5, fade_end);
	float safe_fog_end = max(safe_fade_end + 1.0, fog_end);

	// Quintic smootherstep for organic 10m–24m gouache -> newsprint ink bleed
	float edge_jitter = (mf_noise(tri_uv * 0.45) - 0.5) * 1.4;
	float fade_t = mf_smootherstep(fade_start, safe_fade_end, spine_dist + edge_jitter);
	float desat_t = mf_smootherstep(fade_start * 0.85, safe_fade_end * 0.92, spine_dist);
	float mist_t = mf_smootherstep(safe_fade_end * 0.82, safe_fog_end, spine_dist) * mist_strength;

	// Base gouache sample + early soft desaturation before full paper bleach
	vec3 gouache = albedo_color.rgb * texture(base_texture, UV).rgb;
	float luma = dot(gouache, vec3(0.299, 0.587, 0.114));
	vec3 warm_wash = mix(gouache, paper_color.rgb * mix(0.72, 1.04, luma), desat_t * 0.55);

	// Multi-frequency vintage newsprint pulp & fiber grain (#EBE3D2)
	float pulp_broad = mf_noise(tri_uv * 1.9);
	float pulp_mid = mf_noise(tri_uv * 7.5 + vec2(11.3, 5.7));
	float fiber_fine = mf_noise(vec2(tri_uv.x * 26.0, tri_uv.y * 14.0) + vec2(4.1, 19.2));
	float grain = (pulp_broad * 0.45 + pulp_mid * 0.35 + fiber_fine * 0.20) - 0.5;
	vec3 newsprint = clamp(paper_color.rgb + vec3(grain * paper_grain_strength), vec3(0.0), vec3(1.0));

	// Ligne Claire architectural ink edge detection (#2A241E)
	float normal_edge = length(fwidth(n_w));
	float crease_ink = smoothstep(0.11, 0.36, normal_edge);

	float pos_step = length(fwidth(v_world_pos));
	float silhouette_boost = smoothstep(0.18, 0.55, pos_step) * 0.55;

	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim_ink = smoothstep(0.36, 0.12, ndotv) * 0.82;

	// Restrained hand-drafted horizontal & vertical architectural pen rulings
	float line_h = abs(fract(tri_uv.y * ink_line_density + pulp_broad * 0.06) - 0.5);
	float line_v = abs(fract(tri_uv.x * (ink_line_density * 0.52) + pulp_broad * 0.05) - 0.5);
	float stroke_mask = smoothstep(0.46, 0.80, mf_noise(tri_uv * 1.05 + vec2(3.1, 7.4)));
	float ruling_h = (1.0 - smoothstep(0.012, 0.048, line_h)) * 0.48 * stroke_mask;
	float ruling_v = (1.0 - smoothstep(0.010, 0.040, line_v)) * 0.30 * stroke_mask;

	// Darker architectural surfaces retain slightly crisper ink strokes
	float luma_weight = mix(1.18, 0.68, clamp(luma, 0.0, 1.0));
	float ink_edge = max(max(crease_ink, rim_ink), silhouette_boost);
	float ink_mask = clamp((ink_edge + ruling_h + ruling_v) * ink_strength * luma_weight, 0.0, 1.0);
	ink_mask *= (1.0 - mist_t * 0.88);

	vec3 sketch_surface = mix(newsprint, ink_color.rgb, ink_mask);
	vec3 final_albedo = mix(warm_wash, sketch_surface, fade_t);
	final_albedo = mix(final_albedo, mist_color.rgb, mist_t);

	ALBEDO = final_albedo;
	ROUGHNESS = mix(base_roughness, 0.96, fade_t);
	METALLIC = mix(base_metallic, 0.0, fade_t);
	SPECULAR = mix(0.22, 0.02, fade_t);

	// Soft luminous lift so newsprint blank space and warm-white mist stay airy rather than muddy
	float lift = clamp(fade_t * paper_unlit_lift + mist_t * 0.46, 0.0, 0.85);
	EMISSION = mix(final_albedo, mist_color.rgb, mist_t * 0.65) * lift * (1.0 - ink_mask * 0.88);
}
