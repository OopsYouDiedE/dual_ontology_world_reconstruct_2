shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
// Three finite basin planes dissolve at their edges; brush islands stay put
// in world space instead of following the camera or swimming over the route.
uniform bool night = false;
uniform float opacity = 0.7;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float value(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031,0.1099,0.13787));
	a += dot(a,a.yzx + 21.3);
	return fract((a.x+a.y)*a.z);
}
float patch_noise(vec2 p) {
	vec2 i = floor(p), f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(value(i),value(i+vec2(1,0)),f.x),mix(value(i+vec2(0,1)),value(i+1.0),f.x),f.y);
}
void fragment() {
	vec2 q = world.xz * vec2(0.044,0.07) + world.y;
	float mist = patch_noise(q) * 0.60 + patch_noise(q * 2.4) * 0.28 + patch_noise(q * 6.1) * 0.12;
	float bank = smoothstep(0.46,0.52,mist);
	vec2 border = min(UV, 1.0 - UV);
	ALBEDO = mix(vec3(0.32,0.49,0.69),vec3(1.40,1.24,1.07), 0.60 * mist + 0.40 * bank);
	if (night) { ALBEDO *= vec3(0.033,0.059,0.132); }
	ALPHA = opacity * smoothstep(0.0,0.24,min(border.x, border.y)) * (0.57 + 0.43 * bank);
}
