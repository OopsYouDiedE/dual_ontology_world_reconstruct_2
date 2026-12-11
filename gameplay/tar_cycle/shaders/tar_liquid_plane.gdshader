shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// 无规律有机高黏度黑焦油（聚合物/原油）流体平面着色器（Godot 4.8 Forward+）：
// - 彻底移除 sin(x)*cos(z) 棋盘格波纹！改用 6 组非对称无理数波长粘稠 Gerstner 涌浪 + 黄金角旋转 4 层 Domain-Warped 梯度 fBm
// - 支持高度图起伏涌出过渡 (emergence_blend, plane_opacity) + Forward+ Reversed-Z 深度淡出边缘油膜与弯月面 (depth_fade_distance)
// - 融合实时 2D 浅水波交互高度场 (ripple_tex) 与程序化粘稠雨点环形涟漪
// - 极黑原油双波瓣 Clearcoat PBR + 极克制掠射角石油薄膜干涉 + 严格庇护所硬裁切（100% 兼容旧版 uniform）

global uniform float tar_progress;
global uniform float tar_seep_strength;
global uniform float tar_false_calm;
global uniform vec3 tar_exclusion_min;
global uniform vec3 tar_exclusion_max;

uniform bool use_global_exclusion = true;
uniform vec3 exclusion_min = vec3(-2.3, -0.5, -2.3);
uniform vec3 exclusion_max = vec3(2.3, 3.6, 2.3);
uniform float wave_amplitude : hint_range(0.0, 0.35) = 0.024;
uniform float ocean_swell_strength : hint_range(0.0, 1.5) = 0.0;
uniform float rim_emission_strength : hint_range(0.0, 0.25) = 0.032;
uniform float iridescence_strength : hint_range(0.0, 0.25) = 0.085;
uniform float flicker_intensity : hint_range(0.05, 1.5) = 1.0;
uniform float cutoff_alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool is_vertical_cutoff = false;
uniform bool use_east_spread = false;
uniform float spread_front_x = -999.0;

// 无缝涌出与深度淡出边缘油膜
uniform float emergence_blend : hint_range(0.0, 1.0) = 1.0;
uniform float plane_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float depth_fade_distance : hint_range(0.02, 0.50) = 0.14;
uniform float rain_ripple_strength : hint_range(0.0, 1.0) = 0.35;

// 实时 2D 粘稠交互高度场
uniform bool use_ripple_sim = false;
uniform sampler2D ripple_tex : filter_linear, repeat_disable;
uniform vec4 ripple_bounds = vec4(0.0, -8.5, 18.0, 0.14);

// Forward+ Reversed-Z 深度缓冲（边缘油膜淡出与接触弯月面）
uniform bool use_depth_meniscus = false;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

const mat2 ROT_GOLD = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));

varying vec3 v_world_pos;
varying float v_crest;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float grad_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

	vec2 g00 = normalize(hash22(i + vec2(0.0, 0.0)) * 2.0 - 1.0 + vec2(1e-4));
	vec2 g10 = normalize(hash22(i + vec2(1.0, 0.0)) * 2.0 - 1.0 + vec2(1e-4));
	vec2 g01 = normalize(hash22(i + vec2(0.0, 1.0)) * 2.0 - 1.0 + vec2(1e-4));
	vec2 g11 = normalize(hash22(i + vec2(1.0, 1.0)) * 2.0 - 1.0 + vec2(1e-4));

	float n00 = dot(g00, f - vec2(0.0, 0.0));
	float n10 = dot(g10, f - vec2(1.0, 0.0));
	float n01 = dot(g01, f - vec2(0.0, 1.0));
	float n11 = dot(g11, f - vec2(1.0, 1.0));

	return mix(mix(n00, n10, u.x), mix(n01, n11, u.x), u.y) * 0.5 + 0.5;
}

float fbm4(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * grad_noise(p);
		p = ROT_GOLD * p * 2.09 + vec2(11.43, -6.71);
		a *= 0.5;
	}
	return v;
}

float viscous_warped_fbm(vec2 p, float t) {
	vec2 q = vec2(
		fbm4(p * 0.52 + vec2(t * 0.13, -t * 0.09)),
		fbm4(ROT_GOLD * p * 0.52 + vec2(-t * 0.11, t * 0.14) + vec2(4.17, 2.93))
	) - 0.5;
	vec2 r = vec2(
		fbm4(p * 0.85 + 1.85 * q + vec2(7.61, -3.19) + vec2(-t * 0.08, t * 0.07)),
		fbm4(ROT_GOLD * p * 0.85 + 1.85 * q + vec2(-2.47, 6.83) + vec2(t * 0.09, -t * 0.06))
	) - 0.5;
	return fbm4(p * 1.15 + 1.45 * r);
}

