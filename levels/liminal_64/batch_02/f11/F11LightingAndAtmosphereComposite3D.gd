@tool
class_name F11LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂” (S05-04, 24×32×24m) — 第 07/10 模块：暖煤气连拱灯、高窗天光与泵井蒸汽雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（OctagonSkylightKey + RockerBeamKeyLight），
## 6 盏无阴影错层回廊补光 OmniLight3D（omni_range=7.0, 2400K；变体 C 底层青焰微光），
## 泵井蒸汽 Box FogVolume（变体 C 扩至 y=1.5, height=9.0m），ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_SKY_6500K := Color(0.86, 0.91, 1.0)
const COLOR_GAS_2400K := Color(1.0, 0.76, 0.48)
const COLOR_CYAN_FLAME := Color(0.32, 0.88, 0.94)
const COLOR_FOG_STEAM := Color("#9ea8b0")
const COLOR_FOG_SCALDING := Color("#b8c4cc")
const COLOR_COLD_SHADOW := Color(0.14, 0.19, 0.25)

const HALL_CENTER_XZ := Vector2(12.0, 16.0)

@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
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
	_build_gallery_fill_lights()
	_build_pump_steam_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var skylight_energy: float = 5.4
	var rocker_energy: float = 3.2
	var skylight_color: Color = COLOR_SKY_6500K

	match variant_mode:
		1: # B_FullPumpWaterW3: 满水泵压运行，天光与摇臂照明清朗
			skylight_energy = 6.0
			rocker_energy = 3.5
			skylight_color = Color(0.88, 0.93, 1.0)
		2: # C_CyanFlameValveBlast: 青焰泄压喷发，天光压暗以衬托底层青焰与滚烫白雾
			skylight_energy = 4.2
			rocker_energy = 2.8
			skylight_color = Color(0.76, 0.86, 0.96)

	# 投影主光 1/2：OctagonSkylightKey (6500K 冷天光垂直照向中央阀轮与摇臂, range=32m, angle=48deg, shadow=true)
	var skylight_key := SpotLight3D.new()
	skylight_key.name = "OctagonSkylightKey"
	skylight_key.position = Vector3(HALL_CENTER_XZ.x, 18.0, HALL_CENTER_XZ.y)
	skylight_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	skylight_key.light_color = skylight_color
	skylight_key.light_energy = skylight_energy
	skylight_key.spot_range = 32.0
	skylight_key.spot_angle = 48.0
	skylight_key.spot_attenuation = 0.85
	skylight_key.shadow_enabled = true
	skylight_key.shadow_bias = 0.06
	skylight_key.shadow_blur = 1.25
	key_group.add_child(skylight_key)

	# 投影主光 2/2：RockerBeamKeyLight (2400K 暖煤气壁灯光照向主摇臂与连拱, energy=3.2, range=18m, angle=58deg, shadow=true)
	var rocker_key := SpotLight3D.new()
	rocker_key.name = "RockerBeamKeyLight"
	rocker_key.position = Vector3(HALL_CENTER_XZ.x, 11.5, 22.0)
	rocker_key.rotation_degrees = Vector3(-36.0, 0.0, 0.0)
	rocker_key.light_color = COLOR_GAS_2400K
	rocker_key.light_energy = rocker_energy
	rocker_key.spot_range = 18.0
	rocker_key.spot_angle = 58.0
	rocker_key.spot_attenuation = 0.9
	rocker_key.shadow_enabled = true
	rocker_key.shadow_bias = 0.06
	rocker_key.shadow_blur = 1.15
	key_group.add_child(rocker_key)

