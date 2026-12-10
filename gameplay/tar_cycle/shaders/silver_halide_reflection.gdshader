shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// 银盐倒影纯白模负片着色器：
// 深水银/氧化银暗核 + 锐利亮银白 Fresnel 轮廓边缘 + 胶片颗粒（在亮白模和暗黑焦油下都清晰可辨）
uniform float grain_strength : hint_range(0.0, 0.5) = 0.14;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.78;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.85);
	float grain = (hash12(FRAGCOORD.xy + floor(TIME * 14.0)) - 0.5) * grain_strength;
	float scan = 0.94 + 0.06 * sin(FRAGCOORD.y * 0.8 + TIME * 4.0);

	// 中心为深银盐负片灰黑，边缘为极亮冷银白
	vec3 dark_silver_core = vec3(0.11, 0.12, 0.14);
	vec3 bright_silver_rim = vec3(0.95, 0.97, 1.0);
	ALBEDO = mix(dark_silver_core, bright_silver_rim, fresnel) * scan + vec3(grain);
	ALPHA = clamp(base_alpha + fresnel * 0.20, 0.0, 0.96);
}
