shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, blend_mix;

// Adaptive dual-polarity edge clarity post-pass for cool-toned darkrooms (Godot 4.8 Forward+ & Compatibility).
// - In unlit cold shadow zones: adds crisp, soft cool silver-cyan / Prussian-blue edge clarity
//   along architectural corners, pillars, furniture, and distant props.
// - Inside warm local light pools (e.g. 2.2m brass lantern): smoothly yields to a restrained dark ink line
//   so warm amber drama is never washed out.

uniform sampler2D z_buffer : hint_depth_texture, repeat_disable, filter_nearest;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D normals : hint_normal_roughness_texture, repeat_disable, filter_linear;
#endif
uniform sampler2D opaque_scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float edge_radius : hint_range(0.5, 2.5) = 1.15;
uniform float grazing_gain : hint_range(0.0, 10.0) = 2.4;
uniform float polish_suppress : hint_range(0.0, 1.0) = 0.75;

uniform vec3 dark_edge_color : source_color = vec3(0.34, 0.54, 0.78);
uniform float dark_edge_opacity : hint_range(0.0, 1.0) = 0.34;
uniform float crease_weight : hint_range(0.0, 1.0) = 0.58;

uniform vec3 lit_ink_color : source_color = vec3(0.035, 0.045, 0.065);
uniform float lit_ink_opacity : hint_range(0.0, 1.0) = 0.18;

uniform float dark_luma_low : hint_range(0.0, 0.2) = 0.045;
uniform float dark_luma_high : hint_range(0.02, 0.5) = 0.20;
uniform float warm_suppress_low : hint_range(0.0, 0.2) = 0.020;
uniform float warm_suppress_high : hint_range(0.02, 0.5) = 0.12;

uniform float fade_start : hint_range(2.0, 30.0) = 14.0;
uniform float fade_end : hint_range(4.0, 50.0) = 26.0;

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
	float dist_atten = 1.0 - smoothstep(fade_start, fade_end, mid);
	if (dist_atten <= 0.001) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		float distance_fade = smoothstep(4.5, 18.0, mid);
		vec2 px = mix(1.12, 0.78, distance_fade) * edge_radius / VIEWPORT_SIZE;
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
		crease = smoothstep(mix(0.34, 0.62, distance_fade), mix(0.78, 0.98, distance_fade), jump)
			* mix(crease_weight, crease_weight * 0.48, distance_fade)
			* mix(1.0 - polish_suppress, 1.0, smoothstep(0.16, 0.32, nr.a));
#endif

		float silhouette = smoothstep(mix(0.0038, 0.010, distance_fade) * grazing,
			mix(0.014, 0.028, distance_fade) * grazing, max(step_size, 0.0) / depth_scale)
			* smoothstep(mix(0.003, 0.008, distance_fade), mix(0.011, 0.024, distance_fade), curvature / depth_scale);

		float edge = max(silhouette * mix(1.0, 0.55, distance_fade), crease) * dist_atten;

		vec3 scene_col = textureLod(opaque_scene, uv, 1.0).rgb;
		float luma = dot(scene_col, vec3(0.2126, 0.7152, 0.0722));
		float warmth = max(scene_col.r - scene_col.b, 0.0);

		float dark_mask = (1.0 - smoothstep(dark_luma_low, dark_luma_high, luma))
			* (1.0 - smoothstep(warm_suppress_low, warm_suppress_high, warmth));
		float lit_mask = 1.0 - dark_mask;

		// Softly reduce dark ink over bright specular highlights
		float highlight_relief = 1.0 - 0.35 * smoothstep(0.75, 1.65, luma);
		float dark_alpha = edge * dark_edge_opacity * dark_mask;
		float lit_alpha = edge * lit_ink_opacity * lit_mask * highlight_relief;
		float total_alpha = clamp(dark_alpha + lit_alpha, 0.0, 1.0);

		vec3 col = mix(lit_ink_color, dark_edge_color, dark_alpha / max(total_alpha, 1e-4));
		ALBEDO = col;
		ALPHA = total_alpha;
	}
}
