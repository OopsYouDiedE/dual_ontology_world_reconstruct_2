shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;

// =============================================================================
// StylizedOutline.gdshader
// Inverted-hull ink outline (cull_front + unshaded)
// - Local thickness modulated by vertex color COLOR.g
// - Deep colored ink line: base_color * 0.28 (with optional albedo texture tint)
// - Camera-distance adaptive thickness, 100% consistent across Forward+ and OpenGL3
// =============================================================================

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap;
uniform bool use_albedo_texture = false;
uniform float outline_color_scale : hint_range(0.05, 1.0) = 0.28;
uniform float outline_width : hint_range(0.0, 0.05) = 0.0032;
uniform float min_distance : hint_range(0.1, 10.0) = 1.2;
uniform float max_distance : hint_range(1.0, 60.0) = 16.0;
uniform float distance_scale : hint_range(0.0, 1.5) = 0.45;
uniform bool use_vertex_color_width = true;

void vertex() {
	float cam_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float safe_min = max(min_distance, 0.001);
	float max_ratio = max(max_distance / safe_min, 1.0);
	float dist_ratio = clamp(cam_dist / safe_min, 1.0, max_ratio);
	float dist_factor = mix(1.0, dist_ratio, distance_scale);
	float local_width = use_vertex_color_width ? COLOR.g : 1.0;

	VERTEX += normalize(NORMAL) * (outline_width * dist_factor * local_width);
}

void fragment() {
	vec3 tint = base_color.rgb;
	if (use_albedo_texture) {
		tint *= texture(albedo_texture, UV).rgb;
	}
	ALBEDO = tint * outline_color_scale;
}
