@tool
class_name Level37_1Materials
extends RefCounted

## Shared procedural PBR material library for Backrooms Level 37.1
## ("The Sanguine Reservoir" / 猩红蓄水池).
## Designed for Godot 4.7.2 gl_compatibility: preserves dark-crimson atmosphere
## depth, specular wet-tile hierarchy, and readable silhouettes without dead black.

static var _tile_crimson_cache: StandardMaterial3D
static var _tile_dark_wet_cache: StandardMaterial3D
static var _water_sanguine_cache: StandardMaterial3D
static var _sprout_red_cache: StandardMaterial3D
static var _arch_rusted_cache: StandardMaterial3D
static var _note_parchment_cache: StandardMaterial3D


# ---------------------------------------------------------------------------
# Procedural Texture Generators (64x64 RGBA8 with mipmaps, gl_compatibility safe)
# ---------------------------------------------------------------------------

static func _make_ceramic_tile_maps(
	base_col: Color,
	bevel_col: Color,
	grout_col: Color,
	stain_col: Color,
	stain_strength: float = 0.42,
	cells: int = 2
) -> Dictionary:
	const SIZE := 64
	var cell_px := SIZE / cells
	const GROUT := 2

	var albedo_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var normal_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

	for y in SIZE:
		var cy := y / cell_px
		var ly := y % cell_px
		for x in SIZE:
			var cx := x / cell_px
			var lx := x % cell_px
			var in_grout := (lx < GROUT or lx >= cell_px - 1 or ly < GROUT or ly >= cell_px - 1)
			if in_grout:
				albedo_img.set_pixel(x, y, grout_col)
				normal_img.set_pixel(x, y, Color(0.5, 0.5, 1.0, 1.0))
			else:
				var dx_min := mini(lx - GROUT, (cell_px - 2) - lx)
				var dy_min := mini(ly - GROUT, (cell_px - 2) - ly)
				var edge_d := mini(dx_min, dy_min)
				var col := base_col
				var nx := 0.0
				var ny := 0.0

				if edge_d < 2:
					var t := float(edge_d) / 2.0
					col = bevel_col.lerp(base_col, t)
					if lx - GROUT < 2:
						nx = -0.36 * (1.0 - t)
					elif (cell_px - 2) - lx < 2:
						nx = 0.36 * (1.0 - t)
					if ly - GROUT < 2:
						ny = -0.36 * (1.0 - t)
					elif (cell_px - 2) - ly < 2:
						ny = 0.36 * (1.0 - t)

				# Subtle per-tile tonal variation
				var micro := float(((cx * 17 + cy * 31) % 7) - 3) * 0.007
				col = Color(
					clampf(col.r + micro, 0.0, 1.0),
					clampf(col.g + micro * 0.85, 0.0, 1.0),
					clampf(col.b + micro * 0.85, 0.0, 1.0),
					1.0
				)

				# Crimson mineral seepage & downward drip mottling near seams
				var fx := float(x) / float(SIZE) * TAU
				var fy := float(y) / float(SIZE) * TAU
				var mottle := 0.5 + 0.30 * sin(fx * 2.0 + sin(fy * 2.0)) + 0.20 * cos(fy * 3.0 - fx)
				var seam_bleed := clampf(1.0 - float(edge_d) / 6.0, 0.0, 1.0) * 0.42
				var stain_t := clampf((maxf(mottle - 0.52, 0.0) * 1.45 + seam_bleed) * stain_strength, 0.0, 0.78)
				col = col.lerp(stain_col, stain_t)

				albedo_img.set_pixel(x, y, col)
				var n := Vector3(nx, ny, 1.0).normalized()
				normal_img.set_pixel(
					x,
					y,
					Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0)
				)

	albedo_img.generate_mipmaps()
	normal_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}


