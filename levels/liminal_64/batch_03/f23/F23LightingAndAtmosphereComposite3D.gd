@tool
class_name F23LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F23 · 林下干涸峡谷与巨树倒木独木桥 (S09-09, X:[0..28], Y:[-8..+12], Z:[0..40]) — 第 07/10 模块：林冠冷月光与干谷沉雾组合体。
## 严守 Forward+ 预算：投影主光严格 == 1 盏（穿透林冠 6600K 冷月光 DirectionalLight3D 0.85，单投影防树影双重穿帮），
## 无阴影补光 4 盏（2 盏桥头 2250K 煤气风灯 5.0m + 2 盏河床冷漫反射 9.0m），
## 干谷沉雾 Box FogVolume (14×7×40m, #839699, A=0.21 / C=0.30)，
## ReflectionProbe == 1 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_MOON_6600K := Color(0.80, 0.89, 1.0)
const COLOR_LANTERN_2250K := Color(1.0, 0.70, 0.40)
const COLOR_RIVERBED_COOL := Color(0.56, 0.74, 0.82)
const COLOR_FOG_CANYON := Color("#839699")
const COLOR_COLD_SHADOW := Color("#1c2e38")

const CANYON_CENTER_XZ := Vector2(14.0, 20.0)

@export_enum("A_Canonical", "B_FlashFloodM2", "C_SnappedLogHollow") var variant_mode: int = 0:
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
	_build_single_canopy_moon_key()
	_build_bridgehead_and_riverbed_fills()
	_build_canyon_mist_fog_volume()
	_build_reflection_probe()
	_build_local_world_environment()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_single_canopy_moon_key() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 0.85
	var moon_color: Color = COLOR_MOON_6600K
	match variant_mode:
		1: # B_FlashFloodM2: 山洪冲刷反光增强
			moon_energy = 0.95
			moon_color = Color(0.83, 0.91, 1.0)
		2: # C_SnappedLogHollow: 断木空腔浓谷雾
			moon_energy = 0.72
			moon_color = Color(0.74, 0.85, 0.96)

	# 投影主光 1/1：穿透林冠 6600K 冷月光 DirectionalLight3D (energy=0.85, shadow_enabled=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "CanopyMoonKeyLight"
	moon_key.position = Vector3(CANYON_CENTER_XZ.x, 12.0, CANYON_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-52.0, 20.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.3
	key_group.add_child(moon_key)

func _build_bridgehead_and_riverbed_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "BridgeheadAndRiverbedFillLights"
	add_child(fill_group)

	var lantern_energy: float = 1.6
	var bounce_energy: float = 1.25
	match variant_mode:
		1:
			lantern_energy = 1.7
			bounce_energy = 1.65
		2:
			lantern_energy = 1.35
			bounce_energy = 0.95

	# 2 盏桥头 2250K 煤气风灯 (omni_range=5.0m, shadow_enabled=false)
	var lantern_specs: Array[Dictionary] = [
		{"name": "Fill_BridgeheadLantern_W", "pos": Vector3(5.5, 4.8, 20.0)},
		{"name": "Fill_BridgeheadLantern_E", "pos": Vector3(22.5, 4.8, 20.0)},
	]
	for s in lantern_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_LANTERN_2250K
		omni.light_energy = lantern_energy
		omni.omni_range = 5.0
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 2 盏河床冷漫反射 (omni_range=9.0m, shadow_enabled=false)
	var bounce_specs: Array[Dictionary] = [
		{"name": "Fill_RiverbedBounce_N", "pos": Vector3(14.0, -4.5, 11.0)},
		{"name": "Fill_RiverbedBounce_S", "pos": Vector3(14.0, -4.5, 29.0)},
	]
	for s in bounce_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_RIVERBED_COOL
		omni.light_energy = bounce_energy
		omni.omni_range = 9.0
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_canyon_mist_fog_volume() -> void:
	var fog_density: float = 0.21
	var fog_emission := Color(0.05, 0.068, 0.072)

	match variant_mode:
		1: # B_FlashFloodM2
			fog_density = 0.18
			fog_emission = Color(0.045, 0.062, 0.068)
		2: # C_SnappedLogHollow: 干谷沉雾加厚至 0.30
			fog_density = 0.30
			fog_emission = Color(0.075, 0.095, 0.102)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_CANYON
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_DryCanyonMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(14.0, 7.0, 40.0)
	fog_vol.position = Vector3(CANYON_CENTER_XZ.x, -1.5, CANYON_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probe() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var probe_intensity: float = 0.90
	match variant_mode:
		1:
			probe_intensity = 0.98
		2:
			probe_intensity = 0.80

	# ReflectionProbe 1/1：覆盖林下峡谷全域 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var canyon_probe := ReflectionProbe.new()
	canyon_probe.name = "ReflectionProbe_ForestedCanyon"
	canyon_probe.position = Vector3(CANYON_CENTER_XZ.x, 2.0, CANYON_CENTER_XZ.y)
	canyon_probe.size = Vector3(28.0, 20.0, 40.0)
	canyon_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	canyon_probe.interior = false
	canyon_probe.box_projection = true
	canyon_probe.intensity = probe_intensity
	canyon_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	canyon_probe.ambient_color = COLOR_COLD_SHADOW
	canyon_probe.ambient_color_energy = 0.44
	probe_group.add_child(canyon_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 9.0
	env.fog_depth_end = 54.0
	env.fog_density = 0.019
	env.fog_light_color = COLOR_FOG_CANYON
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018 if variant_mode != 2 else 0.028
	env.volumetric_fog_albedo = COLOR_FOG_CANYON

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F23"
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
