@tool
class_name F21Materials
extends RefCounted
## F21 · 重型铸造厂与三轴桥式行车厅（S06-05，24×48×20m）静态材质工厂。
## 严格遵循 F21 第 7 节无黄漆视觉文法与 1900 线性 Albedo [0.06, 0.78] 规范：
## 全部材质均带程序化 NoiseTexture2D + FastNoiseLite 微纹理与对象空间 Triplanar 映射
##（保证三轴正交行车大车/小车/吊笼与铁水包运动时贴图不滑动），严禁黄漆与荧光色。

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

	# 对象空间 Triplanar（保证三轴桥式行车与铁水包运动时贴图不滑动）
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

## 1. 烟熏钢屋架与行车大梁（Albedo [0.06, 0.10]，metallic 0.76, roughness 0.46）
static func soot_steel_truss() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"soot_steel_truss",
		"F21_SootSteelTruss",
		Color(0.082, 0.088, 0.098, 1.0),
		0.46,
		0.76,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.088,
		2111,
		0.32,
		3.4,
		Vector3(0.6, 0.6, 0.6),
		Color(0.80, 0.82, 0.86, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.74,
		1.0
	)

## 2. 煤烟暗耐火红砖外墙（Albedo [0.11, 0.18]，roughness 0.84）
static func sooty_fire_brick() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"sooty_fire_brick",
		"F21_SootyFireBrick",
		Color(0.175, 0.125, 0.112, 1.0),
		0.84,
		0.0,
		FastNoiseLite.TYPE_CELLULAR,
		0.056,
		2113,
		0.44,
		4.6,
		Vector3(0.46, 0.58, 0.46),
		Color(0.78, 0.74, 0.72, 1.0),
		Color(1.0, 0.96, 0.92, 1.0),
		0.82,
		1.0
	)

## 3. 型砂夯土与素水泥车间地坪（Albedo [0.24, 0.34]，roughness 0.88）
static func molding_sand_floor() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"molding_sand_floor",
		"F21_MoldingSandFloor",
		Color(0.285, 0.275, 0.258, 1.0),
		0.88,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.15,
		2129,
		0.34,
		3.6,
		Vector3(0.95, 0.95, 0.95),
		Color(0.82, 0.81, 0.79, 1.0),
		Color(1.0, 0.98, 0.95, 1.0),
		0.84,
		1.0
	)

## 4. 混凝土坑沿与亮钢轨沿（跳边 L=74，28mm 倒角，Albedo [0.54, 0.66]，metallic 0.35, roughness 0.36）
static func pale_pit_curb_and_rail() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"pale_pit_curb_and_rail",
		"F21_PalePitCurbAndRail",
		Color(0.60, 0.61, 0.63, 1.0),
		0.36,
		0.35,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2131,
		0.20,
		2.2,
		Vector3(0.85, 0.85, 0.85),
		Color(0.88, 0.89, 0.91, 1.0),
		Color(1.0, 1.0, 0.99, 1.0),
		0.76,
		1.0
	)

## 5. 黄铜操纵柄与白瓷吨位牌（交互 L=86，Albedo [0.66, 0.78]，metallic 0.78, roughness 0.25）
static func brass_lever_and_tonnage_plate() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"brass_lever_and_tonnage_plate",
		"F21_BrassLeverAndTonnagePlate",
		Color(0.74, 0.64, 0.36, 1.0),
		0.25,
		0.78,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2137,
		0.14,
		1.8,
		Vector3(0.95, 0.95, 0.95),
		Color(0.88, 0.84, 0.76, 1.0),
		Color(1.0, 0.98, 0.92, 1.0),
		0.74,
		1.0
	)

