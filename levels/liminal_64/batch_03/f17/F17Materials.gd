@tool
class_name F17Materials
extends RefCounted
## F17 · 同心阶梯露天采石场（S10-03，44×44×20m）静态材质工厂。
## 严格遵循 F17 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证悬臂运石吊篮与浮式驳台运动时贴图不滑动），严禁黄漆与荧光色。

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
	mat.metallic_specular = 0.55

	# 对象空间 Triplanar（保证悬臂运石吊篮与浮式驳台运动时贴图不滑动）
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

## 1. 焦油黑木扒杆吊臂与矿坑木栏（Albedo [0.06, 0.11]）
static func tarred_derrick_timber() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"tarred_derrick_timber",
		"F17_TarredDerrickTimber",
		Color(0.092, 0.084, 0.076, 1.0),
		0.72,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.078,
		1709,
		0.30,
		3.2,
		Vector3(0.28, 0.92, 0.28),
		Color(0.78, 0.75, 0.72, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.76,
		1.0
	)

## 2. 深青灰劈裂威尔士板岩垂直台阶岩壁（L=28，Albedo [0.10, 0.17]）
static func split_welsh_slate() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"split_welsh_slate",
		"F17_SplitWelshSlate",
		Color(0.128, 0.145, 0.162, 1.0),
		0.76,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.062,
		1721,
		0.46,
		4.8,
		Vector3(0.35, 0.75, 0.35),
		Color(0.78, 0.82, 0.87, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 3. 浅灰石粉可走同心环道平台（L=48，Albedo [0.26, 0.36]）
static func stone_dust_bench() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"stone_dust_bench",
		"F17_StoneDustBench",
		Color(0.31, 0.315, 0.310, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.14,
		1723,
		0.30,
		3.2,
		Vector3(0.85, 0.85, 0.85),
		Color(0.84, 0.84, 0.83, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.84,
		1.0
	)

## 4. 新凿泛白石棱与 35mm 倒角跳边（L=78，Albedo [0.58, 0.70]）
static func fresh_chiseled_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"fresh_chiseled_edge",
		"F17_FreshChiseledEdge",
		Color(0.64, 0.645, 0.635, 1.0),
		0.70,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		1733,
		0.30,
		3.2,
		Vector3(0.8, 0.8, 0.8),
		Color(0.87, 0.88, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.82,
		1.0
	)

## 5. 黄铜卷扬柄、测绘标桩顶盖（10% 交互目标，Albedo [0.68, 0.78]，metallic 0.85, roughness 0.24）
static func brass_winch_handle() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_winch_handle",
		"F17_BrassWinchHandle",
		Color(0.75, 0.64, 0.36, 1.0),
		0.24,
		0.85,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1741,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 白瓷台阶级号牌与岩壁白漆水位尺（L=88）
static func porcelain_bench_sign() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_bench_sign",
		"F17_PorcelainBenchSign",
		Color(0.755, 0.750, 0.730, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		1747,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 7. 坑口铸铁溢流明渠与排水篦子（Albedo [0.12, 0.18]，metallic 0.76, roughness 0.38）
static func cast_iron_flume() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cast_iron_flume",
		"F17_CastIronFlume",
		Color(0.135, 0.144, 0.156, 1.0),
		0.38,
		0.76,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		1753,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 8a. 坑底深水潭与溢流渠半透明高反射水面（配合 cast_shadow=false 使用）
static func quarry_pool_water() -> StandardMaterial3D:
	const KEY := &"quarry_pool_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F17_QuarryPoolWater"
	mat.albedo_color = Color(0.09, 0.21, 0.26, 0.66)
	mat.roughness = 0.09
	mat.metallic = 0.10
	mat.metallic_specular = 0.86
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	mat.albedo_texture = _make_noise_tex(
		&"f17_water_alb", FastNoiseLite.TYPE_PERLIN, 0.070, 1759, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f17_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.080, 1777, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 8b. 2450K 作业棚电石灯自发光（暖白作业灯罩）
static func carbide_lamp_glow() -> StandardMaterial3D:
	const KEY := &"carbide_lamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F17_CarbideLampGlow"
	mat.albedo_color = Color(0.76, 0.60, 0.36, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.68, 0.34, 1.0)
	mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f17_carbide_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1783, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 8c. 白灰车辙与岩壁暗渗痕路标（引导采石平台动线直指跃口）
static func chalk_wheel_rut() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"chalk_wheel_rut",
		"F17_ChalkWheelRut",
		Color(0.56, 0.57, 0.55, 1.0),
		0.84,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		1789,
		0.22,
		2.4,
		Vector3(0.32, 0.6, 0.95),
		Color(0.84, 0.85, 0.84, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.82,
		1.0
	)
