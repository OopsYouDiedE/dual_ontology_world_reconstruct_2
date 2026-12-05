@tool
class_name F16Materials
extends RefCounted
## F16 · 360° 螺旋穿山铁路隧道（S08-08，36×36×16m）静态材质工厂。
## 严格遵循 F16 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证螺旋检修台车与洞口防洪铁闸运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证螺旋检修台车与洞口防洪铁闸运动时贴图不滑动）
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

## 1. 熏黑钢拱撑、防洪铁闸与钢轨（Albedo [0.06, 0.10]，metallic 0.78, roughness 0.38）
static func soot_arch_steel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"soot_arch_steel",
		"F16_SootArchSteel",
		Color(0.082, 0.088, 0.098, 1.0),
		0.38,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		1607,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 湿深灰阿尔卑斯花岗岩与青砖复合衬砌（L=24，Albedo [0.10, 0.16]）
static func wet_granite_lining() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_granite_lining",
		"F16_WetGraniteLining",
		Color(0.128, 0.138, 0.150, 1.0),
		0.46,
		0.04,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		1613,
		0.42,
		4.4,
		Vector3(0.45, 0.55, 0.45),
		Color(0.78, 0.82, 0.86, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.64,
		0.98
	)

## 3. 浅灰碎石道碴可走地面（L=42，Albedo [0.20, 0.29]）
static func crushed_ballast() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"crushed_ballast",
		"F16_CrushedBallast",
		Color(0.245, 0.248, 0.252, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.18,
		1619,
		0.42,
		4.6,
		Vector3(1.25, 1.25, 1.25),
		Color(0.80, 0.81, 0.82, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.84,
		1.0
	)

## 4. 浅白侧道压顶、30mm 倒角跳边与避车洞石框（L=74，Albedo [0.54, 0.66]）
static func pale_refuge_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_refuge_coping",
		"F16_PaleRefugeCoping",
		Color(0.60, 0.61, 0.62, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		1627,
		0.28,
		3.0,
		Vector3(0.78, 0.78, 0.78),
		Color(0.87, 0.88, 0.89, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.82,
		1.0
	)

## 5. 黄铜隧道电话箱与信号机臂板（10% 交互目标，Albedo [0.68, 0.78]，metallic 0.85, roughness 0.24）
static func brass_phone_box() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_phone_box",
		"F16_BrassPhoneBox",
		Color(0.75, 0.64, 0.36, 1.0),
		0.24,
		0.85,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1637,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6a. 白瓷公里标与避车洞编号牌（L=86）
static func porcelain_km_marker() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_km_marker",
		"F16_PorcelainKmMarker",
		Color(0.755, 0.748, 0.725, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		1657,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 6b. 拱顶红铜气压回流管（每 4m 挂接气压总线管路）
static func copper_air_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"copper_air_pipe",
		"F16_CopperAirPipe",
		Color(0.45, 0.24, 0.17, 1.0),
		0.28,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1663,
		0.16,
		1.9,
		Vector3(0.9, 0.35, 0.9),
		Color(0.86, 0.80, 0.76, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.74,
		1.0
	)

## 7. 深褐枕木与台车木框（焦油防腐木，Albedo [0.11, 0.17]）
static func creosote_sleeper() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"creosote_sleeper",
		"F16_CreosoteSleeper",
		Color(0.148, 0.118, 0.095, 1.0),
		0.72,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		1669,
		0.30,
		3.2,
		Vector3(0.26, 0.5, 0.95),
		Color(0.78, 0.74, 0.70, 1.0),
		Color(1.0, 0.95, 0.90, 1.0),
		0.78,
		1.0
	)

## 8a. 2600K 煤气信号灯与机车头灯暖自发光
static func signal_lamp_glow() -> StandardMaterial3D:
	const KEY := &"signal_lamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F16_SignalLampGlow"
	mat.albedo_color = Color(0.76, 0.63, 0.42, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.74, 0.40, 1.0)
	mat.emission_energy_multiplier = 2.15
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f16_signal_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1693, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 8b. 臂板翻红警示光（0.60s 前兆红灯信号）
static func semaphore_red_glow() -> StandardMaterial3D:
	const KEY := &"semaphore_red_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F16_SemaphoreRedGlow"
	mat.albedo_color = Color(0.68, 0.18, 0.16, 0.90)
	mat.roughness = 0.20
	mat.metallic = 0.05
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.22, 0.18, 1.0)
	mat.emission_energy_multiplier = 2.2
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f16_semaphore_red_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 1697, true, 1.4
	)
	_cache[KEY] = mat
	return mat

## 8c. 边沟排水水面（半透明暗青冷水，配合 cast_shadow=false 使用）
static func trench_water() -> StandardMaterial3D:
	const KEY := &"trench_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F16_TrenchWater"
	mat.albedo_color = Color(0.10, 0.20, 0.24, 0.64)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.82
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	mat.albedo_texture = _make_noise_tex(
		&"f16_water_alb", FastNoiseLite.TYPE_PERLIN, 0.075, 1699, false, 1.0,
		Color(0.76, 0.86, 0.90, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f16_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 1709, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 8d. 岩壁白碱水渍避车洞路标（自然渗碱水痕直指避车壁龛）
static func white_alkali_stain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"white_alkali_stain",
		"F16_WhiteAlkaliStain",
		Color(0.66, 0.68, 0.67, 1.0),
		0.62,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1721,
		0.28,
		3.0,
		Vector3(0.85, 0.35, 0.85),
		Color(0.84, 0.86, 0.86, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.76,
		1.0
	)
