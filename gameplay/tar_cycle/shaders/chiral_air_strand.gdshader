shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Physically-grounded slender, supple tar air filaments (for late-stage 1-3 blackout & far 1-2 abyss mist):
// - Strict physical diameter cap (<= 0.018m; never thick like iron pipes or hard rectangles)
// - Y-axis cylindrical billboard with organic multi-harmonic S-curve sway & delicate micro-beads
// - Strict camera proximity transparent fadeout (< 1.5m fully faded out)
// - Strict shelter interior & doorway exclusion volume fadeout
// - Deep charcoal-black bitumen core with faint cool-silver / crimson rim reflection

global uniform float tar_progress;
global uniform float tar_seep_strength;
global uniform float tar_false_calm;
global uniform vec3 tar_exclusion_min;
global uniform vec3 tar_exclusion_max;

uniform float min_pixel_width : hint_range(0.5, 2.0) = 1.05;
uniform float strand_opacity : hint_range(0.0, 1.0) = 0.86;
uniform float visibility_scale : hint_range(0.0, 1.0) = 1.0;
uniform float rim_emission_strength : hint_range(0.0, 0.6) = 0.18;
uniform float bead_bulge_scale : hint_range(0.0, 1.2) = 0.42;
uniform float cam_fade_near : hint_range(0.5, 3.0) = 1.50;
uniform float cam_fade_far : hint_range(1.6, 5.0) = 2.60;
uniform float shelter_margin : hint_range(0.0, 2.0) = 0.72;
uniform vec3 cold_silver_tint : source_color = vec3(0.46, 0.56, 0.66);
uniform vec3 crimson_rim_tint : source_color = vec3(0.52, 0.12, 0.14);
uniform float crimson_mix : hint_range(0.0, 1.0) = 0.32;

varying vec3 v_world_pos;
varying float v_bead;
varying float v_v;
varying float v_phase;
varying float v_cam_dist;

void vertex() {
	// Per-instance parameters packed in MultiMesh INSTANCE_CUSTOM:
	// x = phase, y = height_m, z = base_width_m (strictly clamped <= 0.018m), w = sway_amp
	float phase = INSTANCE_CUSTOM.x;
	float height_m = (INSTANCE_CUSTOM.y > 0.05) ? INSTANCE_CUSTOM.y : 3.8;
	float base_width_m = clamp((INSTANCE_CUSTOM.z > 0.001) ? INSTANCE_CUSTOM.z : 0.012, 0.004, 0.018);
	float sway_amp = (INSTANCE_CUSTOM.w > 0.0001) ? INSTANCE_CUSTOM.w : 0.16;

	float v = clamp(VERTEX.y, 0.0, 1.0);
	float side = VERTEX.x * 2.0; // mesh X in [-0.5, 0.5] -> side in [-1.0, 1.0]

	vec3 base_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float calm_mul = mix(1.0, 0.12, clamp(tar_false_calm, 0.0, 1.0));
	float t = TIME * calm_mul;

	// Supple, slow, multi-harmonic S-curve drift (anchored gently at ends)
	float sway_env = sin(v * 3.14159265);
	float sx = sin(v * 3.8 + t * 0.52 + phase) * 0.60
		+ sin(v * 1.9 - t * 0.31 + phase * 1.63) * 0.28
		+ sin(v * 6.4 + t * 0.85 + phase * 2.11) * 0.12;
	float sz = cos(v * 3.3 - t * 0.46 + phase * 1.27) * 0.60
		+ cos(v * 1.6 + t * 0.28 + phase * 0.79) * 0.28
		+ cos(v * 5.9 - t * 0.74 + phase * 1.83) * 0.12;
	vec3 spine_world = base_world + vec3(sx * sway_amp * sway_env, v * height_m, sz * sway_amp * sway_env);

	// Y-axis cylindrical billboard basis toward camera
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 to_cam = cam_pos - spine_world;
	float dist = max(length(to_cam), 0.25);
	vec3 horiz = vec3(to_cam.x, 0.0, to_cam.z);
	float hlen = length(horiz);
	vec3 view_xz = (hlen > 0.0001) ? (horiz / hlen) : vec3(0.0, 0.0, 1.0);
	vec3 right_xz = normalize(cross(vec3(0.0, 1.0, 0.0), view_xz));

	// Delicate screen-space anti-aliasing floor so far filaments remain gossamer-thin
	float proj_y = max(abs(PROJECTION_MATRIX[1][1]), 0.45);
	float vp_h = max(VIEWPORT_SIZE.y, 720.0);
	float one_px_world = (2.0 * dist) / (proj_y * vp_h);
	float min_half_w = min(one_px_world * min_pixel_width * 0.5, 0.012);

	// Delicate viscous droplets slowly creeping along the filament
	float b1_u = fract(v * 1.45 - t * 0.075 + phase * 0.19);
	float bead1 = exp(-pow((b1_u - 0.5) * 11.0, 2.0));
	float b2_u = fract(v * 2.60 + t * 0.052 + phase * 0.47);
	float bead2 = exp(-pow((b2_u - 0.5) * 13.0, 2.0));
	float bead = clamp(bead1 * 0.75 + bead2 * 0.45, 0.0, 1.0);

	float tip_taper = smoothstep(0.0, 0.12, v) * smoothstep(1.0, 0.85, v);
	float phys_half_w = base_width_m * 0.5 * (1.0 + bead * bead_bulge_scale) * (0.45 + 0.55 * tip_taper);
	float half_w = min(max(phys_half_w, min_half_w), 0.009 * (1.0 + bead * 0.35));

	vec3 final_world = spine_world + right_xz * (side * half_w);
	vec3 cyl_normal_world = normalize(view_xz * 0.72 + right_xz * (side * 0.69));

	VERTEX = (inverse(MODEL_MATRIX) * vec4(final_world, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(cyl_normal_world, 0.0)).xyz);

	v_world_pos = final_world;
	v_bead = bead;
	v_v = v;
	v_phase = phase;
	v_cam_dist = length(cam_pos - final_world);
}

