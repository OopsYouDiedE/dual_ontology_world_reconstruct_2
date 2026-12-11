shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// A real sheet of paper for the desk kit (note, folded letter): one subdivided plane whose shape
// comes from a few physical terms, lit by the same look ramp as LookToon (global uniforms):
//   fold   the crease where the sheet was folded and opened again (edges lift, crease stays low)
//   curl   corners lifting off the desk (paper remembers being rolled)
//   bow    a held sheet bowing across its width (thumbs at the side edges)
//   flex   the dynamic bend along its length: the sheet flutters when lifted, turned, set down
//          (the prop drives it with a damped spring from its own motion)
// Surface: warm matte (roughness 0.94, no specular), long fibres + faint laid lines, a softened
// crease line, slightly aged edges, ink from a texture (alpha = ink) that bends with the sheet,
// and translucency: light from behind glows through and the writing shows through, mirrored.
// docs/design/desk-calibration-level.md §2.1.

global uniform float look_ramp_smoothness;
global uniform vec4 look_shadow_tint;
global uniform float look_shadow_floor;

uniform vec2 size = vec2(0.148, 0.210);
uniform vec4 albedo : source_color = vec4(0.918, 0.882, 0.8, 1.0);
uniform vec4 back_albedo : source_color = vec4(0.9, 0.862, 0.78, 1.0);
uniform sampler2D ink_tex : source_color, filter_linear_mipmap;
uniform bool use_ink = false;
uniform sampler2D reverse_ink_tex : source_color, filter_linear_mipmap;
uniform bool use_reverse_ink = false;
uniform vec4 ink_color : source_color = vec4(0.165, 0.118, 0.09, 1.0);
// Fold: crease along local x at z = fold_z (m); fold_lift = edge rise per metre from the crease.
uniform float fold_z = 0.0;
uniform float fold_lift = 0.0;
uniform float curl = 0.0;
uniform float bow = 0.0;
uniform float flex = 0.0;
uniform float fibre = 0.06;
uniform float laid = 0.025;
uniform float edge_age = 0.10;
uniform float translucency = 0.45;
uniform float shadow_floor_scale = 2.15;
uniform float ink_bleed_amount : hint_range(0.0, 1.0) = 0.0;
uniform float highlight = 0.0;

varying vec2 sheet;  // -1..1 across (x) and along (z)

float shape(vec2 p) {
	vec2 h = size * 0.5;
	vec2 q = p / h;
	float y = fold_lift * abs(p.y - fold_z);
	float c = clamp(abs(q.x) * abs(q.y), 0.0, 1.0);
	y += curl * c * c * c;
	y += bow * (1.0 - q.x * q.x);
	y += flex * q.y * q.y;
	return y;
}

void vertex() {
	vec2 p = VERTEX.xz;
	sheet = p / (size * 0.5);
	float e = 0.0015;
	float y = shape(p);
	float dx = (shape(p + vec2(e, 0.0)) - shape(p - vec2(e, 0.0))) / (2.0 * e);
	float dz = (shape(p + vec2(0.0, e)) - shape(p - vec2(0.0, e))) / (2.0 * e);
	VERTEX.y += y;
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
	TANGENT = normalize(vec3(1.0, dx, 0.0));
	BINORMAL = normalize(vec3(0.0, dz, 1.0));
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 mm = (sheet * 0.5 + 0.5) * size * 1000.0;  // millimetres on the sheet
	// Long fibres (stretched along the machine direction) and faint laid lines every 1.1 mm.
	// Anti-alias the 1.1 mm laid lines via fwidth so distant sheets never shimmer.
	float fib = vnoise(mm * vec2(0.9, 0.12)) * 0.6 + vnoise(mm * vec2(3.1, 0.5)) * 0.4;
	float laid_period = mm.y / 1.1;
	float laid_aa = 1.0 - smoothstep(0.25, 0.75, fwidth(laid_period));
	float lines = 0.5 + 0.5 * sin(laid_period * 6.2832) * laid_aa;
	vec3 base = FRONT_FACING ? albedo.rgb : back_albedo.rgb;
	base *= 1.0 - fibre * (fib - 0.5) * 2.0 - laid * lines;
	// Aged edges: a warm, slightly darker band 4 mm in from each edge.
	vec2 edge_mm = (1.0 - abs(sheet)) * size * 500.0;
	float edge = 1.0 - smoothstep(0.0, 4.0, min(edge_mm.x, edge_mm.y));
	base *= mix(vec3(1.0), vec3(0.93, 0.86, 0.74), edge * edge_age * 3.0);
	// The crease: a soft 0.6 mm valley line where the fibres were broken.
	if (fold_lift > 0.0) {
		float zc = (sheet.y * 0.5 * size.y) - fold_z;
		base *= 1.0 - 0.10 * exp(-pow(zc * 1000.0 / 0.6, 2.0));
	}
	vec2 uv = UV;
	float ink = 0.0;
	if (FRONT_FACING) {
		if (use_ink) {
			ink = texture(ink_tex, uv).a;
		}
	} else {
		if (use_reverse_ink) {
			ink = texture(reverse_ink_tex, vec2(1.0 - uv.x, uv.y)).a;
		} else if (use_ink) {
			ink = texture(ink_tex, uv).a * 0.18;
		}
	}
	if (ink_bleed_amount > 0.0) {
		float n = vnoise(mm * 0.8);
		ink = max(ink, ink_bleed_amount * smoothstep(0.55, 0.9, n) * 0.6);
	}
	ALBEDO = mix(base, ink_color.rgb, ink);
	ROUGHNESS = mix(0.94, 0.7, ink);
	SPECULAR = 0.0;
	METALLIC = 0.0;
	// Paper keeps its own warmth in shadow: the floor leans to the sheet's colour, only a third cold.
	vec3 tint = mix(ALBEDO / max(max(ALBEDO.r, ALBEDO.g), max(ALBEDO.b, 1e-4)),
		look_shadow_tint.rgb / max(max(look_shadow_tint.r, look_shadow_tint.g), max(look_shadow_tint.b, 1e-4)), 0.33);
	float rim_v = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	EMISSION = tint * look_shadow_floor * shadow_floor_scale * (0.35 + 0.65 * ALBEDO)
		+ vec3(1.0, 0.72, 0.32) * highlight * (0.08 + 0.9 * rim_v);
}

float ramp(float l) {
	float w = max(look_ramp_smoothness * 1.4, 0.004);
	return 0.42 * smoothstep(0.22 - w, 0.22 + w, l) + 0.58 * smoothstep(0.56 - w, 0.56 + w, l);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += ramp(max(ndl, 0.0)) * ATTENUATION * LIGHT_COLOR / PI;
	// Light from behind passes through the sheet: soft, warm, never banded.
	DIFFUSE_LIGHT += max(-ndl, 0.0) * translucency * 0.55 * ATTENUATION * LIGHT_COLOR / PI;
}
