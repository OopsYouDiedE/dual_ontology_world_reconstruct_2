shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform vec2 impact;
uniform float age = 3.0;
uniform float force = 0.0;
varying vec2 coord;
varying float ring;

void vertex() {
	coord = VERTEX.xz;
	float r = length(coord - impact);
	float front = r - age * 3.8;
	ring = exp(-front * front * 4.0) * exp(-age * 1.5) * force;
	float swell = sin(coord.x * 3.0 + TIME * 1.9) * cos(coord.y * 4.8 - TIME * 1.4);
	VERTEX.y += 0.015 * swell + ring * 0.14 * sin(front*12.0);
	VERTEX.y -= 0.18 * exp(-r*r*4.0 - age*9.0) * force;
}

void fragment() {
	vec2 p = coord * 6.0;
	float wave = sin(p.x + sin(p.y + TIME) + TIME) + cos(p.y * 1.4 + sin(p.x - TIME));
	float glint = smoothstep(1.72, 2.0, wave);
	float edge = min(3.0 - abs(coord.x), 2.5 - abs(coord.y));
	float foam = max(1.0 - smoothstep(0.01, 0.075, edge), ring * smoothstep(0.0, 1.0, wave));
	ALBEDO = mix(vec3(0.015, 0.27, 0.36), vec3(0.65, 0.95, 1.0), foam + 0.18*glint);
	ROUGHNESS = 0.22;
	SPECULAR = 0.45;
	ALPHA = 0.65 + 0.25 * foam;
}
