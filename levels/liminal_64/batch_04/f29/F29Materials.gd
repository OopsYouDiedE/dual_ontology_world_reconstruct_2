@tool
class_name F29Materials
extends RefCounted
## F29 · 地下氨冷库与亚稳态冰窖腔室（S06-08）静态材质工厂。
## 严格遵循 F29 第 7 节“亮霜墙暗地构图”无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证隔热气闸门与冰桥模块运动时贴图不滑动），严禁黄漆与荧光色。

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
	tint_low: Color = Color(0.85, 0.86, 0.88, 1.0),
	tint_high: Color = Color(1.0, 1.0, 0.99, 1.0),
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

	# 对象空间 Triplanar（保证气闸门与冰桥运动时贴图不滑动）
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

## 1. 深灰氨压机、翅片排管与暗冰隙（Albedo [0.07, 0.12]，metallic 0.78, roughness 0.44）
static func ammonia_compressor_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"ammonia_compressor_iron",
		"F29_AmmoniaCompressorIron",
		Color(0.088, 0.098, 0.112, 1.0),
		0.44,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		2903,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.80, 0.84, 0.89, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.74,
		1.0
	)

## 2. 湿冷玄武岩地坪（暗地 L=38，Albedo [0.16, 0.24]，roughness 0.66）
static func wet_cold_basalt_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_cold_basalt_floor",
		"F29_WetColdBasaltFloor",
		Color(0.185, 0.198, 0.212, 1.0),
		0.66,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.070,
		2909,
		0.30,
		3.2,
		Vector3(0.7, 0.7, 0.7),
		Color(0.80, 0.84, 0.88, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.66,
		1.0
	)

## 3. 冷灰覆霜抹灰绝热墙（亮霜墙 L=62，Albedo [0.42, 0.54]，roughness 0.62）
static func frosted_plaster_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"frosted_plaster_wall",
		"F29_FrostedPlasterWall",
		Color(0.47, 0.50, 0.53, 1.0),
		0.62,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.068,
		2917,
		0.28,
		3.0,
		Vector3(0.55, 0.55, 0.55),
		Color(0.84, 0.88, 0.92, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 4. 白霜厚冰断棱与融冰粗盐霜印（跳边 L=80，22mm 倒角，Albedo [0.62, 0.74]，roughness 0.30）
static func white_frost_ice_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"white_frost_ice_edge",
		"F29_WhiteFrostIceEdge",
		Color(0.67, 0.71, 0.74, 1.0),
		0.30,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.14,
		2927,
		0.30,
		3.4,
		Vector3(0.95, 0.95, 0.95),
		Color(0.86, 0.91, 0.95, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.62,
		0.96
	)

## 5. 黄铜截止阀与白瓷压力表（交互 L=88，Albedo [0.70, 0.78]，metallic 0.84, roughness 0.22）
static func brass_cutoff_valve() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_cutoff_valve",
		"F29_BrassCutoffValve",
		Color(0.75, 0.65, 0.37, 1.0),
		0.22,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2939,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 高反光亚稳态冰晶面（半透明冷蓝白低糙度，配合 cast_shadow=false）
static func solid_metastable_ice() -> StandardMaterial3D:
	const KEY := &"solid_metastable_ice"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F29_SolidMetastableIce"
	mat.albedo_color = Color(0.58, 0.72, 0.80, 0.64)
	mat.roughness = 0.08
	mat.metallic = 0.08
	mat.metallic_specular = 0.92
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat.albedo_texture = _make_noise_tex(
		&"f29_ice_alb", FastNoiseLite.TYPE_CELLULAR, 0.085, 2953, false, 1.0,
		Color(0.78, 0.88, 0.96, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f29_ice_nrm", FastNoiseLite.TYPE_CELLULAR, 0.09, 2957, true, 2.8
	)
	_cache[KEY] = mat
	return mat

## 7. 软木沥青隔热气闸门板（Albedo [0.18, 0.26]，roughness 0.88）
static func cork_insulation_panel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cork_insulation_panel",
		"F29_CorkInsulationPanel",
		Color(0.24, 0.20, 0.16, 1.0),
		0.88,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.16,
		2963,
		0.32,
		3.4,
		Vector3(1.1, 1.1, 1.1),
		Color(0.80, 0.78, 0.74, 1.0),
		Color(1.0, 0.97, 0.93, 1.0),
		0.84,
		1.0
	)

## 8. 淡绿铜锈阀门路标（无黄漆 1900 引导路标）
static func verdigris_valve_marker() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"verdigris_valve_marker",
		"F29_VerdigrisValveMarker",
		Color(0.22, 0.42, 0.38, 1.0),
		0.48,
		0.48,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		2969,
		0.26,
		2.8,
		Vector3(0.75, 0.75, 0.75),
		Color(0.76, 0.88, 0.84, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.72,
		1.0
	)

## 9. 变体 C 液氨微漏青焰震爆冷青自发光
static func blue_flame_ammonia_glow() -> StandardMaterial3D:
	const KEY := &"blue_flame_ammonia_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F29_BlueFlameAmmoniaGlow"
	mat.albedo_color = Color(0.22, 0.62, 0.74, 0.82)
	mat.roughness = 0.20
	mat.metallic = 0.05
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.26, 0.82, 0.96, 1.0)
	mat.emission_energy_multiplier = 2.3
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f29_blue_flame_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 2971, true, 1.8
	)
	_cache[KEY] = mat
	return mat

## 10. 2250K 防爆煤气壁灯暖光罩
static func explosion_proof_sconce_glow() -> StandardMaterial3D:
	const KEY := &"explosion_proof_sconce_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F29_ExplosionProofSconceGlow"
	mat.albedo_color = Color(0.74, 0.54, 0.30, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.26, 1.0)
	mat.emission_energy_multiplier = 2.05
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f29_sconce_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2999, true, 1.6
	)
	_cache[KEY] = mat
	return mat
