shader_type spatial;
render_mode cull_disabled;

// 1900 Chongqing Ligne Claire + Retro-Gouache Surface Shader.
// World-space procedural finishes (plaster, kiln brick, chuandou timber, foliage,
// glazing, sandstone baokan, street metalwork, xiaoqingwa/copper roofs, riveted iron)
// with screen-space micro-normal relief, 3-band gouache ramp, and hue-shifted shadows.
uniform vec4 pigment : source_color = vec4(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float power = 0.0;
uniform float metal = 0.0;
uniform float tooth = 0.8;
uniform float reflectance = 0.5;
uniform int finish = 0; // 0 plaster, 1 brick, 2 timber, 3 leaf, 4 glass, 5 stone, 6 streetalloys, 7 roof tile/copper, 8 riveted iron/brass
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
	return mix(mix(grain(a), grain(a + vec2(1, 0)), f.x),
		mix(grain(a + vec2(0, 1)), grain(a + 1.0), f.x), f.y);
}

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	float flen = length(facing);
	vec3 fn = (flen > 1e-4 ? facing / flen : vec3(0.0, 1.0, 0.0)) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 n = abs(fn);
	// Smooth triplanar weights avoid hard seams on curved/beveled masonry and roofs
	vec3 tw = pow(n, vec3(4.0));
	tw /= max(tw.x + tw.y + tw.z, 1e-4);
	vec2 p = pos.zy * tw.x + pos.xz * tw.y + pos.xy * tw.z;

	float pixel = max(length(dFdx(pos)), length(dFdy(pos)));
	float detail = 1.0 - smoothstep(0.015, 0.135, pixel);
	float broad = wash(p * vec2(0.89, 1.42));
	vec2 brush = vec2(p.x + p.y * 0.72, p.y - p.x * 0.21);
	float stroke = wash(brush * vec2(5.0, 31.0) + broad * 3.0);
	float stroke_amp = finish == 0 ? 0.14 : 0.18;
	float stain = (broad - 0.5) * 0.26 + (stroke - 0.5) * detail * stroke_amp;

	vec3 paint = pigment.rgb * texture(base_map, UV).rgb;
	if (vertex_tint) { paint *= COLOR.rgb; }
	float shine = power;
	float height_h = 0.0;
	float bump_str = 0.0;
	float rough_out = finish == 6 ? UV2.y : tooth;
	float metal_out = finish == 6 ? UV2.x : metal;

	// Rising Sichuan damp & coal soot near lower cliff/street terraces
	float damp = (1.0 - smoothstep(-2.0, 3.2, pos.y)) * 0.14 * (0.6 + 0.4 * broad);

	if (finish == 0) {
		// Lime-plaster / shikkui: rain streaks + rising damp + subtle peeled undertones
		float rain = wash(vec2(p.x * 3.8, p.y * 0.42));
		stain += (rain - 0.5) * 0.16 - damp;
		height_h = broad * 0.55 + stroke * 0.45;
		bump_str = 0.04 * detail;
		rough_out = clamp(mix(0.88, 0.96, broad) - smoothstep(0.68, 0.85, rain) * 0.18, 0.58, 0.98);
	} else if (finish == 1 || finish == 5) {
		// Kiln brick (1) or dressed Chongqing sandstone baokan (5)
		vec2 tile = p / (finish == 1 ? vec2(0.34, 0.115) : vec2(1.15, 0.56));
		tile.x += mod(floor(tile.y), 2.0) * 0.5;
		float dye = grain(floor(tile));
		vec2 edge = abs(fract(tile) - 0.5);
		float joints = smoothstep(0.435, 0.495, max(edge.y, edge.x * 0.94));
		float fade = 1.0 - smoothstep(0.022, 0.135, pixel * (finish == 1 ? 1.0 : 0.34));
		stain += fade * ((dye - 0.5) * 0.30 - joints * (0.12 + 0.22 * broad)) - damp * 0.85;
		paint += vec3(0.12, 0.075, 0.030) * fade * smoothstep(0.94, 1.0, fract(tile.y)) * dye;
		height_h = (1.0 - joints) * (0.75 + 0.25 * dye);
		bump_str = (finish == 1 ? 0.085 : 0.11) * fade;
		rough_out = clamp(mix(0.80, 0.96, joints * 0.7 + broad * 0.3), 0.72, 0.98);
	} else if (finish == 2) {
		// Aged Sichuan fir / chuandou timber: vertical plank seams + fine wood grain
		float plank = smoothstep(0.45, 0.495, abs(fract(p.x * 3.6) - 0.5));
		float wgrain = wash(p * vec2(36.0, 2.2) + broad * 4.0);
		stain += (wgrain - 0.5) * detail * 0.44 - plank * 0.18 * detail - damp * 0.6;
		height_h = (1.0 - plank) * 0.7 + wgrain * 0.3;
		bump_str = 0.075 * detail;
		rough_out = clamp(mix(0.68, 0.88, broad), 0.62, 0.92);
	} else if (finish == 3) {
		// Ficus virens / Huangge tree canopy foliage
		float leaves = wash(brush * vec2(9.0, 16.0));
		float fleck = smoothstep(0.62, 0.69, leaves + 0.23 * (broad - 0.5)) * detail;
		float exposure = smoothstep(0.12, 0.83, broad + fn.y * 0.33);
		if (vertex_tint) {
			// W22 twigs and leaves share a surface. Keep their individual pigments.
			paint *= mix(0.68, 1.32, exposure) + 0.28 * fleck;
		} else {
			paint = mix(vec3(0.032, 0.115, 0.095), vec3(0.24, 0.42, 0.13), exposure);
			paint += vec3(0.26, 0.25, 0.06) * fleck;
		}
		rough_out = 0.84;
	} else if (finish == 4) {
		// Glass globes & shop windows with warm kerosene/gaslight flicker-free interior
		float globe = (1.0 - smoothstep(0.975, 0.999, max(n.x, n.z))) * step(n.y, 0.7);
		float ribbon = fract(p.y * 0.69 - p.x * 0.33 + 0.12 * broad);
		float reflection = smoothstep(0.72, 0.75, ribbon) - smoothstep(0.84, 0.87, ribbon);
		float pane = wash(p * vec2(1.6, 0.48));
		paint = mix(vec3(0.038, 0.095, 0.135), vec3(0.34, 0.52, 0.56), pane) + reflection * 0.14;
		shine *= mix(0.055 + smoothstep(0.54, 0.78, pane) * 0.48, 1.0, globe);
		rough_out = 0.22;
	} else if (finish == 7) {
		// Xiaoqingwa clay roof tiles & oxidized standing-seam copper roofs
		vec2 ruv = pos.xz / vec2(0.26, 0.32);
		float barrel = 0.5 + 0.5 * sin(ruv.x * 6.2831853);
		float lap = fract(ruv.y);
		float course = smoothstep(0.86, 0.98, lap);
		float rfade = 1.0 - smoothstep(0.025, 0.18, pixel);
		float soot = wash(pos.xz * 0.55);
		stain += rfade * ((barrel - 0.5) * 0.24 - course * 0.22) + (soot - 0.5) * 0.18;
		height_h = barrel * 0.65 + (1.0 - course) * 0.35;
		bump_str = 0.09 * rfade;
		rough_out = clamp(mix(0.56, 0.84, course * 0.5 + soot * 0.5), 0.48, 0.88);
	} else if (finish == 8) {
		// 1900 riveted steel/iron trusses & aged brass fittings
		vec2 rgrid = fract(p * 4.5) - 0.5;
		float rivet = 1.0 - smoothstep(0.08, 0.16, length(rgrid));
		float plate_seam = smoothstep(0.46, 0.495, max(abs(fract(p.x * 0.85) - 0.5), abs(fract(p.y * 0.85) - 0.5)));
		float rust = smoothstep(0.58, 0.82, broad) * (1.0 - metal_out * 0.4);
		paint = mix(paint, vec3(0.26, 0.12, 0.07), rust * 0.38);
		stain += (rivet * 0.14 - plate_seam * 0.18) * detail;
		height_h = rivet * 0.7 - plate_seam * 0.5;
		bump_str = 0.08 * detail;
		rough_out = clamp(mix(tooth, 0.88, rust * 0.65), 0.32, 0.92);
	}

	if (night && finish == 4) {
		float occupied = step(0.32, grain(floor(p / vec2(2.5, 3.25))));
		shine = mix(shine, max(shine, power * 0.72), occupied);
	}

	// Screen-space finite-difference micro-normal relief (hoisted out of non-uniform branch)
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhdx = dFdx(height_h);
	float dhdy = dFdy(height_h);
	if (bump_str > 0.001) {
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		if (abs(det) > 1e-6) {
			vec3 surf_grad = sign(det) * (dhdx * r1 + dhdy * r2);
			NORMAL = normalize(abs(det) * NORMAL - bump_str * surf_grad);
		}
	}

	// World-height AO proxy deepens covered alleys without muddying upper ridges
	float height_ao = mix(0.84, 1.0, smoothstep(-3.0, 12.0, pos.y));
	paint *= (1.0 + stain) * height_ao;
	ALBEDO = paint;
	METALLIC = metal_out;
	ROUGHNESS = clamp(rough_out + stain * 0.10, 0.10, 1.0);
	SPECULAR = reflectance;

	// Restrained warm bounce under eaves & gas-lamp proximity (no flat cobalt wash)
	EMISSION = glow * shine * (night ? vec3(0.92, 0.62, 0.30) : vec3(1.0))
		+ (night ? vec3(0.006, 0.009, 0.018) : vec3(0.005, 0.007, 0.011)) * (0.8 + 0.4 * broad)
		+ paint * (night ? vec3(0.022, 0.017, 0.016) : vec3(0.085, 0.072, 0.062)) * max(-fn.y, 0.0);
	if (finish == 6 && night) { EMISSION += (1.0 - COLOR.a) * vec3(1.85, 0.80, 0.22); }
	if (night && pos.y < 26.0 && pos.y > -4.0 && pos.x < 210.0) {
		float bounce = 0.0;
		for (int i = 0; i < 40; i++) {
			if (i >= lamp_count) { break; }
			vec3 v = (pos - lamp_feet[i]) * vec3(1.0, 1.14, 1.0);
			float d2 = dot(v, v);
			if (d2 < 36.0) {
				float w = 1.0 - d2 / 36.0;
				bounce += w * w;
			}
		}
		float y_fade = smoothstep(-4.0, 1.0, pos.y);
		EMISSION += (paint + 0.060) * vec3(1.02, 0.42, 0.11) * bounce * y_fade * (0.52 + 0.64 * broad);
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

	// 3-band gouache quantization + stepped directional cast-shadow attenuation
	float value = max(nl, 0.0);
	float bands = 0.24 * smoothstep(0.08, 0.16, value)
		+ 0.34 * smoothstep(0.36, 0.44, value)
		+ 0.42 * smoothstep(0.68, 0.76, value);
	float att = LIGHT_IS_DIRECTIONAL
		? (0.30 * smoothstep(0.06, 0.14, ATTENUATION)
			+ 0.35 * smoothstep(0.32, 0.42, ATTENUATION)
			+ 0.35 * smoothstep(0.66, 0.76, ATTENUATION))
		: ATTENUATION;
	float diffuse = (LIGHT_IS_DIRECTIONAL ? mix(value, bands, 0.78) : value) * att;

	// Chromatic lithograph shadow tint (cool slate-indigo shadow contrast vs warm amber light)
	vec3 shadow_tint = night ? vec3(0.09, 0.13, 0.22) : vec3(0.16, 0.21, 0.27);
	float shadow_fill = LIGHT_IS_DIRECTIONAL ? (1.0 - diffuse) * 0.14 : 0.0;
	DIFFUSE_LIGHT += (LIGHT_COLOR * diffuse + shadow_tint * shadow_fill) * (1.0 - METALLIC) / PI;

	// Tamed dielectric specular so masonry/plaster stays matte while iron/brass glints
	float r = max(ROUGHNESS, 0.20);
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
	float spec_scale = mix(0.22, 1.0, METALLIC);
	float glint = smoothstep(0.92, 0.97, nh) * (1.0 - ROUGHNESS) * mix(0.45, 1.0, METALLIC);
	SPECULAR_LIGHT += LIGHT_COLOR * value * att * f * (min(d * g, 6.0) * spec_scale + glint * 0.65);
}
