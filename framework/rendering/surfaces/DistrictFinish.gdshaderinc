// UV is in bays, not metres. UV2.x: 0 = ashlar baokan foundation, 1 = 1900 facade, 2 = xiaoqingwa roof.
// UV2.y carries the per-house deterministic seed so bays vary across vernacular & treaty-port types.
float df_hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1099, 0.13787));
	a += dot(a, a.yzx + 21.3);
	return fract((a.x + a.y) * a.z);
}

vec3 district_finish(vec2 bay, vec2 kind, vec3 pigment, bool night, out vec3 light) {
	vec2 aa = clamp(fwidth(bay) * 0.6, vec2(0.002), vec2(0.19));
	light = vec3(0.0);
	float house_seed = floor(kind.y + 0.5);

	// 0: Running-bond Chongqing sandstone baokan retaining wall
	if (kind.x < 0.5) {
		vec2 stone = bay * vec2(1.6, 4.8);
		stone.x += mod(floor(stone.y), 2.0) * 0.5;
		float block_tone = df_hash(floor(stone) + house_seed * 0.37);
		vec2 joint = fract(stone);
		float seam_aa = clamp(max(aa.x, aa.y) * 2.0, 0.0, 0.08);
		float seam = smoothstep(0.89 - seam_aa, 1.0, max(joint.x, joint.y))
			* (1.0 - smoothstep(0.10, 0.19, max(aa.x, aa.y)));
		return pigment * (0.64 + 0.24 * block_tone - seam * 0.22);
	}

	// 2: Overlapping xiaoqingwa clay roof tile courses with eaves soot gradient
	if (kind.x > 1.5) {
		float barrel = 0.5 + 0.5 * sin(bay.x * 6.2831853 * 6.5);
		float course = smoothstep(0.82, 0.96, fract(bay.y * 4.5));
		float eaves_soot = 0.80 + 0.20 * smoothstep(0.0, 0.85, fract(bay.y));
		float tile_fade = 1.0 - smoothstep(0.08, 0.19, max(aa.x, aa.y));
		return pigment * eaves_soot * (0.74 + tile_fade * (0.18 * barrel - 0.16 * course));
	}

	// 1: 1900 Sichuan timber shophouse & treaty-port arched brick facade bays
	vec2 cell_id = floor(bay);
	vec2 uv_cell = fract(bay);
	vec2 p = abs(uv_cell - 0.5);
	float room = df_hash(cell_id + house_seed);
	float style = fract(house_seed * 0.3183099);

	// Blank masonry/plaster gable bays on ~22% of outer cells break modern apartment uniformity
	float blank_bay = step(0.78, df_hash(vec2(cell_id.x, house_seed * 1.7)));
	// Ground-floor semi-circular treaty-port arch or recessed shop arcade
	float is_ground = step(cell_id.y, 0.5);
	float arch_cut = smoothstep(0.32, 0.28, length(vec2(p.x * 1.15, max(uv_cell.y - 0.46, 0.0))));

	// Varied window proportions: tall casement (treaty-port) vs wider timber lattice (diaojiaolou)
	vec2 win_half = style > 0.5 ? vec2(0.22, 0.30) : vec2(0.27, 0.24);
	vec2 inset = 1.0 - smoothstep(win_half - aa, win_half + aa, p);
	float open_mask = mix(inset.x * inset.y, max(inset.x * step(uv_cell.y, 0.48), arch_cut) * step(0.06, uv_cell.y), is_ground * step(0.35, style));
	open_mask *= (1.0 - blank_bay * (1.0 - is_ground));

	// Cross-mullions (vertical + horizontal transom bar)
	float v_bar = smoothstep(0.012, 0.036, p.x);
	float h_bar = smoothstep(0.015, 0.042, abs(uv_cell.y - 0.58));
	float pane = open_mask * (0.38 + 0.62 * v_bar * h_bar);

	// Granite stringcourse band & vertical timber/brick pilaster framing
	float band = smoothstep(0.425, 0.455, p.y);
	vec3 trim_col = style > 0.5 ? vec3(0.74, 0.68, 0.56) : vec3(0.28, 0.20, 0.15);
	vec3 wall = mix(pigment, trim_col, band * 0.62);
	wall *= 1.0 - 0.46 * smoothstep(0.435, 0.475, p.x);

	if (night) {
		// Lower-density warm kerosene & gaslight occupancy (~30%)
		vec3 warm = mix(vec3(0.82, 0.30, 0.09), vec3(2.15, 1.08, 0.36), room);
		float lit_prob = smoothstep(0.56, 0.80, room);
		light = warm * (pane + 0.05 * open_mask * (1.0 - smoothstep(0.25, 0.50, length(p)))) * lit_prob;
	}
	return mix(wall, vec3(0.042, 0.064, 0.092), pane);
}
