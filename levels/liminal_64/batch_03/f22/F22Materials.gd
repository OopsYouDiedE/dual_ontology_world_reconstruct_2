@tool
class_name F22Materials
extends RefCounted
## F22 · 可沉降模块化浮桥与木桩码头网（S09-07，32×40×12m）静态材质工厂。
## 严格遵循 F22 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证 6 组沉降浮箱与横向伸缩跳板运动时贴图不滑动），严禁黄漆与荧光色。

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func clear_cache() -> void:
	_cache.clear()
	_tex_cache.clear()

static func _make_noise_tex(
	key: StringName,
	noise_type: FastNoiseLite.NoiseType,
	frequency: float,
	seed_val: int,
	as_normal: bool = false,
	bump_strength: float = 3.2,
	c0: Color = Color(0.86, 0.86, 0.86, 1.0),
	c1: Color = Color(1.0, 1.0, 1.0, 1.0),
	fractal_octaves: int = 4
) -> NoiseTexture2D:
	if _tex_cache.has(key):
		return _tex_cache[key] as NoiseTexture2D
	var noise := FastNoiseLite.new()
	noise.noise_type = noise_type
	noise.frequency = frequency
	noise.seed = seed_val
	noise.fractal_octaves = fractal_octaves
	noise.fractal_lacunarity = 2.1
	noise.fractal_gain = 0.52

	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.seamless_blend_skirt = 0.18
	tex.noise = noise
	if as_normal:
		tex.as_normal_map = true
		tex.bump_strength = bump_strength
	else:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([c0, c1])
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		tex.color_ramp = grad
	_tex_cache[key] = tex
	return tex

static func _make_textured_pbr(
	key: StringName,
	res_name: String,
	albedo: Color,
	roughness: float,
	metallic: float,
	noise_type: FastNoiseLite.NoiseType,
	freq: float,
	seed_val: int,
	normal_scale: float,
	bump_strength: float,
	triplanar_scale: Vector3,
	tint_low: Color = Color(0.85, 0.84, 0.82, 1.0),
	tint_high: Color = Color(1.0, 0.99, 0.97, 1.0),
	rough_min: float = 0.78,
	rough_max: float = 1.0
) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = res_name
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = metallic
	mat.metallic_specular = 0.56

	# 对象空间 Triplanar（保证沉降浮箱与伸缩跳板运动时贴图不滑动）
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = triplanar_scale

	mat.albedo_texture = _make_noise_tex(
		StringName(String(key) + "_alb"),
		noise_type, freq, seed_val, false, 1.0, tint_low, tint_high
	)
	mat.roughness_texture = _make_noise_tex(
		StringName(String(key) + "_rgh"),
		noise_type, freq * 1.35, seed_val + 19, false, 1.0,
		Color(rough_min, rough_min, rough_min, 1.0),
		Color(rough_max, rough_max, rough_max, 1.0)
	)
	if normal_scale > 0.0:
		mat.normal_enabled = true
		mat.normal_scale = normal_scale
		mat.normal_texture = _make_noise_tex(
			StringName(String(key) + "_nrm"),
			noise_type, freq, seed_val + 37, true, bump_strength
		)

	_cache[key] = mat
	return mat

## 1. 湿焦油黑木桩与铆接铁浮箱壳（Albedo [0.06, 0.11]，roughness 0.76）
static func tarred_oak_pile() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"tarred_oak_pile",
		"F22_TarredOakPile",
		Color(0.088, 0.084, 0.080, 1.0),
		0.76,
		0.18,
		FastNoiseLite.TYPE_PERLIN,
		0.082,
		2203,
		0.34,
		3.6,
		Vector3(0.32, 0.90, 0.32),
		Color(0.76, 0.76, 0.74, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.64,
		1.0
	)

