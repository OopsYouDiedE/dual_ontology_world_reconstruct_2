@tool
class_name F34Materials
extends RefCounted
## F34 · 地下盐矿大教堂与木构排架（S08-07，28×44×20m）静态材质工厂。
## 严格遵循 F34 亮岩盐墙暗地 1900 视觉文法与线性 Albedo [0.06, 0.78] 规范：
## 全部材质均挂载程序化 NoiseTexture2D + FastNoiseLite 微纹理（色差、粗糙度起伏与法线凹凸）
## 并采用对象空间 Triplanar 映射，零黄漆、零占位、零纯色塑料。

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

	# 对象空间 Triplanar（保证矿井绞盘吊笼与活动木桥位移时贴图不滑动）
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

## 1. 浸卤黑云杉井字叠木排架（Albedo [0.07, 0.12]）
static func brine_soaked_spruce_cribbing() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brine_soaked_spruce_cribbing",
		"F34_BrineSoakedSpruceCribbing",
		Color(0.095, 0.088, 0.080, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.080,
		3401,
		0.36,
		3.8,
		Vector3(0.28, 0.55, 0.95),
		Color(0.76, 0.75, 0.74, 1.0),
		Color(1.0, 0.97, 0.94, 1.0),
		0.68,
		1.0
	)

## 2. 深褐盐岩地坪（Albedo [0.16, 0.24]，暗地构图基准）
static func dark_brown_salt_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_brown_salt_floor",
		"F34_DarkBrownSaltFloor",
		Color(0.205, 0.188, 0.172, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.078,
		3413,
		0.38,
		4.0,
		Vector3(0.55, 0.55, 0.55),
		Color(0.78, 0.77, 0.75, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.64,
		1.0
	)

## 3. 浅灰白凿面岩盐壁与原生岩盐巨柱（Albedo [0.38, 0.50]，亮岩盐墙构图基准）
static func pale_chiseled_rock_salt_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_chiseled_rock_salt_wall",
		"F34_PaleChiseledRockSaltWall",
		Color(0.455, 0.452, 0.446, 1.0),
		0.54,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.085,
		3433,
		0.34,
		3.6,
		Vector3(0.50, 0.62, 0.50),
		Color(0.84, 0.85, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.66,
		0.98
	)

## 4. 纯白盐霜析出木缘与可跳边沿（Albedo [0.60, 0.72]，ΔL>=54）
static func pure_white_salt_crust_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pure_white_salt_crust_edge",
		"F34_PureWhiteSaltCrustEdge",
		Color(0.685, 0.688, 0.680, 1.0),
		0.46,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.12,
		3449,
		0.28,
		3.0,
		Vector3(0.85, 0.85, 0.85),
		Color(0.88, 0.89, 0.90, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.72,
		1.0
	)

## 5. 黄铜绞盘与白瓷巷道矿灯牌（Albedo [0.70, 0.78]）
static func brass_winch_and_porcelain_sign() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_winch_and_porcelain_sign",
		"F34_BrassWinchAndPorcelainSign",
		Color(0.755, 0.685, 0.460, 1.0),
		0.26,
		0.74,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		3461,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.85, 0.78, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.74,
		1.0
	)

## 6. 2450K 盐晶吊灯折射暖光材质（晶面半透明自发光）
static func salt_crystal_chandelier_glass() -> StandardMaterial3D:
	const KEY := &"salt_crystal_chandelier_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F34_SaltCrystalChandelierGlass"
	mat.albedo_color = Color(0.76, 0.66, 0.48, 0.84)
	mat.roughness = 0.14
	mat.metallic = 0.08
	mat.metallic_specular = 0.86
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.36, 1.0)
	mat.emission_energy_multiplier = 2.2
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(1.1, 1.1, 1.1)
	mat.albedo_texture = _make_noise_tex(
		&"f34_chandelier_alb", FastNoiseLite.TYPE_CELLULAR, 0.16, 3469, false, 1.0,
		Color(0.86, 0.82, 0.76, 1.0), Color(1.0, 0.99, 0.95, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f34_chandelier_rgh", FastNoiseLite.TYPE_CELLULAR, 0.18, 3491, false, 1.0,
		Color(0.70, 0.70, 0.70, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.28
	mat.normal_texture = _make_noise_tex(
		&"f34_chandelier_nrm", FastNoiseLite.TYPE_CELLULAR, 0.16, 3499, true, 3.2
	)
	_cache[KEY] = mat
	return mat

## 7. 明敷红铜高压气管通向 F35（metallic=0.72）
static func red_copper_air_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"red_copper_air_pipe",
		"F34_RedCopperAirPipe",
		Color(0.54, 0.28, 0.19, 1.0),
		0.34,
		0.72,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		3511,
		0.18,
		2.2,
		Vector3(0.85, 0.85, 0.85),
		Color(0.82, 0.76, 0.72, 1.0),
		Color(1.0, 0.95, 0.90, 1.0),
		0.72,
		1.0
	)

## 8. 深色高反射卤水池（低粗糙度强镜面感，配合节点 cast_shadow=false）
static func shallow_brine_pool() -> StandardMaterial3D:
	const KEY := &"shallow_brine_pool"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F34_ShallowBrinePool"
	mat.albedo_color = Color(0.068, 0.084, 0.092, 0.78)
	mat.roughness = 0.06
	mat.metallic = 0.18
	mat.metallic_specular = 0.94
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.32, 0.32, 0.32)
	mat.albedo_texture = _make_noise_tex(
		&"f34_brine_alb", FastNoiseLite.TYPE_PERLIN, 0.065, 3517, false, 1.0,
		Color(0.76, 0.86, 0.90, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f34_brine_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.09, 3527, false, 1.0,
		Color(0.68, 0.68, 0.68, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.18
	mat.normal_texture = _make_noise_tex(
		&"f34_brine_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.075, 3529, true, 2.0
	)
	_cache[KEY] = mat
	return mat

## 9. 2450K 矿灯暖玻璃（半透明温和自发光）
static func warm_mine_lamp_glass() -> StandardMaterial3D:
	const KEY := &"warm_mine_lamp_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F34_WarmMineLampGlass"
	mat.albedo_color = Color(0.75, 0.58, 0.34, 0.88)
	mat.roughness = 0.20
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.68, 0.30, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.albedo_texture = _make_noise_tex(
		&"f34_minelamp_alb", FastNoiseLite.TYPE_PERLIN, 0.10, 3533, false, 1.0,
		Color(0.88, 0.85, 0.80, 1.0), Color(1.0, 0.98, 0.95, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f34_minelamp_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 3539, false, 1.0,
		Color(0.80, 0.80, 0.80, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f34_minelamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 3541, true, 1.6
	)
	_cache[KEY] = mat
	return mat
