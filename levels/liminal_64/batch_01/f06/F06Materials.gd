@tool
class_name F06Materials
extends RefCounted
## F06 · 离岸礁石灯塔内外双螺旋（S08-06，1881 阿尔芒）静态材质工厂。
## 严格遵循 F06 第 7 节“亮墙暗地”1900 海上灯塔明度与线性 Albedo 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证菲涅尔透镜转台与双螺旋伸缩连桥运动时贴图不滑动），严禁黄漆与荧光色。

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
	tint_low: Color = Color(0.85, 0.85, 0.84, 1.0),
	tint_high: Color = Color(1.0, 0.99, 0.98, 1.0),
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

	# 对象空间 Triplanar（保证透镜转台与双螺旋伸缩连桥运动时贴图不滑动）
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

## 盐蚀铸铁（防浪铁栏、潮汐水闸、遮光罩与灯室铁肋，Albedo [0.09, 0.13]，metallic 0.75）
static func salt_cast_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"salt_cast_iron",
		"F06_SaltCastIron",
		Color(0.105, 0.114, 0.124, 1.0),
		0.54,
		0.75,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.092,
		601,
		0.36,
		3.8,
		Vector3(0.65, 0.65, 0.65),
		Color(0.80, 0.83, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.70,
		1.0
	)

## 湿深灰花岗岩踏步与礁石基台（内外双螺旋阶面与防波堤基座，Albedo [0.18, 0.26]）
static func wet_granite_step() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"wet_granite_step",
		"F06_WetGraniteStep",
		Color(0.205, 0.215, 0.225, 1.0),
		0.42,
		0.04,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.075,
		607,
		0.38,
		4.0,
		Vector3(0.55, 0.55, 0.55),
		Color(0.80, 0.83, 0.86, 1.0),
		Color(0.99, 1.0, 1.0, 1.0),
		0.64,
		0.98
	)

## 石灰暖白弧墙（同心双筒内壁主静息面，亮墙暗地，Albedo [0.50, 0.58]）
static func limewash_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"limewash_wall",
		"F06_LimewashWall",
		Color(0.56, 0.54, 0.49, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.052,
		613,
		0.26,
		2.8,
		Vector3(0.45, 0.45, 0.45),
		Color(0.88, 0.86, 0.82, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.82,
		1.0
	)

## 盐渍磨白石灰岩窗台与挑沿（20mm 45° 倒角互跨窗洞与外挑沿，Albedo [0.62, 0.72]）
static func salt_limestone_sill() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"salt_limestone_sill",
		"F06_SaltLimestoneSill",
		Color(0.67, 0.665, 0.64, 1.0),
		0.70,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.10,
		619,
		0.28,
		3.0,
		Vector3(0.75, 0.75, 0.75),
		Color(0.88, 0.88, 0.86, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.82,
		1.0
	)

## 黄铜透镜齿圈、内弯扶手与导光铜管（10% 交互目标与架空光学管，Albedo [0.68, 0.78]，metallic 0.88）
static func brass_lens_gear() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_lens_gear",
		"F06_BrassLensGear",
		Color(0.75, 0.65, 0.37, 1.0),
		0.26,
		0.88,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		631,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 菲涅尔透镜与灯室玻璃（半透明高光泽，配合节点 cast_shadow=false 使用）
static func fresnel_glass() -> StandardMaterial3D:
	const KEY := &"fresnel_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F06_FresnelGlass"
	mat.albedo_color = Color(0.76, 0.84, 0.90, 0.36)
	mat.roughness = 0.08
	mat.metallic = 0.10
	mat.metallic_specular = 0.92
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.6, 1.2, 0.6)
	mat.normal_enabled = true
	mat.normal_scale = 0.16
	mat.normal_texture = _make_noise_tex(
		&"f06_fresnel_nrm", FastNoiseLite.TYPE_PERLIN, 0.14, 641, true, 2.0
	)
	_cache[KEY] = mat
	return mat

## 白釉灯罩与铭牌（2200–2700K 灯室煤气灯白釉罩与门楣徽章，Albedo [0.70, 0.78]，温和自发光）
static func porcelain_lantern() -> StandardMaterial3D:
	const KEY := &"porcelain_lantern"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F06_PorcelainLantern"
	mat.albedo_color = Color(0.76, 0.74, 0.70, 1.0)
	mat.roughness = 0.20
	mat.metallic = 0.0
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.76, 0.46, 1.0)
	mat.emission_energy_multiplier = 1.75
	mat.uv1_triplanar = true
	mat.albedo_texture = _make_noise_tex(
		&"f06_porcelain_alb", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.06, 647, false, 1.0,
		Color(0.92, 0.91, 0.89, 1.0), Color(1.0, 0.99, 0.97, 1.0)
	)
	_cache[KEY] = mat
	return mat

## 湿咸白盐霜析出带（石缝海盐结晶与自然勾边，Albedo [0.66, 0.72]）
static func sea_salt_crust() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"sea_salt_crust",
		"F06_SeaSaltCrust",
		Color(0.69, 0.70, 0.69, 1.0),
		0.52,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.15,
		653,
		0.36,
		3.8,
		Vector3(1.1, 1.1, 1.1),
		Color(0.86, 0.88, 0.89, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.68,
		0.98
	)

## 深海礁石潮水（低潮暗礁沟与潮汐洞库海水，半透明暗青蓝，配合 cast_shadow=false 使用）
static func tidal_water() -> StandardMaterial3D:
	const KEY := &"tidal_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F06_TidalWater"
	mat.albedo_color = Color(0.08, 0.19, 0.26, 0.66)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.84
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.albedo_texture = _make_noise_tex(
		&"f06_tidal_alb", FastNoiseLite.TYPE_PERLIN, 0.068, 661, false, 1.0,
		Color(0.76, 0.86, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.28
	mat.normal_texture = _make_noise_tex(
		&"f06_tidal_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.075, 673, true, 3.0
	)
	_cache[KEY] = mat
	return mat
