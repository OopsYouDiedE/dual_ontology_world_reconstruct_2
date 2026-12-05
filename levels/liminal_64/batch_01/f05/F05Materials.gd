@tool
class_name F05Materials
extends RefCounted
## F05 · 矿井提升井架与科佩双笼对重井（S06-09）静态材质工厂。
## 严格遵循 F05 第 7 节 1900 鲁尔区矿井明度与线性 Albedo 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证镜像双笼与摇台运动时贴图不滑动），严禁黄漆与荧光色。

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
	tint_low: Color = Color(0.84, 0.84, 0.83, 1.0),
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
	mat.metallic_specular = 0.55

	# 对象空间 Triplanar（保证双笼与摇台运动时贴图不滑动）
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

## 煤烟格构钢井架（A 字井架、天轮架与罐笼钢骨，Albedo [0.09, 0.13]，metallic 0.76）
static func soot_steel_truss() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"soot_steel_truss",
		"F05_SootSteelTruss",
		Color(0.102, 0.108, 0.118, 1.0),
		0.50,
		0.76,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		503,
		0.34,
		3.6,
		Vector3(0.6, 0.6, 0.6),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 暗红褐矿井砖墙（0.8m 防渗地下砖井与卷扬机房墙，Color(0.22, 0.16, 0.14)，roughness 0.88）
static func red_brown_brick() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"red_brown_brick",
		"F05_RedBrownBrick",
		Color(0.22, 0.16, 0.14, 1.0),
		0.88,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.058,
		509,
		0.44,
		4.6,
		Vector3(0.48, 0.62, 0.48),
		Color(0.80, 0.75, 0.73, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.84,
		1.0
	)

## 浅灰水泥车场地（出车厅、马头门车场与翻车房地面，Albedo [0.28, 0.34]）
static func concrete_deck() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"concrete_deck",
		"F05_ConcreteDeck",
		Color(0.305, 0.310, 0.306, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.12,
		521,
		0.28,
		3.0,
		Vector3(0.75, 0.75, 0.75),
		Color(0.85, 0.85, 0.84, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.82,
		1.0
	)

## 松木稳罐栈板（中段猫道、装车台与罐笼垫木，Color(0.30, 0.24, 0.17)）
static func pine_plank() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pine_plank",
		"F05_PinePlank",
		Color(0.30, 0.24, 0.17, 1.0),
		0.62,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.072,
		541,
		0.28,
		3.0,
		Vector3(0.26, 0.5, 0.95),
		Color(0.80, 0.76, 0.70, 1.0),
		Color(1.0, 0.95, 0.88, 1.0),
		0.80,
		1.0
	)

## 亮钢踏缘与井口压顶（30mm/50mm 45° 倒角可跳边沿与轨条，Albedo [0.56, 0.68]，metallic 0.82）
static func bright_steel_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"bright_steel_edge",
		"F05_BrightSteelEdge",
		Color(0.60, 0.62, 0.65, 1.0),
		0.30,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.14,
		547,
		0.14,
		1.8,
		Vector3(1.2, 0.35, 1.2),
		Color(0.89, 0.91, 0.94, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 黄铜信号铃与明敷液压管（井口铜铃、阀轮与直连 F01 液压管，Albedo [0.66, 0.78]，metallic 0.88）
static func brass_bell() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_bell",
		"F05_BrassBell",
		Color(0.75, 0.64, 0.36, 1.0),
		0.28,
		0.88,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		557,
		0.15,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 白瓷深度指示牌（双轨深度指示牌与马头门标牌，Albedo [0.68, 0.78]）
static func porcelain_sign() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_sign",
		"F05_PorcelainSign",
		Color(0.74, 0.74, 0.71, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		563,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## A 笼暗红分段钢索（红属 A 笼辨识分段钢缆，Color(0.46, 0.14, 0.12)）
static func cable_red() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cable_red",
		"F05_CableRed",
		Color(0.46, 0.14, 0.12, 1.0),
		0.42,
		0.55,
		FastNoiseLite.TYPE_PERLIN,
		0.18,
		571,
		0.32,
		3.4,
		Vector3(1.5, 0.45, 1.5),
		Color(0.82, 0.76, 0.76, 1.0),
		Color(1.0, 0.96, 0.94, 1.0),
		0.74,
		1.0
	)

## B 笼灰白分段钢索（白属 B 笼辨识分段钢缆，Color(0.66, 0.68, 0.70)）
static func cable_white() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cable_white",
		"F05_CableWhite",
		Color(0.66, 0.68, 0.70, 1.0),
		0.42,
		0.55,
		FastNoiseLite.TYPE_PERLIN,
		0.18,
		577,
		0.32,
		3.4,
		Vector3(1.5, 0.45, 1.5),
		Color(0.86, 0.88, 0.90, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.74,
		1.0
	)

## 2550K 井口煤气/电石灯暖玻璃罩（温和自发光，无刺眼荧光）
static func carbide_lamp_lens() -> StandardMaterial3D:
	const KEY := &"carbide_lamp_lens"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F05_CarbideLampLens"
	mat.albedo_color = Color(0.76, 0.62, 0.40, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.38, 1.0)
	mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f05_carbide_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 587, true, 1.8
	)
	_cache[KEY] = mat
	return mat
