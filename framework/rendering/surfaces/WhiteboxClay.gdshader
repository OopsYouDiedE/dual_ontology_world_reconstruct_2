shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Blender Eevee-aligned matte clay / whitebox surface shader for Godot Forward+ & gl_compatibility.
// Features standard 1m architectural ruler grid (+ subtle 0.5m sub-grid), neutral studio hemisphere
// bounce, analytic wall-floor contact AO, and gentle grazing fresnel.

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

float grid_line_2d(vec2 coord, vec2 raw_deriv, float line_width) {
	vec2 deriv = max(raw_deriv, vec2(0.0001));
	vec2 grid = abs(fract(coord - 0.5) - 0.5) / deriv;
	float line = min(grid.x, grid.y);
	return 1.0 - clamp((line - line_width) * 1.0, 0.0, 1.0);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	vec3 wn_raw = MODEL_NORMAL_MATRIX * NORMAL;
	world_normal = length(wn_raw) > 1e-4 ? normalize(wn_raw) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float nlen = length(world_normal);
	vec3 n_w = nlen > 1e-4 ? world_normal / nlen : vec3(0.0, 1.0, 0.0);
	vec3 base = albedo_color.rgb;
	vec3 wp_fw = fwidth(world_pos) / max(grid_scale, 0.0001);
	vec3 n_v = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_v = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndotv_raw = dot(n_v, v_v);

	// Anti-aliased world-space triplanar 1m ruler grid (+ optional 0.5m sub-grid)
	if (grid_strength > 0.001 || subgrid_strength > 0.001) {
		vec3 abs_n = abs(n_w);
		vec2 uv_m;
		vec2 uv_fw;
		if (abs_n.y >= abs_n.x && abs_n.y >= abs_n.z) {
			uv_m = world_pos.xz / grid_scale;
			uv_fw = wp_fw.xz;
		} else if (abs_n.x >= abs_n.z) {
			uv_m = world_pos.zy / grid_scale;
			uv_fw = wp_fw.zy;
		} else {
			uv_m = world_pos.xy / grid_scale;
			uv_fw = wp_fw.xy;
		}
		float view_fade = clamp(abs(ndotv_raw) * 1.5, 0.22, 1.0);
		float major = grid_line_2d(uv_m, uv_fw, 0.65) * grid_strength;
		float minor = (subgrid_strength > 0.001) ? (grid_line_2d(uv_m * 2.0, uv_fw * 2.0, 0.15) * subgrid_strength) : 0.0;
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
	float ndotv = clamp(ndotv_raw, 0.0, 1.0);
	float f1 = 1.0 - ndotv;
	float fresnel = f1 * f1 * f1 * fresnel_strength;

	ALBEDO = base;
	ROUGHNESS = clay_roughness;
	SPECULAR = clay_specular;
	METALLIC = 0.0;
	CLEARCOAT = 0.0;
	CLEARCOAT_ROUGHNESS = 0.12;
	EMISSION = base * fresnel;
}
