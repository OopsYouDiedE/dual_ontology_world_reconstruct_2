@tool
class_name F26Materials
extends RefCounted
## F26 · 维多利亚公共浴场巨池（S05-07，Level 37 池核）静态材质工厂。
## 严格遵循 F26 第 7 节“亮墙暗地构图”无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证伸缩木质活动桥运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证伸缩木桥运动时贴图不滑动）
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

## 1. 暗古铜栏杆与蒸汽管箍（Albedo [0.08, 0.14]，metallic 0.78, roughness 0.40）
static func dark_bronze_railing() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_bronze_railing",
		"F26_DarkBronzeRailing",
		Color(0.115, 0.102, 0.088, 1.0),
		0.40,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		2609,
		0.28,
		3.0,
		Vector3(0.65, 0.65, 0.65),
		Color(0.82, 0.80, 0.76, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.74,
		1.0
	)

## 2. 青灰陶砖池畔与防滑地坪（暗地 L=42，Albedo [0.19, 0.27]，roughness 0.68）
static func slate_poolside_tile() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"slate_poolside_tile",
		"F26_SlatePoolsideTile",
		Color(0.215, 0.235, 0.248, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.085,
		2617,
		0.28,
		3.2,
		Vector3(0.85, 0.85, 0.85),
		Color(0.82, 0.85, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.72,
		1.0
	)

## 3. 奶油白/微青白釉面瓷砖墙与拱券（亮墙 L=66，Albedo [0.46, 0.58]，roughness 0.28）
static func cream_glazed_tile() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cream_glazed_tile",
		"F26_CreamGlazedTile",
		Color(0.55, 0.56, 0.53, 1.0),
		0.28,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.082,
		2621,
		0.24,
		3.0,
		Vector3(0.75, 1.05, 0.75),
		Color(0.88, 0.90, 0.87, 1.0),
		Color(1.0, 0.99, 0.96, 1.0),
		0.74,
		1.0
	)

## 4. 卡拉拉大理石池沿与跳墩（跳边 L=80，20mm 倒角，Albedo [0.62, 0.74]，roughness 0.32）
static func carrara_marble_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"carrara_marble_coping",
		"F26_CarraraMarbleCoping",
		Color(0.68, 0.685, 0.675, 1.0),
		0.32,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.048,
		2633,
		0.14,
		1.6,
		Vector3(0.5, 0.5, 0.5),
		Color(0.86, 0.88, 0.90, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜进水阀与白瓷水深牌（交互 L=88，Albedo [0.70, 0.78]，metallic 0.84, roughness 0.22）
static func brass_valve_and_depth_plate() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_valve_and_depth_plate",
		"F26_BrassValveAndDepthPlate",
		Color(0.75, 0.65, 0.37, 1.0),
		0.22,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2647,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 深蓝马赛克水位线镶带（无黄漆 1900 路标）
static func mosaic_waterline_blue() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"mosaic_waterline_blue",
		"F26_MosaicWaterlineBlue",
		Color(0.11, 0.24, 0.42, 1.0),
		0.26,
		0.04,
		FastNoiseLite.TYPE_CELLULAR,
		0.18,
		2657,
		0.24,
		2.8,
		Vector3(1.4, 1.4, 1.4),
		Color(0.78, 0.84, 0.94, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.72,
		1.0
	)

## 7. 维多利亚温热池水（半透明青绿低糙度反光，配合 cast_shadow=false）
static func pool_aqua_water() -> StandardMaterial3D:
	const KEY := &"pool_aqua_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F26_PoolAquaWater"
	mat.albedo_color = Color(0.14, 0.42, 0.46, 0.58)
	mat.roughness = 0.08
	mat.metallic = 0.06
	mat.metallic_specular = 0.88
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	mat.albedo_texture = _make_noise_tex(
		&"f26_water_alb", FastNoiseLite.TYPE_CELLULAR, 0.072, 2663, false, 1.0,
		Color(0.76, 0.90, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.22
	mat.normal_texture = _make_noise_tex(
		&"f26_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.080, 2671, true, 2.4
	)
	_cache[KEY] = mat
	return mat

## 8. 伸缩木质活动桥柚木甲板（Albedo [0.24, 0.34]，roughness 0.72）
static func teak_retractable_bridge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"teak_retractable_bridge",
		"F26_TeakRetractableBridge",
		Color(0.305, 0.225, 0.155, 1.0),
		0.72,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		2677,
		0.28,
		3.0,
		Vector3(0.26, 0.5, 0.95),
		Color(0.80, 0.76, 0.70, 1.0),
		Color(1.0, 0.95, 0.88, 1.0),
		0.76,
		1.0
	)

## 9. 中跨磨砂玻璃天窗（微透光，配合 cast_shadow=false）
static func frosted_skylight_glass() -> StandardMaterial3D:
	const KEY := &"frosted_skylight_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F26_FrostedSkylightGlass"
	mat.albedo_color = Color(0.72, 0.80, 0.84, 0.42)
	mat.roughness = 0.44
	mat.metallic = 0.04
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.76, 0.84, 0.90, 1.0)
	mat.emission_energy_multiplier = 0.6
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mat.normal_enabled = true
	mat.normal_scale = 0.18
	mat.normal_texture = _make_noise_tex(
		&"f26_frosted_nrm", FastNoiseLite.TYPE_PERLIN, 0.14, 2683, true, 2.0
	)
	_cache[KEY] = mat
	return mat

## 10. 2550K 瓷砖柱廊煤气球灯暖光罩
static func cloister_gas_globe_glow() -> StandardMaterial3D:
	const KEY := &"cloister_gas_globe_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F26_CloisterGasGlobeGlow"
	mat.albedo_color = Color(0.76, 0.62, 0.40, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.38, 1.0)
	mat.emission_energy_multiplier = 2.05
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f26_globe_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2689, true, 1.6
	)
	_cache[KEY] = mat
	return mat
