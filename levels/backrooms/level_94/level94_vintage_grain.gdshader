shader_type canvas_item;

// 1930s Stop-Motion Film Grain, Tactile Craft Weave & Vintage Lens Filter
// Compatible with Godot 4.x OpenGL Compatibility (gl_compatibility) renderer.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float filter_strength : hint_range(0.0, 1.0) = 1.0;
uniform float grain_strength : hint_range(0.0, 0.35) = 0.115;
uniform float coarse_grain_strength : hint_range(0.0, 0.25) = 0.055;
uniform float weave_strength : hint_range(0.0, 0.12) = 0.018;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.34;
uniform float vignette_softness : hint_range(0.2, 1.2) = 0.62;
uniform float vintage_warmth : hint_range(0.0, 1.0) = 0.28;
uniform float desaturation : hint_range(0.0, 0.6) = 0.14;
uniform float stop_motion_fps : hint_range(4.0, 24.0) = 12.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 src = texture(screen_texture, SCREEN_UV);
	vec3 col = src.rgb;

	if (filter_strength > 0.001) {
		// 1. Subtle 1930s hand-tinted / vintage film stock color grading
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 desaturated = mix(col, vec3(luma), desaturation);

		// Warm cream highlights & slightly dusty sepia-olive shadows
		vec3 warm_tint = vec3(1.045, 1.010, 0.925);
		vec3 sepia_shadow = vec3(0.040, 0.032, 0.018);
		vec3 graded = desaturated * mix(vec3(1.0), warm_tint, vintage_warmth);
		graded = mix(graded, graded + sepia_shadow * (1.0 - luma), vintage_warmth * 0.65);

		// Gentle photographic S-curve for vintage film contrast
		vec3 scurve = graded * graded * (3.0 - 2.0 * graded);
		graded = mix(graded, scurve, 0.16);

		// 2. Dual-scale 1930s film grain (quantized to ~12fps for stop-motion authenticity)
		float frame_step = floor(TIME * stop_motion_fps);
		vec2 px = floor(FRAGCOORD.xy);
		vec2 px_coarse = floor(FRAGCOORD.xy * 0.5);

		float g_fine = hash12(px + vec2(frame_step * 17.3, frame_step * 41.7)) - 0.5;
		float g_coarse = hash12(px_coarse + vec2(frame_step * 29.1 + 113.0, frame_step * 13.7 + 71.0)) - 0.5;

		// Photographic grain response: visible across midtones & sky, slightly softer in pure black
		float grain_mask = mix(0.65, 1.25, 4.0 * luma * (1.0 - luma));
		float grain_delta = (g_fine * grain_strength + g_coarse * coarse_grain_strength) * grain_mask;

		// Slight warm chromatic grain bias (film dye clouds)
		graded += vec3(grain_delta * 1.04, grain_delta * 1.00, grain_delta * 0.90);

		// 3. Subtle handcrafted miniature / paper-stock micro-weave
		float weave_x = sin(FRAGCOORD.x * 1.35 + g_coarse * 2.0);
		float weave_y = sin(FRAGCOORD.y * 1.35 - g_fine * 2.0);
		graded += vec3((weave_x * weave_y) * weave_strength * 0.5);

		// 4. Soft 1930s camera lens vignette
		vec2 centered = (SCREEN_UV - vec2(0.5)) * vec2(1.18, 1.0);
		float dist = length(centered);
		float vig = smoothstep(0.38, 0.38 + vignette_softness, dist);
		graded *= mix(1.0, 1.0 - vignette_strength, vig);

		col = mix(col, clamp(graded, 0.0, 1.0), filter_strength);
	}

	COLOR = vec4(col, 1.0);
}
