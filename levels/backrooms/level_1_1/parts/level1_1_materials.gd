@tool
class_name Level1_1Materials
extends RefCounted
## Shared procedural PBR material library for Backrooms Level 1.1 ("Corrupted Corridor" · 500m).
## Provides StandardMaterial3D presets across all 5 sectors (0m to -500m) and M.E.G. props.
## All materials are Forward+ and gl_compatibility safe with procedural ImageTextures.


# ---------------------------------------------------------------------------
# Procedural Texture Generators
# ---------------------------------------------------------------------------

static func _make_cinder_texture(base: Color, mortar: Color, grime := 0.07) -> ImageTexture:
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rows := 8
	var cols := 4
	var row_h := h / rows
	var col_w := w / cols
	for y in h:
		var r := y / row_h
		var ly := y % row_h
		var x_off := (col_w / 2) if (r % 2 == 1) else 0
		for x in w:
			var lx := (x + x_off) % col_w
			var is_mortar := ly < 1 or lx < 1
			var n := (sin(float(x) * 0.37 + float(y) * 0.19) * 0.5 + 0.5) * grime
			var speckle := float((x * 19 + y * 37) % 11) * 0.004
			var c := mortar if is_mortar else base.darkened(n + speckle)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_tile_texture(base: Color, grout: Color, grid := 8, accent := Color(0, 0, 0, 0)) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var cell := s / grid
	for y in s:
		var gy := y / cell
		var ly := y % cell
		for x in s:
			var gx := x / cell
			var lx := x % cell
			var is_grout := lx < 1 or ly < 1
			var tile_var := 0.025 * float((gx * 7 + gy * 13) % 5)
			var c := grout if is_grout else base.darkened(tile_var)
			if not is_grout and accent.a > 0.01 and ((gx + gy) % 3 == 0):
				c = c.lerp(accent, 0.35)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_brushed_metal_texture(base: Color, streak := 0.09) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		var row_noise := (sin(float(y) * 0.91) * 0.5 + 0.5) * streak
		for x in s:
			var grain := (sin(float(x) * 0.17 + float(y) * 1.33) * 0.5 + 0.5) * (streak * 0.5)
			var seam := (y == 0 or y == 32)
			var c := base.darkened(0.24) if seam else base.darkened(row_noise + grain)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_concrete_texture(base: Color, pit: Color, grime := 0.14) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var v1 := sin(float(x) * 0.29 + float(y) * 0.23) * 0.5 + 0.5
			var v2 := sin(float(x) * 0.71 - float(y) * 0.53) * 0.5 + 0.5
			var mix_t := clampf((v1 * 0.6 + v2 * 0.4) * grime * 2.2, 0.0, 0.65)
			var c := base.lerp(pit, mix_t)
			if (x * 29 + y * 53) % 37 == 0:
				c = c.darkened(0.18)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _make_wireframe_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var bg := Color(0.08, 0.16, 0.24, 0.42)
	var edge := Color(0.76, 0.96, 1.0, 1.0)
	var brace := Color(0.45, 0.84, 0.98, 0.85)
	img.fill(bg)
	for i in s:
		for t in 3:
			img.set_pixel(i, t, edge)
			img.set_pixel(i, s - 1 - t, edge)
			img.set_pixel(t, i, edge)
			img.set_pixel(s - 1 - t, i, edge)
		img.set_pixel(i, i, brace)
		img.set_pixel(i, s - 1 - i, Color(0.45, 0.84, 0.98, 0.45))
	return ImageTexture.create_from_image(img)


static func _make_hazard_stripe_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var yel := Color("e8b918")
	var blk := Color("141518")
	for y in s:
		for x in s:
			var band := ((x + y) / 8) % 2
			img.set_pixel(x, y, yel if band == 0 else blk)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# Required Core Sector Materials (8 Canonical Presets)
# ---------------------------------------------------------------------------

## 1. Sector 1 — White-painted cinder block wall
static func cinder_block_white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_cinder_texture(Color("eceee9"), Color("b7bcb5"), 0.07)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.roughness = 0.82
	m.metallic = 0.0
	return m


## 2. Sector 1 — Glossy institutional blue floor tiles
static func tile_blue_floor() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_tile_texture(Color("2f699c"), Color("9cb8cf"), 8)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	m.roughness = 0.30
	m.metallic = 0.06
	m.clearcoat_enabled = true
	m.clearcoat = 0.35
	return m


## 3. Exposed galvanized HVAC ducts & metal conduits
static func duct_metal_exposed() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_brushed_metal_texture(Color("828c94"), 0.09)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.metallic = 0.74
	m.roughness = 0.40
	return m


## 4. Sector 2 — Discolored, mildly glitched cinder block wall
static func glitched_wall_tinted() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_cinder_texture(Color("c9c5ae"), Color("6f6e62"), 0.15)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.roughness = 0.87
	m.metallic = 0.0
	return m


## 5. Sector 3 — Oppressive dark grey-green corridor concrete
static func dark_corridor_concrete() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_concrete_texture(Color("3b4440"), Color("181f1d"), 0.18)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.roughness = 0.92
	m.metallic = 0.04
	return m


## 6. Sector 4 — Stark monochrome white surface for the Undulating Void
static func bw_void_white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_cinder_texture(Color("f5f5f7"), Color("161618"), 0.04)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.roughness = 0.66
	m.metallic = 0.0
	return m


