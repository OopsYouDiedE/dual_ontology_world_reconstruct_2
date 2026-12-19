shader_type spatial;
render_mode cull_disabled;

// A single, continuous length of laid cord. Deform a subdivided cylinder
// along the line, keeping the cross section perpendicular to its tangent.
uniform vec3 span;
uniform vec3 bow;
uniform vec3 side;
uniform float wave;
uniform float phase;
uniform float turn;
uniform float tension = 0.0;
uniform vec3 fibre : source_color = vec3(0.87, 0.72, 0.45);
uniform vec3 tracer : source_color = vec3(0.19, 0.37, 0.35);

void vertex() {
	float t = VERTEX.y + 0.5;
	float envelope = 4.0 * t * (1.0 - t);
	float angle = 14.0 * t - phase;
	float taut_vib = sin(phase * 3.4 + t * 38.0) * 0.0055 * tension * envelope;
	vec3 bend = bow * (1.0 - 0.35 * tension) + side * (sin(angle) * wave + taut_vib);
	vec3 p = span * t + bend * envelope;
	vec3 raw_t = span + bend * (4.0 - 8.0 * t) + side * (14.0 * wave * cos(angle) * envelope);
	float t_len = length(raw_t);
	vec3 tangent = t_len > 1e-4 ? raw_t / t_len : vec3(0.0, 1.0, 0.0);
	vec3 raw_y = cross(side, tangent);
	float y_len = length(raw_y);
	vec3 y = y_len > 1e-4 ? raw_y / y_len : (abs(tangent.y) < 0.9 ? normalize(cross(vec3(0.0, 1.0, 0.0), tangent)) : vec3(1.0, 0.0, 0.0));
	vec3 raw_x = cross(tangent, y);
	float x_len = length(raw_x);
	vec3 x = x_len > 1e-4 ? raw_x / x_len : vec3(0.0, 0.0, 1.0);
	vec3 raw_r = x * VERTEX.x + y * VERTEX.z;
	float r_len = length(raw_r);
	vec3 radial = r_len > 1e-4 ? raw_r / r_len : x;
	NORMAL = radial;
	VERTEX = p + radial * mix(0.019, 0.016, tension);
	UV.y = length(span) * t - turn;
}

void fragment() {
	float strand = UV.x * 3.0 + UV.y * 5.0;
	float rib = cos(strand * TAU);
	float thread = smoothstep(0.68, 0.85, sin(strand * TAU / 3.0));
	ALBEDO = mix(fibre, tracer, thread) * (0.84 + 0.16 * rib);
	ROUGHNESS = 0.79;
	EMISSION = ALBEDO * (0.14 + 0.18 * tension * thread);
}
