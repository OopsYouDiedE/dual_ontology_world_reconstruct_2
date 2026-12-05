@tool
class_name F02LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒 (S10-08, 12×28×12m) — 第 07/10 模块：1900 光影色温、双井道雾效与反射组合体。
## 严守 Forward+ 预算：投影主光严格 <= 2 盏（E0 门楣 2350K 暖聚光 + 井顶 6400K 冷天光），
## 6 盏无阴影候梯厅与井壁补光 RoomLight3D（严禁轿厢阴影），真实双井道 Box FogVolume (4.5×28×3.5m)，
## ReflectionProbe <= 2 个 (UPDATE_ONCE)，SubViewport = 0。

const RoomLightScript := preload("res://world/structure/RoomLight3D.gd")

const COLOR_GAS_2350K := Color(1.0, 0.72, 0.44)
const COLOR_SKYLIGHT_6400K := Color(0.84, 0.92, 1.0)
const COLOR_LOBBY_WARM := Color(1.0, 0.75, 0.48)
const COLOR_FOG_WARM_GREY := Color(0.659, 0.600, 0.518) # #a89984
const COLOR_COLD_SHADOW := Color(0.165, 0.212, 0.275)   # #2a3646

const SHAFT_CENTER_XZ := Vector2(6.0, 6.0)

@export_enum("A_Canonical", "B_ClockLockedStair", "C_ReversedLiminal") var variant_mode: int = 0:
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
	_build_lobby_fill_lights()
	_build_shaft_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var lintel_energy: float = 4.5
	var skylight_energy: float = 5.0
	var lintel_color: Color = COLOR_GAS_2350K
	var skylight_color: Color = COLOR_SKYLIGHT_6400K

	match variant_mode:
		1: # B_ClockLockedStair: 停机步梯态，门楣与井顶光更清朗通透
			lintel_energy = 4.8
			skylight_energy = 5.6
			skylight_color = Color(0.87, 0.94, 1.0)
		2: # C_ReversedLiminal: 逆转阈限态，冷暖反差压暗以突出双井道浓尘
			lintel_energy = 3.8
			skylight_energy = 3.6
			lintel_color = Color(1.0, 0.68, 0.40)
			skylight_color = Color(0.76, 0.86, 0.98)

	# 投影主光 1/2：主层站 E0 门楣 2350K 暖色聚光 (energy=4.5, range=14m, shadow=true)
	var lintel_spot := SpotLight3D.new()
	lintel_spot.name = "Key_E0LandingLintelSpot"
	lintel_spot.position = Vector3(SHAFT_CENTER_XZ.x, 3.4, 2.2)
	lintel_spot.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
	lintel_spot.light_color = lintel_color
	lintel_spot.light_energy = lintel_energy
	lintel_spot.spot_range = 14.0
	lintel_spot.spot_angle = 50.0
	lintel_spot.spot_attenuation = 0.9
	lintel_spot.shadow_enabled = true
	lintel_spot.shadow_bias = 0.06
	lintel_spot.shadow_blur = 1.2
	key_group.add_child(lintel_spot)

	# 投影主光 2/2：井顶 6400K 冷天光聚光 (energy=5.0, range=30m, shadow=true)
	var top_skylight := SpotLight3D.new()
	top_skylight.name = "Key_ShaftTopSkylight"
	top_skylight.position = Vector3(SHAFT_CENTER_XZ.x, 23.5, SHAFT_CENTER_XZ.y)
	top_skylight.rotation_degrees = Vector3(-90.0, 18.0, 0.0)
	top_skylight.light_color = skylight_color
	top_skylight.light_energy = skylight_energy
	top_skylight.spot_range = 30.0
	top_skylight.spot_angle = 36.0
	top_skylight.spot_attenuation = 0.85
	top_skylight.shadow_enabled = true
	top_skylight.shadow_bias = 0.06
	top_skylight.shadow_blur = 1.3
	key_group.add_child(top_skylight)

func _build_lobby_fill_lights() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "LobbyAndShaftFillLights"
	add_child(fill_group)

	var fill_energy: float = 1.9
	match variant_mode:
		1: # B_ClockLockedStair
			fill_energy = 2.1
		2: # C_ReversedLiminal
			fill_energy = 1.6

	# 6 盏无阴影候梯厅与井壁补光 RoomLight3D（分布于 E-1..E3 候梯廊，严禁轿厢开阴影）
	var specs: Array[Dictionary] = [
		{"name": "Fill_Lobby_Em1_North", "pos": Vector3(6.0, -1.2, 2.0), "range": 8.0},
		{"name": "Fill_Lobby_E0_South", "pos": Vector3(6.0, 2.8, 10.0), "range": 8.0},
		{"name": "Fill_Lobby_E1_North", "pos": Vector3(6.0, 6.8, 2.0), "range": 8.0},
		{"name": "Fill_Lobby_E2_South", "pos": Vector3(6.0, 10.8, 10.0), "range": 8.0},
		{"name": "Fill_Lobby_E3_West", "pos": Vector3(2.0, 14.8, 6.0), "range": 8.0},
		{"name": "Fill_ShaftWall_Upper_East", "pos": Vector3(10.0, 18.8, 6.0), "range": 8.5},
	]

	for s in specs:
		var lamp: OmniLight3D = RoomLightScript.new()
		lamp.name = String(s["name"])
		lamp.position = s["pos"]
		lamp.kind = "lamp"
		lamp.light_color = COLOR_LOBBY_WARM
		lamp.light_energy = fill_energy
		lamp.omni_range = float(s["range"])
		lamp.omni_attenuation = 1.05
		lamp.shadow_enabled = false
		fill_group.add_child(lamp)

func _build_shaft_fog_volume() -> void:
	var fog_density: float = 0.06
	var fog_emission := Color(0.07, 0.065, 0.055)

	match variant_mode:
		1: # B_ClockLockedStair: 轻尘通透
			fog_density = 0.03
			fog_emission = Color(0.04, 0.038, 0.032)
		2: # C_ReversedLiminal: 双井道浓尘
			fog_density = 0.13
			fog_emission = Color(0.11, 0.10, 0.085)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_WARM_GREY
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.30

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_TwinShaftDust"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(4.5, 28.0, 3.5)
	fog_vol.position = Vector3(SHAFT_CENTER_XZ.x, 10.0, SHAFT_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var lower_intensity: float = 0.90
	var upper_intensity: float = 0.95
	match variant_mode:
		1: # B_ClockLockedStair
			lower_intensity = 0.95
			upper_intensity = 1.0
		2: # C_ReversedLiminal
			lower_intensity = 0.80
			upper_intensity = 0.82

	# ReflectionProbe 1/2：中下段候梯厅与双井道反射 (UPDATE_ONCE, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_LowerShaftCore"
	lower_probe.position = Vector3(SHAFT_CENTER_XZ.x, 4.0, SHAFT_CENTER_XZ.y)
	lower_probe.size = Vector3(12.0, 16.0, 12.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.48
	probe_group.add_child(lower_probe)

	# ReflectionProbe 2/2：上段井顶天光与换向机房反射 (UPDATE_ONCE, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_UpperShaftCore"
	upper_probe.position = Vector3(SHAFT_CENTER_XZ.x, 17.0, SHAFT_CENTER_XZ.y)
	upper_probe.size = Vector3(12.0, 14.0, 12.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = Color(0.20, 0.26, 0.34)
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
