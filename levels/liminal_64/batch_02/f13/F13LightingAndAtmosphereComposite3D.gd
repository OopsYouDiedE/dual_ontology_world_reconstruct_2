@tool
class_name F13LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F13 · 木构过山车排架空腔 (S02-07, 48×20×24m) — 第 07/10 模块：单投影高空月光、煤气灯笼与底层地雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 1 盏（TrestleMoonKeyLight DirectionalLight3D，防木撑碎影闪烁），
## 6 盏无阴影错位煤气灯笼 OmniLight3D（omni_range=7.0, 2300K），底层地雾 Box FogVolume (36×6×16m)，
## ReflectionProbe == 1 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_MOON_6700K := Color(0.80, 0.88, 1.0)
const COLOR_LANTERN_2300K := Color(1.0, 0.71, 0.42)
const COLOR_FOG_ALBEDO := Color("#8d9cab")
const COLOR_COLD_SHADOW := Color(0.13, 0.17, 0.23)

@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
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
	_build_single_moon_key_light()
	_build_lantern_fill_lights()
	_build_ground_mist_fog_volume()
	_build_reflection_probe()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_single_moon_key_light() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 1.15
	var moon_color: Color = COLOR_MOON_6700K
	match variant_mode:
		1: # B_RatchetCartAtT4: 棘轮车停高位 T4，月光更清朗
			moon_energy = 1.25
			moon_color = Color(0.83, 0.90, 1.0)
		2: # C_JammedCartBrokenCatwalk: 卡车断栈道，月光微收衬托浓地雾
			moon_energy = 0.95
			moon_color = Color(0.74, 0.84, 0.98)

	# 投影主光 1/1：TrestleMoonKeyLight (DirectionalLight3D, 6700K, energy=1.15, shadow=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "TrestleMoonKeyLight"
	moon_key.position = Vector3(24.0, 18.0, 12.0)
	moon_key.rotation_degrees = Vector3(-52.0, 23.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.2
	key_group.add_child(moon_key)

func _build_lantern_fill_lights() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "GasLanternFillLights"
	add_child(fill_group)

	var lantern_energy: float = 1.65
	match variant_mode:
		1:
			lantern_energy = 1.8
		2:
			lantern_energy = 1.45

	# 6 盏错位无阴影煤气灯笼补光 OmniLight3D (shadow_enabled=false, omni_range=7.0, 2300K)
	var specs: Array[Dictionary] = [
		{"name": "Lantern_Platform_W", "pos": Vector3(8.0, 2.6, 6.0)},
		{"name": "Lantern_Platform_Mid", "pos": Vector3(24.0, 2.6, 18.0)},
		{"name": "Lantern_Platform_E", "pos": Vector3(40.0, 2.6, 6.0)},
		{"name": "Lantern_Catwalk_W", "pos": Vector3(12.0, 7.2, 17.5)},
		{"name": "Lantern_Catwalk_Mid", "pos": Vector3(26.0, 11.2, 6.5)},
		{"name": "Lantern_Catwalk_E", "pos": Vector3(38.0, 7.2, 17.5)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_LANTERN_2300K
		omni.light_energy = lantern_energy
		omni.omni_range = 7.0
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_ground_mist_fog_volume() -> void:
	var fog_density: float = 0.11
	var fog_emission := Color(0.055, 0.07, 0.085)

	match variant_mode:
		1: # B_RatchetCartAtT4
			fog_density = 0.08
			fog_emission = Color(0.045, 0.058, 0.07)
		2: # C_JammedCartBrokenCatwalk
			fog_density = 0.16
			fog_emission = Color(0.085, 0.105, 0.125)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_TrestleGroundMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(36.0, 6.0, 16.0)
	fog_vol.position = Vector3(24.0, 1.5, 12.0)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probe() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var probe_intensity: float = 0.90
	match variant_mode:
		1:
			probe_intensity = 0.96
		2:
			probe_intensity = 0.82

	# ReflectionProbe 1/1：覆盖全排架大厅 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var hall_probe := ReflectionProbe.new()
	hall_probe.name = "ReflectionProbe_TrestleHall"
	hall_probe.position = Vector3(24.0, 9.0, 12.0)
	hall_probe.size = Vector3(48.0, 22.0, 24.0)
	hall_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	hall_probe.interior = true
	hall_probe.box_projection = true
	hall_probe.intensity = probe_intensity
	hall_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	hall_probe.ambient_color = COLOR_COLD_SHADOW
	hall_probe.ambient_color_energy = 0.45
	probe_group.add_child(hall_probe)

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
