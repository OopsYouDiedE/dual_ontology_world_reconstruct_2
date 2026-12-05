@tool
class_name F18LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F18 · 水压重力斜坡缆道 (S10-04, 16×48×24m) — 第 07/10 模块：站房煤气柱灯、山坡月光与坡谷泄水雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（SlopeMoonKeyLight + UpperTankValveKey），
## 6 盏沿斜坡交替排布的无阴影煤气柱灯 OmniLight3D（omni_range=7.5, 2400K），坡谷泄水雾 Box FogVolume (14×8×40m)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_SKY_6500K := Color(0.84, 0.90, 1.0)
const COLOR_GAS_2400K := Color(1.0, 0.76, 0.48)
const COLOR_FOG_ALBEDO := Color("#92a4b5")
const COLOR_COLD_SHADOW := Color(0.13, 0.18, 0.25)

@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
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
	_build_slope_post_lamps()
	_build_discharge_mist_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 0.95
	var valve_energy: float = 3.2
	var moon_color: Color = COLOR_SKY_6500K

	match variant_mode:
		1: # B_MidLoopHorizontalBridge: 中段会车台齐平通桥，月光与站房灯清朗
			moon_energy = 1.05
			valve_energy = 3.5
			moon_color = Color(0.87, 0.92, 1.0)
		2: # C_WaterHammerSwitchJam: 水锤卡辙喷雾，主光微收衬托泄水雾
			moon_energy = 0.85
			valve_energy = 2.8
			moon_color = Color(0.76, 0.85, 0.97)

	# 投影主光 1/2：SlopeMoonKeyLight (DirectionalLight3D, 6500K, rotation=(-42, 18, 0), energy=0.95, shadow=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "SlopeMoonKeyLight"
	moon_key.position = Vector3(8.0, 22.0, 24.0)
	moon_key.rotation_degrees = Vector3(-42.0, 18.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：UpperTankValveKey (SpotLight3D 位于 (8, 18.5, 9), 2400K, energy=3.2, range=18m, angle=54deg, shadow=true)
	var valve_key := SpotLight3D.new()
	valve_key.name = "UpperTankValveKey"
	valve_key.position = Vector3(8.0, 18.5, 9.0)
	valve_key.rotation_degrees = Vector3(-62.0, 0.0, 0.0)
	valve_key.light_color = COLOR_GAS_2400K
	valve_key.light_energy = valve_energy
	valve_key.spot_range = 18.0
	valve_key.spot_angle = 54.0
	valve_key.spot_attenuation = 0.9
	valve_key.shadow_enabled = true
	valve_key.shadow_bias = 0.06
	valve_key.shadow_blur = 1.15
	key_group.add_child(valve_key)

func _build_slope_post_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "SlopeGasPostFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.6
	match variant_mode:
		1:
			lamp_energy = 1.75
		2:
			lamp_energy = 1.4

	# 6 盏沿斜坡交替排布的无阴影煤气柱灯 OmniLight3D (shadow_enabled=false, omni_range=7.5, 2400K)
	var specs: Array[Dictionary] = [
		{"name": "PostLamp_Slope_01_W", "pos": Vector3(2.8, 1.8, 42.0)},
		{"name": "PostLamp_Slope_02_E", "pos": Vector3(13.2, 4.4, 36.0)},
		{"name": "PostLamp_Slope_03_W", "pos": Vector3(2.8, 7.0, 30.0)},
		{"name": "PostLamp_Slope_04_E", "pos": Vector3(13.2, 9.6, 24.0)},
		{"name": "PostLamp_Slope_05_W", "pos": Vector3(2.8, 12.2, 18.0)},
		{"name": "PostLamp_Slope_06_E", "pos": Vector3(13.2, 14.8, 12.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2400K
		omni.light_energy = lamp_energy
		omni.omni_range = 7.5
		omni.omni_attenuation = 1.08
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_discharge_mist_fog_volume() -> void:
	var fog_density: float = 0.12
	var fog_emission := Color(0.055, 0.072, 0.088)

	match variant_mode:
		1: # B_MidLoopHorizontalBridge
			fog_density = 0.09
			fog_emission = Color(0.045, 0.06, 0.075)
		2: # C_WaterHammerSwitchJam
			fog_density = 0.18
			fog_emission = Color(0.085, 0.105, 0.128)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_SlopeDischargeMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(14.0, 8.0, 40.0)
	fog_vol.position = Vector3(8.0, 3.0, 26.0)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var mid_intensity: float = 0.92
	var lower_intensity: float = 0.90
	match variant_mode:
		1:
			mid_intensity = 0.98
			lower_intensity = 0.95
		2:
			mid_intensity = 0.84
			lower_intensity = 0.96

	# ReflectionProbe 1/2：斜坡中段缆道 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var mid_probe := ReflectionProbe.new()
	mid_probe.name = "ReflectionProbe_MidSlopeTrack"
	mid_probe.position = Vector3(8.0, 8.0, 24.0)
	mid_probe.size = Vector3(16.0, 18.0, 34.0)
	mid_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	mid_probe.interior = false
	mid_probe.box_projection = true
	mid_probe.intensity = mid_intensity
	mid_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	mid_probe.ambient_color = COLOR_COLD_SHADOW
	mid_probe.ambient_color_energy = 0.45
	probe_group.add_child(mid_probe)

	# ReflectionProbe 2/2：下站泄水池 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_LowerDischargeBasin"
	lower_probe.position = Vector3(8.0, 0.0, 40.0)
	lower_probe.size = Vector3(16.0, 10.0, 16.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = Color(0.11, 0.16, 0.23)
	lower_probe.ambient_color_energy = 0.42
	probe_group.add_child(lower_probe)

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
