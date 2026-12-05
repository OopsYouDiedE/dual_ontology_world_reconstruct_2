@tool
class_name F19Materials
extends RefCounted
## F19 · 双层抛物线铁拱桥（S01-06，波尔图路易一世式，48×24×16m）静态材质工厂。
## 严格遵循 F19 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证下层中跨垂直升降段与信号门运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证下层中跨垂直升降段与信号门运动时贴图不滑动）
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

## 1. 青黑铆接锻铁抛物线拱肋、斜腹杆与吊杆（Albedo [0.06, 0.11]，metallic 0.78, roughness 0.38）
static func dark_wrought_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_wrought_iron",
		"F19_DarkWroughtIron",
		Color(0.082, 0.094, 0.108, 1.0),
		0.38,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		1907,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.80, 0.84, 0.89, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 深灰花岗岩桥台门楼墩（L=24，Albedo [0.12, 0.18]）
static func dark_granite_abutment() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_granite_abutment",
		"F19_DarkGraniteAbutment",
		Color(0.155, 0.160, 0.168, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.048,
		1913,
		0.42,
		4.4,
		Vector3(0.4, 0.5, 0.4),
		Color(0.80, 0.82, 0.85, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.80,
		1.0
	)

## 3. 石板桥面可走主材（L=44，Albedo [0.22, 0.31]）
static func flagstone_deck() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"flagstone_deck",
		"F19_FlagstoneDeck",
		Color(0.265, 0.270, 0.274, 1.0),
		0.68,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.072,
		1931,
		0.30,
		3.2,
		Vector3(0.7, 0.7, 0.7),
		Color(0.84, 0.85, 0.86, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.78,
		1.0
	)

## 4. 浅白缘石与亮钢拱背沿（32mm 倒角跳边，Albedo [0.56, 0.68]）
static func pale_curb_steel_edge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_curb_steel_edge",
		"F19_PaleCurbSteelEdge",
		Color(0.62, 0.63, 0.65, 1.0),
		0.42,
		0.45,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1933,
		0.20,
		2.2,
		Vector3(0.85, 0.85, 0.85),
		Color(0.88, 0.89, 0.91, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜信号闸、桥塔铜钟与上桥腹黄铜蒸汽主管（Albedo [0.66, 0.78]，metallic 0.86, roughness 0.22）
static func brass_signal_gate() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_signal_gate",
		"F19_BrassSignalGate",
		Color(0.75, 0.64, 0.36, 1.0),
		0.22,
		0.86,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1949,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 铸钢梳齿伸缩缝与配重铁链（Albedo [0.16, 0.24]）
static func cast_steel_comb_joint() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cast_steel_comb_joint",
		"F19_CastSteelCombJoint",
		Color(0.195, 0.205, 0.218, 1.0),
		0.36,
		0.80,
		FastNoiseLite.TYPE_CELLULAR,
		0.12,
		1951,
		0.30,
		3.2,
		Vector3(0.9, 0.9, 0.9),
		Color(0.82, 0.84, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 7a. 桥下深谷急流半透明水面（配合 cast_shadow=false 使用）
static func river_gorge_water() -> StandardMaterial3D:
	const KEY := &"river_gorge_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F19_RiverGorgeWater"
	mat.albedo_color = Color(0.08, 0.19, 0.25, 0.66)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.84
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.32, 0.32, 0.45)
	mat.albedo_texture = _make_noise_tex(
		&"f19_water_alb", FastNoiseLite.TYPE_PERLIN, 0.072, 1973, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.28
	mat.normal_texture = _make_noise_tex(
		&"f19_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 1979, true, 3.0
	)
	_cache[KEY] = mat
	return mat

## 7b. 2500K 桥面煤气路灯自发光
static func bridge_gaslamp_glow() -> StandardMaterial3D:
	const KEY := &"bridge_gaslamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F19_BridgeGaslampGlow"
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
		&"f19_gaslamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1987, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 7c. 腹杆铁锈暗渍路标（顺腹杆下垂引导攀爬与拱背检修口）
static func rust_drip_stain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"rust_drip_stain",
		"F19_RustDripStain",
		Color(0.24, 0.11, 0.08, 1.0),
		0.82,
		0.15,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1993,
		0.34,
		3.6,
		Vector3(0.85, 0.32, 0.85),
		Color(0.78, 0.74, 0.72, 1.0),
		Color(1.0, 0.94, 0.90, 1.0),
		0.76,
		1.0
	)
