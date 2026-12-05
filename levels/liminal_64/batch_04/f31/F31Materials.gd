@tool
class_name F31Materials
extends RefCounted
## F31 · 多层交错地下圣堂与重力井（S04-07，24×24×24m）静态材质工厂。
## 严格遵循 F31 1900 视觉文法与线性 Albedo [0.06, 0.78] 规范：
## 全部材质均挂载程序化 NoiseTexture2D + FastNoiseLite 微纹理（色差、粗糙度起伏与法线凹凸）
## 并采用对象空间 Triplanar 映射（保证配重块与升降石桥运动时贴图不滑动），零黄漆、零占位、零纯色塑料。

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

	# 对象空间 Triplanar（保证配重块与跨井石桥位移时贴图不滑动）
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

## 1. 暗黑锻铁墓栅、铁链与配重块（Albedo [0.06, 0.11]）
static func dark_wrought_iron_grille() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_wrought_iron_grille",
		"F31_DarkWroughtIronGrille",
		Color(0.082, 0.086, 0.092, 1.0),
		0.44,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.092,
		3101,
		0.30,
		3.2,
		Vector3(0.70, 0.70, 0.70),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.72,
		1.0
	)

## 2. 阴湿罗马风石灰岩柱墩与挡土外墙（Albedo [0.11, 0.17]）
static func damp_limestone_pier() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"damp_limestone_pier",
		"F31_DampLimestonePier",
		Color(0.142, 0.140, 0.132, 1.0),
		0.82,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.058,
		3113,
		0.42,
		4.4,
		Vector3(0.45, 0.55, 0.45),
		Color(0.78, 0.80, 0.78, 1.0),
		Color(1.0, 0.99, 0.96, 1.0),
		0.68,
		1.0
	)

## 3. 磨光暖灰石板地面与跨井石桥（Albedo [0.23, 0.32]）
static func polished_warm_gray_flagstone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"polished_warm_gray_flagstone",
		"F31_PolishedWarmGrayFlagstone",
		Color(0.285, 0.275, 0.258, 1.0),
		0.56,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.085,
		3127,
		0.26,
		2.8,
		Vector3(0.65, 0.65, 0.65),
		Color(0.83, 0.82, 0.80, 1.0),
		Color(1.0, 0.99, 0.96, 1.0),
		0.70,
		0.98
	)

## 4. 磨白浅石灰岩井沿与可跳边沿（Albedo [0.54, 0.66]，ΔL>=50 对深渊）
static func pale_limestone_well_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_limestone_well_edge",
		"F31_PaleLimestoneWellEdge",
		Color(0.615, 0.608, 0.585, 1.0),
		0.52,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.095,
		3137,
		0.24,
		2.6,
		Vector3(0.75, 0.75, 0.75),
		Color(0.88, 0.87, 0.85, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.78,
		1.0
	)

## 5. 黄铜锁轮、青铜圣坛与星盘镶嵌（Albedo [0.66, 0.78]，metallic=0.80）
static func brass_lock_wheel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_lock_wheel",
		"F31_BrassLockWheel",
		Color(0.74, 0.63, 0.36, 1.0),
		0.28,
		0.80,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		3149,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.87, 0.83, 0.75, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 白瓷罗马数字 V0–V3 刻盘（Albedo [0.66, 0.78]）
static func white_porcelain_dial() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"white_porcelain_dial",
		"F31_WhitePorcelainDial",
		Color(0.75, 0.742, 0.722, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		3163,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.92, 0.90, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 7. 井底高压红铜气管（metallic=0.72，Albedo [0.18, 0.56]）
static func red_copper_pressure_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"red_copper_pressure_pipe",
		"F31_RedCopperPressurePipe",
		Color(0.54, 0.28, 0.19, 1.0),
		0.34,
		0.72,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		3173,
		0.18,
		2.2,
		Vector3(0.85, 0.85, 0.85),
		Color(0.82, 0.76, 0.72, 1.0),
		Color(1.0, 0.95, 0.90, 1.0),
		0.72,
		1.0
	)

## 8. 2200K 石龛煤气烛灯暖光玻璃（半透明温和自发光）
static func warm_gas_candle_glass() -> StandardMaterial3D:
	const KEY := &"warm_gas_candle_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F31_WarmGasCandleGlass"
	mat.albedo_color = Color(0.75, 0.52, 0.28, 0.88)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.58, 0.22, 1.0)
	mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.albedo_texture = _make_noise_tex(
		&"f31_candle_alb", FastNoiseLite.TYPE_PERLIN, 0.10, 3181, false, 1.0,
		Color(0.88, 0.84, 0.78, 1.0), Color(1.0, 0.98, 0.94, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f31_candle_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 3187, false, 1.0,
		Color(0.78, 0.78, 0.78, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f31_candle_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 3191, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 9. 7000K 穹顶天眼冷光尘雾微发光材质（配合节点 cast_shadow=false）
static func cold_oculus_shaft_glow() -> StandardMaterial3D:
	const KEY := &"cold_oculus_shaft_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F31_ColdOculusShaftGlow"
	mat.albedo_color = Color(0.56, 0.66, 0.76, 0.22)
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.68, 0.82, 1.0, 1.0)
	mat.emission_energy_multiplier = 0.90
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.28, 0.14, 0.28)
	mat.albedo_texture = _make_noise_tex(
		&"f31_oculus_alb", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.055, 3203, false, 1.0,
		Color(0.55, 0.68, 0.82, 0.45), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f31_oculus_rgh", FastNoiseLite.TYPE_PERLIN, 0.08, 3209, false, 1.0,
		Color(0.84, 0.84, 0.84, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	_cache[KEY] = mat
	return mat
