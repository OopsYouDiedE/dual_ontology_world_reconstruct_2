@tool
class_name F11Materials
extends RefCounted
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂”（S05-04，24×32×24m）静态材质工厂。
## 严格遵循 F11 第 7 节维多利亚铸铁涂装明度与线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证 4 组 12m 蒸汽摇臂、连杆与飞轮运动时贴图不滑动），严禁黄漆。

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

	# 对象空间 Triplanar（保证摇臂、连杆与飞轮运动时贴图不滑动）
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

## 1. 克罗斯内斯墨绿涂漆铸铁柱廊与涡卷花饰（Albedo [0.08, 0.15]，metallic 0.68, roughness 0.38）
static func victorian_green_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"victorian_green_iron",
		"F11_VictorianGreenIron",
		Color(0.085, 0.148, 0.118, 1.0),
		0.38,
		0.68,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.085,
		1103,
		0.28,
		3.0,
		Vector3(0.65, 0.65, 0.65),
		Color(0.80, 0.86, 0.82, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 赭红涂漆铸铁摇臂、飞轮与拱肋（Albedo [0.12, 0.18]，metallic 0.65, roughness 0.40）
static func ochre_red_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"ochre_red_iron",
		"F11_OchreRedIron",
		Color(0.180, 0.105, 0.095, 1.0),
		0.40,
		0.65,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.085,
		1109,
		0.28,
		3.0,
		Vector3(0.60, 0.60, 0.60),
		Color(0.82, 0.78, 0.76, 1.0),
		Color(1.0, 0.96, 0.94, 1.0),
		0.74,
		1.0
	)

## 3. 0.8m 维多利亚红砖外墙（Albedo [0.24, 0.34]）
static func red_brick_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"red_brick_wall",
		"F11_RedBrickWall",
		Color(0.32, 0.21, 0.17, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		1117,
		0.42,
		4.5,
		Vector3(0.46, 0.60, 0.46),
		Color(0.82, 0.76, 0.73, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.84,
		1.0
	)

## 4. 暗灰砖泵井与冷凝涵洞（E-1 湿井砌体，Albedo [0.12, 0.19]）
static func dark_brick_well() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_brick_well",
		"F11_DarkBrickWell",
		Color(0.145, 0.152, 0.158, 1.0),
		0.72,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.062,
		1123,
		0.40,
		4.2,
		Vector3(0.50, 0.62, 0.50),
		Color(0.78, 0.80, 0.83, 1.0),
		Color(0.98, 1.0, 1.0, 1.0),
		0.68,
		1.0
	)

## 5. 浅灰水磨石与亮铁格栅可走地面（L=48，Albedo [0.26, 0.36]）
static func terrazzo_grating_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"terrazzo_grating_floor",
		"F11_TerrazzoGratingFloor",
		Color(0.30, 0.31, 0.32, 1.0),
		0.54,
		0.35,
		FastNoiseLite.TYPE_CELLULAR,
		0.12,
		1129,
		0.30,
		3.4,
		Vector3(0.95, 0.95, 0.95),
		Color(0.84, 0.85, 0.87, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.76,
		1.0
	)

## 6. 切削亮钢收边、24mm 倒角跳边与连杆（L=76，Albedo [0.56, 0.68]，metallic 0.84, roughness 0.24）
static func machined_bright_steel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"machined_bright_steel",
		"F11_MachinedBrightSteel",
		Color(0.61, 0.63, 0.66, 1.0),
		0.24,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.14,
		1151,
		0.14,
		1.8,
		Vector3(1.25, 0.3, 1.25),
		Color(0.89, 0.91, 0.94, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		0.76,
		1.0
	)

## 7. 黄铜蒸汽阀轮（10% 交互目标，Albedo [0.66, 0.78]，metallic 0.86, roughness 0.22）
static func brass_valve_enamel() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_valve_enamel",
		"F11_BrassValveEnamel",
		Color(0.75, 0.64, 0.36, 1.0),
		0.22,
		0.86,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1153,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 8. 白瓷气压表与巨幅搪瓷水位尺（Albedo [0.72, 0.78]）
static func enamel_gauge() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"enamel_gauge",
		"F11_EnamelGauge",
		Color(0.755, 0.750, 0.730, 1.0),
		0.20,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		1163,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 9a. 红铜蒸汽明管（直连 F10/F01 气压总线）
static func copper_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"copper_pipe",
		"F11_CopperPipe",
		Color(0.46, 0.24, 0.17, 1.0),
		0.28,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1171,
		0.16,
		1.9,
		Vector3(0.9, 0.35, 0.9),
		Color(0.86, 0.80, 0.76, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.74,
		1.0
	)

## 9b. 青铜水头明管（直连 F04/F12/F15 水力总线）
static func bronze_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"bronze_pipe",
		"F11_BronzePipe",
		Color(0.36, 0.31, 0.20, 1.0),
		0.34,
		0.80,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		1181,
		0.18,
		2.0,
		Vector3(0.9, 0.35, 0.9),
		Color(0.84, 0.82, 0.76, 1.0),
		Color(1.0, 0.97, 0.92, 1.0),
		0.74,
		1.0
	)

## 兼容别名
static func copper_bronze_pipe() -> StandardMaterial3D:
	return copper_pipe()

## 10. 泵井蓄水半透明水面（配合节点 cast_shadow=false 使用）
static func pump_well_water() -> StandardMaterial3D:
	const KEY := &"pump_well_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F11_PumpWellWater"
	mat.albedo_color = Color(0.10, 0.20, 0.24, 0.64)
	mat.roughness = 0.10
	mat.metallic = 0.08
	mat.metallic_specular = 0.82
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.38, 0.38, 0.38)
	mat.albedo_texture = _make_noise_tex(
		&"f11_water_alb", FastNoiseLite.TYPE_PERLIN, 0.072, 1187, false, 1.0,
		Color(0.76, 0.88, 0.92, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f11_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.082, 1193, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 11. 2400K 煤气壁灯自发光（铸铁连拱壁灯暖玻璃罩）
static func gaslight_warm_glow() -> StandardMaterial3D:
	const KEY := &"gaslight_warm_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F11_GaslightWarmGlow"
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
		&"f11_gaslight_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 1201, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 12. 变体 C 青焰震爆残光（P-04 排污暗涵青焰震爆灼痕辉光）
static func cyan_flame_glow() -> StandardMaterial3D:
	const KEY := &"cyan_flame_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F11_CyanFlameGlow"
	mat.albedo_color = Color(0.24, 0.62, 0.70, 0.82)
	mat.roughness = 0.20
	mat.metallic = 0.05
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.28, 0.82, 0.94, 1.0)
	mat.emission_energy_multiplier = 2.3
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f11_cyan_flame_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 1213, true, 1.8
	)
	_cache[KEY] = mat
	return mat
