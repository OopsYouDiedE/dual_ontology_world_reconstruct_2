@tool
class_name F14Materials
extends RefCounted
## F14 · 室外飞扶壁斜脊与滴水兽断桥（S04-02，36×24×16m）静态材质工厂。
## 严格遵循 F14 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证配重滑动石桥与悬吊铜水斗运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证配重滑动石桥与悬吊水斗运动时贴图不滑动）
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

## 1. 氧化铅皮屋面、黑铁链条与抓钩（Albedo [0.08, 0.14]，metallic 0.72, roughness 0.44）
static func oxidized_lead_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"oxidized_lead_iron",
		"F14_OxidizedLeadIron",
		Color(0.105, 0.114, 0.124, 1.0),
		0.44,
		0.72,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.086,
		1409,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.80, 0.83, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 雨湿深灰石板斜脊可走面（L=38，Albedo [0.16, 0.24]，略低粗糙度雨湿反光）
static func wet_slate_ridge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_slate_ridge",
		"F14_WetSlateRidge",
		Color(0.188, 0.200, 0.214, 1.0),
		0.38,
		0.04,
		FastNoiseLite.TYPE_CELLULAR,
		0.070,
		1423,
		0.32,
		3.6,
		Vector3(0.65, 0.65, 0.65),
		Color(0.78, 0.82, 0.86, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.62,
		0.98
	)

## 3. 暖灰石灰岩飞扶壁拱券与配重尖塔墩（L=58，Albedo [0.38, 0.50]）
static func warm_gray_buttress_stone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"warm_gray_buttress_stone",
		"F14_WarmGrayButtressStone",
		Color(0.45, 0.43, 0.39, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.048,
		1427,
		0.38,
		4.0,
		Vector3(0.38, 0.48, 0.38),
		Color(0.85, 0.83, 0.79, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.82,
		1.0
	)

## 4. 日晒泛白石沿、32/50mm 倒角跳边与断碴（L=80，Albedo [0.62, 0.74]）
static func sun_bleached_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"sun_bleached_coping",
		"F14_SunBleachedCoping",
		Color(0.68, 0.67, 0.64, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		1433,
		0.28,
		3.0,
		Vector3(0.75, 0.75, 0.75),
		Color(0.88, 0.88, 0.86, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.82,
		1.0
	)

## 5. 黄铜滑轮扣、铜阀与铅锤（10% 交互目标，Albedo [0.70, 0.78]，metallic 0.85, roughness 0.24）
static func brass_pulley_clasp() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_pulley_clasp",
		"F14_BrassPulleyClasp",
		Color(0.75, 0.65, 0.37, 1.0),
		0.24,
		0.85,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1439,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6a. 悬吊红铜水斗配重（WaterBus 驱动滑动石桥配重水斗）
static func copper_water_bucket() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"copper_water_bucket",
		"F14_CopperWaterBucket",
		Color(0.45, 0.24, 0.17, 1.0),
		0.30,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		1447,
		0.18,
		2.0,
		Vector3(0.85, 0.85, 0.85),
		Color(0.86, 0.80, 0.76, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.74,
		1.0
	)

## 6b. 青铜滴水兽闸嘴（绿锈古铜泄水嘴）
static func bronze_gargoyle() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"bronze_gargoyle",
		"F14_BronzeGargoyle",
		Color(0.24, 0.27, 0.23, 1.0),
		0.38,
		0.76,
		FastNoiseLite.TYPE_PERLIN,
		0.095,
		1451,
		0.28,
		3.0,
		Vector3(0.75, 0.75, 0.75),
		Color(0.78, 0.86, 0.82, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.72,
		1.0
	)

## 7. 深色雨水苔带石面（自然反衬干爽浅脊路标，Albedo [0.14, 0.22]）
static func mossy_rain_stone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"mossy_rain_stone",
		"F14_MossyRainStone",
		Color(0.155, 0.195, 0.155, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		1459,
		0.38,
		4.0,
		Vector3(0.8, 0.8, 0.8),
		Color(0.76, 0.84, 0.76, 1.0),
		Color(0.98, 1.0, 0.96, 1.0),
		0.74,
		1.0
	)

## 8a. 顶部开放水槽与滴水兽喷水透明水柱材质（TRANSPARENCY_ALPHA，配合 cast_shadow=false）
static func channel_flood_water() -> StandardMaterial3D:
	const KEY := &"channel_flood_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F14_ChannelFloodWater"
	mat.albedo_color = Color(0.14, 0.28, 0.34, 0.60)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.84
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.42, 0.65, 0.42)
	mat.albedo_texture = _make_noise_tex(
		&"f14_water_alb", FastNoiseLite.TYPE_PERLIN, 0.08, 1471, false, 1.0,
		Color(0.78, 0.88, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.26
	mat.normal_texture = _make_noise_tex(
		&"f14_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.09, 1481, true, 2.8
	)
	_cache[KEY] = mat
	return mat

## 8b. 2200K 断桥防风煤气灯自发光（暖红橙防风灯罩）
static func windproof_lantern_glow() -> StandardMaterial3D:
	const KEY := &"windproof_lantern_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F14_WindproofLanternGlow"
	mat.albedo_color = Color(0.74, 0.52, 0.28, 0.90)
	mat.roughness = 0.24
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.60, 0.24, 1.0)
	mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f14_lantern_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1489, true, 1.6
	)
	_cache[KEY] = mat
	return mat
