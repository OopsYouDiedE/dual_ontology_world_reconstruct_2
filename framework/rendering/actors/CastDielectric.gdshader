shader_type spatial;
render_mode cull_disabled;
#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

// Cold ambient floor (linear radiance, tinted by look_shadow_tint): 0 by default; a level's
// AcademyLook raises it so the darkest cloth and stone never fall to pure black (desk: V-02).
global uniform float look_ambient_floor;
global uniform vec4 look_shadow_tint;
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
	if (look_ambient_floor > 0.0) {
		// Facing term keeps the folds of a dark coat readable instead of a flat glow.
		vec3 cold = look_shadow_tint.rgb / max(max(look_shadow_tint.r, look_shadow_tint.g), max(look_shadow_tint.b, 1e-4));
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		EMISSION += cold * look_ambient_floor * (0.30 + 0.70 * facing) * (0.6 + 0.4 * tex);
	}
}
