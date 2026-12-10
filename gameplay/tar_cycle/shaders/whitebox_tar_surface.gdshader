shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// 纯白模通用墙地材质（不上色）：
// 实现死亡搁浅式「若有若无」三段渗出：
// 1) 先降粗糙度/提掠射角反光（湿润暗影） -> 2) 半透油膜薄层 -> 3) 中心纯黑高光焦油
uniform vec3 whitebox_albedo : source_color = vec3(0.78, 0.78, 0.79);
uniform float whitebox_roughness : hint_range(0.0, 1.0) = 0.88;

uniform float tar_height = -0.08;
uniform float seep_strength : hint_range(0.0, 1.0) = 0.0;
uniform float false_calm : hint_range(0.0, 1.0) = 0.0;

uniform vec3 exclusion_min = vec3(-2.3, -0.5, -2.3);
uniform vec3 exclusion_max = vec3(2.3, 3.6, 2.3);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	bool inside_shelter = all(greaterThanEqual(v_world_pos, exclusion_min)) && all(lessThanEqual(v_world_pos, exclusion_max));

	// 纯灰白 2m 白模网格线
	vec2 grid_uv = abs(v_world_normal.y) > 0.5 ? v_world_pos.xz : vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y);
	vec2 g = abs(fract(grid_uv * 0.5 - 0.5) - 0.5) / max(fwidth(grid_uv * 0.5), vec2(0.001));
	float grid_line = 1.0 - min(min(g.x, g.y), 1.0);
	vec3 base_col = mix(whitebox_albedo, whitebox_albedo * 0.86, grid_line * 0.35);

	float flow_speed = mix(0.18, 0.025, false_calm);
	// 双尺度噪声：低频决定哪块区域先泛潮，高频抠出墙角/地缝细碎毛细边
	float n_macro = value_noise(v_world_pos.xz * 0.38 + vec2(0.0, TIME * flow_speed * 0.3));
	float n_micro = value_noise(v_world_pos.xz * 2.4 - vec2(TIME * flow_speed * 0.4, 0.0));
	float n_wall = value_noise(v_world_pos.xy * 1.9 + vec2(0.0, TIME * flow_speed * 0.25));
	float field = n_macro * 0.68 + n_micro * 0.32;

	// 1) 掠射角先湿润（若有若无核心：正面浅、斜视反光明显）
	float grazing = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float near_ground = smoothstep(0.55, 0.0, v_world_pos.y);
	float wet_mask = smoothstep(0.68 - seep_strength * 0.42, 0.78 - seep_strength * 0.22, field) * near_ground * seep_strength;
	// 2) 油膜中心才变黑（比湿润区域更窄，形成薄边渐变）
	float core_seep = smoothstep(0.76 - seep_strength * 0.36, 0.86 - seep_strength * 0.18, field) * smoothstep(0.32, 0.0, v_world_pos.y) * seep_strength;

	// 3) 液面上涨后的实心浸润层
	float edge_noise = (n_micro * 0.55 + n_wall * 0.45) * 0.14;
	float effective_tar = tar_height + edge_noise * seep_strength;
	float rise_gate = smoothstep(0.025, 0.06, tar_height);
	float rise_mask = smoothstep(effective_tar + 0.04, effective_tar - 0.03, v_world_pos.y) * rise_gate;

	float wetness = inside_shelter ? 0.0 : clamp(max(wet_mask, rise_mask), 0.0, 1.0);
	float dark_tar = inside_shelter ? 0.0 : clamp(max(core_seep * (0.45 + 0.55 * grazing), rise_mask), 0.0, 1.0);

	// 湿润处只微暗并先拉低粗糙度；核心焦油才彻底压黑
	vec3 wet_col = mix(base_col, base_col * 0.62, wetness * (0.35 + 0.45 * grazing));
	ALBEDO = mix(wet_col, vec3(0.010, 0.010, 0.013), dark_tar);
	ROUGHNESS = mix(whitebox_roughness, 0.10, wetness);
	ROUGHNESS = mix(ROUGHNESS, 0.05, dark_tar);
	SPECULAR = mix(0.32, 0.92, wetness);
	CLEARCOAT = clamp(wetness * 0.75 + dark_tar * 0.25, 0.0, 1.0);
	CLEARCOAT_ROUGHNESS = mix(0.14, 0.04, dark_tar);
}
