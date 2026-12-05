@tool
class_name F31LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F31 · 多层交错地下圣堂与重力井 (S04-07, X:[0..24], Y:[-16..+8], Z:[0..24]) — 第 07/10 模块：光影色温与井筒垂向雾效复合体。
## 严守 Forward+ 预算：投影主光严格 == 2 盏（重力井中轴垂直 7000K 冷天光 48m/30deg + 祭坛/中层重点 15m），
## 无阴影石龛煤气烛灯 5 盏（2200K, omni_range=5.5），井筒垂向光雾 Box FogVolume (11×26×11m, #889db8, density=0.15)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 暗冷地下石窟 WorldEnvironment。

const COLOR_WELL_SKY_7000K := Color(0.78, 0.87, 1.0)
const COLOR_CANDLE_2200K := Color(1.0, 0.70, 0.40)
const COLOR_FOG_WELL := Color("#889db8")
const COLOR_COLD_SHADOW := Color("#1a263e")

const WELL_CENTER_XZ := Vector2(12.0, 12.0)

@export_enum("A_CanonicalGravitySanctum", "B_OpticWaterStepV3", "C_FrozenPressureLockV1") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "assembly"

func rebuild() -> void:
	_clear_children()
	_build_key_spot_lights()
	_build_niche_candle_lamps()
	_build_well_vertical_fog_volume()
	_build_reflection_probes()
	_build_local_world_environment()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var well_energy: float = 3.4
	var altar_energy: float = 3.0
	var well_color: Color = COLOR_WELL_SKY_7000K

	match variant_mode:
		1: # B_OpticWaterStepV3: 光学水阶梯折射增强，中轴冷天光更通透
			well_energy = 4.0
			altar_energy = 3.3
			well_color = Color(0.80, 0.90, 1.0)
		2: # C_FrozenPressureLockV1: 冰压锁死浓井雾，主光压暗偏冷
			well_energy = 2.8
			altar_energy = 2.4
			well_color = Color(0.70, 0.82, 0.98)

	# 投影主光 1/2：重力井中轴垂直冷天光 SpotLight3D (7000K, 位于 (12, 7.6, 12) 垂直向下, energy=3.4, range=48m, angle=30deg, shadow=true)
	var well_key := SpotLight3D.new()
	well_key.name = "GravityWellAxisKey"
	well_key.position = Vector3(WELL_CENTER_XZ.x, 7.6, WELL_CENTER_XZ.y)
	well_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	well_key.light_color = well_color
	well_key.light_energy = well_energy
	well_key.spot_range = 48.0
	well_key.spot_angle = 30.0
	well_key.spot_attenuation = 0.85
	well_key.shadow_enabled = true
	well_key.shadow_bias = 0.06
	well_key.shadow_blur = 1.25
	key_group.add_child(well_key)

	# 投影主光 2/2：祭坛/中层重点 SpotLight3D (range=15m, shadow_enabled=true)
	var altar_key := SpotLight3D.new()
	altar_key.name = "SanctumAltarAccentKey"
	altar_key.position = Vector3(WELL_CENTER_XZ.x, -0.5, 6.0)
	altar_key.rotation_degrees = Vector3(-52.0, 180.0, 0.0)
	altar_key.light_color = COLOR_CANDLE_2200K
	altar_key.light_energy = altar_energy
	altar_key.spot_range = 15.0
	altar_key.spot_angle = 52.0
	altar_key.spot_attenuation = 0.92
	altar_key.shadow_enabled = true
	altar_key.shadow_bias = 0.06
	altar_key.shadow_blur = 1.15
	key_group.add_child(altar_key)

func _build_niche_candle_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "StoneNicheCandleLamps"
	add_child(fill_group)

	var candle_energy: float = 1.5
	match variant_mode:
		1:
			candle_energy = 1.65
		2:
			candle_energy = 1.25

	# 5 盏无阴影石龛煤气烛灯 OmniLight3D (2200K 暖烛光, omni_range=5.5, shadow_enabled=false, 沿不同楼层错开分布)
	var specs: Array[Dictionary] = [
		{"name": "NicheCandle_TierEm4_N", "pos": Vector3(12.0, -14.0, 4.5)},
		{"name": "NicheCandle_TierEm3_E", "pos": Vector3(19.5, -10.0, 12.0)},
		{"name": "NicheCandle_TierEm2_S", "pos": Vector3(12.0, -6.0, 19.5)},
		{"name": "NicheCandle_TierEm1_W", "pos": Vector3(4.5, -2.0, 12.0)},
		{"name": "NicheCandle_TierE0_NE", "pos": Vector3(18.5, 2.4, 5.5)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_CANDLE_2200K
		omni.light_energy = candle_energy
		omni.omni_range = 5.5
		omni.omni_attenuation = 1.12
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_well_vertical_fog_volume() -> void:
	var fog_density: float = 0.15
	var fog_emission := Color(0.050, 0.066, 0.088)

	match variant_mode:
		1: # B_OpticWaterStepV3
			fog_density = 0.12
			fog_emission = Color(0.044, 0.060, 0.082)
		2: # C_FrozenPressureLockV1
			fog_density = 0.22
			fog_emission = Color(0.072, 0.095, 0.125)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_WELL
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_GravityWellShaft"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(11.0, 26.0, 11.0)
	fog_vol.position = Vector3(WELL_CENTER_XZ.x, -4.0, WELL_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var upper_intensity: float = 0.92
	var lower_intensity: float = 0.88
	match variant_mode:
		1:
			upper_intensity = 0.98
			lower_intensity = 0.96
		2:
			upper_intensity = 0.82
			lower_intensity = 0.84

	# ReflectionProbe 1/2：上中层交错圣堂回廊 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_UpperSanctumTiers"
	upper_probe.position = Vector3(WELL_CENTER_XZ.x, 0.0, WELL_CENTER_XZ.y)
	upper_probe.size = Vector3(24.0, 14.0, 24.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = COLOR_COLD_SHADOW
	upper_probe.ambient_color_energy = 0.45
	probe_group.add_child(upper_probe)

	# ReflectionProbe 2/2：下层重力井底与水池 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_LowerGravityWell"
	lower_probe.position = Vector3(WELL_CENTER_XZ.x, -11.0, WELL_CENTER_XZ.y)
	lower_probe.size = Vector3(22.0, 12.0, 22.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.40
	probe_group.add_child(lower_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0c121e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.021
	env.fog_height = -8.0
	env.fog_height_density = 0.18
	env.fog_light_color = COLOR_FOG_WELL
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018 if variant_mode != 2 else 0.028
	env.volumetric_fog_albedo = COLOR_FOG_WELL

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F31"
	we.environment = env
	add_child(we)

func shadow_light_count() -> int:
	var count := 0
	var stack: Array = get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is Light3D and (n as Light3D).shadow_enabled:
			count += 1
		stack.append_array(n.get_children())
	return count

func reflection_probe_count() -> int:
	var count := 0
	var stack: Array = get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is ReflectionProbe:
			count += 1
		stack.append_array(n.get_children())
	return count
