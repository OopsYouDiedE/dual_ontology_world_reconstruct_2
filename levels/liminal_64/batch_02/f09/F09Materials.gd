@tool
class_name F09Materials
extends RefCounted
## F09 · 穹顶同心环阅览厅（S03-02，吸收 S04-05 声学回音廊，36×36×24m）静态材质工厂。
## 严格遵循 F09 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证径向伸缩天桥、分光镜环与滑移书梯运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证径向伸缩天桥、分光镜环与滑移书梯运动时贴图不滑动）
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

## 1. 胡桃木书架与高背阅览隔断（Albedo [0.07, 0.13]）
static func walnut_bookshelf() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"walnut_bookshelf",
		"F09_WalnutBookshelf",
		Color(0.118, 0.088, 0.068, 1.0),
		0.48,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.076,
		907,
		0.24,
		2.6,
		Vector3(0.28, 0.92, 0.28),
		Color(0.80, 0.75, 0.70, 1.0),
		Color(1.0, 0.95, 0.89, 1.0),
		0.76,
		1.0
	)

## 2. 20 根铸铁放射肋、镂空书廊与铁梯（Albedo [0.08, 0.14]，metallic 0.75, roughness 0.40）
static func black_cast_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"black_cast_iron",
		"F09_BlackCastIron",
		Color(0.098, 0.106, 0.118, 1.0),
		0.40,
		0.75,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		911,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 3. 墨绿阅览桌皮与绿罩台灯罩（Albedo [0.10, 0.18]）
static func emerald_desk_leather() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"emerald_desk_leather",
		"F09_EmeraldDeskLeather",
		Color(0.095, 0.168, 0.128, 1.0),
		0.46,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.14,
		919,
		0.22,
		2.4,
		Vector3(0.95, 0.95, 0.95),
		Color(0.82, 0.88, 0.84, 1.0),
		Color(1.0, 1.0, 0.98, 1.0),
		0.76,
		1.0
	)

## 4. 软木静噪地板（L=48 可走地面主材，Albedo [0.26, 0.36]）
static func cork_quiet_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"cork_quiet_floor",
		"F09_CorkQuietFloor",
		Color(0.32, 0.28, 0.22, 1.0),
		0.74,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.16,
		929,
		0.26,
		2.8,
		Vector3(1.1, 1.1, 1.1),
		Color(0.84, 0.81, 0.76, 1.0),
		Color(1.0, 0.97, 0.92, 1.0),
		0.80,
		1.0
	)

## 5. E3(+12m) 抛光方石声学回音廊与外圈砖石鼓筒（Albedo [0.42, 0.54]）
static func polished_whisper_stone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"polished_whisper_stone",
		"F09_PolishedWhisperStone",
		Color(0.48, 0.46, 0.42, 1.0),
		0.36,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.048,
		937,
		0.26,
		3.0,
		Vector3(0.40, 0.50, 0.40),
		Color(0.86, 0.85, 0.82, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.76,
		1.0
	)

## 6. 浅灰大理石压顶与 20mm 倒角跳边（L=76，Albedo [0.56, 0.68]）
static func pale_marble_coping() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_marble_coping",
		"F09_PaleMarbleCoping",
		Color(0.62, 0.63, 0.64, 1.0),
		0.32,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.052,
		941,
		0.16,
		1.8,
		Vector3(0.55, 0.55, 0.55),
		Color(0.86, 0.88, 0.90, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.78,
		1.0
	)

## 7. 黄铜传书筒、地面标尺轨与共振腔（Albedo [0.66, 0.78]，metallic 0.84, roughness 0.25）
static func brass_pneumatic() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_pneumatic",
		"F09_BrassPneumatic",
		Color(0.75, 0.64, 0.36, 1.0),
		0.25,
		0.84,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		947,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 8. 白瓷索书号牌（Albedo [0.72, 0.78]）
static func porcelain_label() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_label",
		"F09_PorcelainLabel",
		Color(0.755, 0.748, 0.725, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		953,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 9. 穹顶采光眼玻璃（TRANSPARENCY_ALPHA, alpha 0.24，配合节点 cast_shadow=false 使用）
static func oculus_glass() -> StandardMaterial3D:
	const KEY := &"oculus_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F09_OculusGlass"
	mat.albedo_color = Color(0.74, 0.82, 0.88, 0.24)
	mat.roughness = 0.08
	mat.metallic = 0.08
	mat.metallic_specular = 0.92
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f09_oculus_glass_nrm", FastNoiseLite.TYPE_PERLIN, 0.10, 967, true, 1.4
	)
	_cache[KEY] = mat
	return mat

## 10. 2450K 绿罩煤气台灯自发光（银行家绿玻璃罩透出温和暖绿光）
static func green_lamp_glow() -> StandardMaterial3D:
	const KEY := &"green_lamp_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F09_GreenLampGlow"
	mat.albedo_color = Color(0.18, 0.42, 0.26, 0.92)
	mat.roughness = 0.20
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.56, 0.82, 0.44, 1.0)
	mat.emission_energy_multiplier = 1.8
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f09_green_lamp_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 971, true, 1.5
	)
	_cache[KEY] = mat
	return mat

## 11. 天花板琥珀导光管与分光镜环材质（支持 OpticPulse 激活/休眠双态）
static func amber_lightguide(active: bool = true) -> StandardMaterial3D:
	var key := &"amber_lightguide_on" if active else &"amber_lightguide_off"
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F09_AmberLightguide_On" if active else "F09_AmberLightguide_Off"
	mat.albedo_color = Color(0.76, 0.50, 0.20, 0.90) if active else Color(0.34, 0.24, 0.14, 0.86)
	mat.roughness = 0.18 if active else 0.34
	mat.metallic = 0.14
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = active
	if active:
		mat.emission = Color(0.98, 0.62, 0.24, 1.0)
		mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f09_amber_guide_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 977, true, 1.8
	)
	_cache[key] = mat
	return mat

## 12. 深红/藏青/赭棕皮装精装书脊材质（MultiMesh 藏书排架合批专用）
static func book_spine_batch() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"book_spine_batch",
		"F09_BookSpineBatch",
		Color(0.26, 0.14, 0.12, 1.0),
		0.62,
		0.05,
		FastNoiseLite.TYPE_CELLULAR,
		0.14,
		983,
		0.34,
		3.8,
		Vector3(1.6, 0.35, 1.6),
		Color(0.58, 0.64, 0.84, 1.0),
		Color(1.0, 0.86, 0.72, 1.0),
		0.72,
		1.0
	)
