shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// Soft continuous painterly volumetric morning light cone with ultra-subtle feathered modulation
// and fine drifting dust motes. Edges dissolve smoothly into the room air.
// 100% compatible with both Forward+ and Compatibility (OpenGL3 / llvmpipe).

uniform vec4 beam_color : source_color = vec4(0.80, 0.89, 0.98, 1.0);
uniform float opacity : hint_range(0.0, 0.6) = 0.24;
uniform float streak_count : hint_range(1.0, 12.0) = 3.0;
uniform float dust_strength : hint_range(0.0, 1.0) = 0.45;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	// UV.y = 0 at vent top, 1 at floor end; UV.x = 0..1 across beam width.
	// Smooth quadratic horizontal & vertical falloff so the cone melts seamlessly into air.
	float cx = abs(UV.x - 0.5) * 2.0;
	float edge_x = 1.0 - smoothstep(0.04, 1.0, cx);
	edge_x = pow(edge_x, 1.65);
	float edge_top = smoothstep(0.0, 0.12, UV.y);
	float edge_bot = 1.0 - smoothstep(0.04, 1.0, UV.y);
	edge_bot = pow(edge_bot, 1.45);

	// Continuous diffuse cone with only 0.06-level ultra-subtle feathered modulation (no laser streaks)
	float soft_mod = 0.94 + 0.06 * sin(UV.x * streak_count * 6.28318 + UV.y * 0.85);

	// Fine drifting dust motes (two layered scales for atmospheric depth)
	vec2 d_uv1 = UV * vec2(18.0, 28.0) + vec2(TIME * 0.06, -TIME * 0.11);
	vec2 cell1 = floor(d_uv1);
	vec2 f1 = fract(d_uv1) - 0.5;
	float r1 = hash21(cell1);
	float mote1 = smoothstep(0.14, 0.02, length(f1)) * step(0.83, r1);

	vec2 d_uv2 = UV * vec2(32.0, 46.0) + vec2(-TIME * 0.04, -TIME * 0.07);
	vec2 cell2 = floor(d_uv2);
	vec2 f2 = fract(d_uv2) - 0.5;
	float r2 = hash21(cell2 + 17.3);
	float mote2 = smoothstep(0.12, 0.02, length(f2)) * step(0.87, r2) * 0.65;

	float mote = (mote1 + mote2) * dust_strength;

	// Fresnel fade so edge-on viewing never looks like a rigid flat card
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float view_fade = smoothstep(0.06, 0.38, ndotv);

	float alpha = edge_x * edge_top * edge_bot * view_fade * (opacity * soft_mod + mote * 0.28);
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.48);
}
