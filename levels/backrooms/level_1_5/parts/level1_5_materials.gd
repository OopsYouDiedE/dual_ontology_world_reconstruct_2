@tool
class_name Level1_5Materials
extends RefCounted
## Shared procedural PBR material library for Backrooms Level 1.5 ("Inverted" / 反转地).
## High-contrast photographic-negative black-and-white monochrome palette with
## crisp silhouette separation and non-crushed blacks under OpenGL Compatibility.


# ---------------------------------------------------------------------------
# Procedural Texture Generators (64x64 RGBA8, seamless & gl_compatibility safe)
# ---------------------------------------------------------------------------

static func _make_negative_plaster_texture(base: Color, streak: Color, seam: Color, contrast := 0.08) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var is_seam := (x == 0 or x == 32)
			var vert_rib := (sin(float(x) * 0.7854) * 0.5 + 0.5) * contrast
			var grain := (sin(float(x) * 0.37 + float(y) * 0.61) * 0.5 + 0.5) * (contrast * 0.55)
			var speck := float((x * 23 + y * 41) % 13) * 0.003
			var c := base.lerp(streak, clampf(vert_rib + grain + speck, 0.0, 0.45))
			if is_seam:
				c = seam
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_checker_texture(light_col: Color, dark_col: Color, grout_col: Color, cells := 4) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var step := s / cells
	for y in s:
		var gy := y / step
		var ly := y % step
		for x in s:
			var gx := x / step
			var lx := x % step
			var is_grout := lx == 0 or ly == 0
			var is_light := ((gx + gy) % 2) == 0
			var wear := (sin(float(x) * 0.43 + float(y) * 0.29) * 0.5 + 0.5) * 0.045
			var c: Color
			if is_grout:
				c = grout_col
			elif is_light:
				c = light_col.darkened(wear)
			else:
				c = dark_col.lightened(wear * 0.65)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_inverted_wood_texture(bone_col: Color, grain_col: Color, joint_col: Color) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		var is_joint := (y == 0 or y == 32)
		for x in s:
			var wave := sin(float(y) * 0.65 + sin(float(x) * 0.18) * 1.6) * 0.5 + 0.5
			var fine := (sin(float(y) * 1.9 + float(x) * 0.11) * 0.5 + 0.5) * 0.35
			var t := clampf((wave * 0.65 + fine) * 0.42, 0.0, 0.55)
			var c := joint_col if is_joint else bone_col.lerp(grain_col, t)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_static_metal_texture(base: Color, bright: Color, dark: Color) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		var band := (sin(float(y) * 1.15) * 0.5 + 0.5) * 0.16
		var is_seam := (y == 0 or y == 32)
		for x in s:
			var h := (x * 73 + y * 151 + (x ^ y) * 19) % 29
			var static_bit := float(h) / 28.0
			var c := base.lerp(bright, band)
			if static_bit > 0.82:
				c = c.lerp(bright, 0.35)
			elif static_bit < 0.14:
				c = c.lerp(dark, 0.38)
			if is_seam:
				c = dark
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_obsidian_texture(base: Color, vein: Color, sheen: Color) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var n1 := sin(float(x) * 0.23 + float(y) * 0.31) * 0.5 + 0.5
			var n2 := sin(float(x) * 0.57 - float(y) * 0.41) * 0.5 + 0.5
			var v := n1 * 0.6 + n2 * 0.4
			var c := base.lerp(vein, clampf((v - 0.55) * 1.35, 0.0, 0.55))
			if absf(sin(float(x) * 0.19 + float(y) * 0.37)) > 0.965:
				c = c.lerp(sheen, 0.45)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# 7 Core Level 1.5 Inverted Monochrome Materials
# ---------------------------------------------------------------------------

## 1. High-contrast negative white wall (naturally self-lit, crisp pinstripe/seam read)
static func negative_wall_white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_negative_plaster_texture(
		Color("f2f4f7"), Color("cfd5de"), Color("5a606b"), 0.10
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.roughness = 0.72
	m.metallic = 0.0
	m.emission_enabled = true
	m.emission = Color("e8edf5")
	m.emission_energy_multiplier = 0.14
	return m


## 2. High-contrast negative black wall/trim (crisp charcoal-slate edges, never dead black)
static func negative_wall_black() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_negative_plaster_texture(
		Color("15171c"), Color("2a2e36"), Color("4a515e"), 0.14
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.roughness = 0.62
	m.metallic = 0.08
	m.rim_enabled = true
	m.rim = 0.38
	m.rim_tint = 0.20
	m.emission_enabled = true
	m.emission = Color("161a22")
	m.emission_energy_multiplier = 0.16
	return m


## 3. High-contrast inverted monochrome checkerboard floor
static func negative_floor_checker() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_checker_texture(
		Color("edf0f4"), Color("16181e"), Color("6e7582"), 4
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.roughness = 0.34
	m.metallic = 0.05
	m.clearcoat_enabled = true
	m.clearcoat = 0.28
	m.clearcoat_roughness = 0.22
	m.emission_enabled = true
	m.emission = Color("242830")
	m.emission_energy_multiplier = 0.08
	return m


## 4. Light-absorbing pitch-black fluorescent bulb void with crisp cold-silver rim
static func black_bulb_void() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("06070a")
	m.roughness = 0.14
	m.metallic = 0.14
	m.clearcoat_enabled = true
	m.clearcoat = 0.88
	m.clearcoat_roughness = 0.10
	m.rim_enabled = true
	m.rim = 0.90
	m.rim_tint = 0.12
	return m


## 5. Inverted bone-white wood for upside-down domestic furniture
static func inverted_wood_bone() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_inverted_wood_texture(
		Color("ecebe6"), Color("9ca2ad"), Color("3a3f4a")
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.65, 0.65, 0.65)
	m.roughness = 0.56
	m.metallic = 0.02
	m.emission_enabled = true
	m.emission = Color("dfe3ea")
	m.emission_energy_multiplier = 0.10
	return m


## 6. Cold-silver brushed & static-etched monochrome metal for fixtures and hardware
static func static_radio_metal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_static_metal_texture(
		Color("8f97a3"), Color("dde4ee"), Color("2f3540")
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.8, 0.8, 0.8)
	m.metallic = 0.76
	m.roughness = 0.32
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.15
	return m


## 7. Obsidian negative-black Core Door & portal casing (sharp edge separation in gl_compatibility)
static func core_door_obsidian() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_obsidian_texture(
		Color("0f1117"), Color("252a35"), Color("6c768a")
	)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	m.metallic = 0.24
	m.roughness = 0.28
	m.clearcoat_enabled = true
	m.clearcoat = 0.62
	m.clearcoat_roughness = 0.16
	m.rim_enabled = true
	m.rim = 0.68
	m.rim_tint = 0.18
	m.emission_enabled = true
	m.emission = Color("141822")
	m.emission_energy_multiplier = 0.18
	return m


# ---------------------------------------------------------------------------
# Supplementary Negative-Glow & Halo Materials for Level 1.5 Parts
# ---------------------------------------------------------------------------

## Cold-silver rim halo around black light-absorbing bulbs
static func cold_silver_halo() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.84, 0.90, 0.98, 0.78)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color("c8daee")
	m.emission_energy_multiplier = 1.65
	return m


## Cold-white negative glow seeping through the ajar Core Door seam
static func core_seam_glow() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("f4f8ff")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color("e4f0ff")
	m.emission_energy_multiplier = 2.6
	return m


## Soft translucent light-spill plane for the Core Door crack
static func core_seam_spill() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 0.94, 1.0, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m
