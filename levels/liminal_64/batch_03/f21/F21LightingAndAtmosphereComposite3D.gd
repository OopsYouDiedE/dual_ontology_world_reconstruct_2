@tool
class_name F21LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F21 · 重型铸造厂与三轴桥式行车厅 (S06-05, X:[0..24], Y:[-4..+16], Z:[0..48]) — 第 07/10 模块：光影与热烟雾效组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（行车工作 2200K 暖弧光 28m + 冲天炉浇注口 18m），
## 无阴影补光 5 盏（4 盏排架壁灯 6.5m + 1 盏 6300K 天窗冷补 7.0m），
## 热烟尘光束 Box FogVolume (20×10×26m, #a3968c, density=0.22)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_ARC_2200K := Color(1.0, 0.70, 0.40)
const COLOR_CUPOLA_EMBER := Color(1.0, 0.60, 0.30)
const COLOR_BLUE_FLAME := Color(0.38, 0.84, 0.96)
const COLOR_SKY_6300K := Color(0.84, 0.90, 1.0)
const COLOR_FOG_SMOKE := Color("#a3968c")
const COLOR_FOG_QUENCH := Color("#9aa8b2")
const COLOR_FOG_BLUEGREY := Color("#7e8e9c")
const COLOR_COLD_SHADOW := Color("#1d2a3d")

const HALL_CENTER_XZ := Vector2(12.0, 24.0)

@export_enum("A_Canonical", "B_QuenchDropX3", "C_BlueFlameBlastJam") var variant_mode: int = 0:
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
	_build_bay_and_skylight_fills()
	_build_hot_smoke_fog_volume()
	_build_reflection_probes()
	_build_local_world_environment()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var crane_energy: float = 4.2
	var cupola_energy: float = 3.4
	var cupola_color: Color = COLOR_CUPOLA_EMBER
	var crane_z: float = 24.0

	match variant_mode:
		1: # B_QuenchDropX3: 行车移至淬火池上方 X3
			crane_energy = 4.5
			cupola_energy = 3.2
			crane_z = 34.0
		2: # C_BlueFlameBlastJam: 青焰鼓风卡死态
			crane_energy = 3.5
			cupola_energy = 3.8
			cupola_color = COLOR_BLUE_FLAME
			crane_z = 18.0

	# 投影主光 1/2：行车工作 SpotLight3D (2200K 暖弧光, range=28m, shadow_enabled=true)
	var crane_key := SpotLight3D.new()
	crane_key.name = "CraneWorkArcKey"
	crane_key.position = Vector3(HALL_CENTER_XZ.x, 12.8, crane_z)
	crane_key.rotation_degrees = Vector3(-84.0, 0.0, 0.0)
	crane_key.light_color = COLOR_ARC_2200K
	crane_key.light_energy = crane_energy
	crane_key.spot_range = 28.0
	crane_key.spot_angle = 52.0
	crane_key.spot_attenuation = 0.88
	crane_key.shadow_enabled = true
	crane_key.shadow_bias = 0.06
	crane_key.shadow_blur = 1.2
	key_group.add_child(crane_key)

	# 投影主光 2/2：冲天炉浇注口 SpotLight3D (range=18m, shadow_enabled=true)
	var cupola_key := SpotLight3D.new()
	cupola_key.name = "CupolaSpoutKey"
	cupola_key.position = Vector3(6.0, 5.5, 14.0)
	cupola_key.rotation_degrees = Vector3(-38.0, -72.0, 0.0)
	cupola_key.light_color = cupola_color
	cupola_key.light_energy = cupola_energy
	cupola_key.spot_range = 18.0
	cupola_key.spot_angle = 50.0
	cupola_key.spot_attenuation = 0.9
	cupola_key.shadow_enabled = true
	cupola_key.shadow_bias = 0.06
	cupola_key.shadow_blur = 1.15
	key_group.add_child(cupola_key)

