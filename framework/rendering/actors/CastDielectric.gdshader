shader_type spatial;
render_mode cull_disabled;
#define EXPEDITION_CUSTOM_LIGHT
#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

// Cold ambient floor (linear radiance, tinted by look_shadow_tint): 0 by default; a level's
// AcademyLook raises it so the darkest cloth and stone never fall to pure black (desk: V-02).
global uniform float look_ambient_floor;
global uniform vec4 look_shadow_tint;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.85;
uniform sampler2D relief_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.0;
uniform bool double_sided = false;
uniform bool eye_wet_on = false;
uniform float ambient_floor_scale : hint_range(0.0, 2.0) = 1.0;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.72;
uniform float rim_power : hint_range(1.0, 6.0) = 2.6;

void fragment() {
	if (!FRONT_FACING && !double_sided) {
		discard;
	}
	if (relief_strength > 0.0) {
		vec2 xy = (texture(relief_texture, UV).rg * 2.0 - 1.0) * relief_strength;
		float nz = sqrt(max(0.0, 1.0 - dot(xy, xy)));
		vec3 n_raw = TANGENT * xy.x + BINORMAL * xy.y + NORMAL * nz;
		NORMAL = length(n_raw) > 1e-4 ? normalize(n_raw) : NORMAL;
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
	if (look_ambient_floor > 0.0 && ambient_floor_scale > 0.0) {
		// Albedo-coupled floor keeps dark hat/hair darker than coat and never dyes warm skin blue.
		vec3 cold = look_shadow_tint.rgb / max(max(look_shadow_tint.r, look_shadow_tint.g), max(look_shadow_tint.b, 1e-4));
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		EMISSION += cold * look_ambient_floor * ambient_floor_scale * (0.28 + 0.72 * facing) * (0.12 + 0.88 * tex);
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrapped = clamp((ndl + 0.25) / 1.25, 0.0, 1.0);
	float response = soft_toon_response(wrapped);
	float att_band = 0.35 * smoothstep(0.05, 0.14, ATTENUATION)
		+ 0.35 * smoothstep(0.28, 0.38, ATTENUATION)
		+ 0.30 * smoothstep(0.62, 0.72, ATTENUATION);
	DIFFUSE_LIGHT += response * att_band * LIGHT_COLOR / PI;
	if (!eye_wet_on && rim_strength > 0.0) {
		float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float rim = pow(max(1.0 - ndv, 1e-4), rim_power) * smoothstep(-0.25, 0.35, ndl);
		// Written to SPECULAR_LIGHT so dark coat albedo does not absorb warm lantern rim light.
		SPECULAR_LIGHT += rim * rim_strength * ATTENUATION * LIGHT_COLOR / PI;
	}
}
