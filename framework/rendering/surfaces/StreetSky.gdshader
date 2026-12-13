shader_type sky;
// Stable directional noise across the zenith. The radiance cubemap uses clear
// skylight so cloud highlights don't recolour the entire room.
uniform vec3 zenith : source_color = vec3(0.315, 0.59, 0.79);
uniform vec3 horizon : source_color = vec3(0.89, 0.87, 0.78);
uniform vec3 cloud : source_color = vec3(1.0, 0.956, 0.873);
uniform vec3 ground : source_color = vec3(0.54, 0.47, 0.4);
uniform float coverage : hint_range(0.0,1.0) = 0.43;

float hash(vec2 v) {
	vec3 p = fract(v.xyx * vec3(0.1031,0.103,0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}

void sky() {
	float y = EYEDIR.y;
	vec3 day = mix(horizon, zenith, smoothstep(-0.08,0.84,y));
	if (!AT_CUBEMAP_PASS && y > 0.0) {
		vec2 p = EYEDIR.xz * 4.3 / (0.18+y) + vec2(8.7,4.5);
		float n = 0.0;
		float w = 0.53;
		for (int i = 0; i < 5; i++) {
			n += value_noise(p)*w;
			p = mat2(vec2(1.6,1.29),vec2(-1.29,1.6))*p;
			w *= 0.49;
		}
		day = mix(day, cloud*1.6, smoothstep(0.84,1.21,n+coverage)*smoothstep(0.0,0.18,y));
	}
	COLOR = mix(ground,day,smoothstep(-0.52,0.0,y));
}
