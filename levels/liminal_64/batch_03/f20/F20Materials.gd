@tool
class_name F20Materials
extends RefCounted
## F20 · 巴顿平旋渡槽与安德顿升船机（S05-10，吸收 S01-09，28×44×20m）静态材质工厂。
## 严格遵循 F20 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证平旋渡槽与双液压船厢旋转/升降时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证平旋渡槽与双船厢旋转/升降时贴图不滑动）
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

## 1. 沥青黑铸铁水箱与船厢（Albedo [0.06, 0.11]，metallic 0.72, roughness 0.44）
static func asphalt_cast_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"asphalt_cast_iron",
		"F20_AsphaltCastIron",
		Color(0.086, 0.092, 0.102, 1.0),
		0.44,
		0.72,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		2003,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 潮湿深红褐砖墩与回转岛壁（Albedo [0.12, 0.19]，roughness 0.82）
static func wet_brick_pier() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_brick_pier",
		"F20_WetBrickPier",
		Color(0.185, 0.132, 0.118, 1.0),
		0.82,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		2011,
		0.42,
		4.4,
		Vector3(0.46, 0.58, 0.46),
		Color(0.78, 0.74, 0.72, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.70,
		1.0
	)

## 3. 浅灰花岗岩纤道与登岸石坡（Albedo [0.24, 0.34]，roughness 0.78）
static func granite_towpath() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"granite_towpath",
		"F20_GraniteTowpath",
		Color(0.295, 0.300, 0.305, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.12,
		2017,
		0.30,
		3.2,
		Vector3(0.8, 0.8, 0.8),
		Color(0.84, 0.84, 0.85, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.80,
		1.0
	)

## 4. 泛白压顶与亮钢闸沿（跳边 L=76，28mm 倒角边，Albedo [0.56, 0.68]，metallic 0.35, roughness 0.38）
static func pale_coping_steel_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_coping_steel_edge",
		"F20_PaleCopingSteelEdge",
		Color(0.62, 0.63, 0.65, 1.0),
		0.38,
		0.35,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2027,
		0.20,
		2.2,
		Vector3(0.85, 0.85, 0.85),
		Color(0.88, 0.89, 0.91, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜操作杆与水密阀轮（交互 L=86，Albedo [0.66, 0.76]，metallic 0.82, roughness 0.26）
static func brass_lever_and_gauge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_lever_and_gauge",
		"F20_BrassLeverAndGauge",
		Color(0.74, 0.64, 0.36, 1.0),
		0.26,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2029,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 白瓷水尺与红白分度齿圈（Albedo [0.68, 0.78]，roughness 0.25）
static func porcelain_water_gauge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_water_gauge",
		"F20_PorcelainWaterGauge",
		Color(0.75, 0.745, 0.725, 1.0),
		0.25,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		2039,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 7. 运河深蓝灰水面（法线微纹，roughness 0.12, metallic 0.15，配合 cast_shadow=false）
static func canal_water() -> StandardMaterial3D:
	const KEY := &"canal_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F20_CanalWater"
	mat.albedo_color = Color(0.10, 0.19, 0.25, 0.66)
	mat.roughness = 0.12
	mat.metallic = 0.15
	mat.metallic_specular = 0.85
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	mat.albedo_texture = _make_noise_tex(
		&"f20_water_alb", FastNoiseLite.TYPE_PERLIN, 0.072, 2053, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.26
	mat.normal_texture = _make_noise_tex(
		&"f20_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.082, 2063, true, 2.8
	)
	_cache[KEY] = mat
	return mat

## 8. 橡胶楔形水密闸门领圈（Albedo [0.07, 0.10]，roughness 0.88）
static func rubber_seal_gasket() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"rubber_seal_gasket",
		"F20_RubberSealGasket",
		Color(0.082, 0.084, 0.088, 1.0),
		0.88,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.14,
		2069,
		0.22,
		2.4,
		Vector3(0.9, 0.9, 0.9),
		Color(0.82, 0.82, 0.84, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.86,
		1.0
	)

## 9. 控制塔 2450K 煤气灯暖光发光罩（温和自发光，不超曝）
static func tower_gaslamp_glow() -> StandardMaterial3D:
	const KEY := &"tower_gaslamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F20_TowerGaslampGlow"
	mat.albedo_color = Color(0.76, 0.60, 0.36, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.68, 0.34, 1.0)
	mat.emission_energy_multiplier = 2.05
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f20_gaslamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2081, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 10. 水苔白碱对接缝与升降极限标线（无黄漆 1900 自然水线与盐碱路标）
static func lime_waterline_stain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"lime_waterline_stain",
		"F20_LimeWaterlineStain",
		Color(0.60, 0.64, 0.59, 1.0),
		0.70,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2089,
		0.28,
		3.0,
		Vector3(0.45, 0.95, 0.45),
		Color(0.78, 0.86, 0.78, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.76,
		1.0
	)