static func _make_viscous_water_maps() -> Dictionary:
	const SIZE := 64
	var albedo_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var normal_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

	var trough_col := Color(0.05, 0.005, 0.008, 1.0)
	var mid_col := Color(0.14, 0.012, 0.016, 1.0)
	var ridge_col := Color(0.28, 0.025, 0.032, 1.0)

	for y in SIZE:
		var fy := float(y) / float(SIZE) * TAU
		for x in SIZE:
			var fx := float(x) / float(SIZE) * TAU
			var w1 := sin(fx * 2.0 + cos(fy * 2.0) * 0.85)
			var w2 := cos(fy * 3.0 - sin(fx * 2.0) * 0.75)
			var h := 0.5 + 0.28 * w1 + 0.22 * w2
			var col: Color
			if h < 0.5:
				col = trough_col.lerp(mid_col, h * 2.0)
			else:
				col = mid_col.lerp(ridge_col, (h - 0.5) * 2.0)
			albedo_img.set_pixel(x, y, col)

			var dx := cos(fx * 2.0 + cos(fy * 2.0) * 0.85) * 0.26
			var dy := -sin(fy * 3.0 - sin(fx * 2.0) * 0.75) * 0.26
			var n := Vector3(-dx, -dy, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))

	albedo_img.generate_mipmaps()
	normal_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}


static func _make_sprout_vein_texture() -> ImageTexture:
	const SIZE := 64
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var deep_stem := Color(0.48, 0.04, 0.05, 1.0)
	var bright_vein := Color(1.0, 0.22, 0.16, 1.0)
	for y in SIZE:
		var fy := float(y) / float(SIZE) * TAU
		for x in SIZE:
			var fx := float(x) / float(SIZE) * TAU
			var rib := 0.5 + 0.5 * sin(fx * 6.0 + sin(fy * 2.0) * 0.9)
			var pulse := 0.5 + 0.5 * cos(fy * 3.0)
			var t := clampf(rib * 0.65 + pulse * 0.35, 0.0, 1.0)
			img.set_pixel(x, y, deep_stem.lerp(bright_vein, t))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_rusted_trim_maps() -> Dictionary:
	const SIZE := 64
	var albedo_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var normal_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

	var iron_dark := Color(0.24, 0.16, 0.16, 1.0)
	var rust_mid := Color(0.48, 0.19, 0.14, 1.0)
	var rust_bright := Color(0.64, 0.28, 0.18, 1.0)

	for y in SIZE:
		var fy := float(y) / float(SIZE) * TAU
		for x in SIZE:
			var fx := float(x) / float(SIZE) * TAU
			var streak := 0.5 + 0.5 * sin(fx * 4.0 + sin(fy) * 1.4)
			var pit := float(((x * 37 + y * 59 + (x ^ y) * 13) % 19)) / 18.0
			var v := clampf(streak * 0.55 + pit * 0.45, 0.0, 1.0)
			var col := iron_dark.lerp(rust_mid, v)
			if v > 0.74:
				col = col.lerp(rust_bright, (v - 0.74) * 2.4)
			albedo_img.set_pixel(x, y, col)

			var bump := (pit - 0.5) * 0.32
			var n := Vector3(bump, (streak - 0.5) * 0.22, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))

	albedo_img.generate_mipmaps()
	normal_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}


