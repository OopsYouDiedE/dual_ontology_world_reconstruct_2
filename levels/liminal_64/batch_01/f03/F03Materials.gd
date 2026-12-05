@tool
class_name F03Materials
extends RefCounted
## F03 · 巨型塔钟重力擒纵齿轮室（S06-10）静态材质工厂。
## 严格遵循 F03 第 7 节 1900 维多利亚/美好年代明度与线性 Albedo 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证旋转齿轮、整点重排钢桥与重力重锤运动时贴图不滑动），严禁黄漆与荧光色。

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
	tint_low: Color = Color(0.84, 0.83, 0.81, 1.0),
	tint_high: Color = Color(1.0, 0.99, 0.97, 1.0),
	rough_min: float = 0.80,
	rough_max: float = 1.0
) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = res_name
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = metallic
	mat.metallic_specular = 0.55

	# 对象空间 Triplanar（保证齿轮、重锤、整点重排钢桥运动时贴图不滑动）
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

## 深灰石灰岩方石塔筒（1.0m 厚外墙与摆锤底坑石壁，Albedo [0.16, 0.24]）
static func limestone_ashlar() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"limestone_ashlar",
		"F03_LimestoneAshlar",
		Color(0.205, 0.200, 0.192, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.048,
		307,
		0.42,
		4.5,
		Vector3(0.38, 0.48, 0.38),
		Color(0.82, 0.81, 0.79, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.84,
		1.0
	)

## 黑熟铁与铸铁主梁/齿轮（铆接工字钢主梁、主齿轮框架与安全笼，Albedo [0.10, 0.14]，metallic 0.78）
static func wrought_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wrought_iron",
		"F03_WroughtIron",
		Color(0.112, 0.118, 0.128, 1.0),
		0.48,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.085,
		313,
		0.34,
		3.6,
		Vector3(0.6, 0.6, 0.6),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 旧松木栈道甲板（定轴栈道、表盘背廊与之字木踏板，Albedo [0.24, 0.32]）
static func aged_pine() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"aged_pine",
		"F03_AgedPine",
		Color(0.305, 0.258, 0.198, 1.0),
		0.62,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.072,
		331,
		0.28,
		3.0,
		Vector3(0.25, 0.5, 0.95),
		Color(0.80, 0.76, 0.70, 1.0),
		Color(1.0, 0.95, 0.88, 1.0),
		0.80,
		1.0
	)

## 切削亮钢滑轨/齿条/轴（整点重排钢桥 4m 齿条滑轨、主轴与可跳边沿，Albedo [0.52, 0.64]，metallic 0.88）
static func machined_steel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"machined_steel",
		"F03_MachinedSteel",
		Color(0.56, 0.59, 0.63, 1.0),
		0.26,
		0.88,
		FastNoiseLite.TYPE_PERLIN,
		0.14,
		347,
		0.14,
		1.8,
		Vector3(1.3, 0.3, 1.3),
		Color(0.89, 0.91, 0.94, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 抛光黄铜擒纵叉/大齿轮/罗马数字（丹尼森双三脚重力擒纵机构与钟面数字，Albedo [0.66, 0.78]，metallic 0.90）
static func polished_brass() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"polished_brass",
		"F03_PolishedBrass",
		Color(0.75, 0.64, 0.36, 1.0),
		0.26,
		0.90,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		353,
		0.15,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6m 乳白玻璃钟面（柔和冷白 7000K 透光自发光，配合节点 cast_shadow=false 使用）
static func milk_glass_dial() -> StandardMaterial3D:
	const KEY := &"milk_glass_dial"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F03_MilkGlassDial"
	mat.albedo_color = Color(0.74, 0.78, 0.82, 0.88)
	mat.roughness = 0.28
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.74, 0.85, 1.0, 1.0)
	mat.emission_energy_multiplier = 1.85
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f03_milk_glass_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.08, 367, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 2250K 煤气提灯暖玻璃罩（步道与检修台暖光补光灯罩）
static func gas_lantern_lens() -> StandardMaterial3D:
	const KEY := &"gas_lantern_lens"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F03_GasLanternLens"
	mat.albedo_color = Color(0.74, 0.54, 0.30, 0.90)
	mat.roughness = 0.24
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.26, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f03_gas_lantern_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 379, true, 1.8
	)
	_cache[KEY] = mat
	return mat

## 沉重铅铸重锤（E0–E3 四档重力蓄能铅锤块，Albedo [0.18, 0.22]）
static func weight_lead() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"weight_lead",
		"F03_WeightLead",
		Color(0.195, 0.202, 0.214, 1.0),
		0.64,
		0.62,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.095,
		389,
		0.36,
		3.8,
		Vector3(0.7, 0.7, 0.7),
		Color(0.82, 0.83, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.78,
		1.0
	)

## 重锤 E0–E3 白瓷刻度板（机械总线蓄能档位读数板）
static func porcelain_scale() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_scale",
		"F03_PorcelainScale",
		Color(0.74, 0.73, 0.70, 1.0),
		0.24,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		397,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.92, 0.90, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)
