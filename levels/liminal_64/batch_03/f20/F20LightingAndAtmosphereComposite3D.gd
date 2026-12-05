@tool
class_name F20LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F20 · 巴顿平旋渡槽与安德顿升船机 (S05-10, X:[0..28], Y:[-4..+16], Z:[0..44]) — 第 07/10 模块：光影与大气雾效组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（控制塔 2450K 暖煤气光 26m + 承船厢顶 20m），
## 无阴影补光 5 盏（3 盏护岸暖补光 6.5m + 2 盏水面 6800K 冷月光反光 8.0m），
## 运河水汽 Box FogVolume (28×6×28m, #8fa4b5, A=0.20 / B=0.16 / C=0.32)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_GAS_2450K := Color(1.0, 0.77, 0.49)
const COLOR_MOON_6800K := Color(0.80, 0.89, 1.0)
const COLOR_FOG_CANAL := Color("#8fa4b5")
const COLOR_COLD_SHADOW := Color("#213347")

const AQUEDUCT_CENTER_XZ := Vector2(14.0, 22.0)

@export_enum("A_Canonical", "B_SwungOpenSW1", "C_Jammed45HalfSwing") var variant_mode: int = 0:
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
	_build_embankment_and_water_fills()
	_build_canal_mist_fog_volume()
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

	var tower_energy: float = 3.8
	var caisson_energy: float = 3.2
	var tower_yaw: float = 0.0

	match variant_mode:
		1: # B_SwungOpenSW1: 平旋开启 90°，控制塔主光随槽转向
			tower_energy = 4.1
			caisson_energy = 3.5
			tower_yaw = 90.0
		2: # C_Jammed45HalfSwing: 45° 半旋卡死浓雾态
			tower_energy = 3.3
			caisson_energy = 2.7
			tower_yaw = 45.0

	# 投影主光 1/2：控制塔 SpotLight3D (2450K 暖煤气光, range=26m, shadow_enabled=true)
	var tower_key := SpotLight3D.new()
	tower_key.name = "ControlTowerGasKey"
	tower_key.position = Vector3(AQUEDUCT_CENTER_XZ.x, 14.5, AQUEDUCT_CENTER_XZ.y)
	tower_key.rotation_degrees = Vector3(-58.0, tower_yaw, 0.0)
	tower_key.light_color = COLOR_GAS_2450K
	tower_key.light_energy = tower_energy
	tower_key.spot_range = 26.0
	tower_key.spot_angle = 52.0
	tower_key.spot_attenuation = 0.88
	tower_key.shadow_enabled = true
	tower_key.shadow_bias = 0.06
	tower_key.shadow_blur = 1.2
	key_group.add_child(tower_key)

	# 投影主光 2/2：承船厢顶 SpotLight3D (range=20m, shadow_enabled=true)
	var caisson_key := SpotLight3D.new()
	caisson_key.name = "BoatLiftCaissonKey"
	caisson_key.position = Vector3(AQUEDUCT_CENTER_XZ.x, 11.2, 10.0)
	caisson_key.rotation_degrees = Vector3(-78.0, 20.0, 0.0)
	caisson_key.light_color = COLOR_MOON_6800K
	caisson_key.light_energy = caisson_energy
	caisson_key.spot_range = 20.0
	caisson_key.spot_angle = 48.0
	caisson_key.spot_attenuation = 0.9
	caisson_key.shadow_enabled = true
	caisson_key.shadow_bias = 0.06
	caisson_key.shadow_blur = 1.2
	key_group.add_child(caisson_key)

func _build_embankment_and_water_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "EmbankmentAndWaterFillLights"
	add_child(fill_group)

	var warm_energy: float = 1.6
	var water_energy: float = 1.4
	match variant_mode:
		1:
			warm_energy = 1.75
			water_energy = 1.65
		2:
			warm_energy = 1.4
			water_energy = 1.15

	# 3 盏护岸暖补光 (2450K, omni_range=6.5m, shadow_enabled=false)
	var bank_specs: Array[Dictionary] = [
		{"name": "Fill_Embankment_North", "pos": Vector3(6.0, 4.2, 6.0)},
		{"name": "Fill_Embankment_West", "pos": Vector3(3.5, 4.2, 22.0)},
		{"name": "Fill_Embankment_South", "pos": Vector3(22.0, 4.2, 38.0)},
	]
	for s in bank_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2450K
		omni.light_energy = warm_energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 2 盏水面冷月光反光 (6800K, omni_range=8.0m, shadow_enabled=false)
	var water_specs: Array[Dictionary] = [
		{"name": "Fill_CanalMoonBounce_Upper", "pos": Vector3(14.0, 5.2, 16.0)},
		{"name": "Fill_CanalMoonBounce_Lower", "pos": Vector3(14.0, -1.2, 30.0)},
	]
	for s in water_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_MOON_6800K
		omni.light_energy = water_energy
		omni.omni_range = 8.0
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_canal_mist_fog_volume() -> void:
	var fog_density: float = 0.20
	var fog_emission := Color(0.055, 0.072, 0.088)

	match variant_mode:
		1: # B_SwungOpenSW1
			fog_density = 0.16
			fog_emission = Color(0.048, 0.064, 0.078)
		2: # C_Jammed45HalfSwing: 浓雾加厚至 0.32
			fog_density = 0.32
			fog_emission = Color(0.095, 0.118, 0.142)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_CANAL
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_CanalSteamMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(28.0, 6.0, 28.0)
	fog_vol.position = Vector3(AQUEDUCT_CENTER_XZ.x, 0.5, AQUEDUCT_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var upper_intensity: float = 0.94
	var lower_intensity: float = 0.92
	match variant_mode:
		1:
			upper_intensity = 1.0
			lower_intensity = 0.98
		2:
			upper_intensity = 0.84
			lower_intensity = 0.86

	# ReflectionProbe 1/2：平旋渡槽与控制塔 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_SwingAqueduct"
	upper_probe.position = Vector3(AQUEDUCT_CENTER_XZ.x, 9.0, AQUEDUCT_CENTER_XZ.y)
	upper_probe.size = Vector3(28.0, 14.0, 44.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = false
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = COLOR_COLD_SHADOW
	upper_probe.ambient_color_energy = 0.45
	probe_group.add_child(upper_probe)

	# ReflectionProbe 2/2：下层运河水面与升船机底槽 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_CanalBasin"
	lower_probe.position = Vector3(AQUEDUCT_CENTER_XZ.x, 0.0, AQUEDUCT_CENTER_XZ.y)
	lower_probe.size = Vector3(28.0, 9.0, 44.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = false
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.42
	probe_group.add_child(lower_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.45
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 62.0
	env.fog_density = 0.017
	env.fog_light_color = COLOR_FOG_CANAL
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.015 if variant_mode != 2 else 0.028
	env.volumetric_fog_albedo = COLOR_FOG_CANAL

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F20"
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
