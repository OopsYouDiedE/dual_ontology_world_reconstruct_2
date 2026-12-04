@tool
class_name Level94Materials
extends RefCounted

## Shared procedural PBR material library for Backrooms Level 94 ("Motion").
## Visual reference: Backrooms Wikidot Level 94 — 1930s grainy stop-motion town,
## infinite bright grass hills, and the floating Castle of Transparent Mountain.
## All methods return StandardMaterial3D with deterministic procedural ImageTextures
## so they render immediately in both the Godot editor (@tool) and gl_compatibility.

static var _cache: Dictionary = {}


static func _hash01(x: int, y: int, seed_val: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	n = (n ^ (n >> 16)) & 0x7fffffff
	return float(n % 10000) / 10000.0


static func _smooth_noise(fx: float, fy: float, period: int, seed_val: int) -> float:
	var x0: int = int(floor(fx))
	var y0: int = int(floor(fy))
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var sx: float = tx * tx * (3.0 - 2.0 * tx)
	var sy: float = ty * ty * (3.0 - 2.0 * ty)
	var ix0: int = posmod(x0, period)
	var iy0: int = posmod(y0, period)
	var ix1: int = posmod(x0 + 1, period)
	var iy1: int = posmod(y0 + 1, period)
	var a: float = _hash01(ix0, iy0, seed_val)
	var b: float = _hash01(ix1, iy0, seed_val)
	var c: float = _hash01(ix0, iy1, seed_val)
	var d: float = _hash01(ix1, iy1, seed_val)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)


static func _normal_from_height(heights: PackedFloat32Array, size: int, strength: float) -> ImageTexture:
	var nrm_img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		var ym: int = posmod(y - 1, size)
		var yp: int = posmod(y + 1, size)
		for x in size:
			var xm: int = posmod(x - 1, size)
			var xp: int = posmod(x + 1, size)
			var hl: float = heights[y * size + xm]
			var hr: float = heights[y * size + xp]
			var hd: float = heights[ym * size + x]
			var hu: float = heights[yp * size + x]
			var dx: float = (hl - hr) * strength
			var dy: float = (hd - hu) * strength
			var n := Vector3(dx, dy, 1.0).normalized()
			nrm_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	nrm_img.generate_mipmaps()
	return ImageTexture.create_from_image(nrm_img)


static func _make_grainy_textures(
	base_col: Color,
	accent_col: Color,
	seed_val: int,
	freq_low: float,
	freq_high: float,
	grain_amp: float,
	normal_strength: float,
	size: int = 64
) -> Dictionary:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(size * size)
	var p_low: int = maxi(2, int(round(freq_low)))
	var p_high: int = maxi(4, int(round(freq_high)))

	for y in size:
		var v: float = float(y) / float(size)
		for x in size:
			var u: float = float(x) / float(size)
			var n1: float = _smooth_noise(u * float(p_low), v * float(p_low), p_low, seed_val)
			var n2: float = _smooth_noise(u * float(p_high), v * float(p_high), p_high, seed_val + 17)
			var film_grain: float = _hash01(x, y, seed_val + 91)
			var h: float = n1 * 0.55 + n2 * 0.30 + film_grain * 0.15
			heights[y * size + x] = h
			var mix_t: float = clampf((h - 0.5) * 1.6 + 0.5, 0.0, 1.0)
			var col: Color = base_col.lerp(accent_col, mix_t * 0.45)
			var g_shift: float = (film_grain - 0.5) * grain_amp
			col = Color(
				clampf(col.r + g_shift, 0.0, 1.0),
				clampf(col.g + g_shift, 0.0, 1.0),
				clampf(col.b + g_shift * 0.85, 0.0, 1.0),
				base_col.a
			)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(img),
		"normal": _normal_from_height(heights, size, normal_strength),
	}


