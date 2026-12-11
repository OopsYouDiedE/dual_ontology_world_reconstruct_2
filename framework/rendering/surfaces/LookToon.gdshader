shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Desk-scale hard-edged toon for hand props (paper, walnut, brass, porcelain), driven by the
// level's AcademyLook through global uniforms (project.godot [shader_globals]):
//   ramp   2–3 bands, edge width = look_ramp_smoothness x ramp_smoothness_scale
//   spec   Schlick-GGX lobe cut by look_specular_hard_cut (metal keeps a crisp, geometric glint)
//   rim    cold window Fresnel (polished brass is shaped by rim + spec instead of heavy ink)
//   floor  shadow luminance floor tinted by look_shadow_tint: nothing ever goes dead black
// Table values: docs/design/desk-calibration-level.md §3.

global uniform float look_ramp_smoothness;
global uniform vec4 look_shadow_tint;
global uniform float look_shadow_floor;
global uniform float look_specular_hard_cut;

uniform vec4 albedo : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_tex = false;
uniform vec2 uv_scale = vec2(1.0);
// Low-contrast fibre / grain from the albedo texture (keeps wood grain under 15 %).
uniform float tex_contrast : hint_range(0.0, 1.0) = 0.15;
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.5;
uniform int ramp_steps : hint_range(2, 3) = 3;
// Material smoothness relative to the look's 0.10 baseline (paper 1.4, porcelain 1.0, brass 0.5).
uniform float ramp_smoothness_scale = 1.0;
uniform float spec_threshold : hint_range(0.0, 1.0) = 0.6;
uniform float spec_intensity = 1.0;
uniform float fresnel_strength = 0.2;
uniform vec4 fresnel_color : source_color = vec4(0.435, 0.576, 0.722, 1.0);
// Material floor relative to the look floor (paper 0.14 / 0.065 ≈ 2.15).
uniform float shadow_floor_scale = 1.0;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.0;
uniform float clearcoat_roughness : hint_range(0.0, 1.0) = 0.18;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
// H3 hook: capillary ink bleed darkens the paper toward the ink colour (0 = clean).
uniform float ink_bleed_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink_color : source_color = vec4(0.11, 0.133, 0.188, 1.0);
// Pick highlight (warm brass rim) set by the level for the soft-locked prop.
uniform float highlight = 0.0;
// Metals barely take diffuse light, so in a night room their only bounce is the cold ambient and
// brass turns blue-grey. This keeps a share of their own colour lit (brass 0.10–0.18).
uniform float metal_fill : hint_range(0.0, 0.5) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 base = albedo.rgb;
	if (use_albedo_tex) {
		vec3 t = texture(albedo_tex, UV * uv_scale).rgb;
		float g = dot(t, vec3(0.333));
		base *= mix(1.0, g / 0.5, tex_contrast);
	}
	if (ink_bleed_amount > 0.0) {
		float n = hash(floor(UV * 90.0)) * 0.5 + hash(floor(UV * 23.0)) * 0.5;
		base = mix(base, ink_color.rgb, ink_bleed_amount * smoothstep(0.35, 0.9, n) * 0.6);
	}
	ALBEDO = base;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	CLEARCOAT = clearcoat_amount;
	CLEARCOAT_ROUGHNESS = clearcoat_roughness;
	vec3 tint = look_shadow_tint.rgb / max(max(look_shadow_tint.r, look_shadow_tint.g), max(look_shadow_tint.b, 1e-4));
	vec3 floor_lift = tint * look_shadow_floor * shadow_floor_scale * (0.35 + 0.65 * base) * (1.0 - 0.6 * metallic);
	float rim_v = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = floor_lift + base * metal_fill * metallic + emission_color.rgb * emission_energy
		+ vec3(1.0, 0.72, 0.32) * highlight * (0.08 + 0.9 * rim_v);
}

float ramp(float l) {
	float w = max(look_ramp_smoothness * ramp_smoothness_scale, 0.004);
	if (ramp_steps <= 2) {
		return 0.42 * smoothstep(0.22 - w, 0.22 + w, l) + 0.58 * smoothstep(0.56 - w, 0.56 + w, l);
	}
	return 0.30 * smoothstep(0.16 - w, 0.16 + w, l)
		+ 0.34 * smoothstep(0.45 - w, 0.45 + w, l)
		+ 0.36 * smoothstep(0.74 - w, 0.74 + w, l);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lambert = max(ndl, 0.0);
	float att_band = 0.35 * smoothstep(0.05, 0.14, ATTENUATION)
		+ 0.35 * smoothstep(0.28, 0.38, ATTENUATION)
		+ 0.30 * smoothstep(0.62, 0.72, ATTENUATION);
	DIFFUSE_LIGHT += ramp(lambert) * att_band * LIGHT_COLOR / PI;

	vec3 h = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, h), 0.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.002);
	float a2 = a * a;
	float dd = ndh * ndh * (a2 - 1.0) + 1.0;
	float ggx = a2 / (PI * dd * dd);
	float lobe = ggx / (ggx + 1.0);
	float soft = mix(0.22, 0.012, clamp(look_specular_hard_cut, 0.0, 1.0));
	float cut = smoothstep(spec_threshold - soft, spec_threshold + soft, lobe) * step(0.0, ndl);
	vec3 f0 = mix(vec3(0.08 * SPECULAR_AMOUNT), ALBEDO, METALLIC);
	SPECULAR_LIGHT += cut * f0 * spec_intensity * ATTENUATION * LIGHT_COLOR / PI;

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(-0.2, 0.4, ndl);
	SPECULAR_LIGHT += rim * fresnel_strength * fresnel_color.rgb * ATTENUATION * LIGHT_COLOR / PI;
}
