shader_type spatial;
#include "res://framework/rendering/surfaces/DistrictFinish.gdshaderinc"
uniform bool night = false;
void fragment() {
	vec3 glow;
	ALBEDO = district_finish(UV, UV2, COLOR.rgb*COLOR.rgb, night, glow);
	ROUGHNESS = 0.92;
	EMISSION = glow + (night ? vec3(0.003,0.007,0.022) : vec3(0.02,0.04,0.082));
}
