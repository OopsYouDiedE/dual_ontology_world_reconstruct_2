@tool
class_name F33Materials
extends RefCounted
## F33 · 玛丽金街被埋地下旧街（S07-02，20×36×16m，Batch 05 首个结构）静态材质工厂。
## 严格遵循 F33 1900 视觉文法与线性 Albedo [0.06, 0.78] 规范：
## 全部材质均挂载程序化 NoiseTexture2D + FastNoiseLite 微纹理（色差、粗糙度起伏与法线凹凸）
## 并采用对象空间 Triplanar 映射，零黄漆、零占位、零纯色塑料。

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

	# 对象空间 Triplanar（保证活动支撑件与跨巷木梁位移时贴图不滑动）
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

## 1. 焦油黑木撑与腐朽支撑架（Albedo [0.06, 0.11]）
static func tar_black_timber_brace() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"tar_black_timber_brace",
		"F33_TarBlackTimberBrace",
		Color(0.088, 0.080, 0.072, 1.0),
		0.80,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.082,
		3301,
		0.36,
		3.8,
		Vector3(0.28, 0.55, 0.95),
		Color(0.76, 0.74, 0.72, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.70,
		1.0
	)

## 2. 阴湿深褐砂岩排屋旧墙与封顶拱基（Albedo [0.11, 0.18]）
static func damp_dark_sandstone_wall() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"damp_dark_sandstone_wall",
		"F33_DampDarkSandstoneWall",
		Color(0.156, 0.142, 0.128, 1.0),
		0.82,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.062,
		3313,
		0.44,
		4.6,
		Vector3(0.48, 0.58, 0.48),
		Color(0.78, 0.77, 0.75, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.66,
		1.0
	)

## 3. 磨损花岗岩鹅卵石陡巷路面（Albedo [0.22, 0.31]）
static func worn_granite_steep_cobble() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"worn_granite_steep_cobble",
		"F33_WornGraniteSteepCobble",
		Color(0.262, 0.266, 0.272, 1.0),
		0.64,
		0.02,
		FastNoiseLite.TYPE_CELLULAR,
		0.125,
		3329,
		0.38,
		4.0,
		Vector3(0.90, 0.90, 0.90),
		Color(0.80, 0.82, 0.84, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.66,
		0.98
	)

## 4. 磨白砂岩窗台、石阶缘与腰线栈道（Albedo [0.54, 0.66]，ΔL>=48 对暗墙）
static func pale_sandstone_windowsill() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_sandstone_windowsill",
		"F33_PaleSandstoneWindowsill",
		Color(0.618, 0.606, 0.580, 1.0),
		0.58,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.095,
		3343,
		0.26,
		2.8,
		Vector3(0.75, 0.75, 0.75),
		Color(0.88, 0.87, 0.84, 1.0),
		Color(1.0, 0.99, 0.96, 1.0),
		0.78,
		1.0
	)

## 5. 黄铜壁灯阀与门环（Albedo [0.66, 0.78]，metallic=0.78）
static func brass_wall_lamp_valve() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_wall_lamp_valve",
		"F33_BrassWallLampValve",
		Color(0.75, 0.64, 0.36, 1.0),
		0.26,
		0.78,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		3359,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 白瓷旧门牌与洪水刻度（Albedo [0.66, 0.78]）
static func white_porcelain_house_number() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"white_porcelain_house_number",
		"F33_WhitePorcelainHouseNumber",
		Color(0.75, 0.742, 0.722, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		3371,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.92, 0.90, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 7. 拱顶明敷赭石色包箍蒸汽管直指 F37（Albedo [0.36, 0.48]，哑光矿物赭石非黄漆）
static func ochre_steam_pipe() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"ochre_steam_pipe",
		"F33_OchreSteamPipe",
		Color(0.455, 0.345, 0.220, 1.0),
		0.48,
		0.34,
		FastNoiseLite.TYPE_PERLIN,
		0.095,
		3389,
		0.22,
		2.5,
		Vector3(0.80, 0.80, 0.80),
		Color(0.82, 0.78, 0.74, 1.0),
		Color(1.0, 0.96, 0.90, 1.0),
		0.74,
		1.0
	)

## 8. 旧屋橡木楼板与跨巷木梁（Albedo [0.18, 0.28]）
static func aged_oak_tenement_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"aged_oak_tenement_floor",
		"F33_AgedOakTenementFloor",
		Color(0.248, 0.205, 0.160, 1.0),
		0.72,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		3407,
		0.30,
		3.2,
		Vector3(0.26, 0.50, 0.95),
		Color(0.78, 0.75, 0.70, 1.0),
		Color(1.0, 0.95, 0.89, 1.0),
		0.70,
		1.0
	)

## 9. 深暗地下渗水（低粗糙度镜面感，配合节点 cast_shadow=false）
static func dark_seepage_water() -> StandardMaterial3D:
	const KEY := &"dark_seepage_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F33_DarkSeepageWater"
	mat.albedo_color = Color(0.064, 0.082, 0.090, 0.72)
	mat.roughness = 0.09
	mat.metallic = 0.14
	mat.metallic_specular = 0.88
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.albedo_texture = _make_noise_tex(
		&"f33_seepage_alb", FastNoiseLite.TYPE_PERLIN, 0.070, 3413, false, 1.0,
		Color(0.75, 0.84, 0.88, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f33_seepage_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.095, 3433, false, 1.0,
		Color(0.70, 0.70, 0.70, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.22
	mat.normal_texture = _make_noise_tex(
		&"f33_seepage_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 3449, true, 2.4
	)
	_cache[KEY] = mat
	return mat

## 10. 2300K 石墙煤气壁灯暖光玻璃（半透明温和自发光）
static func warm_gas_sconce_glass() -> StandardMaterial3D:
	const KEY := &"warm_gas_sconce_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F33_WarmGasSconceGlass"
	mat.albedo_color = Color(0.75, 0.54, 0.30, 0.88)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.25, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.albedo_texture = _make_noise_tex(
		&"f33_sconce_alb", FastNoiseLite.TYPE_PERLIN, 0.10, 3457, false, 1.0,
		Color(0.88, 0.84, 0.78, 1.0), Color(1.0, 0.98, 0.94, 1.0)
	)
	mat.roughness_texture = _make_noise_tex(
		&"f33_sconce_rgh", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 3461, false, 1.0,
		Color(0.80, 0.80, 0.80, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f33_sconce_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 3467, true, 1.6
	)
	_cache[KEY] = mat
	return mat
