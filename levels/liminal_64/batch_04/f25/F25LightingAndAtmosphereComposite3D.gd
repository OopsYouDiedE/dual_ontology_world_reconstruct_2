@tool
class_name F25LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F25 · 地下玻璃水族馆 (S02-09, X:[0..24], Y:[-8..+8], Z:[0..36]) — 第 07/10 模块：水穹冷青焦散光与地下潮雾组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（缸顶焦散 7100K 冷天光 22m + 主展缸冷青聚光 18m），
## 无阴影补光 5 盏（3 盏冷青水波反光 + 2 盏 2300K 暗廊煤气壁灯），
## 潮气湿雾 Box FogVolume (14×5×32m, #7ca8b5, A=0.16 / C=0.24)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_SKY_7100K := Color(0.76, 0.90, 1.0)
const COLOR_TANK_CYAN := Color(0.62, 0.88, 0.96)
const COLOR_WAVE_BOUNCE := Color(0.56, 0.86, 0.94)
const COLOR_GAS_2300K := Color(1.0, 0.72, 0.42)
const COLOR_FOG_HUMID := Color("#7ca8b5")
const COLOR_COLD_SHADOW := Color("#17303d")

const HALL_CENTER_XZ := Vector2(12.0, 18.0)

@export_enum("A_Canonical", "B_FullFloodOpticW3", "C_DrainedShatteredTank") var variant_mode: int = 0:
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
	_build_wave_and_sconce_fills()
	_build_humid_mist_fog_volume()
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

	var oculus_energy: float = 4.2
	var tank_energy: float = 3.2
	var tank_color: Color = COLOR_TANK_CYAN

	match variant_mode:
		1: # B_FullFloodOpticW3: 满水 W3 光学水镜折射，冷青焦散增强
			oculus_energy = 4.8
			tank_energy = 3.8
			tank_color = Color(0.58, 0.92, 1.0)
		2: # C_DrainedShatteredTank: 排空破缸海雾弥漫，冷青焦散减弱
			oculus_energy = 3.2
			tank_energy = 2.2
			tank_color = Color(0.72, 0.82, 0.88)

	# 投影主光 1/2：缸顶焦散冷天光 SpotLight3D (7100K, range=22m, shadow_enabled=true)
	var oculus_key := SpotLight3D.new()
	oculus_key.name = "TankTopCausticSkylightKey"
	oculus_key.position = Vector3(HALL_CENTER_XZ.x, 7.2, HALL_CENTER_XZ.y)
	oculus_key.rotation_degrees = Vector3(-86.0, 25.0, 0.0)
	oculus_key.light_color = COLOR_SKY_7100K
	oculus_key.light_energy = oculus_energy
	oculus_key.spot_range = 22.0
	oculus_key.spot_angle = 50.0
	oculus_key.spot_attenuation = 0.88
	oculus_key.shadow_enabled = true
	oculus_key.shadow_bias = 0.06
	oculus_key.shadow_blur = 1.25
	key_group.add_child(oculus_key)

	# 投影主光 2/2：主展缸冷青 SpotLight3D (range=18m, shadow_enabled=true)
	var tank_key := SpotLight3D.new()
	tank_key.name = "MainExhibitionTankKey"
	tank_key.position = Vector3(HALL_CENTER_XZ.x, 5.4, 10.0)
	tank_key.rotation_degrees = Vector3(-62.0, 0.0, 0.0)
	tank_key.light_color = tank_color
	tank_key.light_energy = tank_energy
	tank_key.spot_range = 18.0
	tank_key.spot_angle = 54.0
	tank_key.spot_attenuation = 0.9
	tank_key.shadow_enabled = true
	tank_key.shadow_bias = 0.06
	tank_key.shadow_blur = 1.2
	key_group.add_child(tank_key)

