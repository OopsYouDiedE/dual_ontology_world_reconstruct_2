#define EXPEDITION_CUSTOM_LIGHT
#include "res://framework/rendering/surfaces/SoftToonLight.gdshaderinc"

void light() {
	// Wrap the street key across painted details instead of shadowing them twice.
	float ndl = clamp((dot(NORMAL,LIGHT) + 0.42) / 1.42, 0.0, 1.0);
	float band = soft_toon_response(ndl);
	DIFFUSE_LIGHT += mix(0.22,0.92,band) * ATTENUATION * LIGHT_COLOR / PI;
}