## 2. 深青灰港池水面（Albedo [0.08, 0.14]，roughness 0.12, metallic 0.18，配合 cast_shadow=false）
static func harbor_water() -> StandardMaterial3D:
	const KEY := &"harbor_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F22_HarborWater"
	mat.albedo_color = Color(0.09, 0.13, 0.15, 0.66)
	mat.roughness = 0.12
	mat.metallic = 0.18
	mat.metallic_specular = 0.86
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.albedo_texture = _make_noise_tex(
		&"f22_water_alb", FastNoiseLite.TYPE_PERLIN, 0.070, 2213, false, 1.0,
		Color(0.76, 0.86, 0.90, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.26
	mat.normal_texture = _make_noise_tex(
		&"f22_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.082, 2221, true, 2.8
	)
	_cache[KEY] = mat
	return mat

## 3. 浅灰橡木码头与浮桥甲板（Albedo [0.24, 0.34]，roughness 0.82）
static func weathered_oak_deck() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"weathered_oak_deck",
		"F22_WeatheredOakDeck",
		Color(0.295, 0.285, 0.265, 1.0),
		0.82,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		2237,
		0.30,
		3.2,
		Vector3(0.26, 0.5, 0.95),
		Color(0.82, 0.81, 0.78, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.80,
		1.0
	)

## 4. 盐霜泛白边梁与码头压顶（跳边 L=76，24mm 倒角，Albedo [0.56, 0.68]，roughness 0.68）
static func salt_frosted_beam() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"salt_frosted_beam",
		"F22_SaltFrostedBeam",
		Color(0.62, 0.63, 0.62, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.12,
		2243,
		0.28,
		3.0,
		Vector3(0.85, 0.85, 0.85),
		Color(0.86, 0.88, 0.88, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.78,
		1.0
	)

## 5. 黄铜注气阀与绞盘轮（交互 L=86，Albedo [0.66, 0.76]，metallic 0.84, roughness 0.25）
static func brass_air_valve() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_air_valve",
		"F22_BrassAirValve",
		Color(0.74, 0.64, 0.36, 1.0),
		0.25,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2251,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 白瓷潮尺与红白气阀标杆（Albedo [0.68, 0.78]，roughness 0.24）
static func porcelain_tide_gauge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_tide_gauge",
		"F22_PorcelainTideGauge",
		Color(0.75, 0.745, 0.725, 1.0),
		0.24,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		2267,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 7. 潮汐港红褐砖仓库与防波堤（Albedo [0.13, 0.21]，roughness 0.84）
static func warehouse_brick() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"warehouse_brick",
		"F22_WarehouseBrick",
		Color(0.195, 0.145, 0.132, 1.0),
		0.84,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		2269,
		0.42,
		4.4,
		Vector3(0.46, 0.58, 0.46),
		Color(0.80, 0.75, 0.73, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.80,
		1.0
	)

## 8. 麻绳栏杆与橡胶护舷（Albedo [0.22, 0.30]，roughness 0.90）
static func hemp_rope_and_fender() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"hemp_rope_and_fender",
		"F22_HempRopeAndFender",
		Color(0.28, 0.25, 0.20, 1.0),
		0.90,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.18,
		2273,
		0.36,
		3.8,
		Vector3(1.2, 0.45, 1.2),
		Color(0.82, 0.80, 0.74, 1.0),
		Color(1.0, 0.97, 0.90, 1.0),
		0.86,
		1.0
	)

## 9. 木桩湿痕绿藻与四色潮位环路标（无黄漆自然水线与绿藻带）
static func algae_tide_ring() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"algae_tide_ring",
		"F22_AlgaeTideRing",
		Color(0.14, 0.22, 0.16, 1.0),
		0.58,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		2281,
		0.32,
		3.4,
		Vector3(0.5, 0.95, 0.5),
		Color(0.74, 0.86, 0.76, 1.0),
		Color(0.96, 1.0, 0.96, 1.0),
		0.64,
		0.98
	)

## 10. 系缆桩 2350K 煤气灯暖光发光罩
static func bollard_gaslamp_glow() -> StandardMaterial3D:
	const KEY := &"bollard_gaslamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F22_BollardGaslampGlow"
	mat.albedo_color = Color(0.75, 0.56, 0.32, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.64, 0.28, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f22_gaslamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2287, true, 1.6
	)
	_cache[KEY] = mat
	return mat
