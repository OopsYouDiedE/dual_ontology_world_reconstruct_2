shader_type spatial;
render_mode cull_disabled;

// Opaque prologue architecture. All pigment masks are locked to metres, never
// screen pixels. Fine strokes dissolve before they become subpixel noise.
uniform vec4 pigment : source_color = vec4(1.0);
uniform vec3 glow : source_color;
uniform float power = 0.0;
uniform float metal = 0.0;
uniform float tooth = 0.8;
uniform float reflectance = 0.5;
uniform int finish = 0; // 1 masonry, 2 timber, 3 leaf, 4 luminous glass, 5 stone, 6 vertex-coloured street metalwork
uniform bool night = false;
uniform vec3 lamp_feet[40];
uniform int lamp_count = 0;
uniform bool vertex_tint = false;
uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
varying vec3 pos;
varying vec3 facing;

float grain(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}

float wash(vec2 p) {
	vec2 a = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(a), grain(a + vec2(1,0)), f.x),
		mix(grain(a + vec2(0,1)), grain(a + 1.0), f.x), f.y);
}

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	float flen = length(facing);
	vec3 fn = (flen > 1e-4 ? facing / flen : vec3(0.0, 1.0, 0.0)) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 n = abs(fn);
	vec2 p = n.y > max(n.z,n.x) ? pos.xz : (n.z > n.x ? pos.xy : pos.zy);
	float pixel = max(length(dFdx(pos)), length(dFdy(pos)));
	float detail = 1.0 - smoothstep(0.018, 0.095, pixel);
	float broad = wash(p * vec2(0.89, 1.42));
	vec2 brush = vec2(p.x + p.y * 0.72, p.y - p.x * 0.21);
	float stroke = wash(brush * vec2(5.0, 31.0) + broad * 3.0);
	float stroke_amp = finish == 0 ? 0.10 : 0.17;
	float stain = (broad - 0.5) * 0.27 + (stroke - 0.5) * detail * stroke_amp;
	vec3 paint = pigment.rgb * texture(base_map, UV).rgb;
	if (vertex_tint) { paint *= COLOR.rgb; }
	float shine = power;
	if (finish == 1 || finish == 5) {
		// Broken coursing: soft mortar, edged top lip and irregular block colours.
		vec2 tile = p / (finish == 1 ? vec2(0.36, 0.126) : vec2(1.22, 0.60));
		tile.x += mod(floor(tile.y), 2.0) * 0.5;
		float dye = grain(floor(tile));
		vec2 edge = abs(fract(tile) - 0.5);
		float joints = smoothstep(0.448, 0.496, max(edge.y, edge.x * 0.95));
		float fade = 1.0 - smoothstep(0.025, 0.115, pixel * (finish == 1 ? 1.0 : 0.32));
		stain += fade * ((dye - 0.5) * 0.28 - joints * (0.09 + 0.20 * broad));
		paint += vec3(0.14, 0.085, 0.035) * fade * smoothstep(0.95, 1.0, fract(tile.y)) * dye;
	} else if (finish == 2) {
		stain += (wash(p * vec2(40.0, 2.0) + broad * 4.0) - 0.5) * detail * 0.46;
	} else if (finish == 3) {
		float leaves = wash(brush * vec2(9.0, 16.0));
		float fleck = smoothstep(0.62, 0.69, leaves + 0.23 * (broad - 0.5)) * detail;
		paint = mix(vec3(0.025,0.125,0.11), vec3(0.28,0.52,0.10),
			smoothstep(0.12,0.83, broad + fn.y * 0.33));
		paint += vec3(0.32,0.30,0.045) * fleck;
	} else if (finish == 4) {
		// The boulevard GLB batches glass globes with its shop windows.
		float globe = (1.0 - smoothstep(0.975, 0.999, max(n.x, n.z))) * step(n.y, 0.7);
		float ribbon = fract(p.y * 0.69 - p.x * 0.33 + 0.12 * broad);
		float reflection = smoothstep(0.72,0.75,ribbon) - smoothstep(0.84,0.87,ribbon);
		float pane = wash(p * vec2(1.6, 0.48));
		paint = mix(vec3(0.036,0.112,0.17), vec3(0.42,0.66,0.72), pane) + reflection * 0.14;
		shine *= mix(0.055 + smoothstep(0.54, 0.78, pane) * 0.48, 1.0, globe);
	}
	if (night && finish == 4) {
		float occupied = step(0.30,grain(floor(p / vec2(2.5,3.25))));
		shine = mix(shine, max(shine, power * 0.72), occupied);
	}
	paint *= 1.0 + stain;
	ALBEDO = paint;
	METALLIC = finish == 6 ? UV2.x : metal;
	ROUGHNESS = clamp((finish == 6 ? UV2.y : tooth) + stain * 0.15, 0.08, 1.0);
	SPECULAR = reflectance;
	// Cool reflected skylight and warm contact bounce, even under covered stairs.
	EMISSION = glow * shine * (night ? vec3(0.88,0.60,0.34) : vec3(1.0))
		+ (night ? vec3(0.017,0.028,0.058) : vec3(0.014,0.025,0.052)) * (0.8 + 0.4 * broad)
		+ paint * (night ? vec3(0.025,0.021,0.027) : vec3(0.11,0.095,0.09)) * max(-fn.y,0.0);
	if (finish == 6 && night) { EMISSION += (1.0 - COLOR.a) * vec3(1.85, 0.80, 0.22); }
	if (night && pos.y < 26.0 && pos.y > -4.0 && pos.x < 210.0) {
		float bounce = 0.0;
		for (int i = 0; i < 40; i++) {
			if (i >= lamp_count) { break; }
			vec3 v = (pos - lamp_feet[i])*vec3(1.0,1.14,1.0);
			float d2 = dot(v, v);
			if (d2 < 36.0) {
				float w = 1.0 - d2 / 36.0;
				bounce += w * w;
			}
		}
		float y_fade = smoothstep(-4.0, 1.0, pos.y);
		EMISSION += (paint + 0.065) * vec3(0.97,0.39,0.105) * bounce * y_fade * (0.52 + 0.64*broad);
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float nv = max(dot(NORMAL, VIEW), 0.001);
	vec3 hv = LIGHT + VIEW;
	float hv_len = length(hv);
	vec3 half_dir = hv_len > 1e-4 ? hv / hv_len : NORMAL;
	float nh = max(dot(NORMAL, half_dir), 0.0);
	float vh = max(dot(VIEW, half_dir), 0.0);
	// Two cuts in the sun wash, but a continuous falloff around local lamps.
	float value = max(nl, 0.0);
	float bands = 0.53 * smoothstep(0.06, 0.14, value) + 0.42 * smoothstep(0.59, 0.67, value);
	float diffuse = (LIGHT_IS_DIRECTIONAL ? mix(value, bands, 0.75) : value) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * diffuse * (1.0 - METALLIC) / PI;
	// GGX normal distribution, Smith masking and Schlick colour for lacquer vs brass.
	float r = max(ROUGHNESS, 0.19);
	float r2 = r * r;
	float a2 = r2 * r2;
	float w = nh * nh * (a2 - 1.0) + 1.0;
	float d_denom = PI * w * w;
	float d = d_denom > 1e-4 ? a2 / d_denom : 24.0;
	float k = (r + 1.0) * (r + 1.0) * 0.125;
	float g = 0.25 / max(mix(nv, 1.0, k) * mix(max(nl, 0.0), 1.0, k), 1e-4);
	vec3 f0 = mix(vec3(0.08 * reflectance), ALBEDO, METALLIC);
	float omv = max(1.0 - vh, 0.0);
	float omv2 = omv * omv;
	vec3 f = mix(f0, vec3(1.0), omv2 * omv2 * omv);
	float glint = smoothstep(0.90, 0.96, nh) * (1.0 - ROUGHNESS);
	SPECULAR_LIGHT += LIGHT_COLOR * value * ATTENUATION * f * (min(d * g, 6.0) + glint * 0.65);
}
