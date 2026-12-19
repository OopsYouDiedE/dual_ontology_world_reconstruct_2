shader_type sky;
uniform bool night = false;
uniform vec3 horizon : source_color = vec3(0.84, 0.76, 0.62);
uniform vec3 moon_dir = vec3(0.7488, 0.5299, 0.3981);

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1099, 0.13787));
	a += dot(a, a.yzx + 21.3);
	return fract((a.x + a.y) * a.z);
}
float noise2d(vec2 p) {
	vec2 i = floor(p), f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y);
}
void sky() {
	float h = EYEDIR.y;
	vec2 stars_all = vec2(0.0);
	float star_aa = 0.26;
	// 1900 Sichuan basin overcast slate-teal zenith fading into coal-parchment river haze
	vec3 zenith_day = mix(vec3(0.32, 0.44, 0.52), vec3(0.14, 0.24, 0.34), smoothstep(0.10, 0.85, h));
	vec3 day = mix(horizon * 1.12, zenith_day, smoothstep(-0.08, 0.34, h));
	if (night) {
		day = mix(horizon * 0.72, vec3(0.028, 0.044, 0.098), smoothstep(-0.09, 0.52, h));
		stars_all = EYEDIR.xz * 168.0 / (max(h, 0.0) + 0.34);
		star_aa = max(0.26, length(fwidth(stars_all)) * 0.75);
	}
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		// Layered Sichuan stratus bands rather than crisp modern cumulus
		vec2 p = EYEDIR.xz * vec2(2.1, 3.1) / (h + 0.24) + vec2(3.4, 7.5);
		float shape = 0.0;
		float amount = 0.55;
		for (int i = 0; i < 5; i++) {
			shape += noise2d(p) * amount;
			p = mat2(vec2(1.77, 1.13), vec2(-1.13, 1.77)) * p;
			amount *= 0.49;
		}
		float edge = smoothstep(0.44, 0.62, shape);
		float billow = smoothstep(0.56, 0.74, shape + 0.032 * h);
		vec3 cloud = mix(vec3(0.55, 0.54, 0.50), vec3(0.92, 0.85, 0.74), billow);
		cloud += vec3(0.22, 0.18, 0.12) * (1.0 - smoothstep(0.46, 0.58, shape));
		if (night) {
			vec2 stars = stars_all;
			vec2 cell = floor(stars);
			vec2 jitter = vec2(hash(cell), hash(cell + 9.0)) * 0.74 + 0.13;
			float pin = 1.0 - smoothstep(0.0, star_aa, length(fract(stars) - jitter));
			float star_mag = 0.45 + 0.85 * hash(cell + 51.0) * hash(cell + 73.0);
			day += vec3(0.95, 1.08, 1.45) * step(0.984, hash(cell + 30.0)) * star_mag * pin * smoothstep(0.14, 0.65, h);
			float moon = distance(EYEDIR, moon_dir / max(length(moon_dir), 1e-4));
			day += vec3(0.20, 0.28, 0.44) * exp(-moon * 7.5);
			float maria = noise2d(EYEDIR.xy * 52.0) * 0.52 + noise2d(EYEDIR.yz * 88.0) * 0.48;
			day += mix(vec3(2.25, 2.02, 1.65), vec3(1.05, 1.08, 1.14), smoothstep(0.55, 0.64, maria)) * (1.0 - smoothstep(0.060, 0.063, moon));
			cloud = mix(vec3(0.052, 0.072, 0.125), vec3(0.075, 0.098, 0.165), billow);
			cloud += vec3(0.042, 0.058, 0.095) * (1.0 - smoothstep(0.48, 0.60, shape));
			edge *= 0.82 * smoothstep(0.07, 0.22, moon);
		}
		day = mix(day, cloud, edge * smoothstep(0.01, 0.18, h));
	}
	// Atmospheric perspective: four receding Sichuan/Chongqing mountain ridges across 360 deg
	if (!AT_CUBEMAP_PASS && h < 0.32 && h > -0.48) {
		float az_len = length(EYEDIR.xz);
		vec2 az = az_len > 1e-4 ? EYEDIR.xz / az_len : vec2(1.0, 0.0);
		for (int i = 0; i < 4; i++) {
			float layer = float(i);
			float frac = layer / 3.0;
			vec2 q = az * (3.8 + layer * 1.55) + 9.4 * layer;
			float n32 = noise2d(q * 3.2);
			float ridge_base = 0.18 * noise2d(q) + 0.05 * n32 - layer * 0.056;
			float ridge = ridge_base + 0.02 * n32 + 0.022 * noise2d(q * 12.0) + 0.008 * noise2d(q * 44.0);
			float crest = 1.0 - smoothstep(ridge - 0.003, ridge + 0.001, h);
			float veil = smoothstep(0.0, 0.22, ridge_base - h);
			vec3 rock = mix(vec3(0.56, 0.58, 0.60), vec3(0.16, 0.24, 0.29), frac);
			vec3 haze = mix(vec3(0.84, 0.78, 0.68), vec3(0.52, 0.58, 0.62), frac);
			if (night) {
				rock *= vec3(0.22, 0.26, 0.38);
				haze *= vec3(0.22, 0.26, 0.40);
			}
			vec3 bank = night ? vec3(0.058, 0.086, 0.155) : vec3(0.54, 0.56, 0.58);
			day = mix(day, mix(mix(rock, haze, veil), bank, 1.0 - smoothstep(-0.20, 0.025, h)), crest);
		}
	}
	COLOR = mix(night ? vec3(0.028, 0.048, 0.102) : vec3(0.46, 0.49, 0.52), day, smoothstep(-0.46, -0.16, h));
}
