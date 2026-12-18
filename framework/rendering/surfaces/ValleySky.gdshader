shader_type sky;
uniform vec3 horizon : source_color = vec3(0.99,0.84,0.67);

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
	vec3 blue = mix(vec3(0.17,0.65,1.18),vec3(0.025,0.16,0.55),smoothstep(0.12,0.87,h));
	vec3 day = mix(horizon * 1.45,blue,smoothstep(-0.10,0.31,h));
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
		vec3 cloud = mix(vec3(0.65,0.77,1.08),vec3(2.55,2.08,1.63),billow);
		cloud += vec3(1.7,1.35,0.75) * (1.0 - smoothstep(0.57,0.596,shape));
		day = mix(day,cloud,edge * smoothstep(0.01,0.16,h));
	}
	// Atmospheric perspective: three receding ridges, sampled on a circle so
	// the distant skyline is continuous through 360 degrees of camera yaw.
	if (!AT_CUBEMAP_PASS && h < 0.27 && h > -0.48) {
		vec2 az = normalize(EYEDIR.xz);
		for (int i = 0; i < 3; i++) {
			float layer = float(i);
			vec2 q = az * (4.3 + layer * 1.7) + 9.4 * layer;
			float ridge = 0.17 * noise2d(q) + 0.07 * noise2d(q*3.2) + 0.023 * noise2d(q*12.0);
			ridge += 0.008 * noise2d(q * 44.0) - layer * 0.070;
			float crest = 1.0 - smoothstep(ridge-0.003,ridge+0.001,h);
			float veil = smoothstep(0.0,0.22,ridge-h);
			vec3 rock = mix(vec3(0.57,0.66,0.83),vec3(0.105,0.26,0.38),layer*0.5);
			vec3 haze = mix(vec3(0.91,0.84,0.81),vec3(0.51,0.68,0.82),layer*0.5);
			day = mix(day,mix(rock,haze,veil),crest);
		}
	}
	COLOR = mix(vec3(0.43,0.57,0.72),day,smoothstep(-0.46,-0.16,h));
}
