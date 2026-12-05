@tool
class_name F32LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F32 · 巴黎克利希分水暗渠总闸厅 (X:[0..28], Y:[-8..+8], Z:[0..40]) — 第 07/10 模块：光影色温与暗渠湿雾复合体。
## 严守 Forward+ 预算：投影主光严格 == 2 盏（分水闸桥 2400K 主悬煤气灯 24m + 顶部通气竖井 6500K 夜天光 22m），
## 无阴影渠道煤气灯 6 盏（2400K, omni_range=6.0），暗渠湿雾 Box FogVolume (24×4.5×36m, #8ea1a8, density=0.25)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_GAS_2400K := Color(1.0, 0.76, 0.48)
const COLOR_SKY_6500K := Color(0.84, 0.90, 1.0)
const COLOR_FOG_CULVERT := Color("#8ea1a8")
const COLOR_COLD_SHADOW := Color("#1f303e")

const CULVERT_CENTER_XZ := Vector2(14.0, 20.0)

@export_enum("A_CanonicalClichyWeir", "B_MasterDispatchP3Active", "C_EmergencyDrainW0Bypass") var variant_mode: int = 0:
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
	_build_culvert_gas_lamps()
	_build_culvert_mist_fog_volume()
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

	var weir_energy: float = 3.8
	var vent_energy: float = 3.2
	var vent_color: Color = COLOR_SKY_6500K

	match variant_mode:
		1: # B_MasterDispatchP3Active: 总闸满压调度，悬灯与竖井天光略增
			weir_energy = 4.2
			vent_energy = 3.5
			vent_color = Color(0.87, 0.92, 1.0)
		2: # C_EmergencyDrainW0Bypass: 紧急泄空旁通，浓雾压暗主光
			weir_energy = 3.2
			vent_energy = 2.6
			vent_color = Color(0.76, 0.85, 0.96)

	# 投影主光 1/2：分水闸桥主悬煤气灯 SpotLight3D (2400K, 位于 (14, 6.8, 18), range=24m, shadow=true)
	var weir_key := SpotLight3D.new()
	weir_key.name = "WeirBridgeGasKey"
	weir_key.position = Vector3(14.0, 6.8, 18.0)
	weir_key.rotation_degrees = Vector3(-84.0, 0.0, 0.0)
	weir_key.light_color = COLOR_GAS_2400K
	weir_key.light_energy = weir_energy
	weir_key.spot_range = 24.0
	weir_key.spot_angle = 54.0
	weir_key.spot_attenuation = 0.88
	weir_key.shadow_enabled = true
	weir_key.shadow_bias = 0.06
	weir_key.shadow_blur = 1.2
	key_group.add_child(weir_key)

	# 投影主光 2/2：顶部通气竖井夜天光 SpotLight3D (6500K, 位于 (14, 7.6, 26), range=22m, shadow=true)
	var vent_key := SpotLight3D.new()
	vent_key.name = "VentShaftNightSkyKey"
	vent_key.position = Vector3(14.0, 7.6, 26.0)
	vent_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	vent_key.light_color = vent_color
	vent_key.light_energy = vent_energy
	vent_key.spot_range = 22.0
	vent_key.spot_angle = 46.0
	vent_key.spot_attenuation = 0.88
	vent_key.shadow_enabled = true
	vent_key.shadow_bias = 0.06
	vent_key.shadow_blur = 1.25
	key_group.add_child(vent_key)

func _build_culvert_gas_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "CulvertGasFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.6
	match variant_mode:
		1:
			lamp_energy = 1.75
		2:
			lamp_energy = 1.35

	# 6 盏无阴影渠道煤气灯 OmniLight3D (2400K, omni_range=6.0, shadow_enabled=false)
	var specs: Array[Dictionary] = [
		{"name": "CulvertGas_W_N", "pos": Vector3(3.2, 2.2, 8.0)},
		{"name": "CulvertGas_W_Mid", "pos": Vector3(3.2, 2.2, 20.0)},
		{"name": "CulvertGas_W_S", "pos": Vector3(3.2, 2.2, 32.0)},
		{"name": "CulvertGas_E_N", "pos": Vector3(24.8, 2.2, 8.0)},
		{"name": "CulvertGas_E_Mid", "pos": Vector3(24.8, 2.2, 20.0)},
		{"name": "CulvertGas_E_S", "pos": Vector3(24.8, 2.2, 32.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2400K
		omni.light_energy = lamp_energy
		omni.omni_range = 6.0
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_culvert_mist_fog_volume() -> void:
	var fog_density: float = 0.25
	var fog_emission := Color(0.052, 0.066, 0.072)

	match variant_mode:
		1: # B_MasterDispatchP3Active
			fog_density = 0.20
			fog_emission = Color(0.045, 0.058, 0.064)
		2: # C_EmergencyDrainW0Bypass
			fog_density = 0.30
			fog_emission = Color(0.068, 0.082, 0.088)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_CULVERT
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_CulvertDampMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(24.0, 4.5, 36.0)
	fog_vol.position = Vector3(CULVERT_CENTER_XZ.x, -2.5, CULVERT_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var hall_intensity: float = 0.94
	var channel_intensity: float = 0.92
	match variant_mode:
		1:
			hall_intensity = 1.0
			channel_intensity = 1.02
		2:
			hall_intensity = 0.84
			channel_intensity = 0.82

	# ReflectionProbe 1/2：分水总闸拱厅上部 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var hall_probe := ReflectionProbe.new()
	hall_probe.name = "ReflectionProbe_WeirVaultUpper"
	hall_probe.position = Vector3(CULVERT_CENTER_XZ.x, 3.0, CULVERT_CENTER_XZ.y)
	hall_probe.size = Vector3(28.0, 10.0, 40.0)
	hall_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	hall_probe.interior = true
	hall_probe.box_projection = true
	hall_probe.intensity = hall_intensity
	hall_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	hall_probe.ambient_color = COLOR_COLD_SHADOW
	hall_probe.ambient_color_energy = 0.45
	probe_group.add_child(hall_probe)

	# ReflectionProbe 2/2：下层暗渠水道与沉砂池 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var channel_probe := ReflectionProbe.new()
	channel_probe.name = "ReflectionProbe_CulvertChannelLower"
	channel_probe.position = Vector3(CULVERT_CENTER_XZ.x, -4.5, CULVERT_CENTER_XZ.y)
	channel_probe.size = Vector3(28.0, 7.0, 40.0)
	channel_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	channel_probe.interior = true
	channel_probe.box_projection = true
	channel_probe.intensity = channel_intensity
	channel_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	channel_probe.ambient_color = COLOR_COLD_SHADOW
	channel_probe.ambient_color_energy = 0.40
	probe_group.add_child(channel_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0e1720")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_density = 0.024
	env.fog_height = -1.5
	env.fog_height_density = 0.24
	env.fog_light_color = COLOR_FOG_CULVERT
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.020 if variant_mode != 2 else 0.028
	env.volumetric_fog_albedo = COLOR_FOG_CULVERT

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F32"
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
