shader_type spatial;
#include "res://framework/rendering/surfaces/DistrictFinish.gdshaderinc"
uniform bool night = false;
varying vec3 ambient_tint;
void vertex() {
	ambient_tint = night ? vec3(0.005, 0.008, 0.020) : vec3(0.005, 0.007, 0.011);
}
void fragment() {
	vec3 glow;
	ALBEDO = district_finish(UV, UV2, COLOR.rgb * COLOR.rgb, night, glow);
	ROUGHNESS = UV2.x > 1.5 ? 0.72 : 0.90;
	EMISSION = glow + ambient_tint;
}