static func _make_blood_parchment_texture() -> ImageTexture:
	const SIZE := 64
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

	var paper_base := Color(0.84, 0.77, 0.67, 1.0)
	var paper_damp := Color(0.64, 0.54, 0.46, 1.0)
	var ink_col := Color(0.22, 0.16, 0.15, 1.0)
	var blood_stain := Color(0.46, 0.05, 0.06, 1.0)

	for y in SIZE:
		var fy := float(y) / float(SIZE)
		for x in SIZE:
			var fx := float(x) / float(SIZE)
			var grain := float(((x * 29 + y * 47) % 17)) / 16.0 * 0.08
			var col := paper_base.darkened(grain)

			# Damp edge darkening
			var edge_dist := minf(minf(fx, 1.0 - fx), minf(fy, 1.0 - fy))
			if edge_dist < 0.14:
				col = col.lerp(paper_damp, (1.0 - edge_dist / 0.14) * 0.65)

			# Faint horizontal handwritten rumor lines
			if fx > 0.12 and fx < 0.86 and fy > 0.14 and fy < 0.84:
				if (y % 7) == 2:
					var stroke := sin(float(x) * 0.95 + float(y) * 0.37)
					if stroke > -0.25:
						col = col.lerp(ink_col, 0.58)

			# Crimson blood blotches in lower-right & upper-left corners
			var d1 := Vector2(fx - 0.80, fy - 0.78).length()
			var d2 := Vector2(fx - 0.18, fy - 0.20).length()
			if d1 < 0.24:
				var bt := clampf(1.0 - d1 / 0.24, 0.0, 1.0)
				col = col.lerp(blood_stain, bt * 0.78)
			if d2 < 0.14:
				var bt2 := clampf(1.0 - d2 / 0.14, 0.0, 1.0)
				col = col.lerp(blood_stain, bt2 * 0.55)

			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# 6 Core Level 37.1 Procedural StandardMaterial3D Definitions
# ---------------------------------------------------------------------------

## 1. Blood-stained off-white ceramic tile for upper walls, colonnades, and arches.
static func tile_crimson_stained() -> StandardMaterial3D:
	if _tile_crimson_cache != null:
		return _tile_crimson_cache

	var maps := _make_ceramic_tile_maps(
		Color(0.36, 0.36, 0.38, 1.0),
		Color(0.26, 0.25, 0.27, 1.0),
		Color(0.10, 0.06, 0.07, 1.0),
		Color(0.24, 0.06, 0.08, 1.0),
		0.45,
		2
	)
	var m := StandardMaterial3D.new()
	m.resource_name = "L37_1_TileCrimsonStained"
	m.albedo_color = Color(0.38, 0.39, 0.42, 1.0)
	m.albedo_texture = maps["albedo"]
	m.normal_enabled = true
	m.normal_texture = maps["normal"]
	m.normal_scale = 0.70
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.60, 1.60, 1.60)
	m.metallic = 0.05
	m.roughness = 0.22
	m.metallic_specular = 0.70
	m.clearcoat_enabled = true
	m.clearcoat = 0.70
	m.clearcoat_roughness = 0.14
	# Cool damp off-white shadow floor prevents dead black without dyeing tiles neon red
	m.emission_enabled = true
	m.emission = Color(0.025, 0.027, 0.032, 1.0)
	m.emission_energy_multiplier = 0.04
	_tile_crimson_cache = m
	return m


## 2. Dark wet soaked ceramic tile for lower waterlines, plinths, and deep basin floors.
static func tile_dark_wet() -> StandardMaterial3D:
	if _tile_dark_wet_cache != null:
		return _tile_dark_wet_cache

	var maps := _make_ceramic_tile_maps(
		Color(0.18, 0.16, 0.18, 1.0),
		Color(0.12, 0.10, 0.12, 1.0),
		Color(0.07, 0.03, 0.04, 1.0),
		Color(0.18, 0.03, 0.04, 1.0),
		0.62,
		2
	)
	var m := StandardMaterial3D.new()
	m.resource_name = "L37_1_TileDarkWet"
	m.albedo_color = Color(0.28, 0.28, 0.31, 1.0)
	m.albedo_texture = maps["albedo"]
	m.normal_enabled = true
	m.normal_texture = maps["normal"]
	m.normal_scale = 0.80
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.60, 1.60, 1.60)
	m.metallic = 0.10
	m.roughness = 0.14
	m.metallic_specular = 0.80
	m.clearcoat_enabled = true
	m.clearcoat = 0.90
	m.clearcoat_roughness = 0.08
	m.rim_enabled = true
	m.rim = 0.36
	m.rim_tint = 0.45
	# Cold damp grey-slate shadow floor keeps soaked geometry legible under gl_compatibility
	m.emission_enabled = true
	m.emission = Color(0.020, 0.020, 0.024, 1.0)
	m.emission_energy_multiplier = 0.03
	_tile_dark_wet_cache = m
	return m


