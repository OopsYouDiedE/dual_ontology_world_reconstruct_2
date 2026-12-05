@tool
class_name F07Materials
extends RefCounted
## F07 · 单跨拱棚站台与下沉轨槽（S01-01，巴黎奥赛）静态材质工厂。
## 严格遵循 F07 第 7 节 1900 巴黎学院派火车站明度与线性 Albedo 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证平移渡桥与轨道车厢运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证平移渡桥、轨道车厢运动时贴图不滑动）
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

## 熏黑三铰钢拱肋与铁枕木（30m 净跨铆接钢拱桁架与钢轨，Albedo [0.08, 0.13]，metallic 0.76）
static func smoked_arch_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"smoked_arch_iron",
		"F07_SmokedArchIron",
		Color(0.095, 0.102, 0.112, 1.0),
		0.50,
		0.76,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.085,
		701,
		0.34,
		3.6,
		Vector3(0.55, 0.55, 0.55),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 玄武岩站台地砖（东西双侧 6m 主站台与中央岛台地面，Albedo [0.18, 0.24]）
static func basalt_platform() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"basalt_platform",
		"F07_BasaltPlatform",
		Color(0.205, 0.212, 0.220, 1.0),
		0.62,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.072,
		709,
		0.28,
		3.2,
		Vector3(0.7, 0.7, 0.7),
		Color(0.82, 0.83, 0.85, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.78,
		1.0
	)

## 巴黎学院派浅暖灰石灰岩外墙（1.0m 厚站房外墙与端墙拱墩，Albedo [0.44, 0.54]）
static func warm_limestone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"warm_limestone",
		"F07_WarmLimestone",
		Color(0.51, 0.49, 0.44, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.045,
		719,
		0.34,
		3.8,
		Vector3(0.36, 0.46, 0.36),
		Color(0.86, 0.84, 0.80, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.82,
		1.0
	)

## 浅白花岗岩站台缘石（35mm/50mm 45° 倒角临轨跳沿，Albedo [0.58, 0.70]）
static func pale_granite_curb() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_granite_curb",
		"F07_PaleGraniteCurb",
		Color(0.64, 0.645, 0.635, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		727,
		0.28,
		3.0,
		Vector3(0.8, 0.8, 0.8),
		Color(0.88, 0.88, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.82,
		1.0
	)

## 黄铜扳道闸、双面吊钟框与汽笛管（10% 交互目标与直连 F06 气动管，Albedo [0.68, 0.78]，metallic 0.88）
static func brass_lever_clock() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_lever_clock",
		"F07_BrassLeverClock",
		Color(0.75, 0.64, 0.36, 1.0),
		0.26,
		0.88,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		733,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 白瓷 03:38 大钟盘与机械翻牌板（时刻标牌与渡桥档位翻牌，Albedo [0.70, 0.78]）
static func porcelain_clock_face() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_clock_face",
		"F07_PorcelainClockFace",
		Color(0.75, 0.74, 0.71, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		743,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 38% 拱棚天窗玻璃（半透明高光泽，配合节点 cast_shadow=false 使用）
static func skylight_glass() -> StandardMaterial3D:
	const KEY := &"skylight_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F07_SkylightGlass"
	mat.albedo_color = Color(0.74, 0.82, 0.88, 0.34)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.90
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f07_skylight_nrm", FastNoiseLite.TYPE_PERLIN, 0.10, 751, true, 1.5
	)
	_cache[KEY] = mat
	return mat

## 2500K 悬吊煤气球灯暖玻璃罩（站台主灯球罩，温和自发光）
static func globe_lamp_lens() -> StandardMaterial3D:
	const KEY := &"globe_lamp_lens"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F07_GlobeLampLens"
	mat.albedo_color = Color(0.76, 0.61, 0.38, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.70, 0.36, 1.0)
	mat.emission_energy_multiplier = 2.05
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f07_globe_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 757, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 1900 停靠木构火车车厢深红木漆（Color(0.24, 0.12, 0.10)，清漆木纹质感）
static func carriage_wood() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"carriage_wood",
		"F07_CarriageWood",
		Color(0.24, 0.12, 0.10, 1.0),
		0.36,
		0.05,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		769,
		0.22,
		2.4,
		Vector3(0.25, 0.95, 0.25),
		Color(0.80, 0.74, 0.72, 1.0),
		Color(1.0, 0.94, 0.90, 1.0),
		0.72,
		0.98
	)

## 变体 B 下沉轨槽满水反光水面（W3 淹槽水体，配合节点 cast_shadow=false 使用）
static func trough_water() -> StandardMaterial3D:
	const KEY := &"trough_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F07_TroughWater"
	mat.albedo_color = Color(0.11, 0.21, 0.26, 0.64)
	mat.roughness = 0.09
	mat.metallic = 0.10
	mat.metallic_specular = 0.85
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.albedo_texture = _make_noise_tex(
		&"f07_trough_water_alb", FastNoiseLite.TYPE_PERLIN, 0.07, 773, false, 1.0,
		Color(0.78, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f07_trough_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.08, 787, true, 2.6
	)
	_cache[KEY] = mat
	return mat
