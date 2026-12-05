@tool
class_name F10LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道 (S04-01, 36×24×20m) — 第 07/10 模块：冷月光主光、暗廊提灯与中殿光柱雾效组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（ClerestoryMoonKeyLight + WalkwayEndKeyLight），
## 4 盏无阴影暗廊与地穴补光 OmniLight3D（omni_range=6.5, 2250K），中殿光柱 Box FogVolume (26×14×10m)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_MOON_7100K := Color(0.76, 0.86, 1.0)
const COLOR_LANTERN_2250K := Color(1.0, 0.72, 0.44)
const COLOR_FOG_ALBEDO := Color("#8da4c4")
const COLOR_COLD_SHADOW := Color(0.12, 0.17, 0.25)

@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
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
	_build_triforium_fill_lights()
	_build_nave_lightshaft_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 3.8
	var walkway_energy: float = 2.6
	var moon_color: Color = COLOR_MOON_7100K

	match variant_mode:
		1: # B_OrganPressureBayAdvance: 管风琴风压推进，冷暖对照更鲜明
			moon_energy = 4.2
			walkway_energy = 2.9
			moon_color = Color(0.79, 0.88, 1.0)
		2: # C_HourlyTraceryRift: 整点花窗裂隙，冷月光束斜切强化
			moon_energy = 4.6
			walkway_energy = 2.2
			moon_color = Color(0.72, 0.84, 1.0)

	# 投影主光 1/2：ClerestoryMoonKeyLight (7100K 冷月光斜向 27° 切过中殿, energy=3.8, range=30m, angle=48deg, shadow=true)
	var moon_key := SpotLight3D.new()
	moon_key.name = "ClerestoryMoonKeyLight"
	moon_key.position = Vector3(18.0, 17.5, 16.5)
	moon_key.rotation_degrees = Vector3(-63.0, 27.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.spot_range = 30.0
	moon_key.spot_angle = 48.0
	moon_key.spot_attenuation = 0.85
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.06
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：WalkwayEndKeyLight (2250K 暖提灯光照向高窗检修道与吊篮桥, energy=2.6, range=16m, angle=52deg, shadow=true)
	var walkway_key := SpotLight3D.new()
	walkway_key.name = "WalkwayEndKeyLight"
	walkway_key.position = Vector3(31.0, 13.5, 10.0)
	walkway_key.rotation_degrees = Vector3(-34.0, 90.0, 0.0)
	walkway_key.light_color = COLOR_LANTERN_2250K
	walkway_key.light_energy = walkway_energy
	walkway_key.spot_range = 16.0
	walkway_key.spot_angle = 52.0
	walkway_key.spot_attenuation = 0.9
	walkway_key.shadow_enabled = true
	walkway_key.shadow_bias = 0.06
	walkway_key.shadow_blur = 1.15
	key_group.add_child(walkway_key)

func _build_triforium_fill_lights() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "TriforiumAndCryptFillLights"
	add_child(fill_group)

	var fill_energy: float = 1.5
	match variant_mode:
		1: # B_OrganPressureBayAdvance
			fill_energy = 1.75
		2: # C_HourlyTraceryRift
			fill_energy = 1.2

	# 4 盏错位无阴影暗廊与地穴补光 OmniLight3D (shadow_enabled=false, omni_range=6.5, 2250K)
	var specs: Array[Dictionary] = [
		{"name": "Fill_Triforium_North_W", "pos": Vector3(11.0, 6.4, 2.6)},
		{"name": "Fill_Triforium_South_E", "pos": Vector3(25.0, 6.4, 17.4)},
		{"name": "Fill_Crypt_Center_W", "pos": Vector3(12.0, -1.6, 10.0)},
		{"name": "Fill_Crypt_Center_E", "pos": Vector3(24.0, -1.6, 10.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_LANTERN_2250K
		omni.light_energy = fill_energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_nave_lightshaft_fog_volume() -> void:
	var fog_density: float = 0.07
	var fog_emission := Color(0.055, 0.075, 0.105)

	match variant_mode:
		1: # B_OrganPressureBayAdvance
			fog_density = 0.055
			fog_emission = Color(0.045, 0.065, 0.09)
		2: # C_HourlyTraceryRift
			fog_density = 0.12
			fog_emission = Color(0.085, 0.115, 0.155)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_NaveLightshaft"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(26.0, 14.0, 10.0)
	fog_vol.position = Vector3(18.0, 9.0, 10.0)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var nave_intensity: float = 0.92
	var crypt_intensity: float = 0.80
	match variant_mode:
		1:
			nave_intensity = 0.98
			crypt_intensity = 0.85
		2:
			nave_intensity = 0.86
			crypt_intensity = 0.72

	# ReflectionProbe 1/2：哥特中殿高挑空腔 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var nave_probe := ReflectionProbe.new()
	nave_probe.name = "ReflectionProbe_GothicNave"
	nave_probe.position = Vector3(18.0, 10.0, 10.0)
	nave_probe.size = Vector3(34.0, 20.0, 18.0)
	nave_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	nave_probe.interior = true
	nave_probe.box_projection = true
	nave_probe.intensity = nave_intensity
	nave_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	nave_probe.ambient_color = COLOR_COLD_SHADOW
	nave_probe.ambient_color_energy = 0.46
	probe_group.add_child(nave_probe)

	# ReflectionProbe 2/2：地穴与三叶拱暗廊 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var crypt_probe := ReflectionProbe.new()
	crypt_probe.name = "ReflectionProbe_CryptAndTriforium"
	crypt_probe.position = Vector3(18.0, 1.0, 10.0)
	crypt_probe.size = Vector3(34.0, 10.0, 20.0)
	crypt_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	crypt_probe.interior = true
	crypt_probe.box_projection = true
	crypt_probe.intensity = crypt_intensity
	crypt_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	crypt_probe.ambient_color = Color(0.11, 0.14, 0.19)
	crypt_probe.ambient_color_energy = 0.40
	probe_group.add_child(crypt_probe)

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
