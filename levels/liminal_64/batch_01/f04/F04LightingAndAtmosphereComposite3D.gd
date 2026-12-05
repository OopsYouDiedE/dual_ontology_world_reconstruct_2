@tool
class_name F04LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F04 · 涡流跌水竖井 (S05-05, 16×28×16m) — 第 07/10 模块：1900 光影色温、井底雾效与反射组合体。
## 严守 Forward+ 预算：投影主光严格 <= 2 盏（井口垂直 7200K 冷月光 + 中层闸室补聚光），
## 5 盏无阴影防潮煤气灯与潭底冷反光 RoomLight3D（螺旋栈道 4 盏 2300K + 潭底 1 盏冷青反光），
## 真实井底 Box FogVolume (12×10×12m)，ReflectionProbe <= 2 个 (UPDATE_ONCE)，SubViewport = 0。

const RoomLightScript := preload("res://world/structure/RoomLight3D.gd")

const COLOR_MOON_7200K := Color(0.76, 0.88, 1.0)
const COLOR_SLUICE_WARM := Color(1.0, 0.78, 0.52)
const COLOR_GAS_2300K := Color(1.0, 0.70, 0.40)
const COLOR_SUMP_CYAN_BOUNCE := Color(0.54, 0.84, 0.90)
const COLOR_FOG_VORTEX := Color(0.604, 0.702, 0.749) # #9ab3bf
const COLOR_COLD_SHADOW := Color(0.114, 0.200, 0.251) # #1d3340

const SHAFT_CENTER_XZ := Vector2(8.0, 8.0)

@export_enum("A_Canonical", "B_HighWaterW3", "C_DrainedSumpW0") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "assembly"

func rebuild() -> void:
	_clear_children()
	_build_key_spot_lights()
	_build_spiral_and_sump_fills()
	_build_sump_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 6.5
	var sluice_energy: float = 2.5
	var moon_color: Color = COLOR_MOON_7200K

	match variant_mode:
		1: # B_HighWaterW3: 高水位反射增强，冷月光更通透
			moon_energy = 7.2
			sluice_energy = 2.9
			moon_color = Color(0.80, 0.91, 1.0)
		2: # C_DrainedSumpW0: 放空浓底雾，压暗井口光以凸显深井雾层
			moon_energy = 5.2
			sluice_energy = 2.2
			moon_color = Color(0.70, 0.84, 0.98)

	# 投影主光 1/2：井口垂直 7200K 冷月光 SpotLight3D (energy=6.5, range=45m, angle=36deg, shadow=true)
	var oculus_moon := SpotLight3D.new()
	oculus_moon.name = "Key_ShaftOculusMoonlight"
	oculus_moon.position = Vector3(SHAFT_CENTER_XZ.x, 23.5, SHAFT_CENTER_XZ.y)
	oculus_moon.rotation_degrees = Vector3(-90.0, 26.0, 0.0)
	oculus_moon.light_color = moon_color
	oculus_moon.light_energy = moon_energy
	oculus_moon.spot_range = 45.0
	oculus_moon.spot_angle = 36.0
	oculus_moon.spot_attenuation = 0.85
	oculus_moon.shadow_enabled = true
	oculus_moon.shadow_bias = 0.06
	oculus_moon.shadow_blur = 1.3
	key_group.add_child(oculus_moon)

	# 投影主光 2/2：中层闸室补聚光 SpotLight3D (energy=2.5, range=18m, shadow=true)
	var sluice_spot := SpotLight3D.new()
	sluice_spot.name = "Key_MidSluiceChamberSpot"
	sluice_spot.position = Vector3(3.2, 8.2, SHAFT_CENTER_XZ.y)
	sluice_spot.rotation_degrees = Vector3(-28.0, -90.0, 0.0)
	sluice_spot.light_color = COLOR_SLUICE_WARM
	sluice_spot.light_energy = sluice_energy
	sluice_spot.spot_range = 18.0
	sluice_spot.spot_angle = 48.0
	sluice_spot.spot_attenuation = 0.95
	sluice_spot.shadow_enabled = true
	sluice_spot.shadow_bias = 0.06
	sluice_spot.shadow_blur = 1.15
	key_group.add_child(sluice_spot)

