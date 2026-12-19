shader_type spatial;
#include "res://framework/rendering/surfaces/DistrictFinish.gdshaderinc"
uniform bool night = false;
varying vec3 ambient_tint;
void vertex() {
	ambient_tint = night ? vec3(0.005, 0.008, 0.020) : vec3(0.012, 0.018, 0.026);
}
void fragment() {
	vec3 glow;
	ALBEDO = district_finish(UV, UV2, COLOR.rgb * COLOR.rgb, night, glow);
	ROUGHNESS = 0.92;
	EMISSION = glow + ambient_tint;
}
