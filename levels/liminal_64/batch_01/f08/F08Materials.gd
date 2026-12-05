@tool
class_name F08Materials
extends RefCounted
## F08 · 十字玻璃拱廊街（S02-02，含热胀天窗与钢梁网，40×40×20m）静态材质工厂。
## 严格遵循 F08 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证八角转盘、伸缩天桥、气动百叶与卷帘闸运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证八角转盘、伸缩天桥与卷帘闸运动时贴图不滑动）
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

## 1. 暗古铜与胡桃木（橱窗框、旋转门框、立柱饰件，Albedo [0.07, 0.13]）
static func dark_bronze_walnut() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_bronze_walnut",
		"F08_DarkBronzeWalnut",
		Color(0.115, 0.092, 0.076, 1.0),
		0.44,
		0.32,
		FastNoiseLite.TYPE_PERLIN,
		0.078,
		809,
		0.24,
		2.6,
		Vector3(0.32, 0.90, 0.32),
		Color(0.80, 0.76, 0.72, 1.0),
		Color(1.0, 0.95, 0.90, 1.0),
		0.74,
		1.0
	)

## 2. 深褐灰水磨石（十字主步行街可走地面主材 L=36，Albedo [0.15, 0.22]）
static func dark_terrazzo() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"dark_terrazzo",
		"F08_DarkTerrazzo",
		Color(0.195, 0.185, 0.175, 1.0),
		0.48,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.15,
		811,
		0.20,
		2.4,
		Vector3(1.05, 1.05, 1.05),
		Color(0.82, 0.81, 0.80, 1.0),
		Color(1.0, 0.98, 0.96, 1.0),
		0.78,
		1.0
	)

## 3. 暖米灰石灰岩（四角 16×16m 砖石楼体与凯旋门双柱墩 L=60，Albedo [0.40, 0.52]）
static func warm_limestone() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"warm_limestone",
		"F08_WarmLimestone",
		Color(0.49, 0.46, 0.41, 1.0),
		0.78,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.048,
		821,
		0.34,
		3.6,
		Vector3(0.38, 0.48, 0.38),
		Color(0.86, 0.84, 0.80, 1.0),
		Color(1.0, 0.98, 0.94, 1.0),
		0.82,
		1.0
	)

## 4. 卡拉拉大理石压顶（可跳边沿 22mm 压顶与黑白拼花白砖 L=78，Albedo [0.60, 0.72]）
static func carrara_marble() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"carrara_marble",
		"F08_CarraraMarble",
		Color(0.68, 0.675, 0.66, 1.0),
		0.26,
		0.0,
		FastNoiseLite.TYPE_PERLIN,
		0.045,
		827,
		0.14,
		1.6,
		Vector3(0.45, 0.45, 0.45),
		Color(0.86, 0.87, 0.89, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜摇柄与罗盘金属（中央八角黄铜地标与交互摇柄，Albedo [0.70, 0.78]，metallic 0.82, roughness 0.26）
static func brass_porcelain() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_porcelain",
		"F08_BrassPorcelain",
		Color(0.76, 0.65, 0.37, 1.0),
		0.26,
		0.82,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		829,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 白瓷门牌与釉面砖（店面门牌与内廊釉面砖，Albedo [0.72, 0.78]，roughness 0.22）
static func porcelain_sign() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"porcelain_sign",
		"F08_PorcelainSign",
		Color(0.755, 0.748, 0.725, 1.0),
		0.22,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		839,
		0.08,
		1.1,
		Vector3(1.0, 1.0, 1.0),
		Color(0.93, 0.93, 0.91, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.86,
		1.0
	)

## 7. 铆接铸铁钢拱、钢梁网、二层挑廊与卷帘闸（Albedo [0.10, 0.16]，metallic 0.72, roughness 0.42）
static func riveted_iron() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"riveted_iron",
		"F08_RivetedIron",
		Color(0.122, 0.132, 0.145, 1.0),
		0.42,
		0.72,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		853,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.82, 0.84, 0.88, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 8. 透明拱顶与橱窗玻璃（TRANSPARENCY_ALPHA, alpha 0.26, roughness 0.08, 浅青灰，配合 cast_shadow=false）
static func arcade_glass() -> StandardMaterial3D:
	const KEY := &"arcade_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F08_ArcadeGlass"
	mat.albedo_color = Color(0.72, 0.80, 0.84, 0.26)
	mat.roughness = 0.08
	mat.metallic = 0.08
	mat.metallic_specular = 0.92
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f08_arcade_glass_nrm", FastNoiseLite.TYPE_PERLIN, 0.10, 857, true, 1.4
	)
	_cache[KEY] = mat
	return mat

