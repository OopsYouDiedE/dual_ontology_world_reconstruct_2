@tool
class_name F30Materials
extends RefCounted
## F30 · 水库沉没村镇屋顶跳岛群（S09-05，Level 7，36×40×16m）静态材质工厂。
## 严格遵循 F30 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理（色差、粗糙度起伏与法线凹凸）
## 及对象空间 Triplanar 映射（保证浮木排与伸缩木桥运动时贴图不滑动），严禁黄漆与纯色塑料。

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

	# 对象空间 Triplanar（保证浮木排与伸缩木桥运动时贴图不滑动）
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

## 1. 深黑冷青水面（Albedo [0.06, 0.10]，低粗糙度镜面感，配合 cast_shadow=false）
static func dark_cyan_reservoir_water() -> StandardMaterial3D:
	const KEY := &"dark_cyan_reservoir_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F30_DarkCyanReservoirWater"
	mat.albedo_color = Color(0.062, 0.088, 0.098, 0.72)
	mat.roughness = 0.08
	mat.metallic = 0.14
	mat.metallic_specular = 0.90
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.32, 0.32, 0.32)
	mat.albedo_texture = _make_noise_tex(
		&"f30_water_alb", FastNoiseLite.TYPE_PERLIN, 0.065, 3001, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f30_water_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.09, 3011, false, 1.0,
		Color(0.70, 0.70, 0.70, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f30_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.078, 3019, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 2. 湿深灰乱石砌体屋墙（Albedo [0.10, 0.17]）
static func wet_rubble_stone_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_rubble_stone_wall",
		"F30_WetRubbleStoneWall",
		Color(0.132, 0.138, 0.144, 1.0),
		0.76,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.060,
		3023,
		0.44,
		4.6,
		Vector3(0.45, 0.55, 0.45),
		Color(0.78, 0.81, 0.84, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.66,
		1.0
	)

## 3. 雨洗石板瓦屋面（Albedo [0.22, 0.31]）
static func rain_slate_roof_tile() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"rain_slate_roof_tile",
		"F30_RainSlateRoofTile",
		Color(0.245, 0.262, 0.280, 1.0),
		0.48,
		0.04,
		FastNoiseLite.TYPE_CELLULAR,
		0.095,
		3037,
		0.36,
		3.8,
		Vector3(0.75, 0.95, 0.75),
		Color(0.80, 0.84, 0.88, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.64,
		0.98
	)

## 4. 风化泛白石灰岩脊瓦与可跳边沿（Albedo [0.56, 0.68]，与黑水形成 ΔL>=52 高反差）
static func weathered_limestone_ridge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"weathered_limestone_ridge",
		"F30_WeatheredLimestoneRidge",
		Color(0.63, 0.635, 0.615, 1.0),
		0.66,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		3041,
		0.28,
		3.0,
		Vector3(0.75, 0.75, 0.75),
		Color(0.88, 0.88, 0.86, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.80,
		1.0
	)

## 5. 浸透暗橡木浮木排与伸缩木桥（Albedo [0.18, 0.28]）
static func aged_timber_bridge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"aged_timber_bridge",
		"F30_AgedTimberBridge",
		Color(0.24, 0.20, 0.155, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		3049,
		0.30,
		3.2,
		Vector3(0.26, 0.5, 0.95),
		Color(0.78, 0.75, 0.70, 1.0),
		Color(1.0, 0.95, 0.89, 1.0),
		0.68,
		1.0
	)

## 6. 黄铜系缆环、洪水纪念铜碑与钟楼铜钟（Albedo [0.66, 0.78]，metallic 0.78）
static func brass_mooring_ring() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_mooring_ring",
		"F30_BrassMooringRing",
		Color(0.75, 0.64, 0.36, 1.0),
		0.26,
		0.78,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		3061,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 7. 白瓷水位牌与交互路标（Albedo [0.66, 0.78]）
static func white_porcelain_water_gauge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"white_porcelain_water_gauge",
		"F30_WhitePorcelainWaterGauge",
		Color(0.75, 0.745, 0.725, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		3067,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 8. 水下石板村街与石拱桥面（Albedo [0.14, 0.22]）
static func mossy_cobble_street() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"mossy_cobble_street",
		"F30_MossyCobbleStreet",
		Color(0.165, 0.195, 0.168, 1.0),
		0.70,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.13,
		3079,
		0.38,
		4.2,
		Vector3(0.95, 0.95, 0.95),
		Color(0.76, 0.84, 0.78, 1.0),
		Color(0.98, 1.0, 0.96, 1.0),
		0.68,
		1.0
	)

## 9. 2350K 阁楼与浮标风灯玻璃（温和自发光）
static func warm_lantern_glass() -> StandardMaterial3D:
	const KEY := &"warm_lantern_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F30_WarmLanternGlass"
	mat.albedo_color = Color(0.75, 0.56, 0.32, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.64, 0.28, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.roughness_texture = _make_noise_tex(
		&"f30_lantern_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 3083, false, 1.0,
		Color(0.80, 0.80, 0.80, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f30_lantern_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 3089, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 10. 钟楼浮标反光镜银铜面（metallic 0.92, roughness 0.08）
static func flood_beacon_mirror() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"flood_beacon_mirror",
		"F30_FloodBeaconMirror",
		Color(0.72, 0.73, 0.74, 1.0),
		0.08,
		0.92,
		FastNoiseLite.TYPE_PERLIN,
		0.14,
		3109,
		0.06,
		1.0,
		Vector3(1.0, 1.0, 1.0),
		Color(0.92, 0.93, 0.95, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.78,
		1.0
	)

## 11. 铁销、滑轨与铆接件（Albedo [0.12, 0.18]）
static func weathered_iron_hardware() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"weathered_iron_hardware",
		"F30_WeatheredIronHardware",
		Color(0.142, 0.150, 0.160, 1.0),
		0.44,
		0.76,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		3119,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.80, 0.83, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)
