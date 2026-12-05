@tool
class_name F26LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F26 · 维多利亚公共浴场巨池 (S05-07, Level 37, X:[0..28], Y:[-4..+12], Z:[0..40]) — 第 07/10 模块：磨砂天窗冷天光与温热蒸汽雾组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（高窗焦散 6400K 冷天光 32m + 拱门池口 2550K 聚光 18m），
## 无阴影补光 6 盏（4 盏柱廊煤气球灯 + 2 盏池面冷青反弹），
## 温热蒸汽 Box FogVolume (24×4.5×32m, #9bbec7, A=0.21 / B=0.10 / C 沉降 y=-1.8m density=0.34)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_SKY_6400K := Color(0.84, 0.93, 1.0)
const COLOR_GAS_2550K := Color(1.0, 0.79, 0.52)
const COLOR_POOL_CYAN_BOUNCE := Color(0.60, 0.88, 0.92)
const COLOR_FOG_STEAM := Color("#9bbec7")
const COLOR_FOG_BACKSUCK := Color("#b8d2d9")
const COLOR_COLD_SHADOW := Color("#243b4a")

const POOL_CENTER_XZ := Vector2(14.0, 20.0)

@export_enum("A_Canonical", "B_DrainedFloorW0", "C_BacksuckedMistDrop") var variant_mode: int = 0:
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
	_build_colonnade_and_pool_fills()
	_build_bath_steam_fog_volume()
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

	var sky_energy: float = 4.4
	var arch_energy: float = 3.2
	var sky_color: Color = COLOR_SKY_6400K

	match variant_mode:
		1: # B_DrainedFloorW0: 排空微散，高窗天光更清朗通透
			sky_energy = 4.9
			arch_energy = 3.4
			sky_color = Color(0.87, 0.95, 1.0)
		2: # C_BacksuckedMistDrop: 倒吸浓白雾沉降池底，主光微压
			sky_energy = 3.6
			arch_energy = 2.8
			sky_color = Color(0.76, 0.88, 0.96)

	# 投影主光 1/2：高窗焦散冷天光 SpotLight3D (6400K, range=32m, shadow_enabled=true)
	var sky_key := SpotLight3D.new()
	sky_key.name = "ClerestoryCausticKey"
	sky_key.position = Vector3(POOL_CENTER_XZ.x, 11.4, POOL_CENTER_XZ.y)
	sky_key.rotation_degrees = Vector3(-86.0, 16.0, 0.0)
	sky_key.light_color = sky_color
	sky_key.light_energy = sky_energy
	sky_key.spot_range = 32.0
	sky_key.spot_angle = 52.0
	sky_key.spot_attenuation = 0.85
	sky_key.shadow_enabled = true
	sky_key.shadow_bias = 0.06
	sky_key.shadow_blur = 1.25
	key_group.add_child(sky_key)

	# 投影主光 2/2：拱门池口 SpotLight3D (2550K, range=18m, shadow_enabled=true)
	var arch_key := SpotLight3D.new()
	arch_key.name = "ArchPoolEntryKey"
	arch_key.position = Vector3(POOL_CENTER_XZ.x, 7.6, 8.0)
	arch_key.rotation_degrees = Vector3(-56.0, 0.0, 0.0)
	arch_key.light_color = COLOR_GAS_2550K
	arch_key.light_energy = arch_energy
	arch_key.spot_range = 18.0
	arch_key.spot_angle = 54.0
	arch_key.spot_attenuation = 0.9
	arch_key.shadow_enabled = true
	arch_key.shadow_bias = 0.06
	arch_key.shadow_blur = 1.15
	key_group.add_child(arch_key)

