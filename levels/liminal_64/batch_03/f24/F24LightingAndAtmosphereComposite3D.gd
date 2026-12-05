@tool
class_name F24LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F24 · 峡谷铁索吊桥与输水压力管 (S10-05, X:[0..16], Y:[-8..+16], Z:[0..48]) — 第 07/10 模块：峡谷寒月光与深渊急流雾组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（峡谷 7400K 寒月光 DirectionalLight3D 1.0 + 闸室门灯 2400K SpotLight3D 18m），
## 无阴影沿桥与管梯补光 4 盏（每 16m 一盏, 射程 6.5m），深渊急流雾 Box FogVolume (22×12×44m, #7f98b0, A=0.27 / C=0.34)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_MOON_7400K := Color(0.74, 0.85, 1.0)
const COLOR_GAS_2400K := Color(1.0, 0.76, 0.48)
const COLOR_FOG_RAPIDS := Color("#7f98b0")
const COLOR_COLD_SHADOW := Color("#182940")

const GORGE_CENTER_XZ := Vector2(8.0, 24.0)

@export_enum("A_Canonical", "B_PressurizedH1C3", "C_RupturedWaterCurtain") var variant_mode: int = 0:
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
	_build_bridge_and_pipe_fills()
	_build_rapids_mist_fog_volume()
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

	var moon_energy: float = 1.0
	var door_energy: float = 3.2
	var moon_color: Color = COLOR_MOON_7400K

	match variant_mode:
		1: # B_PressurizedH1C3: 满压输水态，月光与闸室灯清亮
			moon_energy = 1.08
			door_energy = 3.5
			moon_color = Color(0.78, 0.88, 1.0)
		2: # C_RupturedWaterCurtain: 爆管水幕喷雾态，主光微收
			moon_energy = 0.88
			door_energy = 2.7
			moon_color = Color(0.68, 0.80, 0.96)

	# 投影主光 1/2：峡谷 7400K 寒月光 DirectionalLight3D (energy=1.0, shadow_enabled=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "GorgeColdMoonKey"
	moon_key.position = Vector3(GORGE_CENTER_XZ.x, 16.0, GORGE_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-48.0, 24.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：闸室门灯 SpotLight3D (2400K, range=18m, shadow_enabled=true)
	var door_key := SpotLight3D.new()
	door_key.name = "ValveHouseDoorKey"
	door_key.position = Vector3(GORGE_CENTER_XZ.x, 7.2, 6.0)
	door_key.rotation_degrees = Vector3(-42.0, 180.0, 0.0)
	door_key.light_color = COLOR_GAS_2400K
	door_key.light_energy = door_energy
	door_key.spot_range = 18.0
	door_key.spot_angle = 52.0
	door_key.spot_attenuation = 0.9
	door_key.shadow_enabled = true
	door_key.shadow_bias = 0.06
	door_key.shadow_blur = 1.15
	key_group.add_child(door_key)

func _build_bridge_and_pipe_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "BridgeAndPipeFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.6
	match variant_mode:
		1:
			lamp_energy = 1.75
		2:
			lamp_energy = 1.35

	# 4 盏无阴影沿桥与管梯补光（每 16m 一盏, omni_range=6.5m, shadow_enabled=false）
	var specs: Array[Dictionary] = [
		{"name": "Fill_BridgeSpan_01", "pos": Vector3(5.0, 5.2, 0.5)},
		{"name": "Fill_PipeLadder_02", "pos": Vector3(11.5, 4.4, 16.5)},
		{"name": "Fill_BridgeSpan_03", "pos": Vector3(5.0, 5.2, 32.5)},
		{"name": "Fill_PipeLadder_04", "pos": Vector3(11.5, 4.4, 47.5)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2400K
		omni.light_energy = lamp_energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_rapids_mist_fog_volume() -> void:
	var fog_density: float = 0.27
	var fog_emission := Color(0.052, 0.072, 0.095)

	match variant_mode:
		1: # B_PressurizedH1C3
			fog_density = 0.23
			fog_emission = Color(0.045, 0.064, 0.085)
		2: # C_RupturedWaterCurtain: 喷雾水幕加大至 0.34
			fog_density = 0.34
			fog_emission = Color(0.085, 0.112, 0.142)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_RAPIDS
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_AbyssRapidsMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(22.0, 12.0, 44.0)
	fog_vol.position = Vector3(GORGE_CENTER_XZ.x, -3.5, GORGE_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var span_intensity: float = 0.94
	var rapids_intensity: float = 0.92
	match variant_mode:
		1:
			span_intensity = 1.0
			rapids_intensity = 0.96
		2:
			span_intensity = 0.84
			rapids_intensity = 0.98

	# ReflectionProbe 1/2：铁索吊桥与压力管跨度 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var span_probe := ReflectionProbe.new()
	span_probe.name = "ReflectionProbe_SuspensionSpan"
	span_probe.position = Vector3(GORGE_CENTER_XZ.x, 7.0, GORGE_CENTER_XZ.y)
	span_probe.size = Vector3(18.0, 16.0, 48.0)
	span_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	span_probe.interior = false
	span_probe.box_projection = true
	span_probe.intensity = span_intensity
	span_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	span_probe.ambient_color = COLOR_COLD_SHADOW
	span_probe.ambient_color_energy = 0.45
	probe_group.add_child(span_probe)

	# ReflectionProbe 2/2：深渊急流与湿岩底谷 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var rapids_probe := ReflectionProbe.new()
	rapids_probe.name = "ReflectionProbe_GorgeRapids"
	rapids_probe.position = Vector3(GORGE_CENTER_XZ.x, -4.0, GORGE_CENTER_XZ.y)
	rapids_probe.size = Vector3(22.0, 10.0, 48.0)
	rapids_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	rapids_probe.interior = false
	rapids_probe.box_projection = true
	rapids_probe.intensity = rapids_intensity
	rapids_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	rapids_probe.ambient_color = COLOR_COLD_SHADOW
	rapids_probe.ambient_color_energy = 0.42
	probe_group.add_child(rapids_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.45
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 14.0
	env.fog_depth_end = 88.0
	env.fog_density = 0.014
	env.fog_light_color = COLOR_FOG_RAPIDS
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.016 if variant_mode != 2 else 0.028
	env.volumetric_fog_albedo = COLOR_FOG_RAPIDS

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F24"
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
