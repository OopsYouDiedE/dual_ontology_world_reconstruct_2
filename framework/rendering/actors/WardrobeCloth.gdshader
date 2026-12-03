shader_type spatial;
render_mode cull_disabled, specular_disabled;

#define EXPEDITION_CUSTOM_LIGHT
#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

global uniform float look_ambient_floor;
global uniform vec4 look_shadow_tint;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool double_sided = false;
uniform float contour_strength : hint_range(0.0, 0.65) = 0.36;
uniform float contour_width : hint_range(0.04, 0.45) = 0.24;

void fragment() {
	if (!FRONT_FACING && !double_sided) {
		discard;
	}
	vec3 dye = base_color.rgb * texture(base_texture, UV).rgb;
	// Ink sits inside the silk/wool silhouette and the edge of steep folds.
	// Screen-derivative smoothing keeps it stable at shoulder-camera distance.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float transition = clamp(fwidth(facing), 0.018, 0.09);
	float ink = 1.0 - smoothstep(contour_width - transition, contour_width + transition, facing);
	ALBEDO = dye * (1.0 - contour_strength * ink);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (look_ambient_floor > 0.0) {
		vec3 hue = max(look_shadow_tint.rgb, vec3(0.0));
		vec3 cool = hue / max(max(hue.r, max(hue.g, hue.b)), 1e-4);
		EMISSION = cool * look_ambient_floor * (0.055 + 0.64 * ALBEDO) * (0.32 + 0.68 * facing);
	}
}

void light() {
	// Band the cloth response. Keep actual lantern distance falloff continuous.
	float wrapped = clamp((dot(NORMAL, LIGHT) + 0.24) / 1.24, 0.0, 1.0);
	float band = soft_toon_response(wrapped);
	float response = 0.13 * wrapped + 1.02 * band;
	DIFFUSE_LIGHT += response * ATTENUATION * LIGHT_COLOR / PI;
}
