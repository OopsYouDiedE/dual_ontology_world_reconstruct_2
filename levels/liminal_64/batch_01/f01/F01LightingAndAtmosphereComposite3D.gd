@tool
class_name F01LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F01 · 叶凯士整层液压升降大厅 (S10-07) — 第 08/10 模块：1900 光影色温、雾效与反射组合体 (v3)。
## 严守 Forward+ 预算：投影主光 <= 2 盏（天窗冷月光 + 望远镜台面主聚光），
## 无阴影环廊煤气壁灯 6 盏（r=11.8m, 2400K），真实 Box FogVolume (20×5×20m)，
## ReflectionProbe <= 2 个 (UPDATE_ONCE)，SubViewport = 0。

const RoomLightScript := preload("res://world/structure/RoomLight3D.gd")

const COLOR_MOON_6800K := Color(0.82, 0.90, 1.0)
const COLOR_TELESCOPE_WARM := Color(1.0, 0.84, 0.62)
const COLOR_GAS_2400K := Color(1.0, 0.74, 0.46)
const COLOR_FOG_ALBEDO := Color(0.557, 0.627, 0.710) # #8ea0b5
const COLOR_COLD_SHADOW := Color(0.18, 0.25, 0.36)   # 可读冷影底色

const HALL_CENTER_XZ := Vector2(14.0, 14.0)
const RING_LAMP_RADIUS := 11.8
const RING_LAMP_COUNT := 6

@export_enum("A_Canonical", "B_Elevated", "C_Flooded") var variant_mode: int = 0:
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
	_build_ring_gas_lamps()
	_build_pit_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 6.5
	var stage_energy: float = 4.0
	var moon_color: Color = COLOR_MOON_6800K
	var stage_y: float = 14.2

	match variant_mode:
		1: # B_Elevated: 天窗高开、平台升高，清朗冷月光
			moon_energy = 7.4
			stage_energy = 4.5
			moon_color = Color(0.86, 0.93, 1.0)
			stage_y = 15.6
		2: # C_Flooded: 天窗微闭、低位雾池，保留清晰轮廓可读性
			moon_energy = 4.8
			stage_energy = 3.4
			moon_color = Color(0.76, 0.87, 0.98)
			stage_y = 13.4

	# 投影主光 1/2：穹顶天窗月光束 SpotLight3D (6800K, energy=6.5, range=42m, angle=48deg, shadow=true)
	var dome_moon := SpotLight3D.new()
	dome_moon.name = "Key_DomeSlitMoonlight"
	dome_moon.position = Vector3(HALL_CENTER_XZ.x, 19.2, HALL_CENTER_XZ.y)
	dome_moon.rotation_degrees = Vector3(-72.0, 22.0, 0.0)
	dome_moon.light_color = moon_color
	dome_moon.light_energy = moon_energy
	dome_moon.spot_range = 42.0
	dome_moon.spot_angle = 48.0
	dome_moon.spot_attenuation = 0.85
	dome_moon.shadow_enabled = true
	dome_moon.shadow_bias = 0.06
	dome_moon.shadow_blur = 1.3
	key_group.add_child(dome_moon)

	# 投影主光 2/2：望远镜台面主聚光 SpotLight3D (energy=4.0, range=26m, shadow=true)
	var stage_spot := SpotLight3D.new()
	stage_spot.name = "Key_TelescopeStageSpot"
	stage_spot.position = Vector3(HALL_CENTER_XZ.x + 1.2, stage_y, HALL_CENTER_XZ.y - 1.2)
	stage_spot.rotation_degrees = Vector3(-80.0, -24.0, 0.0)
	stage_spot.light_color = COLOR_TELESCOPE_WARM
	stage_spot.light_energy = stage_energy
	stage_spot.spot_range = 26.0
	stage_spot.spot_angle = 46.0
	stage_spot.spot_attenuation = 0.9
	stage_spot.shadow_enabled = true
	stage_spot.shadow_bias = 0.06
	stage_spot.shadow_blur = 1.15
	key_group.add_child(stage_spot)

