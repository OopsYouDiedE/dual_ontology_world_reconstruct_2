shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Art-directed 2D-style gouache & graphic cast-shadow environment shader.
// Follows Edward Hopper / Disco Elysium / Blue Prince lighting principles:
//   - Calm, flat-bristle gouache plaster texture (NO cloudy Perlin blotches)
//   - Smooth, atmospheric radial light falloff on flat walls (NO ugly concentric bullseye rings!)
//   - Crisp, graphic architectural cast shadows & form planes with cool hue-shifted shadow tint
//   - Subtle floor/ceiling vertical AO grounding & grazing walnut floorboard sheen
// Compatible with both Godot 4.7 Forward+ and Compatibility (OpenGL3 / llvmpipe).

uniform sampler2D gouache_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_gouache_tex = false;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.32, 0.42, 0.58, 1.0);
uniform float tex_scale : hint_range(0.1, 4.0) = 0.42;

// Vertical room gradient (subtle darkening at baseboard & ceiling cornice)
uniform float room_height : hint_range(1.5, 6.0) = 2.8;
uniform float floor_ao_height : hint_range(0.0, 1.5) = 0.48;
uniform float ceiling_ao_height : hint_range(0.0, 1.5) = 0.62;
uniform float vertical_ao_strength : hint_range(0.0, 0.5) = 0.24;

// Optional dark walnut floorboards
uniform bool is_wood_floor = false;
uniform float plank_width : hint_range(0.08, 0.5) = 0.18;
uniform float floor_sheen : hint_range(0.0, 0.6) = 0.26;
uniform float base_roughness : hint_range(0.2, 1.0) = 0.92;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_paint_var;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = abs(v_world_normal);
	vec2 wuv = (wn.y > 0.65)
		? v_world_pos.xz
		: ((wn.x > wn.z) ? v_world_pos.zy : v_world_pos.xy);

	vec3 col = base_color.rgb;
	v_paint_var = 0.5;
	if (use_gouache_tex) {
		vec3 tex_col = texture(gouache_tex, wuv * tex_scale).rgb;
		col *= tex_col;
		v_paint_var = dot(tex_col, vec3(0.299, 0.587, 0.114));
	}

	float rough = base_roughness;
	if (is_wood_floor) {
		float px = v_world_pos.x / max(plank_width, 0.05);
		float plank_id = floor(px);
		float seam_x = abs(fract(px) - 0.5);
		float seam_mask = smoothstep(0.465, 0.496, seam_x);
		float plank_rand = hash21(vec2(plank_id, 13.7));
		float pz = (v_world_pos.z + plank_rand * 2.4) * 0.38;
		float butt = smoothstep(0.488, 0.50, abs(fract(pz) - 0.5));
		col *= mix(0.86, 1.12, plank_rand);
		col *= 1.0 - max(seam_mask * 0.36, butt * 0.22);
		rough = mix(0.44, 0.70, plank_rand);
		v_paint_var = plank_rand;
	} else if (wn.y < 0.65) {
		float h = clamp(v_world_pos.y, 0.0, room_height);
		float bot_ao = smoothstep(0.0, max(floor_ao_height, 0.05), h);
		float top_ao = smoothstep(0.0, max(ceiling_ao_height, 0.05), room_height - h);
		col *= mix(1.0 - vertical_ao_strength, 1.0, bot_ao * top_ao);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = is_wood_floor ? 0.36 : 0.06;
}

void light() {
	// Keep distance falloff smooth & continuous (zero concentric target rings on flat walls!),
	// while stylizing form-turn & cast-shadow transitions with hue-shifted cool shadow pigment.
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	float form_cut = mix(ndotl, smoothstep(0.04, 0.38, ndotl), 0.55);
	float lit_val = form_cut * ATTENUATION;

	// Crisp pigment transition from shadow into light, subtly textured by the gouache brush value
	float shd_mix = clamp(lit_val * 1.15, 0.0, 1.0);
	vec3 lit_col = LIGHT_COLOR * lit_val / PI;
	vec3 shd_fill = shadow_tint.rgb * LIGHT_COLOR * 0.08 * smoothstep(0.0, 0.15, ATTENUATION) / PI;
	DIFFUSE_LIGHT += mix(shd_fill, lit_col, shd_mix);

	// Soft painterly grazing sheen streak across walnut floorboards
	if (is_wood_floor && floor_sheen > 0.001) {
		vec3 hvec = normalize(LIGHT + VIEW);
		float ndoth = max(dot(NORMAL, hvec), 0.0);
		float spec = smoothstep(0.68, 0.88, pow(ndoth, 9.0));
		SPECULAR_LIGHT += LIGHT_COLOR * spec * floor_sheen * ATTENUATION * (0.65 + 0.35 * v_paint_var);
	}
}
