@tool
class_name F05LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井 (S06-09, 20×36×32m) — 第 07/10 模块：1900 光影色温、井口蒸汽雾效与反射组合体。
## 严守 Forward+ 预算：投影主光严格 <= 2 盏（井口室外 6600K 月光 + 机房门廊 2550K 煤气/电石灯），
## 5 盏无阴影马头门与井架补光 RoomLight3D（严禁罐笼顶灯阴影），真实井口冷暖蒸汽 Box FogVolume (10×8×10m)，
## ReflectionProbe <= 2 个 (UPDATE_ONCE)，SubViewport = 0。

const RoomLightScript := preload("res://world/structure/RoomLight3D.gd")

const COLOR_MOON_6600K := Color(0.80, 0.89, 1.0)
const COLOR_CARBIDE_2550K := Color(1.0, 0.78, 0.50)
const COLOR_INSET_WARM := Color(1.0, 0.75, 0.46)
const COLOR_FOG_STEAM := Color(0.549, 0.588, 0.620)   # #8c969e
const COLOR_COLD_SHADOW := Color(0.125, 0.169, 0.220) # #202b38

const SHAFT_CENTER_XZ := Vector2(10.0, 16.0)

@export_enum("A_Canonical", "B_WaterBallastL3", "C_MidShaftTransfer") var variant_mode: int = 0:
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
	_build_inset_and_headframe_fills()
	_build_collar_steam_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 5.5
	var porch_energy: float = 4.0
	var moon_color: Color = COLOR_MOON_6600K

	match variant_mode:
		1: # B_WaterBallastL3: 水压配重高位运行，井架月光更清亮
			moon_energy = 6.2
			porch_energy = 4.4
			moon_color = Color(0.84, 0.92, 1.0)
		2: # C_MidShaftTransfer: 中段换乘浓蒸汽，压暗月光强化冷暖层次
			moon_energy = 4.4
			porch_energy = 3.5
			moon_color = Color(0.74, 0.85, 0.98)

	# 投影主光 1/2：井口室外 6600K 月光 SpotLight3D (energy=5.5, range=48m, shadow=true)
	var moon_spot := SpotLight3D.new()
	moon_spot.name = "Key_HeadframeMoonlight"
	moon_spot.position = Vector3(SHAFT_CENTER_XZ.x, 26.0, 12.0)
	moon_spot.rotation_degrees = Vector3(-76.0, 24.0, 0.0)
	moon_spot.light_color = moon_color
	moon_spot.light_energy = moon_energy
	moon_spot.spot_range = 48.0
	moon_spot.spot_angle = 46.0
	moon_spot.spot_attenuation = 0.85
	moon_spot.shadow_enabled = true
	moon_spot.shadow_bias = 0.06
	moon_spot.shadow_blur = 1.3
	key_group.add_child(moon_spot)

	# 投影主光 2/2：机房门廊 2550K 煤气/电石灯 SpotLight3D (energy=4.0, range=22m, shadow=true)
	var porch_spot := SpotLight3D.new()
	porch_spot.name = "Key_WindingHousePorchSpot"
	porch_spot.position = Vector3(SHAFT_CENTER_XZ.x, 5.2, 24.0)
	porch_spot.rotation_degrees = Vector3(-32.0, 0.0, 0.0)
	porch_spot.light_color = COLOR_CARBIDE_2550K
	porch_spot.light_energy = porch_energy
	porch_spot.spot_range = 22.0
	porch_spot.spot_angle = 50.0
	porch_spot.spot_attenuation = 0.9
	porch_spot.shadow_enabled = true
	porch_spot.shadow_bias = 0.06
	porch_spot.shadow_blur = 1.2
	key_group.add_child(porch_spot)

func _build_inset_and_headframe_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "InsetAndHeadframeFillLights"
	add_child(fill_group)

	var fill_energy: float = 1.8
	match variant_mode:
		1: # B_WaterBallastL3
			fill_energy = 2.0
		2: # C_MidShaftTransfer
			fill_energy = 1.65

	# 5 盏无阴影马头门与井架补光 RoomLight3D（shadow_enabled=false，严禁罐笼顶灯开阴影）
	var specs: Array[Dictionary] = [
		{"name": "Fill_PitInset_Em2_South", "pos": Vector3(10.0, -5.2, 22.0), "range": 9.5},
		{"name": "Fill_CollarGate_E0_West", "pos": Vector3(3.5, 2.8, 16.0), "range": 9.5},
		{"name": "Fill_CollarGate_E0_East", "pos": Vector3(16.5, 2.8, 16.0), "range": 9.5},
		{"name": "Fill_MidTransfer_E1_North", "pos": Vector3(10.0, 7.2, 9.5), "range": 9.5},
		{"name": "Fill_PulleyDeck_E3_Top", "pos": Vector3(10.0, 15.2, 16.0), "range": 10.5},
	]

	for s in specs:
		var lamp: OmniLight3D = RoomLightScript.new()
		lamp.name = String(s["name"])
		lamp.position = s["pos"]
		lamp.kind = "lamp"
		lamp.light_color = COLOR_INSET_WARM
		lamp.light_energy = fill_energy
		lamp.omni_range = float(s["range"])
		lamp.omni_attenuation = 1.05
		lamp.shadow_enabled = false
		fill_group.add_child(lamp)

func _build_collar_steam_fog_volume() -> void:
	var fog_density: float = 0.09
	var fog_emission := Color(0.06, 0.07, 0.08)

	match variant_mode:
		1: # B_WaterBallastL3
			fog_density = 0.06
			fog_emission = Color(0.045, 0.055, 0.065)
		2: # C_MidShaftTransfer
			fog_density = 0.16
			fog_emission = Color(0.10, 0.12, 0.14)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_STEAM
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_CollarSteam"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(10.0, 8.0, 10.0)
	fog_vol.position = Vector3(SHAFT_CENTER_XZ.x, 1.0, SHAFT_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var lower_intensity: float = 0.90
	var upper_intensity: float = 0.95
	match variant_mode:
		1: # B_WaterBallastL3
			lower_intensity = 0.95
			upper_intensity = 1.05
		2: # C_MidShaftTransfer
			lower_intensity = 0.80
			upper_intensity = 0.85

	# ReflectionProbe 1/2：井筒中下段与马头门反射 (UPDATE_ONCE, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_ShaftPitLower"
	lower_probe.position = Vector3(SHAFT_CENTER_XZ.x, -2.0, SHAFT_CENTER_XZ.y)
	lower_probe.size = Vector3(20.0, 14.0, 28.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.45
	probe_group.add_child(lower_probe)

	# ReflectionProbe 2/2：地上井架天轮与机房反射 (UPDATE_ONCE, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_HeadframeUpper"
	upper_probe.position = Vector3(SHAFT_CENTER_XZ.x, 14.0, SHAFT_CENTER_XZ.y)
	upper_probe.size = Vector3(20.0, 20.0, 28.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = Color(0.16, 0.22, 0.30)
	upper_probe.ambient_color_energy = 0.50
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
