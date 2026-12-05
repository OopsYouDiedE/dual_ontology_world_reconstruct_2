@tool
class_name F28Materials
extends RefCounted
## F28 · 五级阶梯船闸（S05-09，吸收 S05-02 连通器）静态材质工厂。
## 严格遵循 F28 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证五级人字闸门、门顶步桥与闸室浮台运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证人字闸门旋转与浮台升降时贴图不滑动）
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

## 1. 黑橡木包铁人字闸门与铁齿条（Albedo [0.06, 0.11]，roughness 0.78）
static func black_oak_miter_gate() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"black_oak_miter_gate",
		"F28_BlackOakMiterGate",
		Color(0.088, 0.082, 0.076, 1.0),
		0.78,
		0.22,
		FastNoiseLite.TYPE_PERLIN,
		0.080,
		2801,
		0.34,
		3.6,
		Vector3(0.30, 0.92, 0.30),
		Color(0.76, 0.75, 0.74, 1.0),
		Color(1.0, 0.97, 0.94, 1.0),
		0.70,
		1.0
	)

## 2. 潮湿深褐块石重力阶梯闸墙（Albedo [0.11, 0.18]，roughness 0.84）
static func wet_dark_masonry_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_dark_masonry_wall",
		"F28_WetDarkMasonryWall",
		Color(0.165, 0.145, 0.132, 1.0),
		0.84,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.052,
		2803,
		0.44,
		4.6,
		Vector3(0.40, 0.50, 0.40),
		Color(0.78, 0.76, 0.74, 1.0),
		Color(1.0, 0.97, 0.93, 1.0),
		0.68,
		1.0
	)

## 3. 浅灰花岗岩 11° 连续挽马纤道（Albedo [0.24, 0.34]，roughness 0.78）
static func granite_towpath() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"granite_towpath",
		"F28_GraniteTowpath",
		Color(0.295, 0.300, 0.304, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.12,
		2819,
		0.30,
		3.2,
		Vector3(0.8, 0.8, 0.8),
		Color(0.84, 0.84, 0.85, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.80,
		1.0
	)

## 4. 泛白闸沿与浅木门顶步桥（跳边 L=76，28mm 倒角，Albedo [0.56, 0.68]，roughness 0.58）
static func pale_coping_and_footbridge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_coping_and_footbridge",
		"F28_PaleCopingAndFootbridge",
		Color(0.62, 0.615, 0.59, 1.0),
		0.58,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.095,
		2833,
		0.24,
		2.6,
		Vector3(0.6, 0.6, 0.85),
		Color(0.87, 0.86, 0.83, 1.0),
		Color(1.0, 0.99, 0.96, 1.0),
		0.78,
		1.0
	)

## 5. 黄铜摇柄、绞盘与白瓷级牌（交互 L=86，Albedo [0.66, 0.78]，metallic 0.84, roughness 0.25）
static func brass_crank_and_plate() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_crank_and_plate",
		"F28_BrassCrankAndPlate",
		Color(0.75, 0.64, 0.36, 1.0),
		0.25,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2837,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 白碱水线与浅白弧形踩带（无黄漆 1900 路标）
static func alkali_waterline_band() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"alkali_waterline_band",
		"F28_AlkaliWaterlineBand",
		Color(0.64, 0.66, 0.65, 1.0),
		0.70,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2843,
		0.26,
		2.8,
		Vector3(0.5, 0.95, 0.5),
		Color(0.84, 0.86, 0.86, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.78,
		1.0
	)

## 7. 五级船闸水面（半透明蓝灰低糙度反光，配合 cast_shadow=false）
static func lock_chamber_water() -> StandardMaterial3D:
	const KEY := &"lock_chamber_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F28_LockChamberWater"
	mat.albedo_color = Color(0.10, 0.21, 0.28, 0.64)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.86
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	mat.albedo_texture = _make_noise_tex(
		&"f28_water_alb", FastNoiseLite.TYPE_PERLIN, 0.072, 2851, false, 1.0,
		Color(0.76, 0.88, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f28_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.082, 2857, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 8a. 门顶步桥绿闭信号灯罩（人字门闭合可通行）
static func gate_beacon_green() -> StandardMaterial3D:
	const KEY := &"gate_beacon_green"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F28_GateBeaconGreen"
	mat.albedo_color = Color(0.16, 0.56, 0.32, 0.90)
	mat.roughness = 0.20
	mat.metallic = 0.04
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.22, 0.84, 0.44, 1.0)
	mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f28_green_beacon_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 2861, true, 1.4
	)
	_cache[KEY] = mat
	return mat

## 8b. 门顶步桥红开信号灯罩（人字门开启断行）
static func gate_beacon_red() -> StandardMaterial3D:
	const KEY := &"gate_beacon_red"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F28_GateBeaconRed"
	mat.albedo_color = Color(0.68, 0.18, 0.16, 0.90)
	mat.roughness = 0.20
	mat.metallic = 0.04
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.24, 0.18, 1.0)
	mat.emission_energy_multiplier = 2.2
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f28_red_beacon_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 2879, true, 1.4
	)
	_cache[KEY] = mat
	return mat

## 9. 2400K 绞盘防风煤气灯暖光罩
static func capstan_gaslamp_glow() -> StandardMaterial3D:
	const KEY := &"capstan_gaslamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F28_CapstanGaslampGlow"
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
		&"f28_gaslamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 2887, true, 1.6
	)
	_cache[KEY] = mat
	return mat