func _build_ring_gas_lamps() -> void:
	var lamp_group := Node3D.new()
	lamp_group.name = "RingGalleryGasLamps"
	add_child(lamp_group)

	var lamp_y: float = 3.2
	var lamp_energy: float = 2.4
	match variant_mode:
		1: # B_Elevated
			lamp_y = 7.2
			lamp_energy = 2.2
		2: # C_Flooded
			lamp_y = 3.4
			lamp_energy = 2.6

	# 6 盏无阴影环廊煤气壁灯 RoomLight3D (r=11.8m, kind="lamp", energy=2.4, omni_range=11.0m, 2400K)
	for i in range(RING_LAMP_COUNT):
		var angle := float(i) * (TAU / float(RING_LAMP_COUNT))
		var lx := HALL_CENTER_XZ.x - cos(angle) * RING_LAMP_RADIUS
		var lz := HALL_CENTER_XZ.y - sin(angle) * RING_LAMP_RADIUS

		var lamp: OmniLight3D = RoomLightScript.new()
		lamp.name = "Lamp_RingGallery_%02d" % (i + 1)
		lamp.position = Vector3(lx, lamp_y, lz)
		lamp.kind = "lamp"
		lamp.light_color = COLOR_GAS_2400K
		lamp.light_energy = lamp_energy
		lamp.omni_range = 11.0
		lamp.omni_attenuation = 1.0
		lamp.shadow_enabled = false
		lamp_group.add_child(lamp)

func _build_pit_fog_volume() -> void:
	var fog_density: float = 0.04
	var fog_center_y: float = -1.0
	var fog_emission := Color(0.06, 0.09, 0.13)

	match variant_mode:
		1: # B_Elevated: 通透
			fog_density = 0.02
			fog_center_y = -1.4
			fog_emission = Color(0.04, 0.07, 0.11)
		2: # C_Flooded: 低温雾池
			fog_density = 0.14
			fog_center_y = -0.3
			fog_emission = Color(0.11, 0.16, 0.22)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_PitMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(20.0, 5.0, 20.0)
	fog_vol.position = Vector3(HALL_CENTER_XZ.x, fog_center_y, HALL_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var dome_intensity: float = 0.95
	var pit_intensity: float = 0.85
	match variant_mode:
		1: # B_Elevated
			dome_intensity = 1.05
			pit_intensity = 0.75
		2: # C_Flooded
			dome_intensity = 0.82
			pit_intensity = 1.0

	# ReflectionProbe 1/2：穹顶主厅室内反射 (UPDATE_ONCE, SubViewport = 0)
	var dome_probe := ReflectionProbe.new()
	dome_probe.name = "ReflectionProbe_DomeChamber"
	dome_probe.position = Vector3(HALL_CENTER_XZ.x, 8.0, HALL_CENTER_XZ.y)
	dome_probe.size = Vector3(26.0, 20.0, 26.0)
	dome_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	dome_probe.interior = true
	dome_probe.box_projection = true
	dome_probe.intensity = dome_intensity
	dome_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	dome_probe.ambient_color = COLOR_COLD_SHADOW
	dome_probe.ambient_color_energy = 0.55
	probe_group.add_child(dome_probe)

	# ReflectionProbe 2/2：井底湿面与雾池反射 (UPDATE_ONCE, SubViewport = 0)
	var pit_probe := ReflectionProbe.new()
	pit_probe.name = "ReflectionProbe_PitBasin"
	pit_probe.position = Vector3(HALL_CENTER_XZ.x, -1.5, HALL_CENTER_XZ.y)
	pit_probe.size = Vector3(20.0, 5.0, 20.0)
	pit_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	pit_probe.interior = true
	pit_probe.box_projection = true
	pit_probe.intensity = pit_intensity
	pit_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	pit_probe.ambient_color = Color(0.14, 0.22, 0.31)
	pit_probe.ambient_color_energy = 0.45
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
