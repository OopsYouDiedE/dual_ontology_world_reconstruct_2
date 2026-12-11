shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// 商业级粘稠黑焦油倾泻瀑布 / 破堤泄洪 / 底部拉丝着色器（Godot 4.8 Forward+ v3）
// - 彻底移除横向正弦瓦楞板波纹！改用 5x 纵向拉伸 Domain-Warped 粘稠拉丝噪声
// - 左右边缘采用多层纵向噪波撕裂溶解，彻底打破矩形面片直边
// - 支持重力加速下落前沿 (fall_progress 0..1)，破堤/倾斜瞬间呈不规则液舌下坠而非刚性挡板弹出
// - 底端深入水面以下配合入水气泡环，彻底消除平直底边切口

uniform float flow_intensity : hint_range(0.0, 1.0) = 1.0;
uniform float fall_progress : hint_range(0.0, 1.0) = 1.0;
uniform float streak_thinning : hint_range(0.0, 1.0) = 0.0;
uniform float drop_height : hint_range(0.05, 20.0) = 1.5;
uniform float flow_speed : hint_range(0.0, 8.0) = 2.25;
uniform float sway_amplitude : hint_range(0.0, 0.5) = 0.042;
uniform float bulge_amplitude : hint_range(0.0, 0.25) = 0.028;

uniform float streak_scale_x : hint_range(1.0, 24.0) = 7.8;
uniform float streak_scale_y : hint_range(0.05, 4.0) = 0.34;
uniform float edge_feather : hint_range(0.05, 0.55) = 0.34;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.72;
uniform float rim_strength : hint_range(0.0, 0.4) = 0.085;
uniform float flicker_intensity : hint_range(0.05, 1.5) = 1.0;

const vec3 TAR_ALBEDO = vec3(0.004, 0.005, 0.007);
const mat2 GOLDEN_ROT = mat2(
	vec2(-0.73736888, 0.67549029),
	vec2(-0.67549029, -0.73736888)
);

varying float v_strand_disp;
varying vec2 v_uv;

vec2 hash_grad2(vec2 cell) {
	float h = dot(cell, vec2(127.1, 311.7));
	float angle = fract(sin(h) * 43758.5453123) * 6.28318530718;
	return vec2(cos(angle), sin(angle));
}

