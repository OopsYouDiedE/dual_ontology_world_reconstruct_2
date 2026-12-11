shader_type canvas_item;

// 2D Viscous Shallow-Water / Damped Wave Equation Ping-Pong Solver
// Encodes current height in R and previous height in G as (0.5 + h * 0.5)
// so both RGBA16F (HDR2D) and fallback RGBA8 preserve negative/positive waves cleanly.

uniform sampler2D prev_state : filter_linear, repeat_disable;
uniform float wave_speed_sq : hint_range(0.01, 0.24) = 0.095;
uniform float viscosity_damping : hint_range(0.85, 0.995) = 0.958;
uniform float surface_tension_blur : hint_range(0.0, 0.25) = 0.085;
uniform int impulse_count = 0;
uniform vec4 impulses[16]; // xy = uv (0..1), z = radius_uv, w = strength (-1..1)

void fragment() {
	vec2 texel = 1.0 / vec2(textureSize(prev_state, 0));
	vec4 center = texture(prev_state, UV);
	float h_curr = (center.r - 0.5) * 2.0;
	float h_prev = (center.g - 0.5) * 2.0;

	float h_l = (texture(prev_state, UV - vec2(texel.x, 0.0)).r - 0.5) * 2.0;
	float h_r = (texture(prev_state, UV + vec2(texel.x, 0.0)).r - 0.5) * 2.0;
	float h_d = (texture(prev_state, UV - vec2(0.0, texel.y)).r - 0.5) * 2.0;
	float h_u = (texture(prev_state, UV + vec2(0.0, texel.y)).r - 0.5) * 2.0;

	float h_dl = (texture(prev_state, UV + vec2(-texel.x, -texel.y)).r - 0.5) * 2.0;
	float h_dr = (texture(prev_state, UV + vec2(texel.x, -texel.y)).r - 0.5) * 2.0;
	float h_ul = (texture(prev_state, UV + vec2(-texel.x, texel.y)).r - 0.5) * 2.0;
	float h_ur = (texture(prev_state, UV + vec2(texel.x, texel.y)).r - 0.5) * 2.0;

	float laplacian = (h_l + h_r + h_d + h_u) - 4.0 * h_curr;
	float h_next = (2.0 * h_curr - h_prev + wave_speed_sq * laplacian) * viscosity_damping;

	// High-molecular polymer surface tension smoothing (eliminates jagged water noise)
	float avg_nb = (h_l + h_r + h_d + h_u) * 0.17 + (h_dl + h_dr + h_ul + h_ur) * 0.08;
	h_next = mix(h_next, avg_nb * viscosity_damping, surface_tension_blur);

	// Soft absorbing boundary along the edges of the simulation window
	vec2 edge_d = min(UV, 1.0 - UV);
	float border_damp = smoothstep(0.0, 0.06, min(edge_d.x, edge_d.y));
	h_next *= mix(0.82, 1.0, border_damp);

	// Inject footstep / raindrop / Worthington jet impulses
	int count = clamp(impulse_count, 0, 16);
	for (int i = 0; i < count; i++) {
		vec4 imp = impulses[i];
		float r = max(imp.z, 0.002);
		float d = length(UV - imp.xy);
		if (d < r * 2.2) {
			float norm_d = d / r;
			// Smooth Mexican-hat / crater-ring impulse for viscous fluid impact
			float core = exp(-norm_d * norm_d * 2.4);
			float ring = exp(-pow(norm_d - 1.15, 2.0) * 3.5) * 0.38;
			h_next += imp.w * (core - ring);
		}
	}

	h_next = clamp(h_next, -1.0, 1.0);
	COLOR = vec4(h_next * 0.5 + 0.5, h_curr * 0.5 + 0.5, 0.5, 1.0);
}
