@tool
class_name F32Materials
extends RefCounted
## F32 · 克利希溢流堰与分水闸巨厅（S05-06，28×40×16m，Batch 04 收官 / 水利总枢纽）静态材质工厂。
## 严格遵循 F32 亮墙暗地 1900 视觉文法与线性 Albedo [0.06, 0.78] 规范：
## 全部材质均挂载程序化 NoiseTexture2D + FastNoiseLite 微纹理（色差、粗糙度起伏与法线凹凸）
## 并采用对象空间 Triplanar 映射（保证闸门、液压活塞与桁车运动时贴图不滑动），零黄漆、零占位、零纯色塑料。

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

	# 对象空间 Triplanar（保证铸铁闸门、液压杆与桁车位移时贴图不滑动）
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

## 1. 黑铸铁闸门、齿条与桁车（Albedo [0.06, 0.11]）
static func black_cast_iron_gate() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"black_cast_iron_gate",
		"F32_BlackCastIronGate",
		Color(0.080, 0.085, 0.092, 1.0),
		0.44,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.090,
		3201,
		0.30,
		3.2,
		Vector3(0.70, 0.70, 0.70),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.72,
		1.0
	)

## 2. 湿深灰斩假石暗渠壁与分水墩（Albedo [0.16, 0.24]，暗地构图基准）
static func wet_chiseled_stone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_chiseled_stone",
		"F32_WetChiseledStone",
		Color(0.195, 0.200, 0.206, 1.0),
		0.72,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.065,
		3217,
		0.40,
		4.2,
		Vector3(0.55, 0.65, 0.55),
		Color(0.78, 0.81, 0.84, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.64,
		1.0
	)

## 3. 浅暖灰釉面砖弧墙与扁壳筒拱（Albedo [0.40, 0.52]，亮墙构图基准）
static func glazed_brick_vault_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"glazed_brick_vault_wall",
		"F32_GlazedBrickVaultWall",
		Color(0.475, 0.462, 0.438, 1.0),
		0.34,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.11,
		3229,
		0.22,
		2.4,
		Vector3(0.80, 1.10, 0.80),
		Color(0.88, 0.87, 0.85, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.74,
		0.98
	)

## 4. 磨白花岗岩溢流堰冠与桥缘（Albedo [0.60, 0.72]，ΔL>=58 对暗急流）
static func pale_granite_weir_crest() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_granite_weir_crest",
		"F32_PaleGraniteWeirCrest",
		Color(0.675, 0.672, 0.655, 1.0),
		0.50,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		3251,
		0.24,
		2.6,
		Vector3(0.75, 0.75, 0.75),
		Color(0.88, 0.88, 0.86, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.78,
		1.0
	)

## 5. 黄铜手轮、铜铃与液压拉杆（Albedo [0.70, 0.78]，metallic=0.80）
static func brass_handwheel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_handwheel",
		"F32_BrassHandwheel",
		Color(0.76, 0.68, 0.42, 1.0),
		0.26,
		0.80,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		3257,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.93, 1.0),
		0.74,
		1.0
	)

## 6. 巴黎蓝白珐琅方向水尺牌（Albedo [0.70, 0.78]）
static func blue_white_enamel_sign() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"blue_white_enamel_sign",
		"F32_BlueWhiteEnamelSign",
		Color(0.72, 0.745, 0.765, 1.0),
		0.20,
		0.04,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.060,
		3271,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.88, 0.91, 0.96, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.84,
		1.0
	)

## 7. 深黑冷青暗渠激流与跌水幕（低粗糙度镜面感，配合节点 cast_shadow=false）
static func dark_rushing_canal_water() -> StandardMaterial3D:
	const KEY := &"dark_rushing_canal_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F32_DarkRushingCanalWater"
	mat.albedo_color = Color(0.062, 0.088, 0.102, 0.76)
	mat.roughness = 0.08
	mat.metallic = 0.14
	mat.metallic_specular = 0.90
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.36, 0.22, 0.42)
	mat.albedo_texture = _make_noise_tex(
		&"f32_water_alb", FastNoiseLite.TYPE_PERLIN, 0.080, 3299, false, 1.0,
		Color(0.74, 0.88, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f32_water_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.10, 3301, false, 1.0,
		Color(0.68, 0.68, 0.68, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.30
	mat.normal_texture = _make_noise_tex(
		&"f32_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.095, 3307, true, 3.0
	)
	_cache[KEY] = mat
	return mat

## 8. 2400K 煤气灯暖光玻璃（半透明温和自发光）
static func warm_gas_lamp_glass() -> StandardMaterial3D:
	const KEY := &"warm_gas_lamp_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F32_WarmGasLampGlass"
	mat.albedo_color = Color(0.75, 0.56, 0.33, 0.88)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.29, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.albedo_texture = _make_noise_tex(
		&"f32_lamp_alb", FastNoiseLite.TYPE_PERLIN, 0.10, 3313, false, 1.0,
		Color(0.88, 0.85, 0.80, 1.0), Color(1.0, 0.98, 0.95, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f32_lamp_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 3319, false, 1.0,
		Color(0.80, 0.80, 0.80, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f32_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 3323, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 9. 红色液压活塞杆状态套环（1900 工业烤漆暗红，零荧光）
static func hydraulic_status_red() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"hydraulic_status_red",
		"F32_HydraulicStatusRed",
		Color(0.56, 0.13, 0.11, 1.0),
		0.34,
		0.28,
		FastNoiseLite.TYPE_PERLIN,
		0.12,
		3329,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.84, 0.78, 0.78, 1.0),
		Color(1.0, 0.96, 0.95, 1.0),
		0.76,
		1.0
	)

## 10. 绿色液压活塞杆状态套环（1900 工业信号釉绿，零荧光）
static func hydraulic_status_green() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"hydraulic_status_green",
		"F32_HydraulicStatusGreen",
		Color(0.14, 0.44, 0.28, 1.0),
		0.34,
		0.28,
		FastNoiseLite.TYPE_PERLIN,
		0.12,
		3343,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.78, 0.86, 0.82, 1.0),
		Color(0.96, 1.0, 0.97, 1.0),
		0.76,
		1.0
	)
