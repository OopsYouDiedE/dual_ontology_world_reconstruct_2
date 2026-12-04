shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// ============================================================================
// Backrooms Level 37.1 — Sanguine Interactive Water & Kelvin V-Wake Shader
// Single-pass analytical + 32-slot GPU ring-buffer wake shader.
// Designed for < 1ms real-time rendering on Godot 4.7.2 gl_compatibility & Forward+.
// ============================================================================

const int MAX_WAKES = 32;

// Ring buffer slot layout:
// wake_points[i] = vec4(world_x, world_z, birth_time, strength)
// wake_dirs[i]   = vec4(dir_x, dir_z, speed, radius)
uniform vec4 wake_points[32];
uniform vec4 wake_dirs[32];
uniform float current_time = 0.0;

// Optical & material tuning (viscous near-black #100204 base + crisp wet crimson crest highlights)
uniform vec3 deep_color : source_color = vec3(0.0627, 0.0078, 0.0157); // #100204
uniform vec3 shallow_vein_color : source_color = vec3(0.30, 0.022, 0.030);
uniform vec3 fresnel_crimson : source_color = vec3(0.46, 0.048, 0.060);
uniform vec3 pale_entry_color : source_color = vec3(0.11, 0.16, 0.19);
uniform float water_alpha : hint_range(0.5, 1.0) = 0.94;

// Transition Hall gradient mode (0.0 = pure sanguine reservoir, 1.0 = Z transition from pale entry to crimson)
uniform float transition_mode : hint_range(0.0, 1.0) = 0.0;
uniform float transition_z_south = 6.85;
uniform float transition_z_north = -6.85;

// Wave physics & surface optics
uniform float ambient_wave_amp : hint_range(0.0, 0.05) = 0.010;
uniform float wake_wave_amp : hint_range(0.0, 0.15) = 0.058;
uniform float vertex_disp_scale : hint_range(0.0, 0.08) = 0.036;
uniform float normal_strength : hint_range(0.5, 6.0) = 2.95;
uniform float roughness_base : hint_range(0.02, 0.35) = 0.048;
uniform float specular_base : hint_range(0.0, 1.0) = 0.98;

varying vec3 v_world_pos;

