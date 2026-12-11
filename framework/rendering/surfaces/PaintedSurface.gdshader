shader_type spatial;
#include "SoftToonLight.gdshaderinc"

uniform vec4 pigment : source_color = vec4(1.0);
uniform float roughness = 0.89;
uniform vec4 emission : source_color = vec4(0.0);

uniform float wall_lift = 0.0;
uniform float specular_amount = 0.5;
varying float world_y;
void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	float story_t = fract(world_y / 3.3);
	// Smoothly blend the wrap boundary at multiples of 3.3 m so tall walls have no hard brightness seam.
	float lift_t = mix(story_t, 0.0, smoothstep(0.90, 1.0, story_t));
	ALBEDO = pigment.rgb * (1.0 + wall_lift * (lift_t - 0.5));
	SPECULAR = specular_amount;
	ROUGHNESS = roughness;
	EMISSION = emission.rgb;
}
