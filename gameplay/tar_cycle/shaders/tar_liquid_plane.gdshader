shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// 死亡搁浅同款高光粘稠黑焦油液面（纯白模适用：极黑本体 + 锐利高光 + 粘稠起伏 + 庇护所边界硬裁切）
uniform float tar_progress : hint_range(0.0, 1.0) = 0.0;
uniform float false_calm : hint_range(0.0, 1.0) = 0.0;
uniform vec3 exclusion_min = vec3(-2.3, -0.5, -2.3);
uniform vec3 exclusion_max = vec3(2.3, 3.6, 2.3);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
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
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float speed = mix(0.70, 0.08, false_calm);
	float amp = mix(0.055, 0.010, false_calm) * (0.45 + tar_progress * 0.95);
	float swell = sin(wp.x * 1.25 + TIME * speed) * cos(wp.z * 1.15 - TIME * speed * 0.75);
	VERTEX.y += swell * amp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (all(greaterThanEqual(v_world_pos, exclusion_min)) && all(lessThanEqual(v_world_pos, exclusion_max))) {
		discard;
	}

	float speed = mix(0.30, 0.04, false_calm);
	float n_a = noise(v_world_pos.xz * 2.0 + vec2(TIME * speed, -TIME * speed * 0.6));
	float n_b = noise(v_world_pos.xz * 4.5 - vec2(TIME * speed * 0.5, TIME * speed));
	float ripple = n_a * 0.6 + n_b * 0.4;

	// 轻微扰动法线以在白模顶灯下切出粘稠液体高光带
	float nx = (noise(v_world_pos.xz * 3.0 + vec2(0.08, 0.0)) - ripple) * 2.4;
	float nz = (noise(v_world_pos.xz * 3.0 + vec2(0.0, 0.08)) - ripple) * 2.4;
	NORMAL = normalize(NORMAL + vec3(nx, 0.0, nz) * 0.35);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
	ALBEDO = vec3(0.008, 0.008, 0.011) + vec3(0.09, 0.095, 0.105) * fresnel;
	ROUGHNESS = mix(0.04, 0.14, ripple);
	SPECULAR = 0.95;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
}
