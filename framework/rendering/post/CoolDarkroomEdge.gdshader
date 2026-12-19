shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, blend_mix;

// 1900 Ligne Claire / Lithograph ink-line post-pass (Godot 4.8 Forward+ & Compatibility).
// - Draws consistent sepia-charcoal architectural linework across near and mid-ground Chongqing ridges,
//   fading smoothly into aerial fog perspective beyond fade_start..fade_end.
// - Restrains inverted blue shadow rims to only the darkest crevices so alleys read as graphic ink rather
//   than glowing cyan wireframes, with subtle cold-press cotton-rag lithograph paper grain.

uniform sampler2D z_buffer : hint_depth_texture, repeat_disable, filter_nearest;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D normals : hint_normal_roughness_texture, repeat_disable, filter_linear;
#endif
uniform sampler2D opaque_scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float edge_radius : hint_range(0.5, 2.5) = 1.18;
uniform float grazing_gain : hint_range(0.0, 10.0) = 2.4;
uniform float polish_suppress : hint_range(0.0, 1.0) = 0.72;

uniform vec3 dark_edge_color : source_color = vec3(0.227, 0.275, 0.349);
uniform float dark_edge_opacity : hint_range(0.0, 1.0) = 0.16;
uniform float crease_weight : hint_range(0.0, 1.0) = 0.68;

uniform vec3 lit_ink_color : source_color = vec3(0.137, 0.106, 0.086);
uniform float lit_ink_opacity : hint_range(0.0, 1.0) = 0.56;

uniform float dark_luma_low : hint_range(0.0, 0.2) = 0.015;
uniform float dark_luma_high : hint_range(0.02, 0.5) = 0.065;
uniform float warm_suppress_low : hint_range(0.0, 0.2) = 0.020;
uniform float warm_suppress_high : hint_range(0.02, 0.5) = 0.12;

uniform float fade_start : hint_range(2.0, 200.0) = 40.0;
uniform float fade_end : hint_range(4.0, 300.0) = 132.0;

uniform vec3 aerial_ink_tint : source_color = vec3(0.36, 0.39, 0.44);
uniform float paper_grain : hint_range(0.0, 0.08) = 0.018;

float paper_hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1099, 0.13787));
	a += dot(a, a.yzx + 21.3);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
#else
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
#endif
}

float view_depth(vec2 uv, mat4 inverse_projection) {
	float z = texture(z_buffer, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, z * 2.0 - 1.0, 1.0);
#else
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, z, 1.0);
#endif
	return -view.z / (abs(view.w) > 1e-4 ? view.w : 1.0);
}

#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
vec3 face_normal(vec2 uv) {
	vec3 fn = texture(normals, uv).xyz * 2.0 - 1.0;
	float fl = length(fn);
	return fl > 1e-4 ? fn / fl : vec3(0.0, 0.0, 1.0);
}
#endif

void fragment() {
	vec2 uv = SCREEN_UV;
	float mid = view_depth(uv, INV_PROJECTION_MATRIX);
	float aerial = smoothstep(fade_start, fade_end, mid);
	float dist_atten = 1.0 - aerial * 0.78;
	if (mid > fade_end * 1.35) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		float distance_fade = smoothstep(6.0, 48.0, mid);
		vec2 px = mix(1.10, 0.80, distance_fade) * edge_radius / VIEWPORT_SIZE;
		vec2 dx = vec2(px.x, 0.0);
		vec2 dy = vec2(0.0, px.y);

		float left = view_depth(uv - dx, INV_PROJECTION_MATRIX);
		float right = view_depth(uv + dx, INV_PROJECTION_MATRIX);
		float bottom = view_depth(uv - dy, INV_PROJECTION_MATRIX);
		float top = view_depth(uv + dy, INV_PROJECTION_MATRIX);

		float step_size = max(max(left - mid, right - mid), max(bottom - mid, top - mid));
		float curvature = max(abs(left + right - 2.0 * mid), abs(bottom + top - 2.0 * mid));
		float depth_scale = max(mid, 0.12);

		float grazing = 1.0;
		float crease = 0.0;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		vec4 nr = texture(normals, uv);
		vec3 n_raw = nr.xyz * 2.0 - 1.0;
		float n_len = length(n_raw);
		vec3 n = n_len > 1e-4 ? n_raw / n_len : vec3(0.0, 0.0, 1.0);
		float ndotv = clamp(n.z, 0.0, 1.0);
		float om = 1.0 - ndotv;
		grazing = 1.0 + grazing_gain * (om * om * om);

		float jump = max(
			max(length(n - face_normal(uv - dx)), length(n - face_normal(uv + dx))),
			max(length(n - face_normal(uv - dy)), length(n - face_normal(uv + dy)))
		);
		crease = smoothstep(mix(0.28, 0.42, distance_fade), mix(0.55, 0.72, distance_fade), jump)
			* mix(crease_weight, crease_weight * 0.60, distance_fade)
			* mix(1.0 - polish_suppress, 1.0, smoothstep(0.16, 0.32, nr.a));
#endif

		float silhouette = smoothstep(mix(0.0036, 0.0095, distance_fade) * grazing,
			mix(0.013, 0.026, distance_fade) * grazing, max(step_size, 0.0) / depth_scale)
			* smoothstep(mix(0.0028, 0.0075, distance_fade), mix(0.010, 0.022, distance_fade), curvature / depth_scale);

		float edge = max(silhouette * mix(1.0, 0.62, distance_fade), crease) * dist_atten;

		vec3 scene_col = textureLod(opaque_scene, uv, 0.0).rgb;
		float luma = dot(scene_col, vec3(0.2126, 0.7152, 0.0722));
		float warmth = max(scene_col.r - scene_col.b, 0.0);

		float dark_mask = (1.0 - smoothstep(dark_luma_low, dark_luma_high, luma))
			* (1.0 - smoothstep(warm_suppress_low, warm_suppress_high, warmth));
		float lit_mask = 1.0 - dark_mask;

		// Softly reduce dark ink over bright specular highlights
		float highlight_relief = 1.0 - 0.32 * smoothstep(0.75, 1.65, luma);
		float dark_alpha = edge * dark_edge_opacity * dark_mask;
		float lit_alpha = edge * lit_ink_opacity * lit_mask * highlight_relief;
		float total_alpha = clamp(dark_alpha + lit_alpha, 0.0, 1.0);

		vec3 base_ink = mix(lit_ink_color, aerial_ink_tint, aerial * 0.65);
		vec3 col = mix(base_ink, dark_edge_color, dark_alpha / max(total_alpha, 1e-4));

		// Subtle cotton-rag lithograph paper grain on midtones (zero cost to edge clarity)
		float grain_v = paper_hash(floor(FRAGCOORD.xy * 0.5)) - 0.5;
		float grain_alpha = paper_grain * (1.0 - aerial * 0.5) * smoothstep(0.05, 0.25, luma) * (1.0 - smoothstep(0.85, 1.4, luma));
		vec3 grain_col = grain_v > 0.0 ? vec3(0.92, 0.87, 0.78) : vec3(0.16, 0.13, 0.10);
		float final_alpha = clamp(total_alpha + abs(grain_v) * grain_alpha, 0.0, 1.0);
		ALBEDO = mix(grain_col, col, total_alpha / max(final_alpha, 1e-4));
		ALPHA = final_alpha;
	}
}
