shader_type spatial;
render_mode cull_disabled;

#define EXPEDITION_CUSTOM_LIGHT
#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

global uniform float look_ambient_floor;
global uniform vec4 look_shadow_tint;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool use_normal_map = false;
uniform bool use_orm_map = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.72;
uniform float cloth_sheen : hint_range(0.0, 0.45) = 0.14;
uniform bool double_sided = false;
uniform float contour_strength : hint_range(0.0, 0.65) = 0.34;
uniform float contour_width : hint_range(0.04, 0.45) = 0.22;

varying float v_metal;
varying float v_rough;
varying float v_ao;

void fragment() {
	if (!FRONT_FACING && !double_sided) {
		discard;
	}
	vec3 dye = base_color.rgb * texture(base_texture, UV).rgb;
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	vec3 orm = use_orm_map ? texture(orm_texture, UV).rgb : vec3(1.0, 0.94, 0.0);
	v_ao = orm.r;
	v_rough = clamp(orm.g, 0.18, 1.0);
	v_metal = orm.b;

	// Commercial Toon-PBR contour + subtle grazing fabric/velvet sheen
	vec3 n_dir = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_dir = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float facing = clamp(abs(dot(n_dir, v_dir)), 0.0, 1.0);
	float transition = clamp(fwidth(facing), 0.018, 0.09);
	float ink = 1.0 - smoothstep(contour_width - transition, contour_width + transition, facing);
	float sheen = pow(max(1.0 - facing, 1e-4), 2.8) * cloth_sheen * (1.0 - v_metal) * v_rough;
	ALBEDO = dye * (0.76 + 0.24 * v_ao) * (1.0 - contour_strength * ink) + dye * sheen;
	ROUGHNESS = v_rough;
	METALLIC = v_metal;
	SPECULAR = mix(0.06, 0.55, 1.0 - v_rough);
	AO = v_ao;

	if (look_ambient_floor > 0.0) {
		vec3 hue = max(look_shadow_tint.rgb, vec3(0.0));
		vec3 cool = hue / max(max(hue.r, max(hue.g, hue.b)), 1e-4);
		EMISSION = cool * look_ambient_floor * (0.055 + 0.64 * ALBEDO) * (0.32 + 0.68 * facing) * (0.55 + 0.45 * v_ao);
	}
}

void light() {
	// Two-band Blue Prince soft toon response with controlled leather/metal specular accent
	float ndotl = dot(NORMAL, LIGHT);
	float wrapped = clamp((ndotl + 0.24) / 1.24, 0.0, 1.0);
	float band = soft_toon_response(wrapped);
	float response = (0.13 * wrapped + 1.02 * band) * (0.65 + 0.35 * v_ao);
	DIFFUSE_LIGHT += response * ATTENUATION * LIGHT_COLOR / PI;

	// Crisp stylized specular glint strictly for brass/silver/gold hardware & semi-matte leather
	if (v_rough < 0.72 || v_metal > 0.25) {
		vec3 h_raw = LIGHT + VIEW;
		vec3 H = length(h_raw) > 1e-4 ? normalize(h_raw) : NORMAL;
		float ndoth = max(dot(NORMAL, H), 0.0);
		float spec_pow = mix(12.0, 64.0, 1.0 - v_rough);
		float spec_step = smoothstep(0.35, 0.65, pow(max(ndoth, 1e-4), spec_pow));
		vec3 spec_tint = mix(vec3(1.0), ALBEDO, v_metal);
		SPECULAR_LIGHT += spec_tint * spec_step * mix(0.12, 0.65, max(v_metal, 1.0 - v_rough)) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
