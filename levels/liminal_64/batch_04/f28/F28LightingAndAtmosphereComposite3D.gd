@tool
class_name F28LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F28 · 五级阶梯船闸 (S05-09, X:[0..20], Y:[-4..+16], Z:[0..48]) — 第 07/10 模块：夜空月光与阶梯泄水雾组合体。
## 严守 Forward+ 预算：投影主光 == 2 盏（6700K 夜空月光 DirectionalLight3D 0.8 + 当前人字门 2400K SpotLight3D 20m），
## 无阴影柱灯 5 盏（每级错岸布设, 射程 6.5m），阶梯泄水雾 Box FogVolume (14×7×44m, #8da3b5, A=0.21 / B,C=0.28)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_MOON_6700K := Color(0.78, 0.88, 1.0)
const COLOR_GAS_2400K := Color(1.0, 0.76, 0.48)
const COLOR_FOG_LOCK := Color("#8da3b5")
const COLOR_COLD_SHADOW := Color("#203042")

const LOCK_CENTER_XZ := Vector2(10.0, 24.0)

@export_enum("A_Canonical", "B_WavefrontSurgeLK4", "C_WaterHammerBreach") var variant_mode: int = 0:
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
	_build_staggered_stage_post_lamps()
	_build_cascade_mist_fog_volume()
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

	var moon_energy: float = 0.8
	var gate_energy: float = 3.2
	var gate_pos := Vector3(LOCK_CENTER_XZ.x, 11.2, 24.0)
	var moon_color: Color = COLOR_MOON_6700K

	match variant_mode:
		1: # B_WavefrontSurgeLK4: 波前下推至底闸 LK4
			moon_energy = 0.88
			gate_energy = 3.5
			gate_pos = Vector3(LOCK_CENTER_XZ.x, 4.2, 38.0)
		2: # C_WaterHammerBreach: 水锤崩断人字门，泄水浓雾压暗月光
			moon_energy = 0.72
			gate_energy = 2.8
			gate_pos = Vector3(LOCK_CENTER_XZ.x, 7.6, 30.0)
			moon_color = Color(0.72, 0.83, 0.96)

	# 投影主光 1/2：6700K 夜空月光 DirectionalLight3D (energy=0.8, shadow_enabled=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "LockMoonKeyLight"
	moon_key.position = Vector3(LOCK_CENTER_XZ.x, 16.0, LOCK_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-46.0, 21.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：当前人字门 SpotLight3D (2400K, range=20m, shadow_enabled=true)
	var gate_key := SpotLight3D.new()
	gate_key.name = "ActiveMiterGateKey"
	gate_key.position = gate_pos
	gate_key.rotation_degrees = Vector3(-66.0, 0.0, 0.0)
	gate_key.light_color = COLOR_GAS_2400K
	gate_key.light_energy = gate_energy
	gate_key.spot_range = 20.0
	gate_key.spot_angle = 52.0
	gate_key.spot_attenuation = 0.88
	gate_key.shadow_enabled = true
	gate_key.shadow_bias = 0.06
	gate_key.shadow_blur = 1.15
	key_group.add_child(gate_key)

func _build_staggered_stage_post_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "LockStagePostFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.6
	match variant_mode:
		1:
			lamp_energy = 1.75
		2:
			lamp_energy = 1.35

	# 5 盏无阴影柱灯（每级错岸布设, omni_range=6.5m, 2400K, shadow_enabled=false）
	var specs: Array[Dictionary] = [
		{"name": "PostLamp_Lock1_W", "pos": Vector3(2.6, -1.5, 44.0)},
		{"name": "PostLamp_Lock2_E", "pos": Vector3(17.4, 2.5, 36.0)},
		{"name": "PostLamp_Lock3_W", "pos": Vector3(2.6, 6.5, 28.0)},
		{"name": "PostLamp_Lock4_E", "pos": Vector3(17.4, 10.5, 20.0)},
		{"name": "PostLamp_Lock5_W", "pos": Vector3(2.6, 14.5, 8.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2400K
		omni.light_energy = lamp_energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_cascade_mist_fog_volume() -> void:
	var fog_density: float = 0.21
	var fog_emission := Color(0.055, 0.072, 0.088)

	match variant_mode:
		1: # B_WavefrontSurgeLK4: 加厚至 0.28
			fog_density = 0.28
			fog_emission = Color(0.072, 0.092, 0.112)
		2: # C_WaterHammerBreach: 加厚至 0.28
			fog_density = 0.28
			fog_emission = Color(0.078, 0.098, 0.120)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_LOCK
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_CascadeDischargeMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(14.0, 7.0, 44.0)
	fog_vol.position = Vector3(LOCK_CENTER_XZ.x, 2.0, LOCK_CENTER_XZ.y)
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
			upper_intensity = 0.98
			lower_intensity = 1.0
		2:
			upper_intensity = 0.84
			lower_intensity = 0.90

	# ReflectionProbe 1/2：上段 3–5 级船闸 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_UpperLockChambers"
	upper_probe.position = Vector3(LOCK_CENTER_XZ.x, 10.0, 14.0)
	upper_probe.size = Vector3(20.0, 14.0, 28.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = false
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = COLOR_COLD_SHADOW
	upper_probe.ambient_color_energy = 0.45
	probe_group.add_child(upper_probe)

	# ReflectionProbe 2/2：下段 1–2 级船闸与阀门井 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_LowerLockChambers"
	lower_probe.position = Vector3(LOCK_CENTER_XZ.x, 0.0, 36.0)
	lower_probe.size = Vector3(20.0, 12.0, 24.0)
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
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 66.0
	env.fog_density = 0.017
	env.fog_light_color = COLOR_FOG_LOCK
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.017 if variant_mode == 0 else 0.026
	env.volumetric_fog_albedo = COLOR_FOG_LOCK

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F28"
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
