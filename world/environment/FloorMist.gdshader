shader_type spatial;
// Visible floor mist (axiom III): the condensed phase of the heavy floor layer. One horizontal
// sheet of a stack; drifting value noise breaks it up so the stack reads as volume.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.93, 0.95, 0.96, 1.0);
uniform float density = 0.18;
uniform float scale = 0.45;
uniform vec2 drift = vec2(0.035, 0.02);
uniform float seed = 0.0;

varying vec3 world_pos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Rotated octaves hide the lattice of value noise.
	mat2 r = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	vec2 p = world_pos.xz * scale + TIME * drift;
	float n = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		n += noise(p) * amp;
		p = r * p * 2.03 + 11.3;
		amp *= 0.5;
	}
	ALBEDO = tint.rgb;
	ALPHA = clamp(density * smoothstep(0.2, 0.75, n), 0.0, 1.0);
}
