@tool
class_name F22LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F22 · 可沉降模块化浮桥与木桩码头网 (S09-07, X:[0..32], Y:[-4..+12], Z:[0..40]) — 第 07/10 模块：海湾雾月光与贴水平流海雾组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（7100K 冷月光 DirectionalLight3D 0.65 + 绞盘亭 2350K 暖煤气 SpotLight3D 16m），
## 无阴影网格补光 6 盏（步距 10.5m, 射程 5.5m 暖煤气系缆灯），贴水平流海雾 Box FogVolume (32×4.5×36m, #8ba1b0, A=0.28 / C=0.36)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_MOON_7100K := Color(0.76, 0.87, 1.0)
const COLOR_GAS_2350K := Color(1.0, 0.74, 0.46)
const COLOR_FOG_SEAMIST := Color("#8ba1b0")
const COLOR_COLD_SHADOW := Color("#1e3142")

const PIER_CENTER_XZ := Vector2(16.0, 20.0)

@export_enum("A_Canonical", "B_HighTideW3", "C_HalfSunkBypass") var variant_mode: int = 0:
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
	_build_mooring_grid_fills()
	_build_advection_sea_fog_volume()
	_build_reflection_probes()
	_build_local_world_environment()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 0.65
	var winch_energy: float = 3.2
	var moon_color: Color = COLOR_MOON_7100K

	match variant_mode:
		1: # B_HighTideW3: 满潮 W3，月光水面反光略增
			moon_energy = 0.72
			winch_energy = 3.5
			moon_color = Color(0.79, 0.89, 1.0)
		2: # C_HalfSunkBypass: 半沉浓海雾，主光微收
			moon_energy = 0.55
			winch_energy = 2.8
			moon_color = Color(0.70, 0.82, 0.96)

	# 投影主光 1/2：7100K 冷月光 DirectionalLight3D (energy=0.65, shadow_enabled=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "BayMoonKeyLight"
	moon_key.position = Vector3(PIER_CENTER_XZ.x, 12.0, PIER_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-44.0, 22.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：绞盘亭 SpotLight3D (2350K 暖煤气灯, range=16m, shadow_enabled=true)
	var winch_key := SpotLight3D.new()
	winch_key.name = "WinchHouseLampKey"
	winch_key.position = Vector3(PIER_CENTER_XZ.x, 7.2, 12.0)
	winch_key.rotation_degrees = Vector3(-60.0, 0.0, 0.0)
	winch_key.light_color = COLOR_GAS_2350K
	winch_key.light_energy = winch_energy
	winch_key.spot_range = 16.0
	winch_key.spot_angle = 54.0
	winch_key.spot_attenuation = 0.9
	winch_key.shadow_enabled = true
	winch_key.shadow_bias = 0.06
	winch_key.shadow_blur = 1.15
	key_group.add_child(winch_key)

func _build_mooring_grid_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "MooringGridFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.55
	var lamp_y: float = 2.6
	match variant_mode:
		1: # B_HighTideW3
			lamp_energy = 1.7
			lamp_y = 3.8
		2: # C_HalfSunkBypass
			lamp_energy = 1.3
			lamp_y = 2.2

	# 6 盏无阴影网格补光（步距 10.5m, 射程 5.5m 暖煤气系缆灯, shadow_enabled=false）
	var xs: Array[float] = [5.5, 16.0, 26.5]
	var zs: Array[float] = [14.75, 25.25]
	var idx := 1
	for z_pos in zs:
		for x_pos in xs:
			var omni := OmniLight3D.new()
			omni.name = "Fill_MooringLamp_%02d" % idx
			omni.position = Vector3(x_pos, lamp_y, z_pos)
			omni.light_color = COLOR_GAS_2350K
			omni.light_energy = lamp_energy
			omni.omni_range = 5.5
			omni.omni_attenuation = 1.1
			omni.shadow_enabled = false
			fill_group.add_child(omni)
			idx += 1

func _build_advection_sea_fog_volume() -> void:
	var fog_density: float = 0.28
	var fog_emission := Color(0.055, 0.072, 0.088)

	match variant_mode:
		1: # B_HighTideW3
			fog_density = 0.24
			fog_emission = Color(0.05, 0.066, 0.08)
		2: # C_HalfSunkBypass: 浓海雾 0.36
			fog_density = 0.36
			fog_emission = Color(0.085, 0.105, 0.125)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_SEAMIST
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_AdvectionSeaMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(32.0, 4.5, 36.0)
	fog_vol.position = Vector3(PIER_CENTER_XZ.x, 1.0, PIER_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var pier_intensity: float = 0.92
	var water_intensity: float = 0.96
	match variant_mode:
		1:
			pier_intensity = 0.98
			water_intensity = 1.05
		2:
			pier_intensity = 0.84
			water_intensity = 0.88

	# ReflectionProbe 1/2：浮桥与木桩码头网 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var pier_probe := ReflectionProbe.new()
	pier_probe.name = "ReflectionProbe_PierNetwork"
	pier_probe.position = Vector3(PIER_CENTER_XZ.x, 4.5, PIER_CENTER_XZ.y)
	pier_probe.size = Vector3(32.0, 12.0, 40.0)
	pier_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	pier_probe.interior = false
	pier_probe.box_projection = true
	pier_probe.intensity = pier_intensity
	pier_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	pier_probe.ambient_color = COLOR_COLD_SHADOW
	pier_probe.ambient_color_energy = 0.45
	probe_group.add_child(pier_probe)

	# ReflectionProbe 2/2：海湾水面与沉箱底部 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var water_probe := ReflectionProbe.new()
	water_probe.name = "ReflectionProbe_HarborWater"
	water_probe.position = Vector3(PIER_CENTER_XZ.x, -1.0, PIER_CENTER_XZ.y)
	water_probe.size = Vector3(32.0, 6.0, 40.0)
	water_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	water_probe.interior = false
	water_probe.box_projection = true
	water_probe.intensity = water_intensity
	water_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	water_probe.ambient_color = COLOR_COLD_SHADOW
	water_probe.ambient_color_energy = 0.42
	probe_group.add_child(water_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.45
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 8.0
	env.fog_depth_end = 45.0
	env.fog_density = 0.025
	env.fog_light_color = COLOR_FOG_SEAMIST
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.020 if variant_mode != 2 else 0.032
	env.volumetric_fog_albedo = COLOR_FOG_SEAMIST

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F22"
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
