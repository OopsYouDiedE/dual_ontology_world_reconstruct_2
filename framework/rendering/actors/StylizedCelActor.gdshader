shader_type spatial;
render_mode cull_back;

// =============================================================================
// StylizedCelActor.gdshader
// Strict 2-tone cel shading (lit + hue-shifted shadow + restrained 2-step specular)
// Compatible with both Godot 4.7 forward_plus and gl_compatibility (OpenGL3/llvmpipe).
// =============================================================================

group_uniforms Base;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform bool use_normal_map = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.7;

group_uniforms CelShading;
uniform float shadow_threshold : hint_range(-0.5, 0.8) = 0.12;
uniform float shadow_feather : hint_range(0.002, 0.08) = 0.018;
// Cool purple-brown / deep Prussian blue shadow hue shift (never dead black)
uniform vec4 shadow_tint : source_color = vec4(0.32, 0.30, 0.44, 1.0);

group_uniforms FaceSphereNormal;
uniform bool use_face_sphere_normal = false;
uniform vec3 face_center_local = vec3(0.0, 1.56, 0.02);
uniform float face_normal_blend : hint_range(0.0, 1.0) = 0.72;

group_uniforms SkinSSS;
uniform bool use_sss = false;
uniform vec4 sss_color : source_color = vec4(0.92, 0.40, 0.26, 1.0);
uniform float sss_width : hint_range(0.005, 0.25) = 0.055;
uniform float sss_strength : hint_range(0.0, 1.5) = 0.48;

group_uniforms Specular;
// Off by default for skin/wool; enable for metal, eyes, glasses
uniform bool use_specular = false;
uniform float spec_threshold : hint_range(0.5, 0.999) = 0.92;
uniform float spec_strength : hint_range(0.0, 2.0) = 0.65;
uniform vec4 spec_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);

group_uniforms HairAnisotropic;
uniform bool use_hair_aniso = false;
uniform float hair_aniso_shift_primary : hint_range(-0.5, 0.5) = 0.08;
uniform float hair_aniso_shift_secondary : hint_range(-0.5, 0.5) = -0.14;
uniform float hair_aniso_width_primary : hint_range(0.01, 0.35) = 0.075;
uniform float hair_aniso_width_secondary : hint_range(0.01, 0.35) = 0.11;
uniform float hair_aniso_strength : hint_range(0.0, 1.5) = 0.55;
uniform vec4 hair_aniso_color : source_color = vec4(1.0, 0.95, 0.88, 1.0);

group_uniforms RimLight;
uniform vec4 rim_color : source_color = vec4(0.86, 0.90, 0.98, 1.0);
uniform float rim_threshold : hint_range(0.3, 0.98) = 0.72;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.42;

group_uniforms DryBrush;
uniform float brush_strength : hint_range(0.0, 0.25) = 0.045;
uniform float brush_scale : hint_range(1.0, 64.0) = 18.0;

varying vec2 v_uv;
varying vec3 v_sphere_normal_view;
varying vec3 v_hair_bitangent_view;
varying float v_brush_offset;
varying float v_hair_jitter;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise_2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	v_uv = UV;

	// Proxy sphere normal for face smoothing (eliminates nose/eye-socket cel artifacts)
	vec3 sphere_dir = VERTEX - face_center_local;
	float sphere_len = length(sphere_dir);
	vec3 sphere_n_local = sphere_len > 0.0001 ? (sphere_dir / sphere_len) : NORMAL;
	v_sphere_normal_view = normalize(MODELVIEW_NORMAL_MATRIX * sphere_n_local);

	// Safe strand bitangent for hair anisotropic dual-band specular
	vec3 local_bt = length(BINORMAL) > 0.001 ? normalize(BINORMAL) : vec3(0.0, 1.0, 0.0);
	v_hair_bitangent_view = normalize(MODELVIEW_NORMAL_MATRIX * local_bt);
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	ALBEDO = base_color.rgb * tex.rgb;
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;

	// Precompute procedural noise once per fragment instead of per light
	v_brush_offset = 0.0;
	if (brush_strength > 0.0001) {
		float bn1 = value_noise_2d(v_uv * vec2(brush_scale, brush_scale * 0.28));
		float bn2 = value_noise_2d(v_uv * vec2(brush_scale * 2.3, brush_scale * 0.85) + vec2(13.7, 5.1));
		float brush_noise = bn1 * 0.7 + bn2 * 0.3;
		v_brush_offset = (brush_noise - 0.5) * 2.0 * brush_strength;
	}
	v_hair_jitter = (use_hair_aniso && hair_aniso_strength > 0.0001)
		? (value_noise_2d(vec2(v_uv.x * 42.0, v_uv.y * 4.0)) - 0.5) * 0.14
		: 0.0;
}

