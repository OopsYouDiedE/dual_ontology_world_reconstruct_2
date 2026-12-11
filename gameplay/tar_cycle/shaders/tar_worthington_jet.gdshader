shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mid-Phase Ground-Rebounding Viscoelastic Worthington Jet Shader
// Simulates high-flow polymer raindrop impacts rebounding off a thin black tar film:
// - Phase A (0.00 -> 0.22): Explosive cubic-out upward jet launch (sudden ground leap)
// - Phase B (0.22 -> 0.68): Bulbous end-pinching cap + elasto-capillary necking + BOAS bead
// - Phase C (0.68 -> 1.00): Viscous elastic collapse back into a glossy bulging mound

uniform float iridescence_strength : hint_range(0.0, 0.25) = 0.09;
uniform float flicker_intensity : hint_range(0.05, 1.5) = 1.0;

varying float v_u;
varying float v_active;
varying float v_cap;
varying float v_seed;

vec3 eval_subtle_oil_iridescence(float ndotv, float film_nm, float intensity) {
	float cos_theta = clamp(ndotv, 0.05, 1.0);
	float sin_t2 = (1.0 - cos_theta * cos_theta) / (1.48 * 1.48);
	float cos_t = sqrt(max(0.0, 1.0 - sin_t2));
	float opd = 2.0 * 1.48 * film_nm * cos_t;
	vec3 phase = (6.2831853 * opd) / vec3(650.0, 510.0, 475.0);
	vec3 irid = 0.5 + 0.5 * cos(phase);
	float luma = dot(irid, vec3(0.299, 0.587, 0.114));
	vec3 muted = mix(vec3(luma), irid, 0.34) * vec3(0.62, 0.80, 0.96);
	float fresnel_gate = smoothstep(0.45, 0.92, 1.0 - cos_theta);
	return muted * fresnel_gate * intensity;
}

void vertex() {
	// Unit cylinder input: VERTEX.xz = unit circle, VERTEX.y = u in [0, 1]
	// INSTANCE_CUSTOM = (life_t, peak_height, base_radius, seed)
	// COLOR = (lean_x, lean_z, whip_amp, active)
	float life_t = INSTANCE_CUSTOM.x;
	float peak_h = INSTANCE_CUSTOM.y;
	float base_r = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;

	if (COLOR.a < 0.5 || life_t <= 0.0 || life_t >= 1.0) {
		VERTEX = vec3(0.0);
		v_active = 0.0;
		v_u = 0.0;
		v_cap = 0.0;
		v_seed = seed;
	} else {
		v_active = 1.0;
		float u = clamp(VERTEX.y, 0.0, 1.0);

		// Fast upward launch (0..0.24), slight elastic hang (0.24..0.58), viscous collapse (0.58..1.0)
		float rise = 1.0 - pow(1.0 - clamp(life_t / 0.24, 0.0, 1.0), 3.0);
		float fall = smoothstep(0.54, 1.0, life_t);
		float h_curve = rise * (1.0 - fall * 0.92);
		float cur_h = max(0.015, peak_h * h_curve);

		// Base crown flare (0..0.22), thin viscoelastic neck (0.22..0.76), bulbous end-pinch cap (0.76..1.0)
		float base_flare = 1.0 + 1.85 * exp(-u * 6.5) * (1.0 + fall * 0.85);
		float neck_phase = smoothstep(0.14, 0.62, life_t) * (1.0 - fall * 0.75);
		float neck_thin = 1.0 - 0.76 * sin(clamp((u - 0.12) / 0.70, 0.0, 1.0) * 3.14159265) * neck_phase;

		// Bulbous Worthington droplet cap at top + secondary BOAS bead midway
		float cap_env = exp(-pow((u - 0.88) / 0.11, 2.0)) * smoothstep(0.08, 0.35, life_t) * (1.0 - fall * 0.85);
		float tip_close = smoothstep(1.0, 0.94, u);
		float mid_bead_u = mix(0.45, 0.64, smoothstep(0.20, 0.70, life_t));
		float mid_bead = exp(-pow((u - mid_bead_u) / 0.06, 2.0)) * smoothstep(0.24, 0.55, life_t) * (1.0 - fall);

		// Collapse into a wider viscous mound at the end
		float collapse_mound = fall * (1.0 - smoothstep(0.84, 1.0, life_t)) * (1.0 - u) * 1.45;
		float end_fade = 1.0 - smoothstep(0.88, 1.0, life_t);

		float r = base_r * (base_flare * neck_thin + cap_env * 1.95 + mid_bead * 0.65 + collapse_mound) * tip_close * end_fade;

		// Slight oblique lean + viscoelastic whip (Kaye-like lateral wobble)
		vec2 lean = COLOR.rg;
		float whip = COLOR.b * sin(u * 4.2 - life_t * 10.5 + seed * 6.283) * u * (1.0 - fall * 0.7);
		vec3 spine = vec3(
			lean.x * u * cur_h + whip * cos(seed * 7.3),
			u * cur_h,
			lean.y * u * cur_h + whip * sin(seed * 7.3)
		);

		vec2 circle = normalize(VERTEX.xz + vec2(0.0001, 0.0));
		VERTEX = spine + vec3(circle.x * r, 0.0, circle.y * r);

		// Analytic-ish smooth normal curving inward at tip cap & outward at base flare
		float slope_y = (u > 0.88) ? (u - 0.88) * 6.0 : ((u < 0.18) ? (0.18 - u) * 2.4 : 0.0);
		NORMAL = normalize(vec3(circle.x, slope_y, circle.y));

		v_u = u;
		v_cap = clamp(cap_env + mid_bead * 0.5, 0.0, 1.0);
		v_seed = seed;
	}
}

void fragment() {
	if (v_active < 0.5) {
		discard;
	}
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.4);

	ALBEDO = vec3(0.002, 0.003, 0.004);
	METALLIC = 0.0;
	SPECULAR = 0.50;
	ROUGHNESS = mix(0.22, 0.10, v_cap);
	CLEARCOAT = 0.72;
	CLEARCOAT_ROUGHNESS = mix(0.08, 0.045, v_cap);

	float film_nm = 280.0 + 110.0 * sin(v_u * 7.0 + v_seed * 6.283 + TIME * 0.9);
	vec3 irid = eval_subtle_oil_iridescence(ndotv, film_nm, iridescence_strength * 0.65);
	vec3 rim_sheen = vec3(0.16, 0.18, 0.22) * fresnel * 0.036 * clamp(flicker_intensity, 0.25, 1.25);
	EMISSION = irid * 0.28 + rim_sheen;
}
