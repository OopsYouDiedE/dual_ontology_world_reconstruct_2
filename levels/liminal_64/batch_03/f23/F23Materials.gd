@tool
class_name F23Materials
extends RefCounted
## F23 · 林下干涸峡谷与巨树倒木独木桥（S09-09，吸收 S09-02，28×40×16m）静态材质工厂。
## 严格遵循 F23 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证 M0–M2 横向步进巨树倒木独木桥运动时贴图不滑动），严禁黄漆与荧光色。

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
	mat.metallic_specular = 0.54

	# 对象空间 Triplanar（保证倒木独木桥横向步进时贴图不滑动）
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

## 1. 湿岩壁与干砌毛石护崖桥台（Albedo [0.07, 0.13]，roughness 0.88）
static func wet_canyon_rock() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_canyon_rock",
		"F23_WetCanyonRock",
		Color(0.105, 0.112, 0.118, 1.0),
		0.88,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		2309,
		0.46,
		4.8,
		Vector3(0.4, 0.5, 0.4),
		Color(0.76, 0.80, 0.82, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.72,
		1.0
	)

## 2. 巨树暗树皮与盘根（Albedo [0.08, 0.14]，roughness 0.92）
static func dark_giant_bark() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_giant_bark",
		"F23_DarkGiantBark",
		Color(0.125, 0.102, 0.086, 1.0),
		0.92,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.092,
		2311,
		0.44,
		4.6,
		Vector3(0.30, 0.95, 0.30),
		Color(0.76, 0.72, 0.68, 1.0),
		Color(1.0, 0.95, 0.90, 1.0),
		0.84,
		1.0
	)

## 3. 深松针林冠与林下蕨类（Albedo [0.08, 0.14]，roughness 0.86）
static func pine_canopy_needle() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pine_canopy_needle",
		"F23_PineCanopyNeedle",
		Color(0.086, 0.132, 0.095, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.14,
		2333,
		0.34,
		3.6,
		Vector3(0.9, 0.9, 0.9),
		Color(0.74, 0.84, 0.76, 1.0),
		Color(0.96, 1.0, 0.94, 1.0),
		0.80,
		1.0
	)

## 4. 浅灰砾石干涸河床（Albedo [0.24, 0.34]，roughness 0.85）
static func cobble_riverbed() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cobble_riverbed",
		"F23_CobbleRiverbed",
		Color(0.285, 0.288, 0.284, 1.0),
		0.85,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.15,
		2339,
		0.38,
		4.2,
		Vector3(1.0, 1.0, 1.0),
		Color(0.80, 0.81, 0.80, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.82,
		1.0
	)

## 5. 去皮泛白巨木踩脊与浅白鹅卵石冲刷带（跳边 L=74，28mm 倒角，Albedo [0.54, 0.66]，roughness 0.72）
static func debarked_pale_ridge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"debarked_pale_ridge",
		"F23_DebarkedPaleRidge",
		Color(0.61, 0.58, 0.52, 1.0),
		0.72,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.080,
		2347,
		0.26,
		2.8,
		Vector3(0.28, 0.5, 0.92),
		Color(0.86, 0.84, 0.78, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.78,
		1.0
	)

## 6. 黄铜经纬仪基桩与铁箍滑槽（交互 L=84，Albedo [0.64, 0.76]，metallic 0.82, roughness 0.28）
static func brass_survey_stake() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_survey_stake",
		"F23_BrassSurveyStake",
		Color(0.73, 0.63, 0.36, 1.0),
		0.28,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2351,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 7. 白瓷林业界碑与 M0-M2 刻标（Albedo [0.66, 0.78]，roughness 0.26）
static func porcelain_boundary_stone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_boundary_stone",
		"F23_PorcelainBoundaryStone",
		Color(0.74, 0.74, 0.72, 1.0),
		0.26,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		2357,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 8. 深绿湿苔衬边（反衬中央泛白踩痕，无黄漆自然路标）
static func wet_green_moss() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_green_moss",
		"F23_WetGreenMoss",
		Color(0.11, 0.19, 0.11, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.13,
		2371,
		0.36,
		3.8,
		Vector3(0.9, 0.9, 0.9),
		Color(0.72, 0.84, 0.72, 1.0),
		Color(0.96, 1.0, 0.94, 1.0),
		0.74,
		1.0
	)

## 9. 铸铁滑槽与外露铁拉索（Albedo [0.09, 0.14]，metallic 0.75, roughness 0.45）
static func cast_iron_slot() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cast_iron_slot",
		"F23_CastIronSlot",
		Color(0.108, 0.115, 0.125, 1.0),
		0.45,
		0.75,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		2377,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 10. 峡谷急流水面（低糙度反光，配合 cast_shadow=false 使用）
static func torrent_water() -> StandardMaterial3D:
	const KEY := &"torrent_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F23_TorrentWater"
	mat.albedo_color = Color(0.09, 0.20, 0.24, 0.66)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.85
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.55)
	mat.albedo_texture = _make_noise_tex(
		&"f23_water_alb", FastNoiseLite.TYPE_PERLIN, 0.075, 2381, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.28
	mat.normal_texture = _make_noise_tex(
		&"f23_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.088, 2389, true, 3.0
	)
	_cache[KEY] = mat
	return mat

## 11. 桥头 2250K 煤气风灯暖光罩
static func storm_lantern_glow() -> StandardMaterial3D:
	const KEY := &"storm_lantern_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F23_StormLanternGlow"
	mat.albedo_color = Color(0.74, 0.54, 0.30, 0.90)
	mat.roughness = 0.24
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.26, 1.0)
	mat.emission_energy_multiplier = 2.05
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f23_lantern_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2393, true, 1.6
	)
	_cache[KEY] = mat
	return mat
