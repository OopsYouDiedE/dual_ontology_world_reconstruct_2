shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// 纯白模通用墙地/台阶/动态拼图材质（v3 四态物理分离 + 三朝向差异化流体架构）
// 核心物理铁律：
// 1. 干燥态 (Dry)：纯粹哑光白模 (ROUGHNESS=0.86, CLEARCOAT=0.0)，风干时直接平滑晒干回哑光白模。
// 2. 潮湿/小雨态 (Damp / Light Rain)：仅表现为“表面湿润暗化 + 低粗糙度高光薄油膜”，严格禁止产生任何水波纹！
// 3. 三朝向差异化表面物理：
//    - 水平表面 (horiz_mask: n_world.y > 0.85)：柔和潮湿暗化 -> 积水加深后移交 3D 流体表面网格建模。
//    - 倾斜表面 (slope_mask: 0.22 < n_world.y <= 0.85)：沿实时重力下坡切线 (g_proj) 4.5:1 各向异性拉长的粘稠下坡细流 (Downhill Rivulets)，绝不出现圆形静水洼！
//    - 垂直表面 (wall_mask: |n_world.y| <= 0.28)：仅在近液面产生毛细湿润爬升带 + 纵向垂流挂丝 (Vertical Drip Rivulets)；机关升降严格从上到下梯度滴落（彻底消除中段白带）；排空蓄水池内壁保留鲜明深黑/炭灰历史水位挂泥线。
// 4. 积水波纹严格限定于真实积水态 (standing_liquid_mask > 0.5)，小雨潮湿表面绝不误出波纹。

uniform vec3 whitebox_albedo : source_color = vec3(0.80, 0.81, 0.83);
uniform float whitebox_roughness : hint_range(0.05, 1.0) = 0.86;

global uniform float tar_flow_progress;
global uniform float tar_rain_intensity;

uniform float tar_height = -0.08;
uniform float tar_max_height = -0.08;
uniform float seep_strength : hint_range(0.0, 2.0) = 0.0;
uniform float false_calm : hint_range(0.0, 1.0) = 0.0;

uniform vec3 exclusion_min = vec3(-2.3, -0.5, -2.3);
uniform vec3 exclusion_max = vec3(2.3, 3.6, 2.3);

uniform float cycle_progress : hint_range(0.0, 1.0) = 0.0;
uniform float dry_progress : hint_range(0.0, 1.0) = 0.0;

// 高分辨率 256x256 动态脏矩形“厚度 + 流向 + 表面高度”场贴图
uniform bool use_flow_map = false;
uniform sampler2D flow_wetness_map : filter_linear, repeat_disable;
uniform vec4 flow_map_bounds = vec4(0.0, -8.5, 16.0, 24.0);

// 2D 浅水波纹场（仅在真实积水表面启用，潮湿表面严格禁用）
uniform bool use_ripple_sim = false;
uniform sampler2D ripple_tex : filter_linear, repeat_disable;
uniform vec4 ripple_bounds = vec4(0.0, -8.5, 18.0, 0.14);
uniform float early_rain_ripple_strength : hint_range(0.0, 1.0) = 0.0;
uniform float flicker_intensity : hint_range(0.05, 1.5) = 1.0;

// 动态拓扑与物理记忆参数
uniform bool use_dynamic_gravity = false;
uniform bool use_vertex_crevice = false;
uniform float surface_puddle_amount : hint_range(0.0, 1.0) = 0.0;
uniform float residual_film_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wet_memory_height = -99.0;
uniform float wet_memory_local_y = -99.0;
uniform float wet_memory_strength : hint_range(0.0, 1.0) = 0.0;

// 蓄水池内腔空间限定（防止蓄水池外壁被误染黑）
uniform bool use_interior_bounds = false;
uniform vec3 interior_min = vec3(-9999.0);
uniform vec3 interior_max = vec3(9999.0);

const mat2 ROT_GOLD = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;
varying vec3 v_local_normal;
varying vec4 v_vertex_color;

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
		p = ROT_GOLD * p * 2.07 + vec2(17.31, 9.13);
		a *= 0.5;
	}
	return v;
}