vec3 eval_subtle_oil_iridescence(float ndotv, float film_nm, float intensity) {
	float cos_theta = clamp(ndotv, 0.05, 1.0);
	float sin_t2 = (1.0 - cos_theta * cos_theta) / (1.48 * 1.48);
	float cos_t = sqrt(max(0.0, 1.0 - sin_t2));
	float opd = 2.0 * 1.48 * film_nm * cos_t;
	vec3 phase = (6.2831853 * opd) / vec3(650.0, 510.0, 475.0);
	vec3 irid = 0.5 + 0.5 * cos(phase);
	float luma = dot(irid, vec3(0.299, 0.587, 0.114));
	vec3 muted = mix(vec3(luma), irid, 0.34) * vec3(0.62, 0.82, 0.98);
	float fresnel_gate = smoothstep(0.45, 0.92, 1.0 - cos_theta);
	return muted * fresnel_gate * intensity;
}

// 6 组非正交、无理数波长粘稠 Gerstner 涌浪（完全打破棋盘格与重复感）
void eval_viscous_gerstner(
	vec2 xz, float t, float swell_k,
	out vec3 disp, out vec3 tangent, out vec3 binormal
) {
	disp = vec3(0.0);
	tangent = vec3(1.0, 0.0, 0.0);
	binormal = vec3(0.0, 0.0, 1.0);

	vec2 dirs[6] = vec2[6](
		normalize(vec2(0.923, 0.385)),
		normalize(vec2(-0.541, 0.841)),
		normalize(vec2(0.289, -0.957)),
		normalize(vec2(-0.876, -0.482)),
		normalize(vec2(0.671, -0.741)),
		normalize(vec2(-0.194, 0.981))
	);
	float wavelengths[6] = float[6](9.17, 6.43, 4.71, 3.29, 2.37, 1.63);
	float steepnesses[6] = float[6](0.20, 0.16, 0.13, 0.10, 0.08, 0.06);
	float speed_muls[6] = float[6](0.34, 0.37, 0.39, 0.41, 0.43, 0.45);
	float seeds[6] = float[6](0.37, 2.19, 4.83, 1.27, 5.61, 3.41);

	for (int i = 0; i < 6; i++) {
		vec2 d = dirs[i];
		float k = 6.2831853 / wavelengths[i];
		float c = sqrt(9.8 / k) * speed_muls[i];
		float st = steepnesses[i] * swell_k;
		float a = st / k;
		float f = k * (dot(d, xz) - c * t) + seeds[i];

		float cos_f = cos(f);
		float sin_f = sin(f);

		disp.x += d.x * (a * cos_f);
		disp.y += a * sin_f;
		disp.z += d.y * (a * cos_f);

		tangent += vec3(
			-d.x * d.x * (st * sin_f),
			d.x * (st * cos_f),
			-d.x * d.y * (st * sin_f)
		);
		binormal += vec3(
			-d.x * d.y * (st * sin_f),
			d.y * (st * cos_f),
			-d.y * d.y * (st * sin_f)
		);
	}
}

vec2 procedural_rain_ripples_grad(vec2 wp_xz, float time_val) {
	vec2 total_grad = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float scale = (layer == 0) ? 1.55 : 2.71;
		vec2 p = wp_xz * scale + vec2(float(layer) * 23.1, float(layer) * 14.7);
		vec2 cell = floor(p);
		vec2 frac_p = fract(p);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 g = vec2(float(i), float(j));
				vec2 rnd = hash22(cell + g);
				float speed = 0.48 + rnd.y * 0.38;
				float life = fract(time_val * speed + rnd.x);
				vec2 center = g + 0.16 + 0.68 * rnd;
				vec2 delta = frac_p - center;
				float dist = length(delta);
				float ring_radius = life * 0.62;
				float diff = dist - ring_radius;
				float envelope = exp(-diff * diff * 64.0) * (1.0 - life) * smoothstep(0.0, 0.09, life);
				float wave_slope = -cos(diff * 24.0) * envelope;
				total_grad += (delta / max(dist, 0.001)) * wave_slope * (layer == 0 ? 1.0 : 0.6);
			}
		}
	}
	return total_grad;
}

