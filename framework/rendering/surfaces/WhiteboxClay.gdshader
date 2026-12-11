shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Blender Eevee-aligned matte clay / whitebox surface shader for Godot Forward+ & gl_compatibility.
// Features standard 1m architectural ruler grid (+ subtle 0.5m sub-grid), neutral studio hemisphere
// bounce, analytic wall-floor contact AO, gentle grazing fresnel, and physically-based high-viscosity
// Black Tar (Bitumen) wall-root seepage with meniscus wet-edge darkening & slow creeping normal ripples
// (hard-clipped to 0 inside shelter AABB).

global uniform float tar_progress;
global uniform float tar_seep_strength;
global uniform float tar_height;
global uniform float tar_false_calm;
global uniform vec3 tar_exclusion_min;
global uniform vec3 tar_exclusion_max;

uniform vec4 albedo_color : source_color = vec4(0.84, 0.83, 0.80, 1.0);
uniform float clay_roughness : hint_range(0.0, 1.0) = 0.88;
uniform float clay_specular : hint_range(0.0, 1.0) = 0.22;

uniform float grid_strength : hint_range(0.0, 0.8) = 0.24;
uniform float subgrid_strength : hint_range(0.0, 0.5) = 0.08;
uniform float grid_scale : hint_range(0.1, 4.0) = 1.0;
uniform vec3 grid_color : source_color = vec3(0.36, 0.40, 0.46);

uniform float hemi_strength : hint_range(0.0, 0.5) = 0.14;
uniform vec3 sky_tint : source_color = vec3(0.95, 0.97, 1.00);
uniform vec3 ground_tint : source_color = vec3(0.70, 0.67, 0.63);

uniform float fresnel_strength : hint_range(0.0, 0.3) = 0.06;
uniform float baseboard_ao_height : hint_range(0.0, 1.5) = 0.38;
uniform float baseboard_ao_strength : hint_range(0.0, 0.5) = 0.16;

varying vec3 world_pos;
varying vec3 world_normal;

float grid_line_2d(vec2 coord, float line_width) {
	vec2 deriv = max(fwidth(coord), vec2(0.0001));
	vec2 grid = abs(fract(coord - 0.5) - 0.5) / deriv;
	float line = min(grid.x, grid.y);
	return 1.0 - clamp((line - line_width) * 1.0, 0.0, 1.0);
}

