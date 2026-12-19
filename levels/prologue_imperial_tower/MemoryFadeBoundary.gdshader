shader_type spatial;
render_mode depth_draw_opaque, cull_back;

#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

#include "res://framework/rendering/surfaces/DistrictFinish.gdshaderinc"
uniform bool dwelling = false;
uniform bool night = false;

// Memory Fade Boundary Shader for East of Babel (Godot 4.8 Forward+ / Compatibility).
// Uses the Chongqing 10-Segment Anisotropic 3D-SDF contract so overlapping terraces
// (S1/S3, S5/S6) and deep vertical drops (S4 stilts, S5 lower stories, S9 32m piers)
// never erase each other or prematurely clip into newsprint white, while smoothly
// transitioning outer architecture into vintage newsprint draft paper (#EBE3D2) with
// crisp Ligne Claire sepia-charcoal ink lines (#2A241E) and soft warm-white mist.

// Default Chongqing 10-segment 3D spine vertices (S0..S9 connect i -> i + 1)
// Used automatically whenever uniform arrays are left at Godot's zero-initialized default
// (GDShader does not allow inline default initializers on uniform arrays).
const vec3 DEFAULT_SPINE_PTS[11] = {
	vec3(0.0, 0.0, -2.0),
	vec3(0.0, 3.0, -26.0),
	vec3(-14.0, 6.6, -8.0),
	vec3(16.0, 7.2, -8.0),
	vec3(16.0, 12.0, -44.0),
	vec3(36.0, 12.0, -22.0),
	vec3(54.0, 16.8, -56.0),
	vec3(82.0, 18.0, -36.0),
	vec3(120.0, 18.0, -36.0),
	vec3(172.0, 20.0, -36.0),
	vec3(232.0, 21.2, -36.0)
};

// Default per-segment safe corridor radii (meters in anisotropic 3D space) for S0..S9
const float DEFAULT_SEG_RADII[10] = {
	12.0, 14.5, 9.5, 11.0, 17.5, 18.5, 19.0, 16.0, 16.5, 29.0
};

// Chongqing 10-segment 3D spine uniforms (override via ShaderMaterial; falls back to defaults above)
uniform vec3 spine_pts[11];
uniform float seg_radii[10];

// Anisotropic vertical weight & transition band widths beyond the SDF = 0 corridor boundary
uniform float aniso_y_weight : hint_range(0.1, 1.0) = 0.45;
uniform float fade_cap : hint_range(0.0, 1.0) = 1.0;
uniform float fade_band_width : hint_range(2.0, 40.0) = 14.0;
uniform float fog_band_width : hint_range(6.0, 80.0) = 34.0;