float fbm4_warped(vec2 p) {
	vec2 q = vec2(fbm4(p), fbm4(p + vec2(5.23, 1.37)));
	vec2 r = vec2(fbm4(p + 2.2 * q + vec2(1.71, 9.21)), fbm4(p + 2.2 * q + vec2(8.33, 2.84)));
	return fbm4(p + 1.7 * r);
}

// 各向异性有机蜿蜒粘稠细流噪声：引入 S 形蜿蜒与宽窄起伏，告别呆板直线条形码感
float anisotropic_rivulet(float across_coord, float down_coord, float flow_t) {
	float macro_sway = (fbm4(vec2(across_coord * 0.52, down_coord * 0.34 - flow_t * 0.18)) - 0.5) * 1.45;
	float micro_sway = (grad_noise(vec2(across_coord * 1.35 + 4.1, down_coord * 0.78 - flow_t * 0.30)) - 0.5) * 0.55;
	float a = across_coord * 2.85 + macro_sway + micro_sway;
	float d = down_coord * 0.55 - flow_t;
	float primary = fbm4(vec2(a, d));
	float bead_mod = grad_noise(vec2(a * 1.85 + 7.3, d * 1.65 - flow_t * 0.42));
	return clamp(primary * 0.64 + bead_mod * 0.36, 0.0, 1.0);
}

float dual_phase_flow_height(vec2 p, vec2 flow_dir, float t_flow) {
	float phase0 = fract(t_flow);
	float phase1 = fract(t_flow + 0.5);
	float blend = abs(2.0 * phase0 - 1.0);
	vec2 uv0 = p - flow_dir * phase0 * 1.15;
	vec2 uv1 = p - flow_dir * phase1 * 1.15 + vec2(13.7, -7.3);
	float h0 = fbm4(uv0 * 2.15) * 0.65 + grad_noise(ROT_GOLD * uv0 * 5.7) * 0.35;
	float h1 = fbm4(uv1 * 2.15) * 0.65 + grad_noise(ROT_GOLD * uv1 * 5.7) * 0.35;
	return mix(h0, h1, blend);
}

vec2 procedural_rain_ripples_grad(vec2 wp_xz, float time_val) {
	vec2 total_grad = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float scale = (layer == 0) ? 1.65 : 2.93;
		vec2 p = wp_xz * scale + vec2(float(layer) * 31.7, float(layer) * 19.3);
		vec2 cell = floor(p);
		vec2 frac_p = fract(p);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 g = vec2(float(i), float(j));
				vec2 rnd = hash22(cell + g);
				float speed = 0.52 + rnd.y * 0.42;
				float life = fract(time_val * speed + rnd.x);
				vec2 center = g + 0.16 + 0.68 * rnd;
				vec2 delta = frac_p - center;
				float dist = length(delta);
				float ring_radius = life * 0.60;
				float diff = dist - ring_radius;
				float envelope = exp(-diff * diff * 68.0) * (1.0 - life) * smoothstep(0.0, 0.08, life);
				float wave_slope = -cos(diff * 26.0) * envelope;
				total_grad += (delta / max(dist, 0.001)) * wave_slope * (layer == 0 ? 1.0 : 0.65);
			}
		}
	}
	return total_grad;
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_normal = normalize(NORMAL);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_vertex_color = COLOR;
}

