#ifndef EXPEDITION_SOFT_TOON_LIGHT
#define EXPEDITION_SOFT_TOON_LIGHT

uniform bool toon_on = true;
uniform float toon_strength = 0.86;
uniform bool clearline = false;
uniform bool two_tone = false;
uniform float stone_sheen = 0.0;

float soft_toon_response(float lambert) {
	if (toon_on && clearline) {
		return 0.46 * smoothstep(0.27, 0.30, lambert) + 0.54 * smoothstep(0.68, 0.71, lambert);
	}
	// Quantize surface response, not distance or shadow. Lantern falloff stays continuous.
	float bands = 0.28 * smoothstep(0.17, 0.25, lambert)
		+ 0.32 * smoothstep(0.42, 0.53, lambert)
		+ 0.40 * smoothstep(0.71, 0.81, lambert);
	if (two_tone) {
		bands = 0.14 * lambert + 0.72 * smoothstep(0.45, 0.51, lambert);
	}
	return toon_on ? mix(lambert, bands, toon_strength) : lambert;
}

#ifndef EXPEDITION_CUSTOM_LIGHT
void light() {
	float lambert = max(dot(NORMAL, LIGHT), 0.0);
	float response = soft_toon_response(lambert);
	float att = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		att = 0.35 * smoothstep(0.05, 0.14, ATTENUATION)
			+ 0.35 * smoothstep(0.28, 0.38, ATTENUATION)
			+ 0.30 * smoothstep(0.62, 0.72, ATTENUATION);
	}
	DIFFUSE_LIGHT += response * att * LIGHT_COLOR / PI;
	if (stone_sheen > 0.0) {
		vec3 hv = LIGHT + VIEW;
		float hv_len = length(hv);
		vec3 half_vec = hv_len > 1e-4 ? hv / hv_len : NORMAL;
		float nh = dot(NORMAL, half_vec);
		if (nh > 0.0) {
			float lobe = pow(max(nh, 1e-4), 13.0);
			SPECULAR_LIGHT += stone_sheen * lobe * ATTENUATION * LIGHT_COLOR * lambert / PI;
		}
	}
}

#endif
#endif
