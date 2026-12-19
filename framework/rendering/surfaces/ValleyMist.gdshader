shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
// Three finite basin planes dissolve at their edges and soften against cliffs/piers
// using depth-buffer intersection fade; brush islands stay put in world space.
uniform bool night = false;
uniform float opacity = 0.7;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying vec2 mist_q;
varying float mist_y;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mist_q = world.xz * vec2(0.044, 0.07) + world.y;
	mist_y = world.y;
}

float value(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1099, 0.13787));
	a += dot(a, a.yzx + 21.3);
	return fract((a.x + a.y) * a.z);
}

float patch_noise(vec2 p) {
	vec2 i = floor(p), u = fract(p);
	vec2 f = u * u * (3.0 - 2.0 * u);
	return mix(mix(value(i), value(i + vec2(1, 0)), f.x), mix(value(i + vec2(0, 1)), value(i + 1.0), f.x), f.y);
}

float linear_view_depth(vec2 uv, float raw_z, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw_z * 2.0 - 1.0, 1.0);
#else
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw_z, 1.0);
#endif
	return -view.z / (abs(view.w) > 1e-4 ? view.w : 1.0);
}

void fragment() {
	float mist = patch_noise(mist_q) * 0.60 + patch_noise(mist_q * 2.4) * 0.28 + patch_noise(mist_q * 6.1) * 0.12;
	float bank = smoothstep(0.45, 0.53, mist);
	vec2 border = min(UV, 1.0 - UV);
	// Warm soot-ochre river mist in day, muted ink-slate mist at night
	float low_soot = 1.0 - smoothstep(-14.0, 2.0, mist_y);
	vec3 cool_mist = mix(vec3(0.46, 0.53, 0.58), vec3(0.54, 0.50, 0.44), low_soot * 0.55);
	vec3 warm_mist = vec3(0.92, 0.85, 0.74);
	ALBEDO = mix(cool_mist, warm_mist, 0.60 * mist + 0.40 * bank);
	if (night) {
		float dither = (value(FRAGCOORD.xy) - 0.5) / 255.0;
		ALBEDO = max(ALBEDO * vec3(0.058, 0.082, 0.145) + dither, vec3(0.0));
	}
	float scene_z = texture(depth_tex, SCREEN_UV).r;
	float scene_depth = linear_view_depth(SCREEN_UV, scene_z, INV_PROJECTION_MATRIX);
	float frag_depth = -VERTEX.z;
	float soft_edge = smoothstep(0.0, 5.5, max(scene_depth - frag_depth, 0.0));
	ALPHA = opacity * soft_edge * smoothstep(0.0, 0.24, min(border.x, border.y)) * (0.57 + 0.43 * bank);
}
