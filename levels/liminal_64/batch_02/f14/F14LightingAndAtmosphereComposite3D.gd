@tool
class_name F14LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥 (S04-02, 36×24×16m) — 第 07/10 模块：寒月光室外主光、防风煤气灯与深谷云海雾效组合体。
## 严守 Forward+ 预算（纯室外，零 VoxelGI）：投影光源严格 == 2 盏（AbyssMoonKeyLight + BrokenBridgeLanternKey），
## 3 盏无阴影补光 OmniLight3D（2 盏桥拱冷反弹 7.0m + 1 盏水槽暖补 4.5m），深谷云海 Box FogVolume，
## ReflectionProbe == 1 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_MOON_7500K := Color(0.74, 0.85, 1.0)
const COLOR_GAS_2200K := Color(1.0, 0.70, 0.42)
const COLOR_ARCH_COOL_BOUNCE := Color(0.62, 0.78, 0.96)
const COLOR_FOG_ABYSS := Color("#7d95b0")
const COLOR_FOG_CLIMBING := Color("#a8bccf")
const COLOR_COLD_SHADOW := Color(0.11, 0.16, 0.24)

@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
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
	_build_arch_and_channel_fills()
	_build_abyss_cloud_fog_volume()
	_build_reflection_probe()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 1.10
	var lantern_energy: float = 3.0
	var moon_color: Color = COLOR_MOON_7500K

	match variant_mode:
		1: # B_FloodPeakBridgeG2: 溢洪峰值滑桥展开，冷月光与防风灯清晰勾勒桥面
			moon_energy = 1.20
			lantern_energy = 3.3
			moon_color = Color(0.78, 0.88, 1.0)
		2: # C_CollapsedArchVoid: 断拱虚空与浓白雾爬升，冷月光微收
			moon_energy = 0.95
			lantern_energy = 2.6
			moon_color = Color(0.70, 0.82, 0.98)

	# 投影主光 1/2：AbyssMoonKeyLight (DirectionalLight3D, 7500K, rotation=(-48, 30, 0), energy=1.10, shadow=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "AbyssMoonKeyLight"
	moon_key.position = Vector3(18.0, 22.0, 8.0)
	moon_key.rotation_degrees = Vector3(-48.0, 30.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：BrokenBridgeLanternKey (SpotLight3D 位于 (18, 11.5, 11), 2200K, energy=3.0, range=14m, angle=56deg, shadow=true)
	var bridge_key := SpotLight3D.new()
	bridge_key.name = "BrokenBridgeLanternKey"
	bridge_key.position = Vector3(18.0, 11.5, 11.0)
	bridge_key.rotation_degrees = Vector3(-54.0, 0.0, 0.0)
	bridge_key.light_color = COLOR_GAS_2200K
	bridge_key.light_energy = lantern_energy
	bridge_key.spot_range = 14.0
	bridge_key.spot_angle = 56.0
	bridge_key.spot_attenuation = 0.9
	bridge_key.shadow_enabled = true
	bridge_key.shadow_bias = 0.06
	bridge_key.shadow_blur = 1.15
	key_group.add_child(bridge_key)

func _build_arch_and_channel_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "ButtressAndChannelFillLights"
	add_child(fill_group)

	var bounce_energy: float = 1.35
	var channel_energy: float = 1.45
	match variant_mode:
		1:
			bounce_energy = 1.55
			channel_energy = 1.65
		2:
			bounce_energy = 1.15
			channel_energy = 1.20

	# 2 盏桥拱冷反弹 (omni_range=7.0, shadow_enabled=false)
	var arch_specs: Array[Dictionary] = [
		{"name": "Fill_ArchBounce_West", "pos": Vector3(10.0, 6.0, 8.0)},
		{"name": "Fill_ArchBounce_East", "pos": Vector3(26.0, 6.0, 8.0)},
	]
	for s in arch_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_ARCH_COOL_BOUNCE
		omni.light_energy = bounce_energy
		omni.omni_range = 7.0
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 1 盏水槽暖补 (omni_range=4.5, shadow_enabled=false)
	var channel_fill := OmniLight3D.new()
	channel_fill.name = "Fill_GargoyleChannelWarm"
	channel_fill.position = Vector3(18.0, 9.2, 5.5)
	channel_fill.light_color = COLOR_GAS_2200K
	channel_fill.light_energy = channel_energy
	channel_fill.omni_range = 4.5
	channel_fill.omni_attenuation = 1.1
	channel_fill.shadow_enabled = false
	fill_group.add_child(channel_fill)

func _build_abyss_cloud_fog_volume() -> void:
	var fog_density: float = 0.18
	var fog_albedo: Color = COLOR_FOG_ABYSS
	var fog_emission := Color(0.055, 0.075, 0.10)
	var fog_pos := Vector3(18.0, -3.5, 10.0)
	var fog_size := Vector3(36.0, 10.0, 24.0)

	match variant_mode:
		1: # B_FloodPeakBridgeG2
			fog_density = 0.15
			fog_emission = Color(0.05, 0.07, 0.095)
		2: # C_CollapsedArchVoid: 浓白雾沿石墩爬升至 y=2.5m (center_y=-2.5, height=10.0 -> 顶部 y=2.5m)
			fog_density = 0.24
			fog_albedo = COLOR_FOG_CLIMBING
			fog_emission = Color(0.09, 0.115, 0.145)
			fog_pos = Vector3(18.0, -2.5, 10.0)
			fog_size = Vector3(36.0, 10.0, 24.0)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = fog_albedo
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_AbyssCloudSea"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = fog_size
	fog_vol.position = fog_pos
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probe() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var probe_intensity: float = 0.92
	match variant_mode:
		1:
			probe_intensity = 0.98
		2:
			probe_intensity = 0.85

	# ReflectionProbe 1/1：覆盖室外飞扶壁全域 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var ext_probe := ReflectionProbe.new()
	ext_probe.name = "ReflectionProbe_ButtressExterior"
	ext_probe.position = Vector3(18.0, 10.0, 8.0)
	ext_probe.size = Vector3(38.0, 26.0, 22.0)
	ext_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	ext_probe.interior = false
	ext_probe.box_projection = true
	ext_probe.intensity = probe_intensity
	ext_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	ext_probe.ambient_color = COLOR_COLD_SHADOW
	ext_probe.ambient_color_energy = 0.45
	probe_group.add_child(ext_probe)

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
