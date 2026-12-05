@tool
class_name F24Materials
extends RefCounted
## F24 · 峡谷铁索吊桥与输水压力管（S10-05，16×48×24m）静态材质工厂。
## 严格遵循 F24 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证吊桥中段刚性升降台与管顶气动滑车运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证吊桥升降台与管顶滑车运动时贴图不滑动）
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

## 1. 黑钢缆与铆接钢压力管暗侧（Albedo [0.07, 0.12]，metallic 0.78, roughness 0.42）
static func black_steel_cable_and_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"black_steel_cable_and_pipe",
		"F24_BlackSteelCableAndPipe",
		Color(0.088, 0.096, 0.108, 1.0),
		0.42,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		2411,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.80, 0.83, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 深青花岗岩绝壁与重力方石桥塔（Albedo [0.13, 0.21]，roughness 0.84）
static func deep_blue_granite_cliff() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"deep_blue_granite_cliff",
		"F24_DeepBlueGraniteCliff",
		Color(0.145, 0.172, 0.195, 1.0),
		0.84,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.050,
		2417,
		0.44,
		4.6,
		Vector3(0.38, 0.48, 0.38),
		Color(0.78, 0.83, 0.88, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.80,
		1.0
	)

## 3. 浅灰木桥板与混凝土镇墩（Albedo [0.28, 0.38]，roughness 0.80）
static func grey_plank_and_pier() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"grey_plank_and_pier",
		"F24_GreyPlankAndPier",
		Color(0.325, 0.328, 0.322, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.092,
		2423,
		0.30,
		3.2,
		Vector3(0.45, 0.55, 0.85),
		Color(0.84, 0.84, 0.83, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.80,
		1.0
	)

## 4. 拉丝亮钢踏沿与管顶格栅（跳边 L=78，30mm 倒角，Albedo [0.58, 0.70]，metallic 0.65, roughness 0.30）
static func brushed_steel_tread() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brushed_steel_tread",
		"F24_BrushedSteelTread",
		Color(0.63, 0.65, 0.67, 1.0),
		0.30,
		0.65,
		FastNoiseLite.TYPE_PERLIN,
		0.14,
		2437,
		0.18,
		2.0,
		Vector3(1.2, 0.35, 1.2),
		Color(0.88, 0.90, 0.93, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜泄压阀与白瓷表盘（交互 L=88，Albedo [0.70, 0.78]，metallic 0.84, roughness 0.24）
static func brass_relief_valve() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_relief_valve",
		"F24_BrassReliefValve",
		Color(0.75, 0.65, 0.37, 1.0),
		0.24,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2441,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 压力管青铜/红铜双色流向环（无黄漆 1900 路标）
static func bronze_copper_flow_ring() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"bronze_copper_flow_ring",
		"F24_BronzeCopperFlowRing",
		Color(0.44, 0.28, 0.18, 1.0),
		0.30,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2447,
		0.18,
		2.0,
		Vector3(0.9, 0.4, 0.9),
		Color(0.82, 0.80, 0.72, 1.0),
		Color(1.0, 0.94, 0.88, 1.0),
		0.74,
		1.0
	)

## 7. 铆钉缝白碱水渍与铜锈垂痕路标（标定可踩管墩与攀爬位）
static func verdigris_alkali_stain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"verdigris_alkali_stain",
		"F24_VerdigrisAlkaliStain",
		Color(0.48, 0.58, 0.54, 1.0),
		0.66,
		0.06,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2459,
		0.28,
		3.0,
		Vector3(0.85, 0.32, 0.85),
		Color(0.76, 0.86, 0.82, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.72,
		1.0
	)

## 8. 变体 C 高压侧喷水幕与谷底急流（微透明反光，配合 cast_shadow=false）
static func high_pressure_water_jet() -> StandardMaterial3D:
	const KEY := &"high_pressure_water_jet"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F24_HighPressureWaterJet"
	mat.albedo_color = Color(0.24, 0.42, 0.48, 0.58)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.86
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.75, 0.45)
	mat.albedo_texture = _make_noise_tex(
		&"f24_water_alb", FastNoiseLite.TYPE_PERLIN, 0.085, 2467, false, 1.0,
		Color(0.76, 0.88, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.28
	mat.normal_texture = _make_noise_tex(
		&"f24_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.095, 2473, true, 3.0
	)
	_cache[KEY] = mat
	return mat

## 9. 锚碇室与阀门站 2400K 煤气灯暖光罩
static func anchor_gaslamp_glow() -> StandardMaterial3D:
	const KEY := &"anchor_gaslamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F24_AnchorGaslampGlow"
	mat.albedo_color = Color(0.76, 0.58, 0.34, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.66, 0.30, 1.0)
	mat.emission_energy_multiplier = 2.05
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f24_gaslamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2477, true, 1.6
	)
	_cache[KEY] = mat
	return mat
