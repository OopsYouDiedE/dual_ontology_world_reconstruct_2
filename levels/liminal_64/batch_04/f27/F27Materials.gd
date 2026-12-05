@tool
class_name F27Materials
extends RefCounted
## F27 · 汤普森干船坞阶梯坞壁（S05-08，吸收 S08-01 浮力）静态材质工厂。
## 严格遵循 F27 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证铆接钢浮箱坞门、浮式龙骨桥与起重机运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证浮箱坞门与起重机运动时贴图不滑动）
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

## 1. 焦油黑木龙骨墩与钢浮箱门暗壳（Albedo [0.06, 0.11]，roughness 0.80）
static func tarred_keel_block() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"tarred_keel_block",
		"F27_TarredKeelBlock",
		Color(0.088, 0.084, 0.080, 1.0),
		0.80,
		0.10,
		FastNoiseLite.TYPE_PERLIN,
		0.080,
		2707,
		0.34,
		3.6,
		Vector3(0.30, 0.65, 0.90),
		Color(0.76, 0.75, 0.74, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.72,
		1.0
	)

## 2. 潮湿深灰花岗岩阶梯坞壁（Albedo [0.14, 0.22]，roughness 0.82）
static func wet_dark_granite() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_dark_granite",
		"F27_WetDarkGranite",
		Color(0.165, 0.175, 0.184, 1.0),
		0.82,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.048,
		2711,
		0.42,
		4.4,
		Vector3(0.38, 0.48, 0.38),
		Color(0.78, 0.82, 0.86, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.66,
		1.0
	)

## 3. 干爽浅灰花岗岩坞底与干坪（Albedo [0.30, 0.40]，roughness 0.78）
static func dry_pale_granite_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dry_pale_granite_floor",
		"F27_DryPaleGraniteFloor",
		Color(0.345, 0.350, 0.348, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		2719,
		0.30,
		3.2,
		Vector3(0.75, 0.75, 0.75),
		Color(0.85, 0.85, 0.84, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.80,
		1.0
	)

## 4. 磨白花岗岩阶梯阳角（跳边 L=78，35mm 倒角，Albedo [0.58, 0.70]，roughness 0.52）
static func polished_granite_corner() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"polished_granite_corner",
		"F27_PolishedGraniteCorner",
		Color(0.64, 0.645, 0.650, 1.0),
		0.52,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		2729,
		0.22,
		2.4,
		Vector3(0.8, 0.8, 0.8),
		Color(0.88, 0.89, 0.90, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.78,
		1.0
	)

## 5. 黄铜泵闸轮与白瓷吃水尺（交互 L=88，Albedo [0.70, 0.78]，metallic 0.84, roughness 0.24）
static func brass_pump_wheel_and_gauge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_pump_wheel_and_gauge",
		"F27_BrassPumpWheelAndGauge",
		Color(0.75, 0.65, 0.37, 1.0),
		0.24,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2731,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 水平黑绿水渍水位阶标线（无黄漆 1900 自然水渍路标）
static func dark_green_waterline_stain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_green_waterline_stain",
		"F27_DarkGreenWaterlineStain",
		Color(0.11, 0.17, 0.14, 1.0),
		0.56,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2741,
		0.30,
		3.2,
		Vector3(0.45, 0.95, 0.45),
		Color(0.72, 0.84, 0.78, 1.0),
		Color(0.96, 1.0, 0.96, 1.0),
		0.62,
		0.98
	)

## 7. 铆接钢浮箱坞门与悬臂船台起重机（Albedo [0.10, 0.16]，metallic 0.76, roughness 0.44）
static func riveted_steel_caisson() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"riveted_steel_caisson",
		"F27_RivetedSteelCaisson",
		Color(0.122, 0.132, 0.144, 1.0),
		0.44,
		0.76,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.086,
		2749,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.80, 0.83, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 8. 干船坞注水海港深青水面（半透明低糙度，配合 cast_shadow=false）
static func dock_harbor_water() -> StandardMaterial3D:
	const KEY := &"dock_harbor_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F27_DockHarborWater"
	mat.albedo_color = Color(0.08, 0.18, 0.24, 0.66)
	mat.roughness = 0.10
	mat.metallic = 0.10
	mat.metallic_specular = 0.86
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.albedo_texture = _make_noise_tex(
		&"f27_water_alb", FastNoiseLite.TYPE_PERLIN, 0.072, 2753, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.26
	mat.normal_texture = _make_noise_tex(
		&"f27_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.082, 2767, true, 2.8
	)
	_cache[KEY] = mat
	return mat

## 9. 2450K 坞壁煤气探照灯暖光罩
static func searchlight_gas_glow() -> StandardMaterial3D:
	const KEY := &"searchlight_gas_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F27_SearchlightGasGlow"
	mat.albedo_color = Color(0.76, 0.60, 0.36, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.68, 0.34, 1.0)
	mat.emission_energy_multiplier = 2.15
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f27_searchlight_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2777, true, 1.6
	)
	_cache[KEY] = mat
	return mat
