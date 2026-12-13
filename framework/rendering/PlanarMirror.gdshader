shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform vec2 dimensions = vec2(1.0);
varying vec2 plane_uv;
varying float front;

void vertex() {
	plane_uv = vec2(0.5) + VERTEX.xy * vec2(1.0, -1.0) / dimensions;
	front = -NORMAL.z;
}

void fragment() {
	vec3 backing = vec3(0.14, 0.12, 0.09);
	vec3 silver = texture(reflection, plane_uv).rgb * vec3(0.90, 0.94, 0.96);
	ALBEDO = front > 0.99 ? silver : backing;
}
