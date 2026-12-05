@tool
class_name F06LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋 (S08-06, 16×36×16m) — 第 07/10 模块：1900 光影色温、海浪水汽雾效与反射组合体。
## 严守 Forward+ 预算：投影主光严格 <= 2 盏（顶菲涅尔旋转冷白光束 + 螺旋中段煤气壁灯主光），
## 5 盏无阴影双螺旋错层煤气灯与箭窗月光补光 RoomLight3D，真实底层海浪水汽 Box FogVolume (14×7×14m)，
## ReflectionProbe <= 2 个 (UPDATE_ONCE)，SubViewport = 0。

const RoomLightScript := preload("res://world/structure/RoomLight3D.gd")

const COLOR_FRESNEL_COOL := Color(0.84, 0.93, 1.0)
const COLOR_GAS_2400K := Color(1.0, 0.74, 0.44)
const COLOR_SLIT_MOON_7400K := Color(0.74, 0.88, 1.0)
const COLOR_FOG_SEASPRAY := Color(0.533, 0.643, 0.722) # #88a4b8
const COLOR_COLD_SHADOW := Color(0.102, 0.176, 0.239)  # #1a2d3d

const TOWER_CENTER_XZ := Vector2(8.0, 8.0)

@export_enum("A_Canonical", "B_ShutterTideW3", "C_FogHornLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "assembly"

func rebuild() -> void:
	_clear_children()
	_build_key_spot_lights()
	_build_helix_and_slit_fills()
	_build_seaspray_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var fresnel_energy: float = 6.5
	var spiral_energy: float = 3.2
	var fresnel_yaw: float = 20.0

	match variant_mode:
		1: # B_ShutterTideW3: 涨潮关百叶，菲涅尔束略偏转，中段煤气提亮
			fresnel_energy = 5.6
			spiral_energy = 3.5
			fresnel_yaw = 110.0
		2: # C_FogHornLock: 浓雾雾号抱死，冷光穿透浓海雾
			fresnel_energy = 4.8
			spiral_energy = 2.8
			fresnel_yaw = -65.0

	# 投影主光 1/2：顶菲涅尔旋转冷白光束 SpotLight3D (energy=6.5, range=36m, shadow=true)
	var fresnel_spot := SpotLight3D.new()
	fresnel_spot.name = "Key_FresnelLensBeam"
	fresnel_spot.position = Vector3(TOWER_CENTER_XZ.x, 29.5, TOWER_CENTER_XZ.y)
	fresnel_spot.rotation_degrees = Vector3(-62.0, fresnel_yaw, 0.0)
	fresnel_spot.light_color = COLOR_FRESNEL_COOL
	fresnel_spot.light_energy = fresnel_energy
	fresnel_spot.spot_range = 36.0
	fresnel_spot.spot_angle = 40.0
	fresnel_spot.spot_attenuation = 0.85
	fresnel_spot.shadow_enabled = true
	fresnel_spot.shadow_bias = 0.06
	fresnel_spot.shadow_blur = 1.25
	key_group.add_child(fresnel_spot)

	# 投影主光 2/2：螺旋中段煤气壁灯主光 SpotLight3D (energy=3.2, range=14m, shadow=true)
	var spiral_spot := SpotLight3D.new()
	spiral_spot.name = "Key_MidSpiralGasSpot"
	spiral_spot.position = Vector3(5.0, 12.2, TOWER_CENTER_XZ.y)
	spiral_spot.rotation_degrees = Vector3(-42.0, -75.0, 0.0)
	spiral_spot.light_color = COLOR_GAS_2400K
	spiral_spot.light_energy = spiral_energy
	spiral_spot.spot_range = 14.0
	spiral_spot.spot_angle = 52.0
	spiral_spot.spot_attenuation = 0.95
	spiral_spot.shadow_enabled = true
	spiral_spot.shadow_bias = 0.06
	spiral_spot.shadow_blur = 1.15
	key_group.add_child(spiral_spot)

func _build_helix_and_slit_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "DoubleHelixAndSlitFillLights"
	add_child(fill_group)

	var gas_energy: float = 1.65
	var moon_energy: float = 1.15
	match variant_mode:
		1: # B_ShutterTideW3
			gas_energy = 1.85
			moon_energy = 0.85
		2: # C_FogHornLock
			gas_energy = 1.50
			moon_energy = 0.95

	# 5 盏无阴影双螺旋错层煤气灯与箭窗月光补光 RoomLight3D (shadow_enabled=false)
	var specs: Array[Dictionary] = [
		{"name": "Fill_HelixGas_E0_Inner", "pos": Vector3(8.0, 2.2, 4.6), "kind": "lamp", "color": COLOR_GAS_2400K, "energy": gas_energy, "range": 7.0},
		{"name": "Fill_ArrowSlitMoon_E1_East", "pos": Vector3(13.2, 6.4, 8.0), "kind": "window", "color": COLOR_SLIT_MOON_7400K, "energy": moon_energy, "range": 8.0},
		{"name": "Fill_HelixGas_E2_Outer", "pos": Vector3(8.0, 14.2, 12.4), "kind": "lamp", "color": COLOR_GAS_2400K, "energy": gas_energy, "range": 7.5},
		{"name": "Fill_ArrowSlitMoon_E3_West", "pos": Vector3(2.8, 19.6, 8.0), "kind": "window", "color": COLOR_SLIT_MOON_7400K, "energy": moon_energy, "range": 8.0},
		{"name": "Fill_LanternGallery_E5_Top", "pos": Vector3(8.0, 26.2, 5.2), "kind": "lamp", "color": COLOR_GAS_2400K, "energy": gas_energy, "range": 8.5},
	]

	for s in specs:
		var lamp: OmniLight3D = RoomLightScript.new()
		lamp.name = String(s["name"])
		lamp.position = s["pos"]
		lamp.kind = String(s["kind"])
		lamp.light_color = s["color"]
		lamp.light_energy = float(s["energy"])
		lamp.omni_range = float(s["range"])
		lamp.omni_attenuation = 1.05
		lamp.shadow_enabled = false
		fill_group.add_child(lamp)

func _build_seaspray_fog_volume() -> void:
	var fog_density: float = 0.09
	var fog_emission := Color(0.05, 0.08, 0.10)

	match variant_mode:
		1: # B_ShutterTideW3
			fog_density = 0.15
			fog_emission = Color(0.08, 0.12, 0.15)
		2: # C_FogHornLock
			fog_density = 0.18
			fog_emission = Color(0.10, 0.14, 0.18)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_SEASPRAY
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_SeaSprayMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(14.0, 7.0, 14.0)
	fog_vol.position = Vector3(TOWER_CENTER_XZ.x, 0.0, TOWER_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var lower_intensity: float = 0.90
	var upper_intensity: float = 0.98
	match variant_mode:
		1: # B_ShutterTideW3
			lower_intensity = 0.95
			upper_intensity = 0.88
		2: # C_FogHornLock
			lower_intensity = 0.82
			upper_intensity = 0.85

	# ReflectionProbe 1/2：中下段双螺旋与海浪基座反射 (UPDATE_ONCE, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_LowerTowerSpiral"
	lower_probe.position = Vector3(TOWER_CENTER_XZ.x, 7.0, TOWER_CENTER_XZ.y)
	lower_probe.size = Vector3(16.0, 18.0, 16.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.45
	probe_group.add_child(lower_probe)

	# ReflectionProbe 2/2：上段灯室菲涅尔与观测廊反射 (UPDATE_ONCE, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_UpperLanternRoom"
	upper_probe.position = Vector3(TOWER_CENTER_XZ.x, 24.0, TOWER_CENTER_XZ.y)
	upper_probe.size = Vector3(16.0, 18.0, 16.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = Color(0.14, 0.22, 0.30)
	upper_probe.ambient_color_energy = 0.52
	probe_group.add_child(upper_probe)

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
