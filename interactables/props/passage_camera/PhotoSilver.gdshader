shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Convert illumination as well as the original surface colour. A copied sphere
// stays silver even under a warm lamp outside the photograph.
uniform float tone : hint_range(0.0, 1.0) = 0.5;
uniform float glow = 0.0;
uniform float shine = 0.0;
uniform sampler2D detail : source_color, hint_default_white;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

void fragment() {
	float value = tone * dot(texture(detail, UV).rgb, LUMA);
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	ALBEDO = vec3(value);
	ROUGHNESS = 0.74;
	EMISSION = vec3(value * (0.28 + 0.09 * NORMAL.y) + glow + rim * (0.025 + 0.08 * shine));
}

void light() {
	float diffuse = max(dot(NORMAL, LIGHT), 0.0);
	float intensity = dot(LIGHT_COLOR, LUMA) * ATTENUATION / PI;
	float glint = pow(max(dot(normalize(LIGHT + VIEW), NORMAL), 0.0), 32.0) * shine;
	DIFFUSE_LIGHT += vec3(diffuse * intensity);
	SPECULAR_LIGHT += vec3(glint * intensity);
}
