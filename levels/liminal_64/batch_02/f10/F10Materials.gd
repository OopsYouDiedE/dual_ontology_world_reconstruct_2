@tool
class_name F10Materials
extends RefCounted
## F10 · 哥特中殿三叶拱暗廊与高窗检修道（S04-01，36×24×20m）静态材质工厂。
## 严格遵循 F10 第 7 节“亮墙暗地”无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证高窗检修吊篮桥与三叶拱气动石闸运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证高窗吊篮桥与气动石闸运动时贴图不滑动）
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

## 1. 黑锻铁拉杆、链条与吊篮框架（Albedo [0.06, 0.11]，metallic 0.78, roughness 0.40）
static func forged_iron_rod() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"forged_iron_rod",
		"F10_ForgedIronRod",
		Color(0.088, 0.094, 0.104, 1.0),
		0.40,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		1009,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 深灰石板可走地面（中殿、侧廊与三叶拱暗廊地面 L=36，Albedo [0.15, 0.23]）
static func dark_flagstone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_flagstone",
		"F10_DarkFlagstone",
		Color(0.188, 0.194, 0.204, 1.0),
		0.66,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.068,
		1013,
		0.30,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.82, 0.83, 0.85, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.78,
		1.0
	)

## 3. 暖灰石灰岩束柱、尖肋拱与三叶拱暗廊墙体（L=58，Albedo [0.38, 0.50]）
static func warm_gray_limestone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"warm_gray_limestone",
		"F10_WarmGrayLimestone",
		Color(0.45, 0.43, 0.39, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.048,
		1019,
		0.36,
		3.8,
		Vector3(0.38, 0.48, 0.38),
		Color(0.86, 0.84, 0.80, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.82,
		1.0
	)

## 4. 磨白石窗台、22mm 倒角压顶与可跳边沿（L=78，Albedo [0.60, 0.72]）
static func honed_white_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"honed_white_coping",
		"F10_HonedWhiteCoping",
		Color(0.66, 0.655, 0.635, 1.0),
		0.62,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		1021,
		0.24,
		2.6,
		Vector3(0.75, 0.75, 0.75),
		Color(0.88, 0.88, 0.86, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.82,
		1.0
	)

## 5. 黄铜钟绳绞盘与交互目标（Albedo [0.70, 0.78]，metallic 0.84, roughness 0.25）
static func brass_bell_winch() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_bell_winch",
		"F10_BrassBellWinch",
		Color(0.75, 0.64, 0.36, 1.0),
		0.25,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1031,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 红铜配重球与屋脊分水铜槽（直连 F14 水槽，Albedo [0.32, 0.44]，metallic 0.82, roughness 0.28）
static func red_copper_weight() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"red_copper_weight",
		"F10_RedCopperWeight",
		Color(0.43, 0.23, 0.16, 1.0),
		0.28,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		1033,
		0.16,
		2.0,
		Vector3(0.85, 0.85, 0.85),
		Color(0.86, 0.80, 0.76, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.74,
		1.0
	)

## 7. 明敷锡铅管风琴风管（束柱侧气压总线风管，Albedo [0.44, 0.54]，metallic 0.75, roughness 0.32）
static func pewter_organ_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pewter_organ_pipe",
		"F10_PewterOrganPipe",
		Color(0.48, 0.50, 0.52, 1.0),
		0.32,
		0.75,
		FastNoiseLite.TYPE_PERLIN,
		0.12,
		1039,
		0.14,
		1.6,
		Vector3(1.1, 0.3, 1.1),
		Color(0.86, 0.88, 0.91, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 8. 横跨中殿的深橡木拉梁与圣坛木栅（E3 高窗木拉梁，Albedo [0.12, 0.19]）
static func aged_oak_tiebeam() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"aged_oak_tiebeam",
		"F10_AgedOakTiebeam",
		Color(0.175, 0.132, 0.096, 1.0),
		0.58,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		1049,
		0.26,
		2.8,
		Vector3(0.24, 0.5, 0.95),
		Color(0.80, 0.75, 0.70, 1.0),
		Color(1.0, 0.95, 0.88, 1.0),
		0.78,
		1.0
	)

## 9. 高窗与玫瑰窗彩玻材质（TRANSPARENCY_ALPHA, alpha 0.30, 7100K 冷月光微自发光，配合 cast_shadow=false）
static func stained_glass_moon() -> StandardMaterial3D:
	const KEY := &"stained_glass_moon"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F10_StainedGlassMoon"
	mat.albedo_color = Color(0.58, 0.72, 0.88, 0.30)
	mat.roughness = 0.14
	mat.metallic = 0.06
	mat.metallic_specular = 0.88
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.68, 0.82, 1.0, 1.0)
	mat.emission_energy_multiplier = 1.35
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mat.albedo_texture = _make_noise_tex(
		&"f10_stained_alb", FastNoiseLite.TYPE_CELLULAR, 0.09, 1051, false, 1.0,
		Color(0.76, 0.84, 0.96, 1.0), Color(1.0, 0.96, 0.92, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.16
	mat.normal_texture = _make_noise_tex(
		&"f10_stained_nrm", FastNoiseLite.TYPE_CELLULAR, 0.09, 1061, true, 2.0
	)
	_cache[KEY] = mat
	return mat

## 10. 2250K 暗廊煤气提灯自发光（三叶拱暗廊暖光补光灯罩）
static func lantern_amber_glow() -> StandardMaterial3D:
	const KEY := &"lantern_amber_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F10_LanternAmberGlow"
	mat.albedo_color = Color(0.74, 0.54, 0.30, 0.90)
	mat.roughness = 0.24
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.26, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f10_lantern_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1063, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 11. 屋脊透明石槽水面材质（直连 F14 分水石槽水面，配合 cast_shadow=false 使用）
static func water_channel() -> StandardMaterial3D:
	const KEY := &"water_channel"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F10_WaterChannel"
	mat.albedo_color = Color(0.12, 0.24, 0.30, 0.60)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.82
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	mat.albedo_texture = _make_noise_tex(
		&"f10_water_alb", FastNoiseLite.TYPE_PERLIN, 0.075, 1069, false, 1.0,
		Color(0.78, 0.88, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f10_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 1087, true, 2.6
	)
	_cache[KEY] = mat
	return mat
