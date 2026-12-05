@tool
class_name F03LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室 (S06-10, 16×32×16m) — 第 07/10 模块：1900 光影色温、钟盘雾效与反射组合体。
## 严守 Forward+ 预算：投影主光严格 <= 2 盏（上层乳白钟盘 7000K 冷月光背光 + 擒纵机架主聚光），
## 4 盏无阴影步道煤气提灯 RoomLight3D（2250K, omni_range=9.0m），真实钟盘后 Box FogVolume (12×12×10m)，
## ReflectionProbe <= 2 个 (UPDATE_ONCE)，SubViewport = 0。

const RoomLightScript := preload("res://world/structure/RoomLight3D.gd")

const COLOR_DIAL_MOON_7000K := Color(0.78, 0.88, 1.0)
const COLOR_ESCAPEMENT_WARM := Color(1.0, 0.80, 0.54)
const COLOR_LANTERN_2250K := Color(1.0, 0.68, 0.38)
const COLOR_FOG_COOL_BLUE := Color(0.616, 0.722, 0.831) # #9db8d4
const COLOR_COLD_SHADOW := Color(0.110, 0.169, 0.259)   # #1c2b42

const CHAMBER_CENTER_XZ := Vector2(8.0, 8.0)

@export_enum("A_Canonical", "B_HourlyShiftOpen", "C_StalledClockLock") var variant_mode: int = 0:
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
	_build_catwalk_gas_lanterns()
	_build_clock_dial_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var dial_energy: float = 6.0
	var escapement_energy: float = 3.5
	var dial_color: Color = COLOR_DIAL_MOON_7000K
	var dial_y: float = 21.0

	match variant_mode:
		1: # B_HourlyShiftOpen: 整点重排开启，钟盘冷月光与擒纵照明更通透
			dial_energy = 6.8
			escapement_energy = 4.0
			dial_color = Color(0.82, 0.91, 1.0)
		2: # C_StalledClockLock: 停摆抱死态，压暗主光突显冷蓝尘雾
			dial_energy = 4.4
			escapement_energy = 2.8
			dial_color = Color(0.72, 0.84, 0.98)

	# 投影主光 1/2：上层乳白钟盘 7000K 冷月光背光 SpotLight3D (energy=6.0, range=30m, shadow=true)
	var dial_spot := SpotLight3D.new()
	dial_spot.name = "Key_ClockDialMoonBacklight"
	dial_spot.position = Vector3(CHAMBER_CENTER_XZ.x, dial_y, 14.2)
	dial_spot.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	dial_spot.light_color = dial_color
	dial_spot.light_energy = dial_energy
	dial_spot.spot_range = 30.0
	dial_spot.spot_angle = 48.0
	dial_spot.spot_attenuation = 0.85
	dial_spot.shadow_enabled = true
	dial_spot.shadow_bias = 0.06
	dial_spot.shadow_blur = 1.3
	key_group.add_child(dial_spot)

	# 投影主光 2/2：擒纵机架主聚光 SpotLight3D (energy=3.5, range=16m, shadow=true)
	var escapement_spot := SpotLight3D.new()
	escapement_spot.name = "Key_EscapementFrameSpot"
	escapement_spot.position = Vector3(CHAMBER_CENTER_XZ.x, 13.5, CHAMBER_CENTER_XZ.y)
	escapement_spot.rotation_degrees = Vector3(-76.0, -20.0, 0.0)
	escapement_spot.light_color = COLOR_ESCAPEMENT_WARM
	escapement_spot.light_energy = escapement_energy
	escapement_spot.spot_range = 16.0
	escapement_spot.spot_angle = 46.0
	escapement_spot.spot_attenuation = 0.9
	escapement_spot.shadow_enabled = true
	escapement_spot.shadow_bias = 0.06
	escapement_spot.shadow_blur = 1.15
	key_group.add_child(escapement_spot)

func _build_catwalk_gas_lanterns() -> void:
	var lantern_group := Node3D.new()
	lantern_group.name = "CatwalkGasLanterns"
	add_child(lantern_group)

	var lantern_energy: float = 1.8
	match variant_mode:
		1: # B_HourlyShiftOpen
			lantern_energy = 2.0
		2: # C_StalledClockLock
			lantern_energy = 1.5

	# 4 盏无阴影步道煤气提灯 RoomLight3D (2250K, omni_range=9.0m, shadow_enabled=false)
	var specs: Array[Dictionary] = [
		{"name": "Lantern_Catwalk_E0_NW", "pos": Vector3(2.4, 2.6, 3.0)},
		{"name": "Lantern_Catwalk_E1_SE", "pos": Vector3(13.6, 6.6, 13.0)},
		{"name": "Lantern_Catwalk_E2_SW", "pos": Vector3(2.4, 10.6, 13.0)},
		{"name": "Lantern_Catwalk_E3_NE", "pos": Vector3(13.6, 14.6, 3.0)},
	]

	for s in specs:
		var lamp: OmniLight3D = RoomLightScript.new()
		lamp.name = String(s["name"])
		lamp.position = s["pos"]
		lamp.kind = "lamp"
		lamp.light_color = COLOR_LANTERN_2250K
		lamp.light_energy = lantern_energy
		lamp.omni_range = 9.0
		lamp.omni_attenuation = 1.05
		lamp.shadow_enabled = false
		lantern_group.add_child(lamp)

func _build_clock_dial_fog_volume() -> void:
	var fog_density: float = 0.07
	var fog_emission := Color(0.06, 0.09, 0.13)

	match variant_mode:
		1: # B_HourlyShiftOpen
			fog_density = 0.05
			fog_emission = Color(0.05, 0.075, 0.11)
		2: # C_StalledClockLock
			fog_density = 0.15
			fog_emission = Color(0.11, 0.16, 0.22)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_COOL_BLUE
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_ClockDialMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(12.0, 12.0, 10.0)
	fog_vol.position = Vector3(CHAMBER_CENTER_XZ.x, 16.0, 9.0)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var lower_intensity: float = 0.90
	var upper_intensity: float = 0.95
	match variant_mode:
		1: # B_HourlyShiftOpen
			lower_intensity = 0.95
			upper_intensity = 1.05
		2: # C_StalledClockLock
			lower_intensity = 0.78
			upper_intensity = 0.82

	# ReflectionProbe 1/2：下层齿轮与摆锤井反射 (UPDATE_ONCE, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_GearChamberLower"
	lower_probe.position = Vector3(CHAMBER_CENTER_XZ.x, 5.0, CHAMBER_CENTER_XZ.y)
	lower_probe.size = Vector3(16.0, 16.0, 16.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.45
	probe_group.add_child(lower_probe)

	# ReflectionProbe 2/2：上层钟盘与擒纵室反射 (UPDATE_ONCE, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_DialBelfryUpper"
	upper_probe.position = Vector3(CHAMBER_CENTER_XZ.x, 19.0, CHAMBER_CENTER_XZ.y)
	upper_probe.size = Vector3(16.0, 16.0, 16.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = Color(0.16, 0.24, 0.35)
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
