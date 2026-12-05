@tool
class_name F01Materials
extends RefCounted
## F01 · 叶凯士整层液压升降大厅（S10-07）v3 静态材质工厂。
## 为全部 1900 美好年代建筑与机械材质注入程序化微纹理细节（NoiseTexture2D + FastNoiseLite
## 驱动色差、粗糙度起伏与法线凹凸，对象空间 Triplanar 映射防止动态平台贴图滑动），
## 严格保持线性 Albedo 在 [0.08, 0.76]，拒绝灰白停车场质感、严禁黄漆与荧光色。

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
	bump_strength: float = 3.5,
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
	tint_low: Color = Color(0.84, 0.82, 0.80, 1.0),
	tint_high: Color = Color(1.0, 0.99, 0.97, 1.0),
	rough_min: float = 0.82,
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

	# 对象空间 Triplanar（保证升降平台等 AnimatableBody3D 移动时纹理不滑动）
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = triplanar_scale

	# 细腻冷暖色差微纹理
	mat.albedo_texture = _make_noise_tex(
		StringName(String(key) + "_alb"),
		noise_type, freq, seed_val, false, 1.0, tint_low, tint_high
	)
	# 表面粗糙度微起伏（消除塑料/灰盒平板感）
	mat.roughness_texture = _make_noise_tex(
		StringName(String(key) + "_rgh"),
		noise_type, freq * 1.35, seed_val + 17, false, 1.0,
		Color(rough_min, rough_min, rough_min, 1.0),
		Color(rough_max, rough_max, rough_max, 1.0)
	)
	# 程序化法线凹凸
	if normal_scale > 0.0:
		mat.normal_enabled = true
		mat.normal_scale = normal_scale
		mat.normal_texture = _make_noise_tex(
			StringName(String(key) + "_nrm"),
			noise_type, freq, seed_val + 31, true, bump_strength
		)

	_cache[key] = mat
	return mat

## 1900 暖褐暗砖石（外圈砖石鼓筒、八角转接墙、底坑环壁）
## 偏暗红棕/暖炭砖，拒绝死灰，带微噪点砖石肌理与法线凹凸
static func dark_brick() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_brick",
		"F01_DarkBrick",
		Color(0.28, 0.21, 0.18, 1.0),
		0.85,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.055,
		101,
		0.45,
		4.8,
		Vector3(0.45, 0.55, 0.45),
		Color(0.80, 0.76, 0.74, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.84,
		1.0
	)

