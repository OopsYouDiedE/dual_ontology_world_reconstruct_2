shader_type canvas_item;

// Backrooms Level 1.5 ("Inverted" / 反转地) — True Fullscreen Negative Luminance Inversion
// + Analog RF Signal Interference + Progressive Mental Assimilation Post-Process.
// Single-pass, lightweight, 100% compatible with Godot 4.x OpenGL Compatibility (gl_compatibility).

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float inversion_strength : hint_range(0.0, 1.0) = 1.0;
uniform float contrast_strength : hint_range(0.0, 1.0) = 0.48;
uniform float grain_strength : hint_range(0.0, 0.12) = 0.026;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.24;

// Driven in real time by Level1_5AssimilationController:
// interference_intensity: 0.15 (entry) -> 0.85 (deep sanctum / near CRT & false windows)
// assimilation_level:     0.00 (rational) -> 1.00 ("She / Mother" sanctum drift)
// glitch_burst:           transient 0..1 spike during odd/even log comm dropouts
uniform float interference_intensity : hint_range(0.0, 1.0) = 0.22;
uniform float assimilation_level : hint_range(0.0, 1.0) = 0.0;
uniform float glitch_burst : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float eff_interf = clamp(interference_intensity + glitch_burst * 0.35, 0.0, 1.0);
	float assim = clamp(assimilation_level, 0.0, 1.0);

	// 1. Subtle center perspective breathing distortion as assimilation_level rises
	// Keeps straight architectural lines readable while introducing eerie spatial respiration.
	vec2 centered = SCREEN_UV - vec2(0.5);
	float r2 = dot(centered, centered);
	float breath = sin(TIME * 1.15) * 0.5 + 0.5;
	float distort_amt = assim * (0.018 + 0.014 * breath);
	vec2 uv = vec2(0.5) + centered * (1.0 - distort_amt * r2 * 2.2);

	// 2. Horizontal scanline sync tear / glitch bands (analog VHF tracking slip)
	float time_step = floor(TIME * 14.0);
	float band_id = floor(uv.y * 38.0);
	float fine_band_id = floor(uv.y * 136.0);
	float band_rnd = hash12(vec2(band_id, time_step));
	float fine_rnd = hash12(vec2(fine_band_id, floor(TIME * 22.0)));

	// Sparse horizontal tear bands: higher interference widens tear probability,
	// while keeping >80% of scanlines stable so architectural silhouettes stay crisp.
	float tear_thresh = mix(0.955, 0.80, eff_interf);
	float tear_mask = step(tear_thresh, band_rnd);
	float tear_dir = (hash12(vec2(band_id + 19.0, time_step)) - 0.5) * 2.0;
	float tear_shift = tear_mask * tear_dir * (0.004 + 0.015 * eff_interf);

	// Rolling slow analog sync bar moving vertically down the frame
	float roll_y = fract(TIME * 0.14);
	float roll_dist = abs(uv.y - roll_y);
	roll_dist = min(roll_dist, 1.0 - roll_dist);
	float roll_bar = smoothstep(0.048, 0.0, roll_dist) * eff_interf;
	float fine_jitter = (fine_rnd - 0.5) * 0.006 * roll_bar;

	vec2 sample_uv = clamp(vec2(uv.x + tear_shift + fine_jitter, uv.y), vec2(0.001), vec2(0.999));

	// Subtle horizontal ghosting / RF ringing offset on active interference bands
	vec3 col_main = texture(screen_texture, sample_uv).rgb;
	vec2 ghost_uv = clamp(sample_uv + vec2(0.0028 * (0.3 + eff_interf), 0.0), vec2(0.001), vec2(0.999));
	vec3 col_ghost = texture(screen_texture, ghost_uv).rgb;
	vec3 screen_col = mix(col_main, col_ghost, clamp(0.08 * eff_interf + 0.16 * tear_mask + 0.12 * roll_bar, 0.0, 0.34));

	// 3. True Negative Luminance Inversion (亮处变黑、暗处发白、光源成黑洞、阴影成惨白亮面)
	float luma = dot(screen_col.rgb, vec3(0.299, 0.587, 0.114));
	float inv = 1.0 - luma;
	float base_luma = mix(luma, inv, inversion_strength);

	// Filmic negative S-curve: preserves crisp obsidian blacks (inverted lights/bright floors)
	// and haunting ghostly silver-white highlights (inverted shadows/ceilings/pillars) without clipping flat.
	float s_curve = base_luma * base_luma * (3.0 - 2.0 * base_luma);
	float tone = mix(base_luma, s_curve, contrast_strength);
	// Slight negative-film gamma shaping keeps midtone architecture sharp and legible
	tone = pow(clamp(tone, 0.0, 1.0), 0.96);
	tone = clamp(tone * 0.94 + 0.025, 0.02, 0.96);

	// 4. Fine 35mm film grain + intermittent vintage RF snow noise & brightness jitter
	float rf_frame = floor(TIME * 18.0);
	float fine_grain = (hash12(floor(FRAGCOORD.xy * 0.85) + vec2(rf_frame * 7.1, rf_frame * 13.7)) - 0.5) * 2.0 * grain_strength;

	// Sparse RF snow speckles (boosted slightly inside tear bands & rolling sync bar)
	float snow_cell = hash12(floor(FRAGCOORD.xy * 0.5) + vec2(rf_frame * 29.3, rf_frame * 47.9));
	float snow_prob = mix(0.990, 0.925, eff_interf) - 0.045 * tear_mask - 0.035 * roll_bar;
	float snow_spark = step(snow_prob, snow_cell) * (0.10 + 0.18 * eff_interf);
	float snow_dark = step(snow_cell, mix(0.010, 0.050, eff_interf)) * (0.10 + 0.16 * eff_interf);

	// Gentle CRT/RF scanline modulation & subtle brightness flutter
	float scanline = sin(FRAGCOORD.y * 1.5707963) * (0.010 + 0.026 * eff_interf);
	float luma_jitter = (hash11(floor(TIME * 20.0)) - 0.5) * 0.032 * eff_interf;

	// 5. Pulsing edge vignette driven by assimilation_level
	float dist = length(centered * vec2(1.12, 1.0));
	float pulse = 0.5 + 0.5 * sin(TIME * (1.6 + assim * 1.1));
	float dyn_vignette = vignette_strength + assim * (0.24 + 0.10 * pulse);
	float vig = 1.0 - smoothstep(0.36 - assim * 0.06, 0.90, dist) * clamp(dyn_vignette, 0.0, 0.68);

	// Combine while strictly capping brightness so negative architecture stays razor sharp
	float final_luma = tone * vig + fine_grain + snow_spark - snow_dark - scanline + luma_jitter;
	final_luma -= roll_bar * 0.045;
	final_luma = clamp(final_luma, 0.02, 0.955);

	// Cold silver-halide photographic negative tint, subtly shifting toward eerie pearlescent calm under Mother's assimilation
	vec3 base_tint = vec3(0.945, 0.975, 1.020);
	vec3 assim_tint = vec3(0.970, 0.985, 1.005);
	vec3 tint = mix(base_tint, assim_tint, assim * 0.60);

	COLOR = vec4(clamp(vec3(final_luma) * tint, vec3(0.0), vec3(1.0)), 1.0);
}