func _build_bay_and_skylight_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "BayAndSkylightFillLights"
	add_child(fill_group)

	var bay_energy: float = 1.65
	var sky_energy: float = 1.5
	match variant_mode:
		1:
			bay_energy = 1.75
			sky_energy = 1.7
		2:
			bay_energy = 1.35
			sky_energy = 1.25

	# 4 盏排架壁灯 (omni_range=6.5m, 2200K, shadow_enabled=false)
	var bay_specs: Array[Dictionary] = [
		{"name": "Fill_BayWall_NW", "pos": Vector3(2.8, 5.2, 12.0)},
		{"name": "Fill_BayWall_NE", "pos": Vector3(21.2, 5.2, 18.0)},
		{"name": "Fill_BayWall_SW", "pos": Vector3(2.8, 5.2, 30.0)},
		{"name": "Fill_BayWall_SE", "pos": Vector3(21.2, 5.2, 36.0)},
	]
	for s in bay_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_ARC_2200K
		omni.light_energy = bay_energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 第 5 盏：6300K 天窗天光冷补 (omni_range=7.0m, shadow_enabled=false)
	var sky_fill := OmniLight3D.new()
	sky_fill.name = "Fill_SawtoothSkylightCool"
	sky_fill.position = Vector3(HALL_CENTER_XZ.x, 11.5, HALL_CENTER_XZ.y)
	sky_fill.light_color = COLOR_SKY_6300K
	sky_fill.light_energy = sky_energy
	sky_fill.omni_range = 7.0
	sky_fill.omni_attenuation = 1.05
	sky_fill.shadow_enabled = false
	fill_group.add_child(sky_fill)

func _build_hot_smoke_fog_volume() -> void:
	var fog_density: float = 0.22
	var fog_albedo: Color = COLOR_FOG_SMOKE
	var fog_emission := Color(0.068, 0.062, 0.056)
	var fog_pos := Vector3(HALL_CENTER_XZ.x, 9.0, HALL_CENTER_XZ.y)

	match variant_mode:
		1: # B_QuenchDropX3: 淬火池水汽加强并略下沉向南偏移
			fog_density = 0.26
			fog_albedo = COLOR_FOG_QUENCH
			fog_emission = Color(0.065, 0.075, 0.085)
			fog_pos = Vector3(HALL_CENTER_XZ.x, 7.5, 28.0)
		2: # C_BlueFlameBlastJam: 偏冷青灰烟尘
			fog_density = 0.28
			fog_albedo = COLOR_FOG_BLUEGREY
			fog_emission = Color(0.055, 0.078, 0.095)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = fog_albedo
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_HotSmokeDust"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(20.0, 10.0, 26.0)
	fog_vol.position = fog_pos
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var hall_intensity: float = 0.92
	var pit_intensity: float = 0.86
	match variant_mode:
		1:
			hall_intensity = 0.96
			pit_intensity = 0.98
		2:
			hall_intensity = 0.82
			pit_intensity = 0.88

	# ReflectionProbe 1/2：主行车铸造厅 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var hall_probe := ReflectionProbe.new()
	hall_probe.name = "ReflectionProbe_FoundryMainHall"
	hall_probe.position = Vector3(HALL_CENTER_XZ.x, 8.0, HALL_CENTER_XZ.y)
	hall_probe.size = Vector3(24.0, 16.0, 48.0)
	hall_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	hall_probe.interior = true
	hall_probe.box_projection = true
	hall_probe.intensity = hall_intensity
	hall_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	hall_probe.ambient_color = COLOR_COLD_SHADOW
	hall_probe.ambient_color_energy = 0.45
	probe_group.add_child(hall_probe)

	# ReflectionProbe 2/2：下沉浇铸与淬火坑 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var pit_probe := ReflectionProbe.new()
	pit_probe.name = "ReflectionProbe_CastingPitLower"
	pit_probe.position = Vector3(HALL_CENTER_XZ.x, -1.5, HALL_CENTER_XZ.y)
	pit_probe.size = Vector3(20.0, 6.0, 40.0)
	pit_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	pit_probe.interior = true
	pit_probe.box_projection = true
	pit_probe.intensity = pit_intensity
	pit_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	pit_probe.ambient_color = COLOR_COLD_SHADOW
	pit_probe.ambient_color_energy = 0.40
	probe_group.add_child(pit_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 7.0
	env.fog_depth_end = 42.0
	env.fog_density = 0.023
	env.fog_light_color = COLOR_FOG_SMOKE if variant_mode == 0 else (COLOR_FOG_QUENCH if variant_mode == 1 else COLOR_FOG_BLUEGREY)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018 if variant_mode == 0 else 0.025
	env.volumetric_fog_albedo = env.fog_light_color

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F21"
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