// Evaluate combined viscous ambient swell + 32-slot directional Kelvin V-wake & ripples
float eval_water_height(vec2 wp, float t) {
	// 1. Slow, heavy viscous ambient micro-swell
	float s1 = sin(wp.x * 1.40 + wp.y * 0.88 + t * 0.55);
	float s2 = cos(wp.x * 1.02 - wp.y * 1.56 - t * 0.44);
	float s3 = sin((wp.x - wp.y) * 2.35 + t * 0.34) * 0.40;
	float h_amb = (s1 * 0.45 + s2 * 0.38 + s3 * 0.22) * ambient_wave_amp;

	// 2. 32-slot GPU ring-buffer physical wakes & directional Kelvin V-wakes
	float h_wake = 0.0;
	for (int i = 0; i < MAX_WAKES; i++) {
		vec4 p = wake_points[i];
		float strength = p.w;
		if (strength <= 0.001) {
			continue;
		}
		float age = t - p.z;
		if (age < 0.0 || age > 6.8) {
			continue;
		}

		vec2 rel = wp - p.xy;
		float dist2 = dot(rel, rel);
		// Fast spatial cutoff (7.0m radius) keeps GPU cost well below 1ms
		if (dist2 > 49.0) {
			continue;
		}

		vec4 d = wake_dirs[i];
		float speed = d.z;
		float radius = max(d.w, 0.18);
		float dist = sqrt(dist2) + 0.0001;

		// A. Crisp damped concentric ripples expanding outward from the impulse point
		float front = radius * 0.48 + age * 1.25;
		float spread = 0.36 + age * 0.18;
		float ring_env = exp(-pow((dist - front) / spread, 2.0)) * exp(-age * 0.72);
		float ripple = sin(dist * 14.5 - age * 8.2) * ring_env * 0.44;

		float local_h = ripple;

		// B. Directional Backward Kelvin V-Wake (~19.5 deg half-angle, tan(19.47 deg) ~= 0.3535)
		if (speed > 0.1) {
			vec2 dir_raw = d.xy;
			float dir_len = length(dir_raw);
			vec2 fwd = (dir_len > 0.001) ? (dir_raw / dir_len) : vec2(0.0, -1.0);
			vec2 right = vec2(-fwd.y, fwd.x);

			// Project fragment displacement onto backward wake axis (-fwd) and lateral wing axis
			float behind = dot(rel, -fwd);
			float side = abs(dot(rel, right));
			float speed_gain = clamp(speed * 0.56, 0.28, 1.32);

			// Backward V-wake arms strictly behind the moving body (behind > 0)
			if (behind > -0.10 && behind < 6.0) {
				float arm_side = max(behind, 0.0) * 0.3535 + radius * 0.34;
				float arm_delta = side - arm_side;
				float arm_width2 = 0.065 + max(behind, 0.0) * 0.042;
				float arm_env = exp(-(arm_delta * arm_delta) / arm_width2)
					* smoothstep(-0.06, 0.16, behind)
					* exp(-max(behind, 0.0) * 0.34)
					* exp(-age * 0.58);

				// Divergent Kelvin V-arm ripples (sharp feathery wavelets along ~19.5 deg boundary)
				float divergent = sin(arm_delta * 18.5 - behind * 5.0 + age * 4.5) * arm_env * 1.05;

				// Curved transverse wake crests trailing inside the V-wedge
				float inside_v = smoothstep(arm_side + 0.20, max(arm_side * 0.20, 0.04), side);
				float trans_env = inside_v
					* smoothstep(0.03, 0.26, behind)
					* exp(-max(behind, 0.0) * 0.42)
					* exp(-age * 0.65);
				float transverse = sin(behind * 11.8 - age * 5.4) * trans_env * 0.44;

				local_h += (divergent + transverse) * speed_gain;
			}

			// Compact forward bow push-wave immediately ahead of moving body
			if (behind < 0.18 && behind > -1.10) {
				float ahead = -behind;
				float bow_r = length(vec2(ahead - radius * 0.52, side * 0.88));
				float bow_env = exp(-bow_r * 4.5)
					* smoothstep(0.15, -0.04, behind)
					* exp(-age * 1.40);
				float bow_wave = cos(clamp(bow_r * 10.0, 0.0, 3.14159)) * bow_env * 0.60 * speed_gain;
				local_h += bow_wave;
			}
		}

		h_wake += local_h * strength * wake_wave_amp;
	}

	// Soft nonlinear compression keeps overlapping wave peaks crisp without flat blobs
	float h_wake_soft = h_wake / (1.0 + abs(h_wake) * 3.2);
	return h_amb + h_wake_soft;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = eval_water_height(wp.xz, current_time);
	VERTEX.y += clamp(h, -0.10, 0.10) * (vertex_disp_scale / max(wake_wave_amp, 0.01));
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;

	// Central finite-difference gradient of the exact analytical wave height field
	const float EPS = 0.028;
	float h_c = eval_water_height(wp, current_time);
	float h_px = eval_water_height(wp + vec2(EPS, 0.0), current_time);
	float h_mx = eval_water_height(wp - vec2(EPS, 0.0), current_time);
	float h_pz = eval_water_height(wp + vec2(0.0, EPS), current_time);
	float h_mz = eval_water_height(wp - vec2(0.0, EPS), current_time);

	float dh_dx = (h_px - h_mx) / (2.0 * EPS);
	float dh_dz = (h_pz - h_mz) / (2.0 * EPS);

	// Analytical surface normal in world space -> view space
	vec2 grad = vec2(dh_dx, dh_dz) * normal_strength;
	float grad_len = length(grad);
	if (grad_len > 1.65) {
		grad = grad * (1.65 / grad_len);
	}
	vec3 n_world = normalize(vec3(-grad.x, 1.0, -grad.y));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	NORMAL = n_view;

	// Physical wave slope & narrow specular crest highlight
	float slope = length(vec2(dh_dx, dh_dz));
	float slope_mask = smoothstep(0.04, 0.55, slope);
	float crest_pos = smoothstep(0.004, 0.045, h_c);
	float razor_ridge = pow(clamp(slope_mask * 0.72 + crest_pos * 0.45, 0.0, 1.0), 1.65);

	// Grazing-angle Fresnel reflectance
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);

	// Physical directional wet specular sheen on tilted wake facets (catches overhead dim skylight + crimson sprout bounce)
	vec3 view_dir_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 half_crimson = normalize(view_dir_world + normalize(vec3(-0.35, 0.72, 0.55)));
	vec3 half_sky = normalize(view_dir_world + normalize(vec3(0.28, 0.88, -0.35)));
	float spec_crimson = pow(max(dot(n_world, half_crimson), 0.0), 16.0) * slope_mask;
	float spec_wet_edge = pow(max(dot(n_world, half_sky), 0.0), 42.0) * (0.12 + slope_mask * 1.15);

	// Optional Transition Hall pale-to-sanguine spatial blend
	float t_sanguine = 1.0;
	if (transition_mode > 0.5) {
		t_sanguine = clamp((transition_z_south - v_world_pos.z) / max(transition_z_south - transition_z_north, 0.01), 0.0, 1.0);
		t_sanguine = smoothstep(0.05, 0.92, t_sanguine);
	}

	vec3 base_deep = mix(pale_entry_color * 0.55, deep_color, t_sanguine);
	vec3 base_vein = mix(pale_entry_color * 1.25, shallow_vein_color, t_sanguine);
	vec3 base_fresnel = mix(pale_entry_color * 1.55, fresnel_crimson, t_sanguine);

	// Viscous near-black #100204 base + crisp dark blood-vein wave ridges + wet Fresnel
	vec3 col = mix(base_deep, base_vein, razor_ridge * 0.68);
	col = mix(col, base_fresnel, fresnel * 0.42);

	ALBEDO = col;
	ROUGHNESS = clamp(roughness_base - razor_ridge * 0.024, 0.022, 0.16);
	METALLIC = clamp(0.16 + fresnel * 0.28 + razor_ridge * 0.10, 0.0, 0.58);
	SPECULAR = specular_base;

	// Deep water stays near-black; tilted wake crests & ripples pull sharp wet crimson + damp silver-red specular highlights
	vec3 ridge_sheen = mix(vec3(0.20, 0.28, 0.32), vec3(0.42, 0.028, 0.040), t_sanguine);
	vec3 wet_glint = mix(vec3(0.32, 0.40, 0.44), vec3(0.68, 0.12, 0.14), t_sanguine);
	vec3 base_glow = mix(vec3(0.016, 0.024, 0.028), vec3(0.020, 0.002, 0.003), t_sanguine);
	EMISSION = base_glow
		+ ridge_sheen * (razor_ridge * 0.34 + spec_crimson * 0.55)
		+ wet_glint * (spec_wet_edge * 0.58)
		+ base_fresnel * (fresnel * 0.18);

	ALPHA = clamp(water_alpha + razor_ridge * 0.04, 0.80, 0.98);
}