void light() {
	// 1. Face sphere-normal blending
	vec3 shade_normal = use_face_sphere_normal
		? normalize(mix(NORMAL, normalize(v_sphere_normal_view), face_normal_blend))
		: NORMAL;

	float ndotl = dot(shade_normal, LIGHT);

	// 2. Strict 2-step hard-cut cel band (no continuous Lambert falloff)
	float eff_threshold = shadow_threshold + v_brush_offset;
	float feather = max(shadow_feather, 0.001);
	float lit_step = smoothstep(eff_threshold - feather, eff_threshold + feather, ndotl);
	float atten_step = smoothstep(0.15, 0.25, ATTENUATION);
	float cel_band = lit_step * atten_step;

	// 3. Lit band + narrow warm SSS terminator band (skin toggle)
	vec3 lit_tone = vec3(1.0) * cel_band;
	if (use_sss && sss_strength > 0.0001) {
		float term_dist = abs(ndotl - eff_threshold);
		float sss_band = (1.0 - smoothstep(0.0, max(sss_width, 0.001), term_dist)) * atten_step;
		lit_tone += sss_color.rgb * sss_band * sss_strength;
	}

	DIFFUSE_LIGHT += lit_tone * LIGHT_COLOR / PI;

	// 4. Hue-shifted shadow floor via max() so multiple DirectionalLight3Ds never stack and wash out shadows
	float shadow_reach = LIGHT_IS_DIRECTIONAL ? 1.0 : smoothstep(0.0, 0.08, ATTENUATION);
	vec3 shadow_floor = shadow_tint.rgb * (1.0 - cel_band) * shadow_reach * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, shadow_floor);

	// 5. Strict 2-step hard specular (metal / eyes / glasses)
	if (use_specular && spec_strength > 0.0001) {
		vec3 half_vec = normalize(LIGHT + VIEW);
		float ndoth = max(dot(shade_normal, half_vec), 0.0);
		float spec_hard = step(spec_threshold, ndoth) * cel_band;
		SPECULAR_LIGHT += spec_color.rgb * spec_hard * spec_strength * LIGHT_COLOR / PI;
	}

	// 6. Anisotropic dual-band hair specular (Kajiya-Kay hard-stepped)
	if (use_hair_aniso && hair_aniso_strength > 0.0001) {
		vec3 half_vec = normalize(LIGHT + VIEW);
		vec3 t_proj = v_hair_bitangent_view - shade_normal * dot(v_hair_bitangent_view, shade_normal);
		float t_len = length(t_proj);
		vec3 fallback_axis = abs(shade_normal.x) < 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
		vec3 strand = t_len > 0.001 ? (t_proj / t_len) : normalize(cross(shade_normal, fallback_axis));

		vec3 t1 = normalize(strand + shade_normal * (hair_aniso_shift_primary + v_hair_jitter));
		float th1 = dot(t1, half_vec);
		float sin1 = sqrt(max(1.0 - th1 * th1, 0.0));
		float band1 = step(1.0 - hair_aniso_width_primary, sin1);

		vec3 t2 = normalize(strand + shade_normal * (hair_aniso_shift_secondary + v_hair_jitter * 0.7));
		float th2 = dot(t2, half_vec);
		float sin2 = sqrt(max(1.0 - th2 * th2, 0.0));
		float band2 = step(1.0 - hair_aniso_width_secondary, sin2) * 0.55;

		float hair_spec = clamp(band1 + band2, 0.0, 1.0) * cel_band;
		SPECULAR_LIGHT += hair_aniso_color.rgb * hair_spec * hair_aniso_strength * LIGHT_COLOR / PI;
	}

	// 7. Directional hard-edge rim light (separates dark coats in dim rooms)
	if (rim_strength > 0.0001) {
		float fresnel = 1.0 - max(dot(shade_normal, VIEW), 0.0);
		float rim_band = smoothstep(rim_threshold - 0.02, rim_threshold + 0.02, fresnel);
		float rim_mask = smoothstep(-0.15, 0.30, ndotl) * atten_step;
		SPECULAR_LIGHT += rim_color.rgb * rim_band * rim_mask * rim_strength * LIGHT_COLOR / PI;
	}
}
