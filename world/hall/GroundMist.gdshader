shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Low cold mist creeping over the flagstones from under a door: two scrolling noise layers,
// densest at the door edge (UV.y = 0), thinning toward its reach, soft at the sides.
// NorthGateMist3D gives the material render_priority 95: after the hall's full-screen
// EssenceShift (90, which repaints the opaque scene) and before the HallInk multiply (100).

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(0.86, 0.9, 0.94, 1.0);
uniform float density = 0.42;
uniform float reach = 1.0;
uniform vec2 drift = vec2(0.02, 0.06);

void fragment() {
	vec2 uv = UV;
	float a1 = texture(noise, uv * vec2(2.2, 1.6) + TIME * drift).r;
	float a2 = texture(noise, uv * vec2(3.7, 2.4) - TIME * drift.yx * 0.7).r;
	float body = smoothstep(0.18, 1.05, a1 * 0.6 + a2 * 0.5);
	float along = 1.0 - smoothstep(0.15 * reach, reach, uv.y);
	float sides = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x);
	ALBEDO = tint.rgb;
	ALPHA = clamp(body * along * sides * density, 0.0, 0.85);
}