// Base gouache surface properties (preserved when migrating from StandardMaterial3D)
uniform vec4 albedo_color : source_color = vec4(0.84, 0.79, 0.71, 1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.88;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform bool use_vertex_color = false;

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

float mf_dist_to_segment_aniso3d(vec3 p, vec3 a, vec3 b, float wy) {
	vec3 scale = vec3(1.0, wy, 1.0);
	vec3 ps = p * scale;
	vec3 as = a * scale;
	vec3 bs = b * scale;
	vec3 ab = bs - as;
	float len_sq = max(dot(ab, ab), 0.0001);
	float t = clamp(dot(ps - as, ab) / len_sq, 0.0, 1.0);
	vec3 proj = as + ab * t;
	return length(ps - proj);
}

float mf_eval_chongqing_sdf(vec3 wp) {
	vec3 d01 = spine_pts[1] - spine_pts[0];
	vec3 d010 = spine_pts[10] - spine_pts[0];
	bool use_custom_pts = (dot(d01, d01) + dot(d010, d010)) > 0.0001;
	bool use_custom_radii = seg_radii[0] > 0.0001;
	float sdf = 1e9;
	for (int i = 0; i < 10; i++) {
		vec3 a = use_custom_pts ? spine_pts[i] : DEFAULT_SPINE_PTS[i];
		vec3 b = use_custom_pts ? spine_pts[i + 1] : DEFAULT_SPINE_PTS[i + 1];
		float r = use_custom_radii ? seg_radii[i] : DEFAULT_SEG_RADII[i];
		float d = mf_dist_to_segment_aniso3d(wp, a, b, aniso_y_weight);
		sdf = min(sdf, d - r);
	}
	// Protect orthogonal L-bend elbows (S2 switchback, S6 Leg 1 @ Z=-22, S7->S8 archway leg)
	// so playable corners keep >= 8.0m SDF margin without altering outer MemoryFade_* shells.
	sdf = min(sdf, mf_dist_to_segment_aniso3d(wp, vec3(0.0, 3.0, -26.0), vec3(-14.0, 3.6, -26.0), aniso_y_weight) - 8.5);
	sdf = min(sdf, mf_dist_to_segment_aniso3d(wp, vec3(36.0, 12.0, -22.0), vec3(54.0, 16.8, -22.0), aniso_y_weight) - 10.5);
	sdf = min(sdf, mf_dist_to_segment_aniso3d(wp, vec3(82.0, 17.4, -56.0), vec3(82.0, 18.0, -36.0), aniso_y_weight) - 10.5);
	return sdf;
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
	vec3 wn_raw = MODEL_NORMAL_MATRIX * NORMAL;
	float wn_raw_len = length(wn_raw);
	v_world_normal = wn_raw_len > 1e-4 ? wn_raw / wn_raw_len : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float wn_len = length(v_world_normal);
	vec3 n_w = wn_len > 1e-4 ? v_world_normal / wn_len : vec3(0.0, 1.0, 0.0);
	vec2 tri_uv = mf_triplanar_uv(v_world_pos, n_w);

	// Signed distance outside the Chongqing 10-segment anisotropic 3D-SDF union
	float sdf = mf_eval_chongqing_sdf(v_world_pos);

	float safe_fade_w = max(fade_band_width, 0.5);
	float safe_fog_w = max(safe_fade_w + 1.0, fog_band_width);

	// Quintic smootherstep for organic gouache -> newsprint ink bleed beyond SDF = 0
	float edge_jitter = (mf_noise(tri_uv * 0.45) - 0.5) * 1.4;
	float fade_t = min(mf_smootherstep(0.0, safe_fade_w, sdf + edge_jitter), fade_cap);
	float desat_t = min(mf_smootherstep(-1.5, safe_fade_w * 0.88, sdf), fade_cap);
	float mist_t = mf_smootherstep(safe_fade_w * 0.70, safe_fog_w, sdf) * mist_strength;

	// Base gouache sample + early soft desaturation before full paper bleach
	vec3 gouache = albedo_color.rgb * texture(base_texture, UV).rgb;
	if (use_vertex_color && !dwelling) {
		gouache *= COLOR.rgb * COLOR.rgb;
	}
	vec3 windows = vec3(0.0);
	if (dwelling) {
		gouache = district_finish(UV, UV2, COLOR.rgb*COLOR.rgb, night, windows);
	}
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

	float n_len = length(NORMAL);
	float v_len = length(VIEW);
	float ndotv = (n_len > 1e-4 && v_len > 1e-4) ? abs(dot(NORMAL / n_len, VIEW / v_len)) : 1.0;
	float rim_ink = smoothstep(0.36, 0.12, ndotv) * 0.82;

	// Restrained hand-drafted horizontal & vertical architectural pen rulings
	float line_h = abs(fract(tri_uv.y * ink_line_density + pulp_broad * 0.06) - 0.5);
	float line_v = abs(fract(tri_uv.x * (ink_line_density * 0.52) + pulp_broad * 0.05) - 0.5);
	float stroke_mask = smoothstep(0.46, 0.80, mf_noise(tri_uv * 1.05 + vec2(3.1, 7.4)));
	float aa_h = clamp(fwidth(tri_uv.y * ink_line_density) * 0.75, 0.0, 0.25);
	float aa_v = clamp(fwidth(tri_uv.x * ink_line_density * 0.52) * 0.75, 0.0, 0.25);
	float ruling_h = (1.0 - smoothstep(0.012, 0.048 + aa_h, line_h)) * 0.48 * stroke_mask * (1.0 - smoothstep(0.12, 0.25, aa_h));
	float ruling_v = (1.0 - smoothstep(0.010, 0.040 + aa_v, line_v)) * 0.30 * stroke_mask * (1.0 - smoothstep(0.12, 0.25, aa_v));

	// Darker architectural surfaces retain slightly crisper ink strokes
	float luma_weight = mix(1.18, 0.68, clamp(luma, 0.0, 1.0));
	float ink_edge = max(max(crease_ink, rim_ink), silhouette_boost);
	float ink_mask = clamp((ink_edge + ruling_h + ruling_v) * ink_strength * luma_weight, 0.0, 1.0);
	ink_mask *= (1.0 - mist_t * 0.88);

	vec3 sketch_surface = mix(newsprint, ink_color.rgb, ink_mask);
	vec3 final_albedo = mix(warm_wash, sketch_surface, fade_t);
	final_albedo = mix(final_albedo, mist_color.rgb, mist_t);

	if (dwelling) {
		final_albedo = mix(gouache, final_albedo, mix(0.48, 1.0, mist_t) * fade_t);
	}
	ALBEDO = final_albedo;
	ROUGHNESS = mix(base_roughness, 0.96, fade_t);
	METALLIC = mix(base_metallic, 0.0, fade_t);
	SPECULAR = mix(0.22, 0.02, fade_t);

	// Soft luminous lift so newsprint blank space and warm-white mist stay airy rather than muddy
	float lift = clamp(fade_t * paper_unlit_lift + mist_t * 0.46, 0.0, 0.85);
	EMISSION = mix(final_albedo, mist_color.rgb, mist_t * 0.65) * lift * (1.0 - ink_mask * 0.88);
	if (night) {
		EMISSION = EMISSION * vec3(0.012,0.03,0.095) + windows * (1.0-0.64*mist_t);
	}
}
