@tool
class_name F19LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F19 · 双层抛物线铁拱桥 (S01-06, 48×24×16m) — 第 07/10 模块：高空冷月光、桥塔门拱主光与河面水雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（BridgeMoonKeyLight + TowerArchPortalKey），
## 6 盏错位无阴影双层桥面路灯 OmniLight3D（omni_range=8.0, 2500K），桥下河面水雾 Box FogVolume (44×8.5×22m)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_MOON_7200K := Color(0.76, 0.86, 1.0)
const COLOR_GAS_2500K := Color(1.0, 0.78, 0.50)
const COLOR_FOG_ALBEDO := Color("#8399b0")
const COLOR_COLD_SHADOW := Color(0.11, 0.16, 0.24)

@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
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
	_build_deck_streetlamps()
	_build_river_mist_fog_volume()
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
	var portal_energy: float = 3.2
	var moon_color: Color = COLOR_MOON_7200K

	match variant_mode:
		1: # B_MidSpanLiftedD2: 中跨升起 D2，冷月光与桥塔灯清朗通透
			moon_energy = 1.15
			portal_energy = 3.5
			moon_color = Color(0.80, 0.89, 1.0)
		2: # C_ResonanceSnappedHangers: 共振断吊杆，浓河雾压暗主光
			moon_energy = 0.90
			portal_energy = 2.7
			moon_color = Color(0.70, 0.82, 0.98)

	# 投影主光 1/2：BridgeMoonKeyLight (DirectionalLight3D, 7200K, rotation=(-46, 26, 0), energy=1.05, shadow=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "BridgeMoonKeyLight"
	moon_key.position = Vector3(24.0, 22.0, 8.0)
	moon_key.rotation_degrees = Vector3(-46.0, 26.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：TowerArchPortalKey (SpotLight3D 位于 (8, 14.5, 8), 2500K, energy=3.2, range=24m, angle=52deg, shadow=true)
	var portal_key := SpotLight3D.new()
	portal_key.name = "TowerArchPortalKey"
	portal_key.position = Vector3(8.0, 14.5, 8.0)
	portal_key.rotation_degrees = Vector3(-34.0, -90.0, 0.0)
	portal_key.light_color = COLOR_GAS_2500K
	portal_key.light_energy = portal_energy
	portal_key.spot_range = 24.0
	portal_key.spot_angle = 52.0
	portal_key.spot_attenuation = 0.88
	portal_key.shadow_enabled = true
	portal_key.shadow_bias = 0.06
	portal_key.shadow_blur = 1.2
	key_group.add_child(portal_key)

func _build_deck_streetlamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "DeckGasStreetlamps"
	add_child(fill_group)

	var lamp_energy: float = 1.65
	match variant_mode:
		1:
			lamp_energy = 1.8
		2:
			lamp_energy = 1.35

	# 6 盏错位无阴影双层桥面路灯 OmniLight3D (shadow_enabled=false, omni_range=8.0, 2500K)
	var specs: Array[Dictionary] = [
		{"name": "Lamp_UpperDeck_W", "pos": Vector3(12.0, 14.5, 4.2)},
		{"name": "Lamp_UpperDeck_Mid", "pos": Vector3(24.0, 14.5, 11.8)},
		{"name": "Lamp_UpperDeck_E", "pos": Vector3(36.0, 14.5, 4.2)},
		{"name": "Lamp_LowerDeck_W", "pos": Vector3(14.0, 6.5, 11.8)},
		{"name": "Lamp_LowerDeck_Mid", "pos": Vector3(26.0, 6.5, 4.2)},
		{"name": "Lamp_LowerDeck_E", "pos": Vector3(38.0, 6.5, 11.8)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2500K
		omni.light_energy = lamp_energy
		omni.omni_range = 8.0
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_river_mist_fog_volume() -> void:
	var fog_density: float = 0.16
	var fog_emission := Color(0.052, 0.070, 0.092)

	match variant_mode:
		1: # B_MidSpanLiftedD2
			fog_density = 0.13
			fog_emission = Color(0.045, 0.062, 0.082)
		2: # C_ResonanceSnappedHangers
			fog_density = 0.22
			fog_emission = Color(0.082, 0.105, 0.132)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_RiverMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(44.0, 8.5, 22.0)
	fog_vol.position = Vector3(24.0, -3.5, 8.0)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var arch_intensity: float = 0.94
	var gorge_intensity: float = 0.90
	match variant_mode:
		1:
			arch_intensity = 1.0
			gorge_intensity = 0.95
		2:
			arch_intensity = 0.82
			gorge_intensity = 0.80

	# ReflectionProbe 1/2：主铁拱中跨 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var arch_probe := ReflectionProbe.new()
	arch_probe.name = "ReflectionProbe_MainIronArchSpan"
	arch_probe.position = Vector3(24.0, 14.0, 8.0)
	arch_probe.size = Vector3(48.0, 18.0, 18.0)
	arch_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	arch_probe.interior = false
	arch_probe.box_projection = true
	arch_probe.intensity = arch_intensity
	arch_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	arch_probe.ambient_color = COLOR_COLD_SHADOW
	arch_probe.ambient_color_energy = 0.45
	probe_group.add_child(arch_probe)

	# ReflectionProbe 2/2：河谷下层桥面 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var gorge_probe := ReflectionProbe.new()
	gorge_probe.name = "ReflectionProbe_LowerDeckRiverGorge"
	gorge_probe.position = Vector3(24.0, 2.0, 8.0)
	gorge_probe.size = Vector3(48.0, 12.0, 18.0)
	gorge_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	gorge_probe.interior = false
	gorge_probe.box_projection = true
	gorge_probe.intensity = gorge_intensity
	gorge_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	gorge_probe.ambient_color = Color(0.10, 0.16, 0.24)
	gorge_probe.ambient_color_energy = 0.44
	probe_group.add_child(gorge_probe)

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
