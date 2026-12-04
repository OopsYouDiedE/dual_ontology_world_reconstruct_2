shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Writhing fractured monochrome abyssal concrete shader for Backrooms Level 1.1
// Sectors 4 & 5. Compatible with OpenGL Compatibility (gl_compatibility / GLES3).

uniform float writhing_amp : hint_range(0.0, 1.0) = 0.16;
uniform float wave_freq : hint_range(0.05, 2.0) = 0.34;
uniform float wave_speed : hint_range(0.0, 5.0) = 1.35;
uniform float phase_offset : hint_range(-12.56, 12.56) = 0.0;
uniform float texture_scale : hint_range(0.1, 4.0) = 0.65;
uniform float contrast_boost : hint_range(0.5, 3.0) = 1.55;
uniform float char_amount : hint_range(0.0, 1.0) = 0.42;
uniform float crack_intensity : hint_range(0.0, 1.0) = 0.78;
uniform float rim_strength : hint_range(0.0, 2.5) = 0.48;
uniform float void_fade_start : hint_range(1.0, 16.0) = 3.6;
uniform float void_fade_end : hint_range(2.0, 24.0) = 9.5;
uniform vec3 pale_color : source_color = vec3(0.86, 0.87, 0.89);
uniform vec3 dark_color : source_color = vec3(0.03, 0.03, 0.035);

varying vec3 v_world_pos;
varying float v_wave_stress;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);

	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 3; i++) {
		v += a * noise3d(p);
		p = p * 2.07 + vec3(13.7, -7.3, 5.1);
		a *= 0.48;
	}
	return v;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed + phase_offset;

	// Multi-frequency traveling peristaltic wave along -Z
	float w1 = sin(wp.z * wave_freq - t);
	float w2 = cos(wp.z * (wave_freq * 1.79) - t * 1.37 + wp.y * 0.62);
	float w3 = sin(wp.z * (wave_freq * 0.53) - t * 0.81 + wp.x * 0.48);

	// Lateral undulation + vertical heave + slight torsional breath
	vec3 disp = vec3(
		(w1 * 0.64 + w2 * 0.36) * writhing_amp,
		(w2 * 0.52 + w3 * 0.48) * (writhing_amp * 0.72),
		sin(wp.y * 1.15 + wp.z * 0.42 - t * 0.92) * (writhing_amp * 0.24)
	);

	VERTEX += disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wave_stress = clamp(abs(w1 * 0.6 + w2 * 0.4), 0.0, 1.0);
}

void fragment() {
	// World-space procedural corroded concrete, scorched streaks & jagged cracks
	vec3 p = v_world_pos * texture_scale;
	float base_n = fbm3(p);
	float detail_n = noise3d(p * 3.8 + vec3(base_n * 1.4));

	// Vertical decay streaks & peeling concrete patches
	float streak = fbm3(vec3(p.x * 2.2, p.y * 0.45, p.z * 2.2));
	float mottle = mix(base_n, streak, 0.38);

	// Sharp high-contrast peeling white plaster vs charred dark concrete
	float peel = smoothstep(char_amount - 0.16, char_amount + 0.22, mottle * 0.78 + detail_n * 0.22);
	peel = clamp((peel - 0.5) * contrast_boost + 0.5, 0.0, 1.0);

	// Dark jagged fracture veins
	float crack_field = abs(fbm3(p * 2.4 + vec3(0.0, base_n * 0.85, 0.0)) - 0.49);
	float crack_mask = 1.0 - smoothstep(0.012, 0.058, crack_field);
	float fine_crack = 1.0 - smoothstep(0.008, 0.028, abs(detail_n - 0.5));
	float total_crack = clamp(crack_mask * 0.85 + fine_crack * 0.35, 0.0, 1.0) * crack_intensity;

	float lum = peel * (1.0 - total_crack * 0.92);

	// Fade outer edges into the bottomless pitch-black void
	float radial_dist = length(vec2(v_world_pos.x * 0.85, (v_world_pos.y - 2.1) * 0.65));
	float void_atten = 1.0 - smoothstep(void_fade_start, void_fade_end, radial_dist);
	void_atten = clamp(void_atten, 0.06, 1.0);

	vec3 surface_col = mix(dark_color, pale_color, lum) * void_atten;

	// Cold grazing rim highlight so writhing ribs & torn walls slice out of black fog
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 2.75) * rim_strength * (0.55 + 0.45 * lum) * void_atten;

	ALBEDO = surface_col;
	ROUGHNESS = clamp(0.84 + total_crack * 0.14 - peel * 0.10, 0.65, 0.98);
	METALLIC = 0.0;
	EMISSION = pale_color * (rim * 0.55 + peel * 0.045 * (0.7 + 0.3 * v_wave_stress) * void_atten);
}
