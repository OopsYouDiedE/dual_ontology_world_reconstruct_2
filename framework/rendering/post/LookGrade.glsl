#[compute]
#version 450

// Screen grade of an AcademyLook (LookGradeEffect, post-transparent, linear HDR before tonemap):
//   WPA split tone   cold Prussian blue in the shadows, warm brass/amber in the lights
//   Deco             radial vignette with a faint 12-ray fan + gold push of warm highlights
//   Riso pulse       cobalt/lemon duotone, channel misregistration and halftone in the dark,
//                    masked out of the central 40 % so the read area never breaks up.
// Riso samples neighbours from the image it writes: a 2–4 px race only during a 0.4–1.5 s
// glitch pulse, deliberately accepted instead of a second copy every frame.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;

layout(push_constant, std430) uniform Params {
	vec2 raster_size;
	float wpa_band;
	float vignette;
	vec4 cold;      // rgb linear, w = gold boost
	vec4 warm;      // rgb linear, w = riso duotone mix
	float misregister_px;
	float halftone_alpha;
	float pad0;
	float pad1;
} p;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec3 norm_tint(vec3 c) { return c / max(luma(c), 1e-4); }

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(p.raster_size);
	if (px.x >= size.x || px.y >= size.y) {
		return;
	}
	vec4 src = imageLoad(color_image, px);
	vec3 col = src.rgb;
	float l = luma(col);
	vec2 uv = (vec2(px) + 0.5) / p.raster_size;
	vec2 c = (uv - 0.5) * vec2(p.raster_size.x / p.raster_size.y, 1.0);
	float r = length(c);

	// WPA: split toning, luminance kept (only hue/temperature moves).
	if (p.wpa_band > 0.0) {
		float s = smoothstep(0.04, 0.55, l);
		vec3 tint = mix(norm_tint(p.cold.rgb), norm_tint(p.warm.rgb), s);
		vec3 toned = col * mix(vec3(1.0), tint, 0.5);
		toned *= l / max(luma(toned), 1e-4);
		col = mix(col, toned, p.wpa_band);
	}

	// Deco: warm highlights pushed toward blazing gold (#FFD166).
	float gold = p.cold.w;
	if (abs(gold - 1.0) > 0.001) {
		float warm_hi = smoothstep(0.65, 1.6, l) * smoothstep(0.0, 0.25, col.r - col.b);
		col *= mix(1.0, gold, warm_hi);
		col = mix(col, col * vec3(1.0, 0.82, 0.42) / 0.82, warm_hi * clamp(gold - 1.0, 0.0, 1.0) * 0.6);
	}

	// Deco radial vignette with a faint geometric ray fan.
	if (p.vignette > 0.0) {
		float v = smoothstep(0.32, 1.0, r);
		float rays = 0.5 + 0.5 * cos(atan(c.y, c.x) * 12.0);
		v *= mix(1.0, 0.82 + 0.36 * rays, clamp(p.vignette * 1.4, 0.0, 1.0) * smoothstep(0.4, 0.9, r));
		col *= 1.0 - p.vignette * v;
	}

	// Riso pulse: never in the central read area.
	float duo = p.warm.w;
	if (duo > 0.0 || p.misregister_px > 0.0 || p.halftone_alpha > 0.0) {
		float edge = smoothstep(0.20, 0.42, r);
		if (p.misregister_px > 0.0) {
			ivec2 o = ivec2(int(round(p.misregister_px)), int(round(p.misregister_px * 0.5)));
			float rr = imageLoad(color_image, clamp(px + o, ivec2(0), size - 1)).r;
			float gg = imageLoad(color_image, clamp(px - o.yx, ivec2(0), size - 1)).g;
			col = mix(col, vec3(rr, gg, col.b), edge);
		}
		if (duo > 0.0) {
			float t = smoothstep(0.03, 0.9, l / (1.0 + l));
			vec3 cobalt = vec3(0.0, 0.028, 0.39);
			vec3 lemon = vec3(1.0, 0.81, 0.0);
			vec3 tone = mix(cobalt, lemon, t) * max(l, 0.02) / max(luma(mix(cobalt, lemon, t)), 0.02);
			col = mix(col, tone, duo * edge);
		}
		if (p.halftone_alpha > 0.0) {
			vec2 cell = mod(vec2(px), 6.0) - 3.0;
			float dark = 1.0 - smoothstep(0.02, 0.35, l);
			float dot_r = 2.6 * dark;
			float d = 1.0 - smoothstep(dot_r - 0.6, dot_r + 0.6, length(cell));
			col = mix(col, col * 0.25 + vec3(0.0, 0.01, 0.08), d * p.halftone_alpha * edge);
		}
	}
	imageStore(color_image, px, vec4(max(col, vec3(0.0)), src.a));
}