## 7. Sector 4 — Stark monochrome abyssal black surface
static func bw_void_black() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("0a0a0d")
	m.roughness = 0.72
	m.metallic = 0.04
	return m


## 8. Sector 5 — Uncompiled Seam glowing wireframe holographic material
static func seam_wireframe_holo() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_wireframe_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color("7ce2ff")
	m.emission_energy_multiplier = 1.25
	m.roughness = 0.25
	m.metallic = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------------------
# Supplementary Architectural & M.E.G. Prop Materials
# ---------------------------------------------------------------------------

static func ceiling_acoustic() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_tile_texture(Color("d9ddd8"), Color("9fa6a0"), 4)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.roughness = 0.90
	return m


static func tile_white_outpost() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_tile_texture(Color("f5f8fa"), Color("ccd3d9"), 8)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.roughness = 0.24
	m.clearcoat_enabled = true
	m.clearcoat = 0.45
	return m


static func pipe_dark_steel() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("545d64")
	m.metallic = 0.80
	m.roughness = 0.36
	return m


static func hazard_stripe() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_hazard_stripe_texture()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.8, 0.8, 0.8)
	m.roughness = 0.52
	return m


static func meg_warning_red() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("961616")
	m.roughness = 0.42
	m.emission_enabled = true
	m.emission = Color("6b0d0d")
	m.emission_energy_multiplier = 0.45
	return m


static func red_beacon_emissive() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ff3b30")
	m.emission_enabled = true
	m.emission = Color("ff2d20")
	m.emission_energy_multiplier = 3.0
	return m


static func fluor_tube_emissive() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("f6fbff")
	m.emission_enabled = true
	m.emission = Color("e6f4ff")
	m.emission_energy_multiplier = 2.4
	m.roughness = 0.2
	return m


static func crate_polymer_olive() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("515b46")
	m.roughness = 0.68
	m.metallic = 0.08
	return m


static func crate_wood_tan() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("9a7e56")
	m.roughness = 0.78
	m.metallic = 0.0
	return m


static func skirting_institutional() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("344656")
	m.roughness = 0.55
	m.metallic = 0.08
	return m


# ---------------------------------------------------------------------------
# Psychological Horror & Sector 5 Upgrade Materials
# ---------------------------------------------------------------------------

static func _make_vertigo_stripe_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var pure_w := Color("f2f2f2")
	var pure_b := Color("050505")
	for y in s:
		var band := (y / 8) % 2
		for x in s:
			# Offset optical zebra shear for strong vestibular disorientation
			var shift := ((x / 16) % 2) * 4
			var b := ((y + shift) / 8) % 2
			img.set_pixel(x, y, pure_w if b == 0 else pure_b)
	return ImageTexture.create_from_image(img)


## Sector 3 — Inexplicably lit pale/cold-green self-luminous anomaly patch (no light source)
static func inexplicable_lit_patch(cold_green := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if cold_green:
		m.albedo_color = Color("b6f7da")
		m.emission = Color("8ef0c4")
		m.emission_energy_multiplier = 2.85
	else:
		m.albedo_color = Color("e8f5ee")
		m.emission = Color("d4efe2")
		m.emission_energy_multiplier = 3.1
	m.emission_enabled = true
	m.roughness = 0.35
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## Sector 4 — Extreme contrast optical vertigo stripes (#050505 / #f2f2f2)
static func bw_vertigo_stripes() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_vertigo_stripe_texture()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.52, 0.52, 0.52)
	m.roughness = 0.55
	m.metallic = 0.0
	return m


## Sector 4 — Pure light-eating abyssal black (#050505)
static func bw_abyss_pure_black() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("050505")
	m.roughness = 0.90
	m.metallic = 0.0
	return m


## Sector 4 — Searing pure monochrome white (#f2f2f2) with subtle self-emission
static func bw_stark_pure_white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("f2f2f2")
	m.emission_enabled = true
	m.emission = Color("e8e8e8")
	m.emission_energy_multiplier = 0.38
	m.roughness = 0.48
	return m


## Sector 5 — Zeno forced-perspective floating white cinder brick
static func zeno_white_brick() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_cinder_texture(Color("f4f6f8"), Color("c2ccd6"), 0.04)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	m.emission_enabled = true
	m.emission = Color("dceeff")
	m.emission_energy_multiplier = 0.42
	m.roughness = 0.62
	return m


## Sector 5 — Unrecorded Blank Threshold pure-white singularity
static func blank_threshold_singularity() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	m.emission_enabled = true
	m.emission = Color(1.0, 1.0, 1.0, 1.0)
	m.emission_energy_multiplier = 4.2
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _make_void_grid_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var bg := Color(0.02, 0.05, 0.09, 0.14)
	var line := Color(0.68, 0.92, 1.0, 0.95)
	var sub := Color(0.32, 0.65, 0.85, 0.45)
	img.fill(bg)
	for i in s:
		for t in 2:
			img.set_pixel(i, t, line)
			img.set_pixel(t, i, line)
		img.set_pixel(i, 32, sub)
		img.set_pixel(32, i, sub)
	return ImageTexture.create_from_image(img)


## Sector 5 — Endless dark-void wireframe lattice grid (crisp lines, transparent dark cells)
static func endless_void_wireframe_grid() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_void_grid_texture()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.65, 0.65, 0.65)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color("5ec8f5")
	m.emission_energy_multiplier = 0.85
	m.roughness = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