vec2 world_to_ripple_uv(vec2 xz) {
	return (xz - ripple_bounds.xy) / max(ripple_bounds.z, 0.1) + vec2(0.5);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float calm_f = clamp(tar_false_calm, 0.0, 1.0);
	float speed = mix(0.26, 0.025, calm_f);

	if (is_vertical_cutoff) {
		float n_v = fbm4(vec2(wp.z * 0.85, wp.y * 0.95 - TIME * speed * 0.8));
		VERTEX.x += (n_v - 0.5) * min(wave_amplitude, 0.020);
		v_crest = clamp(n_v, 0.0, 1.0);
	} else {
		vec3 g_disp;
		vec3 tang;
		vec3 bino;
		float swell_k = max(ocean_swell_strength, 0.04) * (1.0 - calm_f * 0.85) * clamp(emergence_blend, 0.15, 1.0);
		eval_viscous_gerstner(wp.xz, TIME, swell_k, g_disp, tang, bino);

		// 涌出期非均匀有机高度起伏（低洼与局部油丘率先冒出，绝非平板整片升起）
		float organic_undul = (fbm4(wp.xz * 0.24 + vec2(-TIME * 0.04, TIME * 0.03)) - 0.5) * 0.075 * (1.0 - emergence_blend * 0.55);

		// 实时 2D 交互高度场顶点位移
		float ripple_h = 0.0;
		if (use_ripple_sim) {
			vec2 ruv = world_to_ripple_uv(wp.xz);
			if (ruv.x > 0.01 && ruv.x < 0.99 && ruv.y > 0.01 && ruv.y < 0.99) {
				float edge_fade = smoothstep(0.01, 0.10, min(min(ruv.x, 1.0 - ruv.x), min(ruv.y, 1.0 - ruv.y)));
				ripple_h = (textureLod(ripple_tex, ruv, 0.0).r - 0.5) * 2.0 * ripple_bounds.w * edge_fade;
			}
		}

		VERTEX.x += g_disp.x;
		VERTEX.y += g_disp.y + organic_undul + ripple_h;
		VERTEX.z += g_disp.z;

		vec3 wn = normalize(cross(bino, tang));
		NORMAL = normalize(inverse(MODEL_NORMAL_MATRIX) * wn);
		v_crest = clamp(0.5 + g_disp.y * 3.2 + ripple_h * 4.0, 0.0, 1.0);
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ex_min = use_global_exclusion ? tar_exclusion_min : exclusion_min;
	vec3 ex_max = use_global_exclusion ? tar_exclusion_max : exclusion_max;
	if (is_vertical_cutoff) {
		if (cutoff_alpha <= 0.01 || v_world_pos.x < ex_max.x + 0.16) {
			discard;
		}
	} else {
		if (all(greaterThanEqual(v_world_pos, ex_min)) && all(lessThanEqual(v_world_pos, ex_max))) {
			discard;
		}
	}

	float calm_f = clamp(tar_false_calm, 0.0, 1.0);
	float t = TIME * mix(0.22, 0.025, calm_f);
	vec2 sample_uv = is_vertical_cutoff ? vec2(v_world_pos.z * 1.35, v_world_pos.y * 1.35) : v_world_pos.xz;

	float front_wet = 1.0;
	float front_body = 1.0;
	float front_meniscus = 0.0;
	if (!is_vertical_cutoff && use_east_spread) {
		float edge_warp = (fbm4(vec2(v_world_pos.z * 0.42, t * 0.12)) - 0.5) * 2.4;
		float dist_behind_front = v_world_pos.x - (spread_front_x + edge_warp);
		front_wet = smoothstep(-0.55, 0.10, dist_behind_front);
		if (front_wet <= 0.01) {
			discard;
		}
		front_body = smoothstep(-0.10, 0.48, dist_behind_front);
		front_meniscus = smoothstep(-0.08, 0.25, dist_behind_front) * (1.0 - smoothstep(0.25, 0.72, dist_behind_front));
	}

	// 无规律黄金角 Domain-Warped 粘滞微法线（2 次 viscous_warped_fbm + 轻量 fbm4 补 Z 梯度，降低片元 ALU 开销）
	float eps = 0.072;
	float h_c = viscous_warped_fbm(sample_uv, t);
	float h_x = viscous_warped_fbm(sample_uv + vec2(eps, 0.0), t);
	float hx = (h_x - h_c) * 2.0;
	float hz = fbm4(sample_uv * 1.15 + vec2(0.0, eps)) - fbm4(sample_uv * 1.15 - vec2(0.0, eps));

	// 细微拉伸高分子油膜纹路
	float f_eps = 0.028;
	vec2 f_uv = ROT_GOLD * sample_uv * 2.6 + vec2(-t * 0.16, t * 0.12);
	float fx = grad_noise(f_uv + vec2(f_eps, 0.0)) - grad_noise(f_uv - vec2(f_eps, 0.0));
	float fz = grad_noise(f_uv + vec2(0.0, f_eps)) - grad_noise(f_uv - vec2(0.0, f_eps));

	vec3 world_bump;
	if (is_vertical_cutoff) {
		world_bump = vec3(0.0, -hz * 1.5, -hx * 1.5);
	} else {
		world_bump = vec3(-hx * 1.45 - fx * 0.35 - front_meniscus * 0.35, 0.0, -hz * 1.45 - fz * 0.35);
	}

	// 实时 2D 交互涟漪梯度法线 + 程序化雨滴环形涟漪
	float ripple_energy = 0.0;
	if (!is_vertical_cutoff && use_ripple_sim) {
		vec2 ruv = world_to_ripple_uv(v_world_pos.xz);
		if (ruv.x > 0.01 && ruv.x < 0.99 && ruv.y > 0.01 && ruv.y < 0.99) {
			vec2 r_texel = 1.0 / max(vec2(textureSize(ripple_tex, 0)), vec2(1.0));
			float edge_fade = smoothstep(0.01, 0.08, min(min(ruv.x, 1.0 - ruv.x), min(ruv.y, 1.0 - ruv.y)));
			float rh_l = (texture(ripple_tex, ruv - vec2(r_texel.x, 0.0)).r - 0.5) * 2.0;
			float rh_r = (texture(ripple_tex, ruv + vec2(r_texel.x, 0.0)).r - 0.5) * 2.0;
			float rh_d = (texture(ripple_tex, ruv - vec2(0.0, r_texel.y)).r - 0.5) * 2.0;
			float rh_u = (texture(ripple_tex, ruv + vec2(0.0, r_texel.y)).r - 0.5) * 2.0;
			float rx = (rh_r - rh_l) * 4.2 * edge_fade;
			float rz = (rh_u - rh_d) * 4.2 * edge_fade;
			world_bump += vec3(-rx, 0.0, -rz);
			ripple_energy = clamp(length(vec2(rx, rz)) * 0.65, 0.0, 1.0);
		}
	}

	if (!is_vertical_cutoff && rain_ripple_strength > 0.01) {
		vec2 pr_grad = procedural_rain_ripples_grad(v_world_pos.xz, TIME * mix(1.0, 0.15, calm_f)) * (0.45 * rain_ripple_strength);
		world_bump += vec3(-pr_grad.x, 0.0, -pr_grad.y);
		ripple_energy = max(ripple_energy, clamp(length(pr_grad) * 1.4, 0.0, 1.0));
	}

	// Forward+ Reversed-Z / Compatibility OpenGL NDC 深度淡出边缘油膜与接触弯月面
	float depth_alpha = 1.0;
	float contact_meniscus = 0.0;
	if (!is_vertical_cutoff && use_depth_meniscus) {
		float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth * 2.0 - 1.0);
#else
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
#endif
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_pos.xyz /= max(abs(view_pos.w), 0.0001);
		float depth_diff = VERTEX.z - view_pos.z;
		if (depth_diff >= 0.0) {
			float shallow_fade = smoothstep(0.0, min(depth_fade_distance, 0.032), depth_diff);
			// 浓稠原油在 2cm 以上即完全不透明，杜绝水下白模网格穿帮透显
			depth_alpha = mix(0.86, 1.0, shallow_fade);
			contact_meniscus = (1.0 - smoothstep(0.0, min(depth_fade_distance, 0.065), depth_diff)) * 0.45;
		}
	}

	// 双面渲染法线修正（室内相机穿模/水下防背面剔除翻转）
	vec3 view_n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(view_n + (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);

	float n_fine = grad_noise(ROT_GOLD * sample_uv * 3.1 + vec2(-t * 0.15, t * 0.11));
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);

	vec3 wet_edge_col = vec3(0.016, 0.016, 0.019);
	vec3 bitumen_col = vec3(0.005, 0.006, 0.008);
	ALBEDO = mix(wet_edge_col, bitumen_col, front_body);
	ROUGHNESS = mix(0.22, mix(0.12, 0.24, n_fine * 0.55 + h_c * 0.45) * (1.0 - ripple_energy * 0.45), front_body);
	METALLIC = 0.02;
	SPECULAR = mix(0.50, 0.78, front_body);
	CLEARCOAT = mix(0.50, 0.96, front_body);
	CLEARCOAT_ROUGHNESS = mix(0.12, mix(0.030, 0.068, n_fine * 0.5 + h_c * 0.5) * (1.0 - contact_meniscus * 0.35), front_body);

	float film_nm = 285.0 + 115.0 * h_c + 45.0 * ripple_energy;
	vec3 irid = eval_subtle_oil_iridescence(ndotv, film_nm, iridescence_strength * front_body);
	vec3 oil_rim_tint = vec3(0.20, 0.22, 0.26);
	float crest_sheen = clamp(fresnel * 0.78 + front_meniscus * 0.35 + contact_meniscus * 0.28 + ripple_energy * 0.30 + pow(v_crest, 2.8) * 0.20, 0.0, 1.0);
	EMISSION = (oil_rim_tint * rim_emission_strength * crest_sheen + irid * 0.42) * front_body * clamp(flicker_intensity, 0.30, 1.35);

	float base_alpha = is_vertical_cutoff ? cutoff_alpha : (mix(front_wet * 0.65, 1.0, front_body) * depth_alpha * plane_opacity);
	ALPHA = clamp(base_alpha, 0.0, 1.0);
}
