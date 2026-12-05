@tool
class_name F18Materials
extends RefCounted
## F18 · 水压重力斜坡缆道（S10-04，16×48×24m）静态材质工厂。
## 严格遵循 F18 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证 A/B 反相双缆车沿 1:2 斜坡步进时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证双缆车沿斜坡运动时贴图不滑动）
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

## 1. 黑枕木、钢轨、齿条与 4m 铸铁天轮（Albedo [0.06, 0.11]，metallic 0.78, roughness 0.38）
static func black_sleeper_rail() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"black_sleeper_rail",
		"F18_BlackSleeperRail",
		Color(0.088, 0.094, 0.104, 1.0),
		0.38,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		1801,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 湿褐灰挡土墙与连续砖石拱券高架路基（L=28，Albedo [0.11, 0.18]）
static func wet_brick_viaduct() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_brick_viaduct",
		"F18_WetBrickViaduct",
		Color(0.165, 0.148, 0.138, 1.0),
		0.76,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		1811,
		0.42,
		4.4,
		Vector3(0.45, 0.56, 0.45),
		Color(0.78, 0.76, 0.74, 1.0),
		Color(1.0, 0.97, 0.93, 1.0),
		0.68,
		1.0
	)

## 3. 花岗岩石阶与全长检修坡道可走面（L=46，Albedo [0.24, 0.34]）
static func granite_step_walk() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"granite_step_walk",
		"F18_GraniteStepWalk",
		Color(0.295, 0.300, 0.305, 1.0),
		0.74,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.12,
		1823,
		0.30,
		3.2,
		Vector3(0.8, 0.8, 0.8),
		Color(0.84, 0.84, 0.85, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.80,
		1.0
	)

## 4. 磨白压顶与拉丝黄铜踏缘（24mm 倒角跳边，Albedo [0.56, 0.68]）
static func honed_brass_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"honed_brass_coping",
		"F18_HonedBrassCoping",
		Color(0.62, 0.61, 0.56, 1.0),
		0.50,
		0.32,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1831,
		0.22,
		2.4,
		Vector3(0.85, 0.85, 0.85),
		Color(0.87, 0.86, 0.82, 1.0),
		Color(1.0, 0.99, 0.95, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜注水阀、滑轮铜件与车顶油灯（10% 交互目标，Albedo [0.66, 0.78]，metallic 0.86, roughness 0.22）
static func brass_water_valve() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_water_valve",
		"F18_BrassWaterValve",
		Color(0.75, 0.64, 0.36, 1.0),
		0.22,
		0.86,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1847,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 上站顶置铸铁蓄水箱与车底钢构（Albedo [0.12, 0.18]）
static func cast_iron_tank() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cast_iron_tank",
		"F18_CastIronTank",
		Color(0.138, 0.148, 0.160, 1.0),
		0.44,
		0.74,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.085,
		1861,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 7. 1900 维多利亚柚木阶梯式缆车车厢（Albedo [0.22, 0.32]）
static func teak_funicular_car() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"teak_funicular_car",
		"F18_TeakFunicularCar",
		Color(0.31, 0.21, 0.13, 1.0),
		0.40,
		0.04,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		1867,
		0.24,
		2.6,
		Vector3(0.28, 0.92, 0.28),
		Color(0.82, 0.76, 0.70, 1.0),
		Color(1.0, 0.95, 0.88, 1.0),
		0.74,
		0.98
	)

## 8a. 车底透明玻璃水箱刻度窗（full=true 满绿即下，full=false 空箱即上，配合 cast_shadow=false）
static func ballast_glass(full: bool = true) -> StandardMaterial3D:
	var key := &"ballast_glass_full" if full else &"ballast_glass_empty"
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F18_BallastGlass_Full" if full else "F18_BallastGlass_Empty"
	mat.albedo_color = Color(0.16, 0.50, 0.36, 0.66) if full else Color(0.68, 0.76, 0.80, 0.26)
	mat.roughness = 0.12 if full else 0.08
	mat.metallic = 0.08
	mat.metallic_specular = 0.90
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = full
	if full:
		mat.emission = Color(0.22, 0.72, 0.48, 1.0)
		mat.emission_energy_multiplier = 1.3
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f18_ballast_glass_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.10, 1871, true, 1.8
	)
	_cache[key] = mat
	return mat

## 兼容别名：满水绿标玻璃水箱
static func ballast_glass_green() -> StandardMaterial3D:
	return ballast_glass(true)

## 8b. 泄水池与边沟水面（半透明暗青冷水，配合 cast_shadow=false）
static func discharge_water() -> StandardMaterial3D:
	const KEY := &"discharge_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F18_DischargeWater"
	mat.albedo_color = Color(0.10, 0.21, 0.26, 0.64)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.82
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	mat.albedo_texture = _make_noise_tex(
		&"f18_water_alb", FastNoiseLite.TYPE_PERLIN, 0.075, 1877, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f18_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 1889, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 8c. 2400K 站房煤气柱灯自发光
static func station_gaslamp_glow() -> StandardMaterial3D:
	const KEY := &"station_gaslamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F18_StationGaslampGlow"
	mat.albedo_color = Color(0.76, 0.58, 0.34, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.66, 0.30, 1.0)
	mat.emission_energy_multiplier = 2.05
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f18_gaslamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1901, true, 1.6
	)
	_cache[KEY] = mat
	return mat
