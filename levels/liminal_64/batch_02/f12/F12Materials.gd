@tool
class_name F12Materials
extends RefCounted
## F12 · 尼斯天文台浮式旋转穹顶（S10-06，28×28×24m）静态材质工厂。
## 严格遵循 F12 第 7 节 1900 天文台明度与线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证埃菲尔浮式旋转穹顶、天窗滑门与赤道仪旋转时贴图不滑动），严禁黄漆与荧光色。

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
	mat.metallic_specular = 0.58

	# 对象空间 Triplanar（保证浮式旋转穹顶、天窗滑门与赤道仪旋转时贴图不滑动）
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

## 1. 埃菲尔双壳暗钢青浮箱与铁穹（Albedo [0.07, 0.13]，metallic 0.76, roughness 0.38）
static func dark_steel_blue_dome() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_steel_blue_dome",
		"F12_DarkSteelBlueDome",
		Color(0.088, 0.112, 0.132, 1.0),
		0.38,
		0.76,
		FastNoiseLite.TYPE_PERLIN,
		0.072,
		1201,
		0.28,
		3.0,
		Vector3(0.45, 0.45, 0.45),
		Color(0.80, 0.85, 0.90, 1.0),
		Color(0.98, 1.0, 1.0, 1.0),
		0.74,
		1.0
	)

## 2. 玄武岩可走地坪（L=42，Albedo [0.19, 0.27]）
static func basalt_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"basalt_floor",
		"F12_BasaltFloor",
		Color(0.225, 0.232, 0.242, 1.0),
		0.62,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.070,
		1213,
		0.28,
		3.2,
		Vector3(0.68, 0.68, 0.68),
		Color(0.82, 0.83, 0.86, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.78,
		1.0
	)

## 3. 加尼叶浅暖灰方石基座与拱券（L=64，Albedo [0.44, 0.56]）
static func garnier_limestone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"garnier_limestone",
		"F12_GarnierLimestone",
		Color(0.51, 0.49, 0.44, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.046,
		1217,
		0.34,
		3.8,
		Vector3(0.36, 0.46, 0.36),
		Color(0.86, 0.84, 0.80, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.82,
		1.0
	)

## 4. 浅白花岗岩浮槽压顶与 24mm 倒角跳边（L=78，Albedo [0.60, 0.72]）
static func pale_granite_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_granite_coping",
		"F12_PaleGraniteCoping",
		Color(0.66, 0.665, 0.655, 1.0),
		0.64,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.11,
		1223,
		0.26,
		2.8,
		Vector3(0.8, 0.8, 0.8),
		Color(0.88, 0.89, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.82,
		1.0
	)

## 5. 黄铜赤道仪、望远镜筒与手摇齿轮（10% 交互目标，Albedo [0.70, 0.78]，metallic 0.86, roughness 0.22）
static func brass_equatorial() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_equatorial",
		"F12_BrassEquatorial",
		Color(0.75, 0.65, 0.37, 1.0),
		0.22,
		0.86,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1229,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6a. 白瓷 8 方位环刻度（A0–A7 象限方位标牌）
static func porcelain_azimuth() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_azimuth",
		"F12_PorcelainAzimuth",
		Color(0.755, 0.750, 0.730, 1.0),
		0.20,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		1237,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 6b. 浮槽壁 2.4m 浮起线暗红珐琅标线
static func red_float_line() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"red_float_line",
		"F12_RedFloatLine",
		Color(0.56, 0.15, 0.13, 1.0),
		0.30,
		0.08,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.08,
		1249,
		0.12,
		1.4,
		Vector3(0.9, 0.9, 0.9),
		Color(0.86, 0.80, 0.80, 1.0),
		Color(1.0, 0.96, 0.94, 1.0),
		0.80,
		1.0
	)

## 7. 氯化镁盐水浮槽半透明深青蓝高反射液面（TRANSPARENCY_ALPHA, roughness 0.06，配合 cast_shadow=false）
static func brine_water() -> StandardMaterial3D:
	const KEY := &"brine_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F12_BrineWater"
	mat.albedo_color = Color(0.09, 0.22, 0.29, 0.66)
	mat.roughness = 0.06
	mat.metallic = 0.10
	mat.metallic_specular = 0.92
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	mat.albedo_texture = _make_noise_tex(
		&"f12_brine_alb", FastNoiseLite.TYPE_PERLIN, 0.070, 1259, false, 1.0,
		Color(0.76, 0.88, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.22
	mat.normal_texture = _make_noise_tex(
		&"f12_brine_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.082, 1277, true, 2.4
	)
	_cache[KEY] = mat
	return mat

## 8. 自然白色盐碱结晶与变体 C 湿咸白盐霜（Albedo [0.68, 0.78]）
static func salt_rime_crust() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"salt_rime_crust",
		"F12_SaltRimeCrust",
		Color(0.72, 0.73, 0.72, 1.0),
		0.50,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.15,
		1283,
		0.36,
		3.8,
		Vector3(1.1, 1.1, 1.1),
		Color(0.88, 0.90, 0.91, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.68,
		0.98
	)

## 9. 7300K 望远镜观测缝实体星月光柱微自发光（TRANSPARENCY_ALPHA，配合 cast_shadow=false）
static func starlight_beam_glow() -> StandardMaterial3D:
	const KEY := &"starlight_beam_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F12_StarlightBeamGlow"
	mat.albedo_color = Color(0.72, 0.84, 0.98, 0.18)
	mat.roughness = 0.15
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.70, 0.84, 1.0, 1.0)
	mat.emission_energy_multiplier = 1.4
	mat.uv1_triplanar = true
	mat.albedo_texture = _make_noise_tex(
		&"f12_starbeam_alb", FastNoiseLite.TYPE_PERLIN, 0.06, 1289, false, 1.0,
		Color(0.76, 0.84, 0.94, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	_cache[KEY] = mat
	return mat

## 10. 2350K 浮槽煤气灯自发光（浮槽环廊暖光壁灯罩）
static func gaslight_trough_glow() -> StandardMaterial3D:
	const KEY := &"gaslight_trough_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F12_GaslightTroughGlow"
	mat.albedo_color = Color(0.75, 0.56, 0.32, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.64, 0.28, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f12_gaslight_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1291, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 11. 变体 C 蒙镜厚帆布（遮蔽目镜与侧窗以阻断 06 玻璃倒影）
static func canvas_shroud() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"canvas_shroud",
		"F12_CanvasShroud",
		Color(0.42, 0.39, 0.33, 1.0),
		0.90,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.18,
		1297,
		0.30,
		3.2,
		Vector3(1.2, 1.2, 1.2),
		Color(0.84, 0.82, 0.78, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.86,
		1.0
	)
