shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform vec2 impact;
uniform float age = 3.0;
uniform float force = 0.0;
varying vec2 coord;
varying float ring;
varying float froth;

void vertex() {
	coord = VERTEX.xz;
	float r = length(coord - impact);
	float front = r - age * 3.8;
	float aft = front + 0.52;
	ring = (exp(-front * front * 11.0) + 0.46 * exp(-aft * aft * 16.0)) * exp(-age * 1.35) * force;
	float crown = r - 0.32 - age * 1.6;
	froth = exp(-crown * crown * 18.0) * exp(-age * 2.6) * force;
	float swell = sin(coord.x * 3.0 + TIME * 1.9) * cos(coord.y * 4.8 - TIME * 1.4);
	VERTEX.y += 0.015 * swell + ring * 0.14 * sin(front*12.0);
	VERTEX.y += 0.24 * froth * (1.0 + swell * 0.55);
	VERTEX.y -= 0.18 * exp(-r*r*4.0 - age*9.0) * force;
}

void fragment() {
	vec2 p = coord * 6.0;
	float wave = sin(p.x + sin(p.y + TIME) + TIME) + cos(p.y * 1.4 + sin(p.x - TIME));
	float glint = smoothstep(1.72, 2.0, wave);
	float edge = min(3.0 - abs(coord.x), 2.5 - abs(coord.y));
	float crest = ring * (0.45 + 0.55 * smoothstep(-0.6, 1.0, wave));
	float foam = max(1.0 - smoothstep(0.01, 0.075, edge), min(1.0, crest + froth));
	ALBEDO = mix(vec3(0.015, 0.27, 0.36), vec3(0.65, 0.95, 1.0), foam + 0.18*glint);
	ROUGHNESS = 0.22;
	SPECULAR = 0.45;
	ALPHA = 0.65 + 0.25 * foam;
}
