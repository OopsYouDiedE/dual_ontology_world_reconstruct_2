@tool
class_name F15Materials
extends RefCounted
## F15 · 爱丁堡叠层坡地石屋（S07-01，24×28×24m）静态材质工厂。
## 严格遵循 F15 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证 4 级叠层配重货梯、平移石板闸与浮式石板桥运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证配重货梯、平移石板闸与浮式石板桥运动时贴图不滑动）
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

## 1. 铸铁外梯、黑门框与铁栅（Albedo [0.06, 0.11]，metallic 0.76, roughness 0.40）
static func black_cast_iron_stair() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"black_cast_iron_stair",
		"F15_BlackCastIronStair",
		Color(0.088, 0.094, 0.104, 1.0),
		0.40,
		0.76,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		1511,
		0.32,
		3.4,
		Vector3(0.65, 0.65, 0.65),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 煤烟熏黑苏格兰砂岩石屋主墙（L=28，Albedo [0.12, 0.19]）
static func soot_sandstone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"soot_sandstone",
		"F15_SootSandstone",
		Color(0.165, 0.155, 0.145, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.052,
		1523,
		0.44,
		4.6,
		Vector3(0.42, 0.52, 0.42),
		Color(0.78, 0.76, 0.74, 1.0),
		Color(1.0, 0.97, 0.93, 1.0),
		0.84,
		1.0
	)

## 3. 雨洗花岗岩坡道与鹅卵石地面（L=48，Albedo [0.26, 0.36]）
static func rain_granite_cobble() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"rain_granite_cobble",
		"F15_RainGraniteCobble",
		Color(0.30, 0.305, 0.312, 1.0),
		0.48,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.14,
		1531,
		0.38,
		4.2,
		Vector3(0.95, 0.95, 0.95),
		Color(0.80, 0.82, 0.84, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.66,
		0.98
	)

## 4. 磨白砂岩窗台、拱桥压顶与 26mm 倒角跳边（L=76，Albedo [0.56, 0.68]）
static func honed_sandstone_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"honed_sandstone_coping",
		"F15_HonedSandstoneCoping",
		Color(0.62, 0.60, 0.56, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		1543,
		0.26,
		2.8,
		Vector3(0.75, 0.75, 0.75),
		Color(0.87, 0.85, 0.82, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.82,
		1.0
	)

## 5. 黄铜灯阀与水车铜件（10% 交互目标，Albedo [0.66, 0.78]，metallic 0.85, roughness 0.24）
static func brass_lamp_valve() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_lamp_valve",
		"F15_BrassLampValve",
		Color(0.75, 0.64, 0.36, 1.0),
		0.24,
		0.85,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1549,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6a. 白瓷爱丁堡巷牌（L=86，门楣年份与巷名牌）
static func porcelain_close_sign() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_close_sign",
		"F15_PorcelainCloseSign",
		Color(0.755, 0.748, 0.725, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		1553,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 6b. 窗洞悬吊红色平衡锤（指示 4 级叠层货梯层位）
static func red_counterweight() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"red_counterweight",
		"F15_RedCounterweight",
		Color(0.54, 0.15, 0.13, 1.0),
		0.42,
		0.58,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.09,
		1559,
		0.24,
		2.6,
		Vector3(0.75, 0.75, 0.75),
		Color(0.84, 0.78, 0.78, 1.0),
		Color(1.0, 0.96, 0.94, 1.0),
		0.74,
		1.0
	)

## 7. 陡坡明敷青铜暗渠与排水管（Albedo [0.22, 0.32]）
static func bronze_culvert() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"bronze_culvert",
		"F15_BronzeCulvert",
		Color(0.28, 0.26, 0.19, 1.0),
		0.36,
		0.76,
		FastNoiseLite.TYPE_PERLIN,
		0.10,
		1567,
		0.20,
		2.2,
		Vector3(0.85, 0.4, 0.85),
		Color(0.82, 0.82, 0.76, 1.0),
		Color(1.0, 0.97, 0.92, 1.0),
		0.74,
		1.0
	)

## 8. 深青灰陡石板斜屋面与老虎窗木框（Albedo [0.14, 0.22]）
static func slate_pitched_roof() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"slate_pitched_roof",
		"F15_SlatePitchedRoof",
		Color(0.165, 0.180, 0.200, 1.0),
		0.56,
		0.04,
		FastNoiseLite.TYPE_CELLULAR,
		0.095,
		1571,
		0.36,
		3.8,
		Vector3(0.75, 0.95, 0.75),
		Color(0.80, 0.83, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 9a. 暗巷积水透明液面（W2/W3 淹暗巷水面，配合 cast_shadow=false）
static func close_flood_water() -> StandardMaterial3D:
	const KEY := &"close_flood_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F15_CloseFloodWater"
	mat.albedo_color = Color(0.10, 0.19, 0.22, 0.64)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.82
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	mat.albedo_texture = _make_noise_tex(
		&"f15_water_alb", FastNoiseLite.TYPE_PERLIN, 0.075, 1579, false, 1.0,
		Color(0.76, 0.86, 0.90, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f15_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 1583, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 9b. 2500K 窄巷煤气街灯自发光（爱丁堡转角煤气街灯罩）
static func gas_streetlamp_glow() -> StandardMaterial3D:
	const KEY := &"gas_streetlamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F15_GasStreetlampGlow"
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
		&"f15_streetlamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1597, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 9c. 排水管暗绿苔渍垂降路标（标定垂降轴与可攀节点）
static func moss_drain_stain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"moss_drain_stain",
		"F15_MossDrainStain",
		Color(0.13, 0.19, 0.13, 1.0),
		0.76,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		1601,
		0.36,
		3.8,
		Vector3(0.85, 0.35, 0.85),
		Color(0.74, 0.84, 0.74, 1.0),
		Color(0.96, 1.0, 0.94, 1.0),
		0.72,
		1.0
	)