## 1. 1930s stop-motion pastel stucco / clay plaster (handcrafted miniature feel).
static func stucco_1930s_pastel(tint: Color = Color(0.945, 0.895, 0.785, 1.0)) -> StandardMaterial3D:
	var key := "stucco_1930s_pastel_%s" % tint.to_html(false)
	if _cache.has(key):
		return _cache[key]

	var shadow_tint := tint.darkened(0.14)
	var tex := _make_grainy_textures(tint, shadow_tint, 101, 5.0, 22.0, 0.115, 2.2, 64)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_Stucco1930sPastel"
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.albedo_texture = tex["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.normal_scale = 0.92
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.85, 0.85, 0.85)
	mat.roughness = 0.94
	mat.metallic = 0.0
	mat.metallic_specular = 0.10
	_cache[key] = mat
	return mat


## 2. Grainy 1930s town square cobblestone paving.
static func cobblestone_grainy() -> StandardMaterial3D:
	const KEY := "cobblestone_grainy"
	if _cache.has(KEY):
		return _cache[KEY]

	const SIZE := 64
	const COLS := 4
	const ROWS := 8
	var cw: float = float(SIZE) / float(COLS)
	var ch: float = float(SIZE) / float(ROWS)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)

	var mortar := Color(0.46, 0.43, 0.39, 1.0)
	var stone_a := Color(0.74, 0.70, 0.64, 1.0)
	var stone_b := Color(0.62, 0.59, 0.54, 1.0)

	for y in SIZE:
		var row: int = int(floor(float(y) / ch))
		var row_offset: float = (cw * 0.5) if (row % 2 == 1) else 0.0
		var ly: float = fposmod(float(y), ch) / ch
		for x in SIZE:
			var sx_f: float = fposmod(float(x) + row_offset, float(SIZE))
			var col_i: int = int(floor(sx_f / cw))
			var lx: float = fposmod(sx_f, cw) / cw
			var dx: float = absf(lx - 0.5) * 2.0
			var dy: float = absf(ly - 0.5) * 2.0
			var edge: float = maxf(dx * 0.92, dy * 0.88)
			var rounded: float = sqrt(dx * dx * 0.45 + dy * dy * 0.55)
			var grain: float = _hash01(x, y, 207)
			var stone_id: float = _hash01(col_i, row, 211)
			if edge > 0.84 or rounded > 0.92:
				heights[y * SIZE + x] = 0.12 + grain * 0.08
				var mc := mortar.darkened((grain - 0.5) * 0.10)
				img.set_pixel(x, y, mc)
			else:
				var dome: float = clampf(1.0 - rounded * 0.65, 0.25, 1.0)
				heights[y * SIZE + x] = 0.35 + dome * 0.55 + (grain - 0.5) * 0.12
				var sc: Color = stone_a.lerp(stone_b, stone_id)
				var g_shift: float = (grain - 0.5) * 0.08
				img.set_pixel(x, y, Color(
					clampf(sc.r + g_shift, 0.0, 1.0),
					clampf(sc.g + g_shift, 0.0, 1.0),
					clampf(sc.b + g_shift, 0.0, 1.0),
					1.0
				))

	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_CobblestoneGrainy"
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = _normal_from_height(heights, SIZE, 2.4)
	mat.normal_scale = 1.05
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.68, 0.68, 0.68)
	mat.roughness = 0.92
	mat.metallic = 0.0
	mat.metallic_specular = 0.14
	_cache[KEY] = mat
	return mat


