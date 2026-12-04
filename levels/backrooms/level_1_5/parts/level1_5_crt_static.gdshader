shader_type spatial;
render_mode unshaded, cull_back;

// Dynamic negative monochrome CRT / Radio Relay interference & False Window anomaly shader.
// Lightweight & fully compatible with Godot 4.x OpenGL Compatibility (gl_compatibility).

uniform float static_intensity : hint_range(0.0, 1.0) = 0.55;
uniform float scanline_density : hint_range(16.0, 128.0) = 52.0;
uniform float mode_false_window : hint_range(0.0, 1.0) = 0.0;
uniform float brightness_scale : hint_range(0.3, 1.6) = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	float t_step = floor(TIME * 16.0);

	// Horizontal glitch tear inside the screen/pane
	float band = floor(uv.y * 24.0);
	float tear = step(0.86 - static_intensity * 0.16, hash12(vec2(band, t_step)));
	float shift = tear * (hash12(vec2(band + 7.0, t_step)) - 0.5) * 0.12 * static_intensity;
	vec2 guv = vec2(fract(uv.x + shift), uv.y);

	float scan = 0.86 + 0.14 * sin(guv.y * scanline_density * 3.14159);
	float snow = hash12(floor(guv * vec2(72.0, 48.0)) + vec2(t_step * 11.3, t_step * 23.7));

	vec2 c = uv - vec2(0.5);
	float edge_vig = 1.0 - smoothstep(0.28, 0.70, length(c));

	float luma = 0.0;
	if (mode_false_window < 0.5) {
		// Glitching CRT / Radio Relay terminal screen:
		// Oscilloscope / RF carrier wave + intermittent snow & sync roll
		float roll = smoothstep(0.09, 0.0, abs(fract(guv.y - TIME * 0.35) - 0.5));
		float wave_y = 0.5 + 0.18 * sin(guv.x * 18.0 + TIME * 5.2) * cos(guv.x * 5.0 - TIME * 2.1);
		float wave_line = smoothstep(0.055, 0.008, abs(guv.y - wave_y));
		float base_glow = 0.22 + 0.42 * snow * static_intensity + 0.22 * roll + 0.58 * wave_line;
		luma = clamp(base_glow * scan * (0.52 + 0.48 * edge_vig), 0.04, 0.94);
	} else {
		// False Window (伪窗陷阱): eerie inverted negative void with unnatural pale horizon glow,
		// dark inverted sky above, pale inverted ground below, and drifting static anomalies.
		float horizon = smoothstep(0.42, 0.58, guv.y + 0.03 * sin(guv.x * 8.0 + TIME * 0.8));
		float sky_void = mix(0.14, 0.78, horizon);
		float cloud_ripple = 0.5 + 0.5 * sin(guv.x * 9.0 + TIME * 0.45) * cos(guv.y * 7.0 - TIME * 0.32);
		float anomaly = mix(sky_void, cloud_ripple * 0.65 + 0.18, 0.28 + 0.22 * static_intensity);
		float static_fleck = (snow - 0.5) * 0.26 * static_intensity;
		// Inverted dark silhouette bars / phantom mullions hinting at an unreachable outside
		float outer_glow = smoothstep(0.55, 0.12, length(c * vec2(1.0, 1.3)));
		luma = clamp((anomaly + static_fleck + outer_glow * 0.18) * (0.72 + 0.28 * scan), 0.05, 0.92);
	}

	vec3 tint = mix(vec3(0.88, 0.94, 1.0), vec3(0.95, 0.97, 1.02), mode_false_window);
	ALBEDO = clamp(vec3(luma * brightness_scale) * tint, vec3(0.0), vec3(1.0));
}
