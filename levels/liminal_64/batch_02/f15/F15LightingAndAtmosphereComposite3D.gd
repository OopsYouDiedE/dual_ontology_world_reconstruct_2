@tool
class_name F15LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F15 · 爱丁堡叠层坡地石屋 (S07-01, 24×28×24m) — 第 07/10 模块：窄巷煤气街灯、狭缝月光与煤烟薄雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（CloseCornerLampKey + UpperArchMoonKey），
## 5 盏无阴影错阶窗格门洞补光 OmniLight3D（omni_range=5.5, 2500K），坡底煤烟薄雾 Box FogVolume (16×8×26m)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_GAS_2500K := Color(1.0, 0.78, 0.50)
const COLOR_MOON_6400K := Color(0.82, 0.89, 1.0)
const COLOR_FOG_SOOT := Color("#8e949c")
const COLOR_COLD_SHADOW := Color(0.14, 0.17, 0.22)

@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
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
	_build_window_and_doorway_fills()
	_build_coal_smoke_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var corner_energy: float = 3.2
	var moon_energy: float = 2.8
	var moon_color: Color = COLOR_MOON_6400K

	match variant_mode:
		1: # B_FloodPeakFloatingBridge: 洪峰浮桥态，水面反光令街灯与月光更清晰
			corner_energy = 3.5
			moon_energy = 3.2
			moon_color = Color(0.85, 0.91, 1.0)
		2: # C_DoubleLoopCellarCut: 地窖双环切断，浓煤烟压暗主光
			corner_energy = 2.8
			moon_energy = 2.3
			moon_color = Color(0.76, 0.84, 0.96)

	# 投影主光 1/2：CloseCornerLampKey (2500K 暖煤气街灯照亮跨巷石拱桥与下街窄巷, energy=3.2, range=16m, angle=58deg, shadow=true)
	var corner_key := SpotLight3D.new()
	corner_key.name = "CloseCornerLampKey"
	corner_key.position = Vector3(12.0, 5.2, 8.0)
	corner_key.rotation_degrees = Vector3(-56.0, 0.0, 0.0)
	corner_key.light_color = COLOR_GAS_2500K
	corner_key.light_energy = corner_energy
	corner_key.spot_range = 16.0
	corner_key.spot_angle = 58.0
	corner_key.spot_attenuation = 0.9
	corner_key.shadow_enabled = true
	corner_key.shadow_bias = 0.06
	corner_key.shadow_blur = 1.15
	key_group.add_child(corner_key)

	# 投影主光 2/2：UpperArchMoonKey (6400K 冷月光沿 19° 狭缝倾角洒向坡顶石桥与石巷, energy=2.8, range=24m, angle=50deg, shadow=true)
	var moon_key := SpotLight3D.new()
	moon_key.name = "UpperArchMoonKey"
	moon_key.position = Vector3(12.0, 15.0, 18.0)
	moon_key.rotation_degrees = Vector3(-71.0, 19.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.spot_range = 24.0
	moon_key.spot_angle = 50.0
	moon_key.spot_attenuation = 0.85
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.06
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

func _build_window_and_doorway_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "WindowAndDoorwayFillLights"
	add_child(fill_group)

	var fill_energy: float = 1.5
	match variant_mode:
		1:
			fill_energy = 1.65
		2:
			fill_energy = 1.3

	# 5 盏错阶无阴影窗格门洞补光 OmniLight3D (shadow_enabled=false, omni_range=5.5, 2500K)
	var specs: Array[Dictionary] = [
		{"name": "Fill_CellarDoor_Em1_W", "pos": Vector3(6.5, -1.6, 6.0)},
		{"name": "Fill_LowerClose_E0_E", "pos": Vector3(17.5, 2.2, 10.0)},
		{"name": "Fill_MidWynd_E1_W", "pos": Vector3(6.5, 6.2, 14.0)},
		{"name": "Fill_UpperBridge_E2_E", "pos": Vector3(17.5, 10.2, 18.0)},
		{"name": "Fill_GableWindow_E3_W", "pos": Vector3(7.0, 14.2, 20.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2500K
		omni.light_energy = fill_energy
		omni.omni_range = 5.5
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_coal_smoke_fog_volume() -> void:
	var fog_density: float = 0.14
	var fog_emission := Color(0.055, 0.06, 0.068)

	match variant_mode:
		1: # B_FloodPeakFloatingBridge
			fog_density = 0.11
			fog_emission = Color(0.045, 0.052, 0.06)
		2: # C_DoubleLoopCellarCut
			fog_density = 0.19
			fog_emission = Color(0.08, 0.088, 0.098)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_SOOT
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_LowerSlopeCoalSmoke"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(16.0, 8.0, 26.0)
	fog_vol.position = Vector3(12.0, -1.5, 12.0)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var upper_intensity: float = 0.92
	var lower_intensity: float = 0.85
	match variant_mode:
		1:
			upper_intensity = 0.98
			lower_intensity = 0.96
		2:
			upper_intensity = 0.82
			lower_intensity = 0.76

	# ReflectionProbe 1/2：上街石桥与高坡石屋 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_UpperStoneBridge"
	upper_probe.position = Vector3(12.0, 11.0, 16.0)
	upper_probe.size = Vector3(24.0, 14.0, 20.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = false
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = COLOR_COLD_SHADOW
	upper_probe.ambient_color_energy = 0.45
	probe_group.add_child(upper_probe)

	# ReflectionProbe 2/2：下街覆顶暗巷与地窖 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_LowerCoveredClose"
	lower_probe.position = Vector3(12.0, -1.0, 10.0)
	lower_probe.size = Vector3(22.0, 10.0, 22.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = Color(0.12, 0.14, 0.18)
	lower_probe.ambient_color_energy = 0.42
	probe_group.add_child(lower_probe)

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
