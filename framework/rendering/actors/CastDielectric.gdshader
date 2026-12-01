shader_type spatial;
render_mode cull_disabled;
#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.85;
uniform bool double_sided = false;
uniform bool eye_wet_on = false;

void fragment() {
	if (!FRONT_FACING && !double_sided) {
		discard;
	}
	vec3 tex = base_color.rgb * texture(base_texture, UV).rgb;
	ALBEDO = tex;
	if (eye_wet_on) {
		ROUGHNESS = 0.05;
		SPECULAR = 0.92;
		CLEARCOAT = 0.90;
		CLEARCOAT_ROUGHNESS = 0.04;
		EMISSION = tex * 0.14;
	} else {
		ROUGHNESS = surface_roughness;
	}
}
