shader_type spatial;
render_mode cull_disabled, blend_mix, depth_prepass_alpha;

uniform float spread = 0.0;
uniform float guard = 0.0;
uniform float flash = 0.0;
uniform float rebound = 0.0;
uniform float damage = 0.0;
uniform float wind_load = 0.0;
uniform float wind_phase = 0.0;
uniform vec3 cloth : source_color = vec3(0.108, 0.34, 0.325);
uniform vec3 binding : source_color = vec3(0.91, 0.74, 0.43);

void vertex() {
	float r = UV.y;
	float fold = 0.5 - 0.5 * cos(UV.x * 12.0 * TAU);
	float radius = mix(0.095, 1.04, spread);
	float billow = wind_load * 0.065 * r * r * spread;
	float flutter = sin(wind_phase + UV.x * 24.0 + r * 8.0) * 0.018 * wind_load * smoothstep(0.42, 1.0, r) * spread;
	VERTEX.xz *= radius * (1.0 - fold * (0.23 - 0.20 * spread));
	VERTEX.y = -mix(0.76 * r, 0.36 * r * r, spread)
		+ fold * r * (0.038 - 0.013 * spread) + 0.105 * flash * r + billow + flutter;
	NORMAL = normalize(vec3(VERTEX.x * 0.72, mix(0.048, 1.0, spread), VERTEX.z * 0.72));
}

void fragment() {
	float panel = UV.x * 12.0;
	float r = UV.y;
	float sector = floor(panel);
	float wrap = abs(fract(panel) - 0.5);
	float seam = smoothstep(0.482, 0.5, wrap);
	float hem = smoothstep(0.957, 0.966, r) + (1.0 - smoothstep(0.002, 0.006, abs(r - 0.902)));
	vec3 dye = cloth * (1.0 + 0.47 * mod(sector, 2.0) + 0.18 * sin(PI * fract(panel)));
	dye = mix(dye, binding, clamp(hem + seam * 0.52, 0.0, 1.0));
	// Each failed batten leaves a separate split along the silk's bias.
	float tear = 0.0;
	if (mod(sector, 3.0) == 1.0 && sector < damage * 3.0) {
		float cut = abs(fract(panel) - 0.42 - 0.084 * sin(32.0 * r) + 0.18 * (1.0 - r));
		float width = max(0.0, (r - 0.53) * 0.55);
		if (cut < width) { discard; }
		tear = step(0.51, r) * (1.0 - smoothstep(width + 0.006, width + 0.058, cut));
		dye = mix(dye * 0.74, vec3(0.88,0.19,0.06), tear);
	}
	float pulse = 1.0 - smoothstep(0.01, 0.18, abs(r - (1.0 - flash) * 1.35));
	vec3 glint = mix(vec3(1.0,0.21,0.045),vec3(0.56,1.0,0.77),rebound);
	ALBEDO = dye;
	EMISSION = glint * (pulse * flash * 1.35 + hem * flash + 0.24 * tear) + binding * hem * (0.1 + 0.12 * wind_load);
	ROUGHNESS = 0.81;
	// Look through the inner silk while bracing, keeping the rim readable.
	ALPHA = 1.0 - 0.68 * guard * spread * (1.0 - smoothstep(0.64,0.91,r)) * (1.0 - seam);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