func _build_colonnade_and_pool_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "ColonnadeAndPoolFillLights"
	add_child(fill_group)

	var gas_energy: float = 1.65
	var bounce_energy: float = 1.45
	match variant_mode:
		1: # B_DrainedFloorW0
			gas_energy = 1.75
			bounce_energy = 0.85
		2: # C_BacksuckedMistDrop
			gas_energy = 1.50
			bounce_energy = 1.25

	# 4 盏柱廊煤气球灯 (2550K, shadow_enabled=false)
	var gas_specs: Array[Dictionary] = [
		{"name": "Fill_ColonnadeGlobe_NW", "pos": Vector3(2.8, 3.2, 12.0)},
		{"name": "Fill_ColonnadeGlobe_NE", "pos": Vector3(25.2, 3.2, 12.0)},
		{"name": "Fill_ColonnadeGlobe_SW", "pos": Vector3(2.8, 3.2, 28.0)},
		{"name": "Fill_ColonnadeGlobe_SE", "pos": Vector3(25.2, 3.2, 28.0)},
	]
	for s in gas_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2550K
		omni.light_energy = gas_energy
		omni.omni_range = 8.5
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 2 盏池面冷青反弹 (shadow_enabled=false)
	var bounce_specs: Array[Dictionary] = [
		{"name": "Fill_PoolCyanBounce_N", "pos": Vector3(14.0, 1.4, 15.0)},
		{"name": "Fill_PoolCyanBounce_S", "pos": Vector3(14.0, 1.4, 25.0)},
	]
	for s in bounce_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_POOL_CYAN_BOUNCE
		omni.light_energy = bounce_energy
		omni.omni_range = 10.0
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_bath_steam_fog_volume() -> void:
	var fog_density: float = 0.21
	var fog_albedo: Color = COLOR_FOG_STEAM
	var fog_emission := Color(0.055, 0.08, 0.088)
	var fog_pos := Vector3(POOL_CENTER_XZ.x, 1.2, POOL_CENTER_XZ.y)

	match variant_mode:
		1: # B_DrainedFloorW0: 排空微散
			fog_density = 0.10
			fog_emission = Color(0.035, 0.05, 0.058)
		2: # C_BacksuckedMistDrop: 倒吸浓白雾沉降池底 y=-1.8m, density=0.34
			fog_density = 0.34
			fog_albedo = COLOR_FOG_BACKSUCK
			fog_emission = Color(0.095, 0.125, 0.138)
			fog_pos = Vector3(POOL_CENTER_XZ.x, -1.8, POOL_CENTER_XZ.y)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = fog_albedo
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_BathWarmSteam"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(24.0, 4.5, 32.0)
	fog_vol.position = fog_pos
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var hall_intensity: float = 0.96
	var basin_intensity: float = 0.94
	match variant_mode:
		1:
			hall_intensity = 1.0
			basin_intensity = 0.85
		2:
			hall_intensity = 0.86
			basin_intensity = 0.98

	# ReflectionProbe 1/2：巨池主厅与釉面砖柱廊 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var hall_probe := ReflectionProbe.new()
	hall_probe.name = "ReflectionProbe_BathhouseHall"
	hall_probe.position = Vector3(POOL_CENTER_XZ.x, 5.5, POOL_CENTER_XZ.y)
	hall_probe.size = Vector3(28.0, 14.0, 40.0)
	hall_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	hall_probe.interior = true
	hall_probe.box_projection = true
	hall_probe.intensity = hall_intensity
	hall_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	hall_probe.ambient_color = COLOR_COLD_SHADOW
	hall_probe.ambient_color_energy = 0.48
	probe_group.add_child(hall_probe)

	# ReflectionProbe 2/2：水池下沉槽与水下拱门 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var basin_probe := ReflectionProbe.new()
	basin_probe.name = "ReflectionProbe_PoolBasinLower"
	basin_probe.position = Vector3(POOL_CENTER_XZ.x, -1.8, POOL_CENTER_XZ.y)
	basin_probe.size = Vector3(24.0, 5.5, 30.0)
	basin_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	basin_probe.interior = true
	basin_probe.box_projection = true
	basin_probe.intensity = basin_intensity
	basin_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	basin_probe.ambient_color = COLOR_COLD_SHADOW
	basin_probe.ambient_color_energy = 0.42
	probe_group.add_child(basin_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.46
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 56.0
	env.fog_density = 0.017
	env.fog_light_color = COLOR_FOG_STEAM if variant_mode != 2 else COLOR_FOG_BACKSUCK
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018 if variant_mode == 0 else (0.010 if variant_mode == 1 else 0.030)
	env.volumetric_fog_albedo = env.fog_light_color

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F26"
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
