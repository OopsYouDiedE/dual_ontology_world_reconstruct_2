@tool
class_name F02Materials
extends RefCounted
## F02 · 帕特诺斯特循环电梯核心筒（S10-08）静态材质工厂。
## 严格遵循 F02 第 7 节 1900 维多利亚/美好年代明度与线性 Albedo 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证循环轿厢移动时木纹与铜饰不滑动），严禁黄漆与刺眼荧光色。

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
	rough_min: float = 0.80,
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

	# 对象空间 Triplanar（保证循环轿厢与防夹翻板运动时贴图不滑动）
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

## 奶油白釉面砖墙（候梯厅主静息面，Albedo [0.46, 0.58]，微砖缝与釉面高光起伏）
static func cream_glazed_tile() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cream_glazed_tile",
		"F02_CreamGlazedTile",
		Color(0.56, 0.53, 0.47, 1.0),
		0.34,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.075,
		201,
		0.28,
		3.6,
		Vector3(0.65, 0.95, 0.65),
		Color(0.88, 0.86, 0.82, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.76,
		1.0
	)

## 暗灰水磨石地面（候梯廊地面，Albedo [0.18, 0.26]，细腻骨料颗粒质感）
static func dark_terrazzo() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_terrazzo",
		"F02_DarkTerrazzo",
		Color(0.22, 0.225, 0.235, 1.0),
		0.56,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.16,
		211,
		0.22,
		2.6,
		Vector3(1.1, 1.1, 1.1),
		Color(0.82, 0.83, 0.85, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.80,
		1.0
	)

## 井道黑铸铁（双联井道内壁、链轮机房、导轨与对重铁链，Albedo [0.08, 0.12]，metallic 0.78）
static func shaft_cast_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"shaft_cast_iron",
		"F02_ShaftCastIron",
		Color(0.098, 0.106, 0.118, 1.0),
		0.48,
		0.78,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.085,
		223,
		0.34,
		3.6,
		Vector3(0.6, 0.6, 0.6),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 浅橡木轿厢镶板与门槛（正常木厢内壁与平层踏缘，Albedo [0.56, 0.66]，拉长木纹）
static func light_oak() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"light_oak",
		"F02_LightOak",
		Color(0.64, 0.56, 0.43, 1.0),
		0.48,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.072,
		229,
		0.24,
		2.6,
		Vector3(0.28, 0.95, 0.28),
		Color(0.84, 0.80, 0.74, 1.0),
		Color(1.0, 0.96, 0.90, 1.0),
		0.78,
		1.0
	)

## 拉丝黄铜踏缘与深门套（井口护角、翻转踏板、深套框，Albedo [0.62, 0.72]，metallic 0.85）
static func brushed_brass() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brushed_brass",
		"F02_BrushedBrass",
		Color(0.71, 0.60, 0.36, 1.0),
		0.32,
		0.85,
		FastNoiseLite.TYPE_PERLIN,
		0.13,
		239,
		0.16,
		1.8,
		Vector3(1.4, 0.35, 1.4),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 白瓷楼层编号牌（各层站号与指示牌，Albedo [0.68, 0.78]）
static func porcelain_plaque() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_plaque",
		"F02_PorcelainPlaque",
		Color(0.75, 0.74, 0.71, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		251,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.92, 0.90, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 跨井检修格栅与消防钢梯（E1 跨井格栅桥与外围静态逃生折坡，Albedo [0.24, 0.28]）
static func steel_grating() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"steel_grating",
		"F02_SteelGrating",
		Color(0.255, 0.268, 0.280, 1.0),
		0.50,
		0.72,
		FastNoiseLite.TYPE_CELLULAR,
		0.12,
		263,
		0.36,
		4.0,
		Vector3(0.9, 0.9, 0.9),
		Color(0.82, 0.84, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.76,
		1.0
	)

## 变体 C 异常深灰湿泥灰厢木板（无编号“多出轿厢”湿泥木质，Albedo [0.12, 0.16]，低粗糙度湿润感）
static func liminal_mud_wood() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"liminal_mud_wood",
		"F02_LiminalMudWood",
		Color(0.145, 0.142, 0.136, 1.0),
		0.26,
		0.08,
		FastNoiseLite.TYPE_PERLIN,
		0.085,
		271,
		0.32,
		3.4,
		Vector3(0.32, 0.9, 0.32),
		Color(0.76, 0.75, 0.74, 1.0),
		Color(1.0, 0.98, 0.96, 1.0),
		0.55,
		0.95
	)

## 2350K 暖煤气壁灯玻璃罩（层站候梯厅暖光罩，温和自发光）
static func gas_lamp_lens() -> StandardMaterial3D:
	const KEY := &"gas_lamp_lens"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F02_GasLampLens"
	mat.albedo_color = Color(0.75, 0.56, 0.32, 0.90)
	mat.roughness = 0.24
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.64, 0.28, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f02_gas_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 281, true, 1.8
	)
	_cache[KEY] = mat
	return mat

## 门楣步进前兆琥珀指示灯（0.45s 步进前兆暖琥珀信号灯罩，非荧光黄漆）
static func indicator_amber() -> StandardMaterial3D:
	const KEY := &"indicator_amber"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F02_IndicatorAmber"
	mat.albedo_color = Color(0.76, 0.44, 0.16, 0.92)
	mat.roughness = 0.18
	mat.metallic = 0.05
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.98, 0.56, 0.18, 1.0)
	mat.emission_energy_multiplier = 2.4
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f02_indicator_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.15, 293, true, 1.4
	)
	_cache[KEY] = mat
	return mat