func _build_gallery_fill_lights() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "GalleryFillLights"
	add_child(fill_group)

	# 6 盏错层无阴影回廊补光 OmniLight3D (shadow_enabled=false, omni_range=7.0, 2400K；变体 C 底层加入青焰微光)
	var specs: Array[Dictionary] = [
		{"name": "Fill_PitLower_W", "pos": Vector3(6.5, -1.6, 12.0), "lower": true},
		{"name": "Fill_PitLower_E", "pos": Vector3(17.5, -1.6, 20.0), "lower": true},
		{"name": "Fill_Gallery_E0_NW", "pos": Vector3(4.5, 2.8, 9.0), "lower": false},
		{"name": "Fill_Gallery_E0_SE", "pos": Vector3(19.5, 2.8, 23.0), "lower": false},
		{"name": "Fill_Arcade_E1_NE", "pos": Vector3(19.5, 7.2, 9.0), "lower": false},
		{"name": "Fill_Arcade_E2_SW", "pos": Vector3(4.5, 11.2, 23.0), "lower": false},
	]

	for s in specs:
		var is_lower: bool = bool(s["lower"])
		var col: Color = COLOR_GAS_2400K
		var energy: float = 1.65

		if variant_mode == 2 and is_lower:
			col = COLOR_CYAN_FLAME
			energy = 2.2
		elif variant_mode == 1:
			energy = 1.8

		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = col
		omni.light_energy = energy
		omni.omni_range = 7.0
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_pump_steam_fog_volume() -> void:
	var fog_density: float = 0.14
	var fog_albedo: Color = COLOR_FOG_STEAM
	var fog_emission := Color(0.06, 0.07, 0.08)
	var fog_pos := Vector3(HALL_CENTER_XZ.x, -1.0, HALL_CENTER_XZ.y)
	var fog_size := Vector3(14.0, 5.5, 14.0)

	match variant_mode:
		1: # B_FullPumpWaterW3
			fog_density = 0.10
			fog_emission = Color(0.05, 0.06, 0.07)
		2: # C_CyanFlameValveBlast: 滚烫白雾扩大淹没下两层 (y=1.5, height=9.0m)
			fog_density = 0.19
			fog_albedo = COLOR_FOG_SCALDING
			fog_emission = Color(0.09, 0.13, 0.15)
			fog_pos = Vector3(HALL_CENTER_XZ.x, 1.5, HALL_CENTER_XZ.y)
			fog_size = Vector3(16.0, 9.0, 16.0)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = fog_albedo
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_PumpWellSteam"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = fog_size
	fog_vol.position = fog_pos
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var atrium_intensity: float = 0.92
	var pit_intensity: float = 0.88
	match variant_mode:
		1:
			atrium_intensity = 0.98
			pit_intensity = 1.0
		2:
			atrium_intensity = 0.84
			pit_intensity = 0.92

	# ReflectionProbe 1/2：中央铸铁中庭 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var atrium_probe := ReflectionProbe.new()
	atrium_probe.name = "ReflectionProbe_CastIronAtrium"
	atrium_probe.position = Vector3(HALL_CENTER_XZ.x, 9.0, HALL_CENTER_XZ.y)
	atrium_probe.size = Vector3(24.0, 20.0, 30.0)
	atrium_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	atrium_probe.interior = true
	atrium_probe.box_projection = true
	atrium_probe.intensity = atrium_intensity
	atrium_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	atrium_probe.ambient_color = COLOR_COLD_SHADOW
	atrium_probe.ambient_color_energy = 0.48
	probe_group.add_child(atrium_probe)

	# ReflectionProbe 2/2：泵坑湿井 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var pit_probe := ReflectionProbe.new()
	pit_probe.name = "ReflectionProbe_PumpPitWell"
	pit_probe.position = Vector3(HALL_CENTER_XZ.x, -2.0, HALL_CENTER_XZ.y)
	pit_probe.size = Vector3(18.0, 7.0, 22.0)
	pit_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	pit_probe.interior = true
	pit_probe.box_projection = true
	pit_probe.intensity = pit_intensity
	pit_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	pit_probe.ambient_color = Color(0.12, 0.18, 0.24)
	pit_probe.ambient_color_energy = 0.42
	probe_group.add_child(pit_probe)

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