## 粗面浅暖灰切石（中央望远镜隔震墩与八角石砌弦高转接套）
static func dressed_stone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dressed_stone",
		"F01_DressedStone",
		Color(0.46, 0.44, 0.40, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.042,
		113,
		0.38,
		4.0,
		Vector3(0.35, 0.35, 0.35),
		Color(0.85, 0.83, 0.80, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.82,
		1.0
	)

## 铆接穹顶深蓝青灰铁皮（穹顶外壳与旋转轨道罩）
static func dome_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dome_iron",
		"F01_DomeIron",
		Color(0.18, 0.22, 0.26, 1.0),
		0.48,
		0.72,
		FastNoiseLite.TYPE_PERLIN,
		0.06,
		127,
		0.28,
		3.0,
		Vector3(0.3, 0.3, 0.3),
		Color(0.84, 0.87, 0.91, 1.0),
		Color(0.98, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 黑铸铁骨架/护栏/油缸（鼓筒环梁、铆接钢肋、液压缸外套）
static func cast_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cast_iron",
		"F01_CastIron",
		Color(0.14, 0.16, 0.19, 1.0),
		0.45,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.085,
		139,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 抛光液压柱塞杆/轨道（四根液压柱塞与赤道仪导轨）
static func polished_steel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"polished_steel",
		"F01_PolishedSteel",
		Color(0.62, 0.65, 0.69, 1.0),
		0.22,
		0.90,
		FastNoiseLite.TYPE_PERLIN,
		0.14,
		151,
		0.12,
		1.6,
		Vector3(1.2, 0.25, 1.2),
		Color(0.90, 0.92, 0.95, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.78,
		1.0
	)

## 暖胡桃木拼花地板（E0 观测环廊与木质踏面）
static func walnut_parquet() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"walnut_parquet",
		"F01_WalnutParquet",
		Color(0.34, 0.24, 0.16, 1.0),
		0.52,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		163,
		0.26,
		2.8,
		Vector3(0.25, 0.5, 0.95),
		Color(0.80, 0.75, 0.70, 1.0),
		Color(1.0, 0.95, 0.88, 1.0),
		0.78,
		1.0
	)

## 浅灰花岗岩压顶（可跳边沿与 45° 倒角路标压顶石）
static func granite_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"granite_coping",
		"F01_GraniteCoping",
		Color(0.60, 0.61, 0.63, 1.0),
		0.72,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.12,
		173,
		0.30,
		3.2,
		Vector3(0.8, 0.8, 0.8),
		Color(0.86, 0.87, 0.89, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.84,
		1.0
	)

## 抛光黄铜阀轮/望远镜环（10% 交互目标与操纵台手轮）
static func polished_brass() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"polished_brass",
		"F01_PolishedBrass",
		Color(0.72, 0.56, 0.28, 1.0),
		0.28,
		0.88,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		181,
		0.15,
		1.8,
		Vector3(0.9, 0.9, 0.9),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.76,
		1.0
	)

## 1900 暖白瓷标牌（液压标尺刻度牌、楼层与总线编号牌）
static func porcelain_plaque() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_plaque",
		"F01_PorcelainPlaque",
		Color(0.74, 0.72, 0.69, 1.0),
		0.24,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.06,
		193,
		0.08,
		1.2,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.92, 0.90, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.88,
		1.0
	)

## 活塞暗油渍（四根液压柱与油井渗渍，引导视线至交互点）
static func oil_stain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"oil_stain",
		"F01_OilStain",
		Color(0.09, 0.085, 0.08, 1.0),
		0.20,
		0.12,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.09,
		199,
		0.18,
		2.2,
		Vector3(0.7, 0.7, 0.7),
		Color(0.80, 0.78, 0.76, 1.0),
		Color(1.0, 0.98, 0.96, 1.0),
		0.65,
		1.0
	)

## 2400K 暖琥珀煤气壁灯玻璃罩（温和自发光，无刺眼荧光）
static func gas_lamp_lens() -> StandardMaterial3D:
	const KEY := &"gas_lamp_lens"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F01_GasLampLens"
	mat.albedo_color = Color(0.76, 0.58, 0.34, 0.90)
	mat.roughness = 0.24
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.66, 0.30, 1.0)
	mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"gas_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 211, true, 1.8
	)
	_cache[KEY] = mat
	return mat

## 半透明暗青冷水材质（E-1 底坑蓄水槽水面，配合 cast_shadow=false 使用）
static func sump_water() -> StandardMaterial3D:
	const KEY := &"sump_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F01_SumpWater"
	mat.albedo_color = Color(0.11, 0.21, 0.25, 0.64)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.80
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.normal_enabled = true
	mat.normal_scale = 0.22
	mat.normal_texture = _make_noise_tex(
		&"sump_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.07, 223, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 升降圆盘钢箱梁甲板（1.0m 厚闭合钢箱梁与防夹裙边）
static func steel_deck() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"steel_deck",
		"F01_SteelDeck",
		Color(0.30, 0.32, 0.35, 1.0),
		0.46,
		0.68,
		FastNoiseLite.TYPE_CELLULAR,
		0.095,
		239,
		0.30,
		3.2,
		Vector3(0.55, 0.55, 0.55),
		Color(0.84, 0.86, 0.89, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.76,
		1.0
	)