## 6. 2200K 铁水包与熔炉口高温自发光（暖橘红，不超曝，含熔渣脉动微纹）
static func molten_ladle_glow() -> StandardMaterial3D:
	const KEY := &"molten_ladle_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F21_MoltenLadleGlow"
	mat.albedo_color = Color(0.76, 0.34, 0.12, 1.0)
	mat.roughness = 0.28
	mat.metallic = 0.10
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.12, 1.0)
	mat.emission_energy_multiplier = 2.4
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	mat.albedo_texture = _make_noise_tex(
		&"f21_molten_alb", FastNoiseLite.TYPE_PERLIN, 0.08, 2141, false, 1.0,
		Color(0.58, 0.42, 0.34, 1.0), Color(1.0, 0.96, 0.88, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.20
	mat.normal_texture = _make_noise_tex(
		&"f21_molten_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.09, 2143, true, 2.2
	)
	_cache[KEY] = mat
	return mat

## 7. 行车驾驶室与高拱钢窗工业玻璃（微透明反光，roughness 0.14，配合 cast_shadow=false）
static func cab_glass_pane() -> StandardMaterial3D:
	const KEY := &"cab_glass_pane"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F21_CabGlassPane"
	mat.albedo_color = Color(0.68, 0.76, 0.80, 0.32)
	mat.roughness = 0.14
	mat.metallic = 0.10
	mat.metallic_specular = 0.90
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mat.normal_enabled = true
	mat.normal_scale = 0.10
	mat.normal_texture = _make_noise_tex(
		&"f21_cab_glass_nrm", FastNoiseLite.TYPE_PERLIN, 0.10, 2153, true, 1.4
	)
	_cache[KEY] = mat
	return mat

## 8. 变体 C 石墨机油涂黑防倒影玻璃（Albedo [0.06, 0.08]，roughness 0.45）
static func graphite_smeared_glass() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"graphite_smeared_glass",
		"F21_GraphiteSmearedGlass",
		Color(0.072, 0.074, 0.078, 1.0),
		0.45,
		0.22,
		FastNoiseLite.TYPE_PERLIN,
		0.11,
		2161,
		0.22,
		2.4,
		Vector3(0.75, 0.75, 0.75),
		Color(0.76, 0.78, 0.80, 1.0),
		Color(1.0, 0.99, 0.98, 1.0),
		0.55,
		0.98
	)

## 9. 浅白石英砂撒漏带与 4m 网格白线（无黄漆 1900 路标）
static func quartz_sand_wayfinding() -> StandardMaterial3D:
	return _make_textured_pbr(
		&"quartz_sand_wayfinding",
		"F21_QuartzSandWayfinding",
		Color(0.66, 0.65, 0.62, 1.0),
		0.86,
		0.0,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.16,
		2179,
		0.28,
		3.0,
		Vector3(1.1, 1.1, 1.1),
		Color(0.86, 0.85, 0.83, 1.0),
		Color(1.0, 0.99, 0.97, 1.0),
		0.84,
		1.0
	)

## 10. 变体 C 焦炉煤气青焰自发光（冷青蓝，P-04 青焰震爆危险态）
static func blue_flame_hazard_glow() -> StandardMaterial3D:
	const KEY := &"blue_flame_hazard_glow"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F21_BlueFlameHazardGlow"
	mat.albedo_color = Color(0.22, 0.60, 0.72, 0.82)
	mat.roughness = 0.20
	mat.metallic = 0.05
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.26, 0.80, 0.96, 1.0)
	mat.emission_energy_multiplier = 2.3
	mat.uv1_triplanar = true
	mat.normal_enabled = true
	mat.normal_scale = 0.16
	mat.normal_texture = _make_noise_tex(
		&"f21_blue_flame_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 2203, true, 1.8
	)
	_cache[KEY] = mat
	return mat

## 11. 淬火池暗水面（半透明深青黑淬火池水面，配合 cast_shadow=false）
static func quench_pool_water() -> StandardMaterial3D:
	const KEY := &"quench_pool_water"
	if _cache.has(KEY):
		return _cache[KEY] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = "F21_QuenchPoolWater"
	mat.albedo_color = Color(0.08, 0.16, 0.20, 0.68)
	mat.roughness = 0.12
	mat.metallic = 0.10
	mat.metallic_specular = 0.82
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	mat.albedo_texture = _make_noise_tex(
		&"f21_quench_alb", FastNoiseLite.TYPE_PERLIN, 0.075, 2207, false, 1.0,
		Color(0.76, 0.86, 0.90, 1.0), Color(1.0, 1.0, 1.0, 1.0)
	)
	mat.normal_enabled = true
	mat.normal_scale = 0.24
	mat.normal_texture = _make_noise_tex(
		&"f21_quench_nrm", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 2213, true, 2.6
	)
	_cache[KEY] = mat
	return mat
