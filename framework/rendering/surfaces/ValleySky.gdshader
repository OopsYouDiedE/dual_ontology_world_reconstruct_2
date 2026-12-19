shader_type sky;
uniform bool night = false;
uniform vec3 horizon : source_color = vec3(0.99,0.84,0.67);
uniform vec3 moon_dir = vec3(0.7488, 0.5299, 0.3981);

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031,0.1099,0.13787));
	a += dot(a,a.yzx + 21.3);
	return fract((a.x+a.y)*a.z);
}
float noise2d(vec2 p) {
	vec2 i = floor(p), f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void sky() {
	float h = EYEDIR.y;
	vec2 stars_all = vec2(0.0);
	float star_aa = 0.26;
	vec3 blue = mix(vec3(0.17,0.65,1.18),vec3(0.025,0.16,0.55),smoothstep(0.12,0.87,h));
	vec3 day = mix(horizon * 1.45,blue,smoothstep(-0.10,0.31,h));
	if (night) {
		day = mix(horizon*0.78,vec3(0.034,0.058,0.145),smoothstep(-0.09,0.52,h));
		stars_all = EYEDIR.xz * 168.0 / (max(h, 0.0) + 0.34);
		star_aa = max(0.26, length(fwidth(stars_all)) * 0.75);
	}
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		vec2 p = EYEDIR.xz * 2.65 / (h + 0.21) + vec2(3.4,7.5);
		float shape = 0.0;
		float amount = 0.55;
		for (int i = 0; i < 5; i++) {
			shape += noise2d(p) * amount;
			p = mat2(vec2(1.77,1.13),vec2(-1.13,1.77)) * p;
			amount *= 0.49;
		}
		float edge = smoothstep(0.562,0.576,shape);
		float billow = smoothstep(0.63,0.68,shape + 0.038 * h);
		vec3 cloud = mix(vec3(0.65,0.77,1.08),vec3(1.35,1.18,1.02),billow);
		cloud += vec3(0.55,0.45,0.28) * (1.0 - smoothstep(0.568,0.610,shape));
		if (night) {
			vec2 stars = stars_all;
			vec2 cell = floor(stars);
			vec2 jitter = vec2(hash(cell),hash(cell+9.0))*0.74+0.13;
			float pin = 1.0-smoothstep(0.0,star_aa,length(fract(stars)-jitter));
			float star_mag = 0.45 + 0.85 * hash(cell + 51.0) * hash(cell + 73.0);
			day += vec3(1.14,1.4,2.1)*step(0.982,hash(cell+30.0))*star_mag*pin*smoothstep(0.12,0.62,h);
			float moon = distance(EYEDIR, moon_dir / max(length(moon_dir), 1e-4));
			day += vec3(0.24,0.41,0.71)*exp(-moon*8.0);
			float maria = noise2d(EYEDIR.xy*52.0)*0.52+noise2d(EYEDIR.yz*88.0)*0.48;
			day += mix(vec3(2.6,2.34,1.95),vec3(1.18,1.24,1.32),smoothstep(0.55,0.64,maria))*(1.0-smoothstep(0.060,0.063,moon));
			cloud = mix(vec3(0.066,0.096,0.188),vec3(0.086,0.128,0.246),billow);
			cloud += vec3(0.055,0.098,0.165)*(1.0-smoothstep(0.568,0.612,shape));
			edge *= 0.88*smoothstep(0.07,0.22,moon);
		}
		day = mix(day,cloud,edge * smoothstep(0.01,0.16,h));
	}
	// Atmospheric perspective: three receding ridges, sampled on a circle so
	// the distant skyline is continuous through 360 degrees of camera yaw.
	if (!AT_CUBEMAP_PASS && h < 0.30 && h > -0.48) {
		float az_len = length(EYEDIR.xz);
		vec2 az = az_len > 1e-4 ? EYEDIR.xz / az_len : vec2(1.0, 0.0);
		for (int i = 0; i < 3; i++) {
			float layer = float(i);
			vec2 q = az * (4.3 + layer * 1.7) + 9.4 * layer;
			float n32 = noise2d(q * 3.2);
			float ridge_base = 0.17 * noise2d(q) + 0.05 * n32 - layer * 0.070;
			float ridge = ridge_base + 0.02 * n32 + 0.023 * noise2d(q*12.0) + 0.008 * noise2d(q * 44.0);
			float crest = 1.0 - smoothstep(ridge-0.003,ridge+0.001,h);
			float veil = smoothstep(0.0,0.22,ridge_base-h);
			vec3 rock = mix(vec3(0.57,0.66,0.83),vec3(0.105,0.26,0.38),layer*0.5);
			vec3 haze = mix(vec3(0.91,0.84,0.81),vec3(0.51,0.68,0.82),layer*0.5);
			if (night) {
				rock *= vec3(0.25,0.30,0.45);
				haze *= vec3(0.25,0.30,0.47);
			}
			// A common valley haze below the ridgelines avoids vertical bands.
			vec3 bank = night ? vec3(0.076,0.120,0.232) : vec3(0.46,0.64,0.80);
			day = mix(day,mix(mix(rock,haze,veil),bank,1.0-smoothstep(-0.20,0.025,h)),crest);
		}
	}
	COLOR = mix(night ? vec3(0.034,0.062,0.142) : vec3(0.43,0.57,0.72),day,smoothstep(-0.46,-0.16,h));
}
