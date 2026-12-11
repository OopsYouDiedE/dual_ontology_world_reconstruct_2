shader_type canvas_item;
// Axiom VI / H3 reversible cognitive backlash: capillary ink-bleed vignette + Gaussian blur.
// Intensity 0.0 = crystal clear; 1.0 = heavy ink seepage & blurred vision before fainting.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float dark_adapt : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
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
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	if (intensity <= 0.001 && dark_adapt <= 0.01) {
		COLOR = vec4(0.0);
		return;
	}
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	// Multi-tap Gaussian-like blur scaling with H3 intensity (avoid redundant double-fetch when idle).
	float r = intensity * 6.5;
	vec4 col = texture(screen_tex, uv);
	if (r > 0.05) {
		col *= 0.24;
		col += texture(screen_tex, uv + vec2( r,  0.0) * px) * 0.12;
		col += texture(screen_tex, uv + vec2(-r,  0.0) * px) * 0.12;
		col += texture(screen_tex, uv + vec2( 0.0,  r) * px) * 0.12;
		col += texture(screen_tex, uv + vec2( 0.0, -r) * px) * 0.12;
		col += texture(screen_tex, uv + vec2( r,  r) * px * 0.72) * 0.07;
		col += texture(screen_tex, uv + vec2(-r,  r) * px * 0.72) * 0.07;
		col += texture(screen_tex, uv + vec2( r, -r) * px * 0.72) * 0.07;
		col += texture(screen_tex, uv + vec2(-r, -r) * px * 0.72) * 0.07;
	}

	vec3 out_rgb = col.rgb;
	if (intensity > 0.001) {
		// Capillary ink-bleed creeping from screen edges with animated tendrils.
		vec2 centered = (uv - 0.5) * vec2(1.6, 1.0);
		float dist = length(centered);
		float tendrils = fbm(uv * 11.0 + vec2(TIME * 0.18, -TIME * 0.12));
		float ink_edge = smoothstep(1.05 - intensity * 0.85, 0.42 - intensity * 0.35, dist - tendrils * 0.28 * intensity);
		float ink_mask = clamp((1.0 - ink_edge) * intensity * 1.15, 0.0, 0.96);
		vec3 ink_color = vec3(0.03, 0.035, 0.055);
		out_rgb = mix(out_rgb, ink_color, ink_mask);
	}

	// Rule 04 dark-adaptation rim contrast (subtle cool outline boost when lantern is doused).
	if (dark_adapt > 0.01) {
		vec3 c_r = texture(screen_tex, uv + vec2(1.5, 0.0) * px).rgb;
		vec3 c_u = texture(screen_tex, uv + vec2(0.0, 1.5) * px).rgb;
		float edge = length(col.rgb - c_r) + length(col.rgb - c_u);
		out_rgb += vec3(0.28, 0.36, 0.48) * clamp(edge * 3.0, 0.0, 0.45) * dark_adapt;
	}

	COLOR = vec4(out_rgb, clamp(max(intensity, dark_adapt * 0.5), 0.0, 1.0));
}