void fragment() {
	bool inside_shelter = all(greaterThanEqual(v_world_pos, exclusion_min)) && all(lessThanEqual(v_world_pos, exclusion_max));
	bool outside_interior = use_interior_bounds && !(all(greaterThanEqual(v_world_pos, interior_min)) && all(lessThanEqual(v_world_pos, interior_max)));
	bool masked_dry = inside_shelter || outside_interior;
	vec3 n_world = normalize(v_world_normal);

	// 严格划分三类几何朝向：水平面 (horiz) / 倾斜面 (slope) / 垂直面 (wall)
	float horiz_mask = smoothstep(0.82, 0.96, n_world.y);
	float up_mask = smoothstep(0.24, 0.78, n_world.y);
	float slope_mask = smoothstep(0.18, 0.42, n_world.y) * (1.0 - horiz_mask);
	float wall_mask = 1.0 - smoothstep(0.20, 0.52, abs(n_world.y));

	// 2m 白模基础网格线
	vec2 grid_uv = abs(n_world.y) > 0.5 ? v_world_pos.xz : vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y);
	vec2 g_line = abs(fract(grid_uv * 0.5 - 0.5) - 0.5) / max(fwidth(grid_uv * 0.5), vec2(0.001));
	float grid_factor = 1.0 - min(min(g_line.x, g_line.y), 1.0);
	vec3 base_col = mix(whitebox_albedo, whitebox_albedo * 0.86, grid_factor * 0.34);

	float motion_scale = mix(1.0, 0.15, clamp(false_calm, 0.0, 1.0));
	float global_flow = clamp(tar_flow_progress, 0.0, 1.0);
	float global_rain = clamp(tar_rain_intensity, 0.0, 1.0);
	float eff_progress = clamp(max(max(cycle_progress, seep_strength * 0.52), global_flow), 0.0, 1.0);
	float eff_max_h = max(tar_height, tar_max_height);

	// 1. 采样 256×256 动态脏矩形场贴图（仅作用于静态朝上面）
	vec2 flow_uv = (v_world_pos.xz - flow_map_bounds.xy) / max(flow_map_bounds.zw, vec2(0.001)) + 0.5;
	bool in_flow_bounds = use_flow_map && flow_uv.x >= 0.0 && flow_uv.x <= 1.0 && flow_uv.y >= 0.0 && flow_uv.y <= 1.0;

	float field_thickness = 0.35;
	vec2 flow_dir = vec2(0.0, 0.30);
	float field_elev = clamp(v_world_pos.y * 0.45, 0.0, 1.0);
	if (in_flow_bounds) {
		vec4 fm = texture(flow_wetness_map, flow_uv);
		field_thickness = fm.r;
		vec2 raw_dir = fm.gb * 2.0 - 1.0;
		float dlen = length(raw_dir);
		flow_dir = (dlen > 0.02) ? (raw_dir / dlen) * min(dlen, 1.0) : vec2(0.0, 0.22);
		field_elev = clamp(fm.a * 2.0, 0.0, 1.0);
	}

	// 2. 有机宏观扰动 + 斜坡重力下坡切线坐标 + 垂直面三平面垂流坐标
	vec2 wp_xz = v_world_pos.xz;
	float warp_macro = fbm4_warped(wp_xz * 0.32 + vec2(3.1, -4.7));
	float warp_mid = fbm4(ROT_GOLD * wp_xz * 0.95 + vec2(warp_macro * 1.25, -warp_macro * 0.95));
	float organic_breakup = warp_macro * 0.62 + warp_mid * 0.38;

	// 实时计算表面重力下坡切线 (down_t) 与横向切线 (across_t)
	vec3 g_dir = vec3(0.0, -1.0, 0.0);
	vec3 g_proj = g_dir - n_world * dot(g_dir, n_world);
	float g_len = length(g_proj);
	vec3 down_t = (g_len > 0.02) ? (g_proj / g_len) : vec3(0.0, 0.0, 1.0);
	vec3 across_t = normalize(cross(n_world, down_t) + vec3(1e-5));
	float slope_down_coord = dot(v_world_pos, down_t);
	float slope_across_coord = dot(v_world_pos, across_t);
	float slope_rivulet = anisotropic_rivulet(slope_across_coord, slope_down_coord, TIME * 0.42 * motion_scale);

	// 垂直墙面/侧面纵向垂流挂丝（三平面混合，无拉伸畸变）
	vec3 tri_w = pow(abs(n_world), vec3(4.0));
	tri_w /= max(tri_w.x + tri_w.y + tri_w.z, 0.0001);
	float v_flow_t = TIME * 0.24 * motion_scale;
	float drip_x = anisotropic_rivulet(v_world_pos.z, -v_world_pos.y, v_flow_t);
	float drip_z = anisotropic_rivulet(v_world_pos.x + 5.7, -v_world_pos.y, v_flow_t + 0.35);
	float wall_rivulet = drip_x * tri_w.x + drip_z * tri_w.z;

	// =========================================================================
	// 3. 四态物理分离计算：
	//    - damp_sheen   : 仅表面潮湿暗化 + 高光薄油膜（绝无水波纹！）
	//    - rivulet_tar  : 斜坡/垂直面的粘稠细流与挂壁流痕
	//    - thick_tar    : 真实浸没/厚积黑焦油层
	//    - stain_band   : 排空蓄水池/退潮后遗留的历史最高水位挂泥污渍
	// =========================================================================
	float static_mode = use_dynamic_gravity ? 0.0 : 1.0;

	// (A) 静态水平面：小雨阶段呈现自然柔和的潮湿浸润（无块状斑点、无假水波纹），并按烘焙流向从 0->1 平滑扫过
	float damp_drive = smoothstep(0.03, 0.48, eff_progress);
	float damp_field = field_thickness * 0.58 + (1.0 - field_elev) * 0.24 + (organic_breakup - 0.5) * 0.42;
	float horiz_damp = smoothstep(0.88 - damp_drive * 0.85, 1.18 - damp_drive * 0.85, damp_field) * horiz_mask * static_mode;
	float flow_arrival_sweep = smoothstep(field_thickness - 0.12, field_thickness + 0.06, global_flow) * smoothstep(0.005, 0.05, global_flow);
	float rain_pre_damp = smoothstep(0.05, 0.85, global_rain) * 0.55 * up_mask * static_mode;
	horiz_damp = clamp(max(horiz_damp, max(rain_pre_damp, flow_arrival_sweep * 0.92 * horiz_mask * static_mode)), 0.0, 1.0);
	// 仅在雨量/进度较高且处于低洼处或流向扫过后，水平面才形成极薄浅积油膜（更深积水由 3D 流体网格接管）
	float horiz_shallow_tar = smoothstep(1.12 - smoothstep(0.45, 0.92, eff_progress) * 0.82, 1.30 - smoothstep(0.45, 0.92, eff_progress) * 0.82, damp_field) * horiz_mask * static_mode;
	horiz_shallow_tar = clamp(max(horiz_shallow_tar, smoothstep(0.35, 0.95, flow_arrival_sweep) * smoothstep(0.25, 0.85, global_flow) * horiz_mask * static_mode), 0.0, 1.0);

	// (B) 静态斜坡面（如左侧 14° 斜坡）：小雨时即形成潮湿表面 + 顺坡拉长的粘稠细流 (Downhill Rivulets)
	float slope_damp = smoothstep(0.18, 0.72, damp_drive * 0.92 + (organic_breakup - 0.5) * 0.25) * slope_mask * static_mode;
	float slope_riv_mask = smoothstep(0.56 - damp_drive * 0.22, 0.76 - damp_drive * 0.16, slope_rivulet) * smoothstep(0.12, 0.55, eff_progress) * slope_mask * static_mode;

	// (C) 低于当前真实液面 tar_height 的完全浸没区域（+0.08m 波谷安全余量，彻底消灭柱脚/台阶底部的波谷白缝穿帮）
	float rise_gate = smoothstep(-0.02, 0.03, eff_max_h);
	float submerge_edge = tar_height + 0.08 + (organic_breakup - 0.5) * 0.045;
	float submerged_tar = (1.0 - smoothstep(submerge_edge - 0.03, submerge_edge + 0.05, v_world_pos.y)) * rise_gate;

	// (D) 垂直墙面近水面毛细湿润爬升带（柔和过渡，覆盖波峰波谷，告别尖锐锯齿白缝）
	float height_above_tar = v_world_pos.y - tar_height;
	float meniscus_h = mix(0.16, 0.30, wall_rivulet * 0.65 + organic_breakup * 0.35);
	float wall_capillary = (1.0 - smoothstep(-0.22, meniscus_h, height_above_tar)) * wall_mask * rise_gate;
	float wall_lip_tar = (1.0 - smoothstep(-0.22, 0.085 + organic_breakup * 0.04, height_above_tar)) * wall_mask * rise_gate;

	// (E) 历史最高水位退潮挂泥线（排空蓄水池内壁与池底：波浪形挂泥水位线 + 丰富高光垂流挂丝 + 池底残油反光）
	float tidemark_wave = eff_max_h + (wall_rivulet - 0.5) * 0.16 * wall_mask + (organic_breakup - 0.5) * 0.08;
	float below_max_water = 1.0 - smoothstep(tidemark_wave - 0.035, tidemark_wave + 0.055, v_world_pos.y);
	float above_cur_water = smoothstep(tar_height - 0.22, tar_height + 0.04, v_world_pos.y);
	float tidemark_ring = exp(-pow((v_world_pos.y - tidemark_wave) / 0.055, 2.0)) * rise_gate * above_cur_water;
	float history_band = below_max_water * above_cur_water * rise_gate;
	float history_streaks = history_band * mix(0.62, 1.0, smoothstep(0.22, 0.72, wall_rivulet * wall_mask + organic_breakup * horiz_mask));
	float history_glossy_drips = history_band * smoothstep(0.42, 0.72, wall_rivulet) * wall_mask;

	float damp_sheen = clamp(max(max(horiz_damp, slope_damp), wall_capillary * 0.92), 0.0, 1.0);
	float rivulet_tar = clamp(max(slope_riv_mask, history_glossy_drips * 0.94), 0.0, 1.0);
	float thick_tar = clamp(max(max(submerged_tar, wall_lip_tar), horiz_shallow_tar), 0.0, 1.0);

	// (F) 动态拓扑物体：倾斜平台（边缘缝隙有机浸润 + 排空后顺坡粘稠细流与缓慢风干油膜，消除中心孤立圆盘割裂感）
	if (use_vertex_crevice && wet_memory_local_y < -98.0) {
		float v_crev = smoothstep(0.32, 0.88, v_vertex_color.r * (0.72 + 0.55 * organic_breakup)) * clamp(seep_strength + surface_puddle_amount * 0.65, 0.0, 1.0) * up_mask;
		damp_sheen = max(damp_sheen, v_crev * 0.82);
		rivulet_tar = max(rivulet_tar, smoothstep(0.58, 0.92, v_crev) * 0.62 * surface_puddle_amount);
	}
	if (use_dynamic_gravity) {
		float local_top = smoothstep(0.55, 0.92, v_local_normal.y);
		float puddle_base_damp = smoothstep(0.02, 0.25, surface_puddle_amount) * local_top;
		float res_rivulets = residual_film_amount * smoothstep(0.44, 0.74, slope_rivulet) * local_top;
		float res_damp = residual_film_amount * mix(0.50, 0.94, smoothstep(0.18, 0.68, slope_rivulet)) * local_top;
		rivulet_tar = max(rivulet_tar, res_rivulets * 0.96);
		damp_sheen = max(damp_sheen, max(puddle_base_damp * 0.94, res_damp * 0.92));
	}

	// (G) 机关升降：高对比度双层纵向流挂条纹（“流鼻涕式挂泥舌”彻底打破水平卷帘门式褪黑边界）
	if (wet_memory_strength > 0.005) {
		float mem_depth = 0.0;
		// 按三平面分面采样垂直拉伸条纹，避免四侧面镜像对称
		float side_x_macro = fbm4(vec2(v_world_pos.z * 3.6 + 1.7, v_local_pos.y * 0.24));
		float side_z_macro = fbm4(vec2(v_world_pos.x * 3.6 + 9.3, v_local_pos.y * 0.24));
		float macro_streak = side_x_macro * tri_w.x + side_z_macro * tri_w.z;
		float side_x_fine = fbm4(vec2(v_world_pos.z * 9.5 + 4.2, v_local_pos.y * 0.18));
		float side_z_fine = fbm4(vec2(v_world_pos.x * 9.5 + 13.1, v_local_pos.y * 0.18));
		float fine_streak = side_x_fine * tri_w.x + side_z_fine * tri_w.z;

		// 高对比度非线性尖峰：拉出长短不一的纵向挂泥舌（最长达 ~0.80m）
		float drip_tongues = pow(clamp(macro_streak * 1.15, 0.0, 1.0), 1.85) * 0.78
			+ pow(clamp(fine_streak * 1.12, 0.0, 1.0), 2.1) * 0.42
			+ pow(clamp(wall_rivulet, 0.0, 1.0), 1.55) * 0.36
			- 0.44;
		float drip_mod = drip_tongues * wall_mask + (organic_breakup - 0.5) * 0.24 * horiz_mask;
		if (wet_memory_local_y > -98.0) {
			mem_depth = (wet_memory_local_y + drip_mod) - v_local_pos.y;
		} else if (wet_memory_height > -98.0) {
			mem_depth = (wet_memory_height + drip_mod) - v_world_pos.y;
		}
		float mem_thick = smoothstep(0.02, 0.22, mem_depth) * wet_memory_strength;
		float mem_riv = smoothstep(-0.78, 0.16, mem_depth) * smoothstep(0.38, 0.70, wall_rivulet * 0.65 + fine_streak * 0.45) * wall_mask * wet_memory_strength;
		float mem_damp = smoothstep(-0.88, 0.14, mem_depth) * wet_memory_strength;
		thick_tar = max(thick_tar, mem_thick);
		rivulet_tar = max(rivulet_tar, mem_riv * 0.96);
		damp_sheen = max(damp_sheen, mem_damp * 0.94);
	}

	// 干燥风干控制（直接晒干潮湿油膜，保留蓄水池历史挂泥污渍）
	float dry_cut = 1.0 - clamp(dry_progress, 0.0, 1.0);
	damp_sheen *= mix(1.0, dry_cut, 0.85);

	float stain_amount = masked_dry ? 0.0 : clamp(max(history_streaks, tidemark_ring * 0.95) * (1.0 - dry_progress * 0.22), 0.0, 1.0);
	float live_tar = masked_dry ? 0.0 : clamp(max(thick_tar, rivulet_tar), 0.0, 1.0);
	float live_damp = masked_dry ? 0.0 : clamp(max(damp_sheen, live_tar), 0.0, 1.0);

	// 4. 法线扰动：严格区分“潮湿无波纹” vs “细流切向凹凸” vs “真实积水波纹”
	// standing_liquid_mask 仅在真实水平浅积液上 > 0，小雨潮湿表面严格 = 0！
	float standing_liquid_mask = clamp(thick_tar * horiz_mask * (1.0 - slope_mask), 0.0, 1.0);

	vec2 active_flow_dir = flow_dir;
	if (use_dynamic_gravity || slope_mask > 0.1) {
		active_flow_dir = down_t.xz * clamp(g_len * 1.4, 0.25, 1.2);
	}
	float flow_t = TIME * 0.16 * motion_scale;
	float eps = 0.036;
	float fh_c = dual_phase_flow_height(wp_xz, active_flow_dir, flow_t);
	float fh_x = dual_phase_flow_height(wp_xz + vec2(eps, 0.0), active_flow_dir, flow_t);
	float fh_z = dual_phase_flow_height(wp_xz + vec2(0.0, eps), active_flow_dir, flow_t);
	vec2 flow_grad = vec2(fh_x - fh_c, fh_z - fh_c) / eps;

	vec2 sim_ripple_grad = vec2(0.0);
	vec2 rip_uv = (wp_xz - ripple_bounds.xy) / max(ripple_bounds.z, 0.001) + 0.5;
	if (use_ripple_sim && standing_liquid_mask > 0.05 && rip_uv.x > 0.01 && rip_uv.x < 0.99 && rip_uv.y > 0.01 && rip_uv.y < 0.99) {
		vec2 r_step = 1.0 / max(vec2(textureSize(ripple_tex, 0)), vec2(1.0));
		float h_l = (texture(ripple_tex, rip_uv - vec2(r_step.x, 0.0)).r - 0.5) * 2.0;
		float h_r = (texture(ripple_tex, rip_uv + vec2(r_step.x, 0.0)).r - 0.5) * 2.0;
		float h_d = (texture(ripple_tex, rip_uv - vec2(0.0, r_step.y)).r - 0.5) * 2.0;
		float h_u = (texture(ripple_tex, rip_uv + vec2(0.0, r_step.y)).r - 0.5) * 2.0;
		sim_ripple_grad = vec2(h_r - h_l, h_u - h_d) * 4.5 * standing_liquid_mask;
	}

	vec2 proc_ripple_grad = vec2(0.0);
	float rain_rip_amp = clamp(max(early_rain_ripple_strength, global_rain * 0.65), 0.0, 1.0) * (1.0 - false_calm * 0.65);
	if (rain_rip_amp > 0.005 && standing_liquid_mask > 0.15) {
		proc_ripple_grad = procedural_rain_ripples_grad(wp_xz, TIME * motion_scale) * (0.52 * rain_rip_amp * standing_liquid_mask);
	}

	// 斜坡细流与垂直挂丝法线凸起（让细流具有真实的液体厚度高光边）
	float riv_bump = (slope_rivulet - 0.5) * 0.34 * slope_mask * max(rivulet_tar, damp_sheen * 0.35);
	float wall_drip_bump = (wall_rivulet - 0.5) * 0.32 * wall_mask * max(max(rivulet_tar, stain_amount * 0.65), damp_sheen * 0.35);
	vec2 total_xz_grad = (flow_grad * 0.14 * max(standing_liquid_mask, rivulet_tar * 0.4) + sim_ripple_grad + proc_ripple_grad);
	vec3 world_bump = vec3(-total_xz_grad.x, -(riv_bump + wall_drip_bump), -total_xz_grad.y);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);

	// 5. PBR 光学材质输出：
	//    - 干燥白模：哑光灰白 (0.80, rough=0.86, clearcoat=0.0)
	//    - 潮湿白模：多孔暗化 (base * 0.44, rough=0.28, clearcoat=0.45) —— 绝不变全黑也不出假波纹
	//    - 历史挂泥线：深炭黑哑光粘滞污渍 (0.024, rough=0.34, clearcoat=0.36) —— 不被顶灯高光洗白！
	//    - 活体黑焦油/细流：纯黑原油 (0.005, rough=0.05, clearcoat=0.95)
	vec3 damp_whitebox = mix(base_col, base_col * 0.42, clamp(damp_sheen, 0.0, 1.0));
	vec3 stain_col = vec3(0.024, 0.025, 0.029);
	vec3 wet_tar_col = vec3(0.005, 0.006, 0.008);

	vec3 col_with_stain = mix(damp_whitebox, stain_col, smoothstep(0.08, 0.65, stain_amount));
	ALBEDO = mix(col_with_stain, wet_tar_col, smoothstep(0.10, 0.58, live_tar));

	float r_damp = mix(whitebox_roughness, 0.26, smoothstep(0.05, 0.65, damp_sheen));
	float r_stain = mix(r_damp, 0.34, smoothstep(0.08, 0.65, stain_amount));
	ROUGHNESS = mix(r_stain, 0.052, smoothstep(0.10, 0.62, live_tar));

	METALLIC = mix(0.0, 0.02, live_tar);
	float spec_val = mix(0.30, 0.52, damp_sheen);
	spec_val = mix(spec_val, 0.44, stain_amount);
	SPECULAR = mix(spec_val, clamp(0.84 * flicker_intensity, 0.38, 0.96), live_tar);

	float cc_damp = damp_sheen * 0.48;
	float cc_stain = max(cc_damp, stain_amount * 0.34);
	CLEARCOAT = clamp(mix(cc_stain, 0.94, smoothstep(0.10, 0.58, live_tar)), 0.0, 0.94);
	CLEARCOAT_ROUGHNESS = mix(0.24, 0.042, max(live_tar, damp_sheen * 0.45));
}
