@tool
class_name F17LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F17 · 同心阶梯露天采石场 (S10-03, 44×44×20m) — 第 07/10 模块：露天冷月光、坑底卷扬机主光与坑底冷雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（QuarryMoonKeyLight + PitWinchKeyLight），
## 5 盏错层无阴影阶台电石灯 OmniLight3D（omni_range=8.0, 2450K），坑底冷雾 Box FogVolume (36×9.5×36m)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_MOON_7000K := Color(0.78, 0.87, 1.0)
const COLOR_CARBIDE_2450K := Color(1.0, 0.78, 0.50)
const COLOR_FOG_ALBEDO := Color("#899db3")
const COLOR_COLD_SHADOW := Color(0.12, 0.17, 0.24)

const QUARRY_CENTER_XZ := Vector2(22.0, 22.0)

@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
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
	_build_bench_carbide_lamps()
	_build_pit_cold_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 1.05
	var winch_energy: float = 3.2
	var moon_color: Color = COLOR_MOON_7000K

	match variant_mode:
		1: # B_FloodedPitBasketQ2: 坑底蓄水吊篮 Q2，月光与水面反射更清亮
			moon_energy = 1.15
			winch_energy = 3.5
			moon_color = Color(0.81, 0.89, 1.0)
		2: # C_AxiomRockslideChute: 滑坡碎石槽态，扬尘雾加重、主光微暗
			moon_energy = 0.92
			winch_energy = 2.8
			moon_color = Color(0.74, 0.83, 0.96)

	# 投影主光 1/2：QuarryMoonKeyLight (DirectionalLight3D, 7000K, rotation=(-46, 24, 0), energy=1.05, shadow=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "QuarryMoonKeyLight"
	moon_key.position = Vector3(QUARRY_CENTER_XZ.x, 18.0, QUARRY_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-46.0, 24.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：PitWinchKeyLight (SpotLight3D 位于 (22, 4, 22), 2450K 电石灯暖光, energy=3.2, range=26m, angle=54deg, shadow=true)
	var winch_key := SpotLight3D.new()
	winch_key.name = "PitWinchKeyLight"
	winch_key.position = Vector3(QUARRY_CENTER_XZ.x, 4.0, QUARRY_CENTER_XZ.y)
	winch_key.rotation_degrees = Vector3(-86.0, -14.0, 0.0)
	winch_key.light_color = COLOR_CARBIDE_2450K
	winch_key.light_energy = winch_energy
	winch_key.spot_range = 26.0
	winch_key.spot_angle = 54.0
	winch_key.spot_attenuation = 0.88
	winch_key.shadow_enabled = true
	winch_key.shadow_bias = 0.06
	winch_key.shadow_blur = 1.2
	key_group.add_child(winch_key)

func _build_bench_carbide_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "BenchCarbideFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.65
	match variant_mode:
		1:
			lamp_energy = 1.8
		2:
			lamp_energy = 1.4

	# 5 盏错层无阴影阶台电石灯 OmniLight3D (shadow_enabled=false, omni_range=8.0, 2450K)
	var specs: Array[Dictionary] = [
		{"name": "Carbide_Bench_Em2_N", "pos": Vector3(22.0, -8.5, 14.0)},
		{"name": "Carbide_Bench_Em1_E", "pos": Vector3(33.0, -4.5, 22.0)},
		{"name": "Carbide_Bench_E0_S", "pos": Vector3(22.0, -0.5, 36.0)},
		{"name": "Carbide_Bench_E1_W", "pos": Vector3(6.5, 3.5, 22.0)},
		{"name": "Carbide_Rim_E2_NE", "pos": Vector3(36.0, 7.5, 8.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_CARBIDE_2450K
		omni.light_energy = lamp_energy
		omni.omni_range = 8.0
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_pit_cold_fog_volume() -> void:
	var fog_density: float = 0.14
	var fog_emission := Color(0.055, 0.072, 0.092)

	match variant_mode:
		1: # B_FloodedPitBasketQ2
			fog_density = 0.11
			fog_emission = Color(0.048, 0.065, 0.085)
		2: # C_AxiomRockslideChute
			fog_density = 0.20
			fog_emission = Color(0.085, 0.105, 0.13)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_PitColdMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(36.0, 9.5, 36.0)
	fog_vol.position = Vector3(QUARRY_CENTER_XZ.x, -6.5, QUARRY_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var bowl_intensity: float = 0.92
	var pool_intensity: float = 0.90
	match variant_mode:
		1:
			bowl_intensity = 0.98
			pool_intensity = 1.05
		2:
			bowl_intensity = 0.82
			pool_intensity = 0.78

	# ReflectionProbe 1/2：露天采石场全坑 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var bowl_probe := ReflectionProbe.new()
	bowl_probe.name = "ReflectionProbe_QuarryBowl"
	bowl_probe.position = Vector3(QUARRY_CENTER_XZ.x, 2.0, QUARRY_CENTER_XZ.y)
	bowl_probe.size = Vector3(44.0, 22.0, 44.0)
	bowl_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	bowl_probe.interior = false
	bowl_probe.box_projection = true
	bowl_probe.intensity = bowl_intensity
	bowl_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	bowl_probe.ambient_color = COLOR_COLD_SHADOW
	bowl_probe.ambient_color_energy = 0.45
	probe_group.add_child(bowl_probe)

	# ReflectionProbe 2/2：坑底水潭与湿岩槽 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var pool_probe := ReflectionProbe.new()
	pool_probe.name = "ReflectionProbe_PitWaterPool"
	pool_probe.position = Vector3(QUARRY_CENTER_XZ.x, -8.0, QUARRY_CENTER_XZ.y)
	pool_probe.size = Vector3(28.0, 8.0, 28.0)
	pool_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	pool_probe.interior = true
	pool_probe.box_projection = true
	pool_probe.intensity = pool_intensity
	pool_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	pool_probe.ambient_color = Color(0.11, 0.16, 0.24)
	pool_probe.ambient_color_energy = 0.42
	probe_group.add_child(pool_probe)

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