void fragment() {
	if (visibility_scale <= 0.002) {
		discard;
	}

	// Strict Camera Proximity Fade (< 1.5m fully transparent / discarded)
	float cam_fade = smoothstep(cam_fade_near, cam_fade_far, v_cam_dist);
	if (cam_fade <= 0.002) {
		discard;
	}

	// Strict Shelter Interior & Doorway Exclusion Box
	vec3 pad_min = tar_exclusion_min - vec3(shelter_margin, 0.0, shelter_margin);
	vec3 pad_max = tar_exclusion_max + vec3(shelter_margin, 0.0, shelter_margin);
	vec3 d_box = max(max(pad_min - v_world_pos, v_world_pos - pad_max), vec3(0.0));
	float shelter_dist = length(d_box);
	float shelter_fade = smoothstep(0.0, 0.85, shelter_dist);
	if (shelter_fade <= 0.002) {
		discard;
	}

	// Soft cylindrical radial alpha falloff (silky filament, never hard rectangle)
	float u_radial = abs(UV.x * 2.0 - 1.0);
	float edge_alpha = 1.0 - smoothstep(0.32, 1.0, u_radial);
	float tip_fade = smoothstep(0.0, 0.12, v_v) * smoothstep(1.0, 0.84, v_v);

	// Deep charcoal bitumen core + faint cool-silver / crimson rim reflection
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel_rim = pow(1.0 - ndotv, 2.4);
	float rim = max(pow(clamp(u_radial, 0.0, 1.0), 2.1), fresnel_rim * 0.80);
	float pulse = 0.88 + 0.12 * sin(TIME * 1.1 + v_phase + v_v * 5.0);

	ALBEDO = vec3(0.008, 0.009, 0.012);
	ROUGHNESS = mix(0.04, 0.08, rim);
	METALLIC = 0.02;
	SPECULAR = 0.72;
	CLEARCOAT = 0.90;
	CLEARCOAT_ROUGHNESS = 0.06;

	vec3 rim_col = mix(cold_silver_tint, crimson_rim_tint, crimson_mix + 0.15 * sin(v_phase + v_v * 4.0));
	float bead_sheen = v_bead * (0.22 + 0.35 * rim);
	EMISSION = rim_col * (rim * rim_emission_strength + bead_sheen * 0.14) * pulse;
	ALPHA = clamp(edge_alpha * tip_fade * shelter_fade * cam_fade * strand_opacity * visibility_scale, 0.0, 1.0);
}