func _build_spiral_and_sump_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "SpiralAndSumpFillLights"
	add_child(fill_group)

	var gas_energy: float = 1.6
	var bounce_energy: float = 1.4
	var bounce_y: float = -2.2
	match variant_mode:
		1: # B_HighWaterW3: 高水位冷青反光上移并增强
			gas_energy = 1.7
			bounce_energy = 2.0
			bounce_y = 0.6
		2: # C_DrainedSumpW0: 干涸潭底冷反光下沉减弱
			gas_energy = 1.5
			bounce_energy = 1.0
			bounce_y = -3.4

	# 4 盏无阴影螺旋栈道防潮煤气灯 RoomLight3D (2300K, shadow_enabled=false)
	var gas_specs: Array[Dictionary] = [
		{"name": "Lamp_Spiral_E0_North", "pos": Vector3(8.0, 1.8, 2.2)},
		{"name": "Lamp_Spiral_E1_East", "pos": Vector3(13.8, 5.8, 8.0)},
		{"name": "Lamp_Spiral_E2_South", "pos": Vector3(8.0, 9.8, 13.8)},
		{"name": "Lamp_Spiral_E3_West", "pos": Vector3(2.2, 13.8, 8.0)},
	]
	for s in gas_specs:
		var lamp: OmniLight3D = RoomLightScript.new()
		lamp.name = String(s["name"])
		lamp.position = s["pos"]
		lamp.kind = "lamp"
		lamp.light_color = COLOR_GAS_2300K
		lamp.light_energy = gas_energy
		lamp.omni_range = 7.5
		lamp.omni_attenuation = 1.05
		lamp.shadow_enabled = false
		fill_group.add_child(lamp)

	# 第 5 盏无阴影补光：潭底冷青反光 RoomLight3D (shadow_enabled=false)
	var sump_bounce: OmniLight3D = RoomLightScript.new()
	sump_bounce.name = "Fill_SumpCoolCyanBounce"
	sump_bounce.position = Vector3(SHAFT_CENTER_XZ.x, bounce_y, SHAFT_CENTER_XZ.y)
	sump_bounce.kind = "fill"
	sump_bounce.light_color = COLOR_SUMP_CYAN_BOUNCE
	sump_bounce.light_energy = bounce_energy
	sump_bounce.omni_range = 10.0
	sump_bounce.omni_attenuation = 1.0
	sump_bounce.shadow_enabled = false
	fill_group.add_child(sump_bounce)

func _build_sump_fog_volume() -> void:
	var fog_density: float = 0.10
	var fog_emission := Color(0.06, 0.09, 0.11)

	match variant_mode:
		1: # B_HighWaterW3
			fog_density = 0.06
			fog_emission = Color(0.05, 0.08, 0.10)
		2: # C_DrainedSumpW0: 浓底雾
			fog_density = 0.18
			fog_emission = Color(0.11, 0.15, 0.18)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_VORTEX
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_VortexSumpMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(12.0, 10.0, 12.0)
	fog_vol.position = Vector3(SHAFT_CENTER_XZ.x, 0.0, SHAFT_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var sump_intensity: float = 0.90
	var shaft_intensity: float = 0.95
	match variant_mode:
		1: # B_HighWaterW3
			sump_intensity = 1.05
			shaft_intensity = 1.0
		2: # C_DrainedSumpW0
			sump_intensity = 0.78
			shaft_intensity = 0.85

	# ReflectionProbe 1/2：井底潭面与湿岩反射 (UPDATE_ONCE, SubViewport = 0)
	var sump_probe := ReflectionProbe.new()
	sump_probe.name = "ReflectionProbe_SumpBasin"
	sump_probe.position = Vector3(SHAFT_CENTER_XZ.x, -1.0, SHAFT_CENTER_XZ.y)
	sump_probe.size = Vector3(16.0, 14.0, 16.0)
	sump_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	sump_probe.interior = true
	sump_probe.box_projection = true
	sump_probe.intensity = sump_intensity
	sump_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	sump_probe.ambient_color = COLOR_COLD_SHADOW
	sump_probe.ambient_color_energy = 0.45
	probe_group.add_child(sump_probe)

	# ReflectionProbe 2/2：上段竖井与涡流井壁反射 (UPDATE_ONCE, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_VortexShaftUpper"
	upper_probe.position = Vector3(SHAFT_CENTER_XZ.x, 13.0, SHAFT_CENTER_XZ.y)
	upper_probe.size = Vector3(16.0, 16.0, 16.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = shaft_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = Color(0.14, 0.24, 0.31)
	upper_probe.ambient_color_energy = 0.50
	probe_group.add_child(upper_probe)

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
