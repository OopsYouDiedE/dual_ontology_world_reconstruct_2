@tool
class_name F07LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽 (S01-01, 巴黎奥赛, 32×24×48m) — 第 07/10 模块：1900 光影色温、轨槽煤烟蒸汽雾效与反射组合体。
## 严守 Forward+ 预算：投影主光严格 <= 2 盏（入口悬吊 2500K 煤气主灯 SpotLight3D + 拱棚玻璃天窗 6200K 冷天光 DirectionalLight3D），
## 6 盏无阴影站台与轨槽补光 RoomLight3D（纵向 4 盏站台暖灯 + 2 盏轨槽底光），
## 真实轨槽煤烟蒸汽 Box FogVolume (16×4.0×46m)，ReflectionProbe <= 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const RoomLightScript := preload("res://world/structure/RoomLight3D.gd")

const COLOR_GAS_2500K := Color(1.0, 0.77, 0.48)
const COLOR_VAULT_SKY_6200K := Color(0.85, 0.92, 1.0)
const COLOR_TROUGH_BOUNCE := Color(0.76, 0.84, 0.90)
const COLOR_FOG_STEAM := Color(0.612, 0.651, 0.690)   # #9ca6b0
const COLOR_COLD_SHADOW := Color(0.153, 0.196, 0.259) # #273242

const HALL_CENTER_XZ := Vector2(16.0, 24.0)

@export_enum("A_Canonical", "B_FloodedTroughBarge", "C_OpticLockMaintenance") var variant_mode: int = 0:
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
	_build_key_lights()
	_build_platform_and_trough_fills()
	_build_trough_steam_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var gas_energy: float = 5.0
	var sky_energy: float = 0.65
	var sky_color: Color = COLOR_VAULT_SKY_6200K

	match variant_mode:
		1: # B_FloodedTroughBarge: 轨槽蓄水驳船态，湿雾增强、天光微收
			gas_energy = 4.6
			sky_energy = 0.58
			sky_color = Color(0.80, 0.89, 0.98)
		2: # C_OpticLockMaintenance: 检修清朗态，拱棚天光与主灯更通透
			gas_energy = 5.4
			sky_energy = 0.78
			sky_color = Color(0.88, 0.94, 1.0)

	# 投影主光 1/2：入口悬吊 2500K 煤气主灯 SpotLight3D (energy=5.0, range=26m, shadow=true)
	var entry_spot := SpotLight3D.new()
	entry_spot.name = "Key_EntryGasChandelierSpot"
	entry_spot.position = Vector3(HALL_CENTER_XZ.x, 12.5, 10.0)
	entry_spot.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	entry_spot.light_color = COLOR_GAS_2500K
	entry_spot.light_energy = gas_energy
	entry_spot.spot_range = 26.0
	entry_spot.spot_angle = 52.0
	entry_spot.spot_attenuation = 0.9
	entry_spot.shadow_enabled = true
	entry_spot.shadow_bias = 0.06
	entry_spot.shadow_blur = 1.2
	key_group.add_child(entry_spot)

	# 投影主光 2/2：拱棚玻璃天窗 6200K 冷天光 DirectionalLight3D (energy=0.65, shadow=true)
	var vault_sky := DirectionalLight3D.new()
	vault_sky.name = "Key_VaultSkylightDir"
	vault_sky.position = Vector3(HALL_CENTER_XZ.x, 22.0, HALL_CENTER_XZ.y)
	vault_sky.rotation_degrees = Vector3(-58.0, 17.0, 0.0)
	vault_sky.light_color = sky_color
	vault_sky.light_energy = sky_energy
	vault_sky.shadow_enabled = true
	vault_sky.shadow_bias = 0.05
	vault_sky.shadow_blur = 1.25
	key_group.add_child(vault_sky)

