@tool
class_name Level1_5Materials
extends RefCounted
## Shared procedural PBR material library for Backrooms Level 1.5 ("Inverted" / 反转地).
## Aged, weathered abandoned-building textures rendered as a cold monochrome photographic
## negative — smooth mottled peeling plaster, weathered concrete/faded corridor slabs,
## distressed negative floorboards, and darkness-radiating black fixtures (gl_compatibility safe).


# ---------------------------------------------------------------------------
# Deterministic Hash & Multi-Octave Value Noise Helpers (seamless 128x128)
# ---------------------------------------------------------------------------

static func _hash2(ix: int, iy: int, seed_val: int) -> float:
	var n: int = (ix * 374761393 + iy * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


static func _smooth_noise(x: float, y: float, period: int, seed_val: int) -> float:
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var fx := x - float(x0)
	var fy := y - float(y0)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var ix0 := posmod(x0, period)
	var iy0 := posmod(y0, period)
	var ix1 := posmod(x0 + 1, period)
	var iy1 := posmod(y0 + 1, period)
	var v00 := _hash2(ix0, iy0, seed_val)
	var v10 := _hash2(ix1, iy0, seed_val)
	var v01 := _hash2(ix0, iy1, seed_val)
	var v11 := _hash2(ix1, iy1, seed_val)
	var a := lerpf(v00, v10, ux)
	var b := lerpf(v01, v11, ux)
	return lerpf(a, b, uy)


static func _fbm_tile(x: int, y: int, size: int, base_freq: int, seed_val: int) -> float:
	var u := float(x) / float(size)
	var v := float(y) / float(size)
	var n1 := _smooth_noise(u * float(base_freq), v * float(base_freq), base_freq, seed_val)
	var n2 := _smooth_noise(u * float(base_freq * 2), v * float(base_freq * 2), base_freq * 2, seed_val + 17)
	var n3 := _smooth_noise(u * float(base_freq * 4), v * float(base_freq * 4), base_freq * 4, seed_val + 53)
	var n4 := _smooth_noise(u * float(base_freq * 8), v * float(base_freq * 8), base_freq * 8, seed_val + 97)
	return n1 * 0.46 + n2 * 0.28 + n3 * 0.16 + n4 * 0.10


# ---------------------------------------------------------------------------
# Procedural Texture Generators (128x128 RGBA8, seamless & gl_compatibility safe)
# ---------------------------------------------------------------------------

## Aged peeling/stained negative plaster wall (smooth natural weathering, zero camo/stripes)
static func _make_negative_plaster_texture(base: Color, stain: Color, peel_dark: Color, seed_val := 11) -> ImageTexture:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var cloud := _fbm_tile(x, y, s, 3, seed_val)
			var fine := _fbm_tile(x, y, s, 8, seed_val + 101)
			var grit := _hash2(x, y, seed_val + 211)
			var damp := clampf((cloud - 0.22) * 1.15 + (fine - 0.5) * 0.25, 0.0, 1.0)
			var c := base.lerp(stain, damp * 0.62)
			# Soft smoothstep water-stain / peeling plaster blotches (no hard jagged borders)
			var peel_t := smoothstep(0.64, 0.86, cloud * 0.72 + fine * 0.28)
			c = c.lerp(peel_dark, peel_t * 0.52)
			# Fine plaster stipple & film grain
			c = c.darkened((grit - 0.5) * 0.055) if grit > 0.5 else c.lightened((0.5 - grit) * 0.035)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## Aged mottled negative concrete / faded old corridor slabs (replaces checkerboard)
static func _make_negative_concrete_floor_texture(base: Color, wear_col: Color, seam_col: Color, seed_val := 37) -> ImageTexture:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var n_big := _fbm_tile(x, y, s, 3, seed_val)
			var n_med := _fbm_tile(x, y, s, 8, seed_val + 31)
			var grit := _hash2(x, y, seed_val + 79)
			var c := base.lerp(wear_col, clampf(n_big * 0.68 + n_med * 0.32, 0.0, 0.82))
			# Subtle aged concrete expansion seams (soft feathered edge, 64px slabs)
			var dx := mini(x % 64, 64 - (x % 64))
			var dy := mini(y % 64, 64 - (y % 64))
			var d_seam := mini(dx, dy)
			if d_seam == 0:
				c = c.lerp(seam_col, 0.58 + n_med * 0.22)
			elif d_seam == 1:
				c = c.lerp(seam_col, 0.24 + n_big * 0.14)
			# Soft organic wear patches
			var scuff := smoothstep(0.32, 0.14, n_big)
			c = c.lerp(seam_col, scuff * 0.42)
			c = c.darkened((grit - 0.5) * 0.065) if grit > 0.5 else c.lightened((0.5 - grit) * 0.035)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## Weathered negative floorboards / aged inverted wood
static func _make_inverted_wood_texture(base_col: Color, grain_col: Color, joint_col: Color, seed_val := 61) -> ImageTexture:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		var plank_idx := y / 24
		var py := y % 24
		var is_joint := (py == 0)
		var plank_tint := (_hash2(plank_idx, 3, seed_val) - 0.5) * 0.14
		for x in s:
			var n := _fbm_tile(x, y, s, 4, seed_val + plank_idx * 7)
			var wave := sin(float(y) * 0.38 + sin(float(x) * 0.09 + float(plank_idx)) * 1.4 + n * 2.2) * 0.5 + 0.5
			var grit := _hash2(x, y, seed_val + 149)
			var is_end_joint := (py > 0 and x == ((plank_idx * 47 + 19) % s))
			var c := base_col.lerp(grain_col, clampf(wave * 0.42 + n * 0.44 + plank_tint, 0.0, 0.85))
			if is_joint or is_end_joint:
				c = c.lerp(joint_col, 0.72)
			c = c.darkened((grit - 0.5) * 0.05) if grit > 0.5 else c.lightened((0.5 - grit) * 0.035)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_static_metal_texture(base: Color, bright: Color, dark: Color) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		var band := (sin(float(y) * 1.15) * 0.5 + 0.5) * 0.14
		var is_seam := (y == 0 or y == 32)
		for x in s:
			var h := (x * 73 + y * 151 + (x ^ y) * 19) % 29
			var static_bit := float(h) / 28.0
			var c := base.lerp(bright, band)
			if static_bit > 0.84:
				c = c.lerp(bright, 0.30)
			elif static_bit < 0.16:
				c = c.lerp(dark, 0.42)
			if is_seam:
				c = dark
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_obsidian_texture(base: Color, vein: Color, sheen: Color) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var v := _fbm_tile(x, y, s, 4, 97)
			var c := base.lerp(vein, clampf((v - 0.48) * 1.45, 0.0, 0.58))
			if absf(sin(float(x) * 0.19 + float(y) * 0.37 + v * 2.5)) > 0.968:
				c = c.lerp(sheen, 0.42)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# 7 Core Level 1.5 Inverted Monochrome Materials
# ---------------------------------------------------------------------------

## 1. Aged peeling negative plaster wall (cold ash-white with soft stains & damp mottling)
static func negative_wall_white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_negative_plaster_texture(
		Color("cfd4dc"), Color("8d94a0"), Color("3f454f"), 11
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.28, 0.28, 0.28)
	m.roughness = 0.88
	m.metallic = 0.0
	m.emission_enabled = true
	m.emission = Color("b6c0ce")
	m.emission_energy_multiplier = 0.045
	return m


## 2. Weathered dark negative trim/wallboard/baseboard (charcoal-slate with faded inverted edges)
static func negative_wall_black() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_negative_plaster_texture(
		Color("171a20"), Color("2e333d"), Color("4d5563"), 23
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.32, 0.32, 0.32)
	m.roughness = 0.78
	m.metallic = 0.04
	m.rim_enabled = true
	m.rim = 0.28
	m.rim_tint = 0.18
	m.emission_enabled = true
	m.emission = Color("141820")
	m.emission_energy_multiplier = 0.06
	return m


## 3. Aged mottled negative concrete / faded corridor slab floor (replaces checkerboard; keeps API name)
static func negative_floor_checker() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_negative_concrete_floor_texture(
		Color("b4bac4"), Color("747b87"), Color("2a2f38"), 37
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.28, 0.28, 0.28)
	m.roughness = 0.84
	m.metallic = 0.02
	m.emission_enabled = true
	m.emission = Color("1f242c")
	m.emission_energy_multiplier = 0.03
	return m


## 4. Light-absorbing pitch-black fluorescent bulb void with subtle cold-silver rim
static func black_bulb_void() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("040507")
	m.roughness = 0.18
	m.metallic = 0.12
	m.clearcoat_enabled = true
	m.clearcoat = 0.75
	m.clearcoat_roughness = 0.14
	m.rim_enabled = true
	m.rim = 0.72
	m.rim_tint = 0.10
	return m


## 5. Inverted aged bone-grey wood for upside-down domestic furniture
static func inverted_wood_bone() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_inverted_wood_texture(
		Color("cfd3da"), Color("868d99"), Color("343942"), 61
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.48, 0.48, 0.48)
	m.roughness = 0.74
	m.metallic = 0.02
	m.emission_enabled = true
	m.emission = Color("adb5c2")
	m.emission_energy_multiplier = 0.04
	return m


## 6. Cold-silver brushed & static-etched monochrome metal for fixtures and hardware
static func static_radio_metal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_static_metal_texture(
		Color("7c8490"), Color("c6cedb"), Color("262b34")
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.8, 0.8, 0.8)
	m.metallic = 0.72
	m.roughness = 0.38
	m.rim_enabled = true
	m.rim = 0.30
	m.rim_tint = 0.15
	return m


## 7. Obsidian negative-black Core Door & portal casing (sharp edge separation in gl_compatibility)
static func core_door_obsidian() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_obsidian_texture(
		Color("0c0e13"), Color("222732"), Color("646e82")
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.50, 0.50, 0.50)
	m.metallic = 0.22
	m.roughness = 0.36
	m.clearcoat_enabled = true
	m.clearcoat = 0.45
	m.clearcoat_roughness = 0.20
	m.rim_enabled = true
	m.rim = 0.58
	m.rim_tint = 0.18
	m.emission_enabled = true
	m.emission = Color("11151e")
	m.emission_energy_multiplier = 0.12
	return m


# ---------------------------------------------------------------------------
# Supplementary Negative-Glow & Halo Materials for Level 1.5 Parts
# ---------------------------------------------------------------------------

## Cold-silver rim halo around black light-absorbing bulbs
static func cold_silver_halo() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.76, 0.83, 0.92, 0.52)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color("a8bdd6")
	m.emission_energy_multiplier = 1.05
	return m


## Cold-white negative glow seeping through the ajar Core Door seam
static func core_seam_glow() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ecf4ff")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color("d8e8ff")
	m.emission_energy_multiplier = 2.4
	return m


## Soft translucent light-spill plane for the Core Door crack
static func core_seam_spill() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.84, 0.92, 1.0, 0.24)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m
