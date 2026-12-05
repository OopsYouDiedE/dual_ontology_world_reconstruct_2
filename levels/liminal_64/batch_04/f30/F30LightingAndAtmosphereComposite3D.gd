@tool
class_name F30LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F30 · 水库沉没村镇屋顶跳岛群 (S09-05, Level 7, X:[0..36], Y:[-8..+14.5], Z:[0..40]) — 第 07/10 模块：1900 光影色温与雾效复合体。
## 严守 Forward+ 预算：投影主光严格 == 2 盏（7300K 寒月光 DirectionalLight3D 0.95 + 钟楼尖顶信号探照灯 SpotLight3D 28m），
## 无阴影屋脊与浮标风灯 5 盏（2350K, omni_range=6.0），广域平流雾 Box FogVolume (54×5×54m, #7d96ab, density=0.26；C 变体下移至 Y=-4.0m），
## ReflectionProbe == 1 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 深寒月夜 WorldEnvironment。

const COLOR_MOON_7300K := Color(0.75, 0.85, 1.0)
const COLOR_SIGNAL_WARM := Color(1.0, 0.78, 0.50)
const COLOR_LANTERN_2350K := Color(1.0, 0.74, 0.44)
const COLOR_FOG_ADVECTION := Color("#7d96ab")
const COLOR_COLD_SHADOW := Color("#17293d")

const VILLAGE_CENTER_XZ := Vector2(18.0, 20.0)

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0") var variant_mode: int = 0:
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
	_build_key_lights()
	_build_ridge_and_buoy_lanterns()
	_build_advection_fog_volume()
	_build_reflection_probe()
	_build_local_world_environment()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 0.95
	var belfry_energy: float = 3.8
	var moon_color: Color = COLOR_MOON_7300K

	match variant_mode:
		1: # B_HighWaterW3TowerBridge: 高水位 W3 钟楼桥贯通，水面反光清朗
			moon_energy = 1.05
			belfry_energy = 4.1
			moon_color = Color(0.79, 0.88, 1.0)
		2: # C_DrainedVillageStreetW0: 枯水露街，寒月光微压突显谷底雾层
			moon_energy = 0.85
			belfry_energy = 3.4
			moon_color = Color(0.71, 0.82, 0.96)

	# 投影主光 1/2：7300K 寒月光 DirectionalLight3D (energy=0.95, 冷影偏角 27°, shadow_enabled=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "ReservoirMoonKeyLight"
	moon_key.position = Vector3(VILLAGE_CENTER_XZ.x, 14.5, VILLAGE_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-44.0, 27.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：钟楼尖顶信号探照灯 SpotLight3D (位于 (30, 13.8, 8) 斜照中央屋顶跳岛与水面, range=28m, shadow_enabled=true)
	var belfry_key := SpotLight3D.new()
	belfry_key.name = "BelfrySpireSearchlightKey"
	belfry_key.position = Vector3(30.0, 13.8, 8.0)
	belfry_key.rotation_degrees = Vector3(-38.0, 42.0, 0.0)
	belfry_key.light_color = COLOR_SIGNAL_WARM
	belfry_key.light_energy = belfry_energy
	belfry_key.spot_range = 28.0
	belfry_key.spot_angle = 46.0
	belfry_key.spot_attenuation = 0.86
	belfry_key.shadow_enabled = true
	belfry_key.shadow_bias = 0.06
	belfry_key.shadow_blur = 1.2
	key_group.add_child(belfry_key)

func _build_ridge_and_buoy_lanterns() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "RidgeAndBuoyLanterns"
	add_child(fill_group)

	var lantern_energy: float = 1.6
	var buoy_y: float = 1.6
	match variant_mode:
		1: # B_HighWaterW3TowerBridge
			lantern_energy = 1.75
			buoy_y = 3.2
		2: # C_DrainedVillageStreetW0
			lantern_energy = 1.45
			buoy_y = -4.2

	# 5 盏无阴影屋脊与浮标风灯 OmniLight3D (2350K 暖橘, omni_range=6.0, shadow_enabled=false, 间距 ~13m)
	var specs: Array[Dictionary] = [
		{"name": "Lantern_RidgeHouse_NW", "pos": Vector3(10.0, 4.6, 10.0)},
		{"name": "Lantern_RidgeHouse_Mid", "pos": Vector3(19.0, 4.8, 20.0)},
		{"name": "Lantern_RidgeHouse_SE", "pos": Vector3(27.0, 4.4, 30.0)},
		{"name": "Lantern_WaterBuoy_S", "pos": Vector3(14.0, buoy_y, 33.0)},
		{"name": "Lantern_WestEmbankment", "pos": Vector3(3.5, 3.8, 22.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_LANTERN_2350K
		omni.light_energy = lantern_energy
		omni.omni_range = 6.0
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_advection_fog_volume() -> void:
	var fog_density: float = 0.26
	var fog_pos := Vector3(VILLAGE_CENTER_XZ.x, 1.5, VILLAGE_CENTER_XZ.y)
	var fog_emission := Color(0.050, 0.068, 0.086)

	match variant_mode:
		1: # B_HighWaterW3TowerBridge
			fog_density = 0.22
			fog_pos = Vector3(VILLAGE_CENTER_XZ.x, 2.4, VILLAGE_CENTER_XZ.y)
			fog_emission = Color(0.045, 0.062, 0.080)
		2: # C_DrainedVillageStreetW0: 枯水下移至 Y=-4.0m
			fog_density = 0.30
			fog_pos = Vector3(VILLAGE_CENTER_XZ.x, -4.0, VILLAGE_CENTER_XZ.y)
			fog_emission = Color(0.065, 0.085, 0.105)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ADVECTION
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_ReservoirAdvectionMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(54.0, 5.0, 54.0)
	fog_vol.position = fog_pos
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probe() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var probe_intensity: float = 0.95
	match variant_mode:
		1:
			probe_intensity = 1.02
		2:
			probe_intensity = 0.86

	# ReflectionProbe 1/1：覆盖全场 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var full_probe := ReflectionProbe.new()
	full_probe.name = "ReflectionProbe_FloodedVillageFull"
	full_probe.position = Vector3(VILLAGE_CENTER_XZ.x, 3.0, VILLAGE_CENTER_XZ.y)
	full_probe.size = Vector3(42.0, 24.0, 46.0)
	full_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	full_probe.interior = false
	full_probe.box_projection = true
	full_probe.intensity = probe_intensity
	full_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	full_probe.ambient_color = COLOR_COLD_SHADOW
	full_probe.ambient_color_energy = 0.46
	probe_group.add_child(full_probe)

func _build_local_world_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.04, 0.07, 0.13)
	sky_mat.sky_horizon_color = Color(0.12, 0.19, 0.28)
	sky_mat.ground_bottom_color = Color(0.03, 0.05, 0.09)
	sky_mat.ground_horizon_color = Color(0.09, 0.15, 0.22)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.45
	env.fog_enabled = true
	env.fog_density = 0.016
	env.fog_height = 0.8 if variant_mode != 2 else -4.0
	env.fog_height_density = 0.25
	env.fog_light_color = COLOR_FOG_ADVECTION
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018 if variant_mode != 2 else 0.024
	env.volumetric_fog_albedo = COLOR_FOG_ADVECTION

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F30"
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
