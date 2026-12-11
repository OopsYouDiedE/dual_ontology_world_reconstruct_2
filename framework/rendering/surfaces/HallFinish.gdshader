shader_type spatial;

#include "res://framework/rendering/surfaces/HallToon.gdshaderinc"

#include "res://framework/rendering/surfaces/Exposure.gdshaderinc"
// Cold ambient floor (linear radiance, tinted by look_shadow_tint): 0 by default; a level's
// AcademyLook raises it so the darkest cloth and stone never fall to pure black (desk: V-02).
global uniform float look_ambient_floor;
global uniform vec4 look_shadow_tint;
uniform bool two_editions = false;

uniform vec4 pigment : source_color = vec4(0.5, 0.54, 0.6, 1.0);
uniform float grain = 0.07;
uniform float surface_roughness = 0.8;
uniform float runner = 0.0;
uniform float wood = 0.0;
uniform float emission_gain = 0.0;
uniform float pale_wash = 0.0;
uniform float vault_fill = 0.0;
uniform bool shaft_flat = false;
// Staggered stone courses: 0 = off, 1 = floor flags in world XZ, 2 = wall ashlar in XY/ZY.
// Each block has ink-dark mortar, faint painterly grain and a slight tint variation.
uniform float flags = 0.0;
uniform vec2 flag_size = vec2(0.72, 0.56);
uniform vec4 joint_color : source_color = vec4(0.10, 0.12, 0.17, 1.0);

// Industry-standard World-Space Triplanar stylized texture pipeline (toggleable)
uniform bool use_triplanar = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float triplanar_scale = 0.42;
uniform float macro_scale = 0.09;
uniform float triplanar_detail = 0.85;
uniform float normal_strength = 0.34;

varying vec3 point_world;
varying vec3 normal_world;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.31, 0.63));
	return fract((p.x + p.y + p.z) * p.x * p.y * p.z * 97.0);
}

float field(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(i), hash(i + vec3(1,0,0)), f.x);
	float b = mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x);
	float c = mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x);
	float d = mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x);
	return mix(mix(a,b,f.y), mix(c,d,f.y), f.z);
}

vec3 triplanar_blend(vec3 wn) {
	vec3 w = pow(abs(wn), vec3(6.0));
	return w / max(w.x + w.y + w.z, 0.0001);
}