## 3. Bright infinite rolling grass hills with stop-motion flocked grain.
static func grass_hill_bright() -> StandardMaterial3D:
	const KEY := "grass_hill_bright"
	if _cache.has(KEY):
		return _cache[KEY]

	var tex := _make_grainy_textures(
		Color(0.39, 0.69, 0.27, 1.0),
		Color(0.51, 0.77, 0.33, 1.0),
		307,
		6.0,
		26.0,
		0.125,
		2.3,
		64
	)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_GrassHillBright"
	mat.albedo_texture = tex["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.normal_scale = 0.88
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat.roughness = 0.96
	mat.metallic = 0.0
	mat.metallic_specular = 0.08
	_cache[KEY] = mat
	return mat


## 4. Vintage 1930s warm charcoal asphalt road surface.
static func asphalt_vintage() -> StandardMaterial3D:
	const KEY := "asphalt_vintage"
	if _cache.has(KEY):
		return _cache[KEY]

	var tex := _make_grainy_textures(
		Color(0.28, 0.28, 0.30, 1.0),
		Color(0.38, 0.37, 0.36, 1.0),
		409,
		7.0,
		28.0,
		0.13,
		2.4,
		64
	)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_AsphaltVintage"
	mat.albedo_texture = tex["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.normal_scale = 0.72
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	mat.roughness = 0.91
	mat.metallic = 0.0
	mat.metallic_specular = 0.16
	_cache[KEY] = mat
	return mat


## 5. Floating Castle of Transparent Mountain — translucent crystalline glass-stone.
static func castle_transparent_stone() -> StandardMaterial3D:
	const KEY := "castle_transparent_stone"
	if _cache.has(KEY):
		return _cache[KEY]

	var tex := _make_grainy_textures(
		Color(0.76, 0.89, 0.96, 0.58),
		Color(0.92, 0.97, 1.0, 0.58),
		521,
		4.0,
		12.0,
		0.035,
		1.1,
		64
	)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_CastleTransparentStone"
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.84, 0.94, 0.99, 0.56)
	mat.albedo_texture = tex["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.normal_scale = 0.40
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	mat.roughness = 0.16
	mat.metallic = 0.08
	mat.metallic_specular = 0.85
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.70
	mat.clearcoat_roughness = 0.10
	mat.emission_enabled = true
	mat.emission = Color(0.68, 0.88, 0.98, 1.0)
	mat.emission_energy_multiplier = 0.28
	_cache[KEY] = mat
	return mat


## 6. Brightly lit Castle Funhouse interior pastel-checker tile.
static func funhouse_bright_tile() -> StandardMaterial3D:
	const KEY := "funhouse_bright_tile"
	if _cache.has(KEY):
		return _cache[KEY]

	const SIZE := 64
	const CELL := 32
	const GROUT := 2
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)

	var tile_cream := Color(0.97, 0.95, 0.88, 1.0)
	var tile_mint := Color(0.76, 0.91, 0.90, 1.0)
	var tile_coral := Color(0.95, 0.80, 0.77, 1.0)
	var grout_col := Color(0.72, 0.72, 0.70, 1.0)

	for y in SIZE:
		var ly: int = y % CELL
		var ty: int = int(y / CELL)
		for x in SIZE:
			var lx: int = x % CELL
			var tx: int = int(x / CELL)
			var in_grout: bool = lx < GROUT or ly < GROUT or lx >= CELL - 1 or ly >= CELL - 1
			var grain: float = (_hash01(x, y, 613) - 0.5) * 0.025
			if in_grout:
				heights[y * SIZE + x] = 0.15
				img.set_pixel(x, y, grout_col)
			else:
				heights[y * SIZE + x] = 0.85
				var col: Color = tile_cream
				if (tx + ty) % 2 == 1:
					col = tile_mint if ty == 0 else tile_coral
				img.set_pixel(x, y, Color(
					clampf(col.r + grain, 0.0, 1.0),
					clampf(col.g + grain, 0.0, 1.0),
					clampf(col.b + grain, 0.0, 1.0),
					1.0
				))

	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_FunhouseBrightTile"
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = _normal_from_height(heights, SIZE, 1.6)
	mat.normal_scale = 0.45
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.85, 0.85, 0.85)
	mat.roughness = 0.24
	mat.metallic = 0.02
	mat.metallic_specular = 0.65
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.55
	mat.clearcoat_roughness = 0.15
	_cache[KEY] = mat
	return mat


