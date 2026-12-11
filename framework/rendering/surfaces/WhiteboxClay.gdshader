shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Blender Eevee-aligned matte clay / whitebox surface shader for Godot Forward+ & gl_compatibility.
// Features standard 1m architectural ruler grid (+ subtle 0.5m sub-grid), neutral studio hemisphere
// bounce, analytic wall-floor contact AO, gentle grazing fresnel, and unified baked-flow 0->1
// dry-to-wet black tar transition (100% dry & blotch-free when tar_flow_progress <= 0.001).

global uniform float tar_rain_intensity;
global uniform float tar_flow_progress;
global uniform float tar_edge_softness;
global uniform vec3 tar_flow_bounds_min;
global uniform vec3 tar_flow_bounds_max;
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

// Unified baked arrival-time / flow map (linear data, NEVER : source_color)
uniform sampler2D flow_arrival_map : filter_linear, repeat_disable;
uniform bool use_flow_arrival_map = false;
uniform float flow_climb_delay : hint_range(0.0, 0.5) = 0.08;
uniform float flow_floor_y = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float grid_line_2d(vec2 coord, float line_width) {
	vec2 deriv = max(fwidth(coord), vec2(0.0001));
	vec2 grid = abs(fract(coord - 0.5) - 0.5) / deriv;
	float line = min(grid.x, grid.y);
	return 1.0 - clamp((line - line_width) * 1.0, 0.0, 1.0);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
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

	// Compute arrival-time and screen-space gradient unconditionally outside any non-uniform branch
	vec2 bounds_span = max(tar_flow_bounds_max.xz - tar_flow_bounds_min.xz, vec2(0.001));
	vec2 flow_uv = clamp((world_pos.xz - tar_flow_bounds_min.xz) / bounds_span, vec2(0.0), vec2(1.0));
	vec2 edge_dist = abs(flow_uv * 2.0 - 1.0);
	float fallback_arrival = clamp(1.0 - max(edge_dist.x, edge_dist.y), 0.0, 1.0);
	float arrival_t = use_flow_arrival_map ? texture(flow_arrival_map, flow_uv).r : fallback_arrival;
	float effective_arrival = arrival_t + max(world_pos.y - flow_floor_y, 0.0) * flow_climb_delay;
	float grad = length(vec2(dFdx(effective_arrival), dFdy(effective_arrival)));

	vec3 final_albedo = base;
	float final_roughness = clay_roughness;
	float final_specular = clay_specular;
	float final_clearcoat = 0.0;
	float final_clearcoat_rough = 0.12;
	vec3 final_emission = base * fresnel;

	bool inside_shelter = all(greaterThanEqual(world_pos, tar_exclusion_min)) && all(lessThanEqual(world_pos, tar_exclusion_max));
	if (tar_flow_progress > 0.001 && !inside_shelter) {
		float aa = max(max(tar_edge_softness, 0.004), grad * 1.5);
		float sweep_p = mix(-aa, 1.0 + aa, clamp(tar_flow_progress, 0.0, 1.0));
		float wet = 1.0 - smoothstep(sweep_p - aa, sweep_p + aa, effective_arrival);
		if (wet > 0.001) {
			float rain_boost = 0.85 + 0.15 * clamp(tar_rain_intensity, 0.0, 1.0);
			float damp = clamp(wet * rain_boost, 0.0, 1.0);
			float tar_film = smoothstep(0.35, 0.92, wet);
			vec3 wet_clay = mix(base, base * 0.34, damp);
			vec3 tar_albedo = vec3(0.012, 0.013, 0.018);
			final_albedo = mix(wet_clay, tar_albedo, tar_film * 0.92);
			final_roughness = mix(mix(clay_roughness, 0.22, damp), 0.06, tar_film);
			final_specular = mix(mix(clay_specular, 0.50, damp), 0.72, tar_film);
			final_clearcoat = clamp(damp * 0.35 + tar_film * 0.90, 0.0, 0.90);
			final_clearcoat_rough = mix(0.18, 0.06, tar_film);
			final_emission *= (1.0 - tar_film * 0.85);
		}
	}

	ALBEDO = final_albedo;
	ROUGHNESS = final_roughness;
	SPECULAR = final_specular;
	METALLIC = 0.0;
	CLEARCOAT = final_clearcoat;
	CLEARCOAT_ROUGHNESS = final_clearcoat_rough;
	EMISSION = final_emission;
}