## 9. 琥珀棱镜导轨与交互提示自发光材质（穹顶肋骨 4 组琥珀棱镜导轨，支持启停态）
static func amber_prism_glow(active: bool = true) -> StandardMaterial3D:
	var key := &"amber_prism_glow_on" if active else &"amber_prism_glow_off"
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F08_AmberPrismGlow_On" if active else "F08_AmberPrismGlow_Off"
	mat.albedo_color = Color(0.76, 0.48, 0.18, 0.90) if active else Color(0.36, 0.24, 0.12, 0.86)
	mat.roughness = 0.18 if active else 0.34
	mat.metallic = 0.12
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = active
	if active:
		mat.emission = Color(0.98, 0.60, 0.22, 1.0)
		mat.emission_energy_multiplier = 2.2
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = _make_noise_tex(
		&"f08_amber_prism_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 863, true, 1.8
	)
	_cache[key] = mat
	return mat

## 10. 2650K 煤气灯暖乳白玻璃球自发光材质（橱窗与中庭悬垂吊灯）
static func gaslight_globe() -> StandardMaterial3D:
	const KEY := &"gaslight_globe"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F08_GaslightGlobe"
	mat.albedo_color = Color(0.77, 0.66, 0.46, 0.90)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.76, 0.44, 1.0)
	mat.emission_energy_multiplier = 2.1
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.12
	mat.normal_texture = _make_noise_tex(
		&"f08_gaslight_globe_nrm", FastNoiseLite.TYPE_PERLIN, 0.12, 877, true, 1.6
	)
	_cache[KEY] = mat
	return mat

## 11. 深绿青暗渠水面材质（玻璃地板下暗渠通路水面，半透明微粗糙，配合 cast_shadow=false）
static func canal_water() -> StandardMaterial3D:
	const KEY := &"canal_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F08_CanalWater"
	mat.albedo_color = Color(0.08, 0.22, 0.23, 0.64)
	mat.roughness = 0.14
	mat.metallic = 0.08
	mat.metallic_specular = 0.80
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.38, 0.38, 0.38)
	mat.albedo_texture = _make_noise_tex(
		&"f08_canal_water_alb", FastNoiseLite.TYPE_PERLIN, 0.072, 881, false, 1.0,
		Color(0.76, 0.88, 0.88, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f08_canal_water_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.082, 883, true, 2.6
	)
	_cache[KEY] = mat
	return mat

## 12. 起雾变暗玻璃材质（用于变体 C 规则异变支廊橱窗与店门，半透明磨砂冷暗）
static func fogged_glass() -> StandardMaterial3D:
	const KEY := &"fogged_glass"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F08_FoggedGlass"
	mat.albedo_color = Color(0.24, 0.28, 0.31, 0.62)
	mat.roughness = 0.56
	mat.metallic = 0.04
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	mat.albedo_texture = _make_noise_tex(
		&"f08_fogged_glass_alb", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.09, 887, false, 1.0,
		Color(0.74, 0.78, 0.82, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.22
	mat.normal_texture = _make_noise_tex(
		&"f08_fogged_glass_nrm", FastNoiseLite.TYPE_PERLIN, 0.14, 907, true, 2.2
	)
	_cache[KEY] = mat
	return mat
