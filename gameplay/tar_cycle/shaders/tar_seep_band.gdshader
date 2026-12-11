shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Physically-based High-Viscosity Bitumen / Tar organic seepage & oil-stain patch shader:
// - Amorphous domain-warped fBm radial mask (eliminates rectangular strip silhouettes)
// - Meniscus / Wet Edge Darkening ring transitioning into thick glossy charcoal-black bitumen
// - Multi-layer low-frequency creeping viscous normal-map ripples (transformed to view space)
// - Dielectric crude-oil PBR: ALBEDO ~(0.008, 0.009, 0.012), ROUGHNESS 0.04-0.08,
//   CLEARCOAT 0.90, CLEARCOAT_ROUGHNESS 0.06, SPECULAR 0.72 (zero blue-white water glow)
// - Hard shelter exclusion AABB clip

global uniform float tar_progress;
global uniform float tar_seep_strength;
global uniform float tar_false_calm;
global uniform vec3 tar_exclusion_min;
global uniform vec3 tar_exclusion_max;

uniform float band_opacity : hint_range(0.0, 1.0) = 0.96;
uniform float rim_strength : hint_range(0.0, 0.25) = 0.02;
uniform float creep_speed : hint_range(0.0, 0.4) = 0.055;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.34;
uniform float meniscus_strength : hint_range(0.0, 1.0) = 0.52;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float tar_fbm(vec2 p, float t) {
	float v = 0.0;
	v += 0.55 * vnoise(p * 1.0 + vec2(t * 0.24, -t * 0.17));
	v += 0.30 * vnoise(p * 2.15 + vec2(-t * 0.19, t * 0.27) + vec2(11.3, 7.1));
	v += 0.15 * vnoise(p * 4.30 + vec2(t * 0.13, t * 0.11) + vec2(3.7, 19.4));
	return v;
}

float viscous_height(vec2 xz, float t) {
	vec2 warp = vec2(
		vnoise(xz * 0.95 + vec2(t * 0.18, -t * 0.12)),
		vnoise(xz * 0.95 + vec2(-t * 0.14, t * 0.20) + vec2(17.2, 9.8))
	) - 0.5;
	return tar_fbm(xz * 1.45 + warp * 0.55, t);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Strict shelter exclusion AABB hard clip
	if (all(greaterThanEqual(v_world_pos, tar_exclusion_min)) && all(lessThanEqual(v_world_pos, tar_exclusion_max))) {
		discard;
	}

	float calm_f = clamp(tar_false_calm, 0.0, 1.0);
	float t = TIME * mix(creep_speed, creep_speed * 0.12, calm_f);

	// Domain-warped organic radial distance field (zero rectangular edges)
	vec2 p = UV * 2.0 - 1.0;
	float h_center = viscous_height(v_world_pos.xz, t);
	vec2 lobe_warp = vec2(
		vnoise(v_world_pos.xz * 1.15 + vec2(t * 0.12, 4.3)) - 0.5,
		vnoise(v_world_pos.xz * 1.15 + vec2(9.1, -t * 0.10)) - 0.5
	);
	vec2 warped_p = p + lobe_warp * 0.42;
	float radial_d = length(warped_p);
	float organic_d = radial_d + (h_center - 0.5) * 0.46;

	// Outer capillary wet-edge darkening halo + inner thick bitumen pool body
	float wet_edge_mask = 1.0 - smoothstep(0.62, 0.96, organic_d);
	if (wet_edge_mask <= 0.01) {
		discard;
	}
	float tar_body_mask = 1.0 - smoothstep(0.40, 0.68, organic_d);

	// Slow-creeping viscous normal map via central finite differences + meniscus bevel
	float eps = 0.055;
	float hx = viscous_height(v_world_pos.xz + vec2(eps, 0.0), t) - viscous_height(v_world_pos.xz - vec2(eps, 0.0), t);
	float hz = viscous_height(v_world_pos.xz + vec2(0.0, eps), t) - viscous_height(v_world_pos.xz - vec2(0.0, eps), t);

	// Meniscus rim: thick surface-tension bead curving down at the bitumen pool edge
	float meniscus_band = smoothstep(0.05, 0.48, tar_body_mask) * (1.0 - smoothstep(0.52, 0.96, tar_body_mask));
	vec2 radial_dir = (radial_d > 0.001) ? (warped_p / radial_d) : vec2(0.0);
	vec3 world_bump = vec3(
		-hx * normal_strength * 3.2 + radial_dir.x * meniscus_band * meniscus_strength * 0.45,
		0.0,
		-hz * normal_strength * 3.2 + radial_dir.y * meniscus_band * meniscus_strength * 0.45
	);
	vec3 view_bump = (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz;
	NORMAL = normalize(NORMAL + view_bump);

	float n_fine = vnoise(v_world_pos.xz * 4.8 - vec2(t * 0.22, -t * 0.16));

	// Wet edge darkening (damp capillary stain) -> Deep pitch charcoal bitumen core
	vec3 damp_edge_col = vec3(0.022, 0.021, 0.024);
	vec3 bitumen_col = vec3(0.008, 0.009, 0.012);
	ALBEDO = mix(damp_edge_col, bitumen_col, tar_body_mask);

	ROUGHNESS = mix(0.18, mix(0.04, 0.08, n_fine), tar_body_mask);
	METALLIC = 0.02;
	SPECULAR = mix(0.45, 0.72, tar_body_mask);
	CLEARCOAT = mix(0.35, 0.90, tar_body_mask);
	CLEARCOAT_ROUGHNESS = mix(0.16, 0.06, tar_body_mask);

	// Subtle physical grazing meniscus lift (no cyan/blue water glow)
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);
	EMISSION = vec3(0.14, 0.13, 0.15) * rim_strength * fresnel * tar_body_mask;

	// Meniscus darkening rim has semi-transparent capillary absorption; core is dense opaque bitumen
	float alpha_field = mix(wet_edge_mask * 0.56, 1.0, tar_body_mask);
	ALPHA = clamp(alpha_field * band_opacity, 0.0, 1.0);
}
