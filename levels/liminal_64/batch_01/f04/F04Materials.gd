@tool
class_name F04Materials
extends RefCounted
## F04 · 涡流跌水竖井（S05-05）静态材质工厂。
## 严格遵循 F04 第 7 节 1900 贝尔格朗式沉井明度与线性 Albedo 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证浮桥、环形分水闸与液面网格运动时贴图不滑动），严禁黄漆与荧光色。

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
	tint_low: Color = Color(0.84, 0.85, 0.86, 1.0),
	tint_high: Color = Color(1.0, 0.99, 0.98, 1.0),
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
	mat.metallic_specular = 0.58

	# 对象空间 Triplanar（保证浮桥、环形分水闸运动时贴图不滑动）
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

## 湿青灰花岗岩沉井壁（1.0m 防水沉井外壁与消力池湿壁，Albedo [0.12, 0.18]，略低粗糙度微湿反光）
static func wet_blue_granite() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_blue_granite",
		"F04_WetBlueGranite",
		Color(0.135, 0.156, 0.172, 1.0),
		0.38,
		0.06,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.062,
		401,
		0.40,
		4.2,
		Vector3(0.42, 0.48, 0.42),
		Color(0.78, 0.83, 0.86, 1.0),
		Color(0.98, 1.0, 1.0, 1.0),
		0.62,
		0.98
	)

## 绿锈铜管与湿铸铁（明管、铁管护栏、环形分水闸门与井箅，Albedo [0.12, 0.20]，metallic 0.72）
static func verdigris_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"verdigris_iron",
		"F04_VerdigrisIron",
		Color(0.135, 0.192, 0.178, 1.0),
		0.44,
		0.72,
		FastNoiseLite.TYPE_PERLIN,
		0.088,
		409,
		0.32,
		3.5,
		Vector3(0.65, 0.65, 0.65),
		Color(0.76, 0.86, 0.82, 1.0),
		Color(0.98, 1.0, 0.98, 1.0),
		0.70,
		1.0
	)

## 干爽斩假石地面（螺旋检修栈道与消力池外圈防滑石道，Albedo [0.24, 0.34]）
static func dry_bush_stone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dry_bush_stone",
		"F04_DryBushStone",
		Color(0.295, 0.290, 0.278, 1.0),
		0.82,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.13,
		419,
		0.34,
		3.6,
		Vector3(0.85, 0.85, 0.85),
		Color(0.84, 0.83, 0.81, 1.0),
		Color(1.0, 0.99, 0.96, 1.0),
		0.84,
		1.0
	)

## 磨白浅灰花岗岩跳沿（28mm 45° 倒角可跳边沿与桥沿，Albedo [0.54, 0.66]）
static func light_granite_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"light_granite_edge",
		"F04_LightGraniteEdge",
		Color(0.59, 0.605, 0.615, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		431,
		0.28,
		3.0,
		Vector3(0.8, 0.8, 0.8),
		Color(0.86, 0.88, 0.90, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.82,
		1.0
	)

## 黄铜手轮与水位刻度环（闸阀交互目标与内壁 4 圈青铜/黄铜水位线，Albedo [0.66, 0.78]，metallic 0.88）
static func polished_brass() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"polished_brass",
		"F04_PolishedBrass",
		Color(0.75, 0.64, 0.36, 1.0),
		0.28,
		0.88,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		439,
		0.15,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 白瓷水尺刻度板（W0–W3 四档液位水尺，Albedo [0.68, 0.78]）
static func porcelain_gauge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_gauge",
		"F04_PorcelainGauge",
		Color(0.74, 0.74, 0.72, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		449,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.86,
		1.0
	)

## 半透明暗青蓝涡流水体（低粗糙度，配合节点 cast_shadow=false 用于液面与螺旋跌水幕）
static func vortex_water() -> StandardMaterial3D:
	const KEY := &"vortex_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F04_VortexWater"
	mat.albedo_color = Color(0.10, 0.24, 0.30, 0.64)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.82
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.40, 0.55, 0.40)
	mat.albedo_texture = _make_noise_tex(
		&"f04_water_alb", FastNoiseLite.TYPE_PERLIN, 0.075, 457, false, 1.0,
		Color(0.78, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.28
	mat.normal_texture = _make_noise_tex(
		&"f04_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 463, true, 3.0
	)
	_cache[KEY] = mat
	return mat

## 2300K 防潮煤气灯暖玻璃罩（螺旋栈道错层暖光补光灯罩，温和自发光）
static func gas_lamp_lens() -> StandardMaterial3D:
	const KEY := &"gas_lamp_lens"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F04_GasLampLens"
	mat.albedo_color = Color(0.74, 0.55, 0.31, 0.90)
	mat.roughness = 0.24
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.63, 0.27, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f04_gas_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 479, true, 1.8
	)
	_cache[KEY] = mat
	return mat

## 内径 8m 贝尔格朗青砖跌水筒（微釉防水青砖拱廊与砖垛，Albedo [0.16, 0.22]）
static func glazed_brick() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"glazed_brick",
		"F04_GlazedBrick",
		Color(0.172, 0.196, 0.208, 1.0),
		0.42,
		0.04,
		FastNoiseLite.TYPE_CELLULAR,
		0.068,
		491,
		0.36,
		4.0,
		Vector3(0.55, 0.85, 0.55),
		Color(0.80, 0.84, 0.86, 1.0),
		Color(0.98, 1.0, 1.0, 1.0),
		0.68,
		0.98
	)
