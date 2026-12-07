shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// Feathered 2D-style painterly volumetric light shaft with louvered ray streaks and drifting dust motes.
// 100% compatible with both Forward+ and Compatibility (OpenGL3 / llvmpipe).

uniform vec4 beam_color : source_color = vec4(0.76, 0.86, 0.96, 1.0);
uniform float opacity : hint_range(0.0, 0.6) = 0.16;
uniform float streak_count : hint_range(1.0, 12.0) = 5.0;
uniform float dust_strength : hint_range(0.0, 1.0) = 0.35;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	// UV.y = 0 at vent top, 1 at floor end; UV.x = 0..1 across beam width.
	float edge_x = smoothstep(0.0, 0.28, UV.x) * smoothstep(1.0, 0.72, UV.x);
	float edge_top = smoothstep(0.0, 0.08, UV.y);
	float edge_bot = pow(1.0 - smoothstep(0.12, 1.0, UV.y), 1.45);

	// Soft louvered ray streaks radiating down the shaft
	float ray = 0.72 + 0.28 * sin(UV.x * streak_count * 6.28318 + UV.y * 1.4);

	// Subtle drifting dust motes inside the shaft
	vec2 d_uv = UV * vec2(18.0, 26.0) + vec2(TIME * 0.08, -TIME * 0.14);
	vec2 cell = floor(d_uv);
	vec2 f = fract(d_uv) - 0.5;
	float r = hash21(cell);
	float mote = smoothstep(0.14, 0.03, length(f)) * step(0.84, r) * dust_strength;

	// Fresnel fade so edge-on viewing never looks like a rigid flat card
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float view_fade = smoothstep(0.08, 0.45, ndotv);

	float alpha = edge_x * edge_top * edge_bot * view_fade * (opacity * ray + mote * 0.22);
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.55);
}