vec3 sample_triplanar(sampler2D tex, vec3 wp, vec3 w, float scale) {
	vec3 cx = texture(tex, wp.zy * scale).rgb;
	vec3 cy = texture(tex, wp.xz * scale).rgb;
	vec3 cz = texture(tex, wp.xy * scale).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

vec3 sample_triplanar_normal_world(sampler2D ntex, vec3 wp, vec3 wn, vec3 w, float scale, float strength) {
	vec3 tx = texture(ntex, wp.zy * scale).xyz * 2.0 - 1.0;
	vec3 ty = texture(ntex, wp.xz * scale).xyz * 2.0 - 1.0;
	vec3 tz = texture(ntex, wp.xy * scale).xyz * 2.0 - 1.0;
	tx.xy *= strength;
	ty.xy *= strength;
	tz.xy *= strength;
	// Whiteout-style world-space normal perturbation per projection axis
	vec3 nx = vec3(wn.x, wn.y + tx.y, wn.z + tx.x * sign(wn.x));
	vec3 ny = vec3(wn.x + ty.x, wn.y, wn.z + ty.y * sign(wn.y));
	vec3 nz = vec3(wn.x + tz.x * sign(wn.z), wn.y + tz.y, wn.z);
	return normalize(nx * w.x + ny * w.y + nz * w.z);
}

void vertex() {
	point_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 tone;
	float wash = 0.5;
	float broad = 0.5;
	float rough_out = surface_roughness;
	vec3 wp_fw = fwidth(point_world);

	if (use_triplanar) {
		vec3 wn = normalize(normal_world);
		vec3 w = triplanar_blend(wn);
		vec3 base_tex = sample_triplanar(albedo_tex, point_world, w, triplanar_scale);
		vec3 macro = sample_triplanar(macro_tex, point_world, w, macro_scale);
		wash = dot(macro, vec3(0.2126, 0.7152, 0.0722));
		broad = wash;
		// Blend neutral 1.0 toward sampled seamless texture according to triplanar_detail
		vec3 detail_mod = mix(vec3(1.0), base_tex, triplanar_detail);
		vec3 macro_mod = mix(vec3(1.0), macro, 0.65);
		tone = pigment.rgb * detail_mod * macro_mod;

		// Subtle world-space triplanar normal relief (keeps toon faces crisp while adding stone/wood tactility)
		if (normal_strength > 0.001) {
			vec3 perturbed_w = sample_triplanar_normal_world(normal_tex, point_world, wn, w, triplanar_scale, normal_strength);
			NORMAL = normalize((VIEW_MATRIX * vec4(perturbed_w, 0.0)).xyz);
		}
		// Subtle roughness variation derived from luminance of the painterly surface
		float tex_luma = dot(base_tex, vec3(0.2126, 0.7152, 0.0722));
		rough_out = clamp(surface_roughness + (0.95 - tex_luma) * 0.22, 0.18, 0.98);
	} else {
		broad = field(point_world * vec3(1.7, 1.2, 1.7));
		vec3 offset = vec3(broad * 0.51, broad * 0.29, -broad * 0.45);
		wash = field(point_world * vec3(1.40, 1.63, 1.09) + offset * 1.2);
		float mottling = 0.40 * field(point_world * 2.65 + offset) + 0.49 * wash
			+ 0.11 * field(point_world * vec3(15.0, 6.0, 15.0));
		tone = pigment.rgb * (1.0 + grain * (mottling - 0.5) * 2.0);
		float dry = field(vec3(point_world.x+point_world.y*.45,point_world.y,point_world.z-point_world.x*.24)*vec3(9.,1.6,4.)+offset);
		tone *= mix(vec3(.90,.92,1.), vec3(1.12,1.09,1.02),smoothstep(.2,.78,dry));
	}

	if (runner > 0.5) {
		float stroke = field(point_world * vec3(16.0,5.0,1.3));
		float worn = smoothstep(0.79,1.17,abs(point_world.x) + 0.043 * (broad - 0.5));
		float approach = smoothstep(2.3, 8.0, point_world.z);
		float seam = smoothstep(1.141, 1.168, abs(point_world.x));
		tone *= (0.87 + 0.11 * stroke + 0.15 * wash) * (1.0 - 0.20 * worn)
			* (1.0 - 0.31 * approach) * (1.0 - 0.58 * seam);
	}
	if (wood > 0.5 && !use_triplanar) {
		float stroke = field(point_world * vec3(8.0,0.65,47.0));
		tone *= 0.74 + 0.44 * stroke;
	}
	bool ashlar = flags > 1.5;
	if ((ashlar && abs(normal_world.y) < 0.15) || (flags > 0.5 && !ashlar && normal_world.y > 0.7)) {
		vec2 masonry = ashlar ? vec2(abs(normal_world.x) > 0.5 ? point_world.z : point_world.x, point_world.y) : point_world.xz;
		// Courses alternate narrow / wide (0.8 x and 1.2 x flag_size.y); within a course about a
		// third of the joints are left out, so stones run one or two lengths: random ashlar.
		float period = 2.0 * flag_size.y;
		float yy = mod(masonry.y, period);
		float pair = floor(masonry.y / period);
		float wide = step(0.8 * flag_size.y, yy);
		float row = pair * 2.0 + wide;
		float fy = wide > 0.5 ? (yy - 0.8 * flag_size.y) / (1.2 * flag_size.y) : yy / (0.8 * flag_size.y);
		float qx = masonry.x / flag_size.x + hash(vec3(row, 3.1, 7.7)) * 0.9 + 0.5 * mod(row, 2.0);
		vec2 q = vec2(qx, row + fy);
		vec2 cell = floor(q);
		vec2 f = vec2(fract(qx), fy);
		vec2 masonry_fw = ashlar ? vec2(abs(normal_world.x) > 0.5 ? wp_fw.z : wp_fw.x, wp_fw.y) : wp_fw.xz;
		vec2 px = max(masonry_fw / flag_size, vec2(1e-5));
		float jw = (ashlar ? 0.006 : 0.010) / min(flag_size.x, flag_size.y);
		float left_open = step(0.66, hash(vec3(cell.x, row, 5.0)));
		float right_open = step(0.66, hash(vec3(cell.x + 1.0, row, 5.0)));
		float dx = min(left_open > 0.5 ? 9.0 : f.x, right_open > 0.5 ? 9.0 : 1.0 - f.x) / px.x;
		float dy = min(fy, 1.0 - fy) * (wide > 0.5 ? 1.2 : 0.8) / px.y;
		float jpx = jw / max(px.x, px.y);
		float joint = 1.0 - smoothstep(jpx * 0.6, jpx * 0.6 + 1.2, min(dx, dy));
		cell.x -= left_open * step(f.x, 0.5);
		float stone = hash(vec3(cell, row * 1.7));
		tone *= 0.86 + 0.26 * stone;
		// Hairline cracks: a noise isoline inside about a third of the stones.
		float crack_on = step(0.64, hash(vec3(cell.yx, 11.0)));
		float n = field(vec3(masonry * 3.1, stone * 9.0));
		float crack_fw = max(length(masonry_fw) * 3.1 * 1.1, 1e-5);
		float crack = crack_on * (1.0 - smoothstep(0.0, 1.0, abs(n - 0.5) / crack_fw))
			* smoothstep(0.08, 0.2, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		tone = mix(tone, joint_color.rgb, clamp(max(joint, crack * (ashlar ? 0.34 : 0.85)), 0.0, 1.0));
	}
	ALBEDO = tone;
	float falloff = 1.0 - smoothstep(2.6, 6.6, point_world.y);
	EMISSION = pigment.rgb * emission_gain + tone * vault_fill * smoothstep(4.95,6.2,point_world.y)
		+ pale_wash * (0.34 + 0.66 * falloff) * mix(0.93, 1.07, wash) * vec3(0.60, 0.79, 0.94);
	if (shaft_flat && toon_on) {
		vec3 wn_flat = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		vec3 key = normalize(vec3(-sign(point_world.x) * 0.99, 0.0, -0.20));
		float band = smoothstep(0.245, 0.295, dot(wn_flat, key));
		vec3 cel = mix(vec3(0.41, 0.49, 0.58), vec3(0.88, 0.95, 1.02), band);
		ALBEDO = vec3(0.0);
		EMISSION = mix(pigment.rgb, tone, 0.34) * cel * 0.70;
	}
	if (two_editions) {
		float margin = exposure_margin(point_world);
		if (fire_year(margin)) {
			ALBEDO *= vec3(.60,.27,.34);
			EMISSION = EMISSION * vec3(.72,.34,.40) + .065 * tone * vec3(.94,.31,.21);
		}
		EMISSION += exposure_line(margin)*vec3(.92,.48,.14);
	}
	ROUGHNESS = rough_out;
	if (look_ambient_floor > 0.0) {
		vec3 cold = look_shadow_tint.rgb / max(max(look_shadow_tint.r, look_shadow_tint.g), max(look_shadow_tint.b, 1e-4));
		EMISSION += cold * look_ambient_floor * (0.15 + 0.5 * ALBEDO);
	}
}
