// UV is in bays, not metres. UV2.x: ashlar foundation / facade / roof.
// The house number varies lit rooms without temporal jitter or a point light per window.
float df_hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1099, 0.13787));
	a += dot(a, a.yzx + 21.3);
	return fract((a.x + a.y) * a.z);
}

vec3 district_finish(vec2 bay, vec2 kind, vec3 pigment, bool night, out vec3 light) {
	vec2 aa = clamp(fwidth(bay) * 0.6, vec2(0.002), vec2(0.19));
	light = vec3(0.0);
	if (kind.x < 0.5) {
		vec2 joint = fract(bay*vec2(1.8, 5.0));
		vec2 f_aa = clamp(fwidth(bay) * 0.6, vec2(0.0), vec2(0.2));
		float seam_aa = clamp(max(f_aa.x, f_aa.y) * 2.0, 0.0, 0.08);
		float seam = smoothstep(0.90 - seam_aa, 1.0, max(joint.x, joint.y)) * (1.0 - smoothstep(0.10, 0.19, max(f_aa.x, f_aa.y)));
		return pigment * (0.68 + 0.17 * smoothstep(0.1,0.2,fract(bay.x)) - seam*0.18);
	}
	if (kind.x > 1.5) {
		return pigment * (0.72 + 0.24*smoothstep(0.1,0.4,fract(bay.x*6.0)));
	}
	vec2 p = abs(fract(bay)-0.5);
	float room = df_hash(floor(bay) + floor(kind.y + 0.5));
	vec2 inset = 1.0 - smoothstep(vec2(0.257,0.29)-aa, vec2(0.257,0.29)+aa, p);
	float pane = inset.x * inset.y * (0.4+0.6*smoothstep(0.012,0.039,p.x));
	float band = smoothstep(0.415,0.436,p.y);
	vec3 wall = mix(pigment,vec3(0.72,0.62,0.46),band*0.68);
	wall *= 1.0-0.50*smoothstep(0.44,0.47,p.x);
	if (night) {
		vec3 warm = mix(vec3(0.51,0.19,0.08),vec3(2.20,1.04,0.33),room);
		light = warm * (pane+0.06*(1.0-smoothstep(0.25,0.50,length(p)))) * smoothstep(0.44,0.73,room);
	}
	return mix(wall,vec3(0.045,0.083,0.14),pane);
}