float grad_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

	float n00 = dot(hash_grad2(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
	float n10 = dot(hash_grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float n01 = dot(hash_grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float n11 = dot(hash_grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));

	return mix(mix(n00, n10, u.x), mix(n01, n11, u.x), u.y) * 0.5 + 0.5;
}

float fbm4_golden(vec2 p) {
	float sum = 0.0;
	float amp = 0.52;
	float norm = 0.0;
	vec2 q = p;
	for (int i = 0; i < 4; i++) {
		sum += amp * grad_noise2(q);
		norm += amp;
		q = GOLDEN_ROT * (q * 2.03) + vec2(13.7, 29.3);
		amp *= 0.51;
	}
	return sum / norm;
}

float vertical_stringy_tar(vec2 uv, float t) {
	// 5x vertical stretch (high X freq, ultra-low Y freq) -> pure downward polymer strands, zero horizontal ribs!
	float y_stretch = clamp(drop_height * 0.42, 0.45, 2.6);
	vec2 p = vec2(uv.x * streak_scale_x, uv.y * streak_scale_y * y_stretch - t * flow_speed * 0.58);
	vec2 warp = vec2(
		fbm4_golden(vec2(p.x * 0.85 + 3.1, p.y * 0.65 + 7.4)) - 0.5,
		fbm4_golden(vec2(p.x * 0.60 + 9.2, p.y * 0.45 - t * flow_speed * 0.22)) - 0.5
	);
	float coarse = fbm4_golden(p + vec2(warp.x * 1.25, warp.y * 0.35));
	float fine = fbm4_golden(vec2(uv.x * streak_scale_x * 2.35 + warp.x * 0.9, uv.y * streak_scale_y * y_stretch * 1.35 - t * flow_speed * 0.82));
	return coarse * 0.58 + fine * 0.42;
}

void vertex() {
	v_uv = UV;
	float y = clamp(UV.y, 0.0, 1.0);
	float flow = clamp(flow_intensity, 0.0, 1.0);

	// Gravity-accelerated narrowing taper (fluid accelerates and contracts as it falls)
	float gravity_taper = mix(1.0, 0.62, pow(y, 0.75));
	float drain_taper = mix(1.0, 0.45, clamp(streak_thinning, 0.0, 1.0)) * mix(0.45, 1.0, smoothstep(0.0, 0.7, flow));
	VERTEX.x *= gravity_taper * drain_taper;

	// Smooth organic air-drag sway (zero horizontal corrugated sine ribs!)
	float sway_weight = pow(max(y, 0.0001), 1.45);
	float sway_x = (grad_noise2(vec2(UV.x * 1.8, y * 1.1 - TIME * flow_speed * 0.45)) - 0.5) * 2.0;
	float sway_z = (grad_noise2(vec2(UV.x * 2.1 + 7.3, y * 1.3 - TIME * flow_speed * 0.52)) - 0.5) * 2.0;
	VERTEX.x += sway_x * sway_amplitude * sway_weight;
	VERTEX.z += sway_z * sway_amplitude * 0.75 * sway_weight;

	// Vertical rope-like thickness ridges (strictly vertical along UV.x, drifting slowly down)
	float ridge = grad_noise2(vec2(UV.x * 6.5, y * 0.65 - TIME * flow_speed * 0.55)) - 0.5;
	float edge_damp = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	VERTEX += NORMAL * (ridge * bulge_amplitude * sway_weight * edge_damp * flow);
	v_strand_disp = ridge;
}

void fragment() {
	float flow = clamp(flow_intensity, 0.0, 1.0);
	if (flow <= 0.004 || fall_progress <= 0.004) {
		discard;
	}

	float strands = vertical_stringy_tar(v_uv, TIME);
	float micro_strands = fbm4_golden(vec2(v_uv.x * streak_scale_x * 3.2, v_uv.y * 0.42 - TIME * flow_speed * 0.95));

	// 1. Gravity-accelerated falling leading front (uneven dripping tongues, never pops in as a rigid rectangle!)
	float strand_contrast = clamp((strands - 0.5) * 2.5, -1.0, 1.0);
	float micro_contrast = clamp((micro_strands - 0.5) * 2.4, -1.0, 1.0);
	float fall_front = clamp(fall_progress, 0.0, 1.0);
	float fall_y_limit = fall_front * fall_front * 1.24 + strand_contrast * 0.24 + micro_contrast * 0.12;
	float fall_mask = 1.0 - smoothstep(fall_y_limit - 0.08, fall_y_limit, v_uv.y);

	// 2. Deeply shredded left/right edge dissolution (destroys straight rectangular borders into ragged vertical ropes!)
	float dist_center = abs(v_uv.x - 0.5) * 2.0;
	float effective_half_w = mix(0.24, 0.78, smoothstep(0.0, 0.85, flow));
	float edge_tear = strand_contrast * 0.34 + micro_contrast * 0.18;
	float warped_dist = dist_center + edge_tear;
	float side_alpha = 1.0 - smoothstep(
		max(effective_half_w - edge_feather * 0.85, 0.0),
		min(effective_half_w + 0.08, 1.0),
		warped_dist
	);

	// 3. Internal polymer strand breakup (splits outer edges & thinning sheet into discrete opaque black cords)
	float strand_field = clamp(0.5 + strand_contrast * 0.35 + micro_contrast * 0.25, 0.0, 1.0);
	float breakup_drive = clamp(flow * (1.0 - streak_thinning * 0.55), 0.0, 1.0);
	float breakup_thresh = mix(0.76, 0.18, smoothstep(0.0, 0.78, breakup_drive));
	float edge_perforation = smoothstep(0.32, 0.92, dist_center) * 0.34;
	float filament_mask = smoothstep(breakup_thresh + edge_perforation - 0.08, breakup_thresh + edge_perforation + 0.10, strand_field);

	// Crisp opaque viscous tar mask (eliminates grey semi-transparent plastic washout over white walls!)
	float raw_mask = side_alpha * fall_mask * filament_mask * smoothstep(0.0, 0.12, flow);
	if (raw_mask < 0.20) {
		discard;
	}
	float final_alpha = smoothstep(0.20, 0.38, raw_mask);

	// 4. Strong Vertical Viscous Strand Normal Perturbation (dominant horizontal gradient across vertical ropes!)
	vec2 eps = vec2(0.008, 0.024);
	float h_x = vertical_stringy_tar(v_uv + vec2(eps.x, 0.0), TIME);
	float h_y = vertical_stringy_tar(v_uv + vec2(0.0, eps.y), TIME);
	float dx = (h_x - strands) / eps.x;
	float dy = (h_y - strands) / eps.y;

	vec3 n_perturbed = normalize(NORMAL - TANGENT * (dx * normal_strength * 0.22) - BINORMAL * (dy * normal_strength * 0.045));
	if (!FRONT_FACING) {
		n_perturbed = -n_perturbed;
	}
	NORMAL = n_perturbed;

	// 5. Pitch-Black Glossy Crude Oil PBR (deep jet-black body with crisp vertical wet specular ridges, never washed-out grey)
	ALBEDO = vec3(0.002, 0.0025, 0.0035);
	ROUGHNESS = mix(0.12, 0.055, clamp(strand_field + v_strand_disp * 0.35, 0.0, 1.0));
	SPECULAR = 0.68;
	METALLIC = 0.01;
	CLEARCOAT = 0.65;
	CLEARCOAT_ROUGHNESS = 0.065;

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), 4.2);
	vec3 subtle_oil_rim = mix(vec3(0.18, 0.21, 0.26), vec3(0.14, 0.22, 0.21), micro_strands);
	EMISSION = subtle_oil_rim * fresnel * rim_strength * 0.55 * (0.60 + 0.40 * flow) * clamp(flicker_intensity, 0.2, 1.3);

	ALPHA = final_alpha;
}
