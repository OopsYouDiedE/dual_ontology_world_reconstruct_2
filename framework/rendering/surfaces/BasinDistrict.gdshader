shader_type spatial;
#include "res://framework/rendering/surfaces/DistrictFinish.gdshaderinc"
uniform bool night = false;
varying vec3 ambient_tint;
void vertex() {
	ambient_tint = night ? vec3(0.006, 0.011, 0.030) : vec3(0.02, 0.04, 0.082);
}
void fragment() {
	vec3 glow;
	ALBEDO = district_finish(UV, UV2, COLOR.rgb*COLOR.rgb, night, glow);
	ROUGHNESS = 0.92;
	EMISSION = glow + ambient_tint;
}
