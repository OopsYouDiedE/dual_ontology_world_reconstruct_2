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
uniform vec3 fibre : source_color = vec3(0.87, 0.72, 0.45);
uniform vec3 tracer : source_color = vec3(0.19, 0.37, 0.35);

void vertex() {
	float t = VERTEX.y + 0.5;
	float envelope = 4.0 * t * (1.0 - t);
	float angle = 14.0 * t - phase;
	vec3 bend = bow + side * sin(angle) * wave;
	vec3 p = span * t + bend * envelope;
	vec3 tangent = normalize(span + bend * (4.0 - 8.0 * t) + side * (14.0 * wave * cos(angle) * envelope));
	vec3 y = normalize(cross(side, tangent));
	vec3 x = normalize(cross(tangent, y));
	vec3 radial = normalize(x * VERTEX.x + y * VERTEX.z);
	NORMAL = radial;
	VERTEX = p + radial * 0.019;
	UV.y = length(span) * t - turn;
}

void fragment() {
	float strand = UV.x * 3.0 + UV.y * 5.0;
	float rib = cos(strand * TAU);
	float thread = smoothstep(0.68, 0.85, sin(strand * TAU / 3.0));
	ALBEDO = mix(fibre, tracer, thread) * (0.84 + 0.16 * rib);
	ROUGHNESS = 0.79;
	EMISSION = ALBEDO * 0.14;
}
