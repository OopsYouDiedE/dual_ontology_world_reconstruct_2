@tool
class_name F27LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F27 · 汤普森干船坞阶梯坞壁 (S05-08, X:[0..28], Y:[-8..+8], Z:[0..48]) — 第 07/10 模块：海港寒月光与坞底冷雾组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（6900K 寒月光 DirectionalLight3D 0.95 + 龙门吊 2450K 探照灯 SpotLight3D 34m），
## 无阴影阶壁灯 5 盏（错层 15m 排布, 射程 7.0m），坞底冷雾 Box FogVolume (22×7×44m, #8599ad, A=0.24 / C=0.32)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_MOON_6900K := Color(0.76, 0.86, 1.0)
const COLOR_SEARCHLIGHT_2450K := Color(1.0, 0.78, 0.50)
const COLOR_FOG_DOCK := Color("#8599ad")
const COLOR_COLD_SHADOW := Color("#1e2e42")

const DOCK_CENTER_XZ := Vector2(14.0, 24.0)

@export_enum("A_Canonical", "B_FloodedCaissonG1", "C_CollapsedKeelFlood") var variant_mode: int = 0:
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
	_build_altar_wall_lamps()
	_build_dock_cold_fog_volume()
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

	var moon_energy: float = 0.95
	var search_energy: float = 3.8
	var moon_color: Color = COLOR_MOON_6900K

	match variant_mode:
		1: # B_FloodedCaissonG1: 充水浮架平壁，月光与水面反光清朗
			moon_energy = 1.05
			search_energy = 4.1
			moon_color = Color(0.79, 0.88, 1.0)
		2: # C_CollapsedKeelFlood: 龙骨墩塌毁倒灌浓冷雾，主光微压
			moon_energy = 0.85
			search_energy = 3.2
			moon_color = Color(0.70, 0.82, 0.96)

	# 投影主光 1/2：6900K 寒月光 DirectionalLight3D (energy=0.95, shadow_enabled=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "HarborMoonKeyLight"
	moon_key.position = Vector3(DOCK_CENTER_XZ.x, 8.0, DOCK_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-46.0, 23.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：龙门吊探照灯 SpotLight3D (2450K, range=34m, shadow_enabled=true)
	var search_key := SpotLight3D.new()
	search_key.name = "GantrySearchlightKey"
	search_key.position = Vector3(DOCK_CENTER_XZ.x, 7.6, 20.0)
	search_key.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	search_key.light_color = COLOR_SEARCHLIGHT_2450K
	search_key.light_energy = search_energy
	search_key.spot_range = 34.0
	search_key.spot_angle = 48.0
	search_key.spot_attenuation = 0.86
	search_key.shadow_enabled = true
	search_key.shadow_bias = 0.06
	search_key.shadow_blur = 1.2
	key_group.add_child(search_key)

func _build_altar_wall_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "AltarWallFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.6
	match variant_mode:
		1:
			lamp_energy = 1.75
		2:
			lamp_energy = 1.35

	# 5 盏无阴影阶壁灯（错层 15m 排布, omni_range=7.0m, shadow_enabled=false）
	var specs: Array[Dictionary] = [
		{"name": "Fill_AltarLamp_NW", "pos": Vector3(2.8, 2.2, 9.0)},
		{"name": "Fill_AltarLamp_NE", "pos": Vector3(25.2, -1.8, 16.5)},
		{"name": "Fill_AltarLamp_MidW", "pos": Vector3(2.8, -1.8, 24.0)},
		{"name": "Fill_AltarLamp_SE", "pos": Vector3(25.2, 2.2, 31.5)},
		{"name": "Fill_AltarLamp_SW", "pos": Vector3(2.8, -1.8, 39.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_SEARCHLIGHT_2450K
		omni.light_energy = lamp_energy
		omni.omni_range = 7.0
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_dock_cold_fog_volume() -> void:
	var fog_density: float = 0.24
	var fog_emission := Color(0.052, 0.070, 0.088)

	match variant_mode:
		1: # B_FloodedCaissonG1
			fog_density = 0.20
			fog_emission = Color(0.045, 0.062, 0.08)
		2: # C_CollapsedKeelFlood: 加厚至 0.32
			fog_density = 0.32
			fog_emission = Color(0.082, 0.105, 0.128)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_DOCK
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_DockFloorColdMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(22.0, 7.0, 44.0)
	fog_vol.position = Vector3(DOCK_CENTER_XZ.x, -5.0, DOCK_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var bowl_intensity: float = 0.94
	var sump_intensity: float = 0.92
	match variant_mode:
		1:
			bowl_intensity = 1.0
			sump_intensity = 1.02
		2:
			bowl_intensity = 0.84
			sump_intensity = 0.94

	# ReflectionProbe 1/2：露天干船坞阶梯主槽 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var bowl_probe := ReflectionProbe.new()
	bowl_probe.name = "ReflectionProbe_GravingDockBowl"
	bowl_probe.position = Vector3(DOCK_CENTER_XZ.x, 1.5, DOCK_CENTER_XZ.y)
	bowl_probe.size = Vector3(28.0, 14.0, 48.0)
	bowl_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	bowl_probe.interior = false
	bowl_probe.box_projection = true
	bowl_probe.intensity = bowl_intensity
	bowl_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	bowl_probe.ambient_color = COLOR_COLD_SHADOW
	bowl_probe.ambient_color_energy = 0.45
	probe_group.add_child(bowl_probe)

	# ReflectionProbe 2/2：坞底龙骨墩与湿滑底板 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var sump_probe := ReflectionProbe.new()
	sump_probe.name = "ReflectionProbe_DockFloorSump"
	sump_probe.position = Vector3(DOCK_CENTER_XZ.x, -5.5, DOCK_CENTER_XZ.y)
	sump_probe.size = Vector3(20.0, 6.0, 44.0)
	sump_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	sump_probe.interior = false
	sump_probe.box_projection = true
	sump_probe.intensity = sump_intensity
	sump_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	sump_probe.ambient_color = COLOR_COLD_SHADOW
	sump_probe.ambient_color_energy = 0.42
	probe_group.add_child(sump_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 14.0
	env.fog_depth_end = 86.0
	env.fog_density = 0.014
	env.fog_light_color = COLOR_FOG_DOCK
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.016 if variant_mode != 2 else 0.026
	env.volumetric_fog_albedo = COLOR_FOG_DOCK

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F27"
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