func _build_wave_and_sconce_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "WaveBounceAndSconceFillLights"
	add_child(fill_group)

	var wave_energy: float = 1.45
	var gas_energy: float = 1.35
	match variant_mode:
		1:
			wave_energy = 1.85
			gas_energy = 1.30
		2:
			wave_energy = 0.85
			gas_energy = 1.55

	# 3 盏冷青水波反光 (shadow_enabled=false)
	var wave_specs: Array[Dictionary] = [
		{"name": "Fill_WaveBounce_WestTank", "pos": Vector3(5.0, 1.8, 18.0)},
		{"name": "Fill_WaveBounce_EastTank", "pos": Vector3(19.0, 1.8, 18.0)},
		{"name": "Fill_WaveBounce_SubTunnel", "pos": Vector3(12.0, -2.4, 24.0)},
	]
	for s in wave_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_WAVE_BOUNCE
		omni.light_energy = wave_energy
		omni.omni_range = 9.0
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 2 盏 2300K 暗廊煤气壁灯 (shadow_enabled=false)
	var gas_specs: Array[Dictionary] = [
		{"name": "Fill_GasSconce_North", "pos": Vector3(12.0, 2.8, 4.0)},
		{"name": "Fill_GasSconce_South", "pos": Vector3(12.0, 2.8, 32.0)},
	]
	for s in gas_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2300K
		omni.light_energy = gas_energy
		omni.omni_range = 7.5
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_humid_mist_fog_volume() -> void:
	var fog_density: float = 0.16
	var fog_emission := Color(0.045, 0.072, 0.082)

	match variant_mode:
		1: # B_FullFloodOpticW3
			fog_density = 0.13
			fog_emission = Color(0.04, 0.066, 0.078)
		2: # C_DrainedShatteredTank: 潮气湿雾增至 0.24
			fog_density = 0.24
			fog_emission = Color(0.072, 0.105, 0.118)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_HUMID
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_AquariumHumidMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(14.0, 5.0, 32.0)
	fog_vol.position = Vector3(HALL_CENTER_XZ.x, 1.0, HALL_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var gallery_intensity: float = 0.94
	var tunnel_intensity: float = 0.90
	match variant_mode:
		1:
			gallery_intensity = 1.02
			tunnel_intensity = 0.98
		2:
			gallery_intensity = 0.80
			tunnel_intensity = 0.84

	# ReflectionProbe 1/2：主观景廊与缸顶栈桥 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var gallery_probe := ReflectionProbe.new()
	gallery_probe.name = "ReflectionProbe_ViewingGallery"
	gallery_probe.position = Vector3(HALL_CENTER_XZ.x, 3.0, HALL_CENTER_XZ.y)
	gallery_probe.size = Vector3(24.0, 10.0, 36.0)
	gallery_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	gallery_probe.interior = true
	gallery_probe.box_projection = true
	gallery_probe.intensity = gallery_intensity
	gallery_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	gallery_probe.ambient_color = COLOR_COLD_SHADOW
	gallery_probe.ambient_color_energy = 0.45
	probe_group.add_child(gallery_probe)

	# ReflectionProbe 2/2：水底隧道与过滤暗廊 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var tunnel_probe := ReflectionProbe.new()
	tunnel_probe.name = "ReflectionProbe_SubmergedTunnel"
	tunnel_probe.position = Vector3(HALL_CENTER_XZ.x, -4.5, HALL_CENTER_XZ.y)
	tunnel_probe.size = Vector3(24.0, 7.0, 36.0)
	tunnel_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	tunnel_probe.interior = true
	tunnel_probe.box_projection = true
	tunnel_probe.intensity = tunnel_intensity
	tunnel_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	tunnel_probe.ambient_color = COLOR_COLD_SHADOW
	tunnel_probe.ambient_color_energy = 0.40
	probe_group.add_child(tunnel_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 6.0
	env.fog_depth_end = 34.0
	env.fog_density = 0.022
	env.fog_light_color = COLOR_FOG_HUMID
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018 if variant_mode != 2 else 0.028
	env.volumetric_fog_albedo = COLOR_FOG_HUMID

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F25"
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
