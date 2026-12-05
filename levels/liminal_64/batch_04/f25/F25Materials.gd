@tool
class_name F25Materials
extends RefCounted
## F25 · 地下玻璃水族馆（S02-09，吸收 S08-01 割边）静态材质工厂。
## 严格遵循 F25 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射，
## 严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证割边水密闸门与过滤隔板运动时贴图不滑动）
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

## 1. 发黑铸铁承压窗框与拱肋（Albedo [0.06, 0.11]，metallic 0.78, roughness 0.42）
static func blackened_cast_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"blackened_cast_iron",
		"F25_BlackenedCastIron",
		Color(0.082, 0.090, 0.100, 1.0),
		0.42,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		2503,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.80, 0.83, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 潮湿玄武岩与特罗卡德罗岩洞砖拱（Albedo [0.10, 0.16]，roughness 0.86）
static func wet_basalt_grotto() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_basalt_grotto",
		"F25_WetBasaltGrotto",
		Color(0.122, 0.132, 0.140, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		2521,
		0.46,
		4.8,
		Vector3(0.45, 0.55, 0.45),
		Color(0.76, 0.81, 0.84, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.68,
		1.0
	)

## 3. 浅灰水磨石主廊地坪（Albedo [0.22, 0.31]，roughness 0.58）
static func grey_terrazzo_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"grey_terrazzo_floor",
		"F25_GreyTerrazzoFloor",
		Color(0.265, 0.272, 0.278, 1.0),
		0.58,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.15,
		2531,
		0.22,
		2.6,
		Vector3(1.05, 1.05, 1.05),
		Color(0.83, 0.84, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.78,
		1.0
	)

## 4. 磨白大理石台沿与割边止水槛（跳边 L=74，22mm 倒角，Albedo [0.54, 0.66]，roughness 0.42）
static func pale_marble_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_marble_coping",
		"F25_PaleMarbleCoping",
		Color(0.61, 0.62, 0.62, 1.0),
		0.42,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.052,
		2539,
		0.16,
		1.8,
		Vector3(0.55, 0.55, 0.55),
		Color(0.86, 0.88, 0.89, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜水泵阀与白瓷铭牌（交互 L=86，Albedo [0.68, 0.78]，metallic 0.84, roughness 0.25）
static func brass_pump_valve() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_pump_valve",
		"F25_BrassPumpValve",
		Color(0.75, 0.64, 0.36, 1.0),
		0.25,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2543,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 厚浇铸观景玻璃（半透明青绿反光，roughness 0.08，配合 cast_shadow=false）
static func thick_cast_glass() -> StandardMaterial3D:
	const KEY := &"thick_cast_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F25_ThickCastGlass"
	mat.albedo_color = Color(0.56, 0.76, 0.78, 0.28)
	mat.roughness = 0.08
	mat.metallic = 0.08
	mat.metallic_specular = 0.94
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f25_glass_nrm", FastNoiseLite.TYPE_PERLIN, 0.09, 2549, true, 1.5
	)
	_cache[KEY] = mat
	return mat

## 7. 冷青深水缸水体（半透明微发光焦散调，配合 cast_shadow=false）
static func aquarium_deep_water() -> StandardMaterial3D:
	const KEY := &"aquarium_deep_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F25_AquariumDeepWater"
	mat.albedo_color = Color(0.09, 0.30, 0.36, 0.58)
	mat.roughness = 0.08
	mat.metallic = 0.08
	mat.metallic_specular = 0.88
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.16, 0.54, 0.66, 1.0)
	mat.emission_energy_multiplier = 1.15
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.38, 0.38, 0.38)
	mat.albedo_texture = _make_noise_tex(
		&"f25_water_alb", FastNoiseLite.TYPE_CELLULAR, 0.075, 2557, false, 1.0,
		Color(0.72, 0.88, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f25_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 2579, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 8. 底框淡绿铜锈与水磨石亮踩带（无黄漆 1900 路标）
static func verdigris_copper_trim() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"verdigris_copper_trim",
		"F25_VerdigrisCopperTrim",
		Color(0.24, 0.42, 0.38, 1.0),
		0.46,
		0.52,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		2591,
		0.26,
		2.8,
		Vector3(0.75, 0.75, 0.75),
		Color(0.76, 0.88, 0.84, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.72,
		1.0
	)

## 9. 变体 C 溢流海水湿咸白盐霜地洼（低粗糙度微湿盐霜反光）
static func salt_frost_puddle() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"salt_frost_puddle",
		"F25_SaltFrostPuddle",
		Color(0.64, 0.68, 0.69, 1.0),
		0.24,
		0.06,
		FastNoiseLite.TYPE_CELLULAR,
		0.14,
		2593,
		0.26,
		2.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.84, 0.89, 0.91, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.54,
		0.95
	)

## 10. 2300K 暗廊煤气壁灯暖光罩
static func gallery_gas_sconce_glow() -> StandardMaterial3D:
	const KEY := &"gallery_gas_sconce_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F25_GalleryGasSconceGlow"
	mat.albedo_color = Color(0.74, 0.55, 0.31, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.63, 0.27, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f25_sconce_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2609, true, 1.6
	)
	_cache[KEY] = mat
	return mat
