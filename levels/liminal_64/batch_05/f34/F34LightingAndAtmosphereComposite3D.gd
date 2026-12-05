@tool
class_name F34LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F34 · 地下盐矿大教堂与木构排架 (S08-07, X:[0..28], Y:[-16..+4], Z:[0..44]) — 第 07/10 模块：光影色温与盐尘光晕雾效复合体。
## 严守 Forward+ 预算：投影主光严格 == 2 盏（中央盐晶 2450K 主吊灯 28m + 排架顶通风井 6800K 冷天光 24m），
## 无阴影梯台矿灯 6 盏（2450K, omni_range=6.0, 间距 ~11.5m），盐尘光晕 Box FogVolume (22×16×28m, #a3aeb8, density=0.11)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_CHANDELIER_2450K := Color(1.0, 0.78, 0.50)
const COLOR_VENT_SKY_6800K := Color(0.78, 0.89, 1.0)
const COLOR_FOG_SALTDUST := Color("#a3aeb8")
const COLOR_COLD_SHADOW := Color("#202d40")

const HALL_CENTER_XZ := Vector2(14.0, 22.0)

@export_enum("A_CanonicalSaltCathedral", "B_OpticPressureLiftS3", "C_ClockCounterStepCLK4") var variant_mode: int = 0:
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
	_build_cribwork_miner_lamps()
	_build_salt_dust_fog_volume()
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

	var chandelier_energy: float = 3.0
	var vent_energy: float = 1.5
	var vent_color: Color = COLOR_VENT_SKY_6800K

	match variant_mode:
		1: # B_OpticPressureLiftS3: 光学气压升台 S3，盐晶折射增强
			chandelier_energy = 3.4
			vent_energy = 1.8
			vent_color = Color(0.82, 0.91, 1.0)
		2: # C_ClockCounterStepCLK4: 钟拍反步尘雾加厚，主光略敛
			chandelier_energy = 2.7
			vent_energy = 1.2
			vent_color = Color(0.72, 0.84, 0.96)

	# 投影主光 1/2：中央盐晶主吊灯 SpotLight3D (2450K 暖金, 位于 (14, 0.5, 22), range=28m, energy=3.0, shadow=true)
	var chandelier_key := SpotLight3D.new()
	chandelier_key.name = "SaltCrystalChandelierKey"
	chandelier_key.position = Vector3(HALL_CENTER_XZ.x, 0.5, HALL_CENTER_XZ.y)
	chandelier_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	chandelier_key.light_color = COLOR_CHANDELIER_2450K
	chandelier_key.light_energy = chandelier_energy
	chandelier_key.spot_range = 28.0
	chandelier_key.spot_angle = 54.0
	chandelier_key.spot_attenuation = 0.86
	chandelier_key.shadow_enabled = true
	chandelier_key.shadow_bias = 0.06
	chandelier_key.shadow_blur = 1.2
	key_group.add_child(chandelier_key)

	# 投影主光 2/2：井字排架顶通风井冷天光 SpotLight3D (6800K 冷青, 位于 (14, 3.2, 12), range=24m, energy=1.5, shadow=true)
	var vent_key := SpotLight3D.new()
	vent_key.name = "CribworkVentSkyKey"
	vent_key.position = Vector3(HALL_CENTER_XZ.x, 3.2, 12.0)
	vent_key.rotation_degrees = Vector3(-64.0, 180.0, 0.0)
	vent_key.light_color = vent_color
	vent_key.light_energy = vent_energy
	vent_key.spot_range = 24.0
	vent_key.spot_angle = 44.0
	vent_key.spot_attenuation = 0.88
	vent_key.shadow_enabled = true
	vent_key.shadow_bias = 0.06
	vent_key.shadow_blur = 1.25
	key_group.add_child(vent_key)

func _build_cribwork_miner_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "CribworkMinerFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.55
	match variant_mode:
		1:
			lamp_energy = 1.7
		2:
			lamp_energy = 1.35

	# 6 盏无阴影梯台矿灯 OmniLight3D (2450K, omni_range=6.0, shadow_enabled=false, 间距 ~11.5m)
	var specs: Array[Dictionary] = [
		{"name": "MinerLamp_W_Upper", "pos": Vector3(5.0, -2.0, 10.5)},
		{"name": "MinerLamp_E_Upper", "pos": Vector3(23.0, -2.0, 22.0)},
		{"name": "MinerLamp_W_Mid", "pos": Vector3(5.0, -7.0, 33.5)},
		{"name": "MinerLamp_E_Mid", "pos": Vector3(23.0, -7.0, 10.5)},
		{"name": "MinerLamp_W_Lower", "pos": Vector3(5.0, -12.0, 22.0)},
		{"name": "MinerLamp_E_Lower", "pos": Vector3(23.0, -12.0, 33.5)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_CHANDELIER_2450K
		omni.light_energy = lamp_energy
		omni.omni_range = 6.0
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_salt_dust_fog_volume() -> void:
	var fog_density: float = 0.11
	var fog_emission := Color(0.055, 0.062, 0.068)

	match variant_mode:
		1: # B_OpticPressureLiftS3
			fog_density = 0.09
			fog_emission = Color(0.048, 0.055, 0.062)
		2: # C_ClockCounterStepCLK4
			fog_density = 0.16
			fog_emission = Color(0.072, 0.080, 0.088)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_SALTDUST
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_SaltDustHalo"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(22.0, 16.0, 28.0)
	fog_vol.position = Vector3(HALL_CENTER_XZ.x, -6.0, HALL_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var upper_intensity: float = 0.94
	var lower_intensity: float = 0.90
	match variant_mode:
		1:
			upper_intensity = 1.0
			lower_intensity = 0.96
		2:
			upper_intensity = 0.84
			lower_intensity = 0.82

	# ReflectionProbe 1/2：盐矿大教堂上层穹殿与排架 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_SaltNaveUpper"
	upper_probe.position = Vector3(HALL_CENTER_XZ.x, -1.5, HALL_CENTER_XZ.y)
	upper_probe.size = Vector3(28.0, 12.0, 44.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = COLOR_COLD_SHADOW
	upper_probe.ambient_color_energy = 0.45
	probe_group.add_child(upper_probe)

	# ReflectionProbe 2/2：下层盐晶体底殿与卤水池 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_SaltCribLower"
	lower_probe.position = Vector3(HALL_CENTER_XZ.x, -11.0, HALL_CENTER_XZ.y)
	lower_probe.size = Vector3(28.0, 10.0, 44.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.42
	probe_group.add_child(lower_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#101722")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_density = 0.017
	env.fog_height = 2.0
	env.fog_height_density = 0.08
	env.fog_light_color = COLOR_FOG_SALTDUST
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.015 if variant_mode != 2 else 0.024
	env.volumetric_fog_albedo = COLOR_FOG_SALTDUST

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F34"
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