## 7. Clear, faintly glowing Almond Water for the town fountain and bottles.
static func water_almond_fountain() -> StandardMaterial3D:
	const KEY := "water_almond_fountain"
	if _cache.has(KEY):
		return _cache[KEY]

	const SIZE := 64
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)
	for y in SIZE:
		var v: float = float(y) / float(SIZE) * TAU
		for x in SIZE:
			var u: float = float(x) / float(SIZE) * TAU
			var ripple: float = 0.5 + 0.25 * sin(u * 2.0 + sin(v * 2.0)) + 0.25 * cos(v * 3.0 - u)
			heights[y * SIZE + x] = ripple

	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_WaterAlmondFountain"
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.74, 0.93, 0.95, 0.78)
	mat.normal_enabled = true
	mat.normal_texture = _normal_from_height(heights, SIZE, 0.9)
	mat.normal_scale = 0.35
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(1.2, 1.2, 1.2)
	mat.roughness = 0.10
	mat.metallic = 0.05
	mat.metallic_specular = 0.88
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.65
	mat.clearcoat_roughness = 0.08
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.89, 0.94, 1.0)
	mat.emission_energy_multiplier = 0.48
	_cache[KEY] = mat
	return mat


## 8. Handcrafted vintage wood for miniature studio props, crates, and water tower.
static func wood_miniature_studio() -> StandardMaterial3D:
	const KEY := "wood_miniature_studio"
	if _cache.has(KEY):
		return _cache[KEY]

	const SIZE := 64
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)

	var wood_light := Color(0.60, 0.44, 0.29, 1.0)
	var wood_dark := Color(0.41, 0.28, 0.17, 1.0)
	var plank_seam := Color(0.24, 0.16, 0.10, 1.0)

	for y in SIZE:
		var v: float = float(y) / float(SIZE)
		for x in SIZE:
			var u: float = float(x) / float(SIZE)
			var plank_x: int = x % 16
			var warp: float = _smooth_noise(u * 4.0, v * 4.0, 4, 809) * 0.35
			var ring: float = 0.5 + 0.5 * sin((u * 14.0 + warp * 5.0) * TAU)
			var fiber: float = _smooth_noise(u * 32.0, v * 6.0, 32, 821)
			var grain: float = (_hash01(x, y, 829) - 0.5) * 0.05
			if plank_x == 0:
				heights[y * SIZE + x] = 0.10
				img.set_pixel(x, y, plank_seam)
			else:
				var t: float = clampf(ring * 0.55 + fiber * 0.45, 0.0, 1.0)
				heights[y * SIZE + x] = 0.35 + t * 0.55
				var col: Color = wood_dark.lerp(wood_light, t)
				img.set_pixel(x, y, Color(
					clampf(col.r + grain, 0.0, 1.0),
					clampf(col.g + grain, 0.0, 1.0),
					clampf(col.b + grain, 0.0, 1.0),
					1.0
				))

	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L94_WoodMiniatureStudio"
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = _normal_from_height(heights, SIZE, 1.8)
	mat.normal_scale = 0.65
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.80, 0.80, 0.80)
	mat.roughness = 0.86
	mat.metallic = 0.0
	mat.metallic_specular = 0.14
	_cache[KEY] = mat
	return mat


## 9. Shared tactile handcrafted clay/flocked micro-grain detail maps for town & grass hills.
static func handcrafted_detail_textures() -> Dictionary:
	const KEY := "_handcrafted_detail_textures"
	if _cache.has(KEY):
		return _cache[KEY]

	const SIZE := 64
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)
	for y in SIZE:
		var v: float = float(y) / float(SIZE)
		for x in SIZE:
			var u: float = float(x) / float(SIZE)
			var clump: float = _smooth_noise(u * 8.0, v * 8.0, 8, 941)
			var fine: float = _smooth_noise(u * 24.0, v * 24.0, 24, 953)
			var speck: float = _hash01(x, y, 977)
			var h: float = clump * 0.45 + fine * 0.35 + speck * 0.20
			heights[y * SIZE + x] = h
			# Multiply-friendly neutral-warm handmade micro-grain around 0.88..1.00
			var tone: float = clampf(0.86 + h * 0.18 + (speck - 0.5) * 0.08, 0.74, 1.0)
			img.set_pixel(x, y, Color(tone, tone * 0.995, tone * 0.975, 1.0))

	img.generate_mipmaps()
	var result := {
		"albedo": ImageTexture.create_from_image(img),
		"normal": _normal_from_height(heights, SIZE, 2.2),
	}
	_cache[KEY] = result
	return result
