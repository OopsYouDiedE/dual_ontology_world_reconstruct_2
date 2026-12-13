shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;

// Only the back faces of a tight bounding box run the integration. The
// camera may be inside the beam. The first opaque surface stops the ray.
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float density;
uniform vec2 opening;
uniform vec2 spread;
uniform vec3 half_box;
varying vec3 eye;
varying vec3 exit_point;

void vertex() {
	eye = inverse(MODELVIEW_MATRIX)[3].xyz;
	exit_point = VERTEX;
}

void fragment() {
	vec3 ray = normalize(exit_point - eye);
	vec3 near_plane = (-sign(ray) * half_box - eye) / (ray + vec3(1e-7));
	float start = max(0.0, max(max(near_plane.x, near_plane.y), near_plane.z));
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, depth));
	vec4 surface = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float stop = min(length(exit_point - eye), length(surface.xyz) / max(surface.w, 1e-6));
	float ds = max(0.0, stop - start) / 12.0;
	float total = 0.0;
	for (int i = 0; i < 12; ++i) {
		vec3 p = eye + ray * (start + (float(i) + 0.5) * ds);
		float d = half_box.z - p.z;
		vec2 extent = max(opening + spread * d, vec2(0.01));
		vec2 q = abs(p.xy / extent);
		// A feathered aperture, with a brighter centre and no visible end cap.
		float edge = 1.0 - smoothstep(0.36, 1.0, max(q.x, q.y));
		float fade = 1.0 - smoothstep(half_box.z, 2.0 * half_box.z, d);
		total += edge * fade * smoothstep(0.0, 0.055, d) / (1.0 + 0.65*d + 0.3*d*d);
	}
	ALBEDO = tint;
	ALPHA = 1.0 - exp(-density * total * ds);
}
