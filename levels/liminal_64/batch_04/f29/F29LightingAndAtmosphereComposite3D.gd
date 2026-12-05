@tool
class_name F29LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F29 · 地下氨冷库与亚稳态冰窖腔室 (S06-08, X:[0..24], Y:[-8..+8], Z:[0..28]) — 第 07/10 模块：7500K 冰晶冷漫射与贴地液氨寒雾组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（冰柱穹顶 7500K 冷漫射 24m + 氨管检修口 2250K 聚光 14m），
## 无阴影补光 4 盏（2 盏结霜蓝白补光 + 2 盏表盘防爆暖灯），
## 贴地液氨寒雾 Box FogVolume (18×3.5×22m, #9cc2db, A=0.32 / C=0.42)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_ICE_7500K := Color(0.74, 0.88, 1.0)
const COLOR_FROST_BLUEWHITE := Color(0.68, 0.88, 1.0)
const COLOR_GAUGE_2250K := Color(1.0, 0.70, 0.40)
const COLOR_BLUE_FLAME := Color(0.38, 0.86, 1.0)
const COLOR_FOG_AMMONIA := Color("#9cc2db")
const COLOR_COLD_SHADOW := Color("#152840")

const VAULT_CENTER_XZ := Vector2(12.0, 14.0)

@export_enum("A_Canonical", "B_FlashFreezeW3P3", "C_BlueFlameShatter") var variant_mode: int = 0:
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
	_build_frost_and_gauge_fills()
	_build_ammonia_mist_fog_volume()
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

	var ice_energy: float = 4.2
	var hatch_energy: float = 3.0
	var hatch_color: Color = COLOR_GAUGE_2250K

	match variant_mode:
		1: # B_FlashFreezeW3P3: 闪冻满压，冰晶冷漫射更晶亮
			ice_energy = 4.8
			hatch_energy = 3.2
		2: # C_BlueFlameShatter: 青焰裂冰泄漏态，检修口转为青焰冷光
			ice_energy = 3.5
			hatch_energy = 3.6
			hatch_color = COLOR_BLUE_FLAME

	# 投影主光 1/2：冰柱穹顶冷漫射 SpotLight3D (7500K, range=24m, shadow_enabled=true)
	var ice_key := SpotLight3D.new()
	ice_key.name = "IceVaultColdDiffuseKey"
	ice_key.position = Vector3(VAULT_CENTER_XZ.x, 7.2, VAULT_CENTER_XZ.y)
	ice_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ice_key.light_color = COLOR_ICE_7500K
	ice_key.light_energy = ice_energy
	ice_key.spot_range = 24.0
	ice_key.spot_angle = 54.0
	ice_key.spot_attenuation = 0.86
	ice_key.shadow_enabled = true
	ice_key.shadow_bias = 0.06
	ice_key.shadow_blur = 1.25
	key_group.add_child(ice_key)

	# 投影主光 2/2：氨管检修口 SpotLight3D (2250K, range=14m, shadow_enabled=true)
	var hatch_key := SpotLight3D.new()
	hatch_key.name = "AmmoniaHatchLampKey"
	hatch_key.position = Vector3(4.5, 3.2, VAULT_CENTER_XZ.y)
	hatch_key.rotation_degrees = Vector3(-34.0, -90.0, 0.0)
	hatch_key.light_color = hatch_color
	hatch_key.light_energy = hatch_energy
	hatch_key.spot_range = 14.0
	hatch_key.spot_angle = 50.0
	hatch_key.spot_attenuation = 0.92
	hatch_key.shadow_enabled = true
	hatch_key.shadow_bias = 0.06
	hatch_key.shadow_blur = 1.15
	key_group.add_child(hatch_key)

func _build_frost_and_gauge_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "FrostAndGaugeFillLights"
	add_child(fill_group)

	var frost_energy: float = 1.5
	var gauge_energy: float = 1.4
	match variant_mode:
		1:
			frost_energy = 1.85
			gauge_energy = 1.35
		2:
			frost_energy = 1.30
			gauge_energy = 1.20

	# 2 盏结霜蓝白补光 (shadow_enabled=false)
	var frost_specs: Array[Dictionary] = [
		{"name": "Fill_FrostCrystal_North", "pos": Vector3(12.0, 2.5, 6.0)},
		{"name": "Fill_FrostCrystal_South", "pos": Vector3(12.0, 2.5, 22.0)},
	]
	for s in frost_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_FROST_BLUEWHITE
		omni.light_energy = frost_energy
		omni.omni_range = 8.5
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 2 盏表盘防爆暖灯 (2250K, shadow_enabled=false)
	var gauge_specs: Array[Dictionary] = [
		{"name": "Fill_GaugeExplosionProof_W", "pos": Vector3(3.2, 1.4, 9.0)},
		{"name": "Fill_GaugeExplosionProof_E", "pos": Vector3(20.8, 1.4, 19.0)},
	]
	for s in gauge_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAUGE_2250K
		omni.light_energy = gauge_energy
		omni.omni_range = 6.0
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_ammonia_mist_fog_volume() -> void:
	var fog_density: float = 0.32
	var fog_emission := Color(0.055, 0.082, 0.105)

	match variant_mode:
		1: # B_FlashFreezeW3P3
			fog_density = 0.28
			fog_emission = Color(0.05, 0.078, 0.10)
		2: # C_BlueFlameShatter: 泄漏增厚至 0.42
			fog_density = 0.42
			fog_emission = Color(0.082, 0.125, 0.155)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_AMMONIA
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_LiquidAmmoniaMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(18.0, 3.5, 22.0)
	fog_vol.position = Vector3(VAULT_CENTER_XZ.x, -2.0, VAULT_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var upper_intensity: float = 0.96
	var lower_intensity: float = 0.92
	match variant_mode:
		1:
			upper_intensity = 1.05
			lower_intensity = 1.0
		2:
			upper_intensity = 0.86
			lower_intensity = 0.90

	# ReflectionProbe 1/2：冰窖主腔室与冰柱穹顶 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_IceVaultUpper"
	upper_probe.position = Vector3(VAULT_CENTER_XZ.x, 3.0, VAULT_CENTER_XZ.y)
	upper_probe.size = Vector3(24.0, 10.0, 28.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = COLOR_COLD_SHADOW
	upper_probe.ambient_color_energy = 0.46
	probe_group.add_child(upper_probe)

	# ReflectionProbe 2/2：下层盐水盘管与液氨槽 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_BrineSubCellar"
	lower_probe.position = Vector3(VAULT_CENTER_XZ.x, -4.5, VAULT_CENTER_XZ.y)
	lower_probe.size = Vector3(24.0, 7.0, 28.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.40
	probe_group.add_child(lower_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 5.0
	env.fog_depth_end = 28.0
	env.fog_density = 0.026
	env.fog_light_color = COLOR_FOG_AMMONIA
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.022 if variant_mode != 2 else 0.036
	env.volumetric_fog_albedo = COLOR_FOG_AMMONIA

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F29"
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