float tar_hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float tar_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(tar_hash21(i), tar_hash21(i + vec2(1.0, 0.0)), f.x),
		mix(tar_hash21(i + vec2(0.0, 1.0)), tar_hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float tar_fbm(vec2 p, float t) {
	float v = 0.0;
	v += 0.55 * tar_noise(p * 0.52 + vec2(t * 0.14, -t * 0.10));
	v += 0.30 * tar_noise(p * 1.35 + vec2(-t * 0.11, t * 0.15) + vec2(11.7, 6.3));
	v += 0.15 * tar_noise(p * 2.95 + vec2(t * 0.09, t * 0.07) + vec2(4.1, 17.9));
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n_w = normalize(world_normal);
	vec3 base = albedo_color.rgb;

	// Anti-aliased world-space triplanar 1m ruler grid (+ optional 0.5m sub-grid)
	if (grid_strength > 0.001 || subgrid_strength > 0.001) {
		vec3 abs_n = abs(n_w);
		vec2 uv_m;
		if (abs_n.y >= abs_n.x && abs_n.y >= abs_n.z) {
			uv_m = world_pos.xz / grid_scale;
		} else if (abs_n.x >= abs_n.z) {
			uv_m = world_pos.zy / grid_scale;
		} else {
			uv_m = world_pos.xy / grid_scale;
		}
		float view_fade = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))) * 1.5, 0.22, 1.0);
		float major = grid_line_2d(uv_m, 0.65) * grid_strength;
		float minor = (subgrid_strength > 0.001) ? (grid_line_2d(uv_m * 2.0, 0.15) * subgrid_strength) : 0.0;
		float grid_mix = clamp(max(major, minor) * view_fade, 0.0, 0.85);
		base = mix(base, grid_color, grid_mix);
	}

	// Studio hemisphere bounce tint (sky cool top / warm ground bounce)
	float up_factor = clamp(n_w.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hemi = mix(ground_tint, sky_tint, up_factor);
	base *= mix(vec3(1.0), hemi, hemi_strength);

	// Analytic wall-floor contact AO near y = 0 for vertical geometry
	float verticality = 1.0 - abs(n_w.y);
	if (baseboard_ao_strength > 0.001 && baseboard_ao_height > 0.001) {
		float height_mask = 1.0 - smoothstep(0.0, baseboard_ao_height, max(world_pos.y, 0.0));
		float ao = 1.0 - baseboard_ao_strength * verticality * height_mask;
		base *= ao;
	}

	// Gentle grazing fresnel lift for whitebox silhouette legibility
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.0) * fresnel_strength;

	vec3 final_albedo = base;
	float final_roughness = clay_roughness;
	float final_specular = clay_specular;
	float final_metallic = 0.0;
	float final_clearcoat = 0.0;
	float final_clearcoat_rough = 0.12;
	vec3 final_emission = base * fresnel;

	// Global High-Viscosity Black Tar (Bitumen) wall-root & floor seepage (hard-clipped to 0 inside shelter AABB)
	bool inside_shelter = all(greaterThanEqual(world_pos, tar_exclusion_min)) && all(lessThanEqual(world_pos, tar_exclusion_max));
	float seep_s = clamp(tar_seep_strength, 0.0, 1.0);
	if (!inside_shelter && (seep_s > 0.005 || tar_height > -0.02)) {
		float calm_f = clamp(tar_false_calm, 0.0, 1.0);
		float t = TIME * mix(0.09, 0.012, calm_f);

		float n_floor = tar_fbm(world_pos.xz, t);
		float n_wall = tar_fbm(vec2((world_pos.x + world_pos.z) * 1.1, world_pos.y * 1.25), t);
		float n_micro = tar_noise(world_pos.xz * 3.2 - vec2(t * 0.22, -t * 0.16));
		float field = mix(n_floor, n_floor * 0.42 + n_wall * 0.58, verticality);

		// Multi-tier floor-relative height so Y=0m, 1.6m, 3.4m, 4.8m, 6.8m walkways align cleanly
		float local_y = world_pos.y;
		if (world_pos.y >= 6.62) {
			local_y = world_pos.y - 6.80;
		} else if (world_pos.y >= 4.62) {
			local_y = world_pos.y - 4.80;
		} else if (world_pos.y >= 3.22) {
			local_y = world_pos.y - 3.40;
		} else if (world_pos.y >= 1.42) {
			local_y = world_pos.y - 1.60;
		}

		// Confined wall-root & seam band; calibrated so low seep_s produces only sparse traces
		float near_base = smoothstep(0.55, 0.0, max(local_y, 0.0)) * smoothstep(-0.22, -0.01, local_y);
		float near_core_y = smoothstep(0.34, 0.0, max(local_y, 0.0)) * smoothstep(-0.18, -0.01, local_y);
		float seep_gate = smoothstep(0.04, 0.22, seep_s);

		// Meniscus / Wet Edge Darkening mask (slightly wider than thick bitumen core)
		float wet_thresh = mix(0.70, 0.34, seep_s);
		float wet_mask = smoothstep(wet_thresh, wet_thresh + 0.11, field) * near_base * seep_gate;

		// Thick bitumen core mask (recessed inside the wet darkening halo)
		float core_thresh = mix(0.77, 0.43, seep_s);
		float core_mask = smoothstep(core_thresh, core_thresh + 0.09, field) * near_core_y * seep_gate;

		// Rising liquid immersion band (ground tier during 1-3 blackout / endgame surge)
		float edge_wobble = (n_micro * 0.5 + n_wall * 0.5) * 0.08;
		float eff_h = tar_height + edge_wobble * max(seep_s, 0.35);
		float rise_gate = smoothstep(0.005, 0.030, tar_height);
		float rise_wet = smoothstep(eff_h + 0.07, eff_h + 0.01, world_pos.y) * rise_gate;
		float rise_core = smoothstep(eff_h + 0.02, eff_h - 0.015, world_pos.y) * rise_gate;

		float tar_wet = clamp(max(wet_mask, rise_wet), 0.0, 1.0);
		float tar_core = clamp(max(core_mask, rise_core), 0.0, 1.0);

		if (tar_wet > 0.002) {
			// Slow-creeping viscous normal perturbation inside the thick bitumen core
			if (tar_core > 0.02) {
				float eps = 0.065;
				float hx = tar_fbm(world_pos.xz + vec2(eps, 0.0), t) - tar_fbm(world_pos.xz - vec2(eps, 0.0), t);
				float hz = tar_fbm(world_pos.xz + vec2(0.0, eps), t) - tar_fbm(world_pos.xz - vec2(0.0, eps), t);
				vec3 world_bump = vec3(-hx * 1.45, 0.0, -hz * 1.45) * tar_core * (1.0 - verticality * 0.65);
				NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);
			}

			// Wet edge darkening on porous clay -> Ultra-deep charcoal-black bitumen core
			vec3 wet_clay = mix(base, base * 0.38, tar_wet * 0.88);
			vec3 bitumen_albedo = vec3(0.008, 0.009, 0.012);
			final_albedo = mix(wet_clay, bitumen_albedo, tar_core);

			// Physical bitumen PBR: ROUGHNESS 0.04-0.08, CLEARCOAT 0.90, CLEARCOAT_ROUGHNESS 0.06, SPECULAR 0.72
			final_roughness = mix(mix(clay_roughness, 0.24, tar_wet), mix(0.04, 0.08, n_micro), tar_core);
			final_specular = mix(mix(clay_specular, 0.48, tar_wet), 0.72, tar_core);
			final_metallic = mix(0.0, 0.02, tar_core);
			final_clearcoat = clamp(tar_wet * 0.32 + tar_core * 0.90, 0.0, 0.90);
			final_clearcoat_rough = mix(0.18, 0.06, tar_core);

			// Zero blue-white water glow: bitumen absorbs light deeply, only suppressing whitebox clay fresnel
			float tar_fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
			final_emission = mix(final_emission, vec3(0.015, 0.014, 0.016) * tar_fresnel, tar_wet);
		}
	}

	ALBEDO = final_albedo;
	ROUGHNESS = final_roughness;
	SPECULAR = final_specular;
	METALLIC = final_metallic;
	CLEARCOAT = final_clearcoat;
	CLEARCOAT_ROUGHNESS = final_clearcoat_rough;
	EMISSION = final_emission;
}
