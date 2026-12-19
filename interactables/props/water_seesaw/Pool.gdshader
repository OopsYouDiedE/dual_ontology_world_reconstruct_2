shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

const int MAX_RIPPLES = 8;

// Multi-slot concurrent ripple ring buffer: xy = local xz, z = birth sim_time, w = strength (<=0 inactive).
uniform vec4 ripples[MAX_RIPPLES];
uniform float sim_time = 0.0;

// Legacy single-impact uniforms preserved for backward compatibility with any external callers.
uniform vec2 impact = vec2(0.0);
uniform float age = 3.0;
uniform float force = 0.0;

uniform vec2 inlet = vec2(1.60, -1.49);
uniform float inlet_pulse = 0.0;
uniform float plunge_flash = 0.0;
uniform bool blocked = false;

uniform vec2 wave_origin = vec2(0.0);
uniform vec2 wave_dir = vec2(0.0, -1.0);
uniform float wave_age = 2.0;

varying vec2 coord;
varying float v_foam;
varying float v_eddy;
varying float v_ripple_energy;

struct SurfaceSample {
	float h;
	float foam;
	float eddy;
	float energy;
};

SurfaceSample eval_surface(vec2 p) {
	SurfaceSample s;
	s.h = 0.0;
	s.foam = 0.0;
	s.eddy = 0.0;
	s.energy = 0.0;

	// 1. Return-inlet vortex (accelerates and brightens as diver approaches).
	vec2 relative = p - inlet;
	float dist = length(relative);
	float angle = atan(relative.y, relative.x + 0.00001);
	float spin = mix(5.5, 9.2, clamp(inlet_pulse, 0.0, 1.0));
	float swirl = sin(3.0 * angle + 17.0 * dist + spin * TIME);
	s.eddy = (1.0 - smoothstep(0.15, 1.26, dist)) * smoothstep(-0.35, 1.0, swirl);
	s.h += (0.041 + 0.020 * inlet_pulse) * s.eddy - 0.086 * (1.0 - smoothstep(0.06, 0.58, dist));

	// 2. Swim stroke wake.
	vec2 offset = p - wave_origin;
	float width = abs(dot(offset, vec2(wave_dir.y, -wave_dir.x)));
	float arc = dot(offset, wave_dir) + 0.38 * width - wave_age * 4.55;
	float wake = exp(-19.0 * arc * arc - width * width * 0.65) * (1.0 - smoothstep(0.32, 0.79, wave_age));
	s.h += 0.16 * wake * cos(arc * 8.0);
	s.foam += 0.86 * wake;

	// 3. Ambient pool swell.
	float swell = sin(p.x * 3.0 + TIME * 1.9) * cos(p.y * 4.8 - TIME * 1.4);
	s.h += 0.015 * swell;

	// 4. Multi-slot concurrent ripple rings (dive entry, skim, jet, cargo splash).
	bool any_slot = false;
	for (int i = 0; i < MAX_RIPPLES; i++) {
		float f = ripples[i].w;
		if (f <= 0.001) {
			continue;
		}
		float r_age = sim_time - ripples[i].z;
		if (r_age < 0.0 || r_age > 2.2) {
			continue;
		}
		any_slot = true;
		float r = length(p - ripples[i].xy);
		float front = r - r_age * 3.85;
		float aft = front + 0.52;
		float ring = (exp(-front * front * 11.0) + 0.46 * exp(-aft * aft * 16.0)) * exp(-r_age * 1.35) * f;
		float crown = r - 0.32 - r_age * 1.62;
		float froth = exp(-crown * crown * 18.0) * exp(-r_age * 2.55) * f;
		s.h += ring * 0.14 * sin(front * 12.0);
		s.h += 0.24 * froth * (1.0 + swell * 0.55);
		s.h -= 0.18 * exp(-r * r * 4.0 - r_age * 9.0) * f;
		s.foam += ring * 0.78 + froth;
		s.energy += ring + froth;
	}

	// Fallback to legacy single-impact uniforms if caller wrote them directly without ring buffer.
	if (!any_slot && force > 0.001 && age >= 0.0 && age <= 2.2) {
		float r = length(p - impact);
		float front = r - age * 3.8;
		float aft = front + 0.52;
		float ring = (exp(-front * front * 11.0) + 0.46 * exp(-aft * aft * 16.0)) * exp(-age * 1.35) * force;
		float crown = r - 0.32 - age * 1.6;
		float froth = exp(-crown * crown * 18.0) * exp(-age * 2.6) * force;
		s.h += ring * 0.14 * sin(front * 12.0);
		s.h += 0.24 * froth * (1.0 + swell * 0.55);
		s.h -= 0.18 * exp(-r * r * 4.0 - age * 9.0) * force;
		s.foam += ring * 0.78 + froth;
		s.energy += ring + froth;
	}
	return s;
}

void vertex() {
	coord = VERTEX.xz;
	SurfaceSample c = eval_surface(coord);
	float eps = 0.06;
	float hx = eval_surface(coord + vec2(eps, 0.0)).h;
	float hz = eval_surface(coord + vec2(0.0, eps)).h;

	VERTEX.y += c.h;
	NORMAL = normalize(vec3(c.h - hx, eps, c.h - hz));
	v_foam = min(1.0, c.foam);
	v_eddy = c.eddy;
	v_ripple_energy = min(1.0, c.energy);
}

void fragment() {
	vec2 p = coord * 6.0;
	float wave = sin(p.x + sin(p.y + TIME) + TIME) + cos(p.y * 1.4 + sin(p.x - TIME));
	float glint = smoothstep(1.70, 2.0, wave);
	float edge = min(3.0 - abs(coord.x), 2.5 - abs(coord.y));
	float rim_foam = 1.0 - smoothstep(0.01, 0.08, edge);
	float foam = clamp(max(rim_foam, v_foam + plunge_flash * 0.16 * v_ripple_energy), 0.0, 1.0);

	float om = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = om * om * om;
	vec3 deep_col = vec3(0.015, 0.25, 0.35);
	vec3 shallow_col = vec3(0.075, 0.44, 0.55);
	vec3 water_col = mix(deep_col, shallow_col, fresnel * 0.62);

	ALBEDO = mix(water_col, vec3(0.68, 0.96, 1.0), clamp(foam + 0.20 * glint, 0.0, 1.0));
	vec3 eddy_col = blocked ? vec3(0.75, 0.26, 0.095) : mix(vec3(0.76, 0.96, 0.88), vec3(0.95, 1.0, 0.94), inlet_pulse);
	ALBEDO = mix(ALBEDO, eddy_col, v_eddy * (0.80 + 0.16 * inlet_pulse));
	ROUGHNESS = mix(0.15, 0.46, foam);
	SPECULAR = mix(0.60, 0.25, foam);
	ALPHA = clamp(0.62 + 0.20 * fresnel + 0.26 * foam, 0.0, 0.96);
}