func _build_platform_and_trough_fills() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "PlatformAndTroughFillLights"
	add_child(fill_group)

	var platform_energy: float = 2.0
	var trough_energy: float = 1.4
	match variant_mode:
		1: # B_FloodedTroughBarge
			platform_energy = 1.9
			trough_energy = 1.8
		2: # C_OpticLockMaintenance
			platform_energy = 2.2
			trough_energy = 1.5

	# 6 盏无阴影站台与轨槽补光 RoomLight3D（纵向 4 盏站台暖灯 + 2 盏轨槽底光，shadow_enabled=false）
	var specs: Array[Dictionary] = [
		{"name": "Fill_Platform_West_N", "pos": Vector3(5.0, 4.8, 14.0), "kind": "lamp", "color": COLOR_GAS_2500K, "energy": platform_energy, "range": 10.5},
		{"name": "Fill_Platform_West_S", "pos": Vector3(5.0, 4.8, 34.0), "kind": "lamp", "color": COLOR_GAS_2500K, "energy": platform_energy, "range": 10.5},
		{"name": "Fill_Platform_East_N", "pos": Vector3(27.0, 4.8, 14.0), "kind": "lamp", "color": COLOR_GAS_2500K, "energy": platform_energy, "range": 10.5},
		{"name": "Fill_Platform_East_S", "pos": Vector3(27.0, 4.8, 34.0), "kind": "lamp", "color": COLOR_GAS_2500K, "energy": platform_energy, "range": 10.5},
		{"name": "Fill_Trough_Floor_N", "pos": Vector3(16.0, 0.8, 16.0), "kind": "fill", "color": COLOR_TROUGH_BOUNCE, "energy": trough_energy, "range": 9.5},
		{"name": "Fill_Trough_Floor_S", "pos": Vector3(16.0, 0.8, 32.0), "kind": "fill", "color": COLOR_TROUGH_BOUNCE, "energy": trough_energy, "range": 9.5},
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

func _build_trough_steam_fog_volume() -> void:
	var fog_density: float = 0.10
	var fog_emission := Color(0.06, 0.07, 0.08)

	match variant_mode:
		1: # B_FloodedTroughBarge
			fog_density = 0.14
			fog_emission = Color(0.09, 0.105, 0.12)
		2: # C_OpticLockMaintenance
			fog_density = 0.06
			fog_emission = Color(0.04, 0.048, 0.055)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_STEAM
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_TroughSteam"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(16.0, 4.0, 46.0)
	fog_vol.position = Vector3(HALL_CENTER_XZ.x, 2.0, HALL_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var intensity: float = 0.92
	match variant_mode:
		1: # B_FloodedTroughBarge
			intensity = 1.0
		2: # C_OpticLockMaintenance
			intensity = 0.95

	# ReflectionProbe 1/2：北段拱棚与站台反射 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var north_probe := ReflectionProbe.new()
	north_probe.name = "ReflectionProbe_NorthTrainShed"
	north_probe.position = Vector3(HALL_CENTER_XZ.x, 10.0, 12.0)
	north_probe.size = Vector3(32.0, 22.0, 24.0)
	north_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	north_probe.interior = true
	north_probe.box_projection = true
	north_probe.intensity = intensity
	north_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	north_probe.ambient_color = COLOR_COLD_SHADOW
	north_probe.ambient_color_energy = 0.48
	probe_group.add_child(north_probe)

	# ReflectionProbe 2/2：南段拱棚与站台反射 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var south_probe := ReflectionProbe.new()
	south_probe.name = "ReflectionProbe_SouthTrainShed"
	south_probe.position = Vector3(HALL_CENTER_XZ.x, 10.0, 36.0)
	south_probe.size = Vector3(32.0, 22.0, 24.0)
	south_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	south_probe.interior = true
	south_probe.box_projection = true
	south_probe.intensity = intensity
	south_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	south_probe.ambient_color = COLOR_COLD_SHADOW
	south_probe.ambient_color_energy = 0.48
	probe_group.add_child(south_probe)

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
