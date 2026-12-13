shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_nearest;

void fragment() {
	vec3 scene = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float luma = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(luma), 1.0);
}
