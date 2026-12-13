shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform vec2 impact;
uniform vec2 inlet;
uniform bool blocked = false;
uniform vec2 wave_origin;
uniform vec2 wave_dir;
uniform float wave_age = 2.0;
varying float wake;
varying float eddy;
uniform float age = 3.0;
uniform float force = 0.0;
varying vec2 coord;
varying float ring;
varying float froth;

void vertex() {
	coord = VERTEX.xz;
	vec2 relative = coord - inlet;
	float dist = length(relative);
	float angle = atan(relative.y,relative.x + 0.00001);
	float swirl = sin(3.0*angle + 17.0*dist + 5.5*TIME);
	eddy = (1.0-smoothstep(0.15,1.22,dist)) * smoothstep(-0.35,1.0,swirl);
	VERTEX.y += 0.041 * eddy - 0.084*(1.0-smoothstep(0.06,0.56,dist));
	vec2 offset = coord - wave_origin;
	float width = abs(dot(offset,vec2(wave_dir.y,-wave_dir.x)));
	float arc = dot(offset,wave_dir) + 0.38*width - wave_age*4.55;
	wake = exp(-19.0*arc*arc - width*width*0.65) * (1.0-smoothstep(0.32,0.79,wave_age));
	VERTEX.y += 0.16 * wake * cos(arc*8.0);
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
	float foam = max(1.0 - smoothstep(0.01, 0.075, edge), min(1.0, crest + froth + 0.86*wake));
	ALBEDO = mix(vec3(0.015, 0.27, 0.36), vec3(0.65, 0.95, 1.0), foam + 0.18*glint);
	ALBEDO = mix(ALBEDO, blocked ? vec3(0.75,0.26,0.095) : vec3(0.76,0.96,0.88), eddy*0.83);
	ROUGHNESS = 0.22;
	SPECULAR = 0.45;
	ALPHA = 0.65 + 0.25 * foam;
}