## 3. Thick, clinging crimson reservoir water ("viscous, as if not letting go").
static func water_sanguine_viscous() -> StandardMaterial3D:
	if _water_sanguine_cache != null:
		return _water_sanguine_cache

	var maps := _make_viscous_water_maps()
	var m := StandardMaterial3D.new()
	m.resource_name = "L37_1_WaterSanguineViscous"
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.0627, 0.0078, 0.0157, 0.94)
	m.albedo_texture = maps["albedo"]
	m.normal_enabled = true
	m.normal_texture = maps["normal"]
	m.normal_scale = 0.45
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.42, 0.42, 0.42)
	m.metallic = 0.20
	m.roughness = 0.05
	m.metallic_specular = 0.96
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.04
	m.emission_enabled = true
	m.emission = Color(0.045, 0.004, 0.006, 1.0)
	m.emission_energy_multiplier = 0.18
	_water_sanguine_cache = m
	return m


## 4. Bioluminescent crimson red sprouts / red moss — sole natural glow in deep zones.
static func sprout_red_emissive() -> StandardMaterial3D:
	if _sprout_red_cache != null:
		return _sprout_red_cache

	var m := StandardMaterial3D.new()
	m.resource_name = "L37_1_SproutRedEmissive"
	m.albedo_color = Color(0.78, 0.09, 0.12, 1.0)
	m.albedo_texture = _make_sprout_vein_texture()
	m.roughness = 0.24
	m.metallic = 0.02
	m.clearcoat_enabled = true
	m.clearcoat = 0.45
	m.clearcoat_roughness = 0.18
	m.emission_enabled = true
	m.emission = Color(0.84, 0.085, 0.115, 1.0)
	m.emission_energy_multiplier = 2.6
	m.rim_enabled = true
	m.rim = 0.55
	m.rim_tint = 0.75
	_sprout_red_cache = m
	return m


## 5. Oxidized iron & crimson-rusted architectural trim for arches, collars, and grates.
static func arch_rusted_trim() -> StandardMaterial3D:
	if _arch_rusted_cache != null:
		return _arch_rusted_cache

	var maps := _make_rusted_trim_maps()
	var m := StandardMaterial3D.new()
	m.resource_name = "L37_1_ArchRustedTrim"
	m.albedo_color = Color(0.34, 0.24, 0.24, 1.0)
	m.albedo_texture = maps["albedo"]
	m.normal_enabled = true
	m.normal_texture = maps["normal"]
	m.normal_scale = 0.85
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.15, 1.15, 1.15)
	m.metallic = 0.62
	m.roughness = 0.46
	m.metallic_specular = 0.68
	m.rim_enabled = true
	m.rim = 0.32
	m.rim_tint = 0.35
	m.emission_enabled = true
	m.emission = Color(0.035, 0.012, 0.012, 1.0)
	m.emission_energy_multiplier = 0.05
	_arch_rusted_cache = m
	return m


## 6. Damp, blood-stained parchment for contradictory wanderer rumor notes.
static func note_parchment_blood() -> StandardMaterial3D:
	if _note_parchment_cache != null:
		return _note_parchment_cache

	var m := StandardMaterial3D.new()
	m.resource_name = "L37_1_NoteParchmentBlood"
	m.albedo_color = Color(0.94, 0.88, 0.82, 1.0)
	m.albedo_texture = _make_blood_parchment_texture()
	m.roughness = 0.76
	m.metallic = 0.0
	m.metallic_specular = 0.25
	m.emission_enabled = true
	m.emission = Color(0.20, 0.13, 0.11, 1.0)
	m.emission_energy_multiplier = 0.26
	_note_parchment_cache = m
	return m
