shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Viscoelastic Polymer Filament / Stringy Liquid Bridge & Kaye Leaping Arc Shader V2
// Fixed right-handed orthonormal frame + FRONT_FACING normal correction so every stretched
// liquid bridge renders as pitch-black mirror-glossy crude oil with crisp BOAS bead highlights!

uniform float iridescence_strength : hint_range(0.0, 0.25) = 0.085;
uniform float flicker_intensity : hint_range(0.05, 1.5) = 1.0;

varying float v_u;
varying float v_active;
varying float v_bead;
varying float v_seed;
varying vec3 v_world_pos;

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
	float life_t = INSTANCE_CUSTOM.x;
	float break_t = INSTANCE_CUSTOM.y;
	float base_r = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;

	if (base_r <= 0.0001 || life_t <= 0.0 || life_t >= 1.0) {
		VERTEX = vec3(0.0);
		v_active = 0.0;
		v_u = 0.0;
		v_bead = 0.0;
		v_seed = seed;
		v_world_pos = vec3(0.0);
	} else {
		v_active = 1.0;
		float u_raw = clamp(VERTEX.y, 0.0, 1.0);
		vec3 delta = COLOR.rgb;
		float mid_y_offset = COLOR.a;
		float dist = max(length(delta), 0.001);

		float recoil = smoothstep(0.0, 1.0, break_t);
		float u = u_raw * mix(1.0, 0.42 * (1.0 - recoil * 0.85), step(0.001, break_t));

		vec3 p0 = vec3(0.0);
		vec3 p2 = delta;
		vec3 p1 = delta * 0.5 + vec3(0.0, mid_y_offset, 0.0);

		float whip = sin(TIME * 7.5 + seed * 6.283 + u * 4.5) * 0.012 * sin(u * 3.14159) * (1.0 - recoil * 0.6);
		p1.x += whip * cos(seed * 12.7);
		p1.z += whip * sin(seed * 12.7);

		float inv_u = 1.0 - u;
		vec3 spine = inv_u * inv_u * p0 + 2.0 * inv_u * u * p1 + u * u * p2;
		vec3 tang = normalize(2.0 * inv_u * (p1 - p0) + 2.0 * u * (p2 - p1) + vec3(0.0, 0.0001, 0.0));

		// Right-handed orthonormal frame: det([frame_x, tang, frame_z]) = +1 (matches unit cylinder winding)
		vec3 ref_up = (abs(tang.y) < 0.92) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 frame_x = normalize(cross(tang, ref_up));
		vec3 frame_z = normalize(cross(frame_x, tang));

		float stretch_factor = clamp(dist / 0.45, 0.0, 2.5);
		float exp_thin = exp(-life_t * (1.15 + stretch_factor * 0.45));
		float neck_profile = 1.0 - 0.82 * sin(u_raw * 3.14159265) * clamp(0.35 + life_t * 0.85, 0.0, 1.0);
		float meniscus_flare = 1.0 + 0.95 * exp(-u_raw * 9.0) + 0.65 * exp(-(1.0 - u_raw) * 9.0) * (1.0 - step(0.001, break_t));

		// Beads-on-a-String (BOAS) Gaussian droplet bulges sliding along the stretching ligament
		float b1_pos = fract(0.28 + seed * 0.37 + life_t * 0.22);
		float b2_pos = fract(0.66 + seed * 0.51 - life_t * 0.18);
		float b3_pos = 0.50 + 0.14 * sin(seed * 9.0 + life_t * 2.5);
		float bead1 = exp(-pow((u_raw - b1_pos) / 0.055, 2.0));
		float bead2 = exp(-pow((u_raw - b2_pos) / 0.048, 2.0));
		float bead3 = exp(-pow((u_raw - b3_pos) / 0.042, 2.0)) * smoothstep(0.15, 0.65, life_t);
		float boas = (bead1 * 0.85 + bead2 * 0.72 + bead3 * 0.65) * smoothstep(0.08, 0.45, life_t);

		float snap_tip = step(0.001, break_t) * exp(-pow((u_raw - 1.0) / 0.12, 2.0)) * 1.65;

		float r = base_r * max(0.12, exp_thin * neck_profile * meniscus_flare + (boas * 0.58 + snap_tip) * max(0.35, exp_thin));
		r *= (1.0 - smoothstep(0.82, 1.0, life_t));

		vec2 circle = normalize(VERTEX.xz + vec2(0.0001, 0.0));
		vec3 radial_dir = frame_x * circle.x + frame_z * circle.y;

		VERTEX = spine + radial_dir * r;
		NORMAL = normalize(radial_dir);

		v_u = u_raw;
		v_bead = clamp(boas + snap_tip * 0.5, 0.0, 1.0);
		v_seed = seed;
		v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	if (v_active < 0.5) {
		discard;
	}
	vec3 n = FRONT_FACING ? normalize(NORMAL) : -normalize(NORMAL);
	NORMAL = n;
	float ndotv = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.8);

	// Pitch-black glossy crude oil / polymer dielectric PBR
	ALBEDO = vec3(0.004, 0.005, 0.007);
	METALLIC = 0.02;
	SPECULAR = 0.76;
	ROUGHNESS = mix(0.16, 0.05, v_bead);
	CLEARCOAT = 0.96;
	CLEARCOAT_ROUGHNESS = mix(0.05, 0.025, v_bead);

	float film_nm = 290.0 + 95.0 * sin(v_u * 8.0 + v_seed * 6.283 + TIME * 0.6);
	vec3 irid = eval_subtle_oil_iridescence(ndotv, film_nm, iridescence_strength);
	vec3 rim_sheen = vec3(0.16, 0.18, 0.22) * fresnel * 0.045 * clamp(flicker_intensity, 0.25, 1.35);
	EMISSION = (irid * 0.35 + rim_sheen);
}
